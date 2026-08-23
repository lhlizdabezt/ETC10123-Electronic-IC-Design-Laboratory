#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
OUT="$PROJECT_ROOT/Report/generated_result_summary.txt"
mkdir -p "$(dirname "$OUT")"

{
    echo "SPI ASIC PROJECT RESULT SUMMARY"
    echo "Generated: $(date -Iseconds)"
    echo

    area="$PROJECT_ROOT/syn/reports/area.rpt"
    setup="$PROJECT_ROOT/syn/reports/timing_setup.rpt"
    hold="$PROJECT_ROOT/syn/reports/timing_hold.rpt"

    if [[ -f "$area" ]]; then
        echo "SYNTHESIS AREA"
        grep -E 'Combinational area|Noncombinational area|Total cell area' "$area" || true
        echo
    fi

    if [[ -f "$setup" ]]; then
        echo "SYNTHESIS SETUP"
        grep -m 1 'slack (' "$setup" || true
        echo
    fi

    if [[ -f "$hold" ]]; then
        echo "SYNTHESIS HOLD"
        grep -m 1 'slack (' "$hold" || true
        echo
    fi

    if [[ -f "$PROJECT_ROOT/Formal/Post_syn/reports/formality.log" ]]; then
        echo "POST-SYN FORMALITY"
        grep -E 'Verification SUCCEEDED|Passing compare points|compare points' \
            "$PROJECT_ROOT/Formal/Post_syn/reports/formality.log" | tail -n 10 || true
        echo
    fi

    if [[ -f "$PROJECT_ROOT/PnR/reports/final_qor.rpt" ]]; then
        echo "FINAL PNR QOR"
        cat "$PROJECT_ROOT/PnR/reports/final_qor.rpt"
        echo
    fi
} > "$OUT"

cat "$OUT"
