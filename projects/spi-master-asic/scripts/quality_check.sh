#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

python3 "$SCRIPT_DIR/quality_check.py"

if command -v sha256sum >/dev/null 2>&1; then
    find "$PROJECT_ROOT" -type f \
        ! -path '*/Lib/db/*' \
        ! -path '*/Lib/ndm/*' \
        ! -path '*/Lib/gds/*' \
        ! -path '*/Lib/verilog/*' \
        ! -path '*/Lib/tech/*' \
        ! -name 'SHA256SUMS.txt' \
        ! -name '*.zip' \
        -print0 \
        | sort -z \
        | xargs -0 sha256sum \
        > "$PROJECT_ROOT/SHA256SUMS.txt"
fi

echo "Quality checks completed."
