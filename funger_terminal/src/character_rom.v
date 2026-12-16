// ----------------------------------------------------------------------------
// Module: character_rom.v   (Solo-RTL, branch refactor/solo-rtl)
// Database for 8 selectable explorers (ID 1..8), purely combinational ROM.
//
// Difficulty profiles (is_hard_mode):
//   1'b1 Hard   : Terror & Starvation - base stats kept as-is (1.0x)
//   1'b0 Normal : Fear & Hunger       - hardware bit-shift boost
//                   HP  = base_hp  + (base_hp  >> 2)   (+25%)
//                   ATK = base_atk + (base_atk >> 1)   (+50%)
//                   DEF = base_def + (base_def >> 1)   (+50%)
//
// Dodge / MaxTox / BagCap / MaxMind do not depend on difficulty.
// Unknown IDs (0, 9..15) fall back to a neutral "Explorer" profile.
// Fully synthesizable combinational logic (shift and add only).
// ----------------------------------------------------------------------------

`timescale 1ns / 1ps

module character_rom (
    input  wire [3:0]   char_id,
    input  wire         is_hard_mode,   // 0: Normal (boosted), 1: Hard (base)
    output reg  [7:0]   char_hp,
    output reg  [7:0]   char_atk,
    output reg  [7:0]   char_def,
    output reg  [6:0]   char_dodge,
    output reg  [7:0]   char_max_tox,
    output reg  [3:0]   char_bag_cap,
    output reg  [7:0]   char_max_mind
);

    reg [7:0] base_hp;
    reg [7:0] base_atk;
    reg [7:0] base_def;

    always @(*) begin
        case (char_id)
            4'd1: begin // Cahara
                base_hp       = 8'd125;
                base_atk      = 8'd22;
                base_def      = 8'd14;
                char_dodge    = 7'd25;
                char_max_tox  = 8'd100;
                char_bag_cap  = 4'd10;
                char_max_mind = 8'd100;
            end
            4'd2: begin // D'arce
                base_hp       = 8'd145;
                base_atk      = 8'd20;
                base_def      = 8'd20;
                char_dodge    = 7'd5;
                char_max_tox  = 8'd100;
                char_bag_cap  = 4'd5;
                char_max_mind = 8'd100;
            end
            4'd3: begin // Enki
                base_hp       = 8'd95;
                base_atk      = 8'd32;
                base_def      = 8'd16;
                char_dodge    = 7'd10;
                char_max_tox  = 8'd100;
                char_bag_cap  = 4'd5;
                char_max_mind = 8'd130;
            end
            4'd4: begin // Ragnvaldr
                base_hp       = 8'd155;
                base_atk      = 8'd26;
                base_def      = 8'd12;
                char_dodge    = 7'd5;
                char_max_tox  = 8'd150;
                char_bag_cap  = 4'd5;
                char_max_mind = 8'd100;
            end
            4'd5: begin // Le'garde
                base_hp       = 8'd130;
                base_atk      = 8'd24;
                base_def      = 8'd16;
                char_dodge    = 7'd15;
                char_max_tox  = 8'd100;
                char_bag_cap  = 4'd5;
                char_max_mind = 8'd100;
            end
            4'd6: begin // Moonless
                base_hp       = 8'd115;
                base_atk      = 8'd28;
                base_def      = 8'd16;
                char_dodge    = 7'd30;
                char_max_tox  = 8'd100;
                char_bag_cap  = 4'd5;
                char_max_mind = 8'd100;
            end
            4'd7: begin // The Girl
                base_hp       = 8'd105;
                base_atk      = 8'd20;
                base_def      = 8'd26;
                char_dodge    = 7'd35;
                char_max_tox  = 8'd100;
                char_bag_cap  = 4'd5;
                char_max_mind = 8'd100;
            end
            4'd8: begin // Nas'hrah
                base_hp       = 8'd90;
                base_atk      = 8'd36;
                base_def      = 8'd14;
                char_dodge    = 7'd15;
                char_max_tox  = 8'd100;
                char_bag_cap  = 4'd5;
                char_max_mind = 8'd150;
            end
            default: begin // Explorer (fallback)
                base_hp       = 8'd110;
                base_atk      = 8'd20;
                base_def      = 8'd14;
                char_dodge    = 7'd10;
                char_max_tox  = 8'd100;
                char_bag_cap  = 4'd5;
                char_max_mind = 8'd100;
            end
        endcase

        if (is_hard_mode) begin
            // Hard: base stats, unchanged
            char_hp  = base_hp;
            char_atk = base_atk;
            char_def = base_def;
        end else begin
            // Normal: shift-and-add boost (HP x1.25, ATK/DEF x1.5)
            char_hp  = base_hp  + (base_hp  >> 2);
            char_atk = base_atk + (base_atk >> 1);
            char_def = base_def + (base_def >> 1);
        end
    end

endmodule