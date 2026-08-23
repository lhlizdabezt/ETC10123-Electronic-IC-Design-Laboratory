proc need_env {name} {
    if {![info exists ::env($name)] || $::env($name) eq ""} {
        error "REQUIRED_ENV_MISSING=$name"
    }
    return $::env($name)
}

proc main {} {
    set RUN_DIR [need_env SPI_PG_PROBE_RUN_DIR]
    set DLIB [need_env SPI_PG_PROBE_DLIB]
    set REPORT_DIR [file join $RUN_DIR reports]

    if {![file exists $DLIB]} {
        error "PG_PROBE_DLIB_MISSING=$DLIB"
    }

    file mkdir $REPORT_DIR
    puts "===== BLOCK 054 PG PROBE ====="
    puts "PG_PROBE_RUN_DIR=$RUN_DIR"
    puts "PG_PROBE_DLIB=$DLIB"
    puts "PG_PROBE_MODE=READ_ONLY_NO_SAVE"

    open_lib $DLIB
    open_block spi_master
    link_block

    set cells [get_cells -hierarchical -quiet *]
    set ports [get_ports -quiet *]
    set clocks [get_clocks -quiet *]
    set terminals [get_terminals -quiet *]
    set unplaced [get_cells -hierarchical -quiet -filter "is_hierarchical == false && physical_status == unplaced"]

    set cell_count [sizeof_collection $cells]
    set port_count [sizeof_collection $ports]
    set clock_count [sizeof_collection $clocks]
    set terminal_count [sizeof_collection $terminals]
    set unplaced_count [sizeof_collection $unplaced]

    puts "PG_PROBE_CELL_COUNT=$cell_count"
    puts "PG_PROBE_PORT_COUNT=$port_count"
    puts "PG_PROBE_CLOCK_COUNT=$clock_count"
    puts "PG_PROBE_TERMINAL_COUNT=$terminal_count"
    puts "PG_PROBE_UNPLACED_CELLS=$unplaced_count"

    if {$cell_count != 87 || $port_count != 25 || $clock_count != 1} {
        error "PG_PROBE_FLOORPLAN_PREREQUISITE_BAD"
    }
    if {$terminal_count != 25 || $unplaced_count != 0} {
        error "PG_PROBE_PHYSICAL_PREREQUISITE_BAD"
    }

    set vdd_net [get_nets -quiet VDD]
    set vss_net [get_nets -quiet VSS]
    set dff_vdd [get_lib_pins -quiet */DFFARX1_RVT/VDD]
    set dff_vss [get_lib_pins -quiet */DFFARX1_RVT/VSS]
    set all_vdd [get_lib_pins -quiet */*/VDD]
    set all_vss [get_lib_pins -quiet */*/VSS]
    set via_defs [get_via_defs -quiet *]

    set vdd_net_count [sizeof_collection $vdd_net]
    set vss_net_count [sizeof_collection $vss_net]
    set dff_vdd_count [sizeof_collection $dff_vdd]
    set dff_vss_count [sizeof_collection $dff_vss]
    set all_vdd_count [sizeof_collection $all_vdd]
    set all_vss_count [sizeof_collection $all_vss]
    set via_def_count [sizeof_collection $via_defs]

    puts "PG_PROBE_EXISTING_VDD_NETS=$vdd_net_count"
    puts "PG_PROBE_EXISTING_VSS_NETS=$vss_net_count"
    puts "PG_PROBE_DFF_VDD_PINS=$dff_vdd_count"
    puts "PG_PROBE_DFF_VSS_PINS=$dff_vss_count"
    puts "PG_PROBE_ALL_LIB_VDD_PINS=$all_vdd_count"
    puts "PG_PROBE_ALL_LIB_VSS_PINS=$all_vss_count"
    puts "PG_PROBE_VIA_DEFS=$via_def_count"
    if {$via_def_count == 0} {
        puts "PG_PROBE_VIA_DEF_STATUS=EMPTY_BEFORE_PG"
    } else {
        puts "PG_PROBE_VIA_DEF_STATUS=PRESENT"
    }

    if {$dff_vdd_count < 1 || $dff_vss_count < 1} {
        error "PG_PROBE_DFF_PG_PINS_NOT_FOUND"
    }
    if {$all_vdd_count < 1 || $all_vss_count < 1} {
        error "PG_PROBE_LIBRARY_PG_PINS_NOT_FOUND"
    }
    redirect -file [file join $REPORT_DIR pg_command_help.rpt] {
        help *via*
        help get_via_defs
        help create_pg_ring_pattern
        help create_pg_mesh_pattern
        help create_pg_std_cell_conn_pattern
        help create_pg_via_master_rule
        help set_pg_strategy
        help set_pg_strategy_via_rule
        help compile_pg
        help create_pg_vias
        help check_pg_missing_vias
        help check_pg_drc
        help check_pg_connectivity
    }

    redirect -file [file join $REPORT_DIR pg_pin_inventory.rpt] {
        puts "DFF_VDD=[get_object_name $dff_vdd]"
        puts "DFF_VSS=[get_object_name $dff_vss]"
        puts "ALL_LIB_VDD_COUNT=$all_vdd_count"
        puts "ALL_LIB_VSS_COUNT=$all_vss_count"
        foreach_in_collection pin [add_to_collection $dff_vdd $dff_vss] {
            puts "PIN=[get_object_name $pin]"
            foreach attribute {direction port_type pg_type} {
                set rc [catch {get_attribute $pin $attribute} value]
                puts "ATTRIBUTE=$attribute RC=$rc VALUE=$value"
            }
        }
    }

    redirect -file [file join $REPORT_DIR layer_inventory.rpt] {
        foreach layer_name {M1 M2 M3 M4 M5 M6 M7 M8 M9} {
            set layer [get_layers -quiet $layer_name]
            puts "LAYER=$layer_name COUNT=[sizeof_collection $layer]"
            foreach attribute {routing_direction min_width pitch} {
                set rc [catch {get_attribute $layer $attribute} value]
                puts "ATTRIBUTE=$attribute RC=$rc VALUE=$value"
            }
        }
    }

    redirect -file [file join $REPORT_DIR via_inventory.rpt] {
        puts "VIA_DEF_COUNT=$via_def_count"
        puts "VIA_DEFS=[get_object_name $via_defs]"
        foreach pattern {*VIA12* *VIA23* *VIA34* *VIA45* *VIA56* *VIA67* *VIA78*} {
            set matched [get_via_defs -quiet $pattern]
            puts "PATTERN=$pattern COUNT=[sizeof_collection $matched]"
            puts "MATCHES=[get_object_name $matched]"
        }
    }

    redirect -file [file join $REPORT_DIR floorplan_snapshot.rpt] {
        report_design -summary
        report_utilization
        report_ignored_layers
    }

    puts "PG_PROBE_MUTATION=NONE"
    puts "PG_PROBE_SAVE_CALLED=NO"
    puts "BLOCK_054_PG_PROBE_PASS"
}

if {[catch {main} message options]} {
    puts stderr "BLOCK_054_PG_PROBE_FAIL=$message"
    if {[dict exists $options -errorinfo]} {
        puts stderr [dict get $options -errorinfo]
    }
    exit 1
}

exit 0
