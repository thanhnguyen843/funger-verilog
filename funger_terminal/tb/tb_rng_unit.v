// ============================================================================
// Unit Testbench: tb_rng_unit.v (FIX_PLAN §4.3, §7.1)
// Verifies 32-clock hardware burst, 1-clock roll_valid pulse, bit-exact
// Galois LFSR match against software reference, zero-seed recovery,
// back-to-back roll_req, and 10,000-roll rand_pct in [0..99].
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module tb_rng_unit;

    reg         clk = 1'b0;
    reg         rst_n = 1'b0;
    reg         roll_req = 1'b0;
    reg  [31:0] seed_val = 32'h5A82_7999;

    wire        roll_busy;
    wire        roll_valid;
    wire [31:0] lfsr_val;
    wire        rand_bit_50;
    wire [6:0]  rand_pct;
    wire [5:0]  rand_monster_id;

    always #5 clk = ~clk;

    rng_unit dut (
        .clk             (clk),
        .rst_n           (rst_n),
        .roll_req        (roll_req),
        .seed_val        (seed_val),
        .roll_busy       (roll_busy),
        .roll_valid      (roll_valid),
        .lfsr_val        (lfsr_val),
        .rand_bit_50     (rand_bit_50),
        .rand_pct        (rand_pct),
        .rand_monster_id (rand_monster_id)
    );

    integer fail_count = 0;
    integer total_checks = 0;

    function [31:0] sw_step_32;
        input [31:0] s;
        integer j;
        reg [31:0] v;
        begin
            v = s;
            for (j = 0; j < 32; j = j + 1) begin
                if (v == 32'd0)
                    v = 32'hACE1_5729;
                else if (v[31])
                    v = (v << 1) ^ 32'h0040_0007;
                else
                    v = (v << 1);
            end
            sw_step_32 = v;
        end
    endfunction

    function [6:0] sw_lemire_pct;
        input [31:0] s;
        reg [23:0] prod;
        begin
            prod = s[15:0] * 8'd100;
            sw_lemire_pct = prod[22:16];
        end
    endfunction

    task check_eq;
        input cond;
        input [511:0] label;
        begin
            total_checks = total_checks + 1;
            if (!cond) begin
                $display("  [FAIL] %0s", label);
                fail_count = fail_count + 1;
            end
        end
    endtask

    integer i, busy_clocks, valid_clocks;
    reg [31:0] sw_lfsr;
    reg [6:0]  exp_pct;
    integer    pct_out_of_range;
    integer    mon_out_of_range;
    integer    sw_mismatches;
    integer    burst_mismatches;

    initial begin
        // 1. Zero seed recovery check
        seed_val = 32'd0;
        rst_n = 1'b0;
        roll_req = 1'b0;
        @(posedge clk);
        @(posedge clk);
        @(negedge clk);
        check_eq(lfsr_val == 32'hACE1_5729, "zero seed reloads 32'hACE1_5729");
        check_eq(roll_busy == 1'b0 && roll_valid == 1'b0, "idle after reset");

        // 2. Standard game seed (32'h5A82_7999) + exact 32-clock burst + 1-clock valid
        seed_val = 32'h5A82_7999;
        rst_n = 1'b0;
        @(posedge clk);
        @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        sw_lfsr = 32'h5A82_7999;
        check_eq(lfsr_val == sw_lfsr, "non-zero seed loaded on sync reset");

        // Trigger roll_req for 1 clock
        roll_req = 1'b1;
        @(posedge clk);
        @(negedge clk);
        roll_req = 1'b0;

        busy_clocks = 0;
        while (roll_valid != 1'b1 && busy_clocks < 100) begin
            if (roll_busy) busy_clocks = busy_clocks + 1;
            @(negedge clk);
        end
        sw_lfsr = sw_step_32(sw_lfsr);

        check_eq(busy_clocks == 32, "roll_busy high exactly 32 clocks");
        check_eq(roll_valid == 1'b1 && roll_busy == 1'b0, "roll_valid asserted when burst finishes");
        check_eq(lfsr_val == sw_lfsr, "LFSR after 32 steps matches software model");
        check_eq(rand_pct == sw_lemire_pct(sw_lfsr), "rand_pct matches Lemire formula");
        check_eq(rand_bit_50 == sw_lfsr[0], "rand_bit_50 matches lfsr_val[0]");

        // Verify roll_valid is exactly 1 clock pulse
        valid_clocks = 1;
        @(negedge clk);
        if (roll_valid == 1'b1) valid_clocks = valid_clocks + 1;
        check_eq(valid_clocks == 1, "roll_valid is a 1-clock pulse");

        // 3. Back-to-back roll_req while roll_valid == 1 (M_CHEST_WAIT1 pattern)
        roll_req = 1'b1;
        @(posedge clk);
        @(negedge clk);
        roll_req = 1'b0;
        busy_clocks = 0;
        while (roll_valid != 1'b1 && busy_clocks < 100) begin
            if (roll_busy) busy_clocks = busy_clocks + 1;
            @(negedge clk);
        end
        sw_lfsr = sw_step_32(sw_lfsr);
        check_eq(busy_clocks == 32 && lfsr_val == sw_lfsr, "first roll of back-to-back pair");

        // Immediately request second roll on the exact cycle roll_valid == 1
        roll_req = 1'b1;
        @(posedge clk);
        @(negedge clk);
        roll_req = 1'b0;
        check_eq(roll_valid == 1'b0 && roll_busy == 1'b1, "back-to-back roll starts immediately");
        busy_clocks = 0;
        while (roll_valid != 1'b1 && busy_clocks < 100) begin
            if (roll_busy) busy_clocks = busy_clocks + 1;
            @(negedge clk);
        end
        sw_lfsr = sw_step_32(sw_lfsr);
        check_eq(busy_clocks == 32 && lfsr_val == sw_lfsr, "second roll of back-to-back pair");

        // 4. 10,000 rolls: verify rand_pct in 0..99, monster_id in 1..36 (!=23), software match
        pct_out_of_range = 0;
        mon_out_of_range = 0;
        sw_mismatches    = 0;
        burst_mismatches = 0;

        for (i = 0; i < 10000; i = i + 1) begin
            roll_req = 1'b1;
            @(posedge clk);
            @(negedge clk);
            roll_req = 1'b0;

            busy_clocks = 0;
            while (roll_valid != 1'b1 && busy_clocks < 100) begin
                if (roll_busy) busy_clocks = busy_clocks + 1;
                @(negedge clk);
            end
            sw_lfsr = sw_step_32(sw_lfsr);
            exp_pct = sw_lemire_pct(sw_lfsr);

            if (busy_clocks != 32) burst_mismatches = burst_mismatches + 1;
            if (lfsr_val != sw_lfsr || rand_pct != exp_pct || rand_bit_50 != sw_lfsr[0])
                sw_mismatches = sw_mismatches + 1;
            if (rand_pct > 7'd99)
                pct_out_of_range = pct_out_of_range + 1;
            if (rand_monster_id < 6'd1 || rand_monster_id > 6'd36 || rand_monster_id == 6'd23)
                mon_out_of_range = mon_out_of_range + 1;
        end

        check_eq(burst_mismatches == 0, "10,000 rolls: every burst exactly 32 clocks");
        check_eq(sw_mismatches == 0, "10,000 rolls: bit-exact match with software LFSR & Lemire");
        check_eq(pct_out_of_range == 0, "10,000 rolls: rand_pct always in 0..99");
        check_eq(mon_out_of_range == 0, "10,000 rolls: rand_monster_id always in 1..36 and != 23");

        if (fail_count == 0) begin
            $display("tb_rng_unit: PASS (%0d checks, 0 failures)", total_checks);
        end else begin
            $display("tb_rng_unit: FAIL (%0d / %0d checks failed)", fail_count, total_checks);
            $fatal(1);
        end
        $finish;
    end

endmodule
