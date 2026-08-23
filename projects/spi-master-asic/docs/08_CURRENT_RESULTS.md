# Current verified results

Final evidence ledger recorded on 2026-08-04.

## Functional verification

```text
Directed transactions: 8 / 8 PASS
Failed checks:         0
Master transmit data:  0xA5
Master receive data:   0x3C
Protocol mode:         SPI Mode 0
```

## Synthesis and equivalence

```text
Standard cells:                    87
Total cell area:                   363.425926 µm²
Pre-CTS captured setup minimum:    +8.49 ns
Pre-CTS hold:                      -0.08 ns
Post-synthesis Formality:          46 passing, 0 failing
Post-PnR Formality:                46 passing, 0 failing
```

The negative pre-CTS hold result is an intermediate measurement. Final CTS and
post-route hold values are positive and are reported below.

## Physical implementation

```text
Floorplan utilization target:      60.00%
Measured utilization:              63.44%
CTS setup slack:                   +8.5586 ns
CTS hold slack:                    +0.0251 ns
Post-route setup slack:            +8.5675 ns
Post-route hold slack:             +0.0240 ns
Internal open nets:                0
Internal route DRC:                0
```

## Post-route simulation

```text
Directed transactions:             8 / 8 PASS
Errors:                            0
Timing markers:                    0
SDF warnings:                      147
```

## Open limitations

- 189 power/ground objects remain scoped-pending.
- Antenna analysis skipped 12 primary-input nets.
- ICC2 internal checks are not a full foundry DRC result.
- Formality is not extracted LVS; extracted LVS remains unverified.
- Power, IR-drop/EM, DFT, coverage, and multi-corner signoff are not provided.

Any rerun must replace this ledger with values tied to the new RTL,
constraints, library setup, reports, and hashes.
