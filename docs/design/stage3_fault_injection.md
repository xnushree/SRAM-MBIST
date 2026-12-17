# Stage 3: SRAM Fault Injection and Detection

## 1. Overview

Stage 3 introduces fault injection and detection capabilities into the existing 256 × 8 SRAM MBIST architecture.

The objective is to evaluate whether the MBIST controller can identify faulty memory behaviour by comparing the expected test patterns against the data read from SRAM.

A configurable fault-injection model is introduced to simulate memory defects without modifying the original fault-free SRAM implementation.

The initial implementation focuses on a Stuck-at-0 (SA0) fault.

## 2. Architecture

The Stage 3 verification architecture consists of three primary modules:

| Module | Description |
|---|---|
| `mbist_controller.v` | Controls SRAM testing using four patterns: 00, FF, AA and 55. |
| `sram_256x8.v` | Original fault-free SRAM model. |
| `sram_256x8_fault.v` | Configurable SRAM model supporting fault injection. |

The fault-injection model is maintained separately from the original SRAM model to preserve the baseline implementation.

### 2.1 Stuck-at-0 Fault Model

A stuck-at-0 fault forces a selected memory bit to remain at logic 0, regardless of the value being written.

The implemented model supports configurable parameters:

- `FAULT_ENABLE`: Enables or disables fault injection.
- `FAULT_ADDR`: Selects the memory address containing the fault.
- `FAULT_BIT`: Selects the faulty data bit.

For the initial experiment:

| Parameter | Value |
|---|---|
| Fault type | Stuck-at-0 |
| Fault address | 42 |
| Fault bit | 0 |
| Fault enable | 1 |

When the controller writes `FF` to the selected address, the faulty memory location stores `FE`.

Consequently, the MBIST controller detects a mismatch between the expected and actual data.

## 3. Experimental Methodology

Two experiments were conducted to verify the fault-detection mechanism.

### 3.1 Experiment 1: Stuck-at-0 Fault Detection

**Objective:** Verify that the MBIST controller detects an injected SA0 fault.

Configuration:

- SRAM capacity: 256 × 8.
- Fault injection enabled.
- Fault address: 42.
- Fault bit: 0.
- Test patterns: 00, FF, AA and 55.

Observed behaviour:

| Parameter | Observed value |
|---|---|
| Fault address | 42 |
| Expected data | FF |
| Actual data | FE |
| Total writes | 299 |
| Total reads | 299 |
| Test cycles | 1,197 |
| MBIST status | FAIL |
| Testbench verification | PASS |

The MBIST controller correctly detected the mismatch and entered its FAIL state.

The testbench reported PASS because the expected fault-detection behaviour occurred.

### 3.2 Experiment 2: Fault-Free SRAM Control

**Objective:** Verify that the MBIST controller completes testing successfully when fault injection is disabled.

Configuration:

- SRAM capacity: 256 × 8.
- Fault injection disabled.
- Test patterns: 00, FF, AA and 55.

Observed results:

| Parameter | Measured value |
|---|---:|
| Total writes | 1,024 |
| Total reads | 1,024 |
| Test cycles | 4,101 |
| Simulation completion time | 41,066 ns |
| Verified memory locations | 256 |
| Final memory contents | 55 |
| MBIST `done` | 1 |
| MBIST `fail` | 0 |
| Testbench result | PASS |

All 256 memory locations were verified to contain the final expected pattern, 55.

No false-positive failure was observed in this control experiment.

## 4. Experimental Results Summary

| Metric | SA0 experiment | Fault-free experiment |
|---|---:|---:|
| Fault injection | Enabled | Disabled |
| Writes | 299 | 1,024 |
| Reads | 299 | 1,024 |
| Test cycles | 1,197 | 4,101 |
| Final MBIST status | FAIL | DONE |
| Testbench result | PASS | PASS |

The two experiments demonstrate that the implemented MBIST controller can detect the tested stuck-at fault and complete testing successfully in the fault-free configuration.


## 5. Verification Evidence

The following simulation evidence is maintained in the repository.

### 5.1 Fault Injection Experiment

- **Testbench verification PASS screenshot (expected MBIST failure detected):** `results/test_pass/fault_tests_pass.png`
- **Waveform screenshot:** `results/waveform/fault-tb-waveform.png`
- **Waveform configuration:** `results/waveform_configuration/tb_mbist_fault_behav.wcfg`

### 5.2 Fault-Free Control Experiment

- **Simulation PASS screenshot:** `results/test_pass/fault_free_tests_pass.png`
- **Waveform screenshot:** `results/waveform/fault-free-tb-waveform.png`
- **Waveform configuration:** `results/waveform_configuration/tb_mbist_fault_free_behav.wcfg`

The Tcl Console screenshots provide numerical simulation results, while the waveform screenshots provide visual evidence of the corresponding signal behaviour.

The `.wcfg` files preserve the waveform configurations used in Vivado 2025.1 for reproducibility.

## 6. Current Limitations

The current implementation verifies one specific stuck-at-0 fault configuration.

The results must not be interpreted as complete SRAM fault coverage.

The following capabilities remain to be implemented and evaluated:

- Stuck-at-1 fault detection.
- Transition fault detection.
- Coupling fault detection.
- Address-decoder fault detection.
- Automated fault coverage evaluation.
- Fault diagnosis and classification.
- Redundancy repair using spare rows.

## 7. Next Development Objectives

The next development milestone will introduce a reusable fault-evaluation framework.

The objective is to evaluate multiple injected faults automatically and calculate:

- Total injected faults.
- Total detected faults.
- Fault coverage percentage.
- False-positive and false-negative counts.
- Detection latency in clock cycles.
- Coverage by fault category.

The resulting measurements will provide the foundation for evaluating the effectiveness of the proposed SRAM MBIST architecture.

---

**Stage 3 progress:** Initial SA0 fault injection and fault-free control experiments successfully verified in Xilinx Vivado 2025.1.

**Note:** All numerical results in this document are based on the recorded behavioral simulation outputs. No synthesis-based area or power improvements are claimed at this stage.