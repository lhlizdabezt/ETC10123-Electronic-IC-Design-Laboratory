#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../../scripts/project_env.sh"

cd "$SCRIPT_DIR"
rm -rf csrc simv simv.daidir ucli.key DVEfiles spi_master.vpd compile.log simulation.log

vcs \
    -full64 \
    -debug_access+all \
    -top spi_master_tb \
    "$PROJECT_ROOT/RTL/spi_master.v" \
    "$PROJECT_ROOT/Sim/RTL/spi_master_tb.v" \
    -o simv \
    2>&1 | tee compile.log

./simv 2>&1 | tee simulation.log

grep -q "TEST PASSED" simulation.log

echo "RTL simulation passed."

if [[ "${OPEN_GUI:-0}" == "1" ]]; then
    dve -vpd spi_master.vpd &
fi
