#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$HOME/TH_TKVM_CLC/SPI_Project_CLEAN"
SOURCE_ROOT=/home/share/PDK/TH_TKVM_CLC/Digital_Synopsys/Lib
STATE="$PROJECT_ROOT/bootstrap/library_state.env"

link_required() {
    local source_path="$1"
    local destination_path="$2"

    if [[ ! -e "$source_path" ]]; then
        echo "BLOCK_020_REQUIRED_SOURCE_MISSING=$source_path"
        exit 2
    fi

    if [[ -L "$destination_path" ]]; then
        if [[ "$(readlink -f "$destination_path")" == "$(readlink -f "$source_path")" ]]; then
            echo "LIB_LINK_OK=$destination_path"
            return
        fi
        echo "BLOCK_020_LINK_CONFLICT=$destination_path"
        exit 3
    fi

    if [[ -e "$destination_path" ]]; then
        echo "BLOCK_020_DESTINATION_EXISTS=$destination_path"
        exit 4
    fi

    ln -s "$source_path" "$destination_path"
    echo "LIB_LINKED=$destination_path:$source_path"
}

link_optional() {
    local source_path="$1"
    local destination_path="$2"

    if [[ ! -e "$source_path" ]]; then
        echo "OPTIONAL_LIB_MISSING=$source_path"
        return
    fi

    if [[ -L "$destination_path" ]]; then
        echo "OPTIONAL_LIB_LINK_OK=$destination_path"
        return
    fi

    if [[ -e "$destination_path" ]]; then
        echo "OPTIONAL_LIB_DESTINATION_EXISTS=$destination_path"
        return
    fi

    ln -s "$source_path" "$destination_path"
    echo "OPTIONAL_LIB_LINKED=$destination_path:$source_path"
}

mkdir -p "$PROJECT_ROOT/Lib/db"
mkdir -p "$PROJECT_ROOT/Lib/ndm"
mkdir -p "$PROJECT_ROOT/Lib/verilog"
mkdir -p "$PROJECT_ROOT/Lib/gds"
mkdir -p "$PROJECT_ROOT/Lib/tech/milkyway"
mkdir -p "$PROJECT_ROOT/Lib/tech/star_rcxt"
mkdir -p "$PROJECT_ROOT/Lib/tech/icv_drc"

link_required "$SOURCE_ROOT/db/saed32rvt_tt1p05v25c.db" "$PROJECT_ROOT/Lib/db/saed32rvt_tt1p05v25c.db"
link_required "$SOURCE_ROOT/ndm/saed32_rvt.ndm" "$PROJECT_ROOT/Lib/ndm/saed32_rvt.ndm"
link_required "$SOURCE_ROOT/verilog/saed32nm.v" "$PROJECT_ROOT/Lib/verilog/saed32nm.v"
link_required "$SOURCE_ROOT/tech/milkyway/saed32nm_1p9m_mw.tf" "$PROJECT_ROOT/Lib/tech/milkyway/saed32nm_1p9m_mw.tf"
link_required "$SOURCE_ROOT/tech/milkyway/saed32nm_tf_itf_tluplus.map" "$PROJECT_ROOT/Lib/tech/milkyway/saed32nm_tf_itf_tluplus.map"
link_required "$SOURCE_ROOT/tech/star_rcxt/saed32nm_1p9m_Cmax.tluplus" "$PROJECT_ROOT/Lib/tech/star_rcxt/saed32nm_1p9m_Cmax.tluplus"
link_required "$SOURCE_ROOT/tech/star_rcxt/saed32nm_1p9m_Cmin.tluplus" "$PROJECT_ROOT/Lib/tech/star_rcxt/saed32nm_1p9m_Cmin.tluplus"

link_optional "$SOURCE_ROOT/tech/milkyway/saed32nm_ant_1p9m.tcl" "$PROJECT_ROOT/Lib/tech/milkyway/saed32nm_ant_1p9m.tcl"
link_optional "$SOURCE_ROOT/tech/milkyway/saed32nm_1p9m_gdsout_mw.map" "$PROJECT_ROOT/Lib/tech/milkyway/saed32nm_1p9m_gdsout_mw.map"
link_optional "$SOURCE_ROOT/tech/icv_drc/saed32nm_1p9m_drc_rules.rs" "$PROJECT_ROOT/Lib/tech/icv_drc/saed32nm_1p9m_drc_rules.rs"
link_optional "$SOURCE_ROOT/gds/saed32nm_rvt_oa.gds" "$PROJECT_ROOT/Lib/gds/saed32nm_rvt_oa.gds"

printf "export SPI_TECH_DB='%s'\n" "$PROJECT_ROOT/Lib/db/saed32rvt_tt1p05v25c.db" > "$STATE"
printf "export SPI_REF_NDM='%s'\n" "$PROJECT_ROOT/Lib/ndm/saed32_rvt.ndm" >> "$STATE"
printf "export SPI_CELL_MODEL='%s'\n" "$PROJECT_ROOT/Lib/verilog/saed32nm.v" >> "$STATE"
printf "export SPI_TECH_FILE='%s'\n" "$PROJECT_ROOT/Lib/tech/milkyway/saed32nm_1p9m_mw.tf" >> "$STATE"
printf "export SPI_LAYER_MAP='%s'\n" "$PROJECT_ROOT/Lib/tech/milkyway/saed32nm_tf_itf_tluplus.map" >> "$STATE"
printf "export SPI_TLU_MAX='%s'\n" "$PROJECT_ROOT/Lib/tech/star_rcxt/saed32nm_1p9m_Cmax.tluplus" >> "$STATE"
printf "export SPI_TLU_MIN='%s'\n" "$PROJECT_ROOT/Lib/tech/star_rcxt/saed32nm_1p9m_Cmin.tluplus" >> "$STATE"

find "$PROJECT_ROOT/Lib" -type l -printf '%p -> %l\n' | sort
echo "LIBRARY_STATE=$STATE"
echo "BLOCK_020_LIBRARIES_READY"
