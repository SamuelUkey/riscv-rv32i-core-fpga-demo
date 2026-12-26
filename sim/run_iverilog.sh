#!/usr/bin/env bash
# run_iverilog.sh - Compile and run the RV32I SoC simulation with Icarus Verilog
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

OUT_DIR="sim"
mkdir -p "$OUT_DIR"

# 1) Core instruction-level verification
iverilog -g2012 -o "$OUT_DIR/core.vvp" \
    -I rtl \
    rtl/*.v \
    tb/tb_core.v
vvp "$OUT_DIR/core.vvp"

# 2) SoC demo simulation
iverilog -g2012 -o "$OUT_DIR/sim.vvp" \
    -I rtl \
    rtl/*.v \
    soc/*.v \
    tb/tb_soc.v
vvp "$OUT_DIR/sim.vvp"
