# -----------------------------------------------------------------------------
# IC Compiler II physical-design flow for the SPI Master
# Follows the course sequence: setup, floorplan, pins, power, placement, CTS,
# routing, signoff, save, GDS/SPEF/Verilog/SDF export.
# -----------------------------------------------------------------------------

set TOP spi_master
set SCRIPT_DIR  [file dirname [file normalize [info script]]]
set PROJECT_DIR [file normalize [file join $SCRIPT_DIR ../..]]

set LIB_DIR     [file join $PROJECT_DIR Lib]
set SYN_DIR     [file join $PROJECT_DIR syn output]
set CONS_DIR    [file join $PROJECT_DIR cons]
set PNR_DIR     [file join $PROJECT_DIR PnR]
set OUTPUT_DIR  [file join $PNR_DIR output]
set REPORT_DIR  [file join $PNR_DIR reports]
set WORK_DIR    [file join $PNR_DIR work]

file mkdir $OUTPUT_DIR
file mkdir $REPORT_DIR
file mkdir $WORK_DIR

set DB_FILE     [file join $LIB_DIR db saed32rvt_tt1p05v25c.db]
set REF_NDM     [file join $LIB_DIR ndm saed32_rvt.ndm]
set TECH_FILE   [file join $LIB_DIR tech milkyway saed32nm_1p9m_mw.tf]
set LAYER_MAP   [file join $LIB_DIR tech milkyway saed32nm_tf_itf_tluplus.map]
set TLU_MAX     [file join $LIB_DIR tech star_rcxt saed32nm_1p9m_Cmax.tluplus]
set TLU_MIN     [file join $LIB_DIR tech star_rcxt saed32nm_1p9m_Cmin.tluplus]
set ANTENNA_TCL [file join $LIB_DIR tech milkyway saed32nm_ant_1p9m.tcl]
set DRC_RUNSET  [file join $LIB_DIR tech icv_drc saed32nm_1p9m_drc_rules.rs]
set GDS_MAP     [file join $LIB_DIR tech milkyway saed32nm_1p9m_gdsout_mw.map]
set REF_GDS     [file join $LIB_DIR gds saed32nm_rvt_oa.gds]
set NETLIST     [file join $SYN_DIR ${TOP}_mapped.v]
set SDC_FILE    [file join $CONS_DIR icc2.sdc]
set DLIB        [file join $WORK_DIR ${TOP}.dlib]

foreach required_file [list \
    $DB_FILE $REF_NDM $TECH_FILE $LAYER_MAP $TLU_MAX $TLU_MIN \
    $NETLIST $SDC_FILE] {
    if {![file exists $required_file]} {
        puts stderr "ERROR: Required PnR input not found: $required_file"
        exit 1
    }
}

set fillers_ref  "*/SHFILL128_RVT */SHFILL64_RVT */SHFILL3_RVT */SHFILL2_RVT */SHFILL1_RVT"
set endcap_left  "*/SHFILL2_RVT"
set endcap_right "*/SHFILL2_RVT"
set endcap_top   "*/SHFILL3_RVT */SHFILL2_RVT */SHFILL1_RVT"
set endcap_bottom "*/SHFILL3_RVT */SHFILL2_RVT */SHFILL1_RVT"
set tapcell_ref  "*/SHFILL3_RVT"

set_app_var search_path [list \
    [file join $LIB_DIR ndm] \
    [file join $LIB_DIR tech milkyway] \
    $SYN_DIR \
    $CONS_DIR \
    [file join $LIB_DIR gds]]
set_app_var link_library [list $DB_FILE]

if {[file exists $DLIB]} {
    file delete -force $DLIB
}

create_lib -technology $TECH_FILE -ref_libs [list $REF_NDM] $DLIB
read_verilog -top $TOP $NETLIST
read_sdc $SDC_FILE

read_parasitic_tech \
    -layermap $LAYER_MAP \
    -tlup $TLU_MAX \
    -name maxTLU
read_parasitic_tech \
    -layermap $LAYER_MAP \
    -tlup $TLU_MIN \
    -name minTLU

redirect -file [file join $REPORT_DIR parasitic_technology.rpt] {
    report_lib -parasitic_tech [current_lib]
}

set_attribute [get_layers {M1 M3 M5 M7 M9}] routing_direction horizontal
set_attribute [get_layers {M2 M4 M6 M8}] routing_direction vertical
set_ignored_layers -min_routing_layer M1 -max_routing_layer M9
set_attribute [get_site_defs unit] symmetry Y
set_attribute [get_site_defs unit] is_default true

# Conventional timing-corner assignment: late uses Cmax, early uses Cmin.
set_parasitic_parameters -late_spec maxTLU -early_spec minTLU

# Floorplan and initial placement follow the lecture values.
initialize_floorplan -core_utilization 0.60 -core_offset {5}
create_placement -floorplan
legalize_placement

set_block_pin_constraints \
    -self \
    -allowed_layers {M3 M4 M5 M6} \
    -pin_spacing_distance 2
place_pins -self

source -echo [file join $SCRIPT_DIR power.tcl]

set reports_dir [file join $REPORT_DIR Powerplanning]
file mkdir $reports_dir
redirect -file [file join $reports_dir check_pg_missing_vias.rpt] {
    check_pg_missing_vias
}
redirect -file [file join $reports_dir report_qor.summary.rpt] {
    report_qor -summary -include setup
}
redirect -file [file join $reports_dir report_timing.rpt] {
    report_timing -max_paths 5
}
redirect -file [file join $reports_dir check_pg_drc.rpt] {
    check_pg_drc -ignore_std_cells
}
redirect -file [file join $reports_dir check_pg_connectivity.rpt] {
    check_pg_connectivity -check_std_cell_pins none
}

redirect -file [file join $REPORT_DIR preplacement_qor.rpt] {
    report_qor -summary
}
redirect -file [file join $REPORT_DIR ignored_layers.rpt] {
    report_ignored_layers
}
redirect -file [file join $REPORT_DIR design_summary.rpt] {
    report_design -summary
}
redirect -file [file join $REPORT_DIR utilization_preplacement.rpt] {
    report_utilization
}
redirect -file [file join $REPORT_DIR check_preplacement.rpt] {
    check_design -checks pre_placement_stage
}

report_net_fanout -high_fanout
set_lib_cell_purpose -include optimization [get_lib_cells */TIE*]
set_dont_touch [get_lib_cells */TIE*] false
set_app_options -name opt.tie_cell.max_fanout -value 8
catch {set_app_options -name opt.common.enable_rde -value true}
place_opt

set reports_dir [file join $REPORT_DIR Placement]
file mkdir $reports_dir
redirect -file [file join $reports_dir check_legality.rpt] {
    check_legality -verbose
}
redirect -file [file join $reports_dir report_qor.summary.rpt] {
    report_qor -summary
}
redirect -file [file join $reports_dir report_timing.full.rpt] {
    report_timing -nosplit -transition_time -capacitance -input_pins -nets \
        -derate -delay_type max -path_type full_clock_expanded -voltage \
        -significant_digits 4 -nworst 1 -physical -max_paths 100
}
redirect -file [file join $reports_dir report_utilization.rpt] {
    report_utilization
}
redirect -file [file join $reports_dir report_congestion.rpt] {
    report_congestion
}

# Clock-tree synthesis and hold optimization.
report_clock_qor -type structure
set_clock_tree_options -target_skew 0.05
derive_clock_cell_references -output [file join $WORK_DIR cts_leq_set.tcl] > /dev/null
set CTS_CELLS [get_lib_cells "*/NBUFF*RVT */INVX*_RVT */CG* */AOINV* */*DFF*"]
set_dont_touch $CTS_CELLS false
set_lib_cell_purpose -exclude cts [get_lib_cells]
set_lib_cell_purpose -include cts $CTS_CELLS
source -echo [file join $SCRIPT_DIR ndr.tcl]
catch {set_driving_cell -lib_cell NBUFFX16_RVT [get_ports clk]}
report_ports -verbose [get_ports clk]
report_clocks -skew
set_clock_uncertainty 0.20 -setup [all_clocks]
set_clock_uncertainty 0.05 -hold  [all_clocks]
set_max_transition 0.25 -clock_path [all_clocks]
catch {set_app_options -name time.remove_clock_reconvergence_pessimism -value true}
catch {set_app_options -name clock_opt.flow.enable_ccd -value true}
catch {set_app_options -list {cts.compile.enable_global_route true}}
catch {set_app_options -list {ccd.ignore_scan_reset_for_boundary_identification {false}}}
report_clock_settings
report_clock_routing_rules
clock_opt

set reports_dir [file join $REPORT_DIR CTS]
file mkdir $reports_dir
redirect -file [file join $reports_dir report_qor.rpt] {
    report_qor -summary
}
redirect -file [file join $reports_dir report_constraints_max_transition.rpt] {
    report_constraints -max_transition -all_violators -significant_digits 3 -verbose
}
redirect -file [file join $reports_dir check_legality.rpt] {
    check_legality -verbose
}

# Routing.
redirect -file [file join $REPORT_DIR check_preroute.rpt] {
    check_design -checks pre_route_stage
}
compute_clock_latency -verbose
if {[file exists $ANTENNA_TCL]} {
    source -echo $ANTENNA_TCL
}
report_app_options route.detail.*antenna*

set_app_options -name route.global.crosstalk_driven -value false
set_app_options -name route.global.timing_driven -value true
set_app_options -name route.global.effort_level -value high
catch {set_app_options -name route.global.timing_driven_effort_level -value high}
set_app_options -name route.track.crosstalk_driven -value true
set_app_options -name route.track.timing_driven -value true
set_app_options -name route.detail.antenna -value true
set_app_options -name route.detail.antenna_fixing_preference -value use_diodes
set_app_options -name route.detail.diode_libcell_names -value */ANTENNA_RVT
set_app_options -name route.detail.timing_driven -value true
catch {set_app_options -name route.detail.save_after_iterations -value 2}
catch {set_app_options -name route.detail.optimize_wire_via_effort_level -value high}
catch {set_app_options -name route_opt.flow.enable_ccd -value true}
catch {set_app_options -name route_opt.flow.enable_ccd_clock_drc_fixing -value auto}
catch {set_app_options -name route_opt.flow.enable_clock_power_recovery -value false}
catch {set_app_options -name time.si_enable_analysis -value true}
catch {set_app_options -name time.enable_si_timing_windows -value true}

route_auto
route_opt

set reports_dir [file join $REPORT_DIR Routing]
file mkdir $reports_dir
redirect -file [file join $reports_dir report_qor.rpt] {
    report_qor -summary
}
redirect -file [file join $reports_dir check_legality.rpt] {
    check_legality -verbose
}
redirect -file [file join $reports_dir report_constraints_max_transition.rpt] {
    report_constraints -max_transition -all_violators -significant_digits 3 -verbose
}
redirect -file [file join $reports_dir report_constraints_max_capacitance.rpt] {
    report_constraints -max_capacitance -all_violators -significant_digits 3 -verbose
}
redirect -file [file join $reports_dir check_routes.rpt] {
    check_routes
}
redirect -file [file join $reports_dir check_lvs.rpt] {
    check_lvs
}
connect_pg_net -all_blocks -automatic

# Signoff fillers and connectivity.
set SH_FILLERS "*/SHFILL128_RVT */SHFILL64_RVT */SHFILL3_RVT */SHFILL2_RVT */SHFILL1_RVT"
create_stdcell_fillers -lib_cells $SH_FILLERS
connect_pg_net
remove_stdcell_fillers_with_violation

# Optional ICV DRC. Enable with: export RUN_ICV_DRC=1
if {[info exists env(RUN_ICV_DRC)] && $env(RUN_ICV_DRC) == "1"} {
    if {[file exists $DRC_RUNSET]} {
        set_app_options -name signoff.check_drc.runset -value $DRC_RUNSET
        set_app_options -name signoff.check_drc.max_errors_per_rule -value 1000
        set_app_options -name signoff.check_drc.run_dir -value [file join $PNR_DIR z_icvDRC_run]
        save_lib
        signoff_check_drc -select_rules {"M2*" "M3*" "M4*" "M5*" "M6*"}
    } else {
        puts "WARNING: ICV runset not found; skipping signoff_check_drc."
    }
}

redirect -file [file join $REPORT_DIR lvs_detailed.rpt] {
    check_lvs -nets [get_nets] -checks {short open} -check_child_cells true \
        -report_floating_pins true -open_reporting detailed
}
redirect -file [file join $REPORT_DIR timing_postroute_setup.rpt] {
    report_timing -delay_type max -max_paths 20
}
redirect -file [file join $REPORT_DIR timing_postroute_hold.rpt] {
    report_timing -delay_type min -max_paths 20
}
redirect -file [file join $REPORT_DIR final_qor.rpt] {
    report_qor -summary
}

save_block
save_lib -all

set GDS_OUT     [file join $OUTPUT_DIR ${TOP}.gds]
set SPEF_OUT    [file join $OUTPUT_DIR ${TOP}.spef]
set NETLIST_OUT [file join $OUTPUT_DIR ${TOP}_icc2.v]
set SDF_OUT     [file join $OUTPUT_DIR ${TOP}_icc2.sdf]
set SDC_OUT     [file join $OUTPUT_DIR ${TOP}_icc2.sdc]

if {[file exists $GDS_MAP] && [file exists $REF_GDS]} {
    set_app_options -name file.gds.contact_prefix -value "${TOP}_"
    if {[catch {
        write_gds -long_names -design $TOP -hierarchy design_lib \
            -layer_map $GDS_MAP -merge_files [list $REF_GDS] \
            -lib_cell_view frame -keep_data_type -fill exclude $GDS_OUT
    } gds_error]} {
        puts "WARNING: Full merged GDS export failed: $gds_error"
        write_gds -long_names -design $TOP -layer_map $GDS_MAP $GDS_OUT
    }
} else {
    puts "WARNING: GDS map or reference GDS missing; GDS export skipped."
}

write_parasitics -output $SPEF_OUT -no_name_mapping -compress \
    -hierarchical -rde_corr -format spef

write_verilog $NETLIST_OUT -exclude {all_physical_cells analog_pg corner_cells \
    cover_cells diode_cells empty_modules end_cap_cells physical_only_cells \
    filler_cells pg_objects well_tap_cells leaf_module_declarations}

write_sdf $SDF_OUT
write_sdc -nosplit $SDC_OUT

puts "============================================================"
puts "SPI MASTER PNR COMPLETED"
puts "Output directory : $OUTPUT_DIR"
puts "Report directory : $REPORT_DIR"
puts "============================================================"

exit
