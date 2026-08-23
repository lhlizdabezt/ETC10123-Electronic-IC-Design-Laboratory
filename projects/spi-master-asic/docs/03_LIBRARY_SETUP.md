# Campus Library Setup

## Why the ZIP does not include libraries

SAED32 and Synopsys files are licensed course resources. The portable project includes only student-authored source and scripts. The setup script locates the installed files and links them into the expected project tree.

## Automatic setup

```bash
bash Lib/setup_campus_libraries.sh
```

To search a known example directory first:

```bash
bash Lib/setup_campus_libraries.sh --source ~/TH_TKVM_CLC/Digital_Synopsys
```

To copy instead of symlink:

```bash
bash Lib/setup_campus_libraries.sh --copy --source /path/to/example/project
```

Symlinks are recommended because they are fast and do not duplicate proprietary data.

## Mandatory files

- Logical timing library `.db`.
- Physical reference library `.ndm`.
- Standard-cell Verilog model.
- Milkyway technology file.
- TLU+ map, Cmax, and Cmin files.

## Optional files

- Antenna setup Tcl.
- ICV DRC rule deck.
- GDS output map.
- Reference standard-cell GDS.

Missing optional files disable only their corresponding advanced step. Missing mandatory files must stop the flow.
