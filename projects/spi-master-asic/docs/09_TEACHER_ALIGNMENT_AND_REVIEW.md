# Teacher Alignment and Engineering Review

## Assignment alignment

The project is a digital-design implementation of the listed SPI topic. It includes both front-end and back-end stages and prepares evidence suitable for a PowerPoint defense.

## Lecture flow mapping

| Course stage | Bundle implementation |
|---|---|
| Lab 1: VCS logic simulation | `Sim/RTL/run_rtl.sh` |
| Lab 2a: Design Compiler synthesis | `syn/scripts/synth.tcl` |
| Lab 2b: Formality and post-synthesis simulation | `Formal/Post_syn/`, `Sim/Post_Syn/` |
| Lab 3a: ICC2 physical design | `PnR/scripts/pnr.tcl` |
| Lab 3b: post-PnR Formality | `Formal/Post_PnR/` |

## Deliberate corrections and compatibility decisions

### Unsupported Design Compiler command

The lecture text contains `set_case_analysis_with_logic_constants`. The installed O-2018.06 tool reported it as an unknown command. It is omitted because leaving a known error in the official script is neither reproducible nor professional.

### Divider counter width

The first version used a Verilog integer, causing 32 inferred flip-flops. The final source derives the minimum width at elaboration. This is functionally equivalent and significantly more area-efficient.

### Gate-level-compatible testbench

The initial testbench overrode `CLK_DIV`. A mapped netlist may not retain RTL parameters, so such an override can break gate-level compilation. The final testbench instantiates the module without parameter override.

### Parasitic corner order

The lecture text shows `late_spec minTLU` and `early_spec maxTLU`. Conventional static timing analysis uses Cmax for late/setup and Cmin for early/hold. The PnR script uses the conventional assignment:

```text
late_spec  = maxTLU
 early_spec = minTLU
```

If the instructor explicitly requires literal replication of the slide command, document that choice and change the line knowingly; do not mix corner conventions silently.

### Formality reset assumption

The post-synthesis script constrains `reset_n` to one, matching the lecture's normal-operation setup concept for an active-low reset. This proves functional equivalence outside reset assertion. State this assumption in the report.

## Proofreading review

- File and module naming is consistent: `spi_master`.
- The SDC clock is 10 ns in simulation, synthesis, and PnR.
- Mode 0 edge behavior is consistent in RTL and testbench.
- The same testbench is compatible with RTL, mapped, and PnR netlists.
- Proprietary files are referenced but not redistributed.
- Current results are clearly separated from future PnR placeholders.
- The baseline scope is realistic for a seven-minute presentation.
