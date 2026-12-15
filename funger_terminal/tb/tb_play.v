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
    reg [3:0]     last_screen;    // screen shown before quitting, for the exit line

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
                {4'd1, 2'd0}: log_msg = "TWIN DAGGERS! (-12 Mind) Cahara strikes twice for 38 Phys DMG!";
                {4'd1, 2'd1}: log_msg = "POISON DART! (-15 Mind) 28 Chem DMG bypasses armor & weakens (-5 ATK)!";
                {4'd1, 2'd2}: case (event_arg1)
                    8'd1:    log_msg = "STEAL! (-15 Mind) Pickpocketed +1 White Poppy & sliced for 14 DMG!";
                    8'd2:    log_msg = "STEAL! (-15 Mind) Pickpocketed +1 Moldy Bread & sliced for 14 DMG!";
                    default: log_msg = "STEAL! (-15 Mind) Sliced for 14 DMG, but the satchel is full!";
                endcase
                {4'd1, 2'd3}: log_msg = "[SMOKE BOMB]: Cahara vanished cleanly!";   // map shows EV_SMOKE_BOMB
                {4'd2, 2'd0}: log_msg = "DEFENSE STANCE! (-10 Mind) Iron Vow (-75% DMG next hit & +15 HP)!";
                {4'd2, 2'd1}: log_msg = "HEALING PRAYER! (-20 Mind) Divine light restores +45 HP with 0% Tox!";
                {4'd2, 2'd2}: $sformat(log_msg, "HOLY SMITE! (-22 Mind) Sanctified blade deals %0d Divine DMG!", event_arg1);
                {4'd2, 2'd3}: log_msg = "KNIGHT CHARGE! (-12 Mind, -8 Recoil HP) Slammed foe for 38 Phys DMG!";
                {4'd3, 2'd0}: $sformat(log_msg, "BLACK ORB! (-25 Mind) True Magic pierces armor for %0d DMG!", event_arg1);
                {4'd3, 2'd1}: log_msg = "RITUAL DAGGER! Enki slashes for 20 Phys DMG & siphons +15 Mind!";
                {4'd3, 2'd2}: log_msg = "BLOOD SACRIFICE! (-20 HP) Forbidden blood magic harvests +40 Mind!";
                {4'd3, 2'd3}: log_msg = "HEXEN BIND! (-15 Mind) Eldritch chains root legs (100% Head & Flee)!";
                {4'd4, 2'd0}: $sformat(log_msg, "WAR AXE! Brutal chop inflicts %0d DMG!", event_arg1);
                {4'd4, 2'd1}: log_msg = "SPIRIT TOTEM! (-16 Mind) Ancestral magic inflicts 32 True DMG!";
                {4'd4, 2'd2}: log_msg = "FERAL ROAR! (-14 Mind) Savage bellow lowers enemy ATK!";
                {4'd4, 2'd3}: log_msg = "DEVOUR FLESH! (+15% Tox) Recovered +35 HP & -25 Hunger!";
                {4'd5, 2'd0}: $sformat(log_msg, "FENCING THRUST! (-12 Mind) Precision rapier deals %0d DMG!", event_arg1);
                {4'd5, 2'd1}: log_msg = "LEGION LIGHT! (-20 Mind) Solar flame burns foe for 35 Magic DMG!";
                {4'd5, 2'd2}: log_msg = "TACTICAL FOCUS! (-15 Mind) Le'garde boosts next ATK by +50%!";
                {4'd5, 2'd3}: log_msg = "WAR CRY! Shattered enemy DEF & rallied +10 Mind!";
                {4'd6, 2'd0}: log_msg = "FERAL BITE! (+15 Hunger) Savage jaws tear flesh for 40 Phys DMG!";
                {4'd6, 2'd1}: if (event_arg1 == 8'd1)
                    log_msg = "MOON HOWL! (-15 Mind) 30 Magic DMG & stunned beast crouched!";
                else
                    log_msg = "MOON HOWL! (-15 Mind) Eerie lunar scream inflicts 30 Magic DMG!";
                {4'd6, 2'd2}: $sformat(log_msg, "SHADOW POUNCE! (-12 Mind) Leapt from shadows for %0d DMG!", event_arg1);
                {4'd6, 2'd3}: log_msg = "SCENT DANGER! (-10 Mind) +35% Evasion active for 2 turns!";
                {4'd7, 2'd0}: log_msg = "NIMBLE DODGE! (-12 Mind) The Girl guarantees 100% Evasion next hit!";
                {4'd7, 2'd1}: log_msg = "LOVING EMBRACE! (-15 Mind) Serenity heals +35 HP & calms terror!";
                {4'd7, 2'd2}: $sformat(log_msg, "PURE LIGHT! (-20 Mind) Sacred radiance burns for %0d Magic DMG!", event_arg1);
                {4'd7, 2'd3}: log_msg = "DISTRACT FOE! (-10 Mind) Lantern flare cuts enemy ATK by 50%!";
                {4'd8, 2'd0}: log_msg = "COMBUSTION! (-25 Mind) Hellfire incinerates foe for 62 Unstoppable DMG!";
                {4'd8, 2'd1}: log_msg = "CURSE OF DECAY! (-20 Mind) Ancient hex inflicts 32 Dark Magic DMG!";
                {4'd8, 2'd2}: log_msg = "HEAD GNAW! Nas'hrah bites for 24 DMG & siphons +15 HP/+10 Mind!";
                {4'd8, 2'd3}: log_msg = "MOCK FOE! (-15 Mind) Enraged beast loses 50% Defense!";
                default: log_msg = "";
            endcase
        end
    endtask

    task format_skill_fail_msg;
        begin
            case (hero_id)
                4'd1: log_msg = "[INSUFFICIENT MIND]: Cannot cast skill! Recover Mind with Vial.";
                4'd2: log_msg = "[INSUFFICIENT MIND]: Pray or drink Vial before casting!";
                4'd3: log_msg = "[CANNOT CAST]: Check HP/Mind requirements!";
                4'd4: log_msg = "[INSUFFICIENT MIND]: Cannot cast skill!";
                4'd5: log_msg = "[INSUFFICIENT MIND]: Cannot cast skill!";
                4'd6: log_msg = "[INSUFFICIENT MIND]: Cannot cast skill!";
                4'd7: log_msg = "[INSUFFICIENT MIND]: Cannot cast skill!";
                4'd8: log_msg = "[INSUFFICIENT MIND]: Cannot cast skill!";
                default: log_msg = "";
            endcase
        end
    endtask

    // Pouch results. arg0 = slot, arg1 = HP healed (Hunger removed for Bread)
    task format_item_msg;
        begin
            case (event_code)
                `EV_ITEM_USED: case (event_arg0[2:0])
                    3'd0: $sformat(log_msg, "* [TOTEM]: Golden amber restores %0s to %0d/%0d HP & mends all limbs!", h_name_s, hero_hp, hero_max_hp);
                    3'd1: $sformat(log_msg, "[POPPY]: Restored +%0d HP & stopped bleeding! (%0d/%0d HP, Tox %0d%%)", event_arg1, hero_hp, hero_max_hp, hero_tox);
                    3'd2: $sformat(log_msg, "[MEDICINAL HERB]: +%0d HP & +15 Mind! (%0d/%0d HP, Tox %0d%%)", event_arg1, hero_hp, hero_max_hp, hero_tox);
                    3'd3: $sformat(log_msg, "[MOLDY BREAD]: Ate dungeon ration (-%0d Hunger). (%0d/100)", event_arg1, hero_hunger);
                    3'd4: $sformat(log_msg, "[DRIED MEAT]: -60 Hunger & +%0d HP restored! (%0d/%0d HP, Hng %0d/100)", event_arg1, hero_hp, hero_max_hp, hero_hunger);
                    3'd5: case (hero_id)
                        4'd8:    log_msg = "[ALCHEMICAL VIAL]: Nas'hrah absorbs spirits (+15 HP, +35 Mind)!";
                        4'd5:    log_msg = "[ALCHEMICAL VIAL]: Le'garde enters +50% ATK Tactician Rush & +35 Mind!";
                        default: log_msg = "[ALCHEMICAL VIAL]: +35 Mind, -25% Tox, purged Bleeding & Poison!";
                    endcase
                    default: log_msg = "";
                endcase
                `EV_ITEM_OVERDOSE: if (event_arg0 == 8'd1)
                    log_msg = "[OVERDOSE!]: Stomach convulses! Poppy ineffective (-5 HP toxin). Use Vial!";
                else
                    log_msg = "[OVERDOSE!]: Too toxic for Herbs (-5 HP)! Cleanse with Alchemical Vial!";
                `EV_ITEM_REFUSED: case (event_arg0[2:0])
                    3'd1:    log_msg = "[POPPY FLOWER]: Nas'hrah scoffs: 'No mortal weeds!' (0 HP).";
                    3'd2:    log_msg = "[MEDICINAL HERB]: Nas'hrah rejects mortal medicine (0 HP).";
                    3'd3:    log_msg = "[MOLDY BREAD]: Nas'hrah has no stomach for mortal bread!";
                    default: log_msg = "[DRIED MEAT]: Nas'hrah refuses mortal flesh!";
                endcase
                `EV_ITEM_EMPTY: case (event_arg0[2:0])
                    3'd0:    log_msg = "[DEPLETED]: No Totem of Undying remaining in satchel!";
                    3'd1:    log_msg = "[DEPLETED]: No Poppy Flowers left in satchel!";
                    3'd2:    log_msg = "[DEPLETED]: No Medicinal Herbs left in satchel!";
                    3'd3:    log_msg = "[DEPLETED]: No Moldy Bread remaining!";
                    3'd4:    log_msg = "[DEPLETED]: No Dried Meat remaining!";
                    default: log_msg = "[DEPLETED]: No Alchemical Vials remaining!";
                endcase
                `EV_KEY_INFO: $sformat(log_msg, "[RUNIC KEY]: Holding %0d/3 Runic Keys. Bring 3 Keys to Eastern Gate!", event_arg0);
                default: log_msg = "";
            endcase
        end
    endtask

    task format_chest_msg;
        begin
            if (loot_flags[`CHEST_BIT_KEY])
                $sformat(log_msg, "[VAULT]: Looted Runic Dungeon Key (%0d/3) from chest (%0d,%0d)!", keys, event_arg0, event_arg1);
            else if (loot_flags[`CHEST_BIT_BREAD_MEAT])
                $sformat(log_msg, "[CHEST]: Looted +2 Moldy Bread & +1 Dried Meat at (%0d,%0d).", event_arg0, event_arg1);
            else if (loot_flags[`CHEST_BIT_HERB_VIAL])
                $sformat(log_msg, "[CHEST]: Looted +1 Medicinal Herb & +1 Alchemical Vial at (%0d,%0d).", event_arg0, event_arg1);
            else if (loot_flags[`CHEST_BIT_POPPY2])
                $sformat(log_msg, "[CHEST]: Looted +2 White Poppy Flowers at (%0d,%0d).", event_arg0, event_arg1);
            else
                $sformat(log_msg, "[CHEST]: Nothing new at (%0d,%0d) - already holding 3/3 Keys.", event_arg0, event_arg1);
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
                `EV_POUCH_RETURN:    log_msg = "[SURVIVAL POUCH]: Returned cleanly to Labyrinth exploration.";
                `EV_WALL:            log_msg = "[COLLISION]: Solid damp stone wall obstructs your path.";
                `EV_GATE_LOCKED:     $sformat(log_msg, "[GATE LOCKED]: Massive Runic Portal requires 3 Runic Keys (Holding %0d/3).", event_arg0);
                `EV_BARRICADE:       $sformat(log_msg, "[%0s]: Smashes through heavy rock barricade! Passage cleared!", h_name_s);
                `EV_SEAL_DISPEL:     $sformat(log_msg, "[%0s]: Chants arcane counter-curse, dispelling Hexen Seal safely!", h_name_s);
                `EV_SEAL_BURN:       $sformat(log_msg, "[HEXEN SEAL]: Arcane ward burns %0s (-10 HP) before shattering!", h_name_s);
                `EV_CREVICE_SLIP:    $sformat(log_msg, "[%0s]: Slips effortlessly through the narrow stone crevice!", h_name_s);
                `EV_CREVICE_WEDGE:   $sformat(log_msg, "[%0s]: Wedges carefully through the tight subterranean crevice.", h_name_s);
                `EV_VAULT_DISARM:    $sformat(log_msg, "[DISARMED!]: %0s disarmed spring needle trap! Got Runic Key (%0d/3)!", h_name_s, event_arg0);
                `EV_TOTEM_TRAP:      $sformat(log_msg, "* [TOTEM SAVED YOU!]: Spring trap negated! Full HP + Key (%0d/3)!", event_arg0);
                `EV_TRAP_HIT:        $sformat(log_msg, "[TRAP TRIGGERED]: Spring needle hit (-20 HP)! Got Runic Key (%0d/3)!", event_arg0);
                `EV_MIMIC:           log_msg = "MIMIC TRAP! The ancient vault chest sprouts fangs and lunges!";
                `EV_CHEST_LOOT:      format_chest_msg();
                `EV_BATTLE_START:    $sformat(log_msg, "Battle initiated! %0s confronts #%0d %0s!", h_name_s, event_arg0, m_short_s);
                `EV_EXPLORE:         $sformat(log_msg, "%0s explores the pitch-black catacombs.", h_name_s);
                `EV_NASHRAH_FLOAT:   log_msg = "Nas'hrah floats effortlessly along the dark corridor.";
                `EV_STARVE:          log_msg = "[STARVATION]: Stomach cramps drain -5 HP! Eat Bread/Meat in Pouch [I]!";
                `EV_TOTEM_STARVE:    log_msg = "* [TOTEM OF UNDYING]: Starvation reversed! Full HP & strength restored!";
                `EV_HELP:            log_msg = "[CONTROLS]: Use [W/A/S/D] Move, [I] Pouch, [G] Survival Guide, [Q] Quit.";
                `EV_RETREAT:         $sformat(log_msg, "[TACTICAL RETREAT]: Disengaged cleanly from %0s back to corridor.", m_short_s);
                `EV_SMOKE_BOMB:      $sformat(log_msg, "[SMOKE BOMB]: Cahara blinded %0s and vanished cleanly!", m_short_s);
                `EV_VICTORY_SPOILS:  $sformat(log_msg, "[VICTORY]: %0s neutralized #%0d %0s! (Keys: %0d/3)", h_name_s, event_arg0, m_short_s, event_arg1);
                `EV_GUARD:           $sformat(log_msg, "%0s raises guard! Incoming damage reduced by 75%%!", h_name_s);
                `EV_NO_GUARD:        log_msg = "NAS'HRAH REFUSES TO GUARD! 'I bow to no subterranean worm!'";
                `EV_POUCH_NO_TURN:   log_msg = "Closed Survival Pouch without expending your turn.";
                `EV_FLEE_FAIL:       $sformat(log_msg, "ESCAPE FAILED! Foe blocks the narrow corridor (-%0d HP) and strikes!", event_arg0);
                `EV_STANCE:          case (event_arg0[1:0])
                    `STANCE_BALANCED:   log_msg = "[STANCE]: Switched to BALANCED (Standard 1.0x ATK & DEF).";
                    `STANCE_BERSERK:    log_msg = "[STANCE]: Switched to BERSERK (+25% ATK, -25% DEF)!";
                    `STANCE_IRON_GUARD: log_msg = "[STANCE]: Switched to IRON GUARD (+50% DEF, HP regen/turn)!";
                    default:            log_msg = "[STANCE]: Switched to AGILE (+25% Dodge & +25% Flee)!";
                endcase
                `EV_HEAD_EXECUTE:    log_msg = "CRITICAL FINISH! Crouched foe decapitated instantly!";
                `EV_DECAPITATE:      log_msg = "DECAPITATION! Fatal strike severs foe's head completely!";
                `EV_HEAD_HIT:        $sformat(log_msg, "%0s struck HEAD for %0d DMG! (Head HP %0d)", h_name_s, event_arg0, event_arg1);
                `EV_HEAD_MISS:       log_msg = "[MISSED]: Foe ducked away from your head strike!";
                `EV_TORSO_HIT:       $sformat(log_msg, "%0s pierced TORSO for %0d DMG!", h_name_s, event_arg0);
                `EV_TORSO_MISS:      log_msg = "[MISSED]: Strike to torso glanced off stone!";
                `EV_DISARM:          log_msg = "DISARMED! Weapon arm severed - Enemy ATK crippled!";
                `EV_RARM_HIT:        $sformat(log_msg, "Slashed RIGHT ARM for %0d DMG!", event_arg0);
                `EV_RARM_MISS:       log_msg = "[MISSED]: Strike to Right Arm deflected!";
                `EV_GUARD_BREAK:     log_msg = "GUARD BROKEN! Left arm severed - Foe DEF shattered!";
                `EV_LARM_HIT:        $sformat(log_msg, "Slashed LEFT ARM for %0d DMG!", event_arg0);
                `EV_LARM_MISS:       log_msg = "[MISSED]: Strike to Left Arm missed!";
                `EV_LEGS_SEVER:      log_msg = "LEGS SEVERED! Foe crawls -> 100% HEAD HIT & 100% FLEE!";
                `EV_LEGS_HIT:        $sformat(log_msg, "Slashed LEGS for %0d DMG!", event_arg0);
                `EV_LEGS_MISS:       log_msg = "[MISSED]: Beast leapt back from your leg sweep!";
                `EV_SKILL:           format_skill_msg();
                `EV_SKILL_FAIL:      format_skill_fail_msg();
                `EV_DODGE:           $sformat(log_msg, "%0s deftly evaded %0s's counter-attack (+0 DMG)!", h_name_s, m_short_s);
                `EV_COIN_PARRY:      $sformat(log_msg, "[COIN PARRY!]: %0s deflected lethal cleave & countered +20 DMG!", h_name_s);
                `EV_COIN_FAIL:       $sformat(log_msg, "[COIN FAILED!]: Took -%0d DMG, -20 Mind & Bleeding!", event_arg0);
                `EV_ENEMY_HIT:       $sformat(log_msg, "%0s retaliated, striking %0s for -%0d DMG!", m_short_s, h_name_s, event_arg0);
                `EV_ENEMY_HIT_BLEED: $sformat(log_msg, "%0s struck back for -%0d DMG & inflicted Bleeding!", m_short_s, event_arg0);
                `EV_TOTEM_REVIVE:    $sformat(log_msg, "* [TOTEM OF UNDYING]: Golden dust defies death! Full %0d/%0d HP!", hero_hp, hero_max_hp);
                `EV_ITEM_USED, `EV_ITEM_OVERDOSE, `EV_ITEM_REFUSED,
                `EV_ITEM_EMPTY, `EV_KEY_INFO: format_item_msg();
                default:             log_msg = "";
            endcase
        end
    endtask

    // Same screen on the map (GS_POUCH) and in battle (cmenu_mode 3). The status
    // line is empty until an item is tried, as in the original game.
    task show_pouch;
        begin
            if (event_code < `EV_ITEM_USED) log_msg = "";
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
                    show_pouch();
                end
                `GS_CHEST_SCREEN: begin
                    if (loot_flags[`CHEST_BIT_KEY]) begin
                        chest_loot_s = "Runic Dungeon Key";               chest_qty_s = 8'd1;
                    end else if (loot_flags[`CHEST_BIT_BREAD_MEAT]) begin
                        chest_loot_s = "Moldy Bread x2 & Dried Meat x1";  chest_qty_s = 8'd3;
                    end else if (loot_flags[`CHEST_BIT_HERB_VIAL]) begin
                        chest_loot_s = "Medicinal Herb & Alchemical Vial";chest_qty_s = 8'd2;
                    end else if (loot_flags[`CHEST_BIT_POPPY2]) begin
                        chest_loot_s = "White Poppy Flowers";              chest_qty_s = 8'd2;
                    end else begin // key roll with 3 keys already held (P15)
                        chest_loot_s = "Nothing new (Keys already 3/3)";  chest_qty_s = 8'd0;
                    end
                    render_chest_open_screen(1'b0, chest_loot_s, chest_qty_s);
                    if (chest_qty_s != 8'd0) notify_receive_item("Ancient Vault Chest", chest_loot_s, chest_qty_s);
                    $write("  \033[1;33m>> Press [Enter] to collect supplies and continue: \033[0m\033[K\033[J");
                end
                `GS_BATTLE: begin
                    if (cmenu_mode == 2'd3) begin
                        show_pouch();
                    end else if (coin_prompt) begin
                        render_coin_flip_prompt(coin_cursor, {112'd0, m_short_s}, "LETHAL CLEAVE");
                    end else if (coin_result_valid) begin
                        $write("\033[H");
                        render_coin_animation(coin_cursor, coin_heads_won ? coin_cursor : ~coin_cursor);
                        notify_coin_result(coin_heads_won, {128'd0, h_name_s},
                                           coin_heads_won ? 8'd20 : event_arg0, hero_hp, hero_max_hp, hero_mind);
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
            // Sample on the falling edge: ready can glitch while a clock edge settles
            @(negedge clk);
            while (ready !== 1'b1) @(negedge clk);
            render_screen();
            last_screen = game_state;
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
        if (last_screen <= `GS_HERO_SELECT)
            $display("[OK] Expedition abandoned before entering the darkness.");
        else if (last_screen != `GS_VICTORY && last_screen != `GS_GAME_OVER)
            $display("[OK] Labyrinth Expedition suspended cleanly.");
        $finish;
    end

endmodule
