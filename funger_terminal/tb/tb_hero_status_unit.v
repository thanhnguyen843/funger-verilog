// ============================================================================
// Unit Test: hero_status_unit (tb_hero_status_unit.v)
//   load / combat_reset / turn_end / totem / tox clamp / bleed / poison /
//   buff counters (ale, scent) / girl dodge / half-ATK debuff / limbs
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module tb_hero_status_unit;

    reg clk = 1'b0, rst_n = 1'b0;
    always #5 clk = ~clk;

    reg       load_en = 0, combat_reset = 0, turn_end = 0, totem = 0;
    reg [7:0] max_tox = 8'd100;
    reg       tox_add_en = 0, tox_sub_en = 0;
    reg [7:0] tox_add_val = 0, tox_sub_val = 0;
    reg       set_bleed = 0, clr_bleed = 0, set_poison = 0, clr_poison = 0;
    reg       limb_break_en = 0;
    reg [2:0] limb_break_idx = 0;
    reg       set_guard = 0, set_ale_en = 0, set_scent = 0;
    reg [2:0] set_ale_val = 0;
    reg       set_girl_dodge = 0, clr_girl_dodge = 0, set_half_debuff = 0;

    wire [7:0] tox;
    wire       bleed, poison, guard, girl_dodge, half_atk_debuff;
    wire [4:0] limbs_ok;
    wire [2:0] ale_buff, scent;

    hero_status_unit dut (
        .clk(clk), .rst_n(rst_n),
        .load_en(load_en), .combat_reset(combat_reset), .turn_end(turn_end), .totem(totem),
        .max_tox(max_tox),
        .tox_add_en(tox_add_en), .tox_add_val(tox_add_val),
        .tox_sub_en(tox_sub_en), .tox_sub_val(tox_sub_val),
        .set_bleed(set_bleed), .clr_bleed(clr_bleed),
        .set_poison(set_poison), .clr_poison(clr_poison),
        .limb_break_en(limb_break_en), .limb_break_idx(limb_break_idx),
        .set_guard(set_guard), .set_ale_en(set_ale_en), .set_ale_val(set_ale_val),
        .set_scent(set_scent), .set_girl_dodge(set_girl_dodge), .clr_girl_dodge(clr_girl_dodge),
        .set_half_debuff(set_half_debuff),
        .tox(tox), .bleed(bleed), .poison(poison), .limbs_ok(limbs_ok), .guard(guard),
        .ale_buff(ale_buff), .scent(scent), .girl_dodge(girl_dodge), .half_atk_debuff(half_atk_debuff)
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
                $display("[FAIL] %0s : expected %0d, got %0d", name, expv, got);
            end
        end
    endtask

    task clk1;   // apply whatever strobes are set for exactly one clock, then clear all
        begin
            @(negedge clk);
            load_en = 0; combat_reset = 0; turn_end = 0; totem = 0;
            tox_add_en = 0; tox_sub_en = 0; set_bleed = 0; clr_bleed = 0;
            set_poison = 0; clr_poison = 0; limb_break_en = 0;
            set_guard = 0; set_ale_en = 0; set_scent = 0;
            set_girl_dodge = 0; clr_girl_dodge = 0; set_half_debuff = 0;
        end
    endtask

    initial begin
        #12 rst_n = 1'b1;
        @(negedge clk);
        check(limbs_ok, 5'b11111, "reset limbs OK"); check(tox, 0, "reset tox");

        // ---------------- Tox ----------------
        tox_add_en = 1; tox_add_val = 8'd35; clk1;            check(tox, 35,  "tox +35");
        tox_add_en = 1; tox_add_val = 8'd90; clk1;            check(tox, 100, "tox caps at max 100");
        max_tox = 8'd150;
        tox_add_en = 1; tox_add_val = 8'd90; clk1;            check(tox, 150, "tox caps at max 150 (Ragnvaldr)");
        tox_sub_en = 1; tox_sub_val = 8'd25; clk1;            check(tox, 125, "Vial tox -25");
        tox_sub_en = 1; tox_sub_val = 8'd200; clk1;           check(tox, 0,   "tox floors at 0");
        max_tox = 8'd100;

        // ---------------- Bleed / poison ----------------
        set_bleed = 1; set_poison = 1; clk1;                  check(bleed, 1, "bleed set"); check(poison, 1, "poison set");
        set_bleed = 1; clr_bleed = 1; clk1;                   check(bleed, 0, "clear wins over set");
        clr_poison = 1; clk1;                                 check(poison, 0, "poison cleared");

        // ---------------- Limbs + totem ----------------
        limb_break_en = 1; limb_break_idx = `LIMB_ARM_R; clk1; check(limbs_ok, 5'b11011, "arm R lost (bit 2)");
        limb_break_en = 1; limb_break_idx = `LIMB_HEAD;  clk1; check(limbs_ok, 5'b11010, "head lost (bit 0)");
        limb_break_en = 1; limb_break_idx = `LIMB_TORSO; clk1; check(limbs_ok, 5'b11000, "torso lost (bit 1)");
        limb_break_en = 1; limb_break_idx = `LIMB_LEGS;  clk1; check(limbs_ok, 5'b01000, "legs lost (bit 4)");
        set_bleed = 1; set_poison = 1; tox_add_en = 1; tox_add_val = 8'd50; clk1;
        totem = 1; clk1;
        check(limbs_ok, 5'b11111, "totem limbs OK"); check(tox, 0, "totem tox 0");
        check(bleed, 0, "totem bleed 0");            check(poison, 0, "totem poison 0");

        // ---------------- Buffs ----------------
        set_guard = 1; set_half_debuff = 1; set_girl_dodge = 1; set_scent = 1; clk1;
        check(guard, 1, "guard set"); check(half_atk_debuff, 1, "half debuff set");
        check(girl_dodge, 1, "girl dodge set"); check(scent, 2, "scent = 2");
        set_ale_en = 1; set_ale_val = 3'd3; clk1;              check(ale_buff, 3, "Vial ale = 3");

        turn_end = 1; clk1;
        check(guard, 0, "turn_end clears guard"); check(half_atk_debuff, 0, "turn_end clears debuff");
        check(ale_buff, 2, "ale -1"); check(scent, 1, "scent -1"); check(girl_dodge, 1, "dodge kept on turn_end");
        turn_end = 1; clk1;  check(ale_buff, 1, "ale -1 again"); check(scent, 0, "scent 0");
        turn_end = 1; clk1;  check(ale_buff, 0, "ale 0"); check(scent, 0, "scent stays 0");
        turn_end = 1; clk1;  check(ale_buff, 0, "ale stays 0");

        clr_girl_dodge = 1; clk1;                             check(girl_dodge, 0, "dodge consumed");

        // ---------------- Combat reset keeps ale ----------------
        set_guard = 1; set_half_debuff = 1; set_girl_dodge = 1; set_scent = 1; set_ale_en = 1; set_ale_val = 3'd2; clk1;
        combat_reset = 1; clk1;
        check(guard, 0, "combat_reset guard"); check(half_atk_debuff, 0, "combat_reset debuff");
        check(girl_dodge, 0, "combat_reset dodge"); check(scent, 0, "combat_reset scent");
        check(ale_buff, 2, "combat_reset keeps ale");

        // ---------------- Load clears everything ----------------
        set_bleed = 1; tox_add_en = 1; tox_add_val = 8'd10; limb_break_en = 1; limb_break_idx = `LIMB_LEGS; clk1;
        load_en = 1; clk1;
        check(tox, 0, "load tox"); check(bleed, 0, "load bleed"); check(limbs_ok, 5'b11111, "load limbs");
        check(ale_buff, 0, "load ale");

        $display("--------------------------------------------------------");
        if (errors == 0)
            $display(">>> tb_hero_status_unit: ALL %0d CHECKS PASSED <<<", checks);
        else
            $fatal(1, ">>> tb_hero_status_unit: %0d / %0d CHECKS FAILED <<<", errors, checks);
        $finish;
    end

endmodule
