// ============================================================================
// Module: monster_rom.v
// Unified Database for:
//   - 20 Retro Monsters (IDs 1 to 20, from monster.v)
//   - 16 Fantasy Creatures (IDs 21 to 36, from fantasy_creatures.v)
//   - ID 23: Mimic (Deceitful Chest Horror - Spawn Weight 0, Never Elite)
//   - Selected Elites with low spawn probability (Weight 1-2) & +20% Stats
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module monster_rom (
    input  wire [5:0]  monster_id,   // 1 to 36
    input  wire        is_elite,     // 1: Elite Monster (+20% stats)
    output reg  [7:0]  base_hp,
    output reg  [7:0]  base_atk,
    output reg  [7:0]  base_def,
    output reg  [7:0]  spawn_weight,
    output reg         is_default_elite,
    output reg  [1:0]  archetype
);

    reg [7:0] raw_hp;
    reg [7:0] raw_atk;
    reg [7:0] raw_def;

    always @(*) begin
        is_default_elite = 1'b0;
        case (monster_id)
            6'd1, 6'd2, 6'd26:  archetype = `ARCHETYPE_SPECTRAL;
            6'd4, 6'd19, 6'd22: archetype = `ARCHETYPE_ARMORED;
            6'd7, 6'd20, 6'd28: archetype = `ARCHETYPE_TERROR;
            default:            archetype = `ARCHETYPE_NORMAL;
        endcase

        case (monster_id)
            // --- Part 1: Retro Monsters (1 to 20) ---
            6'd1:  begin raw_hp = 8'd85;  raw_atk = 8'd21; raw_def = 8'd12; spawn_weight = 8'd8; end // Mage Ghost
            6'd2:  begin raw_hp = 8'd80;  raw_atk = 8'd19; raw_def = 8'd10; spawn_weight = 8'd9; end // Classic Ghost
            6'd3:  begin raw_hp = 8'd110; raw_atk = 8'd16; raw_def = 8'd18; spawn_weight = 8'd8; end // Maw Slime
            6'd4:  begin raw_hp = 8'd150; raw_atk = 8'd24; raw_def = 8'd22; spawn_weight = 8'd2; is_default_elite = 1'b1; end // Brachio Titan [ELITE]
            6'd5:  begin raw_hp = 8'd100; raw_atk = 8'd20; raw_def = 8'd16; spawn_weight = 8'd7; end // Antler Totem
            6'd6:  begin raw_hp = 8'd115; raw_atk = 8'd22; raw_def = 8'd14; spawn_weight = 8'd6; end // Kraken Octopus
            6'd7:  begin raw_hp = 8'd90;  raw_atk = 8'd25; raw_def = 8'd10; spawn_weight = 8'd7; end // Beholder Eye
            6'd8:  begin raw_hp = 8'd95;  raw_atk = 8'd24; raw_def = 8'd14; spawn_weight = 8'd8; end // Shadow Swordsman
            6'd9:  begin raw_hp = 8'd120; raw_atk = 8'd14; raw_def = 8'd24; spawn_weight = 8'd7; end // Giant Snail
            6'd10: begin raw_hp = 8'd90;  raw_atk = 8'd23; raw_def = 8'd12; spawn_weight = 8'd8; end // Grave Spider
            6'd11: begin raw_hp = 8'd85;  raw_atk = 8'd20; raw_def = 8'd14; spawn_weight = 8'd8; end // Dungeon Ant
            6'd12: begin raw_hp = 8'd105; raw_atk = 8'd18; raw_def = 8'd16; spawn_weight = 8'd7; end // Battle Llama
            6'd13: begin raw_hp = 8'd85;  raw_atk = 8'd24; raw_def = 8'd8;  spawn_weight = 8'd8; end // Shadow Hound
            6'd14: begin raw_hp = 8'd95;  raw_atk = 8'd19; raw_def = 8'd14; spawn_weight = 8'd8; end // Forest Stag
            6'd15: begin raw_hp = 8'd80;  raw_atk = 8'd18; raw_def = 8'd12; spawn_weight = 8'd9; end // Cave Gnome
            6'd16: begin raw_hp = 8'd100; raw_atk = 8'd21; raw_def = 8'd18; spawn_weight = 8'd7; end // Mini Knight
            6'd17: begin raw_hp = 8'd105; raw_atk = 8'd23; raw_def = 8'd12; spawn_weight = 8'd6; end // Little Drake
            6'd18: begin raw_hp = 8'd95;  raw_atk = 8'd15; raw_def = 8'd20; spawn_weight = 8'd8; end // Shadow Slug
            6'd19: begin raw_hp = 8'd140; raw_atk = 8'd22; raw_def = 8'd24; spawn_weight = 8'd2; is_default_elite = 1'b1; end // Dark Construct [ELITE]
            6'd20: begin raw_hp = 8'd160; raw_atk = 8'd28; raw_def = 8'd20; spawn_weight = 8'd1; is_default_elite = 1'b1; end // Abyssal Overlord [ELITE]

            // --- Part 2: Fantasy Creatures (21 to 36) ---
            6'd21: begin raw_hp = 8'd115; raw_atk = 8'd24; raw_def = 8'd14; spawn_weight = 8'd6; end // Wyvern
            6'd22: begin raw_hp = 8'd110; raw_atk = 8'd20; raw_def = 8'd20; spawn_weight = 8'd6; end // Gargoyle
            6'd23: begin raw_hp = 8'd95;  raw_atk = 8'd22; raw_def = 8'd12; spawn_weight = 8'd0; end // Mimic (CHEST ONLY, NOT ELITE)
            6'd24: begin raw_hp = 8'd145; raw_atk = 8'd26; raw_def = 8'd16; spawn_weight = 8'd2; is_default_elite = 1'b1; end // Hydra [ELITE]
            6'd25: begin raw_hp = 8'd85;  raw_atk = 8'd23; raw_def = 8'd10; spawn_weight = 8'd8; end // Imp Demon
            6'd26: begin raw_hp = 8'd95;  raw_atk = 8'd22; raw_def = 8'd12; spawn_weight = 8'd7; end // Spectral Beast
            6'd27: begin raw_hp = 8'd130; raw_atk = 8'd18; raw_def = 8'd22; spawn_weight = 8'd5; end // Treant
            6'd28: begin raw_hp = 8'd100; raw_atk = 8'd25; raw_def = 8'd12; spawn_weight = 8'd5; end // Beholder
            6'd29: begin raw_hp = 8'd155; raw_atk = 8'd22; raw_def = 8'd25; spawn_weight = 8'd2; is_default_elite = 1'b1; end // Stone Golem [ELITE]
            6'd30: begin raw_hp = 8'd135; raw_atk = 8'd27; raw_def = 8'd18; spawn_weight = 8'd2; is_default_elite = 1'b1; end // Sun Chimera [ELITE]
            6'd31: begin raw_hp = 8'd100; raw_atk = 8'd21; raw_def = 8'd15; spawn_weight = 8'd6; end // Siren Naga
            6'd32: begin raw_hp = 8'd110; raw_atk = 8'd20; raw_def = 8'd18; spawn_weight = 8'd5; end // Unicorn
            6'd33: begin raw_hp = 8'd150; raw_atk = 8'd25; raw_def = 8'd20; spawn_weight = 8'd2; is_default_elite = 1'b1; end // Ouroboros [ELITE]
            6'd34: begin raw_hp = 8'd115; raw_atk = 8'd24; raw_def = 8'd15; spawn_weight = 8'd5; end // Anubis Warrior
            6'd35: begin raw_hp = 8'd125; raw_atk = 8'd29; raw_def = 8'd14; spawn_weight = 8'd2; is_default_elite = 1'b1; end // Phoenix [ELITE]
            6'd36: begin raw_hp = 8'd170; raw_atk = 8'd30; raw_def = 8'd22; spawn_weight = 8'd1; is_default_elite = 1'b1; end // Cthulhu Abomination [ELITE]
            default: begin
                raw_hp = 8'd100; raw_atk = 8'd20; raw_def = 8'd12; spawn_weight = 8'd5;
            end
        endcase

        // Boost stats by +20% if Elite (Mimic is never elite) via 16-bit shift-scale (~51/256 = 19.92%)
        if (is_elite && monster_id != 6'd23) begin
            base_hp  = raw_hp  + (({8'd0, raw_hp}  * 8'd51) >> 8);
            base_atk = raw_atk + (({8'd0, raw_atk} * 8'd51) >> 8);
            base_def = raw_def + (({8'd0, raw_def} * 8'd51) >> 8);
        end else begin
            base_hp  = raw_hp;
            base_atk = raw_atk;
            base_def = raw_def;
        end
    end

endmodule
