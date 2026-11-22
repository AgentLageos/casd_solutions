create_clock -name clk -period 20 [get_ports clk]
set_clock_uncertainty 0.2 [get_clocks clk]

set_input_delay 4.0 -clock clk [remove_from_collection [all_inputs] [get_ports {clk rst}]]
set_output_delay 4.0 -clock clk [all_outputs]
set_false_path -from [get_ports rst]
