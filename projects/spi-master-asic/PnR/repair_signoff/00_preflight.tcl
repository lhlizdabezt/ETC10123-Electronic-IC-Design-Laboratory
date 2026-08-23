set SCRIPT_DIR [file dirname [file normalize [info script]]]
set PNR_DIR [file dirname $SCRIPT_DIR]
set DLIB [file join $PNR_DIR work spi_master.dlib]
set FIX_DIR [file join $PNR_DIR repair_signoff]
set RUN_TAG [clock format [clock seconds] -format "%Y%m%d_%H%M%S"]
set REPORT_DIR [file join $FIX_DIR reports ${RUN_TAG}_preflight]
file mkdir $REPORT_DIR

proc capture {name command_text} {
    global REPORT_DIR
    set report_file [file join $REPORT_DIR ${name}.rpt]
    puts "===== BEGIN_$name ====="
    set rc [catch {
        redirect -tee -file $report_file $command_text
    } message options]
    puts "${name}_RC=$rc"
    if {$rc != 0} {
        puts "${name}_ERROR=$message"
    }
    puts "===== END_$name ====="
}

puts "BLOCK_00_PREFLIGHT_BEGIN"
set version_rc [catch {version} version_text]
puts "VERSION_RC=$version_rc"
puts "ICC2_VERSION=$version_text"
puts "DLIB=$DLIB"
puts "REPORT_DIR=$REPORT_DIR"

if {![file exists $DLIB]} {
    puts "BLOCK_00_DLIB_NOT_FOUND"
    exit 2
}

set open_lib_rc [catch {open_lib $DLIB} open_lib_message]
puts "OPEN_LIB_RC=$open_lib_rc"
if {$open_lib_rc != 0} {
    puts "OPEN_LIB_ERROR=$open_lib_message"
    exit 3
}

set opened 0
foreach candidate {spi_master_pgfix_trial spi_master} {
    set rc [catch {open_block $candidate} message]
    puts "OPEN_BLOCK_${candidate}_RC=$rc"
    if {$rc == 0} {
        set opened 1
        break
    }
    puts "OPEN_BLOCK_${candidate}_ERROR=$message"
}

if {!$opened} {
    puts "AVAILABLE_BLOCKS=[get_object_name [get_blocks -quiet *]]"
    puts "BLOCK_00_NO_USABLE_BLOCK"
    exit 4
}

puts "CURRENT_BLOCK=[get_object_name [current_block]]"
set link_rc [catch {link_block} link_message]
puts "LINK_BLOCK_RC=$link_rc"
if {$link_rc != 0} {
    puts "LINK_BLOCK_ERROR=$link_message"
}

capture help_create_pg_vias {help create_pg_vias}
capture help_create_pg_via_master_rule {help create_pg_via_master_rule}
capture help_set_pg_strategy_via_rule {help set_pg_strategy_via_rule}
capture help_compile_pg {help compile_pg}
capture help_create_terminal {help create_terminal}
capture help_write_sdc {help write_sdc}

capture routing_layers {
    puts "LAYERS=[get_object_name [get_layers -quiet *]]"
}
capture via_definitions {
    puts "VIA_DEFS=[get_object_name [get_via_defs -quiet *]]"
}
capture pg_shape_summary {
    foreach net_name {VDD VSS} {
        set net [get_nets -quiet $net_name]
        puts "NET=$net_name COUNT=[sizeof_collection $net]"
        if {[sizeof_collection $net] > 0} {
            set shapes [get_shapes -quiet -of_objects $net]
            set vias [get_vias -quiet -of_objects $net]
            puts "NET=$net_name SHAPES=[sizeof_collection $shapes] VIAS=[sizeof_collection $vias]"
        }
    }
}
capture qor {
    report_qor -summary
}
capture routes {
    check_routes
}
capture pg_missing_vias {
    check_pg_missing_vias
}
capture pg_drc {
    check_pg_drc -ignore_std_cells
}
capture pg_connectivity {
    check_pg_connectivity -check_std_cell_pins none
}
capture lvs {
    check_lvs -nets [get_nets] -checks {short open} \
        -check_child_cells true -report_floating_pins true \
        -open_reporting detailed
}

puts "NO_DESIGN_WAS_SAVED"
puts "BLOCK_00_PREFLIGHT_DONE"
exit 0
