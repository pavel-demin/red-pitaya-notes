
`timescale 1 ns / 1 ps

module axis_event_sequencer_tx
(
  input  wire         aclk,
  input  wire         aresetn,

  output wire [29:0]  tx1_phase,
  output wire [29:0]  tx2_phase,
  output wire [29:0]  rx1_phase,
  output wire [29:0]  rx2_phase,
  output wire [15:0]  tx1_level,
  output wire [15:0]  tx2_level,
  output wire [6:0]   pins,
  output wire         sync,

  input  wire [255:0] s_axis_evts_tdata,
  input  wire         s_axis_evts_tvalid,
  output wire         s_axis_evts_tready
);

  reg [159:0] int_data_reg;
  reg [39:0] int_cntr_reg;
  reg [6:0] int_pins_reg;
  reg int_sync_reg;

  wire [6:0] int_pins_wire;
  wire int_sync_wire;
  wire int_enbl_wire;

  assign int_enbl_wire = |int_cntr_reg;
  assign int_pins_wire = int_enbl_wire ? int_data_reg[7:1] : s_axis_evts_tdata[47:41];
  assign int_sync_wire = int_enbl_wire ? int_data_reg[0] : s_axis_evts_tdata[40];

  always @(posedge aclk)
  begin
    if(~aresetn)
    begin
      int_cntr_reg <= 40'd0;
      int_data_reg <= 160'd0;
      int_pins_reg <= 7'd0;
      int_sync_reg <= 1'b0;
    end
    else
    begin
      if(int_enbl_wire)
      begin
        int_cntr_reg <= int_cntr_reg - 1'b1;
      end
      else if(s_axis_evts_tvalid)
      begin
        int_cntr_reg <= s_axis_evts_tdata[39:0];
        int_data_reg <= s_axis_evts_tdata[199:40];
      end
      int_pins_reg <= int_pins_wire & {(7){int_enbl_wire | s_axis_evts_tvalid}};
      int_sync_reg <= int_sync_wire & (int_enbl_wire | s_axis_evts_tvalid);
    end
  end

  assign s_axis_evts_tready = ~int_enbl_wire & aresetn;

  assign tx1_phase = int_data_reg[69:40];
  assign tx2_phase = int_data_reg[99:70];
  assign rx1_phase = int_data_reg[129:100];
  assign rx2_phase = int_data_reg[159:130];
  assign tx1_level = int_data_reg[23:8];
  assign tx2_level = int_data_reg[39:24];
  assign pins = int_pins_reg;
  assign sync = int_sync_reg;

endmodule
