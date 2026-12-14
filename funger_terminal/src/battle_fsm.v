// ============================================================================
// Funger Hardware Engine: Solo Combat Sequencer FSM (battle_fsm.v)
// Control-only state machine for turn-based solo combat (§4.2):
//   - Manages B_MENU .. B_END_FLED transitions and key handling
//   - Drives RNG roll requests and datapath write-enable strobes
//   - Emits event cues for battle_top to latch
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module battle_fsm (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        active,            // 1 when game_state == GS_BATTLE
    input  wire        enter_battle,      // 1-cycle pulse on encounter init

    // Key input (valid when active)
    input  wire        key_valid,
    input  wire [3:0]  key_cmd,
    input  wire [3:0]  key_num,

    // Pouch integration (shared with map pouch in battle_top)
    input  wire        pouch_done_used,   // 1-cycle pulse when pouch item used
    input  wire        pouch_done_cancel, // 1-cycle pulse when pouch closed unused

    // Hero / Stance / Status state
    input  wire [3:0]  hero_id,
    input  wire [7:0]  hero_hp,
    input  wire [6:0]  hero_dodge,
    input  wire [1:0]  stance,
    input  wire [6:0]  stance_evasion,
    input  wire [6:0]  stance_flee_pct,
    input  wire        hero_guard,
    input  wire        hero_bleed,
    input  wire        hero_poison,
    input  wire        scent_active,
    input  wire        girl_dodge,
    input  wire [7:0]  totem_cnt,
    input  wire [1:0]  keys_after_loot,

    // Enemy state
    input  wire [5:0]  enemy_id,
    input  wire [7:0]  enemy_hp,
    input  wire [7:0]  enemy_head,
    input  wire [7:0]  enemy_arm_r,
    input  wire [7:0]  enemy_arm_l,
    input  wire [7:0]  enemy_legs,
    input  wire        enemy_crawling,
    input  wire        enemy_disarmed,
    input  wire        enemy_l_arm_broken,

    // RNG interface
    input  wire        rng_valid,
    input  wire        rand_bit_50,
    input  wire [6:0]  rand_pct,

    // Combinational unit results
    input  wire        skill_ok,
    input  wire        skill_needs_rng,
    input  wire        skill_escape,
    input  wire [7:0]  skill_ev_arg1,
    input  wire [7:0]  player_dmg,
    input  wire [7:0]  enemy_dmg,
    input  wire [7:0]  flee_penalty,
    input  wire [6:0]  loot_flags_in,

    // Exposed UI / Combat state
    output reg  [4:0]  b_state,
    output wire        waiting_key,
    output reg  [1:0]  cmenu_mode,
    output reg  [2:0]  menu_cursor,
    output reg  [3:0]  combat_turn,
    output reg  [2:0]  target_limb,
    output wire [1:0]  skill_idx,
    output reg         coin_prompt,
    output reg         coin_cursor,
    output reg         coin_result_valid,
    output reg         coin_heads_won,
    output reg  [6:0]  loot_flags_out,

    // ALU mode controls
    output wire        alu_is_lethal,
    output wire        alu_guarding,
    output wire        alu_item_or_flee,
    output wire        alu_flee_failed,

    // Control strobes (1-cycle pulses)
    output reg         rng_req,
    output reg         pouch_open_en,
    output reg         stance_next_en,
    output reg         hero_guard_set_en,
    output reg         enemy_hit_en,
    output reg         skill_apply_en,
    output reg         upkeep_en,
    output reg         girl_dodge_clear_en,
    output reg         enemy_coin_parry_en,
    output reg         coin_fail_apply_en,
    output reg         strike_apply_en,
    output reg         bleed_set_en,
    output reg         turn_end_en,
    output reg         totem_revive_en,
    output reg         loot_apply_en,

    // Exit cues to battle_top
    output reg         exit_to_map,
    output reg         exit_to_game_over,
    output reg         exit_to_quit,

    // Event cues to battle_top
    output reg         ev_valid,
    output reg  [6:0]  ev_code,
    output reg  [7:0]  ev_arg0,
    output reg  [7:0]  ev_arg1
);

    reg        turn_used;
    reg        act_item_or_flee;
    reg        act_flee_failed;
    reg [7:0]  strike_dmg_latched;
    reg [1:0]  latched_skill_idx;

    reg [4:0]  next_b_state;
    reg        next_rng_req;

    assign skill_idx = (b_state == `B_MENU && cmenu_mode == 2'd2) ? menu_cursor[1:0] : latched_skill_idx;

    // Next-stance helper for Z key event
    wire [1:0] next_stance_val = (stance == `STANCE_AGILE) ? `STANCE_BALANCED : (stance + 2'd1);

    // Limb cursor -> LIMB_* mapping
    wire [2:0] cursor_to_limb = (menu_cursor == 3'd0) ? `LIMB_HEAD  :
                                (menu_cursor == 3'd1) ? `LIMB_TORSO :
                                (menu_cursor == 3'd2) ? `LIMB_ARM_R :
                                (menu_cursor == 3'd3) ? `LIMB_ARM_L : `LIMB_LEGS;

    // Limb hit probability check in B_HIT_APPLY
    reg        hit_landed;
    always @(*) begin
        case (target_limb)
            `LIMB_HEAD:  hit_landed = enemy_crawling || (rand_pct < 7'd25);
            `LIMB_TORSO: hit_landed = (rand_pct < 7'd95);
            `LIMB_ARM_R: hit_landed = (rand_pct < 7'd80);
            `LIMB_ARM_L: hit_landed = (rand_pct < 7'd80);
            default:     hit_landed = (rand_pct < 7'd85); // LIMB_LEGS
        endcase
    end

    // Upkeep HP drain check
    wire [7:0] upkeep_hp_drain = (hero_bleed ? 8'd4 : 8'd0) + (hero_poison ? 8'd5 : 8'd0);

    // Dodge threshold (capped at 8'd100 or compared in 9-bit)
    wire [8:0] dodge_threshold = {2'b00, hero_dodge} + {2'b00, stance_evasion} + (scent_active ? 9'd35 : 9'd0);
    wire       dodge_success   = girl_dodge || ({2'b00, rand_pct} < dodge_threshold);

    // Flee success condition
    wire       flee_success    = enemy_crawling || (hero_id == 4'd1) || (rand_pct < stance_flee_pct);

    // Head HP after hit (for EV_HEAD_HIT)
    wire [7:0] head_hp_after   = (enemy_head > player_dmg) ? (enemy_head - player_dmg) : 8'd0;

    // Waiting for user key
    assign waiting_key = (b_state == `B_MENU)        ||
                         (b_state == `B_POUCH)       ||
                         (b_state == `B_COIN_PROMPT) ||
                         (b_state == `B_COIN_SHOW)   ||
                         (b_state == `B_SPOILS);

    // ALU mode controls
    assign alu_is_lethal    = (b_state == `B_COIN_FLIP) || (b_state == `B_COIN_SHOW);
    assign alu_guarding     = hero_guard;
    assign alu_item_or_flee = act_item_or_flee;
    assign alu_flee_failed  = (b_state == `B_FLEE_ROLL) || act_flee_failed;

    // Combinational next-state, strobes, and events
    always @(*) begin
        next_b_state        = b_state;
        next_rng_req        = 1'b0;

        pouch_open_en       = 1'b0;
        stance_next_en      = 1'b0;
        hero_guard_set_en   = 1'b0;
        enemy_hit_en        = 1'b0;
        skill_apply_en      = 1'b0;
        upkeep_en           = 1'b0;
        girl_dodge_clear_en = 1'b0;
        enemy_coin_parry_en = 1'b0;
        coin_fail_apply_en  = 1'b0;
        strike_apply_en     = 1'b0;
        bleed_set_en        = 1'b0;
        turn_end_en         = 1'b0;
        totem_revive_en     = 1'b0;
        loot_apply_en       = 1'b0;

        exit_to_map         = 1'b0;
        exit_to_game_over   = 1'b0;
        exit_to_quit        = 1'b0;

        ev_valid            = 1'b0;
        ev_code             = `EV_NONE;
        ev_arg0             = 8'd0;
        ev_arg1             = 8'd0;

        if (active) begin
            case (b_state)
                `B_MENU: begin
                    if (key_valid) begin
                        if (key_cmd == `KEY_QUIT) begin
                            exit_to_quit = 1'b1;
                        end else if (key_cmd == `KEY_STANCE) begin
                            stance_next_en = 1'b1;
                            ev_valid       = 1'b1;
                            ev_code        = `EV_STANCE;
                            ev_arg0        = {6'd0, next_stance_val};
                        end else if (key_cmd == `KEY_CONFIRM) begin
                            if (cmenu_mode == 2'd0) begin
                                // MAIN MENU: 0:ATTACK, 1:GUARD, 2:SKILL, 3:ITEM, 4:FLEE
                                case (menu_cursor)
                                    3'd1: begin
                                        if (hero_id == 4'd8) begin
                                            ev_valid = 1'b1;
                                            ev_code  = `EV_NO_GUARD;
                                        end else begin
                                            hero_guard_set_en = 1'b1;
                                            ev_valid          = 1'b1;
                                            ev_code           = `EV_GUARD;
                                            next_b_state      = `B_POST_ACTION;
                                        end
                                    end
                                    3'd3: begin
                                        pouch_open_en = 1'b1;
                                        next_b_state  = `B_POUCH;
                                    end
                                    3'd4: begin
                                        next_rng_req = 1'b1;
                                        next_b_state = `B_FLEE_ROLL;
                                    end
                                    default: ; // 0 (Limb) and 2 (Skill) handled in sequential block
                                endcase
                            end else if (cmenu_mode == 2'd1) begin
                                // LIMB MENU: 0..4 limbs, 5 back
                                if (menu_cursor != 3'd5) begin
                                    next_rng_req = 1'b1;
                                    next_b_state = `B_HIT_ROLL;
                                end
                            end else if (cmenu_mode == 2'd2) begin
                                // SKILL MENU: 0..3 skills, 4 back
                                if (menu_cursor != 3'd4) begin
                                    if (!skill_ok) begin
                                        ev_valid = 1'b1;
                                        ev_code  = `EV_SKILL_FAIL;
                                        ev_arg0  = {4'd0, hero_id};
                                    end else if (skill_needs_rng) begin
                                        next_rng_req = 1'b1;
                                        next_b_state = `B_SKILL_ROLL;
                                    end else begin
                                        next_b_state = `B_SKILL_APPLY;
                                    end
                                end
                            end
                        end
                    end
                end

                `B_HIT_ROLL: begin
                    if (rng_valid)
                        next_b_state = `B_HIT_APPLY;
                end

                `B_HIT_APPLY: begin
                    enemy_hit_en = hit_landed;
                    ev_valid     = 1'b1;
                    case (target_limb)
                        `LIMB_HEAD: begin
                            if (hit_landed) begin
                                if (enemy_crawling) begin
                                    ev_code = `EV_HEAD_EXECUTE;
                                end else if (enemy_head <= player_dmg) begin
                                    ev_code = `EV_DECAPITATE;
                                end else begin
                                    ev_code = `EV_HEAD_HIT;
                                    ev_arg0 = player_dmg;
                                    ev_arg1 = head_hp_after;
                                end
                            end else begin
                                ev_code = `EV_HEAD_MISS;
                            end
                        end
                        `LIMB_TORSO: begin
                            if (hit_landed) begin
                                ev_code = `EV_TORSO_HIT;
                                ev_arg0 = player_dmg;
                            end else begin
                                ev_code = `EV_TORSO_MISS;
                            end
                        end
                        `LIMB_ARM_R: begin
                            if (hit_landed) begin
                                if (enemy_arm_r <= player_dmg) begin
                                    ev_code = `EV_DISARM;
                                end else begin
                                    ev_code = `EV_RARM_HIT;
                                    ev_arg0 = player_dmg;
                                end
                            end else begin
                                ev_code = `EV_RARM_MISS;
                            end
                        end
                        `LIMB_ARM_L: begin
                            if (hit_landed) begin
                                if (enemy_arm_l <= player_dmg && !enemy_l_arm_broken) begin
                                    ev_code = `EV_GUARD_BREAK;
                                end else begin
                                    ev_code = `EV_LARM_HIT;
                                    ev_arg0 = player_dmg;
                                end
                            end else begin
                                ev_code = `EV_LARM_MISS;
                            end
                        end
                        default: begin // LIMB_LEGS
                            if (hit_landed) begin
                                if (enemy_legs <= player_dmg) begin
                                    ev_code = `EV_LEGS_SEVER;
                                end else begin
                                    ev_code = `EV_LEGS_HIT;
                                    ev_arg0 = player_dmg;
                                end
                            end else begin
                                ev_code = `EV_LEGS_MISS;
                            end
                        end
                    endcase
                    next_b_state = `B_POST_ACTION;
                end

                `B_SKILL_ROLL: begin
                    if (rng_valid)
                        next_b_state = `B_SKILL_APPLY;
                end

                `B_SKILL_APPLY: begin
                    skill_apply_en = 1'b1;
                    ev_valid       = 1'b1;
                    if (skill_escape) begin
                        ev_code      = `EV_SMOKE_BOMB;
                        ev_arg0      = {2'b00, enemy_id};
                        next_b_state = `B_END_FLED;
                    end else begin
                        ev_code      = `EV_SKILL;
                        ev_arg0      = {2'b00, hero_id, skill_idx};
                        ev_arg1      = skill_ev_arg1;
                        next_b_state = `B_POST_ACTION;
                    end
                end

                `B_POUCH: begin
                    if (pouch_done_used) begin
                        next_b_state = `B_POST_ACTION;
                    end else if (pouch_done_cancel) begin
                        ev_valid     = 1'b1;
                        ev_code      = `EV_POUCH_NO_TURN;
                        next_b_state = `B_MENU;
                    end
                end

                `B_FLEE_ROLL: begin
                    if (rng_valid) begin
                        ev_valid = 1'b1;
                        if (flee_success) begin
                            ev_code      = `EV_RETREAT;
                            ev_arg0      = {2'b00, enemy_id};
                            next_b_state = `B_END_FLED;
                        end else begin
                            ev_code      = `EV_FLEE_FAIL;
                            ev_arg0      = flee_penalty;
                            next_b_state = `B_POST_ACTION;
                        end
                    end
                end

                `B_POST_ACTION: begin
                    if (!turn_used) begin
                        next_b_state = `B_MENU;
                    end else if (enemy_hp == 8'd0 || hero_hp == 8'd0) begin
                        next_b_state = `B_DEATH_CHECK;
                    end else begin
                        next_b_state = `B_UPKEEP;
                    end
                end

                `B_UPKEEP: begin
                    upkeep_en = 1'b1;
                    if (hero_hp > upkeep_hp_drain) begin
                        next_rng_req = 1'b1;
                        next_b_state = `B_DODGE_ROLL;
                    end else begin
                        next_b_state = `B_TURN_END;
                    end
                end

                `B_DODGE_ROLL: begin
                    if (rng_valid) begin
                        if (dodge_success) begin
                            girl_dodge_clear_en = 1'b1;
                            ev_valid            = 1'b1;
                            ev_code             = `EV_DODGE;
                            next_b_state        = `B_TURN_END;
                        end else begin
                            next_rng_req = 1'b1;
                            next_b_state = `B_COIN_ROLL;
                        end
                    end
                end

                `B_COIN_ROLL: begin
                    if (rng_valid) begin
                        if (rand_pct < 7'd25 && !enemy_disarmed && !hero_guard) begin
                            next_b_state = `B_COIN_PROMPT;
                        end else begin
                            next_b_state = `B_STRIKE;
                        end
                    end
                end

                `B_COIN_PROMPT: begin
                    if (key_valid) begin
                        if (key_cmd == `KEY_QUIT) begin
                            exit_to_quit = 1'b1;
                        end else if (key_cmd == `KEY_CONFIRM ||
                                     (key_cmd == `KEY_NUM && (key_num == 4'd1 || key_num == 4'd2))) begin
                            next_rng_req = 1'b1;
                            next_b_state = `B_COIN_FLIP;
                        end
                    end
                end

                `B_COIN_FLIP: begin
                    if (rng_valid) begin
                        ev_valid = 1'b1;
                        if (coin_cursor == rand_bit_50) begin
                            enemy_coin_parry_en = 1'b1;
                            ev_code             = `EV_COIN_PARRY;
                        end else begin
                            coin_fail_apply_en  = 1'b1;
                            ev_code             = `EV_COIN_FAIL;
                            ev_arg0             = enemy_dmg;
                        end
                        next_b_state = `B_COIN_SHOW;
                    end
                end

                `B_COIN_SHOW: begin
                    if (key_valid) begin
                        if (key_cmd == `KEY_QUIT)
                            exit_to_quit = 1'b1;
                        else
                            next_b_state = `B_TURN_END;
                    end
                end

                `B_STRIKE: begin
                    strike_apply_en = 1'b1;
                    next_rng_req    = 1'b1;
                    next_b_state    = `B_BLEED_ROLL;
                end

                `B_BLEED_ROLL: begin
                    if (rng_valid) begin
                        ev_valid = 1'b1;
                        ev_arg0  = strike_dmg_latched;
                        if (hero_id != 4'd8 && rand_pct < 7'd25) begin
                            bleed_set_en = 1'b1;
                            ev_code      = `EV_ENEMY_HIT_BLEED;
                        end else begin
                            ev_code      = `EV_ENEMY_HIT;
                        end
                        next_b_state = `B_TURN_END;
                    end
                end

                `B_TURN_END: begin
                    turn_end_en  = 1'b1;
                    next_b_state = `B_DEATH_CHECK;
                end

                `B_DEATH_CHECK: begin
                    if (hero_hp == 8'd0) begin
                        if (totem_cnt > 8'd0) begin
                            totem_revive_en = 1'b1;
                            ev_valid        = 1'b1;
                            ev_code         = `EV_TOTEM_REVIVE;
                            if (enemy_hp == 8'd0) begin
                                next_rng_req = 1'b1;
                                next_b_state = `B_LOOT_ROLL;
                            end else begin
                                next_b_state = `B_MENU;
                            end
                        end else begin
                            exit_to_game_over = 1'b1;
                        end
                    end else if (enemy_hp == 8'd0) begin
                        next_rng_req = 1'b1;
                        next_b_state = `B_LOOT_ROLL;
                    end else begin
                        next_b_state = `B_MENU;
                    end
                end

                `B_LOOT_ROLL: begin
                    if (rng_valid) begin
                        loot_apply_en = 1'b1;
                        ev_valid      = 1'b1;
                        ev_code       = `EV_VICTORY_SPOILS;
                        ev_arg0       = {2'b00, enemy_id};
                        ev_arg1       = {6'd0, keys_after_loot};
                        next_b_state  = `B_SPOILS;
                    end
                end

                `B_SPOILS: begin
                    if (key_valid) begin
                        if (key_cmd == `KEY_QUIT) begin
                            exit_to_quit = 1'b1;
                        end else begin
                            exit_to_map  = 1'b1;
                            next_b_state = `B_MENU;
                        end
                    end
                end

                `B_END_FLED: begin
                    exit_to_map  = 1'b1;
                    next_b_state = `B_MENU;
                end

                default: begin
                    next_b_state = `B_MENU;
                end
            endcase
        end
    end

    // Sequential registers
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            b_state            <= `B_MENU;
            rng_req            <= 1'b0;
            cmenu_mode         <= 2'd0;
            menu_cursor        <= 3'd0;
            combat_turn        <= 4'd1;
            target_limb        <= `LIMB_TORSO;
            latched_skill_idx  <= 2'd0;
            coin_prompt        <= 1'b0;
            coin_cursor        <= 1'b0;
            coin_result_valid  <= 1'b0;
            coin_heads_won     <= 1'b0;
            loot_flags_out     <= 7'd0;
            turn_used          <= 1'b0;
            act_item_or_flee   <= 1'b0;
            act_flee_failed    <= 1'b0;
            strike_dmg_latched <= 8'd0;
        end else if (enter_battle) begin
            b_state            <= `B_MENU;
            rng_req            <= 1'b0;
            cmenu_mode         <= 2'd0;
            menu_cursor        <= 3'd0;
            combat_turn        <= 4'd1;
            target_limb        <= `LIMB_TORSO;
            latched_skill_idx  <= 2'd0;
            coin_prompt        <= 1'b0;
            coin_cursor        <= 1'b0;
            coin_result_valid  <= 1'b0;
            coin_heads_won     <= 1'b0;
            loot_flags_out     <= 7'd0;
            turn_used          <= 1'b0;
            act_item_or_flee   <= 1'b0;
            act_flee_failed    <= 1'b0;
            strike_dmg_latched <= 8'd0;
        end else if (active) begin
            b_state <= next_b_state;
            rng_req <= next_rng_req;

            // Menu navigation & latching in B_MENU
            if (b_state == `B_MENU && key_valid) begin
                case (key_cmd)
                    `KEY_UP: begin
                        if (cmenu_mode == 2'd1)
                            menu_cursor <= (menu_cursor == 3'd0) ? 3'd5 : (menu_cursor - 3'd1);
                        else
                            menu_cursor <= (menu_cursor == 3'd0) ? 3'd4 : (menu_cursor - 3'd1);
                    end
                    `KEY_DOWN: begin
                        if (cmenu_mode == 2'd1)
                            menu_cursor <= (menu_cursor == 3'd5) ? 3'd0 : (menu_cursor + 3'd1);
                        else
                            menu_cursor <= (menu_cursor == 3'd4) ? 3'd0 : (menu_cursor + 3'd1);
                    end
                    `KEY_BACK: begin
                        if (cmenu_mode != 2'd0) begin
                            cmenu_mode  <= 2'd0;
                            menu_cursor <= 3'd0;
                        end
                    end
                    `KEY_NUM: begin
                        if (cmenu_mode == 2'd1) begin
                            if (key_num >= 4'd1 && key_num <= 4'd6)
                                menu_cursor <= key_num[2:0] - 3'd1;
                        end else begin
                            if (key_num >= 4'd1 && key_num <= 4'd5)
                                menu_cursor <= key_num[2:0] - 3'd1;
                        end
                    end
                    `KEY_CONFIRM: begin
                        if (cmenu_mode == 2'd0) begin
                            case (menu_cursor)
                                3'd0: begin
                                    cmenu_mode  <= 2'd1;
                                    menu_cursor <= 3'd0;
                                end
                                3'd1: begin
                                    if (hero_id != 4'd8) begin
                                        turn_used        <= 1'b1;
                                        act_item_or_flee <= 1'b0;
                                        act_flee_failed  <= 1'b0;
                                    end
                                end
                                3'd2: begin
                                    cmenu_mode  <= 2'd2;
                                    menu_cursor <= 3'd0;
                                end
                                default: ;
                            endcase
                        end else if (cmenu_mode == 2'd1) begin
                            if (menu_cursor == 3'd5) begin
                                cmenu_mode  <= 2'd0;
                                menu_cursor <= 3'd0;
                            end else begin
                                target_limb      <= cursor_to_limb;
                                turn_used        <= 1'b1;
                                act_item_or_flee <= 1'b0;
                                act_flee_failed  <= 1'b0;
                                cmenu_mode       <= 2'd0;
                                menu_cursor      <= 3'd0;
                            end
                        end else if (cmenu_mode == 2'd2) begin
                            if (menu_cursor == 3'd4) begin
                                cmenu_mode  <= 2'd0;
                                menu_cursor <= 3'd2;
                            end else if (skill_ok) begin
                                latched_skill_idx <= menu_cursor[1:0];
                                turn_used         <= 1'b1;
                                act_item_or_flee <= 1'b0;
                                act_flee_failed  <= 1'b0;
                                cmenu_mode       <= 2'd0;
                                menu_cursor      <= 3'd0;
                            end
                        end
                    end
                    default: ;
                endcase
            end

            // Pouch completion
            if (b_state == `B_POUCH) begin
                if (pouch_done_used) begin
                    turn_used        <= 1'b1;
                    act_item_or_flee <= 1'b1;
                    act_flee_failed  <= 1'b0;
                    cmenu_mode       <= 2'd0;
                    menu_cursor      <= 3'd0;
                end else if (pouch_done_cancel) begin
                    turn_used        <= 1'b0;
                    cmenu_mode       <= 2'd0;
                    menu_cursor      <= 3'd0;
                end
            end

            // Flee fail tracking
            if (b_state == `B_FLEE_ROLL && rng_valid && !flee_success) begin
                turn_used        <= 1'b1;
                act_item_or_flee <= 1'b1;
                act_flee_failed  <= 1'b1;
            end

            // Coin flip prompt & result tracking
            if (b_state == `B_COIN_ROLL && rng_valid && rand_pct < 7'd25 && !enemy_disarmed && !hero_guard) begin
                coin_cursor       <= 1'b0;
                coin_prompt       <= 1'b1;
                coin_result_valid <= 1'b0;
            end

            if (b_state == `B_COIN_PROMPT && key_valid) begin
                if (key_cmd == `KEY_UP || key_cmd == `KEY_DOWN) begin
                    coin_cursor <= ~coin_cursor;
                end else if (key_cmd == `KEY_NUM && key_num == 4'd1) begin
                    coin_cursor <= `COIN_HEADS;
                    coin_prompt <= 1'b0;
                end else if (key_cmd == `KEY_NUM && key_num == 4'd2) begin
                    coin_cursor <= `COIN_TAILS;
                    coin_prompt <= 1'b0;
                end else if (key_cmd == `KEY_CONFIRM) begin
                    coin_prompt <= 1'b0;
                end
            end

            if (b_state == `B_COIN_FLIP && rng_valid) begin
                coin_result_valid <= 1'b1;
                coin_heads_won    <= (coin_cursor == rand_bit_50);
            end

            if (b_state == `B_COIN_SHOW && key_valid) begin
                coin_result_valid <= 1'b0;
            end

            // Strike damage latch for subsequent bleed event
            if (b_state == `B_STRIKE) begin
                strike_dmg_latched <= enemy_dmg;
            end

            // Turn counter update
            if (b_state == `B_TURN_END) begin
                combat_turn      <= combat_turn + 4'd1;
                turn_used        <= 1'b0;
                act_item_or_flee <= 1'b0;
                act_flee_failed  <= 1'b0;
            end

            // Loot flags latch
            if (b_state == `B_LOOT_ROLL && rng_valid) begin
                loot_flags_out <= loot_flags_in;
            end
        end else begin
            rng_req <= 1'b0;
        end
    end

endmodule
