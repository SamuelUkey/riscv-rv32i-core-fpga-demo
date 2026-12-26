#!/usr/bin/env python3
"""
hex2coe.py - Convert a 32-bit hex program into a Xilinx COE file for ROM IP.

Usage:
    python3 hex2coe.py sw/program.hex fpga/program.coe
"""
import sys
from pathlib import Path


def main():
    if len(sys.argv) != 3:
        print("Usage: hex2coe.py <input.hex> <output.coe>", file=sys.stderr)
        return 2
    words = [w.strip() for w in Path(sys.argv[1]).read_text().splitlines() if w.strip()]
    out = ["memory_initialization_radix=16;", "memory_initialization_vector="]
    out.append(",\n".join(words) + ";")
    Path(sys.argv[2]).write_text("\n".join(out) + "\n")
    print(f"hex2coe: {sys.argv[1]} -> {sys.argv[2]} ({len(words)} words)")
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
