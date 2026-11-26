# horner_poly project log

## 2026-11-23 Phase 0: intake and scaffold

- **Decision:** name `horner_poly` (alternative offered: `poly_eval`). The top module has the same name.
- **Decision:** library module for other modules (first user: Newton's method), so **no 16-state /
  branch requirement** for this module; states are only added where really needed. The parent module
  carries the course FSM requirement. Stated by the user.
- **Decision:** Python generator for a **fixed degree** per generated instance, default **N = 6**,
  coefficients loaded at runtime (any polynomial of that degree). Requested by the user; justified
  by rule 3 because the degree changes the number of Horner stages, the coefficient bus width and
  the latency. Fixed coefficients baked into a ROM were offered and not chosen.
- **Decision:** design goal **high speed** (user's choice; small area with one shared multiply-add
  unit was recommended at that point, assuming a fixed-point datapath).
- **Decision:** **floating point** instead of fixed point, asked for by the user. Reason: coefficients of
  typical polynomials differ by orders of magnitude, so fixed point would need a per-polynomial
  range analysis; floats keep the module general. Cost accepted: much larger and slower operators
  (alignment/normalization shifters, LZC, rounding) and more pipeline stages.
- **Decision:** IEEE **binary32** default, exponent/mantissa width as generator options
  (binary16 and bfloat16 were offered as defaults and not chosen).
- **Decision:** round-to-nearest-even, denormals flushed to zero, NaN/Inf inputs detected via an
  `invalid` flag, overflow → ±Inf + `overflow` flag (recommended; truncation and full IEEE 754 not chosen).
- **Decision:** separate fmul and fadd per Horner step (no FMA), so the bit-exact reference model can
  use Python binary64 arithmetic plus rounding to binary32 (stdlib only, runs on the cluster).
- **Decision:** **fully pipelined chain** of N fmul+fadd stages (recommended; a shared pipelined unit
  scheduled by an FSM was the alternative).
- **Decision:** **fully parallel I/O**, coefficient bus `coef` read directly, parent keeps it stable
  while `busy` (user: internal module, so pins don't matter; serial coefficient load would add N+1
  cycles to every Newton step where the coefficients change between f and f'). Rejected: registering
  on a `coef_load` strobe (224 FFs), coefficients travelling with x (quadratic delay registers).
- **Decision:** `x_valid`/`y_valid` with fixed latency L, no backpressure (valid/ready rejected:
  enables on every pipeline register).
- **Decision:** pipeline stages per fmul and per fadd are generator options (0 = combinational); defaults
  are set in Phase 2 against the clock target. Reason: Newton's method is latency-bound (each step
  needs the previous result, at most f(x) and f'(x) in flight), so the parent must be able to choose
  fewer, longer stages.
- **Result:** verilator 5.046 installed (`verilator --version`).
- **Open:** whether layout (`lay/`) is needed at all for a submodule; synthesis is kept to get the
  critical path per pipeline stage.

## 2026-11-23 Phase 1: reference model

- **Decision:** `python/horner_poly_ref.py` has an ideal model (`horner_ideal`, exact `Fraction` Horner on
  the true input values, denormals included) and a bit-accurate model (`horner_bit`) built from
  integer `fmul`/`fadd` + one `round_pack` (RNE on the exact result), parameterized by
  `FpFormat(E, M)`. Integer modeling instead of host floats so other formats (binary16, bfloat16)
  and flush-to-zero are modeled exactly; the host FPU is only used for a self-test.
- **Decision:** underflow and overflow are decided **after rounding** (a value that rounds up to the
  smallest normal stays normal; MAXN + half ulp with odd LSB → Inf). Flushed results keep the sign of the
  exact result. Exact zero sums are +0, (-0)+(-0) = -0.
- **Decision:** invalid (any Inf/NaN in x or a_0..a_N) → y = QNAN (0x7fc00000), `overflow` = 0, `invalid` = 1.
  Overflow → Inf propagates through later stages (Inf·x = Inf for x ≠ 0, Inf + a = Inf);
  Inf·0 and Inf−Inf cannot occur, because x = 0 keeps every accumulator finite and only the accumulator
  can become Inf. `overflow` is sticky over all stages. Underflow has no output flag (internal only).
- **Decision:** Horner order: `acc = a_N`, then stage k = 1..N: `p = fmul(acc, x)`, `acc = fadd(p, a_{N-k})`.
- **Result:** `python3 python/horner_poly_ref.py` (degree 6, binary32): 16 examples, e.g. all ones at x=2 → 127
  (0x42fe0000, exact), exp Taylor at x=1 → 0x402df49f = 2.71805549 (ideal 2.71805556, 0.317 ulp),
  sin Taylor deg 5 at x=0.5 → 0x3ef57777 (0.446 ulp), RNE ties both ways, overflow → ±Inf (flag in stage 5),
  underflow flushed in stage 2, invalid → 0x7fc00000. (x−1)^6 at x=1.001 gives −5.96e−7 instead of
  1.0e−18: catastrophic cancellation, error 0.156·u·Σ|a_k||x|^k, i.e. within the Horner bound.
- **Result:** self-test `fmul`/`fadd` vs. host FPU (double → single, exact for + and ·): 29834 ops, 0 mismatches.
- **Result:** error statistic, 5000 random vectors each (seed 1): a_k, x uniform in [−1, 1]: max 401 ulp,
  mean 1.12 ulp (large ulp errors only through cancellation), max 2.45·u·Σ|a_k||x|^k (bound 2N = 12), no
  overflow; random normals 2^−70..2^70: 1893 overflows, 81 with a flushed stage, max 3.77·u·Σ|a_k||x|^k.
- **Decision:** `python/gen_vectors.py` writes the sets basic (16), corner (70), random/wide/bits (`--runs`,
  default 200), seed 2026; `--degree/--exp-bits/--man-bits` must match the generated RTL. Per vector
  N+2 input words (x, a_0..a_N) and one expected word {invalid, overflow, y}.
- **Bug:** the fmul tie corner vector only existed for even M and fell back to 1·1 for binary32 — found by
  inspecting the expected corner results — fix: generic exact tie (1+2^−k)(1+2^−(M+1−k)) plus a tie-up case
  1.5·(1+2^−M) in `corner()`.
- **Result:** vector generation also checked for degree 3 / binary16 and degree 1 / bfloat16 (runs, no check of contents).

## 2026-11-23 Phase 1: confirmed

- **Result:** the user confirmed the reference results and the modeling rules of the Phase 1 checkpoint.

## 2026-11-23 Phase 2: architecture

- **Decision:** variant D, pipelined Horner with registers at named cut points inside the operators:
  fmul phases MP/MS/MR (cuts `REG_PP`, `REG_PROD`, `REG_MOUT`), fadd phases AS/AA/AN/AR (cuts `REG_ALIGN`,
  `REG_SUM`, `REG_NORM`, `REG_AOUT`). `--mul-stages`/`--add-stages` select preset cut sets; defaults 2/3 →
  `[MP] [MS] [MR+AS] [AA] [AN+AR]`, L = 30 cycles at N = 6. Combinational (A) and one register per step (C)
  are special cases of the same structure. Rejected: B (shared fmul+fadd with FSM, contradicts the speed
  goal), E (Estrin, about half the latency but 8 fmul, and results differ from the Horner model; possible later option).
- **Decision:** the Horner DFG is a pure chain, ASAP = ALAP (no mobility); the Estrin DFG is documented as the
  parallel alternative (x⁴ has mobility 1).
- **Decision:** default cut choice and clock target 10 ns are **estimates** (no synthesis locally); to be checked
  with synthesis on the cluster in Phase 6, adjust the presets in the generator if a stage dominates.
- **Decision:** separate coefficient ports `a0`..`aN` instead of one `coef` bus (deviation from Phase 0): the
  generator writes the port list anyway, and separate ports are clearer in the parent and in Virtuoso.
- **Decision:** generator writes only the top `horner_poly.v` (N steps, x delay line, valid delay, coefficient
  wiring, output muxes) and `horner_poly_config.vh`; `fp_mul`/`fp_add` and all blocks are hand-written with
  parameters `E`, `M`, `REG_*` (`generate if` around the cut registers), per rule 3.
- **Decision:** no special path for a zero operand in the fadd (significand 0 passes the other operand through
  the adder unchanged); zero-result sign = s_p ∧ s_a covers both x − x = +0 and (−0)+(−0) = −0.
- **Decision:** coefficient Inf/NaN detected at the output from the stable ports, x Inf/NaN at the input and
  carried in the valid delay line; output muxes force y = QNAN, overflow = 0.
- **Decision:** free-running pipeline, all registers with async reset (template convention, clean gate-level
  simulation), no enables.
- **Result:** flip-flop estimate at the default, binary32: 285 per step × 6 + 800 (x delay line) + 60 (valid) ≈ 2570.
- **Decision:** no FSM (library module): control = valid shift register, busy OR, output muxes. No FSM graph;
  `doc/rts/horner_poly_pipeline.dot` shows the per-stage register transfers instead.

## 2026-11-23 Phase 3: RTL

- **Result:** hierarchy (default, N = 6): `horner_poly` (generated) → 6× `fp_mul` (`u_step<k>_fmul`: 2× `fp_unpack`,
  `fp_mul_sign_exp`, 2× `multiplier`, `adder`, `fp_mul_normalize`, `fp_round`, `fp_special_mux`, 3× `pipeline_register`),
  6× `fp_add` (`u_step<k>_fadd`: 2× `fp_unpack`, `cmp_lt`, 2× `mux2`, `fp_add_flags`, 2× `addsub`, `right_shifter_sticky`,
  `lzc`, `fp_add_normalize`, `fp_round`, `fp_special_mux`, 4× `pipeline_register`), 5× `delay_line` (x), `valid_shift_register`,
  `delay_line` (x_invalid), 7+1× `fp_is_special`, 2× `or_reduce`, 2× `mux2`. 22 hand-written modules + the generated top.
- **Decision:** the cut registers are `pipeline_register #(.ENABLE(REG_x))` instances (a `dff_reg` or a wire), so
  `fp_mul`/`fp_add` contain no `generate` themselves and read as instances + wires.
- **Decision:** phase logic in small leaf modules (`fp_mul_sign_exp`, `fp_mul_normalize`, `fp_add_flags`,
  `fp_add_normalize`, `fp_special_mux`) instead of glue `assign`s in `fp_mul`/`fp_add`. `fp_round` takes the bits below
  the significand as a vector (`LW`, guard = MSB, sticky = OR of the rest), so fmul (LW = P) and fadd (LW = 3) share it.
- **Deviation:** design.md listed a `left_shifter` block; the normalize shift is inside `fp_add_normalize` instead (one
  leaf for shift + exponent update). design.md §7 updated (block table, also the new leaves and `delay_line`,
  `valid_shift_register`, `pipeline_register`).
- **Decision:** `gen/generate` writes `source/rtl/genout/horner_poly.v` and `horner_poly_config.vh`; `gen_vectors.py`
  reads degree and format from that header (`--config`), so vectors and RTL can't drift apart. Generator reuses
  `FpFormat` from `python/horner_poly_ref.py` (QNAN constant).
- **Bug:** lint of non-default configurations (binary16, bfloat16) — WIDTHTRUNC on `localparam [CW-1:0] NMAX = WIDTH`
  in `lzc`, the same in `right_shifter_sticky` (`LIMIT`) and `fp_add_normalize` (`LZ_ZERO`) — found by linting generated
  tops of 10 configurations — fix: 32-bit localparam, then a part-select. Not visible at the default because the
  instance parameters equal the module defaults there.
- **Bug:** combinational instance (`--mul-stages 0 --add-stages 0`): UNUSEDPARAM on `LATENCY` — found by the same lint
  sweep — fix: the generator omits `LATENCY` when it is 0.
- **Result:** verilator 5.046 `make -C sim/verilator lint`: clean. Lint sweep over generated tops (scratch dir): default,
  0/0, 3/4, 1/1, degree 1, degree 1 with 0/1, degree 3 binary16, degree 4 bfloat16 1/2, degree 2 binary64, `--name poly2`:
  all clean.
- **Result:** throwaway smoke testbench (scratchpad, not part of the project), default configuration, one x per
  L+1 cycles: basic 16, corner 70, random 200, wide 200, bits 200 → 0 mismatches against `horner_bit` (y, overflow,
  invalid, y_valid at cycle L). The real tests follow in Phase 4.
- **Result:** top contains no `always/case/if/for`; the only `assign`s are the renames `acc_0 = a6`, `x_1 = x`, `y_valid`.

## 2026-11-23 Phase 4: testbenches

- **Decision:** tests independent of degree and pipeline depth: `gen/generate` also writes
  `source/tb/genout/horner_poly_params.svh` (N, E, M, W, L, QNAN) and `horner_poly_dut.svh` (DUT instance,
  ports `a0..aN` ↔ array `a[0:N]`). `+incdir+../source/tb/genout` added to `sim/Makefile` and
  `sim/verilator/Makefile`.
- **Decision:** shared `source/tb/horner_poly_tb.svh` with a scoreboard monitor (posedge sampling) active in every test:
  bit-exact compare of `{invalid, overflow, y}`, latency exactly L per output, no `y_valid` without input, `busy`
  checked every cycle, reset drops entries in flight. One driver (`run_range`) streams one x per cycle and drains the
  pipeline before a coefficient change (protocol: coefficients stable while busy).
- **Decision:** new vector set `stream` (6 groups × 64 x with shared coefficients) in `gen_vectors.py`, because the
  other sets change coefficients per vector and would only test one evaluation at a time.
- **Decision:** 6 tests: `basic_test`, `corner_test`, `random_test`, `stream_test`, `protocol_test`, `reset_test`
  (table in README). All port-only, so `GATE_TESTS` = all. `PERIOD` = 10 ns (design target, SDC follows in Phase 6).
- **Decision:** `make -C sim/verilator configs` regenerates 6 more configurations (0/0, 1/1, 3/4, degree 1,
  degree 3 binary16, degree 8 bfloat16 1/2), runs lint + regress for each, then generates the default again.
- **Bug (test):** `protocol_test` failed in the alternating-`x_valid` part (16 mismatches) — cause: it drove vectors
  64..79 (coefficients of stream group 1) while group 0's coefficients were applied — fix: vectors 0..15.

## 2026-11-23 Phase 5: local simulation (verilator)

- **Result:** verilator 5.046, `make -C sim/verilator regress`: 6/6 PASS on the first run of the RTL (after the test fix above).
- **Result:** `make -C sim/verilator configs`: all 6 configurations 6/6 PASS.
- **Result:** coverage (`make -C sim/verilator cov`, raw `.dat` merged over all tests, RTL only): lines 100 %, branches
  100 %, toggle 10764 points, 98.8 % toggled. Never toggled, all constant by construction: QNAN input of `u_y_mux`, the
  `1'b0` input of `u_overflow_mux`, zero padding of `u_product_adder`, `u_significand_addsub`, `u_align_shifter`, `sub = 1`
  of `u_exp_diff`, the `unused` sinks. One expression point in `lzc` (`found==0 && a[i]==1`) shows 0 although its
  `if` branch is taken 148835 times: counting artifact of the unrolled loop.
- **Bug (coverage gap):** the rounding carry of the fmul (`u_round.r[24]`, product rounds up to 2.0) never toggled — found
  by toggle coverage — fix: corner vector from `fmul_carry_pair()` in `gen_vectors.py` (generic for every format).
- **Result:** mutation check (scratch copies of the RTL, script not part of the project): 20 injected bugs, first run 14
  killed. Survivors and outcome:
  - `underflow` threshold `< 0` instead of `<= 0` — test gap (no fadd result in [2^−127, 2^−126) with nonzero mantissa
    in the last step; in the fmul it is masked because the fadd reads exponent 0 as zero) — new corner vector 1.75·min − min.
  - fadd carry path loses the shifter sticky bit — test gap — new corner vector from `fadd_carry_sticky_pair()` (tie vs.
    above-tie decided by the sticky bit alone).
  - denormals not flushed in `fp_unpack` — test gap (denormal coefficients only appeared next to ≈ 1) — new corner vector
    min + denormal.
  - fmul Inf class ignored — test gap (Inf after an overflow was only multiplied by x ≥ 1) — new corner vector: fadd
    overflow in step 1, then Inf · 0.5.
  - align shifter without sticky for d ≥ P+3 — **equivalent**: the small operand is below a quarter ulp, RNE always returns
    the big operand.
  - overflow flag not masked for an Inf operand — **equivalent**: an internal Inf only exists after an overflow, the sticky
    flag is already 1; Inf inputs force `overflow` = 0 at the output.
  After the 4 new vectors: 18/20 killed, the 2 equivalent ones survive. corner set now 75 vectors.
- **Result:** second `make -C sim/verilator configs` run with the 4 new corner vectors was **stopped by the user** after
  2 of 6 configurations (0/0 and 1/1: 6/6 PASS each). 3/4, degree 1, degree 3 binary16 and degree 8 bfloat16 are not
  re-run with the new vectors (they passed the run before). The default configuration was generated again afterwards
  (`gen/generate`, `make -C sim vectors`); with it `corner_test` passes with the 75-vector corner set (83 checks).
- **Open:** re-run `make -C sim/verilator configs` once (≈ 3 min) to cover the new corner vectors in all configurations.

## 2026-11-25 genout per variant, run dirs like ~/proj/casd

- **Decision (user):** same structure as `~/proj/casd`: a variant `horner_poly<N>` gets a generated, self-contained run
  dir in every flow, the tools run inside it, only the shared `syn/scripts`, `lay/scripts` stay at the top.
  `gen/write_flows.py` writes `sim/genout/<v>/` (Makefile, rtl.f, gate.f, lay.f), `sim/verilator/genout/<v>/`
  (Makefile), `syn/genout/<v>/` (Makefile, design.tcl, sdc/), `lay/genout/<v>/` (Makefile, design.tcl, pins.tcl with
  the real port list, sdc/). Removed: `sim/Makefile`, `sim/*.f`, `syn/Makefile`, `syn/design.tcl`, `syn/sdc/`,
  `lay/Makefile`, `lay/design.tcl`, `lay/pins.tcl`. `sim/verilator/Makefile` keeps only `configs`. The hand-written
  RTL list moved from `sim/rtl.f` to `RTL_LEAVES` in `gen/write_flows.py`. The tests read `inputs/`, write `waves/`
  relative to the run dir; the generated params define `` `TB_SDF ``.
- **Bug (test gap):** a missing vector set passed silently (`$readmemh` of a missing file left `nvec` X, 0 vectors run,
  `TEST PASSED` from the remaining checks) — found when the vector path was wrong during this change — fix:
  `load_vectors` stops with `$fatal` if the count is X or 0. Checked by running `basic_test` without `inputs/`.
- **Result:** verilator lint clean; regress 6/6 PASS (basic 24, corner 83, random 610, stream 1173, protocol 114,
  reset 108 checks); full `make -C sim/verilator configs` 6/6 configurations PASS, temporary variants 1, 3, 8 removed
  from all genout dirs. `make -n` of the ncverilog/dc_shell/innovus targets and tclsh loading of the generated
  `design.tcl` files resolve all paths. Not run on the cluster yet.
