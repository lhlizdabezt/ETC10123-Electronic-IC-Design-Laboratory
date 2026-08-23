# Synthesized mapped netlist versus ICC2 netlist Formality script.

set TOP spi_master
set SCRIPT_DIR  [file dirname [file normalize [info script]]]
set PROJECT_DIR [file normalize [file join $SCRIPT_DIR ../../..]]

set REF_NETLIST [file join $PROJECT_DIR syn output spi_master_mapped.v]
set IMP_NETLIST [file join $PROJECT_DIR PnR output spi_master_icc2.v]
set DB_FILE     [file join $PROJECT_DIR Lib db saed32rvt_tt1p05v25c.db]
set RPT_DIR     [file join $PROJECT_DIR Formal Post_PnR reports]
file mkdir $RPT_DIR

foreach required_file [list $REF_NETLIST $IMP_NETLIST $DB_FILE] {
    if {![file exists $required_file]} {
        puts stderr "ERROR: Required file not found: $required_file"
        exit 1
    }
}

set synopsys_auto_setup true

read_db -container r $DB_FILE
read_verilog -container r -libname WORK $REF_NETLIST
set_top r:/WORK/$TOP

read_db -container i $DB_FILE
read_verilog -container i -libname WORK $IMP_NETLIST
set_top i:/WORK/$TOP

match
verify

redirect -file [file join $RPT_DIR unmatched_points.rpt] {
    report_unmatched_points
}
redirect -file [file join $RPT_DIR failing_points.rpt] {
    report_failing_points
}
redirect -file [file join $RPT_DIR passing_points.rpt] {
    report_passing_points
}

puts "FORMAL_POST_PNR_COMPLETED"
exit
