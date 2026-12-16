// ============================================================================
// Unit Test: combat_resolver (tb_combat_resolver.v)  -- FIX_PLAN 7.1
//   Directed: Spectral floor 12, Armored floor 10, panic -25 %, Bloodlust,
//             Ale, 8 hero affinities, saturation at 255, failed flee, guard.
//   Sweep:    50 000 vectors from a tb-local LFSR (no $random) against a
//             reference model written here (same rules as FIX_PLAN 3.7/3.12).
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module tb_combat_resolver;

    reg  [3:0] hero_id;
    reg  [7:0] hero_hp, hero_max_hp, stance_eff_atk, stance_eff_def;
    reg        ale_buff_active, is_panic;
    reg  [7:0] enemy_atk, enemy_def;
    reg  [1:0] enemy_arch;
    reg        enemy_disarmed;
    reg  [2:0] atk_limb;
    reg        guard, item_used, flee_failed, is_lethal, half_atk_debuff;
    reg  [7:0] lfsr_val;

    wire [7:0] player_dmg, enemy_dmg, flee_penalty;

    combat_resolver dut (
        .hero_id(hero_id), .hero_hp(hero_hp), .hero_max_hp(hero_max_hp),
        .stance_eff_atk(stance_eff_atk), .stance_eff_def(stance_eff_def),
        .ale_buff_active(ale_buff_active), .is_panic(is_panic),
        .enemy_atk(enemy_atk), .enemy_def(enemy_def), .enemy_arch(enemy_arch),
        .enemy_disarmed(enemy_disarmed), .atk_limb(atk_limb),
        .guard(guard), .item_used(item_used), .flee_failed(flee_failed),
        .is_lethal(is_lethal), .half_atk_debuff(half_atk_debuff),
        .lfsr_val(lfsr_val),
        .player_dmg(player_dmg), .enemy_dmg(enemy_dmg), .flee_penalty(flee_penalty)
    );

    integer errors = 0, checks = 0, n;
    reg [31:0] lfsr = 32'h1234_5678;

    task check;
        input integer got;
        input integer expv;
        input [511:0] name;
        begin
            checks = checks + 1;
            if (got !== expv) begin
                errors = errors + 1;
                if (errors < 20)
                    $display("[FAIL] %0s : expected %0d, got %0d (hero %0d hp %0d/%0d atk %0d def %0d e_atk %0d e_def %0d arch %0d dis %0d limb %0d g %0d it %0d fl %0d le %0d half %0d lfsr %h)",
                             name, expv, got, hero_id, hero_hp, hero_max_hp, stance_eff_atk, stance_eff_def,
                             enemy_atk, enemy_def, enemy_arch, enemy_disarmed, atk_limb, guard, item_used,
                             flee_failed, is_lethal, half_atk_debuff, lfsr_val);
            end
        end
    endtask

    function integer sat;
        input integer v;
        begin sat = (v > 255) ? 255 : v; end
    endfunction

    // ---------------- Reference: player attack (3.7) ----------------
    function integer ref_player;
        input integer dummy;
        integer a, raw, d;
        begin
            a = stance_eff_atk;
            if (hero_id == 4 && hero_hp * 3 <= hero_max_hp) a = sat(a + (a >> 1));
            if (ale_buff_active)                             a = sat(a + (a >> 1));
            raw = (a == 0) ? 20 : a;
            raw = (raw > (enemy_def >> 1)) ? raw - (enemy_def >> 1) : 2;
            if (raw < 2) raw = 2;
            if (atk_limb == `LIMB_HEAD) raw = sat(raw + (raw >> 1));
            if (enemy_arch == `ARCHETYPE_SPECTRAL) raw = 0;
            else if (enemy_arch == `ARCHETYPE_ARMORED) raw = 2;
            if (lfsr_val[3:0] == 4'hF) raw = sat(raw + (raw >> 1));
            d = raw;
            if (enemy_arch == `ARCHETYPE_SPECTRAL && d < 12) begin d = a >> 1; if (d < 12) d = 12; end
            else if (enemy_arch == `ARCHETYPE_ARMORED && d < 10) begin d = a >> 2; if (d < 10) d = 10; end
            if (is_panic) d = d - (d >> 2);
            ref_player = d;
        end
    endfunction

    // ---------------- Reference: enemy strike (3.12) ----------------
    function integer ref_pen;
        input integer dummy;
        integer p;
        begin
            if (flee_failed) begin
                p = (hero_hp * 77) >> 8;
                if (p == 0 && hero_hp > 0) p = 1;
            end else p = 0;
            ref_pen = p;
        end
    endfunction

    function integer ref_enemy;
        input integer dummy;
        integer ea, raw, eff, d, pen;
        begin
            ea = half_atk_debuff ? (((enemy_atk >> 1) < 4) ? 4 : (enemy_atk >> 1)) : enemy_atk;
            if (ea == 0) ea = 20;
            if (is_lethal)            raw = sat(ea + 25);
            else if (enemy_disarmed) begin raw = ea >> 2; if (raw < 2) raw = 2; end
            else if (ea > (stance_eff_def >> 1)) begin raw = ea - (stance_eff_def >> 1); if (raw < 2) raw = 2; end
            else raw = 2;
            eff = (lfsr_val[7:4] == 4'h0 && !is_lethal) ? sat(raw + (raw >> 1)) : raw;
            pen = ref_pen(0);
            if (guard) begin
                if (enemy_disarmed) d = raw;
                else begin d = eff >> 2; if (d == 0 && eff > 0) d = 1; end
            end else if (item_used || flee_failed) d = sat(eff + pen);
            else d = eff;
            case (hero_id)
                2: d = d - (d >> 2) - (d >> 3);
                3: d = sat(d + (d >> 2));
                4: d = d - (d >> 3);
                6: d = d - (d >> 3);
                7: d = d - (d >> 2);
                8: d = sat(d + (d >> 2));
                default: ;
            endcase
            if (d < 2) d = 2;
            ref_enemy = d;
        end
    endfunction

    task defaults;
        begin
            hero_id = 4'd1; hero_hp = 8'd100; hero_max_hp = 8'd150;
            stance_eff_atk = 8'd30; stance_eff_def = 8'd20;
            ale_buff_active = 0; is_panic = 0;
            enemy_atk = 8'd30; enemy_def = 8'd10; enemy_arch = `ARCHETYPE_NORMAL; enemy_disarmed = 0;
            atk_limb = `LIMB_TORSO; guard = 0; item_used = 0; flee_failed = 0; is_lethal = 0;
            half_atk_debuff = 0; lfsr_val = 8'h11;
        end
    endtask

    initial begin
        defaults; #1;

        // ---------------- Directed ----------------
        check(player_dmg, 25, "baseline player 30 - 10>>1");
        check(enemy_dmg, 20, "baseline enemy 30 - 20>>1 (Cahara no affinity)");

        enemy_arch = `ARCHETYPE_SPECTRAL; stance_eff_atk = 8'd10; #1;
        check(player_dmg, 12, "Spectral floor 12");
        stance_eff_atk = 8'd60; #1;
        check(player_dmg, 30, "Spectral eff_a>>1 when > 12");
        enemy_arch = `ARCHETYPE_ARMORED; stance_eff_atk = 8'd10; #1;
        check(player_dmg, 10, "Armored floor 10");
        stance_eff_atk = 8'd80; #1;
        check(player_dmg, 20, "Armored eff_a>>2 when > 10");
        defaults;

        is_panic = 1; stance_eff_atk = 8'd45; enemy_def = 8'd10; #1;   // 40 -> 30
        check(player_dmg, 30, "Panic -25 %");
        defaults;

        hero_id = 4'd4; hero_hp = 8'd50; hero_max_hp = 8'd150; stance_eff_atk = 8'd40; enemy_def = 8'd0; #1;
        check(player_dmg, 60, "Bloodlust at hp*3 <= max");
        hero_hp = 8'd51; #1;
        check(player_dmg, 40, "No Bloodlust at hp*3 > max");
        hero_hp = 8'd50; ale_buff_active = 1; #1;
        check(player_dmg, 90, "Bloodlust + Ale stack (40 -> 60 -> 90)");
        stance_eff_atk = 8'd200; #1;
        check(player_dmg, 255, "Bloodlust + Ale saturate at 255");
        defaults;

        hero_id = 4'd5; ale_buff_active = 1; stance_eff_atk = 8'd40; enemy_def = 8'd0; #1;
        check(player_dmg, 60, "Ale +50 %");
        defaults;

        // Hero affinities on raw 40 (enemy atk 50, def 20 -> 40)
        enemy_atk = 8'd50; stance_eff_def = 8'd20;
        hero_id = 4'd1; #1; check(enemy_dmg, 40, "affinity Cahara");
        hero_id = 4'd2; #1; check(enemy_dmg, 25, "affinity D'arce -37.5 %");
        hero_id = 4'd3; #1; check(enemy_dmg, 50, "affinity Enki +25 %");
        hero_id = 4'd4; #1; check(enemy_dmg, 35, "affinity Ragnvaldr -12.5 %");
        hero_id = 4'd5; #1; check(enemy_dmg, 40, "affinity Le'garde");
        hero_id = 4'd6; #1; check(enemy_dmg, 35, "affinity Moonless -12.5 %");
        hero_id = 4'd7; #1; check(enemy_dmg, 30, "affinity The Girl -25 %");
        hero_id = 4'd8; #1; check(enemy_dmg, 50, "affinity Nas'hrah +25 %");
        enemy_atk = 8'd250; stance_eff_def = 8'd0; is_lethal = 1; #1;
        check(enemy_dmg, 255, "Nas'hrah +25 % saturates at 255");
        defaults;

        guard = 1; enemy_atk = 8'd50; stance_eff_def = 8'd20; #1;
        check(enemy_dmg, 10, "Guard 40 -> 10");
        enemy_disarmed = 1; #1;
        check(enemy_dmg, 12, "Guard vs disarmed: max(2, 50>>2) = 12 (no stack)");
        defaults;

        flee_failed = 1; hero_hp = 8'd100; enemy_atk = 8'd30; stance_eff_def = 8'd20; #1;
        check(flee_penalty, 30, "flee penalty 100 -> 30");
        check(enemy_dmg, 50, "failed flee: 20 + 30");
        flee_failed = 0; item_used = 1; #1;
        check(flee_penalty, 0, "item: no penalty");
        check(enemy_dmg, 20, "item: free hit");
        defaults;

        half_atk_debuff = 1; enemy_atk = 8'd6; stance_eff_def = 8'd0; #1;
        check(enemy_dmg, 4, "half ATK debuff floor 4");
        enemy_atk = 8'd60; #1;
        check(enemy_dmg, 30, "half ATK debuff 60 -> 30");
        defaults;

        stance_eff_atk = 8'd1; enemy_def = 8'd255; #1;
        check(player_dmg, 2, "min 2 player");
        enemy_atk = 8'd1; stance_eff_def = 8'd255; #1;
        check(enemy_dmg, 2, "min 2 enemy");
        defaults;

        // ---------------- Random sweep vs reference ----------------
        for (n = 0; n < 50000; n = n + 1) begin
            lfsr = {lfsr[30:0], lfsr[31] ^ lfsr[21] ^ lfsr[1] ^ lfsr[0]};
            lfsr = {lfsr[30:0], lfsr[31] ^ lfsr[21] ^ lfsr[1] ^ lfsr[0]} ^ (n * 32'h9E37_79B9);
            hero_id         = 4'd1 + (lfsr[2:0]);
            hero_max_hp     = lfsr[15:8] | 8'd1;
            hero_hp         = lfsr[23:16] % (hero_max_hp + 1);
            stance_eff_atk  = lfsr[31:24];
            stance_eff_def  = lfsr[11:4];
            ale_buff_active = lfsr[3];
            is_panic        = lfsr[4];
            enemy_atk       = lfsr[27:20];
            enemy_def       = lfsr[19:12];
            enemy_arch      = lfsr[6:5];
            enemy_disarmed  = lfsr[7];
            atk_limb        = lfsr[10:8] % 5;
            guard           = lfsr[13] & lfsr[14];
            item_used       = lfsr[15] & lfsr[16];
            flee_failed     = !item_used & lfsr[17] & lfsr[18];
            is_lethal       = lfsr[19] & lfsr[20] & !enemy_disarmed & !guard;
            half_atk_debuff = lfsr[21];
            lfsr_val        = lfsr[29:22];
            #1;
            check(player_dmg,   ref_player(0), "sweep player_dmg");
            check(enemy_dmg,    ref_enemy(0),  "sweep enemy_dmg");
            check(flee_penalty, ref_pen(0),    "sweep flee_penalty");
        end

        $display("--------------------------------------------------------");
        if (errors == 0)
            $display(">>> tb_combat_resolver: ALL %0d CHECKS PASSED <<<", checks);
        else
            $fatal(1, ">>> tb_combat_resolver: %0d / %0d CHECKS FAILED <<<", errors, checks);
        $finish;
    end

endmodule
