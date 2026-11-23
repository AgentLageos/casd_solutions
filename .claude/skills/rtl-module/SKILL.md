---
name: rtl-module
description: Create a new digital RTL module (datapath + FSM in Verilog) as its own project under projects/<name>/, in phases - intake questions, Python reference model, DFG/scheduling/RT sequences/FSM design, modular Verilog RTL readable in Virtuoso, self-checking testbenches, local verilator simulation, and ready-to-run ncverilog / Design Compiler / Innovus flows for the EDA cluster. Use when the user asks for a new module, circuit, hardware block, RTL design or project, or wants to continue one of the phases of an existing project in projects/.
---

# New RTL module project

Every new module becomes its own project in `projects/<name>/`. The work is split
into phases; each phase ends with a checkpoint where you report and wait for the
user before starting the next one (unless the user said to run several phases in
one go). The project README carries a status list, so a later session can see which
phase is done and continue there.

The written report is **not** part of this skill: it has its own skill,
`circuit-design-report`. This skill produces everything the report needs
(`doc/design.md`, `doc/log.md`, graphs, tests, flow) but writes no report text.

## Environment facts

- **No EDA tools run here.** `ncverilog`/`xrun`, `dc_shell`, `innovus`, `imc` and
  the AMS c35 hitkit only exist on the university cluster. Never try to run them,
  never invent their results. The project is copied to the cluster with
  `../Lageos-Cluster-Paste/lcp.py` (see Phase 7).
- **Locally available:** `python3`, `dot` (Graphviz), `make`, and maybe
  `verilator` (checked in Phase 0). Verilator is used for linting and running the RTL
  tests locally.
- **Course requirements** (from `report` in the repo root, read it once): datapath +
  FSM + control logic, FSM with **≥ 16 states and ≥ 1 branch**, a design goal (usually
  small area or high speed), software reference implementation, number format with
  range/precision analysis, abort/error criteria, DFG with scheduling variants, RT
  sequences, FSM state graph and encoding, verification with test cases covering
  value range and branches, synthesis and layout with constraints, critical path,
  area, utilization. **Consistent naming** of states in DFG, RT sequences and Verilog.
- **Reference project:** `../fft` was built with the same flow. Look there when a
  detail is unclear (testbench style, Makefile targets, flow scripts). The flow
  scripts in `templates/` are taken from it.

## Hard rules

1. **Everything of a project lives in `projects/<name>/`.** Don't touch other
   projects or the repo root. The one exception is the **Projects** list in the
   root `README.md`, which gets one entry per project (Phase 0, step 6).
2. **Generated files go into a `genout/` directory next to their kind:** RTL written
   by a Python generator → `source/rtl/genout/`, generated testbenches →
   `source/tb/genout/`, test vectors and simulation results → `sim/genout/`. Files in
   `genout/` are never edited by hand.
3. **Generator scripts and generated Makefiles only when necessary.** Write RTL,
   testbenches and Makefiles by hand. A generator (`gen/`) is justified only if a
   parameter changes the *structure* (number of instances, states, ROM contents,
   e.g. N-point FFT) and plain Verilog `parameter`s/`generate` can't express it
   readably. Makefiles take variables (`make regress ARGS=...`) instead of being
   generated. The decision is made with the user in Phase 0.
4. **The RTL is modular** (see `references/modular-rtl.md`): the top module only
   instantiates and wires, the FSM is its own module, every piece of logic is a
   named building block, so the netlist reads as a schematic in Virtuoso.
5. **Bit-exact verification.** Expected values come from the bit-accurate Python
   reference model, tests compare exactly (or within a tolerance that is stated and
   justified). Never weaken a check to make a test pass; find the bug.
6. **No git operations** (no add/commit/push) unless the user asks.
7. **Never invent tool results** (area, slack, coverage %, ...). Write where they
   will come from.

## Project layout

```
projects/<name>/
  README.md                project README with decisions, usage and phase status
  .gitignore
  python/                  <top>_ref.py (reference model), gen_vectors.py
  gen/                     only if a generator was chosen (entry point gen/generate)
  source/rtl/              modular RTL, one module per file (+ genout/ if generated)
  source/tb/               tb_utils.svh and one self-checking <x>_test.sv per test (+ genout/)
  sim/                     ncverilog run dir: Makefile, rtl.f, gate.f, lay.f
  sim/genout/              inputs/ (vectors), results/, waves/
  sim/verilator/           local verilator flow: Makefile, .lcp_block (not sent to the cluster)
  syn/                     dc_shell run dir: Makefile, design.tcl, sdc/<top>.sdc, scripts/
  lay/                     innovus run dir: Makefile, design.tcl, pins.tcl, scripts/
  doc/                     design.md, log.md, dfg/, rts/, fsm/ (+ .lcp_block)
```

`sim/rtl.f` is the single RTL file list: ncverilog (`-f`), verilator and
`syn/design.tcl` all read it. Plain paths relative to `sim/`, `//` comments only.

## Project log (`doc/log.md`)

Document the project while building it, not afterwards. The README and
`doc/design.md` describe the **current** state; `doc/log.md` records **how it got
there**: what was decided and why, what went wrong and how it was found. It is a
source for the report (interesting aspects, verification, design decisions) and lets
a later session understand the history.

- Created in Phase 0, **append-only**: new entries go at the end, old entries are
  never rewritten (a decision that is revised gets a new entry that refers to the
  old one).
- Write an entry **at the end of every phase** and **whenever** one of these happens
  in between: a design decision or a change of an earlier decision, a bug found
  (by lint, a test, coverage, review), a test that was added because of a coverage
  gap, a deviation from `doc/design.md`, an open question for the user.
- Entry format:

  ```markdown
  ## <YYYY-MM-DD> Phase <n>: <short title>

  - **Decision:** <what> — <why, alternatives considered>
  - **Bug:** <symptom> — found by <test/lint/coverage> — cause: <...> — fix: <file, what changed>
  - **Result:** <tool + command>: <numbers, e.g. "verilator 5.030, make regress: 6/6 PASS">
  - **Open:** <question or TODO>
  ```

  Use only the bullet types that apply. Keep entries factual and short; give file
  names, state names and test names so they can be found. Results are only those
  actually produced (local Python/verilator runs, or numbers the user reports from
  the cluster, marked as such); never invented ones.
- State names, signal names and test names in the log are the same as in the code.

## Phase 0: intake and scaffold

1. **Ask for the project name first**, before anything else, unless the user already
   gave one. The name is used for `projects/<name>/` and as the top module name, so
   it must be a valid Verilog identifier in lower_snake_case (e.g. `isqrt32`,
   `cordic_sincos`). Suggest one or two names derived from the request as options;
   the user can type their own via "Other". If the chosen name is not a valid
   identifier, propose the corrected spelling and confirm it. If
   `projects/<name>` already exists, say so and ask for another name or whether to
   continue that project instead.
   Read `report` (repo root). If the user's request does not say what the module
   computes, ask in plain text; the other questions depend on it.
2. **Check verilator:** `command -v verilator && verilator --version` (needs ≥ 5.0 for
   `--binary --timing`). If it is missing or too old, include the install question
   below. Installing needs root, so the user runs it: suggest
   `! sudo dnf install verilator` (Fedora). If declined, tests only run on the
   cluster; say so in the project README.
3. **Ask the design questions** with AskUserQuestion (max 4 per call, so two
   rounds). Put a recommendation first, based on the algorithm:
   - **Design goal:** small area / high speed / balanced.
   - **Implementation:** multi-cycle datapath with shared operators scheduled by the
     FSM (area) / more parallel or pipelined operators (speed). Always datapath +
     FSM + control logic, ≥ 16 states, ≥ 1 branch: if the algorithm is too small for
     16 meaningful states, propose how to reach them (serial I/O, separate load /
     compute / output phases, mode branch, error handling) instead of padding with
     empty states.
   - **Number format:** signed fixed point Qm.n (ask for m and n or total width) /
     signed integer / unsigned integer / other. Also rounding (truncate / round)
     and overflow handling (wrap / saturate / overflow flag).
   - **Parameterization and generation:** fixed sizes / Verilog `parameter`s (e.g.
     `WIDTH`) / Python generator (only if the structure scales, rule 3). Recommend
     the simplest option that fits.
   - **Interface:** e.g. `start`/`done` handshake with serial input one word per
     cycle (fewest pins) / parallel load; output serial or parallel.
   - **Verilator install** (only if missing).
4. **Scaffold the project** with the name from step 1 (top module name = project
   name unless the user says otherwise).

   ```sh
   SK=.claude/skills/rtl-module/templates
   P=projects/<name>
   mkdir -p $P/python $P/source/rtl $P/doc $P/sim/genout
   cp -r $SK/sim $SK/syn $SK/lay $SK/source $P/
   cp $SK/gitignore $P/.gitignore
   mv $P/syn/sdc/__TOP__.sdc $P/syn/sdc/<top>.sdc
   grep -rl __TOP__ $P | xargs sed -i 's/__TOP__/<top>/g'
   touch $P/doc/.lcp_block
   ```

   Remaining placeholders (`__RTL_FILES__` in `sim/rtl.f`, `__*_PINS__` in
   `lay/pins.tcl`) are filled in Phases 3 and 6.
5. Write `projects/<name>/README.md`: what the module computes, the Phase 0
   decisions (goal, implementation, number format, parameters, interface), the
   layout above, and a **Status** list with one checkbox per phase. Create
   `doc/log.md` with a `# <name> project log` heading and the first entry: the Phase 0
   decisions with the reason for each (including recommendations the user declined
   and the verilator status).
6. **Append the project to the list in the root `README.md`** under `## Projects`
   (replace the `_No projects yet._` line on the first entry). Keep the list in the
   order the projects were created, one line per project:

   ```markdown
   - [`<name>`](projects/<name>/) — <what it computes, one line> (<design goal>, <number format>), created <YYYY-MM-DD>
   ```

   Only append; never reorder or edit other entries. If the description of the
   project changes in a later phase (e.g. the number format), update its own line.

**Checkpoint:** summarize the decisions, wait for OK.

## Phase 1: Python reference model

Write `python/<top>_ref.py`:

- an **ideal model** (float / exact math) of the algorithm, and
- a **bit-accurate model** in the chosen number format: same widths, same order of
  operations, same rounding and overflow behavior as the planned hardware. Use
  Python ints with explicit masking/sign extension, not floats. This model produces
  the expected values for the tests, so it must match the hardware bit by bit.
- helpers for the number format (`to_fixed`, `from_fixed`, `to_hex`).
- a `main` that runs a few readable examples and prints input, ideal result,
  bit-accurate result and the error between them, plus an error statistic over many
  random inputs (max/mean abs. error, overflow count). This is the material for the
  range and precision analysis.

Run it locally. Then write `python/gen_vectors.py --out <dir> [--seed S] [--runs N]`:
imports the reference model, writes one input file and one expected file per test
into `sim/genout/inputs/`, one hex word per line (`$readmemh`-friendly), with a
**fixed default seed** so runs are reproducible. Document the file format in the
script header.

Log entry: the example output (inputs, ideal vs. bit-accurate result) and the error
statistic as a **Result**, with the command that produced them, plus the modeling
decisions (rounding, overflow behavior, order of operations).

**Checkpoint:** show the example output and ask the user to verify the reference
results (e.g. against a hand calculation). Do not continue before they confirm, every
later phase relies on this model.

## Phase 2: architecture (`doc/design.md`)

Design before writing RTL, and write it down in `doc/design.md`. This is the input
for Phase 3 and the source the report skill uses later. Contents:

1. **Algorithm** in short, design goal and how it shapes the architecture.
2. **Number format**, value range of every intermediate value, where it can grow or
   overflow, precision (link to the error statistic of Phase 1).
3. **Interface:** port table (name, direction, width, meaning), protocol and
   latency in cycles, memory layout of inputs and outputs (which register holds
   what, total flip-flop bits).
4. **Abort and error criteria:** overflow, invalid input, reset during operation,
   `start` while busy.
5. **DFG** of the computation as Graphviz `doc/dfg/<top>_dfg.dot` (render to SVG
   with `dot -Tsvg`).
6. **Scheduling variants:** at least ASAP and ALAP, plus resource-constrained or
   pipelined if relevant. Table with latency (cycles) and number of operators per
   type for each, and the reason for the chosen one w.r.t. the design goal.
7. **Datapath** from building blocks: list of operator, register, mux, ROM and
   counter instances with widths (these become the modules of Phase 3).
8. **RT sequences**, derived from the chosen schedule: every control step becomes one
   or more states, every operation a register transfer on a named datapath instance
   (`P ← csub(P - N)`; `←` = load at the end of the cycle, unlisted registers hold).
   Two forms with the same content:
   - **Table** in `doc/design.md`: one row per state: state name, register
     transfers, active control signals, next state / branch condition.
   - **Graph** `doc/rts/<top>_rts.dot` (+ SVG): one node per state
     (`shape=box`, label = state name in bold on the first line, then one
     register transfer per line, conditional transfers as `if c: ...`; control
     signals are left out, they are in the table), edges = transitions labeled with
     the branch condition, branches drawn as a `shape=diamond` node with the
     condition and `1`/`0` edges so a branch is visible at a glance. Group
     sub-sequences (e.g. a shared multiplier loop) in a dashed `subgraph cluster_*`
     like the FSM graph. Every state of the FSM graph appears exactly once.
9. **FSM:** state graph as `doc/fsm/<top>_fsm.dot` (+ SVG), state encoding
   (binary / one-hot / gray, register width, reason). Check: **≥ 16 states, ≥ 1
   branch**. State names (`S_IDLE`, `S_LOAD`, ...) are used unchanged in the RT
   table, the RT graph, the FSM graph and the Verilog. Check that RT table, RT graph
   and FSM graph have the same set of states and transitions.

Log entry: the chosen schedule and encoding and why, the variants that were rejected,
and how the 16 states / branch requirement is met.

**Checkpoint:** present the chosen schedule, datapath, state list and the rendered
RT and FSM graphs, wait for OK.

## Phase 3: RTL

Follow `references/modular-rtl.md`. Write the building blocks first, then the state
handler, then the top. If a generator was chosen, write `gen/` (thin
`gen/generate` bash wrapper around `python3 gen/<top>_generator.py`, like
`../fft/gen/generate`); it writes into `source/rtl/genout/`, and reuses the number
format helpers of `python/<top>_ref.py` so constants can't drift apart.

Fill `sim/rtl.f` (leaves first, top last). Run `make -C sim/verilator lint` if
verilator is installed and fix everything. Do the checks at the end of
`references/modular-rtl.md`.

Log entry: the module hierarchy, every place where the RTL deviates from
`doc/design.md` (and update `design.md`, the RT graph and the FSM graph so they
match again), lint warnings that were
fixed or deliberately kept and why.

**Checkpoint:** show the module hierarchy (tree), lint result, state count.

## Phase 4: testbenches

Follow `references/verification.md`. One self-checking test per file in
`source/tb/<x>_test.sv`, module name = file name, using `tb_utils.svh`. The tests
together must cover all functions: every state and every transition (each branch in
both directions), the value range including min/max/zero and overflow cases, reset
in every phase, protocol corner cases, plus random vectors against the reference
model. Each check prints its inputs, the actual and the expected output where that
makes sense (see "Readable logs" in `references/verification.md`). Mark which tests also run on the netlists (port-only, `+define+GATE`) and set
`GATE_TESTS` in `sim/Makefile` if not all of them do.

Write a test plan table into the project README: test → what it checks → which
requirement / FSM branch it covers. Log entry: the test set and the reasoning behind
the corner cases, which tests are RTL-only and why.

## Phase 5: local simulation (verilator)

If verilator is available:

```sh
make -C projects/<name>/sim/verilator regress     # all tests, PASS/FAIL per test
make -C projects/<name>/sim/verilator <x>_test TRACE=1   # waves in sim/genout/waves/
make -C projects/<name>/sim/verilator cov         # line/toggle coverage, cov/annotated/
```

Every test must pass. A mismatch is a bug in the RTL, the test or the reference
model; find which. If the reference model turns out wrong, tell the user before
changing it (they verified it in Phase 1). Look at the coverage annotation and add
tests for uncovered states, branches and toggles of the datapath. Without
verilator, review the testbenches carefully against the RTL instead and say clearly
that nothing was simulated.

Log every bug while you fix it (symptom, which test found it, cause, fix), every test
added for a coverage gap, and at the end the final `regress` output and coverage
summary as a **Result** with the verilator version. Also put the latest regress and
coverage summary into the project README (section "Local results").

**Checkpoint:** regress result, coverage summary, open points.

## Phase 6: synthesis and layout setup

The templates are already in place (Phase 0). Adjust:

- `syn/sdc/<top>.sdc`: clock period from the design goal (default 20 ns like
  `../fft`; tighter for a speed goal), input/output delays. Keep `PERIOD` in
  `lay/design.tcl` equal.
- `lay/pins.tcl`: replace the `__*_PINS__` placeholders with the real port bits
  (every bit of a bus listed, `in[0] in[1] ...`): inputs left, data outputs right,
  status outputs bottom, or another clear arrangement.
- `syn/scripts/syn.tcl` and `lay/scripts/*.tcl` only if the design needs it
  (e.g. a different port name for reset, which rule 4 of modular-rtl.md avoids).

These run only on the cluster. Check what you can locally: all files referenced by
`syn/design.tcl`/`lay/design.tcl` exist or are produced by the previous step,
`grep -rn '__[A-Z_]*__' projects/<name>` finds nothing, `make -n` of every target
expands correctly. Log entry: clock period and why, pin arrangement, any script
changes.

## Phase 7: hand-off

1. Complete the project README: how to run everything locally and on the cluster,
   the test plan, which results are still open (all cluster results). Tick the
   phases in the status list. Check that the project's line in the root README's
   Projects list still matches.
2. `.lcp_block` files: `sim/verilator/` and `doc/` must have one (not needed on the
   cluster). `python/` is needed there (`make vectors`).
3. Tell the user how to transfer and run it:

   ```sh
   # local, from the repo root, after opening a terminal in the target dir in the VNC session
   python ../Lageos-Cluster-Paste/lcp.py projects/<name>
   ```

   ```sh
   # on the cluster, in projects/<name>
   make -C sim regress            # RTL, ncverilog (COV=1 for code coverage, then make -C sim cov_report)
   make -C syn syn                # Design Compiler, results/ and reports/
   make -C sim regress_gate       # tests on the synthesized netlist
   make -C lay lay                # Innovus, all P&R steps
   make -C sim regress_lay        # tests on the post-layout netlist with SDF
   ```

   `lcp.py` only sends changed files on the next run (`--force` sends everything).
4. Log entry: hand-off, and the list of results that are still open on the cluster.
5. Point to the `circuit-design-report` skill for the written report.

When the user later reports cluster results or problems (a failing gate-level test,
timing violations, numbers from the reports), log them as **Result**/**Bug** entries
marked "cluster", and fix the cause like in Phase 5.

## Continuing an existing project

Read `projects/<name>/README.md` (status list, decisions), `doc/log.md` (history,
open points), `doc/design.md` and
the RTL, then continue with the first unfinished phase. Changes to an earlier phase
(e.g. a new state) ripple forward: update `doc/design.md`, RTL, tests and README
together so names stay consistent.
