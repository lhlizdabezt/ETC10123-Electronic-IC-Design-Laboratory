set TOP spi_master

if {[info exists ::SPI_FORMALITY_GUI_LOADED]} {
    puts "FORMALITY_GUI_ALREADY_LOADED=1"
    puts "RESTART_GUI_TO_RERUN=1"
    return
}

proc need_env_gui {name} {
    if {![info exists ::env($name)] || $::env($name) eq ""} {
        error "REQUIRED_ENV_MISSING=$name"
    }
    return $::env($name)
}

proc require_readable_gui {label path} {
    if {$path eq "" || ![file readable $path]} {
        error "${label}_NOT_READABLE=$path"
    }
    puts "${label}_OK=$path"
}

set RUN_DIR [need_env_gui SPI_FORMAL_GUI_RUN_DIR]
set REF_NETLIST [need_env_gui SPI_FORMAL_REFERENCE_NETLIST]
set IMP_NETLIST [need_env_gui SPI_FORMAL_IMPLEMENTATION_NETLIST]
set LIB_FILE [need_env_gui SPI_FORMAL_LIBRARY_DB]
set REPORT_DIR [file join $RUN_DIR reports]
set SUMMARY_FILE [file join $REPORT_DIR verification_summary_gui.rpt]
set COMPLETE_MARKER [file join $RUN_DIR formality_gui_complete.txt]

file mkdir $REPORT_DIR

require_readable_gui REFERENCE_DC_MAPPED_NETLIST $REF_NETLIST
require_readable_gui IMPLEMENTATION_ICC2_POSTROUTE_NETLIST $IMP_NETLIST
require_readable_gui TARGET_LIBRARY $LIB_FILE
set ::SPI_FORMALITY_GUI_LOADED 1

puts "===== BLOCK 076 FORMALITY POST-PNR GUI ====="
puts "FORMALITY_GUI_REFERENCE=$REF_NETLIST"
puts "FORMALITY_GUI_IMPLEMENTATION=$IMP_NETLIST"
puts "FORMALITY_GUI_LIBRARY=$LIB_FILE"
puts "FORMALITY_GUI_STAGE=DC_MAPPED_TO_ICC2_POSTROUTE"
puts "FORMALITY_GUI_SCOPE=LOGICAL_EQUIVALENCE_ALL_INPUT_SPACE"

set synopsys_auto_setup true

read_db -container r $LIB_FILE
read_verilog -container r -libname WORK $REF_NETLIST
set_top r:/WORK/$TOP
puts "GUI_REFERENCE_TOP_SET=r:/WORK/$TOP"

read_db -container i $LIB_FILE
read_verilog -container i -libname WORK $IMP_NETLIST
set_top i:/WORK/$TOP
puts "GUI_IMPLEMENTATION_TOP_SET=i:/WORK/$TOP"

puts "===== GUI MATCH COMPARE POINTS ====="
set match_ok [match]
puts "GUI_MATCH_RETURN=$match_ok"
if {!$match_ok} {
    puts stderr "BLOCK_076_FORMALITY_GUI_MATCH_FAILED"
    puts "GUI_REMAINS_OPEN_FOR_DEBUG=1"
    return
}

puts "===== GUI VERIFY DESIGNS ====="
set verify_ok [verify]
puts "GUI_VERIFY_RETURN=$verify_ok"

redirect -file [file join $REPORT_DIR unmatched_points_gui.rpt] {
    report_unmatched_points
}
redirect -file [file join $REPORT_DIR failing_points_gui.rpt] {
    report_failing_points
}
redirect -file [file join $REPORT_DIR passing_points_gui.rpt] {
    report_passing_points
}

set summary_handle [open $SUMMARY_FILE w]
puts $summary_handle "FORMALITY_STAGE=DC_MAPPED_TO_ICC2_POSTROUTE"
puts $summary_handle "MATCH_RESULT=COMPLETED"
puts $summary_handle "REFERENCE=$REF_NETLIST"
puts $summary_handle "IMPLEMENTATION=$IMP_NETLIST"
puts $summary_handle "SCOPE=LOGICAL_EQUIVALENCE_ALL_INPUT_SPACE"
puts $summary_handle "EXCLUDES=PHYSICAL_DRC_PG_SIGNOFF_EXTRACTED_LVS"

if {!$verify_ok} {
    puts $summary_handle "VERIFY_RESULT=FAILED"
    close $summary_handle
    puts stderr "GUI_VERIFY_RESULT=FAILED"
    puts stderr "BLOCK_076_FORMALITY_GUI_FAILED"
    puts "GUI_REMAINS_OPEN_FOR_DEBUG=1"
    return
}

puts $summary_handle "VERIFY_RESULT=SUCCEEDED"
close $summary_handle

set marker_handle [open $COMPLETE_MARKER w]
puts $marker_handle "BLOCK_076_FORMALITY_GUI_PASS"
puts $marker_handle "SUMMARY=$SUMMARY_FILE"
close $marker_handle

puts "GUI_MATCH_RESULT=COMPLETED"
puts "GUI_VERIFY_RESULT=SUCCEEDED"
puts "FORMALITY_GUI_REPORT_DIR=$REPORT_DIR"
puts "FORMALITY_GUI_SUMMARY=$SUMMARY_FILE"
puts "FORMALITY_GUI_SCOPE_NOTE=LOGICAL_ONLY_NOT_EXTRACTED_LVS"
puts "BLOCK_076_FORMALITY_GUI_PASS"
puts "GUI_SCREENSHOT_1=CLICK_4_MATCH"
puts "GUI_SCREENSHOT_2=CLICK_5_VERIFY"
puts "GUI_REMAINS_OPEN_FOR_SCREENSHOTS=1"
