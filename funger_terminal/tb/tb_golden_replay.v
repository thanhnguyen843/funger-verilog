// ============================================================================
// Golden-Trace Replay Testbench for Solo-RTL battle_top (FIX_PLAN §7.3)
// Owner: Member 5
// Feeds Phase 0 input files (+IN_FILE=sim/golden_solo_runN.in) into the new
// solo battle_top and writes exact 24-column CSV snapshots from output ports
// to +TRACE_OUT=<path> for diffing against sim/golden_solo_runN.log.
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"
`include "solo_rtl_defs.vh"

module tb_golden_replay;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;

    reg        key_valid = 1'b0;
    reg  [3:0] key_cmd   = 4'd0;
    reg  [3:0] key_num   = 4'd0;
    wire       ready;

    wire [3:0]   game_state;
    wire [1:0]   cmenu_mode;
    wire [2:0]   menu_cursor;
    wire [3:0]   sel_hero_id;
    wire         coin_prompt, coin_cursor, coin_result_valid, coin_heads_won;
    wire         is_hard_mode;
    wire [3:0]   hero_id;
    wire [7:0]   hero_hp, hero_max_hp, hero_mind, hero_max_mind, hero_hunger;
    wire [7:0]   hero_tox, hero_max_tox, hero_atk, hero_def;
    wire [6:0]   hero_dodge;
    wire [3:0]   hero_bag_cap;
    wire [1:0]   stance;
    wire         hero_guard, hero_bleed, hero_poison;
    wire [4:0]   hero_limbs_ok;
    wire [5:0]   pos_x;
    wire [4:0]   pos_y;
    wire [9:0]   step_count;
    wire [3:0]   kills;
    wire [2:0]   chests_looted;
    wire [719:0] cleared_mask;
    wire [5:0]   enemy_id;
    wire [1:0]   enemy_arch;
    wire         enemy_elite;
    wire [7:0]   enemy_hp, enemy_max_hp, enemy_atk, enemy_def;
    wire [7:0]   limb_head, limb_torso, limb_arm_r, limb_arm_l, limb_legs;
    wire         enemy_crawling, enemy_disarmed;
    wire [3:0]   combat_turn;
    wire [7:0]   cnt_totem, cnt_poppy, cnt_herb, cnt_bread, cnt_meat, cnt_vial;
    wire [1:0]   keys;
    wire [6:0]   event_code;
    wire [7:0]   event_arg0, event_arg1;
    wire [6:0]   loot_flags;
    wire [5:0]   killer_id;
    wire         is_victory, is_game_over;

    battle_top dut (
        .clk              (clk),
        .rst_n            (rst_n),
        .seed             (32'h5A82_7999),
        .key_valid        (key_valid),
        .key_cmd          (key_cmd),
        .key_num          (key_num),
        .ready            (ready),
        .game_state       (game_state),
        .cmenu_mode       (cmenu_mode),
        .menu_cursor      (menu_cursor),
        .sel_hero_id      (sel_hero_id),
        .coin_prompt      (coin_prompt),
        .coin_cursor      (coin_cursor),
        .coin_result_valid(coin_result_valid),
        .coin_heads_won   (coin_heads_won),
        .is_hard_mode     (is_hard_mode),
        .hero_id          (hero_id),
        .hero_hp          (hero_hp),
        .hero_max_hp      (hero_max_hp),
        .hero_mind        (hero_mind),
        .hero_max_mind    (hero_max_mind),
        .hero_hunger      (hero_hunger),
        .hero_tox         (hero_tox),
        .hero_max_tox     (hero_max_tox),
        .hero_atk         (hero_atk),
        .hero_def         (hero_def),
        .hero_dodge       (hero_dodge),
        .hero_bag_cap     (hero_bag_cap),
        .stance           (stance),
        .hero_guard       (hero_guard),
        .hero_bleed       (hero_bleed),
        .hero_poison      (hero_poison),
        .hero_limbs_ok    (hero_limbs_ok),
        .pos_x            (pos_x),
        .pos_y            (pos_y),
        .step_count       (step_count),
        .kills            (kills),
        .chests_looted    (chests_looted),
        .cleared_mask     (cleared_mask),
        .enemy_id         (enemy_id),
        .enemy_arch       (enemy_arch),
        .enemy_elite      (enemy_elite),
        .enemy_hp         (enemy_hp),
        .enemy_max_hp     (enemy_max_hp),
        .enemy_atk        (enemy_atk),
        .enemy_def        (enemy_def),
        .limb_head        (limb_head),
        .limb_torso       (limb_torso),
        .limb_arm_r       (limb_arm_r),
        .limb_arm_l       (limb_arm_l),
        .limb_legs        (limb_legs),
        .enemy_crawling   (enemy_crawling),
        .enemy_disarmed   (enemy_disarmed),
        .combat_turn      (combat_turn),
        .cnt_totem        (cnt_totem),
        .cnt_poppy        (cnt_poppy),
        .cnt_herb         (cnt_herb),
        .cnt_bread        (cnt_bread),
        .cnt_meat         (cnt_meat),
        .cnt_vial         (cnt_vial),
        .keys             (keys),
        .event_code       (event_code),
        .event_arg0       (event_arg0),
        .event_arg1       (event_arg1),
        .loot_flags       (loot_flags),
        .killer_id        (killer_id),
        .is_victory       (is_victory),
        .is_game_over     (is_game_over)
    );

    integer      in_fd, out_fd, scan_ret, watch_cnt;
    reg [1023:0] in_path, out_path;
    reg [127:0]  str_input;
    reg [3:0]    key_cmd_n, key_num_n;
    reg          ever_victory   = 1'b0;
    reg          ever_game_over = 1'b0;
    reg          ever_pity_key  = 1'b0;
    reg [3:0]    max_kills      = 4'd0;
    reg [1:0]    max_keys       = 2'd0;

    task send_key;
        input [3:0] c;
        input [3:0] n;
        begin
            @(negedge clk);
            key_cmd   = c;
            key_num   = n;
            key_valid = 1'b1;
            @(negedge clk);
            key_valid = 1'b0;
        end
    endtask

    task map_char;
        input  [7:0] ch;
        output [3:0] c;
        output [3:0] n;
        begin
            c = `KEY_ANY;
            n = 4'd0;
            case (ch)
                "w", "W", "k", "K": c = `KEY_UP;
                "s", "S", "j", "J": c = `KEY_DOWN;
                "a", "A":           c = `KEY_LEFT;
                "d", "D":           c = `KEY_RIGHT;
                "e", "E", " ":      c = `KEY_CONFIRM;
                "b", "B", "x", "X": c = `KEY_BACK;
                "i", "I":           c = `KEY_POUCH;
                "g", "G":           c = `KEY_GUIDE;
                "z", "Z":           c = `KEY_STANCE;
                "q", "Q":           c = `KEY_QUIT;
                "h", "H":           c = `KEY_HARD;
                "0": begin c = `KEY_NUM; n = 4'd0; end
                "1": begin c = `KEY_NUM; n = 4'd1; end
                "2": begin c = `KEY_NUM; n = 4'd2; end
                "3": begin c = `KEY_NUM; n = 4'd3; end
                "4": begin c = `KEY_NUM; n = 4'd4; end
                "5": begin c = `KEY_NUM; n = 4'd5; end
                "6": begin c = `KEY_NUM; n = 4'd6; end
                "7": begin c = `KEY_NUM; n = 4'd7; end
                "8": begin c = `KEY_NUM; n = 4'd8; end
                default: begin c = `KEY_ANY; n = 4'd0; end
            endcase
        end
    endtask

    task dump_row;
        begin
            if (is_victory)   ever_victory   = 1'b1;
            if (is_game_over) ever_game_over = 1'b1;
            if (event_code == `EV_VICTORY_SPOILS && loot_flags[`LOOT_BIT_PITY_KEY])
                ever_pity_key = 1'b1;
            if (kills > max_kills) max_kills = kills;
            if (keys  > max_keys)  max_keys  = keys;
            if (game_state >= `GS_MAP && game_state <= `GS_GAME_OVER) begin
                $fdisplay(out_fd, "%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",
                    step_count, game_state, pos_x, pos_y, hero_hp, hero_mind, hero_hunger, hero_tox,
                    keys, kills, chests_looted,
                    (game_state == `GS_BATTLE) ? enemy_id   : 6'd0,
                    (game_state == `GS_BATTLE) ? enemy_hp   : 8'd0,
                    (game_state == `GS_BATTLE) ? limb_head  : 8'd0,
                    (game_state == `GS_BATTLE) ? limb_torso : 8'd0,
                    (game_state == `GS_BATTLE) ? limb_arm_r : 8'd0,
                    (game_state == `GS_BATTLE) ? limb_arm_l : 8'd0,
                    (game_state == `GS_BATTLE) ? limb_legs  : 8'd0,
                    cnt_totem, cnt_poppy, cnt_herb, cnt_bread, cnt_meat, cnt_vial);
                $fflush(out_fd);
            end
        end
    endtask

    initial begin
        if ($value$plusargs("IN_FILE=%s", in_path))
            in_fd = $fopen(in_path, "r");
        else
            in_fd = 32'h80000000;

        if ($value$plusargs("TRACE_OUT=%s", out_path))
            out_fd = $fopen(out_path, "w");
        else
            out_fd = 32'h80000001;

        if (in_fd == 0 || out_fd == 0) begin
            $display("[FAIL] tb_golden_replay: failed to open input or trace file.");
            $fatal(1);
        end

        $fdisplay(out_fd, "step,state,x,y,hp,mind,hunger,tox,keys,kills,chests,enemy_id,enemy_hp,head,torso,arm_r,arm_l,legs,totem,poppy,herb,bread,meat,vial");

        #20 rst_n = 1'b1;
        while (game_state != `GS_QUIT) begin
            // Sample on falling edge to match tb_play.v (avoid posedge active/NBA race)
            watch_cnt = 0;
            @(negedge clk);
            while (ready !== 1'b1 && watch_cnt < 5000) begin
                @(negedge clk);
                watch_cnt = watch_cnt + 1;
            end
            if (ready !== 1'b1) begin
                $display("[FAIL] tb_golden_replay: ready timeout (deadlock) in state %0d", game_state);
                $fatal(1);
            end
            dump_row();
            scan_ret = $fscanf(in_fd, "%s", str_input);
            if (scan_ret <= 0) begin
                send_key(`KEY_QUIT, 4'd0);
            end else begin
                map_char(str_input[7:0], key_cmd_n, key_num_n);
                send_key(key_cmd_n, key_num_n);
            end
        end

        if (in_fd != 32'h80000000)  $fclose(in_fd);
        if (out_fd != 32'h80000001) $fclose(out_fd);
        if ($test$plusargs("EXPECT_VICTORY") && !ever_victory) begin
            $display("[FAIL] tb_golden_replay: expected GS_VICTORY but victory=0.");
            $fatal(1);
        end
        if ($test$plusargs("EXPECT_GAME_OVER") && !ever_game_over) begin
            $display("[FAIL] tb_golden_replay: expected GS_GAME_OVER but game_over=0.");
            $fatal(1);
        end
        if ($test$plusargs("EXPECT_PITY_KEY") && !ever_pity_key) begin
            $display("[FAIL] tb_golden_replay: expected Pity Safety Net Key but pity_key=0.");
            $fatal(1);
        end
        $display("[PASS] tb_golden_replay completed cleanly (victory=%0d, game_over=%0d, pity_key=%0d, max_kills=%0d, max_keys=%0d).",
                 ever_victory, ever_game_over, ever_pity_key, max_kills, max_keys);
        $finish;
    end

endmodule
