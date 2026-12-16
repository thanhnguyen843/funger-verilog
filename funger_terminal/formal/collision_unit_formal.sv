`timescale 1ns / 1ps
`include "battle_defs.vh"

module collision_unit_formal (
    input  wire         clk,
    input  wire [5:0]   curr_x,
    input  wire [4:0]   curr_y,
    input  wire [1:0]   dir,
    input  wire [719:0] cleared_mask
);

    wire [5:0] next_x;
    wire [4:0] next_y;
    wire [9:0] idx;
    wire       is_blocked;
    wire       is_monster;
    wire       is_chest;
    wire       is_gate;
    wire [2:0] dest_tile;
    wire [2:0] dest_obstacle;
    wire       is_cleared;

    collision_unit dut (
        .curr_x(curr_x),
        .curr_y(curr_y),
        .dir(dir),
        .cleared_mask(cleared_mask),
        .next_x(next_x),
        .next_y(next_y),
        .idx(idx),
        .is_blocked(is_blocked),
        .is_monster(is_monster),
        .is_chest(is_chest),
        .is_gate(is_gate),
        .dest_tile(dest_tile),
        .dest_obstacle(dest_obstacle),
        .is_cleared(is_cleared)
    );

    reg        exp_oob;
    reg  [5:0] exp_tx;
    reg  [4:0] exp_ty;
    wire [9:0] exp_idx = ({5'd0, exp_ty} << 5) + ({5'd0, exp_ty} << 2) + {4'd0, exp_tx};

    always @(*) begin
        exp_oob = 1'b0;
        exp_tx  = curr_x;
        exp_ty  = curr_y;

        if (curr_x >= 6'd36 || curr_y >= 5'd20) begin
            exp_oob = 1'b1;
        end else begin
            case (dir)
                2'd0: if (curr_y == 5'd0)  exp_oob = 1'b1; else exp_ty = curr_y - 5'd1;
                2'd1: if (curr_y == 5'd19) exp_oob = 1'b1; else exp_ty = curr_y + 5'd1;
                2'd2: if (curr_x == 6'd0)  exp_oob = 1'b1; else exp_tx = curr_x - 6'd1;
                2'd3: if (curr_x == 6'd35) exp_oob = 1'b1; else exp_tx = curr_x + 6'd1;
            endcase
        end

        // L2 & L4: Out-of-range coordinates or border crossing must block cleanly
        if (exp_oob) begin
            assert (is_blocked);
            assert (idx == 10'd0);
            assert (!is_cleared);
            assert (dest_tile == `TILE_WALL);
            assert (dest_obstacle == `OBSTACLE_NONE);
        end else begin
            assert (idx == exp_idx);
            assert (idx < 10'd720);
            assert (is_cleared == cleared_mask[exp_idx]);
        end

        // L4: Blocked vs unblocked movement and tile invariants
        if (is_blocked) begin
            assert (next_x == curr_x && next_y == curr_y);
            assert (!is_monster && !is_chest && !is_gate);
            assert (dest_tile == `TILE_WALL);
        end else begin
            assert (!exp_oob);
            assert (next_x == exp_tx && next_y == exp_ty);
            assert (next_x < 6'd36 && next_y < 5'd20);
            assert (dest_tile != `TILE_WALL);
            assert (is_monster == (dest_tile == `TILE_MONSTER));
            assert (is_chest   == (dest_tile == `TILE_CHEST));
            assert (is_gate    == (dest_tile == `TILE_GATE));
            if (is_cleared) begin
                assert (!is_monster && !is_chest);
            end
        end

        // L4: Mutual exclusivity of tile flags
        assert (({1'b0, is_monster} + {1'b0, is_chest} + {1'b0, is_gate} + {1'b0, is_blocked}) <= 2'd1);

        // L7: Cover key tiles, obstacles, cleared path, and boundary blocking
        cover (is_monster);
        cover (is_chest);
        cover (is_gate);
        cover (is_blocked && !exp_oob);
        cover (exp_oob);
        cover (!is_blocked && is_cleared);
        cover (!is_blocked && dest_obstacle == `OBSTACLE_BARRICADE);
        cover (!is_blocked && dest_obstacle == `OBSTACLE_SEAL);
        cover (!is_blocked && dest_obstacle == `OBSTACLE_CRAWLSPACE);
    end

endmodule
