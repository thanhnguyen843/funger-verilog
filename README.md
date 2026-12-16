# Fear & Hunger: Terminal Labyrinth (100% Pure Verilog Solo Explorer Edition)

> A **100% Synthesizable Verilog HDL** turn-based tactical roguelike RPG engine simulated in Icarus Verilog (`iverilog` / `vvp`) with 24-bit TrueColor ANSI terminal graphics, hardware combat arithmetic ([`damage_alu.v`](funger_terminal/src/damage_alu.v)), 32-bit Galois LFSR PRNG ([`rng_unit.v`](funger_terminal/src/rng_unit.v)), maze collision ([`collision_unit.v`](funger_terminal/src/collision_unit.v)), tri-state monster morphology ([`monster_state_model.v`](funger_terminal/src/monster_state_model.v)), and hardware tactical/sanity coprocessors.

---

## 🎮 Quick Start — 100% Pure Verilog Launch (Zero Python at Runtime)

Double-click or run the **sole `.bat` launcher** in the repository from Command Prompt, PowerShell, or Windows Terminal:

```bat
PLAY_GAME.bat
```

- **Zero Python at Runtime:** [`PLAY_GAME.bat`](PLAY_GAME.bat) configures UTF-8 (`chcp 65001`), console size (`mode con: cols=102 lines=46`; under Windows Terminal, which ignores `mode`, the launcher reopens itself in a classic `conhost` window), and Windows Virtual Terminal ANSI (`VirtualTerminalLevel`), compiles the Solo Explorer RTL/ROM modules and [`tb_play.v`](funger_terminal/tb/tb_play.v) with `iverilog -Wall -g2012 -I src -I sim` (0 errors, 0 warnings), and runs **`vvp sim/funger_play.out`** directly. All `.py` files in the repository are strictly offline verification/audit/benchmark utilities (or legacy reference prototypes) and are **never executed at runtime**.
- **Built-in PowerShell Raw Key & Atomic Frame Blitter:** [`PLAY_GAME.bat`](PLAY_GAME.bat) embeds an inline Windows PowerShell host (`__PS_HOST_BEGIN__`) around `vvp sim/funger_play.out`:
  - **Zero-Enter Raw Keys (`[Console]::ReadKey($true)`):** `W`/`A/S/D`, Arrow keys (`↑`/`↓`/`←`/`→`), `Enter`/`Space`, `Esc`/`Backspace` (`x`/`b`), `1..8`, `G`, `I`, `Z`, and `Q` respond immediately with repeat-key drain — while automatically falling back to plain `vvp sim/funger_play.out` when stdin is piped (CI/automated test mode).
  - **Atomic Zero-Flicker Rendering:** Buffers each Verilog frame from `\033[H` through `\033[K\033[J` (or `\033[?25h` on exit) and emits a single atomic `$stdout.Write` call per frame. `\x1b[2J` is issued strictly at initial startup and clean exit (**0 mid-game clear-screen flashes**), enforcing **`<= 44` rows x exact `100` columns** and zero yellow `\033[43m` menu glare.

### Manual Compile & Run (Linux / macOS / CLI Evaluation)

```bash
cd funger_terminal
mkdir -p sim

# Compile and run Pure Verilog Solo Explorer (tb_play.v shell + full Solo RTL)
iverilog -Wall -g2012 -I src -I sim -o sim/funger_play.out tb/tb_play.v src/*.v
vvp sim/funger_play.out
```

*(Note on Windows PowerShell: expand `src/*.v` via `$srcs = (Get-ChildItem src/*.v).FullName; iverilog -Wall -g2012 -Isrc -Isim -o sim/funger_play.out tb/tb_play.v $srcs`.)*

---

## 🧭 Solo Explorer Gameplay UX (100% Pure Verilog RTL)

All onboarding, labyrinth exploration, survival inventory, and combat screens are rendered by [`sim/terminal_ui_tasks.vh`](funger_terminal/sim/terminal_ui_tasks.vh) included inside the pure I/O shell [`tb/tb_play.v`](funger_terminal/tb/tb_play.v), while 100% of game state and rules live in synthesizable RTL under `funger_terminal/src/` driven by [`battle_top.v`](funger_terminal/src/battle_top.v):

1. **Onboarding FSM (`Title <-> Difficulty <-> Solo Hero Select`):**
   - **Title Screen:** Dark gothic boxed menu (`[1] START EXPEDITION (EMBARK SOLO)` / `[2] ABANDON HOPE (QUIT)`).
   - **Difficulty Screen:** Choose between *Fear & Hunger* (Normal: `1.25x` Max HP, `1.5x` ATK/DEF boost, Poppy `+50 HP`, Medicinal Herb `+120 HP`) and *Terror & Starvation* (Hardcore: `1.0x` baseline stats, Poppy `+30 HP`, Medicinal Herb `+75 HP`).
   - **Solo Hero Select (1 of 8 Heroes):** Dual Split-Box selector with **Live 24-bit TrueColor Sprite Preview** and complete **Solo Hero Dossier** (HP, ATK, DEF, PHYS-R, MAG-R, DODGE, Bag Cap / MaxTox, Trait, Buff, 4 unique skills, and Survival Assessment) for **Cahara**, **D'arce**, **Enki**, **Ragnvaldr**, **Le'garde**, **Moonless**, **The Girl**, and **Nas'hrah**.
   - **Full Navigation Controls:** `W`/`S` or `↑`/`↓` cursor movement, `1..8` quick jump, `Enter`/`Space` confirm, `Esc`/`Backspace` (`x`/`b`) Back navigation (`Solo Select -> Difficulty -> Title`), and `Q` Quit.

2. **`36x20` Labyrinth Map (`map_rom.v`, `collision_unit.v`):**
   - **2-Tier Torchlight & Persistent Exploration:** Full-brightness Euclidean torch radius `R = 4` (`dx^2 + dy^2 <= 16`) with dimmed TrueColor memory across the `720`-bit `explored_mask`.
   - **`[G]` On-Demand Expedition Survivor Guide Book Modal:** Cleanly separates tile legend, hazards, supplies/relics, and controls from the map viewport (`<= 26` rows).
   - **`[I]` Persistent Dual-Box Survival Pouch & Dossier:** Displays the live TrueColor Hero sprite alongside 4 visual meter bars (`HP`, `MIND`, `HUNGER`, `TOXIC`), combat stats, `0/3` Runic Keys, limb status (`H/T/RA/LA/LG`), trait/status, and **8 unified pouch slots** (`[1] Totem of Undying` auto-revive relic, `[2] Poppy Flower`, `[3] Medicinal Herb`, `[4] Moldy Bread`, `[5] Dried Meat`, `[6] Alchemical Vial`, `[7] Runic Key`, `[8] [ CLOSE POUCH ]`), including Herbal Toxicity / Overdose and hero-specific asymmetries.
   - **Obstacles, Traps & 3-Key Victory:** Features `#` Barricades, `§` Hexen Seals (Occultists dispel safely; mortals take `-10 HP`), `=` Crawlspaces (small frames slip through effortlessly), 3 Spring-Needle Key Vaults (`Cahara` & `Le'garde` disarm safely; others `-20 HP`), `25%` Mimic (`ID 23`) chest ambushes via `rng_unit`, Gatekeeper Bosses at `(34,6)` and `(34,14)`, a deterministic 3-Key Pity Safety Net, and Eastern Exit Gates `G` requiring `3/3` Runic Keys.

3. **Pokémon-Style Solo Combat Arena (`render_solo_combat_screen`):**
   - **Tri-State Monster Morphology ([`monster_state_model.v`](funger_terminal/src/monster_state_model.v)):** All 36 monsters render in `NORMAL` (full-color upright), `INJURED` (Technical Amber `#FFAA28` crouched posture & fractured joints), and `DEAD` (Ash Gray `#6E7378` neutralized/decapitated).
   - **Clean 5-Option Hierarchical Menu (`▶` Cursor, Zero Yellow Glare):**
     - `ATTACK` -> Limb Submenu (`HEAD` `25%` / `100%` if crawling, `TORSO` `95%`, `RIGHT ARM` `80%` disarms ATK, `LEFT ARM` `80%` shatters DEF once, `LEGS` `85%` forces crawling, `BACK`)
     - `GUARD` (`-75%` incoming DMG via `>> 2`; does not stack on disarmed foes; `Nas'hrah` refuses)
     - `SKILL` (`4` unique skills per hero via [`skill_unit.v`](funger_terminal/src/skill_unit.v) + `BACK`)
     - `ITEM` (opens Survival Pouch via [`item_unit.v`](funger_terminal/src/item_unit.v); consumes a turn only if an item is used)
     - `FLEE` (`100%` for `Cahara` or against crawling enemies; stance-scaled otherwise; failed flee applies `30%` HP penalty `(HP * 77) >> 8`)
   - **`[Z]` Tactical Stance Coprocessor ([`tactical_stance_unit.v`](funger_terminal/src/tactical_stance_unit.v)):** Cycles `BALANCED` -> `BERSERK` -> `IRON GUARD` -> `AGILE` mid-combat without spending a turn.
   - **Coin Flip of Fate & Game Over:** Interactive Heads/Tails parry clash (`W/S` + `Enter`) on lethal enemy cleaves and dedicated `SURVIVOR DEMISE` Game Over screen (after any *Totem of Undying* auto-revive is consumed).

---

## ⚙️ Core Synthesizable Verilog Hardware Architecture (Solo RTL)

- **Top-Level Hardware Core ([`battle_top.v`](funger_terminal/src/battle_top.v)) & Combat Sequencer ([`battle_fsm.v`](funger_terminal/src/battle_fsm.v)):** Single DUT instantiated by `tb_play.v`; coordinates the 11 top-level game states (`GS_TITLE` `4'd0` .. `GS_QUIT` `4'd10`), map sequencer, 21-state combat sequencer (`B_MENU` `5'd0` .. `B_END_FLED` `5'd20`), and event/loot render cues over explicit hardware ports.
- **1-Cycle Combinational Combat ALU ([`damage_alu.v`](funger_terminal/src/damage_alu.v)) & Resolver ([`combat_resolver.v`](funger_terminal/src/combat_resolver.v)):** Dual-ALU datapath computing limb multipliers, guard mitigation (`>> 2`), Q8 non-stacking disarm scaling, failed-flee penalty `(HP * 77) >> 8`, Bloodlust/Ale/panic modifiers, hero affinities, and underflow clamping (`>= 2 DMG`) with zero non-power-of-2 `/` or `%`.
- **32-bit Galois LFSR PRNG with Hardware 32-Clock Burst ([`rng_unit.v`](funger_terminal/src/rng_unit.v)):** Built-in `roll_req`/`roll_busy`/`roll_valid` 32-cycle burst decorrelator (`|r1| < 0.05`, polynomial `x^32+x^22+x^2+x+1`, mask `32'h0040_0007`, zero-recovery `32'hACE1_5729`, Lemire scaling `0..99`, `0` `$random` in RTL).
- **Labyrinth ROM & Collision Unit ([`map_rom.v`](funger_terminal/src/map_rom.v), [`collision_unit.v`](funger_terminal/src/collision_unit.v)):** Narrow unsigned `in_x[5:0]`/`in_y[4:0]` coordinates, `out_obstacle[2:0]` layer (Barricade, Hexen Seal, Crevice), shift-add index `(y<<5)+(y<<2)+x`, 720-bit `cleared_mask`, and out-of-range blocking.
- **Combinational Rule & State Units:** [`enemy_unit.v`](funger_terminal/src/enemy_unit.v), [`hero_status_unit.v`](funger_terminal/src/hero_status_unit.v), [`skill_unit.v`](funger_terminal/src/skill_unit.v) (32 hero skills), [`item_unit.v`](funger_terminal/src/item_unit.v) (8 pouch slots), [`chest_unit.v`](funger_terminal/src/chest_unit.v) (3 key vaults + 25% Mimic), [`encounter_unit.v`](funger_terminal/src/encounter_unit.v) (bosses + smallest unmet roaming ID priority encoder), and [`loot_unit.v`](funger_terminal/src/loot_unit.v) (loot table + deterministic 3-key Pity safety net capped at 3).
- **Solo Inventory RAM ([`inventory_ram.v`](funger_terminal/src/inventory_ram.v)) & Coprocessors:** Synchronous solo HP + 7-item RAM (key cap `3`), [`tactical_stance_unit.v`](funger_terminal/src/tactical_stance_unit.v), and single-source-of-truth [`sanity_meter_unit.v`](funger_terminal/src/sanity_meter_unit.v).

### `battle_top.v` Key Port Summary & State Codes

| Group | Ports |
| :--- | :--- |
| **Clock & Control** | `clk`, `rst_n`, `seed[31:0]`, `key_valid`, `key_cmd[3:0]` (`KEY_NONE` `0` .. `KEY_ANY` `13`), `key_num[3:0]`, `ready` |
| **State & Menus** | `game_state[3:0]`, `cmenu_mode[1:0]`, `menu_cursor[2:0]`, `sel_hero_id[3:0]`, `coin_prompt`, `coin_cursor`, `coin_result_valid`, `coin_heads_won`, `is_hard_mode` |
| **Hero & Map** | `hero_id[3:0]`, `hero_hp/max_hp/mind/max_mind/hunger/tox/max_tox/atk/def[7:0]`, `hero_dodge[6:0]`, `hero_bag_cap[3:0]`, `stance[1:0]`, `hero_guard/bleed/poison`, `hero_limbs_ok[4:0]`, `pos_x[5:0]`, `pos_y[4:0]`, `step_count[9:0]`, `kills[3:0]`, `chests_looted[2:0]`, `cleared_mask[719:0]` |
| **Enemy & Inventory** | `enemy_id[5:0]`, `enemy_arch[1:0]`, `enemy_elite`, `enemy_hp/max_hp/atk/def[7:0]`, `limb_head/torso/arm_r/arm_l/legs[7:0]`, `enemy_crawling`, `enemy_disarmed`, `combat_turn[3:0]`, `cnt_totem/poppy/herb/bread/meat/vial[7:0]`, `keys[1:0]` |
| **Render Cues** | `event_code[6:0]`, `event_arg0/arg1[7:0]`, `loot_flags[6:0]`, `killer_id[5:0]`, `is_victory`, `is_game_over` |

- **Top-Level Game States (`game_state[3:0]`):** `0` `GS_TITLE`, `1` `GS_DIFFICULTY`, `2` `GS_HERO_SELECT`, `3` `GS_MAP`, `4` `GS_POUCH`, `5` `GS_GUIDE`, `6` `GS_CHEST_SCREEN`, `7` `GS_BATTLE`, `8` `GS_VICTORY`, `9` `GS_GAME_OVER`, `10` `GS_QUIT`.
- **Combat Sequencer States (`battle_fsm.v`, 5-bit):** `0` `B_MENU`, `1` `B_HIT_ROLL`, `2` `B_HIT_APPLY`, `3` `B_SKILL_ROLL`, `4` `B_SKILL_APPLY`, `5` `B_POUCH`, `6` `B_FLEE_ROLL`, `7` `B_POST_ACTION`, `8` `B_UPKEEP`, `9` `B_DODGE_ROLL`, `10` `B_COIN_ROLL`, `11` `B_COIN_PROMPT`, `12` `B_COIN_FLIP`, `13` `B_COIN_SHOW`, `14` `B_STRIKE`, `15` `B_BLEED_ROLL`, `16` `B_TURN_END`, `17` `B_DEATH_CHECK`, `18` `B_LOOT_ROLL`, `19` `B_SPOILS`, `20` `B_END_FLED`.

---

## 📁 Repository Structure

```text
funger-verilog/
├── PLAY_GAME.bat                                # Sole .bat launcher (iverilog + vvp + PS raw-key blitter; 0% Python)
├── README.md                                    # Master project documentation
├── GIT_WORKFLOW.md                              # Team branching & verification rules
├── UI_LAYOUT_MISTAKES_AND_POSTMORTEM_RULES.md   # Terminal UI invariants & layout postmortems
├── .github/workflows/hardware_ci.yml            # GitHub Actions automated 7-Gate & Solo CI workflow
└── funger_terminal/
    ├── README.md                                # Detailed Solo RTL module, hero & testbench reference
    ├── src/                                     # 34 Verilog RTL/ROM modules + battle_defs.vh
    │   ├── battle_defs.vh                       # Global states, opcodes, item IDs, map tiles & obstacles
    │   ├── battle_top.v / battle_fsm.v          # Solo top-level SoC & 21-state combat sequencer
    │   ├── damage_alu.v / combat_resolver.v     # Combat ALU & dual-ALU solo resolver
    │   ├── rng_unit.v                           # 32-bit Galois LFSR with 32-clock hardware burst
    │   ├── map_rom.v / collision_unit.v         # 36x20 map+obstacle ROM & shift-add collision unit
    │   ├── encounter_unit.v / loot_unit.v       # Boss/roaming encounter selector & loot+pity unit
    │   ├── enemy_unit.v / hero_status_unit.v    # Enemy limb registers & hero tox/bleed/buff registers
    │   ├── skill_unit.v / item_unit.v / chest_unit.v
    │   ├── inventory_ram.v                      # Synchronous solo HP + 7-item RAM (key cap 3)
    │   ├── tactical_stance_unit.v / sanity_meter_unit.v
    │   ├── character_rom.v / monster_rom.v / monster_state_model.v
    │   └── sprite_rom.v, chest_sprite_rom.v, key_sprite_rom.v, sprite_router.v, funger_*_rom.v, monster.v, fantasy_creatures.v
    ├── sim/
    │   ├── terminal_ui_tasks.vh                 # 24-bit TrueColor ANSI renderer include (moved out of src/)
    │   ├── solo_rtl_defs.vh / battle_top_harness.vh
    │   └── tour_moves.txt / golden_solo_run{1,2,3}.{in,log} / diff_golden.py
    ├── tb/                                      # 32 Pure Verilog Solo unit, system, waveform & gallery TBs (+ tb/legacy/)
    │   ├── tb_play.v                            # Pure I/O shell instantiating only battle_top
    │   ├── tb_rng_unit.v, tb_map_collision.v, tb_encounter_unit.v, tb_loot_unit.v
    │   ├── tb_damage_alu.v, tb_combat_resolver.v, tb_enemy_unit.v, tb_hero_status_unit.v
    │   ├── tb_sanity_meter_unit.v, tb_skill_unit.v, tb_character_rom.v, tb_inventory_ram.v, tb_item_unit.v, tb_chest_unit.v
    │   ├── tb_full_map_victory.v, tb_dual_mode_top.v, tb_fsm_fuzzer.v, tb_deep_logic_suite.v, tb_adversarial_chaos.v
    │   ├── tb_golden_trace.v, tb_golden_replay.v, tb_waveform_trace.v, tb_wave_*.v, tb_show_*.v
    │   └── legacy/                              # Archived v1 squad testbenches (not in CI)
    └── *.py                                     # Strictly offline verification, audit & benchmark helpers
```

---

## 🔬 Verification, Hardware Hygiene & Audit Suite

### Pure Verilog RTL Verification (Zero Python Required)

All RTL modules compile with `0` `iverilog -Wall -g2012` warnings, `0` `$random` calls, `0` non-power-of-2 `/` or `%` operators, and `0` hierarchical probes across `src/` and `tb/`:

```bash
# Run Solo unit & system testbenches from funger_terminal/
mkdir -p sim
iverilog -Wall -g2012 -I src -I sim -o sim/tb_rng_unit.out tb/tb_rng_unit.v src/rng_unit.v && vvp sim/tb_rng_unit.out
iverilog -Wall -g2012 -I src -I sim -o sim/tb_map_collision.out tb/tb_map_collision.v src/map_rom.v src/collision_unit.v && vvp sim/tb_map_collision.out
iverilog -Wall -g2012 -I src -I sim -o sim/tb_encounter_unit.out tb/tb_encounter_unit.v src/encounter_unit.v && vvp sim/tb_encounter_unit.out
iverilog -Wall -g2012 -I src -I sim -o sim/tb_loot_unit.out tb/tb_loot_unit.v src/loot_unit.v && vvp sim/tb_loot_unit.out
iverilog -Wall -g2012 -I src -I sim -o sim/tb_damage_alu.out tb/tb_damage_alu.v src/damage_alu.v && vvp sim/tb_damage_alu.out
iverilog -Wall -g2012 -I src -I sim -o sim/tb_full_map_victory.out tb/tb_full_map_victory.v src/*.v && vvp -n sim/tb_full_map_victory.out
iverilog -Wall -g2012 -I src -I sim -o sim/tb_dual_mode_top.out tb/tb_dual_mode_top.v src/*.v && vvp -n sim/tb_dual_mode_top.out
iverilog -Wall -g2012 -I src -I sim -o sim/tb_waveform_trace.out tb/tb_waveform_trace.v src/*.v && vvp sim/tb_waveform_trace.out
```

From the repository root, verify top-level full-map victory on Solo `battle_top.v`:
```bash
iverilog -Wall -g2012 -I funger_terminal/src -I funger_terminal/sim -o funger_terminal/sim/tb_full_map_victory.out funger_terminal/tb/tb_full_map_victory.v funger_terminal/src/*.v
vvp funger_terminal/sim/tb_full_map_victory.out
```

### Offline Python Verification & Audit Suites

All `.py` scripts are **strictly offline verification, fuzzing, linting, visual-audit, and benchmark tools** and are never required to build or play the Verilog game:

```bash
# Run from repository root
python3 funger_terminal/run_comprehensive_verification.py    # 7 Gates: Linter, String/ANSI, Golden ALU, 100k LFSR & Pity, 50k FSM Fuzzer, Deep Logic + 14 Unit TBs, Chaos
python3 funger_terminal/audit_hardware_linter.py             # Static synthesizability across all src/*.v & tb/*.v + tb_play shell check + -Wall lint
python3 funger_terminal/audit_string_overflow.py             # ROM register string-width & ANSI reset guard
python3 funger_terminal/audit_rng_pity.py                    # 100,000-roll 32-step burst LFSR (|r1| < 0.05) & Solo Pity proof

# Run from funger_terminal/
python3 test_matrix.py                                       # 7 Solo & RTL CI integration suites (incl. Member 4 unit TBs & UI invariants <=44x100)
python3 audit_visual_screen_inspector.py                     # 108/108 visual render checks (36 monsters x 3 states)
python3 audit_5000_deep_adversarial_matrix.py                # 2,782 Python model checks (does not run the RTL)
```

---

## 🛠️ Requirements

- **Required (Verilog RTL Compilation & Simulation):** [Icarus Verilog](https://bleyer.org/icarus/) (`iverilog` & `vvp` in `PATH`) on Windows 10/11 (PowerShell/CMD/Windows Terminal with UTF-8 + Virtual Terminal support) or Linux.
- **Optional:** [GTKWave](https://gtkwave.sourceforge.net/) for inspecting `.vcd` waveforms from `tb_waveform_trace.v`, and Python 3.8+ (standard library only) for running the offline audit/verification suites.
