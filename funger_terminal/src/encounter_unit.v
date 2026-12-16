// ============================================================================
// Funger Hardware Engine: Encounter Selection Unit (encounter_unit.v)
// Solo RTL (FIX_PLAN §3.6, §4.11):
//   - Boss tiles: (34,6) -> ID 20 (Abyssal Overlord), (34,14) -> ID 36 (Cthulhu Titan)
//                 Both set is_boss=1, drops_key=1, elite_roll=1.
//   - Roaming tiles: priority encoder selects smallest unmet ID in 1..35 from
//                    encountered_mask[35:1] with bits 20 and 23 forced to 1.
//                    elite_roll = (rand_pct < 25).
// Pure combinational synthesizable RTL (0 latches, 0 div/mod, no simulation RNG).
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module encounter_unit (
    input  wire [5:0]  x,
    input  wire [4:0]  y,
    input  wire [36:0] encountered_mask,
    input  wire [6:0]  rand_pct,
    output reg  [5:0]  id,
    output reg         is_boss,
    output reg         drops_key,
    output reg         elite_roll
);

    wire [35:1] eff_mask;
    assign eff_mask = encountered_mask[35:1] | (35'd1 << (20 - 1)) | (35'd1 << (23 - 1));

    integer i;
    reg [5:0] roam_id;

    always @(*) begin
        // Priority encoder: scan 35 down to 1 so smallest unmet ID wins
        roam_id = 6'd1;
        for (i = 35; i >= 1; i = i - 1) begin
            if (!eff_mask[i])
                roam_id = i[5:0];
        end

        if (x == 6'd34 && y == 5'd6) begin
            id         = 6'd20;
            is_boss    = 1'b1;
            drops_key  = 1'b1;
            elite_roll = 1'b1;
        end else if (x == 6'd34 && y == 5'd14) begin
            id         = 6'd36;
            is_boss    = 1'b1;
            drops_key  = 1'b1;
            elite_roll = 1'b1;
        end else begin
            id         = roam_id;
            is_boss    = 1'b0;
            drops_key  = 1'b0;
            elite_roll = (rand_pct < 7'd25);
        end
    end

endmodule
