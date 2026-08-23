#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
RTL_FILE="$PROJECT_ROOT/RTL/spi_master.v"
TB_FILE="$PROJECT_ROOT/Sim/RTL/spi_master_tb.v"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/rtl"
RUN_DIR="$RUN_ROOT/$RUN_ID"
STATE="$PROJECT_ROOT/bootstrap/rtl_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$RTL_FILE" "$TB_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_013_MISSING_FILE=$required"
        exit 2
    fi
done

VCS_BIN="$(command -v vcs 2>/dev/null || true)"
if [[ -z "$VCS_BIN" ]]; then
    echo "BLOCK_013_VCS_NOT_FOUND"
    exit 3
fi

mkdir -p "$RUN_DIR"
cd "$RUN_DIR"

vcs_args=(
    -full64
    -debug_access+all
    -timescale=1ns/1ps
    -top spi_master_tb
    "$RTL_FILE"
    "$TB_FILE"
    -o simv
)

set +e
"$VCS_BIN" "${vcs_args[@]}" 2>&1 | tee compile.log
compile_rc=${PIPESTATUS[0]}
set -e

echo "VCS_COMPILE_RC=$compile_rc"
if [[ "$compile_rc" -ne 0 || ! -x simv ]]; then
    echo "BLOCK_013_COMPILE_FAILED"
    exit 4
fi

set +e
./simv 2>&1 | tee simulation.log
simulation_rc=${PIPESTATUS[0]}
set -e

echo "VCS_SIMULATION_RC=$simulation_rc"
if [[ "$simulation_rc" -ne 0 ]]; then
    echo "BLOCK_013_SIMULATION_FAILED"
    exit 5
fi

if ! grep -q '^TEST PASSED$' simulation.log; then
    echo "BLOCK_013_TEST_MARKER_MISSING"
    exit 6
fi

if ! grep -q 'Passed transactions : 8' simulation.log; then
    echo "BLOCK_013_TRANSACTION_COUNT_BAD"
    exit 7
fi

if ! grep -q 'Failed checks       : 0' simulation.log; then
    echo "BLOCK_013_FAILURE_COUNT_BAD"
    exit 8
fi

if [[ ! -s spi_master.vpd ]]; then
    echo "BLOCK_013_VPD_MISSING"
    exit 9
fi

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_RTL_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_RTL_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_RTL_VPD='%s'\n" "$RUN_DIR/spi_master.vpd" >> "$STATE"

echo "RTL_RUN_DIR=$RUN_DIR"
echo "RTL_VPD=$RUN_DIR/spi_master.vpd"
echo "BLOCK_013_RTL_SIM_PASS"
