# equation_bisection — architecture

Root of `f(x) = a6·x^6 + … + a1·x + a0` in `[a, b]` by bisection, IEEE binary32.
`f` is evaluated by the library module `horner_poly6` (`../horner_poly`). Reference
model: `python/equation_bisection_ref.py` (`bisect_bit` = bit-accurate result,
`bisect_cycles` = latency of the FSM below).

## 1. Algorithm and design goal

```
invalid  = any of a0..a6, a, b, tol is Inf/NaN                  -> INVALID
fa = f(a), fb = f(b)                     (both in flight at once)
fa overflow -> OVERFLOW;  fa = ±0 -> root a (EXACT)
fb overflow -> OVERFLOW;  fb = ±0 -> root b (EXACT)
sign fa = sign fb                                               -> NOSIGN
it = 0
loop:
    m = RNE(a + b) / 2       (overflow of a + b -> OVERFLOW)
    d = |RNE(b - a)|
    d <= |tol|               -> root m, CONVERGED
    m == a or m == b         -> root m, STALLED
    it == max_iter           -> root m, MAXITER
    fm = f(m); it = it + 1   (overflow -> OVERFLOW; fm = ±0 -> root m, EXACT)
    sign fm == sign fa ? a = m : b = m
```

**Design goal: balanced.** `horner_poly6` is the large and the slow part: its
6 fmul + 6 fadd dominate the area, its pipeline stages (2 per fmul, 3 per fadd,
target 10 ns) set the clock, and its latency of 30 cycles dominates every iteration.
What follows from this:

- **The bisection logic must not set the clock.** The midpoint and width additions use
  the pipelined `fp_add` block of `horner_poly` with the same register stages (latency
  3) instead of a combinational float adder (≈ one full fadd ≈ 3 stages deep). The
  horner `x` input is driven straight from a register (`M`), so no mux lengthens the
  first fmul stage.
- **One `fp_add` for both additions.** It is pipelined, so `a + b` and `b − a` are
  issued in two consecutive cycles and come out in two consecutive cycles: one adder,
  one extra cycle. `b − a` only flips the sign of `a` (`fp_negate`, one XOR).
- **The pipeline is used where it is free:** f(a) and f(b) are issued back-to-back
  (saves 31 cycles once). Inside the loop each step depends on the previous f(m), so
  only one evaluation is in flight (classic bisection; 4-section was declined in
  Phase 0).
- **Small surrounding datapath:** only the magnitude of `tol` (31 bits) and 8 bits of
  `max_iter` are stored, `|b − a|` is compared on the fly instead of being stored,
  of f(x) only sign / zero / overflow are kept (3 bits), the sign of f(b) is not kept
  at all (it is the opposite of f(a) while the interval brackets the root).

## 2. Number format, value range, precision

All values are IEEE binary32 with the simplifications of `horner_poly` (round to
nearest even, denormal inputs and results flushed to ±0, no Inf/NaN inputs).

| Value | Range | Register |
|---|---|---|
| `a0..a6`, `a`, `b` | finite binary32 (Inf/NaN → `invalid`) | `C0..C6`, `A`, `B` |
| `tol` | finite, sign ignored, denormal ≙ 0 | `TOL` (31 magnitude bits) |
| `max_iter` | 0 … 255 (low 8 bits of its word) | `MI` |
| `m = RNE(a+b)/2` | finite; between `a` and `b` (inclusive); `+0` if flushed | `M` |
| `a + b` | can overflow if both ends are > 1.7e38 with the same sign → `overflow` | – (fp_add pipe) |
| `d = |RNE(b − a)|` | 0 … +Inf (Inf if `|b − a|` > max; no error, Inf > every tol) | – (compared at once) |
| `f(x)` | binary32 incl. ±Inf after an overflow (→ `overflow`) | sign/zero/ovf only (`F1`, `F2`) |
| `it` | 0 … 255 | `ITER` |

- **Halving is exact** (exponent − 1) except below the smallest normal number, where
  it flushes to ±0 like every other result. `m` is the correctly rounded midpoint
  (one rounding), so `min(a,b) ≤ m ≤ max(a,b)` always holds and the interval never
  grows.
- **Comparisons without float hardware:** `d ≤ tol` is an unsigned compare of the
  31 magnitude bits (the encoding of non-negative floats is monotone, +Inf included);
  `m == a`, `m == b` are 32-bit bit-pattern compares; `f = ±0` is "exponent field 0"
  (results are canonical).
- **Precision** (Phase 1, `python3 python/equation_bisection_ref.py 1000`): for random
  polynomials with 1..6 roots in [−4, 4] the root error is ≤ tol/2 except where the
  rounded Horner evaluation gets the sign of f wrong; every error stays below
  `tol/2 + 1 ulp + γ₁₂·Σ|a_k||r|^k / |f′(r)|` (max ratio 0.967). With tol = 0 the
  result is one of the two floats around the root (`stalled`, median 0.65 ulp) or a
  point where the rounded f is exactly 0 (`exact`). The bisection itself adds no error;
  the precision limit is the conditioning of f at the root.

## 3. Interface

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `clk` | in | 1 | clock, rising edge |
| `rst` | in | 1 | asynchronous reset, active low |
| `start` | in | 1 | starts a run; sampled only in `S_IDLE` |
| `din` | in | 32 | load word, taken in `S_LOAD` when `din_valid = 1` |
| `din_valid` | in | 1 | load strobe; the host may pause between words |
| `root` | out | 32 | result (binary32), QNAN `7fc00000` on an error |
| `status` | out | 7 | one-hot: 0 converged, 1 exact, 2 maxiter, 3 nosign, 4 invalid, 5 overflow, 6 stalled |
| `iters` | out | 8 | number of f(m) evaluations |
| `done` | out | 1 | 1 for one cycle (`S_DONE`); `root`, `status`, `iters` are valid from this cycle until the next run writes them |
| `busy` | out | 1 | 1 in every state except `S_IDLE` |

37 input pins (incl. `clk`, `rst`), 49 output pins.

**Protocol.** The host raises `start` for one cycle while `busy = 0`, then delivers 11
words with `din_valid = 1`, in this order: `a0, a1, …, a6, a, b, tol, max_iter`.
`din_valid` may be low between words (the FSM waits in `S_LOAD`). After the 11th word
the computation runs without host interaction until `done`.

```
cycle      0      1    2    ...  11     12       ...    12+C
start      1
din_valid  0      1    1    ...  1
din               a0   a1   ...  max_iter
state      IDLE   LOAD ...       LOAD   S_CHECK  ...    S_DONE (done = 1)
```

**Latency** `C` = cycles from `S_CHECK` (cycle 0) to `S_DONE` (`bisect_cycles`),
`L_H = 30` (horner latency), `P = L_H + 10 = 40` cycles per iteration:

| End | `C` |
|---|---|
| `invalid` | 2 |
| f(a) overflow / f(a) = 0 | `L_H + 5` = 35 |
| f(b) overflow / f(b) = 0 / `nosign` | `L_H + 6` = 36 |
| `converged` / midpoint overflow after `it` iterations | `L_H + 12 + P·it` = 42 + 40·it |
| `stalled` / `maxiter` after `it` iterations | `L_H + 13 + P·it` = 43 + 40·it |
| `exact` at m / f(m) overflow, `iters` = n | `L_H + 5 + P·n` = 35 + 40·n |

Examples: `x² − 2` on [1, 2], tol 1e−6: C = 842 (20 iterations); tol 0: 963
(stalled after 23). Random polynomials (`latency()` in the model, 300 cases): tol 1e−3
mean 483, tol 1e−6 mean 868, tol 0 mean 943, max 1195; the upper bound is
43 + 40·255 = 10243. At 10 ns, a tol-1e−6 run takes ≈ 9 µs.

**Memory layout (flip-flops, without `horner_poly6`).**

| Register | Bits | Contents |
|---|---|---|
| `C0..C6` (`coef_storage`) | 7 × 32 = 224 | coefficients, drive `horner_poly6` `a0..a6` directly (stable during the run) |
| `A`, `B` | 2 × 32 | interval ends |
| `M` | 32 | midpoint; also the horner `x` operand (holds `a`, then `b` for the first two evaluations) |
| `TOL` | 31 | `|tol|` |
| `MI` | 8 | `max_iter` |
| `R` | 32 | `root` output |
| `ST` | 7 | `status` output |
| `ITER` | 8 | iteration counter = `iters` output |
| `WORD` | 4 | load word counter 0..10 |
| `F1` | 3 | {ovf, zero, sign} of f(a) (`sign` = `sa` for the whole run) |
| `F2` | 3 | {ovf, zero, sign} of f(b), later of f(m) |
| `INV`, `MOVF`, `WIDE` | 3 | invalid input seen; midpoint add overflowed; `tol < d` |
| `EXIT` | 4 | exit code: how the run ends (section 8), written by the check states |
| state | 5 | FSM |
| **total** | **428** | |

## 4. Abort and error criteria

| Situation | Behavior |
|---|---|
| Inf/NaN in `a0..a6`, `a`, `b` or `tol` | checked on the load bus (`fp_is_special` on `din`, words 0..9), sticky `INV`; `S_CHECK` → `S_RESULT` with `EXIT = EX_INVALID`: `root = QNAN`, `status = invalid`, `iters = 0`, no evaluation |
| f(a) or f(b) overflows | `S_FA_CHECK`/`S_FB_CHECK` → `EX_OVERFLOW` (f(a) is checked first) |
| `sign f(a) = sign f(b)` (incl. `a == b`) | `S_FB_CHECK` → `EX_NOSIGN` |
| `a + b` overflows | `S_MID_CHECK` → `EX_OVERFLOW`, `iters` = iterations done |
| f(m) overflows | `S_FM_CHECK` → `EX_OVERFLOW`, counted in `iters` |
| `b − a` overflows | no error: `d` = Inf, never `≤ tol` |
| `max_iter` reached | `S_STEP_CHECK` → `EX_MAXITER`, root = current midpoint (not an error, a flag) |
| `a > b` | allowed, the algorithm is symmetric |
| `start` while busy | ignored (`start` is only read in `S_IDLE`) |
| `din_valid` outside `S_LOAD` | ignored |
| `rst = 0` at any time | asynchronous return to `S_IDLE`, all registers 0; `horner_poly6` drops everything in flight |
| `horner_poly6` `invalid` | unreachable (inputs are checked before, `m` is always finite); output unused |

## 5. DFG

`doc/dfg/equation_bisection_dfg.dot` (`.svg`): the start-up (f(a) ‖ f(b), checks) and
one loop pass. The operation nodes are named after their datapath instance; the
`f(·)` nodes are `horner_poly6` runs (30 cycles, pipelined), the `fadd` nodes runs of
the shared `fp_add` (3 cycles, pipelined). Dashed edges are the loop-carried values
`A`, `B`, `ITER`.

## 6. Scheduling variants

The loop body is a chain: `{a+b, b−a}` → `{m, d ≤ tol, m == a/b}` → `f(m)` → sign test →
update. The only parallelism is between `a + b` and `b − a` (and their checks), and
between f(a) and f(b) at the start. `L_H = 30`, `L_A = 3` (fp_add latency).

| Variant | fp_add | Extra regs | Cycles / iteration | Start-up | Notes |
|---|---|---|---|---|---|
| ASAP, `a+b` ‖ `b−a` on 2 adders | 2 | – | 39 | 36 | −1 cycle (2.5 %) for a second fp_add (~1/12 of horner's area) |
| **ALAP-sequential on 1 pipelined adder, f(a) ‖ f(b) (chosen)** | 1 | – | **40** | **36** | one adder, issue `a+b`, then `b−a` one cycle later |
| sequential f(a) then f(b) | 1 | – | 40 | 67 | 31 cycles more, once per run, no saving in area |
| combinational midpoint fadd | 1 (comb.) | – | 36 | 36 | the float add (~3 pipeline stages deep) becomes the critical path → slower clock for everything |
| speculative: both next midpoints `(a+m)/2`, `(m+b)/2` and widths computed in the idle adder during the f(m) wait | 1 | 2 × 32 + 2 flags, wider muxes | 33 | 36 | −18 % latency, ≈ +70 FFs and mux area; the f(m) wait dominates anyway |
| 4-section (3 points per pass, Phase 0) | 1 | 4 × 32, 3 sign compares | 42 per **2** halvings | 36 | half the passes; declined in Phase 0 |

**Choice:** sequential use of one pipelined `fp_add`, f(a) and f(b) back-to-back.
It costs one cycle per iteration against two adders and nothing against a combinational
adder that would slow the clock. The start-up overlap is free (horner accepts one `x`
per cycle). The speculative variant is the best latency for its cost but adds about
70 FFs and the corresponding muxes for 18 % — out of proportion for a balanced design
whose iteration time is 75 % horner latency.

## 7. Datapath

Hand-written building blocks in `source/rtl/`, `fp_add`, `fp_is_special`, `mux2`,
`dff_reg`, `cmp_lt` and `horner_poly6` itself from `../horner_poly/source/rtl/`.

| Instance | Module | Width | Function |
|---|---|---|---|
| `u_load_decoder` | `load_decoder` | 4 → 6 | write enables from `WORD` in `S_LOAD` with `din_valid` (`load`): `coef_we`, `tol_en`, `mi_en`, `chk_en` (words 0..9); `a_en`/`b_en` = load word 7/8 or `a_upd`/`b_upd` |
| `u_word_counter` | `counter` | 4 | `WORD`: clear in `S_IDLE`, +1 per loaded word |
| `u_word_last_cmp` | `eq_const` (10) | 4 | `word_last` |
| `u_din_special` | `fp_is_special` | 32 | `din_special` |
| `u_inv_register` | `sticky_flag_register` | 1 | `INV`: clear in `S_IDLE`, set by `din_special & chk_en` (words 0..9) |
| `u_coef_storage` | `coef_storage` | 7 × 32 | `C[WORD] ← din`, outputs `c0..c6` → horner `a0..a6` |
| `u_tol_register` | `dff_en_reg` | 31 | `TOL ← din[30:0]` |
| `u_mi_register` | `dff_en_reg` | 8 | `MI ← din[7:0]` |
| `u_a_mux`, `u_b_mux` | `mux2` | 32 | `din` (load) / `M` (update) |
| `u_a_register`, `u_b_register` | `dff_en_reg` | 32 | `A`, `B` |
| `u_a_negate` | `fp_negate` | 32 | `A` or `−A` (sign XOR `neg`) → fp_add operand |
| `u_fp_add` | `fp_add` (REG 1/1/0/1) | 32 | `s = B + (±A)`, latency 3, `ovf_out` |
| `u_half` | `fp_half` | 32 | `s / 2`: exponent − 1, flush to ±0 for exponent ≤ 1 |
| `u_m_mux` | `mux4` | 32 | `half(s)` / `A` / `B` / – (input 3 = `half(s)`, unused code) |
| `u_m_register` | `dff_en_reg` | 32 | `M`, drives horner `x` directly |
| `u_movf_register` | `dff_en_reg` | 1 | `MOVF ← ovf_out` |
| `u_width_cmp` | `cmp_lt` | 31 | `tol < |s|` (`s[30:0]`) |
| `u_wide_register` | `dff_en_reg` | 1 | `WIDE ← tol < |s|` |
| `u_stall_a_cmp`, `u_stall_b_cmp` | `eq_cmp` | 32 | `m_eq_a = (M == A)`, `m_eq_b = (M == B)` |
| `u_horner` | `horner_poly` (`horner_poly6`) | 32 | `y = f(M)`, `x_valid` → `y_valid` after 30 cycles |
| `u_y_zero` | `fp_is_zero` | 32 | `y` exponent field 0 |
| `u_f1_register`, `u_f2_register` | `dff_en_reg` | 3 | `{overflow, y_zero, y[31]}` |
| `u_sign_cmp` | `eq_cmp` | 1 | `same_sign = (F1.sign == F2.sign)` |
| `u_iter_counter` | `counter` | 8 | `ITER`: clear in `S_CHECK`, +1 in `S_FM_CHECK` |
| `u_iter_max_cmp` | `eq_cmp` | 8 | `iter_max = (ITER == MI)` |
| `u_exit_register` | `dff_en_reg` | 4 | `EXIT ← exit_code` (from `u_exit_encoder`) |
| `u_status_decoder` | `status_decoder` | 4 → 7 + 2 | `EXIT` → one-hot `status` code and `r_sel` (section 8) |
| `u_r_mux` | `mux4` | 32 | `M` / `A` / `B` / QNAN, select `r_sel` from `u_status_decoder` |
| `u_r_register` | `dff_en_reg` | 32 | `R` → `root` |
| `u_st_register` | `dff_en_reg` | 7 | `ST ← status code` → `status` |
| `u_state_handler` | `equation_bisection_state_handler` | 5 | state register + next-state logic |
| `u_control_decoder` | `equation_bisection_control_decoder` | – | state → control signals (Moore) |
| `u_exit_encoder` | `equation_bisection_exit_encoder` | 6 → 4 | `chk_sel` (one-hot "check state active" from the control decoder) + status flags → `exit_code` (priority of the ends of that check state) |

Status signals to the FSM: `start`, `din_valid`, `word_last`, `inv`, `y_valid`,
`fa_ovf`, `fa_zero` (F1), `fy_ovf`, `fy_zero` (F2), `same_sign`, `movf`, `wide`,
`m_eq_a`, `m_eq_b`, `iter_max`.

**Expected critical path:** inside `horner_poly6` (fmul partial products or the fadd
alignment stage, 10 ns target). Paths of the surrounding datapath, all register to
register: `fp_add` output register → `fp_half` (8-bit decrement) → `u_m_mux` → `M`;
`s` → `cmp_lt` (31 bit) → `WIDE`; `M`/`A` → `eq_cmp` → FSM next-state logic → state
register. The fp_add stages are the same as in horner. To be confirmed by synthesis.

## 8. RT sequences

RT graph: `doc/rts/equation_bisection_rts.dot` (`.svg`), same transfers and transitions
as the table (without control signals); diamonds are the branch conditions.

Notation: `←` = load at the end of the cycle, unlisted registers hold. `s` = output of
`u_fp_add` (3 cycles after the issue), `y` = output of `u_horner`. `flags(y)` =
`{overflow, y_zero, y[31]}`.

**Exit codes.** A run ends in one of 9 ways. The check state that decides the end
writes its exit code into `EXIT`, then the single state `S_RESULT` writes `R` and `ST`
from it through `u_status_decoder`. Codes 0..6 equal the bit index of the status they
report, so the decoder is one-hot(code), or `exact` for 7 and 8:

| Code | Name | `status` | `R ←` (`r_sel`) | Written in |
|---|---|---|---|---|
| 0 | `EX_CONV` | converged | `M` (0) | `S_MID_CHECK` |
| 1 | `EX_EXACT_M` | exact | `M` (0) | `S_FM_CHECK` |
| 2 | `EX_MAXITER` | maxiter | `M` (0) | `S_STEP_CHECK` |
| 3 | `EX_NOSIGN` | nosign | QNAN (3) | `S_FB_CHECK` |
| 4 | `EX_INVALID` | invalid | QNAN (3) | `S_CHECK` |
| 5 | `EX_OVERFLOW` | overflow | QNAN (3) | `S_FA_CHECK`, `S_FB_CHECK`, `S_MID_CHECK`, `S_FM_CHECK` |
| 6 | `EX_STALL` | stalled | `M` (0) | `S_STEP_CHECK` |
| 7 | `EX_EXACT_A` | exact | `A` (1) | `S_FA_CHECK` |
| 8 | `EX_EXACT_B` | exact | `B` (2) | `S_FB_CHECK` |

`EXIT` is loaded in every visit of a check state (`exit_en` is a pure function of the
state); `exit_code` is the priority choice of that state among its ends
(`u_exit_encoder`, same conditions as the next-state logic). When the run continues
the value is simply overwritten later.

| State | Register transfers | Active control signals | Next state |
|---|---|---|---|
| `S_IDLE` | `WORD ← 0`; `INV ← 0` | `word_clr, inv_clr` | `start` ? `S_LOAD` : `S_IDLE` |
| `S_LOAD` | if `din_valid`: `C[WORD]`/`A`/`B`/`TOL`/`MI ← din` (by `WORD`), `INV ← INV ∨ special(din)` (words 0..9), `WORD ← WORD+1` | `load` (decoder: enables = `din_valid` & word), `a_sel=0, b_sel=0`, `word_en = din_valid` | `din_valid & word_last` ? `S_CHECK` : `S_LOAD` |
| `S_CHECK` | `M ← A`; `ITER ← 0`; `EXIT ← EX_INVALID` | `m_en, m_sel=1, iter_clr, exit_en` | `inv` ? `S_RESULT` : `S_FA_ISSUE` |
| `S_FA_ISSUE` | `x_valid` (x = `M` = a); `M ← B` | `x_valid, m_en, m_sel=2` | `S_FB_ISSUE` |
| `S_FB_ISSUE` | `x_valid` (x = `M` = b) | `x_valid` | `S_FAB_WAIT` |
| `S_FAB_WAIT` | `F1 ← flags(y)` | `f1_en` | `y_valid` ? `S_FB_CAPTURE` : `S_FAB_WAIT` |
| `S_FB_CAPTURE` | `F2 ← flags(y)` | `f2_en` | `S_FA_CHECK` |
| `S_FA_CHECK` | `EXIT ← fa_ovf ? EX_OVERFLOW : EX_EXACT_A` | `exit_en` | `fa_ovf ∨ fa_zero` ? `S_RESULT` : `S_FB_CHECK` |
| `S_FB_CHECK` | `EXIT ← fy_ovf ? EX_OVERFLOW : fy_zero ? EX_EXACT_B : EX_NOSIGN` | `exit_en` | `fy_ovf ∨ fy_zero ∨ same_sign` ? `S_RESULT` : `S_MID_ISSUE` |
| `S_MID_ISSUE` | issue `B + A` | `neg=0` | `S_WID_ISSUE` |
| `S_WID_ISSUE` | issue `B + (−A)` | `neg=1` | `S_ADD_WAIT` |
| `S_ADD_WAIT` | – | – | `S_MID_LOAD` |
| `S_MID_LOAD` | `M ← half(s)`; `MOVF ← ovf(s)` | `m_en, m_sel=0, movf_en` | `S_WID_LOAD` |
| `S_WID_LOAD` | `WIDE ← TOL < |s|` | `wide_en` | `S_MID_CHECK` |
| `S_MID_CHECK` | `EXIT ← movf ? EX_OVERFLOW : EX_CONV` | `exit_en` | `movf ∨ !wide` ? `S_RESULT` : `S_STEP_CHECK` |
| `S_STEP_CHECK` | `EXIT ← (m_eq_a ∨ m_eq_b) ? EX_STALL : EX_MAXITER` | `exit_en` | `m_eq_a ∨ m_eq_b ∨ iter_max` ? `S_RESULT` : `S_FM_ISSUE` |
| `S_FM_ISSUE` | `x_valid` (x = `M` = m) | `x_valid` | `S_FM_WAIT` |
| `S_FM_WAIT` | `F2 ← flags(y)` | `f2_en` | `y_valid` ? `S_FM_CHECK` : `S_FM_WAIT` |
| `S_FM_CHECK` | `ITER ← ITER+1`; `EXIT ← fy_ovf ? EX_OVERFLOW : EX_EXACT_M` | `iter_en, exit_en` | `fy_ovf ∨ fy_zero` ? `S_RESULT` : `same_sign` ? `S_UPDATE_A` : `S_UPDATE_B` |
| `S_UPDATE_A` | `A ← M` | `a_en, a_sel=1` | `S_MID_ISSUE` |
| `S_UPDATE_B` | `B ← M` | `b_en, b_sel=1` | `S_MID_ISSUE` |
| `S_RESULT` | `R ← {M, A, B, QNAN}[r_sel(EXIT)]`; `ST ← status(EXIT)` | `r_en, st_en` | `S_DONE` |
| `S_DONE` | – | `done` | `S_IDLE` |

`busy = 1` in all states except `S_IDLE`. The only Mealy-type control signals are the
load enables and `word_en` in `S_LOAD` (gated by `din_valid`); everything else the
control decoder drives is a pure function of the state. `exit_code` depends on the
status flags, but it is register *data*, not a control signal: its enable is Moore.
`F1`/`F2` load in every cycle of their wait state; the last load is the cycle with
`y_valid`, which is the one that matters. `S_FB_CAPTURE` needs no `y_valid` test: f(b)
was issued one cycle after f(a), so it leaves the pipeline exactly one cycle after it.

## 9. FSM

State graph: `doc/fsm/equation_bisection_fsm.dot` (`.svg`).

| Code | State | Code | State | Code | State |
|---|---|---|---|---|---|
| 0 | `S_IDLE` | 8 | `S_FB_CHECK` | 16 | `S_FM_ISSUE` |
| 1 | `S_LOAD` | 9 | `S_MID_ISSUE` | 17 | `S_FM_WAIT` |
| 2 | `S_CHECK` | 10 | `S_WID_ISSUE` | 18 | `S_FM_CHECK` |
| 3 | `S_FA_ISSUE` | 11 | `S_ADD_WAIT` | 19 | `S_UPDATE_A` |
| 4 | `S_FB_ISSUE` | 12 | `S_MID_LOAD` | 20 | `S_UPDATE_B` |
| 5 | `S_FAB_WAIT` | 13 | `S_WID_LOAD` | 21 | `S_RESULT` |
| 6 | `S_FB_CAPTURE` | 14 | `S_MID_CHECK` | 22 | `S_DONE` |
| 7 | `S_FA_CHECK` | 15 | `S_STEP_CHECK` | | |

- **23 states, binary encoding, 5-bit state register.** Binary needs the fewest
  flip-flops (one-hot: 23); the next-state logic is not timing critical, the clock is
  set by `horner_poly6`. 21 states do the work (load, start-up, loop), `S_RESULT`
  writes the outputs from the exit code, `S_DONE` signals the end.
- **Why one result state + exit code** (decision of Phase 2): one Moore result state per
  end (9 states, each a fixed `R` source and status constant) was the first draft; it
  needs no extra register but inflates the FSM with states that differ only in two
  constants. Writing `R`/`ST` directly on the exit transitions (22 states) would make
  `r_en`, `r_sel`, `st_en`, `st_code` Mealy signals. The exit code keeps the control
  Moore, makes the end of a run a separate, visible value (`EXIT`, decoded by
  `u_status_decoder`) and costs 4 FFs.
- **Branches (course requirement ≥ 1):** `S_IDLE` (start), `S_LOAD` (word loop),
  `S_CHECK` (invalid), the wait loops `S_FAB_WAIT`/`S_FM_WAIT` (`y_valid`),
  `S_FA_CHECK`, `S_FB_CHECK`, `S_MID_CHECK`, `S_STEP_CHECK` (end or continue),
  `S_FM_CHECK` (3-way: end / update a / update b).
- **Loop:** `S_MID_ISSUE … S_UPDATE_A/B → S_MID_ISSUE`, 40 cycles per pass.
