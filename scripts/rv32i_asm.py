#!/usr/bin/env python3
"""rv32i_asm.py - Minimal RV32I instruction encoders for test/demo generators."""

def u32(x):
    return x & 0xFFFFFFFF

def enc_u(opcode, rd, imm31_12):
    return u32((imm31_12 << 12) | (rd << 7) | opcode)

def enc_i(opcode, rd, funct3, rs1, imm):
    imm &= 0xFFF
    return u32((imm << 20) | (rs1 << 15) | (funct3 << 12) | (rd << 7) | opcode)

def enc_s(opcode, funct3, rs1, rs2, imm):
    imm &= 0xFFF
    imm11_5 = (imm >> 5) & 0x7F
    imm4_0 = imm & 0x1F
    return u32((imm11_5 << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | (imm4_0 << 7) | opcode)

def enc_b(opcode, funct3, rs1, rs2, imm):
    imm &= 0x1FFF
    b12   = (imm >> 12) & 0x1
    b10_5 = (imm >> 5) & 0x3F
    b4_1  = (imm >> 1) & 0xF
    b11   = (imm >> 11) & 0x1
    return u32((b12 << 31) | (b10_5 << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | (b4_1 << 8) | (b11 << 7) | opcode)

def enc_j(opcode, rd, imm):
    imm &= 0x1FFFFF
    b20    = (imm >> 20) & 0x1
    b10_1  = (imm >> 1) & 0x3FF
    b11    = (imm >> 11) & 0x1
    b19_12 = (imm >> 12) & 0xFF
    return u32((b20 << 31) | (b10_1 << 21) | (b11 << 20) | (b19_12 << 12) | (rd << 7) | opcode)

def enc_r(opcode, rd, funct3, rs1, rs2, funct7):
    return u32((funct7 << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | (rd << 7) | opcode)

# Opcodes
OP_LUI    = 0b0110111
OP_AUIPC  = 0b0010111
OP_JAL    = 0b1101111
OP_JALR   = 0b1100111
OP_BRANCH = 0b1100011
OP_LOAD   = 0b0000011
OP_STORE  = 0b0100011
OP_OPIMM  = 0b0010011
OP_OP     = 0b0110011
OP_MISCMEM = 0b0001111
OP_SYSTEM = 0b1110011

# Registers
x0=0;  ra=1;  sp=2;  gp=3;  tp=4;  t0=5;  t1=6;  t2=7
s0=8;  s1=9;  a0=10; a1=11; a2=12; a3=13; a4=14; a5=15
a6=16; a7=17; s2=18; s3=19; s4=20; s5=21; s6=22; s7=23
s8=24; s9=25; s10=26; s11=27; t3=28; t4=29; t5=30; t6=31

def LUI(rd, imm31_12):   return enc_u(OP_LUI, rd, imm31_12)
def AUIPC(rd, imm31_12): return enc_u(OP_AUIPC, rd, imm31_12)
def JAL(rd, imm):        return enc_j(OP_JAL, rd, imm)
def JALR(rd, rs1, imm):  return enc_i(OP_JALR, rd, 0b000, rs1, imm)

def ADDI(rd, rs1, imm):  return enc_i(OP_OPIMM, rd, 0b000, rs1, imm)
def SLTI(rd, rs1, imm):  return enc_i(OP_OPIMM, rd, 0b010, rs1, imm)
def SLTIU(rd, rs1, imm): return enc_i(OP_OPIMM, rd, 0b011, rs1, imm)
def XORI(rd, rs1, imm):  return enc_i(OP_OPIMM, rd, 0b100, rs1, imm)
def ORI(rd, rs1, imm):   return enc_i(OP_OPIMM, rd, 0b110, rs1, imm)
def ANDI(rd, rs1, imm):  return enc_i(OP_OPIMM, rd, 0b111, rs1, imm)
def SLLI(rd, rs1, sh):   return enc_i(OP_OPIMM, rd, 0b001, rs1, sh & 0x1F)
def SRLI(rd, rs1, sh):   return enc_i(OP_OPIMM, rd, 0b101, rs1, sh & 0x1F)
def SRAI(rd, rs1, sh):   return enc_i(OP_OPIMM, rd, 0b101, rs1, (sh & 0x1F) | 0x400)

def LW(rd, rs1, imm):    return enc_i(OP_LOAD, rd, 0b010, rs1, imm)
def LH(rd, rs1, imm):    return enc_i(OP_LOAD, rd, 0b001, rs1, imm)
def LB(rd, rs1, imm):    return enc_i(OP_LOAD, rd, 0b000, rs1, imm)
def LHU(rd, rs1, imm):   return enc_i(OP_LOAD, rd, 0b101, rs1, imm)
def LBU(rd, rs1, imm):   return enc_i(OP_LOAD, rd, 0b100, rs1, imm)

def SW(rs2, rs1, imm):   return enc_s(OP_STORE, 0b010, rs1, rs2, imm)
def SH(rs2, rs1, imm):   return enc_s(OP_STORE, 0b001, rs1, rs2, imm)
def SB(rs2, rs1, imm):   return enc_s(OP_STORE, 0b000, rs1, rs2, imm)

def BEQ(rs1, rs2, imm):  return enc_b(OP_BRANCH, 0b000, rs1, rs2, imm)
def BNE(rs1, rs2, imm):  return enc_b(OP_BRANCH, 0b001, rs1, rs2, imm)
def BLT(rs1, rs2, imm):  return enc_b(OP_BRANCH, 0b100, rs1, rs2, imm)
def BGE(rs1, rs2, imm):  return enc_b(OP_BRANCH, 0b101, rs1, rs2, imm)
def BLTU(rs1, rs2, imm): return enc_b(OP_BRANCH, 0b110, rs1, rs2, imm)
def BGEU(rs1, rs2, imm): return enc_b(OP_BRANCH, 0b111, rs1, rs2, imm)

def ADD(rd, rs1, rs2):   return enc_r(OP_OP, rd, 0b000, rs1, rs2, 0b0000000)
def SUB(rd, rs1, rs2):   return enc_r(OP_OP, rd, 0b000, rs1, rs2, 0b0100000)
def SLL(rd, rs1, rs2):   return enc_r(OP_OP, rd, 0b001, rs1, rs2, 0b0000000)
def SLT(rd, rs1, rs2):   return enc_r(OP_OP, rd, 0b010, rs1, rs2, 0b0000000)
def SLTU(rd, rs1, rs2):  return enc_r(OP_OP, rd, 0b011, rs1, rs2, 0b0000000)
def XOR(rd, rs1, rs2):   return enc_r(OP_OP, rd, 0b100, rs1, rs2, 0b0000000)
def SRL(rd, rs1, rs2):   return enc_r(OP_OP, rd, 0b101, rs1, rs2, 0b0000000)
def SRA(rd, rs1, rs2):   return enc_r(OP_OP, rd, 0b101, rs1, rs2, 0b0100000)
def OR(rd, rs1, rs2):    return enc_r(OP_OP, rd, 0b110, rs1, rs2, 0b0000000)
def AND(rd, rs1, rs2):   return enc_r(OP_OP, rd, 0b111, rs1, rs2, 0b0000000)

def FENCE():  return enc_i(OP_MISCMEM, x0, 0b000, x0, 0)
def EBREAK(): return enc_i(OP_SYSTEM, x0, 0b000, x0, 1)
def ECALL():  return enc_i(OP_SYSTEM, x0, 0b000, x0, 0)
def NOP():    return ADDI(x0, x0, 0)

def li(rd, val):
    """Load a 32-bit immediate using LUI + ADDI."""
    val = u32(val)
    upper = (val + 0x800) >> 12
    lower = val - (upper << 12)
    upper &= 0xFFFFF
    lower &= 0xFFF
    instrs = []
    if upper == 0:
        instrs.append(ADDI(rd, x0, lower))
    else:
        instrs.append(LUI(rd, upper))
        if lower != 0:
            instrs.append(ADDI(rd, rd, lower))
        else:
            instrs.append(ADDI(rd, rd, 0))
    return instrs
