#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

rm -rf \
    "$PROJECT_ROOT/Sim/RTL/csrc" \
    "$PROJECT_ROOT/Sim/RTL/simv" \
    "$PROJECT_ROOT/Sim/RTL/simv.daidir" \
    "$PROJECT_ROOT/Sim/RTL/DVEfiles" \
    "$PROJECT_ROOT/Sim/RTL"/*.vpd \
    "$PROJECT_ROOT/Sim/Post_Syn/build" \
    "$PROJECT_ROOT/Sim/Post_Syn/build_sdf" \
    "$PROJECT_ROOT/Sim/Post_PnR/build" \
    "$PROJECT_ROOT/syn/work"/* \
    "$PROJECT_ROOT/PnR/work"/*

echo "Generated build data cleaned. Reports and final outputs were preserved."
