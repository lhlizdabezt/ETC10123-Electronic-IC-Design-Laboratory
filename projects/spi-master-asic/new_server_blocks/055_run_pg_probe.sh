#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
FLOORPLAN_STATE="$PROJECT_ROOT/bootstrap/floorplan_state.env"
TCL_FILE="$PROJECT_ROOT/PnR/scripts/054_pg_probe.tcl"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/pg_probe"
RUN_DIR="$RUN_ROOT/$RUN_ID"
LOG="$RUN_DIR/icc2_shell.log"
STATE="$PROJECT_ROOT/bootstrap/pg_probe_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$FLOORPLAN_STATE" "$TCL_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_055_MISSING_FILE=$required"
        exit 2
    fi
done

source "$FLOORPLAN_STATE"

if [[ ! -s "$SPI_FLOORPLAN_LOG" ]]; then
    echo "BLOCK_055_FLOORPLAN_LOG_MISSING=$SPI_FLOORPLAN_LOG"
    exit 3
fi

if ! grep -q '^BLOCK_052_FLOORPLAN_PASS$' "$SPI_FLOORPLAN_LOG"; then
    echo "BLOCK_055_FLOORPLAN_NOT_PASS"
    exit 4
fi

if [[ ! -d "$SPI_FLOORPLAN_DLIB" ]]; then
    echo "BLOCK_055_FLOORPLAN_DLIB_MISSING=$SPI_FLOORPLAN_DLIB"
    exit 5
fi

ICC2_BIN="$(command -v icc2_shell 2>/dev/null || true)"
if [[ -z "$ICC2_BIN" ]]; then
    echo "BLOCK_055_ICC2_SHELL_NOT_FOUND"
    exit 6
fi

if [[ -e "$RUN_DIR" ]]; then
    echo "BLOCK_055_RUN_DIR_COLLISION=$RUN_DIR"
    exit 7
fi

mkdir -p "$RUN_DIR/work"
cp -a "$SPI_FLOORPLAN_DLIB" "$RUN_DIR/work/"
PROBE_DLIB="$RUN_DIR/work/$(basename "$SPI_FLOORPLAN_DLIB")"

if [[ ! -d "$PROBE_DLIB" ]]; then
    echo "BLOCK_055_DLIB_COPY_FAILED=$PROBE_DLIB"
    exit 8
fi

export SPI_PG_PROBE_RUN_DIR="$RUN_DIR"
export SPI_PG_PROBE_DLIB="$PROBE_DLIB"

set +e
"$ICC2_BIN" -f "$TCL_FILE" 2>&1 | tee "$LOG"
icc2_rc=${PIPESTATUS[0]}
set -e

echo "ICC2_RC=$icc2_rc"
if [[ "$icc2_rc" -ne 0 ]]; then
    echo "BLOCK_055_ICC2_FAILED"
    exit 9
fi

if grep -Eq '^[[:space:]]*Error:' "$LOG"; then
    echo "BLOCK_055_ICC2_LOG_HAS_ERROR"
    exit 10
fi

if grep -Eq 'NDM-102|FRAM-054' "$LOG"; then
    echo "BLOCK_055_TECHNOLOGY_MISMATCH"
    exit 11
fi

if ! grep -q '^BLOCK_054_PG_PROBE_PASS$' "$LOG"; then
    echo "BLOCK_055_PROBE_MARKER_MISSING"
    exit 12
fi

expected_lines=(
    PG_PROBE_CELL_COUNT=87
    PG_PROBE_PORT_COUNT=25
    PG_PROBE_CLOCK_COUNT=1
    PG_PROBE_TERMINAL_COUNT=25
    PG_PROBE_UNPLACED_CELLS=0
    PG_PROBE_MUTATION=NONE
    PG_PROBE_SAVE_CALLED=NO
)

for expected in "${expected_lines[@]}"; do
    if ! grep -q "^${expected}$" "$LOG"; then
        echo "BLOCK_055_RESULT_CHECK_FAILED=$expected"
        exit 13
    fi
done

reports=(
    "$RUN_DIR/reports/pg_command_help.rpt"
    "$RUN_DIR/reports/pg_pin_inventory.rpt"
    "$RUN_DIR/reports/layer_inventory.rpt"
    "$RUN_DIR/reports/via_inventory.rpt"
    "$RUN_DIR/reports/floorplan_snapshot.rpt"
)

for report in "${reports[@]}"; do
    if [[ ! -s "$report" ]]; then
        echo "BLOCK_055_REPORT_MISSING=$report"
        exit 14
    fi
done

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_PG_PROBE_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_PG_PROBE_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_PG_PROBE_DLIB='%s'\n" "$PROBE_DLIB" >> "$STATE"
printf "export SPI_PG_PROBE_LOG='%s'\n" "$LOG" >> "$STATE"
printf "export SPI_PG_PROBE_REPORT_DIR='%s'\n" "$RUN_DIR/reports" >> "$STATE"

echo "PG_PROBE_RUN_DIR=$RUN_DIR"
echo "PG_PROBE_REPORT_DIR=$RUN_DIR/reports"
echo "PG_PROBE_STATE=$STATE"
echo "BLOCK_055_PG_PROBE_PASS"
