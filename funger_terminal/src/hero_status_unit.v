// ============================================================================
// Funger Hardware Engine: Hero Status Register File (hero_status_unit.v)
// Registers: tox, bleed, poison, limbs_ok[4:0], guard, ale_buff[2:0],
//            scent[2:0], girl_dodge, half_atk_debuff.
//   load_en      : hero confirm -> everything cleared, all limbs OK
//   combat_reset : encounter start (FIX_PLAN 3.6 step 6) -> guard, half-ATK
//                  debuff, girl dodge, scent cleared (ale_buff is kept)
//   turn_end     : FIX_PLAN 3.12 step 3 -> guard 0, debuff 0, ale-1, scent-1
//   totem        : FIX_PLAN 3.11 -> tox 0, bleed 0, poison 0, limbs OK
// Tox: sub is applied first, then add; result clamps to [0, max_tox].
// For bleed / poison / girl_dodge a clear has priority over a set.
// Writes on posedge clk only.
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module hero_status_unit (
    input  wire       clk,
    input  wire       rst_n,

    input  wire       load_en,
    input  wire       combat_reset,
    input  wire       turn_end,
    input  wire       totem,

    input  wire [7:0] max_tox,
    input  wire       tox_add_en,
    input  wire [7:0] tox_add_val,
    input  wire       tox_sub_en,
    input  wire [7:0] tox_sub_val,

    input  wire       set_bleed,
    input  wire       clr_bleed,
    input  wire       set_poison,
    input  wire       clr_poison,

    input  wire       limb_break_en,     // hero limb lost (index = `LIMB_*)
    input  wire [2:0] limb_break_idx,

    input  wire       set_guard,
    input  wire       set_ale_en,        // Tactical Focus = 2, Vial (Le'garde) = 3
    input  wire [2:0] set_ale_val,
    input  wire       set_scent,         // Scent Danger -> 2 turns
    input  wire       set_girl_dodge,
    input  wire       clr_girl_dodge,    // dodge consumed
    input  wire       set_half_debuff,

    output reg  [7:0] tox,
    output reg        bleed,
    output reg        poison,
    output reg  [4:0] limbs_ok,          // {legs, arm_l, arm_r, torso, head}
    output reg        guard,
    output reg  [2:0] ale_buff,
    output reg  [2:0] scent,
    output reg        girl_dodge,
    output reg        half_atk_debuff
);

    // limbs_ok bit order = battle_top port hero_limbs_ok (FIX_PLAN 4.1.1):
    // {legs, arm_l, arm_r, torso, head}. `LIMB_* codes swap head/torso.
    wire [2:0] limb_bit = (limb_break_idx == `LIMB_HEAD)  ? 3'd0 :
                          (limb_break_idx == `LIMB_TORSO) ? 3'd1 : limb_break_idx;

    // Tox arithmetic: sub then add, clamp [0, max_tox]
    wire [7:0] tox_after_sub = (tox_sub_en && tox_sub_val != 8'd0) ?
                               ((tox > tox_sub_val) ? (tox - tox_sub_val) : 8'd0) : tox;
    wire [8:0] tox_sum       = {1'b0, tox_after_sub} + {1'b0, (tox_add_en ? tox_add_val : 8'd0)};
    wire [7:0] tox_next      = (tox_sum > {1'b0, max_tox}) ? max_tox : tox_sum[7:0];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tox             <= 8'd0;
            bleed           <= 1'b0;
            poison          <= 1'b0;
            limbs_ok        <= 5'b11111;
            guard           <= 1'b0;
            ale_buff        <= 3'd0;
            scent           <= 3'd0;
            girl_dodge      <= 1'b0;
            half_atk_debuff <= 1'b0;
        end else if (load_en) begin
            tox             <= 8'd0;
            bleed           <= 1'b0;
            poison          <= 1'b0;
            limbs_ok        <= 5'b11111;
            guard           <= 1'b0;
            ale_buff        <= 3'd0;
            scent           <= 3'd0;
            girl_dodge      <= 1'b0;
            half_atk_debuff <= 1'b0;
        end else begin
            // ---------------- Tox / bleed / poison / limbs ----------------
            if (totem) begin
                tox      <= 8'd0;
                bleed    <= 1'b0;
                poison   <= 1'b0;
                limbs_ok <= 5'b11111;
            end else begin
                tox <= tox_next;

                if (clr_bleed)       bleed  <= 1'b0;
                else if (set_bleed)  bleed  <= 1'b1;

                if (clr_poison)      poison <= 1'b0;
                else if (set_poison) poison <= 1'b1;

                if (limb_break_en && limb_break_idx <= 3'd4)
                    limbs_ok[limb_bit] <= 1'b0;
            end

            // ---------------- Combat buffs ----------------
            if (combat_reset) begin
                guard           <= 1'b0;
                half_atk_debuff <= 1'b0;
                girl_dodge      <= 1'b0;
                scent           <= 3'd0;
                if (set_ale_en) ale_buff <= set_ale_val;
            end else if (turn_end) begin
                guard           <= 1'b0;
                half_atk_debuff <= 1'b0;
                if (ale_buff != 3'd0) ale_buff <= ale_buff - 3'd1;
                if (scent    != 3'd0) scent    <= scent - 3'd1;
                if (clr_girl_dodge) girl_dodge <= 1'b0;
            end else begin
                if (set_guard)       guard           <= 1'b1;
                if (set_half_debuff) half_atk_debuff <= 1'b1;
                if (set_ale_en)      ale_buff        <= set_ale_val;
                if (set_scent)       scent           <= 3'd2;
                if (clr_girl_dodge)      girl_dodge  <= 1'b0;
                else if (set_girl_dodge) girl_dodge  <= 1'b1;
            end
        end
    end

endmodule
