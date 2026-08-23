#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
PNR_DIR="$(cd "$SCRIPT_DIR/.." && pwd -P)"
cd "$PNR_DIR" || {
    echo "BLOCK_00_BAD_PNR_PATH=$PNR_DIR"
    exit 1
}

if ! command -v icc2_shell >/dev/null 2>&1; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

ICC2_BIN="$(command -v icc2_shell || true)"
if [[ -z "$ICC2_BIN" ]]; then
    echo "BLOCK_00_ICC2_NOT_FOUND"
    exit 2
fi
echo "ICC2_BIN=$ICC2_BIN"

required=(
    "./work/spi_master.dlib"
    "./scripts/pnr.tcl"
    "./scripts/power.tcl"
    "../syn/output/spi_master_mapped.v"
    "../cons/icc2.sdc"
    "../Lib/db/saed32rvt_tt1p05v25c.db"
    "../Lib/ndm/saed32_rvt.ndm"
    "../Lib/tech/milkyway/saed32nm_1p9m_mw.tf"
    "../Lib/tech/milkyway/saed32nm_tf_itf_tluplus.map"
    "../Lib/tech/star_rcxt/saed32nm_1p9m_Cmax.tluplus"
    "../Lib/tech/star_rcxt/saed32nm_1p9m_Cmin.tluplus"
)

missing=0
for item in "${required[@]}"; do
    if [[ -e "$item" ]]; then
        echo "INPUT_OK=$item"
    else
        echo "INPUT_MISSING=$item"
        missing=$((missing + 1))
    fi
done

if [[ "$missing" -ne 0 ]]; then
    echo "BLOCK_00_STOP_MISSING_INPUTS=$missing"
    exit 3
fi

RUN_ID="$(date +%Y%m%d_%H%M%S)"
FIX_DIR="$PNR_DIR/repair_signoff"
BACKUP_DIR="$PNR_DIR/backups/spi_fix_$RUN_ID"
mkdir -p "$FIX_DIR/logs" "$FIX_DIR/reports" "$PNR_DIR/backups"
mkdir "$BACKUP_DIR"

cp -a ./work/spi_master.dlib "$BACKUP_DIR/"
cp -a ./scripts "$BACKUP_DIR/"
cp -a ../cons/icc2.sdc "$BACKUP_DIR/"

for item in ./reports ./output ./output_deadline; do
    if [[ -e "$item" ]]; then
        cp -a "$item" "$BACKUP_DIR/"
    fi
done

printf '%s\n' "$RUN_ID" > "$FIX_DIR/run_id.txt"
printf "export SPI_PNR_DIR='%s'\n" "$PNR_DIR" > "$FIX_DIR/state.env"
printf "export SPI_FIX_RUN_ID='%s'\n" "$RUN_ID" >> "$FIX_DIR/state.env"
printf "export SPI_BACKUP_DIR='%s'\n" "$BACKUP_DIR" >> "$FIX_DIR/state.env"

echo "RUN_ID=$RUN_ID"
echo "BACKUP_DIR=$BACKUP_DIR"
du -sh "$BACKUP_DIR"
echo "BLOCK_00_BACKUP_DONE"
