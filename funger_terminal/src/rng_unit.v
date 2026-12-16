// ============================================================================
// Funger Hardware Engine: Hardware Galois LFSR PRNG Unit (rng_unit.v)
// 32-bit Galois LFSR generating hardware pseudo-random bitstream with built-in
// 32-clock decorrelation burst (FIX_PLAN §4.3):
//   - Polynomial: x^32 + x^22 + x^2 + x^1 + 1 (Taps: 32, 22, 2, 1)
//   - Mask: 32'h0040_0007, all-zero recovery seed: 32'hACE1_5729
//   - 50% Boolean bit (Coin-flip & Mimic vs Loot check)
//   - 0..99 Percentage output via Lemire scaling (no division/modulo)
//   - Pseudo-random Monster ID (1 to 36, skipping Mimic 23)
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"

module rng_unit (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        roll_req,           // 1-clock pulse to start 32-step burst
    input  wire [31:0] seed_val,
    output reg         roll_busy,          // High for 32 clocks during burst
    output reg         roll_valid,         // 1-clock pulse when 32 steps complete
    output reg  [31:0] lfsr_val,
    output wire        rand_bit_50,        // 50% chance bit (Coin Flip / Mimic check)
    output wire [6:0]  rand_pct,           // 0 to 99 percentage value
    output reg  [5:0]  rand_monster_id     // Pseudo-random monster ID 1 to 36
);

    // 32-bit Galois Polynomial: x^32 + x^22 + x^2 + x^1 + 1 (Taps: 32, 22, 2, 1)
    wire lfsr_feedback = lfsr_val[31];

    reg [4:0] burst_cnt;

    // Synchronous reset allows loading dynamic seed_val cleanly in synthesizable RTL
    always @(posedge clk) begin
        if (!rst_n) begin
            if (seed_val != 32'd0)
                lfsr_val <= seed_val;
            else
                lfsr_val <= 32'hACE1_5729;
            roll_busy  <= 1'b0;
            roll_valid <= 1'b0;
            burst_cnt  <= 5'd0;
        end else begin
            roll_valid <= 1'b0;
            if (roll_busy) begin
                if (lfsr_val == 32'd0)
                    lfsr_val <= 32'hACE1_5729; // Auto-recovery from all-zero SEU lockup state
                else if (lfsr_feedback)
                    lfsr_val <= (lfsr_val << 1) ^ 32'h0040_0007;
                else
                    lfsr_val <= (lfsr_val << 1);

                if (burst_cnt == 5'd31) begin
                    roll_busy  <= 1'b0;
                    roll_valid <= 1'b1;
                    burst_cnt  <= 5'd0;
                end else begin
                    burst_cnt  <= burst_cnt + 5'd1;
                end
            end else if (roll_req) begin
                roll_busy <= 1'b1;
                burst_cnt <= 5'd0;
            end
        end
    end

    // 50% boolean outcome (Bit 0 of Galois LFSR has ideal uniform distribution)
    assign rand_bit_50 = lfsr_val[0];

    // 0..99 percentage using Lemire Fast Multiplier Scaling (eliminates hardware modulo divider)
    // (lfsr_val[15:0] * 100) >> 16 maps [0, 65535] uniformly onto [0, 99]
    // Intermediate product widened to 24-bit to prevent 16-bit truncation
    wire [23:0] scaled_pct_prod = lfsr_val[15:0] * 8'd100;
    assign rand_pct = scaled_pct_prod[22:16];

    // Uniform pseudo-random monster ID 1 to 36 without hardware modulo
    // Maps [0, 255] onto [0, 35] via scale, then adds 1 -> [1, 36]
    wire [15:0] scaled_mon_prod = lfsr_val[7:0] * 8'd36;
    wire [5:0]  raw_mon_id = (scaled_mon_prod[15:8]) + 6'd1;

    always @(*) begin
        if (raw_mon_id == 6'd23)
            rand_monster_id = 6'd24; // Mimic is chest-only, reroute encounter to Hydra
        else
            rand_monster_id = raw_mon_id;
    end

endmodule
