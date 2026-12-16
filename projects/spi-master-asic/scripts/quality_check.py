#!/usr/bin/env python3
from pathlib import Path
import re
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
errors = []
warnings = []

required = [
    'RTL/spi_master.v',
    'Sim/RTL/spi_master_tb.v',
    'Sim/RTL/spi_byte_sweep.sv',
    'Sim/RTL/spi_control_sweep.sv',
    'scripts/plot_control.py',
    'docs/04_VERIFICATION_PLAN.md',
    'cons/dc.sdc',
    'syn/scripts/synth.tcl',
    'Formal/Post_syn/scripts/formal_post_syn.tcl',
    'PnR/scripts/pnr.tcl',
    'PnR/scripts/03_placement.tcl',
    'PnR/scripts/power.tcl',
    'PnR/run_placement.sh',
    'Formal/Post_PnR/scripts/formal_post_pnr.tcl',
]

for rel in required:
    if not (root / rel).is_file():
        errors.append(f'Missing required file: {rel}')

for path in root.rglob('*'):
    if not path.is_file() or path.suffix in {'.zip', '.pdf'}:
        continue
    try:
        text = path.read_text(encoding='utf-8')
    except UnicodeDecodeError:
        continue

    rel = path.relative_to(root)
    if path.name != 'quality_check.py' and re.search(
        r'/home/[A-Za-z][A-Za-z0-9_-]*[0-9]+(?:/|$)', text
    ):
        errors.append(f'Hardcoded laboratory username in {rel}')
    if '\r\n' in text:
        warnings.append(f'CRLF line endings in {rel}')
    if re.search(r'(?m)^[ \t]*EOF\+[ \t]*$', text):
        errors.append(f'Stray heredoc terminator in {rel}')
    if path.suffix == '.tcl' and re.search(r'(?m)^[ \t]*EOF[ \t]*$', text):
        errors.append(f'Stray heredoc terminator in {rel}')
    for number, line in enumerate(text.splitlines(), 1):
        if path.suffix != '.md' and line.rstrip() != line:
            warnings.append(f'Trailing whitespace: {rel}:{number}')
            break

for rel in ['RTL/spi_master.v', 'Sim/RTL/spi_master_tb.v']:
    path = root / rel
    if not path.exists():
        continue
    text = re.sub(r'//.*', '', path.read_text(encoding='utf-8'))
    module_count = len(re.findall(r'\bmodule\b', text))
    endmodule_count = len(re.findall(r'\bendmodule\b', text))
    begin_count = len(re.findall(r'\bbegin\b', text))
    end_count = len(re.findall(r'\bend\b', text))
    if module_count != endmodule_count:
        errors.append(f'Module balance failure in {rel}: {module_count} vs {endmodule_count}')
    if begin_count != end_count:
        errors.append(f'Begin/end balance failure in {rel}: {begin_count} vs {end_count}')

# Keep the directed test plan synchronized with the assessed Verilog calls.
bench = root / 'Sim/RTL/spi_master_tb.v'
plan = root / 'docs/04_VERIFICATION_PLAN.md'
if bench.is_file() and plan.is_file():
    code = re.sub(r'//.*?$|/\*.*?\*/', '', bench.read_text(encoding='utf-8'), flags=re.M | re.S)
    pairs = re.findall(r"run_transaction\s*\(\s*8'h([0-9A-F]{2})\s*,\s*8'h([0-9A-F]{2})\s*\)", code, re.I)
    rows = re.findall(r'^\| (\d+) \| `([0-9A-F]{2})` \| `([0-9A-F]{2})` \|', plan.read_text(encoding='utf-8'), re.M)
    expected = [(str(i), tx.upper(), rx.upper()) for i, (tx, rx) in enumerate(pairs, start=1)]
    if len(expected) != 8 or expected != rows:
        errors.append('Expected all eight directed byte pairs in testbench order in the verification plan.')

shell_scripts = list(root.rglob('*.sh'))
for script in shell_scripts:
    try:
        result = subprocess.run(
            ['bash', '-n', str(script)], capture_output=True, text=True
        )
    except FileNotFoundError:
        warnings.append('Shell syntax checks skipped: bash is not installed.')
        break
    stderr = result.stderr.replace('\x00', '')
    if 'Windows Subsystem for Linux must be updated' in stderr:
        warnings.append(
            'Shell syntax checks skipped: the local WSL runtime requires an update.'
        )
        break
    if result.returncode != 0:
        errors.append(f'bash -n failed for {script.relative_to(root)}: {stderr.strip()}')

if warnings:
    print('WARNINGS:')
    for warning in warnings:
        print(f'  - {warning}')

if errors:
    print('ERRORS:')
    for error in errors:
        print(f'  - {error}')
    sys.exit(1)

print('Static project checks passed.')
print('Note: VCS, Design Compiler, Formality, and ICC2 runs are still required for EDA validation.')
