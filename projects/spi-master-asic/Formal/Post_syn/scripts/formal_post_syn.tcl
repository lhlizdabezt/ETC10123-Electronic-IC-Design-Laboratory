# RTL versus synthesized-netlist Formality script.

set TOP spi_master
set SCRIPT_DIR  [file dirname [file normalize [info script]]]
set PROJECT_DIR [file normalize [file join $SCRIPT_DIR ../../..]]

set RTL_FILE [file join $PROJECT_DIR RTL spi_master.v]
set NETLIST  [file join $PROJECT_DIR syn output spi_master_mapped.v]
set DB_FILE  [file join $PROJECT_DIR Lib db saed32rvt_tt1p05v25c.db]
set SVF_FILE [file join $PROJECT_DIR syn output spi_master.svf]
set RPT_DIR  [file join $PROJECT_DIR Formal Post_syn reports]
file mkdir $RPT_DIR

foreach required_file [list $RTL_FILE $NETLIST $DB_FILE $SVF_FILE] {
    if {![file exists $required_file]} {
        puts stderr "ERROR: Required file not found: $required_file"
        exit 1
    }
}

set synopsys_auto_setup true
set_svf -append $SVF_FILE

read_verilog -container r -libname WORK $RTL_FILE
set_top r:/WORK/$TOP

read_db -container i $DB_FILE
read_verilog -container i -libname WORK $NETLIST
set_top i:/WORK/$TOP

# Teacher-aligned normal-operation proof. The course example fixes active-high
# reset low; this active-low design therefore fixes reset_n high.
set_constant r:/WORK/$TOP/reset_n 1
set_constant i:/WORK/$TOP/reset_n 1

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

puts "FORMAL_POST_SYN_COMPLETED"
exit
