source [file dirname [file normalize [info script]]]/lay_setup.tcl
restore_step floorplan
placeDesign -noPrePlaceOpt
setTieHiLoMode -prefix TIE -maxFanout 10 -maxDistance 20 -cell "TIE1 TIE0"
addTieHiLo
saveDesign [step_db place]
exit
