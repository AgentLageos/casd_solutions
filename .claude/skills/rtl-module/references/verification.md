# Testbench conventions

The tests run with **ncverilog/xcelium on the cluster** (`sim/Makefile`) and with
**verilator ≥ 5 locally** (`sim/verilator/Makefile`). Write them so both accept the
same source.

## Structure of a test

```systemverilog
`timescale 1ns/1ps

module basic_test;
  `include "tb_utils.svh"

  localparam PERIOD = 20;           // same as create_clock in syn/sdc/<top>.sdc
  reg clk = 0;
  reg rst = 0;
  // ... DUT inputs as reg, outputs as wire

  // optional project helpers (tasks that drive/sample the DUT signals): include
  // them only here, after the signal declarations, see "Shared test helpers"
  `include "<top>_tb.svh"

  <top> dut (.clk(clk), .rst(rst), /* ... */);

  always #(PERIOD/2) clk = ~clk;

`ifdef SDF
  initial $sdf_annotate("../lay/results/<top>.sdf", dut);
`endif

  // watchdog: a hanging FSM fails the test instead of running forever
  initial begin
    #(PERIOD * 100000);
    $display("ERROR: timeout");
    errors = errors + 1;
    tb_finish("basic_test");
  end

  initial begin
    tb_dump("basic_test");
    // reset, stimulus, checks with `CHECK_EQ / `CHECK
    tb_finish("basic_test");
  end
endmodule
```

- File name = module name = make target: `source/tb/basic_test.sv` → `make basic_test`.
- The DUT instance is always called `dut`.
- Every test ends with `tb_finish()`, which prints `TEST PASSED` or `TEST FAILED`
  (the regress targets grep for it) and fails with `$fatal` (non-zero exit).
- Files are opened relative to `sim/` (both flows run there):
  `$readmemh("genout/inputs/random_in.hex", mem)`. Results the test writes go to
  `genout/results/`.

## Shared test helpers (`<top>_tb.svh`)

Tasks used by several tests (load a vector file, run one operation through the
handshake, reset) go into `source/tb/<top>_tb.svh`, not into every test.

- **Include it after the signal declarations** of the test module (`clk`, `rst`,
  DUT inputs/outputs), never at the top next to `tb_utils.svh`. ncvlog requires
  declare-before-use and fails with `*E,UNDIDN ... 'clk': undeclared identifier`
  for every signal the tasks use; verilator resolves names over the whole module
  and accepts the wrong order, so the error only shows up on the cluster.
  `tb_utils.svh` uses no test signals and stays at the top.
- Hierarchical references into the DUT (`dut.u_state_handler.state`) are resolved
  at elaboration and may appear before the instance; keep them in `` `ifndef GATE ``.
- Give the operation task a `tag`/name argument so its checks print which vector
  they belong to (see "Readable logs").

## Readable logs: inputs, outputs, expected values

A test log must show, per check, **which values went in, which came out and which
were expected**, so a reader (and the report) can follow the test without opening
waves. `CHECK_EQ` prints one line per check (`ok` or `ERROR`) with the actual and
expected value in hex and decimal; the inputs go into the `name` argument:

```systemverilog
`CHECK_EQ($sformatf("modexp b=%0d e=%0d m=%0d", b, e, m), result, exp)
// ok    1230000: modexp b=4 e=13 m=497: got 01b1 (445), expected 01b1 (445)
```

- Put every input that determines the expected value into `name`, in the same
  notation as the reference model / spec (decimal for numbers, hex for bit
  vectors, signed values with `%0d` on a `$signed()` operand).
- Where a check has no single input → output relation (protocol timing, reset
  values, "`busy` high while computing"), describe the situation instead:
  `"done 37 cycles after start"`, `"after reset: y"`. Use `CHECK` for pure
  conditions; its `ok` line then states what held.
- Tests with many vectors (`random_test`) set `tb_ok_max` low (e.g. 20) at the
  start, so the log shows a sample of passing vectors plus every mismatch instead
  of thousands of lines. `+quiet` suppresses all `ok` lines.
- Don't print values where nothing is compared (no free-running `$monitor` dumps);
  for those use waves (`+trace`).

## Stimulus timing

- Drive inputs on the **falling** clock edge (`@(negedge clk)`), sample/check
  outputs after the rising edge they belong to. Then RTL, gate and post-layout
  netlist (with SDF delays) see the same stimulus without races.
- Reset: hold `rst = 0` for a few cycles, release on a falling edge.

## RTL-only vs. netlist tests (`GATE`)

The `_gate` / `_lay` targets compile the same test with `+define+GATE`. After
synthesis internal signals don't exist, so:

- Code that reads internal signals (`dut.u_state_handler.state`, register contents)
  goes inside `` `ifndef GATE ``. Such checks are valuable at RTL level (state
  sequence, branch taken), they just can't run on the netlist.
- Under `GATE`, timing comes from the documented latency (cycles from `start` to
  `done` / first output), not from internal flags.
- A test that makes no sense without internals (e.g. pure FSM state-sequence test)
  is excluded from `GATE_TESTS` in `sim/Makefile`.

## Verilator compatibility

Allowed and portable: `reg`/`wire`/`logic`, `integer`, `localparam`, `initial`,
`always`, `#delay`, `@(posedge/negedge)`, `wait`, tasks and functions (also
`automatic`), `$readmemh`, `$fopen`/`$fdisplay`/`$fclose`, `$display`, `$urandom`,
`$test$plusargs`/`$value$plusargs`, `$fatal`, `string` in simple use.

Verilator is **more lenient than ncvlog**, so a clean local run does not prove the
cluster compile. In particular ncvlog needs every identifier declared before its
first use in the source text (signals before tasks/includes that use them,
variables before the `initial`/`always` blocks that read them).

The cluster runs **ncverilog 15.20** (2017), which supports less SystemVerilog than
current verilator:

- **No `string` variables as file names** of system tasks (`$dumpfile`, `$readmemh`,
  `$fopen`, ...): ncelab stops with `*E,STRNOT: Passing string variable to this
  system task/function is currently not supported`. Build the name in a reg vector
  instead (`tb_dump` in `tb_utils.svh` does this):

  ```systemverilog
  reg [8*256-1:0] fname;
  $sformat(fname, "genout/inputs/%s_in.hex", set);
  $readmemh(fname, mem);
  ```

  `string` values as `%s` arguments of `$display`, `$sformatf`, `$fatal` are fine.

Avoid: classes, `randomize()` with constraints, covergroups, `program` blocks,
interfaces with modports and clocking blocks, `fork ... join_any/join_none` with
complex disable patterns, force/release on internal nets. Use `$urandom` with a
seed from a plusarg for random stimulus that is not taken from the vector files.

## Test set

Cover everything the module does. Typical set, adapt to the design:

| Test | Checks |
|---|---|
| `reset_test` | reset values of all outputs, reset in every phase (load, compute, output) aborts cleanly and the next operation is correct |
| `basic_test` | a few hand-picked operations with known results (the examples of the reference model's `main`) |
| `corner_test` | min, max, zero, ±1 LSB, values just below/above the overflow limit, every rounding case; overflow/saturation/error flag set and cleared as specified |
| `branch_test` | every FSM branch in both directions (e.g. mode input, early exit, error path); at RTL level also checks the visited state sequence |
| `protocol_test` | latency, `done` timing, back-to-back operations, `start` while busy, idle behavior |
| `random_test` | many random vectors from `gen_vectors.py`, compared bit by bit against the bit-accurate reference model |

Each test's expected values come from the reference model (via the vector files) or
are derived by hand in the test with a comment saying how. Keep a table *test →
covered requirement / state / branch* in the project README.

Coverage: locally `make -C sim/verilator cov` (line + toggle, annotated sources in
`sim/verilator/cov/annotated/`); on the cluster `COV=1` on every test, then
`make -C sim cov_report` (block, expression, FSM, toggle via IMC). Aim for every FSM
state and transition hit and every datapath bit toggled; explain what stays
uncovered.
