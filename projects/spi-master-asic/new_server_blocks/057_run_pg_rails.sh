#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
FLOORPLAN_STATE="$PROJECT_ROOT/bootstrap/floorplan_state.env"
PROBE_STATE="$PROJECT_ROOT/bootstrap/pg_probe_state.env"
TCL_FILE="$PROJECT_ROOT/PnR/scripts/056_pg_rails.tcl"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/pg_rails"
RUN_DIR="$RUN_ROOT/$RUN_ID"
LOG="$RUN_DIR/icc2_shell.log"
STATE="$PROJECT_ROOT/bootstrap/pg_rails_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$FLOORPLAN_STATE" "$PROBE_STATE" "$TCL_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_057_MISSING_FILE=$required"
        exit 2
    fi
done

source "$FLOORPLAN_STATE"
source "$PROBE_STATE"

if ! grep -q '^BLOCK_052_FLOORPLAN_PASS$' "$SPI_FLOORPLAN_LOG"; then
    echo "BLOCK_057_FLOORPLAN_NOT_PASS"
    exit 3
fi

if ! grep -q '^BLOCK_054_PG_PROBE_PASS$' "$SPI_PG_PROBE_LOG"; then
    echo "BLOCK_057_PG_PROBE_NOT_PASS"
    exit 4
fi

if ! grep -q '^PG_PROBE_MUTATION=NONE$' "$SPI_PG_PROBE_LOG"; then
    echo "BLOCK_057_PG_PROBE_MUTATION_BAD"
    exit 5
fi

if [[ ! -d "$SPI_FLOORPLAN_DLIB" ]]; then
    echo "BLOCK_057_FLOORPLAN_DLIB_MISSING=$SPI_FLOORPLAN_DLIB"
    exit 6
fi

ICC2_BIN="$(command -v icc2_shell 2>/dev/null || true)"
if [[ -z "$ICC2_BIN" ]]; then
    echo "BLOCK_057_ICC2_SHELL_NOT_FOUND"
    exit 7
fi

if [[ -e "$RUN_DIR" ]]; then
    echo "BLOCK_057_RUN_DIR_COLLISION=$RUN_DIR"
    exit 8
fi

mkdir -p "$RUN_DIR/work"
cp -a "$SPI_FLOORPLAN_DLIB" "$RUN_DIR/work/"
RAILS_DLIB="$RUN_DIR/work/$(basename "$SPI_FLOORPLAN_DLIB")"

if [[ ! -d "$RAILS_DLIB" ]]; then
    echo "BLOCK_057_DLIB_COPY_FAILED=$RAILS_DLIB"
    exit 9
fi

export SPI_PG_RAILS_RUN_DIR="$RUN_DIR"
export SPI_PG_RAILS_DLIB="$RAILS_DLIB"

set +e
"$ICC2_BIN" -f "$TCL_FILE" 2>&1 | tee "$LOG"
icc2_rc=${PIPESTATUS[0]}
set -e

echo "ICC2_RC=$icc2_rc"
if [[ "$icc2_rc" -ne 0 ]]; then
    echo "BLOCK_057_ICC2_FAILED"
    exit 10
fi

if grep -Eq '^[[:space:]]*Error:' "$LOG"; then
    echo "BLOCK_057_ICC2_LOG_HAS_ERROR"
    exit 11
fi

if grep -Eq 'NDM-102|FRAM-054|PGR-599' "$LOG"; then
    echo "BLOCK_057_FORBIDDEN_PG_DIAGNOSTIC"
    exit 12
fi

if ! grep -q '^BLOCK_056_PG_RAILS_PASS$' "$LOG"; then
    echo "BLOCK_057_RAILS_MARKER_MISSING"
    exit 13
fi

expected_lines=(
    RAILS_VDD_NETS=1
    RAILS_VSS_NETS=1
    RAILS_RING_CREATED=NO
    RAILS_MESH_CREATED=NO
    RAILS_VIA_LADDER_CREATED=NO
    RAILS_MISSING_VIAS=0
    RAILS_PG_DRC=0
    RAILS_CONNECTIVITY_STATUS=SCOPED_NOT_SIGNOFF_UNTIL_MESH
)

for expected in "${expected_lines[@]}"; do
    if ! grep -q "^${expected}$" "$LOG"; then
        echo "BLOCK_057_RESULT_CHECK_FAILED=$expected"
        exit 14
    fi
done

vdd_rails="$(awk -F= '/^RAILS_VDD_M1_RAIL_SHAPES=/ {value=$2} END {print value+0}' "$LOG")"
vss_rails="$(awk -F= '/^RAILS_VSS_M1_RAIL_SHAPES=/ {value=$2} END {print value+0}' "$LOG")"
if [[ "$vdd_rails" -lt 1 || "$vss_rails" -lt 1 ]]; then
    echo "BLOCK_057_RAIL_SHAPE_COUNT_BAD=VDD:$vdd_rails,VSS:$vss_rails"
    exit 15
fi

reports=(
    "$RUN_DIR/reports/rails_missing_vias.rpt"
    "$RUN_DIR/reports/rails_pg_drc.rpt"
    "$RUN_DIR/reports/rails_connectivity_scoped.rpt"
    "$RUN_DIR/reports/rails_inventory.rpt"
    "$RUN_DIR/reports/rails_legality.rpt"
)

for report in "${reports[@]}"; do
    if [[ ! -s "$report" ]]; then
        echo "BLOCK_057_REPORT_MISSING=$report"
        exit 16
    fi
done

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_PG_RAILS_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_PG_RAILS_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_PG_RAILS_DLIB='%s'\n" "$RAILS_DLIB" >> "$STATE"
printf "export SPI_PG_RAILS_LOG='%s'\n" "$LOG" >> "$STATE"
printf "export SPI_PG_RAILS_REPORT_DIR='%s'\n" "$RUN_DIR/reports" >> "$STATE"
printf "export SPI_PG_RAILS_SCOPE='M1_STD_CELL_RAILS_ONLY'\n" >> "$STATE"

echo "PG_RAILS_RUN_DIR=$RUN_DIR"
echo "PG_RAILS_DLIB=$RAILS_DLIB"
echo "PG_RAILS_STATE=$STATE"
echo "BLOCK_057_PG_RAILS_PASS"
