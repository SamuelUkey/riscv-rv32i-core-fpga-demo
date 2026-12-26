// fpga_top.v - FPGA demo wrapper (Digilent Basys3)
//
// Wires the RV32I SoC to board IO:
//   - 100 MHz system clock
//   - Center button as active-low reset (with power-on reset release)
//   - 16 LEDs display GPIO_OUT[15:0]
//   - 16 switches drive GPIO_IN[15:0]

`timescale 1ns/1ps

module fpga_top (
    input  wire        clk,        // W5: 100 MHz
    input  wire        btnC,       // U18: center button (reset)
    input  wire [15:0] sw,         // switches
    output wire [15:0] led         // LEDs
);

    // ------------------------------------------------------------------------
    // Slow CPU clock so the LED patterns are visible to the human eye
    // 100 MHz / 2^17 ~= 763 Hz
    // ------------------------------------------------------------------------
    reg [16:0] clk_div = 17'd0;
    always @(posedge clk)
        clk_div <= clk_div + 1'b1;
    wire cpu_clk = clk_div[16];

    // ------------------------------------------------------------------------
    // Power-on / button reset conditioning
    // ------------------------------------------------------------------------
    reg [15:0] por_cnt = 16'd0;
    wire por_n = (por_cnt == 16'hFFFF);

    always @(posedge cpu_clk) begin
        if (!por_n)
            por_cnt <= por_cnt + 1'b1;
    end

    // btnC is active high on Basys3; active-low reset to SoC
    wire rst_n = por_n & ~btnC;

    // ------------------------------------------------------------------------
    // SoC instance
    // ------------------------------------------------------------------------
    wire [31:0] gpio_out;
    wire        cpu_halted;
    wire [31:0] cpu_pc;

    soc_top #(
        .ROM_WORDS(1024),
        .RAM_WORDS(1024),
        .ROM_HEX("sw/program.hex")
    ) u_soc (
        .clk        (cpu_clk),
        .rst_n      (rst_n),
        .gpio_in    ({16'b0, sw}),
        .gpio_out   (gpio_out),
        .cpu_halted (cpu_halted),
        .cpu_pc     (cpu_pc)
    );

    // Drive LEDs directly from GPIO_OUT[15:0]
    assign led = gpio_out[15:0];

endmodule
