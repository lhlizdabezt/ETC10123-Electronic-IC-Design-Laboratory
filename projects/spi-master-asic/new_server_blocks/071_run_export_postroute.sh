#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
ROUTE_STATE="$PROJECT_ROOT/bootstrap/route_opt_state.env"
CTS_STATE="$PROJECT_ROOT/bootstrap/clock_opt_state.env"
TCL_FILE="$PROJECT_ROOT/PnR/scripts/070_export_postroute.tcl"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/export_postroute"
RUN_DIR="$RUN_ROOT/$RUN_ID"
LOG="$RUN_DIR/icc2_shell.log"
STATE="$PROJECT_ROOT/bootstrap/export_postroute_state.env"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$ROUTE_STATE" "$CTS_STATE" "$TCL_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_071_MISSING_FILE=$required"
        exit 2
    fi
done

source "$ROUTE_STATE"
source "$CTS_STATE"

for marker in BLOCK_068_ROUTE_OPT_PASS ROUTE_OPEN_NETS=0 ROUTE_DRC=0 ROUTE_ANTENNA=0 ROUTE_LEGALITY=1; do
    if ! grep -q "^${marker}$" "$SPI_ROUTE_LOG"; then
        echo "BLOCK_071_ROUTE_PREREQUISITE_BAD=$marker"
        exit 3
    fi
done

if [[ ! -d "$SPI_ROUTE_DLIB" ]]; then
    echo "BLOCK_071_ROUTE_DLIB_MISSING=$SPI_ROUTE_DLIB"
    exit 4
fi

map_candidates=(
    "$PROJECT_ROOT/Lib/tech/milkyway/saed32nm_1p9m_gdsout_mw.map"
    /home/share/PDK/TH_TKVM_CLC/Digital_Synopsys/Lib/tech/milkyway/saed32nm_1p9m_gdsout_mw.map
    /home/share/PDK/Synopsys/SAED32_EDK/tech/milkyway/saed32nm_1p9m_gdsout_mw.map
)
gds_candidates=(
    "$PROJECT_ROOT/Lib/gds/saed32nm_rvt_oa.gds"
    /home/share/PDK/TH_TKVM_CLC/Digital_Synopsys/Lib/gds/saed32nm_rvt_oa.gds
    /home/share/PDK/Synopsys/SAED32_EDK/lib/stdcell_rvt/gds/saed32nm_rvt_oa.gds
)
antenna_candidates=(
    "$PROJECT_ROOT/Lib/tech/milkyway/saed32nm_ant_1p9m.tcl"
    /home/share/PDK/TH_TKVM_CLC/Digital_Synopsys/Lib/tech/milkyway/saed32nm_ant_1p9m.tcl
    /home/share/PDK/Synopsys/SAED32_EDK/tech/milkyway/saed32nm_ant_1p9m.tcl
)

GDS_MAP=""
REF_GDS=""
ANTENNA_TCL=""
for candidate in "${map_candidates[@]}"; do
    if [[ -s "$candidate" ]]; then GDS_MAP="$candidate"; break; fi
done
for candidate in "${gds_candidates[@]}"; do
    if [[ -s "$candidate" ]]; then REF_GDS="$candidate"; break; fi
done
for candidate in "${antenna_candidates[@]}"; do
    if [[ -s "$candidate" ]]; then ANTENNA_TCL="$candidate"; break; fi
done
if [[ -z "$GDS_MAP" || -z "$REF_GDS" || -z "$ANTENNA_TCL" ]]; then
    echo "BLOCK_071_EXPORT_INPUT_MISSING=map_${GDS_MAP}_ref_${REF_GDS}_antenna_${ANTENNA_TCL}"
    exit 5
fi

ICC2_BIN="$(command -v icc2_shell 2>/dev/null || true)"
if [[ -z "$ICC2_BIN" ]]; then
    echo "BLOCK_071_ICC2_SHELL_NOT_FOUND"
    exit 6
fi

mkdir -p "$RUN_DIR/work" "$RUN_DIR/evidence"
cp -a "$SPI_ROUTE_DLIB" "$RUN_DIR/work/"
EXPORT_DLIB="$RUN_DIR/work/$(basename "$SPI_ROUTE_DLIB")"

export SPI_EXPORT_RUN_DIR="$RUN_DIR"
export SPI_EXPORT_DLIB="$EXPORT_DLIB"
export SPI_EXPORT_GDS_MAP="$GDS_MAP"
export SPI_EXPORT_REF_GDS="$REF_GDS"
export SPI_EXPORT_ANTENNA_TCL="$ANTENNA_TCL"

set +e
"$ICC2_BIN" -f "$TCL_FILE" 2>&1 | tee "$LOG"
icc2_rc=${PIPESTATUS[0]}
set -e

echo "ICC2_RC=$icc2_rc"
if [[ "$icc2_rc" -ne 0 ]]; then
    echo "BLOCK_071_ICC2_FAILED"
    exit 7
fi
if grep -Eq '^[[:space:]]*Error:' "$LOG"; then
    echo "BLOCK_071_ICC2_LOG_HAS_ERROR"
    exit 8
fi
if ! grep -q '^BLOCK_070_POSTROUTE_EXPORT_PASS$' "$LOG"; then
    echo "BLOCK_071_EXPORT_MARKER_MISSING"
    exit 9
fi

outputs=(
    "$RUN_DIR/output/spi_master_postroute.v"
    "$RUN_DIR/output/spi_master_postroute.sdf"
    "$RUN_DIR/output/spi_master_postroute.sdc"
    "$RUN_DIR"/output/spi_master_postroute.spef*
    "$RUN_DIR/output/spi_master_postroute.def"
    "$RUN_DIR/output/spi_master_postroute.gds"
)
for output in "${outputs[@]}"; do
    if [[ ! -s "$output" ]]; then
        echo "BLOCK_071_OUTPUT_MISSING=$output"
        exit 10
    fi
done

cp -p "$SPI_ROUTE_REPORT_DIR/post_route_check_routes_final.rpt" "$RUN_DIR/evidence/"
cp -p "$SPI_ROUTE_REPORT_DIR/post_route_qor.rpt" "$RUN_DIR/evidence/"
cp -p "$SPI_ROUTE_REPORT_DIR/post_route_timing_setup.rpt" "$RUN_DIR/evidence/"
cp -p "$SPI_ROUTE_REPORT_DIR/post_route_timing_hold.rpt" "$RUN_DIR/evidence/"
cp -p "$SPI_ROUTE_REPORT_DIR/post_route_pg_drc.rpt" "$RUN_DIR/evidence/"
cp -p "$SPI_ROUTE_REPORT_DIR/post_route_pg_missing_vias.rpt" "$RUN_DIR/evidence/"
cp -p "$SPI_CTS_REPORT_DIR/post_cts_clock_structure.rpt" "$RUN_DIR/evidence/"
cp -p "$SPI_CTS_REPORT_DIR/post_cts_clock_skew.rpt" "$RUN_DIR/evidence/"

(cd "$RUN_DIR" && sha256sum output/* evidence/* icc2_shell.log > SHA256SUMS.txt)
PACKAGE="$RUN_DIR/SPI_PostRoute_Deliverables.tar.gz"
tar -czf "$PACKAGE" -C "$RUN_DIR" output evidence icc2_shell.log SHA256SUMS.txt

setup_slack="$(awk -F= '/^EXPORT_SETUP_SLACK=/ {value=$2} END {print value}' "$LOG")"
hold_slack="$(awk -F= '/^EXPORT_HOLD_SLACK=/ {value=$2} END {print value}' "$LOG")"
ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_EXPORT_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_EXPORT_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_EXPORT_LOG='%s'\n" "$LOG" >> "$STATE"
printf "export SPI_EXPORT_OUTPUT_DIR='%s'\n" "$RUN_DIR/output" >> "$STATE"
printf "export SPI_EXPORT_PACKAGE='%s'\n" "$PACKAGE" >> "$STATE"
printf "export SPI_EXPORT_NETLIST='%s'\n" "$RUN_DIR/output/spi_master_postroute.v" >> "$STATE"
printf "export SPI_EXPORT_SDF='%s'\n" "$RUN_DIR/output/spi_master_postroute.sdf" >> "$STATE"

echo "EXPORT_RUN_DIR=$RUN_DIR"
echo "EXPORT_PACKAGE=$PACKAGE"
echo "EXPORT_SETUP_SLACK=$setup_slack"
echo "EXPORT_HOLD_SLACK=$hold_slack"
echo "EXPORT_STATE=$STATE"
echo "BLOCK_071_POSTROUTE_EXPORT_PASS"
