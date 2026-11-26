# horner_poly — architecture

`y = f(x) = a_N·x^N + … + a_1·x + a_0` in floating point, degree N fixed per
generated instance (default 6), format `FpFormat(E, M)` (default binary32:
E = 8, M = 23, W = 32, significand P = M+1 = 24 bits). Reference model:
`python/horner_poly_ref.py` (`horner_bit` = bit-accurate).

This is a library module (parent: Newton's method module). There is no FSM: the
control is a valid shift register, a busy OR and the output muxes (decision in
`doc/log.md`, Phase 0). Sections 8/9 describe the pipeline instead of RT sequences
of an FSM.

## 1. Algorithm and design goal

**Horner's method**, one fmul and one fadd per step, each rounded (no FMA):

```
acc_0 = a_N
step k = 1..N:   p_k   = fmul(acc_{k-1}, x)
                 acc_k = fadd(p_k, a_{N-k})
y = acc_N
```

**Design goal: high speed** (throughput). This decides:

- **One operator pair per Horner step** (N fmul + N fadd), no sharing, no operand muxes.
- **Pipelined**: registers inside the operators at fixed *cut points* (section 6). The
  number of registers per fmul (`S_M`) and per fadd (`S_A`) are generator options, so
  every instance takes one new `x` per cycle and the parent chooses the clock period
  against the latency in cycles, `L = N·(S_M + S_A)`.
- **Parallel I/O**: every coefficient has its own port, read directly by its stage.
- **Free-running pipeline**: no enables and no stall; empty slots carry garbage that
  is marked by `valid = 0`.
- Cost: area. N full float operators plus about 2600 pipeline flip-flops at the default
  (section 3).

## 2. Number format, value range, precision

IEEE 754 encoding, `FpFormat(E, M)`, bias `B = 2^(E-1) - 1`. Simplifications (same
in model and RTL): round to nearest even; denormal inputs read as ±0; results below
the smallest normal number after rounding flushed to ±0 (sign of the exact result);
results with biased exponent ≥ 2^E − 1 after rounding → ±Inf + overflow; Inf/NaN
inputs → `invalid`.

| Value (binary32) | Range / encoding | Width in the datapath |
|---|---|---|
| `x`, `a_k`, `p_k`, `acc_k`, `y` | ±[2^−126, (2−2^−23)·2^127], ±0, ±Inf (only after overflow) | W = 32 packed |
| significand (hidden bit made explicit) | [1, 2) | P = 24 |
| fmul: partial products `sig_a · sig_x[11:0]`, `sig_a · sig_x[23:12]` | < 2^36 | 2 × 36 |
| fmul: product `sig_a · sig_x` | [1, 4) · 2^46 | 2P = 48 |
| fmul: biased exponent `e_a + e_x − B (+1 normalize, +1 round)` | −125 … 383 | E+2 = 10, signed |
| fadd: aligned small significand + guard, round, sticky | | P+3 = 27 |
| fadd: sum/difference incl. carry | [0, 2^28) | P+4 = 28 |
| fadd: exponent after normalization (`e_big + 1` … `e_big − 26`) | −25 … 255 | E+2 = 10, signed |

Precision (Phase 1, `python3 python/horner_poly_ref.py`, 5000 vectors per set):
coefficients and x uniform in [−1, 1]: mean 1.12 ulp, max 401 ulp, but max
2.45·u·Σ|a_k||x|^k. Large ulp errors come only from cancellation, and the error stays well
within the Horner bound 2N·u·Σ|a_k||x|^k. The ill-conditioned (x−1)^6 example
gives −5.96e−7 instead of 1e−18 for exactly this reason. This is a property of
binary32 Horner, not of the hardware.

Why three extra bits in the fadd: if the exponent difference is d ≥ 2, the sum loses
at most one leading bit, so guard + round + sticky determine RNE exactly. If d ≤ 1,
at most one bit is shifted out and the 3 extra bits hold it exactly, so a big left
shift after cancellation is exact. In the fmul the full 48-bit product is kept, so
rounding is exact anyway.

## 3. Interface

Generated top `horner_poly` (name changeable with `--name`), N = 6, W = 32:

| Port | Dir | Width | Meaning |
|---|---|---|---|
| `clk` | in | 1 | clock, rising edge |
| `rst` | in | 1 | asynchronous reset, active low, clears all pipeline registers |
| `x_valid` | in | 1 | `x` is valid in this cycle (one new x per cycle possible) |
| `x` | in | W | argument |
| `a0` … `aN` | in | W each | coefficients, read directly; must be stable while `busy` or `x_valid` |
| `y_valid` | out | 1 | `y`, `overflow`, `invalid` belong to the x given exactly L cycles earlier |
| `y` | out | W | f(x); QNAN (0x7fc00000) if `invalid` |
| `overflow` | out | 1 | some fmul/fadd of this evaluation overflowed, y = ±Inf (0 if `invalid`) |
| `invalid` | out | 1 | x or some a_k is Inf/NaN |
| `busy` | out | 1 | an evaluation is in flight (any valid bit in the pipeline) |

The generator also writes `source/rtl/genout/horner_poly<N>/horner_poly_config.vh` with `` `define ``s
for N, E, M, W and L, plus the same values for the Makefiles and `gen_vectors.py`, so the
parent module and the testbenches don't hardcode them.

**Protocol.** No handshake back to the parent: `y_valid` follows `x_valid` exactly L
cycles later. Gaps (bubbles) are fine. With L = 0 (`S_M = S_A = 0`) the module is
combinational and `y_valid = x_valid` in the same cycle.

```
cycle      0    1    2   ...  L    L+1  L+2
x_valid    1    1    0        0    0    0
x          x0   x1   -
y_valid    0    0    0        1    1    0
y                             f(x0) f(x1)
busy       1    1    1   ...  1    1    0     (1 while x0 or x1 is in a register)
```

**Latency and throughput** (N = 6):

| `S_M` / `S_A` | Registers per step | L (cycles) | Note |
|---|---|---|---|
| 0 / 0 | 0 | 0 | combinational, period ≈ 6 × (fmul + fadd) |
| 1 / 1 | 2 | 12 | |
| 2 / 3 (default) | 5 | 30 | target 10 ns, to be confirmed by synthesis (Phase 6) |
| 3 / 4 (max) | 7 | 42 | |

Throughput is one evaluation per cycle for every setting.

**Flip-flops (default, binary32).** Contents of each cut register (section 6):

| Cut | Contents | Bits |
|---|---|---|
| `PP` (fmul) | 2 partial products (2×36), sign, exponent (10), zero, inf, ovf | 86 |
| `PROD` (fmul) | product (48), sign, exponent (10), zero, inf, ovf | 62 |
| `MOUT` (fmul, unused at default) | packed p (32), ovf | 33 |
| `ALIGN` (fadd) | big significand (24), aligned small (27), exponent (8), sign, eff_sub, inf, zero sign, ovf | 64 |
| `SUM` (fadd, unused at default) | sum (28), exponent (8), sign, inf, zero sign, ovf | 40 |
| `NORM` (fadd, unused at default) | normalized (27), exponent (10), sign, inf, zero, ovf | 41 |
| `AOUT` (fadd) | packed acc (32), ovf | 33 |

Default per step `PP + PROD + ALIGN + SUM + AOUT` = 86+62+64+40+33 = 285 bits, × 6 =
1710. Plus the x delay line, (N−1)·(S_M+S_A)·W = 5·5·32 = 800, and the valid and
x_invalid shift register, 2·L = 60, gives **≈ 2570 flip-flops**. The x delay line is the
price of streaming: every evaluation in flight needs its own x in every step.

## 4. Abort and error criteria

| Situation | Behavior |
|---|---|
| x is Inf/NaN | `x_invalid` computed at the input, carried along with `valid`; at the output y = QNAN, `invalid` = 1, `overflow` = 0. The datapath computes garbage meanwhile, which the output mux discards |
| some a_k is Inf/NaN | detected at the output from the coefficient ports (they are stable while busy): same as above |
| overflow in some fmul/fadd | ±Inf propagates (Inf·x = Inf, Inf + a = Inf), sticky `ovf` bit through all stages, `overflow` = 1 |
| underflow | flushed to ±0, no flag |
| denormal x or a_k | read as ±0 (sign kept) |
| `rst` = 0 | asynchronous, all registers 0: evaluations in flight are dropped (no `y_valid` for them) |
| coefficients change while `busy` | evaluations in flight get undefined results (mix of old and new coefficients). The parent must wait for `busy` = 0 (pipeline drain, ≤ L cycles) |
| `x_valid` gaps | allowed, no effect on other evaluations |

## 5. DFG and scheduling variants

`doc/dfg/horner_poly_dfg.dot` (`.svg`): the Horner DFG for N = 6, a chain of 12
operations. Every operation depends on the previous one, so **ASAP = ALAP**: there
is no mobility, and the critical path is the whole chain (2N operations).

`doc/dfg/horner_poly_estrin_dfg.dot` (`.svg`): Estrin's scheme as the parallel
alternative: `(a_1x+a_0) + (a_3x+a_2)x² + ((a_5x+a_4) + a_6x²)x⁴`. Here ASAP and ALAP
differ: x⁴ = (x²)² has mobility 1 (ASAP in level 2, ALAP in level 3).

Variants for N = 6 (operation delays: m = fmul, a = fadd):

| Variant | fmul | fadd | Latency | Throughput | Period | Notes |
|---|---|---|---|---|---|---|
| A: combinational Horner (ASAP, 1 control step) | 6 | 6 | 0 cycles (6m+6a) | 1 / cycle | 6m+6a | slowest clock |
| B: resource-constrained, 1 fmul + 1 fadd shared, FSM | 1 | 1 | 12 cycles | 1 / 12 cycles | max(m, a) | smallest; needs FSM, operand muxes, acc register |
| C: one register per Horner step | 6 | 6 | 6 cycles | 1 / cycle | m+a | |
| **D: pipelined Horner, cut points inside the operators (chosen)** | 6 | 6 | 30 cycles (default) | 1 / cycle | ≈ (m+a)/5 | generator chooses depth, A and C are special cases (`S_M+S_A` = 0 / 1) |
| E: Estrin, pipelined | 8 | 6 | 3 levels (m+a) + 1 m | 1 / cycle | as D | about half the latency, 2 more fmul, different rounding (not the Horner model), more complex generator |

**Choice: D.** It fits the high-speed goal (one result per cycle, short period). It
is also the generalization of A and C, so the generator covers all three with one
structure, and the parent (Newton, which is latency-bound) can pick a shallow
pipeline. B contradicts the speed goal. E would lower the latency for Newton, but it
needs more multipliers and computes different rounded results than Horner; it is a
possible later generator option (`--scheme estrin`, not planned now).

## 6. Operators and cut points

`doc/dfg/horner_poly_ops_dfg.dot` (`.svg`): the sub-operations of one Horner step and
the 7 possible cut points.

**fmul** (`fp_mul`), phases:

| Phase | Work | Cut after it (parameter) |
|---|---|---|
| `MP` | unpack a and x (zero = exponent 0, inf = exponent all ones), sign = s_a ⊕ s_x, exponent e_a + e_x − B, two partial products sig_a · sig_x[lo], sig_a · sig_x[hi] | `REG_PP` |
| `MS` | product = pp_hi·2^⌈P/2⌉ + pp_lo (2P-bit adder) | `REG_PROD` |
| `MR` | normalize (product ≥ 2: take the upper P bits, exponent + 1), guard/sticky, `fp_round`, special select: zero → ±0, inf → ±Inf | `REG_MOUT` |

**fadd** (`fp_add`), phases:

| Phase | Work | Cut after it (parameter) |
|---|---|---|
| `AS` | unpack (denormal → significand 0), compare magnitudes {e, m}, swap so that big ≥ small, d = e_big − e_small, align: small >> d into P+3 bits with sticky, eff_sub = s_big ⊕ s_small, zero sign = s_p ∧ s_a, inf = p is Inf | `REG_ALIGN` |
| `AA` | sum = big·8 ± aligned small (P+4 bits, ≥ 0 because big ≥ small) | `REG_SUM` |
| `AN` | lzc of the sum; carry → shift right 1 (sticky kept), exponent + 1; else shift left by lzc − 1, exponent − (lzc − 1); zero = (sum == 0) | `REG_NORM` |
| `AR` | `fp_round` (RNE on bit 2 = guard, bits 1..0 = sticky), special select: zero → sign = zero sign (covers +0 for x − x and −0 for (−0)+(−0)), inf → ±Inf | `REG_AOUT` |

A zero operand needs no special path in the fadd. Its significand is 0, so the other
operand passes through the adder unchanged (exponent difference large, nothing to
round). Only the zero result and Inf need the special select.

**Presets** (generator options → cut parameters):

| `--mul-stages` | fmul cuts | `--add-stages` | fadd cuts |
|---|---|---|---|
| 0 | – | 0 | – |
| 1 | PROD | 1 | AOUT |
| 2 (default) | PP, PROD | 2 | SUM, AOUT |
| 3 | PP, PROD, MOUT | 3 (default) | ALIGN, SUM, AOUT |
| | | 4 | ALIGN, SUM, NORM, AOUT |

Default stages of one Horner step: `[MP] [MS] [MR + AS] [AA] [AN + AR]`. The cut
choice is an estimate (multiplier ≈ largest block, then the align and normalize
shifters). It will be checked with synthesis of single configurations on the cluster
(Phase 6) and the presets will be adjusted if a stage dominates. The presets live in
the generator only, so the RTL blocks don't change.

## 7. Datapath building blocks

Hand-written, parameterized (`E`, `M`, widths, `REG_*`), one module per file in
`source/rtl/`:

| Module | Function | Used in |
|---|---|---|
| `fp_unpack` | sign, exponent, significand (hidden bit, 0 for exponent 0), `is_zero`, `is_inf` | fp_mul (2×), fp_add (2×) |
| `fp_is_special` | exponent all ones (Inf/NaN) | top: x, a_0..a_N |
| `fp_mul_sign_exp` | sign = s_a ⊕ s_x, exponent e_a + e_x − B (signed E+2 bits), zero/inf class | fp_mul (MP) |
| `multiplier` | unsigned `a · b` | fp_mul (2×, partial products) |
| `adder` | `a + b` | fp_mul (product sum, MS) |
| `fp_mul_normalize` | product ≥ 2 ? as is, exponent + 1 : shift left 1; split into significand and round bits | fp_mul (MR) |
| `cmp_lt` | `a < b` unsigned | fp_add (magnitude compare) |
| `mux2` | `sel ? in1 : in0` | fp_add (swap ×2), top (output muxes) |
| `fp_add_flags` | eff_sub, zero sign, inf | fp_add (AS) |
| `addsub` | `a ± b` | fp_add (exponent difference, significand add/sub) |
| `right_shifter_sticky` | `a >> d` with the OR of the shifted-out bits in bit 0, any d | fp_add (align) |
| `lzc` | leading zero count | fp_add (AN) |
| `fp_add_normalize` | carry → right 1, exponent + 1; else left by lz − 1, exponent − (lz − 1); zero detect | fp_add (AN) |
| `fp_round` | RNE increment, exponent + carry, overflow (exponent ≥ 2^E − 1) / underflow (≤ 0), pack | fp_mul (MR), fp_add (AR) |
| `fp_special_mux` | zero → ±0, inf → ±Inf, else rounded value; sticky ovf_out = ovf_in ∨ (overflow of a normal result) | fp_mul (MR), fp_add (AR) |
| `dff_reg` | register with async reset, loads every cycle | everywhere below |
| `pipeline_register` | optional cut: `dff_reg` if `ENABLE`, else a wire (`generate if`) | fp_mul (3 cuts), fp_add (4 cuts) |
| `delay_line` | DEPTH registers in a row | top: x delay per step, x_invalid delay |
| `valid_shift_register` | valid delay with all taps visible | top |
| `or_reduce` | OR of a vector | top: busy, invalid |
| `fp_mul` | phases MP/MS/MR + cuts `REG_PP/PROD/MOUT` | top, N× |
| `fp_add` | phases AS/AA/AN/AR + cuts `REG_ALIGN/SUM/NORM/AOUT` | top, N× |

**Generated** (`gen/generate --degree N` → `source/rtl/genout/horner_poly<N>/`, one dir per variant; the run dirs in `sim/`, `syn/`, `lay/` come from `gen/write_flows.py`):

- `horner_poly.v`: the top for the chosen N and presets. It contains only instances and
  wires: N `fp_mul` + N `fp_add` (`u_step<k>_fmul`, `u_step<k>_fadd`), the x delay line
  (`u_x_delay<i>`), the valid/x_invalid shift register (`u_valid_delay<i>`),
  `fp_is_special` per input, `or_reduce` for busy and coefficient invalid, and the output
  muxes (`u_y_mux`, `u_overflow_mux`). The degree changes the port list (a0..aN), the
  number of steps, the coefficient wiring (step k gets a_{N−k}) and the delay line lengths.
  This is the part Verilog parameters can't express readably, which is why there is a
  generator.
- `horner_poly_config.vh`: N, E, M, W, L, cut parameters.

What can be done by parameters stays in hand-written Verilog (rule 3). The cut
registers inside `fp_mul`/`fp_add` are `pipeline_register` instances with
`ENABLE = REG_x`, the formats are parameters `E`, `M`. The x delay between steps is a
`delay_line` of depth `S_M + S_A`; a combinational configuration wires it through.

## 8. Pipeline register transfers (instead of RT sequences)

`doc/rts/horner_poly_pipeline.dot` (`.svg`): one Horner step at the default
configuration with its register transfers per stage, and how x and valid travel along.

Every register loads every cycle (no enables). Stage k.j = step k, register j. For step k
(1 ≤ k ≤ N), default `S_M = 2`, `S_A = 3`, offset t₀ = 5(k−1) cycles after `x_valid`:

| Stage (cycle) | Phases | Register transfer |
|---|---|---|
| k.1 (t₀+1) | MP | `PP_k ← {s_acc⊕s_x, e_acc+e_x−B, sig_acc·sig_x[11:0], sig_acc·sig_x[23:12], zero, inf, ovf_{k−1}}` |
| k.2 (t₀+2) | MS | `PROD_k ← {…, pp_hi·2^12 + pp_lo}` |
| k.3 (t₀+3) | MR, AS | `ALIGN_k ← align(fp_round(norm(PROD_k)), a_{N−k})`, `ovf ← ovf ∨ fmul overflow` |
| k.4 (t₀+4) | AA | `SUM_k ← big·8 ± small` |
| k.5 (t₀+5) | AN, AR | `AOUT_k = acc_k ← special(fp_round(normalize(SUM_k)))`, `ovf ← ovf ∨ fadd overflow` |

In parallel, for every register of steps 1..N−1: `xd_i ← xd_{i−1}` (`xd_0 = x`), where
step k+1 reads `xd_{5k}`; and `vd_i ← vd_{i−1}` with `vd_0 = {x_valid, x_invalid}`.

Output (combinational after the last register, `vd_L`, `AOUT_N`):

```
invalid  = vd_L.x_invalid ∨ OR_k is_special(a_k)
y        = invalid ? QNAN : acc_N
overflow = invalid ? 0    : ovf_N
y_valid  = vd_L.valid
busy     = x_valid ∨ OR_i vd_i.valid
```

The stage 1 input is `acc_0 = a_N` (wired from the port), and `ovf_0 = 0`.

## 9. Control

No FSM. All control is:

- the **valid shift register** (L × 2 bits, with reset) carrying `x_valid` and the
  `x_invalid` flag,
- **busy** = OR of `x_valid` and all valid bits (`or_reduce`),
- the **output muxes** for `invalid`.

There are no states and no branches. The rounding, special and overflow cases are
data-dependent muxes in the datapath. The course FSM requirement (≥ 16 states, ≥ 1
branch) is met by the parent module that uses this one (Phase 0 decision).
