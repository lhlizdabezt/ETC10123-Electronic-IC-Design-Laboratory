#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
BOOT_DIR="$PROJECT_ROOT/bootstrap"
LOG_DIR="$BOOT_DIR/logs"
STAMP="$(date +%Y%m%d_%H%M%S)"
LOG="$LOG_DIR/000_server_probe_$STAMP.log"
CATALOG="$BOOT_DIR/saed32_catalog.txt"
STATE="$BOOT_DIR/server_state.env"

mkdir -p "$LOG_DIR"
exec > >(tee "$LOG") 2>&1

echo "===== BLOCK 000 SERVER PROBE ====="
echo "USER=$(id -un)"
echo "HOST=$(hostname)"
echo "HOME=$HOME"
echo "PWD=$PWD"
echo "PROJECT_ROOT=$PROJECT_ROOT"
echo "DISPLAY=${DISPLAY:-NOT_SET}"
echo "DATE=$(date '+%F %T %z')"
uname -a
df -h "$HOME" | tail -n 1

ENV_FILE=/home/share/Env/synopsys_setup.env
if [[ -f "$ENV_FILE" ]]; then
    set +u
    source "$ENV_FILE"
    set -u
    echo "SYNOPSYS_ENV_OK=$ENV_FILE"
else
    echo "SYNOPSYS_ENV_MISSING=$ENV_FILE"
fi

tool_missing=0
for tool in vcs dc_shell fm_shell icc2_shell; do
    path="$(command -v "$tool" 2>/dev/null || true)"
    if [[ -n "$path" ]]; then
        echo "TOOL_OK=$tool:$path"
    else
        echo "TOOL_MISSING=$tool"
        tool_missing=$((tool_missing + 1))
    fi
done

for tool in dve icv icv_shell; do
    path="$(command -v "$tool" 2>/dev/null || true)"
    if [[ -n "$path" ]]; then
        echo "OPTIONAL_TOOL_OK=$tool:$path"
    else
        echo "OPTIONAL_TOOL_MISSING=$tool"
    fi
done

search_roots=()
for root in "$HOME/TH_TKVM_CLC" /home/share/PDK/TH_TKVM_CLC /home/share; do
    if [[ -d "$root" ]]; then
        search_roots+=("$root")
        echo "SEARCH_ROOT_OK=$root"
    fi
done

library_names=(
    saed32rvt_tt1p05v25c.db
    saed32_rvt.ndm
    saed32nm.v
    saed32nm_1p9m_mw.tf
    saed32nm_tf_itf_tluplus.map
    saed32nm_1p9m_Cmax.tluplus
    saed32nm_1p9m_Cmin.tluplus
    saed32nm_ant_1p9m.tcl
    saed32nm_1p9m_drc_rules.rs
    saed32nm_1p9m_gdsout_mw.map
    saed32nm_rvt_oa.gds
)

find_expression=()
for name in "${library_names[@]}"; do
    if [[ "${#find_expression[@]}" -ne 0 ]]; then
        find_expression+=(-o)
    fi
    find_expression+=(-name "$name")
done

set +e
timeout 60 find "${search_roots[@]}" \( "${find_expression[@]}" \) -print 2>/dev/null | sort -u > "$CATALOG"
find_rc=${PIPESTATUS[0]}
set -e

echo "FIND_RC=$find_rc"
echo "CATALOG=$CATALOG"
cat "$CATALOG"

mandatory_names=(
    saed32rvt_tt1p05v25c.db
    saed32_rvt.ndm
    saed32nm.v
    saed32nm_1p9m_mw.tf
    saed32nm_tf_itf_tluplus.map
    saed32nm_1p9m_Cmax.tluplus
    saed32nm_1p9m_Cmin.tluplus
)

mandatory_missing=0
for name in "${mandatory_names[@]}"; do
    if grep -q "/$name$" "$CATALOG"; then
        echo "LIB_OK=$name"
    else
        echo "LIB_MISSING=$name"
        mandatory_missing=$((mandatory_missing + 1))
    fi
done

printf "export SPI_PROJECT_ROOT='%s'\n" "$PROJECT_ROOT" > "$STATE"
printf "export SPI_BOOT_LOG='%s'\n" "$LOG" >> "$STATE"
printf "export SPI_SAED32_CATALOG='%s'\n" "$CATALOG" >> "$STATE"

echo "TOOL_MISSING_COUNT=$tool_missing"
echo "LIB_MISSING_COUNT=$mandatory_missing"
echo "STATE_FILE=$STATE"

if [[ "$tool_missing" -ne 0 || "$mandatory_missing" -ne 0 ]]; then
    echo "BLOCK_000_BLOCKED"
    exit 2
fi

echo "BLOCK_000_SERVER_READY"
