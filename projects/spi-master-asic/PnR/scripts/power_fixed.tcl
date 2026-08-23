# -----------------------------------------------------------------------------
# Connected PG plan for SAED32 / ICC2 O-2018.06-SP1.
# Build this before placement, CTS, and signal routing.
# -----------------------------------------------------------------------------

foreach net_name {VDD VSS} {
    if {[sizeof_collection [get_nets -quiet $net_name]] == 0} {
        if {$net_name eq "VDD"} {
            create_net -power $net_name
        } else {
            create_net -ground $net_name
        }
    }
}

connect_pg_net -automatic

# M7/M8 core ring.
create_pg_ring_pattern SPI_CORE_RING \
    -horizontal_layer M7 \
    -horizontal_width 1.0 \
    -horizontal_spacing 0.5 \
    -vertical_layer M8 \
    -vertical_width 1.0 \
    -vertical_spacing 0.5 \
    -corner_bridge true

set_pg_strategy SPI_CORE_RING_STRATEGY \
    -core \
    -pattern {{name: SPI_CORE_RING} {nets: {VDD VSS}} {offset: {2 2}}}

compile_pg -strategies SPI_CORE_RING_STRATEGY

# M5/M6 mesh.
create_pg_mesh_pattern SPI_CORE_MESH \
    -layers { \
        {{vertical_layer: M6} {width: 0.4} {spacing: interleaving} {pitch: 10} {offset: 2}} \
        {{horizontal_layer: M5} {width: 0.4} {spacing: interleaving} {pitch: 10} {offset: 2}} \
    }

# The extension is essential: without it, the mesh stops at the core boundary
# and never intersects the ring outside the core.
set_pg_strategy SPI_CORE_MESH_STRATEGY \
    -core \
    -pattern {{name: SPI_CORE_MESH} {nets: {VDD VSS}}} \
    -extension {{stop: outermost_ring}}

compile_pg -strategies SPI_CORE_MESH_STRATEGY

# M1 standard-cell rails.
create_pg_std_cell_conn_pattern SPI_STD_CELL_RAIL \
    -layers {M1}

set_pg_strategy SPI_STD_CELL_RAIL_STRATEGY \
    -core \
    -pattern {{name: SPI_STD_CELL_RAIL} {nets: {VDD VSS}}}

compile_pg -strategies SPI_STD_CELL_RAIL_STRATEGY

# Insert only the intended connections while the intermediate routing layers
# are still empty. The default mode checks and fixes DRC; never use
# "-drc check_but_no_fix" here.
catch {
    create_pg_vias -nets {VDD VSS} \
        -from_types {stripe core_wire} -from_layers M5 \
        -to_types {stripe core_wire} -to_layers M6
}
catch {
    create_pg_vias -nets {VDD VSS} \
        -from_types {stripe core_wire} -from_layers M6 \
        -to_types ring -to_layers M7
}
catch {
    create_pg_vias -nets {VDD VSS} \
        -from_types {stripe core_wire} -from_layers M5 \
        -to_types ring -to_layers M8
}
catch {
    create_pg_vias -nets {VDD VSS} \
        -from_types {follow_pin lib_cell_pin_connect core_wire} -from_layers M1 \
        -to_types {stripe core_wire} -to_layers M6
}

connect_pg_net -automatic

# Give the top-level VDD/VSS ports valid terminal geometry by duplicating one
# ring shape from each PG net.
set VDD_RING_SHAPES \
    [filter_collection [get_shapes -quiet -of_objects [get_nets VDD]] "shape_use==ring"]
set VSS_RING_SHAPES \
    [filter_collection [get_shapes -quiet -of_objects [get_nets VSS]] "shape_use==ring"]

if {[sizeof_collection $VDD_RING_SHAPES] == 0} {
    error "No VDD ring shape was created"
}
if {[sizeof_collection $VSS_RING_SHAPES] == 0} {
    error "No VSS ring shape was created"
}

set VDD_TERMINAL \
    [create_terminal -of_objects [index_collection $VDD_RING_SHAPES 0]]
set VSS_TERMINAL \
    [create_terminal -of_objects [index_collection $VSS_RING_SHAPES 0]]

if {[sizeof_collection $VDD_TERMINAL] != 1} {
    error "Failed to create the VDD terminal"
}
if {[sizeof_collection $VSS_TERMINAL] != 1} {
    error "Failed to create the VSS terminal"
}

puts "POWER_FIXED_BUILD_DONE"

check_pg_missing_vias
check_pg_drc -ignore_std_cells
set PG_CONNECTIVITY_ERRORS \
    [check_pg_connectivity -check_std_cell_pins none]

if {[sizeof_collection $PG_CONNECTIVITY_ERRORS] != 0} {
    error "PG connectivity is not clean; stopping before placement"
}

puts "POWER_FIXED_CHECKS_PASSED"
