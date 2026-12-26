# Top-level Makefile for the RV32I Core + FPGA Demo

.PHONY: all sim core-sim sw hex clean

all: hex sim

# Generate the prebuilt demo program.hex (no RISC-V toolchain needed)
hex:
	python3 scripts/gen_demo_hex.py
	python3 scripts/gen_core_test_hex.py

# Run both core ISA tests and SoC demo simulation
sim:
	./sim/run_iverilog.sh

core-sim:
	iverilog -g2012 -o sim/core.vvp -I rtl rtl/*.v tb/tb_core.v
	vvp sim/core.vvp

# Build the C/assembly demo with a RISC-V GCC toolchain
sw:
	$(MAKE) -C sw

clean:
	rm -f sim/*.vvp sim/*.vcd sim/fpga_check.vvp
	$(MAKE) -C sw clean
