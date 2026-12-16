`timescale 1ns / 1ps
`include "battle_defs.vh"

module battle_fsm_formal (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       active,
    input  wire       enter_battle,
    input  wire       key_valid,
    input  wire [3:0] key_cmd,
    input  wire [3:0] key_num,
    input  wire       pouch_done_used,
    input  wire       pouch_done_cancel,
    input  wire [3:0] hero_id,
    input  wire [7:0] hero_hp,
    input  wire [6:0] hero_dodge,
    input  wire [1:0] stance,
    input  wire [6:0] stance_evasion,
    input  wire [6:0] stance_flee_pct,
    input  wire       hero_guard,
    input  wire       hero_bleed,
    input  wire       hero_poison,
    input  wire       scent_active,
    input  wire       girl_dodge,
    input  wire [7:0] totem_cnt,
    input  wire [1:0] keys_after_loot,
    input  wire [5:0] enemy_id,
    input  wire [7:0] enemy_hp,
    input  wire [7:0] enemy_head,
    input  wire [7:0] enemy_arm_r,
    input  wire [7:0] enemy_arm_l,
    input  wire [7:0] enemy_legs,
    input  wire       enemy_crawling,
    input  wire       enemy_disarmed,
    input  wire       enemy_l_arm_broken,
    input  wire       rng_valid,
    input  wire       rand_bit_50,
    input  wire [6:0] rand_pct,
    input  wire       skill_ok,
    input  wire       skill_needs_rng,
    input  wire       skill_escape,
    input  wire [7:0] skill_ev_arg1,
    input  wire [7:0] player_dmg,
    input  wire [7:0] enemy_dmg,
    input  wire [7:0] flee_penalty,
    input  wire [6:0] loot_flags_in
);

    wire [4:0] b_state;
    wire       waiting_key;
    wire [1:0] cmenu_mode;
    wire [2:0] menu_cursor;
    wire [3:0] combat_turn;
    wire [2:0] target_limb;
    wire [1:0] skill_idx;
    wire       coin_prompt;
    wire       coin_cursor;
    wire       coin_result_valid;
    wire       coin_heads_won;
    wire [6:0] loot_flags_out;
    wire       alu_is_lethal;
    wire       alu_guarding;
    wire       alu_item_or_flee;
    wire       alu_flee_failed;
    wire       rng_req;
    wire       pouch_open_en;
    wire       stance_next_en;
    wire       hero_guard_set_en;
    wire       enemy_hit_en;
    wire       skill_apply_en;
    wire       upkeep_en;
    wire       girl_dodge_clear_en;
    wire       enemy_coin_parry_en;
    wire       coin_fail_apply_en;
    wire       strike_apply_en;
    wire       bleed_set_en;
    wire       turn_end_en;
    wire       totem_revive_en;
    wire       loot_apply_en;
    wire       exit_to_map;
    wire       exit_to_game_over;
    wire       exit_to_quit;
    wire       ev_valid;
    wire [6:0] ev_code;
    wire [7:0] ev_arg0;
    wire [7:0] ev_arg1;

    battle_fsm dut (
        .clk(clk),
        .rst_n(rst_n),
        .active(active),
        .enter_battle(enter_battle),
        .key_valid(key_valid),
        .key_cmd(key_cmd),
        .key_num(key_num),
        .pouch_done_used(pouch_done_used),
        .pouch_done_cancel(pouch_done_cancel),
        .hero_id(hero_id),
        .hero_hp(hero_hp),
        .hero_dodge(hero_dodge),
        .stance(stance),
        .stance_evasion(stance_evasion),
        .stance_flee_pct(stance_flee_pct),
        .hero_guard(hero_guard),
        .hero_bleed(hero_bleed),
        .hero_poison(hero_poison),
        .scent_active(scent_active),
        .girl_dodge(girl_dodge),
        .totem_cnt(totem_cnt),
        .keys_after_loot(keys_after_loot),
        .enemy_id(enemy_id),
        .enemy_hp(enemy_hp),
        .enemy_head(enemy_head),
        .enemy_arm_r(enemy_arm_r),
        .enemy_arm_l(enemy_arm_l),
        .enemy_legs(enemy_legs),
        .enemy_crawling(enemy_crawling),
        .enemy_disarmed(enemy_disarmed),
        .enemy_l_arm_broken(enemy_l_arm_broken),
        .rng_valid(rng_valid),
        .rand_bit_50(rand_bit_50),
        .rand_pct(rand_pct),
        .skill_ok(skill_ok),
        .skill_needs_rng(skill_needs_rng),
        .skill_escape(skill_escape),
        .skill_ev_arg1(skill_ev_arg1),
        .player_dmg(player_dmg),
        .enemy_dmg(enemy_dmg),
        .flee_penalty(flee_penalty),
        .loot_flags_in(loot_flags_in),
        .b_state(b_state),
        .waiting_key(waiting_key),
        .cmenu_mode(cmenu_mode),
        .menu_cursor(menu_cursor),
        .combat_turn(combat_turn),
        .target_limb(target_limb),
        .skill_idx(skill_idx),
        .coin_prompt(coin_prompt),
        .coin_cursor(coin_cursor),
        .coin_result_valid(coin_result_valid),
        .coin_heads_won(coin_heads_won),
        .loot_flags_out(loot_flags_out),
        .alu_is_lethal(alu_is_lethal),
        .alu_guarding(alu_guarding),
        .alu_item_or_flee(alu_item_or_flee),
        .alu_flee_failed(alu_flee_failed),
        .rng_req(rng_req),
        .pouch_open_en(pouch_open_en),
        .stance_next_en(stance_next_en),
        .hero_guard_set_en(hero_guard_set_en),
        .enemy_hit_en(enemy_hit_en),
        .skill_apply_en(skill_apply_en),
        .upkeep_en(upkeep_en),
        .girl_dodge_clear_en(girl_dodge_clear_en),
        .enemy_coin_parry_en(enemy_coin_parry_en),
        .coin_fail_apply_en(coin_fail_apply_en),
        .strike_apply_en(strike_apply_en),
        .bleed_set_en(bleed_set_en),
        .turn_end_en(turn_end_en),
        .totem_revive_en(totem_revive_en),
        .loot_apply_en(loot_apply_en),
        .exit_to_map(exit_to_map),
        .exit_to_game_over(exit_to_game_over),
        .exit_to_quit(exit_to_quit),
        .ev_valid(ev_valid),
        .ev_code(ev_code),
        .ev_arg0(ev_arg0),
        .ev_arg1(ev_arg1)
    );

    reg f_past_valid = 1'b0;
    always @(posedge clk) f_past_valid <= 1'b1;

    always @(*) begin
        if (!f_past_valid)
            assume (rst_n == 1'b0);
        else
            assume (rst_n == 1'b1);
    end

    always @(posedge clk) begin
        if (f_past_valid && rst_n) begin
            // L2: Battle FSM state always stays within defined Solo RTL encodings [0..20]
            assert (b_state <= `B_END_FLED);

            // L4: waiting_key strictly matches key-input states
            assert (waiting_key == ((b_state == `B_MENU)        ||
                                    (b_state == `B_POUCH)       ||
                                    (b_state == `B_COIN_PROMPT) ||
                                    (b_state == `B_COIN_SHOW)   ||
                                    (b_state == `B_SPOILS)));

            // L2: Inactive battle_fsm never fires combat strobes or exits
            if (!active) begin
                assert (!enemy_hit_en && !skill_apply_en && !loot_apply_en);
                assert (!exit_to_map && !exit_to_game_over && !exit_to_quit);
            end

            // L4: Exit cues to map and game_over are mutually exclusive
            assert (!(exit_to_map && exit_to_game_over));

            // L7: Cover key combat outcomes
            cover (b_state == `B_SPOILS);
            cover (b_state == `B_END_FLED);
            cover (exit_to_map);
            cover (exit_to_game_over);
        end
    end

endmodule
