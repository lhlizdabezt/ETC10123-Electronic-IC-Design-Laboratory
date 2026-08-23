set TOP spi_master
set OUT $::env(SPI_DV_OUT)
set DB $::env(SPI_DV_DB)
set DDC $::env(SPI_DV_DDC)
set NETLIST $::env(SPI_DV_NETLIST)

set_app_var target_library [list $DB]
set_app_var link_library [list * $DB]

set load_rc 1
if {[file readable $DDC]} {
    set load_rc [catch {read_ddc $DDC} load_msg]
    puts "READ_DDC_RC=$load_rc"
    puts "READ_DDC_MESSAGE=$load_msg"
}
if {$load_rc != 0 && [file readable $NETLIST]} {
    set load_rc [catch {read_verilog $NETLIST} load_msg]
    puts "READ_NETLIST_RC=$load_rc"
    puts "READ_NETLIST_MESSAGE=$load_msg"
}
if {$load_rc != 0} {
    error "NO_GATELEVEL_INPUT"
}

current_design $TOP
link
file mkdir [file join $OUT reports]

redirect -file [file join $OUT reports/designvision_reference.rpt] {
    report_reference -hierarchy
}
redirect -file [file join $OUT reports/designvision_area.rpt] {
    report_area -hierarchy
}
redirect -file [file join $OUT reports/designvision_qor.rpt] {
    report_qor
}

puts "DESIGNVISION_TOP=$TOP"
puts "DESIGNVISION_GATELEVEL_READY=1"
puts "GUI_MENU_1=Schematic -> New Schematic View"
puts "GUI_MENU_2=Schematic -> Expand -> All Hierarchy"
puts "GUI_MENU_3=View -> Zoom -> Fit"
puts "DO_NOT_USE=create_schematic"
puts "USE_GUI_MENU_FOR_SCHEMATIC=1"
