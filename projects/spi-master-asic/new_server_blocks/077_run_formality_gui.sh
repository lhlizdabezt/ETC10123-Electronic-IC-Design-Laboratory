#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
ENV_FILE="/home/share/Env/synopsys_setup.env"
SYN_STATE="$PROJECT_ROOT/bootstrap/syn_state.env"
EXPORT_STATE="$PROJECT_ROOT/bootstrap/export_postroute_state.env"
FORMAL_STATE="$PROJECT_ROOT/bootstrap/formal_postroute_state.env"
TCL_FILE="$PROJECT_ROOT/Formal/Post_PnR/scripts/076_formality_gui.tcl"
LIB_FILE="$PROJECT_ROOT/Lib/db/saed32rvt_tt1p05v25c.db"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_DIR="$PROJECT_ROOT/runs/formality_gui_capture/$RUN_ID"
LAUNCH_LOG="$RUN_DIR/formality_gui_launcher.log"
SUMMARY="$RUN_DIR/reports/verification_summary_gui.rpt"
COMPLETE_MARKER="$RUN_DIR/formality_gui_complete.txt"
EVIDENCE="$RUN_DIR/Formality_GUI_Evidence.tar.gz"
STATE="$PROJECT_ROOT/bootstrap/formality_gui_state.env"

fail() {
    echo "BLOCK_077_FORMALITY_GUI_FAIL=$1"
    exit 1
}

[[ -d "$PROJECT_ROOT" ]] || fail "PROJECT_ROOT_NOT_FOUND:$PROJECT_ROOT"
[[ -n "${DISPLAY:-}" ]] || fail "DISPLAY_NOT_SET"

if [[ -s "$ENV_FILE" ]]; then
    set +u
    source "$ENV_FILE"
    set -u
fi

for required in "$SYN_STATE" "$EXPORT_STATE" "$FORMAL_STATE" "$TCL_FILE" "$LIB_FILE"; do
    [[ -s "$required" ]] || fail "REQUIRED_FILE_MISSING:$required"
done

set +u
source "$SYN_STATE"
source "$EXPORT_STATE"
source "$FORMAL_STATE"
set -u

for required in "$SPI_SYN_NETLIST" "$SPI_EXPORT_NETLIST" "$SPI_FORMAL_POSTROUTE_LOG"; do
    [[ -s "$required" ]] || fail "FORMAL_INPUT_MISSING:$required"
done

grep -q 'Verification SUCCEEDED' "$SPI_FORMAL_POSTROUTE_LOG" || fail "PRIOR_FORMALITY_NOT_PASS"
grep -q '^BLOCK_072_FORMAL_POSTROUTE_SUCCEEDED$' "$SPI_FORMAL_POSTROUTE_LOG" || fail "PRIOR_FORMALITY_MARKER_MISSING"

FM_BIN="$(command -v fm_shell 2>/dev/null || true)"
[[ -n "$FM_BIN" ]] || fail "FM_SHELL_NOT_FOUND"

mkdir -p "$RUN_DIR/reports"

export SPI_FORMAL_GUI_RUN_DIR="$RUN_DIR"
export SPI_FORMAL_REFERENCE_NETLIST="$SPI_SYN_NETLIST"
export SPI_FORMAL_IMPLEMENTATION_NETLIST="$SPI_EXPORT_NETLIST"
export SPI_FORMAL_LIBRARY_DB="$LIB_FILE"
export SPI_FORMAL_GUI_TCL="$TCL_FILE"

printf 'REFERENCE=%s\n' "$SPI_FORMAL_REFERENCE_NETLIST" > "$RUN_DIR/gui_inputs.txt"
printf 'IMPLEMENTATION=%s\n' "$SPI_FORMAL_IMPLEMENTATION_NETLIST" >> "$RUN_DIR/gui_inputs.txt"
printf 'LIBRARY=%s\n' "$SPI_FORMAL_LIBRARY_DB" >> "$RUN_DIR/gui_inputs.txt"
printf 'DISPLAY=%s\n' "$DISPLAY" >> "$RUN_DIR/gui_inputs.txt"

printf "export SPI_FORMAL_GUI_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_FORMAL_GUI_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_FORMAL_GUI_TCL='%s'\n" "$TCL_FILE" >> "$STATE"
printf "export SPI_FORMAL_GUI_LAUNCH_LOG='%s'\n" "$LAUNCH_LOG" >> "$STATE"
printf "export SPI_FORMAL_GUI_SUMMARY='%s'\n" "$SUMMARY" >> "$STATE"
printf "export SPI_FORMAL_GUI_EVIDENCE='%s'\n" "$EVIDENCE" >> "$STATE"

echo "===== BLOCK 077 LAUNCH FORMALITY GUI ====="
echo "FORMALITY_GUI_RUN_DIR=$RUN_DIR"
echo "FORMALITY_GUI_REFERENCE=$SPI_FORMAL_REFERENCE_NETLIST"
echo "FORMALITY_GUI_IMPLEMENTATION=$SPI_FORMAL_IMPLEMENTATION_NETLIST"
echo "FORMALITY_GUI_DISPLAY=$DISPLAY"
echo 'WHEN_GUI_OPENS_RUN=source $::env(SPI_FORMAL_GUI_TCL)'

cd "$PROJECT_ROOT/Formal/Post_PnR"
set +e
"$FM_BIN" -gui 2>&1 | tee "$LAUNCH_LOG"
fm_rc=${PIPESTATUS[0]}
set -e

echo "FORMALITY_GUI_PROCESS_RC=$fm_rc"
[[ "$fm_rc" -eq 0 ]] || fail "FM_SHELL_GUI_RC=$fm_rc"
[[ -s "$COMPLETE_MARKER" ]] || fail "GUI_COMPLETE_MARKER_MISSING"
[[ -s "$SUMMARY" ]] || fail "GUI_SUMMARY_MISSING"
grep -q '^BLOCK_076_FORMALITY_GUI_PASS$' "$COMPLETE_MARKER" || fail "GUI_PASS_MARKER_MISSING"
grep -q '^VERIFY_RESULT=SUCCEEDED$' "$SUMMARY" || fail "GUI_VERIFY_RESULT_NOT_SUCCEEDED"

(cd "$RUN_DIR" && sha256sum gui_inputs.txt formality_gui_complete.txt reports/* formality_gui_launcher.log > SHA256SUMS.txt)
tar -czf "$EVIDENCE" -C "$RUN_DIR" gui_inputs.txt formality_gui_complete.txt reports formality_gui_launcher.log SHA256SUMS.txt

echo "FORMALITY_GUI_SUMMARY=$SUMMARY"
echo "FORMALITY_GUI_EVIDENCE=$EVIDENCE"
echo "BLOCK_077_FORMALITY_GUI_CLOSED_CLEANLY"
echo "BLOCK_077_FORMALITY_GUI_EVIDENCE_PASS"
