# modexp: 20 ns (50 MHz). Design goal small area: a relaxed clock lets DC keep the
# smallest adder architecture. Expected critical path: P -> u_a_mux -> u_addsub
# (34-bit carry chain) -> s[33] -> u_csub_mux select -> u_p_mux -> P (doc/design.md 7).
# Keep PERIOD in lay/design.tcl equal.
create_clock -name clk -period 20 [get_ports clk]
set_clock_uncertainty 0.2 [get_clocks clk]

set_input_delay 4.0 -clock clk [remove_from_collection [all_inputs] [get_ports {clk rst}]]
set_output_delay 4.0 -clock clk [all_outputs]
set_false_path -from [get_ports rst]
