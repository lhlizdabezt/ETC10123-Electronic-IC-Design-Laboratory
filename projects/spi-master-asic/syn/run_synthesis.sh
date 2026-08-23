#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../scripts/project_env.sh"

if [[ ! -e "$TECH_DB" ]]; then
    echo "ERROR: Missing technology DB: $TECH_DB" >&2
    echo "Run: bash Lib/setup_campus_libraries.sh" >&2
    exit 1
fi

mkdir -p "$SCRIPT_DIR/output" "$SCRIPT_DIR/reports" "$SCRIPT_DIR/work"
rm -rf "$SCRIPT_DIR/work"/*

cd "$SCRIPT_DIR"
dc_shell -f scripts/synth.tcl 2>&1 | tee reports/synthesis.log

grep -q "SPI MASTER SYNTHESIS COMPLETED" reports/synthesis.log

test -s output/spi_master_mapped.v
test -s output/spi_master_mapped.ddc
test -s output/spi_master_mapped.sdc
test -s output/spi_master_mapped.sdf

echo "Synthesis completed and required output files exist."
