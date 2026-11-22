source [file dirname [file normalize [info script]]]/lay_setup.tcl
restore_step place
globalNetConnect rst -type net -pin rst -inst * -net rst
setDesignMode -process 250
setOptMode -fixFanout true
optDesign -preCTS -outDir ${REPORTS_DIR}/timing_preCTS
set_ccopt_property target_max_trans 2
set_ccopt_property target_skew 1
set_ccopt_property max_fanout 10
set_ccopt_property cts_buffer_cells {CLKBU2 CLKBU4 CLKBU6 CLKBU8 CLKBU12}
set_ccopt_property cts_inverter_cells {CLKIN2 CLKIN4 CLKIN6 CLKIN8 CLKIN10}
create_ccopt_clock_tree -name CLOCK -source clk
ccopt_design
report_ccopt_clock_trees > ${REPORTS_DIR}/clock_trees.rpt
report_ccopt_skew_groups > ${REPORTS_DIR}/skew_groups.rpt
report_timing -unconstrained -delay_limit $PERIOD > ${REPORTS_DIR}/timing_report_postCCopt.rpt
saveDesign [step_db cts]
exit
