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
        error "MESH_MISSING_VIA_SUMMARY_NOT_FOUND"
    }
    foreach {full count} $matches {
        if {$count != 0} {
            error "MESH_MISSING_VIA_CHECK_FAILED=$full"
        }
    }
}

proc require_clean_pg_drc {text} {
    if {[regexp -nocase {Total number of errors found:[ \t]*([0-9]+)} $text full count]} {
        if {$count != 0} {
            error "MESH_PG_DRC_FAILED=$full"
        }
        return
    }
    if {[string first "No errors found." $text] < 0} {
        error "MESH_PG_DRC_CLEAN_SUMMARY_NOT_FOUND"
    }
}

proc floating_total {text} {
    set matches [regexp -all -inline -nocase {Number of floating [^:\r\n]+:[ \t]*([0-9]+)} $text]
    set total 0
    foreach {full count} $matches {
        incr total $count
    }
    return $total
}

proc main {} {
    set RUN_DIR [need_env SPI_PG_MESH_RUN_DIR]
    set DLIB [need_env SPI_PG_MESH_DLIB]
    set REPORT_DIR [file join $RUN_DIR reports]

    if {![file exists $DLIB]} {
        error "MESH_DLIB_MISSING=$DLIB"
    }

    file mkdir $REPORT_DIR
    puts "===== BLOCK 060 PG M5 M6 MESH ====="
    puts "MESH_RUN_DIR=$RUN_DIR"
    puts "MESH_DLIB=$DLIB"
    puts "MESH_SOURCE=BLOCK_058_M7_M8_RING_COPY"
    puts "MESH_SCOPE=M1_RAILS_M5_M6_MESH_M7_M8_RING_NO_MANUAL_STITCH"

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

    puts "MESH_INPUT_CELLS=[sizeof_collection $cells]"
    puts "MESH_INPUT_TOTAL_PORTS=$total_port_count"
    puts "MESH_INPUT_SIGNAL_PORTS=$signal_port_count"
    puts "MESH_INPUT_PG_PORTS=$pg_port_count"
    puts "MESH_INPUT_CLOCKS=[sizeof_collection $clocks]"
    puts "MESH_INPUT_UNPLACED=[sizeof_collection $unplaced]"

    if {[sizeof_collection $cells] != 87} {
        error "MESH_INPUT_CELL_COUNT_BAD"
    }
    if {$total_port_count != 27 || $signal_port_count != 25 || $pg_port_count != 2} {
        error "MESH_INPUT_PORT_CLASSIFICATION_BAD"
    }
    if {[sizeof_collection $clocks] != 1} {
        error "MESH_INPUT_CLOCK_COUNT_BAD"
    }
    if {[sizeof_collection $unplaced] != 0} {
        error "MESH_INPUT_HAS_UNPLACED_CELLS"
    }

    set vdd [get_nets -quiet VDD]
    set vss [get_nets -quiet VSS]
    if {[sizeof_collection $vdd] != 1 || [sizeof_collection $vss] != 1} {
        error "MESH_INPUT_POWER_NETS_BAD"
    }

    set initial_vdd_shapes [get_shapes -quiet -of_objects $vdd]
    set initial_vss_shapes [get_shapes -quiet -of_objects $vss]
    set initial_vdd_ring [filter_collection $initial_vdd_shapes "shape_use==ring"]
    set initial_vss_ring [filter_collection $initial_vss_shapes "shape_use==ring"]
    set initial_vdd_vias [get_vias -quiet -of_objects $vdd]
    set initial_vss_vias [get_vias -quiet -of_objects $vss]

    set initial_vdd_shape_count [sizeof_collection $initial_vdd_shapes]
    set initial_vss_shape_count [sizeof_collection $initial_vss_shapes]
    set initial_vdd_via_count [sizeof_collection $initial_vdd_vias]
    set initial_vss_via_count [sizeof_collection $initial_vss_vias]

    puts "MESH_INPUT_VDD_TOTAL_SHAPES=$initial_vdd_shape_count"
    puts "MESH_INPUT_VSS_TOTAL_SHAPES=$initial_vss_shape_count"
    puts "MESH_INPUT_VDD_RING_SHAPES=[sizeof_collection $initial_vdd_ring]"
    puts "MESH_INPUT_VSS_RING_SHAPES=[sizeof_collection $initial_vss_ring]"
    puts "MESH_INPUT_VDD_VIAS=$initial_vdd_via_count"
    puts "MESH_INPUT_VSS_VIAS=$initial_vss_via_count"

    if {$initial_vdd_shape_count != 12 || $initial_vss_shape_count != 11} {
        error "MESH_INPUT_TOTAL_SHAPE_COUNT_BAD"
    }
    if {[sizeof_collection $initial_vdd_ring] != 4 || [sizeof_collection $initial_vss_ring] != 4} {
        error "MESH_INPUT_RING_COUNT_BAD"
    }
    if {$initial_vdd_via_count != 4 || $initial_vss_via_count != 4} {
        error "MESH_INPUT_RING_VIA_COUNT_BAD"
    }

    set mesh_layers {}
    lappend mesh_layers {{vertical_layer: M6} {width: 0.4} {spacing: interleaving} {pitch: 10} {offset: 2}}
    lappend mesh_layers {{horizontal_layer: M5} {width: 0.4} {spacing: interleaving} {pitch: 10} {offset: 2}}
    create_pg_mesh_pattern SPI_CORE_MESH -layers $mesh_layers

    set mesh_spec {{name: SPI_CORE_MESH} {nets: {VDD VSS}}}
    set mesh_extension {{stop: outermost_ring}}
    set_pg_strategy SPI_CORE_MESH_STRATEGY -core -pattern $mesh_spec -extension $mesh_extension
    compile_pg -strategies SPI_CORE_MESH_STRATEGY
    connect_pg_net -automatic

    set final_vdd_shapes [get_shapes -quiet -of_objects $vdd]
    set final_vss_shapes [get_shapes -quiet -of_objects $vss]
    set final_vdd_ring [filter_collection $final_vdd_shapes "shape_use==ring"]
    set final_vss_ring [filter_collection $final_vss_shapes "shape_use==ring"]
    set final_vdd_vias [get_vias -quiet -of_objects $vdd]
    set final_vss_vias [get_vias -quiet -of_objects $vss]

    set final_vdd_shape_count [sizeof_collection $final_vdd_shapes]
    set final_vss_shape_count [sizeof_collection $final_vss_shapes]
    set final_vdd_via_count [sizeof_collection $final_vdd_vias]
    set final_vss_via_count [sizeof_collection $final_vss_vias]
    set new_vdd_shape_count [expr {$final_vdd_shape_count - $initial_vdd_shape_count}]
    set new_vss_shape_count [expr {$final_vss_shape_count - $initial_vss_shape_count}]
    set new_vdd_via_count [expr {$final_vdd_via_count - $initial_vdd_via_count}]
    set new_vss_via_count [expr {$final_vss_via_count - $initial_vss_via_count}]

    puts "MESH_VDD_TOTAL_SHAPES=$final_vdd_shape_count"
    puts "MESH_VSS_TOTAL_SHAPES=$final_vss_shape_count"
    puts "MESH_VDD_NEW_SHAPES=$new_vdd_shape_count"
    puts "MESH_VSS_NEW_SHAPES=$new_vss_shape_count"
    puts "MESH_VDD_RING_SHAPES=[sizeof_collection $final_vdd_ring]"
    puts "MESH_VSS_RING_SHAPES=[sizeof_collection $final_vss_ring]"
    puts "MESH_VDD_TOTAL_VIAS=$final_vdd_via_count"
    puts "MESH_VSS_TOTAL_VIAS=$final_vss_via_count"
    puts "MESH_VDD_NEW_VIAS=$new_vdd_via_count"
    puts "MESH_VSS_NEW_VIAS=$new_vss_via_count"
    puts "MESH_MANUAL_PG_VIAS_CREATED=NO"
    puts "MESH_TOP_TERMINALS_CREATED=NO"

    if {$new_vdd_shape_count < 1 || $new_vss_shape_count < 1} {
        error "MESH_OUTPUT_SHAPES_MISSING"
    }
    if {[sizeof_collection $final_vdd_ring] != 4 || [sizeof_collection $final_vss_ring] != 4} {
        error "MESH_OUTPUT_RING_NOT_PRESERVED"
    }
    if {$new_vdd_via_count < 1 || $new_vss_via_count < 1} {
        error "MESH_DEFAULT_COMPILE_VIAS_MISSING"
    }

    set missing_report [file join $REPORT_DIR mesh_missing_vias.rpt]
    set drc_report [file join $REPORT_DIR mesh_pg_drc.rpt]
    set connectivity_report [file join $REPORT_DIR mesh_connectivity_scoped.rpt]

    redirect -tee -file $missing_report {
        check_pg_missing_vias
    }
    redirect -tee -file $drc_report {
        check_pg_drc -ignore_std_cells
    }
    redirect -file $connectivity_report {
        check_pg_connectivity -check_std_cell_pins all
    }
    redirect -file [file join $REPORT_DIR mesh_inventory.rpt] {
        puts "VDD_SHAPES=[get_object_name $final_vdd_shapes]"
        puts "VSS_SHAPES=[get_object_name $final_vss_shapes]"
        puts "VDD_RING=[get_object_name $final_vdd_ring]"
        puts "VSS_RING=[get_object_name $final_vss_ring]"
        puts "VDD_VIAS=[get_object_name $final_vdd_vias]"
        puts "VSS_VIAS=[get_object_name $final_vss_vias]"
        report_utilization
    }
    redirect -file [file join $REPORT_DIR mesh_legality.rpt] {
        check_legality -verbose
    }

    set missing_text [read_report $missing_report]
    set drc_text [read_report $drc_report]
    set connectivity_text [read_report $connectivity_report]

    require_zero_missing_vias $missing_text
    require_clean_pg_drc $drc_text

    puts "MESH_MISSING_VIAS=0"
    puts "MESH_PG_DRC=0"
    puts "MESH_SCOPED_FLOATING_TOTAL=[floating_total $connectivity_text]"
    puts "MESH_CONNECTIVITY_STATUS=SCOPED_PENDING_STITCHING_AND_TERMINALS"

    save_block
    save_lib -all
    puts "BLOCK_060_PG_MESH_PASS"
}

if {[catch {main} message options]} {
    puts stderr "BLOCK_060_PG_MESH_FAIL=$message"
    if {[dict exists $options -errorinfo]} {
        puts stderr [dict get $options -errorinfo]
    }
    exit 1
}

exit 0
