// ============================================================================
// Funger Hardware Engine: Solo Explorer Top-Level Module (battle_top.v)
// Integrates all synthesizable RTL units (§4.1):
//   - Game FSM (Title, Difficulty, Hero Select, Map, Pouch, Guide, Chest, Battle)
//   - Map Navigation Sequencer & Obstacle/Vault/Encounter/Step resolution
//   - Shared Survival Pouch (§3.10) across Map & Battle
//   - Combat Sequencer (battle_fsm) & Datapath Coprocessors
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module battle_top (
    input  wire         clk,
    input  wire         rst_n,
    input  wire [31:0]  seed,

    // Key handshake
    input  wire         key_valid,
    input  wire [3:0]   key_cmd,
    input  wire [3:0]   key_num,
    output wire         ready,

    // State
    output reg  [3:0]   game_state,
    output reg  [1:0]   cmenu_mode,
    output reg  [2:0]   menu_cursor,
    output reg  [3:0]   sel_hero_id,
    output reg          coin_prompt,
    output reg          coin_cursor,
    output reg          coin_result_valid,
    output reg          coin_heads_won,
    output reg          is_hard_mode,

    // Hero
    output wire [3:0]   hero_id,
    output wire [7:0]   hero_hp,
    output wire [7:0]   hero_max_hp,
    output wire [7:0]   hero_mind,
    output wire [7:0]   hero_max_mind,
    output wire [7:0]   hero_hunger,
    output wire [7:0]   hero_tox,
    output wire [7:0]   hero_max_tox,
    output wire [7:0]   hero_atk,
    output wire [7:0]   hero_def,
    output wire [6:0]   hero_dodge,
    output wire [3:0]   hero_bag_cap,
    output wire [1:0]   stance,
    output wire         hero_guard,
    output wire         hero_bleed,
    output wire         hero_poison,
    output wire [4:0]   hero_limbs_ok,

    // Map
    output reg  [5:0]   pos_x,
    output reg  [4:0]   pos_y,
    output reg  [9:0]   step_count,
    output reg  [3:0]   kills,
    output reg  [2:0]   chests_looted,
    output reg  [719:0] cleared_mask,

    // Enemy
    output wire [5:0]   enemy_id,
    output wire [1:0]   enemy_arch,
    output wire         enemy_elite,
    output wire [7:0]   enemy_hp,
    output wire [7:0]   enemy_max_hp,
    output wire [7:0]   enemy_atk,
    output wire [7:0]   enemy_def,
    output wire [7:0]   limb_head,
    output wire [7:0]   limb_torso,
    output wire [7:0]   limb_arm_r,
    output wire [7:0]   limb_arm_l,
    output wire [7:0]   limb_legs,
    output wire         enemy_crawling,
    output wire         enemy_disarmed,
    output reg  [3:0]   combat_turn,

    // Inventory
    output wire [7:0]   cnt_totem,
    output wire [7:0]   cnt_poppy,
    output wire [7:0]   cnt_herb,
    output wire [7:0]   cnt_bread,
    output wire [7:0]   cnt_meat,
    output wire [7:0]   cnt_vial,
    output wire [1:0]   keys,

    // Render cues
    output reg  [6:0]   event_code,
    output reg  [7:0]   event_arg0,
    output reg  [7:0]   event_arg1,
    output reg  [6:0]   loot_flags,
    output reg  [5:0]   killer_id,
    output wire         is_victory,
    output wire         is_game_over
);

    // ========================================================================
    // 1. INTERNAL CONTROL REGISTERS
    // ========================================================================
    localparam [3:0]
        M_IDLE         = 4'd0,
        M_LOOKUP       = 4'd1,
        M_STEP_APPLY   = 4'd2,
        M_STEP_CHECK   = 4'd3,
        M_CHEST_WAIT1  = 4'd4,
        M_CHEST_WAIT2  = 4'd5,
        M_CHEST_GRANT2 = 4'd6,
        M_ENC_WAIT     = 4'd7,
        M_ENC_INIT     = 4'd8;

    reg [3:0]  m_state;
    reg [1:0]  move_dir;
    reg        starve_tick_latched;

    reg        title_cursor;
    reg        diff_cursor;
    reg [2:0]  pouch_cursor;

    reg [36:0] encountered_mask;
    reg        mimic_met;

    // Pending encounter latch for monster_rom lookup cycle
    reg [5:0]  pending_enc_id;
    reg        pending_enc_elite;
    reg        pending_enc_drops_key;
    reg        pending_is_mimic;

    // Pending second chest item latch
    reg [3:0]  pending_chest_item2_type;
    reg [7:0]  pending_chest_item2_amt;

    // Multi-item battle loot commit queue
    reg [1:0]  lc_meat, lc_vial, lc_bread, lc_poppy;
    wire       loot_commit_busy = (lc_meat != 2'd0) || (lc_vial != 2'd0) ||
                                  (lc_bread != 2'd0) || (lc_poppy != 2'd0);

    // Current tile linear index: 36*y + x = (y<<5) + (y<<2) + x
    wire [9:0] cur_tile_idx = ({5'd0, pos_y} << 5) + ({5'd0, pos_y} << 2) + {4'd0, pos_x};

    // ========================================================================
    // 2. SUBMODULE INTERCONNECT WIRES
    // ========================================================================

    // --- RNG Unit ---
    wire        rng_busy, rng_valid;
    wire [31:0] rng_lfsr_val;
    wire        rng_rand_bit_50;
    wire [6:0]  rng_rand_pct;
    wire [5:0]  rng_mon_id;

    reg         map_rng_req;
    wire        fsm_rng_req;
    wire        top_rng_req = map_rng_req || fsm_rng_req;

    rng_unit u_rng (
        .clk             (clk),
        .rst_n           (rst_n),
        .roll_req        (top_rng_req),
        .seed_val        (seed),
        .roll_busy       (rng_busy),
        .roll_valid      (rng_valid),
        .lfsr_val        (rng_lfsr_val),
        .rand_bit_50     (rng_rand_bit_50),
        .rand_pct        (rng_rand_pct),
        .rand_monster_id (rng_mon_id)
    );

    // --- Character ROM ---
    wire [3:0] char_rom_id = (game_state == `GS_HERO_SELECT) ? sel_hero_id : hero_id;
    wire [7:0] rom_char_hp, rom_char_atk, rom_char_def;
    wire [6:0] rom_char_dodge;
    wire [7:0] rom_char_max_tox, rom_char_max_mind;
    wire [3:0] rom_char_bag_cap;

    character_rom u_char_rom (
        .char_id       (char_rom_id),
        .is_hard_mode  (is_hard_mode),
        .char_hp       (rom_char_hp),
        .char_atk      (rom_char_atk),
        .char_def      (rom_char_def),
        .char_dodge    (rom_char_dodge),
        .char_max_tox  (rom_char_max_tox),
        .char_bag_cap  (rom_char_bag_cap),
        .char_max_mind (rom_char_max_mind)
    );

    assign hero_atk      = rom_char_atk;
    assign hero_def      = rom_char_def;
    assign hero_dodge    = rom_char_dodge;
    assign hero_max_tox  = rom_char_max_tox;
    assign hero_bag_cap  = rom_char_bag_cap;
    assign hero_max_mind = rom_char_max_mind;

    // --- Collision Unit ---
    wire [5:0] col_next_x;
    wire [4:0] col_next_y;
    wire [9:0] col_idx;
    wire       col_is_blocked, col_is_monster, col_is_chest, col_is_gate, col_is_cleared;
    wire [2:0] col_dest_tile, col_dest_obstacle;

    collision_unit u_col (
        .curr_x        (pos_x),
        .curr_y        (pos_y),
        .dir           (move_dir),
        .cleared_mask  (cleared_mask),
        .next_x        (col_next_x),
        .next_y        (col_next_y),
        .idx           (col_idx),
        .is_blocked    (col_is_blocked),
        .is_monster    (col_is_monster),
        .is_chest      (col_is_chest),
        .is_gate       (col_is_gate),
        .dest_tile     (col_dest_tile),
        .dest_obstacle (col_dest_obstacle),
        .is_cleared    (col_is_cleared)
    );

    // --- Monster ROM ---
    wire [7:0] rom_mon_hp, rom_mon_atk, rom_mon_def, rom_mon_weight;
    wire       rom_mon_def_elite;
    wire [1:0] rom_mon_arch;

    monster_rom u_mon_rom (
        .monster_id       (pending_enc_id),
        .is_elite         (pending_enc_elite),
        .base_hp          (rom_mon_hp),
        .base_atk         (rom_mon_atk),
        .base_def         (rom_mon_def),
        .spawn_weight     (rom_mon_weight),
        .is_default_elite (rom_mon_def_elite),
        .archetype        (rom_mon_arch)
    );

    // --- Chest Unit ---
    // Vault HP / Totem / game-over and all event codes are resolved by the map
    // sequencer below, so only the classification and loot outputs are used.
    wire       chest_is_vault, chest_start_mimic;
    wire [3:0] chest_loot_flags;
    wire       chest_recv_en1, chest_recv_en2;
    wire [3:0] chest_recv_type1, chest_recv_type2;
    wire [7:0] chest_recv_amt1, chest_recv_amt2;
    wire [5:0] chest_eval_x = (m_state == M_LOOKUP) ? col_next_x : pos_x;
    wire [4:0] chest_eval_y = (m_state == M_LOOKUP) ? col_next_y : pos_y;

    // roll1 and roll2 are the same rand_pct wire sampled at different times. On
    // the second roll the Mimic check is already over: mask it, otherwise a loot
    // roll below 25 would be decoded as a Mimic again and the loot would be lost.
    wire       chest_mimic_mask = mimic_met || (m_state == M_CHEST_WAIT2);

    chest_unit u_chest (
        .x                 (chest_eval_x),
        .y                 (chest_eval_y),
        .hero_id           (hero_id),
        .hp                (hero_hp),
        .cnt_totem         (cnt_totem),
        .keys              (keys),
        .mimic_met         (chest_mimic_mask),
        .roll1             (rng_rand_pct),
        .roll2             (rng_rand_pct),
        .is_vault          (chest_is_vault),
        .start_mimic       (chest_start_mimic),
        .set_mimic_met     (),
        .open_chest_screen (),
        .try_totem_revive  (),
        .trigger_game_over (),
        .killer_id         (),
        .hp_we             (),
        .new_hp            (),
        .recv_en1          (chest_recv_en1),
        .recv_type1        (chest_recv_type1),
        .recv_amt1         (chest_recv_amt1),
        .recv_en2          (chest_recv_en2),
        .recv_type2        (chest_recv_type2),
        .recv_amt2         (chest_recv_amt2),
        .loot_flags        (chest_loot_flags),
        .event_code        (),
        .event_arg0        (),
        .event_arg1        ()
    );

    // --- Encounter Unit ---
    wire [5:0] enc_id;
    wire       enc_is_boss, enc_drops_key, enc_elite_roll;
    wire [5:0] enc_eval_x = (m_state == M_LOOKUP) ? col_next_x : pos_x;
    wire [4:0] enc_eval_y = (m_state == M_LOOKUP) ? col_next_y : pos_y;

    encounter_unit u_enc (
        .x                (enc_eval_x),
        .y                (enc_eval_y),
        .encountered_mask (encountered_mask),
        .rand_pct         (rng_rand_pct),
        .id               (enc_id),
        .is_boss          (enc_is_boss),
        .drops_key        (enc_drops_key),
        .elite_roll       (enc_elite_roll)
    );

    // --- Tactical Stance Unit ---
    wire [7:0] stance_eff_atk, stance_eff_def, stance_regen_hp;
    wire [6:0] stance_evasion_pct, stance_flee_pct;
    wire       fsm_stance_next_en;
    wire [1:0] next_stance_sel = (stance == `STANCE_AGILE) ? `STANCE_BALANCED : (stance + 2'd1);

    tactical_stance_unit u_stance (
        .clk              (clk),
        .rst_n            (rst_n),
        .stance_cmd_en    (fsm_stance_next_en),
        .stance_select    (next_stance_sel),
        .base_atk         (hero_atk),
        .base_def         (hero_def),
        .is_hard_mode     (is_hard_mode),
        .curr_stance      (stance),
        .eff_atk          (stance_eff_atk),
        .eff_def          (stance_eff_def),
        .evasion_pct      (stance_evasion_pct),
        .flee_success_pct (stance_flee_pct),
        .turn_regen_hp    (stance_regen_hp)
    );

    // --- Hero Status Unit ---
    wire [2:0] hstatus_ale_buff, hstatus_scent;
    wire       hstatus_girl_dodge, hstatus_half_debuff;

    reg        hstatus_load_en;
    reg        hstatus_battle_reset_en;
    reg        hstatus_totem_en;
    reg        hstatus_tox_add_en, hstatus_tox_sub_en;
    reg [7:0]  hstatus_tox_add_val, hstatus_tox_sub_val;
    reg        hstatus_set_bleed, hstatus_clear_bleed, hstatus_clear_poison;
    reg        hstatus_set_guard;
    reg        hstatus_set_ale_en;
    reg [2:0]  hstatus_set_ale_val;
    reg        hstatus_set_scent;
    reg        hstatus_set_girl_dodge, hstatus_clear_girl_dodge;
    reg        hstatus_set_half_debuff;
    reg        hstatus_turn_end_en;

    hero_status_unit u_hstatus (
        .clk              (clk),
        .rst_n            (rst_n),
        .load_en          (hstatus_load_en),
        .combat_reset     (hstatus_battle_reset_en),
        .turn_end         (hstatus_turn_end_en),
        .totem            (hstatus_totem_en),
        .max_tox          (hero_max_tox),
        .tox_add_en       (hstatus_tox_add_en),
        .tox_add_val      (hstatus_tox_add_val),
        .tox_sub_en       (hstatus_tox_sub_en),
        .tox_sub_val      (hstatus_tox_sub_val),
        .set_bleed        (hstatus_set_bleed),
        .clr_bleed        (hstatus_clear_bleed),
        .set_poison       (1'b0),           // no rule in §3 poisons the hero
        .clr_poison       (hstatus_clear_poison),
        .limb_break_en    (1'b0),           // no rule in §3 breaks hero limbs
        .limb_break_idx   (3'd0),
        .set_guard        (hstatus_set_guard),
        .set_ale_en       (hstatus_set_ale_en),
        .set_ale_val      (hstatus_set_ale_val),
        .set_scent        (hstatus_set_scent),
        .set_girl_dodge   (hstatus_set_girl_dodge),
        .clr_girl_dodge   (hstatus_clear_girl_dodge),
        .set_half_debuff  (hstatus_set_half_debuff),
        .tox              (hero_tox),
        .bleed            (hero_bleed),
        .poison           (hero_poison),
        .limbs_ok         (hero_limbs_ok),
        .guard            (hero_guard),
        .ale_buff         (hstatus_ale_buff),
        .scent            (hstatus_scent),
        .girl_dodge       (hstatus_girl_dodge),
        .half_atk_debuff  (hstatus_half_debuff)
    );

    // --- Inventory RAM ---
    reg        inv_load_en;
    reg        inv_hp_we;
    reg [7:0]  inv_hp_wdata;
    reg        inv_consume_en;
    reg [3:0]  inv_consume_type;
    reg        inv_recv_en;
    reg [3:0]  inv_recv_type;
    reg [7:0]  inv_recv_amt;

    inventory_ram u_inv (
        .clk               (clk),
        .rst_n             (rst_n),
        .load_en           (inv_load_en),
        .load_hero_id      (sel_hero_id),
        .load_max_hp       (rom_char_hp),
        .hp_we             (inv_hp_we),
        .hp_wdata          (inv_hp_wdata),
        .item_consume_en   (inv_consume_en),
        .consume_item_type (inv_consume_type),
        .item_receive_en   (inv_recv_en),
        .receive_item_type (inv_recv_type),
        .receive_amount    (inv_recv_amt),
        .hero_id           (hero_id),
        .hero_hp           (hero_hp),
        .hero_max_hp       (hero_max_hp),
        .cnt_totem         (cnt_totem),
        .cnt_poppy         (cnt_poppy),
        .cnt_herb          (cnt_herb),
        .cnt_bread         (cnt_bread),
        .cnt_meat          (cnt_meat),
        .cnt_vial          (cnt_vial),
        .cnt_key           (keys)
    );

    // --- Sanity Meter Unit ---
    wire       san_is_panic, san_is_starving, san_starve_tick;
    reg        san_load_en, san_step_pulse;
    reg        san_mind_add_en, san_mind_sub_en;
    reg [7:0]  san_mind_add_val, san_mind_sub_val;
    reg        san_hunger_add_en, san_hunger_sub_en;
    reg [7:0]  san_hunger_add_val, san_hunger_sub_val;

    sanity_meter_unit u_sanity (
        .clk            (clk),
        .rst_n          (rst_n),
        .max_mind       (rom_char_max_mind),
        .no_hunger      (char_rom_id == 4'd8),
        .load_en        (san_load_en),
        .step_pulse     (san_step_pulse),
        .step_count     (step_count),
        .mind_add_en    (san_mind_add_en),
        .mind_add_val   (san_mind_add_val),
        .mind_sub_en    (san_mind_sub_en),
        .mind_sub_val   (san_mind_sub_val),
        .hunger_add_en  (san_hunger_add_en),
        .hunger_add_val (san_hunger_add_val),
        .hunger_sub_en  (san_hunger_sub_en),
        .hunger_sub_val (san_hunger_sub_val),
        .mind_level     (hero_mind),
        .hunger_level   (hero_hunger),
        .is_panic       (san_is_panic),
        .is_starving    (san_is_starving),
        .starve_tick    (san_starve_tick)
    );

    // --- Enemy Unit ---
    wire       enemy_drops_key, enemy_l_arm_broken;
    reg        enemy_load_en;
    wire       fsm_enemy_hit_en, fsm_skill_apply_en, fsm_enemy_coin_parry_en;
    wire [2:0] fsm_target_limb;
    wire [7:0] combat_player_dmg;
    wire       skill_enemy_dmg_en;
    wire [7:0] skill_enemy_dmg;
    wire       skill_set_atk_en, skill_set_def_en, skill_set_arch_en, skill_set_crawl;
    wire [7:0] skill_new_atk, skill_new_def;
    wire [1:0] skill_new_arch;

    enemy_unit u_enemy (
        .clk          (clk),
        .rst_n        (rst_n),
        .load_en      (enemy_load_en),
        .load_id      (pending_enc_id),
        .load_elite   (pending_enc_elite | rom_mon_def_elite),
        .load_drops_key(pending_enc_drops_key),
        .rom_hp       (rom_mon_hp),
        .rom_atk      (rom_mon_atk),
        .rom_def      (rom_mon_def),
        .rom_arch     (rom_mon_arch),
        .hit_en       (fsm_enemy_hit_en),
        .hit_limb     (fsm_target_limb),
        .hit_dmg      (combat_player_dmg),
        .skill_dmg_en (fsm_skill_apply_en && skill_enemy_dmg_en),
        .skill_dmg    (skill_enemy_dmg),
        .set_atk_en   (fsm_skill_apply_en && skill_set_atk_en),
        .set_atk      (skill_new_atk),
        .set_def_en   (fsm_skill_apply_en && skill_set_def_en),
        .set_def      (skill_new_def),
        .set_arch_en  (fsm_skill_apply_en && skill_set_arch_en),
        .set_arch     (skill_new_arch),
        .set_crawl    (fsm_skill_apply_en && skill_set_crawl),
        .coin_parry   (fsm_enemy_coin_parry_en),
        .id           (enemy_id),
        .elite        (enemy_elite),
        .drops_key    (enemy_drops_key),
        .hp           (enemy_hp),
        .max_hp       (enemy_max_hp),
        .atk          (enemy_atk),
        .def          (enemy_def),
        .arch         (enemy_arch),
        .head         (limb_head),
        .torso        (limb_torso),
        .arm_r        (limb_arm_r),
        .arm_l        (limb_arm_l),
        .legs         (limb_legs),
        .crawling     (enemy_crawling),
        .disarmed     (enemy_disarmed),
        .l_arm_broken (enemy_l_arm_broken),
        .hit_breaks_limb (),
        .hit_kills    ()
    );

    // --- Combat Resolver ---
    wire       fsm_alu_is_lethal, fsm_alu_guarding, fsm_alu_item_or_flee, fsm_alu_flee_failed;
    wire [7:0] combat_enemy_dmg, combat_flee_penalty;

    combat_resolver u_resolver (
        .hero_id          (hero_id),
        .hero_hp          (hero_hp),
        .hero_max_hp      (hero_max_hp),
        .stance_eff_atk   (stance_eff_atk),
        .stance_eff_def   (stance_eff_def),
        .ale_buff_active  (hstatus_ale_buff != 3'd0),
        .is_panic         (san_is_panic),
        .enemy_atk        (enemy_atk),
        .enemy_def        (enemy_def),
        .enemy_arch       (enemy_arch),
        .enemy_disarmed   (enemy_disarmed),
        .atk_limb         (fsm_target_limb),
        .guard            (fsm_alu_guarding),
        .item_used        (fsm_alu_item_or_flee),
        .flee_failed      (fsm_alu_flee_failed),
        .is_lethal        (fsm_alu_is_lethal),
        .half_atk_debuff  (hstatus_half_debuff),
        .lfsr_val         (rng_lfsr_val[7:0]),
        .player_dmg       (combat_player_dmg),
        .enemy_dmg        (combat_enemy_dmg),
        .flee_penalty     (combat_flee_penalty)
    );

    // --- Skill Unit ---
    wire [1:0] fsm_skill_idx;
    wire       skill_ok, skill_turn_used, skill_needs_rng;
    wire       skill_mind_sub_en, skill_mind_add_en;
    wire [7:0] skill_mind_sub_val, skill_mind_add_val;
    wire       skill_hp_we;
    wire [7:0] skill_hp_new;
    wire       skill_tox_add_en;
    wire [7:0] skill_tox_add_val;
    wire       skill_hunger_add_en, skill_hunger_sub_en;
    wire [7:0] skill_hunger_add_val, skill_hunger_sub_val;
    wire       skill_set_guard, skill_set_scent, skill_set_girl_dodge, skill_set_half_debuff, skill_set_ale_en;
    wire [2:0] skill_ale_val;
    wire       skill_escape, skill_item_gain_en;
    wire [3:0] skill_item_gain_type;

    skill_unit u_skill (
        .hero_id          (hero_id),
        .skill_idx        (fsm_skill_idx),
        .mind             (hero_mind),
        .hp               (hero_hp),
        .max_hp           (hero_max_hp),
        .enemy_arch       (enemy_arch),
        .enemy_atk        (enemy_atk),
        .enemy_def        (enemy_def),
        .crawling         (enemy_crawling),
        .ale_buff_active  (hstatus_ale_buff != 3'd0),
        .rand_pct         (rng_rand_pct),
        .cnt_poppy        (cnt_poppy),
        .cnt_bread        (cnt_bread),
        .bag_cap          (hero_bag_cap),
        .ok               (skill_ok),
        .turn_used        (skill_turn_used),
        .needs_rng        (skill_needs_rng),
        .mind_sub_en      (skill_mind_sub_en),
        .mind_sub_val     (skill_mind_sub_val),
        .mind_add_en      (skill_mind_add_en),
        .mind_add_val     (skill_mind_add_val),
        .hp_we            (skill_hp_we),
        .hp_new           (skill_hp_new),
        .tox_add_en       (skill_tox_add_en),
        .tox_add_val      (skill_tox_add_val),
        .hunger_add_en    (skill_hunger_add_en),
        .hunger_add_val   (skill_hunger_add_val),
        .hunger_sub_en    (skill_hunger_sub_en),
        .hunger_sub_val   (skill_hunger_sub_val),
        .enemy_dmg_en     (skill_enemy_dmg_en),
        .enemy_dmg        (skill_enemy_dmg),
        .set_atk_en       (skill_set_atk_en),
        .new_atk          (skill_new_atk),
        .set_def_en       (skill_set_def_en),
        .new_def          (skill_new_def),
        .set_arch_en      (skill_set_arch_en),
        .new_arch         (skill_new_arch),
        .set_guard        (skill_set_guard),
        .set_crawl        (skill_set_crawl),
        .set_scent        (skill_set_scent),
        .set_girl_dodge   (skill_set_girl_dodge),
        .set_half_debuff  (skill_set_half_debuff),
        .set_ale_en       (skill_set_ale_en),
        .ale_val          (skill_ale_val),
        .escape           (skill_escape),
        .item_gain_en     (skill_item_gain_en),
        .item_gain_type   (skill_item_gain_type)
    );

    // --- Item Unit (shared between GS_POUCH and B_POUCH) ---
    wire       item_consume_en, item_turn_used, item_hp_we, item_close_pouch;
    wire [3:0] item_consume_type;
    wire [7:0] item_new_hp;
    wire       item_tox_we, item_mind_add_en, item_hunger_sub_en;
    wire [7:0] item_new_tox, item_mind_add_val, item_hunger_sub_val;
    wire       item_clear_bleed, item_clear_poison, item_set_ale3, item_totem_restore;
    wire [6:0] item_ev_code;
    wire [7:0] item_ev_arg0, item_ev_arg1;

    item_unit u_item (
        .slot          (pouch_cursor),
        .hero_id       (hero_id),
        .is_hard_mode  (is_hard_mode),
        .hp            (hero_hp),
        .max_hp        (hero_max_hp),
        .tox           (hero_tox),
        .max_tox       (hero_max_tox),
        .cnt_totem     (cnt_totem),
        .cnt_poppy     (cnt_poppy),
        .cnt_herb      (cnt_herb),
        .cnt_bread     (cnt_bread),
        .cnt_meat      (cnt_meat),
        .cnt_vial      (cnt_vial),
        .cnt_key       (keys),
        .consume_en    (item_consume_en),
        .consume_type  (item_consume_type),
        .turn_used     (item_turn_used),
        .hp_we         (item_hp_we),
        .new_hp        (item_new_hp),
        .tox_we        (item_tox_we),
        .new_tox       (item_new_tox),
        .mind_add_en   (item_mind_add_en),
        .mind_add_val  (item_mind_add_val),
        .hunger_sub_en (item_hunger_sub_en),
        .hunger_sub_val(item_hunger_sub_val),
        .clear_bleed   (item_clear_bleed),
        .clear_poison  (item_clear_poison),
        .set_ale_3     (item_set_ale3),
        .totem_restore (item_totem_restore),
        .close_pouch   (item_close_pouch),
        .event_code    (item_ev_code),
        .event_arg0    (item_ev_arg0),
        .event_arg1    (item_ev_arg1)
    );

    // --- Loot Unit ---
    wire [6:0] loot_unit_flags;
    wire [1:0] loot_key_gain, loot_bread_gain, loot_poppy_gain, loot_meat_gain, loot_vial_gain;
    wire [3:0] kills_after_win = (kills < 4'd15) ? (kills + 4'd1) : 4'd15;

    loot_unit u_loot (
        .drops_key  (enemy_drops_key),
        .elite      (enemy_elite),
        .id         (enemy_id),
        .keys       (keys),
        .kills      (kills_after_win),
        .rand_pct   (rng_rand_pct),
        .loot_flags (loot_unit_flags),
        .key_gain   (loot_key_gain),
        .bread_gain (loot_bread_gain),
        .poppy_gain (loot_poppy_gain),
        .meat_gain  (loot_meat_gain),
        .vial_gain  (loot_vial_gain)
    );

    wire [2:0] keys_sum_loot   = {1'b0, keys} + {1'b0, loot_key_gain};
    wire [1:0] keys_after_loot = (keys_sum_loot > 3'd3) ? 2'd3 : keys_sum_loot[1:0];

    // --- Battle FSM ---
    wire [4:0] b_state;
    wire       fsm_waiting_key;
    wire [1:0] fsm_cmenu_mode;
    wire [2:0] fsm_menu_cursor;
    wire [3:0] fsm_combat_turn;
    wire       fsm_coin_prompt, fsm_coin_cursor, fsm_coin_result_valid, fsm_coin_heads_won;
    wire [6:0] fsm_loot_flags;
    wire       fsm_pouch_open_en;
    wire       fsm_hero_guard_set_en, fsm_upkeep_en, fsm_girl_dodge_clear_en;
    wire       fsm_coin_fail_apply_en, fsm_strike_apply_en, fsm_bleed_set_en;
    wire       fsm_turn_end_en, fsm_totem_revive_en, fsm_loot_apply_en;
    wire       fsm_exit_to_map, fsm_exit_to_game_over, fsm_exit_to_quit;
    wire       fsm_ev_valid;
    wire [6:0] fsm_ev_code;
    wire [7:0] fsm_ev_arg0, fsm_ev_arg1;

    reg        fsm_enter_battle;
    reg        pouch_done_used, pouch_done_cancel;

    // EV_SKILL arg1 (§4.1.3): damage, except Steal (0 bag full, 1 Poppy, 2 Bread)
    // and Moon Howl (1 = enemy now crawling)
    wire [7:0] steal_ev_arg = !skill_item_gain_en                   ? 8'd0 :
                              (skill_item_gain_type == `ITEM_POPPY) ? 8'd1 : 8'd2;
    wire [7:0] skill_ev_arg1_mux = (hero_id == 4'd1 && fsm_skill_idx == 2'd2) ? steal_ev_arg :
                                   (hero_id == 4'd6 && fsm_skill_idx == 2'd1) ? {7'd0, skill_set_crawl} :
                                   skill_enemy_dmg;

    battle_fsm u_battle_fsm (
        .clk                 (clk),
        .rst_n               (rst_n),
        .active              (game_state == `GS_BATTLE),
        .enter_battle        (fsm_enter_battle),
        // Loot is written one item per clock: a key taken before the last write
        // would leave GS_BATTLE with the write pending and ready low forever.
        .key_valid           (key_valid && !loot_commit_busy),
        .key_cmd             (key_cmd),
        .key_num             (key_num),
        .pouch_done_used     (pouch_done_used),
        .pouch_done_cancel   (pouch_done_cancel),
        .hero_id             (hero_id),
        .hero_hp             (hero_hp),
        .hero_dodge          (hero_dodge),
        .stance              (stance),
        .stance_evasion      (stance_evasion_pct),
        .stance_flee_pct     (stance_flee_pct),
        .hero_guard          (hero_guard),
        .hero_bleed          (hero_bleed),
        .hero_poison         (hero_poison),
        .scent_active        (hstatus_scent != 3'd0),
        .girl_dodge          (hstatus_girl_dodge),
        .totem_cnt           (cnt_totem),
        .keys_after_loot     (keys_after_loot),
        .enemy_id            (enemy_id),
        .enemy_hp            (enemy_hp),
        .enemy_head          (limb_head),
        .enemy_arm_r         (limb_arm_r),
        .enemy_arm_l         (limb_arm_l),
        .enemy_legs          (limb_legs),
        .enemy_crawling      (enemy_crawling),
        .enemy_disarmed      (enemy_disarmed),
        .enemy_l_arm_broken  (enemy_l_arm_broken),
        .rng_valid           (rng_valid),
        .rand_bit_50         (rng_rand_bit_50),
        .rand_pct            (rng_rand_pct),
        .skill_ok            (skill_ok),
        .skill_needs_rng     (skill_needs_rng),
        .skill_escape        (skill_escape),
        .skill_ev_arg1       (skill_ev_arg1_mux),
        .player_dmg          (combat_player_dmg),
        .enemy_dmg           (combat_enemy_dmg),
        .flee_penalty        (combat_flee_penalty),
        .loot_flags_in       (loot_unit_flags),
        .b_state             (b_state),
        .waiting_key         (fsm_waiting_key),
        .cmenu_mode          (fsm_cmenu_mode),
        .menu_cursor         (fsm_menu_cursor),
        .combat_turn         (fsm_combat_turn),
        .target_limb         (fsm_target_limb),
        .skill_idx           (fsm_skill_idx),
        .coin_prompt         (fsm_coin_prompt),
        .coin_cursor         (fsm_coin_cursor),
        .coin_result_valid   (fsm_coin_result_valid),
        .coin_heads_won      (fsm_coin_heads_won),
        .loot_flags_out      (fsm_loot_flags),
        .alu_is_lethal       (fsm_alu_is_lethal),
        .alu_guarding        (fsm_alu_guarding),
        .alu_item_or_flee    (fsm_alu_item_or_flee),
        .alu_flee_failed     (fsm_alu_flee_failed),
        .rng_req             (fsm_rng_req),
        .pouch_open_en       (fsm_pouch_open_en),
        .stance_next_en      (fsm_stance_next_en),
        .hero_guard_set_en   (fsm_hero_guard_set_en),
        .enemy_hit_en        (fsm_enemy_hit_en),
        .skill_apply_en      (fsm_skill_apply_en),
        .upkeep_en           (fsm_upkeep_en),
        .girl_dodge_clear_en (fsm_girl_dodge_clear_en),
        .enemy_coin_parry_en (fsm_enemy_coin_parry_en),
        .coin_fail_apply_en  (fsm_coin_fail_apply_en),
        .strike_apply_en     (fsm_strike_apply_en),
        .bleed_set_en        (fsm_bleed_set_en),
        .turn_end_en         (fsm_turn_end_en),
        .totem_revive_en     (fsm_totem_revive_en),
        .loot_apply_en       (fsm_loot_apply_en),
        .exit_to_map         (fsm_exit_to_map),
        .exit_to_game_over   (fsm_exit_to_game_over),
        .exit_to_quit        (fsm_exit_to_quit),
        .ev_valid            (fsm_ev_valid),
        .ev_code             (fsm_ev_code),
        .ev_arg0             (fsm_ev_arg0),
        .ev_arg1             (fsm_ev_arg1)
    );

    // ========================================================================
    // 3. SHARED POUCH COMBINATIONAL DECODING & DATAPATH ARBITRATION
    // ========================================================================
    wire pouch_active = (game_state == `GS_POUCH) ||
                        ((game_state == `GS_BATTLE) && (b_state == `B_POUCH));

    wire pouch_confirm     = pouch_active && key_valid && (key_cmd == `KEY_CONFIRM);
    wire pouch_confirm_use = pouch_confirm && item_turn_used;

    wire pouch_close_req = pouch_active && key_valid &&
                           ((key_cmd == `KEY_POUCH) || (key_cmd == `KEY_BACK) ||
                            (key_cmd == `KEY_QUIT)  ||
                            ((key_cmd == `KEY_CONFIRM) && item_close_pouch));

    // Helper for upkeep bleed/poison drain
    wire [7:0] upkeep_drain = (hero_bleed ? 8'd4 : 8'd0) + (hero_poison ? 8'd5 : 8'd0);
    wire [7:0] upkeep_hp_next = (hero_hp > upkeep_drain) ? (hero_hp - upkeep_drain) : 8'd0;

    // Mind upkeep (§3.12 step 1): Enki +5 FIRST, then Terror aura -12. Each step
    // clamps, so the order matters near 0 and near max Mind. sanity_meter_unit
    // applies sub before add, so the final value is written as (sub all, add new).
    wire       upkeep_enki   = (hero_id == 4'd3);
    wire       upkeep_terror = (enemy_arch == `ARCHETYPE_TERROR) && (hero_id != 4'd7) && (hero_id != 4'd8);
    wire [8:0] upkeep_mind_sum  = {1'b0, hero_mind} + (upkeep_enki ? 9'd5 : 9'd0);
    wire [7:0] upkeep_mind_add  = (upkeep_mind_sum > {1'b0, hero_max_mind}) ? hero_max_mind : upkeep_mind_sum[7:0];
    wire [7:0] upkeep_mind_next = !upkeep_terror ? upkeep_mind_add :
                                  (upkeep_mind_add > 8'd12) ? (upkeep_mind_add - 8'd12) : 8'd0;

    // Helper for enemy strike / coin fail
    wire [7:0] strike_hp_next = (hero_hp > combat_enemy_dmg) ? (hero_hp - combat_enemy_dmg) : 8'd0;

    // Helper for turn-end regen
    wire [8:0] regen_hp_sum = {1'b0, hero_hp} + {1'b0, stance_regen_hp};
    wire [7:0] regen_hp_sat = (regen_hp_sum > {1'b0, hero_max_hp}) ? hero_max_hp : regen_hp_sum[7:0];

    // Keys after vault
    wire [1:0] keys_after_vault = (keys < 2'd3) ? (keys + 2'd1) : keys;

    // Combinational datapath control strobes (zero-cycle alignment with FSM edges)
    always @(*) begin
        inv_load_en             = 1'b0;
        inv_hp_we               = 1'b0;
        inv_hp_wdata            = 8'd0;
        inv_consume_en          = 1'b0;
        inv_consume_type        = `ITEM_NONE;
        inv_recv_en             = 1'b0;
        inv_recv_type           = `ITEM_NONE;
        inv_recv_amt            = 8'd0;

        san_load_en             = 1'b0;
        san_step_pulse          = 1'b0;
        san_mind_add_en         = 1'b0;
        san_mind_add_val        = 8'd0;
        san_mind_sub_en         = 1'b0;
        san_mind_sub_val        = 8'd0;
        san_hunger_add_en       = 1'b0;
        san_hunger_add_val      = 8'd0;
        san_hunger_sub_en       = 1'b0;
        san_hunger_sub_val      = 8'd0;

        hstatus_load_en         = 1'b0;
        hstatus_battle_reset_en = 1'b0;
        hstatus_totem_en        = 1'b0;
        hstatus_tox_add_en      = 1'b0;
        hstatus_tox_add_val     = 8'd0;
        hstatus_tox_sub_en      = 1'b0;
        hstatus_tox_sub_val     = 8'd0;
        hstatus_set_bleed       = 1'b0;
        hstatus_clear_bleed     = 1'b0;
        hstatus_clear_poison    = 1'b0;
        hstatus_set_guard       = 1'b0;
        hstatus_set_ale_en      = 1'b0;
        hstatus_set_ale_val     = 3'd0;
        hstatus_set_scent       = 1'b0;
        hstatus_set_girl_dodge  = 1'b0;
        hstatus_clear_girl_dodge= 1'b0;
        hstatus_set_half_debuff = 1'b0;
        hstatus_turn_end_en     = 1'b0;

        enemy_load_en           = 1'b0;
        fsm_enter_battle        = 1'b0;
        pouch_done_used         = 1'b0;
        pouch_done_cancel       = 1'b0;
        map_rng_req             = 1'b0;

        // 1. Hero Select Confirm
        if (game_state == `GS_HERO_SELECT && key_valid && key_cmd == `KEY_CONFIRM) begin
            inv_load_en     = 1'b1;
            san_load_en     = 1'b1;
            hstatus_load_en = 1'b1;
        end

        // 2. Map Sequencer
        if (game_state == `GS_MAP) begin
            case (m_state)
                M_LOOKUP: begin
                    if (!col_is_blocked && !col_is_gate) begin
                        if (col_dest_obstacle == `OBSTACLE_BARRICADE && !col_is_cleared) begin
                            // No HP/item writes
                        end else if (col_dest_obstacle == `OBSTACLE_SEAL && !col_is_cleared) begin
                            if (hero_id != 4'd3 && hero_id != 4'd8) begin
                                inv_hp_we    = 1'b1;
                                inv_hp_wdata = (hero_hp > 8'd10) ? (hero_hp - 8'd10) : 8'd1;
                            end
                        end else if (col_dest_obstacle == `OBSTACLE_CRAWLSPACE) begin
                            // No HP/item writes
                        end else if (col_is_chest && !col_is_cleared) begin
                            if (chest_is_vault) begin
                                if (keys < 2'd3) begin
                                    inv_recv_en   = 1'b1;
                                    inv_recv_type = `ITEM_KEY;
                                    inv_recv_amt  = 8'd1;
                                end
                                if (hero_id != 4'd1 && hero_id != 4'd5) begin
                                    if (hero_hp <= 8'd20) begin
                                        if (cnt_totem > 8'd0) begin
                                            inv_consume_en   = 1'b1;
                                            inv_consume_type = `ITEM_TOTEM;
                                            inv_hp_we        = 1'b1;
                                            inv_hp_wdata     = hero_max_hp;
                                            hstatus_totem_en = 1'b1;
                                        end else begin
                                            inv_hp_we    = 1'b1;
                                            inv_hp_wdata = 8'd0;
                                        end
                                    end else begin
                                        inv_hp_we    = 1'b1;
                                        inv_hp_wdata = hero_hp - 8'd20;
                                    end
                                end
                            end else begin
                                map_rng_req = 1'b1;
                            end
                        end else if (col_is_monster && !col_is_cleared) begin
                            if (!enc_is_boss)
                                map_rng_req = 1'b1;
                        end
                    end
                end

                M_STEP_APPLY: begin
                    san_step_pulse = 1'b1;
                end

                M_STEP_CHECK: begin
                    if (hero_id != 4'd8 && (starve_tick_latched || hero_hunger >= 8'd90) && step_count[2:0] == 3'd0) begin
                        if (hero_hp <= 8'd5) begin
                            if (cnt_totem > 8'd0) begin
                                inv_consume_en     = 1'b1;
                                inv_consume_type   = `ITEM_TOTEM;
                                inv_hp_we          = 1'b1;
                                inv_hp_wdata       = hero_max_hp;
                                hstatus_totem_en   = 1'b1;
                                san_hunger_sub_en  = 1'b1;
                                san_hunger_sub_val = 8'd100;
                            end else begin
                                inv_hp_we    = 1'b1;
                                inv_hp_wdata = 8'd0;
                            end
                        end else begin
                            inv_hp_we    = 1'b1;
                            inv_hp_wdata = hero_hp - 8'd5;
                        end
                    end
                end

                M_CHEST_WAIT1: begin
                    if (rng_valid && !chest_start_mimic)
                        map_rng_req = 1'b1;
                end

                M_CHEST_WAIT2: begin
                    if (rng_valid && chest_recv_en1) begin
                        inv_recv_en   = 1'b1;
                        inv_recv_type = chest_recv_type1;
                        inv_recv_amt  = chest_recv_amt1;
                    end
                end

                M_CHEST_GRANT2: begin
                    inv_recv_en   = 1'b1;
                    inv_recv_type = pending_chest_item2_type;
                    inv_recv_amt  = pending_chest_item2_amt;
                end

                M_ENC_INIT: begin
                    enemy_load_en           = 1'b1;
                    hstatus_battle_reset_en = 1'b1;
                    fsm_enter_battle        = 1'b1;
                    if (!pending_is_mimic) begin
                        san_mind_sub_en  = 1'b1;
                        san_mind_sub_val = is_hard_mode ? 8'd6 : 8'd2;
                    end
                end

                default: ;
            endcase
        end

        // 3. Shared Survival Pouch (GS_POUCH or B_POUCH)
        if (pouch_confirm_use) begin
            inv_consume_en      = item_consume_en;
            inv_consume_type    = item_consume_type;
            inv_hp_we           = item_hp_we;
            inv_hp_wdata        = item_new_hp;
            // Absolute Tox write: hero_status_unit subtracts first, then adds
            hstatus_tox_sub_en  = item_tox_we;
            hstatus_tox_sub_val = hero_tox;
            hstatus_tox_add_en  = item_tox_we;
            hstatus_tox_add_val = item_new_tox;
            hstatus_clear_bleed = item_clear_bleed;
            hstatus_clear_poison= item_clear_poison;
            hstatus_totem_en    = item_totem_restore;
            if (item_set_ale3) begin
                hstatus_set_ale_en  = 1'b1;
                hstatus_set_ale_val = 3'd3;
            end
            san_mind_add_en     = item_mind_add_en;
            san_mind_add_val    = item_mind_add_val;
            san_hunger_sub_en   = item_hunger_sub_en;
            san_hunger_sub_val  = item_hunger_sub_val;

            if (game_state == `GS_BATTLE)
                pouch_done_used = 1'b1;
        end else if (pouch_close_req) begin
            if (game_state == `GS_BATTLE)
                pouch_done_cancel = 1'b1;
        end

        // 4. Battle FSM Datapath Strobes
        if (game_state == `GS_BATTLE) begin
            if (fsm_hero_guard_set_en)
                hstatus_set_guard = 1'b1;

            if (fsm_skill_apply_en) begin
                san_mind_sub_en  = skill_mind_sub_en;
                san_mind_sub_val = skill_mind_sub_val;
                san_mind_add_en  = skill_mind_add_en;
                san_mind_add_val = skill_mind_add_val;
                san_hunger_add_en  = skill_hunger_add_en;
                san_hunger_add_val = skill_hunger_add_val;
                san_hunger_sub_en  = skill_hunger_sub_en;
                san_hunger_sub_val = skill_hunger_sub_val;

                inv_hp_we    = skill_hp_we;
                inv_hp_wdata = skill_hp_new;

                hstatus_tox_add_en      = skill_tox_add_en;
                hstatus_tox_add_val     = skill_tox_add_val;
                hstatus_set_guard       = skill_set_guard;
                hstatus_set_girl_dodge  = skill_set_girl_dodge;
                hstatus_set_half_debuff = skill_set_half_debuff;
                hstatus_set_scent       = skill_set_scent;
                hstatus_set_ale_en      = skill_set_ale_en;
                hstatus_set_ale_val     = skill_ale_val;
                if (skill_item_gain_en) begin
                    inv_recv_en   = 1'b1;
                    inv_recv_type = skill_item_gain_type;
                    inv_recv_amt  = 8'd1;
                end
            end

            if (fsm_upkeep_en) begin
                if (hero_id == 4'd7 && hero_tox > 8'd0) begin
                    hstatus_tox_sub_en  = 1'b1;
                    hstatus_tox_sub_val = 8'd10;
                end
                if (upkeep_enki || upkeep_terror) begin
                    san_mind_sub_en  = 1'b1;
                    san_mind_sub_val = hero_mind;
                    san_mind_add_en  = 1'b1;
                    san_mind_add_val = upkeep_mind_next;
                end
                if (hero_bleed || hero_poison) begin
                    inv_hp_we    = 1'b1;
                    inv_hp_wdata = upkeep_hp_next;
                end
            end

            if (fsm_girl_dodge_clear_en)
                hstatus_clear_girl_dodge = 1'b1;

            if (fsm_coin_fail_apply_en) begin
                san_mind_sub_en  = 1'b1;
                san_mind_sub_val = 8'd20;
                inv_hp_we        = 1'b1;
                inv_hp_wdata     = strike_hp_next;
                if (hero_id != 4'd8)
                    hstatus_set_bleed = 1'b1;
            end

            if (fsm_strike_apply_en) begin
                inv_hp_we    = 1'b1;
                inv_hp_wdata = strike_hp_next;
            end

            if (fsm_bleed_set_en)
                hstatus_set_bleed = 1'b1;

            if (fsm_turn_end_en) begin
                hstatus_turn_end_en = 1'b1;
                if (stance_regen_hp > 8'd0 && hero_hp > 8'd0) begin
                    inv_hp_we    = 1'b1;
                    inv_hp_wdata = regen_hp_sat;
                end
            end

            if (fsm_totem_revive_en) begin
                inv_consume_en   = 1'b1;
                inv_consume_type = `ITEM_TOTEM;
                inv_hp_we        = 1'b1;
                inv_hp_wdata     = hero_max_hp;
                hstatus_totem_en = 1'b1;
            end

            if (fsm_loot_apply_en) begin
                if (loot_key_gain != 2'd0) begin
                    inv_recv_en   = 1'b1;
                    inv_recv_type = `ITEM_KEY;
                    inv_recv_amt  = {6'd0, loot_key_gain};
                end
            end else if (loot_commit_busy) begin
                inv_recv_en = 1'b1;
                if (lc_meat != 2'd0) begin
                    inv_recv_type = `ITEM_MEAT;
                    inv_recv_amt  = {6'd0, lc_meat};
                end else if (lc_vial != 2'd0) begin
                    inv_recv_type = `ITEM_VIAL;
                    inv_recv_amt  = {6'd0, lc_vial};
                end else if (lc_bread != 2'd0) begin
                    inv_recv_type = `ITEM_BREAD;
                    inv_recv_amt  = {6'd0, lc_bread};
                end else begin
                    inv_recv_type = `ITEM_POPPY;
                    inv_recv_amt  = {6'd0, lc_poppy};
                end
            end
        end
    end

    // ========================================================================
    // 4. TOP-LEVEL OUTPUT MUXES & READY SIGNAL
    // ========================================================================
    always @(*) begin
        // 0 main, 1 limb, 2 skill (§4.1.1), 3 = pouch open in battle: the UI has
        // no other port that tells B_POUCH apart from the main menu.
        cmenu_mode        = (b_state == `B_POUCH) ? 2'd3 : fsm_cmenu_mode;
        coin_prompt       = fsm_coin_prompt;
        coin_cursor       = fsm_coin_cursor;
        coin_result_valid = fsm_coin_result_valid;
        coin_heads_won    = fsm_coin_heads_won;
        combat_turn       = fsm_combat_turn;

        case (game_state)
            `GS_TITLE:      menu_cursor = {2'b00, title_cursor};
            `GS_DIFFICULTY: menu_cursor = {2'b00, diff_cursor};
            `GS_POUCH:      menu_cursor = pouch_cursor;
            `GS_BATTLE:     menu_cursor = (b_state == `B_POUCH) ? pouch_cursor : fsm_menu_cursor;
            default:        menu_cursor = 3'd0;
        endcase
    end

    assign is_victory   = (game_state == `GS_VICTORY);
    assign is_game_over = (game_state == `GS_GAME_OVER);

    wire write_pending = inv_load_en || inv_hp_we || inv_consume_en || inv_recv_en ||
                         san_load_en || san_step_pulse || san_mind_add_en || san_mind_sub_en ||
                         san_hunger_add_en || san_hunger_sub_en ||
                         hstatus_load_en || hstatus_battle_reset_en || hstatus_totem_en ||
                         enemy_load_en || fsm_enter_battle || loot_commit_busy;

    assign ready = !rng_busy && !top_rng_req && !rng_valid &&
                   (m_state == M_IDLE) &&
                   ((game_state != `GS_BATTLE) || fsm_waiting_key) &&
                   !write_pending;

    // ========================================================================
    // 5. SEQUENTIAL GAME FSM, MAP SEQUENCER, AND EVENT LATCHING
    // ========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            game_state               <= `GS_TITLE;
            m_state                  <= M_IDLE;
            move_dir                 <= 2'd0;
            starve_tick_latched      <= 1'b0;
            title_cursor             <= 1'b0;
            diff_cursor              <= 1'b0;
            pouch_cursor             <= 3'd0;
            sel_hero_id              <= 4'd1;
            is_hard_mode             <= 1'b0;

            pos_x                    <= 6'd2;
            pos_y                    <= 5'd2;
            step_count               <= 10'd0;
            kills                    <= 4'd0;
            chests_looted            <= 3'd0;
            cleared_mask             <= 720'd0;
            encountered_mask         <= 37'd0;
            mimic_met                <= 1'b0;

            pending_enc_id           <= 6'd1;
            pending_enc_elite        <= 1'b0;
            pending_enc_drops_key    <= 1'b0;
            pending_is_mimic         <= 1'b0;
            pending_chest_item2_type <= `ITEM_NONE;
            pending_chest_item2_amt  <= 8'd0;

            lc_meat                  <= 2'd0;
            lc_vial                  <= 2'd0;
            lc_bread                 <= 2'd0;
            lc_poppy                 <= 2'd0;

            event_code               <= `EV_NONE;
            event_arg0               <= 8'd0;
            event_arg1               <= 8'd0;
            loot_flags               <= 7'd0;
            killer_id                <= 6'd0;
        end else begin
            // 1. Pouch cursor & events (shared across GS_POUCH and B_POUCH)
            if (fsm_pouch_open_en) begin
                pouch_cursor <= 3'd0;
            end else if (pouch_active && key_valid) begin
                case (key_cmd)
                    `KEY_UP:   pouch_cursor <= (pouch_cursor == 3'd0) ? 3'd7 : (pouch_cursor - 3'd1);
                    `KEY_DOWN: pouch_cursor <= (pouch_cursor == 3'd7) ? 3'd0 : (pouch_cursor + 3'd1);
                    `KEY_NUM: begin
                        if (key_num >= 4'd1 && key_num <= 4'd8)
                            pouch_cursor <= key_num[2:0] - 3'd1;
                    end
                    default: ;
                endcase

                if (pouch_confirm && !item_close_pouch) begin
                    event_code <= item_ev_code;
                    event_arg0 <= item_ev_arg0;
                    event_arg1 <= item_ev_arg1;
                end else if (pouch_close_req && game_state == `GS_POUCH) begin
                    game_state <= `GS_MAP;
                    event_code <= `EV_POUCH_RETURN;
                    event_arg0 <= 8'd0;
                    event_arg1 <= 8'd0;
                end
            end

            // 2. Top-level state machine
            case (game_state)
                `GS_TITLE: begin
                    if (key_valid) begin
                        case (key_cmd)
                            `KEY_UP, `KEY_DOWN: title_cursor <= ~title_cursor;
                            `KEY_NUM: begin
                                if (key_num == 4'd1) begin
                                    title_cursor <= 1'b0;
                                    game_state   <= `GS_DIFFICULTY;
                                end else if (key_num == 4'd2 || key_num == 4'd0) begin
                                    title_cursor <= 1'b1;
                                    game_state   <= `GS_QUIT;
                                end
                            end
                            `KEY_QUIT: begin
                                title_cursor <= 1'b1;
                                game_state   <= `GS_QUIT;
                            end
                            `KEY_CONFIRM: begin
                                if (title_cursor == 1'b0)
                                    game_state <= `GS_DIFFICULTY;
                                else
                                    game_state <= `GS_QUIT;
                            end
                            default: ;
                        endcase
                    end
                end

                `GS_DIFFICULTY: begin
                    if (key_valid) begin
                        case (key_cmd)
                            `KEY_UP, `KEY_DOWN: diff_cursor <= ~diff_cursor;
                            `KEY_NUM: begin
                                if (key_num == 4'd1) begin
                                    diff_cursor  <= 1'b0;
                                    is_hard_mode <= 1'b0;
                                    game_state   <= `GS_HERO_SELECT;
                                end else if (key_num == 4'd2) begin
                                    diff_cursor  <= 1'b1;
                                    is_hard_mode <= 1'b1;
                                    game_state   <= `GS_HERO_SELECT;
                                end
                            end
                            `KEY_HARD: begin
                                diff_cursor  <= 1'b1;
                                is_hard_mode <= 1'b1;
                                game_state   <= `GS_HERO_SELECT;
                            end
                            `KEY_CONFIRM: begin
                                is_hard_mode <= diff_cursor;
                                game_state   <= `GS_HERO_SELECT;
                            end
                            `KEY_BACK: game_state <= `GS_TITLE;
                            `KEY_QUIT: game_state <= `GS_QUIT;
                            default: ;
                        endcase
                    end
                end

                `GS_HERO_SELECT: begin
                    if (key_valid) begin
                        case (key_cmd)
                            `KEY_UP:   sel_hero_id <= (sel_hero_id == 4'd1) ? 4'd8 : (sel_hero_id - 4'd1);
                            `KEY_DOWN: sel_hero_id <= (sel_hero_id == 4'd8) ? 4'd1 : (sel_hero_id + 4'd1);
                            `KEY_NUM: begin
                                if (key_num >= 4'd1 && key_num <= 4'd8)
                                    sel_hero_id <= key_num;
                            end
                            `KEY_BACK: game_state <= `GS_DIFFICULTY;
                            `KEY_QUIT: game_state <= `GS_QUIT;
                            `KEY_CONFIRM: begin
                                pos_x            <= 6'd2;
                                pos_y            <= 5'd2;
                                step_count       <= 10'd0;
                                kills            <= 4'd0;
                                chests_looted    <= 3'd0;
                                cleared_mask     <= 720'd0;
                                encountered_mask <= 37'd0;
                                mimic_met        <= 1'b0;
                                event_code       <= `EV_MAP_ENTER;
                                event_arg0       <= 8'd0;
                                event_arg1       <= 8'd0;
                                game_state       <= `GS_MAP;
                            end
                            default: ;
                        endcase
                    end
                end

                `GS_MAP: begin
                    case (m_state)
                        M_IDLE: begin
                            if (key_valid) begin
                                case (key_cmd)
                                    `KEY_QUIT:  game_state <= `GS_QUIT;
                                    `KEY_GUIDE: game_state <= `GS_GUIDE;
                                    `KEY_POUCH: begin
                                        pouch_cursor <= 3'd0;
                                        game_state   <= `GS_POUCH;
                                    end
                                    `KEY_UP:    begin move_dir <= 2'd0; m_state <= M_LOOKUP; end
                                    `KEY_DOWN:  begin move_dir <= 2'd1; m_state <= M_LOOKUP; end
                                    `KEY_LEFT:  begin move_dir <= 2'd2; m_state <= M_LOOKUP; end
                                    `KEY_RIGHT: begin move_dir <= 2'd3; m_state <= M_LOOKUP; end
                                    default: begin
                                        event_code <= `EV_HELP;
                                        event_arg0 <= 8'd0;
                                        event_arg1 <= 8'd0;
                                    end
                                endcase
                            end
                        end

                        M_LOOKUP: begin
                            if (col_is_blocked) begin
                                event_code <= `EV_WALL;
                                event_arg0 <= 8'd0;
                                event_arg1 <= 8'd0;
                                m_state    <= M_IDLE;
                            end else if (col_is_gate) begin
                                if (keys >= 2'd3) begin
                                    pos_x      <= col_next_x;
                                    pos_y      <= col_next_y;
                                    game_state <= `GS_VICTORY;
                                end else begin
                                    event_code <= `EV_GATE_LOCKED;
                                    event_arg0 <= {6'd0, keys};
                                    event_arg1 <= 8'd0;
                                end
                                m_state <= M_IDLE;
                            end else if (col_dest_obstacle == `OBSTACLE_BARRICADE && !col_is_cleared) begin
                                cleared_mask[col_idx] <= 1'b1;
                                pos_x      <= col_next_x;
                                pos_y      <= col_next_y;
                                step_count <= step_count + 10'd1;
                                event_code <= `EV_BARRICADE;
                                event_arg0 <= 8'd0;
                                event_arg1 <= 8'd0;
                                m_state    <= M_IDLE;
                            end else if (col_dest_obstacle == `OBSTACLE_SEAL && !col_is_cleared) begin
                                cleared_mask[col_idx] <= 1'b1;
                                pos_x      <= col_next_x;
                                pos_y      <= col_next_y;
                                step_count <= step_count + 10'd1;
                                event_code <= (hero_id == 4'd3 || hero_id == 4'd8) ? `EV_SEAL_DISPEL : `EV_SEAL_BURN;
                                event_arg0 <= 8'd0;
                                event_arg1 <= 8'd0;
                                m_state    <= M_IDLE;
                            end else if (col_dest_obstacle == `OBSTACLE_CRAWLSPACE) begin
                                pos_x      <= col_next_x;
                                pos_y      <= col_next_y;
                                step_count <= step_count + 10'd1;
                                event_code <= (hero_id == 4'd6 || hero_id == 4'd7) ? `EV_CREVICE_SLIP : `EV_CREVICE_WEDGE;
                                event_arg0 <= 8'd0;
                                event_arg1 <= 8'd0;
                                m_state    <= M_IDLE;
                            end else if (col_is_chest && !col_is_cleared) begin
                                pos_x                 <= col_next_x;
                                pos_y                 <= col_next_y;
                                step_count            <= step_count + 10'd1;
                                chests_looted         <= chests_looted + 3'd1;
                                cleared_mask[col_idx] <= 1'b1;
                                if (chest_is_vault) begin
                                    if (hero_id == 4'd1 || hero_id == 4'd5) begin
                                        event_code <= `EV_VAULT_DISARM;
                                        event_arg0 <= {6'd0, keys_after_vault};
                                        event_arg1 <= 8'd0;
                                    end else if (hero_hp <= 8'd20) begin
                                        if (cnt_totem > 8'd0) begin
                                            event_code <= `EV_TOTEM_TRAP;
                                            event_arg0 <= {6'd0, keys_after_vault};
                                            event_arg1 <= 8'd0;
                                        end else begin
                                            killer_id  <= `KILLER_TRAP;
                                            game_state <= `GS_GAME_OVER;
                                        end
                                    end else begin
                                        event_code <= `EV_TRAP_HIT;
                                        event_arg0 <= {6'd0, keys_after_vault};
                                        event_arg1 <= 8'd0;
                                    end
                                    m_state <= M_IDLE;
                                end else begin
                                    m_state <= M_CHEST_WAIT1;
                                end
                            end else if (col_is_monster && !col_is_cleared) begin
                                pos_x      <= col_next_x;
                                pos_y      <= col_next_y;
                                step_count <= step_count + 10'd1;
                                if (enc_is_boss) begin
                                    pending_enc_id        <= enc_id;
                                    pending_enc_elite     <= 1'b1;
                                    pending_enc_drops_key <= enc_drops_key;
                                    pending_is_mimic      <= 1'b0;
                                    m_state               <= M_ENC_INIT;
                                end else begin
                                    m_state <= M_ENC_WAIT;
                                end
                            end else begin
                                pos_x      <= col_next_x;
                                pos_y      <= col_next_y;
                                step_count <= step_count + 10'd1;
                                m_state    <= M_STEP_APPLY;
                            end
                        end

                        M_STEP_APPLY: begin
                            starve_tick_latched <= san_starve_tick;
                            m_state             <= M_STEP_CHECK;
                        end

                        M_STEP_CHECK: begin
                            if (hero_id == 4'd8) begin
                                event_code <= `EV_NASHRAH_FLOAT;
                                event_arg0 <= 8'd0;
                                event_arg1 <= 8'd0;
                            end else if ((starve_tick_latched || hero_hunger >= 8'd90) && step_count[2:0] == 3'd0) begin
                                if (hero_hp <= 8'd5) begin
                                    if (cnt_totem > 8'd0) begin
                                        event_code <= `EV_TOTEM_STARVE;
                                        event_arg0 <= 8'd0;
                                        event_arg1 <= 8'd0;
                                    end else begin
                                        killer_id  <= `KILLER_STARVATION;
                                        game_state <= `GS_GAME_OVER;
                                    end
                                end else begin
                                    event_code <= `EV_STARVE;
                                    event_arg0 <= 8'd0;
                                    event_arg1 <= 8'd0;
                                end
                            end else begin
                                event_code <= `EV_EXPLORE;
                                event_arg0 <= 8'd0;
                                event_arg1 <= 8'd0;
                            end
                            m_state <= M_IDLE;
                        end

                        M_CHEST_WAIT1: begin
                            if (rng_valid) begin
                                if (chest_start_mimic) begin
                                    mimic_met             <= 1'b1;
                                    pending_enc_id        <= 6'd23;
                                    pending_enc_elite     <= 1'b0;
                                    pending_enc_drops_key <= 1'b0;
                                    pending_is_mimic      <= 1'b1;
                                    m_state               <= M_ENC_INIT;
                                end else begin
                                    m_state <= M_CHEST_WAIT2;
                                end
                            end
                        end

                        M_CHEST_WAIT2: begin
                            if (rng_valid) begin
                                loot_flags <= {3'b000, chest_loot_flags};
                                event_code <= `EV_CHEST_LOOT;
                                event_arg0 <= {2'b00, pos_x};
                                event_arg1 <= {3'b000, pos_y};
                                if (chest_recv_en2) begin
                                    pending_chest_item2_type <= chest_recv_type2;
                                    pending_chest_item2_amt  <= chest_recv_amt2;
                                    m_state                  <= M_CHEST_GRANT2;
                                end else begin
                                    game_state <= `GS_CHEST_SCREEN;
                                    m_state    <= M_IDLE;
                                end
                            end
                        end

                        M_CHEST_GRANT2: begin
                            game_state <= `GS_CHEST_SCREEN;
                            m_state    <= M_IDLE;
                        end

                        M_ENC_WAIT: begin
                            if (rng_valid) begin
                                pending_enc_id        <= enc_id;
                                pending_enc_elite     <= enc_elite_roll;
                                pending_enc_drops_key <= enc_drops_key;
                                pending_is_mimic      <= 1'b0;
                                m_state               <= M_ENC_INIT;
                            end
                        end

                        M_ENC_INIT: begin
                            encountered_mask[pending_enc_id] <= 1'b1;
                            event_code <= pending_is_mimic ? `EV_MIMIC : `EV_BATTLE_START;
                            event_arg0 <= pending_is_mimic ? 8'd0 : {2'b00, pending_enc_id};
                            event_arg1 <= 8'd0;
                            game_state <= `GS_BATTLE;
                            m_state    <= M_IDLE;
                        end

                        default: m_state <= M_IDLE;
                    endcase
                end

                `GS_POUCH: begin
                    // Handled by shared pouch logic above
                end

                `GS_GUIDE: begin
                    if (key_valid) begin
                        game_state <= `GS_MAP;
                        event_code <= `EV_GUIDE_RETURN;
                        event_arg0 <= 8'd0;
                        event_arg1 <= 8'd0;
                    end
                end

                `GS_CHEST_SCREEN: begin
                    if (key_valid)
                        game_state <= `GS_MAP;
                end

                `GS_BATTLE: begin
                    if (fsm_ev_valid) begin
                        event_code <= fsm_ev_code;
                        event_arg0 <= fsm_ev_arg0;
                        event_arg1 <= fsm_ev_arg1;
                    end

                    if (fsm_loot_apply_en) begin
                        kills                      <= kills_after_win;
                        cleared_mask[cur_tile_idx] <= 1'b1;
                        // Capture combinational loot_unit_flags on the B_LOOT_ROLL edge;
                        // fsm_loot_flags is registered in battle_fsm and still 0 on this cycle.
                        loot_flags                 <= loot_unit_flags;
                        lc_meat                    <= loot_meat_gain;
                        lc_vial                    <= loot_vial_gain;
                        lc_bread                   <= loot_bread_gain;
                        lc_poppy                   <= loot_poppy_gain;
                    end else if (loot_commit_busy) begin
                        if (lc_meat != 2'd0)       lc_meat  <= 2'd0;
                        else if (lc_vial != 2'd0)  lc_vial  <= 2'd0;
                        else if (lc_bread != 2'd0) lc_bread <= 2'd0;
                        else                       lc_poppy <= 2'd0;
                    end

                    if (fsm_exit_to_quit) begin
                        game_state <= `GS_QUIT;
                    end else if (fsm_exit_to_game_over) begin
                        killer_id  <= enemy_id;
                        game_state <= `GS_GAME_OVER;
                    end else if (fsm_exit_to_map) begin
                        game_state <= `GS_MAP;
                    end
                end

                `GS_VICTORY, `GS_GAME_OVER: begin
                    if (key_valid)
                        game_state <= `GS_QUIT;
                end

                `GS_QUIT: begin
                    game_state <= `GS_QUIT;
                end

                default: game_state <= `GS_TITLE;
            endcase
        end
    end

endmodule
