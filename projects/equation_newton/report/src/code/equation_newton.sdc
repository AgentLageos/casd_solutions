# 10 ns: the design target of doc/design.md, set by the pipeline stages of horner_poly6
# (2 per fmul, 3 per fadd); the Newton datapath around it is register to register and
# must not be longer. Keep PERIOD in lay/design.tcl equal.
create_clock -name clk -period 10 [get_ports clk]
set_clock_uncertainty 0.2 [get_clocks clk]

# 20 % of the period for the logic outside the block, as in the 20 ns template (4 ns)
set_input_delay 2.0 -clock clk [remove_from_collection [all_inputs] [get_ports {clk rst}]]
set_output_delay 2.0 -clock clk [all_outputs]
set_false_path -from [get_ports rst]
