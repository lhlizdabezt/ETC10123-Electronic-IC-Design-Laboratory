# Complete ASIC Flow Guide

## 1. Environment and libraries

```bash
source /home/share/Env/synopsys_setup.env
bash Lib/setup_campus_libraries.sh
bash scripts/quality_check.sh
```

## 2. RTL simulation

```bash
make rtl
```

To open DVE automatically:

```bash
OPEN_GUI=1 make rtl
```

Capture a waveform showing `clk`, `reset_n`, `start`, `cs_n`, `sclk`, `mosi`, `miso`, `busy`, `done`, `tx_data`, and `rx_data`.

## 3. Synthesis

```bash
make syn
```

Review:

```text
syn/reports/check_design_postcompile.rpt
syn/reports/area.rpt
syn/reports/timing_setup.rpt
syn/reports/timing_hold.rpt
syn/reports/constraints.rpt
syn/reports/qor.rpt
syn/reports/power.rpt
```

Do not continue if the mapped netlist or SDC is missing.

## 4. Post-synthesis Formality

```bash
make formal-syn
```

Acceptance: `Verification SUCCEEDED`.

## 5. Post-synthesis simulation

Teacher-aligned zero-delay simulation:

```bash
make post-syn
```

Optional SDF simulation:

```bash
make post-syn-sdf
```

## 6. Physical design

```bash
make pnr
```

Optional ICV DRC:

```bash
RUN_ICV_DRC=1 make pnr
```

The PnR script follows:

1. Data and technology setup.
2. Create NDM design library.
3. Import mapped netlist.
4. Read mapped SDC.
5. Read TLU+ parasitic technology.
6. Floorplan at 60% utilization and 5-unit core offset.
7. Initial placement and legalization.
8. Pin placement on M3-M6.
9. Power ring, mesh/straps, and standard-cell rails.
10. Placement optimization.
11. CTS and hold optimization.
12. Global/detail routing and route optimization.
13. Filler insertion.
14. Optional ICV DRC and LVS checks.
15. Save and export GDS, SPEF, netlist, SDF, and SDC.

### Resume a placement-only run

If the design library already contains the completed floorplan and power plan,
run only the course-aligned placement stage:

```bash
make placement
```

This invokes `PnR/scripts/03_placement.tcl`. The wrapper rejects corrupted Tcl
files containing a stray `EOF` or `EOF+` line, checks that ICC2 reaches the
completion marker, and verifies that the key placement reports are non-empty.
Do not use this target on a fresh library; run the earlier floorplan and power
planning stages first.

## 7. Post-PnR Formality

```bash
make formal-pnr
```

## 8. Post-PnR simulation

```bash
make post-pnr
```

## 9. Consolidate results

```bash
make results
```

Copy the final values into the report and slides. Screenshots are supporting evidence, but report files are the numerical source of truth.
