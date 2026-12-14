// ============================================================================
// Funger Hardware Engine: Combat Resolver (combat_resolver.v)
// Purely combinational. Two damage_alu instances:
//   u_alu_atk : player limb attack  (FIX_PLAN 3.7)
//   u_alu_ret : enemy strike        (FIX_PLAN 3.12)
// Post-processing (shift/add only, every "+" saturates at 255):
//   player_dmg : Bloodlust / Ale buff on ATK, Spectral & Armored anti-softlock
//                floors, panic -25 %
//   enemy_dmg  : hero affinity (D'arce, Enki, Ragnvaldr, Moonless, Girl,
//                Nas'hrah), minimum 2. Includes the failed-flee penalty.
//   flee_penalty : (HP * 77) >> 8 (min 1) when flee_failed
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module combat_resolver (
    // Hero side
    input  wire [3:0] hero_id,
    input  wire [7:0] hero_hp,
    input  wire [7:0] hero_max_hp,
    input  wire [7:0] stance_eff_atk,
    input  wire [7:0] stance_eff_def,
    input  wire       ale_buff_active,   // ale_buff_turns > 0 (Le'garde)
    input  wire       is_panic,          // from sanity_meter_unit

    // Enemy side
    input  wire [7:0] enemy_atk,
    input  wire [7:0] enemy_def,
    input  wire [1:0] enemy_arch,
    input  wire       enemy_disarmed,

    // Player attack control
    input  wire [2:0] atk_limb,          // `LIMB_*
    // Enemy strike control
    input  wire       guard,             // hero is guarding
    input  wire       item_used,         // hero used an item this turn (free hit)
    input  wire       flee_failed,       // failed flee this turn (free hit + 30 % HP)
    input  wire       is_lethal,         // failed coin flip strike
    input  wire       half_atk_debuff,   // The Girl: Distract Foe

    input  wire [7:0] lfsr_val,          // [3:0] player crit, [7:4] enemy crit

    output reg  [7:0] player_dmg,
    output reg  [7:0] enemy_dmg,
    output wire [7:0] flee_penalty
);

    // ------------------------------------------------------------------------
    // Player attack value (3.7)
    // ------------------------------------------------------------------------
    wire [9:0] hp_x3      = {2'b00, hero_hp} + {1'b0, hero_hp, 1'b0};
    wire       bloodlust  = (hero_id == 4'd4) && (hp_x3 <= {2'b00, hero_max_hp});

    function [7:0] add_half_sat;   // x + x>>1, saturating at 255
        input [7:0] x;
        reg   [8:0] s;
        begin
            s = {1'b0, x} + {2'b00, x[7:1]};
            add_half_sat = s[8] ? 8'd255 : s[7:0];
        end
    endfunction

    wire [7:0] eff_a1 = bloodlust       ? add_half_sat(stance_eff_atk) : stance_eff_atk;
    wire [7:0] eff_a  = ale_buff_active ? add_half_sat(eff_a1)         : eff_a1;

    wire [7:0] atk_p1_dmg_unused;
    wire [7:0] atk_raw;
    wire [7:0] atk_pen_unused;

    damage_alu u_alu_atk (
        .p1_action      (`ACTION_ATTACK),
        .p2_action      (`ACTION_ATTACK),
        .p1_base_atk    (eff_a),
        .p2_base_atk    (enemy_atk),
        .p1_def         (stance_eff_def),
        .p2_def         (enemy_def),
        .rng_bits       (lfsr_val[3:0]),
        .p1_curr_hp     (hero_hp),
        .is_flee_failed (1'b0),
        .limb_target    (atk_limb),
        .is_lethal_mode (1'b0),
        .enemy_disarmed (enemy_disarmed),
        .enemy_archetype(enemy_arch),
        .p1_damage      (atk_p1_dmg_unused),
        .p2_damage      (atk_raw),
        .p1_flee_penalty(atk_pen_unused)
    );

    reg [7:0] pd;
    always @(*) begin
        pd = atk_raw;
        // Anti-softlock floors
        if (enemy_arch == `ARCHETYPE_SPECTRAL && pd < 8'd12) begin
            pd = eff_a >> 1;
            if (pd < 8'd12) pd = 8'd12;
        end else if (enemy_arch == `ARCHETYPE_ARMORED && pd < 8'd10) begin
            pd = eff_a >> 2;
            if (pd < 8'd10) pd = 8'd10;
        end
        // Panic: -25 %
        if (is_panic)
            pd = pd - (pd >> 2);
        player_dmg = pd;
    end

    // ------------------------------------------------------------------------
    // Enemy strike value (3.12)
    // ------------------------------------------------------------------------
    wire [1:0] ret_p1_action = guard ? `ACTION_DEFEND :
                               ((item_used || flee_failed) ? `ACTION_ITEM_OR_FLEE : `ACTION_ATTACK);

    wire [7:0] half_atk   = enemy_atk >> 1;
    wire [7:0] ret_p2_atk = half_atk_debuff ? ((half_atk < 8'd4) ? 8'd4 : half_atk) : enemy_atk;

    wire [7:0] ret_raw;
    wire [7:0] ret_p2_dmg_unused;

    damage_alu u_alu_ret (
        .p1_action      (ret_p1_action),
        .p2_action      (`ACTION_ATTACK),
        .p1_base_atk    (stance_eff_atk),
        .p2_base_atk    (ret_p2_atk),
        .p1_def         (stance_eff_def),
        .p2_def         (enemy_def),
        .rng_bits       (lfsr_val[7:4]),
        .p1_curr_hp     (hero_hp),
        .is_flee_failed (flee_failed),
        .limb_target    (`LIMB_TORSO),
        .is_lethal_mode (is_lethal),
        .enemy_disarmed (enemy_disarmed),
        .enemy_archetype(`ARCHETYPE_NORMAL),
        .p1_damage      (ret_raw),
        .p2_damage      (ret_p2_dmg_unused),
        .p1_flee_penalty(flee_penalty)
    );

    reg [8:0] ed;
    always @(*) begin
        case (hero_id)
            4'd2:    ed = {1'b0, ret_raw} - {3'b000, ret_raw[7:2]} - {4'b0000, ret_raw[7:3]}; // D'arce   -37.5 %
            4'd3:    ed = {1'b0, ret_raw} + {3'b000, ret_raw[7:2]};                          // Enki     +25 %
            4'd4:    ed = {1'b0, ret_raw} - {4'b0000, ret_raw[7:3]};                         // Ragnvaldr -12.5 %
            4'd6:    ed = {1'b0, ret_raw} - {4'b0000, ret_raw[7:3]};                         // Moonless -12.5 %
            4'd7:    ed = {1'b0, ret_raw} - {3'b000, ret_raw[7:2]};                          // The Girl -25 %
            4'd8:    ed = {1'b0, ret_raw} + {3'b000, ret_raw[7:2]};                          // Nas'hrah +25 %
            default: ed = {1'b0, ret_raw};
        endcase
        if (ed[8])
            enemy_dmg = 8'd255;
        else if (ed[7:0] < 8'd2)
            enemy_dmg = 8'd2;
        else
            enemy_dmg = ed[7:0];
    end

endmodule
