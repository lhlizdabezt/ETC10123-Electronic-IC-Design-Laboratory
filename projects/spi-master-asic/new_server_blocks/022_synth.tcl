set TOP spi_master
set PROJECT_ROOT [file normalize [file join $::env(HOME) TH_TKVM_CLC SPI_Project_CLEAN]]
set RUN_DIR $::env(SPI_SYN_RUN_DIR)
set RTL_FILE [file join $PROJECT_ROOT RTL spi_master.v]
set SDC_FILE [file join $PROJECT_ROOT cons dc.sdc]
set LIB_FILE [file join $PROJECT_ROOT Lib db saed32rvt_tt1p05v25c.db]
set OUT_DIR [file join $RUN_DIR output]
set REPORT_DIR [file join $RUN_DIR reports]
set WORK_DIR [file join $RUN_DIR work]

file mkdir $OUT_DIR
file mkdir $REPORT_DIR
file mkdir $WORK_DIR

foreach required [list $RTL_FILE $SDC_FILE $LIB_FILE] {
    if {![file exists $required]} {
        puts "SYNTH_REQUIRED_FILE_MISSING=$required"
        exit 2
    }
}

puts "SYNTH_PROJECT_ROOT=$PROJECT_ROOT"
puts "SYNTH_RUN_DIR=$RUN_DIR"
puts "SYNTH_LIBRARY=$LIB_FILE"

set_svf [file join $OUT_DIR ${TOP}.svf]
define_design_lib WORK -path $WORK_DIR

set_app_var search_path [concat [list [file dirname $RTL_FILE] [file dirname $SDC_FILE] [file dirname $LIB_FILE]] $search_path]
set_app_var target_library [list $LIB_FILE]
set_app_var link_library [list "*" $LIB_FILE]

analyze -format verilog $RTL_FILE
elaborate $TOP
current_design $TOP
link
uniquify

redirect -tee -file [file join $REPORT_DIR check_design_precompile.rpt] {
    check_design
}

source -echo -verbose $SDC_FILE

redirect -tee -file [file join $REPORT_DIR check_timing_precompile.rpt] {
    check_timing
}

set DATA_INPUTS [remove_from_collection [all_inputs] [get_ports {clk reset_n}]]
group_path -name INPUTS -from $DATA_INPUTS
group_path -name OUTPUTS -to [all_outputs]
group_path -name IN2OUT -from $DATA_INPUTS -to [all_outputs]

set_fix_multiple_port_nets -all -buffer_constants
compile_ultra -no_autoungroup
set_svf -off

redirect -tee -file [file join $REPORT_DIR check_design_postcompile.rpt] {
    check_design
}
redirect -tee -file [file join $REPORT_DIR check_timing_postcompile.rpt] {
    check_timing
}
redirect -tee -file [file join $REPORT_DIR area.rpt] {
    report_area -hierarchy
}
redirect -tee -file [file join $REPORT_DIR timing_setup.rpt] {
    report_timing -delay_type max -max_paths 20 -path_type full
}
redirect -tee -file [file join $REPORT_DIR timing_hold.rpt] {
    report_timing -delay_type min -max_paths 20 -path_type full
}
redirect -tee -file [file join $REPORT_DIR constraints.rpt] {
    report_constraint -all_violators
}
redirect -tee -file [file join $REPORT_DIR qor.rpt] {
    report_qor
}
redirect -tee -file [file join $REPORT_DIR power.rpt] {
    report_power
}
redirect -tee -file [file join $REPORT_DIR resources.rpt] {
    report_resources
}
redirect -tee -file [file join $REPORT_DIR references.rpt] {
    report_reference
}

change_names -rules verilog -hierarchy
set verilogout_no_tri true
set verilogout_equation false

write_file -format verilog -hierarchy -output [file join $OUT_DIR ${TOP}_mapped.v]
write_file -format ddc -hierarchy -output [file join $OUT_DIR ${TOP}_mapped.ddc]
write_sdc -nosplit [file join $OUT_DIR ${TOP}_mapped.sdc]
write_sdf -version 2.1 [file join $OUT_DIR ${TOP}_mapped.sdf]

puts "SYNTH_NETLIST=[file join $OUT_DIR ${TOP}_mapped.v]"
puts "SYNTH_DDC=[file join $OUT_DIR ${TOP}_mapped.ddc]"
puts "SYNTH_SDC=[file join $OUT_DIR ${TOP}_mapped.sdc]"
puts "SYNTH_SDF=[file join $OUT_DIR ${TOP}_mapped.sdf]"
puts "BLOCK_022_SYNTHESIS_COMPLETED"
exit 0
