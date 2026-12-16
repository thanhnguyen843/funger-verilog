// ============================================================================
// Module: sprite_router.v
// Pure Combinational Synthesizable Sprite Router connecting:
//   1. 8 Standalone Fear & Hunger Player Character ROMs (TrueColor 24-bit)
//   2. 20 Monochrome Retro Monsters from monster.v
//   3. 16 Classic Fantasy Creatures from fantasy_creatures.v (including Mimic)
// ============================================================================

`timescale 1ns / 1ps

module sprite_router (
    // Fear & Hunger Player Character lookup ports
    input  wire [3:0]  hero_id,
    input  wire [5:0]  hero_row_t,
    input  wire [5:0]  hero_row_b,
    input  wire [5:0]  hero_col,
    input  wire        hero_flip_h,
    output reg  [5:0]  hero_w,
    output reg  [5:0]  hero_h,
    output reg         hero_trans_t,
    output reg  [23:0] hero_rgb_t,
    output reg         hero_trans_b,
    output reg  [23:0] hero_rgb_b,

    // Monster / Fantasy Creature lookup ports
    input  wire [5:0]  mon_id,
    input  wire [5:0]  mon_row_t,
    input  wire [5:0]  mon_row_b,
    input  wire [5:0]  mon_col,
    output reg  [5:0]  mon_w,
    output reg  [5:0]  mon_h,
    output reg         mon_trans_t,
    output reg  [23:0] mon_rgb_t,
    output reg         mon_trans_b,
    output reg  [23:0] mon_rgb_b
);

    // --- Fear & Hunger 8 Character Instances (Top and Bottom scanlines) ---
    wire [7:0] cr_cah_t, cg_cah_t, cb_cah_t, cr_cah_b, cg_cah_b, cb_cah_b;
    wire t_cahara_t, t_cahara_b;
    funger_cahara_rom u_cahara_t (.flip_h(hero_flip_h), .row(hero_row_t), .col(hero_col), .pixel_val(), .is_transparent(t_cahara_t), .r(cr_cah_t), .g(cg_cah_t), .b(cb_cah_t));
    funger_cahara_rom u_cahara_b (.flip_h(hero_flip_h), .row(hero_row_b), .col(hero_col), .pixel_val(), .is_transparent(t_cahara_b), .r(cr_cah_b), .g(cg_cah_b), .b(cb_cah_b));

    wire [7:0] cr_dar_t, cg_dar_t, cb_dar_t, cr_dar_b, cg_dar_b, cb_dar_b;
    wire t_darce_t, t_darce_b;
    funger_darce_rom u_darce_t (.flip_h(hero_flip_h), .row(hero_row_t), .col(hero_col), .pixel_val(), .is_transparent(t_darce_t), .r(cr_dar_t), .g(cg_dar_t), .b(cb_dar_t));
    funger_darce_rom u_darce_b (.flip_h(hero_flip_h), .row(hero_row_b), .col(hero_col), .pixel_val(), .is_transparent(t_darce_b), .r(cr_dar_b), .g(cg_dar_b), .b(cb_dar_b));

    wire [7:0] cr_enk_t, cg_enk_t, cb_enk_t, cr_enk_b, cg_enk_b, cb_enk_b;
    wire t_enki_t, t_enki_b;
    funger_enki_rom u_enki_t (.flip_h(hero_flip_h), .row(hero_row_t), .col(hero_col), .pixel_val(), .is_transparent(t_enki_t), .r(cr_enk_t), .g(cg_enk_t), .b(cb_enk_t));
    funger_enki_rom u_enki_b (.flip_h(hero_flip_h), .row(hero_row_b), .col(hero_col), .pixel_val(), .is_transparent(t_enki_b), .r(cr_enk_b), .g(cg_enk_b), .b(cb_enk_b));

    wire [7:0] cr_rag_t, cg_rag_t, cb_rag_t, cr_rag_b, cg_rag_b, cb_rag_b;
    wire t_ragn_t, t_ragn_b;
    funger_ragnvaldr_rom u_ragn_t (.flip_h(hero_flip_h), .row(hero_row_t), .col(hero_col), .pixel_val(), .is_transparent(t_ragn_t), .r(cr_rag_t), .g(cg_rag_t), .b(cb_rag_t));
    funger_ragnvaldr_rom u_ragn_b (.flip_h(hero_flip_h), .row(hero_row_b), .col(hero_col), .pixel_val(), .is_transparent(t_ragn_b), .r(cr_rag_b), .g(cg_rag_b), .b(cb_rag_b));

    wire [7:0] cr_leg_t, cg_leg_t, cb_leg_t, cr_leg_b, cg_leg_b, cb_leg_b;
    wire t_leg_t, t_leg_b;
    funger_legarde_rom u_leg_t (.flip_h(hero_flip_h), .row(hero_row_t), .col(hero_col), .pixel_val(), .is_transparent(t_leg_t), .r(cr_leg_t), .g(cg_leg_t), .b(cb_leg_t));
    funger_legarde_rom u_leg_b (.flip_h(hero_flip_h), .row(hero_row_b), .col(hero_col), .pixel_val(), .is_transparent(t_leg_b), .r(cr_leg_b), .g(cg_leg_b), .b(cb_leg_b));

    wire [7:0] cr_moo_t, cg_moo_t, cb_moo_t, cr_moo_b, cg_moo_b, cb_moo_b;
    wire t_moon_t, t_moon_b;
    funger_moonless_rom u_moon_t (.flip_h(hero_flip_h), .row(hero_row_t), .col(hero_col), .pixel_val(), .is_transparent(t_moon_t), .r(cr_moo_t), .g(cg_moo_t), .b(cb_moo_t));
    funger_moonless_rom u_moon_b (.flip_h(hero_flip_h), .row(hero_row_b), .col(hero_col), .pixel_val(), .is_transparent(t_moon_b), .r(cr_moo_b), .g(cg_moo_b), .b(cb_moo_b));

    wire [7:0] cr_gir_t, cg_gir_t, cb_gir_t, cr_gir_b, cg_gir_b, cb_gir_b;
    wire t_girl_t, t_girl_b;
    funger_thegirl_rom u_girl_t (.flip_h(hero_flip_h), .row(hero_row_t), .col(hero_col), .pixel_val(), .is_transparent(t_girl_t), .r(cr_gir_t), .g(cg_gir_t), .b(cb_gir_t));
    funger_thegirl_rom u_girl_b (.flip_h(hero_flip_h), .row(hero_row_b), .col(hero_col), .pixel_val(), .is_transparent(t_girl_b), .r(cr_gir_b), .g(cg_gir_b), .b(cb_gir_b));

    wire [7:0] cr_nas_t, cg_nas_t, cb_nas_t, cr_nas_b, cg_nas_b, cb_nas_b;
    wire t_nash_t, t_nash_b;
    funger_nashrah_rom u_nash_t (.flip_h(hero_flip_h), .row(hero_row_t), .col(hero_col), .pixel_val(), .is_transparent(t_nash_t), .r(cr_nas_t), .g(cg_nas_t), .b(cb_nas_t));
    funger_nashrah_rom u_nash_b (.flip_h(hero_flip_h), .row(hero_row_b), .col(hero_col), .pixel_val(), .is_transparent(t_nash_b), .r(cr_nas_b), .g(cg_nas_b), .b(cb_nas_b));

    // --- Monster Instances (monster.v, IDs 1..20 -> index 0..19) ---
    wire [4:0] m_id_m = (mon_id >= 6'd1 && mon_id <= 6'd20) ? (mon_id[4:0] - 5'd1) : 5'd0;
    wire m_pv_t, m_pv_b, m_trans_t, m_trans_b;
    wire [4:0] mw_t, mh_t, mw_b, mh_b;
    wire [7:0] mr_rt, mg_gt, mb_bt, mr_rb, mg_gb, mb_bb;
    monster u_mon_t (.monster_id(m_id_m), .row(mon_row_t[4:0]), .col(mon_col[4:0]), .pixel_val(m_pv_t), .is_transparent(m_trans_t), .width(mw_t), .height(mh_t), .r(mr_rt), .g(mg_gt), .b(mb_bt));
    monster u_mon_b (.monster_id(m_id_m), .row(mon_row_b[4:0]), .col(mon_col[4:0]), .pixel_val(m_pv_b), .is_transparent(m_trans_b), .width(mw_b), .height(mh_b), .r(mr_rb), .g(mg_gb), .b(mb_bb));

    // --- Fantasy Creatures Instances (fantasy_creatures.v, IDs 21..36 -> index 0..15) ---
    wire [5:0] fc_id_full = (mon_id >= 6'd21) ? (mon_id - 6'd21) : 6'd0;
    wire [3:0] fc_id      = fc_id_full[3:0];
    wire fc_pv_t, fc_pv_b, fc_trans_t, fc_trans_b;
    wire [7:0] fcr_rt, fcg_gt, fcb_bt, fcr_rb, fcg_gb, fcb_bb;
    fantasy_creatures u_fc_t (.creature_id(fc_id), .row(mon_row_t[3:0]), .col(mon_col[3:0]), .pixel_val(fc_pv_t), .is_transparent(fc_trans_t), .r(fcr_rt), .g(fcg_gt), .b(fcb_bt));
    fantasy_creatures u_fc_b (.creature_id(fc_id), .row(mon_row_b[3:0]), .col(mon_col[3:0]), .pixel_val(fc_pv_b), .is_transparent(fc_trans_b), .r(fcr_rb), .g(fcg_gb), .b(fcb_bb));

    // --- Combinational Hero Dimensions & Pixel Mux ---
    always @(*) begin
        case (hero_id)
            4'd1: begin
                hero_w = 6'd26; hero_h = 6'd24;
                hero_trans_t = t_cahara_t; hero_rgb_t = {cr_cah_t, cg_cah_t, cb_cah_t};
                hero_trans_b = t_cahara_b; hero_rgb_b = {cr_cah_b, cg_cah_b, cb_cah_b};
            end
            4'd2: begin
                hero_w = 6'd24; hero_h = 6'd24;
                hero_trans_t = t_darce_t;  hero_rgb_t = {cr_dar_t, cg_dar_t, cb_dar_t};
                hero_trans_b = t_darce_b;  hero_rgb_b = {cr_dar_b, cg_dar_b, cb_dar_b};
            end
            4'd3: begin
                hero_w = 6'd14; hero_h = 6'd24;
                hero_trans_t = t_enki_t;   hero_rgb_t = {cr_enk_t, cg_enk_t, cb_enk_t};
                hero_trans_b = t_enki_b;   hero_rgb_b = {cr_enk_b, cg_enk_b, cb_enk_b};
            end
            4'd4: begin
                hero_w = 6'd22; hero_h = 6'd28;
                hero_trans_t = t_ragn_t;   hero_rgb_t = {cr_rag_t, cg_rag_t, cb_rag_t};
                hero_trans_b = t_ragn_b;   hero_rgb_b = {cr_rag_b, cg_rag_b, cb_rag_b};
            end
            4'd5: begin
                hero_w = 6'd26; hero_h = 6'd26;
                hero_trans_t = t_leg_t;    hero_rgb_t = {cr_leg_t, cg_leg_t, cb_leg_t};
                hero_trans_b = t_leg_b;    hero_rgb_b = {cr_leg_b, cg_leg_b, cb_leg_b};
            end
            4'd6: begin
                hero_w = 6'd22; hero_h = 6'd24;
                hero_trans_t = t_moon_t;   hero_rgb_t = {cr_moo_t, cg_moo_t, cb_moo_t};
                hero_trans_b = t_moon_b;   hero_rgb_b = {cr_moo_b, cg_moo_b, cb_moo_b};
            end
            4'd7: begin
                hero_w = 6'd12; hero_h = 6'd20;
                hero_trans_t = t_girl_t;   hero_rgb_t = {cr_gir_t, cg_gir_t, cb_gir_t};
                hero_trans_b = t_girl_b;   hero_rgb_b = {cr_gir_b, cg_gir_b, cb_gir_b};
            end
            4'd8: begin
                hero_w = 6'd12; hero_h = 6'd20;
                hero_trans_t = t_nash_t;   hero_rgb_t = {cr_nas_t, cg_nas_t, cb_nas_t};
                hero_trans_b = t_nash_b;   hero_rgb_b = {cr_nas_b, cg_nas_b, cb_nas_b};
            end
            default: begin
                hero_w = 6'd20; hero_h = 6'd20;
                hero_trans_t = 1'b1; hero_rgb_t = 24'd0;
                hero_trans_b = 1'b1; hero_rgb_b = 24'd0;
            end
        endcase
    end

    // --- Combinational Monster Dimensions & Pixel Mux ---
    always @(*) begin
        if (mon_id >= 6'd1 && mon_id <= 6'd20) begin
            mon_w       = {1'b0, mw_t};
            mon_h       = {1'b0, mh_t};
            mon_trans_t = m_trans_t;
            mon_rgb_t   = {mr_rt, mg_gt, mb_bt};
            mon_trans_b = m_trans_b;
            mon_rgb_b   = {mr_rb, mg_gb, mb_bb};
        end else begin
            mon_w       = 6'd16;
            mon_h       = 6'd16;
            mon_trans_t = fc_trans_t;
            mon_rgb_t   = {fcr_rt, fcg_gt, fcb_bt};
            mon_trans_b = fc_trans_b;
            mon_rgb_b   = {fcr_rb, fcg_gb, fcb_bb};
        end
    end

endmodule
