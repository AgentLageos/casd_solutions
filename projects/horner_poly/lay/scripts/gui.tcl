# opens a saved step in the innovus window, STEP (environment) picks one of
# init floorplan place cts route finish final, without it the latest saved step
source [file dirname [file normalize [info script]]]/lay_setup.tcl
set gui_steps {final finish route cts place floorplan init}
if {[info exists env(STEP)] && $env(STEP) ne ""} {
  set gui_steps [list $env(STEP)]
}
set restored 0
foreach step $gui_steps {
  if {[file exists [step_db $step].dat]} {
    puts "Info: restoring [step_db $step].dat"
    restore_step $step
    set restored 1
    break
  }
}
if {!$restored} {
  puts "Warning: no saved design found for: $gui_steps"
}
# the steps run with -nowin and restoreDesign takes that over from the db, so the
# window closes after the restore, open it again
win
# innovus exits when its console (stdin) reaches EOF, log what it is reading from
if {[catch {exec tty <@ stdin} console]} {
  set console "not a terminal"
}
puts "Info: console input: $console"
