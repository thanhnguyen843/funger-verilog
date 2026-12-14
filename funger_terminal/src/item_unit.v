// ============================================================================
// Solo Explorer - Item Unit (item_unit.v)
// Mach to hop: nhan slot (0..7) cua tui do va trang thai nhan vat,
// tra ve toan bo hieu ung cua viec dung vat pham.
//   Slot 0 Totem, 1 Poppy, 2 Herb, 3 Bread, 4 Meat, 5 Vial, 6 Key, 7 Dong tui.
//   Mac dinh moi ngo ra bang 0; chi cac ngo ra lien quan moi duoc bat.
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"
`include "solo_rtl_defs.vh"

// Du phong: cac ten macro nay chua co trong battle_defs.vh va solo_rtl_defs.vh
`ifndef ITEM_HERB
`define ITEM_HERB   4'd2
`endif
`ifndef ITEM_VIAL
`define ITEM_VIAL   4'd6
`endif
`ifndef ITEM_TOTEM
`define ITEM_TOTEM  4'd7
`endif

module item_unit (
    input  wire [2:0] slot,
    input  wire [3:0] hero_id,
    input  wire       is_hard_mode,
    input  wire [7:0] hp,
    input  wire [7:0] max_hp,
    input  wire [7:0] tox,
    input  wire [7:0] max_tox,
    input  wire [7:0] cnt_totem,
    input  wire [7:0] cnt_poppy,
    input  wire [7:0] cnt_herb,
    input  wire [7:0] cnt_bread,
    input  wire [7:0] cnt_meat,
    input  wire [7:0] cnt_vial,
    input  wire [1:0] cnt_key,

    output reg        consume_en,
    output reg  [3:0] consume_type,
    output reg        turn_used,
    output reg        hp_we,
    output reg  [7:0] new_hp,
    output reg        tox_we,
    output reg  [7:0] new_tox,
    output reg        mind_add_en,
    output reg  [7:0] mind_add_val,
    output reg        hunger_sub_en,
    output reg  [7:0] hunger_sub_val,
    output reg        clear_bleed,
    output reg        clear_poison,
    output reg        set_ale_3,
    output reg        totem_restore,
    output reg        close_pouch,
    output reg  [6:0] event_code,
    output reg  [7:0] event_arg0,
    output reg  [7:0] event_arg1
);

    // ------------------------------------------------------------------
    // Ham: min(cap, a + b) dung cong 9-bit de khong bi tran
    // ------------------------------------------------------------------
    function [7:0] add_cap;
        input [7:0] a;
        input [7:0] b;
        input [7:0] cap;
        reg   [8:0] s;
        begin
            s = {1'b0, a} + {1'b0, b};
            if (s > {1'b0, cap})
                add_cap = cap;
            else
                add_cap = s[7:0];
        end
    endfunction

    // ------------------------------------------------------------------
    // Nhan dang nhan vat
    // ------------------------------------------------------------------
    wire h_cahara    = (hero_id == 4'd1);
    wire h_ragnvald  = (hero_id == 4'd4);
    wire h_legarde   = (hero_id == 4'd5);
    wire h_id6       = (hero_id == 4'd6);
    wire h_nashrah   = (hero_id == 4'd8);

    // ------------------------------------------------------------------
    // O trong: slot 0..5 co so luong bang 0
    // ------------------------------------------------------------------
    wire slot_empty =
        ((slot == 3'd0) && (cnt_totem == 8'd0)) ||
        ((slot == 3'd1) && (cnt_poppy == 8'd0)) ||
        ((slot == 3'd2) && (cnt_herb  == 8'd0)) ||
        ((slot == 3'd3) && (cnt_bread == 8'd0)) ||
        ((slot == 3'd4) && (cnt_meat  == 8'd0)) ||
        ((slot == 3'd5) && (cnt_vial  == 8'd0));

    // ------------------------------------------------------------------
    // Cac dai luong dung chung
    // ------------------------------------------------------------------
    wire       overdose    = (tox >= max_tox);
    wire [7:0] overdose_hp = (hp > 8'd5) ? (hp - 8'd5) : 8'd1;

    wire [7:0] poppy_heal  = h_cahara ? (is_hard_mode ? 8'd37 : 8'd65)
                                      : (is_hard_mode ? 8'd30 : 8'd50);
    wire [7:0] herb_heal   = h_cahara ? (is_hard_mode ? 8'd95 : 8'd150)
                                      : (is_hard_mode ? 8'd75 : 8'd120);
    wire [7:0] poppy_tox   = h_id6 ? 8'd0 : (h_ragnvald ? 8'd15 : 8'd35);
    wire [7:0] herb_tox    = h_id6 ? 8'd0 : (h_ragnvald ? 8'd25 : 8'd50);
    wire [7:0] bread_sub   = h_ragnvald ? 8'd20 : (h_cahara ? 8'd50 : 8'd40);
    wire [7:0] meat_heal   = (h_ragnvald || h_id6) ? 8'd40 : 8'd20;

    wire [7:0] poppy_new_hp = add_cap(hp, poppy_heal, max_hp);
    wire [7:0] herb_new_hp  = add_cap(hp, herb_heal,  max_hp);
    wire [7:0] meat_new_hp  = add_cap(hp, meat_heal,  max_hp);
    wire [7:0] vial_new_hp  = add_cap(hp, 8'd15,      max_hp);
    wire [7:0] poppy_new_tx = add_cap(tox, poppy_tox, max_tox);
    wire [7:0] herb_new_tx  = add_cap(tox, herb_tox,  max_tox);
    wire [7:0] vial_new_tx  = (tox > 8'd25) ? (tox - 8'd25) : 8'd0;

    // ------------------------------------------------------------------
    // Logic to hop chinh
    // ------------------------------------------------------------------
    always @* begin
        consume_en     = 1'b0;
        consume_type   = `ITEM_NONE;
        turn_used      = 1'b0;
        hp_we          = 1'b0;
        new_hp         = 8'd0;
        tox_we         = 1'b0;
        new_tox        = 8'd0;
        mind_add_en    = 1'b0;
        mind_add_val   = 8'd0;
        hunger_sub_en  = 1'b0;
        hunger_sub_val = 8'd0;
        clear_bleed    = 1'b0;
        clear_poison   = 1'b0;
        set_ale_3      = 1'b0;
        totem_restore  = 1'b0;
        close_pouch    = 1'b0;
        event_code     = `EV_NONE;
        event_arg0     = 8'd0;
        event_arg1     = 8'd0;

        if (slot_empty) begin
            event_code = `EV_ITEM_EMPTY;
            event_arg0 = {5'd0, slot};
        end else begin
            case (slot)
                // Slot 0: Totem - hoi sinh day du
                3'd0: begin
                    consume_en    = 1'b1;
                    consume_type  = `ITEM_TOTEM;
                    turn_used     = 1'b1;
                    hp_we         = 1'b1;
                    new_hp        = max_hp;
                    tox_we        = 1'b1;
                    new_tox       = 8'd0;
                    clear_bleed   = 1'b1;
                    clear_poison  = 1'b1;
                    totem_restore = 1'b1;
                    event_code    = `EV_ITEM_USED;
                    event_arg0    = 8'd0;
                end

                // Slot 1: Poppy
                3'd1: begin
                    consume_en   = 1'b1;
                    consume_type = `ITEM_POPPY;
                    turn_used    = 1'b1;
                    event_arg0   = 8'd1;
                    if (h_nashrah) begin
                        event_code = `EV_ITEM_REFUSED;
                    end else if (overdose) begin
                        hp_we      = 1'b1;
                        new_hp     = overdose_hp;
                        event_code = `EV_ITEM_OVERDOSE;
                    end else begin
                        hp_we       = 1'b1;
                        new_hp      = poppy_new_hp;
                        tox_we      = 1'b1;
                        new_tox     = poppy_new_tx;
                        clear_bleed = 1'b1;
                        event_code  = `EV_ITEM_USED;
                        event_arg1  = poppy_heal;
                    end
                end

                // Slot 2: Herb
                3'd2: begin
                    consume_en   = 1'b1;
                    consume_type = `ITEM_HERB;
                    turn_used    = 1'b1;
                    event_arg0   = 8'd2;
                    if (h_nashrah) begin
                        event_code = `EV_ITEM_REFUSED;
                    end else if (overdose) begin
                        hp_we      = 1'b1;
                        new_hp     = overdose_hp;
                        event_code = `EV_ITEM_OVERDOSE;
                    end else begin
                        hp_we        = 1'b1;
                        new_hp       = herb_new_hp;
                        tox_we       = 1'b1;
                        new_tox      = herb_new_tx;
                        mind_add_en  = 1'b1;
                        mind_add_val = 8'd15;
                        event_code   = `EV_ITEM_USED;
                        event_arg1   = herb_heal;
                    end
                end

                // Slot 3: Bread
                3'd3: begin
                    consume_en   = 1'b1;
                    consume_type = `ITEM_BREAD;
                    turn_used    = 1'b1;
                    event_arg0   = 8'd3;
                    if (h_nashrah) begin
                        event_code = `EV_ITEM_REFUSED;
                    end else begin
                        hunger_sub_en  = 1'b1;
                        hunger_sub_val = bread_sub;
                        event_code     = `EV_ITEM_USED;
                        event_arg1     = bread_sub;
                    end
                end

                // Slot 4: Meat
                3'd4: begin
                    consume_en   = 1'b1;
                    consume_type = `ITEM_MEAT;
                    turn_used    = 1'b1;
                    event_arg0   = 8'd4;
                    if (h_nashrah) begin
                        event_code = `EV_ITEM_REFUSED;
                    end else begin
                        hp_we          = 1'b1;
                        new_hp         = meat_new_hp;
                        hunger_sub_en  = 1'b1;
                        hunger_sub_val = 8'd60;
                        event_code     = `EV_ITEM_USED;
                        event_arg1     = meat_heal;
                    end
                end

                // Slot 5: Vial
                3'd5: begin
                    consume_en   = 1'b1;
                    consume_type = `ITEM_VIAL;
                    turn_used    = 1'b1;
                    mind_add_en  = 1'b1;
                    mind_add_val = 8'd35;
                    tox_we       = 1'b1;
                    new_tox      = vial_new_tx;
                    clear_bleed  = 1'b1;
                    clear_poison = 1'b1;
                    event_code   = `EV_ITEM_USED;
                    event_arg0   = 8'd5;
                    if (h_nashrah) begin
                        hp_we  = 1'b1;
                        new_hp = vial_new_hp;
                    end
                    if (h_legarde)
                        set_ale_3 = 1'b1;
                end

                // Slot 6: Key - chi xem so luong, khong ton luot
                3'd6: begin
                    event_code = `EV_KEY_INFO;
                    event_arg0 = {6'd0, cnt_key};
                end

                // Slot 7: Dong tui
                default: begin
                    close_pouch = 1'b1;
                end
            endcase
        end
    end

endmodule