# Changelog

## 2026-12-16 - Supplemental RTL tests and verification plan

- Added a test for requests while busy and a reset sweep with a recovery transfer after each interruption.
- Added the sampled trace, timing diagram and [timing note](../../docs/spi-control.pdf).
- Listed all eight directed byte pairs in testbench order and added an automated comparison against the Verilog source.
- Regenerated the file manifest for this project directory. The synthesizable RTL and recorded campus results are unchanged.

## 2026-07-24 - Placement recovery

- Added a complete placement-only ICC2 script and guarded runner for resuming
  from an existing floorplanned and power-planned design library.
- Added static rejection of stray `EOF` and `EOF+` heredoc terminators.
- Moved testbench reset release to the falling clock edge for safer gate-level
  and SDF simulation.

## 2026-07-20 - Complete reviewed bundle

- Rebuilt the project as a portable source archive.
- Added full front-end and back-end scripts.
- Replaced the 32-bit integer divider with an elaboration-sized counter.
- Removed the testbench parameter override to support mapped netlists.
- Added the initial self-checking transaction set; the final release expands it
  to eight directed full-duplex vectors.
- Added Design Compiler report redirection and output validation.
- Added scripted post-synthesis and post-PnR Formality.
- Added zero-delay and SDF gate-level simulation scripts.
- Added ICC2 floorplan-to-export flow.
- Added library-discovery and symlink setup.
- Added report, presentation, Q&A, limitation, and alignment documents.
- Added static QA, checksums, and source-only packaging.
