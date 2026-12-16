// ============================================================================
// tb_waveform_trace.v - short VCD for GTKWave (FIX_PLAN §7.2)
// Hero select -> one move -> walk to the first battle -> one full battle turn.
// Output: sim/funger_architecture.vcd. Look under dut for the battle state
// (b_state), the RNG busy flag, enemy_hp, hero_hp and the inventory writes.
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"
`include "solo_rtl_defs.vh"

module tb_waveform_trace;

    `include "battle_top_harness.vh"

    integer i;

    initial begin
        $dumpfile("sim/funger_architecture.vcd");
        $dumpvars(0, tb_waveform_trace);

        start_game(32'h5A82_7999, 1'b0, 4'd1);
        check(game_state == `GS_MAP, "hero select leads to the map");
        press(`KEY_RIGHT, 4'd0);
        check(step_count == 1 && pos_x == 3, "one move");

        i = 0;
        while (game_state != `GS_BATTLE && i < 40) begin
            i = i + 1;
            press((game_state == `GS_CHEST_SCREEN) ? `KEY_CONFIRM : `KEY_RIGHT, 4'd0);
        end
        check(game_state == `GS_BATTLE, "battle reached");

        // One turn: ATTACK -> TORSO
        press(`KEY_NUM, 4'd1); press(`KEY_CONFIRM, 4'd0);
        press(`KEY_NUM, 4'd2); press(`KEY_CONFIRM, 4'd0);
        check(event_code != `EV_BATTLE_START, "the battle turn produced an event");
        repeat (10) @(posedge clk);
        finish_test("tb_waveform_trace");
    end

endmodule
