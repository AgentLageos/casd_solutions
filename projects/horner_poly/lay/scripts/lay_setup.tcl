puts "Info: Running script [info script]"
###############################################################################
# sourced by every step, innovus runs inside the run dir lay/genout/<design>/,
# so dbs/, reports/ and results/ are created there
###############################################################################
set SCRIPTS_DIR [file dirname [file normalize [info script]]]
source "${SCRIPTS_DIR}/c35_ams.tcl"
# design.tcl lives in the run dir (top name, netlist, SDC, pin file)
source "./design.tcl"

# prefix of all output files, design.tcl sets it to tell variants with the same top
# module apart, defaults to the top module name
if {![info exists OUTPUT_NAME]} {
  set OUTPUT_NAME ${DESIGN_NAME}
}

set DB_DIR      "dbs"
set REPORTS_DIR "reports"
set RESULTS_DIR "results"
file mkdir ${DB_DIR}
file mkdir ${REPORTS_DIR}
file mkdir ${RESULTS_DIR}

# saved design of a step, restoreDesign needs the .dat dir and the top cell
proc step_db {step} {
  return "${::DB_DIR}/${::OUTPUT_NAME}_${step}"
}

proc restore_step {step} {
  restoreDesign [step_db $step].dat $::DESIGN_NAME
}

puts "Info: Completed script [info script]"
