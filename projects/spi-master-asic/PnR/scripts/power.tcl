# -----------------------------------------------------------------------------
# SAED32 power-planning template for the course ICC2 flow.
# Creates a core ring, coarse mesh/straps, and M1 standard-cell rails.
# -----------------------------------------------------------------------------

foreach net_name {VDD VSS} {
    if {[sizeof_collection [get_nets -quiet $net_name]] == 0} {
        if {$net_name == "VDD"} {
            create_net -power $net_name
        } else {
            create_net -ground $net_name
        }
    }
}

connect_pg_net -automatic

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

create_pg_mesh_pattern SPI_CORE_MESH \
    -layers { \
        {{vertical_layer: M6} {width: 0.4} {spacing: interleaving} {pitch: 10} {offset: 2}} \
        {{horizontal_layer: M5} {width: 0.4} {spacing: interleaving} {pitch: 10} {offset: 2}} \
    }

set_pg_strategy SPI_CORE_MESH_STRATEGY \
    -core \
    -pattern {{name: SPI_CORE_MESH} {nets: {VDD VSS}}}

compile_pg -strategies SPI_CORE_MESH_STRATEGY

create_pg_std_cell_conn_pattern SPI_STD_CELL_RAIL \
    -layers {M1}

set_pg_strategy SPI_STD_CELL_RAIL_STRATEGY \
    -core \
    -pattern {{name: SPI_STD_CELL_RAIL} {nets: {VDD VSS}}}

compile_pg -strategies SPI_STD_CELL_RAIL_STRATEGY
connect_pg_net -automatic
