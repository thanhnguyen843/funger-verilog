// ============================================================================
// Funger Hardware Engine: Collision & Navigation Unit (collision_unit.v)
// Solo RTL (FIX_PLAN §4.7): narrow unsigned coordinates, shift-add index
// (y<<5) + (y<<2) + x = 36*y + x (no multiplier), 720-bit cleared_mask only,
// obstacle output, and out-of-range blocking.
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module collision_unit (
    input  wire [5:0]   curr_x,
    input  wire [4:0]   curr_y,
    input  wire [1:0]   dir,            // 0: up, 1: down, 2: left, 3: right
    input  wire [719:0] cleared_mask,
    output reg  [5:0]   next_x,
    output reg  [4:0]   next_y,
    output reg  [9:0]   idx,
    output reg          is_blocked,
    output reg          is_monster,
    output reg          is_chest,
    output reg          is_gate,
    output reg  [2:0]   dest_tile,
    output reg  [2:0]   dest_obstacle,
    output reg          is_cleared
);

    reg        oob;
    reg  [5:0] target_x;
    reg  [4:0] target_y;

    always @(*) begin
        oob      = 1'b0;
        target_x = curr_x;
        target_y = curr_y;

        case (dir)
            2'd0: begin // UP (y - 1)
                if (curr_y == 5'd0)
                    oob = 1'b1;
                else
                    target_y = curr_y - 5'd1;
            end
            2'd1: begin // DOWN (y + 1)
                if (curr_y >= 5'd19)
                    oob = 1'b1;
                else
                    target_y = curr_y + 5'd1;
            end
            2'd2: begin // LEFT (x - 1)
                if (curr_x == 6'd0)
                    oob = 1'b1;
                else
                    target_x = curr_x - 6'd1;
            end
            default: begin // 2'd3: RIGHT (x + 1)
                if (curr_x >= 6'd35)
                    oob = 1'b1;
                else
                    target_x = curr_x + 6'd1;
            end
        endcase

        if (curr_x >= 6'd36 || curr_y >= 5'd20 || target_x >= 6'd36 || target_y >= 5'd20)
            oob = 1'b1;
    end

    wire [2:0] raw_tile;
    wire [2:0] raw_obstacle;

    map_rom u_map (
        .in_x        (target_x),
        .in_y        (target_y),
        .out_tile    (raw_tile),
        .out_obstacle(raw_obstacle)
    );

    // idx = 36 * target_y + target_x = (y << 5) + (y << 2) + x (zero hardware multiplier)
    wire [9:0] y_ext    = {5'd0, target_y};
    wire [9:0] x_ext    = {4'd0, target_x};
    wire [9:0] calc_idx = (y_ext << 5) + (y_ext << 2) + x_ext;

    always @(*) begin
        if (oob) begin
            idx           = 10'd0;
            is_cleared    = 1'b0;
            dest_tile     = `TILE_WALL;
            dest_obstacle = `OBSTACLE_NONE;
            next_x        = curr_x;
            next_y        = curr_y;
            is_blocked    = 1'b1;
            is_monster    = 1'b0;
            is_chest      = 1'b0;
            is_gate       = 1'b0;
        end else begin
            idx        = calc_idx;
            is_cleared = (calc_idx < 10'd720) ? cleared_mask[calc_idx] : 1'b0;

            if (is_cleared && (raw_tile == `TILE_MONSTER || raw_tile == `TILE_CHEST))
                dest_tile = `TILE_PATH;
            else
                dest_tile = raw_tile;

            dest_obstacle = raw_obstacle;

            if (dest_tile == `TILE_WALL) begin
                next_x     = curr_x;
                next_y     = curr_y;
                is_blocked = 1'b1;
                is_monster = 1'b0;
                is_chest   = 1'b0;
                is_gate    = 1'b0;
            end else begin
                next_x     = target_x;
                next_y     = target_y;
                is_blocked = 1'b0;
                is_monster = (dest_tile == `TILE_MONSTER);
                is_chest   = (dest_tile == `TILE_CHEST);
                is_gate    = (dest_tile == `TILE_GATE);
            end
        end
    end

endmodule
