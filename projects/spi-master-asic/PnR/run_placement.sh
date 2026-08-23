#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TCL_SCRIPT="$SCRIPT_DIR/scripts/03_placement.tcl"
DESIGN_LIB="$SCRIPT_DIR/work/spi_master.dlib"
REPORT_DIR="$SCRIPT_DIR/reports/Placement"
LOG_FILE="$REPORT_DIR/placement.log"
OK_MARKER="$SCRIPT_DIR/work/.placement_complete"
BAD_MARKER="$SCRIPT_DIR/work/.placement_failed"

if [[ -f "$PROJECT_ROOT/scripts/project_env.sh" ]]; then
    # shellcheck disable=SC1091
    source "$PROJECT_ROOT/scripts/project_env.sh"
elif [[ -f /home/share/Env/synopsys_setup.env ]]; then
    # shellcheck disable=SC1091
    source /home/share/Env/synopsys_setup.env
fi

for required in "$TCL_SCRIPT" "$DESIGN_LIB"; do
    if [[ ! -e "$required" ]]; then
        echo "ERROR: Missing placement input: $required" >&2
        exit 1
    fi
done

if grep -nE '^[[:space:]]*EOF\+?[[:space:]]*$' "$TCL_SCRIPT"; then
    echo "ERROR: Stray heredoc terminator found in $TCL_SCRIPT" >&2
    echo "The Tcl file must not contain EOF or EOF+ lines." >&2
    exit 1
fi

last_nonblank="$(awk 'NF {last=$0} END {print last}' "$TCL_SCRIPT" | tr -d '\r')"
if [[ "$last_nonblank" != "exit 0" ]]; then
    echo "ERROR: $TCL_SCRIPT is incomplete; expected final nonblank line: exit 0" >&2
    exit 1
fi

for required_token in \
    'place_opt' \
    'save_block' \
    'save_lib -all' \
    'SPI MASTER PLACEMENT COMPLETED'; do
    if ! grep -Fq "$required_token" "$TCL_SCRIPT"; then
        echo "ERROR: $TCL_SCRIPT is incomplete; missing token: $required_token" >&2
        exit 1
    fi
done

ICC2_BIN="${ICC2_BIN:-icc2_shell}"
if ! command -v "$ICC2_BIN" >/dev/null 2>&1; then
    echo "ERROR: ICC2 executable not found: $ICC2_BIN" >&2
    exit 1
fi

mkdir -p "$REPORT_DIR" "$SCRIPT_DIR/work"
rm -f "$OK_MARKER" "$BAD_MARKER"
cd "$SCRIPT_DIR"

echo "Starting ICC2 placement..."
echo "Tcl script    : $TCL_SCRIPT"
echo "Design library: $DESIGN_LIB"
echo "Log           : $LOG_FILE"

set +e
"$ICC2_BIN" -f "$TCL_SCRIPT" 2>&1 | tee "$LOG_FILE"
pipeline_status=("${PIPESTATUS[@]}")
set -e

icc2_status="${pipeline_status[0]}"
tee_status="${pipeline_status[1]}"

if ((tee_status != 0)); then
    echo "ERROR: tee could not write the placement log: $LOG_FILE" >&2
    exit 1
fi

if grep -Eq '\((FRAM-054|NDM-102)\)' "$LOG_FILE"; then
    echo "WARNING: NDM/technology mismatch detected (FRAM-054 or NDM-102)." >&2
    echo "Use files from the same SAED32 kit before signoff." >&2
    if [[ "${STRICT_TECH_CHECK:-0}" == "1" ]]; then
        exit 1
    fi
fi

if ((icc2_status != 0)); then
    echo "ERROR: ICC2 placement exited with status $icc2_status" >&2
    [[ -s "$BAD_MARKER" ]] && sed -n '1,80p' "$BAD_MARKER" >&2
    exit "$icc2_status"
fi

if grep -Eq '^[[:space:]]*(Error:|PLACEMENT_FATAL:)' "$LOG_FILE"; then
    echo "ERROR: ICC2 reported a Tcl/tool error; inspect $LOG_FILE" >&2
    exit 1
fi

marker_header="$(sed -n '1{s/\r$//;p;}' "$OK_MARKER" 2>/dev/null || true)"
if [[ ! -s "$OK_MARKER" ]] || \
   [[ "$marker_header" != "SPI MASTER PLACEMENT COMPLETED" ]]; then
    echo "ERROR: Placement success marker is missing or invalid: $OK_MARKER" >&2
    [[ -s "$BAD_MARKER" ]] && sed -n '1,80p' "$BAD_MARKER" >&2
    exit 1
fi

required_reports=(
    check_design_preplacement.rpt
    high_fanout_preplacement.rpt
    check_legality.rpt
    report_qor.summary.rpt
    report_timing.full.rpt
    report_constraints.rpt
    report_utilization.rpt
    report_congestion.rpt
)

for report in "${required_reports[@]}"; do
    if [[ ! -s "$REPORT_DIR/$report" ]]; then
        echo "ERROR: Missing or empty placement report: $REPORT_DIR/$report" >&2
        exit 1
    fi
done

echo "Placement run completed and the design block was saved."
echo "Review: $REPORT_DIR/check_legality.rpt"
echo "Review: $REPORT_DIR/report_timing.full.rpt"
echo "Review: $REPORT_DIR/report_constraints.rpt"
echo "Log   : $LOG_FILE"
echo "PLACEMENT_WRAPPER_COMPLETED"
exit 0
