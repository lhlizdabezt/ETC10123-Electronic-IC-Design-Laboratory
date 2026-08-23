proc need_env {name} {
    if {![info exists ::env($name)] || $::env($name) eq ""} {
        error "REQUIRED_ENV_MISSING=$name"
    }
    return $::env($name)
}

proc main {} {
    set RUN_DIR [need_env SPI_FLOORPLAN_RUN_DIR]
    set DLIB [need_env SPI_FLOORPLAN_DLIB]
    set REPORT_DIR [file join $RUN_DIR reports]

    if {![file exists $DLIB]} {
        error "FLOORPLAN_DLIB_MISSING=$DLIB"
    }

    file mkdir $REPORT_DIR
    puts "===== BLOCK 052 FLOORPLAN ====="
    puts "FLOORPLAN_RUN_DIR=$RUN_DIR"
    puts "FLOORPLAN_DLIB=$DLIB"
    puts "FLOORPLAN_SOURCE=BLOCK_050_PREFLIGHT_COPY"

    open_lib $DLIB
    open_block spi_master
    link_block

    set cells [get_cells -hierarchical -quiet *]
    set ports [get_ports -quiet *]
    set clocks [get_clocks -quiet *]
    set cell_count [sizeof_collection $cells]
    set port_count [sizeof_collection $ports]
    set clock_count [sizeof_collection $clocks]

    if {$cell_count != 87} {
        error "FLOORPLAN_INPUT_CELL_COUNT_BAD=$cell_count"
    }
    if {$port_count != 25} {
        error "FLOORPLAN_INPUT_PORT_COUNT_BAD=$port_count"
    }
    if {$clock_count != 1} {
        error "FLOORPLAN_INPUT_CLOCK_COUNT_BAD=$clock_count"
    }

    set horizontal_layers [get_layers -quiet {M1 M3 M5 M7 M9}]
    set vertical_layers [get_layers -quiet {M2 M4 M6 M8}]
    set unit_site [get_site_defs -quiet unit]

    if {[sizeof_collection $horizontal_layers] != 5} {
        error "HORIZONTAL_LAYER_SET_INCOMPLETE"
    }
    if {[sizeof_collection $vertical_layers] != 4} {
        error "VERTICAL_LAYER_SET_INCOMPLETE"
    }
    if {[sizeof_collection $unit_site] != 1} {
        error "UNIT_SITE_NOT_FOUND"
    }

    set_attribute $horizontal_layers routing_direction horizontal
    set_attribute $vertical_layers routing_direction vertical
    set_ignored_layers -min_routing_layer M1 -max_routing_layer M9
    set_attribute $unit_site symmetry Y
    set_attribute $unit_site is_default true
    set_parasitic_parameters -late_spec maxTLU -early_spec minTLU

    initialize_floorplan -core_utilization 0.60 -core_offset {5}
    create_placement -floorplan
    legalize_placement

    set_block_pin_constraints -self -allowed_layers {M3 M4 M5 M6} -pin_spacing_distance 2
    place_pins -self

    set unplaced_cells [get_cells -hierarchical -quiet -filter "is_hierarchical == false && physical_status == unplaced"]
    set terminals [get_terminals -quiet *]
    set terminal_shapes [get_shapes -quiet -of_objects $terminals]
    set unplaced_count [sizeof_collection $unplaced_cells]
    set terminal_count [sizeof_collection $terminals]
    set terminal_shape_count [sizeof_collection $terminal_shapes]

    puts "FLOORPLAN_CURRENT_BLOCK=[get_object_name [current_block]]"
    puts "FLOORPLAN_CELL_COUNT=$cell_count"
    puts "FLOORPLAN_PORT_COUNT=$port_count"
    puts "FLOORPLAN_CLOCK_COUNT=$clock_count"
    puts "FLOORPLAN_UNPLACED_CELLS=$unplaced_count"
    puts "FLOORPLAN_TERMINALS=$terminal_count"
    puts "FLOORPLAN_TERMINAL_SHAPES=$terminal_shape_count"
    puts "FLOORPLAN_CORE_UTILIZATION_TARGET=0.60"
    puts "FLOORPLAN_CORE_OFFSET=5"
    puts "FLOORPLAN_PIN_LAYERS=M3_M4_M5_M6"
    puts "FLOORPLAN_PIN_SPACING=2"
    puts "FLOORPLAN_RC_ASSIGNMENT=LATE_MAX_EARLY_MIN"
    puts "FLOORPLAN_PG_CREATED=NO"

    if {$unplaced_count != 0} {
        error "FLOORPLAN_HAS_UNPLACED_CELLS=$unplaced_count"
    }
    if {$terminal_count != 25} {
        error "FLOORPLAN_TERMINAL_COUNT_BAD=$terminal_count"
    }
    if {$terminal_shape_count < 25} {
        error "FLOORPLAN_TERMINAL_SHAPES_BAD=$terminal_shape_count"
    }

    redirect -tee -file [file join $REPORT_DIR legality.rpt] {
        check_legality -verbose
    }
    redirect -tee -file [file join $REPORT_DIR utilization.rpt] {
        report_utilization
    }
    redirect -file [file join $REPORT_DIR design_summary.rpt] {
        report_design -summary
    }
    redirect -file [file join $REPORT_DIR ignored_layers.rpt] {
        report_ignored_layers
    }
    redirect -file [file join $REPORT_DIR ports.rpt] {
        report_ports -verbose
    }
    redirect -file [file join $REPORT_DIR timing_setup.rpt] {
        report_timing -delay_type max -max_paths 5
    }

    save_block
    save_lib -all
    puts "BLOCK_052_FLOORPLAN_PASS"
}

if {[catch {main} message options]} {
    puts stderr "BLOCK_052_FLOORPLAN_FAIL=$message"
    if {[dict exists $options -errorinfo]} {
        puts stderr [dict get $options -errorinfo]
    }
    exit 1
}

exit 0
