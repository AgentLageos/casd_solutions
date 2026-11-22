set DESIGN_NAME __TOP__
set OUTPUT_NAME __TOP__

set NETLIST ../syn/results/__TOP__.syn.v
# same constraints as the synthesis
set SDC_FILE ../syn/sdc/__TOP__.sdc
set IO_FILE pins.tcl
# clock period in ns, keep it equal to create_clock in the SDC
set PERIOD 20
