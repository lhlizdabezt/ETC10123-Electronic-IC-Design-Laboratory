#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
RING_STATE="$PROJECT_ROOT/bootstrap/pg_ring_state.env"
TCL_FILE="$PROJECT_ROOT/PnR/scripts/060_pg_mesh.tcl"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/pg_mesh"
RUN_DIR="$RUN_ROOT/$RUN_ID"
LOG="$RUN_DIR/icc2_shell.log"
STATE="$PROJECT_ROOT/bootstrap/pg_mesh_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$RING_STATE" "$TCL_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_061_MISSING_FILE=$required"
        exit 2
    fi
done

source "$RING_STATE"

if ! grep -q '^BLOCK_058_PG_RING_PASS$' "$SPI_PG_RING_LOG"; then
    echo "BLOCK_061_RING_NOT_PASS"
    exit 3
fi

if ! grep -q '^RING_MISSING_VIAS=0$' "$SPI_PG_RING_LOG"; then
    echo "BLOCK_061_RING_MISSING_VIA_BAD"
    exit 4
fi

if ! grep -q '^RING_PG_DRC=0$' "$SPI_PG_RING_LOG"; then
    echo "BLOCK_061_RING_DRC_BAD"
    exit 5
fi

if ! grep -q '^RING_VDD_RING_SHAPES=4$' "$SPI_PG_RING_LOG"; then
    echo "BLOCK_061_VDD_RING_COUNT_BAD"
    exit 6
fi

if ! grep -q '^RING_VSS_RING_SHAPES=4$' "$SPI_PG_RING_LOG"; then
    echo "BLOCK_061_VSS_RING_COUNT_BAD"
    exit 7
fi

if [[ ! -d "$SPI_PG_RING_DLIB" ]]; then
    echo "BLOCK_061_RING_DLIB_MISSING=$SPI_PG_RING_DLIB"
    exit 8
fi

if grep -Eq '(^|[[:space:]])create_pg_vias([[:space:]]|$)' "$TCL_FILE"; then
    echo "BLOCK_061_MANUAL_CREATE_PG_VIAS_FORBIDDEN"
    exit 9
fi

if grep -Eq '(^|[[:space:]])create_terminal([[:space:]]|$)' "$TCL_FILE"; then
    echo "BLOCK_061_CREATE_TERMINAL_FORBIDDEN"
    exit 10
fi

ICC2_BIN="$(command -v icc2_shell 2>/dev/null || true)"
if [[ -z "$ICC2_BIN" ]]; then
    echo "BLOCK_061_ICC2_SHELL_NOT_FOUND"
    exit 11
fi

if [[ -e "$RUN_DIR" ]]; then
    echo "BLOCK_061_RUN_DIR_COLLISION=$RUN_DIR"
    exit 12
fi

mkdir -p "$RUN_DIR/work"
cp -a "$SPI_PG_RING_DLIB" "$RUN_DIR/work/"
MESH_DLIB="$RUN_DIR/work/$(basename "$SPI_PG_RING_DLIB")"

if [[ ! -d "$MESH_DLIB" ]]; then
    echo "BLOCK_061_DLIB_COPY_FAILED=$MESH_DLIB"
    exit 13
fi

export SPI_PG_MESH_RUN_DIR="$RUN_DIR"
export SPI_PG_MESH_DLIB="$MESH_DLIB"

set +e
"$ICC2_BIN" -f "$TCL_FILE" 2>&1 | tee "$LOG"
icc2_rc=${PIPESTATUS[0]}
set -e

echo "ICC2_RC=$icc2_rc"
if [[ "$icc2_rc" -ne 0 ]]; then
    echo "BLOCK_061_ICC2_FAILED"
    exit 14
fi

if grep -Eq '^[[:space:]]*Error:' "$LOG"; then
    echo "BLOCK_061_ICC2_LOG_HAS_ERROR"
    exit 15
fi

if grep -Eq 'NDM-102|FRAM-054|PGR-599' "$LOG"; then
    echo "BLOCK_061_FORBIDDEN_PG_DIAGNOSTIC"
    exit 16
fi

if ! grep -q '^BLOCK_060_PG_MESH_PASS$' "$LOG"; then
    echo "BLOCK_061_MESH_MARKER_MISSING"
    exit 17
fi

expected_lines=(
    MESH_INPUT_CELLS=87
    MESH_INPUT_TOTAL_PORTS=27
    MESH_INPUT_SIGNAL_PORTS=25
    MESH_INPUT_PG_PORTS=2
    MESH_INPUT_CLOCKS=1
    MESH_INPUT_UNPLACED=0
    MESH_INPUT_VDD_TOTAL_SHAPES=12
    MESH_INPUT_VSS_TOTAL_SHAPES=11
    MESH_INPUT_VDD_RING_SHAPES=4
    MESH_INPUT_VSS_RING_SHAPES=4
    MESH_INPUT_VDD_VIAS=4
    MESH_INPUT_VSS_VIAS=4
    MESH_VDD_RING_SHAPES=4
    MESH_VSS_RING_SHAPES=4
    MESH_MANUAL_PG_VIAS_CREATED=NO
    MESH_TOP_TERMINALS_CREATED=NO
    MESH_MISSING_VIAS=0
    MESH_PG_DRC=0
    MESH_CONNECTIVITY_STATUS=SCOPED_PENDING_STITCHING_AND_TERMINALS
)

for expected in "${expected_lines[@]}"; do
    if ! grep -q "^${expected}$" "$LOG"; then
        echo "BLOCK_061_RESULT_CHECK_FAILED=$expected"
        exit 18
    fi
done

vdd_shapes="$(awk -F= '/^MESH_VDD_NEW_SHAPES=/ {value=$2} END {print value+0}' "$LOG")"
vss_shapes="$(awk -F= '/^MESH_VSS_NEW_SHAPES=/ {value=$2} END {print value+0}' "$LOG")"
vdd_vias="$(awk -F= '/^MESH_VDD_NEW_VIAS=/ {value=$2} END {print value+0}' "$LOG")"
vss_vias="$(awk -F= '/^MESH_VSS_NEW_VIAS=/ {value=$2} END {print value+0}' "$LOG")"

if [[ "$vdd_shapes" -lt 1 || "$vss_shapes" -lt 1 ]]; then
    echo "BLOCK_061_NEW_MESH_SHAPE_COUNT_BAD=VDD:$vdd_shapes,VSS:$vss_shapes"
    exit 19
fi

if [[ "$vdd_vias" -lt 1 || "$vss_vias" -lt 1 ]]; then
    echo "BLOCK_061_DEFAULT_MESH_VIA_COUNT_BAD=VDD:$vdd_vias,VSS:$vss_vias"
    exit 20
fi

reports=(
    "$RUN_DIR/reports/mesh_missing_vias.rpt"
    "$RUN_DIR/reports/mesh_pg_drc.rpt"
    "$RUN_DIR/reports/mesh_connectivity_scoped.rpt"
    "$RUN_DIR/reports/mesh_inventory.rpt"
    "$RUN_DIR/reports/mesh_legality.rpt"
)

for report in "${reports[@]}"; do
    if [[ ! -s "$report" ]]; then
        echo "BLOCK_061_REPORT_MISSING=$report"
        exit 21
    fi
done

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_PG_MESH_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_PG_MESH_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_PG_MESH_DLIB='%s'\n" "$MESH_DLIB" >> "$STATE"
printf "export SPI_PG_MESH_LOG='%s'\n" "$LOG" >> "$STATE"
printf "export SPI_PG_MESH_REPORT_DIR='%s'\n" "$RUN_DIR/reports" >> "$STATE"
printf "export SPI_PG_MESH_SCOPE='M1_RAILS_M5_M6_MESH_M7_M8_RING'\n" >> "$STATE"

echo "PG_MESH_RUN_DIR=$RUN_DIR"
echo "PG_MESH_DLIB=$MESH_DLIB"
echo "PG_MESH_STATE=$STATE"
echo "BLOCK_061_PG_MESH_PASS"
