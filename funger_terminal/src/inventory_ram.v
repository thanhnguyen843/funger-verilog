// ============================================================================
// Solo Explorer - Inventory RAM (inventory_ram.v)
// Quan ly 1 nhan vat: hero_id, HP, Max HP va 7 loai vat pham.
//   - Moi thao tac ghi (ke ca reset) chi xay ra dong bo tai posedge clk.
//   - Uu tien: reset > load_en > (hp_we, consume, receive).
//   - cnt_totem, cnt_poppy, cnt_herb, cnt_bread, cnt_meat, cnt_vial: 8-bit, bao hoa 255.
//   - cnt_key: 2-bit, bao hoa toi da 3.
//   - Cung chu ky vua consume vua receive cung 1 loai: tinh hieu ung gop.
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

module inventory_ram (
    input  wire       clk,
    input  wire       rst_n,

    // Nap nhan vat moi (bat dau game solo)
    input  wire       load_en,
    input  wire [3:0] load_hero_id,
    input  wire [7:0] load_max_hp,

    // Ghi HP (tu dong chan tren hero_max_hp)
    input  wire       hp_we,
    input  wire [7:0] hp_wdata,

    // Tieu thu vat pham (tru 1, khong am)
    input  wire       item_consume_en,
    input  wire [3:0] consume_item_type,

    // Nhan vat pham (cong receive_amount, bao hoa)
    input  wire       item_receive_en,
    input  wire [3:0] receive_item_type,
    input  wire [7:0] receive_amount,

    output wire [3:0] hero_id,
    output wire [7:0] hero_hp,
    output wire [7:0] hero_max_hp,
    output wire [7:0] cnt_totem,
    output wire [7:0] cnt_poppy,
    output wire [7:0] cnt_herb,
    output wire [7:0] cnt_bread,
    output wire [7:0] cnt_meat,
    output wire [7:0] cnt_vial,
    output wire [1:0] cnt_key
);

    // ------------------------------------------------------------------
    // Thanh ghi noi bo
    // ------------------------------------------------------------------
    reg [3:0] r_hero_id;
    reg [7:0] r_hp;
    reg [7:0] r_max_hp;
    reg [7:0] r_totem;
    reg [7:0] r_poppy;
    reg [7:0] r_herb;
    reg [7:0] r_bread;
    reg [7:0] r_meat;
    reg [7:0] r_vial;
    reg [1:0] r_key;

    // ------------------------------------------------------------------
    // Ham tinh so luong moi (hieu ung gop): cur + amt - cons, kep vao [0, 255]
    // amt = 0 neu khong co receive cho loai nay; cons = 1 neu co consume loai nay
    // ------------------------------------------------------------------
    function [7:0] net8;
        input [7:0] cur;
        input [7:0] amt;
        input       cons;
        reg   [8:0] t;
        begin
            t = {1'b0, cur} + {1'b0, amt};
            if (cons && (t != 9'd0))
                t = t - 9'd1;
            if (t > 9'd255)
                net8 = 8'd255;
            else
                net8 = t[7:0];
        end
    endfunction

    // Tuong tu cho chia khoa, kep vao [0, 3]
    function [1:0] net_key;
        input [1:0] cur;
        input [7:0] amt;
        input       cons;
        reg   [9:0] t;
        begin
            t = {8'd0, cur} + {2'd0, amt};
            if (cons && (t != 10'd0))
                t = t - 10'd1;
            if (t > 10'd3)
                net_key = 2'd3;
            else
                net_key = t[1:0];
        end
    endfunction

    // ------------------------------------------------------------------
    // Giai ma consume / receive theo tung loai vat pham
    // ------------------------------------------------------------------
    wire c_totem = item_consume_en && (consume_item_type == `ITEM_TOTEM);
    wire c_poppy = item_consume_en && (consume_item_type == `ITEM_POPPY);
    wire c_herb  = item_consume_en && (consume_item_type == `ITEM_HERB);
    wire c_bread = item_consume_en && (consume_item_type == `ITEM_BREAD);
    wire c_meat  = item_consume_en && (consume_item_type == `ITEM_MEAT);
    wire c_vial  = item_consume_en && (consume_item_type == `ITEM_VIAL);
    wire c_key   = item_consume_en && (consume_item_type == `ITEM_KEY);

    wire [7:0] a_totem = (item_receive_en && (receive_item_type == `ITEM_TOTEM)) ? receive_amount : 8'd0;
    wire [7:0] a_poppy = (item_receive_en && (receive_item_type == `ITEM_POPPY)) ? receive_amount : 8'd0;
    wire [7:0] a_herb  = (item_receive_en && (receive_item_type == `ITEM_HERB))  ? receive_amount : 8'd0;
    wire [7:0] a_bread = (item_receive_en && (receive_item_type == `ITEM_BREAD)) ? receive_amount : 8'd0;
    wire [7:0] a_meat  = (item_receive_en && (receive_item_type == `ITEM_MEAT))  ? receive_amount : 8'd0;
    wire [7:0] a_vial  = (item_receive_en && (receive_item_type == `ITEM_VIAL))  ? receive_amount : 8'd0;
    wire [7:0] a_key   = (item_receive_en && (receive_item_type == `ITEM_KEY))   ? receive_amount : 8'd0;

    wire [7:0] nx_totem = net8(r_totem, a_totem, c_totem);
    wire [7:0] nx_poppy = net8(r_poppy, a_poppy, c_poppy);
    wire [7:0] nx_herb  = net8(r_herb,  a_herb,  c_herb);
    wire [7:0] nx_bread = net8(r_bread, a_bread, c_bread);
    wire [7:0] nx_meat  = net8(r_meat,  a_meat,  c_meat);
    wire [7:0] nx_vial  = net8(r_vial,  a_vial,  c_vial);
    wire [1:0] nx_key   = net_key(r_key, a_key, c_key);

    // Cahara (hero_id = 1) co kho do khoi dau nhieu hon
    wire load_is_cahara = (load_hero_id == 4'd1);

    // ------------------------------------------------------------------
    // Logic tuan tu: reset dong bo, sau do load_en, sau do cac strobe thuong
    // ------------------------------------------------------------------
    always @(posedge clk) begin
        if (!rst_n) begin
            r_hero_id <= 4'd0;
            r_hp      <= 8'd0;
            r_max_hp  <= 8'd0;
            r_totem   <= 8'd0;
            r_poppy   <= 8'd0;
            r_herb    <= 8'd0;
            r_bread   <= 8'd0;
            r_meat    <= 8'd0;
            r_vial    <= 8'd0;
            r_key     <= 2'd0;
        end else if (load_en) begin
            r_hero_id <= load_hero_id;
            r_max_hp  <= load_max_hp;
            r_hp      <= load_max_hp;
            r_totem   <= 8'd1;
            r_key     <= 2'd0;
            r_poppy   <= load_is_cahara ? 8'd5 : 8'd3;
            r_herb    <= load_is_cahara ? 8'd3 : 8'd2;
            r_bread   <= load_is_cahara ? 8'd6 : 8'd4;
            r_meat    <= load_is_cahara ? 8'd4 : 8'd2;
            r_vial    <= load_is_cahara ? 8'd3 : 8'd2;
        end else begin
            if (hp_we)
                r_hp <= (hp_wdata > r_max_hp) ? r_max_hp : hp_wdata;

            r_totem <= nx_totem;
            r_poppy <= nx_poppy;
            r_herb  <= nx_herb;
            r_bread <= nx_bread;
            r_meat  <= nx_meat;
            r_vial  <= nx_vial;
            r_key   <= nx_key;
        end
    end

    // ------------------------------------------------------------------
    // Ngo ra
    // ------------------------------------------------------------------
    assign hero_id     = r_hero_id;
    assign hero_hp     = r_hp;
    assign hero_max_hp = r_max_hp;
    assign cnt_totem   = r_totem;
    assign cnt_poppy   = r_poppy;
    assign cnt_herb    = r_herb;
    assign cnt_bread   = r_bread;
    assign cnt_meat    = r_meat;
    assign cnt_vial    = r_vial;
    assign cnt_key     = r_key;

endmodule