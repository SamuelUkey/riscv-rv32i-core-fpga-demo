`timescale 1ns/1ps
// rv32i_core.v - Single-cycle RV32I CPU core
//
// Simple bus interface (separate instruction and data ports):
//  - Instruction fetch: combinational address, synchronous/ready read data provided externally
//  - Data access: combinational address/control, read data provided externally
//
// This core expects instruction and data memories to respond in the same cycle
// (combinational read), which matches the behavioral SoC used in this project.

`include "rv32i_pkg.vh"

module rv32i_core (
    input  wire        clk,
    input  wire        rst_n,

    // Instruction memory interface
    output wire [31:0] imem_addr,
    input  wire [31:0] imem_rdata,

    // Data memory interface
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    output wire        dmem_we,
    output wire        dmem_re,
    output wire [3:0]  dmem_be,
    input  wire [31:0] dmem_rdata,

    // Status
    output wire        halted,
    output wire [31:0] dbg_pc
);

    // ------------------------------------------------------------------------
    // Program counter
    // ------------------------------------------------------------------------
    reg  [31:0] pc;
    wire [31:0] pc_plus4 = pc + 32'd4;

    assign imem_addr = pc;
    assign dbg_pc    = pc;

    wire [31:0] instr = imem_rdata;

    // ------------------------------------------------------------------------
    // Decode / control
    // ------------------------------------------------------------------------
    wire        reg_write;
    wire        mem_read;
    wire        mem_write;
    wire [1:0]  wb_sel;
    wire        alu_src;
    wire [3:0]  alu_op;
    wire        branch;
    wire        jump;
    wire        jalr;
    wire [2:0]  imm_sel;
    wire [2:0]  funct3;
    wire        illegal;
    wire        ecall_ebreak;

    control u_control (
        .instr       (instr),
        .reg_write   (reg_write),
        .mem_read    (mem_read),
        .mem_write   (mem_write),
        .wb_sel      (wb_sel),
        .alu_src     (alu_src),
        .alu_op      (alu_op),
        .branch      (branch),
        .jump        (jump),
        .jalr        (jalr),
        .imm_sel     (imm_sel),
        .funct3_out  (funct3),
        .illegal     (illegal),
        .ecall_ebreak(ecall_ebreak)
    );

    // ------------------------------------------------------------------------
    // Register file
    // ------------------------------------------------------------------------
    wire [4:0] rs1_addr = instr[19:15];
    wire [4:0] rs2_addr = instr[24:20];
    wire [4:0] rd_addr  = instr[11:7];

    wire [31:0] rs1_data;
    wire [31:0] rs2_data;
    reg  [31:0] wb_data;

    regfile u_regfile (
        .clk     (clk),
        .we      (reg_write & ~halted),
        .rs1_addr(rs1_addr),
        .rs2_addr(rs2_addr),
        .rd_addr (rd_addr),
        .rd_data (wb_data),
        .rs1_data(rs1_data),
        .rs2_data(rs2_data)
    );

    // ------------------------------------------------------------------------
    // Immediates
    // ------------------------------------------------------------------------
    wire [31:0] imm_i, imm_s, imm_b, imm_u, imm_j;
    imm_gen u_imm_gen (
        .instr(instr),
        .imm_i(imm_i),
        .imm_s(imm_s),
        .imm_b(imm_b),
        .imm_u(imm_u),
        .imm_j(imm_j)
    );

    reg [31:0] imm;
    always @(*) begin
        case (imm_sel)
            3'd0: imm = imm_i;
            3'd1: imm = imm_s;
            3'd2: imm = imm_b;
            3'd3: imm = imm_u;
            3'd4: imm = imm_j;
            default: imm = imm_i;
        endcase
    end

    // ------------------------------------------------------------------------
    // ALU
    // ------------------------------------------------------------------------
    // For AUIPC the ALU computes PC + imm_u; for others it uses rs1 (or rs1/rs2).
    wire is_auipc = (instr[6:0] == `OPCODE_AUIPC);
    wire is_lui   = (instr[6:0] == `OPCODE_LUI);

    wire [31:0] alu_a = is_auipc ? pc : rs1_data;
    wire [31:0] alu_b = (alu_src || is_auipc || is_lui) ? imm : rs2_data;

    wire [31:0] alu_result;
    wire        alu_zero;
    alu u_alu (
        .a     (alu_a),
        .b     (alu_b),
        .op    (alu_op),
        .result(alu_result),
        .zero  (alu_zero)
    );

    // ------------------------------------------------------------------------
    // Branch decision
    // ------------------------------------------------------------------------
    reg take_branch;
    always @(*) begin
        take_branch = 1'b0;
        if (branch) begin
            case (funct3)
                3'b000: take_branch = (rs1_data == rs2_data);                     // BEQ
                3'b001: take_branch = (rs1_data != rs2_data);                     // BNE
                3'b100: take_branch = ($signed(rs1_data) <  $signed(rs2_data));   // BLT
                3'b101: take_branch = ($signed(rs1_data) >= $signed(rs2_data));   // BGE
                3'b110: take_branch = (rs1_data < rs2_data);                      // BLTU
                3'b111: take_branch = (rs1_data >= rs2_data);                     // BGEU
                default: take_branch = 1'b0;
            endcase
        end
    end

    // ------------------------------------------------------------------------
    // Data memory interface
    // ------------------------------------------------------------------------
    assign dmem_addr  = alu_result;
    assign dmem_re    = mem_read;
    assign dmem_we    = mem_write & ~halted;

    // Store data and byte enables
    reg [31:0] store_data;
    reg [3:0]  store_be;
    always @(*) begin
        store_data = rs2_data;
        store_be   = 4'b0000;
        case (funct3)
            3'b000: begin // SB
                case (alu_result[1:0])
                    2'b00: begin store_data = {24'b0, rs2_data[7:0]};       store_be = 4'b0001; end
                    2'b01: begin store_data = {16'b0, rs2_data[7:0], 8'b0};  store_be = 4'b0010; end
                    2'b10: begin store_data = {8'b0, rs2_data[7:0], 16'b0};  store_be = 4'b0100; end
                    2'b11: begin store_data = {rs2_data[7:0], 24'b0};        store_be = 4'b1000; end
                endcase
            end
            3'b001: begin // SH
                case (alu_result[1])
                    1'b0: begin store_data = {16'b0, rs2_data[15:0]}; store_be = 4'b0011; end
                    1'b1: begin store_data = {rs2_data[15:0], 16'b0}; store_be = 4'b1100; end
                endcase
            end
            3'b010: begin // SW
                store_data = rs2_data;
                store_be   = 4'b1111;
            end
            default: begin
                store_data = rs2_data;
                store_be   = 4'b0000;
            end
        endcase
    end

    assign dmem_wdata = store_data;
    assign dmem_be    = store_be;

    // Load data alignment / sign-extension
    reg [31:0] load_data;
    always @(*) begin
        load_data = dmem_rdata;
        case (funct3)
            3'b000: begin // LB
                case (alu_result[1:0])
                    2'b00: load_data = {{24{dmem_rdata[7]}},  dmem_rdata[7:0]};
                    2'b01: load_data = {{24{dmem_rdata[15]}}, dmem_rdata[15:8]};
                    2'b10: load_data = {{24{dmem_rdata[23]}}, dmem_rdata[23:16]};
                    2'b11: load_data = {{24{dmem_rdata[31]}}, dmem_rdata[31:24]};
                endcase
            end
            3'b001: begin // LH
                case (alu_result[1])
                    1'b0: load_data = {{16{dmem_rdata[15]}}, dmem_rdata[15:0]};
                    1'b1: load_data = {{16{dmem_rdata[31]}}, dmem_rdata[31:16]};
                endcase
            end
            3'b010: begin // LW
                load_data = dmem_rdata;
            end
            3'b100: begin // LBU
                case (alu_result[1:0])
                    2'b00: load_data = {24'b0, dmem_rdata[7:0]};
                    2'b01: load_data = {24'b0, dmem_rdata[15:8]};
                    2'b10: load_data = {24'b0, dmem_rdata[23:16]};
                    2'b11: load_data = {24'b0, dmem_rdata[31:24]};
                endcase
            end
            3'b101: begin // LHU
                case (alu_result[1])
                    1'b0: load_data = {16'b0, dmem_rdata[15:0]};
                    1'b1: load_data = {16'b0, dmem_rdata[31:16]};
                endcase
            end
            default: load_data = dmem_rdata;
        endcase
    end

    // ------------------------------------------------------------------------
    // Writeback mux
    // ------------------------------------------------------------------------
    always @(*) begin
        case (wb_sel)
            2'd0: wb_data = alu_result;
            2'd1: wb_data = load_data;
            2'd2: wb_data = pc_plus4;
            default: wb_data = alu_result;
        endcase
    end

    // ------------------------------------------------------------------------
    // Next PC
    // ------------------------------------------------------------------------
    wire [31:0] branch_target = pc + imm_b;
    wire [31:0] jal_target    = pc + imm_j;
    wire [31:0] jalr_target   = (rs1_data + imm_i) & 32'hFFFF_FFFE;

    reg [31:0] pc_next;
    always @(*) begin
        pc_next = pc_plus4;
        if (jump)            pc_next = jal_target;
        else if (jalr)       pc_next = jalr_target;
        else if (take_branch) pc_next = branch_target;
    end

    // ------------------------------------------------------------------------
    // Halt / trap
    // ------------------------------------------------------------------------
    reg halted_r;
    assign halted = halted_r;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc       <= 32'h0000_0000;
            halted_r <= 1'b0;
        end else begin
            if (!halted_r) begin
                if (ecall_ebreak || illegal) begin
                    halted_r <= 1'b1;
                    // hold PC on trap/halt
                end else begin
                    pc <= pc_next;
                end
            end
        end
    end

endmodule
