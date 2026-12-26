#!/usr/bin/env python3
"""
gen_core_test_hex.py - Generate an RV32I instruction test program for tb_core.v.

Produces:
  tb/prog_core.hex  - instruction words (one per line, hex)
  tb/expected.hex   - expected PC, RAM[0], RAM[1] at halt (3 words, hex)

The program checks every base RV32I instruction class; any mismatch branches
to the 'fail' handler (EBREAK), while success reaches 'pass' (EBREAK).
"""
from pathlib import Path
import sys
from rv32i_asm import *


class Asm:
    def __init__(self):
        self.instrs = []
        self.labels = {}
        self.patches = []  # (index, kind, label, rs1, rs2, funct3)

    def pc(self):
        return len(self.instrs) * 4

    def label(self, name):
        self.labels[name] = self.pc()

    def emit(self, ins):
        self.instrs.append(ins)

    def li(self, rd, val):
        self.instrs.extend(li(rd, val))

    def branch(self, ins_builder, label, rs1=0, rs2=0):
        """Emit a branch whose offset is patched to `label` once known."""
        idx = len(self.instrs)
        self.instrs.append(0)
        self.patches.append((idx, 'b', label, ins_builder, rs1, rs2))

    def jal(self, rd, label):
        idx = len(self.instrs)
        self.instrs.append(0)
        self.patches.append((idx, 'j', label, rd, 0, 0))

    def jalr(self, rd, rs1, imm):
        self.emit(JALR(rd, rs1, imm))

    def check(self, rd, expected):
        """Branch to 'fail' if rd != expected."""
        self.li(t5, expected)
        self.branch(lambda o: BNE(rd, t5, o), 'fail')

    def resolve(self):
        for idx, kind, label, arg1, arg2, arg3 in self.patches:
            off = self.labels[label] - idx * 4
            if kind == 'b':
                self.instrs[idx] = arg1(off)
            elif kind == 'j':
                self.instrs[idx] = JAL(arg1, off)
        return self.instrs


def build():
    a = Asm()

    # --- x0 hardwired to zero ---
    a.emit(ADDI(t0, x0, 123))
    a.check(x0, 0)
    a.emit(ADD(x0, t0, t0))
    a.check(t0, 123)

    # --- ADDI / LUI / AUIPC ---
    a.emit(ADDI(t0, x0, -1))
    a.check(t0, 0xFFFFFFFF)
    a.emit(LUI(t0, 0x12345))
    a.check(t0, 0x12345000)
    auipc_pc = a.pc()
    a.emit(AUIPC(t0, 0x00001))
    a.check(t0, (0x00001000 + auipc_pc) & 0xFFFFFFFF)

    # --- ADD / SUB ---
    a.li(t1, 20)
    a.li(t2, 7)
    a.emit(ADD(t0, t1, t2))
    a.check(t0, 27)
    a.emit(SUB(t0, t1, t2))
    a.check(t0, 13)

    # --- AND / OR / XOR (register + immediate) ---
    a.li(t1, 0xF0)
    a.li(t2, 0x3C)
    a.emit(AND(t0, t1, t2))
    a.check(t0, 0x30)
    a.emit(OR(t0, t1, t2))
    a.check(t0, 0xFC)
    a.emit(XOR(t0, t1, t2))
    a.check(t0, 0xCC)
    a.emit(ANDI(t0, t1, 0x0F))
    a.check(t0, 0x00)
    a.emit(ORI(t0, x0, 0x5A5))
    a.check(t0, 0x5A5)
    a.emit(XORI(t0, t1, 0xFF))
    a.check(t0, 0x0F)

    # --- Shifts (immediate + register) ---
    a.li(t1, 0xFFFFFFF8)       # -8
    a.emit(SLLI(t0, t1, 2))
    a.check(t0, 0xFFFFFFE0)
    a.emit(SRLI(t0, t1, 2))
    a.check(t0, 0x3FFFFFFE)
    a.emit(SRAI(t0, t1, 2))
    a.check(t0, 0xFFFFFFFE)
    a.li(t2, 3)
    a.emit(SLL(t0, t1, t2))
    a.check(t0, 0xFFFFFFC0)
    a.emit(SRL(t0, t1, t2))
    a.check(t0, 0x1FFFFFFF)
    a.emit(SRA(t0, t1, t2))
    a.check(t0, 0xFFFFFFFF)

    # --- Comparisons (signed / unsigned, register + immediate) ---
    a.li(t1, 0xFFFFFFFF)       # -1
    a.li(t2, 1)
    a.emit(SLT(t0, t1, t2))
    a.check(t0, 1)
    a.emit(SLTU(t0, t1, t2))
    a.check(t0, 0)
    a.emit(SLTI(t0, t1, 1))
    a.check(t0, 1)
    a.emit(SLTIU(t0, t1, 1))
    a.check(t0, 0)

    # --- Branches (taken and not-taken) ---
    a.li(t1, 42)
    a.li(t2, 42)
    a.branch(lambda o: BEQ(t1, t2, o), 'beq_ok')
    a.jal(x0, 'fail')
    a.label('beq_ok')
    a.branch(lambda o: BNE(t1, t2, o), 'fail')
    a.li(t2, 43)
    a.branch(lambda o: BEQ(t1, t2, o), 'fail')
    a.branch(lambda o: BNE(t1, t2, o), 'bne_ok')
    a.jal(x0, 'fail')
    a.label('bne_ok')

    # BLT / BGE signed
    a.li(t1, 0xFFFFFFFF)       # -1
    a.li(t2, 1)
    a.branch(lambda o: BLT(t1, t2, o), 'blt_ok')
    a.jal(x0, 'fail')
    a.label('blt_ok')
    a.branch(lambda o: BGE(t1, t2, o), 'fail')
    a.branch(lambda o: BGE(t2, t1, o), 'bge_ok')
    a.jal(x0, 'fail')
    a.label('bge_ok')

    # BLTU / BGEU unsigned
    a.branch(lambda o: BLTU(t2, t1, o), 'bltu_ok')
    a.jal(x0, 'fail')
    a.label('bltu_ok')
    a.branch(lambda o: BLTU(t1, t2, o), 'fail')
    a.branch(lambda o: BGEU(t1, t1, o), 'bgeu_ok')
    a.jal(x0, 'fail')
    a.label('bgeu_ok')

    # --- JAL and JALR ---
    a.label('jal_test')
    jal_link_pc = a.pc()
    a.jal(ra, 'jal_target')
    a.jal(x0, 'fail')
    a.label('jal_target')
    a.check(ra, jal_link_pc + 4)

    jalr_pc = a.pc()
    a.emit(AUIPC(t0, 0))      # t0 = PC of this AUIPC (JALR is at t0 + 4)
    a.jalr(ra, t0, 12)        # jump to jalr_pc + 8 (skips next instruction)
    a.jal(x0, 'fail')
    a.label('jalr_target')
    a.check(ra, jalr_pc + 8)   # link = PC of JALR + 4

    # --- FENCE is a NOP ---
    a.emit(FENCE())

    # --- Loads / stores (word, halfword, byte, signed/unsigned) ---
    a.li(s0, 0x20000000)       # data RAM base

    a.li(t1, 0x89ABCDEF)
    a.emit(SW(t1, s0, 0))
    a.emit(LW(t0, s0, 0))
    a.check(t0, 0x89ABCDEF)

    # SB / LB / LBU at offset 1
    a.li(t1, 0x00000080)
    a.emit(SB(t1, s0, 1))
    a.emit(LB(t0, s0, 1))
    a.check(t0, 0xFFFFFF80)
    a.emit(LBU(t0, s0, 1))
    a.check(t0, 0x00000080)

    # SH / LH / LHU at offset 2
    a.li(t1, 0x00008001)
    a.emit(SH(t1, s0, 2))
    a.emit(LH(t0, s0, 2))
    a.check(t0, 0xFFFF8001)
    a.emit(LHU(t0, s0, 2))
    a.check(t0, 0x00008001)

    # Write two final results to RAM for testbench inspection
    a.li(t1, 0xA5A55A5A)
    a.emit(SW(t1, s0, 0))
    a.li(t1, 0x13579BDF)
    a.emit(SW(t1, s0, 4))

    a.label('pass')
    pass_pc = a.pc()
    a.emit(EBREAK())

    a.label('fail')
    a.emit(EBREAK())

    instrs = a.resolve()
    return instrs, pass_pc


def main():
    instrs, pass_pc = build()
    tb = Path(__file__).resolve().parent.parent / "tb"
    hex_lines = [f"{w:08x}" for w in instrs]
    while len(hex_lines) < 256:
        hex_lines.append("00000013")
    (tb / "prog_core.hex").write_text("\n".join(hex_lines) + "\n")
    (tb / "expected.hex").write_text(f"{pass_pc:08x}\na5a55a5a\n13579bdf\n")
    print(f"Wrote {len(instrs)} instructions ({pass_pc:#x} = pass PC)")


if __name__ == '__main__':
    main()
