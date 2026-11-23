# hcm: Findings from the feasibility discussion

Date: 2026-11-20. Pre-concept notes; nothing here is decided yet.

## 1. x86 CPU in Verilog (rejected as too large)

| Target | Rough effort (solo) | Notes |
|---|---|---|
| Simple RISC-V/MIPS core (comparison) | days to weeks | fixed 32-bit instructions, trivial decode |
| 8086 / 80186 (16-bit real mode) | months to a year | ~100 base instructions + ModR/M addressing; the only realistic x86 target |
| 80386 (protected mode, paging) | 1-3+ years | descriptors, privilege rings, TLB, task switching |
| Pentium-class with x87 FPU | multi-year | FPU alone is a major project |
| Modern x86-64 | not feasible solo | thousands of instructions, 5000+ pages of manuals |

Why x86 is hard in hardware:
- variable-length instructions (1-15 bytes: prefixes, opcode, ModR/M, SIB, disp, imm)
- almost every instruction can take a memory operand
- six arithmetic flags with edge cases (AF, OF)
- segmentation, string ops with REP (interruptible), BCD ops, LOCK
- precise exceptions/interrupts, software relying on undocumented quirks

Every hobby x86 core is microcoded (small internal engine + micro-op ROM).
References: ao486 (486 SX, Verilog, boots Win95), Zet (8086), s80x86 (80186,
readable), Ken Shirriff's 8086 die analysis, SingleStepTests 8086 JSON suite.
Most of the effort in an x86 core goes into verification, not RTL.

## 2. Stack machine for f(x)

Cost of "arbitrary f" and "arbitrary x":

| Scope | Difficulty | Needs |
|---|---|---|
| polynomials, integer x | very easy | integer add/sub/mul |
| rational functions | easy-moderate | multi-cycle divider, div-by-zero handling |
| real x | moderate | fixed point (simple) or IEEE 754 (rounding, denormals) |
| sin/cos/exp/log/sqrt | moderate-hard | CORDIC, or series in software |
| any computable function | moderate | branches + call/return + memory (Turing complete) |
| arbitrary-precision x | hard | bignum in memory, slow loops |
| literally any function | impossible | uncomputable functions exist |

## 3. Chosen direction: Turing-complete stack machine

Requirement: compute any computable function. That is Turing completeness and
does not require much hardware.

Sufficient conditions:
1. two stacks, or one stack + random-access memory (one stack alone is only a
   pushdown automaton)
2. a conditional branch (`JZ`)
3. minimal arithmetic (in theory INC/DEC or SUB is enough)

Everything else (mul, div, bignum, transcendental functions) can be software.

Caveat: real hardware has finite memory, so the machine is bounded. It
computes any computable function whose computation fits in memory, like
every real computer.

### Sketch of the instruction set (~15 instructions, 1 byte each, no operand decoding)

| Instruction | Effect |
|---|---|
| `PUSH n` | push constant |
| `DUP` `DROP` `SWAP` `OVER` | stack shuffling |
| `ADD` `SUB` `AND` `XOR` | ALU |
| `LOAD` `STORE` | memory access at address on top of stack |
| `JMP a` `JZ a` | jumps |
| `CALL a` `RET` | subroutines via the return stack |
| `HALT` | stop, result on top of stack |

Structure: data stack + return stack (+ optional RAM), PC, program ROM.

### Effort estimate

| Part | Effort |
|---|---|
| datapath (two stacks, ALU, PC), ~150-300 lines | a few days |
| testbench + programs (factorial, GCD, Fibonacci, recursion) | a few days |
| Python assembler | 1 day |
| FPGA bring-up (optional) | a few days |

Total about 1-2 weeks.

### Demonstrating Turing completeness
- Ackermann function: not primitive recursive, needs real recursion
- a Brainfuck interpreter written in the machine's code

### Reference
- J1 Forth CPU (James Bowman): complete 16-bit stack CPU in ~200 lines of Verilog

## 4. Typical CPU interfaces

| Group | Typical signals | Notes |
|---|---|---|
| Clock/reset | `clk`, `rst`/`rst_n` | large chips: PLL inputs, clock enable, sleep |
| Memory | `addr`, `wdata`, `rdata`, `we`/`rd`, `valid`/`ready`, `byte_en` | most important interface; von Neumann (one bus, fewer pins) vs. Harvard (separate instruction/data buses, parallel access; J1 is Harvard) |
| I/O | memory-mapped (LOAD/STORE to peripheral addresses), port I/O (`IN`/`OUT`, x86), GPIO | memory-mapped is the most common |
| Interrupts | `irq`, `nmi`, `irq_ack`, vector/ID | larger systems use an interrupt controller |
| Status/control | `start`, `halt`/`done`, `busy`, `error`/`trap`, `stall` | error: invalid opcode, stack over/underflow, div by zero |
| Debug/test | JTAG (TCK, TMS, TDI, TDO), single-step, breakpoints, scan chain (`scan_en`, `scan_in`, `scan_out`) | scan chain for ASIC manufacturing test |
| Program loading | hard-wired ROM, loadable memory (`prog_we`, `prog_addr`, `prog_data`), or fetch from external bus | ROM: no pins, but fixed at tape-out |

Standard buses in larger systems: AXI, AHB, APB (ARM), Wishbone, TileLink (RISC-V).

### Candidate minimal interface for hcm

Pins are expensive in this flow (modexp needed a word-serial 32-bit bus to stay
at 71 pins), so stacks, RAM and program memory stay on the chip and there is no
external memory bus.

| Group | Signals |
|---|---|
| Clock/reset | `clk`, `rst_n` |
| Program loading | `prog_we`, `prog_addr`, `prog_data` (or serial over the data bus) |
| Input x | `x_in[W-1:0]` + `x_valid`, or x pushed onto the stack before start |
| Output f(x) | `result[W-1:0]` (top of stack at halt) |
| Control/status | `start`, `busy`, `done`, `error` (stack overflow, invalid opcode) |

## Open questions for the concept phase
- word width (16/32 bit?), stack depths, RAM size
- I/O: how x is loaded and f(x) read out
- this repo's flow is ASIC (sim/syn/layout run on the cluster, as in modexp),
  so the FPGA bring-up row above does not apply; Verilator/Icarus mentions
  are general references only
- program storage: hard-wired ROM vs. loadable program memory (affects area
  and pin count)
