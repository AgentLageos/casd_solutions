# equation_bisection project log

## 2026-11-26 Phase 0: intake and scaffold

- **Decision (user):** name `equation_bisection` (project dir and top module).
- **Decision (user):** design goal **balanced** — `horner_poly6` dominates clock period (pipelined fmul/fadd stages),
  latency (30 cycles per evaluation, ~24–30 iterations for binary32 precision) and area (6 fmul + 6 fadd). A speed goal
  for the surrounding logic would gain nothing; the only rule is that the bisection datapath must not become the
  critical path (hence the pipelined midpoint add).
- **Decision (user):** classic bisection, one midpoint per iteration. Alternative 4-section (3 points back-to-back
  through the pipeline per iteration, interval → 1/4, half the iterations) declined: more registers and comparators.
- **Decision:** midpoint `(a+b)/2` with the `fp_add` building block of `horner_poly` (pipelined, same register stages)
  plus an exponent decrement — a combinational float add would be longer than the horner stages and set the clock.
- **Decision:** number format IEEE binary32, inherited from `horner_poly6` (RNE, denormal flush, NaN/Inf → invalid).
- **Decision (user):** `horner_poly6` referenced by path from `../horner_poly` (recommended) instead of a copied
  snapshot: one source of truth; consequence: both projects must be sent to the cluster side by side.
- **Decision:** fixed sizes, no generator — no parameter changes the structure.
- **Decision (user):** serial 32-bit load with `start`/`done` handshake (recommended) instead of 288 parallel input pins.
- **Decision (user):** all four criteria: stop on `|b − a| ≤ tol`, on `f(m) = ±0`, on `max_iter` (flag); error on no
  sign change at the interval ends and on `invalid`/`overflow` from `horner_poly6`.
- **Result:** verilator 5.046 installed (`verilator --version`).

## 2026-11-26 Phase 1: Python reference model

- **Decision:** `python/equation_bisection_ref.py` imports `fadd`, `horner_bit`, `to_fp`, ... from
  `../horner_poly/python/horner_poly_ref.py` (appended to `sys.path`, not prepended: `horner_poly/python` also has a
  `gen_vectors.py` that shadowed ours when the path was inserted first) — same single source of truth as the RTL.
- **Decision:** bit-accurate algorithm (`bisect_bit`): invalid check of all 10 float words first (a single
  `fp_is_special` on the load bus can do it); f(a) then f(b) (overflow → `overflow`, ±0 → root at that end, `exact`);
  same sign → `nosign`; only the sign of f(a) (`sa`) is kept. Per pass: `m = half(fadd(a, b))` (rounded once, then
  exponent − 1, flush to ±0 below the smallest normal; fadd overflow → `overflow`), `d = |fadd(b, −a)|` (overflow → Inf,
  no error), `d <= |tol|` → `converged` (checked before `max_iter`), `it == max_iter` → `maxiter`, f(m) (overflow →
  `overflow`, ±0 → `exact`), `sign f(m) == sa` → `a = m` else `b = m`. Root = last midpoint (|m − r| ≤ tol/2), QNAN on
  errors, `iters` = number of f(m) evaluations. `a > b` and `a == b` are allowed.
- **Decision:** `d <= tol` as an unsigned compare of the 31 magnitude bits — correct for non-negative floats incl. +Inf,
  a denormal tol behaves like 0. The sign of tol is ignored.
- **Decision:** `max_iter` 8 bits (0..255) instead of the 6 bits proposed in Phase 0 — the widest interval
  `[-max, max]` needs 252 passes for the root 1e-30 (`worst_case_iters()`); 6 bits would cut normal cases like
  `[0, 1]`, root 1e-30 (118 passes). Roots near the smallest normal from `[-max, max]` still need > 255 (`maxiter`).
- **Decision:** midpoint `(a+b)/2` (one rounding, correctly rounded midpoint) instead of `a + (b−a)/2` (two roundings).
  Overflow of `a + b` (both ends > 1.7e38 in magnitude, same sign) is an `overflow` error, not handled specially.
- **Decision:** status output one-hot, 6 bits: converged, exact, maxiter, nosign, invalid, overflow. Vector format
  (`gen_vectors.py` header): 11 load words per vector, expected `{iters[7:0], status[5:0], root[31:0]}`.
- **Result:** `python3 python/equation_bisection_ref.py 1000`, examples (bit model vs. exact bisection):
  `x^2 − 2` on [1, 2], tol 1e−6: root 3fb504f4 (1.41421366), converged, 20 iterations, 0.797 ulp from √2, identical to
  the exact bisection; `x^3 − x − 2` on [1, 2] and on [2, 1], tol 1e−4: 1.52139282, 14 iterations, error 1.31e−5 <
  tol/2; `x^6 − 1` on [0, 4]: exact root 1 after 2 iterations; `x^2 − 4` on [2, 5]: exact root a, 0 iterations;
  `x^2 + 1`: nosign; a = NaN / tol = Inf: invalid; `x^6` at 1e10: overflow; `x − 2.5e38` on [2e38, 3e38]: overflow of
  a + b; `x` on [−max, max]: width Inf, m = 0 exact after 1 iteration; `x` on [−min, 1.5·min]: midpoint flushed to 0,
  exact; tol 2 > width: converged with 0 iterations; `(x−1)^3` on [0, 3], tol 0: f(m) rounds to 0 at m = 1.00195
  (cancellation in the Horner evaluation), `exact` after 9 iterations, 1.6e4 ulp from the triple root — the hardware
  finds a zero of the *rounded* f.
- **Result:** error statistic (same run, 1000 cases per tol, `c·Π(x − r_i)`, 1..6 roots in [−4, 4], interval around
  one root): tol 1e−3: 997 converged, 10.9 iterations mean (max 13), 5 errors > tol/2; tol 1e−6: 790 converged + 209
  exact, 20.6 mean (max 23), 155 errors > tol/2; tol 0: 548 exact + 451 maxiter, 127 mean, median error 0.4–0.65 ulp.
  All errors are below the bound `tol/2 + 1 ulp + γ_12·Σ|a_k||r|^k / |f'(r)|` (max ratio 0.967): every error beyond
  tol/2 comes from a wrong sign of the rounded f near the root (conditioning of f), none from the bisection itself.
- **Result:** `python3 python/gen_vectors.py --out sim/genout/inputs`: basic 21, corner 91, roots 200, random 200,
  bits 50 vectors, every status in basic and corner. The f(m) overflow vectors (intermediate Horner overflow at m but
  not at a, b) were found by a random search over huge coefficients and are hard-coded in `corner`.
- **Open:** with tol = 0 the loop runs to `max_iter` once a and b are neighbouring floats (m rounds to a or b, the
  interval stops shrinking): 451 of 999 tol-0 cases end in `maxiter`, up to ~230 useless passes of ~35 cycles. A fifth
  stop criterion `m == a || m == b` would end them early — asked the user.

## 2026-11-26 Phase 1: fifth stop criterion `stalled`

- **Decision (user):** answers the open point of the Phase 1 entry: a fifth stop criterion `m == a || m == b`, own
  status bit 6 `stalled` (root = m, to 1 ulp). Order in a pass: `converged` (`d <= tol`) → `stalled` → `maxiter`
  → f(m). Bitwise compare (two 32-bit equality comparators): m = +0 next to a = −0 is not equal and costs one more
  pass, then m == a. The exact bisection (`bisect_ideal`) never stalls.
- **Decision:** status 7 bits one-hot; vector format `{iters[7:0], status[6:0], root[31:0]}` (47 bits).
- **Result:** `python3 python/equation_bisection_ref.py 1000`, tol 0: 548 exact + 451 stalled (before: 451 maxiter),
  mean 22.3 iterations (before 127), max 30; errors unchanged (stalled: median 0.65 ulp, max 0.189 of the bound).
  `x^2 − 2` on [1, 2], tol 0: 3fb504f4, stalled after 23 iterations; T6 on [0.9, 1]: 3f7746ea, stalled after 21.
- **Result:** new corner vectors: stall with m == b ([1, 2] and [3fb504f3, 3fb504f4] for √2) and m == a (the same
  mirrored to negative x, RNE tie to the even neighbour), m = +0 next to a = −0 (stall after 1 pass), max_iter 23/24 at
  the stall pass (stall wins). `gen_vectors.py`: basic 21, corner 98, roots 200, random 200, bits 50.

## 2026-11-26 Phase 2: architecture

- **Decision:** schedule = one pipelined `fp_add` (horner's block, REG 1/1/0/1, latency 3) used sequentially for
  `B + A` (midpoint) and one cycle later `B + (−A)` (width; `fp_negate` flips the sign of A, so `p = B` is fixed and
  only one operand needs a "mux"); f(a) and f(b) issued back-to-back into `horner_poly6`. 40 cycles per iteration
  (30 horner latency + 10), start-up 36 cycles. Rejected (table in `doc/design.md` §6): 2 adders in parallel (−1 cycle
  per pass for a second fp_add), combinational midpoint adder (would set the clock), sequential f(a)/f(b) (+31 cycles,
  no area saving), speculative next midpoints during the f(m) wait (−18 % latency for ≈ 70 FFs + muxes),
  4-section (declined in Phase 0).
- **Decision:** horner `x` comes straight from register `M` (no mux in front of the first fmul stage); for f(a), f(b)
  `M` is loaded with A, then B (`S_CHECK`, `S_FA_ISSUE`). The FSM waits for horner's `y_valid` instead of counting
  cycles, so it does not depend on the horner latency; f(b) is captured one cycle after f(a) without a test.
- **Decision:** area savers: addressed load (`load_decoder` on a 4-bit word counter) instead of an 11-word shift chain
  (which would need 32 bits in every stage, also for `tol` and `max_iter`): `TOL` 31 bits, `MI` 8 bits; `|b − a|` is
  compared directly at the fp_add output (`WIDE`, 1 bit) instead of being stored; of f only {ovf, zero, sign} are kept
  (`F1` for f(a), `F2` for f(b) / f(m)), `sa = F1.sign`, the sign of f(b) is not stored. Separate 4-bit `WORD` and
  8-bit `ITER` counters (a shared counter would need a Mealy clear on `start` and would overwrite the `iters`
  output during the next load). 424 FFs outside `horner_poly6`.
- **Decision:** interface `start`, `din[31:0]` + `din_valid` (host may pause), outputs `root`, `status[6:0]`,
  `iters[7:0]`, `done` (1 cycle), `busy`; 37 input / 49 output pins. Load order `a0..a6, a, b, tol, max_iter` as in
  `gen_vectors.py`.
- **Decision:** FSM 31 states, binary (5 bits): 21 working states + 9 result states (each a fixed `R` source and
  status constant, Moore, no encoding of the exit reason) + `S_DONE`. Branches: `S_CHECK`, `S_FA_CHECK` (3-way),
  `S_FB_CHECK` (4-way), `S_MID_CHECK`, `S_STEP_CHECK` (3-way), `S_FM_CHECK` (4-way), wait/load loops. One-hot rejected
  (31 FFs, FSM is not timing critical).
- **Result:** `bisect_cycles()` added to the reference model (same decision path as `bisect_bit`, `trace` now also marks
  a midpoint overflow): `x^2 − 2` tol 1e−6: 842 cycles from `S_CHECK`; random roots (300 cases): tol 1e−3 mean 483,
  tol 1e−6 mean 868, tol 0 mean 943 (max 1195); upper bound 43 + 40·255 = 10243.
- **Result:** consistency check (script over the three files): `doc/design.md` table, `doc/fsm/…_fsm.dot` and
  `doc/rts/…_rts.dot` have the same 31 states and the same 48 transitions. Graphs rendered with `dot -Tsvg`.

## 2026-11-26 Phase 2: one result state with exit code

- **Decision (user):** revises the FSM decision of the previous entry. The 9 Moore result states (`S_ROOT_*`,
  `S_ERR_*`, each a fixed `R` source and status constant) are replaced by one `S_RESULT` and a 4-bit exit-code register
  `EXIT`: every check state (`S_CHECK`, `S_FA_CHECK`, `S_FB_CHECK`, `S_MID_CHECK`, `S_STEP_CHECK`, `S_FM_CHECK`) loads
  `EXIT` on every visit (Moore enable) with the priority choice among its ends (`equation_bisection_exit_encoder`);
  `S_RESULT` writes `R` and `ST` through `status_decoder` (datapath). Alternative "write `R`/`ST` on the exit
  transitions, 22 states" (my recommendation) declined: it would make `r_en`/`r_sel`/`st_en`/`st_code` Mealy.
- **Decision:** exit codes 0..6 = status bit index (`EX_CONV`, `EX_EXACT_M`, `EX_MAXITER`, `EX_NOSIGN`, `EX_INVALID`,
  `EX_OVERFLOW`, `EX_STALL`), 7 `EX_EXACT_A`, 8 `EX_EXACT_B` — the decoder is one-hot(code) or `exact`.
- **Result:** FSM now 23 states (binary, 5 bits), 428 FFs outside `horner_poly6` (+4 for `EXIT`), latency unchanged.
  Consistency check: design table, FSM graph and RT graph have the same 23 states and 34 transitions.

## 2026-11-26 Phase 3: RTL

- **Result:** module hierarchy: top `equation_bisection` (instances and wires only) with `u_state_handler`
  (`equation_bisection_state_handler`), `u_control_decoder`, `u_exit_encoder`, the hand-written blocks `dff_en_reg`,
  `sticky_flag_register`, `counter`, `eq_const`, `eq_cmp`, `mux4`, `coef_storage`, `load_decoder`, `fp_negate`,
  `fp_half`, `fp_is_zero`, `status_decoder`, and from `../horner_poly/source/rtl/`: `horner_poly` (`genout/horner_poly6`),
  `fp_add`, `fp_is_special`, `mux2`, `cmp_lt`, `dff_reg` and their leaves. `sim/rtl.f`: the horner list in the order of
  `../horner_poly/sim/genout/horner_poly6/rtl.f` (paths rewritten to `../../horner_poly/...`), then ours, top last.
- **Decision:** no shared include for the state encoding (the flows read plain paths from `rtl.f`, no `+incdir`):
  the `localparam` list exists in the state handler and the control decoder (checked equal to `doc/design.md` by a
  script). The exit encoder gets a one-hot `chk_sel` (which check state is active) from the control decoder instead of
  the state code, so it doesn't need the encoding (deviation from design.md §7 "state + flags", updated).
- **Decision:** the OR of load and update enables for `A`/`B` sits in `load_decoder` (`a_upd`, `b_upd` inputs), the
  `INV` set condition (`chk_en & din_special`) in `sticky_flag_register`, so the top has no logic. The `ITER` counter
  output is the `iters` port directly. Horner's `invalid`/`busy` outputs go to wires with a `lint_off UNUSEDSIGNAL`
  comment (unreachable / not needed, design.md §4).
- **Bug (lint):** `UNUSEDPARAM S_ADD_WAIT` in the control decoder (state without control signals) — fix: explicit
  empty case `S_ADD_WAIT: ;`.
- **Result:** verilator 5.046 `make -C sim/verilator lint`: clean (40 modules). Top: no `always`/`case`/`if`/`assign`.
  23 states, codes equal in design.md, state handler and decoder.
- **Result:** smoke test (scratch testbench, not part of the project): `x^2 − 2` on [1, 2], tol 1e−6 → root 3fb504f4,
  status converged, 20 iterations, latency as `bisect_cycles` (842), equal to the bit model on the first run.

## 2026-11-26 Phase 4: testbenches

- **Decision:** 6 tests (`basic_test`, `branch_test`, `corner_test`, `random_test`, `protocol_test`, `reset_test`,
  table in README) on a shared helper `source/tb/equation_bisection_tb.svh` with a port-level monitor in every
  test (busy/done protocol, root/status only change with done, iters stable while idle, exact latency) and an
  RTL-only monitor (legal transitions, transition counts, horner coefficients stable while busy).
- **Decision:** `gen_vectors.py` also writes `<set>_cyc.hex` (latency C from `bisect_cycles`) so every run checks
  the cycle count, and a `branch` set (14 vectors, one per FSM exit). Latency is measured from the cycle after the
  last load word, so it is port-only and independent of `din_valid` gaps.
- **Decision:** corner cases of the protocol: stray `start` and `din_valid` with garbage `din` in every cycle where
  they must be ignored (noise 30 %/70 %), the next `start` in the first idle cycle after `done`, `start` held high,
  50 idle cycles of output hold. Reset is asserted asynchronously 2 ns after a falling edge (not at a clock edge) at
  25 points that cover every state class, including `S_RESULT`, `S_DONE` and idle.
- **Decision:** all tests are port-only in their result checks, `GATE_TESTS` = all; the internal checks are under
  `ifndef GATE`. `PERIOD` = 10 ns (horner's target, SDC in Phase 6).

## 2026-11-26 Phase 5: local simulation (verilator)

- **Result:** verilator 5.046, `make -C sim/verilator regress`: 6/6 PASS on the first run of the RTL (basic 24, branch
  18, corner 101, protocol 58, random 453, reset 78 checks; protocol monitor 0 errors in every test). No RTL bug found.
- **Result:** coverage (`make -C sim/verilator cov`, points merged over all tests per instance and signal, own RTL
  only): lines 100 %, branches 100 %, expressions 100 %, toggle 3976/3978 = 99.9 %. Never toggled: the constant
  `unused` sink of `u_y_zero` (`fp_is_zero`). Not hit: the `default` branches of the state handler, the control
  decoder and `status_decoder` (unreachable codes). `movf` toggles only 3 times (the midpoint overflows of corner and
  branch). `branch_test` (RTL): all 34 FSM transitions taken, no illegal transition in any test.
- **Result:** mutation check (scratch copies of the RTL, script not part of the project, tests run until the first
  failure): 20 injected bugs in the FSM (transition swaps, missing exits, priority changes), exit encoder, status
  decoder, control decoder (done/busy/inv_clr/neg/m_sel/iter_en), load decoder, coefficient address, word count,
  stall/width comparators and `fp_half` flush — 19 killed (17 by `branch_test`, `half_noflush` by `corner_test`,
  `chk_maxiter_word` by `basic_test`). Survivor: `fp_is_zero` testing bits 30:0 instead of the exponent field —
  **equivalent**: horner results are canonical (no denormals), exponent 0 implies mantissa 0.
