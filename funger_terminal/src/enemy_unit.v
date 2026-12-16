// ============================================================================
// Funger Hardware Engine: Enemy Register File (enemy_unit.v)
// Holds the current enemy: id, flags, HP, ATK, DEF, archetype, 5 limb HPs,
// crawling / disarmed / left-arm-broken flags.
//   load_en      : encounter, limb init (FIX_PLAN 3.6 step 4)
//   hit_en       : player limb hit (FIX_PLAN 3.8), hit/miss decided by caller
//   skill_dmg_en : skill damage to total HP only (FIX_PLAN 3.9)
//   coin_parry   : HP -20
//   set_*        : skill side effects (ATK/DEF/archetype/crawl)
// All "-x" saturate at 0. Writes on posedge clk only. One strobe per clock is
// expected; if several are high, priority is load > hit > skill > coin.
// The set_* strobes may be combined with skill_dmg_en in the same clock.
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module enemy_unit (
    input  wire       clk,
    input  wire       rst_n,

    input  wire       load_en,
    input  wire [5:0] load_id,
    input  wire       load_elite,
    input  wire       load_drops_key,
    input  wire [7:0] rom_hp,
    input  wire [7:0] rom_atk,
    input  wire [7:0] rom_def,
    input  wire [1:0] rom_arch,

    input  wire       hit_en,
    input  wire [2:0] hit_limb,
    input  wire [7:0] hit_dmg,

    input  wire       skill_dmg_en,
    input  wire [7:0] skill_dmg,
    input  wire       set_atk_en,
    input  wire [7:0] set_atk,
    input  wire       set_def_en,
    input  wire [7:0] set_def,
    input  wire       set_arch_en,
    input  wire [1:0] set_arch,
    input  wire       set_crawl,

    input  wire       coin_parry,

    output reg  [5:0] id,
    output reg        elite,
    output reg        drops_key,
    output reg  [7:0] hp,
    output reg  [7:0] max_hp,
    output reg  [7:0] atk,
    output reg  [7:0] def,
    output reg  [1:0] arch,
    output reg  [7:0] head,
    output reg  [7:0] torso,
    output reg  [7:0] arm_r,
    output reg  [7:0] arm_l,
    output reg  [7:0] legs,
    output reg        crawling,
    output reg        disarmed,
    output reg        l_arm_broken,

    // Combinational preview of what hit_en would do this clock (for event codes)
    output wire       hit_breaks_limb,   // targeted limb reaches 0 (or crawling head execute)
    output wire       hit_kills          // enemy HP reaches 0
);

    // ------------------------------------------------------------------------
    // Limb init from total HP T (3.6 step 4)
    // ------------------------------------------------------------------------
    function [7:0] max8;
        input [7:0] a, b;
        begin
            max8 = (a > b) ? a : b;
        end
    endfunction

    wire [8:0] torso_sum = {2'b00, rom_hp[7:1]} + {3'b000, rom_hp[7:2]};
    wire [8:0] arm_r_sum = {3'b000, rom_hp[7:2]} + {4'b0000, rom_hp[7:3]};
    wire [8:0] arm_l_sum = {3'b000, rom_hp[7:2]} + {5'b00000, rom_hp[7:4]};

    wire [7:0] init_head  = max8(rom_hp >> 2,    8'd16);
    wire [7:0] init_torso = max8(torso_sum[7:0], 8'd40);
    wire [7:0] init_arm_r = max8(arm_r_sum[7:0], 8'd20);
    wire [7:0] init_arm_l = max8(arm_l_sum[7:0], 8'd18);
    wire [7:0] init_legs  = max8(arm_l_sum[7:0], 8'd18);

    // ------------------------------------------------------------------------
    // Saturating subtractions for the hit path
    // ------------------------------------------------------------------------
    function [7:0] sub_sat;
        input [7:0] a, b;
        begin
            sub_sat = (a > b) ? (a - b) : 8'd0;
        end
    endfunction

    wire [7:0] hp_after_hit   = sub_sat(hp,    hit_dmg);
    wire [7:0] head_after     = sub_sat(head,  hit_dmg);
    wire [7:0] torso_after    = sub_sat(torso, hit_dmg);
    wire [7:0] arm_r_after    = sub_sat(arm_r, hit_dmg);
    wire [7:0] arm_l_after    = sub_sat(arm_l, hit_dmg);
    wire [7:0] legs_after     = sub_sat(legs,  hit_dmg);

    reg brk;
    always @(*) begin
        case (hit_limb)
            `LIMB_HEAD:  brk = crawling || (head_after == 8'd0);
            `LIMB_TORSO: brk = (torso_after == 8'd0);
            `LIMB_ARM_R: brk = (arm_r_after == 8'd0);
            `LIMB_ARM_L: brk = (arm_l_after == 8'd0);
            `LIMB_LEGS:  brk = (legs_after  == 8'd0);
            default:     brk = 1'b0;
        endcase
    end
    assign hit_breaks_limb = brk;
    assign hit_kills = (hit_limb == `LIMB_HEAD || hit_limb == `LIMB_TORSO) ? (brk || hp_after_hit == 8'd0)
                                                                         : (hp_after_hit == 8'd0);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            id           <= 6'd0;
            elite        <= 1'b0;
            drops_key    <= 1'b0;
            hp           <= 8'd0;
            max_hp       <= 8'd0;
            atk          <= 8'd0;
            def          <= 8'd0;
            arch         <= `ARCHETYPE_NORMAL;
            head         <= 8'd0;
            torso        <= 8'd0;
            arm_r        <= 8'd0;
            arm_l        <= 8'd0;
            legs         <= 8'd0;
            crawling     <= 1'b0;
            disarmed     <= 1'b0;
            l_arm_broken <= 1'b0;
        end else if (load_en) begin
            id           <= load_id;
            elite        <= load_elite;
            drops_key    <= load_drops_key;
            hp           <= rom_hp;
            max_hp       <= rom_hp;
            atk          <= rom_atk;
            def          <= rom_def;
            arch         <= rom_arch;
            head         <= init_head;
            torso        <= init_torso;
            arm_r        <= init_arm_r;
            arm_l        <= init_arm_l;
            legs         <= init_legs;
            crawling     <= 1'b0;
            disarmed     <= 1'b0;
            l_arm_broken <= 1'b0;
        end else if (hit_en) begin
            case (hit_limb)
                `LIMB_HEAD: begin
                    if (crawling) begin
                        head <= 8'd0;              // execute
                        hp   <= 8'd0;
                    end else if (head_after == 8'd0) begin
                        head <= 8'd0;              // decapitation
                        hp   <= 8'd0;
                    end else begin
                        head <= head_after;
                        hp   <= hp_after_hit;
                    end
                end
                `LIMB_TORSO: begin
                    torso <= torso_after;
                    hp    <= (torso_after == 8'd0) ? 8'd0 : hp_after_hit;
                end
                `LIMB_ARM_R: begin
                    arm_r <= arm_r_after;
                    hp    <= hp_after_hit;
                    if (arm_r_after == 8'd0) disarmed <= 1'b1;
                end
                `LIMB_ARM_L: begin
                    arm_l <= arm_l_after;
                    hp    <= hp_after_hit;
                    if (arm_l_after == 8'd0 && !l_arm_broken) begin   // P14: only once
                        def          <= (def > 8'd10) ? (def - 8'd10) : 8'd4;
                        l_arm_broken <= 1'b1;
                    end
                end
                `LIMB_LEGS: begin
                    legs <= legs_after;
                    hp   <= hp_after_hit;
                    if (legs_after == 8'd0) crawling <= 1'b1;
                end
                default: ;
            endcase
        end else begin
            if (skill_dmg_en)
                hp <= sub_sat(hp, skill_dmg);
            else if (coin_parry)
                hp <= sub_sat(hp, 8'd20);

            if (set_atk_en)  atk      <= set_atk;
            if (set_def_en)  def      <= set_def;
            if (set_arch_en) arch     <= set_arch;
            if (set_crawl)   crawling <= 1'b1;
        end
    end

endmodule
