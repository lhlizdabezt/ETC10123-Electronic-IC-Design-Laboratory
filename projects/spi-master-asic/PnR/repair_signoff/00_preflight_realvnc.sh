#!/usr/bin/env bash
set -Eeuo pipefail
umask 022

# -----------------------------------------------------------------------------
# SPI Master ICC2 signoff repair - Block 0
#
# Purpose:
#   1. Resolve the real project root on the Linux laboratory machine.
#   2. Back up the current scripts and constraints without modifying the design.
#   3. Verify all required synthesis and technology inputs.
#   4. Probe the installed ICC2 O-2018 command syntax and current PG state.
#
# This block is read-only with respect to every NDM design library and block.
# It never calls save_block, save_lib, remove_*, or file delete.
# -----------------------------------------------------------------------------

SCRIPT_NAME="00_preflight_realvnc.sh"
STAMP="$(date +%Y%m%d_%H%M%S)"

fail() {
    printf 'PREFLIGHT_FATAL: %s\n' "$*" >&2
    exit 1
}

resolve_project_root() {
    local candidate
    local candidates=()

    if [[ -n "${SPI_PROJECT_ROOT:-}" ]]; then
        candidates+=("$SPI_PROJECT_ROOT")
    fi

    candidates+=(
        "$PWD"
        "$PWD/.."
        "$HOME/TH_TKVM_CLC/SPI_Project"
    )

    for candidate in "${candidates[@]}"; do
        [[ -n "$candidate" ]] || continue
        [[ -d "$candidate" ]] || continue

        candidate="$(cd "$candidate" && pwd -P)"
        if [[ -d "$candidate/PnR" &&
              -d "$candidate/Lib" &&
              -d "$candidate/cons" &&
              -d "$candidate/syn" ]]; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done

    return 1
}

PROJECT_ROOT="$(resolve_project_root || true)"
[[ -n "$PROJECT_ROOT" ]] || fail \
    "Cannot locate SPI_Project. cd to the project root and run this script again."

export SPI_PROJECT_ROOT="$PROJECT_ROOT"

REPAIR_DIR="$PROJECT_ROOT/PnR/repair_signoff"
BACKUP_DIR="$PROJECT_ROOT/PnR/backups/preflight_$STAMP"
LOG_DIR="$REPAIR_DIR/logs"
LOG_FILE="$LOG_DIR/00_preflight_$STAMP.log"
PROBE_TCL="$REPAIR_DIR/00_probe_icc2.tcl"
PROBE_LOG="$LOG_DIR/00_icc2_probe_$STAMP.log"
COMPACT_LOG="$LOG_DIR/00_preflight_compact_$STAMP.txt"
STATE_FILE="$REPAIR_DIR/preflight_latest.env"

mkdir -p "$REPAIR_DIR" "$BACKUP_DIR" "$LOG_DIR"

exec > >(tee -a "$LOG_FILE") 2>&1

on_error() {
    local line_number="$1"
    local exit_code="$2"
    printf '\nPREFLIGHT_ABORTED: line=%s exit_code=%s\n' \
        "$line_number" "$exit_code"
    printf 'Main log: %s\n' "$LOG_FILE"
}
trap 'on_error "$LINENO" "$?"' ERR

printf '============================================================\n'
printf 'SPI MASTER SIGNOFF REPAIR - BLOCK 0 PREFLIGHT\n'
printf 'Timestamp       : %s\n' "$STAMP"
printf 'Script          : %s\n' "$SCRIPT_NAME"
printf 'Project root    : %s\n' "$PROJECT_ROOT"
printf 'Repair dir      : %s\n' "$REPAIR_DIR"
printf 'Backup dir      : %s\n' "$BACKUP_DIR"
printf 'Main log        : %s\n' "$LOG_FILE"
printf '============================================================\n'

printf '\n===== HOST AND SHELL =====\n'
printf 'User            : %s\n' "$(id -un)"
printf 'Host            : %s\n' "$(hostname)"
printf 'Working dir     : %s\n' "$PWD"
printf 'Bash version    : %s\n' "$BASH_VERSION"
uname -a

printf '\n===== NON-DESTRUCTIVE BACKUP =====\n'
if [[ -d "$PROJECT_ROOT/PnR/scripts" ]]; then
    cp -a "$PROJECT_ROOT/PnR/scripts" "$BACKUP_DIR/"
    printf 'Backed up       : PnR/scripts\n'
else
    printf 'NOTICE          : PnR/scripts does not exist\n'
fi

for path in \
    "$PROJECT_ROOT/PnR/run_pnr.sh" \
    "$PROJECT_ROOT/PnR/run_placement.sh" \
    "$PROJECT_ROOT/cons/dc.sdc" \
    "$PROJECT_ROOT/cons/icc2.sdc"; do
    if [[ -e "$path" ]]; then
        cp -a "$path" "$BACKUP_DIR/"
        printf 'Backed up       : %s\n' "${path#"$PROJECT_ROOT/"}"
    fi
done

printf '\n===== REQUIRED INPUTS =====\n'
required_paths=(
    "Lib/db/saed32rvt_tt1p05v25c.db"
    "Lib/ndm/saed32_rvt.ndm"
    "Lib/tech/milkyway/saed32nm_1p9m_mw.tf"
    "Lib/tech/milkyway/saed32nm_tf_itf_tluplus.map"
    "Lib/tech/star_rcxt/saed32nm_1p9m_Cmax.tluplus"
    "Lib/tech/star_rcxt/saed32nm_1p9m_Cmin.tluplus"
    "syn/output/spi_master_mapped.v"
    "cons/icc2.sdc"
)

missing_count=0
for rel in "${required_paths[@]}"; do
    full="$PROJECT_ROOT/$rel"
    if [[ -e "$full" ]]; then
        if [[ -L "$full" ]]; then
            printf 'OK LINK         : %-58s -> %s\n' \
                "$rel" "$(readlink -f "$full")"
        elif [[ -d "$full" ]]; then
            printf 'OK DIR          : %s\n' "$rel"
        else
            printf 'OK FILE         : %-58s size=%s\n' \
                "$rel" "$(wc -c < "$full")"
        fi
    else
        printf 'MISSING         : %s\n' "$rel"
        missing_count=$((missing_count + 1))
    fi
done

optional_paths=(
    "Lib/tech/milkyway/saed32nm_ant_1p9m.tcl"
    "Lib/tech/milkyway/saed32nm_1p9m_gdsout_mw.map"
    "Lib/gds/saed32nm_rvt_oa.gds"
    "Lib/tech/icv_drc/saed32nm_1p9m_drc_rules.rs"
    "Lib/verilog/saed32nm.v"
    "PnR/work/spi_master.dlib"
)

printf '\n===== OPTIONAL / EXISTING DATA =====\n'
for rel in "${optional_paths[@]}"; do
    full="$PROJECT_ROOT/$rel"
    if [[ -e "$full" ]]; then
        if [[ -L "$full" ]]; then
            printf 'FOUND LINK      : %-58s -> %s\n' \
                "$rel" "$(readlink -f "$full")"
        elif [[ -d "$full" ]]; then
            printf 'FOUND DIR       : %s\n' "$rel"
        else
            printf 'FOUND FILE      : %-58s size=%s\n' \
                "$rel" "$(wc -c < "$full")"
        fi
    else
        printf 'NOT FOUND       : %s\n' "$rel"
    fi
done

printf '\n===== TEXT INPUT FINGERPRINTS =====\n'
for rel in \
    "syn/output/spi_master_mapped.v" \
    "cons/dc.sdc" \
    "cons/icc2.sdc" \
    "PnR/scripts/pnr.tcl" \
    "PnR/scripts/power.tcl" \
    "PnR/scripts/power_fixed.tcl"; do
    full="$PROJECT_ROOT/$rel"
    if [[ -f "$full" ]]; then
        sha256sum "$full"
    fi
done

printf '\n===== EXISTING PNR TREE =====\n'
if [[ -d "$PROJECT_ROOT/PnR" ]]; then
    find "$PROJECT_ROOT/PnR" \
        -maxdepth 3 \
        -mindepth 1 \
        \( -type f -o -type d -o -type l \) \
        -printf '%y %p\n' \
        | sed "s|$PROJECT_ROOT/||" \
        | sort
fi

printf '\n===== SYNOPSYS ENVIRONMENT =====\n'
if ! command -v icc2_shell >/dev/null 2>&1; then
    setup_file="/home/share/Env/synopsys_setup.env"
    if [[ -f "$setup_file" ]]; then
        printf 'Sourcing        : %s\n' "$setup_file"
        set +u
        # shellcheck disable=SC1090
        source "$setup_file"
        set -u
    fi
fi

command -v icc2_shell >/dev/null 2>&1 || fail \
    "icc2_shell is unavailable after sourcing the campus environment."

printf 'icc2_shell      : %s\n' "$(command -v icc2_shell)"

cat > "$PROBE_TCL" <<'PROBE_EOF'
# -----------------------------------------------------------------------------
# ICC2 read-only capability and design probe.
# Generated and executed by 00_preflight_realvnc.sh.
# No design data is saved or modified.
# -----------------------------------------------------------------------------

proc probe {label body} {
    puts ""
    puts "===== PROBE: $label ====="
    set rc [catch {uplevel 1 $body} result options]
    puts "PROBE_RC=$rc"
    if {$rc != 0} {
        puts "PROBE_ERROR=$result"
        if {[dict exists $options -errorinfo]} {
            puts "PROBE_ERRORINFO_BEGIN"
            puts [dict get $options -errorinfo]
            puts "PROBE_ERRORINFO_END"
        }
    } elseif {$result ne ""} {
        puts "PROBE_RESULT=$result"
    }
    return $rc
}

set PROJECT_ROOT [file normalize $::env(SPI_PROJECT_ROOT)]
set DLIB [file join $PROJECT_ROOT PnR work spi_master.dlib]

puts "============================================================"
puts "SPI ICC2 READ-ONLY PROBE"
puts "PROJECT_ROOT=$PROJECT_ROOT"
puts "DLIB=$DLIB"
puts "synopsys_program_name=$synopsys_program_name"
puts "============================================================"

probe "VERSION" {
    version
}

foreach command_name {
    create_pg_ring_pattern
    create_pg_mesh_pattern
    create_pg_std_cell_conn_pattern
    set_pg_strategy
    set_pg_strategy_via_rule
    set_pg_via_master_rule
    compile_pg
    create_pg_vias
    create_terminal
    get_terminals
    check_pg_missing_vias
    check_pg_drc
    check_pg_connectivity
    check_routes
    check_lvs
    write_sdc
} {
    probe "HELP $command_name" [list help $command_name]
}

if {![file exists $DLIB]} {
    puts ""
    puts "NOTICE: Existing design library was not found; design-state probes skipped."
    puts "SPI_ICC2_PROBE_DONE"
    exit 0
}

set open_lib_rc [probe "OPEN EXISTING LIBRARY" [list open_lib $DLIB]]
if {$open_lib_rc != 0} {
    puts "SPI_ICC2_PROBE_DONE_WITH_OPEN_LIB_ERROR"
    exit 0
}

probe "LIBRARY LIST" {
    get_object_name [get_libs -quiet *]
}

set opened_block ""
foreach candidate {spi_master spi_master_pgfix_trial} {
    set rc [catch {open_block $candidate} result]
    puts "OPEN_BLOCK_CANDIDATE=$candidate RC=$rc RESULT=$result"
    if {$rc == 0} {
        set opened_block $candidate
        break
    }
}

if {$opened_block eq ""} {
    puts "NOTICE: No known SPI block could be opened."
    puts "SPI_ICC2_PROBE_DONE"
    exit 0
}

probe "LINK CURRENT BLOCK" {
    link_block
}

probe "CURRENT BLOCK" {
    get_object_name [current_block]
}

probe "OBJECT COUNTS" {
    puts "PORT_COUNT=[sizeof_collection [get_ports -quiet *]]"
    puts "NET_COUNT=[sizeof_collection [get_nets -quiet *]]"
    puts "CELL_COUNT=[sizeof_collection [get_cells -hierarchical -quiet *]]"
    puts "SHAPE_COUNT=[sizeof_collection [get_shapes -quiet *]]"
    puts "VIA_COUNT=[sizeof_collection [get_vias -quiet *]]"
}

probe "PG OBJECT COUNTS" {
    foreach net_name {VDD VSS} {
        set nets [get_nets -quiet $net_name]
        set ports [get_ports -quiet $net_name]
        puts "${net_name}_NETS=[sizeof_collection $nets]"
        puts "${net_name}_PORTS=[sizeof_collection $ports]"

        if {[sizeof_collection $nets] > 0} {
            set shapes [get_shapes -quiet -of_objects $nets]
            set vias [get_vias -quiet -of_objects $nets]
            puts "${net_name}_SHAPES=[sizeof_collection $shapes]"
            puts "${net_name}_VIAS=[sizeof_collection $vias]"
        }

        if {[sizeof_collection $ports] > 0} {
            set terminals [get_terminals -quiet -of_objects $ports]
            puts "${net_name}_TERMINALS=[sizeof_collection $terminals]"
        }
    }
}

probe "ROUTING LAYERS" {
    get_object_name [get_layers -quiet *]
}

probe "VIA DEFINITIONS" {
    get_object_name [get_via_defs -quiet *]
}

probe "KEY LIBRARY CELLS" {
    foreach pattern {
        */TIE*
        */NBUFF*_RVT
        */INVX*_RVT
        */*DFF*
        */SHFILL*_RVT
        */ANTENNA_RVT
    } {
        set cells [get_lib_cells -quiet $pattern]
        puts "PATTERN=$pattern COUNT=[sizeof_collection $cells]"
        if {[sizeof_collection $cells] > 0} {
            puts "NAMES=[get_object_name $cells]"
        }
    }
}

probe "PARASITIC TECHNOLOGY" {
    report_lib -parasitic_tech [current_lib]
}

probe "CURRENT PG CONNECTIVITY" {
    check_pg_connectivity -check_std_cell_pins none
}

probe "CURRENT PG DRC" {
    check_pg_drc -ignore_std_cells
}

probe "CURRENT MISSING PG VIAS" {
    check_pg_missing_vias
}

puts ""
puts "SPI_ICC2_PROBE_DONE"
exit 0
PROBE_EOF

printf '\n===== ICC2 READ-ONLY PROBE =====\n'
printf 'Probe Tcl       : %s\n' "$PROBE_TCL"
printf 'Probe log       : %s\n' "$PROBE_LOG"

set +e
icc2_shell -f "$PROBE_TCL" 2>&1 | tee "$PROBE_LOG"
icc2_rc=${PIPESTATUS[0]}
set -e

printf '\nICC2_PROBE_EXIT_CODE=%s\n' "$icc2_rc"

probe_marker_count="$(
    grep -c 'SPI_ICC2_PROBE_DONE' "$PROBE_LOG" 2>/dev/null || true
)"

{
    printf 'SPI MASTER PREFLIGHT COMPACT REPORT\n'
    printf 'PROJECT_ROOT=%s\n' "$PROJECT_ROOT"
    printf 'BACKUP_DIR=%s\n' "$BACKUP_DIR"
    printf 'MAIN_LOG=%s\n' "$LOG_FILE"
    printf 'PROBE_LOG=%s\n' "$PROBE_LOG"
    printf 'MISSING_REQUIRED_INPUTS=%s\n' "$missing_count"
    printf 'ICC2_PROBE_EXIT_CODE=%s\n' "$icc2_rc"
    printf 'ICC2_COMPLETION_MARKERS=%s\n' "$probe_marker_count"
    printf '\n===== IMPORTANT PROBE LINES =====\n'
    grep -E \
        '^(ICC2_VERSION|OPEN_LIB_|OPEN_BLOCK_|CURRENT_|SPI_ICC2_|PROBE_RC=|PROBE_ERROR=|PATTERN=|NAMES=|.*[Cc]ount.*=|.*floating.*|.*missing.*via.*|.*violation.*|.*open.*|.*short.*)' \
        "$PROBE_LOG" 2>/dev/null || true
} > "$COMPACT_LOG"

cat > "$STATE_FILE" <<STATE_EOF
export SPI_PROJECT_ROOT='$PROJECT_ROOT'
export SPI_REPAIR_DIR='$REPAIR_DIR'
export SPI_PREFLIGHT_LOG='$LOG_FILE'
export SPI_ICC2_PROBE_LOG='$PROBE_LOG'
export SPI_PREFLIGHT_COMPACT_LOG='$COMPACT_LOG'
export SPI_PREFLIGHT_BACKUP='$BACKUP_DIR'
STATE_EOF

printf '\n===== PREFLIGHT SUMMARY =====\n'
printf 'Missing required inputs : %s\n' "$missing_count"
printf 'ICC2 probe exit code    : %s\n' "$icc2_rc"
printf 'ICC2 completion markers : %s\n' "$probe_marker_count"
printf 'State file              : %s\n' "$STATE_FILE"
printf 'Backup                  : %s\n' "$BACKUP_DIR"
printf 'Main log                : %s\n' "$LOG_FILE"
printf 'Probe log               : %s\n' "$PROBE_LOG"
printf 'Compact report          : %s\n' "$COMPACT_LOG"

if [[ "$missing_count" -ne 0 ]]; then
    printf '\nPREFLIGHT_BLOCKED_MISSING_INPUTS\n'
    exit 2
fi

if [[ "$icc2_rc" -ne 0 || "$probe_marker_count" -eq 0 ]]; then
    printf '\nPREFLIGHT_BLOCKED_ICC2_PROBE\n'
    exit 3
fi

printf '\nPREFLIGHT_READY_FOR_BLOCK_1\n'
printf 'Do not run a PG repair yet. Send the compact report for review.\n'
