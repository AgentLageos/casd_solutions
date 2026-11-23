---
name: circuit-design-report
description: Write the written report (Beleg) for an RTL module project in projects/<name>/ (datapath + FSM in Verilog, simulation, synthesis, place & route) as a LaTeX project in projects/<name>/report/, set up from the LaTeX template repository and tracked by the main repo. Takes the requirements file `report` in the repo root and the project as sources, writes everything that can be derived from the project, and leaves clearly marked placeholders for results that only exist on the EDA cluster (synthesis/P&R reports, layout screenshots, waveforms, coverage numbers). Use when the user asks to write, draft, structure or extend a report, Beleg, documentation or thesis chapter for one of the hardware projects.
---

# Report for a circuit design project

Adapted from the skill of the same name in `../fft`. Projects here are created by the
`rtl-module` skill, so their layout is known (see below).

## Ask first: language and author

Before anything else, ask both questions in one AskUserQuestion call, even if an
earlier report or the requirements file suggests an answer:

1. **Language:** German or English. This sets babel (`ngerman` / `english`), all
   prose, chapter and section headings, captions, the bibliography heading, and
   the labels of the placeholder macros (see
   [Placeholders](#placeholders)). Code identifiers (states, signals, modules)
   stay as in the code in both languages.
2. **Author:** add a name (the user types it via "Other"), or leave it blank.
   With a name, set `\author{<name>}`. Blank means `\author{}`: no name anywhere
   in the document (title page, PDF metadata, headers), and no `\authornote`
   asking for it. Don't take a name from git config or an earlier report.

Record both answers and apply them consistently in every file of the report.

## Inputs

Find these before writing anything. Apart from language and author (asked
above), ask only for what you cannot find, plus the base instance for scalable RTL (see [Scalable RTL](#scalable-rtl-ask-which-instance-is-the-base)),
which you always ask for.

1. **Requirements file:** `report` in the repo root. It defines the chapters and
   what each must contain. It wins over everything below if they disagree.
2. **Project:** `projects/<name>/`. Read in this order: `README.md` (decisions of
   Phase 0, test plan, status), `doc/design.md` (algorithm, number format, interface,
   DFG, scheduling variants, datapath, RT sequences, FSM), `doc/log.md` (decisions
   with reasons, bugs found and fixed, local and reported cluster results; see
   below), `python/<top>_ref.py`
   (reference model), the RTL top and state handler, the building blocks, the
   testbenches, `syn/sdc/`, `syn/scripts/syn.tcl`, `lay/scripts/`.
3. **LaTeX template:** clone it from
   `git@github.com:AgentLageos/lageos_tud_tex_template.git` (see
   [Set up the report project](#3-set-up-the-report-project)), then read its
   README, Makefile, `main.tex` and the chapter files to learn the document class,
   language setting, build command and folder layout.

If the project status shows phases that are not done yet (e.g. no tests), tell the
user and ask whether to write the report anyway with placeholders for the missing
parts.

## Project layout

```
README.md                    decisions, test plan, how to run, status
python/<top>_ref.py          software reference implementation (ideal + bit-accurate model)
python/gen_vectors.py        test vector generation from the reference model
source/rtl/                  modular RTL: <top>.v (instances only), <top>_state_handler.v, building blocks
source/rtl/genout/           generated RTL, only if the project has a generator in gen/
source/tb/                   self-checking tests <x>_test.sv, tb_utils.svh
sim/, sim/verilator/         ncverilog flow (cluster), verilator flow (local)
syn/, lay/                   Design Compiler and Innovus run dirs, scripts/, sdc/
doc/design.md                design document of Phase 2 (current state)
doc/log.md                   append-only project log: decisions, bugs, results per phase
doc/dfg/, doc/rts/, doc/fsm/ Graphviz sources (.dot) and SVGs of DFG, RT sequences, state graph
```

- **`doc/log.md` is the history, `doc/design.md` and the code the current state.**
  If they disagree, the current state wins and the log explains how it changed. Use
  the log for: the reasons behind design decisions (goal → schedule → encoding),
  rejected alternatives, the "interesting" aspects the requirements ask for (bugs
  the tests found, corner cases, why a test was added after a coverage gap), and
  results. Results in the log marked as cluster results reported by the user may go
  into the report as values (say where they come from); everything else from the
  cluster stays a placeholder.

- **`genout/` holds generated files.** If the project has a generator, the
  generator is the real source: describe what it generates and from which
  parameters, and name the parameter set the report covers. Generated files can
  still go into the appendix as listings.
- **The RTL is modular from the start**: the top module only contains instances
  (state handler, muxes, storage registers, operators, ROMs), so the synthesized
  netlist loads into Virtuoso as a readable schematic. The behavioral reference is
  the Python model; there is no separate behavioral RTL. The report explains once,
  in its own section, why the circuit was described as structured RTL and
  synthesized instead of drawn by hand (beyond ~100 gates that is how digital design
  is done, and the schematic is a view of the synthesized netlist), and that the
  Virtuoso schematics are generated from it.
- **Graphs:** render the `.dot` files in `doc/` to PDF for the report
  (`dot -Tpdf`), writing into the report project (`src/figures/`), not into
  `doc/`. Check they match the current RTL (state names, state count).

### Scalable RTL: ask which instance is the base

If the RTL is scalable (Verilog parameters that change the structure, or a
generator), **ask before writing** (AskUserQuestion) which instance the report
takes as its base, unless the requirements file or the user already says it:

- **One concrete instance** (recommend the one the tests and the syn/lay flow use):
  all figures, numbers, state counts and results refer to it.
- **The general design plus one instance**: additionally describe which parameters
  exist, what scales with them (states, registers, operators, latency, widths) and
  what stays fixed, with the concrete instance as the worked example.

Record the answer and describe the chosen instance consistently in every chapter.

## Hard rules

1. **The report lives in `projects/<name>/report/` and is part of the main
   repo.** Clone the template there and delete the clone's `.git` right away, so
   the files are plain files tracked by the main repo (no nested repo, no
   submodule, nothing pushed to the template's remote). Only `report/build/` is
   ignored (project `.gitignore`), except the compiled PDF, which is always
   tracked; everything there is rebuilt by `make`. Put a
   `.lcp_block` into `report/` so it is not sent to the cluster. If the directory
   already exists, look at it and ask before reusing or replacing it.
2. **Nothing is staged, committed or pushed** in the main repo. Don't modify the design project (RTL, tests, flow, doc/) at all;
   if you find a problem there, report it.
3. **Never invent results.** Everything that needs an EDA tool run (area, timing
   slack, critical path, utilization, power, cell count, coverage percentages,
   waveforms, schematics, layout pictures, DRC/LVS results) lives on the cluster.
   Put a placeholder there (see [Placeholders](#placeholders)) that says exactly
   what to insert and where it comes from (make target, report file, tool window).
   Numbers derived from the RTL or the reference model (register bits, state count,
   latency in cycles, operator count, error statistics the Python model prints) are
   allowed; say where they come from. Results of the local verilator runs may be
   reported as such (state the tool), the cluster ncverilog results still get
   placeholders.
4. **Only write what the project shows.** If a design decision is not documented
   in the README or `doc/design.md`, write the most plausible reading of the code
   and mark it with `\authornote{...}` for the author to confirm.
5. **Consistent naming.** States, signals, modules and registers carry the same
   names in the text, the DFG, the RT sequences, the state graph, tables and the
   Verilog. Take the names from the code and `doc/design.md`.
6. **Every figure and listing gets an explanation** in the text: what is shown,
   what to look at, why it matters. No figure without a `\ref` in the running text.
7. **Source code in the appendix is uncommented reference code**: copy the files
   into the report project and include them with `\lstinputlisting`. Explanations
   go into the chapters, not into the listings.
8. **The document must build.** Run the template's build (e.g. `make pdf-new`) and
   fix all errors and undefined references before you report back.

## Procedure

### 1. Map requirements to sources

Make a table (for yourself, and show it to the user at the end) with one row per
item of the requirements file:

| Requirement | Source in project | Status |
|---|---|---|
| Referenzimplementierung | `python/<top>_ref.py` | write |
| Zahlenformat | `doc/design.md`, README decisions | write |
| Verifikation | README test plan, `doc/log.md` (bugs found, coverage) | write |
| Kritischer Timingpfad | `syn/reports/*timing*` (cluster) | placeholder |
| DFG | `doc/dfg/<top>_dfg.dot` | figure |
| RT-Folgen | `doc/rts/<top>_rts.dot` (graph), RT table in `doc/design.md` | figure + table |

Status is one of: `write` (text from project facts), `figure` (graph in the
project), `placeholder` (cluster result), `author` (needs a decision or fact only
the author has, e.g. supervisor; not the author name, which was asked up front).

### 2. Typical content per chapter

Adapt to the requirements file:

- **Einleitung / Introduction**: task, motivation, design goal in one paragraph,
  structure of the report.
- **Algorithmus / Algorithm**: mathematical description, design goal and how the
  architecture follows from it, software reference model (ideal and bit-accurate
  model, how test vectors are derived from it), memory layout of input and output,
  number format (range, resolution), range and precision analysis (where values
  grow, rounding, overflow, error statistic of the reference model), abort and
  error criteria.
- **Theoretische Vorbereitung / Theory**: DFG; scheduling variants (ASAP, ALAP,
  resource-constrained, pipelined) with latency and operator count, and the reason
  for the chosen variant; datapath architecture from building blocks; RT sequences
  per state; FSM state graph and state encoding.
- **Implementierung / Implementation**: datapath schematic, behavioral description
  of FSM and control logic (state handler), schematic of the whole circuit,
  simulation and verification (test plan from the README: which test checks what,
  how value range and FSM branches are covered, RTL first, then gate-level and
  post-layout netlist), synthesis and layout (constraints, critical path, area,
  utilization, power), with screenshots and explanations.
- **Zusammenfassung und Auswertung / Summary**: results against the design goal,
  met requirements ("≥ 16 states, ≥ 1 branch"), limitations, improvements.
- **Literaturverzeichnis**, **Anhang** (top module, state handler, building
  blocks, then tests).

Point out the "interesting" aspects explicitly: FSM branches, critical path,
corner cases the tests found, overlapping phases.

### 3. Set up the report project

```sh
cd projects/<name>
ls                             # report/ must not exist yet
git clone git@github.com:AgentLageos/lageos_tud_tex_template.git report
rm -rf report/.git             # part of the main repo, not a nested clone
touch report/.lcp_block
grep -qx 'report/build/\*' .gitignore || printf '%s\n' 'report/build/*' '!report/build/*.pdf' >> .gitignore
```

(Adding the `report/build/*` / `!report/build/*.pdf` rules to the project
`.gitignore` is the only change allowed
outside `report/`. Older projects may still have a `report/` line there from the
`rtl-module` template; tell the user instead of building into an ignored
directory.) Keep the template's mechanism (layout switch, Makefile).

Known template problems, fix them in the clone (all of them broke the build or
the typesetting of the modexp report):

- The classic-only logo shift `\setlength{\tud@dim@logox}{...}` in `main.tex`
  breaks `make pdf-new`: wrap it in `\ifdefined\tud@dim@logox ... \fi`.
- `tudcdreprt` (new layout) loads no babel, so hyphenation and the names
  (Kapitel, Abbildung) are English: add `\usepackage[ngerman]{babel}` or
  `\usepackage[english]{babel}` (the chosen language) before the other packages.
  Check that the classic layout's language option matches too.
- `tudscrreprt` (classic layout) sets a siunitx key that siunitx v3 rejects
  (`series-version-mapping/bx`): use the shim in `latex-snippets.tex`.
- No biber run in the Makefile: see below.

Inside `src/`:

```
src/main.tex             metadata, packages, \input of chapters, appendix
src/chapters/NN-*.tex    one file per chapter
src/figures/             images (rendered graphs, later cluster screenshots)
src/code/                source files for the appendix listings
src/literature.bib       references
```

Replace the template's example chapters. Copy the preamble additions from
`latex-snippets.tex` (next to this file) into `main.tex`: listings style for
Verilog, placeholder macros, author notes. If you add a bibliography with
biblatex/biber, add the biber run to the Makefile between the LaTeX runs and check
that it works with the template's `-output-directory`.

### 4. Figures

- Render the project's `.dot` graphs to PDF. Generate missing structural diagrams
  yourself if the data is there (e.g. a datapath block diagram with TikZ from the
  building block list in `doc/design.md`), consistent with the code.
- Anything that needs a tool GUI or tool run (Virtuoso schematics, SimVision
  waveforms, Innovus layout, DC timing report excerpts) is a `\clusterfig`.

### 5. Placeholders

Use the macros from `latex-snippets.tex`. Their labels are German (`Platzhalter`,
`Autor`); for an English report change them to `Placeholder` and `Author note`,
and write the placeholder texts in English. Each placeholder names **what** to
insert and **where it comes from** (example in German):

```latex
\clusterfig{Finales Layout nach Place \& Route}
  {Innovus: \texttt{make -C lay lay\_open}, Screenshot des gesamten Cores mit Power-Ring}
  {fig:layout}

Die Gesamtfläche beträgt \clusterval{Fläche in \si{\micro\metre\squared}}
  {\texttt{syn/reports/<top>.mapped.area.rpt}, Zeile \enquote{Total cell area}}.
```

Write the surrounding text so it reads correctly once the value is filled in, and
already explain what it shows and how to interpret it. List all placeholders in
your reply so the author can work through them on the cluster.

### 6. Build and check

- Build all layout variants the template supports; fix errors, overfull boxes in
  tables/listings, undefined references and citations.
- Check every number in the text against the project.
- Check naming consistency (rule 5) across text, figures and listings.

### 7. Report back

Tell the user: the path of the report project, the chapter files, the requirement
table from step 1 with each placeholder and `\authornote`, and anything in the
project that contradicts its documentation (e.g. README says synchronous reset,
RTL uses an asynchronous one). Leave everything uncommitted in the main repo.
