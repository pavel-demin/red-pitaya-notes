# Create port_slicer
cell port_slicer slice_0 {
  DIN_WIDTH 8 DIN_FROM 0 DIN_TO 0
}

# Create port_slicer
cell port_slicer slice_1 {
  DIN_WIDTH 8 DIN_FROM 1 DIN_TO 1
}

# Create port_slicer
cell port_slicer slice_2 {
  DIN_WIDTH 64 DIN_FROM 31 DIN_TO 0
}

# Create port_slicer
cell port_slicer slice_3 {
  DIN_WIDTH 64 DIN_FROM 63 DIN_TO 32
}

# Create axis_fifo
cell axis_fifo fifo_0 {
  S_AXIS_TDATA_WIDTH 32
  M_AXIS_TDATA_WIDTH 256
  WRITE_DEPTH 16384
} {
  aclk /pll_0/clk_out1
  aresetn slice_1/dout
}

# Create axis_event_sequencer_tx
cell axis_event_sequencer_tx seq_0 {} {
  S_AXIS_EVTS fifo_0/M_AXIS
  aclk /pll_0/clk_out1
  aresetn slice_0/dout
}

# Create xlconcat
cell xilinx.com:ip:xlconcat concat_0 {
  NUM_PORTS 3
  IN0_WIDTH 32
  IN1_WIDTH 32
  IN2_WIDTH 1
} {
  In0 slice_2/dout
  In1 seq_0/tx1_phase
  In2 seq_0/sync
}

# Create axis_constant
cell axis_constant phase_0 {
  AXIS_TDATA_WIDTH 65
} {
  cfg_data concat_0/dout
  aclk /pll_0/clk_out1
}

# Create dds_compiler
cell xilinx.com:ip:dds_compiler dds_0 {
  DDS_CLOCK_RATE 122.88
  SPURIOUS_FREE_DYNAMIC_RANGE 138
  FREQUENCY_RESOLUTION 0.2
  PHASE_INCREMENT Streaming
  PHASE_OFFSET Streaming
  HAS_PHASE_OUT false
  PHASE_WIDTH 30
  OUTPUT_WIDTH 24
  DSP48_USE Minimal
  OUTPUT_SELECTION Sine
  RESYNC true
} {
  S_AXIS_PHASE phase_0/M_AXIS
  aclk /pll_0/clk_out1
}

# Create c_shift_ram
cell xilinx.com:ip:c_shift_ram delay_0 {
  WIDTH.VALUE_SRC USER
  WIDTH 16
  DEPTH 11
} {
  D seq_0/tx1_level
  CLK /pll_0/clk_out1
}

# Create dsp48
cell dsp48 mult_0 {
  A_WIDTH 24
  B_WIDTH 16
  P_WIDTH 14
} {
  A dds_0/m_axis_data_tdata
  B delay_0/Q
  CLK /pll_0/clk_out1
}

# Create xlconcat
cell xilinx.com:ip:xlconcat concat_1 {
  NUM_PORTS 3
  IN0_WIDTH 32
  IN1_WIDTH 32
  IN2_WIDTH 1
} {
  In0 slice_3/dout
  In1 seq_0/tx2_phase
  In2 seq_0/sync
}

# Create axis_constant
cell axis_constant phase_1 {
  AXIS_TDATA_WIDTH 65
} {
  cfg_data concat_1/dout
  aclk /pll_0/clk_out1
}

# Create dds_compiler
cell xilinx.com:ip:dds_compiler dds_1 {
  DDS_CLOCK_RATE 122.88
  SPURIOUS_FREE_DYNAMIC_RANGE 138
  FREQUENCY_RESOLUTION 0.2
  PHASE_INCREMENT Streaming
  PHASE_OFFSET Streaming
  HAS_PHASE_OUT false
  PHASE_WIDTH 30
  OUTPUT_WIDTH 24
  DSP48_USE Minimal
  OUTPUT_SELECTION Sine
  RESYNC true
} {
  S_AXIS_PHASE phase_1/M_AXIS
  aclk /pll_0/clk_out1
}

# Create c_shift_ram
cell xilinx.com:ip:c_shift_ram delay_1 {
  WIDTH.VALUE_SRC USER
  WIDTH 16
  DEPTH 11
} {
  D seq_0/tx2_level
  CLK /pll_0/clk_out1
}

# Create dsp48
cell dsp48 mult_1 {
  A_WIDTH 24
  B_WIDTH 16
  P_WIDTH 14
} {
  A dds_1/m_axis_data_tdata
  B delay_1/Q
  CLK /pll_0/clk_out1
}

# Create axis_constant
cell axis_constant output_0 {
  AXIS_TDATA_WIDTH 16
} {
  cfg_data mult_0/P
  aclk /pll_0/clk_out1
}

# Create axis_constant
cell axis_constant output_1 {
  AXIS_TDATA_WIDTH 16
} {
  cfg_data mult_1/P
  aclk /pll_0/clk_out1
}

# Create c_shift_ram
cell xilinx.com:ip:c_shift_ram delay_2 {
  WIDTH.VALUE_SRC USER
  WIDTH 7
  DEPTH 14
} {
  D seq_0/pins
  CLK /pll_0/clk_out1
}
