# -----------------------------------------------------------------------------
# Design Compiler synthesis script
# Project: 8-bit SPI Master
# -----------------------------------------------------------------------------

set TOP spi_master

set SCRIPT_DIR  [file dirname [file normalize [info script]]]
set PROJECT_DIR [file normalize [file join $SCRIPT_DIR ../..]]

set RTL_DIR     [file join $PROJECT_DIR RTL]
set CONS_DIR    [file join $PROJECT_DIR cons]
set LIB_DB_DIR  [file join $PROJECT_DIR Lib db]
set OUTPUT_DIR  [file join $PROJECT_DIR syn output]
set REPORT_DIR  [file join $PROJECT_DIR syn reports]
set WORK_DIR    [file join $PROJECT_DIR syn work]

file mkdir $OUTPUT_DIR
file mkdir $REPORT_DIR
file mkdir $WORK_DIR

set LIB_FILE [file join $LIB_DB_DIR saed32rvt_tt1p05v25c.db]
set RTL_FILE [file join $RTL_DIR spi_master.v]
set SDC_FILE [file join $CONS_DIR dc.sdc]

foreach required_file [list $LIB_FILE $RTL_FILE $SDC_FILE] {
    if {![file exists $required_file]} {
        puts stderr "ERROR: Required file not found: $required_file"
        exit 1
    }
}

set_svf [file join $OUTPUT_DIR ${TOP}.svf]
define_design_lib WORK -path $WORK_DIR

set_app_var search_path [concat \
    [list $RTL_DIR $CONS_DIR $LIB_DB_DIR] \
    $search_path]
set_app_var target_library [list $LIB_FILE]
set_app_var link_library   [list "*" $LIB_FILE]

analyze -format verilog $RTL_FILE
elaborate $TOP
current_design $TOP
link

redirect -file [file join $REPORT_DIR check_design_precompile.rpt] {
    check_design
}
redirect -file [file join $REPORT_DIR check_timing_precompile.rpt] {
    check_timing
}

source -echo -verbose $SDC_FILE

group_path -name INPUTS  -from [all_inputs]
group_path -name OUTPUTS -to [all_outputs]
group_path -name IN2OUT  -from [all_inputs] -to [all_outputs]

set_fix_multiple_port_nets -all -buffer_constants

# The course slide lists set_case_analysis_with_logic_constants. The installed
# O-2018.06 tool reported that command as unsupported, so it is omitted here.
compile_ultra -no_autoungroup
set_svf -off

redirect -file [file join $REPORT_DIR check_design_postcompile.rpt] {
    check_design
}
redirect -file [file join $REPORT_DIR check_timing_postcompile.rpt] {
    check_timing
}
redirect -file [file join $REPORT_DIR area.rpt] {
    report_area -hierarchy
}
redirect -file [file join $REPORT_DIR timing_setup.rpt] {
    report_timing -delay_type max -max_paths 20 -path_type full
}
redirect -file [file join $REPORT_DIR timing_hold.rpt] {
    report_timing -delay_type min -max_paths 20 -path_type full
}
redirect -file [file join $REPORT_DIR constraints.rpt] {
    report_constraint -all_violators
}
redirect -file [file join $REPORT_DIR qor.rpt] {
    report_qor
}
redirect -file [file join $REPORT_DIR power.rpt] {
    report_power
}
redirect -file [file join $REPORT_DIR resources.rpt] {
    report_resources
}
redirect -file [file join $REPORT_DIR references.rpt] {
    report_reference
}

set verilogout_no_tri true
set verilogout_equation false

write_file \
    -format verilog \
    -hierarchy \
    -output [file join $OUTPUT_DIR ${TOP}_mapped.v]

write_file \
    -format ddc \
    -hierarchy \
    -output [file join $OUTPUT_DIR ${TOP}_mapped.ddc]

write_sdc \
    -nosplit \
    [file join $OUTPUT_DIR ${TOP}_mapped.sdc]

# The course ICC2 flow reads cons/icc2.sdc.
write_sdc \
    -nosplit \
    [file join $CONS_DIR icc2.sdc]

write_sdf [file join $OUTPUT_DIR ${TOP}_mapped.sdf]

puts "============================================================"
puts "SPI MASTER SYNTHESIS COMPLETED"
puts "Netlist : [file join $OUTPUT_DIR ${TOP}_mapped.v]"
puts "Reports : $REPORT_DIR"
puts "============================================================"

exit
