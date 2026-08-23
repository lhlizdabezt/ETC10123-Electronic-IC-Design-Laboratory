#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
SYN_STATE="$PROJECT_ROOT/bootstrap/syn_state.env"
LIB_STATE="$PROJECT_ROOT/bootstrap/library_state.env"
FORMAL_STATE="$PROJECT_ROOT/bootstrap/formal_syn_state.env"
TB_FILE="$PROJECT_ROOT/Sim/RTL/spi_master_tb.v"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/post_syn_zero"
RUN_DIR="$RUN_ROOT/$RUN_ID"
STATE="$PROJECT_ROOT/bootstrap/post_syn_zero_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$SYN_STATE" "$LIB_STATE" "$FORMAL_STATE" "$TB_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_040_MISSING_FILE=$required"
        exit 2
    fi
done

source "$SYN_STATE"
source "$LIB_STATE"
source "$FORMAL_STATE"

if ! grep -q '^VERIFY_RESULT=SUCCEEDED$' "$SPI_FORMAL_SYN_SUMMARY"; then
    echo "BLOCK_040_FORMALITY_PREREQUISITE_FAILED"
    exit 3
fi

for required in "$SPI_SYN_NETLIST" "$SPI_CELL_MODEL"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_040_GATE_INPUT_MISSING=$required"
        exit 4
    fi
done

VCS_BIN="$(command -v vcs 2>/dev/null || true)"
if [[ -z "$VCS_BIN" ]]; then
    echo "BLOCK_040_VCS_NOT_FOUND"
    exit 5
fi

mkdir -p "$RUN_DIR"
cd "$RUN_DIR"

vcs_args=(
    -full64
    -debug_access+all
    -timescale=1ns/1ps
    +nospecify
    +notimingcheck
    -top spi_master_tb
    "$TB_FILE"
    "$SPI_SYN_NETLIST"
    "$SPI_CELL_MODEL"
    -o simv_post_syn_zero
)

set +e
"$VCS_BIN" "${vcs_args[@]}" 2>&1 | tee compile.log
compile_rc=${PIPESTATUS[0]}
set -e

echo "POST_SYN_ZERO_COMPILE_RC=$compile_rc"
if [[ "$compile_rc" -ne 0 || ! -x simv_post_syn_zero ]]; then
    echo "BLOCK_040_COMPILE_FAILED"
    exit 6
fi

set +e
./simv_post_syn_zero 2>&1 | tee simulation.log
simulation_rc=${PIPESTATUS[0]}
set -e

echo "POST_SYN_ZERO_SIM_RC=$simulation_rc"
if [[ "$simulation_rc" -ne 0 ]]; then
    echo "BLOCK_040_SIMULATION_FAILED"
    exit 7
fi

if ! grep -q '^TEST PASSED$' simulation.log; then
    echo "BLOCK_040_TEST_MARKER_MISSING"
    exit 8
fi

if ! grep -q 'Passed transactions : 8' simulation.log; then
    echo "BLOCK_040_TRANSACTION_COUNT_BAD"
    exit 9
fi

if ! grep -q 'Failed checks       : 0' simulation.log; then
    echo "BLOCK_040_FAILURE_COUNT_BAD"
    exit 10
fi

if [[ ! -s spi_master.vpd ]]; then
    echo "BLOCK_040_VPD_MISSING"
    exit 11
fi

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_POST_SYN_ZERO_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_POST_SYN_ZERO_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_POST_SYN_ZERO_LOG='%s'\n" "$RUN_DIR/simulation.log" >> "$STATE"
printf "export SPI_POST_SYN_ZERO_VPD='%s'\n" "$RUN_DIR/spi_master.vpd" >> "$STATE"

echo "POST_SYN_ZERO_RUN_DIR=$RUN_DIR"
echo "POST_SYN_ZERO_VPD=$RUN_DIR/spi_master.vpd"
echo "BLOCK_040_POST_SYN_ZERO_PASS"
