`timescale 1ns/1ps
`include "battle_defs.vh"
`include "solo_rtl_defs.vh"

`ifndef ITEM_KEY
`define ITEM_KEY            4'd3
`endif
`ifndef ITEM_BREAD
`define ITEM_BREAD          4'd4
`endif
`ifndef ITEM_MEAT
`define ITEM_MEAT           4'd5
`endif
`ifndef ITEM_POPPY
`define ITEM_POPPY          4'd1
`endif
`ifndef ITEM_HERB
`define ITEM_HERB           4'd2
`endif
`ifndef ITEM_VIAL
`define ITEM_VIAL           4'd6
`endif
`ifndef EV_VAULT_DISARM
`define EV_VAULT_DISARM     7'd11
`endif
`ifndef EV_TOTEM_TRAP
`define EV_TOTEM_TRAP       7'd12
`endif
`ifndef EV_TRAP_HIT
`define EV_TRAP_HIT         7'd13
`endif
`ifndef EV_MIMIC
`define EV_MIMIC            7'd14
`endif
`ifndef EV_CHEST_LOOT
`define EV_CHEST_LOOT       7'd15
`endif
`ifndef CHEST_BIT_KEY
`define CHEST_BIT_KEY       0
`endif
`ifndef CHEST_BIT_BREAD_MEAT
`define CHEST_BIT_BREAD_MEAT 1
`endif
`ifndef CHEST_BIT_HERB_VIAL
`define CHEST_BIT_HERB_VIAL 2
`endif
`ifndef CHEST_BIT_POPPY2
`define CHEST_BIT_POPPY2    3
`endif

module tb_chest_unit;

    // ---------------- DUT connections ----------------
    reg  [5:0] x;
    reg  [4:0] y;
    reg  [3:0] hero_id;
    reg  [7:0] hp;
    reg  [7:0] cnt_totem;
    reg  [1:0] keys;
    reg        mimic_met;
    reg  [6:0] roll1;
    reg  [6:0] roll2;

    wire       is_vault;
    wire       start_mimic;
    wire       set_mimic_met;
    wire       open_chest_screen;
    wire       try_totem_revive;
    wire       trigger_game_over;
    wire [5:0] killer_id;
    wire       hp_we;
    wire [7:0] new_hp;
    wire       recv_en1;
    wire [3:0] recv_type1;
    wire [7:0] recv_amt1;
    wire       recv_en2;
    wire [3:0] recv_type2;
    wire [7:0] recv_amt2;
    wire [3:0] loot_flags;
    wire [6:0] event_code;
    wire [7:0] event_arg0;
    wire [7:0] event_arg1;

    chest_unit dut (
        .x(x), .y(y), .hero_id(hero_id), .hp(hp), .cnt_totem(cnt_totem),
        .keys(keys), .mimic_met(mimic_met), .roll1(roll1), .roll2(roll2),
        .is_vault(is_vault), .start_mimic(start_mimic), .set_mimic_met(set_mimic_met),
        .open_chest_screen(open_chest_screen), .try_totem_revive(try_totem_revive),
        .trigger_game_over(trigger_game_over), .killer_id(killer_id),
        .hp_we(hp_we), .new_hp(new_hp),
        .recv_en1(recv_en1), .recv_type1(recv_type1), .recv_amt1(recv_amt1),
        .recv_en2(recv_en2), .recv_type2(recv_type2), .recv_amt2(recv_amt2),
        .loot_flags(loot_flags), .event_code(event_code),
        .event_arg0(event_arg0), .event_arg1(event_arg1)
    );

    // ---------------- Bookkeeping ----------------
    integer fail_count;
    integer test_count;
    integer case_id;

    // Expected values (all default to 0 after clr_exp)
    reg [31:0] e_vault, e_mimic, e_setm, e_open, e_try, e_go, e_killer;
    reg [31:0] e_hpwe, e_nhp;
    reg [31:0] e_en1, e_t1, e_a1, e_en2, e_t2, e_a2;
    reg [31:0] e_flags, e_ev, e_arg0, e_arg1;

    // Simulation state for sequence tests
    reg        sim_met;
    reg  [1:0] sim_keys;
    integer    mimic_total;
    integer    i;

    task chk;
        input [31:0]   got;
        input [31:0]   exp;
        input [8*12-1:0] nm;
        begin
            test_count = test_count + 1;
            if (got != exp) begin
                fail_count = fail_count + 1;
                $display("[FAIL] case %0d %0s: got=%0d exp=%0d", case_id, nm, got, exp);
            end
        end
    endtask

    task clr_exp;
        begin
            e_vault = 0; e_mimic = 0; e_setm = 0; e_open = 0; e_try = 0;
            e_go = 0; e_killer = 0; e_hpwe = 0;
            e_nhp = {24'd0, hp};          // new_hp defaults to hp when no write
            e_en1 = 0; e_t1 = `ITEM_NONE; e_a1 = 0;
            e_en2 = 0; e_t2 = `ITEM_NONE; e_a2 = 0;
            e_flags = 0; e_ev = 0; e_arg0 = 0; e_arg1 = 0;
        end
    endtask

    task cmp;
        begin
            chk($isunknown({is_vault, start_mimic, set_mimic_met, open_chest_screen,
                            try_totem_revive, trigger_game_over, killer_id, hp_we, new_hp,
                            recv_en1, recv_type1, recv_amt1, recv_en2, recv_type2, recv_amt2,
                            loot_flags, event_code, event_arg0, event_arg1}), 32'd0, "no_X");
            chk(is_vault,          e_vault,  "is_vault");
            chk(start_mimic,       e_mimic,  "start_mimic");
            chk(set_mimic_met,     e_setm,   "set_mimic");
            chk(open_chest_screen, e_open,   "open_chest");
            chk(try_totem_revive,  e_try,    "try_totem");
            chk(trigger_game_over, e_go,     "game_over");
            chk(killer_id,         e_killer, "killer_id");
            chk(hp_we,             e_hpwe,   "hp_we");
            chk(new_hp,            e_nhp,    "new_hp");
            chk(recv_en1,          e_en1,    "recv_en1");
            chk(recv_type1,        e_t1,     "recv_type1");
            chk(recv_amt1,         e_a1,     "recv_amt1");
            chk(recv_en2,          e_en2,    "recv_en2");
            chk(recv_type2,        e_t2,     "recv_type2");
            chk(recv_amt2,         e_a2,     "recv_amt2");
            chk(loot_flags,        e_flags,  "loot_flags");
            chk(event_code,        e_ev,     "event_code");
            chk(event_arg0,        e_arg0,   "event_arg0");
            chk(event_arg1,        e_arg1,   "event_arg1");
        end
    endtask

    task apply;
        input [5:0] ax;
        input [4:0] ay;
        input [3:0] ah;
        input [7:0] ahp;
        input [7:0] act;
        input [1:0] ak;
        input       am;
        input [6:0] ar1;
        input [6:0] ar2;
        begin
            case_id = case_id + 1;
            x = ax; y = ay; hero_id = ah; hp = ahp; cnt_totem = act;
            keys = ak; mimic_met = am; roll1 = ar1; roll2 = ar2;
            #1;
            clr_exp;
        end
    endtask

    // ---------------- Key Vault scenarios at one coordinate ----------------
    task run_vault;
        input [5:0] vx;
        input [4:0] vy;
        begin
            // Cahara, keys 0 -> disarm + 1 key
            apply(vx, vy, 4'd1, 8'd50, 8'd0, 2'd0, 1'b0, 7'd50, 7'd50);
            e_vault = 1; e_en1 = 1; e_t1 = `ITEM_KEY; e_a1 = 1;
            e_ev = `EV_VAULT_DISARM; e_arg0 = 1;
            cmp;

            // Cahara, low HP, keys already 3 -> still disarmed, no key, no revive
            apply(vx, vy, 4'd1, 8'd5, 8'd0, 2'd3, 1'b0, 7'd0, 7'd0);
            e_vault = 1; e_ev = `EV_VAULT_DISARM; e_arg0 = 3;
            cmp;

            // Le'garde, hp = 20, no totem, keys 1 -> disarmed, keys_after 2
            apply(vx, vy, 4'd5, 8'd20, 8'd0, 2'd1, 1'b0, 7'd99, 7'd99);
            e_vault = 1; e_en1 = 1; e_t1 = `ITEM_KEY; e_a1 = 1;
            e_ev = `EV_VAULT_DISARM; e_arg0 = 2;
            cmp;

            // Other hero, hp = 20 (boundary), totem available -> totem trap
            apply(vx, vy, 4'd0, 8'd20, 8'd1, 2'd2, 1'b0, 7'd99, 7'd99);
            e_vault = 1; e_try = 1; e_en1 = 1; e_t1 = `ITEM_KEY; e_a1 = 1;
            e_ev = `EV_TOTEM_TRAP; e_arg0 = 3;
            cmp;

            // hp = 1, totem plenty, keys 3 -> totem trap, no key
            apply(vx, vy, 4'd4, 8'd1, 8'd255, 2'd3, 1'b0, 7'd99, 7'd99);
            e_vault = 1; e_try = 1; e_ev = `EV_TOTEM_TRAP; e_arg0 = 3;
            cmp;

            // hp = 20, no totem -> game over, killer 62
            apply(vx, vy, 4'd2, 8'd20, 8'd0, 2'd0, 1'b0, 7'd99, 7'd99);
            e_vault = 1; e_try = 1; e_go = 1; e_killer = 62;
            e_en1 = 1; e_t1 = `ITEM_KEY; e_a1 = 1;
            e_ev = `EV_TRAP_HIT; e_arg0 = 1;
            cmp;

            // hp = 21 (boundary), no totem -> lose 20 HP -> 1
            apply(vx, vy, 4'd3, 8'd21, 8'd0, 2'd1, 1'b0, 7'd99, 7'd99);
            e_vault = 1; e_hpwe = 1; e_nhp = 1;
            e_en1 = 1; e_t1 = `ITEM_KEY; e_a1 = 1;
            e_ev = `EV_TRAP_HIT; e_arg0 = 2;
            cmp;

            // hp = 255, totem present (unused), keys 3 -> hp 235, no key
            apply(vx, vy, 4'd15, 8'd255, 8'd9, 2'd3, 1'b0, 7'd99, 7'd99);
            e_vault = 1; e_hpwe = 1; e_nhp = 235;
            e_ev = `EV_TRAP_HIT; e_arg0 = 3;
            cmp;

            // Mimic roll must be ignored on a vault
            apply(vx, vy, 4'd1, 8'd50, 8'd0, 2'd2, 1'b0, 7'd0, 7'd0);
            e_vault = 1; e_en1 = 1; e_t1 = `ITEM_KEY; e_a1 = 1;
            e_ev = `EV_VAULT_DISARM; e_arg0 = 3;
            cmp;
        end
    endtask

    // ---------------- Loot expectation helper ----------------
    task exp_loot;
        input [5:0] cx;
        input [4:0] cy;
        begin
            e_open = 1; e_ev = `EV_CHEST_LOOT;
            e_arg0 = {26'd0, cx};
            e_arg1 = {27'd0, cy};
        end
    endtask

    // ---------------- Normal chest scenarios at one coordinate ----------------
    task run_chest;
        input [5:0] cx;
        input [4:0] cy;
        begin
            // roll1 = 24, no mimic yet -> Mimic
            apply(cx, cy, 4'd0, 8'd100, 8'd0, 2'd0, 1'b0, 7'd24, 7'd0);
            e_mimic = 1; e_setm = 1; e_ev = `EV_MIMIC;
            cmp;

            // roll1 = 25 -> loot, roll2 = 0 -> key
            apply(cx, cy, 4'd0, 8'd100, 8'd0, 2'd0, 1'b0, 7'd25, 7'd0);
            exp_loot(cx, cy);
            e_en1 = 1; e_t1 = `ITEM_KEY; e_a1 = 1; e_flags = 4'b0001;
            cmp;

            // roll1 = 0 but mimic already met -> loot, roll2 = 34 -> key
            apply(cx, cy, 4'd0, 8'd100, 8'd0, 2'd0, 1'b1, 7'd0, 7'd34);
            exp_loot(cx, cy);
            e_en1 = 1; e_t1 = `ITEM_KEY; e_a1 = 1; e_flags = 4'b0001;
            cmp;

            // roll2 = 35 -> bread x2 + meat x1
            apply(cx, cy, 4'd0, 8'd100, 8'd0, 2'd0, 1'b1, 7'd24, 7'd35);
            exp_loot(cx, cy);
            e_en1 = 1; e_t1 = `ITEM_BREAD; e_a1 = 2;
            e_en2 = 1; e_t2 = `ITEM_MEAT;  e_a2 = 1; e_flags = 4'b0010;
            cmp;

            // roll2 = 64 -> still bread/meat
            apply(cx, cy, 4'd0, 8'd100, 8'd0, 2'd3, 1'b0, 7'd100, 7'd64);
            exp_loot(cx, cy);
            e_en1 = 1; e_t1 = `ITEM_BREAD; e_a1 = 2;
            e_en2 = 1; e_t2 = `ITEM_MEAT;  e_a2 = 1; e_flags = 4'b0010;
            cmp;

            // roll2 = 65 -> herb + vial
            apply(cx, cy, 4'd0, 8'd100, 8'd0, 2'd0, 1'b0, 7'd100, 7'd65);
            exp_loot(cx, cy);
            e_en1 = 1; e_t1 = `ITEM_HERB; e_a1 = 1;
            e_en2 = 1; e_t2 = `ITEM_VIAL; e_a2 = 1; e_flags = 4'b0100;
            cmp;

            // roll2 = 84 -> still herb + vial
            apply(cx, cy, 4'd0, 8'd100, 8'd0, 2'd0, 1'b0, 7'd100, 7'd84);
            exp_loot(cx, cy);
            e_en1 = 1; e_t1 = `ITEM_HERB; e_a1 = 1;
            e_en2 = 1; e_t2 = `ITEM_VIAL; e_a2 = 1; e_flags = 4'b0100;
            cmp;

            // roll2 = 85 -> poppy x2
            apply(cx, cy, 4'd0, 8'd100, 8'd0, 2'd0, 1'b0, 7'd100, 7'd85);
            exp_loot(cx, cy);
            e_en1 = 1; e_t1 = `ITEM_POPPY; e_a1 = 2; e_flags = 4'b1000;
            cmp;

            // roll2 = 127 -> poppy x2
            apply(cx, cy, 4'd0, 8'd100, 8'd0, 2'd3, 1'b1, 7'd127, 7'd127);
            exp_loot(cx, cy);
            e_en1 = 1; e_t1 = `ITEM_POPPY; e_a1 = 2; e_flags = 4'b1000;
            cmp;

            // keys = 3, roll2 < 35 -> chest opens but no key and no flag
            apply(cx, cy, 4'd0, 8'd100, 8'd0, 2'd3, 1'b0, 7'd50, 7'd34);
            exp_loot(cx, cy);
            cmp;

            // keys = 2, roll2 < 35 -> last key still granted
            apply(cx, cy, 4'd0, 8'd100, 8'd0, 2'd2, 1'b0, 7'd50, 7'd0);
            exp_loot(cx, cy);
            e_en1 = 1; e_t1 = `ITEM_KEY; e_a1 = 1; e_flags = 4'b0001;
            cmp;

            // keys = 3 does not affect other loot tiers
            apply(cx, cy, 4'd0, 8'd100, 8'd0, 2'd3, 1'b0, 7'd50, 7'd35);
            exp_loot(cx, cy);
            e_en1 = 1; e_t1 = `ITEM_BREAD; e_a1 = 2;
            e_en2 = 1; e_t2 = `ITEM_MEAT;  e_a2 = 1; e_flags = 4'b0010;
            cmp;

            // Mimic ignores hero / hp / totem state
            apply(cx, cy, 4'd1, 8'd1, 8'd0, 2'd3, 1'b0, 7'd0, 7'd90);
            e_mimic = 1; e_setm = 1; e_ev = `EV_MIMIC;
            cmp;
        end
    endtask

    // ---------------- Main ----------------
    initial begin
        fail_count  = 0;
        test_count  = 0;
        case_id     = 0;
        mimic_total = 0;
        sim_met     = 1'b0;
        sim_keys    = 2'd0;

        // Key Vault: all 3 coordinates
        run_vault(6'd6,  5'd11);
        run_vault(6'd12, 5'd17);
        run_vault(6'd26, 5'd17);

        // Normal chests, including tiles adjacent to / swapped from vault coords
        run_chest(6'd3,  5'd3);
        run_chest(6'd11, 5'd6);
        run_chest(6'd6,  5'd12);
        run_chest(6'd12, 5'd16);
        run_chest(6'd17, 5'd26);
        run_chest(6'd35, 5'd19);

        // Mimic appears only once: three consecutive low-roll chests
        sim_met = 1'b0;
        for (i = 0; i < 3; i = i + 1) begin
            apply(6'd4, 5'd4, 4'd0, 8'd100, 8'd0, 2'd0, sim_met, 7'd10, 7'd50);
            if (i == 0) begin
                e_mimic = 1; e_setm = 1; e_ev = `EV_MIMIC;
            end else begin
                exp_loot(6'd4, 5'd4);
                e_en1 = 1; e_t1 = `ITEM_BREAD; e_a1 = 2;
                e_en2 = 1; e_t2 = `ITEM_MEAT;  e_a2 = 1; e_flags = 4'b0010;
            end
            cmp;
            if (set_mimic_met) sim_met = 1'b1;
            if (start_mimic)   mimic_total = mimic_total + 1;
        end
        chk(mimic_total, 32'd1, "mimic_once");

        // Key cap: repeatedly open key-only chests, keys must stop at 3
        sim_keys = 2'd0;
        for (i = 0; i < 6; i = i + 1) begin
            apply(6'd5, 5'd5, 4'd0, 8'd100, 8'd0, sim_keys, 1'b1, 7'd50, 7'd10);
            chk(recv_en1, (sim_keys < 2'd3) ? 32'd1 : 32'd0, "chest_keycap");
            if (recv_en1 && (recv_type1 == `ITEM_KEY)) sim_keys = sim_keys + 2'd1;
        end
        chk(sim_keys, 32'd3, "chest_keys3");

        // Key cap across the three vaults + a 4th visit
        sim_keys = 2'd0;
        for (i = 0; i < 4; i = i + 1) begin
            case (i)
                0:       apply(6'd6,  5'd11, 4'd1, 8'd50, 8'd0, sim_keys, 1'b0, 7'd50, 7'd50);
                1:       apply(6'd12, 5'd17, 4'd1, 8'd50, 8'd0, sim_keys, 1'b0, 7'd50, 7'd50);
                2:       apply(6'd26, 5'd17, 4'd1, 8'd50, 8'd0, sim_keys, 1'b0, 7'd50, 7'd50);
                default: apply(6'd26, 5'd17, 4'd1, 8'd50, 8'd0, sim_keys, 1'b0, 7'd50, 7'd50);
            endcase
            chk(recv_en1, (sim_keys < 2'd3) ? 32'd1 : 32'd0, "vault_keycap");
            chk(event_arg0, (sim_keys < 2'd3) ? (sim_keys + 32'd1) : 32'd3, "vault_arg0");
            if (recv_en1 && (recv_type1 == `ITEM_KEY)) sim_keys = sim_keys + 2'd1;
        end
        chk(sim_keys, 32'd3, "vault_keys3");

        // Summary
        $display("tb_chest_unit SUMMARY: checks=%0d fail_count=%0d", test_count, fail_count);
        if (fail_count != 0) begin
            $fatal(1, "tb_chest_unit FAILED: %0d mismatches", fail_count);
        end else begin
            $display("tb_chest_unit: ALL TESTS PASSED");
        end
        $finish;
    end

endmodule