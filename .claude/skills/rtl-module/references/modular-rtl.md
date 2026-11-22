# Writing modular RTL (readable in Virtuoso)

Adapted from the `rtl-modularize` skill of `../fft`. There, a finished monolithic
design was converted afterwards. Here the RTL is written modular from the start, so
there is only one RTL variant and no `_modular` copy.

## Why

The synthesized netlist is imported into Cadence Virtuoso as a schematic. Every
module instance becomes a symbol you can recognize and descend into. Logic written
directly inside a module (`always`, `assign`, `case`, `for`) is flattened into
anonymous standard cells. DC keeps the hierarchy (`compile_ultra -no_autoungroup` in
`syn/scripts/syn.tcl`), so the module structure of the RTL is exactly what the reader
sees.

**The top module contains only instances and the wires between them.** Every bit of
logic lives in a small module whose name says what hardware it is. The schematic
reads as *controller → control signals → muxes → operators → registers*, i.e. the
datapath + FSM structure the course asks for.

## Hard rules

1. **Top = instances + wires.** No `always`, `case`, `if`, `for`, and no `assign`
   other than renaming, slicing or concatenating wires.
2. **FSM separated from the datapath.** `<top>_state_handler` holds the state
   register and the next-state logic. It outputs decoded control signals (mux
   selects, register enables, counter clear/enable, `done`), not the raw state into
   every mux. If the decoding is large, put it into `<top>_control_decoder` next to it.
3. **One module per file**, file name = module name, Verilog-2001 (`.v`).
4. **Clock and reset convention:** ports `clk` and `rst`, `rst` is **active low and
   asynchronous**: `always @(posedge clk or negedge rst)`. The syn/lay scripts rely
   on the port names (`set_ideal_network [get_ports rst]`, `globalNetConnect rst`,
   SDC false path from `rst`).
5. **Register modules are named `<name>_storage` or `<name>_register`**, never
   `bank` or `memory` (that suggests an SRAM macro, a flip-flop array is not one).
6. **Name modules after the hardware they are.** Routing → `mux` in the name
   (`<top>_operand_mux`, `mux4`), constant tables → `_rom`, counters → `counter`,
   comparisons → `eq_const`/`cmp`. No vague `logic`, `unit`, `select`, `block`.
   Instance names start with `u_` and say what they do (`u_state_handler`,
   `u_acc_register`, `u_operand_mux_a`).
7. **No latches, no multiple drivers, no width mismatches.** `verilator --lint-only
   -Wall` (`make -C sim/verilator lint`) has to be clean, or every remaining warning
   is explained in the project README.
8. **Synthesizable subset only** in `source/rtl/`: no `initial`, no delays, no
   `$display`, no `real`. Testbench code stays in `source/tb/`.

## Building blocks

Prefer a few **parameterized, reusable** modules instantiated many times over many
one-off modules: the same symbol repeated reads easily in Virtuoso.

| Block | Module (suggested) | Contents |
|---|---|---|
| FSM | `<top>_state_handler` | state register + next-state logic, outputs decoded control signals |
| Mux | `mux2`, `mux4`, `mux_n #(.N, .WIDTH)` | `out = in[sel]`, nothing else |
| Register | `dff_reg #(.WIDTH)`, `dff_en_reg #(.WIDTH)` | one register with reset and optional enable |
| Register storage | `<name>_storage` | register array with write address/enable and read ports |
| Counter | `counter #(.WIDTH)` | increment, clear, enable, optional `done` at a terminal count |
| ROM | `<name>_rom` | `case (addr)` returning constants (coefficients, tables) |
| Comparator / decoder | `eq_const #(.VALUE)`, `decoder` | `eq = (a == VALUE)` |
| Arithmetic | `adder`, `subtracter`, `multiplier`, `shifter`, ... | one operator each, width parameterized, overflow output if the format needs it |

Guidelines:

- **Defaults are mux inputs.** A value that is `0` except in some states is a mux
  with a constant-zero input.
- **Constants selected at runtime become ROMs**, plain configuration values
  (`WIDTH`) stay parameters.
- **Granularity:** a module is worth having when its symbol tells the reader
  something. Don't wrap a single inverter; do wrap anything that produces more than
  a handful of cells.
- **Operators are shared resources** if the design goal is area: one adder +
  operand muxes, scheduled by the FSM over several states. For speed, instantiate
  more operators or pipeline. The choice follows the scheduling of Phase 2.
- **State encoding:** use `localparam` names (`S_IDLE`, `S_LOAD`, ...) that match the
  state names in `doc/design.md`, binary encoded unless Phase 2 decided otherwise.

## Checks before leaving Phase 3

1. `make -C sim/verilator lint` clean (if verilator is installed).
2. grep the top for `always|case|if|for|assign` — only wire renames may remain.
3. State names in `<top>_state_handler` = state names in `doc/design.md`.
4. FSM has ≥ 16 states and ≥ 1 branch (course requirement).
5. Every module in `sim/rtl.f`, leaves first, top last.
