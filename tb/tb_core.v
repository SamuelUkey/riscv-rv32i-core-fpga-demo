// tb_core.v - RV32I core instruction-level testbench
`timescale 1ns/1ps

module tb_core;

    reg clk = 1'b0;
    always #5 clk = ~clk;

    reg rst_n;

    wire [31:0] imem_addr;
    reg  [31:0] imem_rdata;

    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire        dmem_we;
    wire        dmem_re;
    wire [3:0]  dmem_be;
    reg  [31:0] dmem_rdata;

    wire        halted;
    wire [31:0] dbg_pc;

    rv32i_core dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .imem_addr  (imem_addr),
        .imem_rdata (imem_rdata),
        .dmem_addr  (dmem_addr),
        .dmem_wdata (dmem_wdata),
        .dmem_we    (dmem_we),
        .dmem_re    (dmem_re),
        .dmem_be    (dmem_be),
        .dmem_rdata (dmem_rdata),
        .halted     (halted),
        .dbg_pc     (dbg_pc)
    );

    // Instruction ROM (256 words)
    reg [31:0] rom [0:255];
    reg [31:0] expected [0:2];
    integer i;

    initial begin
        $readmemh("tb/prog_core.hex", rom);
        $readmemh("tb/expected.hex", expected);
        $dumpfile("sim/core.vcd");
        $dumpvars(0, tb_core);
    end

    always @(*) begin
        imem_rdata = rom[imem_addr[9:2]];
    end

    // Byte-addressable data RAM (1 KB)
    reg [7:0] mem [0:1023];
    initial begin
        for (i = 0; i < 1024; i = i + 1)
            mem[i] = 8'h00;
    end

    wire [9:0] mem_addr = dmem_addr[9:0];
    always @(*) begin
        dmem_rdata = {mem[mem_addr+3], mem[mem_addr+2], mem[mem_addr+1], mem[mem_addr]};
    end

    always @(posedge clk) begin
        if (dmem_we) begin
            if (dmem_be[0]) mem[mem_addr+0] <= dmem_wdata[7:0];
            if (dmem_be[1]) mem[mem_addr+1] <= dmem_wdata[15:8];
            if (dmem_be[2]) mem[mem_addr+2] <= dmem_wdata[23:16];
            if (dmem_be[3]) mem[mem_addr+3] <= dmem_wdata[31:24];
        end
    end

    // Stimulus and result checking
    integer cycles = 0;
    wire [31:0] ram_word0 = {mem[3], mem[2], mem[1], mem[0]};
    wire [31:0] ram_word1 = {mem[7], mem[6], mem[5], mem[4]};

    initial begin
        rst_n = 1'b0;
        repeat (4) @(posedge clk);
        rst_n = 1'b1;

        $display("========================================");
        $display(" RV32I core instruction testbench");
        $display("========================================");

        wait (halted);

        cycles = cycles; // avoid unused warning
        $display("Halted at PC = 0x%08h (expected 0x%08h)", dbg_pc, expected[0]);
        $display("RAM[0]       = 0x%08h (expected 0x%08h)", ram_word0, expected[1]);
        $display("RAM[4]       = 0x%08h (expected 0x%08h)", ram_word1, expected[2]);

        if (dbg_pc == expected[0] &&
            ram_word0 == expected[1] &&
            ram_word1 == expected[2]) begin
            $display("RESULT: PASS");
        end else begin
            $display("RESULT: FAIL");
        end
        $display("========================================");

        #10;
        $finish;
    end

    // Safety timeout
    initial begin
        #1000000;
        $display("ERROR: core test timeout");
        $finish;
    end

endmodule
