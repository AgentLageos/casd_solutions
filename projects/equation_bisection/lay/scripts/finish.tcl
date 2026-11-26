source [file dirname [file normalize [info script]]]/lay_setup.tcl
restore_step route
addFiller -cell FILL1 FILL2 FILL5 FILL10 FILL25 -prefix FILLER
globalNetConnect VDD -type pgpin -pin vdd! -inst *
globalNetConnect VSS -type pgpin -pin gnd! -inst *
saveDesign [step_db finish]
exit
