#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
PG_STATE="$PROJECT_ROOT/bootstrap/pg_finish_state.env"
TCL_FILE="$PROJECT_ROOT/PnR/scripts/064_place_opt.tcl"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/place_opt"
RUN_DIR="$RUN_ROOT/$RUN_ID"
LOG="$RUN_DIR/icc2_shell.log"
STATE="$PROJECT_ROOT/bootstrap/place_opt_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$PG_STATE" "$TCL_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_065_MISSING_FILE=$required"
        exit 2
    fi
done

source "$PG_STATE"

if ! grep -q '^BLOCK_062_PG_FINISH_PASS$' "$SPI_PG_FINISH_LOG"; then
    echo "BLOCK_065_PG_STAGE_NOT_PASS"
    exit 3
fi

if ! grep -q '^FINISH_MISSING_VIAS=0$' "$SPI_PG_FINISH_LOG"; then
    echo "BLOCK_065_PG_MISSING_VIA_BAD"
    exit 4
fi

if ! grep -q '^FINISH_PG_DRC=0$' "$SPI_PG_FINISH_LOG"; then
    echo "BLOCK_065_PG_DRC_BAD"
    exit 5
fi

if ! grep -q '^FINISH_CONNECTIVITY_STATUS=SCOPED_FLOATING_PG_ACCEPTED_FOR_PLACE_OPT$' "$SPI_PG_FINISH_LOG"; then
    echo "BLOCK_065_PG_SCOPE_MARKER_BAD"
    exit 6
fi

if [[ ! -d "$SPI_PG_FINISH_DLIB" ]]; then
    echo "BLOCK_065_PG_DLIB_MISSING=$SPI_PG_FINISH_DLIB"
    exit 7
fi

ICC2_BIN="$(command -v icc2_shell 2>/dev/null || true)"
if [[ -z "$ICC2_BIN" ]]; then
    echo "BLOCK_065_ICC2_SHELL_NOT_FOUND"
    exit 8
fi

if [[ -e "$RUN_DIR" ]]; then
    echo "BLOCK_065_RUN_DIR_COLLISION=$RUN_DIR"
    exit 9
fi

mkdir -p "$RUN_DIR/work"
cp -a "$SPI_PG_FINISH_DLIB" "$RUN_DIR/work/"
PLACE_DLIB="$RUN_DIR/work/$(basename "$SPI_PG_FINISH_DLIB")"

if [[ ! -d "$PLACE_DLIB" ]]; then
    echo "BLOCK_065_DLIB_COPY_FAILED=$PLACE_DLIB"
    exit 10
fi

export SPI_PLACE_RUN_DIR="$RUN_DIR"
export SPI_PLACE_DLIB="$PLACE_DLIB"

set +e
"$ICC2_BIN" -f "$TCL_FILE" 2>&1 | tee "$LOG"
icc2_rc=${PIPESTATUS[0]}
set -e

echo "ICC2_RC=$icc2_rc"
if [[ "$icc2_rc" -ne 0 ]]; then
    echo "BLOCK_065_ICC2_FAILED"
    exit 11
fi

if grep -Eq '^[[:space:]]*Error:' "$LOG"; then
    echo "BLOCK_065_ICC2_LOG_HAS_ERROR"
    exit 12
fi

if grep -Eq 'NDM-102|FRAM-054|PGR-599' "$LOG"; then
    echo "BLOCK_065_FORBIDDEN_DIAGNOSTIC"
    exit 13
fi

if ! grep -q '^BLOCK_064_PLACE_OPT_PASS$' "$LOG"; then
    echo "BLOCK_065_PLACE_MARKER_MISSING"
    exit 14
fi

expected_lines=(
    PLACE_SOURCE_PG_STATUS=SCOPED_FLOATING_PG_189
    PLACE_INPUT_CELLS=87
    PLACE_INPUT_UNPLACED=0
    PLACE_INPUT_CLOCKS=1
    PLACE_INPUT_VDD_RING_SHAPES=4
    PLACE_INPUT_VSS_RING_SHAPES=4
    PLACE_INPUT_VDD_TERMINALS=0
    PLACE_INPUT_VSS_TERMINALS=0
    PLACE_OPT_START
    PLACE_OPT_COMMAND_DONE
    PLACE_FINAL_UNPLACED=0
    PLACE_FINAL_VDD_RING_SHAPES=4
    PLACE_FINAL_VSS_RING_SHAPES=4
    PLACE_FINAL_VDD_TERMINALS=0
    PLACE_FINAL_VSS_TERMINALS=0
    PLACE_LEGALITY=1
    PLACE_PG_MISSING_VIAS=0
    PLACE_PG_DRC=0
    PLACE_PG_CONNECTIVITY_STATUS=SCOPED_PENDING_NOT_SIGNOFF
)

for expected in "${expected_lines[@]}"; do
    if ! grep -q "^${expected}$" "$LOG"; then
        echo "BLOCK_065_RESULT_CHECK_FAILED=$expected"
        exit 15
    fi
done

final_cells="$(awk -F= '/^PLACE_FINAL_CELLS=/ {value=$2} END {print value+0}' "$LOG")"
if [[ "$final_cells" -lt 87 ]]; then
    echo "BLOCK_065_FINAL_CELL_COUNT_BAD=$final_cells"
    exit 16
fi

reports=(
    "$RUN_DIR/reports/pre_place_qor.rpt"
    "$RUN_DIR/reports/pre_place_check_design.rpt"
    "$RUN_DIR/reports/post_place_legality.rpt"
    "$RUN_DIR/reports/post_place_qor.rpt"
    "$RUN_DIR/reports/post_place_timing_max.rpt"
    "$RUN_DIR/reports/post_place_constraints.rpt"
    "$RUN_DIR/reports/post_place_utilization.rpt"
    "$RUN_DIR/reports/post_place_congestion.rpt"
    "$RUN_DIR/reports/post_place_pg_missing_vias.rpt"
    "$RUN_DIR/reports/post_place_pg_drc.rpt"
    "$RUN_DIR/reports/post_place_pg_connectivity_scoped.rpt"
)

for report in "${reports[@]}"; do
    if [[ ! -s "$report" ]]; then
        echo "BLOCK_065_REPORT_MISSING=$report"
        exit 17
    fi
done

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_PLACE_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_PLACE_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_PLACE_DLIB='%s'\n" "$PLACE_DLIB" >> "$STATE"
printf "export SPI_PLACE_LOG='%s'\n" "$LOG" >> "$STATE"
printf "export SPI_PLACE_REPORT_DIR='%s'\n" "$RUN_DIR/reports" >> "$STATE"
printf "export SPI_PLACE_PG_SCOPE='SCOPED_PENDING_NOT_SIGNOFF'\n" >> "$STATE"

echo "PLACE_RUN_DIR=$RUN_DIR"
echo "PLACE_DLIB=$PLACE_DLIB"
echo "PLACE_STATE=$STATE"
echo "BLOCK_065_PLACE_OPT_PASS"
