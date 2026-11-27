set DESIGN_NAME equation_newton
set OUTPUT_NAME equation_newton

set NETLIST ../syn/results/equation_newton.syn.v
# same constraints as the synthesis
set SDC_FILE ../syn/sdc/equation_newton.sdc
set IO_FILE pins.tcl
# clock period in ns, keep it equal to create_clock in the SDC
set PERIOD 10
