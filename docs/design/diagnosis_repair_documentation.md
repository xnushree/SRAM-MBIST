# Fault diagnosis, redundancy repair and final comparison

Stages 6 to 8. The March C- sequence, data isolation and periodic unmasking are
unchanged; the low-power controller only gained three observation outputs
(`cmp_valid`, `cmp_expected`, `cmp_element`).

## Modules

| File | Role |
|---|---|
| `rtl/mbist_fault_log.v` | Diagnosis log and redundancy analysis |
| `rtl/mbist_spare_repair.v` | Spare words and address remapping |
| `rtl/mbist_bisr_top.v` | Test, repair and retest sequencer with a user port |

```mermaid
flowchart LR
    S([start]) --> C[Clear log]
    C --> T1[March C- pass 1]
    T1 -->|no mismatch| OK([pass])
    T1 -->|mismatches, log fits| R[Enable spares]
    T1 -->|log overflow| U([unrepairable])
    R --> T2[March C- pass 2]
    T2 -->|no mismatch| OKR([pass, repaired])
    T2 -->|mismatch| U
```

## Diagnosis (Stage 6)

On every compare, `syndrome = expected XOR observed`. A non-zero syndrome
creates or updates one entry per word address:

| Field | Meaning |
|---|---|
| address | Failing word |
| syndrome | OR of all failing bit positions |
| elements | March elements that failed (bit 0 = M1 ... bit 4 = M5) |

The log is read through `log_index`, `log_valid`, `log_addr`, `log_syndrome`,
`log_elements` and `log_count`. It records what the controller can observe. It
does not classify a failure as SA0, SA1, STR or STF.

## Repair (Stage 7)

Repair is word-level. Entry `i` of the log is served by spare word `i`
(`NUM_SPARES`, default 8). Once repair is enabled, writes to a logged address go
to the spare and reads return it, with the same one-cycle latency as the SRAM.
The second March C- pass therefore tests the spare words in place of the faulty
ones. When `busy` is low, the `user_*` port accesses the repaired memory.

Assumptions and limits:

- Spare words and repair logic are assumed fault free apart from what pass 2 finds.
- The repair table is held in registers. It is lost on reset and rebuilt by the
  next run, which also overwrites the memory contents.
- There is no row/column redundancy.
- A second run of failures after repair is reported as unrepairable.

## Verification

| Test | What it checks |
|---|---|
| `tb_mbist_bisr` | Ten injected faults: eight log entries, repair, clean retest, user read/write of all 256 words with four data backgrounds |
| `tb_mbist_bisr` with `FAULTS=0` | Fault-free memory passes with an empty log |
| `tb_mbist_bisr` with `NUM_SPARES=4` | Too few spares is reported as unrepairable |
| `tb_mbist_bisr_single_fault` sweep | SA0, SA1, STR, STF on all 8 bits at addresses 0, 1, 127, 254, 255 (160 cases) |

All passed under Icarus Verilog 12.0 on GitHub Actions. Logs are in
`simulation/logs/`. These stages have not been run in Vivado.

## Comparison (Stage 8)

### Test length and switching activity (fault-free)

| Design | Reads | Writes | Clock cycles per run | Sampled interface transitions |
|---|---:|---:|---:|---:|
| Four-pattern baseline | 1,024 | 1,024 | about 4,100 | not measured |
| March C- | 1,280 | 1,280 | about 3,840 | 15,870 |
| Low-power March C- | 1,280 | 1,280 | about 3,840 | 9,054 |
| BIST + repair (faulty memory) | 2 passes | 2 passes | about 7,690 | not measured |

Cycle counts follow from the FSM state sequences.

### Area and timing

See [`results/synthesis/summary.md`](../../results/synthesis/summary.md).

### Interpretation

- Low-power March C- reduces the sampled interface transitions by 42.94%, almost
  all on the DIN bus.
- It is **larger** than plain March C- (111 vs 67 xc7 LUTs, 71 vs 37 flip-flops).
  The extra logic includes two 16-bit unmasking counters that also switch.
- The transition count does not include that internal switching, so it does not
  show that total power is lower. A gate-level power analysis on a chosen target
  would be needed to decide that.
- The simulation-only activity counters are removed by synthesis and are not in
  the area figures.
- Diagnosis and eight spare words account for most of the area of the full
  self-repair design.

## Reproducing

```bash
./scripts/run_sims.sh   # needs iverilog
./scripts/synth.sh      # needs yosys and nextpnr-ice40
```
