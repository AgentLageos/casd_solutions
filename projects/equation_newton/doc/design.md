# equation_newton — architecture

Root of `f(x) = a6·x^6 + … + a1·x + a0` by Newton's method from a start value `x0`,
IEEE binary32. `f` and `f'` are evaluated by one instance of the library module
`horner_poly6` (`../horner_poly`), used alternately with the coefficients of `f` and of
`f'`. Reference model: `python/equation_newton_ref.py` (`newton_bit` = bit-accurate
result, `newton_cycles` = latency of the FSM below).

## 1. Algorithm and design goal

```
invalid = any of a0..a6, x0, tol, bound is Inf/NaN               -> INVALID
d_{k-1} = k·a_k, k = 1..6 (fmul), d_6 = 0     overflow           -> OVERFLOW
x = x0, xp = x0, it = 0
loop:
    |x| > |bound|                                                -> DIVERGED
    fx  = f(x)                 overflow -> OVERFLOW; fx = ±0     -> root x, EXACT
    it == max_iter                                               -> root x, MAXITER
    dfx = f'(x)                overflow -> OVERFLOW; dfx = ±0    -> DERIVZERO
    q   = fx / dfx             (RNE)     overflow                -> OVERFLOW
    xn  = x − q                (RNE)     overflow                -> OVERFLOW
    it  = it + 1
    |q| <= |tol|                                                 -> root xn, CONVERGED
    xn == x or xn == xp                                          -> root xn, STALLED
    xp = x, x = xn
```

**Design goal: balanced.** `horner_poly6` is the large and the slow part: its
6 fmul + 6 fadd dominate the area, its pipeline stages (2 per fmul, 3 per fadd,
target 10 ns) set the clock, and its latency of 30 cycles per evaluation dominates
every iteration (2 evaluations per iteration). What follows from this:

- **One horner instance, f and f' one after the other.** The coefficient ports of
  `horner_poly6` must be stable while it is busy, so f(x) and f'(x) can't be in flight
  together: f(x) is issued, its result awaited, then the coefficient set is switched
  (`COEF_SEL`) and f'(x) is issued. f goes first because three of the exits (exact,
  overflow, maxiter) depend on f(x) only and then skip f' and the division.
- **The Newton logic must not set the clock.** Every operator around horner either is a
  library block with the same pipeline stages (`fp_mul` for `k·a_k`, `fp_add` for
  `x − q`) or a short sequential step (radix-2 divider: one 25-bit subtraction per
  cycle). All operands come from registers. horner's `x` input is driven straight from
  the register `X`.
- **Derivative coefficients once per run,** pipelined through one `fp_mul` (6 products
  issued back-to-back, 9 cycles). They are stored in a second coefficient set `D0..D5`
  (`d_6 = 0` is a constant), so f' costs no work per iteration.
- **Small sequential divider:** restoring division of the significands, one quotient
  bit per cycle (25 cycles), sign/exponent and RNE rounding with the library
  `fp_unpack`/`fp_round` blocks. A faster divider would shorten an iteration by at most
  25 %, the horner waits (2 × 31 of 98 cycles, 63 %) stay.
- **Cheap checks:** `|x| > |bound|` and `|q| > |tol|` are 31-bit unsigned compares of
  the magnitude bits, the stall checks are 32-bit equality compares, `f = ±0` is
  "exponent field 0". No float comparator is needed.

## 2. Number format, value range, precision

All values are IEEE binary32 with the simplifications of `horner_poly` (round to
nearest even, denormal inputs and results flushed to ±0, no Inf/NaN inputs).

| Value | Range | Register |
|---|---|---|
| `a0..a6`, `x0` | finite binary32 (Inf/NaN → `invalid`) | `C0..C6`, `X` |
| `tol`, `bound` | finite, sign ignored, denormal ≙ 0 | `TOL`, `BOUND` (31 magnitude bits each) |
| `max_iter` | 0 … 255 (low 8 bits of its word) | `MI` |
| `d_{k-1} = k·a_k` | finite, overflow if `|a_k| > max/k` → `overflow`; exact for k = 1, 2, 4 | `D0..D5` |
| `f(x)`, `f'(x)` | binary32, ±Inf only after an overflow (→ `overflow`) | `F`, `DF` (with the overflow flag) |
| significands `m_f`, `m_d` | [2^23, 2^24) (hidden bit), both non-zero in the divider | – (from `F`, `DF`) |
| remainder | [0, 2·m_d) < 2^25 | `REM` (25 bits) |
| `q = f/f'` biased exponent before rounding | `e_f − e_d + 127 − lt` ∈ [−127, 380] → 10-bit signed; ≥ 255 after rounding → `overflow`, ≤ 0 → flushed to ±0 | `Q` (with the overflow flag) |
| `x − q` | finite, or overflow (`|x − q|` > max) → `overflow` | – (fp_add output, written to `X`) |
| `x`, `xp` | finite; `|x| ≤ |bound|` at every f evaluation | `X`, `XP` |
| `it` | 0 … 255 | `ITER` |

- **Rounding:** every operation rounds once (RNE): the 2 × 12 roundings of the Horner
  evaluations, `k·a_k` (only for k = 3, 5, 6), the division, `x − q`. The rounding of
  `f'` and of `q` only changes the speed of convergence; the fixed point of the
  iteration is determined by the rounded `f` alone.
- **Precision** (Phase 1, `python3 python/equation_newton_ref.py 1000`): for random
  polynomials with 1..6 roots in [−4, 4] and x0 near a root, every root error stays below
  `1 ulp + γ₁₂·Σ|a_k||r|^k / |f′(r)|` (+ tol when `converged`), max ratio 0.14; median
  errors 0.2–0.9 ulp. With tol = 0, the result is the float where the rounded f is 0
  (`exact`), or where the step rounds away / oscillates (`stalled`, median 0.38 ulp).
  Multiple roots converge linearly and end where the rounded f vanishes
  (`(x−1)^2`: 1020 ulp, the conditioning limit).

## 3. Interface

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `clk` | in | 1 | clock, rising edge |
| `rst` | in | 1 | asynchronous reset, active low |
| `start` | in | 1 | starts a run; sampled only in `S_IDLE` |
| `din` | in | 32 | load word, taken in `S_LOAD` when `din_valid = 1` |
| `din_valid` | in | 1 | load strobe; the host may pause between words |
| `root` | out | 32 | result (binary32), QNAN `7fc00000` on an error |
| `status` | out | 8 | one-hot: 0 converged, 1 exact, 2 maxiter, 3 stalled, 4 derivzero, 5 diverged, 6 invalid, 7 overflow |
| `iters` | out | 8 | number of Newton updates |
| `done` | out | 1 | 1 for one cycle (`S_DONE`); `root`, `status`, `iters` are valid from this cycle until the next run writes them |
| `busy` | out | 1 | 1 in every state except `S_IDLE` |

37 input pins (incl. `clk`, `rst`), 50 output pins.

**Protocol.** The host raises `start` for one cycle while `busy = 0`, then delivers 11
words with `din_valid = 1`, in this order: `a0, a1, …, a6, x0, tol, bound, max_iter`.
`din_valid` may be low between words (the FSM waits in `S_LOAD`). After the 11th word
the computation runs without host interaction until `done`. "No bound" is
`bound = 7f7fffff` (largest finite float; `+Inf` is invalid).

```
cycle      0      1    2    ...  11       12       ...    12+C
start      1
din_valid  0      1    1    ...  1
din               a0   a1   ...  max_iter
state      IDLE   LOAD ...       LOAD     S_CHECK  ...    S_DONE (done = 1)
```

**Latency** `C` = cycles from `S_CHECK` (cycle 0) to `S_DONE` (`newton_cycles`),
`L_H = 30` (horner latency), `N_D = 25` (divider steps),
`P = 2·L_H + N_D + 13 = 98` cycles per iteration, `T_k = 11 + P·k` = start of pass k:

| End | `C` |
|---|---|
| `invalid` | 2 |
| `k·a_k` overflow | 12 |
| `diverged` in pass k | `T_k + 2` = 13 + 98·k |
| f overflow / `exact` / `maxiter` in pass k | `T_k + L_H + 4` = 45 + 98·k |
| f' overflow / `derivzero` in pass k | `T_k + 2·L_H + 6` = 77 + 98·k |
| `q` overflow in pass k | `T_k + 2·L_H + N_D + 9` = 105 + 98·k |
| `x − q` overflow in pass k | `T_k + 2·L_H + N_D + 12` = 108 + 98·k |
| `converged` / `stalled` in pass k (`iters` = k + 1) | `T_k + 2·L_H + N_D + 14` = 110 + 98·k |

Examples: `x² − 2` from 1, tol 1e−6: C = 502 (5 iterations; bisection on [1, 2]
needs 842); `x³ − x − 2` from 1.5: 306. Random polynomials (`latency()` in the model,
250 cases): tol 1e−3 mean 308, tol 1e−6 mean 958, tol 0 mean 2000 (a few runs end by
`maxiter`); the upper bound is `11 + 98·255 + 34` = 25035. At 10 ns, a typical
tol-1e−6 run with 5 iterations takes ≈ 5 µs.

**Memory layout (flip-flops, without `horner_poly6` and the pipeline registers inside
`fp_mul`/`fp_add`).**

| Register | Bits | Contents |
|---|---|---|
| `C0..C6` (`u_coef_storage`) | 7 × 32 = 224 | coefficients of f |
| `D0..D5` (`u_deriv_storage`) | 6 × 32 = 192 | coefficients of f' (`k·a_k`), `d_6 = 0` is a constant |
| `X` | 32 | current iterate, drives horner `x` directly (x0 after loading) |
| `XP` | 32 | previous iterate (x0 at the start) |
| `TOL`, `BOUND` | 2 × 31 | `|tol|`, `|bound|` |
| `MI` | 8 | `max_iter` |
| `DA`, `KR` | 32 + 3 | fp_mul operand `a_k` and index k − 1 (derivative computation) |
| `F`, `DF` | 2 × 33 | f(x), f'(x) with horner's overflow flag |
| `LT` | 1 | `m_f < m_d` (normalization of the quotient) |
| `REM` | 25 | divider remainder |
| `QS` | 25 | quotient bits (24 significand + guard), shift register |
| `Q` | 33 | rounded quotient with overflow flag |
| `STEP` | 5 | shared step counter: load word 0..10, derivative step 0..8, divider step 0..24 |
| `ITER` | 8 | iteration counter = `iters` output |
| `INV`, `DOVF` | 2 | invalid input seen; a `k·a_k` overflowed |
| `COEF_SEL` | 1 | horner coefficient set: 0 = f, 1 = f' |
| `SF` | 3 | step flags `{big_step, eq_x, eq_xp}` |
| `EXIT` | 3 | exit code: how the run ends (section 8) |
| `R`, `ST` | 32 + 8 | `root`, `status` outputs |
| state | 5 | FSM |
| **total** | **802** | |

## 4. Abort and error criteria

| Situation | Behavior |
|---|---|
| Inf/NaN in `a0..a6`, `x0`, `tol` or `bound` | checked on the load bus (`fp_is_special` on `din`, words 0..9), sticky `INV`; `S_CHECK` → `S_RESULT` with `EXIT = EX_INVALID`: `root = QNAN`, `status = invalid`, `iters = 0`, no evaluation |
| `k·a_k` overflows | sticky `DOVF` while the products are written; `S_DER_CHECK` → `EX_OVERFLOW`, `iters = 0` |
| `|x| > |bound|` (also x0) | `S_BOUND_CHECK` → `EX_DIVERGED`, `iters` = updates done |
| f(x) overflows | `S_F_CHECK` → `EX_OVERFLOW` (before the zero and maxiter tests) |
| `max_iter` reached | `S_F_CHECK` → `EX_MAXITER`, root = current x (a flag, not an error; f(x) was evaluated, so an exact root is still reported as `exact`) |
| f'(x) overflows / f'(x) = ±0 | `S_DF_CHECK` → `EX_OVERFLOW` / `EX_DERIVZERO` |
| `f/f'` overflows | `S_DIV_CHECK` → `EX_OVERFLOW`; an underflow flushes q to ±0 (→ `converged` with any tol) |
| `x − q` overflows | `S_SUB_CHECK` → `EX_OVERFLOW`, `iters` not incremented |
| Newton cycles through more than 2 values / diverges slowly | ends by `maxiter` or `diverged` |
| `start` while busy | ignored (`start` is only read in `S_IDLE`) |
| `din_valid` outside `S_LOAD` | ignored |
| `rst = 0` at any time | asynchronous return to `S_IDLE`, all registers 0; `horner_poly6` drops everything in flight |
| `horner_poly6` `invalid` | unreachable (inputs are checked, `k·a_k` and `x` are always finite); output unused |

## 5. DFG

`doc/dfg/equation_newton_dfg.dot` (`.svg`): the derivative coefficients (once) and one
loop pass. Operation nodes are named after their datapath instance; `f(·)`/`f'(·)` are
`horner_poly6` runs (30 cycles), `fmul`/`fadd` runs of the pipelined library blocks
(2 / 3 cycles), `div` the sequential divider (27 cycles incl. init and rounding).
Dashed edges are the loop-carried values `X`, `XP`, `ITER`.

## 6. Scheduling variants

The loop body is a chain with little parallelism: `f(x)` and `f'(x)` are independent
(both need only `x`), everything else depends on both: `q = f/f'` → `x − q` →
checks. The checks `|x| > bound` and `it == max_iter` depend only on loop-carried
values. `L_H = 30`, `L_A = 3`, divider 27 cycles (init + 25 steps + round).

| Variant | Horner use | Cycles / iteration | Extra area | Notes |
|---|---|---|---|---|
| ASAP, unlimited resources: f ‖ f' on 2 horners, checks at t = 0 | 2 instances | ≈ 66 | + 6 fmul + 6 fadd (≈ +100 %) | declined in Phase 0 |
| ALAP, unlimited resources: same latency, bound / max_iter checks moved to just before the exits | 2 instances | ≈ 66 | as ASAP | shows the slack of the checks: they never lengthen the pass |
| **resource-constrained, 1 horner, f then f' (chosen)** | 1 instance, drained in between | **98** | – | f first: exact / overflow / maxiter skip f' (and 59 cycles) |
| 1 horner, f' then f | 1 instance | 98 | – | same latency per pass, but the f-only exits would pay for f' (+32 cycles on those exits) |
| 1 horner, skewed coefficient switch: f and f' back-to-back, per-stage coefficient select delayed by the stage latency | 1 instance | ≈ 67 | 30-bit select delay line, 7 select taps | −31 %, but relies on the internal stage timing of the generated `horner_poly6` and breaks its interface contract (coefficients stable while busy): a regenerated horner with other stage counts would break silently. Rejected |
| radix-4 divider (2 quotient bits per cycle) | 1 instance | 86 | 3·m_d multiple, 2nd subtracter, digit selection (≈ +40 % divider) | −12 %; the divider is not the dominant part |
| combinational array divider | 1 instance | 74 | 25 subtracter rows | −24 %, ~25 subtractions deep → would set the clock (declined in Phase 0) |
| bound check overlapped with the f issue | 1 instance | 97 | – | −1 cycle; f would be issued even when diverged and its stale `y_valid` could reach the next run. Rejected |

**Derivative coefficients** (once per run): pipelined through one `fp_mul`, one product
per cycle, 9 cycles (chosen) / sequential issue-wait-write, 18 cycles (no saving: the
write address decoder is the only extra logic) / overlapped with the load of x0, tol,
bound, max_iter (0 extra cycles, but the issue would be gated by `din_valid`, a Mealy
control path, and the host's pauses would leak into the schedule). 9 cycles once per run
is < 2 % of a typical run.

**Choice:** resource-constrained schedule on one `horner_poly6`, f before f'. It keeps
the area at one horner plus a small sequential datapath, which is the point of the
balanced goal, and the f-first order makes the cheap exits cheap.

## 7. Datapath

Hand-written building blocks in `source/rtl/`; `fp_mul`, `fp_add`, `fp_unpack`,
`fp_round`, `fp_is_special`, `addsub`, `mux2`, `cmp_lt`, `or_reduce`, `dff_reg` and
`horner_poly6` itself from `../horner_poly/source/rtl/`.

| Instance | Module | Width | Function |
|---|---|---|---|
| `u_step_counter` | `counter` | 5 | `STEP`: clear in `S_IDLE`, `S_CHECK`, `S_DIV_INIT`; +1 per loaded word, in `S_DERIV`, in `S_DIV_STEP` |
| `u_word_last_cmp`, `u_der_last_cmp`, `u_div_last_cmp` | `eq_const` (10 / 8 / 24) | 5 | `word_last`, `der_last`, `div_last` |
| `u_load_decoder` | `load_decoder` | 4 → 12 | write enables from `STEP` in `S_LOAD` with `din_valid` (`load`): `coef_we[6:0]` (words 0..6), `x_load` (7), `tol_en` (8), `bound_en` (9), `mi_en` (10), `chk_en` (words 0..9) |
| `u_din_special` | `fp_is_special` | 32 | `din_special` |
| `u_inv_register` | `sticky_flag_register` | 1 | `INV`: clear in `S_IDLE`, set by `din_special & chk_en` |
| `u_coef_storage` | `coef_storage` (N = 7) | 7 × 32 | `C[k] ← din` on `coef_we[k]`, outputs `c0..c6` |
| `u_tol_register`, `u_bound_register` | `dff_en_reg` | 31 | `TOL ← din[30:0]`, `BOUND ← din[30:0]` |
| `u_mi_register` | `dff_en_reg` | 8 | `MI ← din[7:0]` |
| `u_coef_read_mux` | `mux8` | 32 | `c1..c6, 0, 0` by `STEP[2:0]` → `DA` |
| `u_da_register`, `u_k_register` | `dff_en_reg` | 32, 3 | `DA ← c[STEP+1]`, `KR ← STEP[2:0]` in `S_DERIV` |
| `u_k_rom` | `k_rom` | 3 → 32 | `KR` → binary32 constant `KR + 1` (1.0 … 6.0) |
| `u_fp_mul` | `fp_mul` (REG 1/1/0) | 32 | `p = DA · k`, latency 2, `ovf_out` (`ovf_in = 0`) |
| `u_deriv_write_decoder` | `deriv_write_decoder` | 5 → 6 + 1 | in `S_DERIV`: `d_we[j] = (STEP == j + 3)`, `d_wr` = any of them |
| `u_deriv_storage` | `coef_storage` (N = 6) | 6 × 32 | `D[j] ← p` on `d_we[j]`, outputs `d0..d5` |
| `u_dovf_register` | `sticky_flag_register` | 1 | `DOVF`: clear in `S_CHECK`, set by `ovf(p) & d_wr` |
| `u_coef_sel_register` | `dff_en_reg` | 1 | `COEF_SEL`: 0 in `S_CHECK` and `S_DF_CHECK`, 1 in `S_F_CHECK` |
| `u_a0_mux` … `u_a5_mux` | `mux2` | 32 | horner `a_k` = `COEF_SEL ? d_k : c_k` |
| `u_a6_mux` | `mux2` | 32 | horner `a6` = `COEF_SEL ? 0 : c6` |
| `u_x_mux` | `mux2` | 32 | `din` (load) / `s` (update) |
| `u_x_register`, `u_xp_register` | `dff_en_reg` | 32 | `X` (→ horner `x`), `XP ← X` |
| `u_horner` | `horner_poly` (`horner_poly6`) | 32 | `y = f(X)` or `f'(X)`, `x_valid` → `y_valid` after 30 cycles |
| `u_f_register`, `u_df_register` | `dff_en_reg` | 33 | `{overflow, y}` |
| `u_f_zero`, `u_df_zero` | `fp_is_zero` | 32 | exponent field of `F` / `DF` is 0 |
| `u_f_unpack`, `u_df_unpack` | `fp_unpack` | 32 | sign, exponent, significand (hidden bit) of `F`, `DF` |
| `u_sig_cmp` | `cmp_lt` | 24 | `lt = m_f < m_d` |
| `u_lt_register` | `dff_en_reg` | 1 | `LT ← lt` in `S_DIV_INIT` |
| `u_div_sign_exp` | `fp_div_sign_exp` | 8 → 10 | `sign = s_f ^ s_d`, `exp = e_f − e_d + 127 − LT` (10-bit signed) |
| `u_rem_init_mux` | `mux2` | 25 | `lt ? m_f·2 : m_f` |
| `u_div_step` | `div_step` | 25 | `ge = REM ≥ m_d`, `rem_next = (ge ? REM − m_d : REM)·2` (`addsub` + `mux2` inside) |
| `u_rem_mux` | `mux2` | 25 | init value (`S_DIV_INIT`) / `rem_next` |
| `u_rem_register` | `dff_en_reg` | 25 | `REM`, loads in `S_DIV_INIT` and `S_DIV_STEP` |
| `u_quot_register` | `shift_register` | 25 | `QS ← {QS[23:0], ge}` in `S_DIV_STEP`, clear in `S_DIV_INIT` |
| `u_rem_nonzero` | `or_reduce` | 25 | `sticky = |REM` |
| `u_div_round` | `fp_round` (LW = 2) | 32 | `q = round(sign, exp, QS[24:1], {QS[0], sticky})`, `overflow` |
| `u_q_register` | `dff_en_reg` | 33 | `{overflow, q}` in `S_DIV_ROUND` |
| `u_q_negate` | `fp_negate` | 32 | `−Q` (sign XOR) |
| `u_fp_add` | `fp_add` (REG 1/1/0/1) | 32 | `s = X + (−Q)`, latency 3, `ovf_out` (`ovf_in = 0`); inputs are only written in `S_DIV_ROUND`/`S_UPDATE`, so `s` is valid from the 4th cycle after `Q` changed until the update |
| `u_bound_cmp` | `cmp_lt` | 31 | `diverged = BOUND < |X|` |
| `u_step_cmp` | `cmp_lt` | 31 | `big_step = TOL < |Q|` |
| `u_stall_x_cmp`, `u_stall_xp_cmp` | `eq_cmp` | 32 | `s == X`, `s == XP` |
| `u_step_flags_register` | `dff_en_reg` | 3 | `SF ← {big_step, s == X, s == XP}` in `S_UPDATE` (before `X`/`XP` change) |
| `u_iter_counter` | `counter` | 8 | `ITER`: clear in `S_CHECK`, +1 in `S_UPDATE`; = `iters` output |
| `u_iter_max_cmp` | `eq_cmp` | 8 | `iter_max = (ITER == MI)` |
| `u_exit_encoder` | `equation_newton_exit_encoder` | → 3 | `chk_sel` (one-hot "check state active" from the control decoder) + status flags → `exit_code` (priority of the ends of that check state) |
| `u_exit_register` | `dff_en_reg` | 3 | `EXIT ← exit_code` |
| `u_status_decoder` | `status_decoder` | 3 → 8 + 1 | `EXIT` → one-hot `status`, `r_sel = EXIT[2]` (codes 4..7 are errors) |
| `u_r_mux` | `mux2` | 32 | `X` / QNAN by `r_sel` |
| `u_r_register`, `u_st_register` | `dff_en_reg` | 32, 8 | `R` → `root`, `ST` → `status` |
| `u_state_handler` | `equation_newton_state_handler` | 5 | state register + next-state logic |
| `u_control_decoder` | `equation_newton_control_decoder` | – | state → control signals (Moore, except the load enables gated by `din_valid`) |

Status signals to the FSM: `start`, `din_valid`, `word_last`, `inv`, `der_last`, `dovf`,
`diverged`, `y_valid`, `f_ovf`, `f_zero`, `iter_max`, `df_ovf`, `df_zero`, `div_last`,
`q_ovf`, `s_ovf`, `big_step` (registered, `SF`), `eq_x`, `eq_xp` (`SF`).

**Expected critical path:** inside `horner_poly6` (fmul partial products or the fadd
alignment stage, 10 ns target). Paths of the surrounding datapath to watch, all
register to register:
- `COEF_SEL` → 7 × 32 coefficient muxes (fanout 224, buffered) → horner fadd alignment
  stage: one mux level in front of a horner stage (static during an evaluation, but
  timed as a normal path);
- `X`/`Q` → `fp_negate` (one XOR) → fp_add alignment stage, one XOR more than in horner;
- `F`/`DF`/`LT` → exponent subtraction → `fp_round` (24-bit increment) → `Q`;
- `REM` → 26-bit subtraction → mux → `REM` (divider step);
- `X` → 31-bit `cmp_lt` → next-state logic → state register.
`DA` is a register so that no coefficient mux sits in front of the fp_mul
partial-product stage; `LT` is a register so that the 24-bit compare is not in series
with the rounding. To be confirmed by synthesis.

## 8. RT sequences

RT graph: `doc/rts/equation_newton_rts.dot` (`.svg`), same transfers and transitions as
the table (without control signals); diamonds are the branch conditions.

Notation: `←` = load at the end of the cycle, unlisted registers hold. `s` = output of
`u_fp_add`, `y` = output of `u_horner`, `p` = output of `u_fp_mul`.

**Exit codes.** A run ends in one of 8 ways. The check state that decides the end writes
its exit code into `EXIT`, then the single state `S_RESULT` writes `R` and `ST` from it
through `u_status_decoder`. Code = bit index of the status it reports, so the decoder is
one-hot(code); codes 4..7 are the errors with root QNAN (`r_sel = EXIT[2]`):

| Code | Name | `status` | `R ←` | Written in |
|---|---|---|---|---|
| 0 | `EX_CONV` | converged | `X` (= xn) | `S_STEP_CHECK` |
| 1 | `EX_EXACT` | exact | `X` | `S_F_CHECK` |
| 2 | `EX_MAXITER` | maxiter | `X` | `S_F_CHECK` |
| 3 | `EX_STALL` | stalled | `X` (= xn) | `S_STEP_CHECK` |
| 4 | `EX_DERIVZERO` | derivzero | QNAN | `S_DF_CHECK` |
| 5 | `EX_DIVERGED` | diverged | QNAN | `S_BOUND_CHECK` |
| 6 | `EX_INVALID` | invalid | QNAN | `S_CHECK` |
| 7 | `EX_OVERFLOW` | overflow | QNAN | `S_DER_CHECK`, `S_F_CHECK`, `S_DF_CHECK`, `S_DIV_CHECK`, `S_SUB_CHECK` |

`EXIT` is loaded in every visit of a check state (`exit_en` is a pure function of the
state); `exit_code` is the priority choice of that state among its ends
(`u_exit_encoder`, same conditions as the next-state logic). When the run continues the
value is simply overwritten later.

| State | Register transfers | Active control signals | Next state |
|---|---|---|---|
| `S_IDLE` | `STEP ← 0`; `INV ← 0` | `step_clr, inv_clr` | `start` ? `S_LOAD` : `S_IDLE` |
| `S_LOAD` | if `din_valid`: `C[STEP]`/`X`/`TOL`/`BOUND`/`MI ← din` (by `STEP`), `INV ← INV ∨ special(din)` (words 0..9), `STEP ← STEP+1` | `load` (decoder: enables = `din_valid` & word), `x_sel=0`, `step_en = din_valid` | `din_valid & word_last` ? `S_CHECK` : `S_LOAD` |
| `S_CHECK` | `STEP ← 0`; `ITER ← 0`; `XP ← X`; `DOVF ← 0`; `COEF_SEL ← 0`; `EXIT ← EX_INVALID` | `step_clr, iter_clr, xp_en, dovf_clr, csel_en, csel_d=0, exit_en` | `inv` ? `S_RESULT` : `S_DERIV` |
| `S_DERIV` | `DA ← c[STEP+1]`; `KR ← STEP`; `STEP ← STEP+1`; if `STEP ≥ 3`: `D[STEP−3] ← p`, `DOVF ← DOVF ∨ ovf(p)` | `da_en, step_en, der` | `der_last` ? `S_DER_CHECK` : `S_DERIV` |
| `S_DER_CHECK` | `EXIT ← EX_OVERFLOW` | `exit_en` | `dovf` ? `S_RESULT` : `S_BOUND_CHECK` |
| `S_BOUND_CHECK` | `EXIT ← EX_DIVERGED` | `exit_en` | `diverged` ? `S_RESULT` : `S_F_ISSUE` |
| `S_F_ISSUE` | `x_valid` (x = `X`, coefficients `C`) | `x_valid` | `S_F_WAIT` |
| `S_F_WAIT` | `F ← {overflow, y}` | `f_en` | `y_valid` ? `S_F_CHECK` : `S_F_WAIT` |
| `S_F_CHECK` | `COEF_SEL ← 1`; `EXIT ← f_ovf ? EX_OVERFLOW : f_zero ? EX_EXACT : EX_MAXITER` | `csel_en, csel_d=1, exit_en` | `f_ovf ∨ f_zero ∨ iter_max` ? `S_RESULT` : `S_DF_ISSUE` |
| `S_DF_ISSUE` | `x_valid` (x = `X`, coefficients `D`, 0) | `x_valid` | `S_DF_WAIT` |
| `S_DF_WAIT` | `DF ← {overflow, y}` | `df_en` | `y_valid` ? `S_DF_CHECK` : `S_DF_WAIT` |
| `S_DF_CHECK` | `COEF_SEL ← 0`; `EXIT ← df_ovf ? EX_OVERFLOW : EX_DERIVZERO` | `csel_en, csel_d=0, exit_en` | `df_ovf ∨ df_zero` ? `S_RESULT` : `S_DIV_INIT` |
| `S_DIV_INIT` | `REM ← lt ? 2·m_f : m_f`; `LT ← lt`; `QS ← 0`; `STEP ← 0` | `rem_en, rem_sel=0, lt_en, qs_clr, step_clr` | `S_DIV_STEP` |
| `S_DIV_STEP` | `REM ← rem_next`; `QS ← {QS, ge}`; `STEP ← STEP+1` | `rem_en, rem_sel=1, qs_en, step_en` | `div_last` ? `S_DIV_ROUND` : `S_DIV_STEP` |
| `S_DIV_ROUND` | `Q ← {overflow, round(sign, exp, QS, sticky)}` | `q_en` | `S_DIV_CHECK` |
| `S_DIV_CHECK` | `EXIT ← EX_OVERFLOW` (fp_add: alignment of `X − Q`) | `exit_en` | `q_ovf` ? `S_RESULT` : `S_SUB_SUM` |
| `S_SUB_SUM` | – (fp_add: sum) | – | `S_SUB_ROUND` |
| `S_SUB_ROUND` | – (fp_add: normalize, round) | – | `S_SUB_CHECK` |
| `S_SUB_CHECK` | `EXIT ← EX_OVERFLOW` (`s` valid) | `exit_en` | `s_ovf` ? `S_RESULT` : `S_UPDATE` |
| `S_UPDATE` | `SF ← {TOL < |Q|, s == X, s == XP}`; `XP ← X`; `X ← s`; `ITER ← ITER+1` | `sf_en, xp_en, x_en, x_sel=1, iter_en` | `S_STEP_CHECK` |
| `S_STEP_CHECK` | `EXIT ← big_step ? EX_STALL : EX_CONV` | `exit_en` | `!big_step ∨ eq_x ∨ eq_xp` ? `S_RESULT` : `S_BOUND_CHECK` |
| `S_RESULT` | `R ← r_sel(EXIT) ? QNAN : X`; `ST ← status(EXIT)` | `r_en, st_en` | `S_DONE` |
| `S_DONE` | – | `done` | `S_IDLE` |

`busy = 1` in all states except `S_IDLE`. The only Mealy-type control signals are the
load enables and `step_en` in `S_LOAD` (gated by `din_valid`); everything else the
control decoder drives is a pure function of the state. `exit_code` depends on the
status flags, but it is register *data*, not a control signal: its enable is Moore.
`F`/`DF` load in every cycle of their wait state; the last load is the cycle with
`y_valid`, which is the one that matters. The derivative pipeline: `DA`/`KR` are loaded
in the cycle with `STEP = j`, the product `p` of `a_{j+1}·(j+1)` leaves the 2-stage
fp_mul in the cycle with `STEP = j + 3` and is written to `D[j]`, so the 6 products need
`STEP` = 0..8 (9 cycles). `COEF_SEL` changes only in `S_F_CHECK` and `S_DF_CHECK`, when
horner is empty (its last result left in the previous cycle).

## 9. FSM

State graph: `doc/fsm/equation_newton_fsm.dot` (`.svg`).

| Code | State | Code | State | Code | State |
|---|---|---|---|---|---|
| 0 | `S_IDLE` | 8 | `S_F_CHECK` | 16 | `S_SUB_SUM` |
| 1 | `S_LOAD` | 9 | `S_DF_ISSUE` | 17 | `S_SUB_ROUND` |
| 2 | `S_CHECK` | 10 | `S_DF_WAIT` | 18 | `S_SUB_CHECK` |
| 3 | `S_DERIV` | 11 | `S_DF_CHECK` | 19 | `S_UPDATE` |
| 4 | `S_DER_CHECK` | 12 | `S_DIV_INIT` | 20 | `S_STEP_CHECK` |
| 5 | `S_BOUND_CHECK` | 13 | `S_DIV_STEP` | 21 | `S_RESULT` |
| 6 | `S_F_ISSUE` | 14 | `S_DIV_ROUND` | 22 | `S_DONE` |
| 7 | `S_F_WAIT` | 15 | `S_DIV_CHECK` | | |

- **23 states, binary encoding, 5-bit state register.** Binary needs the fewest
  flip-flops (one-hot: 23); the next-state logic is not timing critical, the clock is set
  by `horner_poly6`. 21 states do the work (load, derivative, loop), `S_RESULT` writes
  the outputs from the exit code, `S_DONE` signals the end. 37 transitions.
- **One result state + exit code**, as in `equation_bisection`: keeps all control Moore
  and makes the end of a run a visible register value (`EXIT`, 3 bits) instead of 8
  result states that differ only in two constants.
- **Branches (course requirement ≥ 1):** `S_IDLE` (start), `S_LOAD` (word loop),
  `S_CHECK` (invalid), the counted loops `S_DERIV` / `S_DIV_STEP`, the wait loops
  `S_F_WAIT` / `S_DF_WAIT` (`y_valid`), and the 7 check states `S_DER_CHECK`,
  `S_BOUND_CHECK`, `S_F_CHECK`, `S_DF_CHECK`, `S_DIV_CHECK`, `S_SUB_CHECK`,
  `S_STEP_CHECK` (end or continue).
- **Loop:** `S_BOUND_CHECK … S_STEP_CHECK → S_BOUND_CHECK`, 98 cycles per pass.
- The fp_add pipeline is followed by named states (`S_DIV_CHECK` = alignment,
  `S_SUB_SUM`, `S_SUB_ROUND`) instead of a counter: 3 fixed cycles, and the state names say
  which phase of `X − Q` is in flight.
