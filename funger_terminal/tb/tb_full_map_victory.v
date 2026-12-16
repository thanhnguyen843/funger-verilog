// ============================================================================
// tb_full_map_victory.v - full solo expedition on battle_top (FIX_PLAN §7.2)
// Cahara, normal mode, walks the route in sim/tour_moves.txt with real fights.
// Asserts: all 10 map monsters killed, all 7 chests opened, 3/3 keys, hero
// standing on a gate, is_victory. A Mimic chest adds one extra kill.
// The fights are luck-based, so seeds 1..MAX_SEEDS are tried until one run
// survives; the checks are then made on that run (and count in every run).
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"
`include "solo_rtl_defs.vh"

module tb_full_map_victory;

    `include "battle_top_harness.vh"

    localparam MAX_SEEDS = 20;

    integer fd, ch, s, guard_cnt, won, spoils, mimics, t;
    reg [719:0] foe_tiles, chest_tiles;

    // Fight with the menu like a player: cut the legs, then execute the head
    task fight;
        begin
            guard_cnt = 0;
            if (event_code == `EV_MIMIC) mimics = mimics + 1;
            while (game_state == `GS_BATTLE && guard_cnt < 200) begin
                guard_cnt = guard_cnt + 1;
                if (event_code == `EV_VICTORY_SPOILS) begin
                    spoils = spoils + 1;
                    press(`KEY_CONFIRM, 4'd0);
                end else if (coin_prompt || coin_result_valid) begin
                    press(`KEY_CONFIRM, 4'd0);
                end else if (hero_hp < 8'd60 && cnt_herb != 0 && hero_tox < hero_max_tox) begin
                    use_item(4'd3);
                end else if (hero_hp < 8'd60 && cnt_poppy != 0 && hero_tox < hero_max_tox) begin
                    use_item(4'd2);
                end else begin
                    press(`KEY_NUM, 4'd1);                          // ATTACK
                    press(`KEY_CONFIRM, 4'd0);
                    press(`KEY_NUM, enemy_crawling ? 4'd1 : 4'd5);  // HEAD / LEGS
                    press(`KEY_CONFIRM, 4'd0);
                end
            end
            check(guard_cnt < 200, "battle ends within 200 actions");
        end
    endtask

    task map_upkeep;
        begin
            if (hero_hunger >= 8'd60 && cnt_bread != 0)     use_item(4'd4);
            else if (hero_hunger >= 8'd60 && cnt_meat != 0) use_item(4'd5);
            if (hero_tox >= 8'd50 && cnt_vial != 0)         use_item(4'd6);
            if (hero_hp < 8'd90 && cnt_poppy != 0 && hero_tox < 8'd50) use_item(4'd2);
        end
    endtask

    task run_tour;
        begin
            spoils = 0; mimics = 0;
            fd = $fopen("sim/tour_moves.txt", "r");
            if (fd == 0) fd = $fopen("funger_terminal/sim/tour_moves.txt", "r");
            if (fd == 0) begin
                $display("[FAIL] sim/tour_moves.txt not found");
                $fatal(1);
            end
            ch = $fgetc(fd);
            while (ch != -1 && game_state == `GS_MAP) begin
                case (ch)
                    "w": press(`KEY_UP,    4'd0);
                    "s": press(`KEY_DOWN,  4'd0);
                    "a": press(`KEY_LEFT,  4'd0);
                    "d": press(`KEY_RIGHT, 4'd0);
                    default: ;
                endcase
                if (game_state == `GS_CHEST_SCREEN) press(`KEY_CONFIRM, 4'd0);
                if (game_state == `GS_BATTLE) fight;
                if (game_state == `GS_MAP) map_upkeep;
                check(kills == spoils, "kill counter equals fights won");
                check(keys <= 2'd3, "keys never above 3");
                ch = $fgetc(fd);
            end
            $fclose(fd);
        end
    endtask

    initial begin
        foe_tiles = 720'd0; chest_tiles = 720'd0;      // idx = 36*y + x (§3.2)
        foe_tiles[2*36+14]  = 1; foe_tiles[6*36+10]  = 1; foe_tiles[7*36+20]  = 1;
        foe_tiles[4*36+28]  = 1; foe_tiles[11*36+14] = 1; foe_tiles[11*36+24] = 1;
        foe_tiles[15*36+8]  = 1; foe_tiles[15*36+20] = 1;
        foe_tiles[6*36+34]  = 1; foe_tiles[14*36+34] = 1;
        chest_tiles[2*36+8]   = 1; chest_tiles[3*36+22]  = 1; chest_tiles[11*36+6]  = 1;
        chest_tiles[11*36+18] = 1; chest_tiles[10*36+28] = 1; chest_tiles[17*36+12] = 1;
        chest_tiles[17*36+26] = 1;

        won = 0;
        for (s = 1; s <= MAX_SEEDS && !won; s = s + 1) begin
            start_game(nth_seed(s), 1'b0, 4'd1);
            check(hero_hp == hero_max_hp && keys == 0, "expedition starts fresh");
            run_tour;
            if (is_victory) begin
                won = 1;
                $display("  seed %0d: kills=%0d mimics=%0d chests=%0d keys=%0d steps=%0d gate=(%0d,%0d) hp=%0d",
                         s, kills, mimics, chests_looted, keys, step_count, pos_x, pos_y, hero_hp);
                check((cleared_mask & foe_tiles) == foe_tiles,     "all 10 map monsters cleared");
                check((cleared_mask & chest_tiles) == chest_tiles, "all 7 chests cleared");
                check(kills == 10 + mimics, "kills == 10 map monsters + Mimic");
                check(mimics <= 1,          "at most one Mimic");
                check(chests_looted == 7,   "chests_looted == 7");
                check(keys == 2'd3,         "3 of 3 keys");
                check(pos_x == 35 && (pos_y == 6 || pos_y == 14), "hero stands on a gate");
            end else begin
                $display("  seed %0d: no win (state=%0d kills=%0d pos=%0d,%0d killer=%0d)",
                         s, game_state, kills, pos_x, pos_y, killer_id);
                check(is_game_over, "a lost run ends in GAME OVER, not stuck");
            end
        end
        check(won == 1, "a full clear is reachable");
        finish_test("tb_full_map_victory");
    end

endmodule
