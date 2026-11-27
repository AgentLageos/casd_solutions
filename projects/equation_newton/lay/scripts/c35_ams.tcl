puts "Info: Running script [info script]"
###############################################################################
# AMS c35 (0.35um, 3.3V, 4 metal) library setup for innovus
# same hitkit as the synthesis (syn/scripts/c35_ams.tcl) and the gate level simulation
###############################################################################
set AMS_DIR /cad/tech/ams/ams350/ams_hk_4.10

set LEF_FILES [list \
    ${AMS_DIR}/cds/HK_C35/LEF/c35b4/c35b4.lef \
    ${AMS_DIR}/cds/HK_C35/LEF/c35b4/CORELIB.lef \
]

# timing library, liberty version of c35_CORELIB_TYP.db used by dc_shell
set LIB_TYP ${AMS_DIR}/liberty/c35_3.3V/c35_CORELIB_TYP.lib

# optional, skipped if the file does not exist (innovus then estimates RC from the LEF)
set CAP_TABLE ""

# optional, layer map and cell GDS for streamOut in verify.tcl, the GDS export is
# skipped if the map file does not exist
set GDS_MAP_FILE ""
set GDS_CELL_FILES [list]

puts "Info: Completed script [info script]"
