// ============================================================================
// Solo-RTL Interface Definitions (FIX_PLAN_CODE_solo_rtl.md §4.0.1, §4.1.2-4.1.4)
// Guarded so Member 1's battle_defs.vh definitions take precedence when merged.
// ============================================================================

`ifndef SOLO_RTL_DEFS_VH
`define SOLO_RTL_DEFS_VH

// Top-level Solo Game States (4-bit, §4.0.1)
`ifndef GS_TITLE
`define GS_TITLE        4'd0
`define GS_DIFFICULTY   4'd1
`define GS_HERO_SELECT  4'd2
`define GS_MAP          4'd3
`define GS_POUCH        4'd4
`define GS_GUIDE        4'd5
`define GS_CHEST_SCREEN 4'd6
`define GS_BATTLE       4'd7
`define GS_VICTORY      4'd8
`define GS_GAME_OVER    4'd9
`define GS_QUIT         4'd10
`endif

// Key Commands (4-bit, §4.1.2)
`ifndef KEY_NONE
`define KEY_NONE        4'd0
`define KEY_UP          4'd1
`define KEY_DOWN        4'd2
`define KEY_LEFT        4'd3
`define KEY_RIGHT       4'd4
`define KEY_CONFIRM     4'd5
`define KEY_BACK        4'd6
`define KEY_POUCH       4'd7
`define KEY_GUIDE       4'd8
`define KEY_STANCE      4'd9
`define KEY_QUIT        4'd10
`define KEY_NUM         4'd11
`define KEY_HARD        4'd12
`define KEY_ANY         4'd13
`endif

// Event Codes (7-bit, §4.1.3)
`ifndef EV_NONE
`define EV_NONE            7'd0
`define EV_MAP_ENTER       7'd1
`define EV_GUIDE_RETURN    7'd2
`define EV_POUCH_RETURN    7'd3
`define EV_WALL            7'd4
`define EV_GATE_LOCKED     7'd5
`define EV_BARRICADE       7'd6
`define EV_SEAL_DISPEL     7'd7
`define EV_SEAL_BURN       7'd8
`define EV_CREVICE_SLIP    7'd9
`define EV_CREVICE_WEDGE   7'd10
`define EV_VAULT_DISARM    7'd11
`define EV_TOTEM_TRAP      7'd12
`define EV_TRAP_HIT        7'd13
`define EV_MIMIC           7'd14
`define EV_CHEST_LOOT      7'd15
`define EV_BATTLE_START    7'd16
`define EV_EXPLORE         7'd17
`define EV_NASHRAH_FLOAT   7'd18
`define EV_STARVE          7'd19
`define EV_TOTEM_STARVE    7'd20
`define EV_HELP            7'd21
`define EV_RETREAT         7'd22
`define EV_SMOKE_BOMB      7'd23
`define EV_VICTORY_SPOILS  7'd24
`define EV_GUARD           7'd30
`define EV_NO_GUARD        7'd31
`define EV_POUCH_NO_TURN   7'd32
`define EV_FLEE_FAIL       7'd33
`define EV_STANCE          7'd34
`define EV_HEAD_EXECUTE    7'd35
`define EV_DECAPITATE      7'd36
`define EV_HEAD_HIT        7'd37
`define EV_HEAD_MISS       7'd38
`define EV_TORSO_HIT       7'd39
`define EV_TORSO_MISS      7'd40
`define EV_DISARM          7'd41
`define EV_RARM_HIT        7'd42
`define EV_RARM_MISS       7'd43
`define EV_GUARD_BREAK     7'd44
`define EV_LARM_HIT        7'd45
`define EV_LARM_MISS       7'd46
`define EV_LEGS_SEVER      7'd47
`define EV_LEGS_HIT        7'd48
`define EV_LEGS_MISS       7'd49
`define EV_SKILL           7'd50
`define EV_SKILL_FAIL      7'd51
`define EV_DODGE           7'd52
`define EV_COIN_PARRY      7'd53
`define EV_COIN_FAIL       7'd54
`define EV_ENEMY_HIT       7'd55
`define EV_ENEMY_HIT_BLEED 7'd56
`define EV_TOTEM_REVIVE    7'd57
`define EV_ITEM_USED       7'd60
`define EV_ITEM_OVERDOSE   7'd61
`define EV_ITEM_REFUSED    7'd62
`define EV_ITEM_EMPTY      7'd63
`define EV_KEY_INFO        7'd64
`endif

// Loot Flag Bit Indices (§4.1.4)
`ifndef LOOT_BIT_BOSS_KEY
`define LOOT_BIT_BOSS_KEY      0
`define LOOT_BIT_ELITE_KEY     1
`define LOOT_BIT_ELITE_BOUNTY  2
`define LOOT_BIT_KEY_25        3
`define LOOT_BIT_BREAD         4
`define LOOT_BIT_POPPY         5
`define LOOT_BIT_PITY_KEY      6

`define CHEST_BIT_KEY          0
`define CHEST_BIT_BREAD_MEAT   1
`define CHEST_BIT_HERB_VIAL    2
`define CHEST_BIT_POPPY2       3
`endif

`endif // SOLO_RTL_DEFS_VH
