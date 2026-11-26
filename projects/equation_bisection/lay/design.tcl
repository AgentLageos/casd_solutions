set DESIGN_NAME equation_bisection
set OUTPUT_NAME equation_bisection

set NETLIST ../syn/results/equation_bisection.syn.v
# same constraints as the synthesis
set SDC_FILE ../syn/sdc/equation_bisection.sdc
set IO_FILE pins.tcl
# clock period in ns, keep it equal to create_clock in the SDC
set PERIOD 20
