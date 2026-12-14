// ------------------------------------------------------------------------
// chest_unit.v - Combinational chest / Key Vault resolver (Solo-RTL, Task 3)
// Pure combinational, synthesizable. No division, modulo, delay or init blocks.
// ------------------------------------------------------------------------
`timescale 1ns / 1ps
`include "battle_defs.vh"
`include "solo_rtl_defs.vh"

// ---- Fallback macros (only used when the shared headers lack them) ----------
`ifndef ITEM_KEY
`define ITEM_KEY            4'd3
`endif
`ifndef ITEM_BREAD
`define ITEM_BREAD          4'd4
`endif
`ifndef ITEM_MEAT
`define ITEM_MEAT           4'd5
`endif
`ifndef ITEM_POPPY
`define ITEM_POPPY          4'd1
`endif
`ifndef ITEM_HERB
`define ITEM_HERB           4'd2
`endif
`ifndef ITEM_VIAL
`define ITEM_VIAL           4'd6
`endif
`ifndef EV_NONE
`define EV_NONE             7'd0
`endif
`ifndef EV_VAULT_DISARM
`define EV_VAULT_DISARM     7'd11
`endif
`ifndef EV_TOTEM_TRAP
`define EV_TOTEM_TRAP       7'd12
`endif
`ifndef EV_TRAP_HIT
`define EV_TRAP_HIT         7'd13
`endif
`ifndef EV_MIMIC
`define EV_MIMIC            7'd14
`endif
`ifndef EV_CHEST_LOOT
`define EV_CHEST_LOOT       7'd15
`endif
`ifndef CHEST_BIT_KEY
`define CHEST_BIT_KEY       0
`endif
`ifndef CHEST_BIT_BREAD_MEAT
`define CHEST_BIT_BREAD_MEAT 1
`endif
`ifndef CHEST_BIT_HERB_VIAL
`define CHEST_BIT_HERB_VIAL 2
`endif
`ifndef CHEST_BIT_POPPY2
`define CHEST_BIT_POPPY2    3
`endif

module chest_unit (
    input  wire [5:0] x,
    input  wire [4:0] y,
    input  wire [3:0] hero_id,
    input  wire [7:0] hp,
    input  wire [7:0] cnt_totem,
    input  wire [1:0] keys,
    input  wire       mimic_met,
    input  wire [6:0] roll1,
    input  wire [6:0] roll2,

    output reg        is_vault,
    output reg        start_mimic,
    output reg        set_mimic_met,
    output reg        open_chest_screen,
    output reg        try_totem_revive,
    output reg        trigger_game_over,
    output reg  [5:0] killer_id,
    output reg        hp_we,
    output reg  [7:0] new_hp,
    output reg        recv_en1,
    output reg  [3:0] recv_type1,
    output reg  [7:0] recv_amt1,
    output reg        recv_en2,
    output reg  [3:0] recv_type2,
    output reg  [7:0] recv_amt2,
    output reg  [3:0] loot_flags,
    output reg  [6:0] event_code,
    output reg  [7:0] event_arg0,
    output reg  [7:0] event_arg1
);

    // Key Vault coordinates: (6,11), (12,17), (26,17)
    wire at_vault_a = (x == 6'd6)  && (y == 5'd11);
    wire at_vault_b = (x == 6'd12) && (y == 5'd17);
    wire at_vault_c = (x == 6'd26) && (y == 5'd17);
    wire at_vault   = at_vault_a | at_vault_b | at_vault_c;

    wire       keys_lt3    = (keys < 2'd3);
    wire [1:0] keys_after  = keys_lt3 ? (keys + 2'd1) : keys;
    wire       trap_immune = (hero_id == 4'd1) || (hero_id == 4'd5); // Cahara / Le'garde
    wire       hp_low      = (hp <= 8'd20);
    wire       mimic_roll  = (roll1 < 7'd25) && !mimic_met;

    always @(*) begin
        // Defaults (no latches)
        is_vault          = at_vault;
        start_mimic       = 1'b0;
        set_mimic_met     = 1'b0;
        open_chest_screen = 1'b0;
        try_totem_revive  = 1'b0;
        trigger_game_over = 1'b0;
        killer_id         = 6'd0;
        hp_we             = 1'b0;
        new_hp            = hp;
        recv_en1          = 1'b0;
        recv_type1        = `ITEM_NONE;
        recv_amt1         = 8'd0;
        recv_en2          = 1'b0;
        recv_type2        = `ITEM_NONE;
        recv_amt2         = 8'd0;
        loot_flags        = 4'd0;
        event_code        = `EV_NONE;
        event_arg0        = 8'd0;
        event_arg1        = 8'd0;

        if (at_vault) begin
            // ---- A. Key Vault ----
            if (keys_lt3) begin
                recv_en1   = 1'b1;
                recv_type1 = `ITEM_KEY;
                recv_amt1  = 8'd1;
            end

            event_arg0 = {6'd0, keys_after};

            if (trap_immune) begin
                event_code = `EV_VAULT_DISARM;
            end else if (hp_low) begin
                try_totem_revive = 1'b1;
                if (cnt_totem > 8'd0) begin
                    event_code = `EV_TOTEM_TRAP;
                end else begin
                    trigger_game_over = 1'b1;
                    killer_id         = 6'd62;
                    event_code        = `EV_TRAP_HIT;
                end
            end else begin
                hp_we      = 1'b1;
                new_hp     = hp - 8'd20;
                event_code = `EV_TRAP_HIT;
            end
        end else begin
            // ---- B. Normal chest ----
            if (mimic_roll) begin
                start_mimic   = 1'b1;
                set_mimic_met = 1'b1;
                event_code    = `EV_MIMIC;
            end else begin
                open_chest_screen = 1'b1;
                event_code        = `EV_CHEST_LOOT;
                event_arg0        = {2'd0, x};
                event_arg1        = {3'd0, y};

                if (roll2 < 7'd35) begin
                    if (keys_lt3) begin
                        recv_en1   = 1'b1;
                        recv_type1 = `ITEM_KEY;
                        recv_amt1  = 8'd1;
                        loot_flags[`CHEST_BIT_KEY] = 1'b1;
                    end
                end else if (roll2 < 7'd65) begin
                    recv_en1   = 1'b1;
                    recv_type1 = `ITEM_BREAD;
                    recv_amt1  = 8'd2;
                    recv_en2   = 1'b1;
                    recv_type2 = `ITEM_MEAT;
                    recv_amt2  = 8'd1;
                    loot_flags[`CHEST_BIT_BREAD_MEAT] = 1'b1;
                end else if (roll2 < 7'd85) begin
                    recv_en1   = 1'b1;
                    recv_type1 = `ITEM_HERB;
                    recv_amt1  = 8'd1;
                    recv_en2   = 1'b1;
                    recv_type2 = `ITEM_VIAL;
                    recv_amt2  = 8'd1;
                    loot_flags[`CHEST_BIT_HERB_VIAL] = 1'b1;
                end else begin
                    recv_en1   = 1'b1;
                    recv_type1 = `ITEM_POPPY;
                    recv_amt1  = 8'd2;
                    loot_flags[`CHEST_BIT_POPPY2] = 1'b1;
                end
            end
        end
    end

endmodule