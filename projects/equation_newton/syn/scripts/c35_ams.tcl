puts "Info: Running script [info script]"
###############################################################################
# AMS c35 (0.35um, 3.3V) library setup
# same hitkit as the gate level simulation (sim/gate.f, sim/lay.f)
###############################################################################
set AMS_DIR          /cad/tech/ams/ams350/ams_hk_4.10
set AMS_C35_LIB_PATH ${AMS_DIR}/synopsys/c35_3.3V

set TARGET_LIBRARY_FILE c35_CORELIB_TYP.db
# pairs of {max_library min_library}, empty for a single corner
set MIN_LIBRARY_FILES   ""

# optional don't use lists, skipped by dc_setup.tcl/syn.tcl if empty
set LIBRARY_DONT_USE_FILE                  ""
set LIBRARY_DONT_USE_PRE_COMPILE_LIST      ""
set LIBRARY_DONT_USE_PRE_INCR_COMPILE_LIST ""

puts "Info: Completed script [info script]"
