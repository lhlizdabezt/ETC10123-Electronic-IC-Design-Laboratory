#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="${SPI_PROJECT_ROOT:-$HOME/TH_TKVM_CLC/SPI_Project_CLEAN}"
STAMP="$(date +%Y%m%d_%H%M%S)"
LOG_ROOT="$PROJECT_ROOT/logs"

die() {
    echo "ROUTE_REPAIR_FAIL=$1"
    exit 1
}

find_file() {
    local name="$1"
    local dir
    for dir in "$PROJECT_ROOT/new_server_blocks" "$PROJECT_ROOT/PnR/scripts" "$PROJECT_ROOT/scripts"; do
        if [[ -s "$dir/$name" ]]; then
            printf '%s\n' "$dir/$name"
            return 0
        fi
    done
    return 1
}

[[ -d "$PROJECT_ROOT" ]] || die "PROJECT_ROOT_NOT_FOUND:$PROJECT_ROOT"
mkdir -p "$LOG_ROOT" "$PROJECT_ROOT/PnR/scripts"

ROUTE_STATE="$PROJECT_ROOT/bootstrap/route_opt_state.env"
if [[ -s "$ROUTE_STATE" ]]; then
    source "$ROUTE_STATE"
    if [[ -s "${SPI_ROUTE_LOG:-}" ]]; then
        open_nets="$(awk -F= '/^ROUTE_OPEN_NETS=/ {v=$2} END {print v}' "$SPI_ROUTE_LOG")"
        route_drc="$(awk -F= '/^ROUTE_DRC=/ {v=$2} END {print v}' "$SPI_ROUTE_LOG")"
        if [[ "$open_nets" =~ ^[0-9]+$ && "$route_drc" =~ ^[0-9]+$ && "$open_nets" -eq 0 && "$route_drc" -eq 0 ]]; then
            echo "ROUTE_ALREADY_CLEAN=1"
            echo "ROUTE_OPEN_NETS=0"
            echo "ROUTE_DRC=0"
            echo "ROUTE_REPAIR_NOT_NEEDED"
            exit 0
        fi
        echo "ROUTE_CURRENT_OPEN_NETS=${open_nets:-UNKNOWN}"
        echo "ROUTE_CURRENT_DRC=${route_drc:-UNKNOWN}"
    else
        echo "ROUTE_STATE_LOG_MISSING=1"
    fi
else
    echo "ROUTE_STATE_MISSING=1"
fi

for tcl_name in 068_route_opt.tcl 070_export_postroute.tcl 072_formal_postroute.tcl; do
    tcl_source="$(find_file "$tcl_name" || true)"
    [[ -n "$tcl_source" ]] || die "TCL_NOT_FOUND:$tcl_name"
    tcl_dest="$PROJECT_ROOT/PnR/scripts/$tcl_name"
    if [[ ! -s "$tcl_dest" ]]; then
        cp -p "$tcl_source" "$tcl_dest"
        echo "TCL_STAGED=$tcl_dest"
    fi
done

run_stage() {
    local script_name="$1"
    local script_path
    local stage_log
    local stage_rc

    script_path="$(find_file "$script_name" || true)"
    [[ -n "$script_path" ]] || die "RUNNER_NOT_FOUND:$script_name"
    stage_log="$LOG_ROOT/manual_${script_name%.sh}_${STAMP}.log"
    echo "===== RUN $script_name ====="
    set +e
    bash "$script_path" 2>&1 | tee "$stage_log"
    stage_rc=${PIPESTATUS[0]}
    set -e
    [[ "$stage_rc" -eq 0 ]] || die "${script_name}_RC=$stage_rc"
    echo "${script_name}_PASS"
}

run_stage 069_run_route_opt.sh
run_stage 071_run_export_postroute.sh
run_stage 073_run_formal_postroute.sh
run_stage 074_run_postroute_sdf.sh
run_stage 075_final_audit.sh

FINAL_RUN="$(find "$PROJECT_ROOT/runs/final_audit" -mindepth 1 -maxdepth 1 -type d -print 2>/dev/null | sort | tail -n 1)"
FINAL_LOG="$FINAL_RUN/final_audit.log"
[[ -s "$FINAL_LOG" ]] || die "FINAL_AUDIT_LOG_NOT_FOUND"

grep -E '^(ERROR_COUNT=0|BLOCK_075_FINAL_AUDIT_PASS)$' "$FINAL_LOG" || die "FINAL_AUDIT_MARKER_MISSING"
echo "ROUTE_REPAIR_REFRESH_DONE"
