// ============================================================================
// tb_wave_stance.v - Self-checking waveform generator for WF-4
// Verifies all 4 tactical stances for base ATK=33, DEF=21 (Normal mode).
// Output VCD: sim/wf4_stance.vcd (0..60 ns, 10 ns clock)
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module tb_wave_stance;

    reg        clk = 1'b0;
    reg        rst_n = 1'b0;
    reg        stance_cmd_en = 1'b0;
    reg  [1:0] stance_select = `STANCE_BALANCED;
    reg  [7:0] base_atk = 8'd33;
    reg  [7:0] base_def = 8'd21;
    reg        is_hard_mode = 1'b0;

    wire [1:0] curr_stance;
    wire [7:0] eff_atk, eff_def, turn_regen_hp;
    wire [6:0] evasion_pct, flee_success_pct;

    always #5 clk = ~clk;

    tactical_stance_unit dut (
        .clk             (clk),
        .rst_n           (rst_n),
        .stance_cmd_en   (stance_cmd_en),
        .stance_select   (stance_select),
        .base_atk        (base_atk),
        .base_def        (base_def),
        .is_hard_mode    (is_hard_mode),
        .curr_stance     (curr_stance),
        .eff_atk         (eff_atk),
        .eff_def         (eff_def),
        .evasion_pct     (evasion_pct),
        .flee_success_pct(flee_success_pct),
        .turn_regen_hp   (turn_regen_hp)
    );

    integer pass_cnt = 0;
    integer fail_cnt = 0;

    task check_stance;
        input [1:0] exp_st;
        input [7:0] exp_atk;
        input [7:0] exp_def;
        input [6:0] exp_eva;
        input [6:0] exp_flee;
        input [7:0] exp_regen;
        begin
            #1;
            if (curr_stance !== exp_st || eff_atk !== exp_atk || eff_def !== exp_def ||
                evasion_pct !== exp_eva || flee_success_pct !== exp_flee || turn_regen_hp !== exp_regen) begin
                $display("[FAIL] WF-4 stance=%0d: got atk=%0d def=%0d eva=%0d flee=%0d regen=%0d",
                         curr_stance, eff_atk, eff_def, evasion_pct, flee_success_pct, turn_regen_hp);
                fail_cnt = fail_cnt + 1;
            end else begin
                pass_cnt = pass_cnt + 1;
            end
        end
    endtask

    initial begin
        $dumpfile("sim/wf4_stance.vcd");
        $dumpvars(0, tb_wave_stance);

        #10 rst_n = 1'b1;
        // Balanced (reset default)
        @(negedge clk);
        check_stance(`STANCE_BALANCED, 8'd33, 8'd21, 7'd10, 7'd65, 8'd0);

        // Berserk: ATK 33->41, DEF 21->16
        stance_select = `STANCE_BERSERK;
        stance_cmd_en = 1'b1;
        @(posedge clk); #1;
        stance_cmd_en = 1'b0;
        check_stance(`STANCE_BERSERK, 8'd41, 8'd16, 7'd5, 7'd40, 8'd0);

        // Iron Guard: ATK 33->29, DEF 21->31, Regen 6
        @(negedge clk);
        stance_select = `STANCE_IRON_GUARD;
        stance_cmd_en = 1'b1;
        @(posedge clk); #1;
        stance_cmd_en = 1'b0;
        check_stance(`STANCE_IRON_GUARD, 8'd29, 8'd31, 7'd15, 7'd50, 8'd6);

        // Agile: ATK 33, DEF 21, Evasion 35%, Flee 90%
        @(negedge clk);
        stance_select = `STANCE_AGILE;
        stance_cmd_en = 1'b1;
        @(posedge clk); #1;
        stance_cmd_en = 1'b0;
        check_stance(`STANCE_AGILE, 8'd33, 8'd21, 7'd35, 7'd90, 8'd0);

        @(posedge clk);
        if (fail_cnt != 0) begin
            $display("RESULT: tb_wave_stance FAIL (%0d passed, %0d failed)", pass_cnt, fail_cnt);
            $fatal(1);
        end
        $display("RESULT: tb_wave_stance PASS (%0d checks, 0 errors)", pass_cnt);
        $finish;
    end

endmodule
