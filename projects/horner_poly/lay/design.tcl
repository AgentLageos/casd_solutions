set DESIGN_NAME horner_poly
set OUTPUT_NAME horner_poly

set NETLIST ../syn/results/horner_poly.syn.v
# same constraints as the synthesis
set SDC_FILE ../syn/sdc/horner_poly.sdc
set IO_FILE pins.tcl
# clock period in ns, keep it equal to create_clock in the SDC
set PERIOD 20
