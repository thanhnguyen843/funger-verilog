# Slide Blueprint (v2.0 — Solo-RTL Final) — Fear & Hunger: Terminal Labyrinth

> **Kiến trúc:** `100% Pure Synthesizable Verilog Solo-RTL` (`34` RTL/ROM modules + `battle_defs.vh`, `tb/tb_play.v` pure I/O shell, `sim/terminal_ui_tasks.vh` ANSI renderer)
>
> **Tiêu chuẩn kiểm chứng (§9):** 7/7 Verification Gates · 14 Solo RTL Unit Tests · 7/7 `test_matrix.py` Suites · 108/108 Visual Screens · 3/3 Golden Replay Runs · `|r₁| = 0.004456 < 0.05`
>
> **Waveform Capture:** [`gtkwave_solo_rtl.svg`](gtkwave_solo_rtl.svg) (từ `sim/funger_architecture.vcd` — `tb_waveform_trace.v`)

---

## 1. Bảng Cổng Cuối Cùng (`battle_top.v` — §4.1 & §9)

| Nhóm Cổng | Tín Hiệu & Độ Rộng |
| :--- | :--- |
| **Clock, Reset & Input** | `clk`, `rst_n`, `seed[31:0]`, `key_valid`, `key_cmd[3:0]` (`KEY_NONE=0`..`KEY_ANY=13`), `key_num[3:0]`, `ready` |
| **Game & Menu State** | `game_state[3:0]` (`GS_TITLE=0`..`GS_QUIT=10`), `cmenu_mode[1:0]`, `menu_cursor[2:0]`, `sel_hero_id[3:0]`, `coin_prompt`, `coin_cursor`, `coin_result_valid`, `coin_heads_won`, `is_hard_mode` |
| **Solo Hero & Map** | `hero_id[3:0]`, `hero_hp/max_hp/mind/max_mind/hunger/tox/max_tox/atk/def[7:0]`, `hero_dodge[6:0]`, `hero_bag_cap[3:0]`, `stance[1:0]`, `hero_guard/bleed/poison`, `hero_limbs_ok[4:0]`, `pos_x[5:0]`, `pos_y[4:0]`, `step_count[9:0]`, `kills[3:0]`, `chests_looted[2:0]`, `cleared_mask[719:0]` |
| **Enemy & Inventory** | `enemy_id[5:0]`, `enemy_arch[1:0]`, `enemy_elite`, `enemy_hp/max_hp/atk/def[7:0]`, `limb_head/torso/arm_r/arm_l/legs[7:0]`, `enemy_crawling`, `enemy_disarmed`, `combat_turn[3:0]`, `cnt_totem/poppy/herb/bread/meat/vial[7:0]`, `keys[1:0]` |
| **Render Cues** | `event_code[6:0]`, `event_arg0/arg1[7:0]`, `loot_flags[6:0]`, `killer_id[5:0]`, `is_victory`, `is_game_over` |

---

## 2. Mã Trạng Thái (State Codes — §4.0.1 & §9)

- **Top-Level Game States (`game_state[3:0]` — 11 trạng thái):**
  `0: GS_TITLE` · `1: GS_DIFFICULTY` · `2: GS_HERO_SELECT` · `3: GS_MAP` · `4: GS_POUCH` · `5: GS_GUIDE` · `6: GS_CHEST_SCREEN` · `7: GS_BATTLE` · `8: GS_VICTORY` · `9: GS_GAME_OVER` · `10: GS_QUIT`
- **Combat Sequencer (`battle_fsm.v`, `b_state[4:0]` — 21 trạng thái):**
  `0: B_MENU` · `1: B_HIT_ROLL` · `2: B_HIT_APPLY` · `3: B_SKILL_ROLL` · `4: B_SKILL_APPLY` · `5: B_POUCH` · `6: B_FLEE_ROLL` · `7: B_POST_ACTION` · `8: B_UPKEEP` · `9: B_DODGE_ROLL` · `10: B_COIN_ROLL` · `11: B_COIN_PROMPT` · `12: B_COIN_FLIP` · `13: B_COIN_SHOW` · `14: B_STRIKE` · `15: B_BLEED_ROLL` · `16: B_TURN_END` · `17: B_DEATH_CHECK` · `18: B_LOOT_ROLL` · `19: B_SPOILS` · `20: B_END_FLED`

---

## 3. Phân Công Module Của 5 Thành Viên (§5 & §9)

| Thành viên | Sở hữu RTL / Verification | Số Module / Testbench |
| :--- | :--- | :--- |
| **Member 1** | `battle_defs.vh`, `battle_top.v`, `battle_fsm.v` (SoC orchestrator & 21-state combat sequencer) | 3 file lõi + system harness |
| **Member 2** | `damage_alu.v`, `combat_resolver.v`, `enemy_unit.v`, `hero_status_unit.v`, `sanity_meter_unit.v`, `skill_unit.v`, `tactical_stance_unit.v` | 7 module RTL + 6 unit TB |
| **Member 3** | `character_rom.v`, `inventory_ram.v`, `item_unit.v`, `chest_unit.v`, `tb_full_map_victory.v`, `tb_dual_mode_top.v`, `tb_waveform_trace.v` | 4 module RTL + 4 unit TB + 3 system TB |
| **Member 4** | `rng_unit.v` (32-clk burst), `map_rom.v` (`out_obstacle`), `collision_unit.v`, `encounter_unit.v`, `loot_unit.v`, 7-Gate verification scripts, CI & READMEs | 5 module RTL + 4 unit TB + CI/Audit |
| **Member 5** | `sim/terminal_ui_tasks.vh`, `tb/tb_play.v` (pure I/O shell), `tb/tb_golden_replay.v`, `sim/diff_golden.py`, `sim/golden_solo_run{1,2,3}.{in,log}`, 15 Graphics/Sprite ROMs (`sprite_router.v`, `sprite_rom.v`, `monster*.v`, `fantasy_creatures.v`, `chest/key_sprite_rom.v`, 8 `funger_*_rom.v`), 6 `tb_show_*.v`, Live Demo & Slides | 15 ROM RTL + UI shell + Golden Replay + 6 showcase TB + Slides |

---

## 4. Số Liệu Kiểm Chứng Thực Tế Theo Từng Giai Đoạn (§8 & §9)

| Cổng / Bộ Kiểm Thử | Kết Quả | Số Liệu Thực Đo |
| :--- | :---: | :--- |
| **Stage 1 — Static Linter & `-Wall -g2012`** | **PASS** | `34` RTL + `29` active TBs — **0 errors, 0 warnings**, 0 `$random`/`initial`/latches trong RTL |
| **Stage 2 — String Overflow & ANSI Integrity** | **PASS** | `0` string truncations across all ROMs; `100%` `\033[0m` termination |
| **Stage 3 — Bit-for-Bit Python Golden Co-Sim** | **PASS** | `100%` khớp bit-for-bit với `damage_alu` Python reference model |
| **Stage 4 — 100k-Cycle LFSR & Pity Proof** | **PASS** | Lag-1 autocorrelation **`r₁ = +0.004456`** (`\|r₁\| < 0.05`) sau 32-clock hardware burst |
| **Stage 5 — FSM Random Fuzzer & Deadlock Audit** | **PASS** | `tb_fsm_fuzzer`: **272,514 checks**, 0 deadlocks, 0 illegal states |
| **Stage 6 — Deep Logic + 14 Solo RTL Unit Tests** | **PASS** | `25` deep-logic checks + `14/14` unit tests (`tb_item_unit`: **221,184** sweeps; `tb_combat_resolver`: **150,031** checks; `tb_loot_unit`: **19,200 + 1,024** pity proofs; `tb_enemy_unit`: **3,372**; `tb_damage_alu`: **1,549**; `tb_sanity_meter_unit`: **349**; `tb_skill_unit`: **336**; `tb_encounter_unit`: **172**; `tb_map_collision`: **45**; `tb_hero_status_unit`: **44**; `tb_rng_unit`: **16**; `tb_character_rom`, `tb_inventory_ram`, `tb_chest_unit` PASS) |
| **Stage 7 — Adversarial Chaos Injection** | **PASS** | `tb_adversarial_chaos`: **48 checks** PASS |
| **End-to-End Matrix (`test_matrix.py`)** | **PASS** | **7 / 7 suites (100%)** trên `tb_play.v` |
| **Visual Screen Auditor (`audit_visual_screen_inspector.py`)** | **PASS** | **108 / 108 screens (100%)** (36 monsters × 3 states), 0 leaked ANSI |
| **Golden-Trace Replay (`tb_golden_replay.v` + `diff_golden.py`)** | **PASS** | **3 / 3 runs** (Run 1: Normal Cahara **Victory `GS=8`**, Run 2: Hard Enki **Game Over `GS=9`**, Run 3: **Pity Safety Net Key** `pity_key=1`) |
| **Formal (SymbiYosys + Z3, `formal/run_all_formal.ps1`)** | **PASS** | **8 / 8 targets**, mỗi target đạt cả `prove` lẫn `cover` (xem [`FORMAL_VERIFICATION_SPEC.md`](../../FORMAL_VERIFICATION_SPEC.md)) |
| **`yosys` synth + stat (§9)** | **PASS** | `battle_top`: **19.865** generic cells (gồm ~**1.154** flip-flop), **0** latch, `check -assert` **0** vấn đề (chưa map sang LUT của FPGA cụ thể) |

---

## 5. Cấu Trúc 10 Slide Thuyết Trình (Flat + ZUI Hybrid)

| # | Tiêu đề khẳng định | Layout | Dữ liệu / Hình ảnh trình chiếu |
| :-: | :--- | :--- | :--- |
| **01** | **Fear & Hunger: Terminal Labyrinth — 100% Pure Verilog Solo-RTL** | `#01 Editorial Cover` | Pure Verilog SoC · Zero Python at Runtime · `PLAY_GAME.bat` |
| **02** | **Lộ trình 5 thành viên: Chuyển đổi hoàn toàn sang Solo-RTL** | `#27 Agenda Overview` | Bảng phân công 5 thành viên & 34 module RTL (`§5`) |
| **03** | **Kiến trúc SoC `battle_top.v` & Sơ đồ ZUI 4 cụm** | `Z01 ZUI Overview` | Mở [`01_system_architecture.html`](01_system_architecture.html) & [`Funger_Presentation_Overview.html`](Funger_Presentation_Overview.html) |
| **04** | **Top-Level 11 States (`GS_*`) & 21-State Combat Sequencer (`B_*`)** | `Diagram Slide` | Mở [`02_battle_fsm_state_machine.html`](02_battle_fsm_state_machine.html) + bảng cổng `battle_top.v` |
| **05** | **Hardware Entropy: 32-Clock LFSR Burst (`|r₁| = 0.004456`)** | `#07 Big Number` (`.dark`) | `rng_unit.v` `roll_req`/`roll_busy`/`roll_valid` + chứng minh 100k rolls |
| **06** | **Waveform thực tế trên GTKWave (`sim/funger_architecture.vcd`)** | `Waveform Spotlight` | Nhúng [`gtkwave_solo_rtl.svg`](gtkwave_solo_rtl.svg): `game_state`, `b_state`, `rng_busy` (32-clk), `hero_hp`, `enemy_hp`, `inv_hp_we` |
| **07** | **Combat Datapath, Loot & Pity Safety Net (`19,200 + 1,024` proofs)** | `S03 Code Spotlight` | `damage_alu.v`, `combat_resolver.v`, `encounter_unit.v`, `loot_unit.v` (0 div/mod) |
| **08** | **Pure I/O Shell (`tb_play.v`) & TrueColor ANSI 108/108 Screens** | `Visual Showcase` | `sim/terminal_ui_tasks.vh` (port-wired `map_rom.out_obstacle` + `character_rom`) & `monster_state_model.v` (Normal/Injured/Dead) |
| **09** | **7/7 Verification Gates · 14 Unit Tests · 3/3 Golden Replays** | `P06 Audit Checklist` | Bảng số liệu Section 4 + CI GitHub Actions (`hardware_ci.yml`) |
| **10** | **Live Demo (`PLAY_GAME.bat` / `vvp`) & Bài học Kiến trúc Phần cứng** | `#28 Key Takeaways` | Demo trực tiếp: Hero Select → Map Obstacles → Combat/Coin Flip → 3-Key Victory |
