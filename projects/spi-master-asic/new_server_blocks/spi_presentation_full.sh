#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="${SPI_PROJECT_ROOT:-$HOME/TH_TKVM_CLC/SPI_Project_CLEAN}"
ENV_FILE="/home/share/Env/synopsys_setup.env"
MODE="${1:-prepare}"
STATE="$ROOT/bootstrap/spi_presentation_capture_state.env"

fail() {
    echo "SPI_PRESENTATION_FAIL=$1"
    exit 1
}

[[ -d "$ROOT" ]] || fail "PROJECT_ROOT_NOT_FOUND:$ROOT"

if [[ -s "$ENV_FILE" ]]; then
    set +u
    source "$ENV_FILE"
    set -u
fi

for state_file in library_state.env syn_state.env export_postroute_state.env formal_postroute_state.env postroute_sdf_state.env; do
    state_path="$ROOT/bootstrap/$state_file"
    [[ -s "$state_path" ]] || fail "STATE_MISSING:$state_path"
    set +u
    source "$state_path"
    set -u
done

FINAL_DIR="$(find "$ROOT/runs/final_audit" -mindepth 1 -maxdepth 1 -type d -print 2>/dev/null | sort | tail -n 1)"
FINAL_LOG="$FINAL_DIR/final_audit.log"
[[ -s "$FINAL_LOG" ]] || fail "FINAL_AUDIT_LOG_MISSING"
grep -q '^ERROR_COUNT=0$' "$FINAL_LOG" || fail "FINAL_AUDIT_NOT_CLEAN"
grep -q '^BLOCK_075_FINAL_AUDIT_PASS$' "$FINAL_LOG" || fail "FINAL_AUDIT_PASS_MARKER_MISSING"

VPD="${SPI_POSTROUTE_SDF_VPD:-}"
if [[ ! -s "$VPD" && -n "${SPI_POSTROUTE_SDF_RUN_DIR:-}" ]]; then
    VPD="$SPI_POSTROUTE_SDF_RUN_DIR/spi_master.vpd"
fi
[[ -s "$VPD" ]] || fail "POSTROUTE_VPD_MISSING:$VPD"

POST_NETLIST="${SPI_EXPORT_NETLIST:-}"
MAPPED_NETLIST="${SPI_SYN_NETLIST:-}"
MAPPED_DDC="${SPI_SYN_DDC:-}"
TECH_DB="${SPI_TECH_DB:-$ROOT/Lib/db/saed32rvt_tt1p05v25c.db}"
[[ -s "$POST_NETLIST" ]] || fail "POSTROUTE_NETLIST_MISSING:$POST_NETLIST"
[[ -s "$MAPPED_NETLIST" || -s "$MAPPED_DDC" ]] || fail "MAPPED_INPUT_MISSING"
[[ -s "$TECH_DB" ]] || fail "TECH_DB_MISSING:$TECH_DB"

if [[ "$MODE" == "prepare" || ! -s "$STATE" ]]; then
    STAMP="$(date +%Y%m%d_%H%M%S)"
    CAPTURE_DIR="$ROOT/runs/spi_presentation/$STAMP"
    mkdir -p "$CAPTURE_DIR/reports" "$CAPTURE_DIR/artifacts"
    cp -p "$VPD" "$CAPTURE_DIR/artifacts/spi_master_postroute.vpd"
    cp -p "$POST_NETLIST" "$CAPTURE_DIR/artifacts/spi_master_postroute.v"
    cp -p "$MAPPED_NETLIST" "$CAPTURE_DIR/artifacts/spi_master_mapped.v" 2>/dev/null || true
    cp -p "$MAPPED_DDC" "$CAPTURE_DIR/artifacts/spi_master_mapped.ddc" 2>/dev/null || true
    cp -p "$TECH_DB" "$CAPTURE_DIR/artifacts/saed32rvt_tt1p05v25c.db"
    cp -p "$FINAL_LOG" "$CAPTURE_DIR/reports/final_audit.log"
    cp -p "${SPI_POSTROUTE_SDF_AUDIT:-}" "$CAPTURE_DIR/reports/postroute_sdf_audit.txt" 2>/dev/null || true
    cp -p "${SPI_POSTROUTE_SDF_LOG:-}" "$CAPTURE_DIR/reports/postroute_sdf_simulation.log" 2>/dev/null || true
    cp -p "${SPI_POSTROUTE_SDF_COMPILE_LOG:-}" "$CAPTURE_DIR/reports/postroute_sdf_compile.log" 2>/dev/null || true
    cp -p "${SPI_FORMAL_POSTROUTE_SUMMARY:-}" "$CAPTURE_DIR/reports/formal_postroute_summary.rpt" 2>/dev/null || true
    cp -p "${SPI_ROUTE_LOG:-}" "$CAPTURE_DIR/reports/route_opt.log" 2>/dev/null || true
    printf "export SPI_PRESENTATION_DIR='%s'\n" "$CAPTURE_DIR" > "$STATE"
    printf "export SPI_PRESENTATION_VPD='%s'\n" "$CAPTURE_DIR/artifacts/spi_master_postroute.vpd" >> "$STATE"
    printf "export SPI_PRESENTATION_POST_NETLIST='%s'\n" "$CAPTURE_DIR/artifacts/spi_master_postroute.v" >> "$STATE"
    printf "export SPI_PRESENTATION_MAPPED_NETLIST='%s'\n" "$CAPTURE_DIR/artifacts/spi_master_mapped.v" >> "$STATE"
    printf "export SPI_PRESENTATION_MAPPED_DDC='%s'\n" "$CAPTURE_DIR/artifacts/spi_master_mapped.ddc" >> "$STATE"
    printf "export SPI_PRESENTATION_TECH_DB='%s'\n" "$CAPTURE_DIR/artifacts/saed32rvt_tt1p05v25c.db" >> "$STATE"
    printf "export SPI_PRESENTATION_FINAL_LOG='%s'\n" "$CAPTURE_DIR/reports/final_audit.log" >> "$STATE"
    printf '%s\n' 'SPI MASTER POST-PNR PRESENTATION EVIDENCE' > "$CAPTURE_DIR/simple_block_view.txt"
    printf '%s\n' 'INPUTS: clk reset_n start tx_data[7:0] miso' >> "$CAPTURE_DIR/simple_block_view.txt"
    printf '%s\n' 'CONTROL: clock divider, bit counter, TX shift register, RX shift register' >> "$CAPTURE_DIR/simple_block_view.txt"
    printf '%s\n' 'OUTPUTS: sclk mosi cs_n rx_data[7:0] busy done' >> "$CAPTURE_DIR/simple_block_view.txt"
    printf '%s\n' 'FRAME_1: TX=A5, SLAVE=3C, expected RX=3C' > "$CAPTURE_DIR/waveform_capture_plan.txt"
    printf '%s\n' 'FRAME_2: TX=5A, SLAVE=C3, expected RX=C3' >> "$CAPTURE_DIR/waveform_capture_plan.txt"
    printf '%s\n' 'FRAME_3: TX=FF, SLAVE=00, expected RX=00' >> "$CAPTURE_DIR/waveform_capture_plan.txt"
    printf '%s\n' 'FRAME_4: TX=00, SLAVE=FF, expected RX=FF' >> "$CAPTURE_DIR/waveform_capture_plan.txt"
    printf '%s\n' 'FRAME_5: TX=81, SLAVE=7E, expected RX=7E' >> "$CAPTURE_DIR/waveform_capture_plan.txt"
    printf '%s\n' 'FRAME_6: TX=18, SLAVE=E7, expected RX=E7' >> "$CAPTURE_DIR/waveform_capture_plan.txt"
    printf '%s\n' 'FRAME_7: TX=AA, SLAVE=55, expected RX=55' >> "$CAPTURE_DIR/waveform_capture_plan.txt"
    printf '%s\n' 'FRAME_8: TX=55, SLAVE=AA, expected RX=AA' >> "$CAPTURE_DIR/waveform_capture_plan.txt"
    printf '%s\n' 'DVE_SIGNALS: clk reset_n start tx_data miso sclk mosi cs_n rx_data busy done' >> "$CAPTURE_DIR/waveform_capture_plan.txt"
    echo "SPI_PRESENTATION_CAPTURE_READY=$CAPTURE_DIR"
    echo "SPI_PRESENTATION_STATE=$STATE"
    echo "PREPARE_DONE"
    exit 0
fi

set +u
source "$STATE"
set -u
CAPTURE_DIR="$SPI_PRESENTATION_DIR"
VPD="$SPI_PRESENTATION_VPD"

case "$MODE" in
    wave)
        command -v dve >/dev/null 2>&1 || fail "DVE_NOT_FOUND"
        [[ -s "$VPD" ]] || fail "CAPTURE_VPD_MISSING:$VPD"
        echo "WAVEFORM_VPD=$VPD"
        echo "WAVEFORM_SIGNALS=clk reset_n start tx_data miso sclk mosi cs_n rx_data busy done"
        echo "FRAME_ORDER=A5_to_3C,5A_to_C3,FF_to_00,00_to_FF,81_to_7E,18_to_E7,AA_to_55,55_to_AA"
        cd "$CAPTURE_DIR"
        exec dve -vpd "$VPD"
        ;;
    schematic)
        command -v dc_shell >/dev/null 2>&1 || fail "DC_SHELL_NOT_FOUND"
        export SPI_DV_DDC="$SPI_PRESENTATION_MAPPED_DDC"
        export SPI_DV_NETLIST="$SPI_PRESENTATION_MAPPED_NETLIST"
        export SPI_DV_DB="$SPI_PRESENTATION_TECH_DB"
        export SPI_DV_OUT="$CAPTURE_DIR"
        export SPI_DV_TCL="$ROOT/scripts/designvision_spi.tcl"
        [[ -s "$SPI_DV_TCL" ]] || fail "DESIGNVISION_TCL_MISSING:$SPI_DV_TCL"
        echo "DESIGNVISION_TCL=$SPI_DV_TCL"
        echo "DC_SHELL_STEP_1=start_gui"
        echo 'DC_SHELL_STEP_2=source $::env(SPI_DV_TCL)'
        cd "$ROOT/Formal/Post_PnR"
        exec dc_shell
        ;;
    terminal)
        clear
        echo "============================================================"
        echo "        SPI MASTER - PRESENTATION EVIDENCE"
        echo "============================================================"
        grep -E '^(PASS=FLOORPLAN|PASS=PLACEMENT|PASS=CTS|PASS=ROUTE|PASS=ROUTE_ZERO|ROUTE_SETUP_SLACK=|ROUTE_HOLD_SLACK=|PASS=FORMAL_POSTROUTE|PASS=POSTROUTE_SDF_|ERROR_COUNT=|NOTE_COUNT=|SIGNOFF_SCOPE=|FINAL_EVIDENCE_PACKAGE=|BLOCK_075_)' "$CAPTURE_DIR/reports/final_audit.log"
        echo "WAVEFORM_VPD=$VPD"
        echo "WAVEFORM_PLAN=$CAPTURE_DIR/waveform_capture_plan.txt"
        echo "SIMPLE_BLOCK_VIEW=$CAPTURE_DIR/simple_block_view.txt"
        echo "TERMINAL_EVIDENCE_READY=1"
        ;;
    package)
        (cd "$CAPTURE_DIR" && sha256sum simple_block_view.txt waveform_capture_plan.txt reports/* artifacts/* > SHA256SUMS.txt)
        tar -czf "$CAPTURE_DIR/SPI_Presentation_Evidence.tar.gz" -C "$CAPTURE_DIR" simple_block_view.txt waveform_capture_plan.txt reports artifacts SHA256SUMS.txt
        echo "SPI_PRESENTATION_PACKAGE=$CAPTURE_DIR/SPI_Presentation_Evidence.tar.gz"
        echo "PACKAGE_DONE"
        ;;
    *)
        fail "USAGE: $0 prepare|wave|schematic|terminal|package"
        ;;
esac
