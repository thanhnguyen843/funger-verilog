# Slide Revision Roadmap

**Target file:** [`funger_presentation_deck.html`](funger_presentation_deck.html) (23 slides)
**Companion document:** [`../report/REPORT_ROADMAP.md`](../report/REPORT_ROADMAP.md), which defines the waveform figures `WF-1` to `WF-6` used below
**Baseline:** commit `40308bc`, checked on 2026-12-16

## 1. Goal

The deck looks good and covers the whole game. Its weak point is evidence: it says the hardware works, but it never shows a signal changing on a clock edge. The repository already contains a waveform (`gtkwave_solo_rtl.svg`), yet no slide uses it.

After this revision, a viewer should be able to answer three questions:

1. What hardware did the team build?
2. How does one combat turn move through it, clock by clock?
3. How do we know it is correct, and what is still unproven?

### What to borrow from the reference assignment report

| Technique in the PDF | How to use it in the deck |
| :--- | :--- |
| Waveforms are drawn from the simulator's VCD file | Add real waveform slides, never hand-drawn ones |
| Every waveform caption states what to notice | Give each waveform one takeaway and at most three callouts |
| Code, console output and waveform appear together | Show the RTL line, the expected value and the signal on one slide |
| A bug is added on purpose and the testbench catches it | Add a "seeded bugs" slide |
| One plain table lists tests and errors | Replace the equal-length bars on slide 22 |
| The introduction maps each task to a section | Add a requirement-to-evidence slide near the start |

Do not copy full code listings onto slides. They belong in the report.

## 2. Confirmed information

### Cover

| Item | Text |
| :--- | :--- |
| University | Troy University |
| Course | CS 3365 – Introduction to Computer Organization and Architecture |
| Instructor | Dr. Nguyễn Đình Hân |
| Group | 2 |
| Project | Fear & Hunger: Terminal Labyrinth – A Turn-Based RPG in Verilog RTL |

### Team and speaking parts

| Member | Troy ID | Role | Owns |
| :--- | :-: | :--- | :--- |
| **Nguyễn Công Thành** | 1708159 | **Code lead**, combat datapath | `damage_alu`, `combat_resolver`, `enemy_unit`, `hero_status_unit`, `sanity_meter_unit`, `skill_unit`, `tactical_stance_unit`; integration, code review and final merge |
| Phạm Ngân Chi | 1708253 | System architecture and control | `battle_defs.vh`, `battle_top`, `battle_fsm` |
| Nguyễn Nhật Tân | 1708074 | Memory and items | `character_rom`, `inventory_ram`, `item_unit`, `chest_unit` |
| Hà Thúc Bình | 1708097 | Random numbers, map and verification | `rng_unit`, `map_rom`, `collision_unit`, `encounter_unit`, `loot_unit`; formal proofs, audits and CI |
| Lê Minh Sơn | 1708073 | Display, replay and demo | `monster_rom`, `terminal_ui_tasks.vh`, `tb_play`, `tb_golden_replay`, 15 graphics modules, slides |

The roles follow the module owners in `SLIDE_BLUEPRINT.md` and the Git history.

| Speaker | New slides | Topic |
| :--- | :-: | :--- |
| Phạm Ngân Chi | 1–5 | Opening, requirements, architecture, FSM, one full turn |
| Nguyễn Công Thành | 6–8, 11 | Damage ALU, logic depth, stances |
| Hà Thúc Bình | 9, 10, 12 | Random numbers, map, key guarantee |
| Lê Minh Sơn | 13, 14, 18 | Display and live demo |
| Nguyễn Nhật Tân | 15 | Verification results |
| Nguyễn Công Thành | 16, 17 | Seeded bugs, limits and closing |

Tân also answers questions about memory and items, using old slide 11 in the Backup section. Thành takes technical questions that cross several modules.

### Scope

- **One hero.** The final design uses a single hero. The original requirement document describes a four-hero party, so keep a one-sentence explanation on slide 2.
- **No time limit.** Use the 18-slide main flow and stop when the point is made. Do not add slides just because there is time.

## 3. Priority 1: fix incorrect or unsupported claims

Line numbers refer to the baseline commit.

| Slide | Line | Current claim | Problem | Replace with |
| :-: | :-: | :--- | :--- | :--- |
| 15 | 1355 | Array divider: "~32 logic levels" | Not supported by measurement; see the table below | Measured LUT depth |
| 15 | 1361 | Fixed-point: "4–5 levels (>50 MHz)" | Depth 4 is confirmed. The frequency is not: no place-and-route was run | "4 LUT levels", no MHz figure |
| 9 | 1032+ | ``target_idx = target_y * `MAP_WIDTH + target_x`` | The RTL has no multiplier here, so the slide contradicts the design rule it promotes | `calc_idx = (y_ext << 5) + (y_ext << 2) + x_ext;` |
| 10 | 1078 | "0-cycle check" | The collision lookup is combinational, but the position register changes on a clock edge | "Combinational lookup, registered move" |
| 10 | 1079 | "[Sanity tick]" after a step | Steps raise Hunger (+10 every 32 steps). Mind drops on encounters, not on each step | "Step counter +1" |
| 3 | 722 | "3-Tier Harvard Architecture" | There is no processor fetching instructions, so "Harvard" invites a question the design cannot answer | "Hardware FSM + datapath with separate ROM and RAM" |
| 4 | 764+ | `next = kill ? DEATH_CHECK : UPKEEP` | Omits two real branches: turn not used returns to `B_MENU`, and hero death also goes to `B_DEATH_CHECK` | Add both branches or label the code "simplified" |
| 14 | 1293+ | `max(2, eff_atk - half_def)` | Not valid Verilog, and the subtraction can wrap before `max` is applied | Use the real `if / else` from `damage_alu.v` |
| 11 | 1129+ | Cahara's pouch shows Poppy +50/+30 and Herb +120/+75 | Those are the values for other heroes. Cahara gets +65/+37 and +150/+95 | Cahara's values, or label them "standard hero" |
| 5, 19 | 819, 1538 | "100×46" frame | The frame is 100 columns by at most 44 rows; the console window is 102×46 | "100-column frame, up to 44 rows" |
| 23 | 1866 | "fixed 100×46 window" | Same confusion | "102×46 window" |
| 23 | 1881 | "14 Sprite ROMs" | Slide 2 and the source tree say 15 graphics modules | "15 graphics modules" |
| 2 | 650+ | "34 modules, 100% synthesizable RTL" | `battle_top` contains 19 modules. The 15 graphics modules are connected by the terminal UI outside it | "19 core modules in `battle_top` + 15 graphics modules" |
| 22 | 1830+ | "29 / 29 PASS" next to test results | This is a clean compile of 29 testbench files, not 29 passed tests | "29 testbenches compile with 0 warnings" |
| 1 | 606 | "Hanoi University of Science and Technology · FAMI · COA / IT3080" | Wrong institution and course for this submission | "Troy University · CS 3365" |
| 1 | 603+ | No group or member names | The cover does not say who made the project | Group 2 and the five names; IDs go in the report |
| 2 | 653 | "Advisor: Dr. Nguyen Dinh Han" | Missing accents | "Instructor: Dr. Nguyễn Đình Hân" |
| 18, 19 | 1485+, 1528+ | "Pokémon 2.0" label | Another company's brand, with no technical meaning | "Split-screen battle view" |

### Measured values for slide 15

Measured with Yosys 0.71+128, `synth -flatten`, then `abc -lut 6` and `ltp -noff`, on small 8-bit test modules:

| Operation | LUT depth | 6-input LUTs |
| :--- | :-: | :-: |
| `(hp * 77) >> 8` (used in the design) | 4 | 18 |
| `(hp * 30) / 100` (division by a constant) | 8 | 41 |
| `a / b` (general 8-bit division) | 14 | 79 |
| `def >> 1` | 0 | 0 |

The honest conclusion is still a strong one: the fixed-point form has half the depth and uses fewer than half the LUTs of constant division. Over all HP values from 0 to 255, `(hp * 77) >> 8` differs from `floor(hp * 30 / 100)` for 13 values, by at most 1. The RTL then raises a zero penalty to 1 when HP is above zero.

Commit the test modules and the Yosys script with the slide change, so anyone can repeat the measurement.

## 4. Priority 2: new story order

The current kicker numbers run 01, 02, 03, 08, 07, 09, 04, 05, 05B, 06, 10, 11, 12, 13. This makes the order look accidental. Eight slides also show similar terminal screens, which takes time away from the hardware.

Proposed main flow, 18 slides:

| New | Title (states the point) | Source | Visual |
| :-: | :--- | :--- | :--- |
| 1 | A turn-based RPG running in Verilog hardware | Old 1 | Cover with team and course |
| 2 | What the course asked for, and where we show it | New, uses old 2 | Requirement table |
| 3 | One FSM controls a datapath of 19 core modules | Old 3 | Block diagram |
| 4 | 21 states run every combat turn | Old 4 | State diagram |
| 5 | **One complete turn takes 73 clocks** | New | `WF-3` |
| 6 | Damage uses only shifts, adds and limits | Old 14 | Real RTL excerpt |
| 7 | **The ALU handles every special rule** | New | `WF-1` |
| 8 | Fixed-point halves the logic depth of division | Old 15 | Measured bar chart |
| 9 | **Each random roll takes exactly 32 clocks** | Old 13 | `WF-2` |
| 10 | The map lookup needs no multiplier | Old 9 | `WF-6` |
| 11 | Four stances trade attack for defense | Old 16 | `WF-4` or a small table |
| 12 | **Bad luck can never lock the exit** | Part of old 9 | `WF-5` |
| 13 | RTL pixels become a terminal picture | Old 18 + 20 | Pixel-to-glyph diagram |
| 14 | The battle screen reads live hardware signals | Old 19 | One terminal capture |
| 15 | Five kinds of checks, each with a different job | Old 22 | Verification table |
| 16 | **We broke the design on purpose** | New | Seeded-bug table |
| 17 | What is proven, what is only simulated, what is missing | New, uses old 23 | Three columns |
| 18 | Live demo | Old 23 | Five demo steps |

Move old slides 5, 6, 7, 8, 10, 11, 12, 17 and 21 to a **Backup** section after slide 18. Keep them for questions.

If rehearsal feels long, move slides 8, 11 and 13 to Backup first. Never remove 5, 9, 15 or 16.

## 5. Priority 2: specifications for the new slides

### New slide 2: requirements to evidence

Five rows at most, in three columns: requirement, module, evidence.

| Requirement | Module | Evidence |
| :--- | :--- | :--- |
| Combinational datapath with saturation | `damage_alu.v` | 1,549 checks and `WF-1` |
| Clocked control unit | `battle_fsm.v` | 21 states, formal proof and `WF-3` |
| ROM and synchronous RAM | `map_rom.v`, `inventory_ram.v` | Unit testbenches |
| 32-bit LFSR with a 32-clock burst | `rng_unit.v` | 16 checks, formal proof and `WF-2` |
| Keys guaranteed after 3, 6 and 8 kills | `loot_unit.v` | 19,200 + 1,024 checks and `WF-5` |

### New slide 5: one complete turn (`WF-3`)

This is the most important new slide. Use `sim/funger_architecture.vcd`, 780 ns to 1715 ns, with a 10 ns clock.

Verified events to mark:

| Time | Event |
| :-: | :--- |
| 885 ns | `b_state` enters `B_HIT_ROLL` |
| 895–1215 ns | `rng_busy` is high for 32 clocks: the hit roll |
| 1235 ns | `enemy_hp` changes from 95 to 68 |
| 1265–1585 ns | `rng_busy` is high for 32 clocks: the dodge roll |
| 1595 ns | `event_code` becomes 52: the hero dodges |
| 1615 ns | `b_state` returns to `B_MENU` |

Three callouts:

1. "The roll takes 32 clocks."
2. "33 − (12 >> 1) = 27, so HP goes from 95 to 68."
3. "64 of the 73 clocks in this turn are spent generating random numbers."

Say aloud that 73 clocks belongs to this path: hit, then dodge. A turn that reaches the coin flip or the enemy strike takes longer and may wait for a key.

### New slide 7: ALU cases (`WF-1`)

Show four cases and leave the full list in the report: normal hit, head hit, head hit at the limit, and guard. Expected results are 27, 40, 255 and 3. Put the active RTL line beside the waveform.

### Slide 9: random number generator (`WF-2`)

Replace the simple three-box diagram with the waveform for 875–1245 ns. Keep the polynomial and the zero-recovery seed as small text. Show `roll_req`, `roll_busy`, `burst_cnt`, `roll_valid` and `rand_pct`. Mention the measured lag-1 autocorrelation, 0.004456, against the limit of 0.05.

### New slide 12: the key guarantee (`WF-5`)

Show the worst case, where every loot roll fails:

| Kill | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
| :--- | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: |
| Pity key | – | – | yes | – | – | yes | – | yes |
| Total keys | 0 | 0 | 1 | 1 | 1 | 2 | 2 | 3 |

Precise wording: "Once eight monsters are defeated, the player has three keys." Do not say the game can never be lost.

### Slide 15: verification table

Replace the four equal bars, which carry no comparison, with a table:

| Method | What it can show | Result |
| :--- | :--- | :--- |
| Lint and compile | Clean code structure | 0 errors, 0 warnings |
| Unit simulation | Module results match expected values | 14 / 14 testbenches |
| Full-game replay | The whole game repeats exactly | 3 / 3 runs |
| Formal proof | Chosen properties hold for all allowed inputs | 8 / 8 targets |
| Synthesis | The core can become gates | 18,336 generic cells, 1,143 flip-flops |

The synthesis result was measured at the baseline commit with Yosys 0.71+128. `SLIDE_BLUEPRINT.md` still shows 19,865 cells and 1,154 flip-flops, so update it. These are generic cells for `battle_top` only. They are not FPGA LUTs and do not include the graphics modules.

Do not present the Python game simulations (100,000 or 1,000,000 runs) as hardware evidence. They never run the Verilog.

### New slide 16: seeded bugs

Show three or four rows:

| Bug added | Testbench result |
| :--- | :--- |
| Guard shifts by 1 instead of 2 | 253 of 1,549 checks fail |
| Flee product kept at 8 bits | 498 of 1,549 checks fail |
| Random burst is 31 clocks instead of 32 | 7 of 16 checks fail |
| Key guarantee at kill 8 removed | 1,424 of 20,224 checks fail |

Summary line: "We tried 11 bugs; the tests caught 9." Be ready to explain the other two. The report roadmap covers them in section 6.

### New slide 17: limits

| Formally proven | Simulated | Not done |
| :--- | :--- | :--- |
| FSM state range, HP and key limits, LFSR never zero | Full-map victory, replays, all unit tests | FPGA build, timing at a real clock speed, gate-level simulation |

## 6. Priority 3: visual and technical changes

### Readability

1. Raise the smallest text from 10.5 px to at least 14 px at 1600×900. Every slide currently has text at 13 px or less.
2. Brighten the inactive code lines. They are almost invisible on slides 4, 13 and 15, and they will disappear on a projector. Aim for a contrast of at least 4.5:1.
3. Show 8 code lines or fewer at 18 px or more. Remove comments that repeat the code.
4. Split old slide 21. The victory screen on its right side is too small to read.
5. Remove large empty panels on slides 4 and 13 by enlarging the diagrams.

### Waveform style

1. Use inline SVG generated from a VCD. Do not paste a GTKWave screenshot.
2. Match the deck: light background, `--ink` for lines, `--accent` for the one signal that matters.
3. Show 5 to 8 signals, with state names instead of numbers.
4. Keep labels at 14 px or more when the slide is 1600 px wide.
5. Add a source line, for example `tb_waveform_trace.v · 780–1715 ns`.
6. Reveal callouts in order with the existing step keys. The static view must still make sense when animation is paused.
7. The current SVG header says "GTKWave Capture", but the file was drawn by a script. Change it to "Generated from VCD".

### Code changes that can break the deck

1. `const HARVARD_IDX = 2` (line 1985) is hard-coded. Give that slide an `id` and use `findIndex`, as the ALU, hero and monster slides already do. Otherwise inserting slide 2 moves the architecture steps to the wrong slide.
2. Footer numbers such as `23 / 23` and the numbers in `data-label` are typed by hand. Generate them in JavaScript.
3. Number only the main slides. Label the rest `B1`, `B2` and so on, and leave them out of the progress bar.
4. Fonts load from Google Fonts. Embed them or bundle them locally, since the presentation room may have no internet.
5. Add an `@media print` layout with one slide per page, so the deck can be exported to PDF as a backup.
6. Add a direct link such as `#slide-16`, so you can jump to a slide during questions.

## 7. Work phases

| Phase | Tasks | Depends on | Finished when |
| :-: | :--- | :--- | :--- |
| 0 | Save a copy of the current deck and update the cover | – | The cover matches section 2 |
| 1 | Fix every row in section 3 | – | Each claim matches the source or a saved log |
| 2 | Make the index, footer and label code automatic | – | A test slide can be inserted without breaking navigation |
| 3 | Produce `WF-1` to `WF-6` as SVG | Report roadmap, phase 2 | Every figure can be rebuilt with one command |
| 4 | Reorder slides and create the Backup section | 2 | The main flow has 18 slides |
| 5 | Build new slides 2, 5, 7, 12, 16 and 17 | 3, 4 | Each has one takeaway and a source line |
| 6 | Apply the readability changes and the print layout | 5 | The checks in section 8 pass |
| 7 | Update `SLIDE_BLUEPRINT.md`, which still describes a 10-slide talk | 6 | The blueprint and deck agree |
| 8 | Rehearse twice with a timer, once offline | 6 | Each speaker finishes their part without rushing or reading |

Commit phases separately. This makes it easy to undo a visual change without losing a factual correction.

## 8. Final checks

**Content**

- [ ] Every number has a source file, command or log.
- [ ] Every code excerpt is copied from the RTL or labelled "simplified".
- [ ] Deck and report use the same numbers.
- [ ] "Proven" is used only for formal results, or for a check that covers every case.
- [ ] No Python-only result is presented as RTL evidence.
- [ ] The university, course, instructor and member names match section 2.
- [ ] The solo-hero change is explained in one sentence.

**Display**

- [ ] All slides checked at 1920×1080, 1600×900 and 1366×768, with no clipped text.
- [ ] Text is readable from the back of a room on a projector.
- [ ] Next, previous, pause, full screen and the architecture steps work.
- [ ] The deck opens with no network connection.
- [ ] The PDF export has one complete slide per page.

**Presentation day**

- [ ] `PLAY_GAME.bat` starts on the presentation computer.
- [ ] A short video of the demo is ready in case the live run fails.
- [ ] The deck, its PDF and the video are on a USB drive.

## 9. Questions to prepare for

| Likely question | Short answer | Backup |
| :--- | :--- | :--- |
| Is this really hardware, or a program written in Verilog? | The rules run in clocked modules, and `battle_top` passes synthesis. The testbench only handles keys and display. | Slides 5 and 15 |
| Why 32 clocks for each random number? | One shift changes the value too little. A full 32-step burst reduces the link between consecutive rolls. | Slide 9 |
| Why 77 / 256? | It equals 30.08% and needs no divider. The result differs from exact rounding by at most 1 HP. | Slide 8 |
| Has it run on an FPGA? | No. It has been simulated and synthesized to generic gates. | Slide 17 |
| Do your tests find bugs? | We added 11; the tests caught 9. One of the others provably changes nothing, and one exposed a missing test case. | Slide 16 |
| Why one hero instead of four? | The group chose one hero, so each fight has one clear datapath and can be tested more deeply. | Slide 2 |
