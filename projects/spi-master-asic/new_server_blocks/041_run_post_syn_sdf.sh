#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
SYN_STATE="$PROJECT_ROOT/bootstrap/syn_state.env"
LIB_STATE="$PROJECT_ROOT/bootstrap/library_state.env"
ZERO_STATE="$PROJECT_ROOT/bootstrap/post_syn_zero_state.env"
TB_FILE="$PROJECT_ROOT/Sim/RTL/spi_master_tb.v"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/post_syn_sdf"
RUN_DIR="$RUN_ROOT/$RUN_ID"
STATE="$PROJECT_ROOT/bootstrap/post_syn_sdf_state.env"
AUDIT_LINES="$RUN_DIR/sdf_audit_lines.log"
AUDIT_SUMMARY="$RUN_DIR/sdf_audit_summary.txt"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$SYN_STATE" "$LIB_STATE" "$ZERO_STATE" "$TB_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_041_MISSING_FILE=$required"
        exit 2
    fi
done

source "$SYN_STATE"
source "$LIB_STATE"
source "$ZERO_STATE"

if ! grep -q '^TEST PASSED$' "$SPI_POST_SYN_ZERO_LOG"; then
    echo "BLOCK_041_ZERO_DELAY_PREREQUISITE_FAILED"
    exit 3
fi

for required in "$SPI_SYN_NETLIST" "$SPI_SYN_SDF" "$SPI_CELL_MODEL"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_041_GATE_INPUT_MISSING=$required"
        exit 4
    fi
done

if ! grep -Eq '\(DELAYFILE' "$SPI_SYN_SDF"; then
    echo "BLOCK_041_INVALID_SDF=$SPI_SYN_SDF"
    exit 5
fi

VCS_BIN="$(command -v vcs 2>/dev/null || true)"
if [[ -z "$VCS_BIN" ]]; then
    echo "BLOCK_041_VCS_NOT_FOUND"
    exit 6
fi

mkdir -p "$RUN_DIR"
cd "$RUN_DIR"

sdf_spec="max:spi_master_tb.dut:$SPI_SYN_SDF"
sdf_hash="$(sha256sum "$SPI_SYN_SDF" | awk '{print $1}')"

echo "SDF_FILE=$SPI_SYN_SDF"
echo "SDF_INSTANCE=spi_master_tb.dut"
echo "SDF_MODE=MAXIMUM"
echo "SDF_SHA256=$sdf_hash"

vcs_args=(
    -full64
    -debug_access+all
    -timescale=1ns/1ps
    -top spi_master_tb
    -sdf
    "$sdf_spec"
    +sdfverbose
    +neg_tchk
    "$TB_FILE"
    "$SPI_SYN_NETLIST"
    "$SPI_CELL_MODEL"
    -o simv_post_syn_sdf
)

set +e
"$VCS_BIN" "${vcs_args[@]}" 2>&1 | tee compile.log
compile_rc=${PIPESTATUS[0]}
set -e

echo "POST_SYN_SDF_COMPILE_RC=$compile_rc"
if [[ "$compile_rc" -ne 0 || ! -x simv_post_syn_sdf ]]; then
    echo "BLOCK_041_COMPILE_FAILED"
    exit 7
fi

set +e
./simv_post_syn_sdf 2>&1 | tee simulation.log
simulation_rc=${PIPESTATUS[0]}
set -e

echo "POST_SYN_SDF_SIM_RC=$simulation_rc"
if [[ "$simulation_rc" -ne 0 ]]; then
    echo "BLOCK_041_SIMULATION_FAILED"
    exit 8
fi

grep -Eih 'sdf|annotat|timing violation' compile.log simulation.log > "$AUDIT_LINES" || true

if [[ ! -s "$AUDIT_LINES" ]]; then
    echo "BLOCK_041_NO_SDF_ANNOTATION_EVIDENCE"
    exit 9
fi

annotation_complete_count="$(grep -Eic 'SDF annotation completed|Doing SDF annotation.*Done' "$AUDIT_LINES" || true)"
sdf_error_count="$(grep -Eic 'SDF Error:|Error-\[SDF|Fatal-\[SDF|SDF.*(failed|cannot|unable)' "$AUDIT_LINES" || true)"
neg_tchk_missing_count="$(grep -Eic 'SDFCOM_NNTC|Need timing check option \+neg_tchk' "$AUDIT_LINES" || true)"
negative_limit_count="$(grep -Eic 'SDFCOM_NL|Negative Limit Not Allowed' "$AUDIT_LINES" || true)"
iopath_missing_count="$(grep -Eic 'IOPATH not found' "$AUDIT_LINES" || true)"
timing_violation_count="$(grep -Eic 'Timing violation' simulation.log || true)"

echo "SDF_ANNOTATION_COMPLETE_COUNT=$annotation_complete_count"
echo "SDF_ERROR_COUNT=$sdf_error_count"
echo "NEG_TCHK_MISSING_COUNT=$neg_tchk_missing_count"
echo "NEGATIVE_LIMIT_COUNT=$negative_limit_count"
echo "IOPATH_MISSING_COUNT=$iopath_missing_count"
echo "TIMING_VIOLATION_COUNT=$timing_violation_count"

if [[ "$annotation_complete_count" -lt 1 ]]; then
    echo "BLOCK_041_ANNOTATION_COMPLETION_MISSING"
    exit 10
fi

if [[ "$sdf_error_count" -ne 0 || "$neg_tchk_missing_count" -ne 0 || "$negative_limit_count" -ne 0 || "$timing_violation_count" -ne 0 ]]; then
    echo "BLOCK_041_SDF_OR_TIMING_DIAGNOSTIC_FOUND"
    cat "$AUDIT_LINES"
    exit 11
fi

if ! grep -q '^TEST PASSED$' simulation.log; then
    echo "BLOCK_041_TEST_MARKER_MISSING"
    exit 12
fi

if ! grep -q 'Passed transactions : 8' simulation.log; then
    echo "BLOCK_041_TRANSACTION_COUNT_BAD"
    exit 13
fi

if ! grep -q 'Failed checks       : 0' simulation.log; then
    echo "BLOCK_041_FAILURE_COUNT_BAD"
    exit 14
fi

if [[ ! -s spi_master.vpd ]]; then
    echo "BLOCK_041_VPD_MISSING"
    exit 15
fi

if [[ "$iopath_missing_count" -eq 0 ]]; then
    annotation_status="PASS"
else
    annotation_status="IOPATH_REVIEW_REQUIRED"
fi

printf 'SDF_ANNOTATION_STATUS=%s\n' "$annotation_status" > "$AUDIT_SUMMARY"
printf 'FUNCTIONAL_RESULT=PASS_8_OF_8\n' >> "$AUDIT_SUMMARY"
printf 'SDF_MODE=MAXIMUM\n' >> "$AUDIT_SUMMARY"
printf 'SDF_INSTANCE=spi_master_tb.dut\n' >> "$AUDIT_SUMMARY"
printf 'SDF_FILE=%s\n' "$SPI_SYN_SDF" >> "$AUDIT_SUMMARY"
printf 'SDF_SHA256=%s\n' "$sdf_hash" >> "$AUDIT_SUMMARY"
printf 'COMPILE_RC=%s\n' "$compile_rc" >> "$AUDIT_SUMMARY"
printf 'SIMULATION_RC=%s\n' "$simulation_rc" >> "$AUDIT_SUMMARY"
printf 'ANNOTATION_COMPLETE_COUNT=%s\n' "$annotation_complete_count" >> "$AUDIT_SUMMARY"
printf 'SDF_ERROR_COUNT=%s\n' "$sdf_error_count" >> "$AUDIT_SUMMARY"
printf 'NEG_TCHK_MISSING_COUNT=%s\n' "$neg_tchk_missing_count" >> "$AUDIT_SUMMARY"
printf 'NEGATIVE_LIMIT_COUNT=%s\n' "$negative_limit_count" >> "$AUDIT_SUMMARY"
printf 'IOPATH_MISSING_COUNT=%s\n' "$iopath_missing_count" >> "$AUDIT_SUMMARY"
printf 'TIMING_VIOLATION_COUNT=%s\n' "$timing_violation_count" >> "$AUDIT_SUMMARY"
printf 'AUDIT_LINES=%s\n' "$AUDIT_LINES" >> "$AUDIT_SUMMARY"

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_POST_SYN_SDF_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_POST_SYN_SDF_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_POST_SYN_SDF_LOG='%s'\n" "$RUN_DIR/simulation.log" >> "$STATE"
printf "export SPI_POST_SYN_SDF_VPD='%s'\n" "$RUN_DIR/spi_master.vpd" >> "$STATE"
printf "export SPI_POST_SYN_SDF_AUDIT='%s'\n" "$AUDIT_SUMMARY" >> "$STATE"
printf "export SPI_POST_SYN_SDF_AUDIT_LINES='%s'\n" "$AUDIT_LINES" >> "$STATE"

echo "POST_SYN_SDF_RUN_DIR=$RUN_DIR"
echo "POST_SYN_SDF_VPD=$RUN_DIR/spi_master.vpd"
echo "SDF_AUDIT=$AUDIT_SUMMARY"
echo "BLOCK_041_POST_SYN_SDF_FUNCTIONAL_PASS"
echo "BLOCK_041_SDF_CORE_ANNOTATION_PASS"
if [[ "$iopath_missing_count" -eq 0 ]]; then
    echo "BLOCK_041_SDF_ANNOTATION_PASS"
else
    echo "SDF_IOPATH_REVIEW_REQUIRED=$iopath_missing_count"
fi
