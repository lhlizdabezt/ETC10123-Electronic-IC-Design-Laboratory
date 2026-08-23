#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../../scripts/project_env.sh"

mkdir -p "$SCRIPT_DIR/reports"
cd "$SCRIPT_DIR"

fm_shell -f scripts/formal_post_syn.tcl 2>&1 | tee reports/formality.log

grep -q "Verification SUCCEEDED" reports/formality.log
grep -q "FORMAL_POST_SYN_COMPLETED" reports/formality.log

echo "Post-synthesis Formality verification succeeded."
