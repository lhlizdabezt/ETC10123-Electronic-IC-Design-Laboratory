proc need_env {name} {
    if {![info exists ::env($name)] || $::env($name) eq ""} {
        error "REQUIRED_ENV_MISSING=$name"
    }
    return $::env($name)
}

proc read_report {path} {
    set handle [open $path r]
    set text [read $handle]
    close $handle
    return $text
}

proc require_clean_routes {text} {
    if {![regexp -nocase {Total number of open nets[ \t]*=[ \t]*([0-9]+)} $text full opens]} {
        error "EXPORT_OPEN_NET_SUMMARY_NOT_FOUND"
    }
    if {![regexp -nocase {Total number of DRCs[ \t]*=[ \t]*([0-9]+)} $text full drcs]} {
        error "EXPORT_ROUTE_DRC_SUMMARY_NOT_FOUND"
    }
    if {![regexp -nocase {Total number of antenna violations[ \t]*=[ \t]*([0-9]+)} $text full antenna]} {
        error "EXPORT_ANTENNA_SUMMARY_NOT_FOUND"
    }
    if {$opens != 0 || $drcs != 0 || $antenna != 0} {
        error "EXPORT_ROUTE_NOT_CLEAN=OPEN_${opens}_DRC_${drcs}_ANT_${antenna}"
    }
}

proc main {} {
    set RUN_DIR [need_env SPI_EXPORT_RUN_DIR]
    set DLIB [need_env SPI_EXPORT_DLIB]
    set GDS_MAP [need_env SPI_EXPORT_GDS_MAP]
    set REF_GDS [need_env SPI_EXPORT_REF_GDS]
    set ANTENNA_TCL [need_env SPI_EXPORT_ANTENNA_TCL]
    set OUTPUT_DIR [file join $RUN_DIR output]
    set REPORT_DIR [file join $RUN_DIR reports]

    foreach {label path} [list DLIB $DLIB GDS_MAP $GDS_MAP REF_GDS $REF_GDS ANTENNA_TCL $ANTENNA_TCL] {
        if {![file exists $path]} {
            error "EXPORT_${label}_MISSING=$path"
        }
    }

    file mkdir $OUTPUT_DIR
    file mkdir $REPORT_DIR
    puts "===== BLOCK 070 POST ROUTE EXPORT ====="
    puts "EXPORT_RUN_DIR=$RUN_DIR"
    puts "EXPORT_DLIB=$DLIB"
    puts "EXPORT_SOURCE=BLOCK_068_CLEAN_ROUTE_COPY"

    open_lib $DLIB
    open_block spi_master
    link_block
    source -echo $ANTENNA_TCL

    set route_report [file join $REPORT_DIR export_check_routes.rpt]
    redirect -file $route_report {
        check_routes
    }
    require_clean_routes [read_report $route_report]
    puts "EXPORT_ROUTE_OPEN_NETS=0"
    puts "EXPORT_ROUTE_DRC=0"
    puts "EXPORT_ROUTE_ANTENNA=0"

    set setup_paths [get_timing_paths -delay_type max -max_paths 1]
    set hold_paths [get_timing_paths -delay_type min -max_paths 1]
    if {[sizeof_collection $setup_paths] != 1 || [sizeof_collection $hold_paths] != 1} {
        error "EXPORT_TIMING_PATH_COLLECTION_BAD"
    }
    set setup_slack [format %.4f [get_attribute $setup_paths slack]]
    set hold_slack [format %.4f [get_attribute $hold_paths slack]]
    puts "EXPORT_SETUP_SLACK=$setup_slack"
    puts "EXPORT_HOLD_SLACK=$hold_slack"
    if {$setup_slack < 0.0 || $hold_slack < 0.0} {
        error "EXPORT_TIMING_NOT_CLEAN"
    }

    redirect -file [file join $REPORT_DIR export_qor.rpt] {
        report_qor -summary
    }
    redirect -file [file join $REPORT_DIR export_timing_setup.rpt] {
        report_timing -delay_type max -max_paths 20 -path_type full_clock_expanded -nosplit
    }
    redirect -file [file join $REPORT_DIR export_timing_hold.rpt] {
        report_timing -delay_type min -max_paths 20 -path_type full_clock_expanded -nosplit
    }

    set NETLIST_OUT [file join $OUTPUT_DIR spi_master_postroute.v]
    set SDF_OUT [file join $OUTPUT_DIR spi_master_postroute.sdf]
    set SDC_OUT [file join $OUTPUT_DIR spi_master_postroute.sdc]
    set SPEF_OUT [file join $OUTPUT_DIR spi_master_postroute.spef]
    set DEF_OUT [file join $OUTPUT_DIR spi_master_postroute.def]
    set GDS_OUT [file join $OUTPUT_DIR spi_master_postroute.gds]

    write_verilog $NETLIST_OUT -exclude {all_physical_cells analog_pg corner_cells cover_cells diode_cells empty_modules end_cap_cells physical_only_cells filler_cells pg_objects well_tap_cells leaf_module_declarations}
    puts "EXPORT_NETLIST_DONE=$NETLIST_OUT"
    write_sdf $SDF_OUT
    puts "EXPORT_SDF_DONE=$SDF_OUT"
    write_sdc -nosplit -output $SDC_OUT
    puts "EXPORT_SDC_DONE=$SDC_OUT"
    write_parasitics -output $SPEF_OUT -no_name_mapping -hierarchical -rde_corr -format spef
    set SPEF_FILES [lsort [glob -nocomplain "${SPEF_OUT}*"]]
    if {[llength $SPEF_FILES] == 0} {
        error "EXPORT_SPEF_MISSING=${SPEF_OUT}*"
    }
    foreach path $SPEF_FILES {
        if {![file exists $path] || [file size $path] == 0} {
            error "EXPORT_OUTPUT_EMPTY=$path"
        }
        puts "EXPORT_SPEF_FILE=$path"
    }
    puts "EXPORT_SPEF_COUNT=[llength $SPEF_FILES]"
    write_def $DEF_OUT
    puts "EXPORT_DEF_DONE=$DEF_OUT"

    set_app_options -name file.gds.contact_prefix -value "spi_master_"
    write_gds -long_names -design spi_master -layer_map $GDS_MAP -merge_files [list $REF_GDS] $GDS_OUT
    puts "EXPORT_GDS_DONE=$GDS_OUT"

    foreach path [list $NETLIST_OUT $SDF_OUT $SDC_OUT $DEF_OUT $GDS_OUT] {
        if {![file exists $path] || [file size $path] == 0} {
            error "EXPORT_OUTPUT_EMPTY=$path"
        }
    }

    puts "EXPORT_PG_STATUS=SCOPED_PENDING_NOT_SIGNOFF"
    puts "EXPORT_LVS_STATUS=SCOPED_INTERNAL_NOT_EXTRACTED_LVS"
    puts "BLOCK_070_POSTROUTE_EXPORT_PASS"
}

if {[catch {main} message options]} {
    puts stderr "BLOCK_070_POSTROUTE_EXPORT_FAIL=$message"
    if {[dict exists $options -errorinfo]} {
        puts stderr [dict get $options -errorinfo]
    }
    exit 1
}

exit 0
