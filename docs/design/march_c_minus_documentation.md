
# March C- Implementation and Verification

## 1. Overview

This document describes the implementation and verification of the March C- memory test algorithm for a 256 × 8 SRAM Memory Built-In Self-Test (MBIST) architecture.

The implementation extends the original four-pattern MBIST architecture with a structured March algorithm for detecting selected SRAM fault models.

The work includes:
- March C- controller implementation using a finite-state machine.
- Ascending and descending memory address traversal.
- Fault-free functional verification.
- Individual fault injection and detection.
- Simultaneous multi-fault injection and verification.
- Address-level and bit-level fault tracking.

## 2. March C- Algorithm

March C- consists of six memory-test elements:

| Element | Address direction | Operation |
|---|---|---|
| M0 | Ascending | Write 0 |
| M1 | Ascending | Read 0, Write 1 |
| M2 | Ascending | Read 1, Write 0 |
| M3 | Descending | Read 0, Write 1 |
| M4 | Descending | Read 1, Write 0 |
| M5 | Ascending | Read 0 |

For a 256-word memory:

- Memory depth: 256 words
- Data width: 8 bits
- Read operations: 1,280
- Write operations: 1,280
- Total memory operations: 2,560

The algorithm performs 10 memory operations per address and has O(N) complexity.

## 3. RTL Implementation

### March C- Controller

File: `rtl/mbist_march_c_minus.v`

The controller implements the six March elements using a finite-state machine.

Its responsibilities include:
- Generating SRAM read and write control signals.
- Managing ascending and descending address traversal.
- Comparing read data against expected values.
- Incrementing the error counter on mismatches.
- Recording the first failing address.
- Indicating test completion and failure status.

The original four-pattern controller remains preserved as the baseline:

`rtl/mbist_controller.v`

### Multi-Fault SRAM Model

File: `rtl/sram_256x8_multi_fault.v`

A reusable multi-fault SRAM model was introduced to support simultaneous fault injection.

It supports independently configured fault instances with:
- Enable control.
- Fault address.
- Faulty bit position.
- Fault type.

Supported fault types:

| Code | Fault |
|---|---|
| 0 | Stuck-at-0 (SA0) |
| 1 | Stuck-at-1 (SA1) |
| 2 | Slow-to-Rise (STR) |
| 3 | Slow-to-Fall (STF) |

STR and STF are behavioral blocked-transition models, not physical timing-delay models.

## 4. Verification Environment

The March C- controller was verified using dedicated testbenches.

Location: `verification/testbenches/`

Testbenches include:

- `tb_mbist_march_c_minus.v`
- `tb_mbist_march_c_minus_SA0.v`
- `tb_mbist_march_c_minus_SA1.v`
- `tb_mbist_march_c_minus_STR.v`
- `tb_mbist_march_c_minus_STF.v`
- `tb_mbist_march_c_minus_multi_fault.v`

The verification environment measures:
- Read and write operations.
- Total mismatches.
- Unique faulty addresses.
- Detected faulty bits.
- Controller error count.
- First failing address.
- Test completion and failure status.

## 5. Fault-Free Verification

The fault-free March C- test completed successfully.

| Parameter | Measured result |
|---|---:|
| Reads | 1,280 |
| Writes | 1,280 |
| Total operations | 2,560 |
| Mismatches | 0 |
| Unique faulty addresses | 0 |
| DONE | 1 |
| FAIL | 0 |
| Simulation completion time | 38,476 ns |

Result: PASS.

## 6. Individual Fault-Injection Experiments

Four individual fault configurations were evaluated at address 42, bit 0.

| Fault type | Expected data | Actual data | Mismatches | Result |
|---|---|---|---:|---|
| SA0 | FF | FE | 2 | Detected |
| SA1 | 00 | 01 | 3 | Detected |
| STR | FF | FE | 2 | Detected |
| STF | AA | AB | 2 | Detected |

Each experiment completed the full March C- sequence.

All four configured fault cases were detected successfully.

These results demonstrate detection for the selected configurations, not exhaustive fault coverage across every memory location and bit.

## 7. Simultaneous Multi-Fault Experiment

A reusable multi-fault SRAM model was used to inject ten simultaneous fault instances across eight distinct addresses.

### Fault configuration

| Address | Fault configuration | Faulty bit(s) |
|---:|---|---|
| 42 | SA0 | 0 |
| 50 | SA0 | 0 |
| 100 | SA0 + SA1 | 0, 1 |
| 128 | SA1 | 0 |
| 150 | SA0 | 0 |
| 173 | STR | 0 |
| 200 | STF + STF | 2, 5 |
| 224 | STF | 0 |

Total configured fault instances: 10.

Total distinct faulty addresses: 8.

### Measured results

| Metric | Result |
|---|---:|
| Reads | 1,280 |
| Writes | 1,280 |
| Total operations | 2,560 |
| Mismatches | 20 |
| Unique faulty addresses detected | 8 |
| Controller error count | 20 |
| First failing address | 100 |
| DONE | 1 |
| FAIL | 1 |
| Simulation completion time | 38,460 ns |

### Bit-level detection results

| Address | Expected bit mask | Detected bit mask |
|---:|---:|---:|
| 42 | 01 | 01 |
| 50 | 01 | 01 |
| 100 | 03 | 03 |
| 128 | 01 | 01 |
| 150 | 01 | 01 |
| 173 | 01 | 01 |
| 200 | 24 | 24 |
| 224 | 01 | 01 |

All eight faulty addresses and all ten configured fault instances were detected.

The multi-fault testbench reported:

`MULTI-FAULT TEST: PASS`

The controller's FAIL output was asserted because injected memory faults were detected. The testbench PASS indicates that the observed behavior matched the expected fault configuration.

## 8. Simulation Evidence

Simulation evidence is stored in:

- `results/test_pass/`
- `results/waveform/`
- `results/waveform_configuration/`

The evidence includes:
- Fault-free March C- console output and waveform.
- Individual SA0, SA1, STR and STF console outputs and waveforms.
- Multi-fault console output and waveform.
- Saved Vivado waveform configuration files.

## 9. Conclusion

The March C- MBIST implementation was successfully verified using Vivado behavioral simulation.

The controller completed all 2,560 required memory operations in both fault-free and fault-injected experiments.

Individual SA0, SA1, STR and STF configurations were detected. The simultaneous multi-fault experiment demonstrated detection of ten configured fault instances across eight distinct memory addresses, including multiple faulty bits within the same memory word.

The original four-pattern MBIST controller was preserved as the baseline.

This implementation establishes the March C- architecture and its selected fault-detection behavior as the foundation for subsequent low-power optimization.

## 10. Limitations

- Verification was performed using behavioral simulation.
- Fault coverage was evaluated using selected addresses and bit positions.
- STR and STF represent behavioral blocked transitions rather than physical timing delays.
- No FPGA board-level power measurement was performed.
- Synthesis-based area and timing evaluation remains separate from functional simulation.

---

**Tool:** Xilinx Vivado 2025.1

**HDL:** Verilog

**Memory configuration:** 256 × 8 SRAM