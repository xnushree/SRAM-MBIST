# SRAM MBIST — Design and Verification of an Advanced SRAM MBIST Architecture

A Verilog-2001 implementation and simulation study of a **256 × 8 SRAM Memory Built-In Self-Test (MBIST)** architecture. The project covers SRAM functional verification, MBIST control, March C- testing, behavioural fault injection, low-power test-data isolation with periodic unmasking, fault diagnosis and spare-word repair.

The design is being developed and verified in **Xilinx Vivado 2025.1**. The original March C- controller is retained as a reference implementation, while the low-power controller is maintained separately so that its behaviour and switching activity can be compared against the baseline.

All eight stages are implemented. Stages 6–8 (diagnosis, repair and final comparison) are verified with Icarus Verilog and Yosys on GitHub Actions, not yet in Vivado.

## Project layout

The repository is split by design responsibility rather than by simulation stage.

| Part | Location | Contents |
|---|---|---|
| **RTL** | [`rtl/`](rtl/) | SRAM model, basic MBIST controller, original March C- controller, and low-power March C- controller. |
| **Verification** | [`verification/`](verification/) | Testbenches and behavioural SRAM fault models. |
| **Simulation** | [`simulation/`](simulation/) | Simulation logs and exported waveform data. |
| **Results** | [`results/`](results/) | Test-pass screenshots, waveform screenshots, and Vivado waveform configurations. |
| **Documentation** | [`docs/`](docs/) | Design notes, algorithm documentation, fault-injection documentation, and architecture material. |

The main design documentation currently includes:

- [`docs/design/march_c_minus_documentation.md`](docs/design/march_c_minus_documentation.md)
- [`docs/design/fault_injection_documentation.md`](docs/design/fault_injection_documentation.md)
- [`docs/design/low_power_mbist_documentation.md`](docs/design/low_power_mbist_documentation.md)
- [`docs/design/diagnosis_repair_documentation.md`](docs/design/diagnosis_repair_documentation.md)

## Memory and test architecture

The memory under test is a behavioural **256-word × 8-bit SRAM**. It has an 8-bit address and an 8-bit data interface. The MBIST controller drives the address, write enable, read enable and input data signals. During read/compare operations, the controller checks the SRAM output against the expected pattern and updates its status.

The main RTL files are:

| File | Purpose |
|---|---|
| [`rtl/sram_256x8.v`](rtl/sram_256x8.v) | Behavioural SRAM model. |
| [`rtl/mbist_controller.v`](rtl/mbist_controller.v) | Basic MBIST controller. |
| [`rtl/mbist_march_c_minus.v`](rtl/mbist_march_c_minus.v) | Original March C- controller. |
| [`rtl/mbist_march_c_minus_low_power.v`](rtl/mbist_march_c_minus_low_power.v) | March C- controller with data isolation, periodic unmasking and RTL activity counters. |
| [`rtl/mbist_fault_log.v`](rtl/mbist_fault_log.v) | Fault diagnosis log and redundancy analysis. |
| [`rtl/mbist_spare_repair.v`](rtl/mbist_spare_repair.v) | Spare words and address remapping. |
| [`rtl/mbist_bisr_top.v`](rtl/mbist_bisr_top.v) | Test, repair and retest top level. |

The overall signal path is:

```mermaid
flowchart LR
    START([start]) --> CTRL[MBIST controller]
    CTRL -->|addr, WE, RE, DIN| SRAM[256 x 8 SRAM]
    SRAM -->|DOUT| COMP[Expected-data comparison]
    COMP --> STATUS[DONE / FAIL / error count]
    FAULT[Behavioural fault model] -. fault injection in simulation .-> SRAM
    LP[Data isolation and periodic unmasking] -. controls DIN path .-> CTRL
```

## March C- controller

The March C- controller uses a 17-state FSM. The read and compare portions are separated into individual states, allowing the SRAM output to be checked after a read operation. The implemented sequence is:

| Element | Operation | Address order |
|---|---|---|
| M0 | `w0` | Ascending |
| M1 | `r0, w1` | Ascending |
| M2 | `r1, w0` | Ascending |
| M3 | `r0, w1` | Descending |
| M4 | `r1, w0` | Descending |
| M5 | `r0` | Ascending |

In compact March notation:

```text
⇕(w0)
↑(r0,w1)
↑(r1,w0)
↓(r0,w1)
↓(r1,w0)
⇕(r0)
```

The controller's state progression is represented below. READ and COMPARE are separate in the RTL; the WRITE state follows the comparison where the March element requires a write.

```mermaid
flowchart TD
    IDLE --> M0[M0: write 0, ascending]
    M0 --> M1R[M1: read 0]
    M1R --> M1C[M1: compare]
    M1C --> M1W[M1: write 1]
    M1W --> M2R[M2: read 1]
    M2R --> M2C[M2: compare]
    M2C --> M2W[M2: write 0]
    M2W --> M3R[M3: read 0, descending]
    M3R --> M3C[M3: compare]
    M3C --> M3W[M3: write 1]
    M3W --> M4R[M4: read 1]
    M4R --> M4C[M4: compare]
    M4C --> M4W[M4: write 0]
    M4W --> M5R[M5: read 0, ascending]
    M5R --> M5C[M5: compare]
    M5C --> FIN[FINISHED]
```

![March C- address sequence animation](docs/media/march_c_minus_sequence.gif)

This is an illustrative view of the six March elements on 16 one-bit words, including how a stuck-at-0 cell is caught. The controller RTL remains the source of truth for cycle-by-cycle state transitions.

## Fault modelling

Fault injection is implemented in separate behavioural memory models so that the MBIST controller can be tested against faulty memory behaviour without changing the controller itself.

The current fault models are:

| Fault | Behaviour represented |
|---|---|
| **SA0** | A selected memory bit reads as stuck at logic 0. |
| **SA1** | A selected memory bit reads as stuck at logic 1. |
| **STR** | A selected 0-to-1 transition is blocked by the behavioural model. |
| **STF** | A selected 1-to-0 transition is blocked by the behavioural model. |

STR and STF are **behavioural blocked-transition models**. They are not physical delay models and do not represent timing-accurate silicon behaviour.

The individual and consolidated models are stored in:

- [`verification/fault_models/sram_256x8_fault.v`](verification/fault_models/sram_256x8_fault.v)
- [`verification/fault_models/sram_256x8_multi_fault.v`](verification/fault_models/sram_256x8_multi_fault.v)

### Consolidated multi-fault configuration

The consolidated model configures **10 fault instances across 8 addresses**:

| Address | Configured fault(s) |
|---:|---|
| 42 | Bit 0 — SA0 |
| 128 | Bit 0 — SA1 |
| 173 | Bit 0 — STR |
| 224 | Bit 0 — STF |
| 100 | Bit 0 — SA0 and bit 1 — SA1 |
| 50 | Bit 0 — SA0 |
| 150 | Bit 0 — SA0 |
| 200 | Bit 2 — STF and bit 5 — STF |

The comprehensive low-power fault testbench is [`verification/testbenches/tb_mbist_march_c_minus_low_power_fault.v`](verification/testbenches/tb_mbist_march_c_minus_low_power_fault.v).

The results in this README apply to these configured cases. They do not establish exhaustive detection of every possible SRAM fault.

## Low-power MBIST

The low-power implementation was added in Stage 5 as a separate controller:

[`rtl/mbist_march_c_minus_low_power.v`](rtl/mbist_march_c_minus_low_power.v)

The original [`rtl/mbist_march_c_minus.v`](rtl/mbist_march_c_minus.v) was retained. The low-power controller preserves the 17-state March C- FSM and the same test sequence.

### Data isolation

The low-power controller uses an internal `din_hold` register to retain the data value required by the March algorithm. The held value is prepared during compare states:

| State | `din_hold` value |
|---|---|
| M1_COMPARE | `8'hFF` |
| M2_COMPARE | `8'h00` |
| M3_COMPARE | `8'hFF` |
| M4_COMPARE | `8'h00` |

This reduces unnecessary changes on the external `din` bus between writes. The memory write data itself remains the March data required by the original algorithm.

### Periodic unmasking

Continuous isolation gave a larger transition reduction, but it also kept the external input bus at a nearly constant value. Periodic unmasking was added to introduce controlled activity-restoration windows without changing the March sequence or write data.

The parameters are:

```verilog
parameter UNMASK_INTERVAL = 16;
parameter UNMASK_DURATION = 1;
```

An interval counter schedules a release event. If the event is not eligible immediately, it remains pending until a READ state. The FSM advances from that READ state to its COMPARE state on the same clock edge, so the release is visible during a non-write compare cycle. The `din_hold` register is retained, and the output mux ensures that unmasking does not alter data during a write.

![Periodic data unmasking concept](docs/media/low_power_unmasking_concept.gif)

This GIF illustrates the intended relationship between the held data, release control and write enable. It is a conceptual timing illustration, not an exported Vivado waveform. The RTL and simulation waveform are the evidence for the implementation.

### Activity monitoring

The low-power controller includes counters for bit transitions on selected RTL interface signals:

- `addr_transition_count`
- `din_transition_count`
- `dout_transition_count`
- `we_transition_count`
- `re_transition_count`
- `total_transition_count`

A `count_bit_transitions` function counts bit changes. DOUT transitions use read-cycle validity tracking (`prev_re` and `prev_dout_valid`) so that output activity is counted only when a preceding read makes the output sample relevant.

These counters measure sampled RTL interface transitions. They are not direct measurements of dynamic power, energy, FPGA power or ASIC power.

## Results

### 1. Fault-free switching activity

The original March C- baseline and the final low-power implementation were run with the same memory dimensions and March operation counts.

| Metric | Original March C- baseline | Low-power with periodic unmasking |
|---|---:|---:|
| Reads | 1,280 | 1,280 |
| Writes | 1,280 | 1,280 |
| Total memory operations | 2,560 | 2,560 |
| Address transitions | 3,036 | 3,036 |
| DIN transitions | 8,192 | 1,376 |
| DOUT transitions | 32 | 32 |
| WE transitions | 2,050 | 2,050 |
| RE transitions | 2,560 | 2,560 |
| **Total sampled transitions** | **15,870** | **9,054** |
| Error count | — | 0 |
| DONE | — | 1 |
| FAIL | — | 0 |

The reduction in total sampled interface transitions is:

\[
\frac{15870-9054}{15870}\times100 = 42.94\%
\]

This is a reduction in the transition-count metric used by the testbench and controller. It should not be interpreted as a 42.94% physical power reduction.

### 2. Continuous isolation comparison

Before periodic unmasking was added, continuous data isolation produced the following counts:

| Signal | Continuous isolation transitions |
|---|---:|
| Address | 3,036 |
| DIN | 32 |
| DOUT | 32 |
| WE | 2,050 |
| RE | 2,560 |
| **Total** | **7,710** |

This was a 51.42% reduction against the original baseline. The final periodic-unmasking implementation has more DIN transitions than continuous isolation, by design, while retaining a 42.94% reduction against the original baseline.

### 3. Configured multi-fault verification

The existing comprehensive low-power fault testbench was rerun with the periodic-unmasking controller and consolidated fault model.

| Metric | Result |
|---|---:|
| Read operations | 1,280 |
| Write operations | 1,280 |
| Total operations | 2,560 |
| Configured fault instances | 10 |
| Detected configured fault instances | 10 |
| Faulty addresses | 8 |
| Fault-detection vector | `10'h3FF` |
| Mismatch count | 20 |
| Controller `error_count` | 20 |
| First failing address | 100 |
| DONE | 1 |
| FAIL | 1 |
| Testbench result | PASS |

`FAIL=1` is expected in this run because the memory contains injected faults and the controller detects mismatches. The testbench reports PASS because the observed detection results match the configured test expectations.

The fault-injected activity counts were:

| Signal | Transitions |
|---|---:|
| Address | 3,036 |
| DIN | 1,376 |
| DOUT | 84 |
| WE | 2,050 |
| RE | 2,560 |
| **Total** | **9,106** |

The DOUT transition count is higher than the fault-free result because the injected faults change the observed output data.

## Verification files

The repository contains testbenches for the SRAM, basic MBIST, individual fault scenarios, March C-, low-power March C- and switching-activity measurement.

| Testbench | Purpose |
|---|---|
| `tb_sram.v` | SRAM functional verification |
| `tb_mbist.v` | Basic MBIST test |
| `tb_mbist_fault.v` | Fault-injected basic MBIST |
| `tb_mbist_fault_free.v` | Fault-free basic MBIST |
| `tb_mbist_fault_SA0.v` / `tb_mbist_fault_SA1.v` | Individual stuck-at scenarios |
| `tb_mbist_fault_STR.v` / `tb_mbist_fault_STF.v` | Individual transition-fault scenarios |
| `tb_mbist_march_c_minus.v` | March C- verification |
| `tb_mbist_march_c_minus_low_power.v` | Low-power fault-free test and activity measurement |
| `tb_mbist_march_c_minus_low_power_fault.v` | Consolidated low-power multi-fault test |
| `tb_mbist_march_c_minus_multi_fault.v` | March C- multi-fault test |
| `tb_mbist_march_c_minus_SA0.v` / `tb_mbist_march_c_minus_SA1.v` | March C- stuck-at scenarios |
| `tb_mbist_march_c_minus_STR.v` / `tb_mbist_march_c_minus_STF.v` | March C- transition-fault scenarios |
| `tb_mbist_switching_baseline.v` | Original March C- activity baseline |
| `tb_mbist_bisr.v` | Diagnosis, repair and retest (multi-fault, fault-free, too few spares) |
| `tb_mbist_bisr_single_fault.v` | Single-fault sweep for the self-repair design |

The testbench inventory identifies the available verification sources. Individual outcomes should be taken from their simulation output and saved evidence rather than inferred from the filename.

## Running simulations

Stages 1–5 were simulated in Xilinx Vivado 2025.1. All testbenches can also be run with Icarus Verilog:

```bash
./scripts/run_sims.sh   # simulations; logs in simulation/logs/
./scripts/synth.sh      # area and timing; needs yosys and nextpnr-ice40
```

For a typical run:

1. Open the Vivado project.
2. Add the required RTL files from `rtl/`.
3. Add the fault model from `verification/fault_models/` if the test uses fault injection.
4. Add the corresponding testbench from `verification/testbenches/`.
5. Set the testbench as the simulation top.
6. Run **Run Behavioral Simulation**.
7. Check the console output and inspect the waveform.
8. Save the log, exported waveform, screenshot and `.wcfg` file in the appropriate repository folders.

For the low-power fault-free test, use `tb_mbist_march_c_minus_low_power.v` with the SRAM model and low-power controller.

For the consolidated multi-fault test, use `tb_mbist_march_c_minus_low_power_fault.v` with the multi-fault memory model and the low-power controller. Check the module instantiations in the testbench when selecting simulation sources.

## Simulation evidence and documentation

The repository separates simulation data from screenshots and waveform setup files:

| Artefact | Location |
|---|---|
| Test-pass console screenshots | `results/test_pass/` |
| Waveform screenshots | `results/waveform/` |
| Vivado waveform configuration files | `results/waveform_configuration/` |
| Simulation log files | `simulation/logs/` |
| Exported waveform data | `simulation/waveforms/` |

Design notes are kept in `docs/design/`. The `docs/architecture/` folder is available for system-level diagrams when the architecture changes enough to warrant a separate diagram. Empty folders are retained for their intended purpose; they are not populated with placeholder evidence.

## Project progress

| Stage | Work | Status |
|---|---|---|
| 1 | SRAM design and functional verification | Complete |
| 2 | Basic four-pattern MBIST implementation | Complete |
| 3 | Fault modelling and detection | Complete |
| 4 | March C- implementation and verification | Complete |
| 5 | Low-power MBIST optimization | Complete |
| 6 | Fault diagnosis and logging | Complete |
| 7 | Redundancy analysis and repair | Complete |
| 8 | Final comparison, verification and documentation | Complete |

## Diagnosis and repair

`mbist_bisr_top` runs March C-, logs each failing address with its failing bits and March elements, maps those addresses to spare words (8 by default) and runs March C- again. Details and limits are in the [design note](docs/design/diagnosis_repair_documentation.md).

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

| Case | Result |
|---|---|
| Ten-instance multi-fault memory, 8 spares | 8 addresses logged, repaired, retest passes |
| Same memory, 4 spares | Reported unrepairable |
| Fault-free memory | Passes, log empty |
| Single-fault sweep (SA0/SA1/STR/STF) | 160 / 160 detected, diagnosed and repaired |

## Area and timing

| Design | xc7 LUTs | xc7 FFs | iCE40 LUT4 | iCE40 FFs | iCE40 carry | Fmax (MHz) |
|---|---:|---:|---:|---:|---:|---:|
| Four-pattern baseline | 36 | 14 | 38 | 14 | 6 | 154.8 |
| March C- | 67 | 37 | 129 | 37 | 21 | 121.5 |
| Low-power March C- | 111 | 71 | 241 | 71 | 75 | 127.4 |
| BIST + diagnosis + repair (8 spares) | 685 | 337 | 725 | 318 | 72 | 80.0 |

Fmax is the post-place-and-route register-to-register estimate for an iCE40 HX8K (seed 1). Paths through the external SRAM are not included.

The low-power controller lowers sampled interface transitions by 42.94% but needs more logic than plain March C-. The transition count excludes switching inside that extra logic, so it does not show a total power saving.

## Tools

- **HDL:** Verilog-2001
- **Simulation:** Xilinx Vivado 2025.1
- **Editor:** Visual Studio Code
- **Version control:** Git and GitHub

## Notes and limitations

- The SRAM is a behavioural RTL model, not a physical memory macro.
- STR and STF are behavioural blocked-transition models, not physical timing simulations.
- Switching results are sampled RTL interface transition counts, not measured power.
- The multi-fault result applies to the ten configured fault instances; it is not exhaustive fault coverage.
- Repair is word-level and volatile; it is rebuilt by each self-test run.
- Area and timing are FPGA synthesis estimates, not ASIC results. Dynamic power was not measured.

---

This README follows the implementation and verification work present in the repository.

## Author

Anushree Verma
