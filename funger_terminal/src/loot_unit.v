// ============================================================================
// Funger Hardware Engine: Victory Loot & Pity Safety Net Unit (loot_unit.v)
// Solo RTL (FIX_PLAN §2, §3.13, §4.1.4, §4.11):
//   loot_flags[6:0]:
//     [0] BOSS_KEY      [1] ELITE_KEY     [2] ELITE_BOUNTY (meat+vial)
//     [3] KEY_25        [4] BREAD         [5] POPPY         [6] PITY_KEY
// Pure combinational synthesizable RTL (0 latches, 0 div/mod, no simulation RNG).
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module loot_unit (
    input  wire       drops_key,
    input  wire       elite,
    input  wire [5:0] id,
    input  wire [1:0] keys,
    input  wire [3:0] kills,        // kills after +1 for this victory
    input  wire [6:0] rand_pct,
    output reg  [6:0] loot_flags,
    output reg  [1:0] key_gain,     // 0, 1, or 2 (main drop + pity)
    output reg  [1:0] bread_gain,
    output reg  [1:0] poppy_gain,
    output reg  [1:0] meat_gain,
    output reg  [1:0] vial_gain
);

    reg       base_key;
    reg       pity_key;
    reg [1:0] k_after;
    reg [3:0] kills_left;
    reg [3:0] keys_needed;

    always @(*) begin
        loot_flags = 7'd0;
        base_key   = 1'b0;
        pity_key   = 1'b0;
        bread_gain = 2'd0;
        poppy_gain = 2'd0;
        meat_gain  = 2'd0;
        vial_gain  = 2'd0;

        // 1. Primary combat loot branch (§3.13)
        if (drops_key && (keys < 2'd3)) begin
            base_key      = 1'b1;
            loot_flags[0] = 1'b1; // BOSS_KEY
        end else if (elite || (id == 6'd23)) begin
            if ((rand_pct < 7'd60) && (keys < 2'd3)) begin
                base_key      = 1'b1;
                loot_flags[1] = 1'b1; // ELITE_KEY
            end
            meat_gain     = 2'd1;
            vial_gain     = 2'd1;
            loot_flags[2] = 1'b1; // ELITE_BOUNTY
        end else begin
            if ((rand_pct < 7'd25) && (keys < 2'd3)) begin
                base_key      = 1'b1;
                loot_flags[3] = 1'b1; // KEY_25
            end else if (rand_pct < 7'd60) begin
                bread_gain    = 2'd1;
                loot_flags[4] = 1'b1; // BREAD
            end else begin
                poppy_gain    = 2'd1;
                loot_flags[5] = 1'b1; // POPPY
            end
        end

        // 2. Pity safety net evaluated after primary key drop (§2, §3.13)
        k_after     = keys + {1'b0, base_key};
        kills_left  = (kills >= 4'd10) ? 4'd0 : (4'd10 - kills);
        keys_needed = 4'd3 - {2'd0, k_after};

        if (k_after < 2'd3) begin
            if ((kills_left <= keys_needed) ||
                ((kills >= 4'd3) && (k_after == 2'd0)) ||
                ((kills >= 4'd6) && (k_after <= 2'd1)) ||
                ((kills >= 4'd8) && (k_after <= 2'd2))) begin
                pity_key      = 1'b1;
                loot_flags[6] = 1'b1; // PITY_KEY
            end
        end

        key_gain = {1'b0, base_key} + {1'b0, pity_key};
    end

endmodule
