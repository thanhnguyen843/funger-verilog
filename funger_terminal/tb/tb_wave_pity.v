// ============================================================================
// tb_wave_pity.v - Self-checking waveform generator for WF-5
// Worst-case loot trace (rand_pct=99, normal monsters) across kills 1..8:
// proves pity key triggers at kills 3, 6, and 8 -> total keys reach 3.
// Output VCD: sim/wf5_pity.vcd (0..90 ns)
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module tb_wave_pity;

    reg        drops_key = 1'b0;
    reg        elite     = 1'b0;
    reg  [5:0] id        = 6'd1;
    reg  [1:0] keys_in   = 2'd0;
    reg  [3:0] kills     = 4'd0;
    reg  [6:0] rand_pct  = 7'd99;
    reg  [1:0] total_keys = 2'd0;

    wire [6:0] loot_flags;
    wire [1:0] key_gain, bread_gain, poppy_gain, meat_gain, vial_gain;
    wire       pity_key = loot_flags[6];

    loot_unit dut (
        .drops_key (drops_key),
        .elite     (elite),
        .id        (id),
        .keys      (keys_in),
        .kills     (kills),
        .rand_pct  (rand_pct),
        .loot_flags(loot_flags),
        .key_gain  (key_gain),
        .bread_gain(bread_gain),
        .poppy_gain(poppy_gain),
        .meat_gain (meat_gain),
        .vial_gain (vial_gain)
    );

    integer k;
    integer pass_cnt = 0;
    integer fail_cnt = 0;
    reg       exp_pity;
    reg [1:0] exp_keys;

    initial begin
        $dumpfile("sim/wf5_pity.vcd");
        $dumpvars(0, tb_wave_pity);

        #10;
        for (k = 1; k <= 8; k = k + 1) begin
            kills   = k[3:0];
            keys_in = total_keys;
            #5;
            exp_pity = (k == 3 || k == 6 || k == 8) ? 1'b1 : 1'b0;
            if (k < 3)       exp_keys = 2'd0;
            else if (k < 6)  exp_keys = 2'd1;
            else if (k < 8)  exp_keys = 2'd2;
            else             exp_keys = 2'd3;

            total_keys = (keys_in + key_gain > 2'd3) ? 2'd3 : (keys_in + key_gain);
            if (pity_key !== exp_pity || total_keys !== exp_keys) begin
                $display("[FAIL] WF-5 kill %0d: pity=%0d (exp %0d), keys=%0d (exp %0d)",
                         k, pity_key, exp_pity, total_keys, exp_keys);
                fail_cnt = fail_cnt + 1;
            end else begin
                pass_cnt = pass_cnt + 1;
            end
            #5;
        end

        if (fail_cnt != 0) begin
            $display("RESULT: tb_wave_pity FAIL (%0d passed, %0d failed)", pass_cnt, fail_cnt);
            $fatal(1);
        end
        $display("RESULT: tb_wave_pity PASS (%0d checks, 0 errors)", pass_cnt);
        $finish;
    end

endmodule
