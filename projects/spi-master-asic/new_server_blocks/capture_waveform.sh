#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="${SPI_PROJECT_ROOT:-$HOME/TH_TKVM_CLC/SPI_Project_CLEAN}"
if [[ -s /home/share/Env/synopsys_setup.env ]]; then
    source /home/share/Env/synopsys_setup.env
fi
source "$PROJECT_ROOT/bootstrap/post_layout_capture_state.env"

VPD="$SPI_CAPTURE_DIR/artifacts/spi_master_postroute.vpd"
[[ -s "$VPD" ]] || { echo "POSTROUTE_VPD_MISSING=$VPD"; exit 2; }

echo "POSTROUTE_WAVEFORM_VPD=$VPD"
echo "WAVEFORM_SIGNALS=clk reset_n start tx_data miso sclk mosi cs_n rx_data busy done"
dve -vpd "$VPD"
