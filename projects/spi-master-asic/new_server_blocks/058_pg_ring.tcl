proc need_env {name} {
    if {![info exists ::env($name)] || $::env($name) eq ""} {
        error "REQUIRED_ENV_MISSING=$name"
    }
    return $::env($name)
}

proc read_report {path} {
    if {![file readable $path]} {
        error "REPORT_NOT_READABLE=$path"
    }
    set handle [open $path r]
    set text [read $handle]
    close $handle
    return $text
}

proc require_zero_missing_vias {text} {
    set matches [regexp -all -inline -nocase {Number of missing vias:[ \t]*([0-9]+)} $text]
    if {[llength $matches] == 0} {
        error "RING_MISSING_VIA_SUMMARY_NOT_FOUND"
    }
    foreach {full count} $matches {
        if {$count != 0} {
            error "RING_MISSING_VIA_CHECK_FAILED=$full"
        }
    }
}

proc require_clean_pg_drc {text} {
    if {[regexp -nocase {Total number of errors found:[ \t]*([0-9]+)} $text full count]} {
        if {$count != 0} {
            error "RING_PG_DRC_FAILED=$full"
        }
        return
    }
    if {[string first "No errors found." $text] < 0} {
        error "RING_PG_DRC_CLEAN_SUMMARY_NOT_FOUND"
    }
}

proc main {} {
    set RUN_DIR [need_env SPI_PG_RING_RUN_DIR]
    set DLIB [need_env SPI_PG_RING_DLIB]
    set REPORT_DIR [file join $RUN_DIR reports]

    if {![file exists $DLIB]} {
        error "RING_DLIB_MISSING=$DLIB"
    }

    file mkdir $REPORT_DIR
    puts "===== BLOCK 058 PG M7 M8 RING ====="
    puts "RING_RUN_DIR=$RUN_DIR"
    puts "RING_DLIB=$DLIB"
    puts "RING_SOURCE=BLOCK_056_M1_RAILS_COPY"
    puts "RING_SCOPE=M1_RAILS_PLUS_M7_M8_RING_ONLY"

    open_lib $DLIB
    open_block spi_master
    link_block

    set cells [get_cells -hierarchical -quiet *]
    set ports [get_ports -quiet *]
    set pg_ports [get_ports -quiet {VDD VSS}]
    set clocks [get_clocks -quiet *]
    set unplaced [get_cells -hierarchical -quiet -filter "is_hierarchical == false && physical_status == unplaced"]

    set total_port_count [sizeof_collection $ports]
    set pg_port_count [sizeof_collection $pg_ports]
    set signal_port_count [expr {$total_port_count - $pg_port_count}]

    puts "RING_INPUT_CELLS=[sizeof_collection $cells]"
    puts "RING_INPUT_TOTAL_PORTS=$total_port_count"
    puts "RING_INPUT_SIGNAL_PORTS=$signal_port_count"
    puts "RING_INPUT_PG_PORTS=$pg_port_count"
    puts "RING_INPUT_CLOCKS=[sizeof_collection $clocks]"
    puts "RING_INPUT_UNPLACED=[sizeof_collection $unplaced]"

    if {[sizeof_collection $cells] != 87} {
        error "RING_INPUT_CELL_COUNT_BAD"
    }
    if {$total_port_count != 27 || $signal_port_count != 25 || $pg_port_count != 2} {
        error "RING_INPUT_PORT_CLASSIFICATION_BAD"
    }
    if {[sizeof_collection $clocks] != 1} {
        error "RING_INPUT_CLOCK_COUNT_BAD"
    }
    if {[sizeof_collection $unplaced] != 0} {
        error "RING_INPUT_HAS_UNPLACED_CELLS"
    }

    set vdd [get_nets -quiet VDD]
    set vss [get_nets -quiet VSS]
    if {[sizeof_collection $vdd] != 1 || [sizeof_collection $vss] != 1} {
        error "RING_INPUT_POWER_NETS_BAD"
    }

    set initial_vdd_shapes [get_shapes -quiet -of_objects $vdd]
    set initial_vss_shapes [get_shapes -quiet -of_objects $vss]
    set initial_vdd_ring [filter_collection $initial_vdd_shapes "shape_use==ring"]
    set initial_vss_ring [filter_collection $initial_vss_shapes "shape_use==ring"]
    set initial_vdd_vias [get_vias -quiet -of_objects $vdd]
    set initial_vss_vias [get_vias -quiet -of_objects $vss]

    set initial_vdd_shape_count [sizeof_collection $initial_vdd_shapes]
    set initial_vss_shape_count [sizeof_collection $initial_vss_shapes]

    puts "RING_INPUT_VDD_M1_RAIL_SHAPES=$initial_vdd_shape_count"
    puts "RING_INPUT_VSS_M1_RAIL_SHAPES=$initial_vss_shape_count"
    puts "RING_INPUT_VDD_RING_SHAPES=[sizeof_collection $initial_vdd_ring]"
    puts "RING_INPUT_VSS_RING_SHAPES=[sizeof_collection $initial_vss_ring]"
    puts "RING_INPUT_VDD_VIAS=[sizeof_collection $initial_vdd_vias]"
    puts "RING_INPUT_VSS_VIAS=[sizeof_collection $initial_vss_vias]"

    if {$initial_vdd_shape_count != 8 || $initial_vss_shape_count != 7} {
        error "RING_INPUT_M1_RAIL_COUNT_BAD"
    }
    if {[sizeof_collection $initial_vdd_ring] != 0 || [sizeof_collection $initial_vss_ring] != 0} {
        error "RING_INPUT_ALREADY_HAS_RING"
    }
    if {[sizeof_collection $initial_vdd_vias] != 0 || [sizeof_collection $initial_vss_vias] != 0} {
        error "RING_INPUT_UNEXPECTED_EXISTING_VIAS"
    }

    set ring_args {}
    lappend ring_args -horizontal_layer M7
    lappend ring_args -horizontal_width 1.0
    lappend ring_args -horizontal_spacing 0.5
    lappend ring_args -vertical_layer M8
    lappend ring_args -vertical_width 1.0
    lappend ring_args -vertical_spacing 0.5
    lappend ring_args -corner_bridge true
    eval create_pg_ring_pattern SPI_CORE_RING $ring_args

    set ring_spec {{name: SPI_CORE_RING} {nets: {VDD VSS}} {offset: {2 2}}}
    set_pg_strategy SPI_CORE_RING_STRATEGY -core -pattern $ring_spec
    compile_pg -strategies SPI_CORE_RING_STRATEGY
    connect_pg_net -automatic

    set final_vdd_shapes [get_shapes -quiet -of_objects $vdd]
    set final_vss_shapes [get_shapes -quiet -of_objects $vss]
    set final_vdd_ring [filter_collection $final_vdd_shapes "shape_use==ring"]
    set final_vss_ring [filter_collection $final_vss_shapes "shape_use==ring"]
    set final_vdd_vias [get_vias -quiet -of_objects $vdd]
    set final_vss_vias [get_vias -quiet -of_objects $vss]

    puts "RING_VDD_TOTAL_SHAPES=[sizeof_collection $final_vdd_shapes]"
    puts "RING_VSS_TOTAL_SHAPES=[sizeof_collection $final_vss_shapes]"
    puts "RING_VDD_RING_SHAPES=[sizeof_collection $final_vdd_ring]"
    puts "RING_VSS_RING_SHAPES=[sizeof_collection $final_vss_ring]"
    puts "RING_VDD_VIAS=[sizeof_collection $final_vdd_vias]"
    puts "RING_VSS_VIAS=[sizeof_collection $final_vss_vias]"
    puts "RING_MESH_CREATED=NO"
    puts "RING_EXTRA_STITCHING_CREATED=NO"
    puts "RING_TOP_TERMINALS_CREATED=NO"

    if {[sizeof_collection $final_vdd_ring] < 1 || [sizeof_collection $final_vss_ring] < 1} {
        error "RING_OUTPUT_RING_SHAPES_MISSING"
    }
    if {[sizeof_collection $final_vdd_shapes] <= $initial_vdd_shape_count} {
        error "RING_OUTPUT_VDD_SHAPES_NOT_ADDED"
    }
    if {[sizeof_collection $final_vss_shapes] <= $initial_vss_shape_count} {
        error "RING_OUTPUT_VSS_SHAPES_NOT_ADDED"
    }

    set missing_report [file join $REPORT_DIR ring_missing_vias.rpt]
    set drc_report [file join $REPORT_DIR ring_pg_drc.rpt]
    set connectivity_report [file join $REPORT_DIR ring_connectivity_scoped.rpt]

    redirect -tee -file $missing_report {
        check_pg_missing_vias
    }
    redirect -tee -file $drc_report {
        check_pg_drc -ignore_std_cells
    }
    redirect -file $connectivity_report {
        check_pg_connectivity -check_std_cell_pins all
    }
    redirect -file [file join $REPORT_DIR ring_inventory.rpt] {
        puts "VDD_SHAPES=[get_object_name $final_vdd_shapes]"
        puts "VSS_SHAPES=[get_object_name $final_vss_shapes]"
        puts "VDD_RING=[get_object_name $final_vdd_ring]"
        puts "VSS_RING=[get_object_name $final_vss_ring]"
        puts "VDD_VIAS=[get_object_name $final_vdd_vias]"
        puts "VSS_VIAS=[get_object_name $final_vss_vias]"
        report_utilization
    }
    redirect -file [file join $REPORT_DIR ring_legality.rpt] {
        check_legality -verbose
    }

    require_zero_missing_vias [read_report $missing_report]
    require_clean_pg_drc [read_report $drc_report]

    puts "RING_MISSING_VIAS=0"
    puts "RING_PG_DRC=0"
    puts "RING_CONNECTIVITY_STATUS=SCOPED_NOT_SIGNOFF_UNTIL_MESH"

    save_block
    save_lib -all
    puts "BLOCK_058_PG_RING_PASS"
}

if {[catch {main} message options]} {
    puts stderr "BLOCK_058_PG_RING_FAIL=$message"
    if {[dict exists $options -errorinfo]} {
        puts stderr [dict get $options -errorinfo]
    }
    exit 1
}

exit 0
