`timescale 1ns / 1ps
`include "battle_defs.vh"
`include "solo_rtl_defs.vh"

module inventory_ram_formal (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       load_en,
    input  wire [3:0] load_hero_id,
    input  wire [7:0] load_max_hp,
    input  wire       hp_we,
    input  wire [7:0] hp_wdata,
    input  wire       item_consume_en,
    input  wire [3:0] consume_item_type,
    input  wire       item_receive_en,
    input  wire [3:0] receive_item_type,
    input  wire [7:0] receive_amount
);

    wire [3:0] hero_id;
    wire [7:0] hero_hp;
    wire [7:0] hero_max_hp;
    wire [7:0] cnt_totem;
    wire [7:0] cnt_poppy;
    wire [7:0] cnt_herb;
    wire [7:0] cnt_bread;
    wire [7:0] cnt_meat;
    wire [7:0] cnt_vial;
    wire [1:0] cnt_key;

    inventory_ram dut (
        .clk(clk),
        .rst_n(rst_n),
        .load_en(load_en),
        .load_hero_id(load_hero_id),
        .load_max_hp(load_max_hp),
        .hp_we(hp_we),
        .hp_wdata(hp_wdata),
        .item_consume_en(item_consume_en),
        .consume_item_type(consume_item_type),
        .item_receive_en(item_receive_en),
        .receive_item_type(receive_item_type),
        .receive_amount(receive_amount),
        .hero_id(hero_id),
        .hero_hp(hero_hp),
        .hero_max_hp(hero_max_hp),
        .cnt_totem(cnt_totem),
        .cnt_poppy(cnt_poppy),
        .cnt_herb(cnt_herb),
        .cnt_bread(cnt_bread),
        .cnt_meat(cnt_meat),
        .cnt_vial(cnt_vial),
        .cnt_key(cnt_key)
    );

    reg f_past_valid = 1'b0;
    always @(posedge clk) f_past_valid <= 1'b1;

    // L1: Input Contracts
    always @(*) begin
        if (!f_past_valid)
            assume (rst_n == 1'b0);
        else
            assume (rst_n == 1'b1);
    end

    // L3 & L4: Arithmetic Saturation, Clamping & Behavioral Invariants
    always @(posedge clk) begin
        if (f_past_valid && rst_n) begin
            // L4: Hero HP never exceeds hero_max_hp; Runic keys capped at 3
            assert (hero_hp <= hero_max_hp);
            assert (cnt_key <= 2'd3);

            // L4: load_en initializes hero_id, hero_max_hp, and full hero_hp
            if ($past(rst_n) && $past(load_en)) begin
                assert (hero_id == $past(load_hero_id));
                assert (hero_max_hp == $past(load_max_hp));
                assert (hero_hp == $past(load_max_hp));
                assert (cnt_key == 2'd0);
            end

            // L3: 8-bit saturation check on receive without simultaneous consume or load
            if ($past(rst_n) && !$past(load_en) && $past(item_receive_en) && !$past(item_consume_en)) begin
                if ($past(receive_item_type) == `ITEM_POPPY) begin
                    if ({1'b0, $past(cnt_poppy)} + {1'b0, $past(receive_amount)} >= 9'd255)
                        assert (cnt_poppy == 8'd255);
                    else
                        assert (cnt_poppy == $past(cnt_poppy) + $past(receive_amount));
                end
                if ($past(receive_item_type) == `ITEM_HERB) begin
                    if ({1'b0, $past(cnt_herb)} + {1'b0, $past(receive_amount)} >= 9'd255)
                        assert (cnt_herb == 8'd255);
                    else
                        assert (cnt_herb == $past(cnt_herb) + $past(receive_amount));
                end
                if ($past(receive_item_type) == `ITEM_KEY) begin
                    if ({7'd0, $past(cnt_key)} + {1'b0, $past(receive_amount)} >= 9'd3)
                        assert (cnt_key == 2'd3);
                    else
                        assert ({6'd0, cnt_key} == {6'd0, $past(cnt_key)} + $past(receive_amount));
                end
            end

            // L7: Cover key milestones
            cover (hero_hp == 8'd0);
            cover (cnt_key == 2'd3);
        end
    end

endmodule
