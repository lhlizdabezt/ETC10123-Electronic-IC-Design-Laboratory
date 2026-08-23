#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
RAILS_STATE="$PROJECT_ROOT/bootstrap/pg_rails_state.env"
TCL_FILE="$PROJECT_ROOT/PnR/scripts/058_pg_ring.tcl"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/pg_ring"
RUN_DIR="$RUN_ROOT/$RUN_ID"
LOG="$RUN_DIR/icc2_shell.log"
STATE="$PROJECT_ROOT/bootstrap/pg_ring_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$RAILS_STATE" "$TCL_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_059_MISSING_FILE=$required"
        exit 2
    fi
done

source "$RAILS_STATE"

if ! grep -q '^BLOCK_056_PG_RAILS_PASS$' "$SPI_PG_RAILS_LOG"; then
    echo "BLOCK_059_RAILS_NOT_PASS"
    exit 3
fi

if ! grep -q '^RAILS_MISSING_VIAS=0$' "$SPI_PG_RAILS_LOG"; then
    echo "BLOCK_059_RAILS_MISSING_VIA_BAD"
    exit 4
fi

if ! grep -q '^RAILS_PG_DRC=0$' "$SPI_PG_RAILS_LOG"; then
    echo "BLOCK_059_RAILS_DRC_BAD"
    exit 5
fi

if ! grep -q '^RAILS_VDD_M1_RAIL_SHAPES=8$' "$SPI_PG_RAILS_LOG"; then
    echo "BLOCK_059_VDD_RAIL_COUNT_BAD"
    exit 6
fi

if ! grep -q '^RAILS_VSS_M1_RAIL_SHAPES=7$' "$SPI_PG_RAILS_LOG"; then
    echo "BLOCK_059_VSS_RAIL_COUNT_BAD"
    exit 7
fi

if [[ ! -d "$SPI_PG_RAILS_DLIB" ]]; then
    echo "BLOCK_059_RAILS_DLIB_MISSING=$SPI_PG_RAILS_DLIB"
    exit 8
fi

ICC2_BIN="$(command -v icc2_shell 2>/dev/null || true)"
if [[ -z "$ICC2_BIN" ]]; then
    echo "BLOCK_059_ICC2_SHELL_NOT_FOUND"
    exit 9
fi

if [[ -e "$RUN_DIR" ]]; then
    echo "BLOCK_059_RUN_DIR_COLLISION=$RUN_DIR"
    exit 10
fi

mkdir -p "$RUN_DIR/work"
cp -a "$SPI_PG_RAILS_DLIB" "$RUN_DIR/work/"
RING_DLIB="$RUN_DIR/work/$(basename "$SPI_PG_RAILS_DLIB")"

if [[ ! -d "$RING_DLIB" ]]; then
    echo "BLOCK_059_DLIB_COPY_FAILED=$RING_DLIB"
    exit 11
fi

export SPI_PG_RING_RUN_DIR="$RUN_DIR"
export SPI_PG_RING_DLIB="$RING_DLIB"

set +e
"$ICC2_BIN" -f "$TCL_FILE" 2>&1 | tee "$LOG"
icc2_rc=${PIPESTATUS[0]}
set -e

echo "ICC2_RC=$icc2_rc"
if [[ "$icc2_rc" -ne 0 ]]; then
    echo "BLOCK_059_ICC2_FAILED"
    exit 12
fi

if grep -Eq '^[[:space:]]*Error:' "$LOG"; then
    echo "BLOCK_059_ICC2_LOG_HAS_ERROR"
    exit 13
fi

if grep -Eq 'NDM-102|FRAM-054|PGR-599' "$LOG"; then
    echo "BLOCK_059_FORBIDDEN_PG_DIAGNOSTIC"
    exit 14
fi

if ! grep -q '^BLOCK_058_PG_RING_PASS$' "$LOG"; then
    echo "BLOCK_059_RING_MARKER_MISSING"
    exit 15
fi

expected_lines=(
    RING_INPUT_CELLS=87
    RING_INPUT_TOTAL_PORTS=27
    RING_INPUT_SIGNAL_PORTS=25
    RING_INPUT_PG_PORTS=2
    RING_INPUT_CLOCKS=1
    RING_INPUT_UNPLACED=0
    RING_INPUT_VDD_M1_RAIL_SHAPES=8
    RING_INPUT_VSS_M1_RAIL_SHAPES=7
    RING_INPUT_VDD_RING_SHAPES=0
    RING_INPUT_VSS_RING_SHAPES=0
    RING_INPUT_VDD_VIAS=0
    RING_INPUT_VSS_VIAS=0
    RING_MESH_CREATED=NO
    RING_EXTRA_STITCHING_CREATED=NO
    RING_TOP_TERMINALS_CREATED=NO
    RING_MISSING_VIAS=0
    RING_PG_DRC=0
    RING_CONNECTIVITY_STATUS=SCOPED_NOT_SIGNOFF_UNTIL_MESH
)

for expected in "${expected_lines[@]}"; do
    if ! grep -q "^${expected}$" "$LOG"; then
        echo "BLOCK_059_RESULT_CHECK_FAILED=$expected"
        exit 16
    fi
done

vdd_ring="$(awk -F= '/^RING_VDD_RING_SHAPES=/ {value=$2} END {print value+0}' "$LOG")"
vss_ring="$(awk -F= '/^RING_VSS_RING_SHAPES=/ {value=$2} END {print value+0}' "$LOG")"
if [[ "$vdd_ring" -lt 1 || "$vss_ring" -lt 1 ]]; then
    echo "BLOCK_059_RING_SHAPE_COUNT_BAD=VDD:$vdd_ring,VSS:$vss_ring"
    exit 17
fi

reports=(
    "$RUN_DIR/reports/ring_missing_vias.rpt"
    "$RUN_DIR/reports/ring_pg_drc.rpt"
    "$RUN_DIR/reports/ring_connectivity_scoped.rpt"
    "$RUN_DIR/reports/ring_inventory.rpt"
    "$RUN_DIR/reports/ring_legality.rpt"
)

for report in "${reports[@]}"; do
    if [[ ! -s "$report" ]]; then
        echo "BLOCK_059_REPORT_MISSING=$report"
        exit 18
    fi
done

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_PG_RING_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_PG_RING_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_PG_RING_DLIB='%s'\n" "$RING_DLIB" >> "$STATE"
printf "export SPI_PG_RING_LOG='%s'\n" "$LOG" >> "$STATE"
printf "export SPI_PG_RING_REPORT_DIR='%s'\n" "$RUN_DIR/reports" >> "$STATE"
printf "export SPI_PG_RING_SCOPE='M1_RAILS_PLUS_M7_M8_RING'\n" >> "$STATE"

echo "PG_RING_RUN_DIR=$RUN_DIR"
echo "PG_RING_DLIB=$RING_DLIB"
echo "PG_RING_STATE=$STATE"
echo "BLOCK_059_PG_RING_PASS"
