// ============================================================================
// tb_dual_mode_top.v - normal vs hard mode on battle_top ports (FIX_PLAN §7.2)
//   1. all 8 heroes: normal HP x1.25, ATK x1.5, DEF x1.5 of the hard values
//   2. encounter Mind cost 2 (normal) / 6 (hard)
//   3. Poppy heals 50 / 30, Herb heals 120 / 75 (D'arce, no healing affinity)
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"
`include "solo_rtl_defs.vh"

module tb_dual_mode_top;

    `include "battle_top_harness.vh"

    localparam MAX_SEEDS = 60;

    integer h, n, i, s, done;
    reg [7:0] hard_hp [1:8];
    reg [7:0] hard_atk[1:8];
    reg [7:0] hard_def[1:8];
    reg [7:0] hp0, mind0;

    // D'arce walks east to the monster at (14,2). The chest on the way may be a
    // Mimic, which is a battle too (and costs no Mind).
    task go_to_first_battle;
        begin
            i = 0;
            while (game_state != `GS_BATTLE && !is_game_over && i < 40) begin
                i = i + 1;
                if (game_state == `GS_CHEST_SCREEN) press(`KEY_CONFIRM, 4'd0);
                else press(`KEY_RIGHT, 4'd0);
            end
        end
    endtask

    // Find a run where D'arce is back on the map missing at least `need` HP
    task get_wounded;
        input       hard;
        input [7:0] need;
        begin
            done = 0;
            for (s = 1; s <= MAX_SEEDS && !done; s = s + 1) begin
                start_game(nth_seed(s), hard, 4'd2);
                go_to_first_battle;
                i = 0;
                while (game_state == `GS_BATTLE && i < 120) begin
                    i = i + 1;
                    if (coin_prompt || coin_result_valid)
                        press(`KEY_CONFIRM, 4'd0);
                    else begin
                        press(`KEY_NUM, (hero_max_hp - hero_hp >= need) ? 4'd5 : 4'd2); // FLEE / GUARD
                        press(`KEY_CONFIRM, 4'd0);
                    end
                end
                if (game_state == `GS_MAP && hero_max_hp - hero_hp >= need) done = 1;
            end
            check(done == 1, "wounded hero reached the map");
        end
    endtask

    task check_heal;
        input       hard;
        input [3:0] row;
        input [7:0] amount;
        begin
            get_wounded(hard, amount);
            hp0 = hero_hp;
            use_item(row);
            check(hero_hp == hp0 + amount, "heal amount for this mode");
            $display("  %0s %0s: %0d -> %0d HP", hard ? "hard" : "normal",
                     (row == 4'd2) ? "Poppy" : "Herb", hp0, hero_hp);
        end
    endtask

    initial begin
        for (h = 1; h <= 8; h = h + 1) begin
            start_game(32'h5A82_7999, 1'b1, h[3:0]);
            check(game_state == `GS_MAP && is_hard_mode && hero_id == h, "hard expedition started");
            check(hero_hp == hero_max_hp, "hard: full HP at start");
            hard_hp[h] = hero_max_hp; hard_atk[h] = hero_atk; hard_def[h] = hero_def;
        end
        for (h = 1; h <= 8; h = h + 1) begin
            start_game(32'h5A82_7999, 1'b0, h[3:0]);
            check(game_state == `GS_MAP && !is_hard_mode && hero_id == h, "normal expedition started");
            check(hero_hp == hero_max_hp, "normal: full HP at start");
            check(hero_max_hp == hard_hp[h]  + (hard_hp[h]  >> 2), "normal HP = hard x 1.25");
            check(hero_atk    == hard_atk[h] + (hard_atk[h] >> 1), "normal ATK = hard x 1.5");
            check(hero_def    == hard_def[h] + (hard_def[h] >> 1), "normal DEF = hard x 1.5");
        end
        check(hard_hp[1] == 125 && hard_atk[1] == 22 && hard_def[1] == 14, "Cahara hard stats 125/22/14");

        for (n = 0; n <= 1; n = n + 1) begin
            done = 0;
            for (s = 1; s <= MAX_SEEDS && !done; s = s + 1) begin
                start_game(nth_seed(s), n[0], 4'd2);
                mind0 = hero_mind;
                go_to_first_battle;
                if (event_code == `EV_BATTLE_START) begin
                    done = 1;
                    check(hero_mind == mind0 - (n[0] ? 8'd6 : 8'd2), "encounter Mind cost 2 normal / 6 hard");
                end
            end
            check(done == 1, "a monster encounter was reached");
        end

        check_heal(1'b0, 4'd2, 8'd50);
        check_heal(1'b1, 4'd2, 8'd30);
        check_heal(1'b0, 4'd3, 8'd120);
        check_heal(1'b1, 4'd3, 8'd75);
        finish_test("tb_dual_mode_top");
    end

endmodule
