`timescale 1ns / 1ps
`include "battle_defs.vh"

module tactical_stance_unit_formal (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        stance_cmd_en,
    input  wire [1:0]  stance_select,
    input  wire [7:0]  base_atk,
    input  wire [7:0]  base_def,
    input  wire        is_hard_mode
);

    wire [1:0] curr_stance;
    wire [7:0] eff_atk;
    wire [7:0] eff_def;
    wire [6:0] evasion_pct;
    wire [6:0] flee_success_pct;
    wire [7:0] turn_regen_hp;

    tactical_stance_unit dut (
        .clk(clk),
        .rst_n(rst_n),
        .stance_cmd_en(stance_cmd_en),
        .stance_select(stance_select),
        .base_atk(base_atk),
        .base_def(base_def),
        .is_hard_mode(is_hard_mode),
        .curr_stance(curr_stance),
        .eff_atk(eff_atk),
        .eff_def(eff_def),
        .evasion_pct(evasion_pct),
        .flee_success_pct(flee_success_pct),
        .turn_regen_hp(turn_regen_hp)
    );

    reg f_past_valid = 1'b0;
    always @(posedge clk) f_past_valid <= 1'b1;

    always @(*) begin
        if (!f_past_valid)
            assume (rst_n == 1'b0);
        else
            assume (rst_n == 1'b1);
    end

    always @(posedge clk) begin
        if (f_past_valid && rst_n) begin
            // L3: Minimum stat floor invariant
            assert (eff_atk >= 8'd1);
            assert (eff_def >= 8'd1);
            assert (evasion_pct <= 7'd100);
            assert (flee_success_pct <= 7'd100);

            // L4: Iron Guard regen invariant
            if (curr_stance == `STANCE_IRON_GUARD)
                assert (turn_regen_hp == (is_hard_mode ? 8'd3 : 8'd6));
            else
                assert (turn_regen_hp == 8'd0);

            // L7: Cover all 4 stances
            cover (curr_stance == `STANCE_BALANCED);
            cover (curr_stance == `STANCE_BERSERK);
            cover (curr_stance == `STANCE_IRON_GUARD);
            cover (curr_stance == `STANCE_AGILE);
        end
    end

endmodule
