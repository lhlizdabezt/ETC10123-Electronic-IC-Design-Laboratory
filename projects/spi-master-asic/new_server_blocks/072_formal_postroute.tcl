set TOP spi_master

proc need_env {name} {
    if {![info exists ::env($name)] || $::env($name) eq ""} {
        puts stderr "REQUIRED_ENV_MISSING=$name"
        exit 2
    }
    return $::env($name)
}

proc require_readable {label path} {
    if {$path eq "" || ![file readable $path]} {
        puts stderr "${label}_NOT_READABLE=$path"
        exit 3
    }
    puts "${label}_OK=$path"
}

set RUN_DIR [need_env SPI_FORMAL_POSTROUTE_RUN_DIR]
set REF_NETLIST [need_env SPI_FORMAL_REFERENCE_NETLIST]
set IMP_NETLIST [need_env SPI_FORMAL_IMPLEMENTATION_NETLIST]
set LIB_FILE [need_env SPI_FORMAL_LIBRARY_DB]
set REPORT_DIR [file join $RUN_DIR reports]
set COMPLETE_MARKER [file join $RUN_DIR formal_postroute_complete.txt]

file mkdir $REPORT_DIR

require_readable REFERENCE_DC_NETLIST $REF_NETLIST
require_readable IMPLEMENTATION_POSTROUTE_NETLIST $IMP_NETLIST
require_readable TARGET_LIBRARY $LIB_FILE

puts "===== BLOCK 072 FORMAL POST ROUTE ====="
puts "FORMAL_REFERENCE=$REF_NETLIST"
puts "FORMAL_IMPLEMENTATION=$IMP_NETLIST"
puts "FORMALITY_STAGE=DC_MAPPED_TO_ICC2_POSTROUTE"
puts "FORMAL_SCOPE=LOGICAL_EQUIVALENCE_ALL_INPUT_SPACE"

set synopsys_auto_setup true

read_db -container r $LIB_FILE
read_verilog -container r -libname WORK $REF_NETLIST
set_top r:/WORK/$TOP

read_db -container i $LIB_FILE
read_verilog -container i -libname WORK $IMP_NETLIST
set_top i:/WORK/$TOP

match
set verify_ok [verify]

redirect -file [file join $REPORT_DIR unmatched_points.rpt] {
    report_unmatched_points
}
redirect -file [file join $REPORT_DIR failing_points.rpt] {
    report_failing_points
}
redirect -file [file join $REPORT_DIR passing_points.rpt] {
    report_passing_points
}

if {!$verify_ok} {
    puts stderr "BLOCK_072_VERIFY_FAILED"
    exit 4
}

set summary_file [file join $REPORT_DIR verification_summary.rpt]
set summary_handle [open $summary_file w]
puts $summary_handle "FORMALITY_STAGE=DC_MAPPED_TO_ICC2_POSTROUTE"
puts $summary_handle "VERIFY_RESULT=SUCCEEDED"
puts $summary_handle "SCOPE=LOGICAL_EQUIVALENCE_ALL_INPUT_SPACE"
puts $summary_handle "REFERENCE=$REF_NETLIST"
puts $summary_handle "IMPLEMENTATION=$IMP_NETLIST"
puts $summary_handle "CHAIN_REFERENCE_RTL_EQUIVALENCE=BLOCK_031_FORMALITY_PASS"
puts $summary_handle "EXCLUDES=PHYSICAL_DRC_PG_SIGNOFF_EXTRACTED_LVS"
close $summary_handle

set marker_handle [open $COMPLETE_MARKER w]
puts $marker_handle "BLOCK_072_FORMAL_POSTROUTE_SUCCEEDED"
puts $marker_handle "SUMMARY=$summary_file"
close $marker_handle

puts "FORMAL_SUMMARY=$summary_file"
puts "FORMAL_SIGNOFF_SCOPE=LOGICAL_ONLY_NOT_EXTRACTED_LVS"
puts "BLOCK_072_FORMAL_POSTROUTE_SUCCEEDED"
exit 0
