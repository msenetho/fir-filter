# FIR filters: experiment results

Target: AMD ZCU104 (xczu7ev-ffvc1156-2-e), Vitis HLS 2026.1, 10 ns target clock.
Function: `fir(*y, x)`, one sample per call.
Correctness check: supplied testbench, 600 samples compared with the supplied golden output.

Performance and resource numbers are **HLS synthesis estimates** unless marked co-sim or board.
Estimated throughput = 1000 / (estimated clock in ns x top-level interval), in MSamples/s. It assumes the design
is clocked at its estimated limit. Passing the supplied data does not establish correctness for all inputs.

## Evidence labels

| Label | Meaning |
|---|---|
| Report | Read from an original tool report archived in this repository |
| Log | Read from an original tool log archived in this repository |
| Recorded | Written down by the author when the run was made; the original report was not found |
| Not found | No file was found for this item |

## FIR128 design-space exploration (synthesis estimates)

| Design | Latency / interval | Est. clock (ns) | BRAM / DSP / FF / LUT | Est. throughput | Folder in `results/` |
|---|---|---|---|---|---|
| Original, 32-bit coefficients and accumulator | 132 / 133 | 6.149 | 3 / 2 / 119 / 258 | 1.22 | `fir128_original` |
| 5-bit coefficients, 32-bit accumulator | 132 / 133 | 6.149 | 2 / 2 / 124 / 268 | 1.22 | `fir128_c5_acc32` |
| 5-bit coefficients, 18-bit accumulator | 135 / 136 | 2.474 | 2 / 1 / 165 / 222 | 2.97 | `fir128_c5_acc18` |
| 5-bit coefficients, 16-bit accumulator | 135 / 136 | 2.474 | 2 / 1 / 161 / 218 | 2.97 | `fir128_c5_acc16` |
| Original, pipeline off | 257 / 258 | 6.149 | 2 / 2 / 148 / 258 | 0.63 | `fir128_pipeline_off` |
| Original, explicit loop II = 1 | 132 / 133 | 6.149 | 3 / 2 / 119 / 258 | 1.22 | `fir128_pipeline_ii1` |
| Original, explicit loop II = 2 | 259 / 260 | 6.149 | 2 / 2 / 160 / 308 | 0.63 | `fir128_pipeline_ii2` |
| Hoisted, automatic pipeline | 131 / 132 | 6.100 | 2 / 2 / 87 / 245 | 1.24 | `fir128_hoist` |
| Hoisted, pipeline off | 255 / 256 | 6.100 | 2 / 2 / 81 / 223 | 0.64 | `fir128_hoist_pipeline_off` |
| Split loops | 264 / 265 | 6.100 | 3 / 2 / 68 / 281 | 0.62 | `fir128_split` |
| Split + accumulate unroll x2 | 200 / 201 | 5.815 | 3 / 4 / 68 / 359 | 0.86 | `fir128_split_unroll2` |
| Same + cyclic partition x2 | 200 / 201 | 5.815 | 4 / 4 / 78 / 428 | 0.86 | `fir128_split_unroll2_cyclic2` |
| Same + block partition x2 | 200 / 201 | 6.264 | 4 / 4 / 91 / 540 | 0.79 | `fir128_split_unroll2_block2` |
| Same + complete partition | 199 / 200 | 5.900 | 0 / 4 / 4187 / 4707 | 0.85 | `fir128_split_unroll2_complete` |
| **Best: 5-bit / 16-bit, hoisted, automatic pipeline** | 134 / 135 | 2.474 | 1 / 1 / 130 / 205 | 2.99 | `fir128_best` |

"Hoisted" means the tap-zero operation was moved out of the loop, which removes the `if (i == 0)` test.

### Where each number comes from

| Item | Best design | The other 14 variants |
|---|---|---|
| Latency, interval, resources | Report (`csynth.rpt`, `fir_csynth.rpt`) | Recorded |
| Estimated clock | Report and log | Log: equals 1000 / estimated Fmax in `hls_compile.log` |
| Pipeline, unroll and partition settings | Log and source | Log (`hls_compile.log`) |
| C simulation | Log (`csim.log`), pass | Log (`csim.log`), pass |
| Source | Recovered; matches the snapshots Vitis kept for synthesis and co-simulation | Not found |

All variants were built by editing one source file in one HLS component, so only the last design's source and
reports remained. Logs were recovered from Vitis's `*.backup.log` copies and matched to designs by timestamp and
by the settings each log reports. A `csim.log` is the passing C simulation run just before that variant's
synthesis. The timing supports that match, but the log itself does not name the variant.

### Correction: the best design uses 205 LUTs, not 196

An earlier record of this table listed 196 LUTs for the best design. The synthesis report for the final source
(2026-11-25 21:47) says 205; every other value in the row agrees.

The build before it (21:35, `results/fir128_best_superseded/`) passed C simulation but failed in co-simulation:
sample 0 returned 16952 instead of 1000, and the other samples matched. An error in the first sample only is
consistent with an accumulator that was never initialized. The final source sets `acc = 0` and passes both.
The 196 figure probably belongs to that earlier build, but its report was not found, so this is an inference.

This is also why co-simulation is worth running: C simulation passed on code that was wrong.

## Bit widths

- **Coefficients: 5 signed bits.** Values run from -11 to +11, and 5 bits cover -16 to +15.
- **Accumulator: 16 bits pass, 15 bits fail.** At sample 173 the 15-bit version returned +15932 instead of
  -16836, which is wraparound (-16836 + 32768 = 15932). Evidence: `results/fir128_c5_acc15_failed/csim.log`.
- **16 bits are enough for this data, not for every input.** The golden outputs span -22795 to 19101. The
  coefficient magnitudes sum to 1196, so inputs limited to -100..100 (the range of the supplied data) could reach
  +/-119,600, which needs 18 bits. Use 18 bits if the input signal is not known in advance.

## What the optimizations did

- **Accumulator width set the clock.** With a 32-bit accumulator the log shows a single-cycle 32-bit multiplier.
  At 18 and 16 bits HLS switched to a 4-stage DSP multiply-add, which cut the estimate from 6.149 to 2.474 ns
  and added 3 cycles of latency.
- **HLS already pipelined the loop.** Asking for II = 1 explicitly gave the same result as the original. Turning
  pipelining off, or asking for II = 2, roughly doubled the interval.
- **Splitting made separate phases.** The shift loop finishes before the accumulate loop starts, so their cycles add up.
- **Unrolling helped only one phase.** The accumulate loop halved, while the shift loop still took about 128 cycles.
- **Partitioning did not pay off.** Two-way partitioning left the interval at 201. Complete partitioning removed all
  BRAM and saved 1 cycle, but raised the design to 4187 FF and 4707 LUT.

## Selected FIR128 design

The best design has the highest estimated throughput: 2.99 against 1.22 MSamples/s, or 2.45x. That figure assumes
each design runs at its own estimated clock limit. At the 10 ns target the synthesis intervals give 0.741 against
0.752 MSamples/s, so the best design is about 1.5% slower. Its advantage there is area: 1 BRAM against 3,
1 DSP against 2, and 205 LUTs against 258.

## C/RTL co-simulation (Verilog, xsim, 10 ns clock)

| Design | Status | Latency (cycles) | Interval (cycles) | Total for 600 calls |
|---|---|---|---|---|
| FIR11 | **Pass** | 13 | 14 | 8,399 |
| FIR11 with AXI4-Lite | **Pass** | 15 | 26 to 29 (average 28) | 17,365 |
| FIR128 original | **Pass** | report not found | 131 | report not found |
| FIR128 best | **Pass** | 132 | 133 | 79,799 |

- These are simulated cycle counts, not synthesis estimates and not board measurements. For FIR128 they come out
  2 cycles below the synthesis estimates.
- The FIR128 original interval was read from the transaction timestamps in `fir128_original/cosim.log`.
- The AXI4-Lite interval is longer because the testbench writes the input, starts the core and reads the result
  over the bus for every sample.
- The other FIR128 variants have no co-simulation log.

## FIR11 synthesis (estimates, from reports)

| Design | Latency / interval | Est. clock (ns) | BRAM / DSP / FF / LUT |
|---|---|---|---|
| FIR11 | 15 / 16 | 5.589 | 0 / 2 / 209 / 328 |
| FIR11 with AXI4-Lite | 15 / 16 | 5.589 | 0 / 2 / 321 / 496 |

The AXI4-Lite interface costs 112 FF and 168 LUT. The filter itself is unchanged.

## FIR11 on the ZCU104

| Step | Result | Evidence in `results/` |
|---|---|---|
| IP packaging | IP generated | `fir11_axi/package.log` |
| Implementation | All timing constraints met; WNS 5.322 ns, WHS 0.013 ns | `fir11_zcu104/timing_summary_routed.rpt` |
| Whole-system resources | 3335 LUT, 3196 registers, 17 BRAM tiles | `fir11_zcu104/utilization_placed.rpt` |
| Bitstream | Written | `fir11_zcu104/vivado_impl.log` |
| Program launched on the board | 5 launches, 2026-11-19 | `fir11_zcu104/vitis_launches.log` |
| Board test, 600 samples | 600 / 600 matched | **Recorded**; the serial output was not found |

System resources cover everything in the design: MicroBlaze, SmartConnect, UARTLite, FIR11 and a DES peripheral
left from an earlier project. The test program, `board/fir.c`, prints every comparison and a final summary.

## Notes on the archive

- Logs are unedited copies. They contain local Windows paths under `C:/Users/duckl/`.
- `fir128_pipeline_off/*_superseded_pragma_ignored.log` is a first attempt in which HLS did not recognize the
  pragma and ignored it, so it built the original design again.
- The comment block in `src_fir128/fir.h` labeled "5/15 broke" shows `ap_int<16>`; the failing run used 15 bits.
- The components' `hls_config.cfg` files match the originals except for the relative paths to the source folders.

## Not yet done

- FIR128 has not been packaged, implemented or run on the board.
- The 2.474 ns clock estimate has not been checked with Vivado implementation.
