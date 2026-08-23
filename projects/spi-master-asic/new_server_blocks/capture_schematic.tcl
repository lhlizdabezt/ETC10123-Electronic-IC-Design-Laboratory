set TOP spi_master
set OUT $::env(SPI_CAPTURE_DIR)
set POSTROUTE_NETLIST $::env(SPI_POSTROUTE_NETLIST)
set DDC $::env(SPI_SYN_DDC)
set NETLIST $::env(SPI_SYN_NETLIST)
set DB $::env(SPI_TECH_DB)

set_app_var target_library [list $DB]
set_app_var link_library [list * $DB]

set load_rc 1
if {[file exists $POSTROUTE_NETLIST]} {
    set load_rc [catch {read_verilog $POSTROUTE_NETLIST} load_msg]
    puts "POSTROUTE_NETLIST_RC=$load_rc"
    puts "POSTROUTE_NETLIST_MESSAGE=$load_msg"
}
if {$load_rc != 0 && [file exists $DDC]} {
    set load_rc [catch {read_ddc $DDC} load_msg]
    puts "SYNTH_DDC_RC=$load_rc"
    puts "SYNTH_DDC_MESSAGE=$load_msg"
}
if {$load_rc != 0 && [file exists $NETLIST]} {
    read_verilog $NETLIST
    set load_rc 0
}
if {$load_rc != 0} {error "NO_GATELEVEL_INPUT"}

current_design $TOP
link

redirect -file [file join $OUT reports gate_cell_reference.rpt] {
    report_reference -hierarchy
}
redirect -file [file join $OUT reports gate_qor.rpt] {
    report_qor
}
redirect -file [file join $OUT reports gate_area.rpt] {
    report_area -hierarchy
}
redirect -file [file join $OUT reports gate_timing_setup.rpt] {
    report_timing -delay_type max -max_paths 10 -path_type full
}
redirect -file [file join $OUT reports gate_timing_hold.rpt] {
    report_timing -delay_type min -max_paths 10 -path_type full
}

change_selection [get_designs $TOP]
gui_create_schematic
puts "GATE_LEVEL_SCHEMATIC_READY"
