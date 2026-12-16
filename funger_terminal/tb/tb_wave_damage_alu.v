// ============================================================================
// tb_wave_damage_alu.v - Self-checking waveform generator for WF-1
// Covers the 10 verified corner cases in docs/report/REPORT_ROADMAP.md §4.2.
// Output VCD: sim/wf1_damage_alu.vcd (0..100 ns, 10 ns per case)
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module tb_wave_damage_alu;

    reg  [3:0] case_id;
    reg  [1:0] p1_action, p2_action;
    reg  [7:0] p1_base_atk, p2_base_atk, p1_def, p2_def, p1_curr_hp;
    reg  [3:0] rng_bits;
    reg        is_flee_failed, is_lethal_mode, enemy_disarmed;
    reg  [2:0] limb_target;
    reg  [1:0] enemy_archetype;

    wire [7:0] p1_damage, p2_damage, p1_flee_penalty;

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
        .enemy_archetype(enemy_archetype),
        .p1_damage      (p1_damage),
        .p2_damage      (p2_damage),
        .p1_flee_penalty(p1_flee_penalty)
    );

    integer pass_cnt = 0;
    integer fail_cnt = 0;

    task set_defaults;
        begin
            p1_action       = `ACTION_ATTACK;
            p2_action       = `ACTION_ATTACK;
            p1_base_atk     = 8'd33;
            p1_def          = 8'd21;
            p1_curr_hp      = 8'd156;
            p2_base_atk     = 8'd22;
            p2_def          = 8'd12;
            rng_bits        = 4'd1;
            is_flee_failed  = 1'b0;
            limb_target     = 3'd0; // Torso
            is_lethal_mode  = 1'b0;
            enemy_disarmed  = 1'b0;
            enemy_archetype = `ARCHETYPE_NORMAL;
        end
    endtask

    task check_case;
        input [3:0] id;
        input [7:0] exp_to_enemy;
        input [7:0] exp_to_hero;
        begin
            case_id = id;
            #5;
            if (p2_damage !== exp_to_enemy || p1_damage !== exp_to_hero) begin
                $display("[FAIL] WF-1 case %0d: got to_enemy=%0d to_hero=%0d, expected %0d / %0d",
                         id, p2_damage, p1_damage, exp_to_enemy, exp_to_hero);
                fail_cnt = fail_cnt + 1;
            end else begin
                pass_cnt = pass_cnt + 1;
            end
            #5;
        end
    endtask

    initial begin
        $dumpfile("sim/wf1_damage_alu.vcd");
        $dumpvars(0, tb_wave_damage_alu);

        // Case 1: Normal hit
        set_defaults();
        check_case(4'd1, 8'd27, 8'd12);

        // Case 2: Head hit (1.5x)
        set_defaults();
        limb_target = 3'd1;
        check_case(4'd2, 8'd40, 8'd12);

        // Case 3: Upper saturation limit (255)
        set_defaults();
        limb_target = 3'd1;
        p1_base_atk = 8'd200;
        p2_def      = 8'd0;
        check_case(4'd3, 8'd255, 8'd12);

        // Case 4: Critical hit (rng_bits = 15)
        set_defaults();
        rng_bits = 4'd15;
        check_case(4'd4, 8'd40, 8'd12);

        // Case 5: Hero guards (>> 2 -> 3)
        set_defaults();
        p1_action = `ACTION_DEFEND;
        check_case(4'd5, 8'd0, 8'd3);

        // Case 6: Disarmed enemy tries to guard (Q8a -> resolved as attack)
        set_defaults();
        enemy_disarmed = 1'b1;
        p2_action      = `ACTION_DEFEND;
        check_case(4'd6, 8'd27, 8'd5);

        // Case 7: Hero guards against disarmed enemy (Q8b -> no double stack)
        set_defaults();
        enemy_disarmed = 1'b1;
        p1_action      = `ACTION_DEFEND;
        check_case(4'd7, 8'd0, 8'd5);

        // Case 8: Failed escape (12 + (156*77)>>8 = 12 + 46 = 58)
        set_defaults();
        p1_action      = `ACTION_ITEM_OR_FLEE;
        is_flee_failed = 1'b1;
        check_case(4'd8, 8'd0, 8'd58);

        // Case 9: Failed coin flip (lethal mode)
        set_defaults();
        is_lethal_mode = 1'b1;
        check_case(4'd9, 8'd27, 8'd47);

        // Case 10: Lower limit clamp (min 2)
        set_defaults();
        p1_base_atk = 8'd10;
        p2_def      = 8'd200;
        check_case(4'd10, 8'd2, 8'd12);

        if (fail_cnt != 0) begin
            $display("RESULT: tb_wave_damage_alu FAIL (%0d passed, %0d failed)", pass_cnt, fail_cnt);
            $fatal(1);
        end
        $display("RESULT: tb_wave_damage_alu PASS (%0d checks, 0 errors)", pass_cnt);
        $finish;
    end

endmodule
