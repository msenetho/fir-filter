# FIR Filter Accelerators

High-level synthesis (HLS) of two finite impulse response (FIR) filters for the AMD Zynq UltraScale+ ZCU104
board: an 11-tap filter taken all the way to the FPGA, and a 128-tap filter used for a design-space exploration.

The project asks a practical hardware question: **which HLS optimizations actually pay off for a FIR filter,
and what does each one cost?** Every result below is labeled with how it was obtained and links back to the
evidence in [`results/`](results/).

Undergraduate research project, University of Arkansas (Computer Science and Computer Engineering).

---

## What it computes

Each call takes one input sample and returns one output sample:

y[n] = c[0]·x[n] + c[1]·x[n−1] + … + c[N−1]·x[n−N+1]

A shift register holds the last N inputs, and a loop multiplies each one by its coefficient and accumulates the sum.

| Design | Taps | Purpose |
|---|---|---|
| FIR11 | 11 | Full flow: C simulation → synthesis → co-simulation → AXI4-Lite IP → Vivado system → ZCU104 |
| FIR128 | 128 | 15 variants comparing bit widths, pipelining, loop structure and array partitioning |

## Key results

### FIR128: best design against the original

The best design uses 5-bit coefficients, a 16-bit accumulator, and one pipelined shift/accumulate loop with the
tap-zero operation moved ("hoisted") out of the loop.

| | Original (32-bit) | Best design | Change |
|---|---|---|---|
| Estimated clock | 6.149 ns | **2.474 ns** | −60% |
| Interval per sample (synthesis) | 133 cycles | 135 cycles | +2 cycles |
| Interval per sample (co-sim) | 131 cycles | 133 cycles | +2 cycles |
| Throughput if clocked at the estimated limit | 1.22 MSamples/s | 2.99 MSamples/s | 2.45× |
| Throughput at the 100 MHz target | 0.75 MSamples/s | 0.74 MSamples/s | −1.5% |
| BRAM / DSP / FF / LUT | 3 / 2 / 119 / 258 | **1 / 1 / 130 / 205** | LUT −21%, FF +9% |
| C/RTL co-simulation, 600 samples | Pass | Pass | |

*Clock, resource and throughput figures are Vitis HLS synthesis estimates for xczu7ev-ffvc1156-2-e at a 10 ns
target. Co-sim counts come from RTL simulation. FIR128 has not been run on the board.*

**The 2.45× gain depends on raising the clock.** The best design takes two more cycles per sample, so at
100 MHz it is slightly slower. What it gains is timing headroom, plus fewer BRAMs, DSPs and LUTs.

Three findings shaped the design:

- **The accumulator width sets the clock.** Shrinking only the coefficients left the estimate at 6.149 ns.
  Narrowing the accumulator to 18 or 16 bits let HLS use a pipelined DSP multiply-add, and it fell to 2.474 ns.
- **Splitting the loop hurts.** Separate shift and accumulate loops run one after the other, which roughly doubles
  the interval. Unrolling the accumulate loop helps, but the shift loop remains the bottleneck.
- **More memory ports did not help.** Partitioning the arrays completely saved one cycle and raised LUTs
  from 359 to 4,707, because memory access was not what limited the design.

### FIR11: on the ZCU104

| Stage | Result |
|---|---|
| C simulation and C/RTL co-simulation | Pass, all 600 supplied samples |
| Synthesis estimate (AXI4-Lite version) | 15 cycles latency, 16 interval; 0 BRAM / 2 DSP / 321 FF / 496 LUT |
| Vivado implementation, whole MicroBlaze system | All timing constraints met (WNS 5.322 ns at 100 MHz) |
| Board test | 600 / 600 samples matched (author-recorded; serial output not archived) |

Full tables, evidence for every number and the reasoning are in **[RESULTS.md](RESULTS.md)**.

## Repository layout

```
.
├── README.md             this file
├── RESULTS.md            every experiment: numbers, evidence and decisions
├── src_fir11/            FIR11 source, testbench and data
├── src_fir11_axi/        FIR11 with AXI4-Lite interfaces (the version used on the board)
├── src_fir128/           FIR128 source: best design, testbench and data
├── fir11_baseline/       Vitis HLS component for src_fir11/      (build output not tracked)
├── fir11_axi/            Vitis HLS component for src_fir11_axi/  (build output not tracked)
├── fir128/               Vitis HLS component for src_fir128/     (build output not tracked)
├── board/                MicroBlaze test program, test vectors and Vivado block design
├── results/              one folder per run: logs, reports, and source where it was recovered
└── scripts/save_run.ps1  archives a run into results/ and commits it
```

## Tools and target

| | |
|---|---|
| Board | AMD ZCU104 (Zynq UltraScale+ MPSoC) |
| FPGA part | xczu7ev-ffvc1156-2-e |
| Tools | Vitis Unified IDE / Vitis HLS 2026.1, Vivado 2026.1 (Windows) |
| Clock target | 10 ns (100 MHz) |
| Board system | MicroBlaze at 100 MHz, SmartConnect, local BRAM, AXI UARTLite at 9600 baud |
| Address map | FIR11 at `0x00010000`, UARTLite at `0x40600000` |

## Reproducing a run

1. Open the repository root as a workspace in the Vitis Unified IDE.
2. Select a component: `fir11_baseline`, `fir11_axi` or `fir128`.
3. Run **C Simulation**, then **C Synthesis**, and optionally **C/RTL Co-simulation**.
4. Archive the run from PowerShell in the repository root:

   ```powershell
   .\scripts\save_run.ps1 -Run <name> -Src src_fir128 -Component fir128 -Msg "<key numbers>" [-Cosim]
   ```

`src_fir128/` holds the best design only. The other FIR128 variants were edits of the same file and their source
was not recovered, so [RESULTS.md](RESULTS.md) describes each change instead.

For the board, package `fir11_axi` as IP and add it to a MicroBlaze system with the address map above.
`board/des_system.bd` is included as a reference for the connections. It cannot be rebuilt from this repository
alone, because it also contains a DES peripheral from an earlier project.

## Status

| Done | Next |
|---|---|
| FIR11 from C simulation to a test on the ZCU104 | Archive the FIR11 board test's serial output |
| FIR128 design-space exploration (15 variants) | Package FIR128 and measure it on the ZCU104 |
| C/RTL co-simulation of the original and best FIR128 designs | Implement FIR128 above 100 MHz to test the clock estimate |

## Acknowledgments

Starter code, testbenches, test data and the project definition come from the project files for
*Parallel Programming for FPGAs* by Ryan Kastner, Janarbek Matai and Stephen Neuendorffer
([book and project instructions](https://pp4fpgas.readthedocs.io/),
[project files](https://github.com/KastnerRG/Read_the_docs)).
