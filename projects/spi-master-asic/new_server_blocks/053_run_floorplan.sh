#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
PREFLIGHT_STATE="$PROJECT_ROOT/bootstrap/pnr_preflight_state.env"
TCL_FILE="$PROJECT_ROOT/PnR/scripts/052_floorplan.tcl"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/floorplan"
RUN_DIR="$RUN_ROOT/$RUN_ID"
LOG="$RUN_DIR/icc2_shell.log"
STATE="$PROJECT_ROOT/bootstrap/floorplan_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$PREFLIGHT_STATE" "$TCL_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_053_MISSING_FILE=$required"
        exit 2
    fi
done

source "$PREFLIGHT_STATE"

if [[ ! -s "$SPI_PNR_PREFLIGHT_LOG" ]]; then
    echo "BLOCK_053_PREFLIGHT_LOG_MISSING=$SPI_PNR_PREFLIGHT_LOG"
    exit 3
fi

if ! grep -q '^BLOCK_050_PNR_PREFLIGHT_PASS$' "$SPI_PNR_PREFLIGHT_LOG"; then
    echo "BLOCK_053_PREFLIGHT_NOT_PASS"
    exit 4
fi

if [[ ! -d "$SPI_PNR_DLIB" ]]; then
    echo "BLOCK_053_PREFLIGHT_DLIB_MISSING=$SPI_PNR_DLIB"
    exit 5
fi

ICC2_BIN="$(command -v icc2_shell 2>/dev/null || true)"
if [[ -z "$ICC2_BIN" ]]; then
    echo "BLOCK_053_ICC2_SHELL_NOT_FOUND"
    exit 6
fi

if [[ -e "$RUN_DIR" ]]; then
    echo "BLOCK_053_RUN_DIR_COLLISION=$RUN_DIR"
    exit 7
fi

mkdir -p "$RUN_DIR/work"
cp -a "$SPI_PNR_DLIB" "$RUN_DIR/work/"
FLOORPLAN_DLIB="$RUN_DIR/work/$(basename "$SPI_PNR_DLIB")"

if [[ ! -d "$FLOORPLAN_DLIB" ]]; then
    echo "BLOCK_053_DLIB_COPY_FAILED=$FLOORPLAN_DLIB"
    exit 8
fi

export SPI_FLOORPLAN_RUN_DIR="$RUN_DIR"
export SPI_FLOORPLAN_DLIB="$FLOORPLAN_DLIB"

set +e
"$ICC2_BIN" -f "$TCL_FILE" 2>&1 | tee "$LOG"
icc2_rc=${PIPESTATUS[0]}
set -e

echo "ICC2_RC=$icc2_rc"
if [[ "$icc2_rc" -ne 0 ]]; then
    echo "BLOCK_053_ICC2_FAILED"
    exit 9
fi

if grep -Eq '^[[:space:]]*Error:' "$LOG"; then
    echo "BLOCK_053_ICC2_LOG_HAS_ERROR"
    exit 10
fi

if grep -Eq 'NDM-102|FRAM-054' "$LOG"; then
    echo "BLOCK_053_TECHNOLOGY_MISMATCH"
    exit 11
fi

if ! grep -q '^BLOCK_052_FLOORPLAN_PASS$' "$LOG"; then
    echo "BLOCK_053_FLOORPLAN_MARKER_MISSING"
    exit 12
fi

expected_lines=(
    FLOORPLAN_CELL_COUNT=87
    FLOORPLAN_PORT_COUNT=25
    FLOORPLAN_CLOCK_COUNT=1
    FLOORPLAN_UNPLACED_CELLS=0
    FLOORPLAN_TERMINALS=25
    FLOORPLAN_CORE_UTILIZATION_TARGET=0.60
    FLOORPLAN_CORE_OFFSET=5
    FLOORPLAN_PG_CREATED=NO
)

for expected in "${expected_lines[@]}"; do
    if ! grep -q "^${expected}$" "$LOG"; then
        echo "BLOCK_053_RESULT_CHECK_FAILED=$expected"
        exit 13
    fi
done

reports=(
    "$RUN_DIR/reports/legality.rpt"
    "$RUN_DIR/reports/utilization.rpt"
    "$RUN_DIR/reports/design_summary.rpt"
    "$RUN_DIR/reports/ignored_layers.rpt"
    "$RUN_DIR/reports/ports.rpt"
    "$RUN_DIR/reports/timing_setup.rpt"
)

for report in "${reports[@]}"; do
    if [[ ! -s "$report" ]]; then
        echo "BLOCK_053_REPORT_MISSING=$report"
        exit 14
    fi
done

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_FLOORPLAN_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_FLOORPLAN_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_FLOORPLAN_DLIB='%s'\n" "$FLOORPLAN_DLIB" >> "$STATE"
printf "export SPI_FLOORPLAN_BLOCK='spi_master'\n" >> "$STATE"
printf "export SPI_FLOORPLAN_LOG='%s'\n" "$LOG" >> "$STATE"
printf "export SPI_FLOORPLAN_REPORT_DIR='%s'\n" "$RUN_DIR/reports" >> "$STATE"

echo "FLOORPLAN_RUN_DIR=$RUN_DIR"
echo "FLOORPLAN_DLIB=$FLOORPLAN_DLIB"
echo "FLOORPLAN_STATE=$STATE"
echo "BLOCK_053_FLOORPLAN_PASS"
