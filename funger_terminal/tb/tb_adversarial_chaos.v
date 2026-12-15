// ============================================================================
// tb_adversarial_chaos.v - deliberate abuse of the RTL (FIX_PLAN §7.2)
// Every experiment compares with one exact expected value and fails the run.
//   1. damage_alu: head strike saturates at 255
//   2. tactical_stance_unit: Berserk ATK and Iron Guard DEF saturate at 255
//   3. battle_top: hero at 0 HP without a Totem reaches GS_GAME_OVER, and the
//      Totem saves the hero exactly once before that
//   4. sanity_meter_unit: add and sub strobes in the same clock both count
//   5. inventory_ram: consuming from 0 stays at 0
//   7. battle_top: a key held down through a whole fight never freezes the game
//   6. collision_unit: coordinates outside the 36x20 map are blocked
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"
`include "solo_rtl_defs.vh"

module tb_adversarial_chaos;

    `include "battle_top_harness.vh"

    // ---- 1: damage_alu ----
    wire [7:0] alu_dmg;
    reg  [7:0] alu_atk;
    damage_alu u_alu_t (
        .p1_action(`ACTION_ATTACK), .p2_action(`ACTION_ATTACK),
        .p1_base_atk(alu_atk), .p2_base_atk(8'd20), .p1_def(8'd0), .p2_def(8'd0),
        .rng_bits(4'b0001), .p1_curr_hp(8'd100), .is_flee_failed(1'b0),
        .limb_target(`LIMB_HEAD), .is_lethal_mode(1'b0), .enemy_disarmed(1'b0),
        .enemy_archetype(`ARCHETYPE_NORMAL),
        .p1_damage(), .p2_damage(alu_dmg), .p1_flee_penalty()
    );

    // ---- 2: tactical_stance_unit ----
    reg        st_en = 1'b0;
    reg  [1:0] st_sel = `STANCE_BALANCED;
    reg  [7:0] st_atk = 8'd20, st_def = 8'd20;
    wire [7:0] st_eff_atk, st_eff_def;
    tactical_stance_unit u_stance_t (
        .clk(clk), .rst_n(rst_n), .stance_cmd_en(st_en), .stance_select(st_sel),
        .base_atk(st_atk), .base_def(st_def), .is_hard_mode(1'b0),
        .curr_stance(), .eff_atk(st_eff_atk), .eff_def(st_eff_def),
        .evasion_pct(), .flee_success_pct(), .turn_regen_hp()
    );

    // ---- 4: sanity_meter_unit ----
    reg        san_load = 1'b0, san_add = 1'b0, san_sub = 1'b0;
    reg  [7:0] san_add_v = 8'd0, san_sub_v = 8'd0;
    wire [7:0] san_mind;
    sanity_meter_unit u_san_t (
        .clk(clk), .rst_n(rst_n), .max_mind(8'd100), .no_hunger(1'b0), .load_en(san_load),
        .step_pulse(1'b0), .step_count(10'd0),
        .mind_add_en(san_add), .mind_add_val(san_add_v), .mind_sub_en(san_sub), .mind_sub_val(san_sub_v),
        .hunger_add_en(1'b0), .hunger_add_val(8'd0), .hunger_sub_en(1'b0), .hunger_sub_val(8'd0),
        .mind_level(san_mind), .hunger_level(), .is_panic(), .is_starving(), .starve_tick()
    );

    // ---- 5: inventory_ram ----
    reg        inv_load = 1'b0, inv_use = 1'b0;
    wire [7:0] inv_poppy;
    inventory_ram u_inv_t (
        .clk(clk), .rst_n(rst_n), .load_en(inv_load), .load_hero_id(4'd2), .load_max_hp(8'd100),
        .hp_we(1'b0), .hp_wdata(8'd0),
        .item_consume_en(inv_use), .consume_item_type(`ITEM_POPPY),
        .item_receive_en(1'b0), .receive_item_type(4'd0), .receive_amount(8'd0),
        .hero_id(), .hero_hp(), .hero_max_hp(), .cnt_totem(), .cnt_poppy(inv_poppy),
        .cnt_herb(), .cnt_bread(), .cnt_meat(), .cnt_vial(), .cnt_key()
    );

    // ---- 6: collision_unit ----
    reg  [5:0] col_x = 6'd0;
    reg  [4:0] col_y = 5'd0;
    reg  [1:0] col_dir = 2'd0;
    wire       col_blocked;
    collision_unit u_col_t (
        .curr_x(col_x), .curr_y(col_y), .dir(col_dir), .cleared_mask(720'd0),
        .next_x(), .next_y(), .idx(), .is_blocked(col_blocked), .is_monster(), .is_chest(),
        .is_gate(), .dest_tile(), .dest_obstacle(), .is_cleared()
    );

    integer i, s, revived, clocks, died;

    initial begin
        reset_game(32'h5A82_7999);

        // 1. 180 * 1.5 = 270 -> 255
        alu_atk = 8'd180; #1;
        check(alu_dmg == 8'd255, "ALU head strike 180*1.5 saturates at 255");

        // 2. 220 + 55 -> 255 ; 180 + 90 -> 255
        st_sel = `STANCE_BERSERK; st_atk = 8'd220; st_def = 8'd20;
        @(negedge clk) st_en = 1'b1; @(negedge clk) st_en = 1'b0; #1;
        check(st_eff_atk == 8'd255, "Berserk ATK 220+25%% saturates at 255");
        st_sel = `STANCE_IRON_GUARD; st_atk = 8'd40; st_def = 8'd180;
        @(negedge clk) st_en = 1'b1; @(negedge clk) st_en = 1'b0; #1;
        check(st_eff_def == 8'd255, "Iron Guard DEF 180+50%% saturates at 255");

        // 3. Hard-mode Girl only raises her guard until she dies
        died = 0;
        for (s = 1; s <= 10 && !died; s = s + 1) begin
            start_game(nth_seed(s), 1'b1, 4'd7);
            revived = 0;
            for (i = 0; i < 40 && game_state != `GS_BATTLE && !is_game_over; i = i + 1)
                press((game_state == `GS_CHEST_SCREEN) ? `KEY_CONFIRM : `KEY_RIGHT, 4'd0);
            check(cnt_totem == 8'd1, "one Totem at the first battle");
            for (i = 0; i < 400 && game_state == `GS_BATTLE; i = i + 1) begin
                if (coin_prompt || coin_result_valid) begin
                    press(`KEY_CONFIRM, 4'd0);
                end else begin
                    press(`KEY_NUM, 4'd2);
                    press(`KEY_CONFIRM, 4'd0);
                end
                if (event_code == `EV_TOTEM_REVIVE && revived == 0) begin
                    revived = 1;
                    check(hero_hp == hero_max_hp && cnt_totem == 8'd0, "Totem: full HP, Totem spent");
                end
            end
            if (is_game_over) begin
                died = 1;
                check(revived == 1,        "the Totem was used before the death");
                check(hero_hp == 8'd0,     "GAME OVER with 0 HP");
                check(killer_id == enemy_id, "killer is the current enemy");
            end
        end
        check(died == 1, "0 HP without Totem reaches GS_GAME_OVER");
        $display("  longest wait for ready: %0d clocks", max_ready_wait);
        press(`KEY_CONFIRM, 4'd0);
        check(game_state == `GS_QUIT, "any key leaves the GAME OVER screen");

        // 4. 100 - 40 = 60, then +5 and -25 together = 40
        @(negedge clk) san_load = 1'b1; @(negedge clk) san_load = 1'b0;
        san_sub = 1'b1; san_sub_v = 8'd40; @(negedge clk);
        san_sub_v = 8'd25; san_add = 1'b1; san_add_v = 8'd5; @(negedge clk);
        san_sub = 1'b0; san_add = 1'b0; @(negedge clk);
        check(san_mind == 8'd40, "same-clock Mind add and sub both count (60+5-25)");

        // 5. 3 Poppies, consumed 15 times
        @(negedge clk) inv_load = 1'b1; @(negedge clk) inv_load = 1'b0;
        check(inv_poppy == 8'd3, "D'arce starts with 3 Poppies");
        inv_use = 1'b1; repeat (15) @(negedge clk); inv_use = 1'b0; @(negedge clk);
        check(inv_poppy == 8'd0, "15 consumes from 3 stop at 0, no wrap to 255");

        // 6. Leaving the map through each edge, and a start outside of it
        col_x = 6'd0;  col_y = 5'd5;  col_dir = 2'd2; #1; check(col_blocked, "x = -1 blocked");
        col_x = 6'd5;  col_y = 5'd0;  col_dir = 2'd0; #1; check(col_blocked, "y = -1 blocked");
        col_x = 6'd35; col_y = 5'd5;  col_dir = 2'd3; #1; check(col_blocked, "x = 36 blocked");
        col_x = 6'd5;  col_y = 5'd19; col_dir = 2'd1; #1; check(col_blocked, "y = 20 blocked");
        col_x = 6'd63; col_y = 5'd31; col_dir = 2'd0; #1; check(col_blocked, "far outside blocked");

        // 7. Ignore `ready`: CONFIRM is held on every clock, so keys also land
        //    between two loot writes. The game must still become ready again.
        for (s = 1; s <= 30; s = s + 1) begin
            start_game(nth_seed(s), 1'b0, 4'd4);
            for (i = 0; i < 40 && game_state != `GS_BATTLE && !is_game_over; i = i + 1)
                press((game_state == `GS_CHEST_SCREEN) ? `KEY_CONFIRM : `KEY_RIGHT, 4'd0);
            key_cmd = `KEY_CONFIRM; key_valid = 1'b1;
            for (i = 0; i < 30000 && game_state == `GS_BATTLE; i = i + 1) @(negedge clk);
            key_valid = 1'b0;
            wait_ready;                 // fails the test on a freeze
            check(game_state != `GS_BATTLE, "held key plays the fight to its end");
        end

        finish_test("tb_adversarial_chaos");
    end

endmodule
