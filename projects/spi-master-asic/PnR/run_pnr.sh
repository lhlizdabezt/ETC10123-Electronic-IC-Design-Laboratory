#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../scripts/project_env.sh"

required=(
    "$PROJECT_ROOT/Lib/db/saed32rvt_tt1p05v25c.db"
    "$PROJECT_ROOT/Lib/ndm/saed32_rvt.ndm"
    "$PROJECT_ROOT/Lib/tech/milkyway/saed32nm_1p9m_mw.tf"
    "$PROJECT_ROOT/Lib/tech/milkyway/saed32nm_tf_itf_tluplus.map"
    "$PROJECT_ROOT/Lib/tech/star_rcxt/saed32nm_1p9m_Cmax.tluplus"
    "$PROJECT_ROOT/Lib/tech/star_rcxt/saed32nm_1p9m_Cmin.tluplus"
    "$PROJECT_ROOT/syn/output/spi_master_mapped.v"
    "$PROJECT_ROOT/cons/icc2.sdc"
)

for file in "${required[@]}"; do
    if [[ ! -e "$file" ]]; then
        echo "ERROR: Missing PnR input: $file" >&2
        echo "Run library setup and synthesis first." >&2
        exit 1
    fi
done

mkdir -p "$SCRIPT_DIR/output" "$SCRIPT_DIR/reports" "$SCRIPT_DIR/work"
cd "$SCRIPT_DIR"

icc2_shell -f scripts/pnr.tcl 2>&1 | tee reports/pnr.log

grep -q "SPI MASTER PNR COMPLETED" reports/pnr.log

test -s output/spi_master_icc2.v
test -s output/spi_master_icc2.sdf

echo "ICC2 physical design completed. Review all reports before submission."
