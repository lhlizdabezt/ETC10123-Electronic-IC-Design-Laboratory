#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
BOOT_DIR="$PROJECT_ROOT/bootstrap"
STATE="$BOOT_DIR/server_state.env"

if [[ ! -f "$STATE" ]]; then
    echo "BLOCK_010_MISSING_SERVER_STATE=$STATE"
    exit 2
fi

source "$STATE"

if [[ ! -f "$SPI_BOOT_LOG" ]]; then
    echo "BLOCK_010_MISSING_BOOT_LOG=$SPI_BOOT_LOG"
    exit 3
fi

if ! grep -q '^BLOCK_000_SERVER_READY$' "$SPI_BOOT_LOG"; then
    echo "BLOCK_010_SERVER_NOT_READY"
    exit 4
fi

mkdir -p "$PROJECT_ROOT/RTL"
mkdir -p "$PROJECT_ROOT/Sim/RTL"
mkdir -p "$PROJECT_ROOT/Sim/Post_Syn"
mkdir -p "$PROJECT_ROOT/Sim/Post_PnR"
mkdir -p "$PROJECT_ROOT/cons"
mkdir -p "$PROJECT_ROOT/syn/scripts"
mkdir -p "$PROJECT_ROOT/Formal/Post_syn/scripts"
mkdir -p "$PROJECT_ROOT/Formal/Post_PnR/scripts"
mkdir -p "$PROJECT_ROOT/PnR/scripts"
mkdir -p "$PROJECT_ROOT/Lib/db"
mkdir -p "$PROJECT_ROOT/Lib/ndm"
mkdir -p "$PROJECT_ROOT/Lib/verilog"
mkdir -p "$PROJECT_ROOT/Lib/gds"
mkdir -p "$PROJECT_ROOT/Lib/tech/milkyway"
mkdir -p "$PROJECT_ROOT/Lib/tech/star_rcxt"
mkdir -p "$PROJECT_ROOT/Lib/tech/icv_drc"
mkdir -p "$PROJECT_ROOT/runs/rtl"
mkdir -p "$PROJECT_ROOT/runs/syn"
mkdir -p "$PROJECT_ROOT/runs/formal_syn"
mkdir -p "$PROJECT_ROOT/runs/pnr"
mkdir -p "$PROJECT_ROOT/reports"
mkdir -p "$PROJECT_ROOT/images"
mkdir -p "$PROJECT_ROOT/scripts"

IDENTITY="$PROJECT_ROOT/bootstrap/project_identity.txt"
printf 'PROJECT=SPI Master ASIC\n' > "$IDENTITY"
printf 'TOP=spi_master\n' >> "$IDENTITY"
printf 'TECHNOLOGY=SAED32 RVT\n' >> "$IDENTITY"
printf 'OWNER=%s\n' "$(id -un)" >> "$IDENTITY"
printf 'HOST=%s\n' "$(hostname)" >> "$IDENTITY"
printf 'ROOT=%s\n' "$PROJECT_ROOT" >> "$IDENTITY"

echo "PROJECT_ROOT=$PROJECT_ROOT"
echo "IDENTITY=$IDENTITY"
find "$PROJECT_ROOT" -mindepth 1 -maxdepth 2 -type d | sort
echo "BLOCK_010_TREE_DONE"
