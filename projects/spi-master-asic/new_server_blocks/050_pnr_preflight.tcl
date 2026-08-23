proc need_env {name} {
    if {![info exists ::env($name)] || $::env($name) eq ""} {
        error "REQUIRED_ENV_MISSING=$name"
    }
    return $::env($name)
}

proc need_path {label path} {
    if {![file exists $path]} {
        error "${label}_MISSING=$path"
    }
}

proc main {} {
    set TOP spi_master
    set RUN_DIR [need_env SPI_PNR_PREFLIGHT_RUN_DIR]
    set DLIB [need_env SPI_PNR_PREFLIGHT_DLIB]
    set REF_NDM [need_env SPI_REF_NDM]
    set NETLIST [need_env SPI_SYN_NETLIST]
    set SDC_FILE [need_env SPI_SYN_SDC]
    set LAYER_MAP [need_env SPI_LAYER_MAP]
    set TLU_MAX [need_env SPI_TLU_MAX]
    set TLU_MIN [need_env SPI_TLU_MIN]
    set REPORT_DIR [file join $RUN_DIR reports]

    set required_paths [list REF_NDM $REF_NDM]
    lappend required_paths NETLIST $NETLIST
    lappend required_paths SDC $SDC_FILE
    lappend required_paths LAYER_MAP $LAYER_MAP
    lappend required_paths TLU_MAX $TLU_MAX
    lappend required_paths TLU_MIN $TLU_MIN
    foreach {label path} $required_paths {
        need_path $label $path
    }

    file mkdir $REPORT_DIR
    puts "===== BLOCK 050 PNR PREFLIGHT ====="
    puts "PREFLIGHT_RUN_DIR=$RUN_DIR"
    puts "PREFLIGHT_DLIB=$DLIB"
    puts "PREFLIGHT_REF_NDM=$REF_NDM"
    puts "PREFLIGHT_NETLIST=$NETLIST"
    puts "PREFLIGHT_SDC=$SDC_FILE"
    puts "PREFLIGHT_TECH_MODE=REFERENCE_NDM_EMBEDDED"

    create_lib $DLIB -ref_libs [list $REF_NDM] -use_technology_lib $REF_NDM

    read_verilog -top $TOP $NETLIST
    link_block
    read_sdc $SDC_FILE

    read_parasitic_tech -layermap $LAYER_MAP -tlup $TLU_MAX -name maxTLU
    read_parasitic_tech -layermap $LAYER_MAP -tlup $TLU_MIN -name minTLU
    set_parasitic_parameters -late_spec maxTLU -early_spec minTLU

    set cells [get_cells -hierarchical -quiet *]
    set ports [get_ports -quiet *]
    set clocks [get_clocks -quiet *]
    set dff_ref [get_lib_cells -quiet */DFFARX1_RVT]
    set sites [get_site_defs -quiet *]

    set cell_count [sizeof_collection $cells]
    set port_count [sizeof_collection $ports]
    set clock_count [sizeof_collection $clocks]
    set dff_ref_count [sizeof_collection $dff_ref]
    set site_count [sizeof_collection $sites]

    set metal_count 0
    foreach layer_name {M1 M2 M3 M4 M5 M6 M7 M8 M9} {
        set layer [get_layers -quiet $layer_name]
        set layer_count [sizeof_collection $layer]
        puts "PREFLIGHT_LAYER_${layer_name}=$layer_count"
        if {$layer_count == 1} {
            incr metal_count
        }
    }

    puts "PREFLIGHT_CURRENT_LIB=[get_object_name [current_lib]]"
    puts "PREFLIGHT_CURRENT_BLOCK=[get_object_name [current_block]]"
    puts "PREFLIGHT_LEAF_CELLS=$cell_count"
    puts "PREFLIGHT_PORTS=$port_count"
    puts "PREFLIGHT_CLOCKS=$clock_count"
    puts "PREFLIGHT_DFF_REF=$dff_ref_count"
    puts "PREFLIGHT_SITE_DEFS=$site_count"
    puts "PREFLIGHT_METAL_LAYERS=$metal_count"

    if {$cell_count != 87} {
        error "UNEXPECTED_CELL_COUNT=$cell_count"
    }
    if {$port_count != 25} {
        error "UNEXPECTED_PORT_COUNT=$port_count"
    }
    if {$clock_count != 1} {
        error "UNEXPECTED_CLOCK_COUNT=$clock_count"
    }
    if {$dff_ref_count < 1} {
        error "DFF_REFERENCE_NOT_LINKED"
    }
    if {$site_count < 1} {
        error "SITE_DEFINITION_NOT_FOUND"
    }
    if {$metal_count != 9} {
        error "METAL_LAYER_COUNT_BAD=$metal_count"
    }

    redirect -tee -file [file join $REPORT_DIR design_summary.rpt] {
        report_design -summary
    }
    redirect -tee -file [file join $REPORT_DIR clocks.rpt] {
        report_clocks
    }
    redirect -file [file join $REPORT_DIR ports.rpt] {
        report_ports -verbose
    }
    redirect -tee -file [file join $REPORT_DIR parasitic_technology.rpt] {
        report_lib -parasitic_tech [current_lib]
    }
    redirect -file [file join $REPORT_DIR physical_inventory.rpt] {
        puts "LIBS=[get_object_name [get_libs -quiet *]]"
        puts "LAYERS=[get_object_name [get_layers -quiet *]]"
        puts "SITES=[get_object_name [get_site_defs -quiet *]]"
    }

    save_block
    save_lib -all
    puts "BLOCK_050_PNR_PREFLIGHT_PASS"
}

if {[catch {main} message options]} {
    puts stderr "BLOCK_050_PNR_PREFLIGHT_FAIL=$message"
    if {[dict exists $options -errorinfo]} {
        puts stderr [dict get $options -errorinfo]
    }
    exit 1
}

exit 0
