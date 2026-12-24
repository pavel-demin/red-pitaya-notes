
`timescale 1 ns / 1 ps

module axis_oscilloscope #
(
  parameter integer AXIS_TDATA_WIDTH = 32,
  parameter integer CNTR_WIDTH = 12
)
(
  input  wire                        aclk,
  input  wire                        aresetn,

  input  wire                        run_flag,
  input  wire                        trg_flag,

  input  wire [CNTR_WIDTH-1:0]       pre_data,
  input  wire [CNTR_WIDTH-1:0]       tot_data,

  output wire [CNTR_WIDTH:0]         sts_data,

  input  wire [AXIS_TDATA_WIDTH-1:0] s_axis_tdata,
  input  wire                        s_axis_tvalid,
  output wire                        s_axis_tready,

  output wire [AXIS_TDATA_WIDTH-1:0] m_axis_tdata,
  output wire                        m_axis_tvalid
);

  reg [CNTR_WIDTH-1:0] int_addr_reg, int_cntr_reg;
  reg [1:0] int_case_reg;
  reg int_enbl_reg;

  wire int_valid_wire;

  assign int_valid_wire = s_axis_tvalid & int_enbl_reg;

  always @(posedge aclk)
  begin
    if(~aresetn)
    begin
      int_cntr_reg <= {(CNTR_WIDTH){1'b0}};
      int_case_reg <= 2'd0;
      int_enbl_reg <= 1'b0;
    end
    else
    begin
      if(int_valid_wire)
      begin
        int_cntr_reg <= int_cntr_reg + 1'b1;
      end

      case(int_case_reg)
        2'd0:
        begin
          if(run_flag)
          begin
            int_cntr_reg <= {(CNTR_WIDTH){1'b0}};
            int_enbl_reg <= 1'b1;
            int_case_reg <= 2'd1;
          end
        end
        2'd1:
        begin
          if(s_axis_tvalid & (int_cntr_reg == pre_data))
          begin
            int_case_reg <= 2'd2;
          end
        end
        2'd2:
        begin
          if(trg_flag)
          begin
            int_addr_reg <= int_cntr_reg;
            int_cntr_reg <= pre_data;
            int_case_reg <= 2'd3;
          end
        end
        2'd3:
        begin
          if(s_axis_tvalid & (int_cntr_reg == tot_data))
          begin
            int_enbl_reg <= 1'b0;
            int_case_reg <= 2'd0;
          end
        end
      endcase
    end
  end

  assign sts_data = {int_addr_reg, int_enbl_reg};

  assign s_axis_tready = 1'b1;

  assign m_axis_tdata = s_axis_tdata;
  assign m_axis_tvalid = int_valid_wire;

endmodule
