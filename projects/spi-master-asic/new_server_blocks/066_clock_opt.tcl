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
        error "CTS_MISSING_VIA_SUMMARY_NOT_FOUND"
    }
    foreach {full count} $matches {
        if {$count != 0} {
            error "CTS_MISSING_VIA_CHECK_FAILED=$full"
        }
    }
}

proc require_clean_pg_drc {text} {
    if {[regexp -nocase {Total number of errors found:[ \t]*([0-9]+)} $text full count]} {
        if {$count != 0} {
            error "CTS_PG_DRC_FAILED=$full"
        }
        return
    }
    if {[string first "No errors found." $text] < 0} {
        error "CTS_PG_DRC_CLEAN_SUMMARY_NOT_FOUND"
    }
}

proc main {} {
    set RUN_DIR [need_env SPI_CTS_RUN_DIR]
    set DLIB [need_env SPI_CTS_DLIB]
    set REPORT_DIR [file join $RUN_DIR reports]
    set OUTPUT_DIR [file join $RUN_DIR output]

    if {![file exists $DLIB]} {
        error "CTS_DLIB_MISSING=$DLIB"
    }

    file mkdir $REPORT_DIR
    file mkdir $OUTPUT_DIR
    puts "===== BLOCK 066 CLOCK OPT ====="
    puts "CTS_RUN_DIR=$RUN_DIR"
    puts "CTS_DLIB=$DLIB"
    puts "CTS_SOURCE=BLOCK_064_PLACEMENT_COPY"
    puts "CTS_SOURCE_PG_STATUS=SCOPED_PENDING_NOT_SIGNOFF"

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

    set input_cell_count [sizeof_collection $input_cells]
    puts "CTS_INPUT_CELLS=$input_cell_count"
    puts "CTS_INPUT_UNPLACED=[sizeof_collection $input_unplaced]"
    puts "CTS_INPUT_CLOCKS=[sizeof_collection $clocks]"
    puts "CTS_INPUT_VDD_RING_SHAPES=[sizeof_collection $vdd_ring]"
    puts "CTS_INPUT_VSS_RING_SHAPES=[sizeof_collection $vss_ring]"

    if {$input_cell_count < 87} {
        error "CTS_INPUT_CELL_COUNT_BAD"
    }
    if {[sizeof_collection $input_unplaced] != 0} {
        error "CTS_INPUT_HAS_UNPLACED_CELLS"
    }
    if {[sizeof_collection $clocks] != 1} {
        error "CTS_INPUT_CLOCK_COUNT_BAD"
    }
    if {[sizeof_collection $vdd_ring] != 4 || [sizeof_collection $vss_ring] != 4} {
        error "CTS_INPUT_RING_COUNT_BAD"
    }

    redirect -file [file join $REPORT_DIR pre_cts_qor.rpt] {
        report_qor -summary
    }
    redirect -file [file join $REPORT_DIR pre_cts_clock_structure.rpt] {
        report_clock_qor -type structure
    }
    redirect -file [file join $REPORT_DIR pre_cts_check_clock_trees.rpt] {
        check_clock_trees
    }

    set_clock_tree_options -target_skew 0.05
    puts "CTS_TARGET_SKEW=0.05"

    set derive_file [file join $RUN_DIR cts_leq_set.tcl]
    if {[catch {derive_clock_cell_references -output $derive_file} derive_message]} {
        error "CTS_DERIVE_CLOCK_CELL_REFERENCES_FAILED=$derive_message"
    }
    puts "CTS_DERIVE_CLOCK_CELL_REFERENCES=PASS"

    set cts_cells [get_lib_cells -quiet "*/NBUFF*RVT */INVX*_RVT */CG* */AOINV*"]
    set cts_cell_count [sizeof_collection $cts_cells]
    puts "CTS_ALLOWED_LIB_CELLS=$cts_cell_count"
    if {$cts_cell_count == 0} {
        error "CTS_ALLOWED_LIB_CELL_SET_EMPTY"
    }

    set_dont_touch $cts_cells false
    set_lib_cell_purpose -exclude cts [get_lib_cells]
    set_lib_cell_purpose -include cts $cts_cells

    set clk_port [get_ports -quiet clk]
    if {[sizeof_collection $clk_port] != 1} {
        error "CTS_CLK_PORT_COUNT_BAD"
    }
    set_driving_cell -lib_cell NBUFFX16_RVT $clk_port

    create_routing_rule SPI_CLK_NDR -widths {M3 0.14 M4 0.14 M5 0.14 M6 0.14} -spacings {M3 0.14 M4 0.14 M5 0.14 M6 0.14}
    set_clock_routing_rules -rules SPI_CLK_NDR -min_routing_layer M3 -max_routing_layer M6

    set_clock_uncertainty 0.20 -setup [all_clocks]
    set_clock_uncertainty 0.05 -hold [all_clocks]
    set_max_transition 0.25 -clock_path [all_clocks]
    set_app_options -name place.coarse.continue_on_missing_scandef -value true
    set_app_options -name time.remove_clock_reconvergence_pessimism -value true
    set_app_options -name clock_opt.flow.enable_ccd -value true
    set_app_options -list {cts.compile.enable_global_route true}
    set_app_options -list {ccd.ignore_scan_reset_for_boundary_identification {false}}
    puts "CTS_CCD=ENABLED"

    redirect -file [file join $REPORT_DIR pre_cts_clock_settings.rpt] {
        report_clock_settings
    }
    redirect -file [file join $REPORT_DIR pre_cts_clock_routing_rules.rpt] {
        report_clock_routing_rules
    }

    puts "CTS_CLOCK_OPT_START"
    set clock_opt_result [clock_opt]
    puts "CTS_CLOCK_OPT_RETURN=$clock_opt_result"
    if {$clock_opt_result != 1} {
        error "CTS_CLOCK_OPT_RETURNED_FAILURE"
    }
    puts "CTS_CLOCK_OPT_COMMAND_DONE"

    set final_cells [get_cells -hierarchical -quiet *]
    set final_unplaced [get_cells -hierarchical -quiet -filter "is_hierarchical == false && physical_status == unplaced"]
    set final_vdd_ring [filter_collection [get_shapes -quiet -of_objects $vdd] "shape_use==ring"]
    set final_vss_ring [filter_collection [get_shapes -quiet -of_objects $vss] "shape_use==ring"]
    set final_cell_count [sizeof_collection $final_cells]
    set inserted_cells [expr {$final_cell_count - $input_cell_count}]

    puts "CTS_FINAL_CELLS=$final_cell_count"
    puts "CTS_INSERTED_CELLS=$inserted_cells"
    puts "CTS_FINAL_UNPLACED=[sizeof_collection $final_unplaced]"
    puts "CTS_FINAL_VDD_RING_SHAPES=[sizeof_collection $final_vdd_ring]"
    puts "CTS_FINAL_VSS_RING_SHAPES=[sizeof_collection $final_vss_ring]"

    if {$final_cell_count < $input_cell_count} {
        error "CTS_FINAL_CELL_COUNT_BAD"
    }
    if {[sizeof_collection $final_unplaced] != 0} {
        error "CTS_FINAL_HAS_UNPLACED_CELLS"
    }
    if {[sizeof_collection $final_vdd_ring] != 4 || [sizeof_collection $final_vss_ring] != 4} {
        error "CTS_FINAL_RING_NOT_PRESERVED"
    }

    set setup_paths [get_timing_paths -delay_type max -max_paths 1]
    set hold_paths [get_timing_paths -delay_type min -max_paths 1]
    if {[sizeof_collection $setup_paths] != 1 || [sizeof_collection $hold_paths] != 1} {
        error "CTS_TIMING_PATH_COLLECTION_BAD"
    }
    set setup_slack [format %.4f [get_attribute $setup_paths slack]]
    set hold_slack [format %.4f [get_attribute $hold_paths slack]]
    puts "CTS_SETUP_SLACK=$setup_slack"
    puts "CTS_HOLD_SLACK=$hold_slack"
    if {$setup_slack < 0.0} {
        error "CTS_SETUP_TIMING_NOT_MET=$setup_slack"
    }
    if {$hold_slack < 0.0} {
        error "CTS_HOLD_TIMING_NOT_MET=$hold_slack"
    }

    redirect -file [file join $REPORT_DIR post_cts_qor.rpt] {
        report_qor -summary
    }
    redirect -file [file join $REPORT_DIR post_cts_clock_structure.rpt] {
        report_clock_qor -type structure
    }
    redirect -file [file join $REPORT_DIR post_cts_clock_skew.rpt] {
        report_clocks -skew
    }
    redirect -file [file join $REPORT_DIR post_cts_clock_settings.rpt] {
        report_clock_settings
    }
    redirect -file [file join $REPORT_DIR post_cts_timing_setup.rpt] {
        report_timing -delay_type max -max_paths 10 -path_type full_clock_expanded -nosplit
    }
    redirect -file [file join $REPORT_DIR post_cts_timing_hold.rpt] {
        report_timing -delay_type min -max_paths 10 -path_type full_clock_expanded -nosplit
    }
    redirect -file [file join $REPORT_DIR post_cts_constraints.rpt] {
        report_constraints -all_violators
    }
    redirect -file [file join $REPORT_DIR post_cts_max_transition.rpt] {
        report_constraints -max_transition -all_violators -significant_digits 3 -verbose
    }
    redirect -file [file join $REPORT_DIR post_cts_check_clock_trees.rpt] {
        check_clock_trees
    }

    set legality_report [file join $REPORT_DIR post_cts_legality.rpt]
    redirect -file $legality_report {
        set legality_result [check_legality -verbose]
    }
    if {$legality_result != 1} {
        error "CTS_LEGALITY_FAILED=$legality_result"
    }
    redirect -file [file join $REPORT_DIR post_cts_congestion.rpt] {
        report_congestion
    }

    set missing_report [file join $REPORT_DIR post_cts_pg_missing_vias.rpt]
    set drc_report [file join $REPORT_DIR post_cts_pg_drc.rpt]
    set connectivity_report [file join $REPORT_DIR post_cts_pg_connectivity_scoped.rpt]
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
    set cts_floating [floating_total [read_report $connectivity_report]]

    write_def [file join $OUTPUT_DIR spi_master_cts.def]
    puts "CTS_LEGALITY=1"
    puts "CTS_PG_MISSING_VIAS=0"
    puts "CTS_PG_DRC=0"
    puts "CTS_PG_FLOATING_TOTAL=$cts_floating"
    puts "CTS_PG_CONNECTIVITY_STATUS=SCOPED_PENDING_NOT_SIGNOFF"

    save_block
    save_lib -all
    puts "BLOCK_066_CLOCK_OPT_PASS"
}

if {[catch {main} message options]} {
    puts stderr "BLOCK_066_CLOCK_OPT_FAIL=$message"
    if {[dict exists $options -errorinfo]} {
        puts stderr [dict get $options -errorinfo]
    }
    exit 1
}

exit 0
