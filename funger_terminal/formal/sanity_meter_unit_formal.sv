`timescale 1ns / 1ps
`include "battle_defs.vh"

module sanity_meter_unit_formal (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        is_hard_mode,
    input  wire        step_pulse,
    input  wire        encounter_pulse,
    input  wire        panic_strike_pulse,
    input  wire        mind_restore_en,
    input  wire [7:0]  mind_restore_val,
    input  wire        hunger_restore_en,
    input  wire [7:0]  hunger_restore_val
);

    wire [7:0] mind_level;
    wire [7:0] hunger_level;
    wire       is_panic;
    wire       is_starving;
    wire [6:0] atk_penalty_pct;
    wire       starve_dmg_pulse;

    sanity_meter_unit dut (
        .clk(clk),
        .rst_n(rst_n),
        .is_hard_mode(is_hard_mode),
        .step_pulse(step_pulse),
        .encounter_pulse(encounter_pulse),
        .panic_strike_pulse(panic_strike_pulse),
        .mind_restore_en(mind_restore_en),
        .mind_restore_val(mind_restore_val),
        .hunger_restore_en(hunger_restore_en),
        .hunger_restore_val(hunger_restore_val),
        .mind_level(mind_level),
        .hunger_level(hunger_level),
        .is_panic(is_panic),
        .is_starving(is_starving),
        .atk_penalty_pct(atk_penalty_pct),
        .starve_dmg_pulse(starve_dmg_pulse)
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
            // L3: Mind and Hunger strictly bounded in [0, 100]
            assert (mind_level <= 8'd100);
            assert (hunger_level <= 8'd100);

            // L4: Status flag consistency
            assert (is_panic == (mind_level <= 8'd20));
            assert (is_starving == (hunger_level >= 8'd90));
            assert (atk_penalty_pct == (is_panic ? (is_hard_mode ? 7'd25 : 7'd10) : 7'd0));

            // L7: Cover panic state
            cover (is_panic == 1'b1);
        end
    end

endmodule
