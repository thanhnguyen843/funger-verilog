`timescale 1ns / 1ps

module monster_state_model_formal (
    input  wire [5:0] monster_id,
    input  wire [1:0] state,
    input  wire [4:0] row,
    input  wire [4:0] col
);

    wire       pixel_val;
    wire       is_transparent;
    wire [4:0] width;
    wire [4:0] height;
    wire [7:0] r, g, b;

    monster_state_model dut (
        .monster_id(monster_id),
        .state(state),
        .row(row),
        .col(col),
        .pixel_val(pixel_val),
        .is_transparent(is_transparent),
        .width(width),
        .height(height),
        .r(r),
        .g(g),
        .b(b)
    );

    always @(*) begin
        // L1: Valid monster ID [1..36] and valid state [0..2], valid pixel box
        assume (monster_id >= 6'd1 && monster_id <= 6'd36);
        assume (state <= 2'd2);
        assume (row <= 5'd25);
        assume (col <= 5'd24);

        // L4: Transparency consistency
        assert (is_transparent == !pixel_val);

        // L4: Every valid monster has non-zero bounding box
        assert (width > 5'd0);
        assert (height > 5'd0);

        // L7: Cover all 3 postural states with visible pixels
        cover (state == 2'd0 && pixel_val == 1'b1);
        cover (state == 2'd1 && pixel_val == 1'b1);
        cover (state == 2'd2 && pixel_val == 1'b1);
    end

endmodule
