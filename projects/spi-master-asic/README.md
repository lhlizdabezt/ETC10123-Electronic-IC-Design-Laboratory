# SPI Master ASIC project

This directory contains the portable student-authored source for an 8-bit SPI
Master and its course ASIC flow.

## Design contract

- SPI Mode 0: CPOL = 0 and CPHA = 0.
- Full-duplex, 8-bit, MSB-first transactions.
- One active-low slave-select output.
- One transaction for each accepted `start` pulse.
- `busy` remains asserted during a transfer.
- `done` pulses for one system-clock cycle at completion.
- Default clocks: 100 MHz system clock and 12.5 MHz SPI clock at `CLK_DIV = 4`.
- The behavioral slave belongs to the testbench and is not synthesized.

## Verified final run

| Check | Result |
|---|---:|
| RTL simulation | 8/8 transactions; 0 failures |
| Synthesis | 87 cells; 363.425926 µm² |
| Post-synthesis Formality | 46 passing; 0 failing |
| Post-PnR Formality | 46 passing; 0 failing |
| Post-route timing | +8.5675 ns setup; +0.0240 ns hold |
| Post-route SDF simulation | 8/8 transactions; 0 errors; 147 warnings |

The complete result ledger is in [`docs/08_CURRENT_RESULTS.md`](docs/08_CURRENT_RESULTS.md).

## Project layout

```text
RTL/                Synthesizable SPI Master
Sim/                RTL, post-synthesis, and post-PnR simulation
cons/               Timing constraints
syn/                Design Compiler flow
Formal/             Post-synthesis and post-PnR equivalence
PnR/                ICC2 implementation and repair scripts
new_server_blocks/  Evidence-backed recovery blocks from the final run
Lib/                Discovery scripts only; no proprietary libraries
scripts/            QA, environment, packaging, and result collection
docs/               Specification, flow, defense, and limitations
```

## Campus quick start

```bash
bash Lib/setup_campus_libraries.sh
bash scripts/quality_check.sh
make rtl
make syn
make formal-syn
make post-syn
make pnr
make formal-pnr
make post-pnr
```

Run one stage at a time and inspect its reports before continuing. Local paths,
tool versions, library corners, and constraints must be recorded with each new
run. Proprietary Synopsys software, SAED libraries, technology files, rule
decks, and standard-cell models are intentionally absent.

## Evidence boundary

The recorded flow demonstrates RTL verification, synthesis, logical
equivalence, physical implementation, and scoped post-route checks. It does not
establish foundry-qualified DRC, extracted LVS, IR-drop/EM, DFT, coverage, or
multi-corner signoff. Do not describe the design as tapeout-ready.


## Supplemental simulation

The [byte-pair test](Sim/RTL/spi_byte_sweep.sv) exercises full-duplex RTL transfers at three clock dividers. The [control test](Sim/RTL/spi_control_sweep.sv) checks overlapping requests and reset recovery at the default divider. See the [run instructions](../../README.md#supplemental-rtl-simulation) and [timing note](../../docs/spi-control.pdf).

The [verification plan](docs/04_VERIFICATION_PLAN.md) lists the eight original transactions. Run `python3 scripts/quality_check.py` to check the table against the Verilog calls. The [manifest](MANIFEST.txt) lists all tracked paths in this project directory, including Git placeholders.
