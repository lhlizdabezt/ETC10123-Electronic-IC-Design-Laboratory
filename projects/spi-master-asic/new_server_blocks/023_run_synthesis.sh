#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
RTL_STATE="$PROJECT_ROOT/bootstrap/rtl_state.env"
LIB_STATE="$PROJECT_ROOT/bootstrap/library_state.env"
RTL_FILE="$PROJECT_ROOT/RTL/spi_master.v"
SDC_FILE="$PROJECT_ROOT/cons/dc.sdc"
TCL_FILE="$PROJECT_ROOT/syn/scripts/022_synth.tcl"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/syn"
RUN_DIR="$RUN_ROOT/$RUN_ID"
STATE="$PROJECT_ROOT/bootstrap/syn_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$RTL_STATE" "$LIB_STATE" "$RTL_FILE" "$SDC_FILE" "$TCL_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_023_MISSING_FILE=$required"
        exit 2
    fi
done

source "$RTL_STATE"
source "$LIB_STATE"

if ! grep -q '^TEST PASSED$' "$SPI_RTL_RUN_DIR/simulation.log"; then
    echo "BLOCK_023_RTL_PREREQUISITE_FAILED"
    exit 3
fi

for required in "$SPI_TECH_DB" "$SPI_REF_NDM"; do
    if [[ ! -e "$required" ]]; then
        echo "BLOCK_023_LIBRARY_LINK_BROKEN=$required"
        exit 4
    fi
done

DC_BIN="$(command -v dc_shell 2>/dev/null || true)"
if [[ -z "$DC_BIN" ]]; then
    echo "BLOCK_023_DC_SHELL_NOT_FOUND"
    exit 5
fi

mkdir -p "$RUN_DIR"
export SPI_SYN_RUN_DIR="$RUN_DIR"

set +e
"$DC_BIN" -f "$TCL_FILE" 2>&1 | tee "$RUN_DIR/dc_shell.log"
dc_rc=${PIPESTATUS[0]}
set -e

echo "DC_SHELL_RC=$dc_rc"
if [[ "$dc_rc" -ne 0 ]]; then
    echo "BLOCK_023_DC_SHELL_FAILED"
    exit 6
fi

if grep -Eq '^[[:space:]]*Error:' "$RUN_DIR/dc_shell.log"; then
    echo "BLOCK_023_DC_LOG_HAS_ERROR"
    exit 7
fi

if ! grep -q '^BLOCK_022_SYNTHESIS_COMPLETED$' "$RUN_DIR/dc_shell.log"; then
    echo "BLOCK_023_SYNTH_MARKER_MISSING"
    exit 8
fi

outputs=(
    "$RUN_DIR/output/spi_master_mapped.v"
    "$RUN_DIR/output/spi_master_mapped.ddc"
    "$RUN_DIR/output/spi_master_mapped.sdc"
    "$RUN_DIR/output/spi_master_mapped.sdf"
    "$RUN_DIR/output/spi_master.svf"
)

for output in "${outputs[@]}"; do
    if [[ ! -s "$output" ]]; then
        echo "BLOCK_023_OUTPUT_MISSING=$output"
        exit 9
    fi
    echo "SYNTH_OUTPUT_OK=$output"
done

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_SYN_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_SYN_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_SYN_NETLIST='%s'\n" "$RUN_DIR/output/spi_master_mapped.v" >> "$STATE"
printf "export SPI_SYN_DDC='%s'\n" "$RUN_DIR/output/spi_master_mapped.ddc" >> "$STATE"
printf "export SPI_SYN_SDC='%s'\n" "$RUN_DIR/output/spi_master_mapped.sdc" >> "$STATE"
printf "export SPI_SYN_SDF='%s'\n" "$RUN_DIR/output/spi_master_mapped.sdf" >> "$STATE"
printf "export SPI_SYN_SVF='%s'\n" "$RUN_DIR/output/spi_master.svf" >> "$STATE"

echo "SYN_RUN_DIR=$RUN_DIR"
echo "SYN_STATE=$STATE"
echo "BLOCK_023_SYNTHESIS_PASS"
