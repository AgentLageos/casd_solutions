# equation_bisection — root of a degree-6 polynomial by the bisection method

Finds a root of `f(x) = a6·x^6 + ... + a1·x + a0` in an interval `[a, b]` with
`sign f(a) ≠ sign f(b)` using the **bisection method**: evaluate `f` at the midpoint
`m = (a+b)/2`, keep the half interval in which the sign changes, repeat until a stop
criterion holds. `f` is evaluated by the existing library module
[`horner_poly`](../horner_poly/) in its 6th-degree variant `horner_poly6` (IEEE
binary32, pipelined, latency 30 cycles). This project carries the course FSM
requirement (≥ 16 states, ≥ 1 branch).

## Decisions (Phase 0)

| Topic | Decision |
|---|---|
| Design goal | **Balanced**: speed is set by `horner_poly6` (its pipelined fmul/fadd stages set the clock, its 30-cycle latency dominates each iteration, its 6 fmul + 6 fadd dominate the area); the bisection datapath around it stays small and must not lengthen the critical path |
| Algorithm | **Classic bisection**: one midpoint per iteration, wait for `f(m)`, halve the interval (k-section with several points per iteration was considered and declined) |
| Midpoint | `m = (a+b)/2`: pipelined float add (the `fp_add` building block of `horner_poly`, same register stages) followed by an exponent decrement, so it doesn't set the clock |
| Number format | IEEE 754 **binary32**, as `horner_poly6`: round-to-nearest-even, denormals flushed to ±0, NaN/Inf inputs detected as invalid |
| Submodule | `horner_poly6` **referenced by path**: `sim/rtl.f` lists `../../horner_poly/source/rtl/...` incl. `genout/horner_poly6/horner_poly.v`; a single source of truth, so both projects must be on the cluster side by side |
| Parameterization | Fixed sizes, no generator (the structure doesn't scale; the degree is fixed by `horner_poly6`) |
| Interface | `start`/`done` handshake, **serial load** of 32-bit words (`a0..a6`, `a`, `b`, `tol`, `max_iter` (8 bits, 0..255)) with a load strobe; root and status flags out in parallel |
| Stop criteria | interval width `|b − a| ≤ tol` (converged); exact root `f(m) = ±0`; midpoint equals an end, `m == a ∨ m == b` (stalled: a, b neighbouring floats, added in Phase 1); iteration limit `max_iter` reached (flag) |
| Error criteria | no sign change `sign f(a) = sign f(b)` (error flag); `invalid` / `overflow` from `horner_poly6` |
| Local simulation | verilator 5.046 |

## Layout

```
python/          equation_bisection_ref.py (reference model), gen_vectors.py
source/rtl/      modular RTL, one module per file (horner_poly6 from ../horner_poly)
source/tb/       tb_utils.svh and one self-checking <x>_test.sv per test
sim/             ncverilog run dir: Makefile, rtl.f, gate.f, lay.f
sim/genout/      inputs/ (vectors), results/, waves/
sim/verilator/   local verilator flow (not sent to the cluster)
syn/             dc_shell run dir: Makefile, design.tcl, sdc/, scripts/
lay/             innovus run dir: Makefile, design.tcl, pins.tcl, scripts/
doc/             design.md, log.md, dfg/, rts/, fsm/ (not sent to the cluster)
```

## Verification

Vectors: `make -C sim vectors` runs `python/gen_vectors.py` (fixed seed 2026, `ARGS="--runs N --seed S"` for
more/other random vectors) into `sim/genout/inputs/`. Per vector: the 11 load words, the expected
`{iters, status, root}` from `bisect_bit` and the latency C from `bisect_cycles`. The shared helper
`source/tb/equation_bisection_tb.svh` has a **monitor** that runs in every test and every cycle:

- `busy` = 1 exactly from the cycle after an accepted `start` to the `done` cycle, `done` only while busy and for
  one cycle,
- `root`/`status` change only in a `done` cycle, `iters` never changes while idle,
- `done` comes exactly C cycles after `S_CHECK` (the cycle after the last load word),
- RTL only (`ifndef GATE`): every state transition is one of the 34 of `doc/design.md`, taken transitions are
  counted, the coefficient ports of `horner_poly6` are stable while it is busy.

| Test | Checks | Covers |
|---|---|---|
| `basic_test` | the 21 examples of `equation_bisection_ref.py`, back-to-back | reference results, every status |
| `branch_test` | 14 vectors, one per way through the FSM; RTL: all 34 transitions taken | every branch in every direction (`S_CHECK`, `S_FA_CHECK`, `S_FB_CHECK`, `S_MID_CHECK`, `S_STEP_CHECK`, `S_FM_CHECK`, update a / b, wait loops) |
| `corner_test` | 98 vectors: roots at a / b, ±0, no sign change (both signs, constant, zero polynomial, a == b), Inf/NaN (4 kinds) in each of the 10 float words, overflow of f(a), f(b), f(m) and of a + b (first and later pass), max_iter 0/1/2/255/junk upper bits, tol 0/−0/denormal/1e−6/negative/huge/= width, a > b, negative intervals, flushed midpoint, width overflow, [−max, max], tiny roots, stall m == a / m == b / ±0, max_iter at the stall pass | value range, error criteria, all stop criteria and their priority |
| `random_test` | 450 vectors: polynomials with 1..6 known roots (200), random coefficients and intervals (200), random bit patterns (50) | normal operation, datapath toggles |
| `protocol_test` | `din_valid` gaps with garbage `din`, stray `start` while busy, `din_valid` outside `S_LOAD` (30 % / 70 % noise), back-to-back runs, outputs held for 50 idle cycles, `start` held high for 3 cycles | interface protocol, `start` while busy, latency with pauses |
| `reset_test` | reset values; asynchronous reset (mid low phase) at 25 points of a run: start, load, `S_CHECK`, issue, wait, capture, every check state, fp_add pipe, f(m) wait, update, `S_RESULT`, `S_DONE`, idle; outputs drop at once, the next run is correct | reset in every phase |

All tests use only the ports for their checks (the transition and coefficient checks are `ifndef GATE`), so
all of them also run on the synthesized and post-layout netlists (`GATE_TESTS` = all).

## Local results

verilator 5.046 (2026-11-26):

```
make -C sim/verilator regress
PASS basic_test       (24 checks)
PASS branch_test      (18 checks, all 34 FSM transitions taken)
PASS corner_test      (101 checks)
PASS protocol_test    (58 checks)
PASS random_test      (453 checks)
PASS reset_test       (78 checks)
```

Coverage of the own RTL (`make -C sim/verilator cov`, merged over all tests): lines, branches and expressions
100 % (except the unreachable `default` branches), toggle 99.9 % (only the constant `unused` sink in `fp_is_zero`).
Mutation check: 19 of 20 injected bugs found, the survivor is equivalent (see `doc/log.md`).

## Status

- [x] Phase 0: intake and scaffold
- [x] Phase 1: Python reference model
- [x] Phase 2: architecture (`doc/design.md`)
- [x] Phase 3: RTL
- [x] Phase 4: testbenches
- [x] Phase 5: local simulation (verilator)
- [ ] Phase 6: synthesis and layout setup
- [ ] Phase 7: hand-off
