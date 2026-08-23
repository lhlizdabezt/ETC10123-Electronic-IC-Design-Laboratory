#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
MESH_STATE="$PROJECT_ROOT/bootstrap/pg_mesh_state.env"
TCL_FILE="$PROJECT_ROOT/PnR/scripts/062_pg_finish.tcl"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/pg_finish"
RUN_DIR="$RUN_ROOT/$RUN_ID"
LOG="$RUN_DIR/icc2_shell.log"
STATE="$PROJECT_ROOT/bootstrap/pg_finish_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$MESH_STATE" "$TCL_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_063_MISSING_FILE=$required"
        exit 2
    fi
done

source "$MESH_STATE"

if ! grep -q '^BLOCK_060_PG_MESH_PASS$' "$SPI_PG_MESH_LOG"; then
    echo "BLOCK_063_MESH_NOT_PASS"
    exit 3
fi

if ! grep -q '^MESH_MISSING_VIAS=0$' "$SPI_PG_MESH_LOG"; then
    echo "BLOCK_063_MESH_MISSING_VIA_BAD"
    exit 4
fi

if ! grep -q '^MESH_PG_DRC=0$' "$SPI_PG_MESH_LOG"; then
    echo "BLOCK_063_MESH_DRC_BAD"
    exit 5
fi

if [[ ! -d "$SPI_PG_MESH_DLIB" ]]; then
    echo "BLOCK_063_MESH_DLIB_MISSING=$SPI_PG_MESH_DLIB"
    exit 6
fi

if grep -q 'check_but_no_fix' "$TCL_FILE"; then
    echo "BLOCK_063_UNSAFE_DRC_MODE_FORBIDDEN"
    exit 9
fi

ICC2_BIN="$(command -v icc2_shell 2>/dev/null || true)"
if [[ -z "$ICC2_BIN" ]]; then
    echo "BLOCK_063_ICC2_SHELL_NOT_FOUND"
    exit 10
fi

if [[ -e "$RUN_DIR" ]]; then
    echo "BLOCK_063_RUN_DIR_COLLISION=$RUN_DIR"
    exit 11
fi

mkdir -p "$RUN_DIR/work"
cp -a "$SPI_PG_MESH_DLIB" "$RUN_DIR/work/"
FINISH_DLIB="$RUN_DIR/work/$(basename "$SPI_PG_MESH_DLIB")"

if [[ ! -d "$FINISH_DLIB" ]]; then
    echo "BLOCK_063_DLIB_COPY_FAILED=$FINISH_DLIB"
    exit 12
fi

export SPI_PG_FINISH_RUN_DIR="$RUN_DIR"
export SPI_PG_FINISH_DLIB="$FINISH_DLIB"

set +e
"$ICC2_BIN" -f "$TCL_FILE" 2>&1 | tee "$LOG"
icc2_rc=${PIPESTATUS[0]}
set -e

echo "ICC2_RC=$icc2_rc"
if [[ "$icc2_rc" -ne 0 ]]; then
    echo "BLOCK_063_ICC2_FAILED"
    exit 13
fi

if grep -Eq '^[[:space:]]*Error:' "$LOG"; then
    echo "BLOCK_063_ICC2_LOG_HAS_ERROR"
    exit 14
fi

if grep -Eq 'NDM-102|FRAM-054|PGR-599' "$LOG"; then
    echo "BLOCK_063_FORBIDDEN_PG_DIAGNOSTIC"
    exit 15
fi

if ! grep -q '^BLOCK_062_PG_FINISH_PASS$' "$LOG"; then
    echo "BLOCK_063_FINISH_MARKER_MISSING"
    exit 16
fi

expected_lines=(
    FINISH_INPUT_VDD_SHAPES=18
    FINISH_INPUT_VSS_SHAPES=15
    FINISH_INPUT_VDD_RING_SHAPES=4
    FINISH_INPUT_VSS_RING_SHAPES=4
    FINISH_INPUT_VDD_VIAS=37
    FINISH_INPUT_VSS_VIAS=24
    FINISH_INPUT_VDD_TERMINALS=0
    FINISH_INPUT_VSS_TERMINALS=0
    FINISH_VDD_RING_SHAPES=4
    FINISH_VSS_RING_SHAPES=4
    FINISH_VDD_TERMINALS=1
    FINISH_VSS_TERMINALS=1
    FINISH_STITCH_SCOPE=SKIPPED_PGR_051
    FINISH_BROAD_CREATE_PG_VIAS_USED=NO
    FINISH_TARGETED_STITCH_SKIPPED=PGR_051_DRC_REJECTED
    FINISH_MISSING_VIAS=0
    FINISH_PG_DRC=0
    FINISH_CONNECTIVITY_STATUS=SCOPED_FLOATING_PG_ACCEPTED_FOR_PLACE_OPT
)

for expected in "${expected_lines[@]}"; do
    if ! grep -q "^${expected}$" "$LOG"; then
        echo "BLOCK_063_RESULT_CHECK_FAILED=$expected"
        exit 17
    fi
done

reports=(
    "$RUN_DIR/reports/terminal_only_connectivity.rpt"
    "$RUN_DIR/reports/finish_missing_vias.rpt"
    "$RUN_DIR/reports/finish_pg_drc.rpt"
    "$RUN_DIR/reports/finish_connectivity_all.rpt"
    "$RUN_DIR/reports/finish_inventory.rpt"
    "$RUN_DIR/reports/finish_legality.rpt"
)

for report in "${reports[@]}"; do
    if [[ ! -s "$report" ]]; then
        echo "BLOCK_063_REPORT_MISSING=$report"
        exit 19
    fi
done

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_PG_FINISH_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_PG_FINISH_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_PG_FINISH_DLIB='%s'\n" "$FINISH_DLIB" >> "$STATE"
printf "export SPI_PG_FINISH_LOG='%s'\n" "$LOG" >> "$STATE"
printf "export SPI_PG_FINISH_REPORT_DIR='%s'\n" "$RUN_DIR/reports" >> "$STATE"
printf "export SPI_PG_FINISH_SCOPE='SCOPED_M1_M5_M6_M7_M8_PG_WITH_TERMINALS'\n" >> "$STATE"

echo "PG_FINISH_RUN_DIR=$RUN_DIR"
echo "PG_FINISH_DLIB=$FINISH_DLIB"
echo "PG_FINISH_STATE=$STATE"
echo "BLOCK_063_PG_FINISH_PASS"
