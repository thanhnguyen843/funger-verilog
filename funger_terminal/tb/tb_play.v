// ============================================================================
// Pure I/O Shell Testbench for Solo-RTL battle_top (FIX_PLAN §6.5 - §6.6)
// Owner: Member 5
// Rules enforced:
//   - R1: Zero game logic or game-state registers in testbench
//   - R2: Zero $random / $urandom
//   - R4: Zero hierarchical probes (reads ONLY battle_top output wires)
// The only module instantiated for gameplay is battle_top (§4.1).
// ============================================================================

`timescale 1ns / 1ps
`include "battle_defs.vh"
`include "solo_rtl_defs.vh"

module tb_play;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;

    // Key handshake to battle_top
    reg        key_valid = 1'b0;
    reg  [3:0] key_cmd   = 4'd0;
    reg  [3:0] key_num   = 4'd0;
    wire       ready;

    // State outputs
    wire [3:0]   game_state;
    wire [1:0]   cmenu_mode;
    wire [2:0]   menu_cursor;
    wire [3:0]   sel_hero_id;
    wire         coin_prompt, coin_cursor, coin_result_valid, coin_heads_won;
    wire         is_hard_mode;

    // Hero outputs
    wire [3:0]   hero_id;
    wire [7:0]   hero_hp, hero_max_hp, hero_mind, hero_max_mind, hero_hunger;
    wire [7:0]   hero_tox, hero_max_tox, hero_atk, hero_def;
    wire [6:0]   hero_dodge;
    wire [3:0]   hero_bag_cap;
    wire [1:0]   stance;
    wire         hero_guard, hero_bleed, hero_poison;
    wire [4:0]   hero_limbs_ok; // {legs, arm_l, arm_r, torso, head}

    // Map outputs
    wire [5:0]   pos_x;
    wire [4:0]   pos_y;
    wire [9:0]   step_count;
    wire [3:0]   kills;
    wire [2:0]   chests_looted;
    wire [719:0] cleared_mask;

    // Enemy outputs
    wire [5:0]   enemy_id;
    wire [1:0]   enemy_arch;
    wire         enemy_elite;
    wire [7:0]   enemy_hp, enemy_max_hp, enemy_atk, enemy_def;
    wire [7:0]   limb_head, limb_torso, limb_arm_r, limb_arm_l, limb_legs;
    wire         enemy_crawling, enemy_disarmed;
    wire [3:0]   combat_turn;

    // Inventory outputs
    wire [7:0]   cnt_totem, cnt_poppy, cnt_herb, cnt_bread, cnt_meat, cnt_vial;
    wire [1:0]   keys;

    // Render cues
    wire [6:0]   event_code;
    wire [7:0]   event_arg0, event_arg1;
    wire [6:0]   loot_flags;
    wire [5:0]   killer_id;
    wire         is_victory, is_game_over;

    // Single DUT instantiation (Rule §6.6)
    battle_top dut (
        .clk              (clk),
        .rst_n            (rst_n),
        .seed             (32'h5A82_7999),
        .key_valid        (key_valid),
        .key_cmd          (key_cmd),
        .key_num          (key_num),
        .ready            (ready),
        .game_state       (game_state),
        .cmenu_mode       (cmenu_mode),
        .menu_cursor      (menu_cursor),
        .sel_hero_id      (sel_hero_id),
        .coin_prompt      (coin_prompt),
        .coin_cursor      (coin_cursor),
        .coin_result_valid(coin_result_valid),
        .coin_heads_won   (coin_heads_won),
        .is_hard_mode     (is_hard_mode),
        .hero_id          (hero_id),
        .hero_hp          (hero_hp),
        .hero_max_hp      (hero_max_hp),
        .hero_mind        (hero_mind),
        .hero_max_mind    (hero_max_mind),
        .hero_hunger      (hero_hunger),
        .hero_tox         (hero_tox),
        .hero_max_tox     (hero_max_tox),
        .hero_atk         (hero_atk),
        .hero_def         (hero_def),
        .hero_dodge       (hero_dodge),
        .hero_bag_cap     (hero_bag_cap),
        .stance           (stance),
        .hero_guard       (hero_guard),
        .hero_bleed       (hero_bleed),
        .hero_poison      (hero_poison),
        .hero_limbs_ok    (hero_limbs_ok),
        .pos_x            (pos_x),
        .pos_y            (pos_y),
        .step_count       (step_count),
        .kills            (kills),
        .chests_looted    (chests_looted),
        .cleared_mask     (cleared_mask),
        .enemy_id         (enemy_id),
        .enemy_arch       (enemy_arch),
        .enemy_elite      (enemy_elite),
        .enemy_hp         (enemy_hp),
        .enemy_max_hp     (enemy_max_hp),
        .enemy_atk        (enemy_atk),
        .enemy_def        (enemy_def),
        .limb_head        (limb_head),
        .limb_torso       (limb_torso),
        .limb_arm_r       (limb_arm_r),
        .limb_arm_l       (limb_arm_l),
        .limb_legs        (limb_legs),
        .enemy_crawling   (enemy_crawling),
        .enemy_disarmed   (enemy_disarmed),
        .combat_turn      (combat_turn),
        .cnt_totem        (cnt_totem),
        .cnt_poppy        (cnt_poppy),
        .cnt_herb         (cnt_herb),
        .cnt_bread        (cnt_bread),
        .cnt_meat         (cnt_meat),
        .cnt_vial         (cnt_vial),
        .keys             (keys),
        .event_code       (event_code),
        .event_arg0       (event_arg0),
        .event_arg1       (event_arg1),
        .loot_flags       (loot_flags),
        .killer_id        (killer_id),
        .is_victory       (is_victory),
        .is_game_over     (is_game_over)
    );

    // Included UI rendering tasks, text tables, and fog-of-war display mask (§6.1)
    `include "terminal_ui_tasks.vh"

    // Pure I/O shell scratch buffers (display strings & stdin only)
    integer       scan_ret;
    reg [127:0]   str_input;
    reg [3:0]     key_cmd_n;
    reg [3:0]     key_num_n;
    reg [767:0]   log_msg;
    reg [127:0]   h_name_s;
    reg [191:0]   h_role_s, h_phys_s, h_mag_s;
    reg [255:0]   h_trait_s, h_buff_s;
    reg [479:0]   h_a1_s, h_a2_s;
    reg [143:0]   m_short_s;
    reg [63:0]    m_arch_s;
    reg [343:0]   m_trait_s;
    reg [255:0]   killer_name_s;
    reg [255:0]   chest_loot_s;
    reg [7:0]     chest_qty_s;

    task send_key;
        input [3:0] c;
        input [3:0] n;
        begin
            @(negedge clk);
            key_cmd   = c;
            key_num   = n;
            key_valid = 1'b1;
            @(negedge clk);
            key_valid = 1'b0;
        end
    endtask

    // Key character mapper matching §4.1.2 table
    task map_char;
        input  [7:0] ch;
        output [3:0] c;
        output [3:0] n;
        begin
            c = `KEY_ANY;
            n = 4'd0;
            case (ch)
                "w", "W", "k", "K": c = `KEY_UP;
                "s", "S", "j", "J": c = `KEY_DOWN;
                "a", "A":           c = `KEY_LEFT;
                "d", "D":           c = `KEY_RIGHT;
                "e", "E", " ":      c = `KEY_CONFIRM;
                "b", "B", "x", "X": c = `KEY_BACK;
                "i", "I":           c = `KEY_POUCH;
                "g", "G":           c = `KEY_GUIDE;
                "z", "Z":           c = `KEY_STANCE;
                "q", "Q":           c = `KEY_QUIT;
                "h", "H":           c = `KEY_HARD;
                "0": begin c = `KEY_NUM; n = 4'd0; end
                "1": begin c = `KEY_NUM; n = 4'd1; end
                "2": begin c = `KEY_NUM; n = 4'd2; end
                "3": begin c = `KEY_NUM; n = 4'd3; end
                "4": begin c = `KEY_NUM; n = 4'd4; end
                "5": begin c = `KEY_NUM; n = 4'd5; end
                "6": begin c = `KEY_NUM; n = 4'd6; end
                "7": begin c = `KEY_NUM; n = 4'd7; end
                "8": begin c = `KEY_NUM; n = 4'd8; end
                default: begin c = `KEY_ANY; n = 4'd0; end
            endcase
        end
    endtask

    // EV_SKILL: arg0 = {2'b00, hero[3:0], idx[1:0]}, arg1 = damage, except for
    // Steal (1 = Poppy, 2 = Bread, 0 = bag full) and Moon Howl (1 = crawling)
    task format_skill_msg;
        begin
            case (event_arg0[5:0])
                {4'd1, 2'd2}: case (event_arg1)
                    8'd1:    log_msg = "[SKILL]: STEAL! Pickpocketed +1 Poppy Flower & sliced the foe!";
                    8'd2:    log_msg = "[SKILL]: STEAL! Pickpocketed +1 Moldy Bread & sliced the foe!";
                    default: log_msg = "[SKILL]: STEAL! Sliced the foe, but your satchel is full!";
                endcase
                {4'd6, 2'd1}: if (event_arg1 == 8'd1)
                    log_msg = "[SKILL]: MOON HOWL! Magic scream lands & the beast crouches!";
                else
                    log_msg = "[SKILL]: MOON HOWL! Eerie lunar scream wounds the foe!";
                default: if (event_arg1 != 8'd0)
                    $sformat(log_msg, "[SKILL]: %0s's art hits for %0d DMG!", h_name_s, event_arg1);
                else
                    $sformat(log_msg, "[SKILL]: %0s's art takes effect!", h_name_s);
            endcase
        end
    endtask

    // Decode battle_top event_code + args into display log text (§4.1.3)
    task format_event_msg;
        begin
            hero_text(hero_id, h_name_s, h_role_s, h_phys_s, h_mag_s, h_trait_s, h_buff_s, h_a1_s, h_a2_s);
            get_mon_card_meta(enemy_id, enemy_arch, m_short_s, m_arch_s, m_trait_s);
            case (event_code)
                `EV_MAP_ENTER:       $sformat(log_msg, "%0s [%0s] steps alone into the pitch-black Labyrinth.", h_name_s, h_role_s);
                `EV_GUIDE_RETURN:    log_msg = "[GUIDE]: Returned to dungeon exploration.";
                `EV_POUCH_RETURN:    log_msg = "[POUCH]: Closed survival satchel.";
                `EV_WALL:            log_msg = "[BLOCKED]: Solid damp stone wall blocks your path.";
                `EV_GATE_LOCKED:     $sformat(log_msg, "[GATE LOCKED]: Requires 3 Runic Keys (Holding %0d/3).", event_arg0);
                `EV_BARRICADE:       log_msg = "[BARRICADE]: Smashed through the rusted iron barricade!";
                `EV_SEAL_DISPEL:     log_msg = "[HEXEN SEAL]: Dispelled the dark ward cleanly!";
                `EV_SEAL_BURN:       log_msg = "[HEXEN SEAL]: Eldritch ward sears your flesh (-10 HP)!";
                `EV_CREVICE_SLIP:    log_msg = "[CREVICE]: Slipped effortlessly through the narrow crack.";
                `EV_CREVICE_WEDGE:   log_msg = "[CREVICE]: Squeezed carefully through the jagged crevice.";
                `EV_VAULT_DISARM:    $sformat(log_msg, "[VAULT]: Disarmed spring trap cleanly! Got Runic Key (%0d/3).", event_arg0);
                `EV_TOTEM_TRAP:      $sformat(log_msg, "[TOTEM]: Saved from lethal vault trap! Got Runic Key (%0d/3).", event_arg0);
                `EV_TRAP_HIT:        $sformat(log_msg, "[TRAP]: Spring needle trap (-20 HP)! Got Runic Key (%0d/3).", event_arg0);
                `EV_MIMIC:           log_msg = "[MIMIC TRAP!]: The chest snaps open with razor fangs!";
                `EV_CHEST_LOOT:      $sformat(log_msg, "[CHEST]: Looted ancient vault at (%0d,%0d).", event_arg0, event_arg1);
                `EV_BATTLE_START:    $sformat(log_msg, "Battle initiated! %0s confronts #%0d %0s!", h_name_s, event_arg0, m_short_s);
                `EV_EXPLORE:         $sformat(log_msg, "%0s explores the pitch-black catacombs.", h_name_s);
                `EV_NASHRAH_FLOAT:   log_msg = "Nas'hrah floats silently above the cold dungeon floor.";
                `EV_STARVE:          log_msg = "[STARVATION]: Gnawing hunger drains -5 HP!";
                `EV_TOTEM_STARVE:    log_msg = "[TOTEM]: Golden amber staves off starvation death!";
                `EV_HELP:            log_msg = "[CONTROLS]: W/A/S/D Move | [I] Pouch | [G] Guide | [Q] Quit.";
                `EV_RETREAT:         $sformat(log_msg, "[RETREAT]: Escaped from #%0d %0s back into the corridors.", event_arg0, m_short_s);
                `EV_SMOKE_BOMB:      $sformat(log_msg, "[SMOKE BOMB]: Vanished from #%0d %0s without a scratch!", event_arg0, m_short_s);
                `EV_VICTORY_SPOILS:  $sformat(log_msg, "[VICTORY]: %0s neutralized #%0d %0s! (Keys: %0d/3)", h_name_s, event_arg0, m_short_s, event_arg1);
                `EV_GUARD:           $sformat(log_msg, "%0s raises guard! Incoming damage reduced by 75%%!", h_name_s);
                `EV_NO_GUARD:        log_msg = "Nas'hrah scoffs: 'A god does not cower behind a guard!'";
                `EV_POUCH_NO_TURN:   log_msg = "Closed satchel without using an item (no turn spent).";
                `EV_FLEE_FAIL:       $sformat(log_msg, "[FLEE FAILED]: Stumbled back! -%0d HP penalty + enemy strike!", event_arg0);
                `EV_STANCE:          $sformat(log_msg, "[STANCE]: Shifted tactical stance to mode #%0d.", event_arg0);
                `EV_HEAD_EXECUTE:    log_msg = "[EXECUTION]: Decapitated the crawling horror cleanly!";
                `EV_DECAPITATE:      log_msg = "[DECAPITATION]: Critical HEAD strike kills the foe instantly!";
                `EV_HEAD_HIT:        $sformat(log_msg, "%0s struck HEAD for %0d DMG! (Head HP: %0d)", h_name_s, event_arg0, event_arg1);
                `EV_HEAD_MISS:       log_msg = "HEAD strike missed (25% target chance)!";
                `EV_TORSO_HIT:       $sformat(log_msg, "%0s struck TORSO for %0d DMG!", h_name_s, event_arg0);
                `EV_TORSO_MISS:      log_msg = "TORSO strike missed!";
                `EV_DISARM:          log_msg = "[DISARMED]: Enemy RIGHT ARM severed (-75% ATK)!";
                `EV_RARM_HIT:        $sformat(log_msg, "%0s slashed RIGHT ARM for %0d DMG!", h_name_s, event_arg0);
                `EV_RARM_MISS:       log_msg = "RIGHT ARM strike missed!";
                `EV_GUARD_BREAK:     log_msg = "[GUARD BREAK]: Enemy LEFT ARM severed (-10 DEF)!";
                `EV_LARM_HIT:        $sformat(log_msg, "%0s slashed LEFT ARM for %0d DMG!", h_name_s, event_arg0);
                `EV_LARM_MISS:       log_msg = "LEFT ARM strike missed!";
                `EV_LEGS_SEVER:      log_msg = "[CRIPPLED]: Enemy LEGS severed! Crawling (HEAD 100% hit)!";
                `EV_LEGS_HIT:        $sformat(log_msg, "%0s struck LEGS for %0d DMG!", h_name_s, event_arg0);
                `EV_LEGS_MISS:       log_msg = "LEGS strike missed!";
                `EV_SKILL:           format_skill_msg();
                `EV_SKILL_FAIL:      log_msg = "[SKILL]: Insufficient Mind or HP to cast that art!";
                `EV_DODGE:           $sformat(log_msg, "[DODGED]: %0s evaded the enemy attack completely!", h_name_s);
                `EV_COIN_PARRY:      log_msg = "[COIN PARRY]: Fate favors you! Countered for 20 DMG!";
                `EV_COIN_FAIL:       $sformat(log_msg, "[COIN FAILED]: Lethal strike landed for %0d DMG (-20 Mind)!", event_arg0);
                `EV_ENEMY_HIT:       $sformat(log_msg, "Enemy struck %0s for %0d DMG!", h_name_s, event_arg0);
                `EV_ENEMY_HIT_BLEED: $sformat(log_msg, "Enemy struck for %0d DMG and inflicted BLEEDING!", event_arg0);
                `EV_TOTEM_REVIVE:    log_msg = "[TOTEM]: Golden amber revives you to FULL HP & restores limbs!";
                `EV_ITEM_USED:       $sformat(log_msg, "[ITEM]: Used satchel slot #%0d (effect: %0d).", event_arg0, event_arg1);
                `EV_ITEM_OVERDOSE:   log_msg = "[OVERDOSE]: Toxicity maxed out (-5 HP)!";
                `EV_ITEM_REFUSED:    log_msg = "Nas'hrah refuses mortal herbs and rations!";
                `EV_ITEM_EMPTY:      $sformat(log_msg, "[EMPTY]: No remaining stock in satchel slot #%0d.", event_arg0);
                `EV_KEY_INFO:        $sformat(log_msg, "[RUNIC KEY]: Holding %0d/3 Keys for the Eastern Exit Gate.", event_arg0);
                default:             log_msg = "";
            endcase
        end
    endtask

    // Render screen purely from battle_top output ports (§6.6)
    task render_screen;
        begin
            format_event_msg();
            case (game_state)
                `GS_TITLE: begin
                    render_title_screen(menu_cursor[0]);
                end
                `GS_DIFFICULTY: begin
                    render_difficulty_select_screen(menu_cursor[0]);
                end
                `GS_HERO_SELECT: begin
                    render_solo_select_screen(sel_hero_id, is_hard_mode);
                end
                `GS_MAP: begin
                    render_solo_map_screen(
                        is_hard_mode,
                        {26'd0, pos_x}, {27'd0, pos_y},
                        {22'd0, step_count}, {28'd0, kills},
                        hero_id, hero_hp, hero_max_hp, hero_mind, hero_hunger,
                        {6'd0, keys}, cleared_mask, log_msg
                    );
                end
                `GS_GUIDE: begin
                    render_guide_modal_screen();
                end
                `GS_POUCH: begin
                    render_solo_pouch_screen(
                        menu_cursor, is_hard_mode, hero_id,
                        hero_hp, hero_max_hp, hero_mind, hero_max_mind, hero_hunger, hero_tox, hero_max_tox,
                        hero_atk, hero_def,
                        hero_bleed, hero_poison,
                        hero_limbs_ok[0], hero_limbs_ok[1], hero_limbs_ok[2], hero_limbs_ok[3], hero_limbs_ok[4],
                        cnt_totem, cnt_poppy, cnt_herb, cnt_bread, cnt_meat, cnt_vial, {6'd0, keys},
                        log_msg
                    );
                end
                `GS_CHEST_SCREEN: begin
                    if (loot_flags[`CHEST_BIT_KEY]) begin
                        chest_loot_s = "Dungeon Key (Ancient Runic Key)"; chest_qty_s = 8'd1;
                    end else if (loot_flags[`CHEST_BIT_BREAD_MEAT]) begin
                        chest_loot_s = "Moldy Bread x2 & Dried Meat x1";  chest_qty_s = 8'd3;
                    end else if (loot_flags[`CHEST_BIT_HERB_VIAL]) begin
                        chest_loot_s = "Medicinal Herb x1 & Vial x1";     chest_qty_s = 8'd2;
                    end else if (loot_flags[`CHEST_BIT_POPPY2]) begin
                        chest_loot_s = "Poppy Flower x2";                 chest_qty_s = 8'd2;
                    end else begin // key roll with 3 keys already held (P15)
                        chest_loot_s = "Nothing new (Keys already 3/3)";  chest_qty_s = 8'd0;
                    end
                    render_chest_open_screen(1'b0, chest_loot_s, chest_qty_s);
                    $write("  \033[1;33m>> Press [Enter] to continue expedition: \033[0m\033[K\033[J");
                end
                `GS_BATTLE: begin
                    if (coin_prompt) begin
                        render_coin_flip_prompt(coin_cursor, {112'd0, m_short_s}, "LETHAL ASSAULT");
                    end else if (coin_result_valid) begin
                        render_coin_animation(coin_cursor, coin_heads_won ? coin_cursor : ~coin_cursor);
                        $write("  \033[1;33m>> Press [Enter] to continue combat: \033[0m\033[K\033[J");
                    end else if (event_code == `EV_VICTORY_SPOILS) begin
                        $write("\033[H");
                        $display("\033[1;32m+==================================================================================================+\033[0m\033[K");
                        $display("\033[1;32m|  \033[42;1;37m >>> VICTORY: %-18s HAS BEEN SLAIN! SPOILS CLAIMED! <<< \033[0m\033[1;32m                           |\033[0m\033[K", m_short_s);
                        $display("\033[1;32m+==================================================================================================+\033[0m\033[K");
                        if (loot_flags[`LOOT_BIT_BOSS_KEY])     notify_receive_item("Gatekeeper Boss Bounty (Guaranteed Key)", "Dungeon Key", 8'd1);
                        if (loot_flags[`LOOT_BIT_ELITE_KEY])    notify_receive_item("Elite Adversary Remains (60% Drop)", "Dungeon Key", 8'd1);
                        if (loot_flags[`LOOT_BIT_ELITE_BOUNTY]) notify_receive_item("Elite Adversary Bounty", "Dried Meat x1 & Alchemical Vial x1", 8'd2);
                        if (loot_flags[`LOOT_BIT_KEY_25])       notify_receive_item("Monster Remains (25% Drop)", "Dungeon Key", 8'd1);
                        if (loot_flags[`LOOT_BIT_BREAD])        notify_receive_item("Monster Bounty", "Moldy Bread", 8'd1);
                        if (loot_flags[`LOOT_BIT_POPPY])        notify_receive_item("Monster Bounty", "Poppy Flower", 8'd1);
                        if (loot_flags[`LOOT_BIT_PITY_KEY])     notify_receive_item("Labyrinth Guarantee (Pity Safety Net)", "Dungeon Key", 8'd1);
                        $write("  \033[1;33m>> Press [Enter] to collect spoils and return to Labyrinth: \033[0m\033[K\033[J");
                    end else begin
                        render_solo_combat_screen(
                            is_hard_mode, combat_turn, cmenu_mode, menu_cursor,
                            hero_id, hero_hp, hero_max_hp, hero_mind, hero_max_mind, hero_hunger, hero_tox, hero_max_tox,
                            hero_atk, hero_def, stance, hero_guard, hero_bleed, hero_poison,
                            enemy_id, enemy_arch, enemy_elite,
                            enemy_hp, enemy_max_hp, enemy_atk, enemy_def,
                            limb_head, limb_torso, limb_arm_r, limb_arm_l, limb_legs,
                            enemy_crawling, enemy_disarmed, log_msg
                        );
                    end
                end
                `GS_VICTORY: begin
                    render_solo_victory_screen(
                        is_hard_mode, hero_id, hero_hp, hero_max_hp, hero_mind,
                        {22'd0, step_count}, {28'd0, kills}, {29'd0, chests_looted}
                    );
                end
                `GS_GAME_OVER: begin
                    if (killer_id == 6'd62)      killer_name_s = "SPRING NEEDLE TRAP";
                    else if (killer_id == 6'd63) killer_name_s = "STARVATION";
                    else                         killer_name_s = {112'd0, m_short_s};
                    render_solo_game_over_screen(hero_id, is_hard_mode, killer_name_s);
                end
                default: begin
                end
            endcase
        end
    endtask

    initial begin
        $write("\033[2J\033[3J\033[?25l\033[H");
        #20 rst_n = 1'b1;
        while (game_state != `GS_QUIT) begin
            wait (ready === 1'b1);
            render_screen();
            $fflush();
            scan_ret = $fscanf(32'h80000000, "%s", str_input);
            if (scan_ret <= 0) begin
                send_key(`KEY_QUIT, 4'd0);
            end else begin
                map_char(str_input[7:0], key_cmd_n, key_num_n);
                send_key(key_cmd_n, key_num_n);
            end
        end
        $write("\033[2J\033[3J\033[H\033[?25h");
        $finish;
    end

endmodule
