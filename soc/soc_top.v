`timescale 1ns/1ps
// soc_top.v - Simple SoC for the RV32I core
//
// Memory map:
//   0x0000_0000 - 0x0000_0FFF : Instruction ROM (4 KB, initialized from hex)
//   0x2000_0000 - 0x2000_0FFF : Data RAM (4 KB)
//   0x4000_0000               : GPIO_OUT (32-bit, drives LEDs)
//   0x4000_0004               : GPIO_IN  (32-bit, reads switches/buttons)
//   0x4000_0010               : CYCLES_LO (free-running cycle counter)
//
// The bus is a simple single-cycle decode. ROM/RAM reads are combinational
// (behavioral) to match the single-cycle core.

module soc_top #(
    parameter ROM_WORDS = 1024,           // 4 KB
    parameter RAM_WORDS = 1024,           // 4 KB
    parameter ROM_HEX   = "sw/program.hex"
) (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [31:0] gpio_in,
    output wire [31:0] gpio_out,

    // debug / status
    output wire        cpu_halted,
    output wire [31:0] cpu_pc
);

    // ------------------------------------------------------------------------
    // CPU <-> bus signals
    // ------------------------------------------------------------------------
    wire [31:0] imem_addr;
    wire [31:0] imem_rdata;

    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire        dmem_we;
    wire        dmem_re;
    wire [3:0]  dmem_be;
    wire [31:0] dmem_rdata;

    rv32i_core u_cpu (
        .clk       (clk),
        .rst_n     (rst_n),
        .imem_addr (imem_addr),
        .imem_rdata(imem_rdata),
        .dmem_addr (dmem_addr),
        .dmem_wdata(dmem_wdata),
        .dmem_we   (dmem_we),
        .dmem_re   (dmem_re),
        .dmem_be   (dmem_be),
        .dmem_rdata(dmem_rdata),
        .halted    (cpu_halted),
        .dbg_pc    (cpu_pc)
    );

    // ------------------------------------------------------------------------
    // Instruction ROM
    // ------------------------------------------------------------------------
    reg [31:0] rom [0:ROM_WORDS-1];
    integer i;
    initial begin
        for (i = 0; i < ROM_WORDS; i = i + 1)
            rom[i] = 32'h00000013; // NOP (ADDI x0,x0,0)
        // Load program hex if available
        $display("SOC: loading ROM from %s", ROM_HEX);
        $readmemh(ROM_HEX, rom);
    end

    wire [$clog2(ROM_WORDS)-1:0] rom_word_addr = imem_addr[$clog2(ROM_WORDS)+1:2];
    assign imem_rdata = rom[rom_word_addr];

    // ------------------------------------------------------------------------
    // Data RAM
    // ------------------------------------------------------------------------
    reg [31:0] ram [0:RAM_WORDS-1];
    initial begin
        for (i = 0; i < RAM_WORDS; i = i + 1)
            ram[i] = 32'b0;
    end

    wire ram_sel = (dmem_addr[31:16] == 16'h2000);
    wire [$clog2(RAM_WORDS)-1:0] ram_word_addr = dmem_addr[$clog2(RAM_WORDS)+1:2];

    // RAM synchronous write, combinational read
    always @(posedge clk) begin
        if (dmem_we && ram_sel) begin
            if (dmem_be[0]) ram[ram_word_addr][7:0]   <= dmem_wdata[7:0];
            if (dmem_be[1]) ram[ram_word_addr][15:8]  <= dmem_wdata[15:8];
            if (dmem_be[2]) ram[ram_word_addr][23:16] <= dmem_wdata[23:16];
            if (dmem_be[3]) ram[ram_word_addr][31:24] <= dmem_wdata[31:24];
        end
    end
    wire [31:0] ram_rdata = ram[ram_word_addr];

    // ------------------------------------------------------------------------
    // Memory-mapped peripherals
    // ------------------------------------------------------------------------
    reg [31:0] gpio_out_r;
    reg [31:0] cycle_counter;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            gpio_out_r    <= 32'b0;
            cycle_counter <= 32'b0;
        end else begin
            cycle_counter <= cycle_counter + 1'b1;
            if (dmem_we && (dmem_addr == 32'h4000_0000)) begin
                gpio_out_r <= dmem_wdata;
            end
        end
    end

    assign gpio_out = gpio_out_r;

    // ------------------------------------------------------------------------
    // Read data mux
    // ------------------------------------------------------------------------
    reg [31:0] dmem_rdata_r;
    always @(*) begin
        casez (dmem_addr)
            32'h2000_????: dmem_rdata_r = ram_rdata;
            32'h4000_0000: dmem_rdata_r = gpio_out_r;
            32'h4000_0004: dmem_rdata_r = gpio_in;
            32'h4000_0010: dmem_rdata_r = cycle_counter;
            default:       dmem_rdata_r = 32'h0000_0000;
        endcase
    end

    assign dmem_rdata = dmem_rdata_r;

endmodule
