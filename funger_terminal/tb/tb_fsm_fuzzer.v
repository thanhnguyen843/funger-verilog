// ============================================================================
// tb_fsm_fuzzer.v - 50 000 random keys into battle_top (FIX_PLAN §7.2)
// Keys come from the testbench LFSR (no $random). After every key:
//   state is known and defined, hero is on an open tile, HP <= max HP,
//   keys <= 3, and `ready` came back (wait_ready fails the test on deadlock).
// Every clock: no X/Z on the main ports. Finished games restart with the next
// hero and mode, so all 8 heroes are covered. Coverage is checked at the end.
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"
`include "solo_rtl_defs.vh"

module tb_fsm_fuzzer;

    `include "battle_top_harness.vh"

    localparam N_KEYS = 50000;

    integer k, games, i;
    reg [10:0] seen;        // one bit per game_state
    reg [3:0]  kc, kn;
    integer    x_errors;

    // Independent copy of the map rules: only the position is taken from the DUT
    wire [2:0] tile_here;
    map_rom u_ref_map (.in_x(pos_x), .in_y(pos_y), .out_tile(tile_here), .out_obstacle());

    always @(negedge clk) if (rst_n) begin
        if ((^{game_state, ready, hero_hp, hero_max_hp, hero_mind, hero_hunger, hero_tox,
               hero_atk, hero_def, keys, pos_x, pos_y, step_count, kills, chests_looted,
               cnt_totem, cnt_poppy, cnt_herb, cnt_bread, cnt_meat, cnt_vial,
               event_code, cleared_mask}) === 1'bx) begin
            x_errors = x_errors + 1;
            if (x_errors < 5) $display("  [FAIL] X/Z on a port in state %b", game_state);
        end
    end

    initial begin
        seen = 0; games = 0; x_errors = 0;
        reset_game(32'h5A82_7999);
        for (k = 0; k < N_KEYS; k = k + 1) begin
            if (game_state <= `GS_QUIT) seen[game_state] = 1'b1;
            // QUIT is a dead end: start again. GS_MAP steps far more than menus.
            if (game_state == `GS_QUIT) begin
                games = games + 1;
                tb_rand;
                reset_game(tb_lfsr);
            end
            tb_rand;
            kc = tb_lfsr[3:0];
            // Keep games alive long enough to reach combat: QUIT 1 time in 16
            if (kc == `KEY_QUIT && tb_lfsr[7:4] != 4'd0) kc = `KEY_RIGHT;
            // 14 and 15 are unused codes: sent on purpose, must be harmless
            kn = tb_lfsr[11:8];
            // In a battle, play a usable key more often
            if (game_state == `GS_BATTLE && tb_lfsr[13:12] != 2'd0) begin
                kc = tb_lfsr[14] ? `KEY_CONFIRM : `KEY_NUM;
                kn = {1'b0, tb_lfsr[10:8]};
            end
            press(kc, kn);

            check(game_state <= `GS_QUIT, "game_state is a defined code");
            check(hero_hp <= hero_max_hp, "HP never above max");
            check(keys <= 2'd3,           "keys never above 3");
            if (game_state >= `GS_MAP && game_state <= `GS_GAME_OVER) begin
                check(pos_x < 36 && pos_y < 20 && tile_here != `TILE_WALL, "hero is never inside a wall");
                check(hero_mind <= hero_max_mind && hero_hunger <= 100 && hero_tox <= hero_max_tox,
                      "Mind / Hunger / Tox stay in range");
                // The death check runs at the end of the turn (§3.12), so 0 HP may
                // still show on a coin screen; it must never reach a menu or the map.
                check(hero_hp != 0 || is_game_over || coin_prompt || coin_result_valid,
                      "no menu or map control at 0 HP");
            end
        end
        check(x_errors == 0, "no X/Z on any checked port");
        for (i = 0; i <= 10; i = i + 1)
            if (i != `GS_VICTORY)      // random play does not clear the map
                check(seen[i], "fuzzer visited every other game_state");
        check(games > 20, "many games were played");
        $display("  keys=%0d games=%0d states_seen=%b longest_wait=%0d clocks",
                 N_KEYS, games, seen, max_ready_wait);
        finish_test("tb_fsm_fuzzer");
    end

endmodule
