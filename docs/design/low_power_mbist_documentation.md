# Low-Power SRAM MBIST Optimization and Verification

## 1. Overview

This stage introduces a low-power optimization to the existing SRAM Memory Built-In Self-Test (MBIST) architecture using selective data-bus isolation.

The objective is to reduce unnecessary switching activity during March C- testing while preserving the original memory test sequence, read/write operations, and fault-free test functionality.

The optimization is implemented in a separate controller module to preserve the original March C- implementation for baseline comparison.

## 2. Low-Power Optimization

### 2.1 Selective Data Isolation

In the original March C- controller, the `din` bus defaults to `8'h00` during states in which no write operation is required.

This can cause unnecessary data-bus transitions between write operations.

The optimized controller introduces an internal register:

```verilog
reg [7:0] din_hold;
```

The register updates only when a new write-data value is required:

- Stores `8'hFF` before the corresponding write operations.
- Stores `8'h00` before the corresponding write operations.
- Retains its previous value during non-write states.

The memory receives the retained data through:

```verilog
assign din = din_hold;
```

This prevents unnecessary changes on the data input bus during inactive periods.

### 2.2 Functional Preservation

The optimized controller retains the original March C- sequence:

1. ⇕ (w0)
2. ↑ (r0, w1)
3. ↑ (r1, w0)
4. ↓ (r0, w1)
5. ↓ (r1, w0)
6. ⇕ (r0)

The optimization does not remove or reorder mandatory memory operations.

A separate low-power controller and testbench are used so that the original implementation remains available for comparison.

## 3. Verification Methodology

A dedicated testbench, `tb_mbist_march_c_minus_low_power.v`, was developed to verify the optimized controller.

The testbench measures:

- Read operations
- Write operations
- Address-bus transitions
- Data-input (`din`) transitions
- Data-output (`dout`) transitions
- Write-enable (`we`) transitions
- Read-enable (`re`) transitions
- Total sampled bit transitions

The same switching-activity measurement approach is used for the original baseline and optimized controller.

The testbench also checks the completion and failure status of the MBIST operation.

## 4. Simulation Results

### 4.1 Low-Power Fault-Free Test

The optimized March C- controller completed the fault-free simulation successfully.

| Parameter | Result |
|---|---:|
| Read operations | 1280 |
| Write operations | 1280 |
| Total operations | 2560 |
| Error count | 0 |
| DONE | 1 |
| FAIL | 0 |
| Simulation completion | 38467 ns |
| Test status | PASS |

### 4.2 Baseline vs. Low-Power Comparison

| Switching Metric | Baseline | Low-Power |
|---|---:|---:|
| Address transitions | 3036 | 3036 |
| DIN transitions | 8192 | 32 |
| DOUT transitions | 32 | 32 |
| WE transitions | 2050 | 2050 |
| RE transitions | 2560 | 2560 |
| **Total bit transitions** | **15870** | **7710** |

### 4.3 Switching Activity Reduction

The reduction in total sampled bit transitions is calculated as:

\[
\text{Reduction} =
\frac{15870-7710}{15870}\times100
\]

\[
\boxed{51.42\%}
\]

The DIN bus transition reduction is:

\[
\frac{8192-32}{8192}\times100
=
\boxed{99.61\%}
\]

The results demonstrate that selective data isolation substantially reduces unnecessary switching on the data input bus while preserving the required March C- operations.

**Note:** These measurements represent sampled RTL interface bit transitions. They are an indicator of switching activity and do not directly represent measured power consumption.

## 5. Conclusion

The low-power optimization successfully reduces switching activity in the SRAM MBIST architecture through selective data-input isolation.

The optimized controller completes the March C- fault-free test with:

- All 2560 required memory operations preserved.
- Zero detected errors.
- Successful test completion.
- A 51.42% reduction in total sampled interface bit transitions compared with the baseline.

This establishes a functional low-power optimization while maintaining the original March C- test sequence.

Further optimization and verification can investigate additional isolation techniques and evaluate their effect on switching activity, fault detection, and hardware overhead.

## 6. Project Files

**RTL implementation:**
- `rtl/mbist_march_c_minus.v`
- `rtl/mbist_march_c_minus_low_power.v`

**Verification:**
- `verification/testbenches/tb_mbist_switching_baseline.v`
- `verification/testbenches/tb_mbist_march_c_minus_low_power.v`

**Simulation evidence:**
- `results/test_pass/march_c_minus_low_power_test_pass.png`
- `results/waveform/march_c_minus_low_power_waveform.png`
- `results/waveform_configuration/tb_mbist_march_c_minus_low_power_behav.wcfg`