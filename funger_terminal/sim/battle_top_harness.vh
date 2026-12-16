// ============================================================================
// battle_top_harness.vh - shared body of the system testbenches (FIX_PLAN §7.2)
// `include inside a module. Instantiates battle_top and gives key-press helpers.
// The testbench sees battle_top through its output ports only (R4) and uses no
// $random (R2): random keys come from the local LFSR below.
// ============================================================================

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg [31:0] seed = 32'h5A82_7999;
    always #5 clk = ~clk;

    // Key handshake to battle_top
    reg        key_valid = 1'b0;
    reg  [3:0] key_cmd   = 4'd0;
    reg  [3:0] key_num   = 4'd0;
    wire       ready;

    // State outputs
    wire [3:0]   game_state;
    wire [1:0]   cmenu_mode;
    wire [2:0]   menu_cursor;
    wire [3:0]   sel_hero_id;
    wire         coin_prompt, coin_cursor, coin_result_valid, coin_heads_won;
    wire         is_hard_mode;

    // Hero outputs
    wire [3:0]   hero_id;
    wire [7:0]   hero_hp, hero_max_hp, hero_mind, hero_max_mind, hero_hunger;
    wire [7:0]   hero_tox, hero_max_tox, hero_atk, hero_def;
    wire [6:0]   hero_dodge;
    wire [3:0]   hero_bag_cap;
    wire [1:0]   stance;
    wire         hero_guard, hero_bleed, hero_poison;
    wire [4:0]   hero_limbs_ok; // {legs, arm_l, arm_r, torso, head}

    // Map outputs
    wire [5:0]   pos_x;
    wire [4:0]   pos_y;
    wire [9:0]   step_count;
    wire [3:0]   kills;
    wire [2:0]   chests_looted;
    wire [719:0] cleared_mask;

    // Enemy outputs
    wire [5:0]   enemy_id;
    wire [1:0]   enemy_arch;
    wire         enemy_elite;
    wire [7:0]   enemy_hp, enemy_max_hp, enemy_atk, enemy_def;
    wire [7:0]   limb_head, limb_torso, limb_arm_r, limb_arm_l, limb_legs;
    wire         enemy_crawling, enemy_disarmed;
    wire [3:0]   combat_turn;

    // Inventory outputs
    wire [7:0]   cnt_totem, cnt_poppy, cnt_herb, cnt_bread, cnt_meat, cnt_vial;
    wire [1:0]   keys;

    // Render cues
    wire [6:0]   event_code;
    wire [7:0]   event_arg0, event_arg1;
    wire [6:0]   loot_flags;
    wire [5:0]   killer_id;
    wire         is_victory, is_game_over;

    // Single DUT instantiation (Rule §6.6)
    battle_top dut (
        .clk              (clk),
        .rst_n            (rst_n),
        .seed             (seed),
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

    // ------------------------------------------------------------------------
    // Check bookkeeping
    // ------------------------------------------------------------------------
    integer checks = 0, fail_count = 0;

    task check;
        input          cond;
        input [8*72:1] what;
        begin
            checks = checks + 1;
            if (cond !== 1'b1) begin
                fail_count = fail_count + 1;
                $display("  [FAIL] %0s (state=%0d pos=%0d,%0d hp=%0d step=%0d)",
                         what, game_state, pos_x, pos_y, hero_hp, step_count);
            end
        end
    endtask

    task finish_test;
        input [8*32:1] name;
        begin
            if (fail_count == 0) begin
                $display("[PASS] %0s: %0d checks", name, checks);
                $finish;
            end else begin
                $display("[FAIL] %0s: %0d of %0d checks failed", name, fail_count, checks);
                $fatal(1);
            end
        end
    endtask

    // ------------------------------------------------------------------------
    // Key handshake
    // ------------------------------------------------------------------------
    localparam READY_LIMIT = 2000;   // clocks; a full enemy turn needs a few rolls
    integer ready_wait;
    integer max_ready_wait = 0;

    task wait_ready;
        begin
            ready_wait = 0;
            @(negedge clk);
            while (ready !== 1'b1 && ready_wait < READY_LIMIT) begin
                @(negedge clk);
                ready_wait = ready_wait + 1;
            end
            if (ready_wait > max_ready_wait) max_ready_wait = ready_wait;
            if (ready !== 1'b1) begin
                $display("[FAIL] deadlock: ready low for %0d clocks in game_state %0d", READY_LIMIT, game_state);
                $fatal(1);
            end
        end
    endtask

    // Press one key and wait until the game accepts the next one
    task press;
        input [3:0] c;
        input [3:0] n;
        begin
            wait_ready;
            key_cmd = c; key_num = n; key_valid = 1'b1;
            @(negedge clk);
            key_valid = 1'b0;
            wait_ready;
        end
    endtask

    task reset_game;
        input [31:0] new_seed;
        begin
            key_valid = 1'b0;
            seed      = new_seed;
            rst_n     = 1'b0;
            repeat (3) @(negedge clk);
            rst_n     = 1'b1;
            wait_ready;
        end
    endtask

    // n-th test seed. Plain 1,2,3... would give near-identical first rolls.
    function [31:0] nth_seed;
        input integer n;
        nth_seed = n * 32'h9E37_79B9;
    endfunction

    // Reset and walk Title -> Difficulty -> Hero Select -> Map
    task start_game;
        input [31:0] new_seed;
        input        hard;
        input [3:0]  hero;
        begin
            reset_game(new_seed);
            press(`KEY_NUM, 4'd1);
            press(`KEY_NUM, hard ? 4'd2 : 4'd1);
            press(`KEY_NUM, hero);
            press(`KEY_CONFIRM, 4'd0);
        end
    endtask

    // Open the pouch and use one row: 1 Totem 2 Poppy 3 Herb 4 Bread 5 Meat 6 Vial
    task use_item;
        input [3:0] menu_slot;
        begin
            if (game_state == `GS_BATTLE) begin
                press(`KEY_NUM, 4'd4);
                press(`KEY_CONFIRM, 4'd0);
            end else begin
                press(`KEY_POUCH, 4'd0);
            end
            press(`KEY_NUM, menu_slot);
            press(`KEY_CONFIRM, 4'd0);
            if (game_state == `GS_POUCH) press(`KEY_BACK, 4'd0);
        end
    endtask

    // ------------------------------------------------------------------------
    // Testbench-local LFSR (Galois, x^32+x^22+x^2+x+1). Not the game RNG.
    // ------------------------------------------------------------------------
    reg [31:0] tb_lfsr = 32'h1BAD_F00D;
    task tb_rand;
        begin
            repeat (8) tb_lfsr = {1'b0, tb_lfsr[31:1]} ^ (tb_lfsr[0] ? 32'h8020_0003 : 32'd0);
        end
    endtask
