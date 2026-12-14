// ============================================================================
// Funger Hardware Engine: Solo Explorer Global Header (battle_defs.vh)
// Definitions for Top-Level States, Battle FSM, Key Commands, Events,
// Items, Limbs, Stances, Archetypes, Map Tiles, and Obstacles.
// ============================================================================

`ifndef BATTLE_DEFS_VH
`define BATTLE_DEFS_VH

// Top-Level Game States (4-bit)
`define GS_TITLE        4'd0
`define GS_DIFFICULTY   4'd1
`define GS_HERO_SELECT  4'd2
`define GS_MAP          4'd3
`define GS_POUCH        4'd4
`define GS_GUIDE        4'd5
`define GS_CHEST_SCREEN 4'd6   // Safe chest loot shown, wait key
`define GS_BATTLE       4'd7
`define GS_VICTORY      4'd8
`define GS_GAME_OVER    4'd9
`define GS_QUIT         4'd10

// Combat Sequencer FSM States (5-bit) - battle_fsm.v
`define B_MENU          5'd0   // Wait for key (main/limb/skill menu)
`define B_HIT_ROLL      5'd1   // Request RNG, wait valid
`define B_HIT_APPLY     5'd2   // Compare rand_pct with limb chance, apply dmg
`define B_SKILL_ROLL    5'd3   // Only for Steal / Moon Howl
`define B_SKILL_APPLY   5'd4   // Apply skill_unit outputs
`define B_POUCH         5'd5   // Pouch open in arena
`define B_FLEE_ROLL     5'd6   // Request RNG for flee
`define B_POST_ACTION   5'd7   // Route no-turn / kill / enemy upkeep
`define B_UPKEEP        5'd8   // Upkeep passives + bleed/poison
`define B_DODGE_ROLL    5'd9   // Request RNG, compare dodge
`define B_COIN_ROLL     5'd10  // Request RNG, r<25 && !disarmed && !guard
`define B_COIN_PROMPT   5'd11  // Wait key (coin cursor)
`define B_COIN_FLIP     5'd12  // Request RNG, compare rand_bit_50
`define B_COIN_SHOW     5'd13  // Wait any key after coin flip result
`define B_STRIKE        5'd14  // Apply enemy strike
`define B_BLEED_ROLL    5'd15  // Request RNG, hero!=8 && r<25 -> bleed
`define B_TURN_END      5'd16  // Clear guard/debuff, dec buffs, regen, turn+1
`define B_DEATH_CHECK   5'd17  // Totem / game over; enemy HP 0 -> loot
`define B_LOOT_ROLL     5'd18  // Request RNG, apply loot_unit
`define B_SPOILS        5'd19  // Wait any key on spoils screen
`define B_END_FLED      5'd20  // Combat over, tile not cleared

// Key Commands (4-bit) - tb_play -> battle_top
`define KEY_NONE        4'd0
`define KEY_UP          4'd1   // w W k
`define KEY_DOWN        4'd2   // s S j
`define KEY_LEFT        4'd3   // a A
`define KEY_RIGHT       4'd4   // d D
`define KEY_CONFIRM     4'd5   // e E space
`define KEY_BACK        4'd6   // b B x X
`define KEY_POUCH       4'd7   // i I
`define KEY_GUIDE       4'd8   // g G
`define KEY_STANCE      4'd9   // z Z
`define KEY_QUIT        4'd10  // q Q, or EOF
`define KEY_NUM         4'd11  // 0..8 (value on key_num)
`define KEY_HARD        4'd12  // h H (difficulty screen)
`define KEY_ANY         4'd13  // Any other key (dismiss prompts)

// Event Codes (7-bit) - battle_top -> tb_play render cues
`define EV_NONE             7'd0
`define EV_MAP_ENTER        7'd1
`define EV_GUIDE_RETURN     7'd2
`define EV_POUCH_RETURN     7'd3
`define EV_WALL             7'd4
`define EV_GATE_LOCKED      7'd5   // arg0 = keys
`define EV_BARRICADE        7'd6
`define EV_SEAL_DISPEL      7'd7
`define EV_SEAL_BURN        7'd8
`define EV_CREVICE_SLIP     7'd9
`define EV_CREVICE_WEDGE    7'd10
`define EV_VAULT_DISARM     7'd11  // arg0 = keys
`define EV_TOTEM_TRAP       7'd12  // arg0 = keys
`define EV_TRAP_HIT         7'd13  // arg0 = keys
`define EV_MIMIC            7'd14
`define EV_CHEST_LOOT       7'd15  // arg0 = x, arg1 = y (which loot: loot_flags)
`define EV_BATTLE_START     7'd16  // arg0 = enemy id
`define EV_EXPLORE          7'd17
`define EV_NASHRAH_FLOAT    7'd18
`define EV_STARVE           7'd19
`define EV_TOTEM_STARVE     7'd20
`define EV_HELP             7'd21
`define EV_RETREAT          7'd22  // arg0 = enemy id
`define EV_SMOKE_BOMB       7'd23  // arg0 = enemy id
`define EV_VICTORY_SPOILS   7'd24  // arg0 = enemy id, arg1 = keys
`define EV_GUARD            7'd30
`define EV_NO_GUARD         7'd31
`define EV_POUCH_NO_TURN    7'd32
`define EV_FLEE_FAIL        7'd33  // arg0 = penalty
`define EV_STANCE           7'd34  // arg0 = new stance
`define EV_HEAD_EXECUTE     7'd35
`define EV_DECAPITATE       7'd36
`define EV_HEAD_HIT         7'd37  // arg0 = dmg, arg1 = head hp
`define EV_HEAD_MISS        7'd38
`define EV_TORSO_HIT        7'd39  // arg0 = dmg
`define EV_TORSO_MISS       7'd40
`define EV_DISARM           7'd41
`define EV_RARM_HIT         7'd42  // arg0 = dmg
`define EV_RARM_MISS        7'd43
`define EV_GUARD_BREAK      7'd44
`define EV_LARM_HIT         7'd45  // arg0 = dmg
`define EV_LARM_MISS        7'd46
`define EV_LEGS_SEVER       7'd47
`define EV_LEGS_HIT         7'd48  // arg0 = dmg
`define EV_LEGS_MISS        7'd49
`define EV_SKILL            7'd50  // arg0 = {2'b00, hero[3:0], idx[1:0]}, arg1 = dmg/extra
`define EV_SKILL_FAIL       7'd51  // arg0 = hero
`define EV_DODGE            7'd52
`define EV_COIN_PARRY       7'd53
`define EV_COIN_FAIL        7'd54  // arg0 = dmg
`define EV_ENEMY_HIT        7'd55  // arg0 = dmg
`define EV_ENEMY_HIT_BLEED  7'd56  // arg0 = dmg
`define EV_TOTEM_REVIVE     7'd57
`define EV_ITEM_USED        7'd60  // arg0 = slot, arg1 = amount (heal/hunger)
`define EV_ITEM_OVERDOSE    7'd61  // arg0 = slot
`define EV_ITEM_REFUSED     7'd62  // arg0 = slot (Nas'hrah)
`define EV_ITEM_EMPTY       7'd63  // arg0 = slot
`define EV_KEY_INFO         7'd64  // arg0 = keys

// Killer IDs for Game Over Screen (6-bit)
`define KILLER_TRAP         6'd62
`define KILLER_STARVATION   6'd63

// Action Encodings (2-bit) - damage_alu
`define ACTION_NONE         2'b00
`define ACTION_ATTACK       2'b01
`define ACTION_DEFEND       2'b10
`define ACTION_ITEM_OR_FLEE 2'b11

// Solo Pouch Items (4-bit) - slot order = pouch order
`define ITEM_NONE           4'd0
`define ITEM_POPPY          4'd1   // Poppy Flower (+50/+30 HP)
`define ITEM_HERB           4'd2   // Medicinal Herb (+120/+75 HP, +15 Mind)
`define ITEM_MARIJUANA      `ITEM_HERB      // Legacy alias
`define ITEM_MEDICINAL      `ITEM_HERB      // Canonical alias
`define ITEM_KEY            4'd3   // Runic Dungeon Key (3 needed for Gate)
`define ITEM_BREAD          4'd4   // Moldy Bread (-40 Hunger)
`define ITEM_MEAT           4'd5   // Dried Meat (-60 Hunger, +20/+40 HP)
`define ITEM_VIAL           4'd6   // Alchemical Vial (+35 Mind, -25 Tox)
`define ITEM_ALE            `ITEM_VIAL      // Legacy alias
`define ITEM_TOTEM          4'd7   // Totem of Undying (full restore / auto-revive)
`define ITEM_NORMAL         `ITEM_POPPY     // Backward compatibility alias
`define ITEM_STRONG         `ITEM_HERB      // Backward compatibility alias

// Targetable Body Parts (3-bit) - Unified ALU & Engine Mapping
`define LIMB_TORSO          3'd0   // Torso (95% Hit | Core vitals | 1.0x baseline)
`define LIMB_HEAD           3'd1   // Head (25% Hit | LETHAL Decapitation | 1.5x crit)
`define LIMB_ARM_R          3'd2   // Right Arm (80% Hit | Weapon arm | Disarms ATK)
`define LIMB_ARM_L          3'd3   // Left Arm (80% Hit | Shield/Offhand | Breaks Guard)
`define LIMB_LEGS           3'd4   // Legs (85% Hit | Mobility | Forces Crawling)
`define LIMB_LEG_R          3'd4   // Alias for Right Leg
`define LIMB_LEG_L          3'd4   // Alias for Left Leg

// Coin Flip Choices (1-bit)
`define COIN_HEADS          1'b0   // Heads (Sylvian Face)
`define COIN_TAILS          1'b1   // Tails (Gro-goroth Face)

// Map Tile Types (3-bit)
`define TILE_WALL           3'd0   // Green Labyrinth Wall
`define TILE_PATH           3'd1   // Open Pathway with Grid Dots
`define TILE_MONSTER        3'd2   // 'M' Purple Monster Encounter Zone
`define TILE_CHEST          3'd3   // 'C' Brown Chest (25% Mimic once)
`define TILE_GATE           3'd4   // 'G' Cyan Dungeon Exit Gate (requires 3 Keys)
`define TILE_CLEARED        3'd5   // Cleared Tile (opened / defeated, no respawn)

// Map Dimensions
`define MAP_HEIGHT          20
`define MAP_WIDTH           36

// Monster Sprite Orientation (Direction)
`define DIR_LEFT            1'b0   // Opponent Monster (Faces Left)
`define DIR_RIGHT           1'b1   // Active Character (Faces Right)

// Tactical Stances (2-bit) - Hardware Stance Coprocessor
`define STANCE_BALANCED     2'd0   // Neutral standard stance
`define STANCE_BERSERK      2'd1   // +25% ATK, -25% DEF
`define STANCE_IRON_GUARD   2'd2   // +50% DEF, -12.5% ATK, HP regen per turn
`define STANCE_AGILE        2'd3   // +25% Evasion, +25% Flee probability

// Monster Archetypes (2-bit) - 4 Pillar System
`define ARCHETYPE_NORMAL    2'd0   // Standard physical combatant
`define ARCHETYPE_SPECTRAL  2'd1   // Ghost/Spirit: weak to Occult Magic
`define ARCHETYPE_ARMORED   2'd2   // Stone/Iron Titan: weak to Holy Smite & Magic
`define ARCHETYPE_TERROR    2'd3   // Eldritch Horror: Aura drains Mind

// Role-Locked Exploration Obstacles (3-bit)
`define OBSTACLE_NONE       3'd0
`define OBSTACLE_MIMIC      3'd1   // Mimic Chest
`define OBSTACLE_BARRICADE  3'd2   // Iron Barricade
`define OBSTACLE_SEAL       3'd3   // Hexen Magic Seal
`define OBSTACLE_CRAWLSPACE 3'd4   // Narrow Crevice

`endif // BATTLE_DEFS_VH
