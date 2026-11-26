set DESIGN_NAME equation_bisection

# the RTL file list is shared with the simulation: sim/rtl.f, one path per line,
# relative to sim/, leaves first and the top module last
set RTL_SOURCE_FILES [list]
set rtl_f [open ../sim/rtl.f]
foreach line [split [read $rtl_f] "\n"] {
  set line [string trim $line]
  if {$line eq "" || [string match "//*" $line] || [string match "#*" $line]} {
    continue
  }
  lappend RTL_SOURCE_FILES [file normalize ../sim/$line]
}
close $rtl_f
