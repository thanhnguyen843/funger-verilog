// ============================================================================
// Unit Test: skill_unit (tb_skill_unit.v)  -- FIX_PLAN 7.1
// All 32 skills: requirement met and not met, each output field (FIX_PLAN 3.9).
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module tb_skill_unit;

    reg  [3:0] hero_id = 4'd1;
    reg  [1:0] skill_idx = 2'd0;
    reg  [7:0] mind = 8'd100, hp = 8'd100, max_hp = 8'd150;
    reg  [1:0] enemy_arch = `ARCHETYPE_NORMAL;
    reg  [7:0] enemy_atk = 8'd30, enemy_def = 8'd20;
    reg        crawling = 1'b0, ale_buff_active = 1'b0;
    reg  [6:0] rand_pct = 7'd10;
    reg  [7:0] cnt_poppy = 8'd2, cnt_bread = 8'd2;
    reg  [3:0] bag_cap = 4'd5;

    wire       ok, turn_used, needs_rng, escape;
    wire       mind_sub_en, mind_add_en, hp_we, tox_add_en, hunger_add_en, hunger_sub_en;
    wire [7:0] mind_sub_val, mind_add_val, hp_new, tox_add_val, hunger_add_val, hunger_sub_val;
    wire       enemy_dmg_en, set_atk_en, set_def_en, set_arch_en;
    wire [7:0] enemy_dmg, new_atk, new_def;
    wire [1:0] new_arch;
    wire       set_guard, set_crawl, set_scent, set_girl_dodge, set_half_debuff, set_ale_en;
    wire [2:0] ale_val;
    wire       item_gain_en;
    wire [3:0] item_gain_type;

    skill_unit dut (
        .hero_id(hero_id), .skill_idx(skill_idx), .mind(mind), .hp(hp), .max_hp(max_hp),
        .enemy_arch(enemy_arch), .enemy_atk(enemy_atk), .enemy_def(enemy_def),
        .crawling(crawling), .ale_buff_active(ale_buff_active), .rand_pct(rand_pct),
        .cnt_poppy(cnt_poppy), .cnt_bread(cnt_bread), .bag_cap(bag_cap),
        .ok(ok), .turn_used(turn_used), .needs_rng(needs_rng), .escape(escape),
        .mind_sub_en(mind_sub_en), .mind_sub_val(mind_sub_val),
        .mind_add_en(mind_add_en), .mind_add_val(mind_add_val),
        .hp_we(hp_we), .hp_new(hp_new),
        .tox_add_en(tox_add_en), .tox_add_val(tox_add_val),
        .hunger_add_en(hunger_add_en), .hunger_add_val(hunger_add_val),
        .hunger_sub_en(hunger_sub_en), .hunger_sub_val(hunger_sub_val),
        .enemy_dmg_en(enemy_dmg_en), .enemy_dmg(enemy_dmg),
        .set_atk_en(set_atk_en), .new_atk(new_atk),
        .set_def_en(set_def_en), .new_def(new_def),
        .set_arch_en(set_arch_en), .new_arch(new_arch),
        .set_guard(set_guard), .set_crawl(set_crawl), .set_scent(set_scent),
        .set_girl_dodge(set_girl_dodge), .set_half_debuff(set_half_debuff),
        .set_ale_en(set_ale_en), .ale_val(ale_val),
        .item_gain_en(item_gain_en), .item_gain_type(item_gain_type)
    );

    integer errors = 0, checks = 0;

    task check;
        input integer got;
        input integer expv;
        input [511:0] name;
        begin
            checks = checks + 1;
            if (got !== expv) begin
                errors = errors + 1;
                $display("[FAIL] hero %0d skill %0d: %0s : expected %0d, got %0d", hero_id, skill_idx + 1, name, expv, got);
            end
        end
    endtask

    task reset_inputs;
        begin
            mind = 8'd100; hp = 8'd100; max_hp = 8'd150;
            enemy_arch = `ARCHETYPE_NORMAL; enemy_atk = 8'd30; enemy_def = 8'd20;
            crawling = 0; ale_buff_active = 0; rand_pct = 7'd10;
            cnt_poppy = 8'd2; cnt_bread = 8'd2; bag_cap = 4'd5;
        end
    endtask

    task sel;
        input [3:0] h;
        input [1:0] s;
        begin hero_id = h; skill_idx = s; #1; end
    endtask

    // Requirement not met -> every strobe 0
    task expect_fail;
        begin
            check(ok, 0, "fail: ok"); check(turn_used, 0, "fail: turn_used");
            check(mind_sub_en | mind_add_en | hp_we | tox_add_en | hunger_add_en | hunger_sub_en |
                  enemy_dmg_en | set_atk_en | set_def_en | set_arch_en | set_guard | set_crawl |
                  set_scent | set_girl_dodge | set_half_debuff | set_ale_en | item_gain_en | escape,
                  0, "fail: all strobes 0");
        end
    endtask

    // Mind cost + damage, nothing else on HP
    task expect_cost_dmg;
        input [7:0] cost;
        input [7:0] dmg;
        begin
            check(ok, 1, "ok"); check(turn_used, 1, "turn_used");
            check(mind_sub_en, (cost != 0), "mind_sub_en"); if (cost != 0) check(mind_sub_val, cost, "mind cost");
            check(enemy_dmg_en, (dmg != 0), "enemy_dmg_en"); if (dmg != 0) check(enemy_dmg, dmg, "enemy dmg");
        end
    endtask

    initial begin
        reset_inputs;

        // ======================= 1 CAHARA =======================
        sel(1, 0); expect_cost_dmg(12, 38); check(hp_we, 0, "no hp");
        mind = 11; sel(1, 0); expect_fail; reset_inputs;
        sel(1, 1); expect_cost_dmg(15, 28); check(set_atk_en, 1, "dart atk en"); check(new_atk, 25, "dart atk 30-5");
        enemy_atk = 5; sel(1, 1); check(new_atk, 4, "dart atk floor 4"); reset_inputs;
        mind = 14; sel(1, 1); expect_fail; reset_inputs;
        rand_pct = 49; sel(1, 2); expect_cost_dmg(15, 14); check(needs_rng, 1, "steal needs rng");
        check(item_gain_en, 1, "steal poppy"); check(item_gain_type, `ITEM_POPPY, "steal poppy type");
        cnt_poppy = 5; sel(1, 2); check(item_gain_en, 0, "steal poppy full -> nothing");
        rand_pct = 50; sel(1, 2); check(item_gain_en, 1, "steal bread"); check(item_gain_type, `ITEM_BREAD, "steal bread type");
        cnt_bread = 5; sel(1, 2); check(item_gain_en, 0, "steal bread full -> nothing");
        bag_cap = 10; sel(1, 2); check(item_gain_en, 1, "Cahara bag cap 10"); reset_inputs;
        mind = 14; sel(1, 2); expect_fail; reset_inputs;
        sel(1, 3); check(ok, 1, "smoke ok"); check(turn_used, 0, "smoke no turn"); check(escape, 1, "smoke escape");
        check(mind_sub_val, 20, "smoke cost"); check(enemy_dmg_en, 0, "smoke no dmg");
        mind = 19; sel(1, 3); expect_fail; reset_inputs;

        // ======================= 2 D'ARCE =======================
        sel(2, 0); expect_cost_dmg(10, 0); check(set_guard, 1, "def stance guard");
        check(hp_we, 1, "def stance hp"); check(hp_new, 115, "def stance +15");
        hp = 145; sel(2, 0); check(hp_new, 150, "def stance cap max"); reset_inputs;
        mind = 9; sel(2, 0); expect_fail; reset_inputs;
        sel(2, 1); expect_cost_dmg(20, 0); check(hp_new, 145, "prayer +45");
        hp = 120; sel(2, 1); check(hp_new, 150, "prayer cap"); reset_inputs;
        mind = 19; sel(2, 1); expect_fail; reset_inputs;
        sel(2, 2); expect_cost_dmg(22, 44); check(set_arch_en, 0, "smite normal: no arch change");
        enemy_arch = `ARCHETYPE_SPECTRAL; sel(2, 2); check(enemy_dmg, 56, "smite spectral 56"); check(set_arch_en, 0, "spectral stays");
        enemy_arch = `ARCHETYPE_ARMORED; sel(2, 2); check(enemy_dmg, 56, "smite armored 56");
        check(set_arch_en, 1, "armored -> arch en"); check(new_arch, `ARCHETYPE_NORMAL, "armored -> normal");
        check(set_def_en, 1, "armored def en"); check(new_def, 12, "armored def 12");
        enemy_arch = `ARCHETYPE_TERROR; sel(2, 2); check(enemy_dmg, 44, "smite terror 44"); reset_inputs;
        mind = 21; sel(2, 2); expect_fail; reset_inputs;
        sel(2, 3); expect_cost_dmg(12, 38); check(hp_we, 1, "charge recoil"); check(hp_new, 92, "charge -8");
        hp = 8; sel(2, 3); check(hp_new, 1, "charge min 1"); reset_inputs;
        mind = 11; sel(2, 3); expect_fail; reset_inputs;

        // ======================= 3 ENKI =======================
        sel(3, 0); expect_cost_dmg(25, 52);
        enemy_arch = `ARCHETYPE_SPECTRAL; sel(3, 0); check(enemy_dmg, 78, "orb spectral");
        enemy_arch = `ARCHETYPE_ARMORED;  sel(3, 0); check(enemy_dmg, 78, "orb armored"); reset_inputs;
        mind = 24; sel(3, 0); expect_fail; reset_inputs;
        mind = 0; sel(3, 1); expect_cost_dmg(0, 20); check(mind_add_en, 1, "dagger +mind"); check(mind_add_val, 15, "dagger +15"); reset_inputs;
        sel(3, 2); check(ok, 1, "sacrifice ok"); check(hp_new, 80, "sacrifice -20"); check(mind_add_val, 40, "sacrifice +40");
        check(mind_sub_en, 0, "sacrifice no mind cost");
        hp = 20; sel(3, 2); expect_fail; reset_inputs;
        sel(3, 3); expect_cost_dmg(15, 0); check(set_crawl, 1, "hexen bind crawl");
        mind = 14; sel(3, 3); expect_fail; reset_inputs;

        // ======================= 4 RAGNVALDR =======================
        sel(4, 0); expect_cost_dmg(14, 48); check(hp_we, 0, "axe paid by mind");
        hp = 50; sel(4, 0); check(enemy_dmg, 72, "axe bloodlust 72");
        mind = 13; hp = 100; sel(4, 0); check(ok, 1, "axe always ok"); check(mind_sub_en, 0, "axe no mind");
        check(hp_we, 1, "axe paid by hp"); check(hp_new, 85, "axe -15 HP"); check(enemy_dmg, 48, "axe 48");
        hp = 64; sel(4, 0); check(hp_new, 49, "axe -15 -> 49"); check(enemy_dmg, 72, "axe bloodlust after HP cost");
        hp = 10; sel(4, 0); check(hp_new, 1, "axe min 1"); reset_inputs;
        sel(4, 1); expect_cost_dmg(16, 32);
        mind = 15; sel(4, 1); expect_fail; reset_inputs;
        enemy_atk = 40; sel(4, 2); expect_cost_dmg(14, 0); check(set_atk_en, 1, "roar atk en"); check(new_atk, 25, "roar 40-10-5");
        enemy_atk = 8; sel(4, 2); check(new_atk, 4, "roar floor 4"); reset_inputs;
        mind = 13; sel(4, 2); expect_fail; reset_inputs;
        mind = 0; sel(4, 3); check(ok, 1, "devour ok"); check(turn_used, 1, "devour turn");
        check(tox_add_en, 1, "devour tox"); check(tox_add_val, 15, "devour +15 tox");
        check(hp_new, 135, "devour +35"); check(hunger_sub_en, 1, "devour hunger"); check(hunger_sub_val, 25, "devour -25");
        hp = 140; sel(4, 3); check(hp_new, 150, "devour cap"); reset_inputs;

        // ======================= 5 LE'GARDE =======================
        sel(5, 0); expect_cost_dmg(12, 38);
        ale_buff_active = 1; sel(5, 0); check(enemy_dmg, 57, "thrust with ale 57"); reset_inputs;
        mind = 11; sel(5, 0); expect_fail; reset_inputs;
        sel(5, 1); expect_cost_dmg(20, 35);
        mind = 19; sel(5, 1); expect_fail; reset_inputs;
        sel(5, 2); expect_cost_dmg(15, 0); check(set_ale_en, 1, "focus ale"); check(ale_val, 2, "focus ale 2");
        mind = 14; sel(5, 2); expect_fail; reset_inputs;
        enemy_def = 20; sel(5, 3); expect_cost_dmg(14, 0); check(mind_add_val, 10, "war cry +10");
        check(set_def_en, 1, "war cry def en"); check(new_def, 15, "war cry 20-5");
        enemy_def = 6; sel(5, 3); check(new_def, 0, "war cry def <= 6 -> 0"); reset_inputs;
        mind = 13; sel(5, 3); expect_fail; reset_inputs;

        // ======================= 6 MOONLESS =======================
        mind = 0; sel(6, 0); expect_cost_dmg(0, 40); check(hunger_add_en, 1, "bite hunger"); check(hunger_add_val, 15, "bite +15"); reset_inputs;
        rand_pct = 44; sel(6, 1); expect_cost_dmg(15, 30); check(needs_rng, 1, "howl rng"); check(set_crawl, 1, "howl crawl <45");
        rand_pct = 45; sel(6, 1); check(set_crawl, 0, "howl no crawl >=45"); reset_inputs;
        mind = 14; sel(6, 1); expect_fail; reset_inputs;
        sel(6, 2); expect_cost_dmg(12, 35);
        crawling = 1; sel(6, 2); check(enemy_dmg, 55, "pounce crawling 55"); reset_inputs;
        mind = 11; sel(6, 2); expect_fail; reset_inputs;
        sel(6, 3); expect_cost_dmg(10, 0); check(set_scent, 1, "scent");
        mind = 9; sel(6, 3); expect_fail; reset_inputs;

        // ======================= 7 THE GIRL =======================
        sel(7, 0); expect_cost_dmg(12, 0); check(set_girl_dodge, 1, "nimble dodge");
        mind = 11; sel(7, 0); expect_fail; reset_inputs;
        sel(7, 1); expect_cost_dmg(15, 0); check(hp_new, 135, "embrace +35");
        mind = 14; sel(7, 1); expect_fail; reset_inputs;
        sel(7, 2); expect_cost_dmg(20, 32);
        enemy_arch = `ARCHETYPE_SPECTRAL; sel(7, 2); check(enemy_dmg, 51, "pure light spectral");
        enemy_arch = `ARCHETYPE_TERROR;   sel(7, 2); check(enemy_dmg, 51, "pure light terror");
        enemy_arch = `ARCHETYPE_ARMORED;  sel(7, 2); check(enemy_dmg, 32, "pure light armored 32"); reset_inputs;
        mind = 19; sel(7, 2); expect_fail; reset_inputs;
        sel(7, 3); expect_cost_dmg(10, 0); check(set_half_debuff, 1, "distract");
        mind = 9; sel(7, 3); expect_fail; reset_inputs;

        // ======================= 8 NAS'HRAH =======================
        sel(8, 0); expect_cost_dmg(25, 62);
        mind = 24; sel(8, 0); expect_fail; reset_inputs;
        sel(8, 1); expect_cost_dmg(20, 32);
        mind = 19; sel(8, 1); expect_fail; reset_inputs;
        mind = 0; sel(8, 2); expect_cost_dmg(0, 24); check(hp_new, 115, "gnaw +15"); check(mind_add_val, 10, "gnaw +10"); reset_inputs;
        enemy_def = 21; sel(8, 3); expect_cost_dmg(15, 0); check(set_def_en, 1, "mock def en"); check(new_def, 10, "mock def >>1");
        mind = 14; sel(8, 3); expect_fail; reset_inputs;

        // ======================= invalid hero =======================
        sel(0, 0); expect_fail;
        sel(9, 1); expect_fail;

        $display("--------------------------------------------------------");
        if (errors == 0)
            $display(">>> tb_skill_unit: ALL %0d CHECKS PASSED <<<", checks);
        else
            $fatal(1, ">>> tb_skill_unit: %0d / %0d CHECKS FAILED <<<", errors, checks);
        $finish;
    end

endmodule
