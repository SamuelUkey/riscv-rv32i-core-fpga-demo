#!/usr/bin/env python3
"""
bin2hex.py - Convert a raw binary into a Verilog $readmemh-friendly hex file.

Output format: one 32-bit little-endian word per line, hex, no 0x prefix.
This matches the word-indexed ROM loading used by the SoC.

Usage:
    python3 bin2hex.py input.bin output.hex
"""

import sys
from pathlib import Path


def bin2hex(in_path: str, out_path: str, pad_words: int = 0) -> None:
    data = Path(in_path).read_bytes()
    # Pad to 4-byte boundary
    if len(data) % 4 != 0:
        data = data + b"\x00" * (4 - (len(data) % 4))

    words = []
    for i in range(0, len(data), 4):
        # Little-endian word
        word = data[i] | (data[i + 1] << 8) | (data[i + 2] << 16) | (data[i + 3] << 24)
        words.append(f"{word:08x}")

    # Pad with NOPs to match the ROM depth (quiet $readmemh)
    while len(words) < pad_words:
        words.append("00000013")

    Path(out_path).write_text("\n".join(words) + "\n")
    print(f"bin2hex: {in_path} -> {out_path} ({len(words)} words)")


def main() -> int:
    if len(sys.argv) < 3 or len(sys.argv) > 4:
        print("Usage: bin2hex.py <input.bin> <output.hex> [pad_words]", file=sys.stderr)
        return 2
    pad_words = int(sys.argv[3]) if len(sys.argv) == 4 else 0
    bin2hex(sys.argv[1], sys.argv[2], pad_words)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
