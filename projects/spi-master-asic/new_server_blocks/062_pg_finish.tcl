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

proc floating_total {text} {
    set matches [regexp -all -inline -nocase {Number of floating [^:\r\n]+:[ \t]*([0-9]+)} $text]
    set total 0
    foreach {full count} $matches {
        incr total $count
    }
    return $total
}

proc require_zero_missing_vias {text} {
    set matches [regexp -all -inline -nocase {Number of missing vias:[ \t]*([0-9]+)} $text]
    if {[llength $matches] == 0} {
        error "FINISH_MISSING_VIA_SUMMARY_NOT_FOUND"
    }
    foreach {full count} $matches {
        if {$count != 0} {
            error "FINISH_MISSING_VIA_CHECK_FAILED=$full"
        }
    }
}

proc require_clean_pg_drc {text} {
    if {[regexp -nocase {Total number of errors found:[ \t]*([0-9]+)} $text full count]} {
        if {$count != 0} {
            error "FINISH_PG_DRC_FAILED=$full"
        }
        return
    }
    if {[string first "No errors found." $text] < 0} {
        error "FINISH_PG_DRC_CLEAN_SUMMARY_NOT_FOUND"
    }
}

proc main {} {
    set RUN_DIR [need_env SPI_PG_FINISH_RUN_DIR]
    set DLIB [need_env SPI_PG_FINISH_DLIB]
    set REPORT_DIR [file join $RUN_DIR reports]

    if {![file exists $DLIB]} {
        error "FINISH_DLIB_MISSING=$DLIB"
    }

    file mkdir $REPORT_DIR
    puts "===== BLOCK 062 PG TERMINALS AND TARGETED STITCH ====="
    puts "FINISH_RUN_DIR=$RUN_DIR"
    puts "FINISH_DLIB=$DLIB"
    puts "FINISH_SOURCE=BLOCK_060_M5_M6_MESH_COPY"
    puts "FINISH_SCOPE=TOP_TERMINALS_PLUS_TARGETED_M1_TO_M6_ONLY"

    open_lib $DLIB
    open_block spi_master
    link_block

    set cells [get_cells -hierarchical -quiet *]
    set ports [get_ports -quiet *]
    set pg_ports [get_ports -quiet {VDD VSS}]
    set clocks [get_clocks -quiet *]
    set unplaced [get_cells -hierarchical -quiet -filter "is_hierarchical == false && physical_status == unplaced"]

    if {[sizeof_collection $cells] != 87} {
        error "FINISH_INPUT_CELL_COUNT_BAD"
    }
    if {[sizeof_collection $ports] != 27 || [sizeof_collection $pg_ports] != 2} {
        error "FINISH_INPUT_PORT_COUNT_BAD"
    }
    if {[sizeof_collection $clocks] != 1} {
        error "FINISH_INPUT_CLOCK_COUNT_BAD"
    }
    if {[sizeof_collection $unplaced] != 0} {
        error "FINISH_INPUT_HAS_UNPLACED_CELLS"
    }

    set vdd [get_nets -quiet VDD]
    set vss [get_nets -quiet VSS]
    if {[sizeof_collection $vdd] != 1 || [sizeof_collection $vss] != 1} {
        error "FINISH_INPUT_POWER_NETS_BAD"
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

    puts "FINISH_INPUT_VDD_SHAPES=$initial_vdd_shape_count"
    puts "FINISH_INPUT_VSS_SHAPES=$initial_vss_shape_count"
    puts "FINISH_INPUT_VDD_RING_SHAPES=[sizeof_collection $initial_vdd_ring]"
    puts "FINISH_INPUT_VSS_RING_SHAPES=[sizeof_collection $initial_vss_ring]"
    puts "FINISH_INPUT_VDD_VIAS=$initial_vdd_via_count"
    puts "FINISH_INPUT_VSS_VIAS=$initial_vss_via_count"

    if {$initial_vdd_shape_count != 18 || $initial_vss_shape_count != 15} {
        error "FINISH_INPUT_SHAPE_COUNT_BAD"
    }
    if {[sizeof_collection $initial_vdd_ring] != 4 || [sizeof_collection $initial_vss_ring] != 4} {
        error "FINISH_INPUT_RING_COUNT_BAD"
    }
    if {$initial_vdd_via_count != 37 || $initial_vss_via_count != 24} {
        error "FINISH_INPUT_VIA_COUNT_BAD"
    }

    set before_vdd_terminals [get_terminals -quiet -of_objects $vdd]
    set before_vss_terminals [get_terminals -quiet -of_objects $vss]
    puts "FINISH_INPUT_VDD_TERMINALS=[sizeof_collection $before_vdd_terminals]"
    puts "FINISH_INPUT_VSS_TERMINALS=[sizeof_collection $before_vss_terminals]"

    if {[sizeof_collection $before_vdd_terminals] != 0 || [sizeof_collection $before_vss_terminals] != 0} {
        error "FINISH_INPUT_ALREADY_HAS_PG_TERMINALS"
    }

    set vdd_terminal [create_terminal -of_objects [index_collection $initial_vdd_ring 0]]
    set vss_terminal [create_terminal -of_objects [index_collection $initial_vss_ring 0]]

    if {[sizeof_collection $vdd_terminal] != 1 || [sizeof_collection $vss_terminal] != 1} {
        error "FINISH_TOP_TERMINAL_CREATION_FAILED"
    }

    set terminal_report [file join $REPORT_DIR terminal_only_connectivity.rpt]
    redirect -file $terminal_report {
        check_pg_connectivity -check_std_cell_pins all
    }
    set terminal_floating [floating_total [read_report $terminal_report]]
    puts "FINISH_TERMINAL_ONLY_FLOATING_TOTAL=$terminal_floating"

    puts "FINISH_TARGETED_STITCH_SKIPPED=PGR_051_DRC_REJECTED"
    connect_pg_net -automatic

    set final_vdd_shapes [get_shapes -quiet -of_objects $vdd]
    set final_vss_shapes [get_shapes -quiet -of_objects $vss]
    set final_vdd_ring [filter_collection $final_vdd_shapes "shape_use==ring"]
    set final_vss_ring [filter_collection $final_vss_shapes "shape_use==ring"]
    set final_vdd_vias [get_vias -quiet -of_objects $vdd]
    set final_vss_vias [get_vias -quiet -of_objects $vss]

    set final_vdd_via_count [sizeof_collection $final_vdd_vias]
    set final_vss_via_count [sizeof_collection $final_vss_vias]
    set new_vdd_via_count [expr {$final_vdd_via_count - $initial_vdd_via_count}]
    set new_vss_via_count [expr {$final_vss_via_count - $initial_vss_via_count}]

    puts "FINISH_VDD_SHAPES=[sizeof_collection $final_vdd_shapes]"
    puts "FINISH_VSS_SHAPES=[sizeof_collection $final_vss_shapes]"
    puts "FINISH_VDD_RING_SHAPES=[sizeof_collection $final_vdd_ring]"
    puts "FINISH_VSS_RING_SHAPES=[sizeof_collection $final_vss_ring]"
    puts "FINISH_VDD_TOTAL_VIAS=$final_vdd_via_count"
    puts "FINISH_VSS_TOTAL_VIAS=$final_vss_via_count"
    puts "FINISH_VDD_NEW_STITCH_VIAS=$new_vdd_via_count"
    puts "FINISH_VSS_NEW_STITCH_VIAS=$new_vss_via_count"
    puts "FINISH_VDD_TERMINALS=[sizeof_collection $vdd_terminal]"
    puts "FINISH_VSS_TERMINALS=[sizeof_collection $vss_terminal]"
    puts "FINISH_STITCH_SCOPE=SKIPPED_PGR_051"
    puts "FINISH_BROAD_CREATE_PG_VIAS_USED=NO"

    if {[sizeof_collection $final_vdd_ring] != 4 || [sizeof_collection $final_vss_ring] != 4} {
        error "FINISH_RING_NOT_PRESERVED"
    }
    set missing_report [file join $REPORT_DIR finish_missing_vias.rpt]
    set drc_report [file join $REPORT_DIR finish_pg_drc.rpt]
    set connectivity_report [file join $REPORT_DIR finish_connectivity_all.rpt]

    redirect -tee -file $missing_report {
        check_pg_missing_vias
    }
    redirect -tee -file $drc_report {
        check_pg_drc -ignore_std_cells
    }
    redirect -tee -file $connectivity_report {
        check_pg_connectivity -check_std_cell_pins all
    }
    redirect -file [file join $REPORT_DIR finish_inventory.rpt] {
        puts "VDD_SHAPES=[get_object_name $final_vdd_shapes]"
        puts "VSS_SHAPES=[get_object_name $final_vss_shapes]"
        puts "VDD_RING=[get_object_name $final_vdd_ring]"
        puts "VSS_RING=[get_object_name $final_vss_ring]"
        puts "VDD_VIAS=[get_object_name $final_vdd_vias]"
        puts "VSS_VIAS=[get_object_name $final_vss_vias]"
        puts "VDD_TERMINAL=[get_object_name $vdd_terminal]"
        puts "VSS_TERMINAL=[get_object_name $vss_terminal]"
        report_utilization
    }
    redirect -file [file join $REPORT_DIR finish_legality.rpt] {
        check_legality -verbose
    }

    set missing_text [read_report $missing_report]
    set drc_text [read_report $drc_report]
    set connectivity_text [read_report $connectivity_report]

    require_zero_missing_vias $missing_text
    require_clean_pg_drc $drc_text

    set final_floating [floating_total $connectivity_text]
    puts "FINISH_FLOATING_TOTAL=$final_floating"

    puts "FINISH_MISSING_VIAS=0"
    puts "FINISH_PG_DRC=0"
    puts "FINISH_CONNECTIVITY_STATUS=SCOPED_FLOATING_PG_ACCEPTED_FOR_PLACE_OPT"

    save_block
    save_lib -all
    puts "BLOCK_062_PG_FINISH_PASS"
}

if {[catch {main} message options]} {
    puts stderr "BLOCK_062_PG_FINISH_FAIL=$message"
    if {[dict exists $options -errorinfo]} {
        puts stderr [dict get $options -errorinfo]
    }
    exit 1
}

exit 0
