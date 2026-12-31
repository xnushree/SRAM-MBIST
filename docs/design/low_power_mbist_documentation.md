# Low-Power SRAM MBIST Optimization and Verification

## 1. Overview

This stage extends the existing SRAM Memory Built-In Self-Test (MBIST) architecture with selective data-bus isolation, controller-level switching-activity monitoring, and periodic data-isolation release.

The objective is to reduce unnecessary switching activity during March C- testing while preserving the required memory-test sequence, read/write operations, and fault-detection behavior.

The low-power implementation is maintained in a separate controller module, `rtl/mbist_march_c_minus_low_power.v`, so the original March C- controller remains available as the baseline.

All switching figures in this document are sampled RTL interface bit-transition counts. They are not direct measurements of physical power consumption.

## 2. Selective Data Isolation

### 2.1 Implementation

The low-power controller introduces an internal data-hold register:

```verilog
reg [7:0] din_hold;
```

The register is updated when the next March C- write requires a different data value:

- `8'hFF` is prepared for the corresponding write operations.
- `8'h00` is prepared for the corresponding write operations.
- The previous value is retained during other states.

This reduces unnecessary transitions on the SRAM input data bus between required write-data changes.

The original implementation used:

```verilog
assign din = din_hold;
```

The later periodic-release extension changes the external `din` selection while retaining `din_hold`; details are given in Section 8.

### 2.2 Functional Preservation

The optimized controller retains the existing March C- sequence:

1. ⇕ (w0)
2. ↑ (r0, w1)
3. ↑ (r1, w0)
4. ↓ (r0, w1)
5. ↓ (r1, w0)
6. ⇕ (r0)

The optimization does not intentionally remove or reorder mandatory memory operations. A separate low-power controller is used so that the original implementation remains available for baseline comparison.

## 3. Verification Methodology

The existing fault-free testbench, `tb_mbist_march_c_minus_low_power.v`, is used to verify the low-power controller.

The switching-activity measurement covers:

- Read and write operations
- Address-bus transitions
- Data-input (`din`) transitions
- Data-output (`dout`) transitions
- Write-enable (`we`) transitions
- Read-enable (`re`) transitions
- Total sampled bit transitions

The testbench also checks MBIST completion and failure status.

The existing consolidated multi-fault testbench is:

`verification/testbenches/tb_mbist_march_c_minus_low_power_fault.v`

It uses the configured multi-fault SRAM model to check the injected fault instances.

## 4. Selective Data-Isolation Results

### 4.1 Fault-Free Test

The data-isolated March C- controller completed the fault-free simulation successfully.

| Parameter | Result |
|---|---:|
| Read operations | 1280 |
| Write operations | 1280 |
| Total operations | 2560 |
| Error count | 0 |
| DONE | 1 |
| FAIL | 0 |
| Test status | PASS |

### 4.2 Baseline vs. Data-Isolated Comparison

| Switching metric | Original baseline | Data-isolated |
|---|---:|---:|
| Address transitions | 3036 | 3036 |
| DIN transitions | 8192 | 32 |
| DOUT transitions | 32 | 32 |
| WE transitions | 2050 | 2050 |
| RE transitions | 2560 | 2560 |
| **Total bit transitions** | **15870** | **7710** |

The reduction in total sampled bit transitions is:

\[
\frac{15870-7710}{15870}\times100 \approx 51.42\%
\]

The DIN transition reduction is:

\[
\frac{8192-32}{8192}\times100 \approx 99.61\%
\]

These results show reduced activity on the data-input bus while preserving the tested March C- operation count.

## 5. Controller-Level Switching Activity Monitoring

### 5.1 Objective and Implementation

Controller-level switching-activity monitoring was added to the low-power March C- controller to measure transitions on the SRAM interface signals during memory testing.

The implementation uses previous-value registers and six counters:

| Counter | Description |
|---|---|
| `addr_transition_count` | Tracks transitions on the 8-bit SRAM address bus. |
| `din_transition_count` | Tracks transitions on the 8-bit SRAM input data bus. |
| `dout_transition_count` | Tracks transitions on the 8-bit SRAM output data bus. |
| `we_transition_count` | Tracks transitions on the write-enable signal. |
| `re_transition_count` | Tracks transitions on the read-enable signal. |
| `total_transition_count` | Accumulates the total sampled bit transitions. |

DOUT validity handling avoids treating the initial output sample as a valid transition measurement. The counters are reset for a new MBIST operation.

The monitoring logic was added without changing the March C- FSM sequence.

### 5.2 Fault-Free Activity-Monitoring Results

The fault-free run of the data-isolated controller produced:

| Parameter | Result |
|---|---:|
| Read operations | 1280 |
| Write operations | 1280 |
| Total operations | 2560 |
| Address transitions | 3036 |
| DIN transitions | 32 |
| DOUT transitions | 32 |
| WE transitions | 2050 |
| RE transitions | 2560 |
| Total bit transitions | 7710 |
| Error count | 0 |
| DONE | 1 |
| FAIL | 0 |

The controller-level counters matched the independent testbench transition measurements for this fault-free run.

### 5.3 Comprehensive Fault-Injection Verification Before Periodic Release

The controller with data isolation and activity monitoring was also tested using the existing consolidated multi-fault testbench and SRAM fault model. This verification was performed before the periodic-release extension.

The simulation included ten configured fault instances across eight faulty memory addresses:

| Fault type | Address | Bit | Detection |
|---|---:|---:|---|
| SA0 | 42 | 0 | Detected |
| SA1 | 128 | 0 | Detected |
| STR | 173 | 0 | Detected |
| STF | 224 | 0 | Detected |
| SA0 | 100 | 0 | Detected |
| SA1 | 100 | 1 | Detected |
| SA0 | 50 | 0 | Detected |
| SA0 | 150 | 0 | Detected |
| STF | 200 | 2 | Detected |
| STF | 200 | 5 | Detected |

The observed fault-injection summary was:

| Parameter | Result |
|---|---:|
| Injected fault instances | 10 |
| Detected fault instances | 10 |
| Detected faulty addresses | 8 |
| Read operations | 1280 |
| Write operations | 1280 |
| Total operations | 2560 |
| Controller error count | 20 |
| Testbench mismatch count | 20 |
| First failing address | 100 |
| DONE | 1 |
| FAIL | 1 |
| Comprehensive test status | PASS |

This result establishes detection of the ten configured fault instances in that simulation. It does not establish exhaustive coverage of every possible SRAM fault.

### 5.4 Activity Monitoring Under Fault Injection

For that pre-periodic-release comprehensive fault-injection run, the controller-level activity counters reported:

| Counter | Decimal result |
|---|---:|
| Address transitions | 3036 |
| DIN transitions | 32 |
| DOUT transitions | 76 |
| WE transitions | 2050 |
| RE transitions | 2560 |
| Total controller transitions | 7754 |

The independent testbench measurement reported 84 DOUT transitions and 7762 total transitions.

The eight-transition difference is retained because the controller and testbench use different DOUT sampling/validity windows. Their totals should not be treated as identical.

## 6. Address-Isolation Investigation

The original March C- address progression was inspected to determine whether additional address isolation was justified.

Address changes were associated with the required ascending and descending March C- memory traversal. No additional address-isolation modification was introduced because the investigation did not establish unnecessary address transitions that could safely be removed without affecting traversal.

## 7. Periodic Data-Isolation Release

### 7.1 Objective

Periodic data-isolation release extends the data-isolated controller by temporarily allowing additional activity on the external SRAM input data bus at scheduled intervals.

This is an activity-restoration feature. It does not add March operations or, by itself, provide additional fault coverage.

### 7.2 Configuration

The periodic-release implementation uses these configurable Verilog parameters:

| Parameter | Default | Description |
|---|---:|---|
| `UNMASK_INTERVAL` | 16 | Number of MBIST clock cycles between scheduled release events. |
| `UNMASK_DURATION` | 1 | Release-window duration in clock cycles. |

The parameters can be changed when investigating other release intervals or window widths. The documented default configuration remains an interval of 16 cycles and a duration of one cycle.

### 7.3 Control and Data-Path Behavior

The periodic-release control uses:

- `unmask_counter` to track the interval.
- `unmask_duration_counter` to track the release duration.
- `unmask_active` to indicate an active release window.
- `unmask_pending` to retain a scheduled event until an eligible state is reached.

During an active release window, the external `din` selection temporarily exposes the defined release value, `8'h00`, while `din_hold` retains its stored March data value. The release is restricted to non-write operation so that it does not override the data presented during a write.

The release mechanism is separate from the March C- FSM. The original FSM, address traversal and required operation sequence were not intentionally changed by this feature.

### 7.4 Fault-Free Periodic-Release Verification

The existing fault-free low-power testbench was reused without modification for the periodic-release simulation.

The observed results were:

| Parameter | Result |
|---|---:|
| Read operations | 1280 |
| Write operations | 1280 |
| Total operations | 2560 |
| Address transitions | 3036 |
| DIN transitions | 1376 |
| DOUT transitions | 32 |
| WE transitions | 2050 |
| RE transitions | 2560 |
| Total bit transitions | 9054 |
| Error count | 0 |
| DONE | 1 |
| FAIL | 0 |
| Test status | PASS |

The waveform showed periodic release activity. In the inspected release event, `unmask_active` asserted during a non-write state, `din` temporarily changed to `8'h00` while `din_hold` remained `8'hFF`, and `din` returned to the held value before the subsequent write state.

This waveform inspection confirms the behavior for the observed event; it is not a substitute for checking all write cycles or a complete fault-injection run with periodic release enabled.

### 7.5 Switching-Activity Comparison

| Configuration | Total sampled bit transitions |
|---|---:|
| Original March C- baseline | 15870 |
| Data-isolated MBIST | 7710 |
| Data isolation with periodic release | 9054 |

Periodic release increased the measured transition count relative to continuous data isolation, as expected from temporarily restoring data-bus activity.

Relative to the original baseline, the periodic-release result represents:

\[
\frac{15870-9054}{15870}\times100 \approx 42.94\%
\]

fewer sampled bit transitions.

These counts are RTL-level sampled interface bit transitions, not direct physical power measurements. The comparison is meaningful as a switching-activity comparison under the recorded simulation measurement method; it should not be presented as a measured percentage reduction in watts or energy.

### 7.6 Comprehensive Fault Verification with Periodic Unmasking

The periodic data-isolation release implementation was subsequently evaluated using the existing consolidated multi-fault testbench, `tb_mbist_march_c_minus_low_power_fault.v`.

The testbench was reused without modification.

The simulation successfully detected all ten configured fault instances across eight faulty memory addresses.

| Parameter | Result |
|---|---:|
| Injected fault instances | 10 |
| Detected fault instances | 10 |
| Detected faulty addresses | 8 |
| Read operations | 1280 |
| Write operations | 1280 |
| Total operations | 2560 |
| Controller error count | 20 |
| Testbench mismatch count | 20 |
| First failing address | 100 |
| Address transitions | 3036 |
| DIN transitions | 1376 |
| DOUT transitions | 84 |
| WE transitions | 2050 |
| RE transitions | 2560 |
| Total bit transitions | 9106 |
| DONE | 1 |
| FAIL | 1 |
| Comprehensive test status | PASS |

The `FAIL` signal is asserted because injected faults were detected. The testbench reports PASS because all ten configured fault instances were successfully detected.

The fault-free and fault-injected simulations both retained the expected 1280 reads, 1280 writes and 2560 total operations.

This verification demonstrates that the configured fault-detection behavior remained operational with periodic data-isolation release enabled. It does not establish exhaustive coverage of all possible SRAM fault mechanisms.

### 7.7 Final Stage 5 Verification Status

The following activities have been completed:

- Selective data-bus isolation.
- Controller-level switching-activity monitoring.
- Address-isolation investigation.
- Periodic data-isolation release with configurable interval and duration.
- Fault-free verification with periodic release.
- Comprehensive multi-fault verification with periodic release.
- Waveform inspection and switching-activity comparison.

The final periodic-release implementation recorded 9054 sampled bit transitions in the fault-free simulation and 9106 in the fault-injected simulation, compared with 15870 for the original baseline.

All reported switching values are RTL-level sampled interface bit-transition counts, not direct physical power measurements.

## 8. Conclusion

The low-power MBIST work now includes selective data isolation, controller-level switching-activity monitoring and periodic data-isolation release.

The recorded fault-free results preserve 1280 reads, 1280 writes and 2560 total operations. The data-isolated implementation recorded 7710 sampled bit transitions, compared with 15870 for the original baseline. With periodic release enabled, the recorded total was 9054 transitions, still below the original baseline while higher than continuous data isolation.

The comprehensive fault-injection test was rerun with periodic release enabled. It detected all ten configured fault instances across eight addresses, with 20 mismatches and 9106 sampled bit transitions (Section 7.6). This applies to the configured faults only and is not exhaustive fault coverage.

No physical power measurement is claimed. The reported figures are sampled RTL interface bit-transition counts.

## 9. Project Files

**RTL implementation**
- `rtl/mbist_march_c_minus.v`
- `rtl/mbist_march_c_minus_low_power.v`
- `rtl/sram_256x8.v`

**Verification testbenches**
- `verification/testbenches/tb_mbist_switching_baseline.v`
- `verification/testbenches/tb_mbist_march_c_minus_low_power.v`
- `verification/testbenches/tb_mbist_march_c_minus_low_power_fault.v`

**Fault models**
- `verification/fault_models/sram_256x8_fault.v`
- `verification/fault_models/sram_256x8_multi_fault.v`

**Periodic-release evidence**
- `results/test_pass/march_c_minus_periodic_unmask_test_pass.png`
- `results/waveform/march_c_minus_periodic_unmask_waveform.png`
- `results/waveform_configuration/tb_mbist_march_c_minus_low_power_periodic_unmask_behav.wcfg`