
`timescale 1 ns / 1 ps

module pulse_generator #
(
  parameter         CONTINUOUS = "FALSE"
)
(
  input  wire        aclk,
  input  wire        aresetn,

  input  wire [95:0] cfg,

  output wire        dout
);

  reg int_dout_reg;
  reg [31:0] int_cntr_reg;

  always @(posedge aclk)
  begin
    if(~aresetn)
    begin
      int_dout_reg <= 1'b0;
      int_cntr_reg <= 32'd0;
    end
    else
    begin
      if(int_cntr_reg == cfg[31:0])
      begin
        int_dout_reg <= 1'b1;
      end

      if(int_cntr_reg == cfg[63:32])
      begin
        int_dout_reg <= 1'b0;
      end

      if(int_cntr_reg < cfg[95:64])
      begin
        int_cntr_reg <= int_cntr_reg + 1'b1;
      end
      else if(CONTINUOUS == "TRUE")
      begin
        int_cntr_reg <= 32'd0;
      end
    end
  end

  assign dout = int_dout_reg;

endmodule
