#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
LIB_STATE="$PROJECT_ROOT/bootstrap/library_state.env"
SYN_STATE="$PROJECT_ROOT/bootstrap/syn_state.env"
ACCEPT_STATE="$PROJECT_ROOT/bootstrap/post_syn_sdf_acceptance_state.env"
TCL_FILE="$PROJECT_ROOT/PnR/scripts/050_pnr_preflight.tcl"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/pnr_preflight"
RUN_DIR="$RUN_ROOT/$RUN_ID"
DLIB="$RUN_DIR/work/spi_master_preflight.dlib"
LOG="$RUN_DIR/icc2_shell.log"
STATE="$PROJECT_ROOT/bootstrap/pnr_preflight_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$LIB_STATE" "$SYN_STATE" "$ACCEPT_STATE" "$TCL_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_051_MISSING_FILE=$required"
        exit 2
    fi
done

source "$LIB_STATE"
source "$SYN_STATE"
source "$ACCEPT_STATE"

if [[ "${SPI_POST_SYN_SDF_ACCEPTANCE_GATE:-FAIL}" != "PASS" ]]; then
    echo "BLOCK_051_SDF_ACCEPTANCE_NOT_PASS"
    exit 3
fi

expected_prerequisite=PASS_WITH_SCOPED_POST_SYN_SDF_LIMITATIONS
if [[ "${SPI_PNR_PREREQUISITE:-NONE}" != "$expected_prerequisite" ]]; then
    echo "BLOCK_051_PNR_PREREQUISITE_BAD=${SPI_PNR_PREREQUISITE:-NONE}"
    exit 4
fi

inputs=(
    "$SPI_REF_NDM"
    "$SPI_SYN_NETLIST"
    "$SPI_SYN_SDC"
    "$SPI_LAYER_MAP"
    "$SPI_TLU_MAX"
    "$SPI_TLU_MIN"
)

for input in "${inputs[@]}"; do
    if [[ ! -e "$input" ]]; then
        echo "BLOCK_051_INPUT_MISSING=$input"
        exit 5
    fi
done

ICC2_BIN="$(command -v icc2_shell 2>/dev/null || true)"
if [[ -z "$ICC2_BIN" ]]; then
    echo "BLOCK_051_ICC2_SHELL_NOT_FOUND"
    exit 6
fi

mkdir -p "$RUN_DIR/work"
export SPI_PNR_PREFLIGHT_RUN_DIR="$RUN_DIR"
export SPI_PNR_PREFLIGHT_DLIB="$DLIB"

set +e
"$ICC2_BIN" -f "$TCL_FILE" 2>&1 | tee "$LOG"
icc2_rc=${PIPESTATUS[0]}
set -e

echo "ICC2_RC=$icc2_rc"
if [[ "$icc2_rc" -ne 0 ]]; then
    echo "BLOCK_051_ICC2_FAILED"
    exit 7
fi

if grep -Eq '^[[:space:]]*Error:' "$LOG"; then
    echo "BLOCK_051_ICC2_LOG_HAS_ERROR"
    exit 8
fi

if grep -Eq 'NDM-102|FRAM-054' "$LOG"; then
    echo "BLOCK_051_TECHNOLOGY_MISMATCH"
    exit 9
fi

if ! grep -q '^BLOCK_050_PNR_PREFLIGHT_PASS$' "$LOG"; then
    echo "BLOCK_051_PASS_MARKER_MISSING"
    exit 10
fi

expected_counts=(
    PREFLIGHT_LEAF_CELLS=87
    PREFLIGHT_PORTS=25
    PREFLIGHT_CLOCKS=1
    PREFLIGHT_METAL_LAYERS=9
)

for expected in "${expected_counts[@]}"; do
    if ! grep -q "^${expected}$" "$LOG"; then
        echo "BLOCK_051_COUNT_CHECK_FAILED=$expected"
        exit 11
    fi
done

if [[ ! -e "$DLIB" ]]; then
    echo "BLOCK_051_DLIB_MISSING=$DLIB"
    exit 12
fi

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_PNR_PREFLIGHT_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_PNR_PREFLIGHT_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_PNR_DLIB='%s'\n" "$DLIB" >> "$STATE"
printf "export SPI_PNR_BLOCK='spi_master'\n" >> "$STATE"
printf "export SPI_PNR_PREFLIGHT_LOG='%s'\n" "$LOG" >> "$STATE"

echo "PNR_PREFLIGHT_RUN_DIR=$RUN_DIR"
echo "PNR_PREFLIGHT_DLIB=$DLIB"
echo "PNR_PREFLIGHT_STATE=$STATE"
echo "BLOCK_051_PNR_PREFLIGHT_PASS"
