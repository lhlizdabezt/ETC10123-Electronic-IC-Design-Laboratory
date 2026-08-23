# Verified evidence and limitations

## Recorded final results

| Check | Result |
|---|---:|
| RTL simulation | 8/8 directed transactions; 0 failed checks |
| Synthesis | 87 cells; 363.425926 µm² |
| Pre-CTS timing | +8.49 ns setup; -0.08 ns hold |
| Formality | 46 passing; 0 failing after synthesis and after PnR |
| Floorplan | 60% target; 63.44% measured utilization |
| CTS timing | +8.5586 ns setup; +0.0251 ns hold |
| Post-route timing | +8.5675 ns setup; +0.0240 ns hold |
| Internal route checks | 0 open nets; 0 route DRC |
| Post-route SDF | 8/8 transactions; 0 errors; 0 timing markers; 147 warnings |

## Claim boundaries

- 189 power/ground objects remain scoped-pending.
- Antenna analysis skipped 12 primary-input nets.
- ICC2 internal DRC is not a foundry-qualified full-deck DRC result.
- Formality is not extracted LVS; extracted LVS remains unverified.
- Power, IR-drop/EM, DFT, verification coverage, and multi-corner signoff are
  outside the available evidence.
- The project is not represented as tapeout-ready.
