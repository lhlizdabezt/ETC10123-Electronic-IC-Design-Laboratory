# Limitations and Future Work

## Current limitations

- Mode 0 only.
- Fixed eight-bit words.
- One active-low chip-select output.
- MSB-first only.
- No input/output FIFO.
- No APB, AHB, AXI, Wishbone, or software-visible register interface.
- No interrupt or DMA support.
- No multi-master arbitration.
- No programmable clock polarity, phase, or word length.

## Appropriate future work

1. Add CPOL and CPHA configuration for all four SPI modes.
2. Add programmable clock divider and word length.
3. Add multiple chip-select outputs.
4. Add transmit and receive FIFOs.
5. Add an APB register interface.
6. Add interrupt generation for completion and FIFO thresholds.
7. Add constrained-random verification and assertions.
8. Add scan insertion and test coverage analysis.
9. Characterize maximum SCLK frequency after PnR.
10. Compare area, timing, and power for multiple divider architectures.

Future work should be presented as proposed extension, not as completed functionality.
