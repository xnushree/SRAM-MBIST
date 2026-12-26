::: {align="center"}
# Design and Verification of an Advanced SRAM MBIST Architecture

### Verilog-2001 \| Xilinx Vivado 2025.1 \| March C- \| Low-Power Test \| Fault Modelling

[![HDL](https://img.shields.io/badge/HDL-Verilog--2001-%20blue?style=for-the-badge)](https://standards.ieee.org/ieee/1364/)
[![Tool](https://img.shields.io/badge/Simulation-Vivado%202025.1-red?style=for-the-badge)](https://www.amd.com/en/products/software/adaptive-socs-and-fpgas/vivado.html)
[![Memory](https://img.shields.io/badge/Memory-256%20x%208-informational?style=for-the-badge)](#memory-under-test)
[![Project](https://img.shields.io/badge/Project-RTL%20Design%20%26%20Verification-success?style=for-the-badge)](#project-overview)

**A modular SRAM Memory Built-In Self-Test (MBIST) design implementing
programmable test development, March C- testing, behavioural fault
injection, and low-power data-bus activity reduction.**
:::

------------------------------------------------------------------------

## Project overview

This repository contains the design and verification work for an
advanced SRAM Memory Built-In Self-Test (MBIST) architecture written in
**Verilog-2001**. The project develops an SRAM test system in stages:
beginning with memory design and functional verification, then
introducing MBIST control, fault modelling, March C- testing, and
low-power optimization.

The implementation targets a **256-word × 8-bit SRAM** and uses a
controller-driven test sequence to write and read memory locations,
compare observed data against expected values, and report test status.

A key part of the project is a separate low-power March C- controller.
It applies data isolation and configurable periodic unmasking while
retaining the existing March C- state-machine sequence. Switching
activity is measured at selected RTL interfaces to compare the baseline
and optimized implementations.

> **Project status:** Stages 1--5 are complete. Stage 6 (fault diagnosis
> and logging) is the current development stage. Redundancy
> analysis/repair and final comparative evaluation are planned.

## At a glance

  Area                  Current implementation
  --------------------- -------------------------------------------------
  Memory under test     256 words × 8 bits
  Address width         8 bits
  Data width            8 bits
  HDL                   Verilog-2001
  Simulation            Xilinx Vivado 2025.1
  Test algorithm        March C-
  March controller      17-state FSM
  Fault models          SA0, SA1, STR, STF
  Fault verification    Individual and configured multi-fault scenarios
  Low-power technique   Data isolation with periodic unmasking
  Activity evaluation   Sampled RTL interface bit transitions
  Version control       Git / GitHub

## Highlights

-   **Modular RTL development:** the original March C- controller and
    the low-power controller are maintained as separate implementations.
-   **March C- memory testing:** six-element March sequence with
    ascending and descending address traversals.
-   **Behavioural fault injection:** configurable stuck-at and
    blocked-transition fault models.
-   **Low-power data isolation:** an internal `din_hold` register keeps
    March write data stable when it is not required to change.
-   **Periodic unmasking:** configurable temporary release windows
    restore activity on the external data input during eligible
    non-write cycles.
-   **Quantitative activity comparison:** baseline and optimized designs
    are evaluated using bit-transition counts on selected RTL interface
    signals.
-   **Reproducible verification structure:** RTL, testbenches, fault
    models, simulation logs, waveform exports, screenshots, and waveform
    configurations have dedicated locations.

## Architecture

The project uses a controller-based test architecture. The MBIST
controller drives the SRAM address, read enable, write enable, and input
data signals. During read/compare portions of the March sequence, the
controller evaluates the SRAM output against the expected pattern and
updates its test status.

The low-power implementation preserves the March C- controller sequence
while adding data isolation and periodic unmasking around the data input
interface.

``` mermaid
flowchart TB
    START([Test start]) --> CTRL[March C- MBIST controller]
    CTRL --> ADDR[Address bus]
    CTRL --> CTRL_SIG[Read / write control]
    CTRL --> DATA[Data input path]
    ADDR --> SRAM[256 x 8 SRAM under test]
    CTRL_SIG --> SRAM
    DATA --> SRAM
    SRAM --> DOUT[SRAM data output]
    DOUT --> COMP[Expected-data comparison]
    COMP --> STATUS[PASS / FAIL and error count]
    FAULT[Behavioural fault models] -. injected behaviour .-> SRAM
    LP[Low-power data isolation<br/>and periodic unmasking] -. controls data input path .-> DATA
```

### Main RTL components

  ------------------------------------------------------------------------
  File                                    Responsibility
  --------------------------------------- --------------------------------
  `rtl/sram_256x8.v`                      SRAM model used as the memory
                                          under test

  `rtl/mbist_controller.v`                Basic MBIST controller

  `rtl/mbist_march_c_minus.v`             Original March C- controller

  `rtl/mbist_march_c_minus_low_power.v`   Low-power March C- controller
                                          with data isolation, periodic
                                          unmasking, and activity counters
  ------------------------------------------------------------------------

### March C- algorithm

The March C- sequence implemented by the controller is:

  Element   Operation   Address direction
  --------- ----------- -------------------
  M0        `w0`        Up
  M1        `r0, w1`    Up
  M2        `r1, w0`    Up
  M3        `r0, w1`    Down
  M4        `r1, w0`    Down
  M5        `r0`        Up

Symbolically:

``` text
⇕(w0)
↑(r0,w1)
↑(r1,w0)
↓(r0,w1)
↓(r1,w0)
⇕(r0)
```

The implemented controller uses a 17-state FSM, including separate READ
and COMPARE states for the read/compare portions. The original March
sequence and FSM are retained in the low-power implementation.

## Fault modelling and verification

Behavioural fault models are used to evaluate whether the MBIST
implementation detects selected memory faults.

  Fault model   Behaviour represented
  ------------- ------------------------------------------------------
  SA0           A selected memory bit is stuck at logic 0
  SA1           A selected memory bit is stuck at logic 1
  STR           Behavioural slow-to-rise / blocked 0-to-1 transition
  STF           Behavioural slow-to-fall / blocked 1-to-0 transition

**Model limitation:** STR and STF are behavioural blocked-transition
models. They are not physical delay or timing-accurate fault
simulations.

### Multi-fault configuration

The consolidated model in
`verification/fault_models/sram_256x8_multi_fault.v` contains **10
configured fault instances across 8 addresses**:

    Address Configured fault(s)
  --------- ------------------------------
         42 Bit 0 --- SA0
        128 Bit 0 --- SA1
        173 Bit 0 --- STR
        224 Bit 0 --- STF
        100 Bit 0 --- SA0; bit 1 --- SA1
         50 Bit 0 --- SA0
        150 Bit 0 --- SA0
        200 Bit 2 --- STF; bit 5 --- STF

The consolidated low-power fault testbench is:

`verification/testbenches/tb_mbist_march_c_minus_low_power_fault.v`

The configured fault scenarios have been exercised by simulation. The
results below describe this configured set; they do **not** establish
exhaustive coverage of every possible SRAM fault.

## Low-power optimization

### Data isolation

The low-power controller introduces an internal `din_hold` register.
March write data is prepared during the compare states and retained
between required data updates. The externally visible `din` bus is
isolated from unnecessary changes during non-write periods.

### Periodic unmasking

The controller also supports configurable periodic release windows:

``` verilog
parameter UNMASK_INTERVAL = 16;
parameter UNMASK_DURATION = 1;
```

The release is scheduled by an interval counter and deferred until an
eligible READ period. Since the FSM advances from READ to COMPARE on the
same clock edge, the release is visible during the corresponding
non-write compare cycle. The output mux prevents the release from
changing SRAM write data, and `din_hold` remains intact.

Periodic unmasking is an activity-restoration mechanism. It does not add
a March operation or claim additional fault coverage.

### Switching activity methodology

The low-power controller monitors bit transitions on selected RTL
interface signals:

-   Address (`addr`)
-   Input data (`din`)
-   Output data (`dout`)
-   Write enable (`we`)
-   Read enable (`re`)

The counters include:

-   `addr_transition_count`
-   `din_transition_count`
-   `dout_transition_count`
-   `we_transition_count`
-   `re_transition_count`
-   `total_transition_count`

Output-data transitions are counted with read-cycle validity tracking.
The measurements represent **sampled RTL interface transitions**, not
direct FPGA/ASIC power, energy, or silicon measurements.

## Measured results

### Fault-free activity comparison

The following results were recorded for the original March C- baseline
and the final low-power implementation with periodic unmasking.

  Metric                            Original baseline   Final low-power
  ------------------------------- ------------------- -----------------
  Reads                                         1,280             1,280
  Writes                                        1,280             1,280
  Total memory operations                       2,560             2,560
  Address transitions                           3,036             3,036
  DIN transitions                               8,192             1,376
  DOUT transitions                                 32                32
  WE transitions                                2,050             2,050
  RE transitions                                2,560             2,560
  **Total sampled transitions**            **15,870**         **9,054**
  Error count                                     ---                 0
  DONE                                            ---                 1
  FAIL                                            ---                 0

```{=html}
<details>
```
```{=html}
<summary>
```
`<strong>`{=html}Intermediate result: continuous data
isolation`</strong>`{=html}

```{=html}
</summary>
```
Before periodic unmasking was introduced, continuous data isolation
produced:

  Metric                                  Continuous isolation
  ------------------------------------- ----------------------
  Address transitions                                    3,036
  DIN transitions                                           32
  DOUT transitions                                          32
  WE transitions                                         2,050
  RE transitions                                         2,560
  **Total sampled transitions**                      **7,710**
  Reduction against original baseline               **51.42%**

Periodic unmasking increases DIN activity relative to continuous
isolation while retaining a reduction against the original baseline.

```{=html}
</details>
```
### Fault-injected multi-fault verification

The final periodic-unmasking controller was also exercised with the
consolidated configured fault model.

  Metric                                                         Observed result
  ------------------------------------- ----------------------------------------
  Reads                                                                    1,280
  Writes                                                                   1,280
  Total operations                                                         2,560
  Configured fault instances                                                  10
  Detected configured fault instances                                         10
  Faulty addresses                                                             8
  Fault-detection vector                            `10'b1111111111` (`10'h3FF`)
  Mismatch count                                                              20
  Controller error count                                                      20
  First failing address                                                      100
  DONE                                                                         1
  FAIL                                    1 (expected for fault-injected memory)
  Testbench result                                                          PASS

The fault-injected activity measurement was 9,106 total sampled
transitions. Its DOUT transition count was 84, compared with 32 in the
fault-free run, because the injected faults changed observed output
activity.

### Reduction calculation

For the final periodic-unmasking implementation:

\[ `\text{Reduction}`{=tex} =
`\frac{15870-9054}{15870}`{=tex}`\times100`{=tex} \]

\[ `\boxed{42.94\%}`{=tex} \]

This is a reduction in the project's measured, sampled RTL interface bit
transitions. It should not be interpreted as a 42.94% reduction in
physical power consumption.

## Verification inventory

The repository includes testbenches for the SRAM, basic MBIST,
individual fault scenarios, March C-, low-power March C-, and
switching-activity baseline.

  ---------------------------------------------------------------------------
  Testbench                                    Purpose
  -------------------------------------------- ------------------------------
  `tb_sram.v`                                  SRAM functional verification

  `tb_mbist.v`                                 Basic MBIST verification

  `tb_mbist_fault.v`                           Fault-injected MBIST
                                               verification

  `tb_mbist_fault_free.v`                      Fault-free MBIST verification

  `tb_mbist_fault_SA0.v`                       SA0 scenario

  `tb_mbist_fault_SA1.v`                       SA1 scenario

  `tb_mbist_fault_STR.v`                       STR scenario

  `tb_mbist_fault_STF.v`                       STF scenario

  `tb_mbist_march_c_minus.v`                   March C- verification

  `tb_mbist_march_c_minus_low_power.v`         Low-power fault-free
                                               verification and activity
                                               measurement

  `tb_mbist_march_c_minus_low_power_fault.v`   Low-power consolidated
                                               multi-fault verification

  `tb_mbist_march_c_minus_multi_fault.v`       March C- multi-fault
                                               verification

  `tb_mbist_march_c_minus_SA0.v`               March C- SA0 scenario

  `tb_mbist_march_c_minus_SA1.v`               March C- SA1 scenario

  `tb_mbist_march_c_minus_STR.v`               March C- STR scenario

  `tb_mbist_march_c_minus_STF.v`               March C- STF scenario

  `tb_mbist_switching_baseline.v`              Original March C- switching
                                               baseline
  ---------------------------------------------------------------------------

The testbench inventory reflects the repository's verification assets;
individual test outcomes should be taken from their recorded simulation
logs and evidence.

## Repository structure

``` text
SRAM-MBIST/
│
├── docs/
│   ├── architecture/
│   └── design/
│       ├── fault_injection_documentation.md
│       ├── low_power_mbist_documentation.md
│       └── march_c_minus_documentation.md
│
├── results/
│   ├── test_pass/
│   ├── waveform/
│   └── waveform_configuration/
│
├── rtl/
│   ├── mbist_controller.v
│   ├── mbist_march_c_minus.v
│   ├── mbist_march_c_minus_low_power.v
│   └── sram_256x8.v
│
├── simulation/
│   ├── logs/
│   └── waveforms/
│
├── verification/
│   ├── fault_models/
│   │   ├── sram_256x8_fault.v
│   │   └── sram_256x8_multi_fault.v
│   │
│   └── testbenches/
│       └── [MBIST and SRAM testbenches]
│
├── .gitignore
└── README.md
```

## Simulation and reproduction

The project is developed and simulated using **Xilinx Vivado 2025.1**.

A typical simulation workflow is:

1.  Open Vivado and create or open the project containing the repository
    RTL.
2.  Add the required RTL files from `rtl/`.
3.  Add the selected fault model, if the test scenario requires one.
4.  Add the corresponding testbench from `verification/testbenches/`.
5.  Set the intended testbench as the simulation top module.
6.  Run **Run Behavioral Simulation**.
7.  Inspect the console output and waveform signals.
8.  Save simulation logs, exported waveform data, screenshots, and
    `.wcfg` configurations in their designated repository folders.

For a fault-free low-power run, use `tb_mbist_march_c_minus_low_power.v`
with the SRAM and low-power controller.

For the consolidated configured multi-fault run, use
`tb_mbist_march_c_minus_low_power_fault.v` with the corresponding
multi-fault memory model and controller.

> Exact source dependencies should be checked against each testbench's
> module instantiations before running a simulation.

## Project roadmap

  Stage   Scope                                               Status
  ------- --------------------------------------------------- -------------
  1       SRAM design and functional verification             Complete
  2       Basic four-pattern MBIST implementation             Complete
  3       Fault modelling and detection                       Complete
  4       March C- implementation and verification            Complete
  5       Low-power MBIST optimization                        Complete
  6       Fault diagnosis and logging                         In progress
  7       Redundancy analysis and repair                      Planned
  8       Final comparison, verification, and documentation   Planned

### Current development: Stage 6

The next development objective is to extend the existing low-power
controller with structured mismatch diagnostics. Candidate diagnostic
information includes:

-   First failing address
-   Expected data
-   Observed data
-   Error bit mask
-   Failed comparison count
-   Diagnostic validity and completion status

The design will reuse existing fault-monitoring signals where
appropriate and preserve the March C- FSM, low-power isolation, and
periodic-unmasking behaviour.

**Important distinction:** mismatch logging records what the MBIST
controller observes. It does not, by itself, prove the underlying
physical fault mechanism. Exact classification of SA0, SA1, STR, or STF
requires additional evidence and diagnostic reasoning.

## Design constraints and interpretation

-   RTL and testbenches are maintained in **Verilog-2001**;
    SystemVerilog-only constructs are not part of the project.
-   The memory under test is a behavioural 256 × 8 SRAM model.
-   STR/STF are behavioural blocked-transition fault models, not
    physical timing simulations.
-   Switching activity is estimated from sampled RTL interface
    transitions.
-   Simulation results demonstrate the configured test scenarios, not
    exhaustive fault coverage.
-   Fault-injected `FAIL=1` is the expected controller response when
    mismatches are detected; the testbench can still pass when that
    response matches expectations.

## Documentation and evidence

Design documentation is maintained in `docs/design/`. Architecture-level
diagrams belong in `docs/architecture/`.

Simulation and verification artefacts have separate locations:

  Artefact                         Repository location
  -------------------------------- -----------------------------------
  Console/test screenshots         `results/test_pass/`
  Waveform screenshots             `results/waveform/`
  Vivado waveform configurations   `results/waveform_configuration/`
  Simulation log files             `simulation/logs/`
  Exported waveform data           `simulation/waveforms/`

These folders are intentionally separated so that screenshots, waveform
configuration files, exported waveform data, and textual simulation logs
are not mixed together.

## Future demonstration media

Visual evidence can make the repository substantially more engaging. Add
real, repository-hosted GIFs once they have been exported and checked:

-   **MBIST overview:** controller-to-SRAM test flow and March sequence.
-   **March C- waveform:** address, read/write controls, data, and FSM
    progression.
-   **Low-power comparison:** baseline versus data-isolated `din`
    activity.
-   **Periodic unmasking:** `unmask_active`, `din_hold`, `din`, and `we`
    around a release window.
-   **Fault detection:** a representative fault-injected comparison and
    the resulting status.

Suggested media directory (create only when the media files are ready):

``` text
docs/
└── media/
    ├── mbist_architecture.gif
    ├── march_c_minus_waveform.gif
    ├── low_power_comparison.gif
    ├── periodic_unmasking.gif
    └── fault_detection.gif
```

Example Markdown embed to enable after adding a verified GIF:

``` markdown
![Periodic data unmasking waveform](docs/media/periodic_unmasking.gif)
```

Use short, readable loops and crop waveforms to the relevant signals.
Keep the original screenshots and `.wcfg` files as supporting evidence;
GIFs should be demonstrations, not replacements for the underlying
verification artefacts.

## About

This project is an ongoing RTL design and verification exercise focused
on memory test architecture, behavioural fault modelling, low-power test
optimization, and structured verification.

The emphasis is on preserving a clear design progression, separating
baseline and optimized implementations, measuring results with explicit
methodology, and documenting the limitations of simulation-based
conclusions.

------------------------------------------------------------------------

::: {align="center"}
**SRAM-MBIST --- Design • Test • Diagnose • Optimize**

*Verilog-2001 \| Vivado 2025.1 \| March C- \| Low-Power MBIST*
:::
