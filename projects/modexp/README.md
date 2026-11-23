# modexp — modular exponentiation b^e mod n

Computes `r = b^e mod n` for unsigned integers `b`, `e`, `n` of `WIDTH` bits
(default 32) with the left-to-right **square-and-multiply** algorithm. Every
modular multiplication `x·y mod n` is done bit-serially with the **interleaved
shift-add method** (Blakley): for each bit of `y` from the MSB, `P = 2P mod n`,
then `P = P + x mod n` if the bit is set. Square and multiply share one modular
multiplier.

## Decisions (Phase 0)

| Topic | Decision |
|---|---|
| Design goal | **Small area** |
| Implementation | Multi-cycle datapath, one shared modular multiplier (one `WIDTH+2`-bit adder/subtractor, compare via carry), scheduled by the FSM; square and multiply reuse the same unit |
| Modular multiplication | Interleaved shift-add (Blakley), one bit of the multiplier per step, conditional subtraction of `n` after doubling and after adding |
| Number format | Unsigned integers, `WIDTH` bits for `b`, `e`, `n`, `r`. Intermediates `< 2n` need `WIDTH+1` bits; no rounding, no overflow possible by construction |
| Parameterization | Verilog `parameter WIDTH = 32` (structure does not change with width, so no generator); synthesized at the default |
| Interface | `start`/`done` handshake, 8-bit serial data bus: `n`, `e`, `b` loaded one byte per cycle, result shifted out one byte per cycle |
| Error handling | `n < 2` → `error` flag, compute skipped (FSM branch). `b ≥ n` is allowed: `b` is reduced to `b mod n` in a pre-reduction phase. `e = 0` → `r = 1` |
| Local simulation | verilator 5.046 |

## Layout

```
python/          modexp_ref.py (reference model), gen_vectors.py
source/rtl/      modular RTL, one module per file
source/tb/       tb_utils.svh, modexp_tb.svh (driver tasks) and one self-checking <x>_test.sv per test
sim/             ncverilog run dir (Makefile, rtl.f, gate.f, lay.f), genout/
sim/verilator/   local verilator flow (not sent to the cluster)
syn/             Design Compiler run dir
lay/             Innovus run dir
doc/             design.md, log.md, dfg/, rts/, fsm/ (not sent to the cluster)
```

## Verification

Vectors: `make -C sim vectors` runs `python/gen_vectors.py` (fixed seed; `ARGS="--runs N --seed S"`
for more/other random vectors). For every vector the expected result, error flag **and latency**
come from the reference model (`modexp_bit`, `modexp_cycles`), so every operation also checks
the exact cycle count of the FSM. Shared driver tasks (`source/tb/modexp_tb.svh`) check the
output protocol on every operation: exactly 4 contiguous `dout_valid` cycles directly before the
single `done` cycle.

| Test | Checks | Covers (requirement / FSM branch) |
|---|---|---|
| `basic_test` | the 11 examples of `modexp_ref.py` (textbook 4^13 mod 497, e = 0, b = 0, b ≥ n, n = 2^32-1, n < 2, ...) | reference results, all main paths |
| `corner_test` | 61 vectors: n ∈ {0, 1, 2, 2^31+1, 2^32-2, 2^32-1}, b ∈ {0, 1, n-1, n, max}, e ∈ {0, 1, 2, max}, alternating exponents, primes (Fermat), every single exponent bit 2^0..2^31 | value range min/max/zero, error criterion, every exponent bit position (`S_EXP_SCAN` 1..32 cycles) |
| `branch_test` | 9 vectors, one per FSM branch; at RTL level every edge of `doc/fsm/modexp_fsm.dot` (39) must be taken and no other transition may occur | `S_CHECK` (error/compute), `S_MM_DBL` (`y_msb`, return by mode), `S_MM_SUB` (return by mode), `S_EXP_SCAN` (3-way), `S_EXP_INIT`/`S_EXP_NEXT` (last bit), `S_SQ_DONE` (multiply or not), load/output loops |
| `random_test` | 50 random vectors over the full range + 50 with n ≤ 255 (many reductions, b ≫ n), bit-exact | value range, datapath toggles |
| `reset_test` | reset values; reset in `S_LOAD_N/E/B`, `S_CHECK`, reduction, square, multiply, `S_OUT`, `S_DONE`, after `S_ERROR`; each followed by a complete correct operation; error flag cleared by reset | reset in every phase |
| `protocol_test` | idle without start, `start` while busy (load, compute, output) ignored with unchanged result/latency, `start` in `S_DONE` ignored, `start` held high for 3 cycles, 11 back-to-back operations, `done` one cycle, `error` held until the next operation | interface protocol, abort criteria |

All tests use only the ports except the transition check in `branch_test` and the state check in
`do_reset` (both inside `` `ifndef GATE ``), so all of them also run on the synthesized and
post-layout netlists (`GATE_TESTS` = all).

Every check prints one `ok`/`ERROR` line with the operands, the actual and the expected
value (`tb_utils.svh`), e.g.

```
ok    5720000: basic[0] b=4 e=13 n=497: r: got 000001bd (445), expected 000001bd (445)
ok    5720000: basic[0] b=4 e=13 n=497: latency start..done (cycles): got 00000119 (281), expected 00000119 (281)
ok    166980000: FSM edge S_MM_SUB -> S_MUL_DONE taken (19 times)
```

`random_test` prints only the first 40 passing checks (`tb_ok_max`) plus every mismatch;
`+quiet` suppresses all `ok` lines. Logs: `sim/verilator/<test>.log` (local),
`sim/logs/<test>.log` (cluster).

## Local results

verilator 5.046, 2026-11-21:

- `make -C sim/verilator lint`: clean.
- `make -C sim/verilator regress`: 6/6 PASS, 1653 checks, 0 errors
  (basic 82, corner 432, branch 146, random 705, reset 152, protocol 136).
- `make -C sim/verilator cov`: every RTL line and every datapath toggle point hit. Below
  verilator's threshold of 10 hits: `S_ERROR` (4), `S_RES_ONE` (5), the `error` output
  (2 toggles). Never hit: the constant mux inputs `zero`/`one` (cannot toggle) and the
  `default` branches of the FSM (state codes 21..31 unreachable).
- Mutation check (scratch copies of the RTL): inverting the conditional subtraction, never
  multiplying, swapping the x mux inputs, a wrong `n < 2` compare and skipping `S_DONE` each
  make the tests fail.

Cluster results (ncverilog, IMC coverage, netlist simulations) are open.

## Running locally

```sh
make -C sim/verilator lint                     # verilator -Wall, must be clean
make -C sim/verilator regress                  # all tests, PASS/FAIL per test
make -C sim/verilator basic_test TRACE=1       # one test, waves in sim/genout/waves/
make -C sim/verilator cov                      # line/toggle coverage, sim/verilator/cov/annotated/
python3 python/modexp_ref.py                   # reference model examples + statistics
```

## Status

- [x] Phase 0: intake and scaffold
- [x] Phase 1: Python reference model
- [x] Phase 2: architecture (`doc/design.md`)
- [x] Phase 3: RTL
- [x] Phase 4: testbenches
- [x] Phase 5: local simulation (verilator)
- [x] Phase 6: synthesis and layout setup
- [ ] Phase 7: hand-off
