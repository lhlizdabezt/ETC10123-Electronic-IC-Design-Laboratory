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

Luong Hai Long and Tran Minh Thien designed an 8-bit SPI master for the final project in a six-lab IC design course at the University of Science, VNU-HCM. The Verilog core exchanges bytes in both directions, most significant bit first. In Mode 0, the serial clock idles low and the receiver samples data on rising edges.

A 100 MHz system clock and four system cycles per half period give a 12.5 MHz serial clock. The [design specification](projects/spi-master-asic/docs/01_DESIGN_SPECIFICATION.md) describes the start, busy and completion signals.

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

### Supplemental RTL simulation

Run these commands from the same project directory as the first test.

```bash
iverilog -g2012 -Wall -s spi_byte_sweep -o build/spi_byte_sweep RTL/spi_master.v Sim/RTL/spi_byte_sweep.sv
vvp build/spi_byte_sweep
```

At the default divider of four, the [SystemVerilog sweep](projects/spi-master-asic/Sim/RTL/spi_byte_sweep.sv) tests all **65,536 combinations** of one transmit byte and one receive byte. It checks serial clock timing, transmitted bit order, the received byte, chip select, busy status and the one-cycle completion pulse. Two more instances each test 256 complementary byte pairs at dividers one and three.

This supplemental simulation uses ideal input timing and one transfer at a time. The original post-route results below cover the eight directed course transactions only.

## Course results

| Stage | Recorded result | Interpretation |
|---|---:|---|
| RTL simulation | 8/8 directed transactions, 0 failed checks | Full-duplex transmission and reception in the eight directed cases |
| Synthesis | 87 cells; 363.425926 µm² | Optimized implementation under the recorded SAED32 course setup |
| Formality | 46 passing, 0 failing at both boundaries | Equivalence maintained after synthesis and PnR |
| Floorplan | 60% target; 63.44% measured utilization | Target and measured values are intentionally distinguished |
| Post-route timing | +8.5675 ns setup; +0.0240 ns hold | Positive reported slack under the documented constraints |
| Post-route SDF | 8/8 transactions; 0 errors; 147 warnings | Functional checks pass; warnings remain disclosed |

In this course run, 189 power and ground objects remained pending. The antenna check skipped 12 primary-input nets. Layout versus schematic (LVS) verification with an extracted netlist remains open. See
[Evidence boundaries](docs/EVIDENCE.md).

<div align="center">
  <img src="assets/spi-master-layout.png" alt="Recorded ICC2 routed layout view for the SPI Master" width="88%">
  <p><em>IC Compiler II layout after routing. The timing figures above apply to the course constraints.</em></p>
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

- the 59-page final SPI Master ASIC report
- the editable project-defense presentation
- six weekly laboratory reports
- a clean source snapshot for campus execution
- report source and figures cleared for sharing

Download the assessed reports and presentation from the [coursework release](https://github.com/lhlizdabezt/ETC10123-Electronic-IC-Design-Laboratory/releases/tag/v1.0.0). The [latest release](https://github.com/lhlizdabezt/ETC10123-Electronic-IC-Design-Laboratory/releases/latest) provides the current source snapshot.

## Frequently asked questions

**What do the extra tests measure?** They check data and control signals in the RTL model. They cannot establish physical timing or electrical margins on a board.

**Can I run the tests without campus libraries?** Both RTL simulations run with Icarus Verilog. [Synthesis and physical implementation](docs/REPRODUCIBILITY.md) require the licensed tools and libraries specified for the course.

## Citation and contact

Academic citation metadata is available in [`CITATION.cff`](CITATION.cff).
Project questions may be sent to
[luonghailong.work@gmail.com](mailto:luonghailong.work@gmail.com) or
[Luong Hai Long on LinkedIn](https://www.linkedin.com/in/lhlizdabezt).

## License

Student-authored source code is available under the [MIT License](LICENSE).
Course handouts, software, PDKs, and third-party materials are excluded; see
[`NOTICE.md`](NOTICE.md).
