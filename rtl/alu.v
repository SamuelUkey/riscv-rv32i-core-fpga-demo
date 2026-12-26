`timescale 1ns/1ps
// alu.v - Arithmetic Logic Unit for RV32I
`include "rv32i_pkg.vh"

module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [3:0]  op,
    output reg  [31:0] result,
    output wire        zero
);

    wire signed [31:0] a_signed = $signed(a);
    wire signed [31:0] b_signed = $signed(b);
    wire [4:0] shamt = b[4:0];

    always @(*) begin
        case (op)
            `ALU_ADD:   result = a + b;
            `ALU_SUB:   result = a - b;
            `ALU_AND:   result = a & b;
            `ALU_OR:    result = a | b;
            `ALU_XOR:   result = a ^ b;
            `ALU_SLL:   result = a << shamt;
            `ALU_SRL:   result = a >> shamt;
            `ALU_SRA:   result = $signed(a_signed >>> shamt);
            `ALU_SLT:   result = (a_signed < b_signed) ? 32'd1 : 32'd0;
            `ALU_SLTU:  result = (a < b) ? 32'd1 : 32'd0;
            `ALU_COPYB: result = b;
            default:    result = 32'd0;
        endcase
    end

    assign zero = (result == 32'd0);

endmodule
