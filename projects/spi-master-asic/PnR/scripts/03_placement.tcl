# -----------------------------------------------------------------------------
# ICC2 placement stage for the SPI Master
# File: PnR/scripts/03_placement.tcl
#
# Prerequisite:
#   PnR/work/spi_master.dlib must contain the floorplanned and power-planned
#   block named spi_master.
# -----------------------------------------------------------------------------

set TOP         spi_master
set SCRIPT_DIR  [file dirname [file normalize [info script]]]
set PROJECT_DIR [file normalize [file join $SCRIPT_DIR ../..]]
set PNR_DIR     [file join $PROJECT_DIR PnR]
set DESIGN_LIB  [file join $PNR_DIR work ${TOP}.dlib]
set REPORT_DIR  [file join $PNR_DIR reports Placement]
set OK_MARKER   [file join $PNR_DIR work .placement_complete]
set BAD_MARKER  [file join $PNR_DIR work .placement_failed]

proc write_text_file {path content} {
    set fp [open $path w]
    puts $fp $content
    close $fp
}

proc run_placement {} {
    global TOP DESIGN_LIB REPORT_DIR OK_MARKER BAD_MARKER

    file mkdir $REPORT_DIR
    file delete -force $OK_MARKER $BAD_MARKER

    if {![file exists $DESIGN_LIB]} {
        error "Missing design library: $DESIGN_LIB"
    }

    puts "============================================================"
    puts "SPI MASTER PLACEMENT"
    puts "Design library : $DESIGN_LIB"
    puts "Report directory: $REPORT_DIR"
    puts "============================================================"

    open_lib $DESIGN_LIB
    open_block $TOP

    set active_block [current_block]
    if {$active_block eq ""} {
        error "No current design block after open_block $TOP"
    }

    set leaf_cells [get_cells -hierarchical -quiet \
        -filter "is_hierarchical == false"]
    set leaf_count [sizeof_collection $leaf_cells]
    if {$leaf_count == 0} {
        error "The current block contains no leaf cells"
    }

    set design_clocks [get_clocks -quiet *]
    set clock_count [sizeof_collection $design_clocks]
    if {$clock_count == 0} {
        error "No clock is defined; verify that the SDC was read before placement"
    }

    # Course Lab 3a pre-placement reports and checks.
    redirect -file [file join $REPORT_DIR pre_place_qor.rpt] {
        report_qor -summary
    }
    redirect -file [file join $REPORT_DIR ignored_layers.rpt] {
        report_ignored_layers
    }
    redirect -file [file join $REPORT_DIR design_summary.rpt] {
        report_design -summary
    }
    redirect -file [file join $REPORT_DIR utilization_pre_place.rpt] {
        report_utilization
    }
    redirect -file [file join $REPORT_DIR check_design_preplacement.rpt] {
        check_design -checks pre_placement_stage
    }
    redirect -file [file join $REPORT_DIR high_fanout_preplacement.rpt] {
        report_net_fanout -high_fanout
    }

    set tie_cells [get_lib_cells -quiet "*/TIE*"]
    if {[sizeof_collection $tie_cells] > 0} {
        set_lib_cell_purpose -include optimization $tie_cells
        set_dont_touch $tie_cells false
        set_app_options -name opt.tie_cell.max_fanout -value 8
    } else {
        puts "WARNING: No TIE cells matched */TIE*; continuing without a tie-cell override."
    }

    if {[catch {
        set_app_options -name opt.common.enable_rde -value true
    } rde_error]} {
        puts "WARNING: opt.common.enable_rde is unavailable: $rde_error"
    }

    puts "Starting place_opt..."
    place_opt

    set unplaced_cells [get_cells -hierarchical -quiet \
        -filter "is_hierarchical == false && physical_status == unplaced"]
    set unplaced_count [sizeof_collection $unplaced_cells]
    if {$unplaced_count != 0} {
        set names [get_object_name $unplaced_cells]
        write_text_file \
            [file join $REPORT_DIR unplaced_cells.rpt] \
            [join $names "\n"]
        error "Placement left $unplaced_count leaf cell(s) unplaced"
    }

    # Course Lab 3a post-placement reports.
    redirect -file [file join $REPORT_DIR check_legality.rpt] {
        check_legality -verbose
    }
    redirect -file [file join $REPORT_DIR report_qor.summary.rpt] {
        report_qor -summary
    }
    redirect -file [file join $REPORT_DIR report_timing.full.rpt] {
        report_timing \
            -nosplit \
            -transition_time \
            -capacitance \
            -input_pins \
            -nets \
            -derate \
            -delay_type max \
            -path_type full_clock_expanded \
            -voltage \
            -significant_digits 4 \
            -nworst 1 \
            -physical \
            -max_paths 100
    }
    redirect -file [file join $REPORT_DIR report_constraints.rpt] {
        report_constraints -all_violators
    }
    redirect -file [file join $REPORT_DIR report_utilization.rpt] {
        report_utilization
    }
    redirect -file [file join $REPORT_DIR report_congestion.rpt] {
        report_congestion
    }

    save_block
    save_lib -all

    set marker_text [join [list \
        "SPI MASTER PLACEMENT COMPLETED" \
        "block=$active_block" \
        "leaf_cells=$leaf_count" \
        "clocks=$clock_count" \
        "unplaced_cells=$unplaced_count" \
        "completed_at=[clock format [clock seconds] -format {%Y-%m-%dT%H:%M:%S%z}]" \
    ] "\n"]
    write_text_file $OK_MARKER $marker_text
    file delete -force $BAD_MARKER

    puts "============================================================"
    puts "SPI MASTER PLACEMENT COMPLETED"
    puts "Block saved    : $active_block"
    puts "Success marker : $OK_MARKER"
    puts "Reports        : $REPORT_DIR"
    puts "============================================================"
}

if {[catch {run_placement} placement_error]} {
    set failure_text $placement_error
    if {[info exists ::errorInfo]} {
        append failure_text "\n\n" $::errorInfo
    }
    catch {write_text_file $BAD_MARKER $failure_text}
    puts stderr "PLACEMENT_FATAL: $placement_error"
    if {[info exists ::errorInfo]} {
        puts stderr $::errorInfo
    }
    exit 1
}

exit 0
