// ============================================================================
// Unit Testbench: tb_map_collision.v (FIX_PLAN §4.7, §7.1)
// Verifies every wall/gate/boss/roaming-monster/chest/obstacle coordinate in
// §3.2, idx = 36*y + x across all 720 cells, cleared monster/chest -> path,
// and out-of-range blocking.
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module tb_map_collision;

    reg  [5:0]   map_x = 6'd0;
    reg  [4:0]   map_y = 5'd0;
    wire [2:0]   map_tile;
    wire [2:0]   map_obs;

    map_rom u_map_dut (
        .in_x        (map_x),
        .in_y        (map_y),
        .out_tile    (map_tile),
        .out_obstacle(map_obs)
    );

    reg  [5:0]   curr_x = 6'd2;
    reg  [4:0]   curr_y = 5'd2;
    reg  [1:0]   dir    = 2'd3;
    reg  [719:0] cleared_mask = 720'd0;
    wire [5:0]   next_x;
    wire [4:0]   next_y;
    wire [9:0]   idx;
    wire         is_blocked, is_monster, is_chest, is_gate, is_cleared;
    wire [2:0]   dest_tile, dest_obstacle;

    collision_unit u_col_dut (
        .curr_x        (curr_x),
        .curr_y        (curr_y),
        .dir           (dir),
        .cleared_mask  (cleared_mask),
        .next_x        (next_x),
        .next_y        (next_y),
        .idx           (idx),
        .is_blocked    (is_blocked),
        .is_monster    (is_monster),
        .is_chest      (is_chest),
        .is_gate       (is_gate),
        .dest_tile     (dest_tile),
        .dest_obstacle (dest_obstacle),
        .is_cleared    (is_cleared)
    );

    integer fail_count = 0;
    integer total_checks = 0;

    task check_cond;
        input cond;
        input [511:0] msg;
        begin
            total_checks = total_checks + 1;
            if (!cond) begin
                $display("  [FAIL] %0s", msg);
                fail_count = fail_count + 1;
            end
        end
    endtask

    task check_map_tile;
        input [5:0] x;
        input [4:0] y;
        input [2:0] exp_t;
        input [2:0] exp_o;
        input [511:0] msg;
        begin
            map_x = x; map_y = y; #1;
            check_cond(map_tile == exp_t && map_obs == exp_o, msg);
        end
    endtask

    integer xi, yi, mon_cnt, chest_cnt, gate_cnt, obs_cnt, idx_err;
    integer exp_idx;

    initial begin
        // 1. Gates (35,6) and (35,14)
        check_map_tile(6'd35, 5'd6,  `TILE_GATE,    `OBSTACLE_NONE, "Gate at (35,6)");
        check_map_tile(6'd35, 5'd14, `TILE_GATE,    `OBSTACLE_NONE, "Gate at (35,14)");

        // 2. Bosses (34,6) and (34,14) + funnel walls
        check_map_tile(6'd34, 5'd6,  `TILE_MONSTER, `OBSTACLE_NONE, "Boss at (34,6)");
        check_map_tile(6'd34, 5'd14, `TILE_MONSTER, `OBSTACLE_NONE, "Boss at (34,14)");
        check_map_tile(6'd34, 5'd5,  `TILE_WALL,    `OBSTACLE_NONE, "Funnel wall (34,5)");
        check_map_tile(6'd34, 5'd7,  `TILE_WALL,    `OBSTACLE_NONE, "Funnel wall (34,7)");
        check_map_tile(6'd34, 5'd13, `TILE_WALL,    `OBSTACLE_NONE, "Funnel wall (34,13)");
        check_map_tile(6'd34, 5'd15, `TILE_WALL,    `OBSTACLE_NONE, "Funnel wall (34,15)");

        // 3. Roaming monsters (8)
        check_map_tile(6'd14, 5'd2,  `TILE_MONSTER, `OBSTACLE_NONE, "Roaming monster (14,2)");
        check_map_tile(6'd10, 5'd6,  `TILE_MONSTER, `OBSTACLE_NONE, "Roaming monster (10,6)");
        check_map_tile(6'd20, 5'd7,  `TILE_MONSTER, `OBSTACLE_NONE, "Roaming monster (20,7)");
        check_map_tile(6'd28, 5'd4,  `TILE_MONSTER, `OBSTACLE_NONE, "Roaming monster (28,4)");
        check_map_tile(6'd14, 5'd11, `TILE_MONSTER, `OBSTACLE_NONE, "Roaming monster (14,11)");
        check_map_tile(6'd24, 5'd11, `TILE_MONSTER, `OBSTACLE_NONE, "Roaming monster (24,11)");
        check_map_tile(6'd8,  5'd15, `TILE_MONSTER, `OBSTACLE_NONE, "Roaming monster (8,15)");
        check_map_tile(6'd20, 5'd15, `TILE_MONSTER, `OBSTACLE_NONE, "Roaming monster (20,15)");

        // 4. Chests (7)
        check_map_tile(6'd8,  5'd2,  `TILE_CHEST,   `OBSTACLE_NONE, "Chest (8,2)");
        check_map_tile(6'd22, 5'd3,  `TILE_CHEST,   `OBSTACLE_NONE, "Chest (22,3)");
        check_map_tile(6'd6,  5'd11, `TILE_CHEST,   `OBSTACLE_NONE, "Key Vault (6,11)");
        check_map_tile(6'd18, 5'd11, `TILE_CHEST,   `OBSTACLE_NONE, "Chest (18,11)");
        check_map_tile(6'd28, 5'd10, `TILE_CHEST,   `OBSTACLE_NONE, "Chest (28,10)");
        check_map_tile(6'd12, 5'd17, `TILE_CHEST,   `OBSTACLE_NONE, "Key Vault (12,17)");
        check_map_tile(6'd26, 5'd17, `TILE_CHEST,   `OBSTACLE_NONE, "Key Vault (26,17)");

        // 5. Obstacles (6) — plain path in tile layer (§4.7)
        check_map_tile(6'd6,  5'd7,  `TILE_PATH, `OBSTACLE_BARRICADE,  "Barricade (6,7)");
        check_map_tile(6'd20, 5'd11, `TILE_PATH, `OBSTACLE_BARRICADE,  "Barricade (20,11)");
        check_map_tile(6'd16, 5'd3,  `TILE_PATH, `OBSTACLE_SEAL,       "Hexen Seal (16,3)");
        check_map_tile(6'd24, 5'd15, `TILE_PATH, `OBSTACLE_SEAL,       "Hexen Seal (24,15)");
        check_map_tile(6'd10, 5'd2,  `TILE_PATH, `OBSTACLE_CRAWLSPACE, "Crevice (10,2)");
        check_map_tile(6'd28, 5'd16, `TILE_PATH, `OBSTACLE_CRAWLSPACE, "Crevice (28,16)");

        // 6. Full 720-cell scan: verify counts and idx = 36*y + x for all 720 cells
        mon_cnt   = 0;
        chest_cnt = 0;
        gate_cnt  = 0;
        obs_cnt   = 0;
        idx_err   = 0;
        cleared_mask = 720'd0;

        for (yi = 0; yi < 20; yi = yi + 1) begin
            for (xi = 0; xi < 36; xi = xi + 1) begin
                map_x = xi[5:0]; map_y = yi[4:0]; #1;
                if (map_tile == `TILE_MONSTER) mon_cnt   = mon_cnt + 1;
                if (map_tile == `TILE_CHEST)   chest_cnt = chest_cnt + 1;
                if (map_tile == `TILE_GATE)    gate_cnt  = gate_cnt + 1;
                if (map_obs  != `OBSTACLE_NONE) obs_cnt  = obs_cnt + 1;

                // Test collision_unit idx by stepping onto (xi, yi) from an adjacent in-range cell
                exp_idx = yi * 36 + xi;
                if (xi > 0) begin
                    curr_x = xi[5:0] - 6'd1; curr_y = yi[4:0]; dir = 2'd3; #1;
                    if (idx != exp_idx[9:0]) idx_err = idx_err + 1;
                end else if (yi > 0) begin
                    curr_x = xi[5:0]; curr_y = yi[4:0] - 5'd1; dir = 2'd1; #1;
                    if (idx != exp_idx[9:0]) idx_err = idx_err + 1;
                end else begin
                    // (0,0) approached from (1,0) going left
                    curr_x = 6'd1; curr_y = 5'd0; dir = 2'd2; #1;
                    if (idx != 10'd0) idx_err = idx_err + 1;
                end
            end
        end

        check_cond(mon_cnt   == 10, "Exactly 10 monsters on 36x20 map");
        check_cond(chest_cnt == 7,  "Exactly 7 chests on 36x20 map");
        check_cond(gate_cnt  == 2,  "Exactly 2 gates on 36x20 map");
        check_cond(obs_cnt   == 6,  "Exactly 6 obstacles on 36x20 map");
        check_cond(idx_err   == 0,  "idx == 36*y + x for all 720 cells");

        // 7. Cleared monster -> path
        cleared_mask = 720'd0;
        curr_x = 6'd13; curr_y = 5'd2; dir = 2'd3; #1;
        check_cond(is_monster == 1'b1 && dest_tile == `TILE_MONSTER && is_cleared == 1'b0 && !is_blocked,
                   "Uncleared monster (14,2) reports is_monster=1");
        cleared_mask[2*36 + 14] = 1'b1; #1;
        check_cond(is_monster == 1'b0 && dest_tile == `TILE_PATH && is_cleared == 1'b1 && !is_blocked,
                   "Cleared monster (14,2) becomes TILE_PATH");

        // 8. Cleared chest -> path
        cleared_mask = 720'd0;
        curr_x = 6'd7; curr_y = 5'd2; dir = 2'd3; #1;
        check_cond(is_chest == 1'b1 && dest_tile == `TILE_CHEST && is_cleared == 1'b0 && !is_blocked,
                   "Uncleared chest (8,2) reports is_chest=1");
        cleared_mask[2*36 + 8] = 1'b1; #1;
        check_cond(is_chest == 1'b0 && dest_tile == `TILE_PATH && is_cleared == 1'b1 && !is_blocked,
                   "Cleared chest (8,2) becomes TILE_PATH");

        // 9. Gate stepping from (34,6) right -> (35,6)
        cleared_mask = 720'd0;
        curr_x = 6'd34; curr_y = 5'd6; dir = 2'd3; #1;
        check_cond(is_gate == 1'b1 && !is_blocked && next_x == 6'd35 && next_y == 5'd6,
                   "Stepping onto Gate (35,6) reports is_gate=1");

        // 10. Out-of-range and border underflow/overflow blocked
        curr_x = 6'd0;  curr_y = 5'd2;  dir = 2'd2; #1;
        check_cond(is_blocked == 1'b1 && next_x == 6'd0 && next_y == 5'd2, "Left from x=0 blocked");
        curr_x = 6'd35; curr_y = 5'd6;  dir = 2'd3; #1;
        check_cond(is_blocked == 1'b1 && next_x == 6'd35 && next_y == 5'd6, "Right from x=35 blocked");
        curr_x = 6'd2;  curr_y = 5'd0;  dir = 2'd0; #1;
        check_cond(is_blocked == 1'b1 && next_x == 6'd2 && next_y == 5'd0, "Up from y=0 blocked");
        curr_x = 6'd2;  curr_y = 5'd19; dir = 2'd1; #1;
        check_cond(is_blocked == 1'b1 && next_x == 6'd2 && next_y == 5'd19, "Down from y=19 blocked");
        curr_x = 6'd40; curr_y = 5'd2;  dir = 2'd3; #1;
        check_cond(is_blocked == 1'b1, "Out-of-range x=40 blocked");
        curr_x = 6'd2;  curr_y = 5'd25; dir = 2'd1; #1;
        check_cond(is_blocked == 1'b1, "Out-of-range y=25 blocked");

        if (fail_count == 0) begin
            $display("tb_map_collision: PASS (%0d checks, 0 failures)", total_checks);
        end else begin
            $display("tb_map_collision: FAIL (%0d / %0d checks failed)", fail_count, total_checks);
            $fatal(1);
        end
        $finish;
    end

endmodule
