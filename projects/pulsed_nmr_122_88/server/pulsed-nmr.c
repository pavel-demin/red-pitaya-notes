#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <math.h>
#include <sys/mman.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <arpa/inet.h>

#define I2C_SLAVE       0x0703 /* Use this slave address */
#define I2C_SLAVE_FORCE 0x0706 /* Use this slave address, even if it
                                  is already in use by a driver! */

#define ADDR_DAC 0x0F /* AD5622 address 3 */

struct __attribute__((packed)) command
{
  uint8_t code;
  uint32_t data[8];
};

ssize_t i2c_write_data(int fd, uint16_t data)
{
  uint8_t buffer[2];
  buffer[0] = data >> 8;
  buffer[1] = data;
  return write(fd, buffer, 2);
}

int main(int argc, char *argv[])
{
  int fd, sock_server, sock_client;
  int i2c_fd, i2c_dac;
  volatile void *cfg, *sts, *rx_data_fifo;
  volatile uint64_t *tx_evts_fifo, *rx_evts_fifo;
  volatile uint32_t *tx1_freq, *tx2_freq, *rx1_freq, *rx2_freq;
  volatile uint16_t *rx_rate, *tx_evts_cntr, *rx_evts_cntr, *rx_data_cntr, *rx_data_enbl;
  volatile uint8_t *rst, *pins;
  struct sockaddr_in addr;
  struct command c;
  uint64_t *tx_evts, *rx_evts;
  uint32_t counter, tx_evts_pos, tx_evts_len, rx_evts_pos, rx_evts_len, *buffer;
  uint32_t tx_evts_room, rx_evts_room;
  uint32_t timeout = 3000, one = 1, cnt = 5;
  size_t n;

  tx_evts_len = 0;
  tx_evts = malloc(33554432);
  rx_evts_len = 0;
  rx_evts = malloc(8388608);

  buffer = malloc(32768);

  if(tx_evts == NULL || rx_evts == NULL || buffer == NULL)
  {
    perror("malloc");
    return EXIT_FAILURE;
  }

  if((fd = open("/dev/mem", O_RDWR)) < 0)
  {
    perror("open");
    return EXIT_FAILURE;
  }

  i2c_dac = 0;
  if((i2c_fd = open("/dev/i2c-0", O_RDWR)) >= 0)
  {
    if(ioctl(i2c_fd, I2C_SLAVE, ADDR_DAC) >= 0)
    {
      if(i2c_write_data(i2c_fd, 0x0000) > 0)
      {
        i2c_dac = 1;
      }
    }
  }

  cfg = mmap(NULL, sysconf(_SC_PAGESIZE), PROT_READ|PROT_WRITE, MAP_SHARED, fd, 0x40000000);
  sts = mmap(NULL, sysconf(_SC_PAGESIZE), PROT_READ|PROT_WRITE, MAP_SHARED, fd, 0x41000000);
  tx_evts_fifo = mmap(NULL, 16*sysconf(_SC_PAGESIZE), PROT_READ|PROT_WRITE, MAP_SHARED, fd, 0x42000000);
  rx_evts_fifo = mmap(NULL, 4*sysconf(_SC_PAGESIZE), PROT_READ|PROT_WRITE, MAP_SHARED, fd, 0x43000000);
  rx_data_fifo = mmap(NULL, 16*sysconf(_SC_PAGESIZE), PROT_READ|PROT_WRITE, MAP_SHARED, fd, 0x44000000);

  rst = (uint8_t *)(cfg + 0);
  pins = (uint8_t *)(cfg + 1);

  tx1_freq = (uint32_t *)(cfg + 4);
  tx2_freq = (uint32_t *)(cfg + 8);
  rx1_freq = (uint32_t *)(cfg + 12);
  rx2_freq = (uint32_t *)(cfg + 16);
  rx_rate = (uint16_t *)(cfg + 20);

  tx_evts_cntr = (uint16_t *)(sts + 0);
  rx_evts_cntr = (uint16_t *)(sts + 2);
  rx_data_cntr = (uint16_t *)(sts + 4);
  rx_data_enbl = (uint16_t *)(sts + 6);

  *rst &= ~7;

  /* set default TX1 phase increment */
  *tx1_freq = (uint32_t)floor(10000000 / 122.88e6 * 0x3fffffff + 0.5);

  /* set default TX2 phase increment */
  *tx2_freq = (uint32_t)floor(10000000 / 122.88e6 * 0x3fffffff + 0.5);

  /* set default RX1 phase increment */
  *rx1_freq = (uint32_t)floor(10000000 / 122.88e6 * 0x3fffffff + 0.5);

  /* set default RX2 phase increment */
  *rx2_freq = (uint32_t)floor(10000000 / 122.88e6 * 0x3fffffff + 0.5);

  /* set default RX sample rate */
  *rx_rate = 48;

  if((sock_server = socket(AF_INET, SOCK_STREAM, 0)) < 0)
  {
    perror("socket");
    return EXIT_FAILURE;
  }

  setsockopt(sock_server, SOL_SOCKET, SO_REUSEADDR, &one , sizeof(one));

  setsockopt(sock_server, SOL_SOCKET, SO_KEEPALIVE, &one, sizeof(one));

  setsockopt(sock_server, SOL_TCP, TCP_KEEPCNT, &cnt, sizeof(cnt));
  setsockopt(sock_server, SOL_TCP, TCP_KEEPIDLE, &one, sizeof(one));
  setsockopt(sock_server, SOL_TCP, TCP_KEEPINTVL, &one, sizeof(one));

  setsockopt(sock_server, SOL_TCP, TCP_USER_TIMEOUT, &timeout, sizeof(timeout));

  /* setup listening address */
  memset(&addr, 0, sizeof(addr));
  addr.sin_family = AF_INET;
  addr.sin_addr.s_addr = htonl(INADDR_ANY);
  addr.sin_port = htons(1001);

  if(bind(sock_server, (struct sockaddr *)&addr, sizeof(addr)) < 0)
  {
    perror("bind");
    return EXIT_FAILURE;
  }

  listen(sock_server, 1024);

  while(1)
  {
    if((sock_client = accept(sock_server, NULL, NULL)) < 0)
    {
      perror("accept");
      return EXIT_FAILURE;
    }

    while(1)
    {
      if(recv(sock_client, &c, 33, MSG_WAITALL) <= 0) break;
      switch(c.code)
      {
        case 0:
          *tx1_freq = (uint32_t)floor(c.data[0] / 122.88e6 * 0x3fffffff + 0.5);
          *tx2_freq = (uint32_t)floor(c.data[1] / 122.88e6 * 0x3fffffff + 0.5);
          *rx1_freq = (uint32_t)floor(c.data[2] / 122.88e6 * 0x3fffffff + 0.5);
          *rx2_freq = (uint32_t)floor(c.data[3] / 122.88e6 * 0x3fffffff + 0.5);
          if(c.data[4] >= 48 && c.data[4] <= 3072) *rx_rate = c.data[4];
          if(c.data[5] <= 4095 && i2c_dac != 0)
          {
            ioctl(i2c_fd, I2C_SLAVE, ADDR_DAC);
            i2c_write_data(i2c_fd, c.data[5]);
          }
          if(c.data[6] <= 127) *pins = c.data[6];
          break;
        case 1:
          /* clear TX and RX events */
          tx_evts_len = 0;
          rx_evts_len = 0;
          break;
        case 2:
          /* add TX event */
          if(tx_evts_len >= 1048576) continue;
          ++tx_evts_len;
          memcpy(tx_evts + (tx_evts_len - 1) * 4, c.data, 32);
          break;
        case 3:
          /* add RX event */
          if(rx_evts_len >= 1048576) continue;
          ++rx_evts_len;
          memcpy(rx_evts + (rx_evts_len - 1), c.data, 8);
          break;
        case 4:
          /* start sequence */
          counter = 0;
          tx_evts_pos = 0;
          rx_evts_pos = 0;
          n = 2048;

          /* stop TX and RX */
          *rst &= ~1;

          /* clear TX and RX FIFO */
          *rst &= ~6; *rst |= 6;

          while(counter < c.data[0])
          {
            /* read I/Q samples from FIFO */
            if(n > c.data[0] - counter) n = c.data[0] - counter;
            if(*rx_data_cntr < n * 4) usleep(500);
            if(*rst & 1 && *rx_data_enbl == 0 && *rx_data_cntr < n * 4) break;
            if(*rx_data_cntr >= n * 4)
            {
              memcpy(buffer, rx_data_fifo, n * 16);
              if(send(sock_client, buffer, n * 16, MSG_NOSIGNAL) < 0) break;
              counter += n;
            }

            /* write TX events to FIFO */
            if(*tx_evts_cntr < 16376 && tx_evts_pos < tx_evts_len)
            {
              tx_evts_room = (16384 - *tx_evts_cntr) / 8;
              if(tx_evts_room > tx_evts_len - tx_evts_pos) tx_evts_room = tx_evts_len - tx_evts_pos;
              memcpy(tx_evts_fifo, tx_evts + tx_evts_pos * 4, tx_evts_room * 32);
              tx_evts_pos += tx_evts_room;
            }

            /* write RX events to FIFO */
            if(*rx_evts_cntr < 4094 && rx_evts_pos < rx_evts_len)
            {
              rx_evts_room = (4096 - *rx_evts_cntr) / 2;
              if(rx_evts_room > rx_evts_len - rx_evts_pos) rx_evts_room = rx_evts_len - rx_evts_pos;
              memcpy(rx_evts_fifo, rx_evts + rx_evts_pos, rx_evts_room * 8);
              rx_evts_pos += rx_evts_room;
            }

            /* start RX and TX */
            *rst |= 1;
          }

          *rst &= ~7;
          break;
      }
    }

    close(sock_client);
  }

  close(sock_server);

  return EXIT_SUCCESS;
}
