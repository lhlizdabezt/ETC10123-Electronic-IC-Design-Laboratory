# Verification Plan

## RTL simulation objectives

The self-checking testbench verifies:

1. Reset and idle values.
2. Correct assertion and deassertion of `cs_n`.
3. Eight SCLK cycles per transaction.
4. MSB-first MOSI transfer.
5. Correct MISO sampling in Mode 0.
6. Correct `busy` duration.
7. One-cycle `done` pulse.
8. Correct full-duplex data for multiple patterns.

## Test vectors

| Test | Master TX | Slave TX | Purpose |
|---:|---:|---:|---|
| 1 | `A5` | `3C` | Alternating mixed pattern |
| 2 | `5A` | `C3` | Complementary mixed pattern |
| 3 | `FF` | `00` | All-one transmit, all-zero receive |
| 4 | `00` | `FF` | All-zero transmit, all-one receive |

## Formality checkpoints

### Post-synthesis

- Reference: `RTL/spi_master.v`.
- Implementation: `syn/output/spi_master_mapped.v`.
- Guidance: `syn/output/spi_master.svf`.
- Teacher-aligned normal-operation constant: `reset_n = 1` in both containers.
- Acceptance: `Verification SUCCEEDED`, zero failing points.

### Post-PnR

- Reference: mapped Design Compiler netlist.
- Implementation: ICC2 exported netlist.
- Acceptance: `Verification SUCCEEDED`, zero failing points.

## Gate-level simulations

- Post-synthesis zero-delay simulation matches the specific course lab.
- Optional post-synthesis SDF simulation checks annotated synthesis delay.
- Post-PnR SDF simulation checks the exported physical netlist and delay file.

## Signoff acceptance criteria

- No functional test failures.
- Formality passes at both checkpoints.
- Setup slack is non-negative.
- Hold slack is non-negative after CTS/routing.
- No unresolved route errors.
- No shorts or opens in LVS checks.
- DRC results are documented; any residual violation must be explained rather than hidden.
