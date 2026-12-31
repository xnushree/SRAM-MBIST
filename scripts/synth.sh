#!/usr/bin/env bash
# Area (Yosys, Xilinx 7-series and iCE40) and timing (nextpnr, iCE40 HX8K).
set -eu
cd "$(dirname "$0")/.."
OUT=results/synthesis
mkdir -p "$OUT" build
for top in mbist_controller mbist_march_c_minus mbist_march_c_minus_low_power mbist_bisr_top; do
    yosys -q -p "read_verilog rtl/*.v; synth_xilinx -family xc7 -noiopad -top $top; tee -o build/$top.xc7.txt stat"
    yosys -q -p "read_verilog rtl/*.v; synth_ice40 -top $top -json build/$top.json; tee -o build/$top.ice40.txt stat"
    nextpnr-ice40 --hx8k --package ct256 --json build/$top.json --seed 1 \
        --report "build/$top.timing.json" -q
done
python3 -I scripts/synth_report.py build > "$OUT/summary.md"
cat "$OUT/summary.md"
