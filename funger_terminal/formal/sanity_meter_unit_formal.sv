`timescale 1ns / 1ps
`include "battle_defs.vh"

module sanity_meter_unit_formal (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] max_mind,
    input  wire       no_hunger,
    input  wire       load_en,
    input  wire       step_pulse,
    input  wire [9:0] step_count,
    input  wire       mind_add_en,
    input  wire [7:0] mind_add_val,
    input  wire       mind_sub_en,
    input  wire [7:0] mind_sub_val,
    input  wire       hunger_add_en,
    input  wire [7:0] hunger_add_val,
    input  wire       hunger_sub_en,
    input  wire [7:0] hunger_sub_val
);

    wire [7:0] mind_level;
    wire [7:0] hunger_level;
    wire       is_panic;
    wire       is_starving;
    wire       starve_tick;

    sanity_meter_unit dut (
        .clk(clk),
        .rst_n(rst_n),
        .max_mind(max_mind),
        .no_hunger(no_hunger),
        .load_en(load_en),
        .step_pulse(step_pulse),
        .step_count(step_count),
        .mind_add_en(mind_add_en),
        .mind_add_val(mind_add_val),
        .mind_sub_en(mind_sub_en),
        .mind_sub_val(mind_sub_val),
        .hunger_add_en(hunger_add_en),
        .hunger_add_val(hunger_add_val),
        .hunger_sub_en(hunger_sub_en),
        .hunger_sub_val(hunger_sub_val),
        .mind_level(mind_level),
        .hunger_level(hunger_level),
        .is_panic(is_panic),
        .is_starving(is_starving),
        .starve_tick(starve_tick)
    );

    reg f_past_valid = 1'b0;
    always @(posedge clk) f_past_valid <= 1'b1;

    // L1: Input Contracts (valid solo hero max_mind in {100, 130, 150})
    always @(*) begin
        if (!f_past_valid)
            assume (rst_n == 1'b0);
        else
            assume (rst_n == 1'b1);
        assume (max_mind == 8'd100 || max_mind == 8'd130 || max_mind == 8'd150);
    end

    always @(posedge clk) begin
        if (f_past_valid && rst_n) begin
            // L3: Mind and Hunger strictly bounded
            assert (mind_level <= 8'd150);
            assert (hunger_level <= 8'd100);

            // L4: Status flag consistency
            assert (is_panic == (mind_level <= 8'd20));
            assert (is_starving == (hunger_level >= 8'd90));

            // L4: Nas'hrah no_hunger contract
            if ($past(rst_n) && $past(no_hunger)) begin
                assert (hunger_level == 8'd0);
            end
            if (no_hunger || !step_pulse) begin
                assert (!starve_tick);
            end

            // L7: Cover panic, starving, and starve_tick
            cover (is_panic == 1'b1);
            cover (is_starving == 1'b1);
            cover (starve_tick == 1'b1);
        end
    end

endmodule
