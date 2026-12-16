`timescale 1ns / 1ps
`include "battle_defs.vh"

module damage_alu_formal (
    input  wire       clk,
    input  wire [1:0] p1_action,
    input  wire [1:0] p2_action,
    input  wire [7:0] p1_base_atk,
    input  wire [7:0] p2_base_atk,
    input  wire [7:0] p1_def,
    input  wire [7:0] p2_def,
    input  wire [3:0] rng_bits,
    input  wire [7:0] p1_curr_hp,
    input  wire       is_flee_failed,
    input  wire [2:0] limb_target,
    input  wire       is_lethal_mode,
    input  wire       enemy_disarmed,
    input  wire [1:0] enemy_archetype
);

    wire [7:0] p1_damage;
    wire [7:0] p2_damage;
    wire [7:0] p1_flee_penalty;

    damage_alu dut (
        .p1_action(p1_action),
        .p2_action(p2_action),
        .p1_base_atk(p1_base_atk),
        .p2_base_atk(p2_base_atk),
        .p1_def(p1_def),
        .p2_def(p2_def),
        .rng_bits(rng_bits),
        .p1_curr_hp(p1_curr_hp),
        .is_flee_failed(is_flee_failed),
        .limb_target(limb_target),
        .is_lethal_mode(is_lethal_mode),
        .enemy_disarmed(enemy_disarmed),
        .enemy_archetype(enemy_archetype),
        .p1_damage(p1_damage),
        .p2_damage(p2_damage),
        .p1_flee_penalty(p1_flee_penalty)
    );

    // Reference instance: same inputs, but the enemy action is forced to ATTACK (Q8 equivalence)
    wire [7:0] ref_p1_damage;
    wire [7:0] ref_p2_damage;
    wire [7:0] ref_flee_unused;

    damage_alu ref_attack (
        .p1_action(p1_action),
        .p2_action(`ACTION_ATTACK),
        .p1_base_atk(p1_base_atk),
        .p2_base_atk(p2_base_atk),
        .p1_def(p1_def),
        .p2_def(p2_def),
        .rng_bits(rng_bits),
        .p1_curr_hp(p1_curr_hp),
        .is_flee_failed(is_flee_failed),
        .limb_target(limb_target),
        .is_lethal_mode(is_lethal_mode),
        .enemy_disarmed(enemy_disarmed),
        .enemy_archetype(enemy_archetype),
        .p1_damage(ref_p1_damage),
        .p2_damage(ref_p2_damage),
        .p1_flee_penalty(ref_flee_unused)
    );

    // ATK == 0 falls back to 20 inside the ALU
    wire [7:0] exp_p2_atk       = (p2_base_atk == 8'd0) ? 8'd20 : p2_base_atk;
    wire [7:0] exp_disarmed_dmg = ((exp_p2_atk >> 2) < 8'd2) ? 8'd2 : (exp_p2_atk >> 2);

    always @(*) begin
        // L1: Input Contracts
        assume (limb_target <= `LIMB_LEGS);

        // L4: Behavioral Invariants
        // 1. Mutual Defend inflicts 0 damage to both sides (an armed enemy only, see Q8 below)
        if (p1_action == `ACTION_DEFEND && p2_action == `ACTION_DEFEND && !enemy_disarmed) begin
            assert (p1_damage == 8'd0);
            assert (p2_damage == 8'd0);
        end

        // 2. Spectral enemy is immune to standard physical attacks
        if (enemy_archetype == `ARCHETYPE_SPECTRAL) begin
            assert (p2_damage == 8'd0);
        end

        // 3. Flee penalty is 0 when flee did not fail
        if (!is_flee_failed) begin
            assert (p1_flee_penalty == 8'd0);
        end else if (p1_curr_hp > 8'd0) begin
            assert (p1_flee_penalty >= 8'd1);
        end

        // 4. Flee penalty never exceeds current HP (approx 30%)
        assert (p1_flee_penalty <= p1_curr_hp);

        // 5. ACTION_NONE or ITEM_OR_FLEE deals 0 damage to enemy
        if (p1_action == `ACTION_NONE || p1_action == `ACTION_ITEM_OR_FLEE) begin
            assert (p2_damage == 8'd0);
        end

        // 6. Q8 (a): a disarmed enemy never DEFENDs -> DEFEND resolves exactly like ATTACK
        assert (!enemy_disarmed || p2_action != `ACTION_DEFEND ||
                (p1_damage == ref_p1_damage && p2_damage == ref_p2_damage));

        // 7. Q8 (b): GUARD does not stack on a disarmed enemy -> flat max(2, ATK >> 2)
        if (p1_action == `ACTION_DEFEND && enemy_disarmed && !is_lethal_mode &&
            (p2_action == `ACTION_ATTACK || p2_action == `ACTION_DEFEND)) begin
            assert (p1_damage == exp_disarmed_dmg);
            assert (p2_damage == 8'd0);
        end

        // L7: Cover key combat outcomes
        cover (p1_action == `ACTION_ATTACK && p2_action == `ACTION_ATTACK &&
               rng_bits == 4'b1111 && limb_target == `LIMB_HEAD && p2_damage == 8'd255);
        cover (is_flee_failed && p1_curr_hp == 8'd100 && p1_flee_penalty == 8'd30);
        cover (enemy_disarmed && p1_action == `ACTION_DEFEND && p2_action == `ACTION_DEFEND && p1_damage > 8'd2);
    end

endmodule
