// ============================================================================
// Unit Testbench: tb_encounter_unit.v (FIX_PLAN §3.6, §4.11, §7.1)
// Verifies:
//   - Bosses at (34,6) -> ID 20 and (34,14) -> ID 36 (is_boss=1, drops_key=1, elite_roll=1)
//   - Roaming order = smallest unmet ID in 1..35, never 20 or 23
//   - Elite threshold strictly at rand_pct == 24 (1) vs 25 (0)
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module tb_encounter_unit;

    reg  [5:0]  x = 6'd0;
    reg  [4:0]  y = 5'd0;
    reg  [36:0] encountered_mask = 37'd0;
    reg  [6:0]  rand_pct = 7'd0;

    wire [5:0]  id;
    wire        is_boss;
    wire        drops_key;
    wire        elite_roll;

    encounter_unit dut (
        .x                (x),
        .y                (y),
        .encountered_mask (encountered_mask),
        .rand_pct         (rand_pct),
        .id               (id),
        .is_boss          (is_boss),
        .drops_key        (drops_key),
        .elite_roll       (elite_roll)
    );

    integer fail_count = 0;
    integer total_checks = 0;

    task check_cond;
        input cond;
        input [511:0] msg;
        begin
            total_checks = total_checks + 1;
            if (!cond) begin
                $display("  [FAIL] %0s", msg);
                fail_count = fail_count + 1;
            end
        end
    endtask

    integer k, expected_id, r;

    initial begin
        // 1. Boss tile (34,6) -> ID 20, even when rand_pct >= 25
        encountered_mask = 37'd0;
        x = 6'd34; y = 5'd6; rand_pct = 7'd99; #1;
        check_cond(id == 6'd20 && is_boss == 1'b1 && drops_key == 1'b1 && elite_roll == 1'b1,
                   "Boss (34,6) -> ID 20, is_boss=1, drops_key=1, elite=1");

        // 2. Boss tile (34,14) -> ID 36, even when rand_pct >= 25
        x = 6'd34; y = 5'd14; rand_pct = 7'd50; #1;
        check_cond(id == 6'd36 && is_boss == 1'b1 && drops_key == 1'b1 && elite_roll == 1'b1,
                   "Boss (34,14) -> ID 36, is_boss=1, drops_key=1, elite=1");

        // 3. Roaming smallest unmet ID across all 33 valid roaming IDs (1..35 skipping 20 & 23)
        x = 6'd14; y = 5'd2; rand_pct = 7'd50;
        encountered_mask = 37'd0;
        for (k = 1; k <= 35; k = k + 1) begin
            if (k != 20 && k != 23) begin
                #1;
                expected_id = k;
                check_cond(id == expected_id[5:0] && is_boss == 1'b0 && drops_key == 1'b0,
                           "Roaming returns smallest unmet ID (never 20 or 23)");
                check_cond(id != 6'd20 && id != 6'd23, "Roaming never emits ID 20 or 23");
                encountered_mask[k] = 1'b1;
            end
        end

        // 4. All roaming IDs met (even if bits 20 & 23 are 0) -> fallback ID 1, never 20/23
        #1;
        check_cond(id == 6'd1 && id != 6'd20 && id != 6'd23,
                   "All roaming met (bits 20/23 clear) falls back safely to ID 1");

        // 5. Out-of-order mask: bit 1..4 set, bit 5 clear, bit 6..10 set -> picks 5
        encountered_mask = 37'd0;
        encountered_mask[1] = 1'b1; encountered_mask[2] = 1'b1;
        encountered_mask[3] = 1'b1; encountered_mask[4] = 1'b1;
        encountered_mask[6] = 1'b1; encountered_mask[7] = 1'b1;
        #1;
        check_cond(id == 6'd5, "Out-of-order mask selects smallest unmet ID 5");

        // 6. Elite roll boundary check for every r in 0..99
        x = 6'd10; y = 5'd6;
        for (r = 0; r < 100; r = r + 1) begin
            rand_pct = r[6:0]; #1;
            if (r < 25) begin
                if (elite_roll != 1'b1) begin
                    $display("  [FAIL] elite_roll expected 1 at r=%0d", r);
                    fail_count = fail_count + 1;
                end
            end else begin
                if (elite_roll != 1'b0) begin
                    $display("  [FAIL] elite_roll expected 0 at r=%0d", r);
                    fail_count = fail_count + 1;
                end
            end
            total_checks = total_checks + 1;
        end

        // Explicit boundary assertions at 24 and 25
        rand_pct = 7'd24; #1;
        check_cond(elite_roll == 1'b1, "Elite roll boundary r=24 -> 1");
        rand_pct = 7'd25; #1;
        check_cond(elite_roll == 1'b0, "Elite roll boundary r=25 -> 0");

        if (fail_count == 0) begin
            $display("tb_encounter_unit: PASS (%0d checks, 0 failures)", total_checks);
        end else begin
            $display("tb_encounter_unit: FAIL (%0d / %0d checks failed)", fail_count, total_checks);
            $fatal(1);
        end
        $finish;
    end

endmodule
