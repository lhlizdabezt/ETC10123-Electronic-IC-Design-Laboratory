#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="${SPI_PROJECT_ROOT:-$HOME/TH_TKVM_CLC/SPI_Project_CLEAN}"
if [[ -s /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for state in bootstrap/library_state.env bootstrap/syn_state.env bootstrap/rtl_state.env bootstrap/route_opt_state.env bootstrap/export_postroute_state.env bootstrap/formal_postroute_state.env bootstrap/postroute_sdf_state.env; do
    [[ -s "$PROJECT_ROOT/$state" ]] || { echo "STATE_MISSING=$PROJECT_ROOT/$state"; exit 2; }
    source "$PROJECT_ROOT/$state"
done

FINAL_RUN="$(find "$PROJECT_ROOT/runs/final_audit" -mindepth 1 -maxdepth 1 -type d -print 2>/dev/null | sort | tail -n 1)"
FINAL_LOG="$FINAL_RUN/final_audit.log"
[[ -s "$FINAL_LOG" ]] || { echo "FINAL_AUDIT_LOG_MISSING"; exit 3; }
grep -q '^ERROR_COUNT=0$' "$FINAL_LOG" || { echo "FINAL_AUDIT_NOT_CLEAN"; exit 4; }
grep -q '^BLOCK_075_FINAL_AUDIT_PASS$' "$FINAL_LOG" || { echo "FINAL_AUDIT_PASS_MARKER_MISSING"; exit 5; }

STAMP="$(date +%Y%m%d_%H%M%S)"
CAPTURE_DIR="$PROJECT_ROOT/runs/post_layout_capture/$STAMP"
mkdir -p "$CAPTURE_DIR/reports" "$CAPTURE_DIR/artifacts"

GUI_SOURCE_DLIB="${SPI_EXPORT_RUN_DIR}/work/$(basename "$SPI_ROUTE_DLIB")"
if [[ ! -d "$GUI_SOURCE_DLIB" ]]; then GUI_SOURCE_DLIB="$SPI_ROUTE_DLIB"; fi
[[ -d "$GUI_SOURCE_DLIB" ]] || { echo "GUI_SOURCE_DLIB_MISSING=$GUI_SOURCE_DLIB"; exit 6; }

GUI_DLIB="$CAPTURE_DIR/spi_master_gui.dlib"
cp -a "$GUI_SOURCE_DLIB" "$GUI_DLIB"
[[ -d "$GUI_DLIB" ]] || { echo "GUI_DLIB_COPY_FAILED"; exit 7; }

copy_file() {
    local src="$1"
    local dst="$2"
    if [[ -s "$src" ]]; then cp -p "$src" "$dst"; echo "COPIED=$dst"; else echo "OPTIONAL_MISSING=$src"; fi
}

copy_file "$FINAL_LOG" "$CAPTURE_DIR/reports/final_audit.log"
copy_file "${SPI_ROUTE_LOG:-}" "$CAPTURE_DIR/reports/route_opt.log"
copy_file "${SPI_ROUTE_REPORT_DIR:-}/post_route_check_routes_final.rpt" "$CAPTURE_DIR/reports/post_route_check_routes_final.rpt"
copy_file "${SPI_ROUTE_REPORT_DIR:-}/post_route_qor.rpt" "$CAPTURE_DIR/reports/post_route_qor.rpt"
copy_file "${SPI_ROUTE_REPORT_DIR:-}/post_route_timing_setup.rpt" "$CAPTURE_DIR/reports/post_route_timing_setup.rpt"
copy_file "${SPI_ROUTE_REPORT_DIR:-}/post_route_timing_hold.rpt" "$CAPTURE_DIR/reports/post_route_timing_hold.rpt"
copy_file "${SPI_ROUTE_REPORT_DIR:-}/post_route_legality.rpt" "$CAPTURE_DIR/reports/post_route_legality.rpt"
copy_file "${SPI_ROUTE_REPORT_DIR:-}/post_route_pg_drc.rpt" "$CAPTURE_DIR/reports/post_route_pg_drc.rpt"
copy_file "${SPI_ROUTE_REPORT_DIR:-}/post_route_pg_missing_vias.rpt" "$CAPTURE_DIR/reports/post_route_pg_missing_vias.rpt"
copy_file "${SPI_FORMAL_POSTROUTE_SUMMARY:-}" "$CAPTURE_DIR/reports/formal_postroute_summary.rpt"
copy_file "${SPI_POSTROUTE_SDF_AUDIT:-}" "$CAPTURE_DIR/reports/postroute_sdf_audit.txt"
copy_file "${SPI_POSTROUTE_SDF_LOG:-}" "$CAPTURE_DIR/reports/postroute_sdf_simulation.log"

for artifact in spi_master_postroute.v spi_master_postroute.sdf spi_master_postroute.sdc spi_master_postroute.def spi_master_postroute.gds; do
    copy_file "${SPI_EXPORT_RUN_DIR}/output/$artifact" "$CAPTURE_DIR/artifacts/$artifact"
done
copy_file "${SPI_SYN_DDC:-}" "$CAPTURE_DIR/artifacts/spi_master_mapped.ddc"
copy_file "${SPI_SYN_NETLIST:-}" "$CAPTURE_DIR/artifacts/spi_master_mapped.v"
copy_file "$SPI_POSTROUTE_SDF_VPD" "$CAPTURE_DIR/artifacts/spi_master_postroute.vpd"

[[ -s "$PROJECT_ROOT/scripts/capture_layout.tcl" ]] || { echo "CAPTURE_LAYOUT_TCL_MISSING"; exit 8; }
[[ -s "$PROJECT_ROOT/scripts/capture_schematic.tcl" ]] || { echo "CAPTURE_SCHEMATIC_TCL_MISSING"; exit 9; }
[[ -s "$PROJECT_ROOT/scripts/capture_waveform.sh" ]] || { echo "CAPTURE_WAVEFORM_SH_MISSING"; exit 10; }
cp -p "$PROJECT_ROOT/scripts/capture_layout.tcl" "$CAPTURE_DIR/open_postroute_layout.tcl"
cp -p "$PROJECT_ROOT/scripts/capture_schematic.tcl" "$CAPTURE_DIR/open_gate_schematic.tcl"
cp -p "$PROJECT_ROOT/scripts/capture_waveform.sh" "$CAPTURE_DIR/open_postroute_waveform.sh"
chmod +x "$CAPTURE_DIR/open_postroute_waveform.sh"

printf "export SPI_CAPTURE_DIR='%s'\n" "$CAPTURE_DIR" > "$PROJECT_ROOT/bootstrap/post_layout_capture_state.env"
printf "export SPI_GUI_DLIB='%s'\n" "$GUI_DLIB" >> "$PROJECT_ROOT/bootstrap/post_layout_capture_state.env"
printf "export SPI_CAPTURE_ICC2_TCL='%s'\n" "$CAPTURE_DIR/open_postroute_layout.tcl" >> "$PROJECT_ROOT/bootstrap/post_layout_capture_state.env"
printf "export SPI_CAPTURE_DV_TCL='%s'\n" "$CAPTURE_DIR/open_gate_schematic.tcl" >> "$PROJECT_ROOT/bootstrap/post_layout_capture_state.env"
printf "export SPI_CAPTURE_WAVE_SH='%s'\n" "$CAPTURE_DIR/open_postroute_waveform.sh" >> "$PROJECT_ROOT/bootstrap/post_layout_capture_state.env"
printf "export SPI_POSTROUTE_NETLIST='%s'\n" "${SPI_EXPORT_RUN_DIR}/output/spi_master_postroute.v" >> "$PROJECT_ROOT/bootstrap/post_layout_capture_state.env"
printf "export SPI_SYN_DDC='%s'\n" "${SPI_SYN_DDC:-}" >> "$PROJECT_ROOT/bootstrap/post_layout_capture_state.env"
printf "export SPI_SYN_NETLIST='%s'\n" "${SPI_SYN_NETLIST:-}" >> "$PROJECT_ROOT/bootstrap/post_layout_capture_state.env"
printf "export SPI_TECH_DB='%s'\n" "${SPI_TECH_DB:-}" >> "$PROJECT_ROOT/bootstrap/post_layout_capture_state.env"

{
    printf '%s\n' "SCHEMATIC_SIMPLE=New Schematic View, then Fit"
    printf '%s\n' "SCHEMATIC_FULL=Schematic -> Expand -> All Hierarchy, then Fit"
    printf '%s\n' "SCHEMATIC_LOGIC=Keep DFF/MUX/AOI/INV standard-cell symbols visible"
    printf '%s\n' "LAYOUT=Layout -> double-click spi_master -> Fit -> enable Cells/Pins/Nets/Routes"
    printf '%s\n' "WAVEFORM=add clk reset_n start tx_data miso sclk mosi cs_n rx_data busy done"
    printf '%s\n' "CAPTURE_01=01_simple_gate_schematic.png"
    printf '%s\n' "CAPTURE_02=02_full_gate_schematic.png"
    printf '%s\n' "CAPTURE_03=03_logic_cell_schematic.png"
    printf '%s\n' "CAPTURE_04=04_postroute_layout.png"
    printf '%s\n' "CAPTURE_05=05_postroute_waveform.png"
    printf '%s\n' "CAPTURE_06=06_final_audit_terminal.png"
} > "$CAPTURE_DIR/capture_guide.txt"

{
    printf '%s\n' "============================================================"
    printf '%s\n' "                 SPI MASTER - SIMPLE BLOCK VIEW"
    printf '%s\n' "============================================================"
    printf '%s\n' "clk, reset_n, start, tx_data[7:0], miso"
    printf '%s\n' "                    |"
    printf '%s\n' "                    v"
    printf '%s\n' "              +-------------+"
    printf '%s\n' "              |  SPI MASTER |"
    printf '%s\n' "              | controller  |"
    printf '%s\n' "              +-------------+"
    printf '%s\n' "                    |"
    printf '%s\n' "                    v"
    printf '%s\n' "sclk, mosi, cs_n, rx_data[7:0], busy, done"
    printf '%s\n' "============================================================"
} > "$CAPTURE_DIR/simple_block_diagram.txt"

(
    cd "$CAPTURE_DIR"
    sha256sum capture_guide.txt simple_block_diagram.txt open_postroute_layout.tcl open_gate_schematic.tcl open_postroute_waveform.sh reports/* artifacts/* > SHA256SUMS.txt
    tar -czf SPI_PostLayout_Submission_Evidence.tar.gz capture_guide.txt simple_block_diagram.txt open_postroute_layout.tcl open_gate_schematic.tcl open_postroute_waveform.sh reports artifacts SHA256SUMS.txt
)

echo "POST_LAYOUT_CAPTURE_READY=$CAPTURE_DIR"
echo "POST_LAYOUT_PACKAGE=$CAPTURE_DIR/SPI_PostLayout_Submission_Evidence.tar.gz"
echo "CAPTURE_STATE=$PROJECT_ROOT/bootstrap/post_layout_capture_state.env"
echo "PREPARE_DONE"
