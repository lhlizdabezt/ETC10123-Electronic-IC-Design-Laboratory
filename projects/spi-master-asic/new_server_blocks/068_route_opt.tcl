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
        error "ROUTE_MISSING_VIA_SUMMARY_NOT_FOUND"
    }
    foreach {full count} $matches {
        if {$count != 0} {
            error "ROUTE_MISSING_VIA_CHECK_FAILED=$full"
        }
    }
}

proc require_clean_pg_drc {text} {
    if {[regexp -nocase {Total number of errors found:[ \t]*([0-9]+)} $text full count]} {
        if {$count != 0} {
            error "ROUTE_PG_DRC_FAILED=$full"
        }
        return
    }
    if {[string first "No errors found." $text] < 0} {
        error "ROUTE_PG_DRC_CLEAN_SUMMARY_NOT_FOUND"
    }
}

proc route_summary {text} {
    if {![regexp -nocase {Total number of open nets[ \t]*=[ \t]*([0-9]+)} $text full open_count]} {
        error "ROUTE_OPEN_NET_SUMMARY_NOT_FOUND"
    }
    if {![regexp -nocase {Total number of DRCs[ \t]*=[ \t]*([0-9]+)} $text full drc_count]} {
        error "ROUTE_DRC_SUMMARY_NOT_FOUND"
    }
    if {[regexp -nocase {Total number of antenna violations[ \t]*=[ \t]*([0-9]+)} $text full antenna_count]} {
        return [list $open_count $drc_count $antenna_count]
    }
    return [list $open_count $drc_count -1]
}

proc main {} {
    set RUN_DIR [need_env SPI_ROUTE_RUN_DIR]
    set DLIB [need_env SPI_ROUTE_DLIB]
    set ANTENNA_TCL [need_env SPI_ROUTE_ANTENNA_TCL]
    set REPORT_DIR [file join $RUN_DIR reports]
    set OUTPUT_DIR [file join $RUN_DIR output]

    if {![file exists $DLIB]} {
        error "ROUTE_DLIB_MISSING=$DLIB"
    }
    if {![file readable $ANTENNA_TCL]} {
        error "ROUTE_ANTENNA_TCL_NOT_READABLE=$ANTENNA_TCL"
    }

    file mkdir $REPORT_DIR
    file mkdir $OUTPUT_DIR
    puts "===== BLOCK 068 ROUTE OPT ====="
    puts "ROUTE_RUN_DIR=$RUN_DIR"
    puts "ROUTE_DLIB=$DLIB"
    puts "ROUTE_SOURCE=BLOCK_066_CTS_COPY"
    puts "ROUTE_SOURCE_PG_STATUS=SCOPED_PENDING_NOT_SIGNOFF"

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

    puts "ROUTE_INPUT_CELLS=$input_cell_count"
    puts "ROUTE_INPUT_UNPLACED=[sizeof_collection $input_unplaced]"
    puts "ROUTE_INPUT_CLOCKS=[sizeof_collection $clocks]"
    puts "ROUTE_INPUT_VDD_RING_SHAPES=[sizeof_collection $vdd_ring]"
    puts "ROUTE_INPUT_VSS_RING_SHAPES=[sizeof_collection $vss_ring]"

    if {$input_cell_count < 87} {
        error "ROUTE_INPUT_CELL_COUNT_BAD"
    }
    if {[sizeof_collection $input_unplaced] != 0} {
        error "ROUTE_INPUT_HAS_UNPLACED_CELLS"
    }
    if {[sizeof_collection $clocks] != 1} {
        error "ROUTE_INPUT_CLOCK_COUNT_BAD"
    }
    if {[sizeof_collection $vdd_ring] != 4 || [sizeof_collection $vss_ring] != 4} {
        error "ROUTE_INPUT_RING_COUNT_BAD"
    }

    set input_setup_paths [get_timing_paths -delay_type max -max_paths 1]
    set input_hold_paths [get_timing_paths -delay_type min -max_paths 1]
    if {[sizeof_collection $input_setup_paths] != 1 || [sizeof_collection $input_hold_paths] != 1} {
        error "ROUTE_INPUT_TIMING_PATH_COLLECTION_BAD"
    }
    set input_setup_slack [format %.4f [get_attribute $input_setup_paths slack]]
    set input_hold_slack [format %.4f [get_attribute $input_hold_paths slack]]
    puts "ROUTE_INPUT_SETUP_SLACK=$input_setup_slack"
    puts "ROUTE_INPUT_HOLD_SLACK=$input_hold_slack"
    if {$input_setup_slack < 0.0 || $input_hold_slack < 0.0} {
        error "ROUTE_INPUT_TIMING_NOT_CLEAN"
    }

    redirect -file [file join $REPORT_DIR pre_route_check_design.rpt] {
        check_design -checks pre_route_stage
    }
    redirect -file [file join $REPORT_DIR pre_route_qor.rpt] {
        report_qor -summary
    }
    redirect -file [file join $REPORT_DIR pre_route_clock_latency.rpt] {
        compute_clock_latency -verbose
    }

    source -echo $ANTENNA_TCL
    puts "ROUTE_ANTENNA_RULES=LOADED"

    set_app_options -name place.coarse.continue_on_missing_scandef -value true
    set_app_options -name route.global.crosstalk_driven -value false
    set_app_options -name route.global.timing_driven -value true
    set_app_options -name route.global.effort_level -value high
    set_app_options -name route.global.timing_driven_effort_level -value high
    set_app_options -name route.track.crosstalk_driven -value true
    set_app_options -name route.track.timing_driven -value true
    set_app_options -name route.detail.antenna -value true
    set_app_options -name route.detail.antenna_fixing_preference -value use_diodes
    set_app_options -name route.detail.diode_libcell_names -value */ANTENNA_RVT
    set_app_options -name route.detail.timing_driven -value true
    set_app_options -name route.detail.save_after_iterations -value 2
    set_app_options -name route.detail.optimize_wire_via_effort_level -value high
    set_app_options -name route_opt.flow.enable_ccd -value true
    set_app_options -name route_opt.flow.enable_ccd_clock_drc_fixing -value auto
    set_app_options -name route_opt.flow.enable_clock_power_recovery -value false
    set_app_options -name time.si_enable_analysis -value true
    set_app_options -name time.enable_si_timing_windows -value true
    puts "ROUTE_OPTIONS_READY"

    puts "ROUTE_AUTO_START"
    route_auto
    puts "ROUTE_AUTO_COMMAND_DONE"

    puts "ROUTE_OPT_START"
    set route_opt_result [route_opt]
    puts "ROUTE_OPT_RETURN=$route_opt_result"
    if {$route_opt_result != 1} {
        error "ROUTE_OPT_RETURNED_FAILURE"
    }
    puts "ROUTE_OPT_COMMAND_DONE"

    set initial_route_report [file join $REPORT_DIR post_route_check_routes_initial.rpt]
    redirect -file $initial_route_report {
        check_routes
    }
    set initial_summary [route_summary [read_report $initial_route_report]]
    set initial_open [lindex $initial_summary 0]
    set initial_drc [lindex $initial_summary 1]
    set initial_antenna [lindex $initial_summary 2]
    puts "ROUTE_INITIAL_OPEN_NETS=$initial_open"
    puts "ROUTE_INITIAL_DRC=$initial_drc"
    puts "ROUTE_INITIAL_ANTENNA=$initial_antenna"

    set final_route_report [file join $REPORT_DIR post_route_check_routes_final.rpt]
    if {$initial_open != 0 || $initial_drc != 0 || $initial_antenna != 0} {
        puts "ROUTE_INCREMENTAL_REPAIR_START"
        route_detail -incremental true
        puts "ROUTE_INCREMENTAL_REPAIR_DONE"
        redirect -file $final_route_report {
            check_routes
        }
    } else {
        file copy -force $initial_route_report $final_route_report
        puts "ROUTE_INCREMENTAL_REPAIR_SKIPPED=CLEAN_INITIAL_ROUTE"
    }

    set final_summary [route_summary [read_report $final_route_report]]
    set final_open [lindex $final_summary 0]
    set final_drc [lindex $final_summary 1]
    set final_antenna [lindex $final_summary 2]
    puts "ROUTE_OPEN_NETS=$final_open"
    puts "ROUTE_DRC=$final_drc"
    puts "ROUTE_ANTENNA=$final_antenna"
    if {$final_open != 0} {
        error "ROUTE_OPEN_NETS_REMAIN=$final_open"
    }
    if {$final_drc != 0} {
        error "ROUTE_DRC_REMAINS=$final_drc"
    }
    if {$final_antenna != 0} {
        error "ROUTE_ANTENNA_NOT_CLEAN=$final_antenna"
    }

    connect_pg_net -automatic

    set final_cells [get_cells -hierarchical -quiet *]
    set final_unplaced [get_cells -hierarchical -quiet -filter "is_hierarchical == false && physical_status == unplaced"]
    set final_vdd_ring [filter_collection [get_shapes -quiet -of_objects $vdd] "shape_use==ring"]
    set final_vss_ring [filter_collection [get_shapes -quiet -of_objects $vss] "shape_use==ring"]
    set final_cell_count [sizeof_collection $final_cells]

    puts "ROUTE_FINAL_CELLS=$final_cell_count"
    puts "ROUTE_FINAL_UNPLACED=[sizeof_collection $final_unplaced]"
    puts "ROUTE_FINAL_VDD_RING_SHAPES=[sizeof_collection $final_vdd_ring]"
    puts "ROUTE_FINAL_VSS_RING_SHAPES=[sizeof_collection $final_vss_ring]"

    if {$final_cell_count < $input_cell_count} {
        error "ROUTE_FINAL_CELL_COUNT_BAD"
    }
    if {[sizeof_collection $final_unplaced] != 0} {
        error "ROUTE_FINAL_HAS_UNPLACED_CELLS"
    }
    if {[sizeof_collection $final_vdd_ring] != 4 || [sizeof_collection $final_vss_ring] != 4} {
        error "ROUTE_FINAL_RING_NOT_PRESERVED"
    }

    set setup_paths [get_timing_paths -delay_type max -max_paths 1]
    set hold_paths [get_timing_paths -delay_type min -max_paths 1]
    if {[sizeof_collection $setup_paths] != 1 || [sizeof_collection $hold_paths] != 1} {
        error "ROUTE_TIMING_PATH_COLLECTION_BAD"
    }
    set setup_slack [format %.4f [get_attribute $setup_paths slack]]
    set hold_slack [format %.4f [get_attribute $hold_paths slack]]
    puts "ROUTE_SETUP_SLACK=$setup_slack"
    puts "ROUTE_HOLD_SLACK=$hold_slack"
    if {$setup_slack < 0.0} {
        error "ROUTE_SETUP_TIMING_NOT_MET=$setup_slack"
    }
    if {$hold_slack < 0.0} {
        error "ROUTE_HOLD_TIMING_NOT_MET=$hold_slack"
    }

    redirect -file [file join $REPORT_DIR post_route_qor.rpt] {
        report_qor -summary
    }
    redirect -file [file join $REPORT_DIR post_route_timing_setup.rpt] {
        report_timing -delay_type max -max_paths 20 -path_type full_clock_expanded -nosplit
    }
    redirect -file [file join $REPORT_DIR post_route_timing_hold.rpt] {
        report_timing -delay_type min -max_paths 20 -path_type full_clock_expanded -nosplit
    }
    redirect -file [file join $REPORT_DIR post_route_constraints.rpt] {
        report_constraints -all_violators
    }
    redirect -file [file join $REPORT_DIR post_route_max_transition.rpt] {
        report_constraints -max_transition -all_violators -significant_digits 3 -verbose
    }
    redirect -file [file join $REPORT_DIR post_route_max_capacitance.rpt] {
        report_constraints -max_capacitance -all_violators -significant_digits 3 -verbose
    }
    redirect -file [file join $REPORT_DIR post_route_clock_structure.rpt] {
        report_clock_qor -type structure
    }
    redirect -file [file join $REPORT_DIR post_route_clock_skew.rpt] {
        report_clocks -skew
    }

    set legality_report [file join $REPORT_DIR post_route_legality.rpt]
    redirect -file $legality_report {
        set legality_result [check_legality -verbose]
    }
    if {$legality_result != 1} {
        error "ROUTE_LEGALITY_FAILED=$legality_result"
    }

    redirect -file [file join $REPORT_DIR post_route_internal_lvs_scoped.rpt] {
        check_lvs -nets [get_nets] -checks {short open} -check_child_cells true -report_floating_pins true -open_reporting detailed
    }

    set missing_report [file join $REPORT_DIR post_route_pg_missing_vias.rpt]
    set pg_drc_report [file join $REPORT_DIR post_route_pg_drc.rpt]
    set connectivity_report [file join $REPORT_DIR post_route_pg_connectivity_scoped.rpt]
    redirect -file $missing_report {
        check_pg_missing_vias
    }
    redirect -file $pg_drc_report {
        check_pg_drc -ignore_std_cells
    }
    redirect -file $connectivity_report {
        check_pg_connectivity -check_std_cell_pins all
    }

    require_zero_missing_vias [read_report $missing_report]
    require_clean_pg_drc [read_report $pg_drc_report]
    set route_floating [floating_total [read_report $connectivity_report]]

    write_def [file join $OUTPUT_DIR spi_master_route.def]
    puts "ROUTE_LEGALITY=1"
    puts "ROUTE_PG_MISSING_VIAS=0"
    puts "ROUTE_PG_DRC=0"
    puts "ROUTE_PG_FLOATING_TOTAL=$route_floating"
    puts "ROUTE_PG_CONNECTIVITY_STATUS=SCOPED_PENDING_NOT_SIGNOFF"
    puts "ROUTE_INTERNAL_LVS_STATUS=SCOPED_CHECK_NOT_EXTRACTED_LVS"

    save_block
    save_lib -all
    puts "BLOCK_068_ROUTE_OPT_PASS"
}

if {[catch {main} message options]} {
    puts stderr "BLOCK_068_ROUTE_OPT_FAIL=$message"
    if {[dict exists $options -errorinfo]} {
        puts stderr [dict get $options -errorinfo]
    }
    exit 1
}

exit 0
