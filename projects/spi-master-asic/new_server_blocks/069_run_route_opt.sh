#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
CTS_STATE="$PROJECT_ROOT/bootstrap/clock_opt_state.env"
TCL_FILE="$PROJECT_ROOT/PnR/scripts/068_route_opt.tcl"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/route_opt"
RUN_DIR="$RUN_ROOT/$RUN_ID"
LOG="$RUN_DIR/icc2_shell.log"
STATE="$PROJECT_ROOT/bootstrap/route_opt_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$CTS_STATE" "$TCL_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_069_MISSING_FILE=$required"
        exit 2
    fi
done

source "$CTS_STATE"

required_cts_markers=(
    BLOCK_066_CLOCK_OPT_PASS
    CTS_CLOCK_OPT_RETURN=1
    CTS_CLOCK_OPT_COMMAND_DONE
    CTS_FINAL_UNPLACED=0
    CTS_LEGALITY=1
    CTS_PG_MISSING_VIAS=0
    CTS_PG_DRC=0
    CTS_PG_CONNECTIVITY_STATUS=SCOPED_PENDING_NOT_SIGNOFF
)

for marker in "${required_cts_markers[@]}"; do
    if ! grep -q "^${marker}$" "$SPI_CTS_LOG"; then
        echo "BLOCK_069_CTS_PREREQUISITE_BAD=$marker"
        exit 3
    fi
done

cts_setup="$(awk -F= '/^CTS_SETUP_SLACK=/ {value=$2} END {print value}' "$SPI_CTS_LOG")"
cts_hold="$(awk -F= '/^CTS_HOLD_SLACK=/ {value=$2} END {print value}' "$SPI_CTS_LOG")"
if [[ -z "$cts_setup" || -z "$cts_hold" ]]; then
    echo "BLOCK_069_CTS_TIMING_MARKER_MISSING"
    exit 4
fi
if ! awk -v setup="$cts_setup" -v hold="$cts_hold" 'BEGIN {exit !(setup >= 0.0 && hold >= 0.0)}'; then
    echo "BLOCK_069_CTS_TIMING_NOT_CLEAN=setup_${cts_setup}_hold_${cts_hold}"
    exit 5
fi

if [[ ! -d "$SPI_CTS_DLIB" ]]; then
    echo "BLOCK_069_CTS_DLIB_MISSING=$SPI_CTS_DLIB"
    exit 6
fi

antenna_candidates=(
    "$PROJECT_ROOT/Lib/tech/milkyway/saed32nm_ant_1p9m.tcl"
    /home/share/PDK/TH_TKVM_CLC/Digital_Synopsys/Lib/tech/milkyway/saed32nm_ant_1p9m.tcl
    /home/share/PDK/Synopsys/SAED32_EDK/tech/milkyway/saed32nm_ant_1p9m.tcl
    /home/share/TH_TKVM_CLC/Digital_Synopsys/Lib/tech/milkyway/saed32nm_ant_1p9m.tcl
    /home/share/Exam_Design/ref/tech/saed32nm_ant_1p9m.tcl
)

ANTENNA_TCL=""
for candidate in "${antenna_candidates[@]}"; do
    if [[ -s "$candidate" ]]; then
        ANTENNA_TCL="$candidate"
        break
    fi
done
if [[ -z "$ANTENNA_TCL" ]]; then
    echo "BLOCK_069_ANTENNA_TCL_NOT_FOUND"
    exit 7
fi

ICC2_BIN="$(command -v icc2_shell 2>/dev/null || true)"
if [[ -z "$ICC2_BIN" ]]; then
    echo "BLOCK_069_ICC2_SHELL_NOT_FOUND"
    exit 8
fi

if [[ -e "$RUN_DIR" ]]; then
    echo "BLOCK_069_RUN_DIR_COLLISION=$RUN_DIR"
    exit 9
fi

mkdir -p "$RUN_DIR/work"
cp -a "$SPI_CTS_DLIB" "$RUN_DIR/work/"
ROUTE_DLIB="$RUN_DIR/work/$(basename "$SPI_CTS_DLIB")"

if [[ ! -d "$ROUTE_DLIB" ]]; then
    echo "BLOCK_069_DLIB_COPY_FAILED=$ROUTE_DLIB"
    exit 10
fi

export SPI_ROUTE_RUN_DIR="$RUN_DIR"
export SPI_ROUTE_DLIB="$ROUTE_DLIB"
export SPI_ROUTE_ANTENNA_TCL="$ANTENNA_TCL"

set +e
"$ICC2_BIN" -f "$TCL_FILE" 2>&1 | tee "$LOG"
icc2_rc=${PIPESTATUS[0]}
set -e

echo "ICC2_RC=$icc2_rc"
if [[ "$icc2_rc" -ne 0 ]]; then
    echo "BLOCK_069_ICC2_FAILED"
    exit 11
fi

if grep -Eq '^[[:space:]]*Error:' "$LOG"; then
    echo "BLOCK_069_ICC2_LOG_HAS_ERROR"
    exit 12
fi

if grep -Eq 'NDM-102|FRAM-054|PGR-599' "$LOG"; then
    echo "BLOCK_069_FORBIDDEN_DIAGNOSTIC"
    exit 13
fi

if ! grep -q '^BLOCK_068_ROUTE_OPT_PASS$' "$LOG"; then
    echo "BLOCK_069_ROUTE_MARKER_MISSING"
    exit 14
fi

expected_lines=(
    ROUTE_SOURCE=BLOCK_066_CTS_COPY
    ROUTE_SOURCE_PG_STATUS=SCOPED_PENDING_NOT_SIGNOFF
    ROUTE_INPUT_UNPLACED=0
    ROUTE_INPUT_CLOCKS=1
    ROUTE_INPUT_VDD_RING_SHAPES=4
    ROUTE_INPUT_VSS_RING_SHAPES=4
    ROUTE_ANTENNA_RULES=LOADED
    ROUTE_OPTIONS_READY
    ROUTE_AUTO_START
    ROUTE_AUTO_COMMAND_DONE
    ROUTE_OPT_START
    ROUTE_OPT_RETURN=1
    ROUTE_OPT_COMMAND_DONE
    ROUTE_OPEN_NETS=0
    ROUTE_DRC=0
    ROUTE_ANTENNA=0
    ROUTE_FINAL_UNPLACED=0
    ROUTE_FINAL_VDD_RING_SHAPES=4
    ROUTE_FINAL_VSS_RING_SHAPES=4
    ROUTE_LEGALITY=1
    ROUTE_PG_MISSING_VIAS=0
    ROUTE_PG_DRC=0
    ROUTE_PG_CONNECTIVITY_STATUS=SCOPED_PENDING_NOT_SIGNOFF
    ROUTE_INTERNAL_LVS_STATUS=SCOPED_CHECK_NOT_EXTRACTED_LVS
)

for expected in "${expected_lines[@]}"; do
    if ! grep -q "^${expected}$" "$LOG"; then
        echo "BLOCK_069_RESULT_CHECK_FAILED=$expected"
        exit 15
    fi
done

input_cells="$(awk -F= '/^ROUTE_INPUT_CELLS=/ {value=$2} END {print value+0}' "$LOG")"
final_cells="$(awk -F= '/^ROUTE_FINAL_CELLS=/ {value=$2} END {print value+0}' "$LOG")"
setup_slack="$(awk -F= '/^ROUTE_SETUP_SLACK=/ {value=$2} END {print value}' "$LOG")"
hold_slack="$(awk -F= '/^ROUTE_HOLD_SLACK=/ {value=$2} END {print value}' "$LOG")"

if [[ "$input_cells" -lt 87 || "$final_cells" -lt "$input_cells" ]]; then
    echo "BLOCK_069_CELL_COUNT_BAD=input_${input_cells}_final_${final_cells}"
    exit 16
fi
if [[ -z "$setup_slack" ]] || ! awk -v value="$setup_slack" 'BEGIN {exit !(value >= 0.0)}'; then
    echo "BLOCK_069_SETUP_TIMING_BAD=$setup_slack"
    exit 17
fi
if [[ -z "$hold_slack" ]] || ! awk -v value="$hold_slack" 'BEGIN {exit !(value >= 0.0)}'; then
    echo "BLOCK_069_HOLD_TIMING_BAD=$hold_slack"
    exit 18
fi

reports=(
    "$RUN_DIR/reports/pre_route_check_design.rpt"
    "$RUN_DIR/reports/pre_route_qor.rpt"
    "$RUN_DIR/reports/pre_route_clock_latency.rpt"
    "$RUN_DIR/reports/post_route_check_routes_initial.rpt"
    "$RUN_DIR/reports/post_route_check_routes_final.rpt"
    "$RUN_DIR/reports/post_route_qor.rpt"
    "$RUN_DIR/reports/post_route_timing_setup.rpt"
    "$RUN_DIR/reports/post_route_timing_hold.rpt"
    "$RUN_DIR/reports/post_route_constraints.rpt"
    "$RUN_DIR/reports/post_route_max_transition.rpt"
    "$RUN_DIR/reports/post_route_max_capacitance.rpt"
    "$RUN_DIR/reports/post_route_clock_structure.rpt"
    "$RUN_DIR/reports/post_route_clock_skew.rpt"
    "$RUN_DIR/reports/post_route_legality.rpt"
    "$RUN_DIR/reports/post_route_internal_lvs_scoped.rpt"
    "$RUN_DIR/reports/post_route_pg_missing_vias.rpt"
    "$RUN_DIR/reports/post_route_pg_drc.rpt"
    "$RUN_DIR/reports/post_route_pg_connectivity_scoped.rpt"
    "$RUN_DIR/output/spi_master_route.def"
)

for report in "${reports[@]}"; do
    if [[ ! -s "$report" ]]; then
        echo "BLOCK_069_REPORT_MISSING=$report"
        exit 19
    fi
done

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_ROUTE_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_ROUTE_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_ROUTE_DLIB='%s'\n" "$ROUTE_DLIB" >> "$STATE"
printf "export SPI_ROUTE_LOG='%s'\n" "$LOG" >> "$STATE"
printf "export SPI_ROUTE_REPORT_DIR='%s'\n" "$RUN_DIR/reports" >> "$STATE"
printf "export SPI_ROUTE_OUTPUT_DIR='%s'\n" "$RUN_DIR/output" >> "$STATE"
printf "export SPI_ROUTE_SETUP_SLACK='%s'\n" "$setup_slack" >> "$STATE"
printf "export SPI_ROUTE_HOLD_SLACK='%s'\n" "$hold_slack" >> "$STATE"
printf "export SPI_ROUTE_PG_SCOPE='SCOPED_PENDING_NOT_SIGNOFF'\n" >> "$STATE"
printf "export SPI_ROUTE_LVS_SCOPE='SCOPED_INTERNAL_NOT_EXTRACTED_LVS'\n" >> "$STATE"

echo "ROUTE_RUN_DIR=$RUN_DIR"
echo "ROUTE_DLIB=$ROUTE_DLIB"
echo "ROUTE_SETUP_SLACK=$setup_slack"
echo "ROUTE_HOLD_SLACK=$hold_slack"
echo "ROUTE_STATE=$STATE"
echo "BLOCK_069_ROUTE_OPT_PASS"
