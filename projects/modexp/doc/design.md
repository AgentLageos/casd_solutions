# modexp — architecture

`r = b^e mod n`, unsigned, `WIDTH = 32` (parameter). Reference model:
`python/modexp_ref.py` (`modexp_bit` = bit-accurate, `modexp_cycles` = latency of
the FSM below).

## 1. Algorithm and design goal

**Left-to-right square-and-multiply.** With `e = (e_k … e_0)`, `e_k = 1`:

```
R = b mod n
for i = k-1 .. 0:
    R = R·R mod n          square
    if e_i: R = R·b mod n  multiply
```

**Modular multiplication `x·y mod n` (interleaved shift-add, Blakley).** For `x < n`:

```
P = 0
for i = WIDTH-1 .. 0:
    P = 2P;      if P >= n: P = P - n
    if y_i:  P = P + x;  if P >= n: P = P - n
```

No full product (`2·WIDTH` bits) and no divider are needed. Each iteration needs
only additions, subtractions and a comparison.

**Design goal: small area.** This decides every architectural question:

- **One modular multiplier** for square, multiply and the pre-reduction
  `b mod n = modmul(1, b)` (bits of `b` shifted in, `1` added per one-bit, which is
  exactly restoring division's remainder recurrence). No separate divider.
- **One adder/subtractor** (`WIDTH+2` bits) for all of `2P-n`, `P+x`, `P-n`. The
  comparison `P >= n` is the sign bit of `P - n`, so no extra comparator.
- **Bit-serial** in `y` (radix 2), the FSM schedules the three operations into
  separate cycles.
- **8-bit serial I/O** instead of 3×32 input and 32 output pins.
- **Binary state encoding** (5 FFs instead of 21 for one-hot).

The cost is latency: about 2000–4200 cycles per exponentiation (section 3).

## 2. Number format, value range, precision

| Value | Range | Bits | Register |
|---|---|---|---|
| `n` | `2 … 2^32-1` (0, 1 → error) | 32 | `N` |
| `e` | `0 … 2^32-1` | 32 | `E` |
| `b` | `0 … 2^32-1` (≥ n allowed) | 32 | `Y` during load, then reduced into `B` |
| `b' = b mod n` | `0 … n-1` | 32 | `B` |
| `R` | `0 … n-1` | 32 | `R` |
| `P` after a conditional subtraction | `0 … n-1` | 32 | `P` |
| `2P`, `P + x` (before cond. subtraction) | `0 … 2n-2` | **33** | `P` (33 bit) |
| `2P - n`, `P + x - n` | `-n … n-2` | **34** (sign) | adder output |

- **Unsigned integers, exact arithmetic.** There is no rounding and the absolute
  error is 0. The Phase 1 run (`python3 python/modexp_ref.py`, 2000 random vectors)
  gave 0 mismatches against `pow(b, e, n)`.
- **No overflow possible.** Before every doubling, `P < n` holds, so `2P < 2n`.
  Likewise `P + x < 2n`, because `P, x < n`. Both fit 33 bits. The model asserts this
  bound, and the largest value seen in the random run was `0x1fff70650` (33 bits),
  so the bound is tight.
- **Sign bit.** The subtraction is done in 34 bits; bit 33 = 1 means "negative", i.e.
  `P < n`, and the old value is kept. During `S_MM_ADD` the sum is `< 2^33`, so bit 33
  is 0 and the same sign-controlled mux simply passes the sum (section 7).

## 3. Interface

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `clk` | in | 1 | clock, rising edge |
| `rst` | in | 1 | asynchronous reset, active low |
| `start` | in | 1 | starts an operation; sampled only in `S_IDLE` |
| `din` | in | 8 | input byte, sampled in the 12 cycles after `start` |
| `dout` | out | 8 | result byte, valid while `dout_valid = 1` |
| `dout_valid` | out | 1 | 1 in the 4 output cycles (`S_OUT`) |
| `done` | out | 1 | 1 for one cycle (`S_DONE`) after the last result byte |
| `error` | out | 1 | `n < 2`; valid from the first `dout_valid` cycle until the next operation |

**Protocol.** The host raises `start` for one cycle while the module is in
`S_IDLE`. In the following 12 cycles it drives `din` with `n`, `e` and `b`, each
MSB byte first:

```
cycle   0      1..4         5..8         9..12        ...   L-4..L-1        L
start   1      0 ...
din     -      n3 n2 n1 n0  e3 e2 e1 e0  b3 b2 b1 b0
dout                                                        r3 r2 r1 r0
dout_valid                                                  1  1  1  1
done                                                                        1
```

**Latency.** `L` is the number of cycles from the `start` cycle to `done`
(`modexp_cycles` in the model). With `C(y) = 32 + 2·popcount(y)` cycles per
modular multiplication:

for `e ≠ 0` with MSB position `k`:

`L = 13 + [2 + C(b)] + (32 - k) + 1 + Σ_{i<k} ([2 + C(R)] + e_i·[2 + C(R²)] + 1) + 5`

| Case | `L` (cycles) |
|---|---|
| `n < 2` (error) | 19 |
| `e = 0` | 85 + 2·popcount(b) |
| random 32-bit vectors (2000) | min 2039, mean 2981, max 3713 |
| `b = n-1 = e = 2^32-2` | 4239 |
| upper bound (all operands all-ones in every step, not reachable) | 6318 |

At 20 ns this is about 60 µs per exponentiation on average.

**Memory layout (flip-flops).**

| Register | Bits | Contents |
|---|---|---|
| `N` | 32 | modulus `n` |
| `E` | 32 | exponent, shifted left; `E[31]` = current exponent bit |
| `Y` | 32 | `b` after loading; multiplier `y` of the running modmul (shifted left, `Y[31]` = current bit) |
| `B` | 32 | `b' = b mod n` |
| `R` | 32 | running result; shifted left by 8 during output (`dout = R[31:24]`) |
| `P` | 33 | modmul accumulator |
| `step` | 5 | bit counter of the modmul / byte counter for load and output |
| `exp` | 5 | exponent position counter (bit position = 31 - `exp`) |
| `err` | 1 | error flag |
| state + mode | 5 + 2 | FSM state, return mode of the modmul |
| **total** | **211** | |

During loading, `N`, `E` and `Y` form one 96-bit shift chain that shifts 8 bits per
cycle (`din → Y → E → N`). After 12 bytes `n` is in `N`, `e` in `E` and `b` in `Y`,
exactly where the computation needs them, without any load muxes on `N`.

## 4. Abort and error criteria

| Situation | Behavior |
|---|---|
| `n = 0` or `n = 1` | `S_CHECK` → `S_ERROR`: `err = 1`, `R = 0`, the 4 output bytes are 0, `done` follows. No computation. |
| `b ≥ n` | allowed, reduced to `b mod n` (`S_RED_*`) |
| `e = 0` | `r = 1` (`S_RES_ONE`); valid because `n ≥ 2` |
| `start` while busy | ignored; `start` is only evaluated in `S_IDLE` |
| `rst = 0` at any time | asynchronous return to `S_IDLE`, all registers 0, outputs 0 |
| `din` outside the 12 load cycles | ignored |

## 5. DFG

- `doc/dfg/modexp_dfg.dot` (`.svg`): exponent level. It shows the error branch, the
  pre-reduction, the MSB scan, and the loop with the conditional multiply. The
  `MODMUL` nodes are runs of the shared multiplier.
- `doc/dfg/modexp_mm_dfg.dot` (`.svg`): one step of the modular multiplication with
  its operators (`<<1`, `-`, sign mux, `+`, `-`, sign mux), grouped by the cycle
  (`S_MM_DBL`, `S_MM_ADD`, `S_MM_SUB`) the chosen schedule puts them in.

## 6. Scheduling variants

**Within one modmul step** the operations form a chain:
`2P → 2P-n → sel → +x → -n → sel`. The `+x`, `-n` part only exists if `y_i = 1`. ASAP
and ALAP are the same here, because each operation depends on the previous one. The
variants differ in how many adders work on the chain at once:

| Variant | Adders (34 bit) | Cycles per step | Cycles per modmul (32 bit) | Critical path |
|---|---|---|---|---|
| **A: 1 shared addsub, 1 op per cycle (chosen)** | 1 | 1 (y_i=0) / 3 (y_i=1) | 32 + 2·popcount(y), avg. 64 | 1 adder + 2 mux |
| B: chained in one cycle | 3 | 1 | 32 | 3 adders + 3 mux in series |
| C: precompute `2P+{0,x}-{0,n,2n}` in parallel, select | 4–5 | 1 | 32 | 1 adder (3-input) + wide mux |

**At exponent level** (`MODMUL` nodes):

- **ASAP:** the pre-reduction `b mod n` and the MSB scan of `e` don't depend on each
  other. ASAP starts both right after loading. They use different resources (the
  adder and `step` for one, `E` and `exp` for the other), so they could run in
  parallel and save up to 32 cycles. That would need two concurrent control
  threads.
- **ALAP:** the reduction is placed just before its first use, i.e. after the scan.
  This is the sequential order of the chosen FSM: one thread, simpler control.
- **Right-to-left variant:** `R = R·B if e_i; B = B·B` makes square and multiply
  independent, so with two multipliers both run in the same step. Latency is
  roughly halved, at about twice the datapath area.

| Exponent-level variant | Modmul units | Latency (random, cycles) | Area |
|---|---|---|---|
| **sequential, L-to-R, ALAP reduction (chosen)** | 1 | ≈ 2981 | 1× |
| L-to-R, ASAP reduction ‖ scan | 1 | ≈ 2981 − (32−k) | 1× + control |
| R-to-L, square ‖ multiply | 2 | ≈ 2300 (estimate: 32 × one modmul + overhead) | ≈ 2× datapath |

**Choice:** variant A, sequential L-to-R. It is the smallest datapath: one 34-bit
addsub, no wide muxes, no second multiplier. The latency cost is acceptable for the
area goal.

## 7. Datapath

`W = WIDTH = 32`, `CW = $clog2(W) = 5`. The shifts are wiring only (concatenations
in the top).

| Instance | Module | Width | Function |
|---|---|---|---|
| `u_n_register` | `dff_en_reg` | 32 | `N ← {N[23:0], E[31:24]}` (load chain) |
| `u_e_mux` | `mux2` | 32 | `{E[23:0], Y[31:24]}` (load) / `{E[30:0], 0}` (shift 1) |
| `u_e_register` | `dff_en_reg` | 32 | `E` |
| `u_y_mux` | `mux_n` (N=3) | 32 | `{Y[23:0], din}` / `{Y[30:0], 0}` / `R` |
| `u_y_register` | `dff_en_reg` | 32 | `Y` |
| `u_b_register` | `dff_en_reg` | 32 | `B ← P[31:0]` |
| `u_r_mux` | `mux_n` (N=5) | 32 | `P[31:0]` / `B` / `{R[23:0], 0x00}` / `0` / `1` |
| `u_r_register` | `dff_en_reg` | 32 | `R` |
| `u_x_mux` | `mux_n` (N=3) | 32 | modmul operand `x`: `1` / `R` / `B`, select = `mode` (no decoding) |
| `u_a_mux` | `mux2` | 33 | adder operand A: `P` / `{P[31:0], 0}` (= 2P) |
| `u_b_mux` | `mux2` | 32 | adder operand B: `x` / `N` |
| `u_addsub` | `addsub` | 34 | `s = A + (sub ? ~B : B) + sub`, zero-extended operands |
| `u_csub_mux` | `mux2` | 33 | `s[33] ? A : s[32:0]` (cond. subtraction; passes the sum in add mode) |
| `u_p_mux` | `mux2` | 33 | `csub` / `0` (clear) |
| `u_p_register` | `dff_en_reg` | 33 | `P` |
| `u_step_counter` | `counter` | 5 | clear, enable |
| `u_step_last_cmp` | `eq_const` (31) | 5 | `step_last = (step == W-1)` |
| `u_byte_last_cmp` | `eq_const` (3) | 5 | `byte_last = (step == W/8-1)` |
| `u_exp_counter` | `counter` | 5 | clear, enable |
| `u_exp_last_cmp` | `eq_const` (31) | 5 | `exp_last = (exp == W-1)`, i.e. bit position 0 |
| `u_n_lt2_cmp` | `eq_const` (0) | 31 | `n_lt2 = (N[31:1] == 0)` |
| `u_err_register` | `dff_en_reg` | 1 | `err ← n_lt2` in `S_CHECK` |
| `u_state_handler` | `modexp_state_handler` | – | state + mode register, next-state logic |
| `u_control_decoder` | `modexp_control_decoder` | – | state → control signals (Moore) |

Status signals to the FSM: `start`, `n_lt2`, `e_msb = E[31]`, `y_msb = Y[31]`,
`step_last`, `byte_last`, `exp_last`. Outputs: `dout = R[31:24]`, `error = err`,
`dout_valid` and `done` come from the decoder.

**Critical path (expected):** `P` → `u_a_mux` → `u_addsub` (34-bit carry chain) →
`s[33]` → `u_csub_mux` select → `u_p_mux` → `P`. The clock is 20 ns
(`syn/sdc/modexp.sdc`); synthesis and layout will give the real slack.

## 8. RT sequences

RT graph: `doc/rts/modexp_rts.dot` (`.svg`), same register transfers and transitions as the
table below (without control signals); diamonds are the branch conditions, so all 39
transitions of the FSM graph appear.

Notation: `←` = register load at the end of the cycle. Registers not listed hold
their value. Control signal names are those of `modexp_control_decoder`. `mode`
selects the target after a modmul: `→ DONE(mode)` = `S_RED_DONE` / `S_SQ_DONE` /
`S_MUL_DONE`.

| State | Register transfers | Active control signals | Next state |
|---|---|---|---|
| `S_IDLE` | `step ← 0` | `step_clr` | `start` ? `S_LOAD_N` : `S_IDLE` |
| `S_LOAD_N` | `{N,E,Y} ← {N,E,Y}<<8 \| din`; `step ← byte_last ? 0 : step+1` | `n_en, e_en, e_sel=0, y_en, y_sel=0, step_en, step_clr=byte_last` | `byte_last` ? `S_LOAD_E` : `S_LOAD_N` |
| `S_LOAD_E` | as `S_LOAD_N` | as `S_LOAD_N` | `byte_last` ? `S_LOAD_B` : `S_LOAD_E` |
| `S_LOAD_B` | as `S_LOAD_N` | as `S_LOAD_N` | `byte_last` ? `S_CHECK` : `S_LOAD_B` |
| `S_CHECK` | `err ← n_lt2`; `exp ← 0` | `err_en, exp_clr, step_clr` | `n_lt2` ? `S_ERROR` : `S_RED_INIT` |
| `S_ERROR` | `R ← 0` | `r_en, r_sel=3, step_clr` | `S_OUT` |
| `S_RED_INIT` | `P ← 0`; `mode ← RED`; `step ← 0` | `p_en, p_clr, step_clr` | `S_MM_DBL` |
| `S_MM_DBL` | `P ← csub(2P - N)`; `Y ← Y<<1`; if `!y_msb`: `step ← step+1` | `a_shl, sub, p_en, y_en, y_sel=1, step_en=!y_msb` | `y_msb` ? `S_MM_ADD` : (`step_last` ? DONE(mode) : `S_MM_DBL`) |
| `S_MM_ADD` | `P ← P + x` | `p_en, x_sel(mode)` | `S_MM_SUB` |
| `S_MM_SUB` | `P ← csub(P - N)`; `step ← step+1` | `sub, p_en, step_en` | `step_last` ? DONE(mode) : `S_MM_DBL` |
| `S_RED_DONE` | `B ← P` | `b_en, step_clr` | `S_EXP_SCAN` |
| `S_EXP_SCAN` | if `!e_msb & !exp_last`: `E ← E<<1`, `exp ← exp+1` | `e_en, e_sel=1, exp_en` (both `= !e_msb & !exp_last`), `step_clr` | `e_msb` ? `S_EXP_INIT` : (`exp_last` ? `S_RES_ONE` : `S_EXP_SCAN`) |
| `S_RES_ONE` | `R ← 1` | `r_en, r_sel=4, step_clr` | `S_OUT` |
| `S_EXP_INIT` | `R ← B`; if `!exp_last`: `E ← E<<1`, `exp ← exp+1` | `r_en, r_sel=1, e_en, e_sel=1, exp_en` (`= !exp_last`), `step_clr` | `exp_last` ? `S_OUT` : `S_SQ_INIT` |
| `S_SQ_INIT` | `Y ← R`; `P ← 0`; `mode ← SQ`; `step ← 0` | `y_en, y_sel=2, p_en, p_clr, step_clr` | `S_MM_DBL` |
| `S_SQ_DONE` | `R ← P` | `r_en, r_sel=0, step_clr` | `e_msb` ? `S_MUL_INIT` : `S_EXP_NEXT` |
| `S_MUL_INIT` | `Y ← R`; `P ← 0`; `mode ← MUL`; `step ← 0` | `y_en, y_sel=2, p_en, p_clr, step_clr` | `S_MM_DBL` |
| `S_MUL_DONE` | `R ← P` | `r_en, r_sel=0, step_clr` | `S_EXP_NEXT` |
| `S_EXP_NEXT` | if `!exp_last`: `E ← E<<1`, `exp ← exp+1` | `e_en, e_sel=1, exp_en` (`= !exp_last`), `step_clr` | `exp_last` ? `S_OUT` : `S_SQ_INIT` |
| `S_OUT` | `dout = R[31:24]`; `R ← R<<8`; `step ← step+1` | `dout_valid, r_en, r_sel=2, step_en` | `byte_last` ? `S_DONE` : `S_OUT` |
| `S_DONE` | – | `done, step_clr` | `S_IDLE` |

`x_sel(mode)`: `RED → 1`, `MUL → B`, `SQ → R`. In the multiply, `y = R` (the
copy in `Y`) and `x = B`. In the square, `y` is the copy of `R` in `Y` and `x = R`
itself, which stays constant during the modmul. `step` is cleared in every state
that does not count. This guarantees `step = 0` on entry to `S_LOAD_*`, `S_MM_DBL`
and `S_OUT`.

The only Mealy-type control signals are `step_en` in `S_MM_DBL` and the
`E`/`exp` enables in `S_EXP_*`; they depend on the status inputs `y_msb`/`e_msb`/
`exp_last`. All others are pure functions of the state.

## 9. FSM

State graph: `doc/fsm/modexp_fsm.dot` (`.svg`).

| Code | State | Code | State | Code | State |
|---|---|---|---|---|---|
| 0 | `S_IDLE` | 7 | `S_MM_DBL` | 14 | `S_SQ_INIT` |
| 1 | `S_LOAD_N` | 8 | `S_MM_ADD` | 15 | `S_SQ_DONE` |
| 2 | `S_LOAD_E` | 9 | `S_MM_SUB` | 16 | `S_MUL_INIT` |
| 3 | `S_LOAD_B` | 10 | `S_RED_DONE` | 17 | `S_MUL_DONE` |
| 4 | `S_CHECK` | 11 | `S_EXP_SCAN` | 18 | `S_EXP_NEXT` |
| 5 | `S_ERROR` | 12 | `S_RES_ONE` | 19 | `S_OUT` |
| 6 | `S_RED_INIT` | 13 | `S_EXP_INIT` | 20 | `S_DONE` |

- **21 states, binary encoding, 5-bit state register.** Binary needs the fewest
  flip-flops, which serves the area goal. The next-state logic is small either way,
  and the 20 ns clock is set by the datapath (adder), not by the FSM.
- **`mode` register** (2 bits, `RED=0`, `SQ=1`, `MUL=2`). It is part of the state
  handler and works as the return address of the shared multiplier subroutine
  `S_MM_DBL/ADD/SUB`. Without it, those three states would have to exist three
  times (27 states, larger next-state logic).
- **Branches (course requirement ≥ 1):**
  - `S_CHECK`: error or compute.
  - `S_MM_DBL`: `y_msb`, and the return by `mode`.
  - `S_MM_SUB`: return by `mode`.
  - `S_EXP_SCAN`: three-way, MSB found / `e = 0` / keep scanning.
  - `S_EXP_INIT` and `S_EXP_NEXT`: last bit or not.
  - `S_SQ_DONE`: exponent bit, i.e. multiply or not.
  - Loops in `S_LOAD_*` and `S_OUT`.
