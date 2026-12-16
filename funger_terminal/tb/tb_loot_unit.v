// ============================================================================
// Unit Testbench: tb_loot_unit.v (FIX_PLAN §2, §3.13, §4.11, §7.1)
// 1. Exhaustive verification: kills 0..11 x keys 0..3 x r 0..99 x
//    {normal, elite, mimic, boss} = 19,200 combinations vs reference model.
// 2. Pity proof run: for every possible sequence of 8 kills (choosing among
//    normal/elite/mimic) where random key never drops (r >= 60), keys == 3
//    after kill 8 and never exceeds 3.
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module tb_loot_unit;

    reg        drops_key = 1'b0;
    reg        elite     = 1'b0;
    reg  [5:0] id        = 6'd1;
    reg  [1:0] keys      = 2'd0;
    reg  [3:0] kills     = 4'd0;
    reg  [6:0] rand_pct  = 7'd0;

    wire [6:0] loot_flags;
    wire [1:0] key_gain;
    wire [1:0] bread_gain;
    wire [1:0] poppy_gain;
    wire [1:0] meat_gain;
    wire [1:0] vial_gain;

    loot_unit dut (
        .drops_key  (drops_key),
        .elite      (elite),
        .id         (id),
        .keys       (keys),
        .kills      (kills),
        .rand_pct   (rand_pct),
        .loot_flags (loot_flags),
        .key_gain   (key_gain),
        .bread_gain (bread_gain),
        .poppy_gain (poppy_gain),
        .meat_gain  (meat_gain),
        .vial_gain  (vial_gain)
    );

    integer fail_count   = 0;
    integer total_checks = 0;

    integer kl, ky, r, kind;
    reg [6:0] exp_flags;
    reg [1:0] exp_kg, exp_bg, exp_pg, exp_mg, exp_vg;
    integer   k_after_ref, kl_left_ref, k_need_ref;

    // Pity proof variables
    integer seq, step_i, cur_keys, pity_seqs, pity_fails;
    integer kind_code;

    initial begin
        // --------------------------------------------------------------------
        // 1. Exhaustive sweep: 12 kills x 4 keys x 100 rand_pct x 4 enemy kinds
        //    kind 0: normal (drops_key=0, elite=0, id=1)
        //    kind 1: elite  (drops_key=0, elite=1, id=4)
        //    kind 2: mimic  (drops_key=0, elite=0, id=23)
        //    kind 3: boss   (drops_key=1, elite=1, id=20)
        // --------------------------------------------------------------------
        for (kind = 0; kind < 4; kind = kind + 1) begin
            for (kl = 0; kl <= 11; kl = kl + 1) begin
                for (ky = 0; ky <= 3; ky = ky + 1) begin
                    for (r = 0; r < 100; r = r + 1) begin
                        case (kind)
                            0: begin drops_key = 1'b0; elite = 1'b0; id = 6'd1;  end
                            1: begin drops_key = 1'b0; elite = 1'b1; id = 6'd4;  end
                            2: begin drops_key = 1'b0; elite = 1'b0; id = 6'd23; end
                            default: begin drops_key = 1'b1; elite = 1'b1; id = 6'd20; end
                        endcase
                        kills    = kl[3:0];
                        keys     = ky[1:0];
                        rand_pct = r[6:0];
                        #1;

                        // Independent reference model (§2 & §3.13)
                        exp_flags = 7'd0;
                        exp_kg    = 2'd0;
                        exp_bg    = 2'd0;
                        exp_pg    = 2'd0;
                        exp_mg    = 2'd0;
                        exp_vg    = 2'd0;

                        if (drops_key && ky < 3) begin
                            exp_kg = 2'd1;
                            exp_flags[0] = 1'b1;
                        end else if (elite || id == 6'd23) begin
                            if (r < 60 && ky < 3) begin
                                exp_kg = 2'd1;
                                exp_flags[1] = 1'b1;
                            end
                            exp_mg = 2'd1;
                            exp_vg = 2'd1;
                            exp_flags[2] = 1'b1;
                        end else begin
                            if (r < 25 && ky < 3) begin
                                exp_kg = 2'd1;
                                exp_flags[3] = 1'b1;
                            end else if (r < 60) begin
                                exp_bg = 2'd1;
                                exp_flags[4] = 1'b1;
                            end else begin
                                exp_pg = 2'd1;
                                exp_flags[5] = 1'b1;
                            end
                        end

                        k_after_ref = ky + exp_kg;
                        kl_left_ref = (kl >= 10) ? 0 : (10 - kl);
                        k_need_ref  = 3 - k_after_ref;

                        if (k_after_ref < 3) begin
                            if ((kl_left_ref <= k_need_ref) ||
                                (kl >= 3 && k_after_ref == 0) ||
                                (kl >= 6 && k_after_ref <= 1) ||
                                (kl >= 8 && k_after_ref <= 2)) begin
                                exp_kg = exp_kg + 2'd1;
                                exp_flags[6] = 1'b1;
                            end
                        end

                        total_checks = total_checks + 1;
                        if (loot_flags != exp_flags ||
                            key_gain   != exp_kg    ||
                            bread_gain != exp_bg    ||
                            poppy_gain != exp_pg    ||
                            meat_gain  != exp_mg    ||
                            vial_gain  != exp_vg    ||
                            (ky + key_gain) > 3) begin
                            if (fail_count < 10) begin
                                $display("  [FAIL] kind=%0d kills=%0d keys=%0d r=%0d: got f=%b kg=%0d bg=%0d pg=%0d mg=%0d vg=%0d exp f=%b kg=%0d",
                                         kind, kl, ky, r, loot_flags, key_gain, bread_gain, poppy_gain, meat_gain, vial_gain, exp_flags, exp_kg);
                            end
                            fail_count = fail_count + 1;
                        end
                    end
                end
            end
        end

        // --------------------------------------------------------------------
        // 2. Exhaustive Pity Proof Run:
        //    Test all 2^8 = 256 sequences of 8 non-boss kills (normal vs elite/mimic)
        //    with worst-case r >= 60 (r = 60, 75, 99) so random keys NEVER drop.
        //    Verify keys == 3 after kill 8 in every single sequence, and keys <= 3 always.
        // --------------------------------------------------------------------
        pity_seqs  = 0;
        pity_fails = 0;

        for (r = 60; r <= 99; r = r + 13) begin
            for (seq = 0; seq < 256; seq = seq + 1) begin
                cur_keys = 0;
                for (step_i = 1; step_i <= 8; step_i = step_i + 1) begin
                    kind_code = (seq >> (step_i - 1)) & 1;
                    drops_key = 1'b0;
                    elite     = kind_code[0];
                    id        = kind_code[0] ? 6'd23 : 6'd1;
                    keys      = cur_keys[1:0];
                    kills     = step_i[3:0];
                    rand_pct  = r[6:0];
                    #1;
                    cur_keys = cur_keys + key_gain;
                    if (cur_keys > 3) begin
                        pity_fails = pity_fails + 1;
                    end
                end
                pity_seqs    = pity_seqs + 1;
                total_checks = total_checks + 1;
                if (cur_keys != 3) begin
                    if (pity_fails < 5)
                        $display("  [FAIL] pity proof seq=%0d r=%0d ended with keys=%0d (expected 3)", seq, r, cur_keys);
                    pity_fails = pity_fails + 1;
                end
            end
        end

        fail_count = fail_count + pity_fails;

        if (fail_count == 0) begin
            $display("tb_loot_unit: PASS (%0d exhaustive + %0d pity-proof checks, 0 failures)",
                     total_checks - pity_seqs, pity_seqs);
        end else begin
            $display("tb_loot_unit: FAIL (%0d / %0d checks failed)", fail_count, total_checks);
            $fatal(1);
        end
        $finish;
    end

endmodule
