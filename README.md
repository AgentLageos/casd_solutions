# CASD solutions

Digital circuit designs for a certain university course: each design is
a datapath with FSM and control logic in Verilog, verified by simulation, then
synthesized and placed & routed for a certain 0.35 µm standard-cell library.

The designs are created with Claude Code skills in this repo. A skill sets up a
new project in `projects/`, walks through the design in phases and writes the flow
for the EDA cluster. A second skill writes the report.

## Projects

The `rtl-module` skill adds a line here for every new project.

- [`modexp`](projects/modexp/) — modular exponentiation b^e mod n, square-and-multiply with interleaved modular multiplication (small area, 32-bit unsigned integer), created 2026-11-20
- [`horner_poly`](projects/horner_poly/) — polynomial f(x) by Horner's method, generated for a fixed degree (default 6), library module for other modules (high speed, fully pipelined, IEEE binary32 float), created 2026-11-23
- [`equation_bisection`](projects/equation_bisection/) — root of a degree-6 polynomial by the bisection method, f(x) via `horner_poly6` (balanced, IEEE binary32 float), created 2026-11-26
- [`equation_newton`](projects/equation_newton/) — root of a degree-6 polynomial by Newton's method, f(x) and f'(x) via one `horner_poly6`, sequential fp divider (balanced, IEEE binary32 float), created 2026-11-26

## Repository layout

```
report                          requirements for the written report (chapters, grading criteria)
req                             requirements for the rtl-module skill itself
projects/<name>/                one directory per RTL module (see below)
.claude/skills/rtl-module/      skill: create a new module project, phase by phase
  SKILL.md                      the phases and rules
  references/modular-rtl.md     how the RTL is structured (readable in Virtuoso)
  references/verification.md    testbench conventions and test set
  templates/                    Makefiles, file lists, SDC, pins and the dc_shell/innovus scripts
.claude/skills/circuit-design-report/   skill: write the report as a LaTeX project
```

## Creating a new module

Ask Claude Code for a new module, e.g. *"create a new module that computes the
integer square root of a 32 bit number"*, or call the skill directly with
`/rtl-module`. It creates `projects/<name>/` and works through these phases. After
each phase it stops and waits for your OK.

| Phase | What happens | Result |
|---|---|---|
| 0 Intake | Asks what the project should be called first (the name is also the top module name). Checks if verilator is installed (and asks whether to install it). Asks for the design goal (area/speed), the implementation, the number format, parameterization and whether a generator is worth it, and the interface. Then sets up the project from the templates and adds it to the [Projects](#projects) list. | `README.md` with decisions and status |
| 1 Reference | Python reference model: an ideal model plus a bit-accurate model of the number format, with examples and an error statistic. **You verify these results** before anything else is built on them. | `python/<top>_ref.py`, `python/gen_vectors.py` |
| 2 Architecture | DFG, scheduling variants (ASAP/ALAP/...), datapath from building blocks, RT sequences (table and graph), FSM with ≥ 16 states and ≥ 1 branch, state encoding | `doc/design.md`, `doc/dfg/`, `doc/rts/`, `doc/fsm/` |
| 3 RTL | Modular Verilog. The top only instantiates and wires, the FSM is its own state handler module, so the synthesized netlist reads as a schematic in Virtuoso | `source/rtl/`, `sim/rtl.f` |
| 4 Tests | Self-checking testbenches covering every state, branch, corner value and protocol case, plus random vectors from the reference model | `source/tb/`, test plan in the README |
| 5 Local simulation | Lint, all tests and coverage with verilator, bugs are fixed until everything passes | `sim/verilator/` |
| 6 Syn/lay setup | Clock constraint from the design goal, pin placement, Design Compiler and Innovus flows | `syn/`, `lay/` |
| 7 Hand-off | README completed, instructions for the cluster | |

To continue a project in a later session, ask Claude to continue it. The skill reads
the status list in the project README and picks up at the first open phase.

### Rules the skill follows

- **The project is documented while it is built.** `README.md` and `doc/design.md`
  describe the current state; `doc/log.md` is an append-only log with an entry per
  phase and for every decision, bug and result in between (what, why, how it was
  found). The report skill uses it as a source.
- **No EDA tools run locally.** ncverilog, Design Compiler, Innovus and the c35
  hitkit only exist on the cluster. Claude writes the flow but never runs it and never
  invents its results.
- **Generated files go into `genout/`** next to their kind (`source/rtl/genout/`,
  `sim/genout/`, ...) and are never edited by hand.
- **Generators and generated Makefiles only when necessary.** RTL, tests and
  Makefiles are written by hand. A Python generator (`gen/`) is only used if a
  parameter changes the structure of the circuit.
- **Bit-exact tests** against the Python model. A failing test is never weakened,
  the bug gets fixed.
- Nothing is committed unless you ask.

## Project layout

```
projects/<name>/
  README.md          decisions, interface, test plan, how to run, phase status
  python/            reference model and test vector generator
  gen/               generator, only if one was chosen
  source/rtl/        RTL, one module per file
  source/tb/         tb_utils.svh and one <x>_test.sv per test
  sim/               ncverilog run dir (cluster): Makefile, rtl.f, gate.f, lay.f
  sim/genout/        test vectors, results, waveforms
  sim/verilator/     local verilator flow (has a .lcp_block)
  syn/               Design Compiler run dir: Makefile, design.tcl, sdc/, scripts/
  lay/               Innovus run dir: Makefile, design.tcl, pins.tcl, scripts/
  doc/               design.md (current design), log.md (decisions, bugs, results per phase), DFG and FSM graphs (has a .lcp_block)
  report/            LaTeX report, own git clone (circuit-design-report skill)
```

`sim/rtl.f` is the only RTL file list: ncverilog, verilator and `syn/design.tcl`
all read it.

## Running a project

### Locally (verilator)

Verilator ≥ 5 is needed (`sudo dnf install verilator` on Fedora).

```sh
cd projects/<name>
make -C sim vectors                    # test vectors from the reference model
make -C sim/verilator lint             # lint the RTL with all warnings
make -C sim/verilator regress          # run all tests, PASS/FAIL per test
make -C sim/verilator <x>_test TRACE=1 # one test, waves in sim/genout/waves/
make -C sim/verilator cov              # line/toggle coverage, sim/verilator/cov/annotated/
```

### On the cluster

Copy the project with [Lageos-Cluster-Paste](../Lageos-Cluster-Paste): open a
terminal in the VNC session in the directory to copy into, then run locally from the
repo root:

```sh
python ../Lageos-Cluster-Paste/lcp.py projects/<name>
```

Directories with a `.lcp_block` (`sim/verilator/`, `doc/`, `report/`) are skipped.
A second run only sends changed files (`--force` sends everything again).

On the cluster, inside `projects/<name>`:

```sh
make -C sim regress          # all tests on the RTL with ncverilog
make -C sim <x>_test COV=1   # with code coverage, after all tests: make -C sim cov_report
make -C sim <x>_test_gui     # SimVision
make -C syn syn              # Design Compiler -> syn/results/<top>.syn.v, syn/reports/
make -C sim regress_gate     # tests on the synthesized netlist (+define+GATE)
make -C lay lay              # Innovus: init_design floorplan place cts route finish verify
make -C lay lay_open         # open the finished layout
make -C sim regress_lay      # tests on the post-layout netlist with SDF timing
```

The `make` targets of each run dir are listed with `make -C sim help` / in the
Makefiles. The syn and lay flows are the ones from `../fft`, adapted to one run dir
per project.

## Writing the report

Ask Claude to write the report for a project, or call `/circuit-design-report`. It
clones the LaTeX template into `projects/<name>/report/`, writes all chapters from
`report` (the requirements) and the project, and leaves numbered placeholders for
everything that only exists on the cluster (area, timing, layout screenshots,
waveforms, coverage).
