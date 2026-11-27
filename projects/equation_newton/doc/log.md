# equation_newton project log

## 2026-11-26 Phase 0: intake and scaffold

- **Decision (user):** name `equation_newton` (project dir and top module), in line with `equation_bisection`.
- **Decision (user):** design goal **balanced** (recommended) — `horner_poly6` sets the clock period (pipelined
  fmul/fadd stages) and dominates the area (6 fmul + 6 fadd); the Newton datapath must stay small and off the
  critical path. Small-area and high-speed goals declined.
- **Decision (user):** **one `horner_poly6` instance**, used alternately for f(x_k) and f'(x_k) (recommended): the
  coefficient ports must be stable while `horner_poly6` is busy, so the two evaluations are separated by a pipeline
  drain, ≈ 2 × 30 cycles per iteration. Declined: two instances (f and f' in parallel, ≈ 30 cycles per iteration,
  ≈ double area; would also need a degree-5 variant generated in `../horner_poly`).
- **Decision (user):** derivative coefficients `k·a_k` **computed on chip** once after loading, with one shared
  `fp_mul` of the `horner_poly` library (recommended). Declined: loading `a1'..a6'` from outside (simpler, but the
  caller has to compute f' and consistency can't be checked).
- **Decision (user):** **sequential fp divider** for `f/f'` (recommended): radix-2 restoring mantissa division, one
  bit per cycle, RNE rounding, denormal flush as in `horner_poly`. Declined: combinational/pipelined array divider
  (large, long path), reciprocal by Newton iteration (not correctly rounded, no bit-exact IEEE division).
- **Decision:** number format IEEE binary32, inherited from `horner_poly6` (RNE, denormal flush, NaN/Inf → invalid).
- **Decision (user):** fixed sizes, no generator (recommended) — no parameter changes the structure. `horner_poly6`
  and the library building blocks are referenced by path from `../horner_poly`, like in `equation_bisection`.
- **Decision (user):** interface like `equation_bisection` (recommended): `start`/`done`, serial 32-bit load with
  `din_valid`, parallel outputs. Load words: `a0..a6`, `x0`, `tol`, `bound`, `max_iter` (11 words; `bound` because
  of the divergence criterion below). Parallel load declined (~350 input pins).
- **Decision (user):** stop criteria: step `|x_{k+1} − x_k| ≤ tol` (converged), `f(x_k) = ±0` (exact, skips f' and
  the division), stalled `x_{k+1} = x_k`, `max_iter` reached (flag).
- **Decision (user):** error criteria: `f'(x_k) = 0`, `invalid`/`overflow`, and divergence `|x_k| > bound` (the one
  option not recommended, since `max_iter` and `overflow` catch most divergence; accepted for the extra branch and
  error flag at the cost of a load word and a magnitude comparator).
- **Result:** verilator 5.046 installed (`verilator --version`).
- **Open (Phase 1):** whether the step criterion compares the rounded difference `|x_{k+1} − x_k|` (one more fadd)
  or the quotient `|q| = |f/f'|` (free, differs only by the rounding of `x − q`); exact rounding of `k·a_k`
  (exact for k = 1, 2, 4, rounded for 3, 5, 6).

## 2026-11-26 Phase 1: Python reference model

- **Decision:** `python/equation_newton_ref.py` imports `fmul`, `fadd`, `horner_bit`, `round_pack`, ... from
  `../horner_poly/python/horner_poly_ref.py` (appended to `sys.path`, as in `equation_bisection`) — same single
  source of truth as the RTL.
- **Decision:** bit-accurate algorithm (`newton_bit`): invalid check of all 10 float words first; derivative
  coefficients `d_{k-1} = fmul(k, a_k)`, k = 1..6, `d_6 = +0` (overflow → `overflow`); per pass: `|x| > |bound|` →
  `diverged`; `fx = f(x)` (overflow → `overflow`, ±0 → `exact`); `it == max_iter` → `maxiter` (after f(x), so an exact
  root at the last iterate is still reported as `exact`); `dfx = f'(x)` (overflow → `overflow`, ±0 → `derivzero`);
  `q = fdiv(fx, dfx)` (overflow → `overflow`); `xn = fadd(x, −q)` (overflow → `overflow`); `it += 1`;
  `|q| <= |tol|` → `converged` (root xn); `xn == x` bitwise → `stalled`; `x = xn`. Errors give root QNAN.
  `iters` = number of Newton updates.
- **Decision (Phase 0 open point):** step criterion on the quotient `|q|` instead of the rounded difference
  `|xn − x|` (free, differs only by the rounding of `x − q`). `k·a_k` with the library `fmul` (exact for
  k = 1, 2, 4, rounded for 3, 5, 6); the rounding of f' only changes the convergence speed, not the fixed point.
- **Decision:** `fdiv` = RNE of the exact quotient (restoring division with M+2 quotient bits + sticky gives
  exactly this), denormals flushed like `fmul`/`fadd`. In the loop both operands are always finite and non-zero.
  Checked against float64 division rounded to float32 (correctly rounded since 53 ≥ 2·24 + 2): 196830 random
  normal pairs, 0 mismatches (scratch test, not part of the project).
- **Decision:** `|x| > |bound|` and `|q| <= |tol|` as unsigned compares of the 31 magnitude bits (sign ignored,
  denormal tol/bound behave like 0, `bound = +Inf` is invalid: "no bound" is `bound = max`). `max_iter` 8 bits.
- **Decision:** status output one-hot, 8 bits: converged, exact, maxiter, stalled, derivzero, diverged, invalid,
  overflow. Vector format (`gen_vectors.py` header): 11 load words, expected `{iters[7:0], status[7:0], root[31:0]}`.
  The latency file `<t>_cyc.hex` follows in Phase 2 with the FSM schedule.
- **Decision:** the ideal model `newton_ideal` rounds x to 200 bits per iteration (exact rational Newton grows the
  denominators ~6× per iteration); `true_root_near` refines a result with 200-bit Newton on the rounded-coefficient
  polynomial to get the root it belongs to.
- **Result:** `python3 python/equation_newton_ref.py 1000`, examples: `x^2 − 2` from 1, tol 1e−6: 3fb504f3
  (1.41421354), converged, 5 iterations (0.203 ulp from √2), same as exact Newton; tol 0: same root, stalled after 5;
  `x^3 − x − 2` from 1.5: 1.52137971, converged after 3 (0.02 ulp); from −3: exact after 30; `(x−1)(x−2)(x−3)` from
  10: exact 3 after 9; `x^6 − 1` from 2: exact 1 after 8; T6 from 0.95: 0.965925813 stalled after 5 (0.23 ulp);
  `(x−1)^2` from 2: linear convergence, exact (rounded f = 0) after 13 at 1.00012 (1020 ulp); `(x−1)^3`: exact after
  16 at 1.0024; `x^3 − 2x + 2` from 0: cycle 0 → 1 → 0, maxiter; `x^2 − 2` from 0: derivzero; from 1e−3 with bound
  100: diverged after 1; `x^2 + 1` (no real root): bounded chaotic orbit, maxiter; x0 = NaN, bound = Inf: invalid;
  overflow of f(x0), of 6·a6 and of f/f'.
- **Result:** error statistic (same run, 1000 cases per tol, `c·Π(x − r_i)`, 1..6 roots in [−4, 4], x0 within 30 %
  of the root gap): tol 1e−3: 893 converged + 107 exact, 2.98 iterations mean (max 12); tol 1e−6: 642 converged,
  323 exact, 35 maxiter, 12.4 mean; tol 0: 492 exact, 222 stalled, 286 maxiter, 75.5 mean. Every root error is below
  the bound `1 ulp + γ_12·Σ|a_k||r|^k / |f'(r)|` (+ tol when converged), max ratio 0.141; median errors 0.2–0.9 ulp.
  Far start values in [−8, 8], tol 1e−6, bound 1e6: 761 converged, 216 exact, 23 maxiter.
- **Bug:** the k·a_k overflow corner vectors used `a_k = 3.3e38/k·1.01`, k·a_k stayed below max and the vectors
  ended `exact`/`stalled` — found by printing the status of every corner vector — fix: `a_k = 3.45e38/k`
  (`gen_vectors.py`).
- **Result:** `python3 python/gen_vectors.py --out sim/genout/inputs`: basic 25, corner 103, roots 200, far 100,
  random 200, bits 50 vectors; every status in basic and corner.
- **Open:** with tol 0, 29 % of the cases end by `maxiter` after 255 iterations: Newton oscillates between
  neighbouring floats (`x_{k+1} == x_{k−1}`), which the `stalled` check (`xn == x`) doesn't see. Scratch experiment, same
  1000 cases: a 2-cycle check `xn == x_prev` (x_{k−1}) lowers the mean from 76.2 to 24.6 iterations (tol 0) and from 11.1 to
  7.6 (tol 1e−6), maxiter 288 → 81, same root errors. Costs one 32-bit register and an equality compare. Question to
  the user.

## 2026-11-26 Phase 1: 2-cycle stop criterion, model confirmed

- **Decision (user):** 2-cycle check added (recommended, see the open point above): a register `xp` holds the
  previous iterate x_{k−1} (initialized to x0, so the first pass compares xn with x0 twice and needs no valid flag);
  after the converged check, `xn == x or xn == xp` → `stalled`. Reported as `stalled`, no new status bit. Note:
  `stalled` means "no more progress", not "root found" — the exact 2-cycle 0 ↔ 1 of `x^3 − 2x + 2` from 0 also ends
  as `stalled` (root 0, f(0) = 2) after 2 iterations instead of `maxiter`.
- **Result:** `python3 python/equation_newton_ref.py 1000`: tol 1e−6: 642 converged, 323 exact, 18 stalled,
  17 maxiter, 7.98 iterations mean (was 12.4); tol 0: 492 exact, 430 stalled, 78 maxiter, 23.6 mean (was 75.5);
  far start values: 761 converged, 216 exact, 13 stalled, 10 maxiter, 8.84 mean. Root errors unchanged in
  distribution, all below the bound (max ratio 0.086 for stalled).
- **Result:** corner set +3 vectors: exact 2-cycle with max_iter 1 (maxiter before the cycle), float 2-cycles 3 and
  7 ulp wide around a root (stalled after 4 / 5, found by a random search). `python3 python/gen_vectors.py --out
  sim/genout/inputs`: basic 25, corner 106, roots 200, far 100, random 200, bits 50 vectors.
- **Result:** user confirmed the reference results (examples incl. the x^2 − 2 trace 1 → 1.5 → 1.41666663 →
  1.41421568 → 1.41421354). Phase 1 done.

## 2026-11-26 Phase 2: architecture

- **Decision:** schedule = resource-constrained on one `horner_poly6`, **f before f'** per pass: three exits
  (exact, f overflow, maxiter) need only f(x) and skip f' and the division. `COEF_SEL` (1 FF) switches the
  horner coefficient ports between `C0..C6` and `D0..D5, 0` (7 × `mux2`), only in `S_F_CHECK`/`S_DF_CHECK` when
  horner is empty. 98 cycles per pass (`PASS` in the model): 2 × 32 horner, 27 divider, 7 others.
- **Decision:** rejected variants (table in `doc/design.md` section 6): two horners (≈ 66 cycles, +100 % area,
  declined in Phase 0); **skewed coefficient switch** on one horner (f and f' back-to-back, per-stage select delayed
  by the stage latency, ≈ 67 cycles, −31 %) — rejected because it depends on the internal stage timing of the
  generated `horner_poly6` and breaks its interface contract; radix-4 divider (−12 %, +40 % divider area);
  combinational divider (sets the clock); bound check overlapped with the f issue (−1 cycle, stale `y_valid` risk).
- **Decision:** derivative coefficients pipelined through one `fp_mul` (REG 1/1/0, latency 2): `DA ← C[STEP+1]`,
  `KR ← STEP` for STEP = 0..5, product written to `D[STEP−3]` for STEP = 3..8 (`deriv_write_decoder`), 9 cycles in
  one state `S_DERIV`. Alternatives: issue-wait-write (18 cycles), overlap with the load (Mealy issue, rejected).
  `DA` is a register so no 6:1 mux sits in front of the fp_mul partial-product stage.
- **Decision:** divider: `LT = m_f < m_d` picks the start remainder (`m_f` or `2·m_f`) so the quotient is in [1, 2)
  and the exponent is `e_f − e_d + 127 − LT`; 25 restoring steps give 24 significand bits + guard, sticky = remainder
  ≠ 0, library `fp_round` (LW = 2) rounds and flags overflow/underflow — exactly the information RNE needs, so it
  equals `fdiv` of the model. `LT` registered (1 FF) to keep the 24-bit compare out of the rounding path. No
  sign/exponent registers: `F`, `DF`, `LT` are stable during the division.
- **Decision:** `x − q` with the library `fp_add` (REG 1/1/0/1), inputs `X` and `−Q` wired permanently (no issue
  signal): `s` is valid 4 cycles after `Q` is written and stays valid until `S_UPDATE`. The 3 cycles are named
  states `S_DIV_CHECK` (alignment), `S_SUB_SUM`, `S_SUB_ROUND`. `xn` is never stored: `S_UPDATE` registers
  `{TOL < |Q|, s == X, s == XP}` and writes `X ← s`, `XP ← X` in the same cycle, so the root output is always `X` or
  QNAN. The `x − q` overflow check (`S_SUB_CHECK`) comes before `S_UPDATE` so `iters` is not incremented, as in the
  model.
- **Decision:** one shared 5-bit `STEP` counter for load word (0..10), derivative step (0..8) and divider step
  (0..24); three `eq_const` (10, 8, 24).
- **Decision:** FSM 23 states, 37 transitions, binary 5-bit encoding, one `S_RESULT` + 3-bit exit code like
  `equation_bisection` (exit code = status bit index, codes 4..7 = errors with root QNAN, so `r_sel = EXIT[2]`).
  Requirement ≥ 16 states / ≥ 1 branch: 21 working states, 7 check states with end-or-continue branches, 4 loops.
- **Decision:** small blocks (`dff_en_reg`, `counter`, `eq_cmp`, `eq_const`, `sticky_flag_register`, `fp_negate`,
  `fp_is_zero`, `coef_storage`, ...) are written in this project, not referenced from `equation_bisection`: only
  `horner_poly` is a library; no dependency between the two sibling projects.
- **Result:** `newton_cycles` added to the model (latency per exit, design.md section 3) and `<t>_cyc.hex` to
  `gen_vectors.py`. `python3 -c "...latency(random.Random(11), 300)"`: `x² − 2` from 1, tol 1e−6: 502 cycles
  (bisection: 842); random roots tol 1e−3 mean 308, tol 1e−6 mean 958, tol 0 mean 2000; bound 25035.
- **Result:** 802 flip-flops outside `horner_poly6`/`fp_mul`/`fp_add` (design.md section 3); graphs
  `doc/dfg`, `doc/fsm`, `doc/rts` rendered with `dot -Tsvg` (dot parse: 23 states, 37 transitions).
- **Open:** timing of the `COEF_SEL` fanout (224 mux selects) in front of the horner fadd stages, to be checked in
  synthesis (Phase 6 / cluster).

## 2026-12-03 Phase 2: architecture confirmed

- **Decision (user):** architecture of `doc/design.md` confirmed as is (one `horner_poly6`, f before f', 98 cycles per
  pass). Discussed before the OK: the latency (502 cycles for `x² − 2`) is dominated by the serial Newton loop on a
  throughput pipeline (2 × 30 of 98 cycles waiting for horner), not by the number format; a 32-bit fixed-point
  variant at the same clock was estimated at ≈ 75 cycles per pass (≈ −25 %, estimate, not modeled) with range limits
  (x^6 in Q16.16 overflows for |x| > ≈ 5.6) and no reuse of `horner_poly6`. Kept binary32.
- **Open (not pursued):** f and f' in one pass (`p = p·x + a_k`, `dp = dp·x + p`) would save ≈ 30 cycles per pass
  but needs a second multiply-add chain or a changed `horner_poly`.

## 2026-12-03 Phase 3: RTL

- **Decision:** module hierarchy as in `doc/design.md` section 7. Top `equation_newton` = instances and wires only
  (grep for `always|case|if|for|assign`: none). Own blocks in `source/rtl/` (20 files): `dff_en_reg`,
  `sticky_flag_register`, `counter`, `eq_const`, `eq_cmp`, `fp_negate`, `fp_is_zero` (copied from
  `equation_bisection`, unchanged, so the sibling projects stay independent), new: `mux8`, `coef_storage`,
  `load_decoder`, `deriv_write_decoder`, `k_rom`, `fp_div_sign_exp`, `div_step`, `shift_register`,
  `status_decoder`, `equation_newton_exit_encoder`, `equation_newton_state_handler`,
  `equation_newton_control_decoder`. `horner_poly6` and the fp building blocks referenced from `../horner_poly`.
- **Decision:** `coef_storage #(N, W)` is parameterized and built from `dff_en_reg` words with a one-hot write
  enable and a flat read bus (`c = {word N-1 .. word 0}`, sliced in the top): the same symbol is used for `C0..C6`
  (`u_coef_storage`, N = 7, enables from `u_load_decoder`) and `D0..D5` (`u_deriv_storage`, N = 6, enables from
  `u_deriv_write_decoder`). The `equation_bisection` version (address + `we`, 7 fixed words) was not reused.
- **Decision:** `div_step` = 26-bit trial subtraction (`addsub`, sign bit = `!ge`) + restore `mux2` + shift by
  wiring; `u_rem_init_mux` selects `{m_f, 0}` when `lt`. `fp_round` (LW = 2) gets `sig = QS[24:1]`,
  `low = {QS[0], |REM}` as in design.md.
- **Result:** `make -C sim/verilator lint` (verilator 5.046, `-Wall`): no warnings. `sim/rtl.f` filled (23 library
  files + `horner_poly6`, 20 own files, top last).
- **Result:** FSM: 23 states (`S_IDLE` … `S_DONE`), names and codes identical in `equation_newton_state_handler`,
  `equation_newton_control_decoder` and design.md section 9; same next-state conditions as the RT table.
- **Result:** scratch smoke test (throwaway testbench in the session scratchpad, not part of the project; the real
  tests follow in Phase 4): all 681 vectors of `sim/genout/inputs` (basic 25, corner 106, roots 200, far 100,
  random 200, bits 50) give `{iters, status, root}` and the latency `C` of `newton_cycles` exactly, 0 mismatches.
  No deviation from `doc/design.md`.

## 2026-12-03 Phase 4: testbenches

- **Decision:** test framework taken over from `equation_bisection` (same interface style): `tb_utils.svh`
  unchanged, `source/tb/equation_newton_tb.svh` with the port monitor (busy, done, output hold, exact latency
  `C` per vector), vector loading, driver tasks with optional noise, and an RTL-only monitor (legal
  transitions, transition counts, horner coefficient stability). Six tests: `basic_test`, `corner_test`,
  `branch_test`, `random_test`, `reset_test`, `protocol_test` (test plan in the README). All tests drive only
  ports, so `GATE_TESTS` = all; the RTL-only checks are inside `` `ifndef GATE ``.
- **Decision:** new vector set `branch` in `gen_vectors.py` (14 vectors, one per way out of the FSM: each exit
  of the 8 check states incl. every overflow source and both stall comparisons, plus divergence after an
  update). Appended as the last set because `write_set` draws junk `max_iter` bits from the shared RNG:
  the other sets stayed byte-identical (checked with `cmp` against the previous files).
- **Decision:** `reset_test` asserts the asynchronous reset in 36 points of `basic[0]` (`x² − 2` from 1,
  C = 502), one in each phase of the cycle map of `newton_cycles` (load, `S_CHECK`, `S_DERIV`, f/f' issue,
  wait and check, divider init/steps/round, the three x − q states, `S_UPDATE`, `S_STEP_CHECK`, the second
  pass, `S_RESULT`, `S_DONE`, idle).
- **Decision:** tests use `PERIOD = 10` (the 10 ns target of design.md); `syn/sdc/equation_newton.sdc` still
  has the 20 ns template value until Phase 6.
- **Bug (testbench):** the horner coefficient check flagged every f' evaluation ("coefficient a0 changed while
  horner_poly6 is busy") — found by `basic_test` — cause: the check fired whenever horner `busy` was 1, but in
  `S_DF_ISSUE` `busy` is 1 only because of the new `x_valid`, and `COEF_SEL` switched at the edge into that
  cycle with horner empty before it (legal per its contract) — fix: `equation_newton_tb.svh` flags a change
  only between two cycles that both have horner busy (an evaluation spanning the edge). RTL unchanged.

## 2026-12-03 Phase 5: local simulation

- **Result:** verilator 5.046, `make -C sim/verilator regress`: 6/6 PASS, 881 checks, 0 errors (basic 28,
  branch 18, corner 109, protocol 62, random 553, reset 111); `branch_test`: 37/37 transitions.
- **Result:** `make -C sim/verilator cov`: RTL line coverage 605/613; never executed: the `default` branches
  of `equation_newton_state_handler` and `equation_newton_control_decoder` (codes 23..31 unreachable), the
  constant inputs `in6`/`in7` of `u_coef_read_mux`, the `unused` sinks. Toggle coverage per instance, merged
  over the tests: 17085/17392 points (98.2 %), library internals 99.9 %. Every never-toggled bit is a
  constant (zero bits of `u_k_rom`, zero padding in `u_div_step`/`fp_mul`/`fp_add` adders, `sub`/`neg` tied
  to 1, `rem_next[0]`), except `u_div_round.r[24]` (rounding carry of the divider): unreachable, since
  m_f/m_d ≤ (2^24−1)/2^23 = 2 − 2^−23 is exact (guard 0) and 2·m_f/m_d < 2 − 2^−23 for m_f < m_d, while a
  carry needs a quotient ≥ 2 − 2^−24. No test added.
- **Result:** mutation check (scratch copies, `basic`/`branch`/`corner`/`random` tests): caught —
  2-cycle check removed (`eq_xp`), `u_rem_init_mux` inputs swapped, derivative written one cycle early,
  `COEF_SEL` switched in `S_F_ISSUE`, `u_bound_cmp` operands swapped, divider sticky bit 0 (caught by
  basic/corner/random, not by branch: needs rounding ties), `iter_en` off. Not caught: overflow/zero
  priority swapped in `S_F_CHECK` — equivalent mutant (horner's overflow flag is only set with an Inf
  result, so `f_ovf` implies `!f_zero`).
- **Open:** cluster runs (ncverilog regress, IMC coverage, gate and post-layout tests), Phase 6.

## 2026-12-03 Phase 6: synthesis and layout setup

- **Decision:** clock period **10 ns** (`syn/sdc/equation_newton.sdc`, `PERIOD 10` in `lay/design.tcl`) — the
  design target of design.md: `horner_poly6`'s pipeline stages (2 per fmul, 3 per fadd) set the clock, the
  Newton datapath is register to register around it. Unverified estimate: `horner_poly` itself has not been
  synthesized yet (its generated SDC still has the 20 ns template value). If its stages miss 10 ns on the
  cluster, the period is the knob to relax (the tests' `PERIOD` and the SDC change together).
- **Decision:** input/output delay 2.0 ns = 20 % of the period, the same share as the template's 4 ns at
  20 ns; uncertainty 0.2 ns and the `rst` false path unchanged. Input paths to watch: `din_valid` →
  `u_control_decoder` (`load`) → `u_load_decoder` → enables of `C0..C6`/`X`/`TOL`/`BOUND`/`MI` (fanout),
  within 8 ns.
- **Decision:** pins (`lay/pins.tcl`): left `clk rst start din_valid din[0..31]` (36), right `root[0..31]` (32),
  bottom `status[0..7] iters[0..7] done busy` (18). Checked against the port list of `equation_newton.v`:
  86 ports = 86 pins, none missing, no duplicates.
- **Result:** local checks: `grep '__[A-Z_]*__'` finds no placeholder; `tclsh` sourcing `syn/design.tcl`
  resolves all 43 RTL files of `sim/rtl.f`; `make -n` of `syn`, `lay`, `regress`, `<test>_gate`,
  `<test>_lay_sdf`, `regress_gate`, `regress_lay`, `cov_report` expands correctly; netlist / SDF names
  (`syn/results/equation_newton.syn.v`, `lay/results/equation_newton.lay.v`, `.sdf`) match `gate.f`,
  `lay.f`, `lay/design.tcl` and the `$sdf_annotate` of the tests. Scripts in `syn/scripts`, `lay/scripts`
  unchanged (port names `clk`, `rst` as the scripts expect).

## 2026-12-03 Phase 7: hand-off

- **Result:** README completed (running locally and on the cluster, constraints, pins, test plan, local
  results, open points); status list ticked; root README entry still matches. `.lcp_block` in
  `sim/verilator/` and `doc/`; `python/` is sent (`make vectors` on the cluster).
- **Open (cluster):** `make -C sim regress` (ncverilog 15.20 compile of the testbenches: same constructs as
  `equation_bisection`), `COV=1` + `cov_report`, `make -C syn syn` (area, critical path and slack at 10 ns,
  `COEF_SEL` fanout to the 224 horner coefficient mux selects, `din_valid` input path), `regress_gate`,
  `make -C lay lay` (utilization, post-route setup/hold, DRC/connectivity/antenna), `regress_lay`.
