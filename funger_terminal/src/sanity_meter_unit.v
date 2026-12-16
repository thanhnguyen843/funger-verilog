// ============================================================================
// Funger Hardware Engine: Sanity & Hunger Coprocessor (sanity_meter_unit.v)
// The ONLY copy of Mind and Hunger in the design (FIX_PLAN P7 / 4.5).
// Rules = the solo-game rules players see:
//   - load_en    : Mind = max_mind (100 / 130 Enki / 150 Nas'hrah), Hunger = 0
//   - step_pulse : plain-path step. If !no_hunger and step_count[4:0] == 0
//                  -> Hunger +10 (cap 100). step_count is the value AFTER the
//                  step was counted (same as the old tb).
//   - mind_sub / mind_add   : encounter -2/-6, Terror -12, coin fail -20,
//                             skill costs, Enki +5, items ... (from battle_fsm)
//                             order: sub (floor 0) then add (cap max_mind)
//   - hunger_sub / hunger_add: order: sub (floor 0) then add (cap 100)
//   - no_hunger  : Nas'hrah, Hunger is forced to 0
//   - is_panic   : Mind <= 20
//   - is_starving: Hunger >= 90
//   - starve_tick: step_pulse && !no_hunger && step_count[2:0] == 0 &&
//                  Hunger (including this step's +10) >= 90
// Writes on posedge clk only. No internal step counters.
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module sanity_meter_unit (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [7:0]  max_mind,
    input  wire        no_hunger,
    input  wire        load_en,

    input  wire        step_pulse,
    input  wire [9:0]  step_count,

    input  wire        mind_add_en,
    input  wire [7:0]  mind_add_val,
    input  wire        mind_sub_en,
    input  wire [7:0]  mind_sub_val,
    input  wire        hunger_add_en,
    input  wire [7:0]  hunger_add_val,
    input  wire        hunger_sub_en,
    input  wire [7:0]  hunger_sub_val,

    output wire [7:0]  mind_level,
    output wire [7:0]  hunger_level,
    output wire        is_panic,
    output wire        is_starving,
    output wire        starve_tick
);

    reg [7:0] r_mind;
    reg [7:0] r_hunger;

    // ------------------------------------------------------------------------
    // Mind: sub (floor 0) then add (cap max_mind)
    // ------------------------------------------------------------------------
    wire [7:0] mind_sub   = mind_sub_en ? mind_sub_val : 8'd0;
    wire [7:0] mind_add   = mind_add_en ? mind_add_val : 8'd0;
    wire [7:0] mind_after_sub = (r_mind > mind_sub) ? (r_mind - mind_sub) : 8'd0;
    wire [8:0] mind_sum   = {1'b0, mind_after_sub} + {1'b0, mind_add};
    wire [7:0] mind_next  = (mind_sum > {1'b0, max_mind}) ? max_mind : mind_sum[7:0];

    // ------------------------------------------------------------------------
    // Hunger: step gain, then sub (floor 0), then add (cap 100)
    // ------------------------------------------------------------------------
    wire       step_gain  = step_pulse && (step_count[4:0] == 5'd0);
    wire [8:0] hng_step   = {1'b0, r_hunger} + (step_gain ? 9'd10 : 9'd0);
    wire [7:0] hng_stepc  = (hng_step > 9'd100) ? 8'd100 : hng_step[7:0];
    wire [7:0] hng_sub    = hunger_sub_en ? hunger_sub_val : 8'd0;
    wire [7:0] hng_add    = hunger_add_en ? hunger_add_val : 8'd0;
    wire [7:0] hng_after_sub = (hng_stepc > hng_sub) ? (hng_stepc - hng_sub) : 8'd0;
    wire [8:0] hng_sum    = {1'b0, hng_after_sub} + {1'b0, hng_add};
    wire [7:0] hunger_next = (hng_sum > 9'd100) ? 8'd100 : hng_sum[7:0];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            r_mind   <= 8'd100;
            r_hunger <= 8'd0;
        end else if (load_en) begin
            r_mind   <= max_mind;
            r_hunger <= 8'd0;
        end else begin
            r_mind   <= mind_next;
            r_hunger <= no_hunger ? 8'd0 : hunger_next;
        end
    end

    assign mind_level   = r_mind;
    assign hunger_level = r_hunger;
    assign is_panic     = (r_mind <= 8'd20);
    assign is_starving  = (r_hunger >= 8'd90);
    assign starve_tick  = step_pulse && !no_hunger && (step_count[2:0] == 3'd0) && (hng_stepc >= 8'd90);

endmodule
