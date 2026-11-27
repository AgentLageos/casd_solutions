# equation_newton — root of a degree-6 polynomial by Newton's method

Finds a root of `f(x) = a6·x^6 + ... + a1·x + a0` from a start value `x0` with
**Newton's method**, `x_{k+1} = x_k − f(x_k) / f'(x_k)`, until a stop criterion holds.
Both `f(x)` and `f'(x)` are evaluated by the existing library module
[`horner_poly`](../horner_poly/) in its 6th-degree variant `horner_poly6` (IEEE
binary32, pipelined, latency 30 cycles): one instance, used alternately with the
coefficients of `f` and of `f'`. The derivative coefficients `k·a_k` are computed on
chip once after loading. This project carries the course FSM requirement (≥ 16
states, ≥ 1 branch). Sibling project: [`equation_bisection`](../equation_bisection/).

## Decisions (Phase 0)

| Topic | Decision |
|---|---|
| Design goal | **Balanced**: clock period and most of the area are set by `horner_poly6` (6 fmul + 6 fadd, pipelined); the Newton datapath around it stays small and must not lengthen the critical path |
| f and f' | **One `horner_poly6` instance, alternating**: evaluate f(x_k) with `a0..a6`, drain, then f'(x_k) with `a1, 2a2, 3a3, 4a4, 5a5, 6a6, 0`; ≈ 2 × 30 cycles per iteration. Two instances (≈ half the latency, ≈ double the area) declined |
| Derivative coefficients | **Computed on chip** after loading: `k·a_k` (k = 1..6) with one shared `fp_mul` from the `horner_poly` library, multi-cycle; stored in a second coefficient register set. Loading them from outside declined |
| Division | **Sequential floating-point divider** `f / f'`: sign/exponent logic, radix-2 restoring mantissa division (one quotient bit per cycle), RNE rounding, denormal flush like `horner_poly`; then `x − q` with the library `fp_add` |
| Number format | IEEE 754 **binary32**, as `horner_poly6`: round-to-nearest-even, denormals flushed to ±0, NaN/Inf inputs detected as invalid |
| Submodule | `horner_poly6` (and `fp_mul`, `fp_add`, building blocks) **referenced by path** from `../horner_poly`, like `equation_bisection`; both projects must be on the cluster side by side |
| Parameterization | Fixed sizes, no generator (the degree is fixed by `horner_poly6`, nothing scales the structure) |
| Interface | `start`/`done` handshake, **serial load** of 32-bit words with a `din_valid` strobe (`a0..a6`, `x0`, `tol`, `bound`, `max_iter`), root, iteration count and status flags out in parallel, `busy` |
| Stop criteria | Newton step `|q| = |f(x_k)/f'(x_k)| ≤ |tol|` (converged); exact root `f(x_k) = ±0`; stalled `x_{k+1} = x_k` or 2-cycle `x_{k+1} = x_{k−1}` (added in Phase 1); iteration limit `max_iter` reached (flag) |
| Error criteria | `f'(x_k) = 0` (horizontal tangent); `invalid` (NaN/Inf input word) / `overflow` (in `horner_poly6`, `k·a_k`, divider or `x − q`); divergence `|x_k| > bound` |
| Local simulation | verilator 5.046 |

## Layout

```
python/          equation_newton_ref.py (reference model), gen_vectors.py
source/rtl/      modular RTL, one module per file (horner_poly6 from ../horner_poly)
source/tb/       tb_utils.svh and one self-checking <x>_test.sv per test
sim/             ncverilog run dir: Makefile, rtl.f, gate.f, lay.f
sim/genout/      inputs/ (vectors), results/, waves/
sim/verilator/   local verilator flow (not sent to the cluster)
syn/             dc_shell run dir: Makefile, design.tcl, sdc/, scripts/
lay/             innovus run dir: Makefile, design.tcl, pins.tcl, scripts/
doc/             design.md, log.md, dfg/, rts/, fsm/ (not sent to the cluster)
```

## Running

`horner_poly6` and the fp building blocks are referenced from `../horner_poly`, so both projects must
sit side by side (also on the cluster), and the generated variant
`../horner_poly/source/rtl/genout/horner_poly6/` must exist.

Locally (verilator, `sim/verilator/`, not sent to the cluster):

```sh
make -C sim/verilator lint                 # RTL lint, -Wall
make -C sim/verilator regress              # all tests, PASS/FAIL per test (writes the vectors first)
make -C sim/verilator basic_test TRACE=1   # one test with waves in sim/genout/waves/
make -C sim/verilator cov                  # line + toggle coverage, sim/verilator/cov/annotated/
```

Transfer to the cluster (from the repo root, with a terminal open in the target directory in the VNC
session; send `projects/horner_poly` too if it changed):

```sh
python ../Lageos-Cluster-Paste/lcp.py projects/equation_newton
```

On the cluster, in `projects/equation_newton`:

```sh
make -C sim regress            # RTL, ncverilog (COV=1 for code coverage, then make -C sim cov_report)
make -C syn syn                # Design Compiler, syn/results/ and syn/reports/
make -C sim regress_gate       # all tests on the synthesized netlist
make -C lay lay                # Innovus, all P&R steps
make -C sim regress_lay        # all tests on the post-layout netlist with SDF
```

Constraints: 10 ns clock (`syn/sdc/equation_newton.sdc`, `PERIOD` in `lay/design.tcl`), 0.2 ns
uncertainty, 2 ns input/output delay, `rst` false path. Pins (`lay/pins.tcl`): `clk rst start
din_valid din[31:0]` left, `root[31:0]` right, `status[7:0] iters[7:0] done busy` bottom.

**Open (cluster):** ncverilog regress and IMC coverage, synthesis (area, critical path, slack at
10 ns, `COEF_SEL` fanout, see doc/design.md section 7), gate-level and post-layout tests, layout
(utilization, post-route timing, DRC/connectivity).

## Test plan

Self-checking tests in `source/tb/` (helpers: `tb_utils.svh`, `equation_newton_tb.svh`). Expected
`{iters, status, root}` and the exact latency `C` come from `python/equation_newton_ref.py` via
`gen_vectors.py` (`sim/genout/inputs/`). **Every test** also runs the port monitor: `busy` exactly from
the cycle after `start` to `done`, `done` one cycle per run, outputs change only with `done`, `iters`
held while idle, `done` exactly `C` cycles after `S_CHECK`. At RTL level (`` `ifndef GATE ``) it also
checks that only the 37 transitions of `doc/design.md` occur and that the horner coefficient ports
don't change while an evaluation is in flight. All tests only drive ports, so all of them also run on
the netlists (`GATE_TESTS` = all).

| Test | Checks | Covers |
|---|---|---|
| `basic_test` | the 25 examples of the reference model, back to back | every status; `x² − 2`, cubic, `(x−1)^2`, 2-cycle, overflow cases |
| `corner_test` | 106 corner vectors: Inf/NaN in every word, overflow of f, each `k·a_k`, f', f/f', x − q, f/f' flushed to 0, f' = 0, exact ±0 roots, `max_iter` 0/1/2/255 and junk bits, tol/bound 0, −0, denormal, negative, huge, equal to a step, denormal inputs, stalls and 2-cycles, multiple roots | value range and every error / abort criterion (design.md section 4) |
| `branch_test` | 14 vectors, one per way out of the FSM; RTL: all 37 transitions taken, no other | every branch in both directions: each check state `S_CHECK` … `S_STEP_CHECK`, the loops `S_LOAD`, `S_DERIV`, `S_F_WAIT`, `S_DF_WAIT`, `S_DIV_STEP`, `S_STEP_CHECK → S_BOUND_CHECK` |
| `random_test` | 550 vectors: roots near x0 (200), far start values (100), random coefficients / tol / bound / max_iter (200), random bit patterns (50) | normal operation, toggling of all datapath bits, every status |
| `reset_test` | reset values; asynchronous reset in 36 points of a run (load, `S_CHECK`, derivative pipeline, f / f' issue, wait, check, divider init / steps / rounding, x − q pipeline, update, 2nd pass, `S_RESULT`, `S_DONE`, idle), each followed by a full correct run | reset in every phase |
| `protocol_test` | `din_valid` gaps with garbage on `din`, stray `start` while busy and `din_valid` outside `S_LOAD` (30 % / 70 % of the cycles), back-to-back runs, outputs held for 50 idle cycles, `start` held for 3 cycles | interface protocol, `start` while busy ignored |

## Local results

verilator 5.046, 2026-12-03:

- `make -C sim/verilator lint`: no warnings (`-Wall`).
- `make -C sim/verilator regress`: 6/6 PASS, 881 checks, 0 errors (basic 28, branch 18, corner 109,
  protocol 62, random 553, reset 111); `branch_test`: 37/37 FSM transitions taken.
- `make -C sim/verilator cov`: RTL line coverage 605/613. The 8 lines never executed are the
  unreachable `default` branches of the state handler and the control decoder (codes 23..31), the
  constant-zero inputs `in6`/`in7` of `u_coef_read_mux` and the `unused` sinks. Toggle coverage per
  instance: 98.2 % of all DUT bits; every bit that never toggles is a constant (zero bits of the
  `k_rom` constants, zero padding in the adders, `sub`/`neg` tied to 1, `rem_next[0]`), except
  `u_div_round.r[24]`, the rounding carry of the divider, which is unreachable (a quotient of two
  24-bit significands never rounds up to 2.0, see doc/log.md).
- Mutation check (scratch copies of the RTL, not part of the project): 7 of 8 injected faults are
  caught by the tests; the 8th (swapped priority of overflow and zero in `S_F_CHECK`) is an equivalent
  mutant, since the horner overflow flag implies f = ±Inf.

Cluster results (ncverilog, coverage, synthesis, layout) are still open.

## Status

- [x] Phase 0: intake and scaffold
- [x] Phase 1: Python reference model
- [x] Phase 2: architecture (`doc/design.md`)
- [x] Phase 3: RTL
- [x] Phase 4: testbenches
- [x] Phase 5: local simulation (verilator)
- [x] Phase 6: synthesis and layout setup
- [x] Phase 7: hand-off
