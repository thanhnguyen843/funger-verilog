// ============================================================================
// Unit Test: sanity_meter_unit (tb_sanity_meter_unit.v)  -- FIX_PLAN 7.1
//   - hunger +10 at step 32, 64, ... (cap 100)
//   - Nas'hrah (no_hunger): Hunger stays 0
//   - Mind caps at 100 / 130 / 150, floors at 0
//   - starve_tick every 8 steps when hunger >= 90
//   - panic at Mind <= 20
//   - sub-then-add ordering (War Cry -14 then +10)
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module tb_sanity_meter_unit;

    reg clk = 1'b0, rst_n = 1'b0;
    always #5 clk = ~clk;

    reg  [7:0] max_mind = 8'd100;
    reg        no_hunger = 1'b0;
    reg        load_en = 1'b0;
    reg        step_pulse = 1'b0;
    reg  [9:0] step_count = 10'd0;
    reg        mind_add_en = 0, mind_sub_en = 0, hunger_add_en = 0, hunger_sub_en = 0;
    reg  [7:0] mind_add_val = 0, mind_sub_val = 0, hunger_add_val = 0, hunger_sub_val = 0;

    wire [7:0] mind_level, hunger_level;
    wire       is_panic, is_starving, starve_tick;

    sanity_meter_unit dut (
        .clk(clk), .rst_n(rst_n),
        .max_mind(max_mind), .no_hunger(no_hunger), .load_en(load_en),
        .step_pulse(step_pulse), .step_count(step_count),
        .mind_add_en(mind_add_en), .mind_add_val(mind_add_val),
        .mind_sub_en(mind_sub_en), .mind_sub_val(mind_sub_val),
        .hunger_add_en(hunger_add_en), .hunger_add_val(hunger_add_val),
        .hunger_sub_en(hunger_sub_en), .hunger_sub_val(hunger_sub_val),
        .mind_level(mind_level), .hunger_level(hunger_level),
        .is_panic(is_panic), .is_starving(is_starving), .starve_tick(starve_tick)
    );

    integer errors = 0, checks = 0, i, ticks, exp_h;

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

    task load;
        input [7:0] mm;
        input       nh;
        begin
            @(negedge clk);
            max_mind = mm; no_hunger = nh; load_en = 1'b1; step_count = 10'd0;
            @(negedge clk);
            load_en = 1'b0;
        end
    endtask

    // One plain-path step: step_count is incremented first (as in the old tb),
    // then the pulse is sent with the new value. Returns starve_tick seen.
    task step;
        output tick;
        begin
            @(negedge clk);
            step_count = step_count + 10'd1;
            step_pulse = 1'b1;
            #1 tick = starve_tick;
            @(negedge clk);
            step_pulse = 1'b0;
        end
    endtask

    task mind_delta;
        input [7:0] sub;
        input [7:0] add;
        begin
            @(negedge clk);
            mind_sub_en = (sub != 0); mind_sub_val = sub;
            mind_add_en = (add != 0); mind_add_val = add;
            @(negedge clk);
            mind_sub_en = 0; mind_add_en = 0;
        end
    endtask

    task hunger_delta;
        input [7:0] sub;
        input [7:0] add;
        begin
            @(negedge clk);
            hunger_sub_en = (sub != 0); hunger_sub_val = sub;
            hunger_add_en = (add != 0); hunger_add_val = add;
            @(negedge clk);
            hunger_sub_en = 0; hunger_add_en = 0;
        end
    endtask

    reg tk;

    initial begin
        #12 rst_n = 1'b1;

        // ---------------- Load per hero ----------------
        load(8'd100, 1'b0);
        check(mind_level, 100, "load Mind 100"); check(hunger_level, 0, "load Hunger 0");
        load(8'd130, 1'b0);
        check(mind_level, 130, "load Mind 130 (Enki)");
        load(8'd150, 1'b1);
        check(mind_level, 150, "load Mind 150 (Nas'hrah)");

        // ---------------- Mind caps / floors ----------------
        load(8'd130, 1'b0);
        mind_delta(8'd0, 8'd50);   check(mind_level, 130, "Mind caps at 130");
        mind_delta(8'd200, 8'd0);  check(mind_level, 0,   "Mind floors at 0");
        mind_delta(8'd0, 8'd5);    check(mind_level, 5,   "Enki +5");
        load(8'd150, 1'b1);
        mind_delta(8'd0, 8'd255);  check(mind_level, 150, "Mind caps at 150");
        load(8'd100, 1'b0);
        mind_delta(8'd0, 8'd1);    check(mind_level, 100, "Mind caps at 100");
        mind_delta(8'd14, 8'd10);  check(mind_level, 96,  "War Cry -14 then +10");
        load(8'd100, 1'b0);
        mind_delta(8'd94, 8'd0);   check(mind_level, 6,   "Mind 6");
        mind_delta(8'd14, 8'd10);  check(mind_level, 10,  "sub floors at 0 before add");

        // ---------------- Panic ----------------
        load(8'd100, 1'b0);
        mind_delta(8'd79, 8'd0);   check(is_panic, 0, "Mind 21 not panic");
        mind_delta(8'd1, 8'd0);    check(is_panic, 1, "Mind 20 panic");
        mind_delta(8'd0, 8'd1);    check(is_panic, 0, "Mind 21 out of panic");

        // ---------------- Hunger +10 every 32 steps ----------------
        load(8'd100, 1'b0);
        ticks = 0;
        for (i = 1; i <= 320; i = i + 1) begin
            step(tk);
            exp_h = (i / 32) * 10; if (exp_h > 100) exp_h = 100;
            check(hunger_level, exp_h, "hunger +10 per 32 steps");
            if (tk) ticks = ticks + 1;
        end
        check(hunger_level, 100, "hunger 100 after 320 steps");
        // Hunger reached 90 at step 288 (288 % 8 == 0 -> tick on that step),
        // then every 8 steps up to 320: 288,296,304,312,320 = 5 ticks
        check(ticks, 5, "starve_tick every 8 steps once hunger >= 90");
        check(is_starving, 1, "is_starving at 100");

        // 40 more steps at hunger 100 -> 5 more ticks
        ticks = 0;
        for (i = 0; i < 40; i = i + 1) begin step(tk); if (tk) ticks = ticks + 1; end
        check(ticks, 5, "starve_tick 5 times in 40 steps");
        check(hunger_level, 100, "hunger caps at 100");

        // ---------------- Hunger sub/add ----------------
        hunger_delta(8'd40, 8'd0);  check(hunger_level, 60, "Bread -40");
        hunger_delta(8'd0, 8'd15);  check(hunger_level, 75, "Feral Bite +15");
        hunger_delta(8'd100, 8'd0); check(hunger_level, 0,  "Hunger floors at 0");
        hunger_delta(8'd0, 8'd200); check(hunger_level, 100, "Hunger caps at 100");
        check(is_starving, 1, "is_starving");
        hunger_delta(8'd11, 8'd0);  check(is_starving, 0, "89 not starving");

        // ---------------- Nas'hrah: no hunger ever ----------------
        load(8'd150, 1'b1);
        ticks = 0;
        for (i = 0; i < 400; i = i + 1) begin step(tk); if (tk) ticks = ticks + 1; end
        hunger_delta(8'd0, 8'd50);
        check(hunger_level, 0, "Nas'hrah hunger stays 0");
        check(ticks, 0, "Nas'hrah never starves");

        // ---------------- No step pulse -> no hunger ----------------
        load(8'd100, 1'b0);
        @(negedge clk); step_count = 10'd32; repeat (5) @(negedge clk);
        check(hunger_level, 0, "no step pulse -> no hunger");

        $display("--------------------------------------------------------");
        if (errors == 0)
            $display(">>> tb_sanity_meter_unit: ALL %0d CHECKS PASSED <<<", checks);
        else
            $fatal(1, ">>> tb_sanity_meter_unit: %0d / %0d CHECKS FAILED <<<", errors, checks);
        $finish;
    end

endmodule
