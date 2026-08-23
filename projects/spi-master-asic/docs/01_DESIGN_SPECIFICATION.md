# Design Specification

## 1. Objective

Design a synthesizable SPI Master controller and take it through the complete digital ASIC design flow. The design must demonstrate correct serial communication at RTL and gate level, meet timing constraints, pass logical equivalence checks, and produce physical-design deliverables.

## 2. Protocol subset

| Property | Selected value |
|---|---|
| Role | Master |
| Data width | 8 bits |
| Duplex | Full duplex |
| Bit order | MSB first |
| SPI mode | Mode 0 |
| CPOL | 0 |
| CPHA | 0 |
| Chip select | Active low |
| System clock | 100 MHz |
| Default divider | 4 |
| SPI clock | 12.5 MHz |

## 3. Interface

| Port | Width | Direction | Description |
|---|---:|---|---|
| `clk` | 1 | Input | System clock |
| `reset_n` | 1 | Input | Asynchronous active-low reset |
| `start` | 1 | Input | One-cycle request to begin a transfer |
| `tx_data` | 8 | Input | Byte transmitted on MOSI |
| `miso` | 1 | Input | Serial input from the slave |
| `sclk` | 1 | Output | Generated SPI clock |
| `mosi` | 1 | Output | Serial output to the slave |
| `cs_n` | 1 | Output | Active-low slave select |
| `rx_data` | 8 | Output | Received byte after completion |
| `busy` | 1 | Output | High while a transaction is active |
| `done` | 1 | Output | One-system-clock completion pulse |

## 4. Transaction behavior

1. In idle state, `cs_n = 1`, `sclk = 0`, `busy = 0`, and `done = 0`.
2. A transfer begins when `start = 1` while `busy = 0`.
3. The master asserts `cs_n = 0`, loads `tx_data`, and drives the MSB on MOSI.
4. MISO is sampled on each SCLK rising edge.
5. MOSI advances on each SCLK falling edge.
6. After eight sampled bits, `cs_n` returns high, `busy` returns low, `rx_data` is updated, and `done` pulses high for one system clock.
7. A `start` request while `busy = 1` is ignored.

## 5. Reset behavior

When `reset_n = 0`, the controller immediately returns to idle. Outputs and internal registers are cleared, `cs_n` is deasserted, and no transaction remains active.

## 6. Out-of-scope features

The baseline does not implement:

- SPI Modes 1, 2, or 3.
- Multiple chip-select outputs.
- Variable word length.
- LSB-first operation.
- FIFOs, bus interfaces, DMA, or interrupts.
- Multi-master arbitration.

These are valid future-work items but should not be claimed as completed.
