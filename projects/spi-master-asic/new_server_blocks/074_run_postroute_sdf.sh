#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
LIB_STATE="$PROJECT_ROOT/bootstrap/library_state.env"
EXPORT_STATE="$PROJECT_ROOT/bootstrap/export_postroute_state.env"
FORMAL_STATE="$PROJECT_ROOT/bootstrap/formal_postroute_state.env"
TB_FILE="$PROJECT_ROOT/Sim/RTL/spi_master_tb.v"
RUN_ID="$(date +%Y%m%d_%H%M%S)"
RUN_ROOT="$PROJECT_ROOT/runs/postroute_sdf"
RUN_DIR="$RUN_ROOT/$RUN_ID"
STATE="$PROJECT_ROOT/bootstrap/postroute_sdf_state.env"
AUDIT_LINES="$RUN_DIR/sdf_audit_lines.log"
AUDIT_SUMMARY="$RUN_DIR/postroute_sdf_audit.txt"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
fi

for required in "$LIB_STATE" "$EXPORT_STATE" "$FORMAL_STATE" "$TB_FILE"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_074_MISSING_FILE=$required"
        exit 2
    fi
done

source "$LIB_STATE"
source "$EXPORT_STATE"
source "$FORMAL_STATE"

for required in "$SPI_CELL_MODEL" "$SPI_EXPORT_NETLIST" "$SPI_EXPORT_SDF" "$SPI_EXPORT_LOG" "$SPI_FORMAL_POSTROUTE_LOG" "$SPI_FORMAL_POSTROUTE_SUMMARY"; do
    if [[ ! -s "$required" ]]; then
        echo "BLOCK_074_INPUT_MISSING=$required"
        exit 3
    fi
done

if ! grep -q '^BLOCK_070_POSTROUTE_EXPORT_PASS$' "$SPI_EXPORT_LOG"; then
    echo "BLOCK_074_EXPORT_PREREQUISITE_FAILED"
    exit 4
fi
if ! grep -q 'Verification SUCCEEDED' "$SPI_FORMAL_POSTROUTE_LOG" || ! grep -q '^BLOCK_072_FORMAL_POSTROUTE_SUCCEEDED$' "$SPI_FORMAL_POSTROUTE_LOG"; then
    echo "BLOCK_074_FORMAL_PREREQUISITE_FAILED"
    exit 5
fi
if ! grep -Eq '\(DELAYFILE' "$SPI_EXPORT_SDF"; then
    echo "BLOCK_074_INVALID_SDF=$SPI_EXPORT_SDF"
    exit 6
fi

VCS_BIN="$(command -v vcs 2>/dev/null || true)"
if [[ -z "$VCS_BIN" ]]; then
    echo "BLOCK_074_VCS_NOT_FOUND"
    exit 7
fi

mkdir -p "$RUN_DIR/evidence"
if ! (cd "$SPI_EXPORT_RUN_DIR" && sha256sum -c SHA256SUMS.txt) > "$RUN_DIR/export_sha256_check.log" 2>&1; then
    cat "$RUN_DIR/export_sha256_check.log"
    echo "BLOCK_074_EXPORT_SHA256_FAILED"
    exit 8
fi
echo "BLOCK_074_EXPORT_SHA256_PASS"

cd "$RUN_DIR"
ORIGINAL_SDF="$SPI_EXPORT_SDF"
MTM_SDF="$RUN_DIR/spi_master_postroute_mtm_fixed.sdf"
SIMULATION_SDF="$RUN_DIR/spi_master_postroute_vcs_compat.sdf"
EMPTY_TYP_REPORT="$RUN_DIR/evidence/sdf_empty_typ_fields_before.txt"
grep -n '::' "$ORIGINAL_SDF" > "$EMPTY_TYP_REPORT" || true
empty_typ_count="$( (grep -o '::' "$ORIGINAL_SDF" || true) | wc -l )"
empty_triplet_input_count="$( (grep -oF '(::)' "$ORIGINAL_SDF" || true) | wc -l )"
normalized_typ_count=$((empty_typ_count - empty_triplet_input_count))
sed -E 's/([-+]?[0-9]*\.?[0-9]+)::([-+]?[0-9]*\.?[0-9]+)/\1:\2:\2/g' "$ORIGINAL_SDF" > "$MTM_SDF"
single_limit_re='^[[:space:]]*\((HOLD|SETUP|RECOVERY|REMOVAL|SKEW|WIDTH|PERIOD)[[:space:]]'
two_value_re='(\([^()]*:[^()]*:[^()]*\))(\([^()]*:[^()]*:[^()]*\)|\(::\))[[:space:]]*\)$'
extra_timing_value_count="$( (grep -E "$single_limit_re" "$MTM_SDF" || true) | grep -Ec "$two_value_re" || true )"
sed -E '/^[[:space:]]*\((HOLD|SETUP|RECOVERY|REMOVAL|SKEW|WIDTH|PERIOD)[[:space:]]/ s#^(.*)(\([^()]*:[^()]*:[^()]*\))(\([^()]*:[^()]*:[^()]*\)|\(::\))([[:space:]]*\))$#\1\2\4#' "$MTM_SDF" > "$SIMULATION_SDF"
remaining_numeric_empty_typ_count="$(grep -Ec '[-+]?[0-9]*\.?[0-9]+::[-+]?[0-9]*\.?[0-9]+' "$SIMULATION_SDF" || true)"
remaining_extra_timing_count="$( (grep -E "$single_limit_re" "$SIMULATION_SDF" || true) | grep -Ec "$two_value_re" || true )"
remaining_empty_triplet_count="$( (grep -oF '(::)' "$SIMULATION_SDF" || true) | wc -l )"
if [[ ! -s "$SIMULATION_SDF" || "$remaining_numeric_empty_typ_count" -ne 0 || "$remaining_extra_timing_count" -ne 0 ]]; then
    echo "BLOCK_074_SDF_COMPATIBILITY_NORMALIZATION_FAILED"
    exit 9
fi

sdf_spec="max:spi_master_tb.dut:$SIMULATION_SDF"
sdf_hash="$(sha256sum "$ORIGINAL_SDF" | awk '{print $1}')"
simulation_sdf_hash="$(sha256sum "$SIMULATION_SDF" | awk '{print $1}')"
netlist_hash="$(sha256sum "$SPI_EXPORT_NETLIST" | awk '{print $1}')"
model_hash="$(sha256sum "$SPI_CELL_MODEL" | awk '{print $1}')"

echo "===== BLOCK 074 POST ROUTE SDF SIMULATION ====="
echo "ORIGINAL_SDF_FILE=$ORIGINAL_SDF"
echo "SIMULATION_SDF_FILE=$SIMULATION_SDF"
echo "SDF_INSTANCE=spi_master_tb.dut"
echo "SDF_MODE=MAXIMUM"
echo "ORIGINAL_SDF_SHA256=$sdf_hash"
echo "SIMULATION_SDF_SHA256=$simulation_sdf_hash"
echo "SDF_EMPTY_TYP_NORMALIZED_COUNT=$normalized_typ_count"
echo "SDF_EXTRA_TIMINGCHECK_VALUE_REMOVED_COUNT=$extra_timing_value_count"
echo "SDF_REMAINING_EMPTY_TRIPLET_COUNT=$remaining_empty_triplet_count"
echo "SDF_NORMALIZATION_POLICY=FILL_EMPTY_TYP_WITH_MAX_AND_REMOVE_EXTRA_SINGLE_LIMIT_TIMINGCHECK_VALUE"
echo "NETLIST_SHA256=$netlist_hash"
echo "CELL_MODEL_SHA256=$model_hash"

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
    "$SPI_EXPORT_NETLIST"
    "$SPI_CELL_MODEL"
    -o simv_postroute_sdf
)

set +e
"$VCS_BIN" "${vcs_args[@]}" 2>&1 | tee compile.log
compile_rc=${PIPESTATUS[0]}
set -e

echo "POSTROUTE_SDF_COMPILE_RC=$compile_rc"
if [[ "$compile_rc" -ne 0 || ! -x simv_postroute_sdf ]]; then
    echo "BLOCK_074_COMPILE_FAILED"
    exit 10
fi

set +e
./simv_postroute_sdf 2>&1 | tee simulation.log
simulation_rc=${PIPESTATUS[0]}
set -e

echo "POSTROUTE_SDF_SIM_RC=$simulation_rc"
if [[ "$simulation_rc" -ne 0 ]]; then
    echo "BLOCK_074_SIMULATION_FAILED"
    exit 11
fi

grep -Eih 'sdf|annotat|timing violation' compile.log simulation.log > "$AUDIT_LINES" || true

annotation_count="$(grep -Eic 'SDF annotation completed|Doing SDF annotation.*Done' compile.log || true)"
total_errors="$(awk '/Total errors:/ {v=$3} END {print v+0}' compile.log)"
total_warnings="$(awk '/Total warnings:/ {v=$3} END {print v+0}' compile.log)"
sdf_error_count="$( (grep -Eih 'SDF Error:|Error-\[SDF|Fatal-\[SDF|SDF annotation aborted|Standard Delay Format File Parse Error' compile.log simulation.log || true) | wc -l )"
neg_tchk_missing_count="$(grep -Eic 'SDFCOM_NNTC|Need timing check option \+neg_tchk' compile.log || true)"
negative_limit_count="$(grep -Ec 'Warning-\[SDFCOM_NL\]' compile.log || true)"
iopath_missing_count="$(grep -Eic 'IOPATH not found' compile.log || true)"
timing_violation_count="$(grep -Eic 'Timing violation' simulation.log || true)"
timeout_count="$(grep -Ec 'ERROR: Simulation timeout' simulation.log || true)"
passed_transactions="$(awk -F: '/Passed transactions/ {gsub(/[[:space:]]/,"",$2); v=$2} END {print v+0}' simulation.log)"
failed_checks="$(awk -F: '/Failed checks/ {gsub(/[[:space:]]/,"",$2); v=$2} END {print v+0}' simulation.log)"
test_passed_count="$(grep -c '^TEST PASSED$' simulation.log || true)"
other_sdf_codes="$(grep -oE 'Warning-\[SDF[^]]+\]' compile.log | sort -u | grep -Ev 'Warning-\[(SDFCOM_NL|SDFCOM_INF)\]' | paste -sd, - || true)"

echo "SDF_ANNOTATION_COMPLETE_COUNT=$annotation_count"
echo "SDF_TOTAL_ERRORS=$total_errors"
echo "SDF_TOTAL_WARNINGS=$total_warnings"
echo "SDF_ERROR_COUNT=$sdf_error_count"
echo "NEG_TCHK_MISSING_COUNT=$neg_tchk_missing_count"
echo "NEGATIVE_LIMIT_COUNT=$negative_limit_count"
echo "IOPATH_MISSING_COUNT=$iopath_missing_count"
echo "OTHER_SDF_WARNING_CODES=${other_sdf_codes:-NONE}"
echo "TIMING_VIOLATION_COUNT=$timing_violation_count"
echo "PASSED_TRANSACTIONS=$passed_transactions"
echo "FAILED_CHECKS=$failed_checks"

if [[ "$annotation_count" -lt 1 || "$total_errors" -ne 0 || "$sdf_error_count" -ne 0 || "$neg_tchk_missing_count" -ne 0 ]]; then
    echo "BLOCK_074_SDF_CORE_ANNOTATION_FAILED"
    exit 12
fi
if [[ "$timing_violation_count" -ne 0 || "$timeout_count" -ne 0 ]]; then
    echo "BLOCK_074_TIMING_OR_TIMEOUT_FAILED"
    exit 13
fi
if [[ "$passed_transactions" -ne 8 || "$failed_checks" -ne 0 || "$test_passed_count" -ne 1 ]]; then
    echo "BLOCK_074_FUNCTIONAL_CHECK_FAILED"
    exit 14
fi
if [[ ! -s spi_master.vpd ]]; then
    echo "BLOCK_074_VPD_MISSING"
    exit 15
fi

if [[ "$negative_limit_count" -eq 0 && "$iopath_missing_count" -eq 0 && -z "$other_sdf_codes" ]]; then
    annotation_status="FULL_ANNOTATION_PASS"
    scope_status="FULL_PASS"
else
    annotation_status="PARTIAL_VENDOR_MODEL_COMPATIBILITY"
    scope_status="SCOPED_PASS"
fi

printf 'REPORT_VERSION=1\n' > "$AUDIT_SUMMARY"
printf 'DESIGN=spi_master\n' >> "$AUDIT_SUMMARY"
printf 'STAGE=POST_ROUTE_MAX_SDF\n' >> "$AUDIT_SUMMARY"
printf 'RUN_DIR=%s\n' "$RUN_DIR" >> "$AUDIT_SUMMARY"
printf 'ORIGINAL_SDF_FILE=%s\n' "$ORIGINAL_SDF" >> "$AUDIT_SUMMARY"
printf 'SIMULATION_SDF_FILE=%s\n' "$SIMULATION_SDF" >> "$AUDIT_SUMMARY"
printf 'ORIGINAL_SDF_SHA256=%s\n' "$sdf_hash" >> "$AUDIT_SUMMARY"
printf 'SIMULATION_SDF_SHA256=%s\n' "$simulation_sdf_hash" >> "$AUDIT_SUMMARY"
printf 'SDF_EMPTY_TYP_NORMALIZED_COUNT=%s\n' "$normalized_typ_count" >> "$AUDIT_SUMMARY"
printf 'SDF_EXTRA_TIMINGCHECK_VALUE_REMOVED_COUNT=%s\n' "$extra_timing_value_count" >> "$AUDIT_SUMMARY"
printf 'SDF_REMAINING_EMPTY_TRIPLET_COUNT=%s\n' "$remaining_empty_triplet_count" >> "$AUDIT_SUMMARY"
printf 'SDF_NORMALIZATION_POLICY=FILL_EMPTY_TYP_WITH_MAX_AND_REMOVE_EXTRA_SINGLE_LIMIT_TIMINGCHECK_VALUE\n' >> "$AUDIT_SUMMARY"
printf 'NETLIST_SHA256=%s\n' "$netlist_hash" >> "$AUDIT_SUMMARY"
printf 'CELL_MODEL_SHA256=%s\n' "$model_hash" >> "$AUDIT_SUMMARY"
printf 'ANNOTATION_COMPLETE_COUNT=%s\n' "$annotation_count" >> "$AUDIT_SUMMARY"
printf 'TOTAL_ERRORS=%s\n' "$total_errors" >> "$AUDIT_SUMMARY"
printf 'TOTAL_WARNINGS=%s\n' "$total_warnings" >> "$AUDIT_SUMMARY"
printf 'SDF_ERROR_COUNT=%s\n' "$sdf_error_count" >> "$AUDIT_SUMMARY"
printf 'NEG_TCHK_MISSING_COUNT=%s\n' "$neg_tchk_missing_count" >> "$AUDIT_SUMMARY"
printf 'SDFCOM_NL_COUNT=%s\n' "$negative_limit_count" >> "$AUDIT_SUMMARY"
printf 'IOPATH_MISSING_COUNT=%s\n' "$iopath_missing_count" >> "$AUDIT_SUMMARY"
printf 'OTHER_SDF_WARNING_CODES=%s\n' "${other_sdf_codes:-NONE}" >> "$AUDIT_SUMMARY"
printf 'TIMING_VIOLATION_COUNT=%s\n' "$timing_violation_count" >> "$AUDIT_SUMMARY"
printf 'PASSED_TRANSACTIONS=%s\n' "$passed_transactions" >> "$AUDIT_SUMMARY"
printf 'FAILED_CHECKS=%s\n' "$failed_checks" >> "$AUDIT_SUMMARY"
printf 'FUNCTIONAL_STATUS=PASS_8_OF_8\n' >> "$AUDIT_SUMMARY"
printf 'SDF_ANNOTATION_STATUS=%s\n' "$annotation_status" >> "$AUDIT_SUMMARY"
printf 'SCOPE_STATUS=%s\n' "$scope_status" >> "$AUDIT_SUMMARY"
printf 'STATIC_TIMING_AUTHORITY=ICC2_POST_ROUTE_STA\n' >> "$AUDIT_SUMMARY"
printf 'SIGNOFF_STATUS=NOT_EXTRACTED_LVS_OR_FOUNDRY_SIGNOFF\n' >> "$AUDIT_SUMMARY"

cp -p "$SPI_FORMAL_POSTROUTE_SUMMARY" "$RUN_DIR/evidence/formal_postroute_summary.rpt"
cp -p "$SPI_EXPORT_RUN_DIR/reports/export_timing_setup.rpt" "$RUN_DIR/evidence/"
cp -p "$SPI_EXPORT_RUN_DIR/reports/export_timing_hold.rpt" "$RUN_DIR/evidence/"

sha256sum compile.log simulation.log spi_master.vpd spi_master_postroute_mtm_fixed.sdf spi_master_postroute_vcs_compat.sdf sdf_audit_lines.log postroute_sdf_audit.txt evidence/* export_sha256_check.log > SHA256SUMS.txt
EVIDENCE_PACKAGE="$RUN_DIR/PostRoute_SDF_Evidence.tar.gz"
tar -czf "$EVIDENCE_PACKAGE" compile.log simulation.log spi_master.vpd spi_master_postroute_mtm_fixed.sdf spi_master_postroute_vcs_compat.sdf sdf_audit_lines.log postroute_sdf_audit.txt evidence export_sha256_check.log SHA256SUMS.txt

ln -sfn "$RUN_DIR" "$RUN_ROOT/latest"
printf "export SPI_POSTROUTE_SDF_RUN_ID='%s'\n" "$RUN_ID" > "$STATE"
printf "export SPI_POSTROUTE_SDF_RUN_DIR='%s'\n" "$RUN_DIR" >> "$STATE"
printf "export SPI_POSTROUTE_SDF_COMPILE_LOG='%s'\n" "$RUN_DIR/compile.log" >> "$STATE"
printf "export SPI_POSTROUTE_SDF_LOG='%s'\n" "$RUN_DIR/simulation.log" >> "$STATE"
printf "export SPI_POSTROUTE_SDF_VPD='%s'\n" "$RUN_DIR/spi_master.vpd" >> "$STATE"
printf "export SPI_POSTROUTE_SDF_AUDIT='%s'\n" "$AUDIT_SUMMARY" >> "$STATE"
printf "export SPI_POSTROUTE_SDF_EVIDENCE='%s'\n" "$EVIDENCE_PACKAGE" >> "$STATE"

echo "POSTROUTE_SDF_RUN_DIR=$RUN_DIR"
echo "POSTROUTE_SDF_VPD=$RUN_DIR/spi_master.vpd"
echo "POSTROUTE_SDF_AUDIT=$AUDIT_SUMMARY"
echo "POSTROUTE_SDF_EVIDENCE=$EVIDENCE_PACKAGE"
echo "BLOCK_074_POSTROUTE_SDF_FUNCTIONAL_PASS"
echo "BLOCK_074_POSTROUTE_SDF_CORE_ANNOTATION_PASS"
if [[ "$scope_status" == "FULL_PASS" ]]; then
    echo "BLOCK_074_POSTROUTE_SDF_FULL_ANNOTATION_PASS"
else
    echo "BLOCK_074_POSTROUTE_SDF_SCOPED_PASS"
fi
