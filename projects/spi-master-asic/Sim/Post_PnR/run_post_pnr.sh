#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../../scripts/project_env.sh"

NETLIST="$PROJECT_ROOT/PnR/output/spi_master_icc2.v"
SDF_FILE="$PROJECT_ROOT/PnR/output/spi_master_icc2.sdf"

for required in "$NETLIST" "$SDF_FILE" "$CELL_MODEL"; do
    if [[ ! -e "$required" ]]; then
        echo "ERROR: Missing required file: $required" >&2
        exit 1
    fi
done

mkdir -p "$SCRIPT_DIR/build"
cd "$SCRIPT_DIR/build"
rm -rf csrc simv_pnr simv_pnr.daidir ucli.key DVEfiles spi_master.vpd compile.log simulation.log

vcs \
    -full64 \
    -debug_access+all \
    -top spi_master_tb \
    -sdf max:spi_master_tb.dut:"$SDF_FILE" \
    "$PROJECT_ROOT/Sim/RTL/spi_master_tb.v" \
    "$NETLIST" \
    "$CELL_MODEL" \
    -o simv_pnr \
    2>&1 | tee compile.log

./simv_pnr 2>&1 | tee simulation.log

grep -q "TEST PASSED" simulation.log

echo "SDF-annotated post-PnR simulation passed."

if [[ "${OPEN_GUI:-0}" == "1" ]]; then
    dve -vpd spi_master.vpd &
fi
