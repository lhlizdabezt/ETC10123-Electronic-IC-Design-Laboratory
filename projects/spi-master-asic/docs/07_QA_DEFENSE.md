# Technical Q&A Preparation

## Why did the group select SPI Mode 0?

Mode 0 is the simplest standard SPI timing mode and is sufficient to demonstrate full-duplex serial transfer, clock generation, edge-dependent sampling, synthesis, formal verification, and physical design within the course schedule.

## Why is the design called full duplex?

For every SCLK period, the master transmits one MOSI bit and samples one MISO bit. Eight outgoing and eight incoming bits are transferred during the same transaction.

## Why is the first MOSI bit driven before the first rising edge?

CPHA = 0 requires data to be valid before the leading sampling edge. The controller therefore drives `tx_data[7]` when `cs_n` is asserted.

## How is SCLK generated?

A divider counter toggles SCLK after `CLK_DIV` system clocks. The SCLK frequency is `f_clk / (2 * CLK_DIV)`.

## Why did area decrease after changing `integer div_count`?

A Verilog integer is normally 32 bits in hardware. Only two bits are needed for a divider value of four. A width-limited counter removes approximately thirty unnecessary flip-flops and their logic.

## What does positive setup slack mean?

The data arrives before its required setup deadline. The final post-route setup
slack of +8.5675 ns means the design meets the documented constraint under the
selected library corner and course setup. It does not establish multi-corner
signoff.

## Why was hold slack negative before physical design?

Pre-layout hold analysis uses an ideal clock and estimated interconnect. CTS
introduces and balances clock paths, and hold optimization inserts delay where
necessary. The final post-route hold slack was +0.0240 ns; that result, not the
intermediate -0.08 ns value, is the relevant recorded endpoint.

## What does Formality prove?

It mathematically proves that the implementation produces equivalent sequential behavior to the reference for the compared points under the specified setup assumptions. It does not prove timing, DRC, or analog electrical behavior.

## Why set `reset_n = 1` in the post-synthesis proof?

The course example constrains reset to its inactive value for normal-operation equivalence. Since this design uses active-low reset, its inactive value is one. A more exhaustive optional proof can be run without this constant.

## Why is a standard-cell Verilog model needed for gate-level simulation?

The mapped netlist instantiates technology-specific cells such as flip-flops, inverters, and logic gates. Their simulation module definitions are provided by `saed32nm.v`.

## Why are proprietary libraries absent from the ZIP?

They are licensed infrastructure, not student-authored source. The project links to the files installed on the campus system.

## What is the difference between post-synthesis and post-PnR netlists?

The post-synthesis netlist contains technology-mapped logical cells. The PnR netlist reflects physical optimization, clock-tree cells, routing-driven changes, and final exported connectivity, with physical-only cells excluded from the formal/simulation netlist.

## What are the main limitations?

The controller supports one slave select, eight-bit MSB-first transfers, and Mode 0 only. It has no FIFO, software bus, interrupt, multi-master support, or programmable CPOL/CPHA.
