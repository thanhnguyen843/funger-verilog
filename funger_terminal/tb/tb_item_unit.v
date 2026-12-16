// ============================================================================
// Testbench tu kiem tra: item_unit (mach to hop, 8 o tui do)
//   1. 50 ca co dinh (directed) voi gia tri mong doi tinh tay tu dac ta.
//   2. Quet vet can (exhaustive sweep) so sanh voi mo hinh so nguyen:
//      slot x hero_id x che do x trang thai so luong x key x (hp, max_hp) x (tox, max_tox).
// Bien dich:
//   iverilog -Wall -g2012 -I funger_terminal/src -o funger_terminal/sim/tb_item.out \
//            funger_terminal/tb/tb_item_unit.v funger_terminal/src/item_unit.v
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"
`include "solo_rtl_defs.vh"

`ifndef ITEM_HERB
`define ITEM_HERB   4'd2
`endif
`ifndef ITEM_VIAL
`define ITEM_VIAL   4'd6
`endif
`ifndef ITEM_TOTEM
`define ITEM_TOTEM  4'd7
`endif

module tb_item_unit;

    // ------------------------------------------------------------------
    // Tin hieu DUT
    // ------------------------------------------------------------------
    reg  [2:0] slot;
    reg  [3:0] hero_id;
    reg        is_hard_mode;
    reg  [7:0] hp;
    reg  [7:0] max_hp;
    reg  [7:0] tox;
    reg  [7:0] max_tox;
    reg  [7:0] cnt_totem;
    reg  [7:0] cnt_poppy;
    reg  [7:0] cnt_herb;
    reg  [7:0] cnt_bread;
    reg  [7:0] cnt_meat;
    reg  [7:0] cnt_vial;
    reg  [1:0] cnt_key;

    wire       consume_en;
    wire [3:0] consume_type;
    wire       turn_used;
    wire       hp_we;
    wire [7:0] new_hp;
    wire       tox_we;
    wire [7:0] new_tox;
    wire       mind_add_en;
    wire [7:0] mind_add_val;
    wire       hunger_sub_en;
    wire [7:0] hunger_sub_val;
    wire       clear_bleed;
    wire       clear_poison;
    wire       set_ale_3;
    wire       totem_restore;
    wire       close_pouch;
    wire [6:0] event_code;
    wire [7:0] event_arg0;
    wire [7:0] event_arg1;

    item_unit u_dut (
        .slot           (slot),
        .hero_id        (hero_id),
        .is_hard_mode   (is_hard_mode),
        .hp             (hp),
        .max_hp         (max_hp),
        .tox            (tox),
        .max_tox        (max_tox),
        .cnt_totem      (cnt_totem),
        .cnt_poppy      (cnt_poppy),
        .cnt_herb       (cnt_herb),
        .cnt_bread      (cnt_bread),
        .cnt_meat       (cnt_meat),
        .cnt_vial       (cnt_vial),
        .cnt_key        (cnt_key),
        .consume_en     (consume_en),
        .consume_type   (consume_type),
        .turn_used      (turn_used),
        .hp_we          (hp_we),
        .new_hp         (new_hp),
        .tox_we         (tox_we),
        .new_tox        (new_tox),
        .mind_add_en    (mind_add_en),
        .mind_add_val   (mind_add_val),
        .hunger_sub_en  (hunger_sub_en),
        .hunger_sub_val (hunger_sub_val),
        .clear_bleed    (clear_bleed),
        .clear_poison   (clear_poison),
        .set_ale_3      (set_ale_3),
        .totem_restore  (totem_restore),
        .close_pouch    (close_pouch),
        .event_code     (event_code),
        .event_arg0     (event_arg0),
        .event_arg1     (event_arg1)
    );

    // Gop ngo ra thanh 2 bus: loi (47 bit) va phu (23 bit)
    wire [46:0] core_bus = {consume_en, consume_type, turn_used, hp_we, new_hp,
                            tox_we, new_tox, event_code, event_arg0, event_arg1};
    wire [22:0] side_bus = {mind_add_en, mind_add_val, hunger_sub_en, hunger_sub_val,
                            clear_bleed, clear_poison, set_ale_3, totem_restore, close_pouch};

    // ------------------------------------------------------------------
    // Bien dieu khien
    // ------------------------------------------------------------------
    integer fail_count;
    integer k;
    integer s, hd, hm, cs, os, ky, pi, ti;
    integer sweep_count;
    reg     empty_sel;
    reg [7:0] sel_val;

    // Bang ca co dinh
    reg [42:0] stim [0:49];   // {slot, hero, hard, hp, max_hp, tox, max_tox, empty_sel, key}
    reg [46:0] expc [0:49];   // loi mong doi
    reg [22:0] exps [0:49];   // phu mong doi

    // Bang gia tri cho quet vet
    reg [7:0] hp_t   [0:7];
    reg [7:0] mhp_t  [0:7];
    reg [7:0] tox_t  [0:7];
    reg [7:0] mtox_t [0:7];

    // Gia tri mong doi cua mo hinh
    reg       e_ce;
    reg [3:0] e_ct;
    reg       e_tu;
    reg       e_hw;
    reg [7:0] e_nhp;
    reg       e_tw;
    reg [7:0] e_ntx;
    reg [6:0] e_ev;
    reg [7:0] e_a0;
    reg [7:0] e_a1;
    reg       e_me;
    reg [7:0] e_mv;
    reg       e_he;
    reg [7:0] e_hv;
    reg       e_cb;
    reg       e_cp;
    reg       e_al;
    reg       e_tr;
    reg       e_cl;

    integer selcnt;
    integer heal;
    integer tinc;
    integer tmp;

    // Watchdog
    initial begin
        #2000000000;
        $display("[FAIL] tb_item_unit: watchdog timeout");
        $fatal(1, "tb_item_unit timeout");
    end

    initial begin
        fail_count  = 0;
        sweep_count = 0;

        // ==============================================================
        // PHAN 1: CA CO DINH
        // Quy uoc stim: {slot,hero,hard,hp,max_hp,tox,max_tox,empty,key}
        // Quy uoc expc: {consume_en,consume_type,turn_used,hp_we,new_hp,tox_we,new_tox,event_code,arg0,arg1}
        // Quy uoc exps: {mind_en,mind_val,hunger_en,hunger_val,clear_bleed,clear_poison,set_ale_3,totem_restore,close_pouch}
        // ==============================================================

        // --- Slot 0: Totem ---
        stim[0]  = {3'd0, 4'd2, 1'b0, 8'd100, 8'd200, 8'd50,  8'd100, 1'b0, 2'd2};
        expc[0]  = {1'b1, `ITEM_TOTEM, 1'b1, 1'b1, 8'd200, 1'b1, 8'd0, `EV_ITEM_USED, 8'd0, 8'd0};
        exps[0]  = {1'b0, 8'd0, 1'b0, 8'd0, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0};

        stim[1]  = {3'd0, 4'd2, 1'b0, 8'd100, 8'd200, 8'd50,  8'd100, 1'b1, 2'd2};
        expc[1]  = {1'b0, `ITEM_NONE, 1'b0, 1'b0, 8'd0, 1'b0, 8'd0, `EV_ITEM_EMPTY, 8'd0, 8'd0};
        exps[1]  = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        // --- Slot 1: Poppy ---
        stim[2]  = {3'd1, 4'd1, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[2]  = {1'b1, `ITEM_POPPY, 1'b1, 1'b1, 8'd165, 1'b1, 8'd35, `EV_ITEM_USED, 8'd1, 8'd65};
        exps[2]  = {1'b0, 8'd0, 1'b0, 8'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[3]  = {3'd1, 4'd1, 1'b1, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[3]  = {1'b1, `ITEM_POPPY, 1'b1, 1'b1, 8'd137, 1'b1, 8'd35, `EV_ITEM_USED, 8'd1, 8'd37};
        exps[3]  = {1'b0, 8'd0, 1'b0, 8'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[4]  = {3'd1, 4'd2, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[4]  = {1'b1, `ITEM_POPPY, 1'b1, 1'b1, 8'd150, 1'b1, 8'd35, `EV_ITEM_USED, 8'd1, 8'd50};
        exps[4]  = {1'b0, 8'd0, 1'b0, 8'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[5]  = {3'd1, 4'd2, 1'b1, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[5]  = {1'b1, `ITEM_POPPY, 1'b1, 1'b1, 8'd130, 1'b1, 8'd35, `EV_ITEM_USED, 8'd1, 8'd30};
        exps[5]  = {1'b0, 8'd0, 1'b0, 8'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[6]  = {3'd1, 4'd4, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[6]  = {1'b1, `ITEM_POPPY, 1'b1, 1'b1, 8'd150, 1'b1, 8'd15, `EV_ITEM_USED, 8'd1, 8'd50};
        exps[6]  = {1'b0, 8'd0, 1'b0, 8'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[7]  = {3'd1, 4'd6, 1'b1, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[7]  = {1'b1, `ITEM_POPPY, 1'b1, 1'b1, 8'd130, 1'b1, 8'd0, `EV_ITEM_USED, 8'd1, 8'd30};
        exps[7]  = {1'b0, 8'd0, 1'b0, 8'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[8]  = {3'd1, 4'd8, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[8]  = {1'b1, `ITEM_POPPY, 1'b1, 1'b0, 8'd0, 1'b0, 8'd0, `EV_ITEM_REFUSED, 8'd1, 8'd0};
        exps[8]  = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[9]  = {3'd1, 4'd2, 1'b0, 8'd100, 8'd200, 8'd100, 8'd100, 1'b0, 2'd2};
        expc[9]  = {1'b1, `ITEM_POPPY, 1'b1, 1'b1, 8'd95, 1'b0, 8'd0, `EV_ITEM_OVERDOSE, 8'd1, 8'd0};
        exps[9]  = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[10] = {3'd1, 4'd1, 1'b0, 8'd5,   8'd200, 8'd100, 8'd100, 1'b0, 2'd2};
        expc[10] = {1'b1, `ITEM_POPPY, 1'b1, 1'b1, 8'd1, 1'b0, 8'd0, `EV_ITEM_OVERDOSE, 8'd1, 8'd0};
        exps[10] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[11] = {3'd1, 4'd2, 1'b0, 8'd200, 8'd200, 8'd150, 8'd100, 1'b0, 2'd2};
        expc[11] = {1'b1, `ITEM_POPPY, 1'b1, 1'b1, 8'd195, 1'b0, 8'd0, `EV_ITEM_OVERDOSE, 8'd1, 8'd0};
        exps[11] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[12] = {3'd1, 4'd8, 1'b0, 8'd100, 8'd200, 8'd100, 8'd100, 1'b0, 2'd2};
        expc[12] = {1'b1, `ITEM_POPPY, 1'b1, 1'b0, 8'd0, 1'b0, 8'd0, `EV_ITEM_REFUSED, 8'd1, 8'd0};
        exps[12] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[13] = {3'd1, 4'd1, 1'b0, 8'd190, 8'd200, 8'd90,  8'd100, 1'b0, 2'd2};
        expc[13] = {1'b1, `ITEM_POPPY, 1'b1, 1'b1, 8'd200, 1'b1, 8'd100, `EV_ITEM_USED, 8'd1, 8'd65};
        exps[13] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[14] = {3'd1, 4'd2, 1'b0, 8'd100, 8'd200, 8'd99,  8'd100, 1'b0, 2'd2};
        expc[14] = {1'b1, `ITEM_POPPY, 1'b1, 1'b1, 8'd150, 1'b1, 8'd100, `EV_ITEM_USED, 8'd1, 8'd50};
        exps[14] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[15] = {3'd1, 4'd2, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b1, 2'd2};
        expc[15] = {1'b0, `ITEM_NONE, 1'b0, 1'b0, 8'd0, 1'b0, 8'd0, `EV_ITEM_EMPTY, 8'd1, 8'd0};
        exps[15] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        // --- Slot 2: Herb ---
        stim[16] = {3'd2, 4'd1, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[16] = {1'b1, `ITEM_HERB, 1'b1, 1'b1, 8'd200, 1'b1, 8'd50, `EV_ITEM_USED, 8'd2, 8'd150};
        exps[16] = {1'b1, 8'd15, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[17] = {3'd2, 4'd1, 1'b1, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[17] = {1'b1, `ITEM_HERB, 1'b1, 1'b1, 8'd195, 1'b1, 8'd50, `EV_ITEM_USED, 8'd2, 8'd95};
        exps[17] = {1'b1, 8'd15, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[18] = {3'd2, 4'd3, 1'b0, 8'd50,  8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[18] = {1'b1, `ITEM_HERB, 1'b1, 1'b1, 8'd170, 1'b1, 8'd50, `EV_ITEM_USED, 8'd2, 8'd120};
        exps[18] = {1'b1, 8'd15, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[19] = {3'd2, 4'd3, 1'b1, 8'd50,  8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[19] = {1'b1, `ITEM_HERB, 1'b1, 1'b1, 8'd125, 1'b1, 8'd50, `EV_ITEM_USED, 8'd2, 8'd75};
        exps[19] = {1'b1, 8'd15, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[20] = {3'd2, 4'd4, 1'b0, 8'd50,  8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[20] = {1'b1, `ITEM_HERB, 1'b1, 1'b1, 8'd170, 1'b1, 8'd25, `EV_ITEM_USED, 8'd2, 8'd120};
        exps[20] = {1'b1, 8'd15, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[21] = {3'd2, 4'd6, 1'b0, 8'd50,  8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[21] = {1'b1, `ITEM_HERB, 1'b1, 1'b1, 8'd170, 1'b1, 8'd0, `EV_ITEM_USED, 8'd2, 8'd120};
        exps[21] = {1'b1, 8'd15, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[22] = {3'd2, 4'd8, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[22] = {1'b1, `ITEM_HERB, 1'b1, 1'b0, 8'd0, 1'b0, 8'd0, `EV_ITEM_REFUSED, 8'd2, 8'd0};
        exps[22] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[23] = {3'd2, 4'd3, 1'b0, 8'd100, 8'd200, 8'd100, 8'd100, 1'b0, 2'd2};
        expc[23] = {1'b1, `ITEM_HERB, 1'b1, 1'b1, 8'd95, 1'b0, 8'd0, `EV_ITEM_OVERDOSE, 8'd2, 8'd0};
        exps[23] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[24] = {3'd2, 4'd3, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b1, 2'd2};
        expc[24] = {1'b0, `ITEM_NONE, 1'b0, 1'b0, 8'd0, 1'b0, 8'd0, `EV_ITEM_EMPTY, 8'd2, 8'd0};
        exps[24] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        // --- Slot 3: Bread ---
        stim[25] = {3'd3, 4'd2, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[25] = {1'b1, `ITEM_BREAD, 1'b1, 1'b0, 8'd0, 1'b0, 8'd0, `EV_ITEM_USED, 8'd3, 8'd40};
        exps[25] = {1'b0, 8'd0, 1'b1, 8'd40, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[26] = {3'd3, 4'd1, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[26] = {1'b1, `ITEM_BREAD, 1'b1, 1'b0, 8'd0, 1'b0, 8'd0, `EV_ITEM_USED, 8'd3, 8'd50};
        exps[26] = {1'b0, 8'd0, 1'b1, 8'd50, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[27] = {3'd3, 4'd4, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[27] = {1'b1, `ITEM_BREAD, 1'b1, 1'b0, 8'd0, 1'b0, 8'd0, `EV_ITEM_USED, 8'd3, 8'd20};
        exps[27] = {1'b0, 8'd0, 1'b1, 8'd20, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[28] = {3'd3, 4'd8, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[28] = {1'b1, `ITEM_BREAD, 1'b1, 1'b0, 8'd0, 1'b0, 8'd0, `EV_ITEM_REFUSED, 8'd3, 8'd0};
        exps[28] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[29] = {3'd3, 4'd2, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b1, 2'd2};
        expc[29] = {1'b0, `ITEM_NONE, 1'b0, 1'b0, 8'd0, 1'b0, 8'd0, `EV_ITEM_EMPTY, 8'd3, 8'd0};
        exps[29] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        // --- Slot 4: Meat ---
        stim[30] = {3'd4, 4'd2, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[30] = {1'b1, `ITEM_MEAT, 1'b1, 1'b1, 8'd120, 1'b0, 8'd0, `EV_ITEM_USED, 8'd4, 8'd20};
        exps[30] = {1'b0, 8'd0, 1'b1, 8'd60, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[31] = {3'd4, 4'd4, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[31] = {1'b1, `ITEM_MEAT, 1'b1, 1'b1, 8'd140, 1'b0, 8'd0, `EV_ITEM_USED, 8'd4, 8'd40};
        exps[31] = {1'b0, 8'd0, 1'b1, 8'd60, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[32] = {3'd4, 4'd6, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[32] = {1'b1, `ITEM_MEAT, 1'b1, 1'b1, 8'd140, 1'b0, 8'd0, `EV_ITEM_USED, 8'd4, 8'd40};
        exps[32] = {1'b0, 8'd0, 1'b1, 8'd60, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[33] = {3'd4, 4'd2, 1'b0, 8'd195, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[33] = {1'b1, `ITEM_MEAT, 1'b1, 1'b1, 8'd200, 1'b0, 8'd0, `EV_ITEM_USED, 8'd4, 8'd20};
        exps[33] = {1'b0, 8'd0, 1'b1, 8'd60, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[34] = {3'd4, 4'd8, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[34] = {1'b1, `ITEM_MEAT, 1'b1, 1'b0, 8'd0, 1'b0, 8'd0, `EV_ITEM_REFUSED, 8'd4, 8'd0};
        exps[34] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[35] = {3'd4, 4'd2, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b1, 2'd2};
        expc[35] = {1'b0, `ITEM_NONE, 1'b0, 1'b0, 8'd0, 1'b0, 8'd0, `EV_ITEM_EMPTY, 8'd4, 8'd0};
        exps[35] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        // --- Slot 5: Vial ---
        stim[36] = {3'd5, 4'd2, 1'b0, 8'd100, 8'd200, 8'd60,  8'd100, 1'b0, 2'd2};
        expc[36] = {1'b1, `ITEM_VIAL, 1'b1, 1'b0, 8'd0, 1'b1, 8'd35, `EV_ITEM_USED, 8'd5, 8'd0};
        exps[36] = {1'b1, 8'd35, 1'b0, 8'd0, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0};

        stim[37] = {3'd5, 4'd2, 1'b0, 8'd100, 8'd200, 8'd25,  8'd100, 1'b0, 2'd2};
        expc[37] = {1'b1, `ITEM_VIAL, 1'b1, 1'b0, 8'd0, 1'b1, 8'd0, `EV_ITEM_USED, 8'd5, 8'd0};
        exps[37] = {1'b1, 8'd35, 1'b0, 8'd0, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0};

        stim[38] = {3'd5, 4'd2, 1'b0, 8'd100, 8'd200, 8'd26,  8'd100, 1'b0, 2'd2};
        expc[38] = {1'b1, `ITEM_VIAL, 1'b1, 1'b0, 8'd0, 1'b1, 8'd1, `EV_ITEM_USED, 8'd5, 8'd0};
        exps[38] = {1'b1, 8'd35, 1'b0, 8'd0, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0};

        stim[39] = {3'd5, 4'd2, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[39] = {1'b1, `ITEM_VIAL, 1'b1, 1'b0, 8'd0, 1'b1, 8'd0, `EV_ITEM_USED, 8'd5, 8'd0};
        exps[39] = {1'b1, 8'd35, 1'b0, 8'd0, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0};

        stim[40] = {3'd5, 4'd8, 1'b0, 8'd100, 8'd200, 8'd60,  8'd100, 1'b0, 2'd2};
        expc[40] = {1'b1, `ITEM_VIAL, 1'b1, 1'b1, 8'd115, 1'b1, 8'd35, `EV_ITEM_USED, 8'd5, 8'd0};
        exps[40] = {1'b1, 8'd35, 1'b0, 8'd0, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0};

        stim[41] = {3'd5, 4'd8, 1'b0, 8'd195, 8'd200, 8'd60,  8'd100, 1'b0, 2'd2};
        expc[41] = {1'b1, `ITEM_VIAL, 1'b1, 1'b1, 8'd200, 1'b1, 8'd35, `EV_ITEM_USED, 8'd5, 8'd0};
        exps[41] = {1'b1, 8'd35, 1'b0, 8'd0, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0};

        stim[42] = {3'd5, 4'd5, 1'b0, 8'd100, 8'd200, 8'd60,  8'd100, 1'b0, 2'd2};
        expc[42] = {1'b1, `ITEM_VIAL, 1'b1, 1'b0, 8'd0, 1'b1, 8'd35, `EV_ITEM_USED, 8'd5, 8'd0};
        exps[42] = {1'b1, 8'd35, 1'b0, 8'd0, 1'b1, 1'b1, 1'b1, 1'b0, 1'b0};

        stim[43] = {3'd5, 4'd2, 1'b0, 8'd100, 8'd200, 8'd60,  8'd100, 1'b1, 2'd2};
        expc[43] = {1'b0, `ITEM_NONE, 1'b0, 1'b0, 8'd0, 1'b0, 8'd0, `EV_ITEM_EMPTY, 8'd5, 8'd0};
        exps[43] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        // --- Slot 6: Key ---
        stim[44] = {3'd6, 4'd2, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[44] = {1'b0, `ITEM_NONE, 1'b0, 1'b0, 8'd0, 1'b0, 8'd0, `EV_KEY_INFO, 8'd2, 8'd0};
        exps[44] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[45] = {3'd6, 4'd2, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd0};
        expc[45] = {1'b0, `ITEM_NONE, 1'b0, 1'b0, 8'd0, 1'b0, 8'd0, `EV_KEY_INFO, 8'd0, 8'd0};
        exps[45] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        stim[46] = {3'd6, 4'd2, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b1, 2'd3};
        expc[46] = {1'b0, `ITEM_NONE, 1'b0, 1'b0, 8'd0, 1'b0, 8'd0, `EV_KEY_INFO, 8'd3, 8'd0};
        exps[46] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0};

        // --- Slot 7: Close ---
        stim[47] = {3'd7, 4'd2, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b0, 2'd2};
        expc[47] = {1'b0, `ITEM_NONE, 1'b0, 1'b0, 8'd0, 1'b0, 8'd0, `EV_NONE, 8'd0, 8'd0};
        exps[47] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b1};

        stim[48] = {3'd7, 4'd2, 1'b0, 8'd100, 8'd200, 8'd0,   8'd100, 1'b1, 2'd2};
        expc[48] = {1'b0, `ITEM_NONE, 1'b0, 1'b0, 8'd0, 1'b0, 8'd0, `EV_NONE, 8'd0, 8'd0};
        exps[48] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b1};

        // --- Totem voi hero 8 (khong bi tu choi) ---
        stim[49] = {3'd0, 4'd8, 1'b0, 8'd100, 8'd200, 8'd50,  8'd100, 1'b0, 2'd2};
        expc[49] = {1'b1, `ITEM_TOTEM, 1'b1, 1'b1, 8'd200, 1'b1, 8'd0, `EV_ITEM_USED, 8'd0, 8'd0};
        exps[49] = {1'b0, 8'd0, 1'b0, 8'd0, 1'b1, 1'b1, 1'b0, 1'b1, 1'b0};

        for (k = 0; k < 50; k = k + 1) begin
            {slot, hero_id, is_hard_mode, hp, max_hp, tox, max_tox, empty_sel, cnt_key} = stim[k];
            cnt_totem = 8'd3;
            cnt_poppy = 8'd3;
            cnt_herb  = 8'd3;
            cnt_bread = 8'd3;
            cnt_meat  = 8'd3;
            cnt_vial  = 8'd3;
            if (empty_sel) begin
                case (slot)
                    3'd0:    cnt_totem = 8'd0;
                    3'd1:    cnt_poppy = 8'd0;
                    3'd2:    cnt_herb  = 8'd0;
                    3'd3:    cnt_bread = 8'd0;
                    3'd4:    cnt_meat  = 8'd0;
                    3'd5:    cnt_vial  = 8'd0;
                    default: begin
                    end
                endcase
            end
            #1;
            if ({core_bus, side_bus} == {expc[k], exps[k]}) begin
            end else begin
                fail_count = fail_count + 1;
                $display("[FAIL] directed case %0d: core=%h exp=%h side=%h exp=%h",
                         k, core_bus, expc[k], side_bus, exps[k]);
            end
        end

        // ==============================================================
        // PHAN 2: QUET VET CAN SO VOI MO HINH SO NGUYEN
        // ==============================================================
        hp_t[0] = 8'd0;   mhp_t[0] = 8'd100;
        hp_t[1] = 8'd1;   mhp_t[1] = 8'd200;
        hp_t[2] = 8'd5;   mhp_t[2] = 8'd50;
        hp_t[3] = 8'd6;   mhp_t[3] = 8'd50;
        hp_t[4] = 8'd100; mhp_t[4] = 8'd200;
        hp_t[5] = 8'd190; mhp_t[5] = 8'd200;
        hp_t[6] = 8'd255; mhp_t[6] = 8'd255;
        hp_t[7] = 8'd250; mhp_t[7] = 8'd255;

        tox_t[0] = 8'd0;   mtox_t[0] = 8'd100;
        tox_t[1] = 8'd24;  mtox_t[1] = 8'd100;
        tox_t[2] = 8'd25;  mtox_t[2] = 8'd100;
        tox_t[3] = 8'd26;  mtox_t[3] = 8'd100;
        tox_t[4] = 8'd99;  mtox_t[4] = 8'd100;
        tox_t[5] = 8'd100; mtox_t[5] = 8'd100;
        tox_t[6] = 8'd101; mtox_t[6] = 8'd100;
        tox_t[7] = 8'd255; mtox_t[7] = 8'd255;

        for (s = 0; s < 8; s = s + 1)
        for (hd = 0; hd < 16; hd = hd + 1)
        for (hm = 0; hm < 2; hm = hm + 1)
        for (cs = 0; cs < 3; cs = cs + 1)
        for (os = 0; os < 2; os = os + 1)
        for (ky = 0; ky < 4; ky = ky + 1)
        for (pi = 0; pi < 8; pi = pi + 1)
        for (ti = 0; ti < 8; ti = ti + 1) begin
            // Chi quet cnt_key day du o slot 6, cac slot khac chi lay ky = 0 va 3
            if ((s == 6) || (ky == 0) || (ky == 3)) begin
                slot         = s;
                hero_id      = hd;
                is_hard_mode = hm;
                hp           = hp_t[pi];
                max_hp       = mhp_t[pi];
                tox          = tox_t[ti];
                max_tox      = mtox_t[ti];
                cnt_key      = ky;

                // O dang chon: 0, 1 hoac 255. Cac o con lai: 0 hoac 7
                sel_val   = (cs == 0) ? 8'd0 : ((cs == 1) ? 8'd1 : 8'd255);
                cnt_totem = os ? 8'd7 : 8'd0;
                cnt_poppy = os ? 8'd7 : 8'd0;
                cnt_herb  = os ? 8'd7 : 8'd0;
                cnt_bread = os ? 8'd7 : 8'd0;
                cnt_meat  = os ? 8'd7 : 8'd0;
                cnt_vial  = os ? 8'd7 : 8'd0;
                case (s)
                    0:       cnt_totem = sel_val;
                    1:       cnt_poppy = sel_val;
                    2:       cnt_herb  = sel_val;
                    3:       cnt_bread = sel_val;
                    4:       cnt_meat  = sel_val;
                    5:       cnt_vial  = sel_val;
                    default: begin
                    end
                endcase
                #1;

                // ---------- Mo hinh tham chieu ----------
                e_ce = 1'b0;  e_ct = `ITEM_NONE; e_tu = 1'b0;
                e_hw = 1'b0;  e_nhp = 8'd0;
                e_tw = 1'b0;  e_ntx = 8'd0;
                e_me = 1'b0;  e_mv = 8'd0;
                e_he = 1'b0;  e_hv = 8'd0;
                e_cb = 1'b0;  e_cp = 1'b0;  e_al = 1'b0;  e_tr = 1'b0;  e_cl = 1'b0;
                e_ev = `EV_NONE;  e_a0 = 8'd0;  e_a1 = 8'd0;

                case (s)
                    0: selcnt = cnt_totem;
                    1: selcnt = cnt_poppy;
                    2: selcnt = cnt_herb;
                    3: selcnt = cnt_bread;
                    4: selcnt = cnt_meat;
                    5: selcnt = cnt_vial;
                    default: selcnt = 1;
                endcase

                if ((s <= 5) && (selcnt == 0)) begin
                    e_ev = `EV_ITEM_EMPTY;
                    e_a0 = s;
                end else begin
                    case (s)
                        0: begin
                            e_ce = 1'b1; e_ct = `ITEM_TOTEM; e_tu = 1'b1;
                            e_hw = 1'b1; e_nhp = max_hp;
                            e_tw = 1'b1; e_ntx = 8'd0;
                            e_cb = 1'b1; e_cp = 1'b1; e_tr = 1'b1;
                            e_ev = `EV_ITEM_USED; e_a0 = 8'd0;
                        end

                        1: begin
                            e_ce = 1'b1; e_ct = `ITEM_POPPY; e_tu = 1'b1;
                            e_a0 = 8'd1;
                            if (hd == 8) begin
                                e_ev = `EV_ITEM_REFUSED;
                            end else if (tox >= max_tox) begin
                                e_hw = 1'b1;
                                if (hp > 5) e_nhp = hp - 5; else e_nhp = 8'd1;
                                e_ev = `EV_ITEM_OVERDOSE;
                            end else begin
                                if (hd == 1) heal = hm ? 37 : 65; else heal = hm ? 30 : 50;
                                if (hd == 6) tinc = 0; else if (hd == 4) tinc = 15; else tinc = 35;
                                tmp = hp + heal;
                                e_hw = 1'b1;
                                if (tmp > max_hp) e_nhp = max_hp; else e_nhp = tmp;
                                tmp = tox + tinc;
                                e_tw = 1'b1;
                                if (tmp > max_tox) e_ntx = max_tox; else e_ntx = tmp;
                                e_cb = 1'b1;
                                e_ev = `EV_ITEM_USED;
                                e_a1 = heal;
                            end
                        end

                        2: begin
                            e_ce = 1'b1; e_ct = `ITEM_HERB; e_tu = 1'b1;
                            e_a0 = 8'd2;
                            if (hd == 8) begin
                                e_ev = `EV_ITEM_REFUSED;
                            end else if (tox >= max_tox) begin
                                e_hw = 1'b1;
                                if (hp > 5) e_nhp = hp - 5; else e_nhp = 8'd1;
                                e_ev = `EV_ITEM_OVERDOSE;
                            end else begin
                                if (hd == 1) heal = hm ? 95 : 150; else heal = hm ? 75 : 120;
                                if (hd == 6) tinc = 0; else if (hd == 4) tinc = 25; else tinc = 50;
                                tmp = hp + heal;
                                e_hw = 1'b1;
                                if (tmp > max_hp) e_nhp = max_hp; else e_nhp = tmp;
                                tmp = tox + tinc;
                                e_tw = 1'b1;
                                if (tmp > max_tox) e_ntx = max_tox; else e_ntx = tmp;
                                e_me = 1'b1; e_mv = 8'd15;
                                e_ev = `EV_ITEM_USED;
                                e_a1 = heal;
                            end
                        end

                        3: begin
                            e_ce = 1'b1; e_ct = `ITEM_BREAD; e_tu = 1'b1;
                            e_a0 = 8'd3;
                            if (hd == 8) begin
                                e_ev = `EV_ITEM_REFUSED;
                            end else begin
                                if (hd == 4) tmp = 20; else if (hd == 1) tmp = 50; else tmp = 40;
                                e_he = 1'b1; e_hv = tmp;
                                e_ev = `EV_ITEM_USED;
                                e_a1 = tmp;
                            end
                        end

                        4: begin
                            e_ce = 1'b1; e_ct = `ITEM_MEAT; e_tu = 1'b1;
                            e_a0 = 8'd4;
                            if (hd == 8) begin
                                e_ev = `EV_ITEM_REFUSED;
                            end else begin
                                if ((hd == 4) || (hd == 6)) heal = 40; else heal = 20;
                                tmp = hp + heal;
                                e_hw = 1'b1;
                                if (tmp > max_hp) e_nhp = max_hp; else e_nhp = tmp;
                                e_he = 1'b1; e_hv = 8'd60;
                                e_ev = `EV_ITEM_USED;
                                e_a1 = heal;
                            end
                        end

                        5: begin
                            e_ce = 1'b1; e_ct = `ITEM_VIAL; e_tu = 1'b1;
                            e_me = 1'b1; e_mv = 8'd35;
                            e_tw = 1'b1;
                            if (tox > 25) e_ntx = tox - 25; else e_ntx = 8'd0;
                            e_cb = 1'b1; e_cp = 1'b1;
                            e_ev = `EV_ITEM_USED; e_a0 = 8'd5;
                            if (hd == 8) begin
                                tmp = hp + 15;
                                e_hw = 1'b1;
                                if (tmp > max_hp) e_nhp = max_hp; else e_nhp = tmp;
                            end
                            if (hd == 5) e_al = 1'b1;
                        end

                        6: begin
                            e_ev = `EV_KEY_INFO;
                            e_a0 = {6'd0, cnt_key};
                        end

                        default: begin
                            e_cl = 1'b1;
                        end
                    endcase
                end

                sweep_count = sweep_count + 1;
                if ({core_bus, side_bus} == {e_ce, e_ct, e_tu, e_hw, e_nhp, e_tw, e_ntx, e_ev, e_a0, e_a1,
                                             e_me, e_mv, e_he, e_hv, e_cb, e_cp, e_al, e_tr, e_cl}) begin
                end else begin
                    fail_count = fail_count + 1;
                    if (fail_count <= 20)
                        $display("[FAIL] sweep slot=%0d hero=%0d hard=%0d hp=%0d/%0d tox=%0d/%0d key=%0d sel=%0d: core=%h side=%h",
                                 s, hd, hm, hp, max_hp, tox, max_tox, ky, selcnt, core_bus, side_bus);
                end
            end
        end

        // ---------------- Ket qua ----------------
        if (fail_count != 0) begin
            $display("[FAIL] tb_item_unit: %0d mismatches", fail_count);
            $fatal(1, "tb_item_unit failed");
        end else begin
            $display("[PASS] tb_item_unit: 50 directed cases and %0d sweep cases passed", sweep_count);
        end
        $finish;
    end

endmodule