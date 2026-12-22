
`timescale 1 ns / 1 ps

module axis_event_sequencer_rx
(
  input  wire         aclk,
  input  wire         aresetn,

  output wire         enbl,

  input  wire [63:0]  s_axis_evts_tdata,
  input  wire         s_axis_evts_tvalid,
  output wire         s_axis_evts_tready,

  input  wire [127:0] s_axis_tdata,
  input  wire         s_axis_tvalid,
  output wire         s_axis_tready,

  output wire [127:0] m_axis_tdata,
  output wire         m_axis_tvalid
);

  reg [127:0] int_tdata_reg;
  reg [39:0] int_cntr_reg;
  reg int_enbl_reg, int_read_reg, int_tvalid_reg;

  wire int_enbl_wire, int_read_wire;

  assign int_enbl_wire = |int_cntr_reg;
  assign int_read_wire = int_enbl_wire ? int_read_reg : s_axis_evts_tdata[40];

  always @(posedge aclk)
  begin
    if(~aresetn)
    begin
      int_cntr_reg <= 40'd0;
      int_enbl_reg <= 1'b0;
      int_read_reg <= 1'b0;
      int_tvalid_reg <= 1'b0;
    end
    else
    begin
      if(s_axis_tvalid)
      begin
        if(int_enbl_wire)
        begin
          int_cntr_reg <= int_cntr_reg - 1'b1;
        end
        else if(s_axis_evts_tvalid)
        begin
          int_cntr_reg <= s_axis_evts_tdata[39:0];
          int_read_reg <= s_axis_evts_tdata[40];
        end
      end
      int_enbl_reg <= int_enbl_wire | s_axis_evts_tvalid;
      int_tvalid_reg <= s_axis_tvalid & int_read_wire & (int_enbl_wire | s_axis_evts_tvalid);
    end

    int_tdata_reg <= s_axis_tdata;
  end

  assign s_axis_evts_tready = ~int_enbl_wire & aresetn & s_axis_tvalid;
  assign s_axis_tready = 1'b1;

  assign m_axis_tdata = int_tdata_reg;
  assign m_axis_tvalid = int_tvalid_reg;

  assign enbl = int_enbl_reg;

endmodule
