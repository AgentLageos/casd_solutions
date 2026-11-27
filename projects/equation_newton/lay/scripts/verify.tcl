source [file dirname [file normalize [info script]]]/lay_setup.tcl
restore_step finish
# netlist and sdf for the layout simulation in sim/ (make <test>_lay, <test>_lay_sdf)
# physical only cells (filler) are left out, the c35 verilog models do not have them
saveNetlist ${RESULTS_DIR}/${OUTPUT_NAME}.lay.v
write_sdf ${RESULTS_DIR}/${OUTPUT_NAME}.sdf
###########################################################
# Final Verification Script - Innovus
###########################################################

puts "=== START FINAL VERIFICATION ==="

##################################
# 1. Placement / Routing Checks
##################################
puts "Running placement and routing checks..."

checkPlace
checkRoute

##################################
# 2. DRC Checks (Innovus-intern)
##################################
puts "Running DRC checks..."

verify_drc \
   -limit 100000 \
   -report ${REPORTS_DIR}/final_drc.rpt

##################################
# 3. Connectivity Checks
##################################
puts "Running connectivity checks..."

verifyConnectivity \
   -type all \
   -report ${REPORTS_DIR}/final_connectivity.rpt

##################################
# 4. Antenna Checks
##################################
puts "Running antenna checks..."

verifyProcessAntenna \
   -report ${REPORTS_DIR}/final_antenna.rpt

##################################
# 5. Geometry / Layout Integrity
##################################
puts "Running geometry checks..."

verifyGeometry \
   -report ${REPORTS_DIR}/final_geometry.rpt

##################################
# 6. Timing Signoff (optional but common)
##################################
puts "Running timing analysis..."

setExtractRCMode -effortLevel low
setDelayCalMode -reset -siMode
timeDesign -postRoute \
   -prefix final_timing \
   -outDir ${REPORTS_DIR}/timing_final

##################################
# 7. Power / IR Drop (optional)
##################################
puts "Running power checks..."

report_power > ${REPORTS_DIR}/final_power.rpt

##################################
# 8. Summary Reports
##################################
#reportDesignSummary  > ${REPORTS_DIR}/final_summary.rpt
reportRoute          > ${REPORTS_DIR}/final_route.rpt
reportClockTree      > ${REPORTS_DIR}/final_cts.rpt

##################################
# 9. Save clean design
##################################
saveDesign [step_db final]

##################################
# 10. Stream out GDS
##################################
if {$GDS_MAP_FILE ne "" && [file exists $GDS_MAP_FILE]} {
   puts "Streaming out GDS..."
   # without the cell GDS the layout only holds the cell outlines
   set merge_opt [list]
   if {[llength $GDS_CELL_FILES] > 0} {
      set merge_opt [list -merge $GDS_CELL_FILES]
   }
   streamOut ${RESULTS_DIR}/${OUTPUT_NAME}.gds \
      -mapFile $GDS_MAP_FILE \
      {*}$merge_opt \
      -libName ${OUTPUT_NAME}_LIB \
      -structureName $DESIGN_NAME \
      -units 1000 \
      -mode ALL
} else {
   puts "Warning: no GDS_MAP_FILE set in c35_ams.tcl, skipping streamOut"
}

puts "=== FINAL VERIFICATION DONE ==="
###########################################################
exit
