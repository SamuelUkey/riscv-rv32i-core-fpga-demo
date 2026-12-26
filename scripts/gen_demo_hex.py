#!/usr/bin/env python3
"""
gen_demo_hex.py - Generate a prebuilt demo program.hex for the RV32I SoC.

Emits an RV32I program that writes Fibonacci + walking-ones LED patterns to
GPIO_OUT (0x40000000), then writes a halt signature and executes EBREAK.
No RISC-V toolchain required.
"""
from pathlib import Path
from rv32i_asm import *


def build_program():
    p = []
    labels = {}

    def label(name):
        labels[name] = len(p) * 4

    def emit(ins):
        p.append(ins)

    def emit_li(rd, val):
        p.extend(li(rd, val))

    # t0 = GPIO base, t1 = RAM base
    emit_li(t0, 0x40000000)
    emit_li(t1, 0x20000000)

    # RAM write/read sanity check
    emit_li(t2, 0x12345678)
    emit(SW(t2, t1, 0))
    emit(LW(t3, t1, 0))

    # Fibonacci / LED pattern loop (20 iterations)
    emit(ADDI(s0, x0, 0))        # a = 0
    emit(ADDI(s1, x0, 1))        # b = 1
    emit(ADDI(s2, x0, 0))        # i = 0
    emit(ADDI(s3, x0, 20))       # limit = 20

    label('fib_loop')
    emit(ADD(a2, s0, s1))        # f = a + b
    emit(ADD(s0, s1, x0))        # a = b
    emit(ADD(s1, a2, x0))        # b = f

    emit_li(a3, 0x0000FFFF)
    emit(AND(a3, a2, a3))        # f & 0xFFFF
    emit(ADDI(a4, s2, 0))
    emit(SLLI(a4, a4, 16))       # i << 16
    emit(XOR(a3, a3, a4))
    emit(SW(a3, t0, 0))          # GPIO_OUT = pattern

    emit_li(a5, 500)
    label('delay1')
    emit(ADDI(a5, a5, -1))
    emit(BNE(a5, x0, labels['delay1'] - len(p) * 4))

    emit(ADDI(s2, s2, 1))
    emit(BLT(s2, s3, labels['fib_loop'] - len(p) * 4))

    # Walking ones (16 steps)
    emit(ADDI(s0, x0, 1))
    emit(ADDI(s2, x0, 0))
    emit(ADDI(s3, x0, 16))

    label('walk_loop')
    emit(SW(s0, t0, 0))
    emit_li(a5, 300)
    label('delay2')
    emit(ADDI(a5, a5, -1))
    emit(BNE(a5, x0, labels['delay2'] - len(p) * 4))
    emit(SLLI(s0, s0, 1))
    emit(ADDI(s2, s2, 1))
    emit(BLT(s2, s3, labels['walk_loop'] - len(p) * 4))

    # Final signature
    emit_li(a0, 0xCAFE0000)
    emit_li(a1, 0x0000FFFF)
    emit(AND(a1, s1, a1))
    emit(OR(a0, a0, a1))
    emit(SW(a0, t0, 0))

    emit_li(a5, 50)
    label('delay3')
    emit(ADDI(a5, a5, -1))
    emit(BNE(a5, x0, labels['delay3'] - len(p) * 4))

    # Halt marker + EBREAK
    emit_li(a0, 0xDEAD0000)
    emit(SW(a0, t0, 0))
    emit(EBREAK())

    label('hang')
    emit(JAL(x0, labels['hang'] - len(p) * 4))

    return p


def main():
    prog = build_program()
    out = Path(__file__).resolve().parent.parent / "sw" / "program.hex"
    lines = [f"{w:08x}" for w in prog]
    while len(lines) < 1024:
        lines.append("00000013")  # NOP padding to 4 KB ROM
    out.write_text("\n".join(lines) + "\n")
    print(f"Wrote {len(prog)} words to {out}")


if __name__ == '__main__':
    main()
