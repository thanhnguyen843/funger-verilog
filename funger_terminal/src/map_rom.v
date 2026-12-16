// ============================================================================
// Funger Hardware Engine: Labyrinth Map ROM (map_rom.v) — Solo RTL (FIX_PLAN §4.7)
// 36x20 grid with narrow unsigned coordinates in_x[5:0], in_y[4:0]:
//   - out_tile[2:0]:     TILE_WALL / TILE_PATH / TILE_MONSTER / TILE_CHEST / TILE_GATE
//   - out_obstacle[2:0]: OBSTACLE_NONE / OBSTACLE_BARRICADE / OBSTACLE_SEAL / OBSTACLE_CRAWLSPACE
// Obstacle coordinates (6,7),(20,11),(16,3),(24,15),(10,2),(28,16) are plain path
// in the tile layer per FIX_PLAN §4.7.
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module map_rom (
    input  wire [5:0] in_x,
    input  wire [4:0] in_y,
    output wire [2:0] out_tile,
    output wire [2:0] out_obstacle
);

    function [2:0] get_obstacle;
        input [5:0] x;
        input [4:0] y;
        begin
            if ((x == 6'd6 && y == 5'd7) || (x == 6'd20 && y == 5'd11))
                get_obstacle = `OBSTACLE_BARRICADE;
            else if ((x == 6'd16 && y == 5'd3) || (x == 6'd24 && y == 5'd15))
                get_obstacle = `OBSTACLE_SEAL;
            else if ((x == 6'd10 && y == 5'd2) || (x == 6'd28 && y == 5'd16))
                get_obstacle = `OBSTACLE_CRAWLSPACE;
            else
                get_obstacle = `OBSTACLE_NONE;
        end
    endfunction

    function [2:0] get_tile;
        input [5:0] x;
        input [4:0] y;
        begin
            // 0. OUT-OF-RANGE GUARD
            if (x >= 6'd36 || y >= 5'd20) begin
                get_tile = `TILE_WALL;
            end
            // 1. GATES EMBEDDED ON THE RIGHTMOST OUTER WALL (x = 35)
            else if (x == 6'd35 && (y == 5'd6 || y == 5'd14)) begin
                get_tile = `TILE_GATE;
            end
            // 2. OUTER BOUNDARY WALLS (Right wall except for Gates)
            else if (x == 6'd0 || x == 6'd35 || y == 5'd0 || y == 5'd19) begin
                get_tile = `TILE_WALL;
            end
            // 3. GATEKEEPER BOSSES DIRECTLY IN FRONT OF GATES (x = 34)
            else if (x == 6'd34 && (y == 5'd6 || y == 5'd14)) begin
                get_tile = `TILE_MONSTER;
            end
            // 4. FUNNEL WALLS AROUND GATEKEEPERS (Forces player through boss)
            else if (x == 6'd34 && (y == 5'd5 || y == 5'd7 || y == 5'd13 || y == 5'd15)) begin
                get_tile = `TILE_WALL;
            end
            // 5. PLAYER STARTING SANCTUARY (Safe area x 1..4, y 1..3)
            else if (x >= 6'd1 && x <= 6'd4 && y >= 5'd1 && y <= 5'd3) begin
                get_tile = `TILE_PATH;
            end
            // 6. TREASURE CHESTS (7 vaults: 3 key vaults + 4 normal chests)
            else if ((x == 6'd8  && y == 5'd2)  ||
                     (x == 6'd22 && y == 5'd3)  ||
                     (x == 6'd6  && y == 5'd11) ||
                     (x == 6'd18 && y == 5'd11) ||
                     (x == 6'd28 && y == 5'd10) ||
                     (x == 6'd12 && y == 5'd17) ||
                     (x == 6'd26 && y == 5'd17)) begin
                get_tile = `TILE_CHEST;
            end
            // 7. DUNGEON ROAMING MONSTERS (8 roaming + 2 gatekeepers = 10 total)
            else if ((x == 6'd14 && y == 5'd2)  ||
                     (x == 6'd10 && y == 5'd6)  ||
                     (x == 6'd20 && y == 5'd7)  ||
                     (x == 6'd28 && y == 5'd4)  ||
                     (x == 6'd14 && y == 5'd11) ||
                     (x == 6'd24 && y == 5'd11) ||
                     (x == 6'd8  && y == 5'd15) ||
                     (x == 6'd20 && y == 5'd15)) begin
                get_tile = `TILE_MONSTER;
            end
            // 7b. OBSTACLE COORDINATES ARE PLAIN PATH IN THE TILE LAYER (§4.7)
            else if (get_obstacle(x, y) != `OBSTACLE_NONE) begin
                get_tile = `TILE_PATH;
            end
            // 8. INTERNAL MAZE WALL DIVIDERS
            else if ((x == 6'd6  && y >= 5'd4  && y <= 5'd9)  ||
                     (x == 6'd12 && y >= 5'd3  && y <= 5'd8)  ||
                     (x == 6'd16 && y >= 5'd1  && y <= 5'd5)  ||
                     (x == 6'd16 && y >= 5'd8  && y <= 5'd13) ||
                     (x == 6'd22 && y >= 5'd5  && y <= 5'd9)  ||
                     (x == 6'd26 && y >= 5'd2  && y <= 5'd7)  ||
                     (x == 6'd30 && y >= 5'd1  && y <= 5'd4)  ||
                     (x == 6'd30 && y >= 5'd8  && y <= 5'd12) ||
                     (y == 5'd4  && x >= 6'd7  && x <= 6'd10) ||
                     (y == 5'd9  && x >= 6'd1  && x <= 6'd4)  ||
                     (y == 5'd13 && x >= 6'd7  && x <= 6'd14) ||
                     (y == 5'd13 && x >= 6'd18 && x <= 6'd22) ||
                     (y == 5'd15 && x >= 6'd10 && x <= 6'd16) ||
                     (x == 6'd4  && y >= 5'd14 && y <= 5'd17) ||
                     (x == 6'd10 && y >= 5'd16 && y <= 5'd18) ||
                     (x == 6'd22 && y >= 5'd14 && y <= 5'd17) ||
                     (x == 6'd30 && y >= 5'd16 && y <= 5'd18)) begin
                get_tile = `TILE_WALL;
            end
            // 9. OPEN LABYRINTH PATHWAYS
            else begin
                get_tile = `TILE_PATH;
            end
        end
    endfunction

    assign out_tile     = get_tile(in_x, in_y);
    assign out_obstacle = get_obstacle(in_x, in_y);

endmodule
