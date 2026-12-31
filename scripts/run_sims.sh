#!/usr/bin/env bash
# Compile and run every testbench with Icarus Verilog.
set -u
cd "$(dirname "$0")/.."
LOG=simulation/logs
mkdir -p "$LOG" build
failed=0
SRC="rtl/*.v verification/fault_models/*.v"

run() {                      # name, testbench file, extra iverilog options
    local name=$1 tb=$2; shift 2
    local top
    top=$(sed -n 's/^[[:space:]]*module[[:space:]]\+\([A-Za-z0-9_]\+\).*/\1/p' "$tb" | head -1)
    local out="$LOG/$name.log"
    if iverilog -g2005 -s "$top" "$@" -o "build/$name.vvp" $SRC "$tb" >"$out" 2>&1 &&
       vvp -n "build/$name.vvp" >>"$out" 2>&1 &&
       grep -Eq '(FINAL RESULT|TEST|TEST STATUS): *PASS|ALL TESTS PASSED' "$out" &&
       ! grep -Eq '(FINAL RESULT|TEST|TEST STATUS): *FAIL|^FAIL:|^ERROR:|CHECK FAILED|TESTS FAILED|DETECTION FAILED' "$out"; then
        echo "PASS  $name"
    else
        echo "FAIL  $name"; tail -30 "$out"; failed=1
    fi
}

for tb in verification/testbenches/tb_*.v; do
    name=$(basename "$tb" .v)
    [ "$name" = tb_mbist_bisr_single_fault ] && continue
    run "$name" "$tb"
done

tb=verification/testbenches/tb_mbist_bisr.v
run tb_mbist_bisr_fault_free   $tb -Ptb_mbist_bisr.FAULTS=0
run tb_mbist_bisr_unrepairable $tb -Ptb_mbist_bisr.NUM_SPARES=4

# Single-fault sweep: 4 fault types x 8 bits x 5 addresses
tb=verification/testbenches/tb_mbist_bisr_single_fault.v
top=tb_mbist_bisr_single_fault
total=0; ok=0
for type in 0 1 2 3; do for addr in 0 1 127 254 255; do for bit in 0 1 2 3 4 5 6 7; do
    total=$((total+1))
    iverilog -g2005 -s $top -P$top.FAULT_TYPE=$type -P$top.FAULT_ADDR=$addr \
        -P$top.FAULT_BIT=$bit -o build/sweep.vvp $SRC $tb &&
    vvp -n build/sweep.vvp | tee build/sweep.out | grep -q 'TEST: PASS' &&
    ok=$((ok+1)) || cat build/sweep.out
done; done; done
echo "single-fault sweep: $ok/$total detected, diagnosed and repaired" | tee "$LOG/single_fault_sweep.log"
[ "$ok" -eq "$total" ] || failed=1

exit $failed
