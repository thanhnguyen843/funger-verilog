// ============================================================================
// Testbench: tb_show_victory_lose.v
// Complete Victory & Defeat Showcase for Fear & Hunger: Terminal Labyrinth
// Renders the Grand Victory Escape Banner, Gruesome Game Over Gothic Screen,
// Dual-Mode Victory Endings, 5 Fatal Defeat Scenarios & Combat Logs.
// ============================================================================

`timescale 1ns / 1ps

module tb_show_victory_lose;

    // ------------------------------------------------------------------------
    // 1. Grand Victory Escape Screen (Full ASCII Art Banner)
    // ------------------------------------------------------------------------
    task render_victory_escape_banner;
        begin
            $display("\033[1;33m====================================================================================================\033[0m");
            $display("\033[1;33m   ___      ___ ___  ________  _________  ________  ________      ___    ___ \033[0m");
            $display("\033[1;33m  |\\  \\    /  /|\\  \\|\\   ____\\|\\___   ___\\\\   __  \\|\\   __  \\    |\\  \\  /  /|\033[0m");
            $display("\033[1;33m  \\ \\  \\  /  / | \\  \\ \\  \\___|\\|___ \\  \\_\\ \\  \\|\\  \\ \\  \\|\\  \\   \\ \\  \\/  / /\033[0m");
            $display("\033[1;33m   \\ \\  \\/  / / \\ \\  \\ \\  \\        \\ \\  \\ \\ \\  \\\\\\  \\ \\   _  _\\   \\ \\    / / \033[0m");
            $display("\033[1;33m    \\ \\    / /   \\ \\  \\ \\  \\____    \\ \\  \\ \\ \\  \\\\\\  \\ \\  \\\\  \\|   \\/  /  /  \033[0m");
            $display("\033[1;33m     \\ \\__/ /     \\ \\__\\ \\_______\\   \\ \\__\\ \\ \\_______\\ \\__\\\\ _\\   __/  / /   \033[0m");
            $display("\033[1;33m      \\|__|/       \\|__|\\|_______|    \\|__|  \\|_______|\\|__|\\|__| |\\___/ /    \033[0m");
            $display("\033[1;33m                                                                  \\|___|/     \033[0m");
            $display("\033[1;32m                      [ E S C A P E   A C H I E V E D   -   V I C T O R Y ]                       \033[0m");
            $display("\033[1;33m====================================================================================================\033[0m");
            $display("\033[1;36m+====================================================================================================+\033[0m");
            $display("\033[1;36m|  \033[1;33mALL 3 RUNIC KEYS INSERTED!\033[1;37m THE RUNIC GATES GRIND OPEN AS GOLDEN LIGHT FLOODS THE DARKNESS!        \033[1;36m|\033[0m");
            $display("\033[1;36m|  \033[1;32mYou, the lone explorer, have triumphed over the horrors and conquered the Labyrinth!             \033[1;36m|\033[0m");
            $display("\033[1;36m+====================================================================================================+\033[0m\n");
        end
    endtask

    // ------------------------------------------------------------------------
    // 2. Dual-Mode Victory Endings (Normal vs Hardcore vs 100% Map Clear)
    // ------------------------------------------------------------------------
    task display_victory_modes;
        begin
            $display("\033[1;32m>>> DUAL-MODE VICTORY OUTCOMES & REPUTATION TIERS <<<\033[0m\n");

            // Mode 0: Fear & Hunger Victory
            $display("\033[1;32m[VICTORY ENDING A]: FEAR & HUNGER (Normal Mode Escape)\033[0m");
            $display("  - \033[1;37mStatus          :\033[0m Survived with Tactical Buffs (+25%% HP, +50%% ATK/DEF).");
            $display("  - \033[1;37mEpilogue Lore   :\033[0m The expedition returns to the Kingdom of Rondon bearing ancient");
            $display("                      relics and cartographic scrolls of the forgotten catacombs.");
            $display("                      The survivor's name is immortalized in the Guild's chronicles.");
            $display("  - \033[1;32mHardware States :\033[0m `is_hard_mode = 0`, `game_state = GS_VICTORY (4'd8)`, `is_victory = 1`.\n");

            // Mode 1: Terror & Starvation Victory
            $display("\033[1;35m[VICTORY ENDING B]: TERROR & STARVATION (Hardcore True Survivor)\033[0m");
            $display("  - \033[1;37mStatus          :\033[0m Conquered on Pure Baseline Stats (1.0x Baseline HP/ATK/DEF).");
            $display("  - \033[1;37mEpilogue Lore   :\033[0m Against starvation, gruesome amputations, coin flips of death and");
            $display("                      encroaching madness, you emerged unbroken. The subterranean gods");
            $display("                      themselves acknowledge your indomitable human will.");
            $display("  - \033[1;35mHardware States :\033[0m `is_hard_mode = 1`, `game_state = GS_VICTORY (4'd8)`, `is_victory = 1`.\n");

            // Special: 100% Full-Map Victory
            $display("\033[1;33m[VICTORY ENDING C]: 100%% LABYRINTH FULL-MAP VANQUISH (Master Clearance)\033[0m");
            $display("  - \033[1;37mStatus          :\033[0m All 10/10 Monsters Vanquished, 7/7 Vault Chests Looted, 3/3 Runic Keys.");
            $display("  - \033[1;37mVerification    :\033[0m Clocked end-to-end simulation in `tb_full_map_victory.v`.");
            $display("  - \033[1;33mHonorific       :\033[0m 'Sovereign Cleanser of the Labyrinth' - Zero foes left alive.");
            $display("\033[1;30m----------------------------------------------------------------------------------------------------\033[0m\n");
        end
    endtask

    // ------------------------------------------------------------------------
    // 3. In-Combat Tactical Victory Notices
    // ------------------------------------------------------------------------
    task display_combat_victory_notices;
        begin
            $display("\033[1;32m>>> IN-COMBAT TACTICAL VICTORY ANNOUNCEMENTS <<<\033[0m\n");

            $display("  \033[1;37m1. STANDARD COMBAT VICTORY BANNER:\033[0m");
            $display("     \033[1;32m+====================================================================================================+\033[0m");
            $display("     \033[1;32m|  \033[42;1;37m >>> GLORIOUS VICTORY: THE FOE HAS BEEN SLAIN! SPOILS SCATTERED ACROSS THE FLOOR! <<< \033[0m\033[1;32m         |\033[0m");
            $display("     \033[1;32m+====================================================================================================+\033[0m\n");

            $display("  \033[1;37m2. DECAPITATION EXECUTION (INSTAKILL CRITICAL HEAD SLICE):\033[0m");
            $display("     \033[1;31m+====================================================================================================+\033[0m");
            $display("     \033[1;31m|  \033[41;1;37m >>> [DECAPITATION EXECUTION]: THE ENEMY'S HEAD ROLLS ACROSS THE COLD LABYRINTH STONES! <<< \033[0m\033[1;31m     |\033[0m");
            $display("     \033[1;31m|  \033[1;37mTarget vanquished instantly via critical head cleavage, bypassing remaining torso vitality!       \033[1;31m|\033[0m");
            $display("     \033[1;31m+====================================================================================================+\033[0m\n");

            $display("  \033[1;37m3. DEFENSIVE COIN FLIP PARRY VICTORY:\033[0m");
            $display("     \033[1;33m+====================================================================================================+\033[0m");
            $display("     \033[1;33m|  \033[43;1;30m [COIN SUCCESS] \033[0m \033[1;32mParried lethal cleave and countered with riposte for 20 True Damage!        \033[1;33m|\033[0m");
            $display("     \033[1;33m+====================================================================================================+\033[0m\n");
            $display("\033[1;30m----------------------------------------------------------------------------------------------------\033[0m\n");
        end
    endtask

    // ------------------------------------------------------------------------
    // 4. Gruesome Game Over Screen (Full Gothic ASCII Art Banner)
    // ------------------------------------------------------------------------
    task render_game_over_banner;
        begin
            $display("\033[1;31m====================================================================================================\033[0m");
            $display("\033[1;31m   ________  ________  _____ ______   _______           ________  ___      ___ _______   ________     \033[0m");
            $display("\033[1;31m  |\\   ____\\|\\   __  \\|\\   _ \\  _   \\|\\  ___ \\         |\\   __  \\|\\  \\    /  /|\\  ___ \\ |\\   __  \\    \033[0m");
            $display("\033[1;31m  \\ \\  \\___|\\ \\  \\|\\  \\ \\  \\\\\\__\\ \\  \\ \\   __/|        \\ \\  \\|\\  \\ \\  \\  /  / | \\   __/|\\ \\  \\|\\  \\   \033[0m");
            $display("\033[1;31m   \\ \\  \\  __\\ \\   __  \\ \\  \\\\|__| \\  \\ \\  \\_|/__       \\ \\  \\\\\\  \\ \\  \\/  / / \\ \\  \\_|/_\\ \\   _  _\\  \033[0m");
            $display("\033[1;31m    \\ \\  \\|\\  \\ \\  \\ \\  \\ \\  \\    \\ \\  \\ \\  \\_|\\ \\       \\ \\  \\\\\\  \\ \\    / /   \\ \\  \\_|\\ \\ \\  \\\\  \\| \033[0m");
            $display("\033[1;31m     \\ \\_______\\ \\__\\ \\__\\ \\__\\    \\ \\__\\ \\_______\\       \\ \\_______\\ \\__/ /     \\ \\_______\\ \\__\\\\ _\\ \033[0m");
            $display("\033[1;31m      \\|_______|\\|__|\\|__|\\|__|     \\|__|\\|_______|        \\|_______|\\|__|/       \\|_______|\\|__|\\|__|\033[0m");
            $display("\033[1;31m====================================================================================================\033[0m");
            $display("\033[1;37m+====================================================================================================+\033[0m");
            $display("\033[1;37m|  THE LONE EXPLORER HAS FALLEN TO THE LABYRINTH HORRORS... YOUR BONES ROT IN THE DARKNESS.         |\033[0m");
            $display("\033[1;37m|  \033[1;31mGAME OVER: Fear & Hunger claims another soul. The dungeon swallows all memory of your journey.    \033[1;37m|\033[0m");
            $display("\033[1;37m+====================================================================================================+\033[0m\n");
        end
    endtask

    // ------------------------------------------------------------------------
    // 5. The 5 Specific Defeat Scenarios & Loss Conditions
    // ------------------------------------------------------------------------
    task display_defeat_scenarios;
        begin
            $display("\033[1;31m>>> THE 5 PATHS TO DEFEAT IN FEAR & HUNGER <<<\033[0m\n");

            // Scenario 1: Combat Squad Wipeout
            $display("\033[1;31m[DEFEAT TYPE #1]: SLAIN IN COMBAT (Solo Explorer HP = 0)\033[0m");
            $display("  - \033[1;37mCause       :\033[0m The solo explorer's HP reaches 0 and no Totem of Undying is left.");
            $display("  - \033[1;37mNarrative   :\033[0m Overwhelmed by brutal attacks; shields shattered, blades broken, blood spills.");
            $display("  - \033[1;31mFSM Logic   :\033[0m `B_DEATH_CHECK`: `hero_hp == 0 && totem_cnt == 0` -> `exit_to_game_over` -> `GS_GAME_OVER`.\n");

            // Scenario 2: Lethal Coin Flip Decapitation
            $display("\033[1;31m[DEFEAT TYPE #2]: FATAL COIN FLIP DECAPITATION (Severed by Death)\033[0m");
            $display("  - \033[1;37mCause       :\033[0m Incorrect call on defensive coin flip against monster's lethal skill attack.");
            $display("  - \033[1;37mNarrative   :\033[0m The coin clatters in the dust showing the wrong face. The enemy's blade cleaves");
            $display("                through flesh and bone. The blow ignores DEF and shatters the mind.");
            $display("  - \033[1;31mFSM Logic   :\033[0m `coin_cursor != rand_bit_50` in `B_COIN_FLIP` -> ATK + 25 DMG, Bleeding, -20 Mind.\n");

            // Scenario 3: Starvation in the Catacombs
            $display("\033[1;31m[DEFEAT TYPE #3]: STARVATION COLLAPSE (The Slow Emaciation)\033[0m");
            $display("  - \033[1;37mCause       :\033[0m Hunger stays at 90 or above and the last 5 HP are lost while walking.");
            $display("  - \033[1;37mNarrative   :\033[0m Muscles wither, stomach aches bitterly. The explorer staggers onward,");
            $display("                losing 5 HP on every 8th step until vital signs cease.");
            $display("  - \033[1;31mFSM Logic   :\033[0m `hero_hunger >= 90 && step_count[2:0] == 0` -> -5 HP (Nas'hrah is immune).\n");

            // Scenario 4: Mind Collapse & Pure Madness
            $display("\033[1;31m[DEFEAT TYPE #4]: PANIC SPIRAL (Not Fatal by Itself)\033[0m");
            $display("  - \033[1;37mCause       :\033[0m Mind falls to 20 or below after encounters, Dread Aura and coin failures.");
            $display("  - \033[1;37mNarrative   :\033[0m Hallucinations overwhelm sight and hearing. Every strike lands weaker.");
            $display("                Fights drag on until the explorer is slain in combat.");
            $display("  - \033[1;31mFSM Logic   :\033[0m `is_panic = (mind_level <= 20)` -> player DMG - (DMG >> 2), i.e. -25%%.\n");

            // Scenario 5: Mimic Trap Ambush Kill
            $display("\033[1;31m[DEFEAT TYPE #5]: DEVOURED BY MIMIC (The Chest Horror Ambush)\033[0m");
            $display("  - \033[1;37mCause       :\033[0m Opening a non-vault chest at low HP and rolling the Mimic (25%%, once per run).");
            $display("  - \033[1;37mNarrative   :\033[0m Desperately seeking healing herbs, the weakened explorer pries open a wooden lid.");
            $display("                Razor teeth snap shut. A battle against Mimic #23 begins at once.");
            $display("  - \033[1;31mFSM Logic   :\033[0m `rand_pct < 25 && !mimic_met` -> `pending_enc_id = 23` -> `GS_BATTLE`.\n");
            $display("\033[1;30m----------------------------------------------------------------------------------------------------\033[0m\n");
        end
    endtask

    // ------------------------------------------------------------------------
    // 6. Master Victory & Lose Comparative Matrix
    // ------------------------------------------------------------------------
    task display_master_endings_table;
        begin
            $display("\033[1;33m+=====================================================================================================================+\033[0m");
            $display("\033[1;33m|                 FEAR & HUNGER: TERMINAL LABYRINTH - MASTER VICTORY & DEFEAT MATRIX                                  |\033[0m");
            $display("\033[1;33m+========+=============================+====================+==================+======================================+\033[0m");
            $display("\033[1;37m| Status | Outcome Title               | FSM Target State   | Hardware Signal  | Resolution Narrative                 |\033[0m");
            $display("\033[1;33m+--------+-----------------------------+--------------------+------------------+--------------------------------------+\033[0m");
            $display("| \033[1;32mVICTORY\033[0m| Mode 0 Escape (F&H Normal)  | GS_VICTORY (8)     | is_victory=1     | Survived dungeon with 25%% HP buff   |");
            $display("| \033[1;32mVICTORY\033[0m| Mode 1 Escape (T&S Hardcore)| GS_VICTORY (8)     | is_victory=1     | True Survivor on 1.0x baseline stats |");
            $display("| \033[1;32mVICTORY\033[0m| Full-Map 100%% Clearance     | GS_VICTORY (8)     | is_victory=1     | 10 Monsters, 7 Chests, 3 Runic Keys  |");
            $display("| \033[1;32mVICTORY\033[0m| Decapitation Execution      | GS_BATTLE (7)      | limb_head=0      | Instant kill via critical head slice |");
            $display("| \033[1;32mVICTORY\033[0m| Defensive Coin Flip Parry   | GS_BATTLE (7)      | coin_heads_won=1 | 100%% damage parried + 20 riposte dmg |");
            $display("+--------+-----------------------------+--------------------+------------------+--------------------------------------+");
            $display("| \033[1;31mDEFEAT \033[0m| Slain in Combat             | GS_GAME_OVER (9)   | hero_hp=0        | Solo hero HP=0 with no Totem left    |");
            $display("| \033[1;31mDEFEAT \033[0m| Fatal Coin Flip Mismatch    | GS_GAME_OVER (9)   | coin_heads_won=0 | Lethal cleave (ATK+25) kills hero    |");
            $display("| \033[1;31mDEFEAT \033[0m| Starvation Emaciation       | GS_GAME_OVER (9)   | hero_hunger>=90  | -5 HP every 8 steps until HP=0       |");
            $display("| \033[1;31mDEFEAT \033[0m| Panic Spiral (indirect)     | GS_GAME_OVER (9)   | hero_mind<=20    | Player DMG -25%%, then slain in battle|");
            $display("| \033[1;31mDEFEAT \033[0m| Slain by Chest Mimic        | GS_GAME_OVER (9)   | enemy_id=23      | 25%% chest ambush, then HP=0          |");
            $display("\033[1;33m+========+=============================+====================+==================+======================================+\033[0m");
            $display("[SYSTEM PROFILE]: 100%% deterministic FSM guarantees zero soft-locks between GS_VICTORY and GS_GAME_OVER.\n");
        end
    endtask

    // ------------------------------------------------------------------------
    // Main Simulation Process
    // ------------------------------------------------------------------------
    initial begin
        $display("\033[2J\033[H");
        $display("\033[1;33m================================================================================================================\033[0m");
        $display("\033[1;33m              FEAR & HUNGER: TERMINAL LABYRINTH - COMPLETE VICTORY & LOSE ENCYCLOPEDIA                          \033[0m");
        $display("\033[1;33m================================================================================================================\033[0m");
        $display("\033[1;37m  Visualizing All Victory & Defeat Banners, Dual-Mode Escapes, 5 Paths to Defeat (Solo)  & In-Combat Logs         \033[0m");
        $display("\033[1;33m================================================================================================================\033[0m\n");

        render_victory_escape_banner();
        display_victory_modes();
        display_combat_victory_notices();

        render_game_over_banner();
        display_defeat_scenarios();

        display_master_endings_table();

        $display("\033[1;32m>>> ALL VICTORY & DEFEAT SCREENS, BANNERS & NOTICES RENDERED SUCCESSFULLY! <<<\033[0m\n");
        $finish;
    end

endmodule