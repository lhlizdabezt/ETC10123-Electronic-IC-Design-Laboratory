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
        error "RAILS_MISSING_VIA_SUMMARY_NOT_FOUND"
    }
    foreach {full count} $matches {
        if {$count != 0} {
            error "RAILS_MISSING_VIA_CHECK_FAILED=$full"
        }
    }
}

proc require_clean_pg_drc {text} {
    if {[regexp -nocase {Total number of errors found:[ \t]*([0-9]+)} $text full count]} {
        if {$count != 0} {
            error "RAILS_PG_DRC_FAILED=$full"
        }
        return
    }
    if {[string first "No errors found." $text] < 0} {
        error "RAILS_PG_DRC_CLEAN_SUMMARY_NOT_FOUND"
    }
}

proc main {} {
    set RUN_DIR [need_env SPI_PG_RAILS_RUN_DIR]
    set DLIB [need_env SPI_PG_RAILS_DLIB]
    set REPORT_DIR [file join $RUN_DIR reports]

    if {![file exists $DLIB]} {
        error "RAILS_DLIB_MISSING=$DLIB"
    }

    file mkdir $REPORT_DIR
    puts "===== BLOCK 056 PG M1 RAILS ====="
    puts "RAILS_RUN_DIR=$RUN_DIR"
    puts "RAILS_DLIB=$DLIB"
    puts "RAILS_SOURCE=FLOORPLAN_COPY"
    puts "RAILS_SCOPE=VDD_VSS_M1_STD_CELL_RAILS_ONLY"

    open_lib $DLIB
    open_block spi_master
    link_block

    set cells [get_cells -hierarchical -quiet *]
    set ports [get_ports -quiet *]
    set terminals [get_terminals -quiet *]
    set unplaced [get_cells -hierarchical -quiet -filter "is_hierarchical == false && physical_status == unplaced"]

    if {[sizeof_collection $cells] != 87} {
        error "RAILS_INPUT_CELL_COUNT_BAD"
    }
    if {[sizeof_collection $ports] != 25 || [sizeof_collection $terminals] != 25} {
        error "RAILS_INPUT_PIN_COUNT_BAD"
    }
    if {[sizeof_collection $unplaced] != 0} {
        error "RAILS_INPUT_HAS_UNPLACED_CELLS"
    }
    if {[sizeof_collection [get_nets -quiet {VDD VSS}]] != 0} {
        error "RAILS_INPUT_ALREADY_HAS_PG_NETS"
    }

    create_net -power VDD
    create_net -ground VSS
    connect_pg_net -automatic

    create_pg_std_cell_conn_pattern SPI_M1_RAIL_PATTERN -layers {M1}
    set_pg_strategy SPI_M1_RAIL_STRATEGY -core -pattern {{name: SPI_M1_RAIL_PATTERN} {nets: {VDD VSS}}}
    compile_pg -strategies SPI_M1_RAIL_STRATEGY
    connect_pg_net -automatic

    set vdd [get_nets -quiet VDD]
    set vss [get_nets -quiet VSS]
    set vdd_shapes [get_shapes -quiet -of_objects $vdd]
    set vss_shapes [get_shapes -quiet -of_objects $vss]
    set vdd_rails $vdd_shapes
    set vss_rails $vss_shapes
    set vdd_vias [get_vias -quiet -of_objects $vdd]
    set vss_vias [get_vias -quiet -of_objects $vss]

    set vdd_shape_count [sizeof_collection $vdd_shapes]
    set vss_shape_count [sizeof_collection $vss_shapes]
    set vdd_rail_count [sizeof_collection $vdd_rails]
    set vss_rail_count [sizeof_collection $vss_rails]
    set vdd_via_count [sizeof_collection $vdd_vias]
    set vss_via_count [sizeof_collection $vss_vias]

    puts "RAILS_VDD_NETS=[sizeof_collection $vdd]"
    puts "RAILS_VSS_NETS=[sizeof_collection $vss]"
    puts "RAILS_VDD_SHAPES=$vdd_shape_count"
    puts "RAILS_VSS_SHAPES=$vss_shape_count"
    puts "RAILS_VDD_M1_RAIL_SHAPES=$vdd_rail_count"
    puts "RAILS_VSS_M1_RAIL_SHAPES=$vss_rail_count"
    puts "RAILS_VDD_VIAS=$vdd_via_count"
    puts "RAILS_VSS_VIAS=$vss_via_count"
    puts "RAILS_RING_CREATED=NO"
    puts "RAILS_MESH_CREATED=NO"
    puts "RAILS_VIA_LADDER_CREATED=NO"

    if {[sizeof_collection $vdd] != 1 || [sizeof_collection $vss] != 1} {
        error "RAILS_PG_NET_CREATION_FAILED"
    }
    if {$vdd_rail_count < 1 || $vss_rail_count < 1} {
        error "RAILS_M1_SHAPES_MISSING"
    }

    set missing_report [file join $REPORT_DIR rails_missing_vias.rpt]
    set drc_report [file join $REPORT_DIR rails_pg_drc.rpt]
    set connectivity_report [file join $REPORT_DIR rails_connectivity_scoped.rpt]

    redirect -tee -file $missing_report {
        check_pg_missing_vias
    }
    redirect -tee -file $drc_report {
        check_pg_drc -ignore_std_cells
    }
    redirect -file $connectivity_report {
        check_pg_connectivity -check_std_cell_pins all
    }
    redirect -file [file join $REPORT_DIR rails_inventory.rpt] {
        puts "VDD_SHAPES=[get_object_name $vdd_shapes]"
        puts "VSS_SHAPES=[get_object_name $vss_shapes]"
        report_utilization
    }
    redirect -file [file join $REPORT_DIR rails_legality.rpt] {
        check_legality -verbose
    }

    require_zero_missing_vias [read_report $missing_report]
    require_clean_pg_drc [read_report $drc_report]

    puts "RAILS_MISSING_VIAS=0"
    puts "RAILS_PG_DRC=0"
    puts "RAILS_CONNECTIVITY_STATUS=SCOPED_NOT_SIGNOFF_UNTIL_MESH"

    save_block
    save_lib -all
    puts "BLOCK_056_PG_RAILS_PASS"
}

if {[catch {main} message options]} {
    puts stderr "BLOCK_056_PG_RAILS_FAIL=$message"
    if {[dict exists $options -errorinfo]} {
        puts stderr [dict get $options -errorinfo]
    }
    exit 1
}

exit 0
