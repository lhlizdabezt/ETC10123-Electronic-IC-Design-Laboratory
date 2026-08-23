# Architecture and Operation

The controller uses a compact datapath and control sequence rather than a separate encoded FSM. The control state is represented by `busy`, `sclk`, `bit_count`, and the divider counter.

## Datapath

- `tx_shift`: holds the outgoing byte and shifts left after each trailing edge.
- `rx_shift`: accumulates MISO samples.
- `rx_data`: holds the completed received byte.
- `div_count`: divides the system clock to generate SCLK transitions.
- `bit_count`: counts completed bit periods from 0 through 7.

## Control interpretation

| Condition | Meaning |
|---|---|
| `busy = 0` | Idle; waiting for `start` |
| `busy = 1`, `sclk = 0` | Waiting to generate a rising SCLK edge and sample MISO |
| `busy = 1`, `sclk = 1` | Waiting to generate a falling SCLK edge and update MOSI |
| `bit_count = 7` at trailing edge | Complete the transfer |

## Mode 0 timing

For CPOL = 0, SCLK rests low. For CPHA = 0, data must be valid before the first rising edge. Therefore, the first MOSI bit is driven when the transaction starts. The slave model similarly drives the first MISO bit when `cs_n` falls. Data is sampled on rising edges and changed on falling edges.

## Clock-divider equation

The controller toggles SCLK every `CLK_DIV` system-clock periods:

```text
f_sclk = f_clk / (2 * CLK_DIV)
```

With `f_clk = 100 MHz` and `CLK_DIV = 4`:

```text
f_sclk = 100 MHz / 8 = 12.5 MHz
```

## Area optimization

The divider width is derived using an elaboration-time `clog2` function. This avoids the 32 flip-flops created when an unconstrained Verilog `integer` is used as a hardware counter. In the laboratory run, this correction reduced total synthesized cell area from approximately 852.4 to 368.25 library area units.
