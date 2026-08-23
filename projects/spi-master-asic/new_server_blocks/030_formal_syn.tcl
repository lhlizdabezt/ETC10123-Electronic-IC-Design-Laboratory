set TOP spi_master
set PROJECT_ROOT [file normalize [file join $::env(HOME) TH_TKVM_CLC SPI_Project_CLEAN]]
set RUN_DIR $::env(SPI_FORMAL_SYN_RUN_DIR)
set RTL_FILE [file join $PROJECT_ROOT RTL spi_master.v]
set LIB_FILE [file join $PROJECT_ROOT Lib db saed32rvt_tt1p05v25c.db]
set NETLIST $::env(SPI_SYN_NETLIST)
set SVF_FILE $::env(SPI_SYN_SVF)
set REPORT_DIR [file join $RUN_DIR reports]
set COMPLETE_MARKER [file join $RUN_DIR formal_syn_complete.txt]

file mkdir $REPORT_DIR

proc require_readable {label path} {
    if {$path eq "" || ![file readable $path]} {
        puts "${label}_NOT_READABLE=$path"
        exit 2
    }
    puts "${label}_OK=$path"
}

require_readable REFERENCE_RTL $RTL_FILE
require_readable IMPLEMENTATION_NETLIST $NETLIST
require_readable TARGET_LIBRARY $LIB_FILE
require_readable GUIDANCE_SVF $SVF_FILE

puts "FORMAL_REFERENCE=$RTL_FILE"
puts "FORMAL_IMPLEMENTATION=$NETLIST"
puts "FORMAL_SVF=$SVF_FILE"
puts "FORMAL_SCOPE=FULL_INPUT_SPACE_INCLUDING_RESET"

set synopsys_auto_setup true

set_svf $SVF_FILE

read_verilog -container r -libname WORK $RTL_FILE
set_top r:/WORK/$TOP

read_db -container i $LIB_FILE
read_verilog -container i -libname WORK $NETLIST
set_top i:/WORK/$TOP

match

redirect -file [file join $REPORT_DIR unmatched_points.rpt] {
    report_unmatched_points
}

set verify_ok [verify]

redirect -file [file join $REPORT_DIR failing_points.rpt] {
    report_failing_points
}
redirect -file [file join $REPORT_DIR passing_points.rpt] {
    report_passing_points
}

if {!$verify_ok} {
    puts "BLOCK_030_VERIFY_FAILED"
    exit 3
}

set summary_file [file join $REPORT_DIR verification_summary.rpt]
set summary_handle [open $summary_file w]
puts $summary_handle "FORMALITY_STAGE=RTL_TO_DC_MAPPED"
puts $summary_handle "VERIFY_RESULT=SUCCEEDED"
puts $summary_handle "SCOPE=FULL_INPUT_SPACE_INCLUDING_RESET"
puts $summary_handle "REFERENCE=$RTL_FILE"
puts $summary_handle "IMPLEMENTATION=$NETLIST"
puts $summary_handle "SVF=$SVF_FILE"
close $summary_handle

set marker_handle [open $COMPLETE_MARKER w]
puts $marker_handle "BLOCK_030_FORMALITY_SUCCEEDED"
puts $marker_handle "SUMMARY=$summary_file"
close $marker_handle

puts "FORMAL_SUMMARY=$summary_file"
puts "BLOCK_030_FORMALITY_SUCCEEDED"
exit 0
