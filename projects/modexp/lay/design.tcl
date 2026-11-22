set DESIGN_NAME modexp
set OUTPUT_NAME modexp

set NETLIST ../syn/results/modexp.syn.v
# same constraints as the synthesis
set SDC_FILE ../syn/sdc/modexp.sdc
set IO_FILE pins.tcl
# clock period in ns, keep it equal to create_clock in the SDC
set PERIOD 20
