# Project Report Roadmap

**Output:** `funger_terminal/docs/report/report.pdf`, in English
**Companion document:** [`../presentation/SLIDE_REVISION_ROADMAP.md`](../presentation/SLIDE_REVISION_ROADMAP.md)
**Baseline:** commit `40308bc`, checked on 2026-12-16

## 1. Goal

Write a technical report that a computer architecture instructor can check without playing the game. Each important claim should lead to three things: the RTL that implements it, a test that checks it, and output from that test.

The report is about the hardware. The game explains why each circuit exists, but story, artwork and controls should stay short.

### What the reference report does well

| Technique | Why it works | Use in this report |
| :--- | :--- | :--- |
| Tasks are mapped to sections on page 2 | The marker finds every answer quickly | Requirement table in section 1 |
| Each module follows one pattern: idea, code, output, waveform | Easy to read and compare | Same pattern for every key module |
| Figures are generated from VCD files | The pictures are real results | Shared VCD-to-figure tool |
| Every testbench ends with one `RESULT` line | Counts can be copied without mistakes | Results table built from logs |
| A design is compared with a separate reference | Finds errors that hand-picked cases miss | Verilog ALU against the Python model |
| A bug is added on purpose | Shows the test can fail | Seeded-bug experiment |
| An appendix explains how to repeat everything | The reader can check the work | One command rebuilds all evidence |

### What to do differently

- **Shorter appendices.** Seven pages of full testbench listings suit a small assignment. This project has 8,119 lines across 34 `.v` RTL files (8,314 including `battle_defs.vh`), so show excerpts and link to the repository.
- **Check captions against figures.** One caption in the reference says "first five corner cases", but the figure shows ten.
- **Explain sequential behavior.** The reference covers only combinational circuits. This project needs clocks, states and handshakes.
- **State the limits.** Separate proof, simulation and work not done.

Use the structure as inspiration. Do not copy its sentences, figures or personal details.

## 2. Confirmed information

### Cover

| Item | Text |
| :--- | :--- |
| University | Troy University |
| Course | CS 3365 – Introduction to Computer Organization and Architecture |
| Instructor | Dr. Nguyễn Đình Hân |
| Group | 2 |
| Project | Fear & Hunger: Terminal Labyrinth – A Turn-Based RPG in Verilog RTL |

Add the semester and submission date when the report is ready.

### Team

| Member | Troy ID | Role | Owns |
| :--- | :-: | :--- | :--- |
| **Nguyễn Công Thành** | 1708159 | **Code lead**, combat datapath | `damage_alu`, `combat_resolver`, `enemy_unit`, `hero_status_unit`, `sanity_meter_unit`, `skill_unit`, `tactical_stance_unit`; integration, code review and final merge |
| Phạm Ngân Chi | 1708253 | System architecture and control | `battle_defs.vh`, `battle_top`, `battle_fsm` |
| Nguyễn Nhật Tân | 1708074 | Memory and items | `character_rom`, `inventory_ram`, `item_unit`, `chest_unit` |
| Hà Thúc Bình | 1708097 | Random numbers, map and verification | `rng_unit`, `map_rom`, `collision_unit`, `encounter_unit`, `loot_unit`; formal proofs, audits and CI |
| Lê Minh Sơn | 1708073 | Display, replay and demo | `monster_rom`, `terminal_ui_tasks.vh`, `tb_play`, `tb_golden_replay`, 15 graphics modules, slides |

The roles follow the module owners in `SLIDE_BLUEPRINT.md` and the Git history.

### Scope and length

- **One hero.** The final design uses a single hero, and section 1 of the report explains the change.
- **No page limit.** Let the content set the length. Cover every core module and every result, but do not repeat a point or paste long listings to add pages. The page counts below are estimates, not targets.

## 3. Report outline

| Section | Estimated pages | Main question | Key figures and tables |
| :--- | :-: | :--- | :--- |
| Cover, abstract, contents | 2 | What is this? | – |
| 1. Introduction | 1.5 | What was required, and where is the answer? | T1 requirements |
| 2. Background | 1.5 | Which ideas does the reader need? | T2 formulas |
| 3. System architecture | 3 | How do the parts connect? | F1 block diagram, F2 state diagram |
| 4. Module design and results | 12 | How does each circuit work? | F3 to F8 waveforms |
| 5. Terminal display | 1 | How does RTL data reach the screen? | F9 pixel mapping |
| 6. Verification | 3.5 | Why should we trust it? | T3 results, T4 seeded bugs |
| 7. Synthesis | 1 | Can it become gates? | T5 cells, T6 logic depth |
| 8. Limits and future work | 1 | What is not shown? | – |
| 9. Conclusion | 0.5 | What did we learn? | – |
| A. Contributions | 0.5 | Who did what? | T7 |
| B. Reproduction | 1 | How can I repeat this? | Commands |
| C. Selected listings | as needed | Where is the full code? | Links by module |

### 3.1 Section 1: Introduction

Open with one paragraph describing the project in plain words. Then add the requirement table. Every row must name a section, so fill the last column at the end.

| Requirement | Module | Report section |
| :--- | :--- | :-: |
| Combinational ALU: `max(2, ATK − (DEF >> 1))` | `damage_alu.v` | 4.1 |
| Saturation and 16-bit widening | `damage_alu.v` | 4.1 |
| 30% flee penalty without division | `damage_alu.v` | 4.1 |
| Clocked control unit | `battle_fsm.v`, `battle_top.v` | 3, 4.2 |
| 32-bit Galois LFSR, 32 clocks per roll | `rng_unit.v` | 4.3 |
| Map ROM and collision through ports | `map_rom.v`, `collision_unit.v` | 4.4 |
| Synchronous RAM with write enable | `inventory_ram.v` | 4.5 |
| Guaranteed keys at 3, 6 and 8 kills | `loot_unit.v` | 4.6 |
| Golden-model comparison | `audit_damage_accounting.py` | 6 |

**Change of scope.** Describe the solo-hero decision here in two or three sentences. The original requirement document describes four heroes, but the group chose one, and `inventory_ram.v` now stores one. An open explanation is better than letting the reader discover it.

### 3.2 Section 2: Background

Explain only what later sections use:

- combinational and sequential logic, with blocking and non-blocking assignments;
- saturation, with one example of 8-bit wrap-around;
- fixed-point scaling: `0.30 ≈ 77 / 256 = 0.3008`;
- Galois LFSR and its polynomial, `x³² + x²² + x² + x + 1`;
- scaling a random number: `(R × 100) >> 16` gives 0 to 99;
- the difference between simulation, formal proof and synthesis.

### 3.3 Section 3: System architecture

**F1, block diagram.** `battle_top` contains 19 core modules including itself. Draw control signals and data with different line styles. Show `combat_resolver` holding two `damage_alu` instances, and `collision_unit` holding `map_rom`. Place the 15 graphics modules outside `battle_top`, because the terminal UI connects them.

**F2, combat state diagram.** Show all 21 states of `battle_fsm.v`. Highlight the path used in waveform `WF-3`, and mark the five states that wait for a key: `B_MENU`, `B_POUCH`, `B_COIN_PROMPT`, `B_COIN_SHOW` and `B_SPOILS`.

Avoid the term "Harvard architecture". The design has separate ROM and RAM, but no processor that fetches instructions.

### 3.4 Section 4: Module design and results

Use the same five parts in every subsection:

1. **Purpose:** one or two sentences.
2. **Design:** a formula, small diagram or table.
3. **RTL excerpt:** 10 to 25 lines copied from the source, with file name and line numbers.
4. **Result:** short console output and one waveform.
5. **Reading the figure:** what happens, when, and why it is correct.

| Section | Module | Must explain | Figure |
| :-: | :--- | :--- | :--- |
| 4.1 | `damage_alu.v`, `combat_resolver.v` | Order of operations, limits at 2 and 255, guard, disarmed enemy rules | `WF-1` |
| 4.2 | `battle_fsm.v` | Waiting states, one-clock enable signals, one full turn | `WF-3` |
| 4.3 | `rng_unit.v` | Request, busy and valid handshake; recovery from zero | `WF-2` |
| 4.4 | `collision_unit.v`, `map_rom.v` | `36y + x = (y << 5) + (y << 2) + x`, map limits, cleared tiles | `WF-6` |
| 4.5 | `inventory_ram.v`, `sanity_meter_unit.v` | Write enable, limits, two updates in one clock | Table |
| 4.6 | `loot_unit.v` | Why three keys are guaranteed after eight kills | `WF-5` |
| 4.7 | `tactical_stance_unit.v` | Stance register followed by combinational outputs | `WF-4` |
| 4.8 | `enemy_unit.v`, `hero_status_unit.v`, `skill_unit.v` | Limb damage, bleed and poison, skill costs and effects | Tables |
| 4.9 | `character_rom.v`, `monster_rom.v`, `item_unit.v`, `chest_unit.v`, `encounter_unit.v` | Stored values, item effects, chest and encounter rules | Tables |

One detail in 4.1 is easy to misreport. `damage_alu` returns 0 against a Spectral enemy, but the player still does damage, because `combat_resolver` applies a minimum of 12 before any panic reduction. Explain both levels.

### 3.5 Section 5: Terminal display

Keep this to one page. Explain that one `▀` character shows two pixels, one through the foreground color and one through the background color. Include a single battle screenshot. State clearly that `tb_play.v` and `terminal_ui_tasks.vh` are simulation code and are not synthesized.

### 3.6 Sections 8 and 9

Section 8 should say:

- the design has not run on an FPGA;
- no timing result exists for a real device, so no clock frequency is claimed;
- formal proofs cover selected properties of eight modules, not the whole game;
- generic cell counts are not FPGA resource counts;
- the graphics modules are outside the synthesized top module.

The conclusion should give three or four lessons the team learned from evidence, such as a bug that a test found. Avoid phrases like "100% perfect" or "zero defects".

## 4. Waveform plan

The deck and the report share these figures. Generate each one once and export it as SVG for slides and PDF for the report.

### 4.1 Figure list

| ID | Shows | VCD source | Window | Status |
| :-: | :--- | :--- | :--- | :--- |
| `WF-1` | ALU special cases | New `tb_wave_damage_alu.v` | 0–100 ns | Testbench needed |
| `WF-2` | One 32-clock random roll | `tb_waveform_trace.v` | 875–1245 ns | Data available |
| `WF-3` | One complete combat turn | `tb_waveform_trace.v` | 780–1715 ns | Data available |
| `WF-4` | Four stances | New `tb_wave_stance.v` | About 50 ns | Testbench needed |
| `WF-5` | Key guarantee in the worst case | New `tb_wave_pity.v` | 8 kills | Testbench needed |
| `WF-6` | One step on the map | `tb_waveform_trace.v` | 165–265 ns | Data available |

`tb_waveform_trace.v` is the only testbench that writes a VCD today. Put the new ones in `tb/` and follow the existing rules. They must also check their results, so a figure can never show a failing run. The static linter and the module counts read that folder, so update "29 testbenches" everywhere after adding files.

### 4.2 `WF-1`: ALU cases

Unless a row says otherwise: hero ATK 33, DEF 21, HP 156; enemy ATK 22, DEF 12; both attack, target torso, `rng_bits = 1`. These results were checked by running the current RTL.

| # | Case | Change | Damage to enemy | Damage to hero |
| :-: | :--- | :--- | :-: | :-: |
| 1 | Normal hit | – | 27 | 12 |
| 2 | Head hit | Target head | 40 | 12 |
| 3 | Upper limit | Target head, hero ATK 200, enemy DEF 0 | 255 | 12 |
| 4 | Critical hit | `rng_bits = 15` | 40 | 12 |
| 5 | Hero guards | Hero action is defend | 0 | 3 |
| 6 | Disarmed enemy tries to guard | Enemy disarmed, enemy action is defend | 27 | 5 |
| 7 | Hero guards against a disarmed enemy | Enemy disarmed, hero action is defend | 0 | 5 |
| 8 | Failed escape | Hero action is flee, flee failed | 0 | 58 |
| 9 | Failed coin flip | Lethal mode | 27 | 47 |
| 10 | Lower limit | Hero ATK 10, enemy DEF 200 | 2 | 12 |

Work through cases 1 and 8 in the text:

- Case 1: `33 − (12 >> 1) = 27`.
- Case 8: the enemy hits for `22 − (21 >> 1) = 12`. The penalty is `(156 × 77) >> 8 = 46`. The total is 58.

Split the figure into two rows of five cases if the labels become too small.

### 4.3 `WF-2` and `WF-3`: one roll and one turn

Verified events from the existing VCD, with a 10 ns clock:

| Time (ns) | Signal | Meaning |
| :-: | :--- | :--- |
| 435–755 | `rng_busy = 1` | Roll after stepping onto a chest |
| 775 | `game_state` 3 → 7, `event_code = 14`, `enemy_hp = 95` | The chest is a Mimic, so battle starts |
| 885 | `b_state` 0 → 1 | Attack confirmed, hit roll requested |
| 895–1215 | `rng_busy = 1` | Exactly 32 clocks |
| 1215–1225 | `rng_valid = 1` | One-clock result pulse |
| 1225 | `b_state = 2` | Hit is applied |
| 1235 | `enemy_hp` 95 → 68, `event_code = 39` | Torso hit for 27 |
| 1265–1585 | `rng_busy = 1` | Dodge roll, 32 clocks |
| 1595 | `event_code = 52`, `b_state = 16` | Hero dodges, turn ends |
| 1615 | `b_state = 0` | Menu again |

The turn lasts `(1615 − 885) / 10 = 73` clocks, and 64 of them are random rolls. This number applies only to a hit followed by a dodge.

The damage links the two figures: `WF-1` case 1 predicts 27, and `WF-3` shows `95 − 68 = 27` inside the complete system. Point this out to the reader.

### 4.4 `WF-4`, `WF-5` and `WF-6`

**Stances**, for base ATK 33, base DEF 21 in Normal mode:

| Stance | ATK | DEF | Evasion | Flee | HP regained per turn |
| :--- | :-: | :-: | :-: | :-: | :-: |
| Balanced | 33 | 21 | 10% | 65% | 0 |
| Berserk | 41 | 16 | 5% | 40% | 0 |
| Iron Guard | 29 | 31 | 15% | 50% | 6 |
| Agile | 33 | 21 | 35% | 90% | 0 |

**Key guarantee**, with `rand_pct = 99` so that no normal key drops: `loot_flags[6]` is 1 at kills 3, 6 and 8, and total keys become 1, 2 and 3. No key is added afterwards.

**Map step:** `key_valid` rises at 170 ns, `ready` falls at 175 ns, `pos_x` changes from 2 to 3 at 185 ns, and `ready` returns at 205 ns. This shows that the lookup is combinational while the position is a register.

### 4.5 The figure tool

Create `funger_terminal/scripts/vcd_figures.py` using only the Python standard library.

It should:

1. read one JSON file describing each figure: VCD, time window, signals, labels, number format and callouts;
2. parse scopes, time scale, single bits and buses;
3. find each signal by its full name, and stop with an error if it is missing;
4. show state names from `battle_defs.vh`, not bare numbers;
5. draw `x` values as a hatched area instead of hiding them;
6. write SVG for the deck and TikZ for the report;
7. create the same file for the same input, so Git shows only real changes.

Tests for the tool itself:

- [ ] `WF-3` contains every value in section 4.3.
- [ ] A wrong signal name stops the tool.
- [ ] A bus that starts as `x` is drawn correctly.
- [ ] Three values per figure match GTKWave when checked by hand.

Commit the JSON, SVG and TikZ files. Do not commit VCD files.

### 4.6 Figure style

- White background, dark blue or black lines, one accent color. It must still work in black and white.
- 5 to 8 signals per figure, with labels of at least 8 pt on paper.
- Keep gaps between stages. Do not stretch time without marking the break.
- Every caption gives the testbench, the window and the conclusion. Example: "One combat turn in `tb_waveform_trace`, 780–1715 ns. The torso hit lowers `enemy_hp` from 95 to 68 at 1235 ns."

## 5. Evidence to collect

Run these from `funger_terminal/` in Git Bash. PowerShell does not expand `src/*.v`.

| Evidence | Command | Expected at baseline |
| :--- | :--- | :--- |
| Seven gates | `python run_comprehensive_verification.py` | 7 / 7 |
| Integration matrix | `python test_matrix.py` | 7 / 7 |
| Screens | `python audit_visual_screen_inspector.py` | 108 / 108 |
| ALU comparison with Python | `python audit_damage_accounting.py` | 263 vectors match |
| Random number statistics | `python audit_rng_pity.py` | Lag-1 autocorrelation 0.004456 |
| Formal proof | `powershell -ExecutionPolicy Bypass -File formal/run_all_formal.ps1` | 8 / 8 |

Example for one unit testbench:

```bash
iverilog -Wall -g2012 -I src -I sim -I tb -s tb_damage_alu -o sim/tb_damage_alu.out tb/tb_damage_alu.v src/*.v
vvp -n sim/tb_damage_alu.out
```

Example for the existing waveform:

```bash
iverilog -Wall -g2012 -I src -I sim -I tb -s tb_waveform_trace -o sim/tb_waveform_trace.out tb/tb_waveform_trace.v src/*.v
vvp -n sim/tb_waveform_trace.out
gtkwave sim/funger_architecture.vcd
```

Save every log with the commit hash, date and tool versions. Build the results table from these logs, never from memory or an older document.

**Do not use these as RTL evidence:** the `audit_100k_*`, `audit_1m_*`, `audit_5000_*` and `audit_massive_*` scripts. They test Python models and never run the Verilog.

### T3: results table

| Testbench | What is tested | Checks | Errors |
| :--- | :--- | --: | --: |
| `tb_damage_alu` | Damage rules, flee penalty, limits | 1,549 | 0 |
| `tb_combat_resolver` | Hero and enemy modifiers | 150,031 | 0 |
| `tb_loot_unit` | Loot rules and key guarantee | 20,224 | 0 |
| `tb_sanity_meter_unit` | Mind and Hunger | 349 | 0 |
| `tb_map_collision` | Map limits and cleared tiles | 45 | 0 |
| `tb_rng_unit` | LFSR, handshake and range | 16 | 0 |
| *Add the other eight unit testbenches from their logs* | | | |

These six rows were run at the baseline commit. Do not add the checks into one headline number: one check in `tb_rng_unit` covers 10,000 rolls, so the counts do not measure the same thing.

## 6. Seeded-bug experiment

This is the strongest idea in the reference report. It shows that a passing test means something. The results below come from a trial on a temporary copy of the RTL:

| # | Module | Bug added | Result |
| :-: | :--- | :--- | :--- |
| M1 | `damage_alu` | Guard shifts by 1 instead of 2 | Caught: 253 / 1,549 fail |
| M2 | `damage_alu` | Flee constant 76 instead of 77 | Caught: 252 / 1,549 fail |
| M3 | `damage_alu` | Disarmed enemy can still guard | Caught: 510 / 1,549 fail |
| M4 | `damage_alu` | Flee product kept at 8 bits | Caught: 498 / 1,549 fail |
| M5 | `damage_alu` | Upper limit on head damage removed | Caught: 2 / 1,549 fail |
| M6 | `rng_unit` | 31 clocks instead of 32 | Caught: 7 / 16 fail |
| M7 | `rng_unit` | Wrong feedback mask | Caught: 6 / 16 fail |
| M8 | `loot_unit` | Key guarantee at kill 8 removed | Caught: 1,424 / 20,224 fail |
| M9 | `loot_unit` | Guarantees at 3, 6 and 8 all removed | Caught: 2,844 / 20,224 fail |
| M10 | `sanity_meter_unit` | First Hunger limit removed | **Not caught** |
| M11 | `collision_unit` | Right-edge check uses 36 instead of 35 | **Not caught** |

Report all 11 rows, including the two that were missed:

- **M11 changes nothing.** If `curr_x` is 35, the target becomes 36, and the later check `target_x >= 36` still blocks the move. This is called an equivalent mutant, so no test could catch it.
- **M10 shows a missing test.** A second limit normally hides the change. The results differ only when Hunger passes 100 from a step in the same clock that food lowers it. For example, starting at 100 and eating for 40 should give 60, but the changed circuit gives 70. Add this case to `tb_sanity_meter_unit.v`, then run M10 again. Also check whether `battle_top` can ever trigger both in one clock.

To make the experiment repeatable, create `scripts/run_seeded_bugs.py`. It must copy the RTL to a temporary folder, confirm that each text replacement really changed the file, and never edit `src/`.

## 7. Synthesis section

Measured at the baseline commit with Yosys 0.71+128:

| T5: `battle_top` | Value |
| :--- | --: |
| Generic cells | 18,336 |
| Flip-flops (included above) | 1,143 |
| Latch cells | 0 |
| Problems from `check -assert` | 0 |

`SLIDE_BLUEPRINT.md` lists 19,865 cells and 1,154 flip-flops. Use the new measurement and update that file.

| T6: 8-bit operation | LUT depth | 6-input LUTs |
| :--- | --: | --: |
| `(hp * 77) >> 8` | 4 | 18 |
| `(hp * 30) / 100` | 8 | 41 |
| `a / b` | 14 | 79 |

Explain two points. T5 uses generic gates and T6 uses generic 6-input LUTs, so the tables cannot be compared with each other. Neither gives a clock frequency.

Reproduce T5 from `funger_terminal/` in Git Bash, with OSS CAD Suite on `PATH`:

```bash
yosys -p "read_verilog -sv -Isrc -Isim $(ls src/*.v | tr '\n' ' '); synth -flatten -top battle_top; check -assert; stat"
```

Both include folders are needed, because `chest_unit.v`, `inventory_ram.v`, and `item_unit.v` include `sim/solo_rtl_defs.vh`. Consider moving that header into `src/`, so the RTL does not depend on a simulation folder.

## 8. Document setup

Use LaTeX with XeLaTeX. It is already installed through MiKTeX, it handles Vietnamese names, and TikZ figures stay sharp in print.

```text
funger_terminal/docs/report/
├── REPORT_ROADMAP.md
├── report.tex            main file and cover
├── sections/             one .tex file per section
├── figures/              generated TikZ, block and state diagrams
├── tables/               tables generated from logs
├── evidence/             saved logs with commit hash and versions
└── build_report.ps1      collect evidence, draw figures, build the PDF
```

| Item | Setting |
| :--- | :--- |
| Page | A4, 2.5 cm margins, 11 pt |
| Fonts | Cambria for text, Consolas for code |
| Header | Course and project name on the left, team name on the right |
| Tables | `booktabs`, no vertical lines |
| Code | `listings` with line numbers; code on light gray, console output on light beige |
| Links | `hyperref`, with clickable contents and references |
| Numbers | Thousands separator everywhere, units after a space |

## 9. Writing rules

1. Write in clear English with short sentences. Define a term before using its short form.
2. Use the present tense for the design and the past tense for experiments.
3. Say "proven" only for formal results, "checked exhaustively" when every input was tried, and "simulated" for everything else.
4. Mention every figure and table in the text before it appears.
5. Copy code with its file name and line numbers. If lines are removed, show `...`.
6. Cite the textbook, the LFSR polynomial source, the scaling method, Icarus Verilog, Yosys and SymbiYosys.
7. Credit the game that inspired the theme. State which artwork the team made, and check that the rest may be used.

## 10. Work phases

| Phase | Tasks | Depends on | Finished when |
| :-: | :--- | :--- | :--- |
| 0 | Confirm the cover and team table | – | Every member has checked their name, ID and role |
| 1 | Freeze the RTL and collect the logs in section 5 | – | All logs come from one commit |
| 2 | Build the figure tool and `WF-2`, `WF-3`, `WF-6` | 1 | Values match section 4.3 |
| 3 | Write the new testbenches and `WF-1`, `WF-4`, `WF-5` | 2 | Every testbench checks itself and passes |
| 4 | Add the M10 test case and the seeded-bug script | 1 | The table can be rebuilt with one command |
| 5 | Set up LaTeX and draw F1 and F2 | 0 | An empty report builds without errors |
| 6 | Write sections 3 and 4 | 3, 5 | Every module follows the five-part pattern |
| 7 | Write sections 5, 6 and 7 | 4, 6 | Every number links to a log |
| 8 | Write sections 1, 2, 8, 9 and the abstract | 7 | The requirement table is complete |
| 9 | Review by a member who did not write the section | 8 | Section 11 is fully checked |
| 10 | Update the deck with the same numbers and figures | 9 | Both documents agree |

Phases 2 and 4 change or add test code, so run the full checks and CI again before final evidence is collected. If any RTL changes after phase 1, repeat phase 1.

### Who writes what

| Member | Report sections | Figures and tools |
| :--- | :--- | :--- |
| Nguyễn Công Thành (code lead) | 4.1, 4.7, 4.8, 7, 8 | `WF-1`, `WF-4`, seeded-bug script, final technical review |
| Phạm Ngân Chi | 1, 2, 3, 4.2 | `WF-3`, F1 and F2 |
| Nguyễn Nhật Tân | 4.5, 4.9, appendix A | M10 test case, memory and item tables |
| Hà Thúc Bình | 4.3, 4.4, 4.6, 6 | `WF-2`, `WF-5`, `WF-6`, saved logs |
| Lê Minh Sơn | 5, 9, appendices B and C | F9, figure tool, LaTeX setup and final formatting |

Two members share some modules. `sanity_meter_unit` belongs to Thành, who should check Tân's text in 4.5 and the M10 test case. `monster_rom` belongs to Sơn and `encounter_unit` to Bình, so both should check section 4.9.

Appendix A must describe what each person actually did. Every member confirms their own row before submission.

## 11. Final checks

**Accuracy**

- [ ] Every number matches a log from the final commit.
- [ ] Every caption matches its figure, including the number of cases.
- [ ] Every listing matches the final source.
- [ ] Every requirement has a section, or an explanation of the change.
- [ ] Missed bugs and unfinished work are reported.

**Reproduction**

- [ ] `build_report.ps1` creates the same PDF content from a clean copy of the repository.
- [ ] Tool versions and the commit hash appear in appendix B.
- [ ] A teammate followed appendix B on another computer.

**Format**

- [ ] No missing references (`??`) and no text outside the margins.
- [ ] Waveform labels are readable on an A4 printout in black and white.
- [ ] All five member names and the instructor's name display with the correct accents.
- [ ] No private data appears, such as email addresses or local folder paths.
- [ ] The file name follows the submission rules.
