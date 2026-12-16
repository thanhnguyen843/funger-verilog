# Slide Blueprint (v3.0 — Solo-RTL Revised 18 Main + 10 Backup)

> **University / Course:** Troy University · CS 3365 – Introduction to Computer Organization and Architecture · **Group 2** · Instructor: **Dr. Nguyễn Đình Hân**
>
> **Target Deck:** [`funger_presentation_deck.html`](funger_presentation_deck.html) (**18 main slides + 10 Backup slides `B1`–`B10`**)
>
> **Companion Roadmaps:** [`SLIDE_REVISION_ROADMAP.md`](SLIDE_REVISION_ROADMAP.md) · [`../report/REPORT_ROADMAP.md`](../report/REPORT_ROADMAP.md)
>
> **Architecture:** `19` synthesizable core modules inside `battle_top.v` + `15` graphics modules outside `battle_top` (`34` `.v` RTL files = `8,119` lines; `8,314` lines including `battle_defs.vh`) · `tb/tb_play.v` pure I/O shell · `sim/terminal_ui_tasks.vh` ANSI renderer
>
> **Generated VCD Waveforms:** [`wf1_alu.svg`](wf1_alu.svg) · [`wf2_rng.svg`](wf2_rng.svg) · [`wf3_turn.svg`](wf3_turn.svg) · [`wf4_stance.svg`](wf4_stance.svg) · [`wf5_pity.svg`](wf5_pity.svg) · [`wf6_map.svg`](wf6_map.svg) · [`gtkwave_solo_rtl.svg`](gtkwave_solo_rtl.svg) (all rebuilt by `python3 funger_terminal/scripts/vcd_figures.py --self-test`)

---

## 1. Team Ownership & Speaking Plan (Group 2)

| Member | Troy ID | Role | Owns | Main Slides |
| :--- | :-: | :--- | :--- | :-: |
| **Nguyễn Công Thành** | 1708159 | **Code lead**, combat datapath | `damage_alu`, `combat_resolver`, `enemy_unit`, `hero_status_unit`, `sanity_meter_unit`, `skill_unit`, `tactical_stance_unit`; integration, review & merge | 6–8, 11, 16–17 |
| **Phạm Ngân Chi** | 1708253 | System architecture & control | `battle_defs.vh`, `battle_top`, `battle_fsm` | 1–5 |
| **Nguyễn Nhật Tân** | 1708074 | Memory & items | `character_rom`, `inventory_ram`, `item_unit`, `chest_unit` | 15 (+ Backup `B6`) |
| **Hà Thúc Bình** | 1708097 | PRNG, map, verification & CI | `rng_unit`, `map_rom`, `collision_unit`, `encounter_unit`, `loot_unit`; formal proofs, audits & CI | 9, 10, 12 |
| **Lê Minh Sơn** | 1708073 | Display, replay, graphics & demo | `monster_rom`, `terminal_ui_tasks.vh`, `tb_play`, `tb_golden_replay`, 15 graphics modules, VCD figures & slides | 13, 14, 18 |

---

## 2. Final `battle_top.v` Ports & State Codes

| Port Group | Signals |
| :--- | :--- |
| **Clock, Reset & Input** | `clk`, `rst_n`, `seed[31:0]`, `key_valid`, `key_cmd[3:0]` (`KEY_NONE=0`..`KEY_ANY=13`), `key_num[3:0]`, `ready` |
| **Game & Menu State** | `game_state[3:0]` (`GS_TITLE=0`..`GS_QUIT=10`), `cmenu_mode[1:0]`, `menu_cursor[2:0]`, `sel_hero_id[3:0]`, `coin_prompt`, `coin_cursor`, `coin_result_valid`, `coin_heads_won`, `is_hard_mode` |
| **Solo Hero & Map** | `hero_id[3:0]`, `hero_hp/max_hp/mind/max_mind/hunger/tox/max_tox/atk/def[7:0]`, `hero_dodge[6:0]`, `hero_bag_cap[3:0]`, `stance[1:0]`, `hero_guard/bleed/poison`, `hero_limbs_ok[4:0]`, `pos_x[5:0]`, `pos_y[4:0]`, `step_count[9:0]`, `kills[3:0]`, `chests_looted[2:0]`, `cleared_mask[719:0]` |
| **Enemy & Inventory** | `enemy_id[5:0]`, `enemy_arch[1:0]`, `enemy_elite`, `enemy_hp/max_hp/atk/def[7:0]`, `limb_head/torso/arm_r/arm_l/legs[7:0]`, `enemy_crawling`, `enemy_disarmed`, `combat_turn[3:0]`, `cnt_totem/poppy/herb/bread/meat/vial[7:0]`, `keys[1:0]` |
| **Render Cues** | `event_code[6:0]`, `event_arg0/arg1[7:0]`, `loot_flags[6:0]`, `killer_id[5:0]`, `is_victory`, `is_game_over` |

- **Top-Level `game_state[3:0]` (11 states):** `0: GS_TITLE`, `1: GS_DIFFICULTY`, `2: GS_HERO_SELECT`, `3: GS_MAP`, `4: GS_POUCH`, `5: GS_GUIDE`, `6: GS_CHEST_SCREEN`, `7: GS_BATTLE`, `8: GS_VICTORY`, `9: GS_GAME_OVER`, `10: GS_QUIT`.
- **Combat `b_state[4:0]` (21 states):** `0: B_MENU`, `1: B_HIT_ROLL`, `2: B_HIT_APPLY`, `3: B_SKILL_ROLL`, `4: B_SKILL_APPLY`, `5: B_POUCH`, `6: B_FLEE_ROLL`, `7: B_POST_ACTION`, `8: B_UPKEEP`, `9: B_DODGE_ROLL`, `10: B_COIN_ROLL`, `11: B_COIN_PROMPT`, `12: B_COIN_FLIP`, `13: B_COIN_SHOW`, `14: B_STRIKE`, `15: B_BLEED_ROLL`, `16: B_TURN_END`, `17: B_DEATH_CHECK`, `18: B_LOOT_ROLL`, `19: B_SPOILS`, `20: B_END_FLED`.

---

## 3. Verified Evidence & Synthesis Numbers (Baseline `40308bc` + WF TBs)

| Method / Tool | Verified Result | Notes |
| :--- | :--- | :--- |
| **Static Linter & `iverilog -Wall -g2012`** | **0 errors, 0 warnings** (`32` active testbenches compile clean) | `34` `.v` RTL + `battle_defs.vh`, `0` `/`, `%`, `$random`, latches |
| **Solo Unit Testbenches (`Stage 6`)** | **14 / 14 PASS** (+ 3 self-checking WF TBs PASS) | Includes `tb_item_unit` (221,184 sweeps), `tb_combat_resolver` (150,031), `tb_loot_unit` (20,224), `tb_damage_alu` (1,549), `tb_rng_unit` (16), `tb_map_collision` (45) |
| **Golden ALU Co-Sim (`audit_damage_accounting.py`)** | **263 / 263 vectors match** | Bit-for-bit match against Python reference |
| **LFSR Statistical Audit (`audit_rng_pity.py`)** | **`r₁ = +0.004456`** (`\|r₁\| < 0.05`) | 100,000 rolls after 32-clock burst |
| **FSM Fuzzer & Chaos (`Stages 5 & 7`)** | **272,514** fuzz checks + **48** chaos checks PASS | 0 deadlocks, 0 illegal states |
| **Full-Game Golden Replay (`tb_golden_replay.v`)** | **3 / 3 PASS** (`diff_golden.py`: 0 diffs) | Run 1 Victory (`GS=8`), Run 2 Game Over (`GS=9`), Run 3 Pity Key (`pity_key=1`) |
| **E2E Matrix & Visual Auditor** | **7 / 7 suites** & **108 / 108 screens** PASS | `tb_play.v` live frames (100-col × ≤44-row, `102×46` window) |
| **Formal Proofs (`formal/run_all_formal.ps1`)** | **8 / 8 targets PASS** (`prove` + `cover`) | SymbiYosys + Z3 |
| **Synthesis (`Yosys 0.71+128`, `battle_top`)** | **18,336 generic cells**, **1,143 flip-flops**, **0 latches**, **0 `check -assert` issues** | Generic cells for 19-module `battle_top` only (no FPGA MHz claim) |
| **Fixed-Point vs Division (`abc -lut 6`)** | `(hp*77)>>8`: **4 depth / 18 LUTs**; `(hp*30)/100`: **8 / 41**; `a/b`: **14 / 79**; `def>>1`: **0 / 0** | Measured with Yosys 0.71+128 |
| **Seeded-Bug Experiment (`M1`–`M11`)** | **9 / 11 caught** | `M11` equivalent mutant; `M10` exposed missing same-cycle Hunger step+eat test |

---

## 4. Revised Deck Outline (18 Main Slides + 10 Backup `B1`–`B10`)

| # | Hash | Title (States the Point) | Visual / Evidence | Speaker |
| :-: | :--- | :--- | :--- | :--- |
| **1** | `#slide-1` | A turn-based RPG running in Verilog hardware | Cover (Troy · CS 3365 · Group 2 · 5 names) | Chi |
| **2** | `#slide-2` | What the course asked for, and where we show it | 5-row Requirement → Evidence table + solo-hero scope note | Chi |
| **3** | `#slide-3` | One FSM controls a datapath of 19 core modules | Interactive ALL/MOVE/COMBAT/RENDER block diagram (no "Harvard") | Chi |
| **4** | `#slide-4` | 21 states run every combat turn | State diagram + simplified RTL excerpt with full `B_POST_ACTION` branches | Chi |
| **5** | `#slide-5` | **One complete turn takes 73 clocks** | Inline VCD SVG **`WF-3`** (`780–1715 ns`, 3 callouts) | Chi |
| **6** | `#slide-6` | Damage uses only shifts, adds and limits | Real `if / else` from `damage_alu.v` + live interactive ALU simulator | Thành |
| **7** | `#slide-7` | **The ALU handles every special rule** | Inline VCD SVG **`WF-1`** (`0–100 ns`, cases 27 / 40 / 255 / 3) | Thành |
| **8** | `#slide-8` | Fixed-point halves the logic depth of division | Measured Yosys 6-LUT depth chart (`4/18` vs `8/41` vs `14/79`, no MHz) | Thành |
| **9** | `#slide-9` | **Each random roll takes exactly 32 clocks** | Inline VCD SVG **`WF-2`** (`875–1245 ns`, `|r₁|=0.004456`) | Bình |
| **10** | `#slide-10` | The map lookup needs no multiplier | Inline VCD SVG **`WF-6`** (`165–265 ns`) + `(y_ext<<5)+(y_ext<<2)+x_ext` | Bình |
| **11** | `#slide-11` | Four stances trade attack for defense | Inline VCD SVG **`WF-4`** (`0–45 ns`) + ATK/DEF/Evasion/Flee/Regen table | Thành |
| **12** | `#slide-12` | **Bad luck can never lock the exit** | Inline VCD SVG **`WF-5`** + worst-case kills 1..8 → 3 keys table | Bình |
| **13** | `#slide-13` | RTL pixels become a terminal picture | 15 graphics modules + `▀` 24-bit half-block + `ESC[J]` blitter | Sơn |
| **14** | `#slide-14` | The battle screen reads live hardware signals | Split-screen battle view (`100-col × ≤44-row` frame) | Sơn |
| **15** | `#slide-15` | Five kinds of checks, each with a different job | 5-method verification table (`18,336` cells, `1,143` FFs, `32` TBs clean) | Tân |
| **16** | `#slide-16` | **We broke the design on purpose** | Seeded-bug table (`M1/M4/M6/M8`, 9/11 caught, explains `M10`/`M11`) | Thành |
| **17** | `#slide-17` | What is proven, what is only simulated, what is missing | 3-column honest engineering limits | Thành |
| **18** | `#slide-18` | Live demo | 5-step demo (`PLAY_GAME.bat`, `102×46` window, 15 graphics modules) | Sơn |
| **B1–B10** | `#slide-B1`..`B10` | Backup slides (Title, Diff, 8 Heroes, Portraits, Maze Walk, Cahara Pouch, 36 Monsters, Stance Sync, Guide `[G]` `B9`, Victory/Defeat `B10`) | Excluded from progress bar; ready for Q&A (Tân uses `B6`) | Team |
