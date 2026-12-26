// tb_soc.v - Testbench for the RV32I SoC demo
`timescale 1ns/1ps

module tb_soc;

    reg clk;
    reg rst_n;
    reg [31:0] gpio_in;
    wire [31:0] gpio_out;
    wire cpu_halted;
    wire [31:0] cpu_pc;

    // Instantiate SoC
    soc_top #(
        .ROM_WORDS(1024),
        .RAM_WORDS(1024),
        .ROM_HEX("sw/program.hex")
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out),
        .cpu_halted(cpu_halted),
        .cpu_pc(cpu_pc)
    );

    // Clock: 100 MHz (10 ns period)
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // VCD dump
    initial begin
        $dumpfile("sim/sim.vcd");
        $dumpvars(0, tb_soc);
    end

    // Stimulus
    integer cycle_count;
    reg [31:0] last_gpio;

    initial begin
        rst_n = 1'b0;
        gpio_in = 32'h0000_0000;
        cycle_count = 0;
        last_gpio = 32'hFFFFFFFF;

        // Hold reset for a few cycles
        repeat (5) @(posedge clk);
        rst_n = 1'b1;

        $display("========================================");
        $display(" RV32I SoC simulation start");
        $display("========================================");
    end

    // Monitor GPIO changes and halt condition
    always @(posedge clk) begin
        if (rst_n) begin
            cycle_count <= cycle_count + 1;

            if (gpio_out != last_gpio) begin
                $display("[cycle %0d] PC=0x%08h GPIO_OUT=0x%08h (LED=%0d)", cycle_count, cpu_pc, gpio_out, gpio_out[15:0]);
                last_gpio <= gpio_out;
            end

            if (cpu_halted) begin
                $display("----------------------------------------");
                $display("CPU halted at PC=0x%08h after %0d cycles", cpu_pc, cycle_count);
                $display("Final GPIO_OUT=0x%08h", gpio_out);
                $display("========================================");
                #20;
                $finish;
            end

            // Safety timeout
            if (cycle_count > 200000) begin
                $display("ERROR: simulation timeout");
                $display("PC=0x%08h GPIO_OUT=0x%08h", cpu_pc, gpio_out);
                $finish;
            end
        end
    end

endmodule
