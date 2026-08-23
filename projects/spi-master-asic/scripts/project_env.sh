#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    # shellcheck disable=SC1091
    source /home/share/Env/synopsys_setup.env
else
    echo "WARNING: /home/share/Env/synopsys_setup.env was not found." >&2
fi

export TOP_MODULE=spi_master
export TECH_DB="$PROJECT_ROOT/Lib/db/saed32rvt_tt1p05v25c.db"
export CELL_MODEL="$PROJECT_ROOT/Lib/verilog/saed32nm.v"
