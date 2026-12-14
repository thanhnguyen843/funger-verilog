`timescale 1ns / 1ps
`include "battle_defs.vh"

module collision_unit_formal (
    input  wire               clk,
    input  wire signed [31:0] curr_x,
    input  wire signed [31:0] curr_y,
    input  wire signed [31:0] dir_dx,
    input  wire signed [31:0] dir_dy,
    input  wire [15:0]        cleared_valid,
    input  wire [127:0]       cleared_coords_x,
    input  wire [127:0]       cleared_coords_y,
    input  wire [719:0]       cleared_mask
);

    wire signed [31:0] next_x;
    wire signed [31:0] next_y;
    wire               is_blocked;
    wire               is_monster;
    wire               is_chest;
    wire               is_gate;
    wire [2:0]         dest_tile;

    collision_unit dut (
        .curr_x(curr_x),
        .curr_y(curr_y),
        .dir_dx(dir_dx),
        .dir_dy(dir_dy),
        .cleared_valid(cleared_valid),
        .cleared_coords_x(cleared_coords_x),
        .cleared_coords_y(cleared_coords_y),
        .cleared_mask(cleared_mask),
        .next_x(next_x),
        .next_y(next_y),
        .is_blocked(is_blocked),
        .is_monster(is_monster),
        .is_chest(is_chest),
        .is_gate(is_gate),
        .dest_tile(dest_tile)
    );

    always @(*) begin
        // L1: Input Contracts (valid map coordinates + orthogonal 1-step movement)
        assume (curr_x >= 32'sd0 && curr_x < 32'sd36);
        assume (curr_y >= 32'sd0 && curr_y < 32'sd20);
        assume (dir_dx == -32'sd1 || dir_dx == 32'sd0 || dir_dx == 32'sd1);
        assume (dir_dy == -32'sd1 || dir_dy == 32'sd0 || dir_dy == 32'sd1);
        assume (dir_dx == 32'sd0 || dir_dy == 32'sd0);

        // L4: Blocked behavior
        if (is_blocked) begin
            assert (next_x == curr_x && next_y == curr_y);
            assert (!is_monster && !is_chest && !is_gate);
            assert (dest_tile == `TILE_WALL);
        end else begin
            assert (next_x == curr_x + dir_dx);
            assert (next_y == curr_y + dir_dy);
            assert (next_x >= 32'sd0 && next_x < 32'sd36);
            assert (next_y >= 32'sd0 && next_y < 32'sd20);
        end

        // L4: Mutual exclusivity of tile flags
        assert ((is_monster + is_chest + is_gate + is_blocked) <= 2'd1);

        // L7: Cover key tiles
        cover (is_monster);
        cover (is_chest);
        cover (is_gate);
        cover (is_blocked);
    end

endmodule
