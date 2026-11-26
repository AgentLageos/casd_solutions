# single typical corner, read by init_design in init_design.tcl
# the variables come from lay_setup.tcl (c35_ams.tcl and design.tcl)
create_library_set -name libs_typ -timing [list $LIB_TYP]

if {$CAP_TABLE ne "" && [file exists $CAP_TABLE]} {
  create_rc_corner -name rc_typ -cap_table $CAP_TABLE -T 25
} else {
  create_rc_corner -name rc_typ -T 25
}

create_delay_corner -name dc_typ -library_set libs_typ -rc_corner rc_typ
create_constraint_mode -name cm_func -sdc_files [list $SDC_FILE]
create_analysis_view -name view_typ -constraint_mode cm_func -delay_corner dc_typ

set_analysis_view -setup [list view_typ] -hold [list view_typ]
