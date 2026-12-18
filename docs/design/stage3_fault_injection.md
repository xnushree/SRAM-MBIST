# Stage 3: SRAM Fault Injection and Detection

## 1. Overview

Stage 3 introduces fault injection and detection capabilities into the existing 256 × 8 SRAM MBIST architecture.

The objective is to evaluate whether the MBIST controller can identify faulty memory behaviour by comparing expected test patterns against data read from SRAM.

A configurable fault-injection model is introduced to simulate memory defects without modifying the original fault-free SRAM implementation.

The current implementation supports two fault types:

- Stuck-at-0 (SA0)
- Stuck-at-1 (SA1)

A fault-free control experiment is also conducted to verify normal MBIST operation when fault injection is disabled.

## 2. Architecture

The Stage 3 verification architecture consists of three primary modules:

| Module | Description |
|---|---|
| `mbist_controller.v` | Controls SRAM testing using four patterns: 00, FF, AA and 55. |
| `sram_256x8.v` | Original fault-free SRAM model. |
| `sram_256x8_fault.v` | Configurable SRAM model supporting SA0 and SA1 fault injection. |

The fault-injection model is maintained separately from the original SRAM model to preserve the baseline implementation.

### 2.1 Configurable Fault Model

The fault-injection model supports the following parameters:

| Parameter | Description |
|---|---|
| `FAULT_ENABLE` | Enables or disables fault injection. |
| `FAULT_ADDR` | Selects the memory address containing the fault. |
| `FAULT_BIT` | Selects the faulty data bit. |
| `FAULT_TYPE` | Selects the injected fault type. |

The supported fault types are:

| `FAULT_TYPE` | Fault model | Behaviour |
|---|---|---|
| 0 | Stuck-at-0 (SA0) | Forces the selected bit to 0 during writes. |
| 1 | Stuck-at-1 (SA1) | Forces the selected bit to 1 during writes. |

The implemented model modifies the stored data when a write operation targets the configured faulty address.

For the experiments conducted in this stage, the fault address is 42 and the faulty bit is bit 0.

### 2.2 Stuck-at-0 Fault Model

A stuck-at-0 fault forces the selected memory bit to logic 0 during writes, regardless of the value being written.

For the SA0 experiment:

| Parameter | Value |
|---|---|
| Fault type | Stuck-at-0 |
| Fault address | 42 |
| Fault bit | 0 |
| Fault enable | 1 |

When the controller writes `FF` to the selected address, the faulty memory location stores `FE`.

The subsequent read operation returns `FE` instead of the expected `FF`, allowing the MBIST controller to detect the mismatch.

### 2.3 Stuck-at-1 Fault Model

A stuck-at-1 fault forces the selected memory bit to logic 1 during writes, regardless of the value being written.

For the SA1 experiment:

| Parameter | Value |
|---|---|
| Fault type | Stuck-at-1 |
| Fault address | 42 |
| Fault bit | 0 |
| Fault enable | 1 |

When the controller writes `00` to the selected address, the faulty memory location stores `01`.

The subsequent read operation returns `01` instead of the expected `00`, allowing the MBIST controller to detect the mismatch.

## 3. Experimental Methodology

Three experiments were conducted to evaluate the MBIST fault-detection mechanism.

### 3.1 Experiment 1: Stuck-at-0 Fault Detection

**Objective:** Verify that the MBIST controller detects an injected SA0 fault.

Configuration:

- SRAM capacity: 256 × 8.
- Fault injection enabled.
- Fault address: 42.
- Fault bit: 0.
- Fault type: SA0.
- Test patterns: 00, FF, AA and 55.

Observed behaviour:

| Parameter | Observed value |
|---|---:|
| Fault address | 42 |
| Fault bit | 0 |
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
- Fault injection disabled using `FAULT_ENABLE = 0`.
- Test patterns: 00, FF, AA and 55.

The experiment used the configurable `sram_256x8_fault` model with fault injection disabled.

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

All 256 memory locations were verified to contain the final expected pattern, `55`.

No false-positive failure was observed in this control experiment.

### 3.3 Experiment 3: Stuck-at-1 Fault Detection

**Objective:** Verify that the MBIST controller detects an injected SA1 fault.

Configuration:

- SRAM capacity: 256 × 8.
- Fault injection enabled.
- Fault address: 42.
- Fault bit: 0.
- Fault type: SA1.
- Test patterns: 00, FF, AA and 55.

Observed behaviour:

| Parameter | Observed value |
|---|---:|
| Fault address | 42 |
| Fault bit | 0 |
| Expected data | 00 |
| Actual data | 01 |
| Total writes | 43 |
| Total reads | 43 |
| Test cycles | 172 |
| Simulation completion time | 1,776 ns |
| MBIST status | FAIL |
| Testbench verification | PASS |

The MBIST controller correctly detected the mismatch between the expected value `00` and the actual read value `01`.

The controller entered its FAIL state, and the testbench reported PASS because the injected SA1 fault was successfully detected.

The simulation terminated after fault detection rather than completing the entire memory test.

## 4. Experimental Results Summary

The following table consolidates the numerical results obtained from the three behavioral simulation experiments.

| Metric | SA0 | Fault-free | SA1 |
|---|---:|---:|---:|
| Fault injection | Enabled | Disabled | Enabled |
| Fault address | 42 | N/A | 42 |
| Fault bit | 0 | N/A | 0 |
| Expected data at mismatch | FF | N/A | 00 |
| Actual data at mismatch | FE | N/A | 01 |
| Total writes | 299 | 1,024 | 43 |
| Total reads | 299 | 1,024 | 43 |
| Test cycles | 1,197 | 4,101 | 172 |
| Simulation completion time | Not recorded | 41,066 ns | 1,776 ns |
| Final MBIST status | FAIL | DONE | FAIL |
| Testbench result | PASS | PASS | PASS |

### 4.1 Results Interpretation

The experimental results demonstrate that:

1. The MBIST controller successfully detects the tested SA0 fault.
2. The MBIST controller successfully detects the tested SA1 fault.
3. The controller completes the fault-free control experiment without reporting a failure.
4. The testbench distinguishes between successful fault detection and normal fault-free completion.

The SA0 and SA1 experiments demonstrate detection of two opposite stuck-at fault behaviours at the same memory location and data bit.

These experiments establish initial behavioral verification of the fault-detection mechanism. They do not represent complete SRAM fault coverage.

## 5. Verification Evidence

The following simulation evidence is maintained in the GitHub repository.

### 5.1 SA0 Fault Injection Experiment

- **Testbench verification PASS screenshot:** `results/test_pass/SA0_fault_tests_pass.png`
- **Waveform screenshot:** `results/waveform/SA0-fault-tb-waveform.png`
- **Waveform configuration:** `results/waveform_configuration/tb_mbist_fault_SA0_behav.wcfg`

### 5.2 Fault-Free Control Experiment

- **Simulation PASS screenshot:** `results/test_pass/fault_free_tests_pass.png`
- **Waveform screenshot:** `results/waveform/fault-free-tb-waveform.png`
- **Waveform configuration:** `results/waveform_configuration/tb_mbist_fault_free_behav.wcfg`

### 5.3 SA1 Fault Injection Experiment

- **Testbench verification PASS screenshot:** `results/test_pass/SA1_fault_tests_pass.png`
- **Waveform screenshot:** `results/waveform/SA1-fault-tb-waveform.png`
- **Waveform configuration:** `results/waveform_configuration/tb_mbist_fault_SA1_behav.wcfg`

The Tcl Console screenshots provide numerical simulation results, while the waveform screenshots provide visual evidence of the corresponding signal behaviour.

The `.wcfg` files preserve the waveform configurations used in Vivado 2025.1 for reproducibility.

## 6. Current Limitations

The current implementation provides initial behavioral verification of SA0 and SA1 fault detection.

However, the following limitations remain:

- Only selected stuck-at fault configurations have been experimentally evaluated.
- The current fault model modifies stored data during write operations; it does not implement a comprehensive physical SRAM defect model.
- Transition fault detection has not yet been implemented.
- Coupling fault detection has not yet been implemented.
- Address-decoder fault detection has not yet been implemented.
- Comprehensive automated fault coverage evaluation has not yet been performed.
- Fault diagnosis and classification have not yet been implemented.
- Redundancy repair using spare rows has not yet been implemented.

The results must not be interpreted as complete SRAM fault coverage.

## 7. Next Development Objectives

The next development milestone will extend the fault-injection framework to support additional SRAM fault models.

The planned objectives include:

- Transition fault modelling and detection.
- Coupling fault modelling and detection.
- Address-decoder fault modelling and detection.
- Automated fault evaluation.
- Fault coverage calculation.
- False-positive and false-negative evaluation.
- Detection latency measurement.
- Fault diagnosis and classification.
- Redundancy repair using spare rows.

The resulting measurements will provide the foundation for evaluating the effectiveness and scalability of the proposed SRAM MBIST architecture.

---

**Stage 3 progress:** SA0 fault injection, SA1 fault injection and fault-free control experiments successfully verified using behavioral simulation in Xilinx Vivado 2025.1.

**Note:** All numerical results in this document are based on recorded behavioral simulation outputs. No synthesis-based area, timing or power improvements are claimed at this stage.