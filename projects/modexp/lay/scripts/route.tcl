source [file dirname [file normalize [info script]]]/lay_setup.tcl
restore_step cts
setNanoRouteMode -routeWithTimingDriven true
setNanoRouteMode -routeWithSiDriven false
setNanoRouteMode -routeTopRoutingLayer 4
setNanoRouteMode -routeBottomRoutingLayer 1
routeDesign -globalDetail
setExtractRCMode -engine postRoute
setAnalysisMode -analysisType onChipVariation
optDesign -postRoute -outDir ${REPORTS_DIR}/timing_postRoute
optDesign -postRoute -hold -outDir ${REPORTS_DIR}/timing_postRoute_hold
saveDesign [step_db route]
exit
