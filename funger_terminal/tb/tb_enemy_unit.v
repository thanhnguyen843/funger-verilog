// ============================================================================
// Unit Test: enemy_unit (tb_enemy_unit.v)  -- FIX_PLAN 7.1
//   - limb init for T = 0, 50, 100, 150, 255 (and every T 0..255) vs 3.6
//   - each limb hit rule (3.8)
//   - L-arm DEF drop happens only once (P14)
//   - crawling -> head execute
//   - skill damage, coin parry, set_* strobes
// Compares port values only. Non-zero exit on any failure.
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module tb_enemy_unit;

    reg clk = 1'b0, rst_n = 1'b0;
    always #5 clk = ~clk;

    reg        load_en = 0;
    reg  [5:0] load_id = 0;
    reg        load_elite = 0, load_drops_key = 0;
    reg  [7:0] rom_hp = 0, rom_atk = 0, rom_def = 0;
    reg  [1:0] rom_arch = 0;
    reg        hit_en = 0;
    reg  [2:0] hit_limb = 0;
    reg  [7:0] hit_dmg = 0;
    reg        skill_dmg_en = 0;
    reg  [7:0] skill_dmg = 0;
    reg        set_atk_en = 0, set_def_en = 0, set_arch_en = 0, set_crawl = 0;
    reg  [7:0] set_atk = 0, set_def = 0;
    reg  [1:0] set_arch = 0;
    reg        coin_parry = 0;

    wire [5:0] id;
    wire       elite, drops_key;
    wire [7:0] hp, max_hp, atk, def;
    wire [1:0] arch;
    wire [7:0] head, torso, arm_r, arm_l, legs;
    wire       crawling, disarmed, l_arm_broken;
    wire       hit_breaks_limb, hit_kills;

    enemy_unit dut (
        .clk(clk), .rst_n(rst_n),
        .load_en(load_en), .load_id(load_id), .load_elite(load_elite), .load_drops_key(load_drops_key),
        .rom_hp(rom_hp), .rom_atk(rom_atk), .rom_def(rom_def), .rom_arch(rom_arch),
        .hit_en(hit_en), .hit_limb(hit_limb), .hit_dmg(hit_dmg),
        .skill_dmg_en(skill_dmg_en), .skill_dmg(skill_dmg),
        .set_atk_en(set_atk_en), .set_atk(set_atk),
        .set_def_en(set_def_en), .set_def(set_def),
        .set_arch_en(set_arch_en), .set_arch(set_arch),
        .set_crawl(set_crawl), .coin_parry(coin_parry),
        .id(id), .elite(elite), .drops_key(drops_key),
        .hp(hp), .max_hp(max_hp), .atk(atk), .def(def), .arch(arch),
        .head(head), .torso(torso), .arm_r(arm_r), .arm_l(arm_l), .legs(legs),
        .crawling(crawling), .disarmed(disarmed), .l_arm_broken(l_arm_broken),
        .hit_breaks_limb(hit_breaks_limb), .hit_kills(hit_kills)
    );

    integer errors = 0, checks = 0;
    integer t, e;

    task check;
        input integer got;
        input integer expv;
        input [511:0] name;
        begin
            checks = checks + 1;
            if (got !== expv) begin
                errors = errors + 1;
                $display("[FAIL] %0s : expected %0d, got %0d", name, expv, got);
            end
        end
    endtask

    function integer imax;
        input integer a, b;
        begin imax = (a > b) ? a : b; end
    endfunction

    task load;
        input [7:0] t_hp;
        input [7:0] t_atk;
        input [7:0] t_def;
        input [1:0] t_arch;
        begin
            @(negedge clk);
            rom_hp = t_hp; rom_atk = t_atk; rom_def = t_def; rom_arch = t_arch;
            load_id = 6'd7; load_elite = 1'b1; load_drops_key = 1'b1; load_en = 1'b1;
            @(negedge clk);
            load_en = 1'b0;
        end
    endtask

    task hit;
        input [2:0] limb;
        input [7:0] dmg;
        begin
            @(negedge clk);
            hit_limb = limb; hit_dmg = dmg; hit_en = 1'b1;
            @(negedge clk);
            hit_en = 1'b0;
        end
    endtask

    initial begin
        #12 rst_n = 1'b1;

        // ---------------- Limb init for every T ----------------
        for (t = 0; t < 256; t = t + 1) begin
            load(t[7:0], 8'd30, 8'd20, `ARCHETYPE_NORMAL);
            check(hp,    t,                                   "init hp");
            check(max_hp,t,                                   "init max_hp");
            check(head,  imax(t >> 2, 16),                    "init head");
            check(torso, imax((t >> 1) + (t >> 2), 40),       "init torso");
            check(arm_r, imax((t >> 2) + (t >> 3), 20),       "init arm_r");
            check(arm_l, imax((t >> 2) + (t >> 4), 18),       "init arm_l");
            check(legs,  imax((t >> 2) + (t >> 4), 18),       "init legs");
            check(crawling, 0, "init crawling"); check(disarmed, 0, "init disarmed");
            check(l_arm_broken, 0, "init l_arm_broken");
            check(id, 7, "init id"); check(elite, 1, "init elite"); check(drops_key, 1, "init drops_key");
        end
        // Spot values listed in the plan
        load(8'd150, 8'd30, 8'd20, `ARCHETYPE_NORMAL);
        check(head, 37, "T=150 head"); check(torso, 112, "T=150 torso");
        check(arm_r, 55, "T=150 arm_r"); check(arm_l, 46, "T=150 arm_l"); check(legs, 46, "T=150 legs");

        // ---------------- Head hit (not crawling) ----------------
        load(8'd200, 8'd30, 8'd20, `ARCHETYPE_NORMAL);     // head = 50
        hit(`LIMB_HEAD, 8'd10);
        check(head, 40, "head hit head"); check(hp, 190, "head hit hp");
        @(negedge clk); hit_limb = `LIMB_HEAD; hit_dmg = 8'd40; #1;
        check(hit_breaks_limb, 1, "preview decapitation"); check(hit_kills, 1, "preview decap kills");
        hit(`LIMB_HEAD, 8'd40);
        check(head, 0, "decapitation head"); check(hp, 0, "decapitation hp 0");

        // ---------------- Crawling -> head execute ----------------
        load(8'd200, 8'd30, 8'd20, `ARCHETYPE_NORMAL);
        @(negedge clk); set_crawl = 1'b1; @(negedge clk); set_crawl = 1'b0;
        check(crawling, 1, "set_crawl");
        hit(`LIMB_HEAD, 8'd1);
        check(head, 0, "execute head"); check(hp, 0, "execute hp");

        // ---------------- Torso ----------------
        load(8'd100, 8'd30, 8'd20, `ARCHETYPE_NORMAL);     // torso = 75
        hit(`LIMB_TORSO, 8'd20);
        check(torso, 55, "torso hit"); check(hp, 80, "torso hit hp");
        hit(`LIMB_TORSO, 8'd60);
        check(torso, 0, "torso 0"); check(hp, 0, "torso 0 -> hp 0");

        // ---------------- R-arm -> disarm ----------------
        load(8'd100, 8'd30, 8'd20, `ARCHETYPE_NORMAL);     // arm_r = 37
        hit(`LIMB_ARM_R, 8'd30);
        check(arm_r, 7, "rarm hit"); check(hp, 70, "rarm hp"); check(disarmed, 0, "not yet disarmed");
        hit(`LIMB_ARM_R, 8'd30);
        check(arm_r, 0, "rarm 0"); check(hp, 40, "rarm hp 2"); check(disarmed, 1, "disarmed");

        // ---------------- L-arm -> DEF -10 once (P14) ----------------
        load(8'd100, 8'd30, 8'd25, `ARCHETYPE_NORMAL);     // arm_l = 31
        hit(`LIMB_ARM_L, 8'd40);
        check(arm_l, 0, "larm 0"); check(def, 15, "guard break DEF 25 -> 15");
        check(l_arm_broken, 1, "l_arm_broken");
        hit(`LIMB_ARM_L, 8'd5);
        check(def, 15, "P14: second L-arm hit does NOT lower DEF again");
        check(hp, 55, "larm hp after two hits");
        load(8'd100, 8'd30, 8'd8, `ARCHETYPE_NORMAL);
        hit(`LIMB_ARM_L, 8'd200);
        check(def, 4, "guard break DEF <= 10 -> 4");

        // ---------------- Legs -> crawling ----------------
        load(8'd100, 8'd30, 8'd20, `ARCHETYPE_NORMAL);     // legs = 31
        hit(`LIMB_LEGS, 8'd10);
        check(legs, 21, "legs hit"); check(crawling, 0, "not crawling yet");
        hit(`LIMB_LEGS, 8'd30);
        check(legs, 0, "legs 0"); check(crawling, 1, "legs severed -> crawling");
        check(hp, 60, "legs hp");

        // ---------------- Skill damage / coin parry / set_* ----------------
        load(8'd100, 8'd30, 8'd20, `ARCHETYPE_ARMORED);
        @(negedge clk);
        skill_dmg_en = 1'b1; skill_dmg = 8'd44;
        set_arch_en = 1'b1; set_arch = `ARCHETYPE_NORMAL; set_def_en = 1'b1; set_def = 8'd12;
        set_atk_en = 1'b1; set_atk = 8'd4;
        @(negedge clk);
        skill_dmg_en = 0; set_arch_en = 0; set_def_en = 0; set_atk_en = 0;
        check(hp, 56, "skill dmg -> total HP only"); check(torso, 75, "skill dmg leaves limbs");
        check(arch, `ARCHETYPE_NORMAL, "set_arch"); check(def, 12, "set_def"); check(atk, 4, "set_atk");
        @(negedge clk); coin_parry = 1'b1; @(negedge clk); coin_parry = 1'b0;
        check(hp, 36, "coin parry -20");
        @(negedge clk); skill_dmg_en = 1'b1; skill_dmg = 8'd200; @(negedge clk); skill_dmg_en = 0;
        check(hp, 0, "skill dmg saturates at 0");

        // ---------------- Writes only on clock edge ----------------
        load(8'd100, 8'd30, 8'd20, `ARCHETYPE_NORMAL);
        @(posedge clk); #1;
        hit_limb = `LIMB_TORSO; hit_dmg = 8'd10; hit_en = 1'b1; #3;
        check(hp, 100, "no change before posedge");
        @(posedge clk); #1; hit_en = 1'b0;
        check(hp, 90, "change at posedge");

        $display("--------------------------------------------------------");
        if (errors == 0)
            $display(">>> tb_enemy_unit: ALL %0d CHECKS PASSED <<<", checks);
        else
            $fatal(1, ">>> tb_enemy_unit: %0d / %0d CHECKS FAILED <<<", errors, checks);
        $finish;
    end

endmodule
