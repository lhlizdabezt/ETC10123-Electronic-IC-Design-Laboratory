# Reproducibility guide

## 1. Review the specification

Begin with
[`../projects/spi-master-asic/docs/01_DESIGN_SPECIFICATION.md`](../projects/spi-master-asic/docs/01_DESIGN_SPECIFICATION.md)
and the project README. Keep the RTL, testbench, constraints, report, and slides
aligned to the same Mode 0, eight-bit contract.

### Supplemental simulations

The [byte sweep](../README.md#supplemental-rtl-simulation) and control tests below run in Icarus Verilog and GitHub Actions. They extend the original course tests. Results from these simulations are separate from the campus timing reports.

### Request and reset tests

From the repository root, run the following commands with Icarus Verilog 12 and Python 3.9 or later. Python uses only the standard library.

```bash
cd projects/spi-master-asic
mkdir -p build
iverilog -g2012 -Wall -s spi_control_sweep -o build/spi_control_sweep RTL/spi_master.v Sim/RTL/spi_control_sweep.sv
vvp build/spi_control_sweep
python3 scripts/plot_control.py build/spi-control.csv build/spi-control.svg
cmp build/spi-control.svg ../../assets/spi-control.svg
```

Look for two lines beginning with `PASS`. A successful comparison prints nothing. The CSV contains 68 samples for the case with a second request at cycle 28. Cycle -1 is the last idle sample. At cycle 64, `rx_data` changes from hexadecimal C3 to 3C. The next two cycles check that `done` clears and that no delayed request starts. The [timing note](spi-control.pdf) explains the clock calculation and the test conditions.

| Input | Trials | What a failure means |
| --- | ---: | --- |
| One extra start pulse, cycles 1 through 64 | 64 | Check the busy gate, latched transmit data, chip select and completion edge. |
| Reset 2 ns after the rising edge, cycles 0 through 63 | 64 | Check asynchronous output clearing and the first transfer after reset release. |

The test changes the injection cycle, keeping the reset offset fixed. It does not test reset recovery or removal timing in silicon. To rebuild the [editable note](spi-control.typ), run `typst compile --root . docs/spi-control.typ docs/spi-control.pdf` from the repository root.

## 2. Configure licensed dependencies locally

Run the library-discovery script only on an authorized campus machine. Keep all
`.db`, `.ndm`, GDS, technology, Verilog cell-model, and ICV rule-deck files
outside Git.

## 3. Execute stages individually

Run RTL simulation, synthesis, post-synthesis Formality, gate-level simulation,
ICC2, post-PnR Formality, and post-route simulation in sequence. Check logs and
reports after every stage rather than treating process exit status as complete
evidence.

## 4. Record a reproducible run

Capture the tool version, library corner, constraint file, input hashes, exact
commands, report excerpts, and output hashes. Keep setup and hold stages
distinct, and distinguish target utilization from measured utilization.

## 5. Apply evidence-bounded conclusions

ICC2 legality and route checks are not full foundry DRC. Formality is not
extracted LVS. Report unverified items explicitly and do not use tapeout-ready
language without the missing signoff evidence.
