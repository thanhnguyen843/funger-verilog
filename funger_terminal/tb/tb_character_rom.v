// ============================================================================
// Testbench: tb_character_rom.v
// Checks 8 characters x 2 difficulty modes, every output port, plus the
// fallback profile for unknown IDs. Expected values are literal tables
// (independent from the shift-based formulas used in the RTL).
// ============================================================================

`timescale 1ns / 1ps

module tb_character_rom;

    reg  [3:0] char_id;
    reg        is_hard_mode;
    wire [7:0] char_hp;
    wire [7:0] char_atk;
    wire [7:0] char_def;
    wire [6:0] char_dodge;
    wire [7:0] char_max_tox;
    wire [3:0] char_bag_cap;
    wire [7:0] char_max_mind;

    character_rom dut (
        .char_id       (char_id),
        .is_hard_mode  (is_hard_mode),
        .char_hp       (char_hp),
        .char_atk      (char_atk),
        .char_def      (char_def),
        .char_dodge    (char_dodge),
        .char_max_tox  (char_max_tox),
        .char_bag_cap  (char_bag_cap),
        .char_max_mind (char_max_mind)
    );

    // Expected tables, index 1..8 (Hard = base stats)
    reg [7:0] t_hp_hard   [1:8];
    reg [7:0] t_atk_hard  [1:8];
    reg [7:0] t_def_hard  [1:8];
    // Expected tables, index 1..8 (Normal = precomputed literals)
    reg [7:0] t_hp_norm   [1:8];
    reg [7:0] t_atk_norm  [1:8];
    reg [7:0] t_def_norm  [1:8];
    // Mode-independent tables
    reg [6:0] t_dodge     [1:8];
    reg [7:0] t_max_tox   [1:8];
    reg [3:0] t_bag_cap   [1:8];
    reg [7:0] t_max_mind  [1:8];

    reg [7:0] e_hp, e_atk, e_def, e_tox, e_mind;
    reg [6:0] e_dodge;
    reg [3:0] e_bag;

    integer i;
    integer m;
    integer fail_count;
    integer check_count;

    initial begin
        // Hard (base) values
        t_hp_hard[1] = 8'd125; t_atk_hard[1] = 8'd22; t_def_hard[1] = 8'd14;
        t_hp_hard[2] = 8'd145; t_atk_hard[2] = 8'd20; t_def_hard[2] = 8'd20;
        t_hp_hard[3] = 8'd95;  t_atk_hard[3] = 8'd32; t_def_hard[3] = 8'd16;
        t_hp_hard[4] = 8'd155; t_atk_hard[4] = 8'd26; t_def_hard[4] = 8'd12;
        t_hp_hard[5] = 8'd130; t_atk_hard[5] = 8'd24; t_def_hard[5] = 8'd16;
        t_hp_hard[6] = 8'd115; t_atk_hard[6] = 8'd28; t_def_hard[6] = 8'd16;
        t_hp_hard[7] = 8'd105; t_atk_hard[7] = 8'd20; t_def_hard[7] = 8'd26;
        t_hp_hard[8] = 8'd90;  t_atk_hard[8] = 8'd36; t_def_hard[8] = 8'd14;

        // Normal values: HP + HP>>2, ATK + ATK>>1, DEF + DEF>>1 (hand computed)
        t_hp_norm[1] = 8'd156; t_atk_norm[1] = 8'd33; t_def_norm[1] = 8'd21;
        t_hp_norm[2] = 8'd181; t_atk_norm[2] = 8'd30; t_def_norm[2] = 8'd30;
        t_hp_norm[3] = 8'd118; t_atk_norm[3] = 8'd48; t_def_norm[3] = 8'd24;
        t_hp_norm[4] = 8'd193; t_atk_norm[4] = 8'd39; t_def_norm[4] = 8'd18;
        t_hp_norm[5] = 8'd162; t_atk_norm[5] = 8'd36; t_def_norm[5] = 8'd24;
        t_hp_norm[6] = 8'd143; t_atk_norm[6] = 8'd42; t_def_norm[6] = 8'd24;
        t_hp_norm[7] = 8'd131; t_atk_norm[7] = 8'd30; t_def_norm[7] = 8'd39;
        t_hp_norm[8] = 8'd112; t_atk_norm[8] = 8'd54; t_def_norm[8] = 8'd21;

        // Dodge
        t_dodge[1] = 7'd25; t_dodge[2] = 7'd5;  t_dodge[3] = 7'd10; t_dodge[4] = 7'd5;
        t_dodge[5] = 7'd15; t_dodge[6] = 7'd30; t_dodge[7] = 7'd35; t_dodge[8] = 7'd15;
        // Max toxicity
        t_max_tox[1] = 8'd100; t_max_tox[2] = 8'd100; t_max_tox[3] = 8'd100; t_max_tox[4] = 8'd150;
        t_max_tox[5] = 8'd100; t_max_tox[6] = 8'd100; t_max_tox[7] = 8'd100; t_max_tox[8] = 8'd100;
        // Bag capacity
        t_bag_cap[1] = 4'd10; t_bag_cap[2] = 4'd5; t_bag_cap[3] = 4'd5; t_bag_cap[4] = 4'd5;
        t_bag_cap[5] = 4'd5;  t_bag_cap[6] = 4'd5; t_bag_cap[7] = 4'd5; t_bag_cap[8] = 4'd5;
        // Max mind
        t_max_mind[1] = 8'd100; t_max_mind[2] = 8'd100; t_max_mind[3] = 8'd130; t_max_mind[4] = 8'd100;
        t_max_mind[5] = 8'd100; t_max_mind[6] = 8'd100; t_max_mind[7] = 8'd100; t_max_mind[8] = 8'd150;

        fail_count  = 0;
        check_count = 0;
        char_id      = 4'd0;
        is_hard_mode = 1'b0;
        #10;

        // ---- 8 characters x 2 modes ----
        for (i = 1; i <= 8; i = i + 1) begin
            for (m = 0; m < 2; m = m + 1) begin
                char_id      = i[3:0];
                is_hard_mode = m[0];
                #10;

                if (m == 1) begin
                    e_hp  = t_hp_hard[i];
                    e_atk = t_atk_hard[i];
                    e_def = t_def_hard[i];
                end else begin
                    e_hp  = t_hp_norm[i];
                    e_atk = t_atk_norm[i];
                    e_def = t_def_norm[i];
                end
                e_dodge = t_dodge[i];
                e_tox   = t_max_tox[i];
                e_bag   = t_bag_cap[i];
                e_mind  = t_max_mind[i];

                check_count = check_count + 7;

                if (char_hp !== e_hp) begin
                    fail_count = fail_count + 1;
                    $display("[FAIL] id=%0d hard=%0d char_hp: got %0d, expected %0d", i, m, char_hp, e_hp);
                end
                if (char_atk !== e_atk) begin
                    fail_count = fail_count + 1;
                    $display("[FAIL] id=%0d hard=%0d char_atk: got %0d, expected %0d", i, m, char_atk, e_atk);
                end
                if (char_def !== e_def) begin
                    fail_count = fail_count + 1;
                    $display("[FAIL] id=%0d hard=%0d char_def: got %0d, expected %0d", i, m, char_def, e_def);
                end
                if (char_dodge !== e_dodge) begin
                    fail_count = fail_count + 1;
                    $display("[FAIL] id=%0d hard=%0d char_dodge: got %0d, expected %0d", i, m, char_dodge, e_dodge);
                end
                if (char_max_tox !== e_tox) begin
                    fail_count = fail_count + 1;
                    $display("[FAIL] id=%0d hard=%0d char_max_tox: got %0d, expected %0d", i, m, char_max_tox, e_tox);
                end
                if (char_bag_cap !== e_bag) begin
                    fail_count = fail_count + 1;
                    $display("[FAIL] id=%0d hard=%0d char_bag_cap: got %0d, expected %0d", i, m, char_bag_cap, e_bag);
                end
                if (char_max_mind !== e_mind) begin
                    fail_count = fail_count + 1;
                    $display("[FAIL] id=%0d hard=%0d char_max_mind: got %0d, expected %0d", i, m, char_max_mind, e_mind);
                end
            end
        end

        // ---- Fallback profile: IDs 0 and 9..15, both modes ----
        for (i = 0; i < 8; i = i + 1) begin
            for (m = 0; m < 2; m = m + 1) begin
                if (i == 0) char_id = 4'd0;
                else        char_id = 4'd8 + i[3:0];
                is_hard_mode = m[0];
                #10;

                if (m == 1) begin
                    e_hp = 8'd110; e_atk = 8'd20; e_def = 8'd14;
                end else begin
                    e_hp = 8'd137; e_atk = 8'd30; e_def = 8'd21;
                end

                check_count = check_count + 7;

                if (char_hp !== e_hp) begin
                    fail_count = fail_count + 1;
                    $display("[FAIL] fallback id=%0d hard=%0d char_hp: got %0d, expected %0d", char_id, m, char_hp, e_hp);
                end
                if (char_atk !== e_atk) begin
                    fail_count = fail_count + 1;
                    $display("[FAIL] fallback id=%0d hard=%0d char_atk: got %0d, expected %0d", char_id, m, char_atk, e_atk);
                end
                if (char_def !== e_def) begin
                    fail_count = fail_count + 1;
                    $display("[FAIL] fallback id=%0d hard=%0d char_def: got %0d, expected %0d", char_id, m, char_def, e_def);
                end
                if (char_dodge !== 7'd10) begin
                    fail_count = fail_count + 1;
                    $display("[FAIL] fallback id=%0d hard=%0d char_dodge: got %0d, expected 10", char_id, m, char_dodge);
                end
                if (char_max_tox !== 8'd100) begin
                    fail_count = fail_count + 1;
                    $display("[FAIL] fallback id=%0d hard=%0d char_max_tox: got %0d, expected 100", char_id, m, char_max_tox);
                end
                if (char_bag_cap !== 4'd5) begin
                    fail_count = fail_count + 1;
                    $display("[FAIL] fallback id=%0d hard=%0d char_bag_cap: got %0d, expected 5", char_id, m, char_bag_cap);
                end
                if (char_max_mind !== 8'd100) begin
                    fail_count = fail_count + 1;
                    $display("[FAIL] fallback id=%0d hard=%0d char_max_mind: got %0d, expected 100", char_id, m, char_max_mind);
                end
            end
        end

        $display("[TB_CHARACTER_ROM] checks=%0d, fail_count=%0d", check_count, fail_count);
        if (fail_count != 0) begin
            $display("[TB_CHARACTER_ROM] RESULT: FAILED");
            $fatal(1, "tb_character_rom: %0d check(s) failed", fail_count);
        end else begin
            $display("[TB_CHARACTER_ROM] RESULT: ALL TESTS PASSED");
        end
        $finish;
    end

endmodule