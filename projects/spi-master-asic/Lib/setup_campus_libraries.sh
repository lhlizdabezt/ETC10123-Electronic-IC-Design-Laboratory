#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
MODE="link"
SOURCE_ROOT=""

usage() {
    cat <<'EOF'
Usage:
  bash Lib/setup_campus_libraries.sh [--copy] [--source DIR]

Default behavior creates symbolic links to proprietary campus files.
--copy       Copy files instead of creating symbolic links.
--source DIR Search this directory first.
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --copy)
            MODE="copy"
            shift
            ;;
        --source)
            SOURCE_ROOT="${2:-}"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown argument: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

mkdir -p \
    "$SCRIPT_DIR/db" \
    "$SCRIPT_DIR/ndm" \
    "$SCRIPT_DIR/gds" \
    "$SCRIPT_DIR/verilog" \
    "$SCRIPT_DIR/tech/milkyway" \
    "$SCRIPT_DIR/tech/star_rcxt" \
    "$SCRIPT_DIR/tech/icv_drc"

search_roots=()
[[ -n "$SOURCE_ROOT" ]] && search_roots+=("$SOURCE_ROOT")
search_roots+=(
    "$HOME/TH_TKVM_CLC/Digital_Synopsys"
    "$HOME/TH_TKVM_CLC"
    "$HOME"
    "/home/share"
)

find_item() {
    local name="$1"
    local kind="$2"
    local root result

    for root in "${search_roots[@]}"; do
        [[ -e "$root" ]] || continue
        if [[ "$kind" == "dir" ]]; then
            result="$(find "$root" -path "$PROJECT_ROOT" -prune -o -type d -name "$name" -print 2>/dev/null | head -n 1 || true)"
        else
            result="$(find "$root" -path "$PROJECT_ROOT" -prune -o -type f -name "$name" -print 2>/dev/null | head -n 1 || true)"
        fi
        if [[ -n "$result" ]]; then
            printf '%s\n' "$result"
            return 0
        fi
    done
    return 1
}

install_item() {
    local name="$1"
    local destination="$2"
    local kind="${3:-file}"
    local source

    if [[ -e "$destination" || -L "$destination" ]]; then
        echo "OK: $destination"
        return 0
    fi

    source="$(find_item "$name" "$kind" || true)"
    if [[ -z "$source" ]]; then
        echo "MISSING: $name" >&2
        return 1
    fi

    if [[ "$MODE" == "copy" ]]; then
        cp -a "$source" "$destination"
    else
        ln -s "$source" "$destination"
    fi
    echo "INSTALLED: $destination -> $source"
}

missing=0
install_item saed32rvt_tt1p05v25c.db "$SCRIPT_DIR/db/saed32rvt_tt1p05v25c.db" || missing=1
install_item saed32_rvt.ndm "$SCRIPT_DIR/ndm/saed32_rvt.ndm" dir || missing=1
install_item saed32nm.v "$SCRIPT_DIR/verilog/saed32nm.v" || missing=1
install_item saed32nm_1p9m_mw.tf "$SCRIPT_DIR/tech/milkyway/saed32nm_1p9m_mw.tf" || missing=1
install_item saed32nm_tf_itf_tluplus.map "$SCRIPT_DIR/tech/milkyway/saed32nm_tf_itf_tluplus.map" || missing=1
install_item saed32nm_ant_1p9m.tcl "$SCRIPT_DIR/tech/milkyway/saed32nm_ant_1p9m.tcl" || true
install_item saed32nm_1p9m_gdsout_mw.map "$SCRIPT_DIR/tech/milkyway/saed32nm_1p9m_gdsout_mw.map" || true
install_item saed32nm_1p9m_Cmax.tluplus "$SCRIPT_DIR/tech/star_rcxt/saed32nm_1p9m_Cmax.tluplus" || missing=1
install_item saed32nm_1p9m_Cmin.tluplus "$SCRIPT_DIR/tech/star_rcxt/saed32nm_1p9m_Cmin.tluplus" || missing=1
install_item saed32nm_1p9m_drc_rules.rs "$SCRIPT_DIR/tech/icv_drc/saed32nm_1p9m_drc_rules.rs" || true
install_item saed32nm_rvt_oa.gds "$SCRIPT_DIR/gds/saed32nm_rvt_oa.gds" || true

if [[ $missing -ne 0 ]]; then
    cat >&2 <<'EOF'

Some mandatory library files were not found.
Search the course example directories and run again with:
  bash Lib/setup_campus_libraries.sh --source /path/to/Digital_Synopsys
EOF
    exit 1
fi

echo "Campus library setup completed."
