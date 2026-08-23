#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
SYN_STATE="$PROJECT_ROOT/bootstrap/syn_state.env"
TCL_FILE="$PROJECT_ROOT/Formal/Post_syn/scripts/030_formal_syn.tcl"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/formal_syn"
RUN_DIR="$RUN_ROOT/$RUN_ID"
STATE="$PROJECT_ROOT/bootstrap/formal_syn_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$SYN_STATE" "$TCL_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_031_MISSING_FILE=$required"
        exit 2
    fi
done

source "$SYN_STATE"

for required in "$SPI_SYN_NETLIST" "$SPI_SYN_SVF"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_031_SYNTH_OUTPUT_MISSING=$required"
        exit 3
    fi
done

FM_BIN="$(command -v fm_shell 2>/dev/null || true)"
if [[ -z "$FM_BIN" ]]; then
    echo "BLOCK_031_FM_SHELL_NOT_FOUND"
    exit 4
fi

mkdir -p "$RUN_DIR"
export SPI_FORMAL_SYN_RUN_DIR="$RUN_DIR"
export SPI_SYN_NETLIST
export SPI_SYN_SVF
cd "$RUN_DIR"

set +e
"$FM_BIN" -f "$TCL_FILE" 2>&1 | tee "$RUN_DIR/fm_shell.log"
fm_rc=${PIPESTATUS[0]}
set -e

echo "FM_SHELL_RC=$fm_rc"
if [[ "$fm_rc" -ne 0 ]]; then
    echo "BLOCK_031_FM_SHELL_FAILED"
    exit 5
fi

if grep -Eq '^[[:space:]]*Error:' "$RUN_DIR/fm_shell.log"; then
    echo "BLOCK_031_FM_LOG_HAS_ERROR"
    exit 6
fi

if ! grep -q 'Verification SUCCEEDED' "$RUN_DIR/fm_shell.log"; then
    echo "BLOCK_031_VERIFY_SUCCESS_TEXT_MISSING"
    exit 7
fi

if ! grep -q '^BLOCK_030_FORMALITY_SUCCEEDED$' "$RUN_DIR/fm_shell.log"; then
    echo "BLOCK_031_FORMAL_MARKER_MISSING"
    exit 8
fi

required_files=(
    "$RUN_DIR/reports/unmatched_points.rpt"
    "$RUN_DIR/reports/failing_points.rpt"
)

required_nonempty_files=(
    "$RUN_DIR/reports/passing_points.rpt"
    "$RUN_DIR/reports/verification_summary.rpt"
    "$RUN_DIR/formal_syn_complete.txt"
)

for report in "${required_files[@]}"; do
    if [[ ! -e "$report" ]]; then
        echo "BLOCK_031_REPORT_MISSING=$report"
        exit 9
    fi
    echo "FORMAL_REPORT_OK=$report"
done

for report in "${required_nonempty_files[@]}"; do
    if [[ ! -s "$report" ]]; then
        echo "BLOCK_031_REPORT_EMPTY=$report"
        exit 10
    fi
    echo "FORMAL_REPORT_OK=$report"
done

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_FORMAL_SYN_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_FORMAL_SYN_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_FORMAL_SYN_LOG='%s'\n" "$RUN_DIR/fm_shell.log" >> "$STATE"
printf "export SPI_FORMAL_SYN_SUMMARY='%s'\n" "$RUN_DIR/reports/verification_summary.rpt" >> "$STATE"

echo "FORMAL_SYN_RUN_DIR=$RUN_DIR"
echo "FORMAL_SYN_STATE=$STATE"
echo "BLOCK_031_FORMALITY_PASS"
