// ============================================================================
// Funger Hardware Engine: Hero Skill Table (skill_unit.v)
// Purely combinational: 8 heroes x 4 skills = 32 skills (FIX_PLAN 3.9).
// The caller (battle_fsm) applies the outputs in one clock when ok == 1:
//   mind_*   -> sanity_meter_unit  (sub first, then add)
//   hunger_* -> sanity_meter_unit
//   hp_we    -> inventory_ram (hp_new is already clamped to [1, max_hp])
//   tox_add  -> hero_status_unit  (caps at max_tox there)
//   enemy_dmg/set_* -> enemy_unit
//   set_guard/scent/girl_dodge/half_debuff/ale -> hero_status_unit
//   item_gain -> inventory_ram receive (amount 1)
// needs_rng = 1 (Steal, Moon Howl): roll the RNG first, then apply with the
// new rand_pct on the input.
// ok = 0 -> requirement not met (EV_SKILL_FAIL), every strobe is 0, no turn.
// Smoke Bomb: ok = 1, turn_used = 0, escape = 1.
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module skill_unit (
    input  wire [3:0] hero_id,
    input  wire [1:0] skill_idx,        // 0..3 = skill 1..4
    input  wire [7:0] mind,
    input  wire [7:0] hp,
    input  wire [7:0] max_hp,
    input  wire [1:0] enemy_arch,
    input  wire [7:0] enemy_atk,
    input  wire [7:0] enemy_def,
    input  wire       crawling,
    input  wire       ale_buff_active,  // ale_buff > 0
    input  wire [6:0] rand_pct,
    input  wire [7:0] cnt_poppy,
    input  wire [7:0] cnt_bread,
    input  wire [3:0] bag_cap,

    output reg        ok,
    output reg        turn_used,
    output reg        needs_rng,
    output reg        escape,

    output reg        mind_sub_en,
    output reg  [7:0] mind_sub_val,
    output reg        mind_add_en,
    output reg  [7:0] mind_add_val,

    output reg        hp_we,
    output reg  [7:0] hp_new,

    output reg        tox_add_en,
    output reg  [7:0] tox_add_val,

    output reg        hunger_add_en,
    output reg  [7:0] hunger_add_val,
    output reg        hunger_sub_en,
    output reg  [7:0] hunger_sub_val,

    output reg        enemy_dmg_en,
    output reg  [7:0] enemy_dmg,
    output reg        set_atk_en,
    output reg  [7:0] new_atk,
    output reg        set_def_en,
    output reg  [7:0] new_def,
    output reg        set_arch_en,
    output reg  [1:0] new_arch,

    output reg        set_guard,
    output reg        set_crawl,
    output reg        set_scent,
    output reg        set_girl_dodge,
    output reg        set_half_debuff,
    output reg        set_ale_en,
    output reg  [2:0] ale_val,

    output reg        item_gain_en,
    output reg  [3:0] item_gain_type
);

    // ------------------------------------------------------------------------
    // Shared helpers
    // ------------------------------------------------------------------------
    function [7:0] heal_cap;            // min(max_hp, hp + v)
        input [7:0] cur, v, mx;
        reg   [8:0] s;
        begin
            s = {1'b0, cur} + {1'b0, v};
            heal_cap = (s > {1'b0, mx}) ? mx : s[7:0];
        end
    endfunction

    function [7:0] hurt_min1;           // max(1, hp - v)
        input [7:0] cur, v;
        begin
            hurt_min1 = (cur > v) ? (cur - v) : 8'd1;
        end
    endfunction

    function is_low_hp;                 // hp * 3 <= max_hp (Bloodlust)
        input [7:0] cur, mx;
        reg   [9:0] t;
        begin
            t = {2'b00, cur} + {1'b0, cur, 1'b0};
            is_low_hp = (t <= {2'b00, mx});
        end
    endfunction

    wire arch_magic_weak = (enemy_arch == `ARCHETYPE_SPECTRAL) || (enemy_arch == `ARCHETYPE_ARMORED);
    wire [7:0] cap8      = {4'b0000, bag_cap};

    reg [7:0] axe_hp;

    always @(*) begin
        // ---------------- defaults: nothing happens ----------------
        ok              = 1'b0;
        turn_used       = 1'b0;
        needs_rng       = 1'b0;
        escape          = 1'b0;
        mind_sub_en     = 1'b0;  mind_sub_val   = 8'd0;
        mind_add_en     = 1'b0;  mind_add_val   = 8'd0;
        hp_we           = 1'b0;  hp_new         = hp;
        tox_add_en      = 1'b0;  tox_add_val    = 8'd0;
        hunger_add_en   = 1'b0;  hunger_add_val = 8'd0;
        hunger_sub_en   = 1'b0;  hunger_sub_val = 8'd0;
        enemy_dmg_en    = 1'b0;  enemy_dmg      = 8'd0;
        set_atk_en      = 1'b0;  new_atk        = enemy_atk;
        set_def_en      = 1'b0;  new_def        = enemy_def;
        set_arch_en     = 1'b0;  new_arch       = enemy_arch;
        set_guard       = 1'b0;
        set_crawl       = 1'b0;
        set_scent       = 1'b0;
        set_girl_dodge  = 1'b0;
        set_half_debuff = 1'b0;
        set_ale_en      = 1'b0;  ale_val        = 3'd0;
        item_gain_en    = 1'b0;  item_gain_type = `ITEM_NONE;
        axe_hp          = hp;

        case (hero_id)
            // ================= 1 CAHARA =================
            4'd1: case (skill_idx)
                2'd0: if (mind >= 8'd12) begin          // Twin Daggers
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd12;
                    enemy_dmg_en = 1'b1; enemy_dmg = 8'd38;
                end
                2'd1: if (mind >= 8'd15) begin          // Poison Dart
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd15;
                    enemy_dmg_en = 1'b1; enemy_dmg = 8'd28;
                    set_atk_en = 1'b1; new_atk = (enemy_atk > 8'd5) ? (enemy_atk - 8'd5) : 8'd4;
                end
                2'd2: if (mind >= 8'd15) begin          // Steal
                    ok = 1'b1; needs_rng = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd15;
                    enemy_dmg_en = 1'b1; enemy_dmg = 8'd14;
                    if (rand_pct < 7'd50) begin
                        item_gain_type = `ITEM_POPPY;
                        item_gain_en   = (cnt_poppy < cap8);
                    end else begin
                        item_gain_type = `ITEM_BREAD;
                        item_gain_en   = (cnt_bread < cap8);
                    end
                end
                default: if (mind >= 8'd20) begin       // Smoke Bomb
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd20;
                    escape = 1'b1;
                end
            endcase

            // ================= 2 D'ARCE =================
            4'd2: case (skill_idx)
                2'd0: if (mind >= 8'd10) begin          // Defense Stance
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd10;
                    set_guard = 1'b1;
                    hp_we = 1'b1; hp_new = heal_cap(hp, 8'd15, max_hp);
                end
                2'd1: if (mind >= 8'd20) begin          // Healing Prayer
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd20;
                    hp_we = 1'b1; hp_new = heal_cap(hp, 8'd45, max_hp);
                end
                2'd2: if (mind >= 8'd22) begin          // Holy Smite
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd22;
                    enemy_dmg_en = 1'b1; enemy_dmg = arch_magic_weak ? 8'd56 : 8'd44;
                    if (enemy_arch == `ARCHETYPE_ARMORED) begin
                        set_arch_en = 1'b1; new_arch = `ARCHETYPE_NORMAL;
                        set_def_en  = 1'b1; new_def  = 8'd12;
                    end
                end
                default: if (mind >= 8'd12) begin       // Knight Charge
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd12;
                    hp_we = 1'b1; hp_new = hurt_min1(hp, 8'd8);
                    enemy_dmg_en = 1'b1; enemy_dmg = 8'd38;
                end
            endcase

            // ================= 3 ENKI =================
            4'd3: case (skill_idx)
                2'd0: if (mind >= 8'd25) begin          // Black Orb
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd25;
                    enemy_dmg_en = 1'b1; enemy_dmg = arch_magic_weak ? 8'd78 : 8'd52;
                end
                2'd1: begin                             // Ritual Dagger
                    ok = 1'b1; mind_add_en = 1'b1; mind_add_val = 8'd15;
                    enemy_dmg_en = 1'b1; enemy_dmg = 8'd20;
                end
                2'd2: if (hp > 8'd20) begin             // Blood Sacrifice
                    ok = 1'b1; hp_we = 1'b1; hp_new = hp - 8'd20;
                    mind_add_en = 1'b1; mind_add_val = 8'd40;
                end
                default: if (mind >= 8'd15) begin       // Hexen Bind
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd15;
                    set_crawl = 1'b1;
                end
            endcase

            // ================= 4 RAGNVALDR =================
            4'd4: case (skill_idx)
                2'd0: begin                             // War Axe
                    ok = 1'b1;
                    if (mind >= 8'd14) begin
                        mind_sub_en = 1'b1; mind_sub_val = 8'd14;
                        axe_hp = hp;
                    end else begin
                        axe_hp = hurt_min1(hp, 8'd15);
                        hp_we  = 1'b1; hp_new = axe_hp;
                    end
                    enemy_dmg_en = 1'b1; enemy_dmg = is_low_hp(axe_hp, max_hp) ? 8'd72 : 8'd48;
                end
                2'd1: if (mind >= 8'd16) begin          // Spirit Totem
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd16;
                    enemy_dmg_en = 1'b1; enemy_dmg = 8'd32;
                end
                2'd2: if (mind >= 8'd14) begin          // Feral Roar
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd14;
                    set_atk_en = 1'b1;
                    new_atk = (enemy_atk > 8'd8) ? (enemy_atk - (enemy_atk >> 2) - (enemy_atk >> 3)) : 8'd4;
                end
                default: begin                          // Devour Flesh
                    ok = 1'b1;
                    tox_add_en = 1'b1; tox_add_val = 8'd15;
                    hp_we = 1'b1; hp_new = heal_cap(hp, 8'd35, max_hp);
                    hunger_sub_en = 1'b1; hunger_sub_val = 8'd25;
                end
            endcase

            // ================= 5 LE'GARDE =================
            4'd5: case (skill_idx)
                2'd0: if (mind >= 8'd12) begin          // Fencing Thrust
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd12;
                    enemy_dmg_en = 1'b1; enemy_dmg = ale_buff_active ? 8'd57 : 8'd38;
                end
                2'd1: if (mind >= 8'd20) begin          // Legion Light
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd20;
                    enemy_dmg_en = 1'b1; enemy_dmg = 8'd35;
                end
                2'd2: if (mind >= 8'd15) begin          // Tactical Focus
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd15;
                    set_ale_en = 1'b1; ale_val = 3'd2;
                end
                default: if (mind >= 8'd14) begin       // War Cry: -14 then +10
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd14;
                    mind_add_en = 1'b1; mind_add_val = 8'd10;
                    set_def_en = 1'b1;
                    new_def = (enemy_def > 8'd6) ? (enemy_def - (enemy_def >> 2)) : 8'd0;
                end
            endcase

            // ================= 6 MOONLESS =================
            4'd6: case (skill_idx)
                2'd0: begin                             // Feral Bite
                    ok = 1'b1; hunger_add_en = 1'b1; hunger_add_val = 8'd15;
                    enemy_dmg_en = 1'b1; enemy_dmg = 8'd40;
                end
                2'd1: if (mind >= 8'd15) begin          // Moon Howl
                    ok = 1'b1; needs_rng = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd15;
                    enemy_dmg_en = 1'b1; enemy_dmg = 8'd30;
                    set_crawl = (rand_pct < 7'd45);
                end
                2'd2: if (mind >= 8'd12) begin          // Shadow Pounce
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd12;
                    enemy_dmg_en = 1'b1; enemy_dmg = crawling ? 8'd55 : 8'd35;
                end
                default: if (mind >= 8'd10) begin       // Scent Danger
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd10;
                    set_scent = 1'b1;
                end
            endcase

            // ================= 7 THE GIRL =================
            4'd7: case (skill_idx)
                2'd0: if (mind >= 8'd12) begin          // Nimble Dodge
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd12;
                    set_girl_dodge = 1'b1;
                end
                2'd1: if (mind >= 8'd15) begin          // Loving Embrace
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd15;
                    hp_we = 1'b1; hp_new = heal_cap(hp, 8'd35, max_hp);
                end
                2'd2: if (mind >= 8'd20) begin          // Pure Light
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd20;
                    enemy_dmg_en = 1'b1;
                    enemy_dmg = (enemy_arch == `ARCHETYPE_SPECTRAL || enemy_arch == `ARCHETYPE_TERROR) ? 8'd51 : 8'd32;
                end
                default: if (mind >= 8'd10) begin       // Distract Foe
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd10;
                    set_half_debuff = 1'b1;
                end
            endcase

            // ================= 8 NAS'HRAH =================
            4'd8: case (skill_idx)
                2'd0: if (mind >= 8'd25) begin          // Combustion
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd25;
                    enemy_dmg_en = 1'b1; enemy_dmg = 8'd62;
                end
                2'd1: if (mind >= 8'd20) begin          // Curse of Decay
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd20;
                    enemy_dmg_en = 1'b1; enemy_dmg = 8'd32;
                end
                2'd2: begin                             // Head Gnaw
                    ok = 1'b1;
                    enemy_dmg_en = 1'b1; enemy_dmg = 8'd24;
                    hp_we = 1'b1; hp_new = heal_cap(hp, 8'd15, max_hp);
                    mind_add_en = 1'b1; mind_add_val = 8'd10;
                end
                default: if (mind >= 8'd15) begin       // Mock Foe
                    ok = 1'b1; mind_sub_en = 1'b1; mind_sub_val = 8'd15;
                    set_def_en = 1'b1; new_def = enemy_def >> 1;
                end
            endcase

            default: ;   // invalid hero id: nothing
        endcase

        turn_used = ok && !escape;
    end

endmodule
