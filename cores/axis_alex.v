
`timescale 1 ns / 1 ps

module axis_alex
(
  // System signals
  input  wire        aclk,
  input  wire        aresetn,

  output wire [3:0]  alex_data,

  // Slave side
  input  wire [31:0] s_axis_tdata,
  input  wire        s_axis_tvalid,
  output wire        s_axis_tready
);

  reg [15:0] int_data_reg;
  reg [11:0] int_cntr_reg;
  reg [1:0] int_load_reg;
  reg int_ready_reg;

  always @(posedge aclk)
  begin
    if(~aresetn)
    begin
      int_data_reg <= 16'd0;
      int_cntr_reg <= 12'd0;
      int_load_reg <= 2'd0;
      int_ready_reg <= 1'b1;
    end
    else
    begin
      if(s_axis_tvalid & int_ready_reg)
      begin
        int_data_reg <= s_axis_tdata[15:0];
        int_load_reg <= s_axis_tdata[17:16];
        int_ready_reg <= 1'b0;
      end

      if(~int_ready_reg)
      begin
        int_cntr_reg <= int_cntr_reg + 1'b1;
      end

      if(&int_cntr_reg[6:0])
      begin
        int_data_reg <= {int_data_reg[14:0], 1'b0};
      end

      if(int_cntr_reg[7] & int_cntr_reg[11])
      begin
        int_cntr_reg <= 12'd0;
        int_ready_reg <= 1'b1;
      end
    end
  end

  assign s_axis_tready = int_ready_reg;

  assign alex_data[0] = int_data_reg[15];
  assign alex_data[1] = int_cntr_reg[6] & ~int_cntr_reg[11];
  assign alex_data[2] = int_load_reg[0] & int_cntr_reg[6] & int_cntr_reg[11];
  assign alex_data[3] = int_load_reg[1] & int_cntr_reg[6] & int_cntr_reg[11];

endmodule
