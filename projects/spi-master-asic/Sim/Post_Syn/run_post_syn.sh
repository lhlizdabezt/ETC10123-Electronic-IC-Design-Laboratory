#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../../scripts/project_env.sh"

NETLIST="$PROJECT_ROOT/syn/output/spi_master_mapped.v"

for required in "$NETLIST" "$CELL_MODEL"; do
    if [[ ! -e "$required" ]]; then
        echo "ERROR: Missing required file: $required" >&2
        exit 1
    fi
done

mkdir -p "$SCRIPT_DIR/build"
cd "$SCRIPT_DIR/build"
rm -rf csrc simv_post simv_post.daidir ucli.key DVEfiles spi_master.vpd compile.log simulation.log

vcs \
    -full64 \
    -debug_access+all \
    +nospecify \
    +notimingcheck \
    -top spi_master_tb \
    "$PROJECT_ROOT/Sim/RTL/spi_master_tb.v" \
    "$NETLIST" \
    "$CELL_MODEL" \
    -o simv_post \
    2>&1 | tee compile.log

./simv_post 2>&1 | tee simulation.log

grep -q "TEST PASSED" simulation.log

echo "Zero-delay post-synthesis simulation passed."

if [[ "${OPEN_GUI:-0}" == "1" ]]; then
    dve -vpd spi_master.vpd &
fi
