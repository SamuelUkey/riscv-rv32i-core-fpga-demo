`timescale 1ns/1ps
// control.v - Instruction decoder and control signal generator for RV32I
`include "rv32i_pkg.vh"

module control (
    input  wire [31:0] instr,

    output reg         reg_write,
    output reg         mem_read,
    output reg         mem_write,
    output reg  [1:0]  wb_sel,       // 00=ALU, 01=MEM, 10=PC+4
    output reg         alu_src,      // 0=rs2, 1=imm
    output reg  [3:0]  alu_op,
    output reg         branch,
    output reg         jump,         // JAL
    output reg         jalr,
    output reg  [2:0]  imm_sel,      // 000=I,001=S,010=B,011=U,100=J
    output reg  [2:0]  funct3_out,
    output reg         illegal,
    output reg         ecall_ebreak
);

    wire [6:0] opcode = instr[6:0];
    wire [2:0] funct3 = instr[14:12];
    wire [6:0] funct7 = instr[31:25];

    localparam IMM_I = 3'd0;
    localparam IMM_S = 3'd1;
    localparam IMM_B = 3'd2;
    localparam IMM_U = 3'd3;
    localparam IMM_J = 3'd4;

    localparam WB_ALU  = 2'd0;
    localparam WB_MEM  = 2'd1;
    localparam WB_PC4  = 2'd2;

    always @(*) begin
        // defaults
        reg_write    = 1'b0;
        mem_read     = 1'b0;
        mem_write    = 1'b0;
        wb_sel       = WB_ALU;
        alu_src      = 1'b0;
        alu_op       = `ALU_ADD;
        branch       = 1'b0;
        jump         = 1'b0;
        jalr         = 1'b0;
        imm_sel      = IMM_I;
        funct3_out   = funct3;
        illegal      = 1'b0;
        ecall_ebreak = 1'b0;

        case (opcode)
            `OPCODE_LUI: begin
                reg_write = 1'b1;
                alu_src   = 1'b1;
                alu_op    = `ALU_COPYB;
                imm_sel   = IMM_U;
                wb_sel    = WB_ALU;
            end

            `OPCODE_AUIPC: begin
                reg_write = 1'b1;
                alu_src   = 1'b1;
                alu_op    = `ALU_ADD; // ALU does PC + imm_u (handled in datapath)
                imm_sel   = IMM_U;
                wb_sel    = WB_ALU;
            end

            `OPCODE_JAL: begin
                reg_write = 1'b1;
                jump      = 1'b1;
                imm_sel   = IMM_J;
                wb_sel    = WB_PC4;
                alu_op    = `ALU_ADD;
            end

            `OPCODE_JALR: begin
                reg_write = 1'b1;
                jalr      = 1'b1;
                alu_src   = 1'b1;
                imm_sel   = IMM_I;
                wb_sel    = WB_PC4;
                alu_op    = `ALU_ADD;
                if (funct3 != 3'b000) illegal = 1'b1;
            end

            `OPCODE_BRANCH: begin
                branch  = 1'b1;
                alu_src = 1'b0;
                imm_sel = IMM_B;
                alu_op  = `ALU_SUB; // used for comparisons where needed
                case (funct3)
                    3'b000, 3'b001, 3'b100, 3'b101, 3'b110, 3'b111: ; // ok
                    default: illegal = 1'b1;
                endcase
            end

            `OPCODE_LOAD: begin
                reg_write = 1'b1;
                mem_read  = 1'b1;
                alu_src   = 1'b1;
                imm_sel   = IMM_I;
                wb_sel    = WB_MEM;
                alu_op    = `ALU_ADD;
                case (funct3)
                    3'b000, 3'b001, 3'b010, 3'b100, 3'b101: ; // LB/LH/LW/LBU/LHU
                    default: illegal = 1'b1;
                endcase
            end

            `OPCODE_STORE: begin
                mem_write = 1'b1;
                alu_src   = 1'b1;
                imm_sel   = IMM_S;
                alu_op    = `ALU_ADD;
                case (funct3)
                    3'b000, 3'b001, 3'b010: ; // SB/SH/SW
                    default: illegal = 1'b1;
                endcase
            end

            `OPCODE_OP_IMM: begin
                reg_write = 1'b1;
                alu_src   = 1'b1;
                imm_sel   = IMM_I;
                wb_sel    = WB_ALU;
                case (funct3)
                    3'b000: alu_op = `ALU_ADD;  // ADDI
                    3'b010: alu_op = `ALU_SLT;  // SLTI
                    3'b011: alu_op = `ALU_SLTU; // SLTIU
                    3'b100: alu_op = `ALU_XOR;  // XORI
                    3'b110: alu_op = `ALU_OR;   // ORI
                    3'b111: alu_op = `ALU_AND;  // ANDI
                    3'b001: begin               // SLLI
                        alu_op = `ALU_SLL;
                        if (funct7 != 7'b0000000) illegal = 1'b1;
                    end
                    3'b101: begin               // SRLI/SRAI
                        if (funct7 == 7'b0000000)      alu_op = `ALU_SRL;
                        else if (funct7 == 7'b0100000) alu_op = `ALU_SRA;
                        else illegal = 1'b1;
                    end
                    default: illegal = 1'b1;
                endcase
            end

            `OPCODE_OP: begin
                reg_write = 1'b1;
                alu_src   = 1'b0;
                imm_sel   = IMM_I;
                wb_sel    = WB_ALU;
                case (funct3)
                    3'b000: begin
                        if (funct7 == 7'b0000000)      alu_op = `ALU_ADD;
                        else if (funct7 == 7'b0100000) alu_op = `ALU_SUB;
                        else illegal = 1'b1;
                    end
                    3'b001: begin
                        alu_op = `ALU_SLL;
                        if (funct7 != 7'b0000000) illegal = 1'b1;
                    end
                    3'b010: begin
                        alu_op = `ALU_SLT;
                        if (funct7 != 7'b0000000) illegal = 1'b1;
                    end
                    3'b011: begin
                        alu_op = `ALU_SLTU;
                        if (funct7 != 7'b0000000) illegal = 1'b1;
                    end
                    3'b100: begin
                        alu_op = `ALU_XOR;
                        if (funct7 != 7'b0000000) illegal = 1'b1;
                    end
                    3'b101: begin
                        if (funct7 == 7'b0000000)      alu_op = `ALU_SRL;
                        else if (funct7 == 7'b0100000) alu_op = `ALU_SRA;
                        else illegal = 1'b1;
                    end
                    3'b110: begin
                        alu_op = `ALU_OR;
                        if (funct7 != 7'b0000000) illegal = 1'b1;
                    end
                    3'b111: begin
                        alu_op = `ALU_AND;
                        if (funct7 != 7'b0000000) illegal = 1'b1;
                    end
                    default: illegal = 1'b1;
                endcase
            end

            `OPCODE_MISC_MEM: begin
                // FENCE / FENCE.I treated as NOP
                reg_write = 1'b0;
            end

            `OPCODE_SYSTEM: begin
                // ECALL / EBREAK -> halt/trap; CSR instructions not supported
                ecall_ebreak = 1'b1;
            end

            7'b0000000: begin
                // treat all-zero as illegal/NOP (helps catch uninitialized memory)
                illegal = 1'b1;
            end

            default: begin
                illegal = 1'b1;
            end
        endcase
    end

endmodule
