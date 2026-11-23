# modexp project log

Entries for Phases 0–5 were written on 2026-11-21 from the session history, when
the project log was added to the `rtl-module` skill. Later entries are written as
the work happens.

## 2026-11-20 Phase 0: intake and scaffold

- **Decision:** name `modexp` (alternative offered: `modexp_sqm`). The top module has the same name.
- **Decision:** design goal **small area**. This was the recommendation; the alternatives were high
  speed (parallel square/multiply units) and balanced (radix-4 modmul).
- **Decision:** modular multiplication by **interleaved shift-add (Blakley)**. This was the
  recommendation; Montgomery was rejected because of its pre/post conversion and the
  requirement of an odd `n`, and a full multiplier + divider because of its area.
- **Decision:** operand width **32 bit**. The user chose this over the recommended 16 bit;
  the cost is ~2000–4200 cycles per operation and longer simulations.
- **Decision:** `parameter WIDTH = 32`, no generator: the structure does not change with the width.
- **Decision:** 8-bit serial in/out with a `start`/`done` handshake, fewest pins. The load and
  output phases give meaningful FSM states.
- **Decision:** `n < 2` → `error` flag and the computation is skipped; `b ≥ n` is allowed and
  reduced first; `e = 0` → `r = 1`.
- **Result:** verilator was missing at intake and installed by the user afterwards
  (`verilator --version`: 5.046).

## 2026-11-20 Phase 1: reference model

- **Decision:** `b mod n` is computed as `modmul(1, b)` on the same multiplier (restoring-division
  remainder recurrence), so no divider is needed.
- **Decision:** the comparison `P >= n` is the sign bit of a `WIDTH+2`-bit subtraction, modeled
  bit-exactly in `cond_sub` (`python/modexp_ref.py`).
- **Decision:** error output defined as `r = 0`, `error = 1` (user confirmed in the Phase 1 checkpoint).
- **Result:** `python3 python/modexp_ref.py`: 11 examples OK (e.g. 4^13 mod 497 = 445,
  checked by hand); 2000 random vectors 0 mismatches vs. `pow`; largest intermediate value
  0x1fff70650 (33 bits = limit); `P < 2n` asserted on every step; abs. error 0.
- **Decision:** the min/max ratio statistic was replaced by an assertion, because a printed
  ratio of 2.0000 (rounded) looked like a bound violation.

## 2026-11-20 Phase 2: architecture

- **Decision:** one 34-bit addsub, one operation per cycle (`S_MM_DBL`, `S_MM_ADD`, `S_MM_SUB`),
  1 or 3 cycles per multiplier bit. Rejected: 3 chained adders (1 cycle/bit, long path) and
  parallel precompute (4–5 adders).
- **Decision:** sequential L-to-R exponentiation with the reduction before the MSB scan (ALAP).
  Rejected: ASAP reduction ‖ scan (saves ≤ 32 cycles, needs two control threads), R-to-L with
  two multipliers (~2× area).
- **Decision:** `N`/`E`/`Y` form one 96-bit load shift chain (`din → Y → E → N`), so there are
  no load muxes on `N` and `b` ends up in `Y`, where the reduction needs it.
- **Decision:** 21 states, binary 5-bit encoding (area), plus a 2-bit `mode` register as the
  return address of the shared `S_MM_*` states (instead of 3 copies, 27 states).
  Requirement met: 21 ≥ 16 states; branching states `S_CHECK`, `S_MM_DBL`, `S_MM_SUB`,
  `S_EXP_SCAN`, `S_EXP_INIT`, `S_SQ_DONE`, `S_EXP_NEXT`, plus loops.
- **Decision:** added `modexp_cycles` to the reference model (exact FSM latency) so the tests
  can check the latency. Results of the model unchanged.
- **Bug:** latency table in `doc/design.md` gave `89 + 2·popcount(b)` for `e = 0` — found by
  review against `modexp_cycles` — fix: `85 + 2·popcount(b)`.

## 2026-11-21 Phase 3: RTL

- **Result:** hierarchy `modexp` → `modexp_state_handler`, `modexp_control_decoder`, 7× `dff_en_reg`
  (N, E, Y, B, R, P, err), `mux2` ×5, `mux_n` ×3, `addsub`, `counter` ×2, `eq_const` ×4 (see README / design.md §7).
- **Decision (deviation from design.md):** `u_x_mux` input order `1 / R / B`, so `x_sel = mode`
  needs no decoding; `doc/design.md` §7 updated.
- **Decision:** state codes are written out in both `modexp_state_handler` and
  `modexp_control_decoder` (with a "must match" comment) instead of an include file, because
  `sim/rtl.f` must stay plain paths (no `+incdir`) for ncverilog, verilator and DC.
- **Bug:** `WIDTHTRUNC` in `eq_const` (32-bit `VALUE` into a 5-bit constant) — found by
  `make -C sim/verilator lint` — fix: typed `parameter [WIDTH-1:0] VALUE`, sized constants
  `BIT_LAST[CW-1:0]`, `BYTE_LAST[CW-1:0]` passed from `modexp.v`.
- **Bug:** `UNUSEDPARAM S_IDLE` in the decoder — found by lint — fix: explicit `S_IDLE: ;` case item.
- **Result:** `make -C sim/verilator lint` clean; throwaway smoke test (scratchpad, 6 vectors):
  results and latencies match the model.

## 2026-11-21 Phase 4: testbenches

- **Decision:** test set `basic`, `corner`, `branch`, `random`, `reset`, `protocol` (README test
  plan). Shared driver `source/tb/modexp_tb.svh`: every operation checks `r`, `error`, the exact
  latency (from `modexp_cycles`, new `<set>_lat.hex`) and the output protocol (4 contiguous
  `dout_valid` directly before one `done`).
- **Decision:** corner cases: n ∈ {0, 1, 2, 2^31+1, 2^32-2, 2^32-1}, b ∈ {0, 1, n-1, n, max},
  e ∈ {0, 1, 2, max}, alternating exponents, every exponent bit 2^0..2^31 (exercises
  `S_EXP_SCAN` for 1..32 cycles), Fermat/prime cases.
- **Decision:** `branch_test` vectors are chosen per branch (comments in `gen_vectors.py`);
  at RTL level it also checks that all 39 edges of `doc/fsm/modexp_fsm.dot` are taken and no
  other transition occurs.
- **Decision:** all tests also run on the netlists; only the transition check (`branch_test`)
  and the state check in `do_reset` are RTL-only (`` `ifndef GATE ``). `GATE_TESTS` = all.
- **Decision:** vector set `directed` renamed to `corner`; new sets `basic`, `branch`.
- **Bug:** `branch_test` sampled the state on `posedge clk`, where it races with the state
  register update and would only see self-loops — found by review before the first run —
  fix: sample on `negedge clk`.
- **Bug:** `reset_test` asserted reset one cycle later than the comments said (the cycle-13
  case hit `S_RED_INIT` instead of `S_CHECK`) — found by review — fix: `repeat (cycles - 2)`.
- **Bug:** `protocol_test` "start held high" drove the first byte in cycle 0 instead of cycle 1
  — found by review — fix: byte loop over cycles 1..12.

## 2026-11-21 Phase 5: local simulation

- **Bug:** every test failed with `Can't write file .../obj_dir/<test>/...` — found by
  `make -C sim/verilator regress` — cause: verilator 5.046 only creates the last level of
  `--Mdir obj_dir/<test>` — fix: `mkdir -p $(VER_DIR)obj_dir/$*` in `sim/verilator/Makefile`.
  The skill template has the same gap (not changed, outside the project).
- **Bug:** `WIDTHTRUNC` warnings for `din = $urandom` and `!legal` (integer) in the tests — found in
  the build logs — fix: `8'($urandom)`, `reg legal`.
- **Result:** `make -C sim/verilator regress`: 6/6 PASS, 1770 checks. `make -C sim/verilator cov`:
  all RTL lines and datapath toggles hit, exceptions explained in README "Local results".
- **Result:** mutation check on scratch copies (inverted csub select, no multiply, x mux B/R
  swapped, `n < 2` compare wrong, `S_OUT` skips `S_DONE`): every mutation fails the tests
  with real check errors.

## 2026-11-21 Phase 4/5: readable test logs (skill update)

- **Decision:** adopted the new `tb_utils.svh` of the skill: every check prints `ok`/`ERROR` with
  the operands (`basic[0] b=4 e=13 n=497: r: got ... expected ...`). `run_op` takes a tag;
  protocol checks describe the situation ("dout_valid cycles (277..280)", "start again in
  cycle 100"); `branch_test` prints state names per FSM edge; `random_test` sets
  `tb_ok_max = 40`.
- **Decision:** the two 30-cycle idle loops in `protocol_test` are now one summary check each
  ("cycles with dout_valid or done: 0") instead of 2 checks per cycle; this lowers the
  check count of `protocol_test` from 253 to 136 without dropping a condition.
- **Result:** `make -C sim/verilator regress`: 6/6 PASS, 1653 checks, 0 errors.
  `make -C sim/verilator cov`: unchanged (README "Local results"). A mutated copy (no multiply)
  prints e.g. `ERROR ... basic[0] b=4 e=13 n=497: r: got 000001ad (429), expected 000001bd (445)`.

## 2026-11-21 Phase 5: cluster compile error (ncverilog)

- **Bug (cluster):** every test failed to compile with ncverilog, 24× `ncvlog: *E,UNDIDN ...
  'clk': undeclared identifier` (also `rst`, `start`, `din`, `dout`, `dout_valid`, `done`,
  `error`) in `source/tb/modexp_tb.svh` — found by `make -C sim regress` on the cluster
  (reported by the user) — cause: the tests included `modexp_tb.svh` at the top of the
  module, before the signal declarations; ncvlog requires declare-before-use, verilator
  resolves names over the whole module and accepted it — fix: in all six
  `source/tb/*_test.sv` the include moved below the signal declarations (comment says why).
- **Result:** `make -C sim/verilator regress` after the fix: 6/6 PASS, 1653 checks, 0 errors.
  No strict SystemVerilog parser is available locally, so the ncverilog compile is only
  confirmed by a cluster rerun.
- **Open:** cluster rerun of `make -C sim regress`.

## 2026-11-21 Skill update (rtl-module)

- **Decision:** both fixes went into the `rtl-module` skill as well (user request):
  `templates/sim/verilator/Makefile` creates `obj_dir/<test>` before verilator runs (see the
  Phase 5 entry, the template is no longer left unchanged), and `references/verification.md`
  has a new section "Shared test helpers" (include `<top>_tb.svh` after the signal
  declarations; verilator is more lenient than ncvlog about declare-before-use).

## 2026-11-21 Phase 5: cluster elaboration error (ncverilog 15.20)

- **Bug (cluster):** after the include fix, compilation passed but elaboration stopped:
  `ncelab: *E,STRNOT (../source/tb/tb_utils.svh,76|16): Passing string variable to this
  system task/function is currently not supported` at `$dumpfile({"genout/waves/", test_name,
  ".vcd"})` — found by `make -C sim regress` on the cluster (ncverilog 15.20-s022, reported by
  the user) — cause: this ncverilog version does not accept `string` variables as file
  names of system tasks; `load_vectors` in `source/tb/modexp_tb.svh` had the same pattern in
  `$readmemh` (not reported, ncelab stopped at the first error) — fix: file names built with
  `$sformat` into a `reg [8*256-1:0]` in `tb_dump` (`source/tb/tb_utils.svh`) and
  `load_vectors`. Same fix in the skill template `tb_utils.svh`, the rule added to the skill's
  `references/verification.md`.
- **Result:** `make -C sim/verilator regress`: 6/6 PASS, 1653 checks, 0 errors;
  `make -C sim/verilator basic_test TRACE=1` writes `sim/genout/waves/basic_test.vcd`
  (file name from the reg vector is correct).
- **Open:** cluster rerun of `make -C sim regress`.

## 2026-11-21 Phase 5: cluster RTL simulation

- **Result (cluster):** `make -C sim regress` with ncverilog 15.20-s022: all 6 tests PASS
  (reported by the user). Closes the open points of the two cluster bug entries above.

## 2026-11-21 Phase 6: synthesis and layout setup

- **Decision:** clock period 20 ns (`syn/sdc/modexp.sdc`, `PERIOD 20` in `lay/design.tcl`), the
  template default. Design goal small area: a relaxed clock lets DC keep the smallest adder
  architecture; a tighter clock would mainly buy a faster (larger) 34-bit adder. Expected
  critical path: `P` → `u_a_mux` → `u_addsub` carry chain → `s[33]` → `u_csub_mux` select →
  `u_p_mux` → `P`. Input/output delays 4 ns (template), `rst` false path.
- **Decision:** pins (`lay/pins.tcl`): left `clk rst start din[0..7]`, right `dout[0..7]`,
  bottom `dout_valid done error`.
- **Decision:** no changes to `syn/scripts/` or `lay/scripts/`: ports `clk`/`rst` follow the
  convention, hierarchy kept (`compile_ultra -no_autoungroup`).
- **Result:** local checks: all `sim/rtl.f` files exist; no `__*__` placeholders left;
  `make -n` expands `syn`, all `sim` targets and all 7 `lay` steps (`lay` stops only on the
  missing `syn/results/modexp.syn.v`, produced by `make -C syn syn`). Netlist and SDF names
  match between `syn`, `lay`, `sim/gate.f`, `sim/lay.f` and `$sdf_annotate` in the tests.
- **Open (cluster):** `make -C syn syn`, `make -C sim regress_gate`, `make -C lay lay`,
  `make -C sim regress_lay` — slack, critical path, area, utilization.

## 2026-11-23 Phase 2 (addition): RT sequences as a graph

- **Decision:** RT sequences now also exist as a graph, `doc/rts/modexp_rts.dot` (`.svg`), next to
  the table in `doc/design.md` section 8 (the rtl-module skill now asks for both). One box per
  state with its register transfers, control signals only in the table, branch conditions as
  diamonds (`y_msb`, `step_last`, `mode`, `e_msb`, `exp_last`, `byte_last`, `start`, `n_lt2`).
- **Result:** local check (script collapsing the diamonds): 21 states and 39 state transitions,
  identical to `doc/fsm/modexp_fsm.dot`.
- **Decision:** report: figure `fig:rt` (`report/src/figures/modexp_rts.pdf`) added after the RT
  table in `03-theorie.tex`.
