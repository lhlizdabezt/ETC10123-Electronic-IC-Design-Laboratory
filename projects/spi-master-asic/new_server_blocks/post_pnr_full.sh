#!/usr/bin/env bash
set -Eeuo pipefail

# SPI post-PnR driver for the portable SAED32 project.
# Default: reuse a verified final audit when one already exists.
# --force: rerun route, export, Formality, post-route SDF, and final audit.
# --refresh-tcl: replace the staged Tcl files with copies from new_server_blocks.

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
ENV_FILE="/home/share/Env/synopsys_setup.env"
STAMP="$(date +%Y%m%d_%H%M%S)"
LOG_DIR="$PROJECT_ROOT/logs/post_pnr_full/$STAMP"
FORCE=0
REFRESH_TCL=0

for arg in "$@"; do
    case "$arg" in
        --force) FORCE=1 ;;
        --refresh-tcl) REFRESH_TCL=1 ;;
        --help|-h)
            printf '%s\n' "Usage: $0 [--force] [--refresh-tcl]"
            printf '%s\n' "  (default) reuse an existing passing final audit"
            printf '%s\n' "  --force    rerun 069->071->073->074->075"
            printf '%s\n' "  --refresh-tcl  overwrite staged Tcl files from new_server_blocks"
            exit 0
            ;;
        *)
            echo "POST_PNR_UNKNOWN_OPTION=$arg"
            exit 2
            ;;
    esac
done

fail() {
    echo "POST_PNR_FULL_FAIL=$1"
    exit 1
}

[[ -d "$PROJECT_ROOT" ]] || fail "PROJECT_ROOT_NOT_FOUND:$PROJECT_ROOT"
cd "$PROJECT_ROOT"
mkdir -p "$LOG_DIR" "$PROJECT_ROOT/PnR/scripts" "$PROJECT_ROOT/Formal/Post_PnR/scripts"

if [[ -s "$ENV_FILE" ]]; then
    set +u
    source "$ENV_FILE"
    set -u
fi

for tool in icc2_shell fm_shell vcs; do
    command -v "$tool" >/dev/null 2>&1 || fail "TOOL_NOT_FOUND:$tool"
done

find_file() {
    local name="$1"
    local dir
    local search_dirs=("$PROJECT_ROOT/new_server_blocks" "$PROJECT_ROOT/PnR/scripts" "$PROJECT_ROOT/Formal/Post_PnR/scripts" "$PROJECT_ROOT/scripts")
    for dir in "${search_dirs[@]}"; do
        if [[ -s "$dir/$name" ]]; then
            printf '%s\n' "$dir/$name"
            return 0
        fi
    done
    return 1
}

find_runner() {
    find_file "$1"
}

stage_tcl() {
    local name="$1"
    local dest="$2"
    local src
    src="$(find_file "$name" || true)"
    if [[ -z "$src" ]]; then
        [[ -s "$dest" ]] || fail "TCL_NOT_FOUND:$name"
        echo "TCL_EXISTING_ONLY=$dest"
        return 0
    fi
    if [[ ! -s "$dest" ]]; then
        cp -p "$src" "$dest"
        echo "TCL_STAGED=$dest"
    elif [[ "$REFRESH_TCL" -eq 1 && "$src" != "$dest" ]]; then
        cp -p "$src" "$dest"
        echo "TCL_REFRESHED=$dest"
    else
        echo "TCL_ALREADY_PRESENT=$dest"
    fi
}

stage_tcl 068_route_opt.tcl "$PROJECT_ROOT/PnR/scripts/068_route_opt.tcl"
stage_tcl 070_export_postroute.tcl "$PROJECT_ROOT/PnR/scripts/070_export_postroute.tcl"
stage_tcl 072_formal_postroute.tcl "$PROJECT_ROOT/Formal/Post_PnR/scripts/072_formal_postroute.tcl"

latest_final_dir() {
    find "$PROJECT_ROOT/runs/final_audit" -mindepth 1 -maxdepth 1 -type d -print 2>/dev/null | sort | tail -n 1
}

final_audit_is_pass() {
    local d
    d="$(latest_final_dir)"
    [[ -n "$d" && -s "$d/final_audit.log" ]] || return 1
    grep -q '^ERROR_COUNT=0$' "$d/final_audit.log" || return 1
    grep -q '^BLOCK_075_FINAL_AUDIT_PASS$' "$d/final_audit.log" || return 1
    return 0
}

route_is_clean() {
    local state="$PROJECT_ROOT/bootstrap/route_opt_state.env"
    local log open_nets route_drc route_antenna
    [[ -s "$state" ]] || return 1
    set +u
    source "$state" || { set -u; return 1; }
    set -u
    log="${SPI_ROUTE_LOG:-}"
    [[ -s "$log" ]] || return 1
    open_nets="$(awk -F= '/^ROUTE_OPEN_NETS=/ {v=$2} END {print v}' "$log")"
    route_drc="$(awk -F= '/^ROUTE_DRC=/ {v=$2} END {print v}' "$log")"
    route_antenna="$(awk -F= '/^ROUTE_ANTENNA=/ {v=$2} END {print v}' "$log")"
    [[ "$open_nets" =~ ^[0-9]+$ && "$route_drc" =~ ^[0-9]+$ && "$route_antenna" =~ ^[0-9]+$ ]] || return 1
    [[ "$open_nets" -eq 0 && "$route_drc" -eq 0 && "$route_antenna" -eq 0 ]] || return 1
    grep -q '^BLOCK_068_ROUTE_OPT_PASS$' "$log" || return 1
    grep -q '^ROUTE_LEGALITY=1$' "$log" || return 1
    return 0
}

run_stage() {
    local script_name="$1"
    local marker_regex="$2"
    local script_path stage_log stage_rc
    script_path="$(find_runner "$script_name" || true)"
    [[ -n "$script_path" ]] || fail "RUNNER_NOT_FOUND:$script_name"
    stage_log="$LOG_DIR/$script_name.log"
    echo "===== RUN $script_name ====="
    set +e
    bash "$script_path" 2>&1 | tee "$stage_log"
    stage_rc=${PIPESTATUS[0]}
    set -e
    [[ "$stage_rc" -eq 0 ]] || fail "${script_name}_RC=$stage_rc"
    if [[ -n "$marker_regex" ]] && ! grep -Eq "$marker_regex" "$stage_log"; then
        fail "${script_name}_MARKER_MISSING"
    fi
    echo "${script_name}_PASS=1"
}

if [[ "$FORCE" -eq 0 ]] && final_audit_is_pass; then
    final_dir="$(latest_final_dir)"
    final_log="$final_dir/final_audit.log"
    package="$(sed -n 's/^FINAL_EVIDENCE_PACKAGE=//p' "$final_log" | tail -n 1)"
    echo "POST_PNR_ALREADY_COMPLETE=1"
    echo "FINAL_AUDIT_LOG=$final_log"
    echo "FINAL_EVIDENCE_PACKAGE=$package"
    echo "POST_PNR_USE_FORCE=1_TO_REBUILD"
    exit 0
fi

if [[ "$FORCE" -eq 1 ]]; then
    run_stage 069_run_route_opt.sh '^BLOCK_069_ROUTE_OPT_PASS$'
else
    if route_is_clean; then
        echo "ROUTE_ALREADY_CLEAN=1"
        echo "ROUTE_REPAIR_NOT_NEEDED=1"
        echo "BLOCK_069_ROUTE_OPT_REUSED=1"
    else
        run_stage 069_run_route_opt.sh '^BLOCK_069_ROUTE_OPT_PASS$'
    fi
fi

run_stage 071_run_export_postroute.sh '^BLOCK_071_POSTROUTE_EXPORT_PASS$'
run_stage 073_run_formal_postroute.sh '^BLOCK_073_FORMAL_POSTROUTE_PASS$'
run_stage 074_run_postroute_sdf.sh '^BLOCK_074_POSTROUTE_SDF_(FUNCTIONAL_PASS|CORE_ANNOTATION_PASS|SCOPED_PASS|FULL_ANNOTATION_PASS)$'
run_stage 075_final_audit.sh '^BLOCK_075_FINAL_AUDIT_PASS$'

FINAL_DIR="$(latest_final_dir)"
FINAL_LOG="$FINAL_DIR/final_audit.log"
[[ -s "$FINAL_LOG" ]] || fail "FINAL_AUDIT_LOG_NOT_FOUND"
grep -q '^ERROR_COUNT=0$' "$FINAL_LOG" || fail "FINAL_AUDIT_ERROR_COUNT_NOT_ZERO"
grep -q '^BLOCK_075_FINAL_AUDIT_PASS$' "$FINAL_LOG" || fail "FINAL_AUDIT_PASS_MARKER_MISSING"
FINAL_PACKAGE="$(sed -n 's/^FINAL_EVIDENCE_PACKAGE=//p' "$FINAL_LOG" | tail -n 1)"

printf 'PROJECT_ROOT=%s\n' "$PROJECT_ROOT" > "$LOG_DIR/post_pnr_full_state.env"
printf 'RUN_LOG_DIR=%s\n' "$LOG_DIR" >> "$LOG_DIR/post_pnr_full_state.env"
printf 'FINAL_AUDIT_LOG=%s\n' "$FINAL_LOG" >> "$LOG_DIR/post_pnr_full_state.env"
printf 'FINAL_EVIDENCE_PACKAGE=%s\n' "$FINAL_PACKAGE" >> "$LOG_DIR/post_pnr_full_state.env"
ln -sfn "$LOG_DIR" "$PROJECT_ROOT/logs/post_pnr_full/latest"

echo "FINAL_AUDIT_LOG=$FINAL_LOG"
echo "FINAL_EVIDENCE_PACKAGE=$FINAL_PACKAGE"
echo "POST_PNR_FULL_PASS=1"
echo "POST_PNR_FULL_DONE"
