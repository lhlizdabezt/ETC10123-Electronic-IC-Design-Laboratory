#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
PLACE_STATE="$PROJECT_ROOT/bootstrap/place_opt_state.env"
TCL_FILE="$PROJECT_ROOT/PnR/scripts/066_clock_opt.tcl"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/clock_opt"
RUN_DIR="$RUN_ROOT/$RUN_ID"
LOG="$RUN_DIR/icc2_shell.log"
STATE="$PROJECT_ROOT/bootstrap/clock_opt_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$PLACE_STATE" "$TCL_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_067_MISSING_FILE=$required"
        exit 2
    fi
done

source "$PLACE_STATE"

required_place_markers=(
    BLOCK_064_PLACE_OPT_PASS
    PLACE_OPT_COMMAND_DONE
    PLACE_FINAL_UNPLACED=0
    PLACE_LEGALITY=1
    PLACE_PG_MISSING_VIAS=0
    PLACE_PG_DRC=0
    PLACE_PG_CONNECTIVITY_STATUS=SCOPED_PENDING_NOT_SIGNOFF
)

for marker in "${required_place_markers[@]}"; do
    if ! grep -q "^${marker}$" "$SPI_PLACE_LOG"; then
        echo "BLOCK_067_PLACE_PREREQUISITE_BAD=$marker"
        exit 3
    fi
done

if [[ ! -d "$SPI_PLACE_DLIB" ]]; then
    echo "BLOCK_067_PLACE_DLIB_MISSING=$SPI_PLACE_DLIB"
    exit 4
fi

ICC2_BIN="$(command -v icc2_shell 2>/dev/null || true)"
if [[ -z "$ICC2_BIN" ]]; then
    echo "BLOCK_067_ICC2_SHELL_NOT_FOUND"
    exit 5
fi

if [[ -e "$RUN_DIR" ]]; then
    echo "BLOCK_067_RUN_DIR_COLLISION=$RUN_DIR"
    exit 6
fi

mkdir -p "$RUN_DIR/work"
cp -a "$SPI_PLACE_DLIB" "$RUN_DIR/work/"
CTS_DLIB="$RUN_DIR/work/$(basename "$SPI_PLACE_DLIB")"

if [[ ! -d "$CTS_DLIB" ]]; then
    echo "BLOCK_067_DLIB_COPY_FAILED=$CTS_DLIB"
    exit 7
fi

export SPI_CTS_RUN_DIR="$RUN_DIR"
export SPI_CTS_DLIB="$CTS_DLIB"

set +e
"$ICC2_BIN" -f "$TCL_FILE" 2>&1 | tee "$LOG"
icc2_rc=${PIPESTATUS[0]}
set -e

echo "ICC2_RC=$icc2_rc"
if [[ "$icc2_rc" -ne 0 ]]; then
    echo "BLOCK_067_ICC2_FAILED"
    exit 8
fi

if grep -Eq '^[[:space:]]*Error:' "$LOG"; then
    echo "BLOCK_067_ICC2_LOG_HAS_ERROR"
    exit 9
fi

if grep -Eq 'NDM-102|FRAM-054|PGR-599' "$LOG"; then
    echo "BLOCK_067_FORBIDDEN_DIAGNOSTIC"
    exit 10
fi

if ! grep -q '^BLOCK_066_CLOCK_OPT_PASS$' "$LOG"; then
    echo "BLOCK_067_CTS_MARKER_MISSING"
    exit 11
fi

expected_lines=(
    CTS_SOURCE=BLOCK_064_PLACEMENT_COPY
    CTS_SOURCE_PG_STATUS=SCOPED_PENDING_NOT_SIGNOFF
    CTS_INPUT_UNPLACED=0
    CTS_INPUT_CLOCKS=1
    CTS_INPUT_VDD_RING_SHAPES=4
    CTS_INPUT_VSS_RING_SHAPES=4
    CTS_TARGET_SKEW=0.05
    CTS_DERIVE_CLOCK_CELL_REFERENCES=PASS
    CTS_CCD=ENABLED
    CTS_CLOCK_OPT_START
    CTS_CLOCK_OPT_RETURN=1
    CTS_CLOCK_OPT_COMMAND_DONE
    CTS_FINAL_UNPLACED=0
    CTS_FINAL_VDD_RING_SHAPES=4
    CTS_FINAL_VSS_RING_SHAPES=4
    CTS_LEGALITY=1
    CTS_PG_MISSING_VIAS=0
    CTS_PG_DRC=0
    CTS_PG_CONNECTIVITY_STATUS=SCOPED_PENDING_NOT_SIGNOFF
)

for expected in "${expected_lines[@]}"; do
    if ! grep -q "^${expected}$" "$LOG"; then
        echo "BLOCK_067_RESULT_CHECK_FAILED=$expected"
        exit 12
    fi
done

input_cells="$(awk -F= '/^CTS_INPUT_CELLS=/ {value=$2} END {print value+0}' "$LOG")"
final_cells="$(awk -F= '/^CTS_FINAL_CELLS=/ {value=$2} END {print value+0}' "$LOG")"
setup_slack="$(awk -F= '/^CTS_SETUP_SLACK=/ {value=$2} END {print value}' "$LOG")"
hold_slack="$(awk -F= '/^CTS_HOLD_SLACK=/ {value=$2} END {print value}' "$LOG")"

if [[ "$input_cells" -lt 87 || "$final_cells" -lt "$input_cells" ]]; then
    echo "BLOCK_067_CELL_COUNT_BAD=input_${input_cells}_final_${final_cells}"
    exit 13
fi

if [[ -z "$setup_slack" ]] || ! awk -v value="$setup_slack" 'BEGIN {exit !(value >= 0.0)}'; then
    echo "BLOCK_067_SETUP_TIMING_BAD=$setup_slack"
    exit 14
fi

if [[ -z "$hold_slack" ]] || ! awk -v value="$hold_slack" 'BEGIN {exit !(value >= 0.0)}'; then
    echo "BLOCK_067_HOLD_TIMING_BAD=$hold_slack"
    exit 15
fi

reports=(
    "$RUN_DIR/reports/pre_cts_qor.rpt"
    "$RUN_DIR/reports/pre_cts_clock_structure.rpt"
    "$RUN_DIR/reports/pre_cts_check_clock_trees.rpt"
    "$RUN_DIR/reports/pre_cts_clock_settings.rpt"
    "$RUN_DIR/reports/pre_cts_clock_routing_rules.rpt"
    "$RUN_DIR/reports/post_cts_qor.rpt"
    "$RUN_DIR/reports/post_cts_clock_structure.rpt"
    "$RUN_DIR/reports/post_cts_clock_skew.rpt"
    "$RUN_DIR/reports/post_cts_clock_settings.rpt"
    "$RUN_DIR/reports/post_cts_timing_setup.rpt"
    "$RUN_DIR/reports/post_cts_timing_hold.rpt"
    "$RUN_DIR/reports/post_cts_constraints.rpt"
    "$RUN_DIR/reports/post_cts_max_transition.rpt"
    "$RUN_DIR/reports/post_cts_check_clock_trees.rpt"
    "$RUN_DIR/reports/post_cts_legality.rpt"
    "$RUN_DIR/reports/post_cts_congestion.rpt"
    "$RUN_DIR/reports/post_cts_pg_missing_vias.rpt"
    "$RUN_DIR/reports/post_cts_pg_drc.rpt"
    "$RUN_DIR/reports/post_cts_pg_connectivity_scoped.rpt"
    "$RUN_DIR/output/spi_master_cts.def"
    "$RUN_DIR/cts_leq_set.tcl"
)

for report in "${reports[@]}"; do
    if [[ ! -s "$report" ]]; then
        echo "BLOCK_067_REPORT_MISSING=$report"
        exit 16
    fi
done

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_CTS_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_CTS_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_CTS_DLIB='%s'\n" "$CTS_DLIB" >> "$STATE"
printf "export SPI_CTS_LOG='%s'\n" "$LOG" >> "$STATE"
printf "export SPI_CTS_REPORT_DIR='%s'\n" "$RUN_DIR/reports" >> "$STATE"
printf "export SPI_CTS_OUTPUT_DIR='%s'\n" "$RUN_DIR/output" >> "$STATE"
printf "export SPI_CTS_SETUP_SLACK='%s'\n" "$setup_slack" >> "$STATE"
printf "export SPI_CTS_HOLD_SLACK='%s'\n" "$hold_slack" >> "$STATE"
printf "export SPI_CTS_PG_SCOPE='SCOPED_PENDING_NOT_SIGNOFF'\n" >> "$STATE"

echo "CTS_RUN_DIR=$RUN_DIR"
echo "CTS_DLIB=$CTS_DLIB"
echo "CTS_SETUP_SLACK=$setup_slack"
echo "CTS_HOLD_SLACK=$hold_slack"
echo "CTS_STATE=$STATE"
echo "BLOCK_067_CLOCK_OPT_PASS"
