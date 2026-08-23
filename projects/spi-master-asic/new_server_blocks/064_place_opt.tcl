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
        error "PLACE_MISSING_VIA_SUMMARY_NOT_FOUND"
    }
    foreach {full count} $matches {
        if {$count != 0} {
            error "PLACE_MISSING_VIA_CHECK_FAILED=$full"
        }
    }
}

proc require_clean_pg_drc {text} {
    if {[regexp -nocase {Total number of errors found:[ \t]*([0-9]+)} $text full count]} {
        if {$count != 0} {
            error "PLACE_PG_DRC_FAILED=$full"
        }
        return
    }
    if {[string first "No errors found." $text] < 0} {
        error "PLACE_PG_DRC_CLEAN_SUMMARY_NOT_FOUND"
    }
}

proc main {} {
    set RUN_DIR [need_env SPI_PLACE_RUN_DIR]
    set DLIB [need_env SPI_PLACE_DLIB]
    set REPORT_DIR [file join $RUN_DIR reports]

    if {![file exists $DLIB]} {
        error "PLACE_DLIB_MISSING=$DLIB"
    }

    file mkdir $REPORT_DIR
    puts "===== BLOCK 064 PLACE OPT ====="
    puts "PLACE_RUN_DIR=$RUN_DIR"
    puts "PLACE_DLIB=$DLIB"
    puts "PLACE_SOURCE=BLOCK_062_SCOPED_PG_COPY"
    puts "PLACE_SOURCE_PG_STATUS=SCOPED_FLOATING_PG_189"

    open_lib $DLIB
    open_block spi_master
    link_block

    set input_cells [get_cells -hierarchical -quiet *]
    set input_unplaced [get_cells -hierarchical -quiet -filter "is_hierarchical == false && physical_status == unplaced"]
    set clocks [get_clocks -quiet *]
    set vdd [get_nets -quiet VDD]
    set vss [get_nets -quiet VSS]
    set vdd_ring [filter_collection [get_shapes -quiet -of_objects $vdd] "shape_use==ring"]
    set vss_ring [filter_collection [get_shapes -quiet -of_objects $vss] "shape_use==ring"]
    set vdd_terminals [get_terminals -quiet -of_objects $vdd]
    set vss_terminals [get_terminals -quiet -of_objects $vss]

    puts "PLACE_INPUT_CELLS=[sizeof_collection $input_cells]"
    puts "PLACE_INPUT_UNPLACED=[sizeof_collection $input_unplaced]"
    puts "PLACE_INPUT_CLOCKS=[sizeof_collection $clocks]"
    puts "PLACE_INPUT_VDD_RING_SHAPES=[sizeof_collection $vdd_ring]"
    puts "PLACE_INPUT_VSS_RING_SHAPES=[sizeof_collection $vss_ring]"
    puts "PLACE_INPUT_VDD_TERMINALS=[sizeof_collection $vdd_terminals]"
    puts "PLACE_INPUT_VSS_TERMINALS=[sizeof_collection $vss_terminals]"

    if {[sizeof_collection $input_cells] != 87} {
        error "PLACE_INPUT_CELL_COUNT_BAD"
    }
    if {[sizeof_collection $input_unplaced] != 0} {
        error "PLACE_INPUT_HAS_UNPLACED_CELLS"
    }
    if {[sizeof_collection $clocks] != 1} {
        error "PLACE_INPUT_CLOCK_COUNT_BAD"
    }
    if {[sizeof_collection $vdd_ring] != 4 || [sizeof_collection $vss_ring] != 4} {
        error "PLACE_INPUT_RING_COUNT_BAD"
    }
    redirect -file [file join $REPORT_DIR pre_place_qor.rpt] {
        report_qor -summary
    }
    redirect -file [file join $REPORT_DIR pre_place_design.rpt] {
        report_design -summary
    }
    redirect -file [file join $REPORT_DIR pre_place_utilization.rpt] {
        report_utilization
    }
    redirect -file [file join $REPORT_DIR pre_place_check_design.rpt] {
        check_design -checks pre_placement_stage
    }
    redirect -file [file join $REPORT_DIR pre_place_high_fanout.rpt] {
        report_net_fanout -high_fanout
    }

    set tie_cells [get_lib_cells -quiet "*/TIE*"]
    if {[sizeof_collection $tie_cells] > 0} {
        set_lib_cell_purpose -include optimization $tie_cells
        set_dont_touch $tie_cells false
        set_app_options -name opt.tie_cell.max_fanout -value 8
    }
    catch {set_app_options -name opt.common.enable_rde -value true}
    set_app_options -name place.coarse.continue_on_missing_scandef -value true
    puts "PLACE_SCANDEF_POLICY=CONTINUE_WITHOUT_SCANDEF"

    puts "PLACE_OPT_START"
    place_opt
    puts "PLACE_OPT_COMMAND_DONE"

    set final_cells [get_cells -hierarchical -quiet *]
    set final_unplaced [get_cells -hierarchical -quiet -filter "is_hierarchical == false && physical_status == unplaced"]
    set final_vdd_ring [filter_collection [get_shapes -quiet -of_objects $vdd] "shape_use==ring"]
    set final_vss_ring [filter_collection [get_shapes -quiet -of_objects $vss] "shape_use==ring"]
    set final_vdd_terminals [get_terminals -quiet -of_objects $vdd]
    set final_vss_terminals [get_terminals -quiet -of_objects $vss]

    puts "PLACE_FINAL_CELLS=[sizeof_collection $final_cells]"
    puts "PLACE_FINAL_UNPLACED=[sizeof_collection $final_unplaced]"
    puts "PLACE_FINAL_VDD_RING_SHAPES=[sizeof_collection $final_vdd_ring]"
    puts "PLACE_FINAL_VSS_RING_SHAPES=[sizeof_collection $final_vss_ring]"
    puts "PLACE_FINAL_VDD_TERMINALS=[sizeof_collection $final_vdd_terminals]"
    puts "PLACE_FINAL_VSS_TERMINALS=[sizeof_collection $final_vss_terminals]"

    if {[sizeof_collection $final_cells] < 87} {
        error "PLACE_FINAL_CELL_COUNT_BAD"
    }
    if {[sizeof_collection $final_unplaced] != 0} {
        error "PLACE_FINAL_HAS_UNPLACED_CELLS"
    }
    if {[sizeof_collection $final_vdd_ring] != 4 || [sizeof_collection $final_vss_ring] != 4} {
        error "PLACE_FINAL_RING_NOT_PRESERVED"
    }
    set legality_report [file join $REPORT_DIR post_place_legality.rpt]
    redirect -file $legality_report {
        set legality_result [check_legality -verbose]
    }
    if {$legality_result != 1} {
        error "PLACE_LEGALITY_FAILED=$legality_result"
    }

    redirect -file [file join $REPORT_DIR post_place_qor.rpt] {
        report_qor -summary
    }
    redirect -file [file join $REPORT_DIR post_place_timing_max.rpt] {
        report_timing -delay_type max -max_paths 10 -nosplit
    }
    redirect -file [file join $REPORT_DIR post_place_constraints.rpt] {
        report_constraints -all_violators
    }
    redirect -file [file join $REPORT_DIR post_place_utilization.rpt] {
        report_utilization
    }
    redirect -file [file join $REPORT_DIR post_place_congestion.rpt] {
        report_congestion
    }

    set missing_report [file join $REPORT_DIR post_place_pg_missing_vias.rpt]
    set drc_report [file join $REPORT_DIR post_place_pg_drc.rpt]
    set connectivity_report [file join $REPORT_DIR post_place_pg_connectivity_scoped.rpt]

    redirect -file $missing_report {
        check_pg_missing_vias
    }
    redirect -file $drc_report {
        check_pg_drc -ignore_std_cells
    }
    redirect -file $connectivity_report {
        check_pg_connectivity -check_std_cell_pins all
    }

    require_zero_missing_vias [read_report $missing_report]
    require_clean_pg_drc [read_report $drc_report]
    set place_floating [floating_total [read_report $connectivity_report]]

    puts "PLACE_LEGALITY=1"
    puts "PLACE_PG_MISSING_VIAS=0"
    puts "PLACE_PG_DRC=0"
    puts "PLACE_PG_FLOATING_TOTAL=$place_floating"
    puts "PLACE_PG_CONNECTIVITY_STATUS=SCOPED_PENDING_NOT_SIGNOFF"

    save_block
    save_lib -all
    puts "BLOCK_064_PLACE_OPT_PASS"
}

if {[catch {main} message options]} {
    puts stderr "BLOCK_064_PLACE_OPT_FAIL=$message"
    if {[dict exists $options -errorinfo]} {
        puts stderr [dict get $options -errorinfo]
    }
    exit 1
}

exit 0
