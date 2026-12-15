# Reproducibility guide

## 1. Review the specification

Begin with
[`../projects/spi-master-asic/docs/01_DESIGN_SPECIFICATION.md`](../projects/spi-master-asic/docs/01_DESIGN_SPECIFICATION.md)
and the project README. Keep the RTL, testbench, constraints, report, and slides
aligned to the same Mode 0, eight-bit contract.

### Supplemental simulation

The [additional RTL check](../README.md#supplemental-rtl-simulation) runs in Icarus Verilog and in GitHub Actions. It was added after the course assessment. Keep its results separate from the original directed simulations and the campus timing reports.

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
