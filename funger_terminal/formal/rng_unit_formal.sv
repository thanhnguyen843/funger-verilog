`timescale 1ns / 1ps
`include "battle_defs.vh"

module rng_unit_formal (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        roll_req,
    input  wire [31:0] seed_val
);

    wire        roll_busy;
    wire        roll_valid;
    wire [31:0] lfsr_val;
    wire        rand_bit_50;
    wire [6:0]  rand_pct;
    wire [5:0]  rand_monster_id;

    rng_unit dut (
        .clk(clk),
        .rst_n(rst_n),
        .roll_req(roll_req),
        .seed_val(seed_val),
        .roll_busy(roll_busy),
        .roll_valid(roll_valid),
        .lfsr_val(lfsr_val),
        .rand_bit_50(rand_bit_50),
        .rand_pct(rand_pct),
        .rand_monster_id(rand_monster_id)
    );

    reg f_past_valid = 1'b0;
    always @(posedge clk) f_past_valid <= 1'b1;

    always @(*) begin
        if (!f_past_valid)
            assume (rst_n == 1'b0);
        else
            assume (rst_n == 1'b1);
    end

    always @(posedge clk) begin
        if (f_past_valid && rst_n) begin
            // L2: LFSR must never lock up at 0
            assert (lfsr_val != 32'd0);

            // L2: Burst handshake outputs are mutually exclusive
            assert (!(roll_busy && roll_valid));

            // L3: Percentage strictly in [0, 99]
            assert (rand_pct <= 7'd99);

            // L3: Monster ID strictly in [1, 36] and never 23 (Mimic is chest-only)
            assert (rand_monster_id >= 6'd1 && rand_monster_id <= 6'd36);
            assert (rand_monster_id != 6'd23);

            // L4: 32-clock burst handshake protocol (1-inductive properties)
            if ($past(rst_n)) begin
                if ($past(!roll_busy && roll_req)) begin
                    assert (roll_busy && !roll_valid);
                end
                if ($past(!roll_busy && !roll_req)) begin
                    assert (!roll_busy && !roll_valid && (lfsr_val == $past(lfsr_val)));
                end
                if ($past(roll_valid)) begin
                    assert (!roll_valid);
                end
            end

            // L7: Cover burst completion and boundary values
            cover (roll_busy);
            cover (roll_valid);
            cover (rand_pct == 7'd0);
            cover (rand_pct == 7'd99);
            cover (rand_monster_id == 6'd24);
        end
    end

endmodule
