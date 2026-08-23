#!/usr/bin/env bash
set -uo pipefail

SPI_PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
SPI_RUN_ID="$(date +%Y%m%d_%H%M%S)"
SPI_AUDIT_DIR="$SPI_PROJECT_ROOT/runs/final_audit/$SPI_RUN_ID"
SPI_EVIDENCE_DIR="$SPI_AUDIT_DIR/evidence"
SPI_AUDIT_LOG="$SPI_AUDIT_DIR/final_audit.log"
SPI_FINAL_PACKAGE="$SPI_AUDIT_DIR/SPI_Final_Verified_Evidence.tar.gz"

mkdir -p "$SPI_EVIDENCE_DIR"
exec > >(tee "$SPI_AUDIT_LOG") 2>&1

error_count=0
note_count=0

ok() {
    echo "PASS=$1"
}

bad() {
    echo "FAIL=$1"
    error_count=$((error_count + 1))
}

note() {
    echo "NOTE=$1"
    note_count=$((note_count + 1))
}

need_file() {
    local label="$1"
    local path="${2:-}"
    if [[ -n "$path" && -s "$path" ]]; then
        ok "$label:$path"
    else
        bad "$label:${path:-UNDEFINED}"
    fi
}

need_text() {
    local label="$1"
    local path="${2:-}"
    local pattern="$3"
    if [[ -n "$path" && -s "$path" ]] && grep -Eq "$pattern" "$path"; then
        ok "$label"
    else
        bad "$label:${path:-UNDEFINED}"
    fi
}

echo "===== BLOCK 075 FINAL PROJECT AUDIT ====="
echo "PROJECT_ROOT=$SPI_PROJECT_ROOT"
echo "AUDIT_DIR=$SPI_AUDIT_DIR"

if [[ -f /home/share/Env/synopsys_setup.env ]]; then
    set +u
    source /home/share/Env/synopsys_setup.env
    set -u
    ok "SYNOPSYS_ENV_LOADED"
else
    bad "SYNOPSYS_ENV_MISSING"
fi

state_files=(
    bootstrap/library_state.env
    bootstrap/rtl_state.env
    bootstrap/syn_state.env
    bootstrap/formal_syn_state.env
    bootstrap/post_syn_zero_state.env
    bootstrap/post_syn_sdf_state.env
    bootstrap/post_syn_sdf_acceptance_state.env
    bootstrap/floorplan_state.env
    bootstrap/place_opt_state.env
    bootstrap/clock_opt_state.env
    bootstrap/route_opt_state.env
    bootstrap/export_postroute_state.env
    bootstrap/formal_postroute_state.env
    bootstrap/postroute_sdf_state.env
)

cd "$SPI_PROJECT_ROOT" || exit 2

for state_file in "${state_files[@]}"; do
    if [[ -s "$state_file" ]]; then
        source "$state_file"
        ok "STATE_LOADED:$state_file"
    else
        bad "STATE_MISSING:$state_file"
    fi
done

echo "===== RTL AND SYNTHESIS ====="
SPI_RTL_LOG="${SPI_RTL_RUN_DIR:-}/simulation.log"
need_text "RTL_TEST_PASSED" "$SPI_RTL_LOG" '^TEST PASSED$'
need_text "RTL_8_TRANSACTIONS" "$SPI_RTL_LOG" 'Passed transactions[[:space:]]*:[[:space:]]*8'
need_text "RTL_ZERO_FAILURES" "$SPI_RTL_LOG" 'Failed checks[[:space:]]*:[[:space:]]*0'
need_file "RTL_VPD" "${SPI_RTL_VPD:-}"
need_file "SYN_MAPPED_NETLIST" "${SPI_SYN_NETLIST:-}"
need_file "SYN_DDC" "${SPI_SYN_DDC:-}"
need_file "SYN_AREA_REPORT" "${SPI_SYN_RUN_DIR:-}/reports/area.rpt"
need_file "SYN_SETUP_REPORT" "${SPI_SYN_RUN_DIR:-}/reports/timing_setup.rpt"
need_file "SYN_HOLD_REPORT" "${SPI_SYN_RUN_DIR:-}/reports/timing_hold.rpt"

echo "===== FORMALITY AND POST-SYNTHESIS ====="
need_text "FORMAL_SYN_SUMMARY_PASS" "${SPI_FORMAL_SYN_SUMMARY:-}" '^VERIFY_RESULT=SUCCEEDED$'
need_text "FORMAL_SYN_LOG_PASS" "${SPI_FORMAL_SYN_LOG:-}" 'Verification SUCCEEDED'
need_text "POST_SYN_ZERO_PASS" "${SPI_POST_SYN_ZERO_LOG:-}" '^TEST PASSED$'
need_file "POST_SYN_SDF_RAW_AUDIT" "${SPI_POST_SYN_SDF_AUDIT:-}"
need_file "POST_SYN_SDF_ACCEPTANCE_REPORT" "${SPI_POST_SYN_SDF_ACCEPTANCE_REPORT:-}"
need_text "POST_SYN_SDF_ANNOTATED" "${SPI_POST_SYN_SDF_ACCEPTANCE_REPORT:-}" '^ANNOTATION_COMPLETE_COUNT=1$'
need_text "POST_SYN_SDF_TOTAL_ERRORS_ZERO" "${SPI_POST_SYN_SDF_ACCEPTANCE_REPORT:-}" '^TOTAL_ERRORS=0$'
need_text "POST_SYN_SDF_NO_TIMING_VIOLATION" "${SPI_POST_SYN_SDF_ACCEPTANCE_REPORT:-}" '^TIMING_VIOLATION_COUNT=0$'
need_text "POST_SYN_SDF_8_TRANSACTIONS" "${SPI_POST_SYN_SDF_ACCEPTANCE_REPORT:-}" '^PASSED_TRANSACTIONS=8$'
need_text "POST_SYN_SDF_ZERO_FAILED_CHECKS" "${SPI_POST_SYN_SDF_ACCEPTANCE_REPORT:-}" '^FAILED_CHECKS=0$'
need_text "POST_SYN_SDF_SCOPE_GATE_PASS" "${SPI_POST_SYN_SDF_ACCEPTANCE_REPORT:-}" '^SCOPE_GATE=PASS$'
need_text "POST_SYN_SDF_PNR_PREREQUISITE_PASS" "${SPI_POST_SYN_SDF_ACCEPTANCE_REPORT:-}" '^PNR_PREREQUISITE=PASS_WITH_SCOPED_POST_SYN_SDF_LIMITATIONS$'
note "POST_SYN_SDF_SCOPED_VENDOR_MODEL_COMPATIBILITY"

echo "===== PHYSICAL DESIGN ====="
need_text "FLOORPLAN_PASS" "${SPI_FLOORPLAN_LOG:-}" '^BLOCK_052_FLOORPLAN_PASS$'
need_text "PLACEMENT_PASS" "${SPI_PLACE_LOG:-}" '^BLOCK_064_PLACE_OPT_PASS$'
need_text "CTS_PASS" "${SPI_CTS_LOG:-}" '^BLOCK_066_CLOCK_OPT_PASS$'
need_text "ROUTE_PASS" "${SPI_ROUTE_LOG:-}" '^BLOCK_068_ROUTE_OPT_PASS$'
need_text "ROUTE_ZERO_OPEN_NETS" "${SPI_ROUTE_LOG:-}" '^ROUTE_OPEN_NETS=0$'
need_text "ROUTE_ZERO_DRC" "${SPI_ROUTE_LOG:-}" '^ROUTE_DRC=0$'
need_text "ROUTE_ZERO_ANTENNA" "${SPI_ROUTE_LOG:-}" '^ROUTE_ANTENNA=0$'
need_text "ROUTE_LEGAL" "${SPI_ROUTE_LOG:-}" '^ROUTE_LEGALITY=1$'
need_text "ROUTE_ZERO_PG_MISSING_VIAS" "${SPI_ROUTE_LOG:-}" '^ROUTE_PG_MISSING_VIAS=0$'
need_text "ROUTE_ZERO_PG_DRC" "${SPI_ROUTE_LOG:-}" '^ROUTE_PG_DRC=0$'

if [[ -s "${SPI_ROUTE_LOG:-}" ]]; then
    grep -E '^ROUTE_(SETUP_SLACK|HOLD_SLACK)=' "$SPI_ROUTE_LOG" || bad "ROUTE_SLACK_LINES_MISSING"
fi

echo "===== EXPORT AND POST-ROUTE VERIFICATION ====="
need_file "EXPORT_NETLIST" "${SPI_EXPORT_NETLIST:-}"
need_file "EXPORT_SDF" "${SPI_EXPORT_SDF:-}"
need_file "EXPORT_SDC" "${SPI_EXPORT_OUTPUT_DIR:-}/spi_master_postroute.sdc"
need_file "EXPORT_DEF" "${SPI_EXPORT_OUTPUT_DIR:-}/spi_master_postroute.def"
need_file "EXPORT_GDS" "${SPI_EXPORT_OUTPUT_DIR:-}/spi_master_postroute.gds"
need_file "EXPORT_PACKAGE" "${SPI_EXPORT_PACKAGE:-}"

if [[ -n "${SPI_EXPORT_RUN_DIR:-}" && -s "${SPI_EXPORT_RUN_DIR:-}/SHA256SUMS.txt" ]] && (cd "$SPI_EXPORT_RUN_DIR" && sha256sum -c SHA256SUMS.txt >/dev/null); then
    ok "EXPORT_SHA256_PASS"
else
    bad "EXPORT_SHA256_FAILED"
fi

need_text "FORMAL_POSTROUTE_SUMMARY_PASS" "${SPI_FORMAL_POSTROUTE_SUMMARY:-}" '^VERIFY_RESULT=SUCCEEDED$'
need_text "FORMAL_POSTROUTE_LOG_PASS" "${SPI_FORMAL_POSTROUTE_LOG:-}" 'Verification SUCCEEDED'
need_file "FORMAL_POSTROUTE_EVIDENCE" "${SPI_FORMAL_POSTROUTE_EVIDENCE:-}"
need_text "POSTROUTE_SDF_FUNCTIONAL_PASS" "${SPI_POSTROUTE_SDF_AUDIT:-}" '^FUNCTIONAL_STATUS=PASS_8_OF_8$'
need_text "POSTROUTE_SDF_TOTAL_ERRORS_ZERO" "${SPI_POSTROUTE_SDF_AUDIT:-}" '^TOTAL_ERRORS=0$'
need_text "POSTROUTE_SDF_NO_ERROR" "${SPI_POSTROUTE_SDF_AUDIT:-}" '^SDF_ERROR_COUNT=0$'
need_text "POSTROUTE_SDF_NO_TIMING_VIOLATION" "${SPI_POSTROUTE_SDF_AUDIT:-}" '^TIMING_VIOLATION_COUNT=0$'
need_text "POSTROUTE_SDF_8_TRANSACTIONS" "${SPI_POSTROUTE_SDF_AUDIT:-}" '^PASSED_TRANSACTIONS=8$'
need_text "POSTROUTE_SDF_ZERO_FAILED_CHECKS" "${SPI_POSTROUTE_SDF_AUDIT:-}" '^FAILED_CHECKS=0$'
need_file "POSTROUTE_SDF_VPD" "${SPI_POSTROUTE_SDF_VPD:-}"
need_file "POSTROUTE_SDF_EVIDENCE" "${SPI_POSTROUTE_SDF_EVIDENCE:-}"

if grep -q '^SCOPE_STATUS=SCOPED_PASS$' "${SPI_POSTROUTE_SDF_AUDIT:-}" 2>/dev/null; then
    note "POSTROUTE_SDF_SCOPED_VENDOR_MODEL_COMPATIBILITY"
fi
note "ICC2_INTERNAL_DRC_IS_NOT_FOUNDRY_FULL_DECK_DRC"
note "FORMALITY_IS_LOGICAL_EQUIVALENCE_NOT_EXTRACTED_LVS"
note "EXTRACTED_LVS_REMAINS_UNVERIFIED"

echo "===== FINAL RESULT ====="
echo "ERROR_COUNT=$error_count"
echo "NOTE_COUNT=$note_count"
echo "SIGNOFF_SCOPE=COURSE_SCOPED_NOT_FOUNDRY_SIGNOFF"

if [[ "$error_count" -ne 0 ]]; then
    echo "BLOCK_075_FINAL_AUDIT_FAILED"
    echo "AUDIT_LOG=$SPI_AUDIT_LOG"
    exit 1
fi

cp -p "$SPI_FORMAL_SYN_SUMMARY" "$SPI_EVIDENCE_DIR/formal_syn_summary.rpt"
cp -p "$SPI_POST_SYN_SDF_ACCEPTANCE_REPORT" "$SPI_EVIDENCE_DIR/post_syn_sdf_acceptance.txt"
cp -p "$SPI_FORMAL_POSTROUTE_SUMMARY" "$SPI_EVIDENCE_DIR/formal_postroute_summary.rpt"
cp -p "$SPI_POSTROUTE_SDF_AUDIT" "$SPI_EVIDENCE_DIR/postroute_sdf_audit.txt"
cp -p "$SPI_ROUTE_REPORT_DIR/post_route_timing_setup.rpt" "$SPI_EVIDENCE_DIR/"
cp -p "$SPI_ROUTE_REPORT_DIR/post_route_timing_hold.rpt" "$SPI_EVIDENCE_DIR/"
cp -p "$SPI_ROUTE_REPORT_DIR/post_route_check_routes_final.rpt" "$SPI_EVIDENCE_DIR/"
cp -p "$SPI_EXPORT_PACKAGE" "$SPI_EVIDENCE_DIR/"
cp -p "$SPI_FORMAL_POSTROUTE_EVIDENCE" "$SPI_EVIDENCE_DIR/"
cp -p "$SPI_POSTROUTE_SDF_EVIDENCE" "$SPI_EVIDENCE_DIR/"

(cd "$SPI_AUDIT_DIR" && sha256sum evidence/* final_audit.log > SHA256SUMS.txt)
tar -czf "$SPI_FINAL_PACKAGE" -C "$SPI_AUDIT_DIR" evidence final_audit.log SHA256SUMS.txt

echo "FINAL_EVIDENCE_PACKAGE=$SPI_FINAL_PACKAGE"
echo "BLOCK_075_FINAL_AUDIT_PASS"
