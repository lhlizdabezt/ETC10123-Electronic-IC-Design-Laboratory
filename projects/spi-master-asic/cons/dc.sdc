# -----------------------------------------------------------------------------
# Timing constraints for the SPI Master
# System clock: 100 MHz, period 10 ns
# -----------------------------------------------------------------------------

create_clock \
    -name CLK \
    -period 10.000 \
    -waveform {0.000 5.000} \
    [get_ports clk]

set_clock_uncertainty 0.200 [get_clocks CLK]
set_clock_transition  0.100 [get_clocks CLK]

set_dont_touch_network [get_ports clk]
set_dont_touch_network [get_ports reset_n]

# Active-low asynchronous reset is excluded from synchronous timing analysis.
set_false_path -from [get_ports reset_n]

set DATA_INPUTS \
    [remove_from_collection \
        [all_inputs] \
        [get_ports {clk reset_n}]]

set_input_delay 1.000 \
    -clock CLK \
    $DATA_INPUTS

set_output_delay 1.000 \
    -clock CLK \
    [all_outputs]

set_input_transition 0.100 $DATA_INPUTS
set_load 0.050 [all_outputs]

set_max_transition 0.500 [current_design]
set_max_fanout     8     [current_design]
