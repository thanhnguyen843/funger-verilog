`timescale 1ns / 1ps
`include "battle_defs.vh"

module battle_fsm_formal (
    input  wire clk,
    input  wire rst_n,
    input  wire step_en,
    input  wire battle_finished
);

    wire [2:0] state;
    wire [2:0] next_state;
    wire       init_done;

    battle_fsm dut (
        .clk(clk),
        .rst_n(rst_n),
        .step_en(step_en),
        .battle_finished(battle_finished),
        .state(state),
        .next_state(next_state),
        .init_done(init_done)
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
            // L2: State must always remain in valid range [0..5]
            assert (state <= `STATE_END);
            assert (next_state <= `STATE_END);

            // L2: Transition from CHECK with battle_finished must halt at STATE_END
            if ($past(state) == `STATE_CHECK && $past(battle_finished) && $past(step_en)) begin
                assert (state == `STATE_END);
            end

            // L2: Terminal state STATE_END is absorbing (never leaves without reset)
            if ($past(state) == `STATE_END) begin
                assert (state == `STATE_END);
            end

            // L7: Reachability cover
            cover (state == `STATE_END && init_done == 1'b1);
        end
    end

endmodule
