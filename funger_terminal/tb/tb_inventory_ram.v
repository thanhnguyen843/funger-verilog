// ============================================================================
// Testbench tu kiem tra: inventory_ram (Solo Explorer)
//   1. Cac kiem tra co dinh (directed) voi gia tri mong doi viet tay.
//   2. Mo hinh tham chieu (golden model) so sanh toan bo ngo ra moi chu ky.
//   3. Pha ngau nhien (xorshift32, khong dung $random) 20000 chu ky.
// Bien dich:
//   iverilog -Wall -g2012 -I funger_terminal/src -o funger_terminal/sim/tb_inv.out \
//            funger_terminal/tb/tb_inventory_ram.v funger_terminal/src/inventory_ram.v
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

module tb_inventory_ram;

    // ------------------------------------------------------------------
    // Tin hieu DUT
    // ------------------------------------------------------------------
    reg        clk;
    reg        rst_n;
    reg        load_en;
    reg  [3:0] load_hero_id;
    reg  [7:0] load_max_hp;
    reg        hp_we;
    reg  [7:0] hp_wdata;
    reg        item_consume_en;
    reg  [3:0] consume_item_type;
    reg        item_receive_en;
    reg  [3:0] receive_item_type;
    reg  [7:0] receive_amount;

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

    inventory_ram u_dut (
        .clk               (clk),
        .rst_n             (rst_n),
        .load_en           (load_en),
        .load_hero_id      (load_hero_id),
        .load_max_hp       (load_max_hp),
        .hp_we             (hp_we),
        .hp_wdata          (hp_wdata),
        .item_consume_en   (item_consume_en),
        .consume_item_type (consume_item_type),
        .item_receive_en   (item_receive_en),
        .receive_item_type (receive_item_type),
        .receive_amount    (receive_amount),
        .hero_id           (hero_id),
        .hero_hp           (hero_hp),
        .hero_max_hp       (hero_max_hp),
        .cnt_totem         (cnt_totem),
        .cnt_poppy         (cnt_poppy),
        .cnt_herb          (cnt_herb),
        .cnt_bread         (cnt_bread),
        .cnt_meat          (cnt_meat),
        .cnt_vial          (cnt_vial),
        .cnt_key           (cnt_key)
    );

    // ------------------------------------------------------------------
    // Dong ho va bo dem loi
    // ------------------------------------------------------------------
    integer fail_count;
    integer i;
    reg     check_en;

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // Trang thai DUT gop thanh 1 bus 70 bit
    wire [69:0] dut_state = {hero_id, hero_hp, hero_max_hp,
                             cnt_totem, cnt_poppy, cnt_herb,
                             cnt_bread, cnt_meat, cnt_vial, cnt_key};

    // ------------------------------------------------------------------
    // Mo hinh tham chieu (tinh bang so nguyen)
    // ------------------------------------------------------------------
    reg [3:0] m_hero;
    reg [7:0] m_hp;
    reg [7:0] m_max;
    reg [7:0] m_totem;
    reg [7:0] m_poppy;
    reg [7:0] m_herb;
    reg [7:0] m_bread;
    reg [7:0] m_meat;
    reg [7:0] m_vial;
    reg [1:0] m_key;

    wire [69:0] m_state = {m_hero, m_hp, m_max,
                           m_totem, m_poppy, m_herb,
                           m_bread, m_meat, m_vial, m_key};

    // cur + amt, tru 1 neu cons va tong > 0, kep vao [0, cap]
    function integer model_net;
        input integer cur;
        input integer amt;
        input integer cons;
        input integer cap;
        integer t;
        begin
            t = cur + amt;
            if ((cons != 0) && (t > 0))
                t = t - 1;
            if (t > cap)
                t = cap;
            model_net = t;
        end
    endfunction

    always @(posedge clk) begin
        if (!rst_n) begin
            m_hero  = 4'd0;
            m_hp    = 8'd0;
            m_max   = 8'd0;
            m_totem = 8'd0;
            m_poppy = 8'd0;
            m_herb  = 8'd0;
            m_bread = 8'd0;
            m_meat  = 8'd0;
            m_vial  = 8'd0;
            m_key   = 2'd0;
        end else if (load_en) begin
            m_hero  = load_hero_id;
            m_max   = load_max_hp;
            m_hp    = load_max_hp;
            m_totem = 8'd1;
            m_key   = 2'd0;
            if (load_hero_id == 4'd1) begin
                m_poppy = 8'd5; m_herb = 8'd3; m_bread = 8'd6; m_meat = 8'd4; m_vial = 8'd3;
            end else begin
                m_poppy = 8'd3; m_herb = 8'd2; m_bread = 8'd4; m_meat = 8'd2; m_vial = 8'd2;
            end
        end else begin
            if (hp_we) begin
                if (hp_wdata > m_max)
                    m_hp = m_max;
                else
                    m_hp = hp_wdata;
            end
            m_totem = model_net(m_totem, (item_receive_en && (receive_item_type == `ITEM_TOTEM)) ? receive_amount : 0,
                                item_consume_en && (consume_item_type == `ITEM_TOTEM), 255);
            m_poppy = model_net(m_poppy, (item_receive_en && (receive_item_type == `ITEM_POPPY)) ? receive_amount : 0,
                                item_consume_en && (consume_item_type == `ITEM_POPPY), 255);
            m_herb  = model_net(m_herb,  (item_receive_en && (receive_item_type == `ITEM_HERB))  ? receive_amount : 0,
                                item_consume_en && (consume_item_type == `ITEM_HERB),  255);
            m_bread = model_net(m_bread, (item_receive_en && (receive_item_type == `ITEM_BREAD)) ? receive_amount : 0,
                                item_consume_en && (consume_item_type == `ITEM_BREAD), 255);
            m_meat  = model_net(m_meat,  (item_receive_en && (receive_item_type == `ITEM_MEAT))  ? receive_amount : 0,
                                item_consume_en && (consume_item_type == `ITEM_MEAT),  255);
            m_vial  = model_net(m_vial,  (item_receive_en && (receive_item_type == `ITEM_VIAL))  ? receive_amount : 0,
                                item_consume_en && (consume_item_type == `ITEM_VIAL),  255);
            m_key   = model_net(m_key,   (item_receive_en && (receive_item_type == `ITEM_KEY))   ? receive_amount : 0,
                                item_consume_en && (consume_item_type == `ITEM_KEY),   3);
        end
    end

    // So sanh DUT voi mo hinh moi chu ky (tai negedge, khi ngo ra da on dinh)
    always @(negedge clk) begin
        if (check_en) begin
            if (dut_state == m_state) begin
            end else begin
                fail_count = fail_count + 1;
                if (fail_count <= 20)
                    $display("[FAIL] t=%0t dut=%h model=%h", $time, dut_state, m_state);
            end
        end
    end

    // ------------------------------------------------------------------
    // Bo sinh so gia ngau nhien xorshift32
    // ------------------------------------------------------------------
    reg [31:0] ra, rb, rc;

    function [31:0] xs32;
        input [31:0] x;
        reg   [31:0] y;
        begin
            y = x ^ (x << 13);
            y = y ^ (y >> 17);
            y = y ^ (y << 5);
            xs32 = y;
        end
    endfunction

    // Watchdog
    initial begin
        #100000000;
        $display("[FAIL] tb_inventory_ram: watchdog timeout");
        $fatal(1, "tb_inventory_ram timeout");
    end

    // ------------------------------------------------------------------
    // Kich ban chinh
    // ------------------------------------------------------------------
    initial begin
        fail_count        = 0;
        check_en          = 1'b0;
        ra = 32'h1BADB002; rb = 32'hC0FFEE11; rc = 32'h2545F491;

        rst_n             = 1'b0;
        load_en           = 1'b0;
        load_hero_id      = 4'd0;
        load_max_hp       = 8'd0;
        hp_we             = 1'b0;
        hp_wdata          = 8'd0;
        item_consume_en   = 1'b0;
        consume_item_type = 4'd0;
        item_receive_en   = 1'b0;
        receive_item_type = 4'd0;
        receive_amount    = 8'd0;

        // ---------------- Reset ----------------
        @(negedge clk);
        @(negedge clk);
        if (dut_state == 70'd0) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] reset: outputs are not all zero");
        end
        check_en = 1'b1;
        rst_n    = 1'b1;

        // ---------------- Load Cahara (hero_id = 1) ----------------
        load_en = 1'b1; load_hero_id = 4'd1; load_max_hp = 8'd120;
        @(negedge clk);
        load_en = 1'b0;
        if (dut_state == {4'd1, 8'd120, 8'd120, 8'd1, 8'd5, 8'd3, 8'd6, 8'd4, 8'd3, 2'd0}) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] load Cahara: %h", dut_state);
        end

        // ---------------- Load nhan vat khac (hero_id = 2) ----------------
        load_en = 1'b1; load_hero_id = 4'd2; load_max_hp = 8'd100;
        @(negedge clk);
        load_en = 1'b0;
        if (dut_state == {4'd2, 8'd100, 8'd100, 8'd1, 8'd3, 8'd2, 8'd4, 8'd2, 8'd2, 2'd0}) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] load hero 2: %h", dut_state);
        end

        // ---------------- Load hero_id = 8 (kho do mac dinh) ----------------
        load_en = 1'b1; load_hero_id = 4'd8; load_max_hp = 8'd90;
        @(negedge clk);
        load_en = 1'b0;
        if (dut_state == {4'd8, 8'd90, 8'd90, 8'd1, 8'd3, 8'd2, 8'd4, 8'd2, 8'd2, 2'd0}) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] load hero 8: %h", dut_state);
        end

        // ---------------- Ghi HP va kep tren max ----------------
        load_en = 1'b1; load_hero_id = 4'd2; load_max_hp = 8'd100;
        @(negedge clk);
        load_en = 1'b0;

        hp_we = 1'b1;
        hp_wdata = 8'd250;
        @(negedge clk);
        if (hero_hp == 8'd100 && hero_max_hp == 8'd100) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] hp clamp 250: hp=%0d max=%0d", hero_hp, hero_max_hp);
        end
        hp_wdata = 8'd40;
        @(negedge clk);
        if (hero_hp == 8'd40) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] hp write 40: hp=%0d", hero_hp);
        end
        hp_wdata = 8'd101;
        @(negedge clk);
        if (hero_hp == 8'd100) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] hp clamp 101: hp=%0d", hero_hp);
        end
        hp_wdata = 8'd99;
        @(negedge clk);
        if (hero_hp == 8'd99) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] hp write 99: hp=%0d", hero_hp);
        end
        hp_wdata = 8'd0;
        @(negedge clk);
        if (hero_hp == 8'd0) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] hp write 0: hp=%0d", hero_hp);
        end
        hp_we = 1'b0;
        hp_wdata = 8'd77;
        @(negedge clk);
        if (hero_hp == 8'd0) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] hp_we=0 must not write: hp=%0d", hero_hp);
        end

        // ---------------- Consume: tru 1, khong am ----------------
        load_en = 1'b1; load_hero_id = 4'd2; load_max_hp = 8'd100;
        @(negedge clk);
        load_en = 1'b0;

        item_consume_en = 1'b1;
        consume_item_type = `ITEM_POPPY; @(negedge clk);   // poppy 3 -> 2
        consume_item_type = `ITEM_TOTEM; @(negedge clk);   // totem 1 -> 0
        consume_item_type = `ITEM_TOTEM; @(negedge clk);   // totem giu 0
        consume_item_type = `ITEM_HERB;  @(negedge clk);   // herb 2 -> 1
        consume_item_type = `ITEM_HERB;  @(negedge clk);   // herb 1 -> 0
        consume_item_type = `ITEM_HERB;  @(negedge clk);   // herb giu 0
        consume_item_type = `ITEM_KEY;   @(negedge clk);   // key giu 0
        consume_item_type = `ITEM_BREAD; @(negedge clk);   // bread 4 -> 3
        consume_item_type = `ITEM_MEAT;  @(negedge clk);   // meat 2 -> 1
        consume_item_type = `ITEM_VIAL;  @(negedge clk);   // vial 2 -> 1
        consume_item_type = `ITEM_NONE;  @(negedge clk);   // khong doi
        consume_item_type = 4'd9;        @(negedge clk);   // loai khong hop le
        consume_item_type = 4'd15;       @(negedge clk);   // loai khong hop le
        item_consume_en = 1'b0;
        consume_item_type = `ITEM_POPPY; @(negedge clk);   // consume_en = 0: khong doi
        if (dut_state == {4'd2, 8'd100, 8'd100, 8'd0, 8'd2, 8'd0, 8'd3, 8'd1, 8'd1, 2'd0}) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] consume sequence: %h", dut_state);
        end

        // ---------------- Receive: cong va bao hoa ----------------
        item_receive_en = 1'b1;
        receive_item_type = `ITEM_POPPY; receive_amount = 8'd250; @(negedge clk);   // 2 + 250 = 252
        if (cnt_poppy == 8'd252) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] receive poppy 250: %0d", cnt_poppy);
        end
        receive_amount = 8'd10;  @(negedge clk);                                    // bao hoa 255
        receive_amount = 8'd255; @(negedge clk);                                    // van 255
        receive_item_type = `ITEM_HERB;  receive_amount = 8'd255; @(negedge clk);   // 0 + 255
        receive_item_type = `ITEM_TOTEM; receive_amount = 8'd7;   @(negedge clk);   // 0 + 7
        receive_item_type = `ITEM_BREAD; receive_amount = 8'd0;   @(negedge clk);   // giu 3
        receive_item_type = `ITEM_MEAT;  receive_amount = 8'd4;   @(negedge clk);   // 1 + 4
        receive_item_type = `ITEM_VIAL;  receive_amount = 8'd255; @(negedge clk);   // 1 + 255 -> 255
        receive_item_type = `ITEM_KEY;   receive_amount = 8'd1;   @(negedge clk);   // key 1
        if (cnt_key == 2'd1) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] receive key 1: %0d", cnt_key);
        end
        receive_amount = 8'd1;   @(negedge clk);                                    // key 2
        if (cnt_key == 2'd2) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] receive key to 2: %0d", cnt_key);
        end
        receive_amount = 8'd5;   @(negedge clk);                                    // key bao hoa 3
        receive_amount = 8'd255; @(negedge clk);                                    // key van 3
        receive_item_type = `ITEM_NONE;  receive_amount = 8'd9; @(negedge clk);     // khong doi
        receive_item_type = 4'd8;        @(negedge clk);                            // khong doi
        receive_item_type = 4'd15;       @(negedge clk);                            // khong doi
        item_receive_en = 1'b0;
        receive_item_type = `ITEM_POPPY; receive_amount = 8'd9; @(negedge clk);     // receive_en = 0
        if (dut_state == {4'd2, 8'd100, 8'd100, 8'd7, 8'd255, 8'd255, 8'd3, 8'd5, 8'd255, 2'd3}) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] receive sequence: %h", dut_state);
        end

        // ---------------- Hieu ung gop: consume + receive cung loai ----------------
        item_consume_en = 1'b1;
        item_receive_en = 1'b1;
        consume_item_type = `ITEM_POPPY; receive_item_type = `ITEM_POPPY; receive_amount = 8'd5; @(negedge clk); // 255
        consume_item_type = `ITEM_HERB;  receive_item_type = `ITEM_HERB;  receive_amount = 8'd1; @(negedge clk); // 255
        consume_item_type = `ITEM_BREAD; receive_item_type = `ITEM_BREAD; receive_amount = 8'd4; @(negedge clk); // 3+4-1 = 6
        consume_item_type = `ITEM_MEAT;  receive_item_type = `ITEM_MEAT;  receive_amount = 8'd0; @(negedge clk); // 5-1 = 4
        consume_item_type = `ITEM_KEY;   receive_item_type = `ITEM_KEY;   receive_amount = 8'd1; @(negedge clk); // 3
        consume_item_type = `ITEM_VIAL;  receive_item_type = `ITEM_VIAL;  receive_amount = 8'd255; @(negedge clk); // 255
        consume_item_type = `ITEM_TOTEM; receive_item_type = `ITEM_TOTEM; receive_amount = 8'd2; @(negedge clk); // 7+2-1 = 8
        // Khac loai trong cung chu ky: herb -1, poppy +1 (bao hoa)
        consume_item_type = `ITEM_HERB;  receive_item_type = `ITEM_POPPY; receive_amount = 8'd1; @(negedge clk); // herb 254
        // Ha meat ve 0 chi bang consume
        item_receive_en = 1'b0;
        consume_item_type = `ITEM_MEAT;
        @(negedge clk); @(negedge clk); @(negedge clk); @(negedge clk);                                          // meat 4 -> 0
        if (cnt_meat == 8'd0) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] meat drain: %0d", cnt_meat);
        end
        item_receive_en = 1'b1;
        receive_item_type = `ITEM_MEAT; receive_amount = 8'd0; @(negedge clk);                                   // 0 + 0 - 1 -> 0
        if (cnt_meat == 8'd0) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] net effect at zero: %0d", cnt_meat);
        end
        receive_amount = 8'd3; @(negedge clk);                                                                   // 0 + 3 - 1 = 2
        item_consume_en = 1'b0;
        item_receive_en = 1'b0;
        if (dut_state == {4'd2, 8'd100, 8'd100, 8'd8, 8'd255, 8'd254, 8'd6, 8'd2, 8'd255, 2'd3}) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] net effect sequence: %h", dut_state);
        end

        // ---------------- load_en co uu tien tuyet doi ----------------
        load_en = 1'b1; load_hero_id = 4'd1; load_max_hp = 8'd77;
        hp_we = 1'b1; hp_wdata = 8'd5;
        item_consume_en = 1'b1; consume_item_type = `ITEM_POPPY;
        item_receive_en = 1'b1; receive_item_type = `ITEM_POPPY; receive_amount = 8'd100;
        @(negedge clk);
        load_en = 1'b0; hp_we = 1'b0; item_consume_en = 1'b0; item_receive_en = 1'b0;
        if (dut_state == {4'd1, 8'd77, 8'd77, 8'd1, 8'd5, 8'd3, 8'd6, 8'd4, 8'd3, 2'd0}) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] load priority: %h", dut_state);
        end

        // ---------------- Chia khoa: bao hoa o 3 ----------------
        load_en = 1'b1; load_hero_id = 4'd2; load_max_hp = 8'd50;
        @(negedge clk);
        load_en = 1'b0;
        item_receive_en = 1'b1; receive_item_type = `ITEM_KEY; receive_amount = 8'd2;
        @(negedge clk);
        item_receive_en = 1'b0;
        if (cnt_key == 2'd2) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] key receive 2: %0d", cnt_key);
        end
        item_consume_en = 1'b1; consume_item_type = `ITEM_KEY;
        @(negedge clk);
        if (cnt_key == 2'd1) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] key consume to 1: %0d", cnt_key);
        end
        @(negedge clk);
        @(negedge clk);
        item_consume_en = 1'b0;
        if (cnt_key == 2'd0) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] key consume floor 0: %0d", cnt_key);
        end
        item_receive_en = 1'b1; receive_item_type = `ITEM_KEY; receive_amount = 8'd200;
        @(negedge clk);
        item_receive_en = 1'b0;
        if (cnt_key == 2'd3) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] key saturate at 3: %0d", cnt_key);
        end

        // ---------------- Reset dong bo (co uu tien hon load_en) ----------------
        rst_n = 1'b0;
        load_en = 1'b1; load_hero_id = 4'd1; load_max_hp = 8'd200;
        #1;
        if (hero_max_hp == 8'd50) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] reset must be synchronous: max=%0d", hero_max_hp);
        end
        @(negedge clk);
        load_en = 1'b0;
        rst_n = 1'b1;
        if (dut_state == 70'd0) begin
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] reset after posedge: %h", dut_state);
        end

        // ---------------- Pha ngau nhien ----------------
        for (i = 0; i < 20000; i = i + 1) begin
            ra = xs32(ra);
            rb = xs32(rb);
            rc = xs32(rc);
            rst_n             = !(ra[5:0] == 6'd0);
            load_en           = (ra[11:6] == 6'd0);
            load_hero_id      = ra[15:12];
            load_max_hp       = ra[23:16];
            hp_we             = ra[24];
            hp_wdata          = rb[7:0];
            item_consume_en   = (rb[9:8] != 2'd0);
            consume_item_type = rb[10] ? {1'b0, rb[13:11]} : rb[17:14];
            item_receive_en   = (rb[19:18] != 2'd0);
            receive_item_type = rb[20] ? consume_item_type : (rb[21] ? {1'b0, rb[24:22]} : rb[28:25]);
            receive_amount    = (rc[3:0] == 4'd0) ? rc[15:8] : {5'd0, rc[6:4]};
            @(negedge clk);
        end

        rst_n = 1'b1;
        load_en = 1'b0; hp_we = 1'b0; item_consume_en = 1'b0; item_receive_en = 1'b0;
        @(negedge clk);
        @(negedge clk);

        // ---------------- Ket qua ----------------
        if (fail_count != 0) begin
            $display("[FAIL] tb_inventory_ram: %0d mismatches", fail_count);
            $fatal(1, "tb_inventory_ram failed");
        end else begin
            $display("[PASS] tb_inventory_ram: all checks passed");
        end
        $finish;
    end

endmodule