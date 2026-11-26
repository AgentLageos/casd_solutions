# horner_poly — pipelined floating-point polynomial evaluator

Computes `y = f(x) = a_N·x^N + ... + a_1·x + a_0` in floating point with
**Horner's method**, `y = (((a_N·x + a_{N-1})·x + ...)·x + a_0`, as a fully
pipelined chain of N multiply-add stages. One new `x` can enter every cycle; its
result leaves the pipeline after a fixed latency.

This is a **library module** that other modules instantiate (first user: a Newton's
method module). It is not a standalone course project: it has no FSM requirement
(no 16 states / branch), only the control it really needs (a valid shift register).
The parent module carries the FSM requirement.

The RTL is written by a **Python generator** for a fixed degree N (default 6),
because the degree changes the structure: number of Horner stages, coefficient bus
width, pipeline depth and latency.

## Decisions (Phase 0)

| Topic | Decision |
|---|---|
| Role | Internal submodule, parallel I/O, no standalone FSM requirement |
| Design goal | **High speed**: fully pipelined Horner chain, N fmul + N fadd units, one `x` per cycle |
| Algorithm | Horner, separate fmul and fadd per step (each rounds; no fused multiply-add) |
| Number format | IEEE 754 **binary32** by default; exponent and mantissa width are generator options |
| IEEE scope | Round-to-nearest-even; denormal inputs and results flushed to ±0; NaN/Inf inputs not supported but detected (`invalid` flag); overflow → ±Inf + `overflow` flag |
| Generation | `gen/generate` (Python, stdlib only): degree (default 6), exponent/mantissa width, pipeline stages per fmul and per fadd (0 = combinational, defaults set in Phase 2 against the clock target), so the parent can trade latency in cycles against clock period |
| Coefficients | Parallel, one port per coefficient `a0`..`aN` (W bits each, changed from one `coef` bus in Phase 2), read directly by the stages; the parent keeps them stable while `busy` (pipeline not empty). Switching coefficient sets (e.g. f → f') needs one pipeline drain |
| Handshake | `x_valid` in, `y_valid` out exactly L cycles later together with `y`, `overflow`, `invalid`; no backpressure. L is exported by the generated RTL |
| Local simulation | verilator 5.046 |

Ports: `clk`, `rst` (async, active low), `x_valid`, `x[W-1:0]`, `a0`..`aN[W-1:0]`,
`y_valid`, `y[W-1:0]`, `overflow`, `invalid`, `busy`. Latency `L = N·(S_M+S_A)`, default
6·(2+3) = 30 cycles, one evaluation per cycle. Details: `doc/design.md`.

## Layout

```
python/            horner_poly_ref.py (reference model), gen_vectors.py
gen/               generate (wrapper) + horner_poly_generator.py
source/rtl/        hand-written building blocks
source/rtl/genout/ generated RTL per variant: horner_poly<N>/ (never edited by hand)
source/tb/         tb_utils.svh and one self-checking <x>_test.sv per test, generated includes in genout/<variant>/
sim/genout/        ncverilog run dir per variant: Makefile, rtl.f, gate.f, lay.f, inputs/, results/, waves/
sim/verilator/     Makefile (configs over several variants), genout/<variant>/ local verilator run dir (not sent to the cluster)
syn/scripts/       shared dc_shell scripts; syn/genout/<variant>/: Makefile, design.tcl, sdc/
lay/scripts/       shared innovus scripts, one per step; lay/genout/<variant>/: Makefile, design.tcl, pins.tcl, sdc/
doc/               design.md, log.md, dfg/, rts/ (not sent to the cluster)
```

Every directory named `genout` holds generator output, don't edit it by hand. A variant is
`horner_poly<N>` (N = degree): `gen/generate --degree N` writes its RTL, testbench includes
and a complete run dir in every flow (`gen/write_flows.py`), so several variants live side
by side. The tools run inside the run dir and write everything there (logs, `WORK/`,
`results/`, `reports/`, `dbs/`, `cov_work/`, ...):

```sh
gen/generate --degree 3                       # writes the variant horner_poly3
make -C sim/verilator/genout/horner_poly3 regress   # local verilator
make -C sim/genout/horner_poly3 regress       # ncverilog (cluster)
make -C syn/genout/horner_poly3 syn           # dc_shell, netlist in results/
make -C lay/genout/horner_poly3 lay           # innovus, reads syn/genout/horner_poly3/results/
make -C sim/genout/horner_poly3 regress_gate regress_lay
```

## Verification

Vectors: `make vectors` in `sim/genout/<variant>/` runs `python/gen_vectors.py` (fixed seed 2026, `ARGS="--runs N --seed S"`
for more/other random vectors); degree and format come from the generated
`source/rtl/genout/horner_poly<N>/horner_poly_config.vh`. Expected `{invalid, overflow, y}` come from
`horner_bit` of the reference model.

The tests are independent of the degree and the pipeline depth: `gen/generate` also writes
`source/tb/genout/horner_poly<N>/horner_poly_params.svh` (N, E, M, W, L, the SDF path
`` `TB_SDF ``) and `horner_poly_dut.svh` (the DUT
instance with `a0..aN`). The shared helper `source/tb/horner_poly_tb.svh` has a **scoreboard
monitor** that runs in every test and every cycle:

- every `x_valid` pushes the expected result, every `y_valid` pops and compares it bit-exactly,
- every output must come exactly L cycles after its input, no `y_valid` without an input,
- `busy` must equal `x_valid` or "an evaluation in flight" in every cycle,
- reset drops everything in flight.

The driver streams one x per cycle; when the coefficients of the next vector differ, it stops
the input and waits until the pipeline has drained (protocol: coefficients stable while busy).

| Test | Checks | Covers |
|---|---|---|
| `basic_test` | the 16 examples of `horner_poly_ref.py` (exact results, Taylor series, cancellation, RNE ties, overflow ±Inf, underflow flush, denormal x, invalid x / coefficient) | reference results, coefficient change after drain |
| `corner_test` | 71 vectors: x ∈ {±0, denormals, ±min, max, ±1, 2, 0.5}, Inf/NaN in x and in every coefficient position, denormal coefficients, overflow in fmul / fadd / by rounding, underflow flush in fmul and fadd, signed zeros, exact cancellation, RNE ties in fmul and fadd both ways, rounding carry in fmul and fadd, far alignment, sticky bit | value range, every rounding and special case, error criteria (`invalid`, `overflow`) |
| `random_test` | 600 vectors: coefficients and x uniform in [−1, 1], random normals 2^−70..2^70 (many overflows), random bit patterns (Inf/NaN, denormals, every exponent) | value range, datapath toggles |
| `stream_test` | stream set, 6 groups × 64 x with shared coefficients (random, exp Taylor, wide range, special x every 5th, NaN coefficient, bit patterns): back-to-back (G outputs in G consecutive cycles), then again with 30 % and 70 % random idle cycles | throughput 1/cycle, flags per evaluation (an invalid or overflowing x doesn't affect its neighbours), bubbles |
| `protocol_test` | idle with random x and no `x_valid`; single x: latency L, busy for L+1 cycles; 64 back-to-back: 64 consecutive outputs, busy for 64+L cycles; `x_valid` every second cycle; coefficient change per vector | interface protocol, latency, busy |
| `reset_test` | reset values; asynchronous reset with 1, 2, L/2, L−1, L, L+3 evaluations in flight and while draining: `y_valid`/`busy` drop immediately, no stale output in 2L+3 cycles afterwards, then 10 correct evaluations | reset in every pipeline phase |

All tests use only the ports, so all of them also run on the synthesized and post-layout
netlists (`GATE_TESTS` = all). `make -C sim/verilator configs` runs the whole regression for
six more generated configurations (combinational 0/0, 1/1, 3/4, degree 1, degree 3 binary16,
degree 8 bfloat16 1/2); afterwards it removes the variants it created (all their genout dirs) and generates the
existing ones again with the defaults. A missing or empty vector set is a fatal error.

## Status

- [x] Phase 0: intake and scaffold
- [x] Phase 1: Python reference model
- [x] Phase 2: architecture (`doc/design.md`)
- [x] Phase 3: RTL (generator)
- [ ] Phase 4: testbenches
- [ ] Phase 5: local simulation (verilator)
- [ ] Phase 6: synthesis and layout setup
- [ ] Phase 7: hand-off
