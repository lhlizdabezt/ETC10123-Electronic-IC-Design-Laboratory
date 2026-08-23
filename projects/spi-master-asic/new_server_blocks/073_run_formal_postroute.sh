#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
SYN_STATE="$PROJECT_ROOT/bootstrap/syn_state.env"
FORMAL_SYN_STATE="$PROJECT_ROOT/bootstrap/formal_syn_state.env"
EXPORT_STATE="$PROJECT_ROOT/bootstrap/export_postroute_state.env"
TCL_FILE="$PROJECT_ROOT/Formal/Post_PnR/scripts/072_formal_postroute.tcl"
LIB_FILE="$PROJECT_ROOT/Lib/db/saed32rvt_tt1p05v25c.db"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/formal_postroute"
RUN_DIR="$RUN_ROOT/$RUN_ID"
LOG="$RUN_DIR/fm_shell.log"
STATE="$PROJECT_ROOT/bootstrap/formal_postroute_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$SYN_STATE" "$FORMAL_SYN_STATE" "$EXPORT_STATE" "$TCL_FILE" "$LIB_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_073_MISSING_FILE=$required"
        exit 2
    fi
done

source "$SYN_STATE"
source "$FORMAL_SYN_STATE"
source "$EXPORT_STATE"

for required in "$SPI_SYN_NETLIST" "$SPI_FORMAL_SYN_LOG" "$SPI_FORMAL_SYN_SUMMARY" "$SPI_EXPORT_NETLIST" "$SPI_EXPORT_LOG" "$SPI_EXPORT_PACKAGE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_073_PREREQUISITE_MISSING=$required"
        exit 3
    fi
done

if ! grep -q '^BLOCK_030_FORMALITY_SUCCEEDED$' "$SPI_FORMAL_SYN_LOG"; then
    echo "BLOCK_073_RTL_TO_DC_FORMALITY_NOT_PASS"
    exit 4
fi
if ! grep -q 'Verification SUCCEEDED' "$SPI_FORMAL_SYN_LOG"; then
    echo "BLOCK_073_RTL_TO_DC_VERIFY_TEXT_MISSING"
    exit 5
fi

for marker in BLOCK_070_POSTROUTE_EXPORT_PASS EXPORT_ROUTE_OPEN_NETS=0 EXPORT_ROUTE_DRC=0 EXPORT_ROUTE_ANTENNA=0; do
    if ! grep -q "^${marker}$" "$SPI_EXPORT_LOG"; then
        echo "BLOCK_073_EXPORT_PREREQUISITE_BAD=$marker"
        exit 6
    fi
done
if ! (cd "$SPI_EXPORT_RUN_DIR" && sha256sum -c SHA256SUMS.txt); then
    echo "BLOCK_073_EXPORT_SHA256_FAILED"
    exit 7
fi
echo "BLOCK_073_EXPORT_SHA256_PASS"

FM_BIN="$(command -v fm_shell 2>/dev/null || true)"
if [[ -z "$FM_BIN" ]]; then
    echo "BLOCK_073_FM_SHELL_NOT_FOUND"
    exit 8
fi

mkdir -p "$RUN_DIR/reports"
export SPI_FORMAL_POSTROUTE_RUN_DIR="$RUN_DIR"
export SPI_FORMAL_REFERENCE_NETLIST="$SPI_SYN_NETLIST"
export SPI_FORMAL_IMPLEMENTATION_NETLIST="$SPI_EXPORT_NETLIST"
export SPI_FORMAL_LIBRARY_DB="$LIB_FILE"

cd "$RUN_DIR"
set +e
"$FM_BIN" -f "$TCL_FILE" 2>&1 | tee "$LOG"
fm_rc=${PIPESTATUS[0]}
set -e

echo "FM_SHELL_RC=$fm_rc"
if [[ "$fm_rc" -ne 0 ]]; then
    echo "BLOCK_073_FM_SHELL_FAILED"
    exit 9
fi
if grep -Eq '^[[:space:]]*Error:' "$LOG"; then
    echo "BLOCK_073_FM_LOG_HAS_ERROR"
    exit 10
fi
if ! grep -q 'Verification SUCCEEDED' "$LOG"; then
    echo "BLOCK_073_VERIFY_SUCCESS_TEXT_MISSING"
    exit 11
fi
if ! grep -q '^BLOCK_072_FORMAL_POSTROUTE_SUCCEEDED$' "$LOG"; then
    echo "BLOCK_073_FORMAL_MARKER_MISSING"
    exit 12
fi

required_reports=(
    "$RUN_DIR/reports/unmatched_points.rpt"
    "$RUN_DIR/reports/failing_points.rpt"
)
required_nonempty_reports=(
    "$RUN_DIR/reports/passing_points.rpt"
    "$RUN_DIR/reports/verification_summary.rpt"
    "$RUN_DIR/formal_postroute_complete.txt"
)

for report in "${required_reports[@]}"; do
    if [[ ! -e "$report" ]]; then
        echo "BLOCK_073_REPORT_MISSING=$report"
        exit 13
    fi
done
for report in "${required_nonempty_reports[@]}"; do
    if [[ ! -s "$report" ]]; then
        echo "BLOCK_073_REPORT_EMPTY=$report"
        exit 14
    fi
done

cp -p "$SPI_FORMAL_SYN_SUMMARY" "$RUN_DIR/reports/rtl_to_dc_verification_summary.rpt"
cp -p "$SPI_EXPORT_RUN_DIR/SHA256SUMS.txt" "$RUN_DIR/reports/postroute_export_SHA256SUMS.txt"

(cd "$RUN_DIR" && sha256sum reports/* fm_shell.log formal_postroute_complete.txt > SHA256SUMS.txt)
EVIDENCE="$RUN_DIR/Formal_PostRoute_Evidence.tar.gz"
tar -czf "$EVIDENCE" -C "$RUN_DIR" reports fm_shell.log formal_postroute_complete.txt SHA256SUMS.txt

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_FORMAL_POSTROUTE_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_FORMAL_POSTROUTE_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_FORMAL_POSTROUTE_LOG='%s'\n" "$LOG" >> "$STATE"
printf "export SPI_FORMAL_POSTROUTE_SUMMARY='%s'\n" "$RUN_DIR/reports/verification_summary.rpt" >> "$STATE"
printf "export SPI_FORMAL_POSTROUTE_EVIDENCE='%s'\n" "$EVIDENCE" >> "$STATE"

echo "FORMAL_POSTROUTE_RUN_DIR=$RUN_DIR"
echo "FORMAL_POSTROUTE_REFERENCE=$SPI_SYN_NETLIST"
echo "FORMAL_POSTROUTE_IMPLEMENTATION=$SPI_EXPORT_NETLIST"
echo "FORMAL_POSTROUTE_EVIDENCE=$EVIDENCE"
echo "FORMAL_POSTROUTE_STATE=$STATE"
echo "FORMAL_CHAIN=RTL_TO_DC_PASS__DC_TO_POSTROUTE_PASS"
echo "BLOCK_073_FORMAL_POSTROUTE_PASS"
