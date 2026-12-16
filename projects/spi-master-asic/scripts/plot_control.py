#!/usr/bin/env python3
"""Draw a sampled timing diagram from the spi_control_sweep.sv log."""
import argparse
import csv
from pathlib import Path


LANES = ("start", "busy", "cs_n", "sclk", "mosi", "miso", "done")
EDGES = range(4, 64, 8)


def read_samples(source):
    with source.open(encoding="ascii", newline="") as stream:
        rows = list(csv.DictReader(stream))
    if [int(row["cycle"]) for row in rows] != list(range(-1, 67)):
        raise ValueError("Expected one sample per clock from cycle -1 through 66.")
    if any(row[name] not in {"0", "1"} for row in rows for name in LANES):
        raise ValueError("A signal contains a missing or unknown value.")
    for row in rows:
        c = int(row["cycle"])
        active = 0 <= c < 64
        expected = dict(start=c in (0, 28), busy=active, cs_n=not active,
                        done=c == 64, sclk=active and c % 8 >= 4)
        if any(int(row[name]) != value for name, value in expected.items()):
            raise ValueError(f"Unexpected control signals at cycle {c}.")
        if int(row["rx_data"], 16) != (0xC3 if c < 64 else 0x3C):
            raise ValueError(f"Unexpected receive register at cycle {c}.")
    for name, byte in (("mosi", 0xA5), ("miso", 0x3C)):
        value = int("".join(rows[c + 1][name] for c in EDGES), 2)
        if value != byte:
            raise ValueError(f"Unexpected {name.upper()} byte.")
    return rows


def draw(rows):
    parts = [
        '<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="622" '
        'viewBox="0 0 1200 622" role="img" aria-labelledby="title desc">',
        '<title id="title">An SPI Mode 0 transfer with two start requests</title>',
        '<desc id="desc">The request at cycle 0 sends A5. The request at cycle 28 is '
        'ignored. Eight rising clock edges sample 3C, and done pulses at cycle 64. '
        'These are RTL samples at a divider of four.</desc>',
        '<rect width="1200" height="622" rx="14" fill="#111d2d"/>',
        '<g font-family="Arial, sans-serif" fill="#f6f3e9">',
    ]

    def x(cycle):
        return 178 + 14 * cycle

    def label(left, baseline, text, size=22, color="#f6f3e9", anchor="start", weight=400):
        parts.append(f'<text x="{left}" y="{baseline}" font-size="{size}" '
                     f'fill="{color}" text-anchor="{anchor}" font-weight="{weight}">{text}</text>')

    gold, aqua, light = "#ffc069", "#75e1cf", "#c1d2e5"
    label(36, 48, "A second start request during an SPI transfer", 32, weight=700)
    label(1164, 46, "MODE 0   /   RTL", 21, gold, "end", 700)
    label(36, 84, "One sample per 100 MHz system clock cycle. The serial clock runs at 12.5 MHz.", 23, light)
    label(36, 140, "Cycle", 21, light)
    for c in (0, *EDGES, 64):
        color = gold if c in (0, 28, 64) else light
        label(x(c), 140, c, 22, color, "middle", 700)
        parts.append(f'<path d="M{x(c)} 153V513" stroke="{color}" stroke-opacity=".22" stroke-width="2"/>')
    for lane, name in enumerate(LANES):
        y = 180 + 50 * lane
        color = gold if name in ("start", "done") else aqua
        label(36, y + 7, name, 24, color, weight=700)
        levels = [y + 13 - 26 * int(row[name]) for row in rows]
        path = f"M{x(-1)} {levels[0]}"
        for index in range(1, len(levels)):
            if levels[index] != levels[index - 1]:
                path += f"H{x(index - 1)}V{levels[index]}"
        path += f"H{x(67)}"
        parts.append(f'<path d="{path}" stroke="{color}" stroke-width="3.3" fill="none"/>')
        if name in ("mosi", "miso"):
            for c in EDGES:
                parts.append(f'<circle cx="{x(c)}" cy="{levels[c+1]}" r="5" fill="{gold}"/>')
    label(36, 551, "Rising-edge samples", 22, gold, weight=700)
    label(310, 551, "MOSI   1010 0101   (0xA5)", 22)
    label(694, 551, "MISO   0011 1100   (0x3C)", 22)
    label(36, 591, "The request at cycle 28 is ignored. The original transfer completes at cycle 64.", 23, light)
    parts.append("</g></svg>")
    return "\n".join(parts) + "\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    svg = draw(read_samples(args.trace))
    with args.output.open("w", encoding="ascii", newline="\n") as stream:
        stream.write(svg)
