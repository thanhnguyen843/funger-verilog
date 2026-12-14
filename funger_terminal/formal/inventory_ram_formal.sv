`timescale 1ns / 1ps
`include "battle_defs.vh"

module inventory_ram_formal (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [1:0]  active_idx_in,
    input  wire        draft_load_en,
    input  wire [3:0]  draft_c0_id, draft_c1_id, draft_c2_id, draft_c3_id,
    input  wire [7:0]  draft_c0_max, draft_c1_max, draft_c2_max, draft_c3_max,
    input  wire        hp_update_en,
    input  wire [1:0]  target_char_idx,
    input  wire [7:0]  new_hp_val,
    input  wire        item_consume_en,
    input  wire [3:0]  consume_item_type,
    input  wire        item_receive_en,
    input  wire [3:0]  receive_item_type,
    input  wire [7:0]  receive_amount
);

    wire [1:0] active_idx_out;
    wire [3:0] char0_id, char1_id, char2_id, char3_id;
    wire [7:0] char0_hp, char1_hp, char2_hp, char3_hp;
    wire [7:0] char0_max_hp, char1_max_hp, char2_max_hp, char3_max_hp;
    wire [7:0] poppy_qty, marijuana_qty, key_qty;
    wire       team_all_fainted;

    inventory_ram dut (
        .clk(clk),
        .rst_n(rst_n),
        .active_idx_in(active_idx_in),
        .active_idx_out(active_idx_out),
        .char0_id(char0_id), .char1_id(char1_id), .char2_id(char2_id), .char3_id(char3_id),
        .char0_hp(char0_hp), .char1_hp(char1_hp), .char2_hp(char2_hp), .char3_hp(char3_hp),
        .char0_max_hp(char0_max_hp), .char1_max_hp(char1_max_hp),
        .char2_max_hp(char2_max_hp), .char3_max_hp(char3_max_hp),
        .poppy_qty(poppy_qty),
        .marijuana_qty(marijuana_qty),
        .key_qty(key_qty),
        .draft_load_en(draft_load_en),
        .draft_c0_id(draft_c0_id), .draft_c1_id(draft_c1_id),
        .draft_c2_id(draft_c2_id), .draft_c3_id(draft_c3_id),
        .draft_c0_max(draft_c0_max), .draft_c1_max(draft_c1_max),
        .draft_c2_max(draft_c2_max), .draft_c3_max(draft_c3_max),
        .hp_update_en(hp_update_en),
        .target_char_idx(target_char_idx),
        .new_hp_val(new_hp_val),
        .item_consume_en(item_consume_en),
        .consume_item_type(consume_item_type),
        .item_receive_en(item_receive_en),
        .receive_item_type(receive_item_type),
        .receive_amount(receive_amount),
        .team_all_fainted(team_all_fainted)
    );

    reg f_past_valid = 1'b0;
    always @(posedge clk) f_past_valid <= 1'b1;

    // L1: Input Contracts (assume)
    always @(*) begin
        if (!f_past_valid) begin
            assume (rst_n == 1'b0);
        end else begin
            assume (rst_n == 1'b1);
        end
        // Do not update HP beyond character max HP in valid caller contract
        if (hp_update_en) begin
            case (target_char_idx)
                2'd0: assume (new_hp_val <= char0_max_hp);
                2'd1: assume (new_hp_val <= char1_max_hp);
                2'd2: assume (new_hp_val <= char2_max_hp);
                2'd3: assume (new_hp_val <= char3_max_hp);
            endcase
        end
        // Do not draft-load and update HP simultaneously
        assume (!(draft_load_en && hp_update_en));
    end

    // L3 & L4: Arithmetic Saturation & Behavioral Invariants
    always @(posedge clk) begin
        if (f_past_valid && rst_n) begin
            // L4: HP never exceeds max HP
            assert (char0_hp <= char0_max_hp);
            assert (char1_hp <= char1_max_hp);
            assert (char2_hp <= char2_max_hp);
            assert (char3_hp <= char3_max_hp);

            // L4: team_all_fainted equivalence
            assert (team_all_fainted == ((char0_hp == 8'd0) && (char1_hp == 8'd0) &&
                                         (char2_hp == 8'd0) && (char3_hp == 8'd0)));

            // L4: draft_load_en resets active_idx_out to 0
            if ($past(rst_n) && $past(draft_load_en)) begin
                assert (active_idx_out == 2'd0);
            end

            // L3: 8-bit Saturation Check on item_receive_en (no wrap-around!)
            if ($past(rst_n) && $past(item_receive_en) && !$past(item_consume_en)) begin
                if ($past(receive_item_type) == `ITEM_POPPY) begin
                    if ({1'b0, $past(poppy_qty)} + {1'b0, $past(receive_amount)} >= 9'd255)
                        assert (poppy_qty == 8'd255);
                    else
                        assert (poppy_qty == $past(poppy_qty) + $past(receive_amount));
                end
                if ($past(receive_item_type) == `ITEM_MARIJUANA) begin
                    if ({1'b0, $past(marijuana_qty)} + {1'b0, $past(receive_amount)} >= 9'd255)
                        assert (marijuana_qty == 8'd255);
                    else
                        assert (marijuana_qty == $past(marijuana_qty) + $past(receive_amount));
                end
                if ($past(receive_item_type) == `ITEM_KEY) begin
                    if ({1'b0, $past(key_qty)} + {1'b0, $past(receive_amount)} >= 9'd255)
                        assert (key_qty == 8'd255);
                    else
                        assert (key_qty == $past(key_qty) + $past(receive_amount));
                end
            end

            // L7: Cover key milestones
            cover (team_all_fainted == 1'b1);
            cover (key_qty >= 8'd3);
        end
    end

endmodule
