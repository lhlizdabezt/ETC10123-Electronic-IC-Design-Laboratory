# Proprietary library setup

The source archive does not redistribute the SAED32 technology kit. The following local paths are expected after running `setup_campus_libraries.sh`:

```text
Lib/db/saed32rvt_tt1p05v25c.db
Lib/ndm/saed32_rvt.ndm
Lib/verilog/saed32nm.v
Lib/tech/milkyway/saed32nm_1p9m_mw.tf
Lib/tech/milkyway/saed32nm_tf_itf_tluplus.map
Lib/tech/milkyway/saed32nm_ant_1p9m.tcl
Lib/tech/milkyway/saed32nm_1p9m_gdsout_mw.map
Lib/tech/star_rcxt/saed32nm_1p9m_Cmax.tluplus
Lib/tech/star_rcxt/saed32nm_1p9m_Cmin.tluplus
Lib/tech/icv_drc/saed32nm_1p9m_drc_rules.rs
Lib/gds/saed32nm_rvt_oa.gds
```

The DB, NDM, Verilog model, technology file, layer map, and TLU+ files are mandatory for the full flow. The antenna, ICV, and GDS files are required only for their associated advanced signoff/export stages.
