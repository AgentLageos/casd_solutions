source [file dirname [file normalize [info script]]]/lay_setup.tcl
set init_design_settop 1
set init_top_cell $DESIGN_NAME
set init_lef_file $LEF_FILES
# netlist from syn/genout/<design>/results, path set in design.tcl
set init_verilog $NETLIST
set init_pwr_net {VDD}
set init_gnd_net {VSS}
set init_mmmc_file ${SCRIPTS_DIR}/mmmc.tcl
init_design
saveDesign [step_db init]
exit
