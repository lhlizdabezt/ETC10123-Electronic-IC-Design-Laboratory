set DLIB $::env(SPI_GUI_DLIB)
set OUT $::env(SPI_CAPTURE_DIR)
file mkdir [file join $OUT reports]

set open_rc [catch {open_lib $DLIB} open_msg]
puts "OPEN_LIB_RC=$open_rc"
puts "OPEN_LIB_MESSAGE=$open_msg"
if {$open_rc != 0} {exit 2}

puts "AVAILABLE_BLOCKS=[get_object_name [get_blocks -quiet *]]"
set block_rc [catch {open_block spi_master} block_msg]
puts "OPEN_BLOCK_RC=$block_rc"
puts "OPEN_BLOCK_MESSAGE=$block_msg"
if {$block_rc != 0} {exit 3}

link_block
puts "CURRENT_BLOCK=[get_object_name [current_block]]"
puts "POSTROUTE_CELL_COUNT=[sizeof_collection [get_cells -hierarchical -quiet *]]"
puts "POSTROUTE_PORT_COUNT=[sizeof_collection [get_ports -quiet *]]"

redirect -file [file join $OUT reports gui_qor.rpt] {
    report_qor -summary
}
redirect -file [file join $OUT reports gui_timing_setup.rpt] {
    report_timing -delay_type max -max_paths 10 -path_type full_clock_expanded -nosplit
}
redirect -file [file join $OUT reports gui_timing_hold.rpt] {
    report_timing -delay_type min -max_paths 10 -path_type full_clock_expanded -nosplit
}
redirect -file [file join $OUT reports gui_check_routes.rpt] {
    check_routes
}

puts "POSTROUTE_LAYOUT_READY"
