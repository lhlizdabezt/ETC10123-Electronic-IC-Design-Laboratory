<div align="center">
  <img src="assets/course-hero.svg" alt="ETC10123 Electronic Integrated Circuit Design Laboratory" width="100%">
</div>

<div align="center">

[![Release](https://img.shields.io/github/v/release/lhlizdabezt/ETC10123-Electronic-IC-Design-Laboratory?style=flat-square&color=5e6ad2)](https://github.com/lhlizdabezt/ETC10123-Electronic-IC-Design-Laboratory/releases/latest)
[![RTL verification](https://github.com/lhlizdabezt/ETC10123-Electronic-IC-Design-Laboratory/actions/workflows/rtl-verification.yml/badge.svg)](https://github.com/lhlizdabezt/ETC10123-Electronic-IC-Design-Laboratory/actions/workflows/rtl-verification.yml)
[![License](https://img.shields.io/github/license/lhlizdabezt/ETC10123-Electronic-IC-Design-Laboratory?style=flat-square&color=5e6ad2)](LICENSE)
![Verilog](https://img.shields.io/badge/RTL-Verilog-5e6ad2?style=flat-square)
![Course](https://img.shields.io/badge/Course-ETC10123-202124?style=flat-square)

</div>

# ETC10123 — Electronic Integrated Circuit Design Laboratory

An auditable laboratory portfolio covering Linux and schematic preparation,
RTL design, simulation, synthesis, formal equivalence, physical implementation,
and the final SPI Master ASIC project defense.

**Student:** Lương Hải Long — 22207056
**Project collaborator:** Trần Minh Thiên — 23207020
**Institution:** University of Science, Vietnam National University Ho Chi Minh City

## Engineering focus

The final course project implements an 8-bit SPI Master with full-duplex Mode 0 transfers,
MSB-first ordering, active-low chip select, a 100 MHz system clock, and a
12.5 MHz default serial clock. The repository preserves the reusable RTL,
self-checking testbench, constraints, and front-end/back-end flow scripts while
keeping licensed campus technology data out of version control.

<div align="center">
  <img src="assets/course-motion.svg" alt="SPI Master ASIC evidence sequence" width="100%">
</div>

## Run the public RTL check

Install Icarus Verilog and run these commands from the repository root.

```bash
cd projects/spi-master-asic
mkdir -p build
iverilog -g2012 -Wall -o build/spi_master_tb RTL/spi_master.v Sim/RTL/spi_master_tb.v
vvp build/spi_master_tb
```

The testbench should report eight passed transactions, zero failed checks, and
`TEST PASSED`. The [campus flow guide](docs/REPRODUCIBILITY.md) covers synthesis,
formal equivalence, physical implementation, and post-route simulation.

## Verified evidence

| Stage | Recorded result | Interpretation |
|---|---:|---|
| RTL simulation | 8/8 directed transactions, 0 failed checks | Full-duplex transmit and receive behavior verified |
| Synthesis | 87 cells; 363.425926 µm² | Optimized implementation under the recorded SAED32 course setup |
| Formality | 46 passing, 0 failing at both boundaries | Equivalence maintained after synthesis and PnR |
| Floorplan | 60% target; 63.44% measured utilization | Target and measured values are intentionally distinguished |
| Post-route timing | +8.5675 ns setup; +0.0240 ns hold | Positive reported slack under the documented constraints |
| Post-route SDF | 8/8 transactions; 0 errors; 147 warnings | Functional checks pass; warnings remain disclosed |

These results are course-scoped, not foundry signoff. In particular, 189
power/ground objects remain scoped-pending, 12 primary-input nets were skipped
by antenna analysis, and extracted LVS is unverified. See
[Evidence boundaries](docs/EVIDENCE.md).

<div align="center">
  <img src="assets/spi-master-layout.png" alt="Recorded ICC2 routed layout view for the SPI Master" width="88%">
  <p><em>Recorded ICC2 routed-layout view used as implementation evidence; it is not a foundry-qualified signoff certificate.</em></p>
</div>

## Repository map

| Path | Purpose |
|---|---|
| [`projects/spi-master-asic`](projects/spi-master-asic) | SPI RTL, verification, DC/Formality/ICC2 scripts, recovery blocks, and technical documentation |
| [`coursework`](coursework) | Release index for six weekly laboratory reports, the final report, and defense presentation |
| [`docs/COURSE_MAP.md`](docs/COURSE_MAP.md) | Public/private mapping for lectures, laboratory work, and project material |
| [`docs/REPRODUCIBILITY.md`](docs/REPRODUCIBILITY.md) | Stage-by-stage execution and evidence-capture guide |
| [`docs/EVIDENCE.md`](docs/EVIDENCE.md) | Final verified values and explicit limitations |

## Laboratory flow

```mermaid
flowchart LR
    A[RTL and testbench] --> B[VCS simulation]
    B --> C[Design Compiler]
    C --> D[Formality]
    D --> E[ICC2 physical design]
    E --> F[Post-route verification]
    F --> G[Report and defense]
```

## Released coursework

Versioned releases contain:

- the 59-page final SPI Master ASIC report;
- the editable project-defense presentation;
- six weekly laboratory reports;
- a clean source snapshot for campus execution;
- permitted report source and visual evidence.

Download the assessed reports and presentation from the [coursework release](https://github.com/lhlizdabezt/ETC10123-Electronic-IC-Design-Laboratory/releases/tag/v1.0.0). The [latest release](https://github.com/lhlizdabezt/ETC10123-Electronic-IC-Design-Laboratory/releases/latest) provides the current source snapshot.

## Citation and contact

Academic citation metadata is available in [`CITATION.cff`](CITATION.cff).
Project questions may be sent to
[22207056@student.hcmus.edu.vn](mailto:22207056@student.hcmus.edu.vn) or
[Luong Hai Long on LinkedIn](https://www.linkedin.com/in/lhlizdabezt).

## License

Student-authored source code is available under the [MIT License](LICENSE).
Course handouts, software, PDKs, and third-party materials are excluded; see
[`NOTICE.md`](NOTICE.md).
