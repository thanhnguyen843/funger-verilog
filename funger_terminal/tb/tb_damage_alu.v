// ============================================================================
// Unit Test: Damage ALU Verification (tb_damage_alu.v)
// Section 2.2 Damage Matrix & Action Resolution:
//   Case 1: Attack  vs Attack  -> Damage P1: 20, P2: 20
//   Case 2: Attack  vs Defend  -> Damage P1:  0, P2:  5
//   Case 3: Defend  vs Attack  -> Damage P1:  5, P2:  0
//   Case 4: Defend  vs Defend  -> Damage P1:  0, P2:  0
// FIX_PLAN 7.1 additions:
//   Q8 (a) disarmed enemy + p2 DEFEND is resolved as ATTACK
//   Q8 (b) disarmed enemy + p1 DEFEND = max(2, atk>>2) (guard does not stack)
//   Guard = x1/4 (min 1) for every ATK 1..255
//   Flee penalty = (HP*77)>>8 (min 1) for HP 0..255, added to the free hit
//   Head x1.5 saturates at 255
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module tb_damage_alu;

    reg  [1:0] p1_action;
    reg  [1:0] p2_action;
    reg  [7:0] p1_base_atk;
    reg  [7:0] p2_base_atk;
    reg  [7:0] p1_def;
    reg  [7:0] p2_def;
    reg  [3:0] rng_bits;
    reg  [7:0] p1_curr_hp;
    reg        is_flee_failed;
    reg  [2:0] limb_target;
    reg        is_lethal_mode;
    reg        enemy_disarmed;
    reg  [1:0] archetype;

    wire [7:0] p1_damage;
    wire [7:0] p2_damage;
    wire [7:0] p1_flee_penalty;

    integer errors = 0;
    integer checks = 0;
    integer i;
    integer exp_v, raw_v;

    damage_alu dut (
        .p1_action      (p1_action),
        .p2_action      (p2_action),
        .p1_base_atk    (p1_base_atk),
        .p2_base_atk    (p2_base_atk),
        .p1_def         (p1_def),
        .p2_def         (p2_def),
        .rng_bits       (rng_bits),
        .p1_curr_hp     (p1_curr_hp),
        .is_flee_failed (is_flee_failed),
        .limb_target    (limb_target),
        .is_lethal_mode (is_lethal_mode),
        .enemy_disarmed (enemy_disarmed),
        .enemy_archetype(archetype),
        .p1_damage      (p1_damage),
        .p2_damage      (p2_damage),
        .p1_flee_penalty(p1_flee_penalty)
    );

    task check;
        input [7:0] got;
        input [7:0] expv;
        input [511:0] name;
        begin
            checks = checks + 1;
            if (got !== expv) begin
                errors = errors + 1;
                $display("[FAIL] %0s : expected %0d, got %0d", name, expv, got);
            end
        end
    endtask

    task set_defaults;
        begin
            p1_base_atk    = 8'd20;
            p2_base_atk    = 8'd20;
            p1_def         = 8'd0;
            p2_def         = 8'd0;
            rng_bits       = 4'd1;
            p1_curr_hp     = 8'd100;
            is_flee_failed = 1'b0;
            limb_target    = `LIMB_TORSO;
            is_lethal_mode = 1'b0;
            enemy_disarmed = 1'b0;
            archetype      = `ARCHETYPE_NORMAL;
        end
    endtask

    initial begin
        set_defaults;
        $display("\n========================================================");
        $display("   TESTBENCH: DAMAGE ALU MATRIX + Q8 + FLEE VERIFICATION");
        $display("========================================================");

        // ---------------- Original 2x2 matrix ----------------
        p1_action = `ACTION_ATTACK; p2_action = `ACTION_ATTACK; #1;
        check(p1_damage, 8'd20, "Case 1 ATK/ATK p1"); check(p2_damage, 8'd20, "Case 1 ATK/ATK p2");
        p1_action = `ACTION_ATTACK; p2_action = `ACTION_DEFEND; #1;
        check(p1_damage, 8'd0, "Case 2 ATK/DEF p1");  check(p2_damage, 8'd5, "Case 2 ATK/DEF p2");
        p1_action = `ACTION_DEFEND; p2_action = `ACTION_ATTACK; #1;
        check(p1_damage, 8'd5, "Case 3 DEF/ATK p1");  check(p2_damage, 8'd0, "Case 3 DEF/ATK p2");
        p1_action = `ACTION_DEFEND; p2_action = `ACTION_DEFEND; #1;
        check(p1_damage, 8'd0, "Case 4 DEF/DEF p1");  check(p2_damage, 8'd0, "Case 4 DEF/DEF p2");

        // ---------------- ATK == 0 fallback to 20 ----------------
        p1_action = `ACTION_ATTACK; p2_action = `ACTION_ATTACK;
        p1_base_atk = 8'd0; p2_base_atk = 8'd0; #1;
        check(p2_damage, 8'd20, "ATK 0 -> 20 fallback (p1)");
        check(p1_damage, 8'd20, "ATK 0 -> 20 fallback (p2)");
        set_defaults;

        // ---------------- Q8 (a): disarmed enemy never DEFENDs ----------------
        // p1 ATTACK vs p2 DEFEND, disarmed -> behaves like ATTACK/ATTACK
        for (i = 1; i < 256; i = i + 1) begin
            p1_action = `ACTION_ATTACK; p2_action = `ACTION_DEFEND;
            enemy_disarmed = 1'b1; p1_base_atk = 8'd30; p2_base_atk = i[7:0]; #1;
            exp_v = (i >> 2) < 2 ? 2 : (i >> 2);
            check(p2_damage, 8'd30, "Q8a disarmed DEFEND -> full player hit");
            check(p1_damage, exp_v[7:0], "Q8a disarmed DEFEND -> enemy strikes max(2,atk>>2)");
        end
        set_defaults;

        // ---------------- Q8 (b): guard does not stack on disarm ----------------
        for (i = 1; i < 256; i = i + 1) begin
            p1_action = `ACTION_DEFEND; p2_action = `ACTION_ATTACK;
            enemy_disarmed = 1'b1; p2_base_atk = i[7:0]; rng_bits = 4'd0; #1;   // rng 0 would crit
            exp_v = (i >> 2) < 2 ? 2 : (i >> 2);
            check(p1_damage, exp_v[7:0], "Q8b guard vs disarmed = max(2, atk>>2)");
        end
        set_defaults;

        // ---------------- Guard = x1/4, min 1 ----------------
        for (i = 1; i < 256; i = i + 1) begin
            p1_action = `ACTION_DEFEND; p2_action = `ACTION_ATTACK;
            p2_base_atk = i[7:0]; p1_def = 8'd0; #1;
            raw_v = (i < 2) ? 2 : i;
            exp_v = raw_v >> 2; if (exp_v == 0) exp_v = 1;
            check(p1_damage, exp_v[7:0], "Guard x1/4 (min 1)");
        end
        set_defaults;

        // ---------------- Flee penalty for HP 0..255 ----------------
        for (i = 0; i < 256; i = i + 1) begin
            p1_action = `ACTION_ITEM_OR_FLEE; p2_action = `ACTION_ATTACK;
            is_flee_failed = 1'b1; p1_curr_hp = i[7:0]; p2_base_atk = 8'd20; p1_def = 8'd0; #1;
            exp_v = (i * 77) >> 8; if (exp_v == 0 && i > 0) exp_v = 1;
            check(p1_flee_penalty, exp_v[7:0], "Flee penalty (HP*77)>>8 min 1");
            raw_v = 20 + exp_v;
            check(p1_damage, raw_v[7:0], "Failed flee: free hit + penalty");
        end
        // Item use (no flee): free hit only
        is_flee_failed = 1'b0; p1_curr_hp = 8'd200; #1;
        check(p1_flee_penalty, 8'd0, "Item use: no flee penalty");
        check(p1_damage, 8'd20, "Item use: free hit only");
        set_defaults;

        // ---------------- Head x1.5 saturation ----------------
        p1_action = `ACTION_ATTACK; p2_action = `ACTION_ATTACK; limb_target = `LIMB_HEAD;
        p1_base_atk = 8'd200; p2_def = 8'd0; #1;
        check(p2_damage, 8'd255, "Head x1.5 saturates (200 -> 255)");
        p1_base_atk = 8'd40; #1;
        check(p2_damage, 8'd60, "Head x1.5 (40 -> 60)");
        p1_base_atk = 8'd200; rng_bits = 4'b1111; #1;
        check(p2_damage, 8'd255, "Head x1.5 + crit saturates at 255");
        set_defaults;

        // ---------------- Lethal coin strike ----------------
        p1_action = `ACTION_ATTACK; p2_action = `ACTION_ATTACK; is_lethal_mode = 1'b1;
        p2_base_atk = 8'd240; #1;
        check(p1_damage, 8'd255, "Lethal strike atk+25 saturates");
        p2_base_atk = 8'd30; rng_bits = 4'd0; #1;
        check(p1_damage, 8'd55, "Lethal strike atk+25, no crit");
        set_defaults;

        $display("--------------------------------------------------------");
        if (errors == 0)
            $display(">>> ALL %0d ALU CHECKS PASSED SUCCESSFULLY! <<<\n", checks);
        else
            $fatal(1, ">>> TEST FAILED: %0d / %0d ALU CHECKS FAILED! <<<\n", errors, checks);

        $finish;
    end

endmodule
