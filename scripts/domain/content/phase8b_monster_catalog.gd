class_name Phase8BMonsterCatalog
extends RefCounted

## Phase8BMonsterCatalog
## Otoritas katalog data-driven Phase 8B (Pure Domain Layer):
## - 5 Basic Monster Families (Goblin, Skeleton, Orc, Golem, Bat)
## - 5 Elite Monsters (Goblin Warlord, Skeleton Knight, Orc Berserker, Crystal Golem, Bloodwing Bat)
## - 1 Boss: Dullahan — The Headless Knight (Skeleton Family, di luar Threat Budget)
## - 90% Basic / 10% Elite Threat Budget allocator (single family per wave)
## - Temporary Skeleton Boss Wave sample builder (Wave 1-100 progression tetap Phase 8D)
## Bebas dari dependensi Node, SceneTree, UI, dan file I/O.

const ContentIdScript = preload("res://scripts/domain/content/content_id.gd")
const MonsterTaxonomyScript = preload("res://scripts/domain/content/monster_taxonomy.gd")
const EnemyContentDataScript = preload("res://scripts/domain/content/enemy_content_data.gd")
const BossContentDataScript = preload("res://scripts/domain/content/boss_content_data.gd")
const WaveContentDataScript = preload("res://scripts/domain/content/wave_content_data.gd")
const ContentRegistryScript = preload("res://scripts/domain/content/content_registry.gd")

# Canonical Phase 8B Content IDs
const ID_GOBLIN: String = "enemy.goblin"
const ID_SKELETON: String = "enemy.skeleton"
const ID_ORC: String = "enemy.orc"
const ID_GOLEM: String = "enemy.golem"
const ID_BAT: String = "enemy.bat"

const ID_GOBLIN_WARLORD: String = "enemy.goblin_warlord"
const ID_SKELETON_KNIGHT: String = "enemy.skeleton_knight"
const ID_ORC_BERSERKER: String = "enemy.orc_berserker"
const ID_CRYSTAL_GOLEM: String = "enemy.crystal_golem"
const ID_BLOODWING_BAT: String = "enemy.bloodwing_bat"

const ID_BOSS_DULLAHAN: String = "boss.dullahan"

# Basic / Elite Threat Budget Split (LOCKED 90% : 10%)
const BASIC_THREAT_RATIO: float = 0.90
const ELITE_THREAT_RATIO: float = 0.10


## Membangun daftar 5 Basic Monster Phase 8B sesuai tabel stat terkunci
static func build_basic_monsters() -> Array:
	return [
		EnemyContentDataScript.new(
			ID_GOBLIN,
			"Goblin",
			"BASIC_GROUND",
			{"hp": 25, "atk": 5, "def": 0, "mdef": 0, "aspd": 1.15, "range": 1, "speed_label": MonsterTaxonomyScript.SPEED_FAST},
			{"move_speed_ticks": 1, "speed_label": MonsterTaxonomyScript.SPEED_FAST, "lane_behavior": "PERSISTENT_LANE", "approach_distance": 2, "can_bypass_frontline": false},
			{"target_priority": MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL, "attack_pattern": "MELEE_STANDARD", "range_type": "MELEE", "structure_damage_multiplier": 1.0},
			[], # Basic Monster Trait = NONE
			1.0,
			{"monster_core_type": MonsterTaxonomyScript.CORE_BASIC, "monster_core_per_unit": 1, "monster_material_id": "material.goblin_ear", "monster_material_weight": 0.5, "gold_bonus": 0},
			"GOBLIN_SWARM",
			{"phase": "8B", "speed_text": "Cepat"},
			MonsterTaxonomyScript.FAMILY_GOBLIN,
			MonsterTaxonomyScript.TYPE_HUMANOID,
			MonsterTaxonomyScript.CLASS_BASIC,
			MonsterTaxonomyScript.MOVEMENT_GROUND,
			[]
		),
		EnemyContentDataScript.new(
			ID_SKELETON,
			"Skeleton",
			"BASIC_GROUND",
			{"hp": 40, "atk": 7, "def": 4, "mdef": 3, "aspd": 0.85, "range": 2, "speed_label": MonsterTaxonomyScript.SPEED_MEDIUM},
			{"move_speed_ticks": 2, "speed_label": MonsterTaxonomyScript.SPEED_MEDIUM, "lane_behavior": "PERSISTENT_LANE", "approach_distance": 2, "can_bypass_frontline": false},
			{"target_priority": MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL, "attack_pattern": "MELEE_REACH", "range_type": "MELEE", "structure_damage_multiplier": 1.0},
			[], # Basic Monster Trait = NONE
			1.5,
			{"monster_core_type": MonsterTaxonomyScript.CORE_BASIC, "monster_core_per_unit": 1, "monster_material_id": "material.skeleton_bone", "monster_material_weight": 0.5, "gold_bonus": 0},
			"",
			{"phase": "8B", "speed_text": "Sedang"},
			MonsterTaxonomyScript.FAMILY_SKELETON,
			MonsterTaxonomyScript.TYPE_UNDEAD,
			MonsterTaxonomyScript.CLASS_BASIC,
			MonsterTaxonomyScript.MOVEMENT_GROUND,
			[]
		),
		EnemyContentDataScript.new(
			ID_ORC,
			"Orc",
			"BASIC_GROUND",
			{"hp": 90, "atk": 15, "def": 7, "mdef": 2, "aspd": 0.75, "range": 2, "speed_label": MonsterTaxonomyScript.SPEED_MEDIUM_SLOW},
			{"move_speed_ticks": 3, "speed_label": MonsterTaxonomyScript.SPEED_MEDIUM_SLOW, "lane_behavior": "PERSISTENT_LANE", "approach_distance": 2, "can_bypass_frontline": false},
			{"target_priority": MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL, "attack_pattern": "MELEE_HEAVY", "range_type": "MELEE", "structure_damage_multiplier": 1.0},
			[], # Basic Monster Trait = NONE
			3.0,
			{"monster_core_type": MonsterTaxonomyScript.CORE_BASIC, "monster_core_per_unit": 1, "monster_material_id": "material.orc_fang", "monster_material_weight": 0.5, "gold_bonus": 0},
			"ORC_FRONTLINE",
			{"phase": "8B", "speed_text": "Sedang-Lambat"},
			MonsterTaxonomyScript.FAMILY_ORC,
			MonsterTaxonomyScript.TYPE_HUMANOID,
			MonsterTaxonomyScript.CLASS_BASIC,
			MonsterTaxonomyScript.MOVEMENT_GROUND,
			[]
		),
		EnemyContentDataScript.new(
			ID_GOLEM,
			"Golem",
			"BASIC_GROUND",
			{"hp": 200, "atk": 18, "def": 15, "mdef": 3, "aspd": 0.40, "range": 1, "speed_label": MonsterTaxonomyScript.SPEED_VERY_SLOW},
			{"move_speed_ticks": 4, "speed_label": MonsterTaxonomyScript.SPEED_VERY_SLOW, "lane_behavior": "PERSISTENT_LANE", "approach_distance": 2, "can_bypass_frontline": false},
			{"target_priority": MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL, "attack_pattern": "MELEE_CRUSH", "range_type": "MELEE", "structure_damage_multiplier": 1.0},
			[], # Basic Monster Trait = NONE
			6.0,
			{"monster_core_type": MonsterTaxonomyScript.CORE_BASIC, "monster_core_per_unit": 1, "monster_material_id": "material.golem_stone", "monster_material_weight": 0.5, "gold_bonus": 0},
			"TROLL_TANK",
			{"phase": "8B", "speed_text": "Sangat Lambat"},
			MonsterTaxonomyScript.FAMILY_GOLEM,
			MonsterTaxonomyScript.TYPE_CONSTRUCT,
			MonsterTaxonomyScript.CLASS_BASIC,
			MonsterTaxonomyScript.MOVEMENT_GROUND,
			[]
		),
		EnemyContentDataScript.new(
			ID_BAT,
			"Bat",
			"BASIC_AIR",
			{"hp": 20, "atk": 5, "def": 0, "mdef": 0, "aspd": 1.25, "range": 1, "speed_label": MonsterTaxonomyScript.SPEED_VERY_FAST},
			{"move_speed_ticks": 1, "speed_label": MonsterTaxonomyScript.SPEED_VERY_FAST, "lane_behavior": "PERSISTENT_LANE", "approach_distance": 2, "can_bypass_frontline": false},
			{"target_priority": MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL, "attack_pattern": "AERIAL_STRIKE", "range_type": "MELEE", "structure_damage_multiplier": 1.0},
			[], # Basic Monster Trait = NONE
			1.5,
			{"monster_core_type": MonsterTaxonomyScript.CORE_BASIC, "monster_core_per_unit": 1, "monster_material_id": "material.bat_wing", "monster_material_weight": 0.5, "gold_bonus": 0},
			"FLYING_BYPASS",
			{"phase": "8B", "speed_text": "Sangat Cepat"},
			MonsterTaxonomyScript.FAMILY_BAT,
			MonsterTaxonomyScript.TYPE_BEAST,
			MonsterTaxonomyScript.CLASS_BASIC,
			MonsterTaxonomyScript.MOVEMENT_AIR,
			[]
		)
	]


## Membangun daftar 5 Elite Monster Phase 8B sesuai tabel stat & traits terkunci
static func build_elite_monsters() -> Array:
	return [
		EnemyContentDataScript.new(
			ID_GOBLIN_WARLORD,
			"Goblin Warlord",
			"ELITE_GROUND",
			{"hp": 75, "atk": 12, "def": 3, "mdef": 3, "aspd": 1.05, "range": 1, "speed_label": MonsterTaxonomyScript.SPEED_FAST},
			{"move_speed_ticks": 1, "speed_label": MonsterTaxonomyScript.SPEED_FAST, "lane_behavior": "PERSISTENT_LANE", "approach_distance": 2, "can_bypass_frontline": false},
			{"target_priority": MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL, "attack_pattern": "MELEE_COMMAND", "range_type": "MELEE", "structure_damage_multiplier": 1.0},
			["BERSERKER_AURA"],
			4.0,
			{"monster_core_type": MonsterTaxonomyScript.CORE_ELITE, "monster_core_per_unit": 1, "monster_material_id": "material.goblin_warlord_crest", "monster_material_weight": 1.0, "gold_bonus": 0},
			"",
			{"phase": "8B", "speed_text": "Cepat"},
			MonsterTaxonomyScript.FAMILY_GOBLIN,
			MonsterTaxonomyScript.TYPE_HUMANOID,
			MonsterTaxonomyScript.CLASS_ELITE,
			MonsterTaxonomyScript.MOVEMENT_GROUND,
			[
				{
					"trait_id": "BERSERKER_AURA",
					"kind": "AURA",
					"target_family": MonsterTaxonomyScript.FAMILY_GOBLIN,
					"target_classes": [MonsterTaxonomyScript.CLASS_BASIC],
					"atk_bonus": 0.10,
					"aspd_bonus": 0.10,
					"exclude_self": true,
					"scope": "ZONE_AREA"
				}
			]
		),
		EnemyContentDataScript.new(
			ID_SKELETON_KNIGHT,
			"Skeleton Knight",
			"ELITE_GROUND",
			{"hp": 110, "atk": 14, "def": 9, "mdef": 7, "aspd": 0.75, "range": 2, "speed_label": MonsterTaxonomyScript.SPEED_MEDIUM},
			{"move_speed_ticks": 2, "speed_label": MonsterTaxonomyScript.SPEED_MEDIUM, "lane_behavior": "PERSISTENT_LANE", "approach_distance": 2, "can_bypass_frontline": false},
			{"target_priority": MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL, "attack_pattern": "MELEE_GUARD", "range_type": "MELEE", "structure_damage_multiplier": 1.0},
			["UNDEAD_REVIVE"],
			6.0,
			{"monster_core_type": MonsterTaxonomyScript.CORE_ELITE, "monster_core_per_unit": 1, "monster_material_id": "material.skeleton_knight_plate", "monster_material_weight": 1.0, "gold_bonus": 0},
			"",
			{"phase": "8B", "speed_text": "Sedang"},
			MonsterTaxonomyScript.FAMILY_SKELETON,
			MonsterTaxonomyScript.TYPE_UNDEAD,
			MonsterTaxonomyScript.CLASS_ELITE,
			MonsterTaxonomyScript.MOVEMENT_GROUND,
			[
				{
					"trait_id": "UNDEAD_REVIVE",
					"kind": "RESURRECTION",
					"max_resurrections": 2,
					"chances": [1.0, 0.70],
					"restore_hp_ratio": 0.50
				}
			]
		),
		EnemyContentDataScript.new(
			ID_ORC_BERSERKER,
			"Orc Berserker",
			"ELITE_GROUND",
			{"hp": 130, "atk": 24, "def": 5, "mdef": 4, "aspd": 0.90, "range": 2, "speed_label": MonsterTaxonomyScript.SPEED_MEDIUM},
			{"move_speed_ticks": 2, "speed_label": MonsterTaxonomyScript.SPEED_MEDIUM, "lane_behavior": "PERSISTENT_LANE", "approach_distance": 2, "can_bypass_frontline": false},
			{"target_priority": MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL, "attack_pattern": "MELEE_BERSERK", "range_type": "MELEE", "structure_damage_multiplier": 1.0},
			["BERSERK"],
			7.5,
			{"monster_core_type": MonsterTaxonomyScript.CORE_ELITE, "monster_core_per_unit": 1, "monster_material_id": "material.orc_berserker_tusk", "monster_material_weight": 1.0, "gold_bonus": 0},
			"",
			{"phase": "8B", "speed_text": "Sedang"},
			MonsterTaxonomyScript.FAMILY_ORC,
			MonsterTaxonomyScript.TYPE_HUMANOID,
			MonsterTaxonomyScript.CLASS_ELITE,
			MonsterTaxonomyScript.MOVEMENT_GROUND,
			[
				{
					"trait_id": "BERSERK",
					"kind": "HP_THRESHOLD_BUFF",
					"condition": "HP_LTE",
					"hp_threshold_ratio": 0.50,
					"atk_bonus": 0.50,
					"def_bonus": 0.50,
					"aspd_bonus": 0.50
				}
			]
		),
		EnemyContentDataScript.new(
			ID_CRYSTAL_GOLEM,
			"Crystal Golem",
			"ELITE_GROUND",
			{"hp": 350, "atk": 28, "def": 28, "mdef": 5, "aspd": 0.30, "range": 1, "speed_label": MonsterTaxonomyScript.SPEED_VERY_SLOW},
			{"move_speed_ticks": 4, "speed_label": MonsterTaxonomyScript.SPEED_VERY_SLOW, "lane_behavior": "PERSISTENT_LANE", "approach_distance": 2, "can_bypass_frontline": false},
			{"target_priority": MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL, "attack_pattern": "MELEE_CRUSH", "range_type": "MELEE", "structure_damage_multiplier": 1.0},
			["CRYSTAL_ARMOR"],
			12.0,
			{"monster_core_type": MonsterTaxonomyScript.CORE_ELITE, "monster_core_per_unit": 1, "monster_material_id": "material.crystal_golem_shard", "monster_material_weight": 1.0, "gold_bonus": 0},
			"",
			{"phase": "8B", "speed_text": "Sangat Lambat"},
			MonsterTaxonomyScript.FAMILY_GOLEM,
			MonsterTaxonomyScript.TYPE_CONSTRUCT,
			MonsterTaxonomyScript.CLASS_ELITE,
			MonsterTaxonomyScript.MOVEMENT_GROUND,
			[
				{
					"trait_id": "CRYSTAL_ARMOR",
					"kind": "HP_THRESHOLD_BUFF",
					"condition": "HP_GTE",
					"hp_threshold_ratio": 0.75,
					"def_bonus": 0.50,
					"mdef_bonus": 0.50
				}
			]
		),
		EnemyContentDataScript.new(
			ID_BLOODWING_BAT,
			"Bloodwing Bat",
			"ELITE_AIR",
			{"hp": 65, "atk": 14, "def": 2, "mdef": 2, "aspd": 1.50, "range": 1, "speed_label": MonsterTaxonomyScript.SPEED_VERY_FAST},
			{"move_speed_ticks": 1, "speed_label": MonsterTaxonomyScript.SPEED_VERY_FAST, "lane_behavior": "PERSISTENT_LANE", "approach_distance": 2, "can_bypass_frontline": false},
			{"target_priority": MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL, "attack_pattern": "AERIAL_DRAIN", "range_type": "MELEE", "structure_damage_multiplier": 1.0},
			["BLOOD_DRAIN"],
			5.0,
			{"monster_core_type": MonsterTaxonomyScript.CORE_ELITE, "monster_core_per_unit": 1, "monster_material_id": "material.bloodwing_fang", "monster_material_weight": 1.0, "gold_bonus": 0},
			"",
			{"phase": "8B", "speed_text": "Sangat Cepat"},
			MonsterTaxonomyScript.FAMILY_BAT,
			MonsterTaxonomyScript.TYPE_BEAST,
			MonsterTaxonomyScript.CLASS_ELITE,
			MonsterTaxonomyScript.MOVEMENT_AIR,
			[
				{
					"trait_id": "BLOOD_DRAIN",
					"kind": "ON_HIT_LIFESTEAL",
					"heal_ratio_of_actual_damage": 1.0
				}
			]
		)
	]


## Membangun 1 Boss Phase 8B: Dullahan — The Headless Knight (Skeleton Family, di luar Threat Budget)
static func build_boss_dullahan() -> BossContentDataScript:
	return BossContentDataScript.new(
		ID_BOSS_DULLAHAN,
		"Dullahan — The Headless Knight",
		# Stat dasar terpusat (PROVISIONAL / CONFIG CANDIDATE, siap tuning di 8F)
		{"hp": 800, "atk": 32, "def": 18, "mdef": 14, "aspd": 0.85, "range": 2, "speed_label": MonsterTaxonomyScript.SPEED_MEDIUM},
		{"move_speed_ticks": 2, "speed_label": MonsterTaxonomyScript.SPEED_MEDIUM, "lane_behavior": "PERSISTENT_LANE", "approach_distance": 2},
		{"target_priority": MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL, "attack_pattern": "BOSS_HEADLESS_CHARGE", "range_type": "MELEE", "structure_damage_multiplier": 1.0},
		["DELAYED_BOSS_SPAWN", "BOSS_RESURRECTION", "DULLAHAN_PHASE_2", "SKELETON_AURA"],
		0.0, # Boss berada DI LUAR Threat Budget
		{
			"monster_core_type": MonsterTaxonomyScript.CORE_BOSS,
			"monster_core_per_unit": 1,
			"monster_material_id": "material.dullahan_reins",
			"monster_material_weight": 2.0,
			"gold_bonus": 0
		},
		[
			"mechanic.dullahan_delayed_spawn_50pct",
			"mechanic.dullahan_resurrection_once_50pct_hp",
			"mechanic.dullahan_phase2_below_50pct_hp",
			"mechanic.dullahan_skeleton_aura_def_10pct"
		],
		{"phase": "8B", "boss_stats_status": "PROVISIONAL_CONFIG_CANDIDATE"},
		MonsterTaxonomyScript.FAMILY_SKELETON,
		MonsterTaxonomyScript.TYPE_UNDEAD,
		MonsterTaxonomyScript.MOVEMENT_GROUND,
		true, # outside_threat_budget = true
		{
			"type": "REMAINING_THREAT_RATIO",
			"threshold_ratio": 0.50,
			"max_spawns_per_battle": 1
		},
		{
			"resurrection": {
				"max_resurrections": 1,
				"chances": [1.0],
				"restore_hp_ratio": 0.50
			},
			"phase_2": {
				"hp_threshold_ratio": 0.50,
				"atk_bonus": 0.25,
				"aspd_bonus": 0.15
			},
			"aura": {
				"trait_id": "SKELETON_AURA",
				"target_family": MonsterTaxonomyScript.FAMILY_SKELETON,
				"target_classes": [MonsterTaxonomyScript.CLASS_BASIC, MonsterTaxonomyScript.CLASS_ELITE],
				"def_bonus": 0.10,
				"exclude_self": true,
				"scope": "ZONE_AREA"
			}
		}
	)


## Mendaftarkan seluruh 11 konten Phase 8B (5 Basic + 5 Elite + 1 Boss) ke ContentRegistry
static func register_all(registry: ContentRegistryScript) -> Dictionary:
	var errors: Array[String] = []
	if registry == null:
		return {"success": false, "errors": ["NULL_REGISTRY"]}

	for b in build_basic_monsters():
		var res: Dictionary = registry.register_enemy(b)
		if not bool(res.get("success", false)):
			errors.append("BASIC:%s:%s" % [b.id, str(res.get("reason", ""))])

	for e in build_elite_monsters():
		var res: Dictionary = registry.register_enemy(e)
		if not bool(res.get("success", false)):
			errors.append("ELITE:%s:%s" % [e.id, str(res.get("reason", ""))])

	var dullahan := build_boss_dullahan()
	var b_res: Dictionary = registry.register_boss(dullahan)
	if not bool(b_res.get("success", false)):
		errors.append("BOSS:%s:%s" % [dullahan.id, str(b_res.get("reason", ""))])

	return {
		"success": errors.is_empty(),
		"errors": errors,
		"counts": {
			"basic": 5,
			"elite": 5,
			"boss": 1
		}
	}


## Membuat ContentRegistry baru yang sudah terisi penuh dengan katalog Phase 8B
static func create_populated_registry() -> ContentRegistryScript:
	var reg := ContentRegistryScript.new()
	register_all(reg)
	return reg


## Menghitung komposisi 90% Basic / 10% Elite secara deterministik untuk SATU family.
## Boss TIDAK mengurangi Threat Budget (ditambahkan di luar budget bila boss_wave).
static func allocate_family_wave_composition(
	registry: ContentRegistryScript,
	p_family_id: String,
	threat_budget: float
) -> Dictionary:
	var fam: String = p_family_id.strip_edges().to_lower()
	if registry == null or not MonsterTaxonomyScript.is_active_family(fam) or threat_budget < 0.0:
		return {"success": false, "reason": "INVALID_INPUT", "composition": []}

	var basics: Array = registry.get_enemies_by_family(fam, MonsterTaxonomyScript.CLASS_BASIC)
	var elites: Array = registry.get_enemies_by_family(fam, MonsterTaxonomyScript.CLASS_ELITE)
	if basics.is_empty():
		return {"success": false, "reason": "NO_BASIC_FOR_FAMILY", "composition": []}

	var basic_enemy: EnemyContentDataScript = basics[0] as EnemyContentDataScript
	var elite_enemy: EnemyContentDataScript = elites[0] as EnemyContentDataScript if not elites.is_empty() else null

	var basic_budget: float = threat_budget * BASIC_THREAT_RATIO
	var elite_budget: float = threat_budget * ELITE_THREAT_RATIO

	var basic_count: int = int(floor(basic_budget / basic_enemy.threat_cost))
	var elite_count: int = 0
	if elite_enemy != null and elite_enemy.threat_cost > 0.0:
		elite_count = int(floor(elite_budget / elite_enemy.threat_cost))

	var basic_threat_used: float = float(basic_count) * basic_enemy.threat_cost
	var elite_threat_used: float = float(elite_count) * (elite_enemy.threat_cost if elite_enemy != null else 0.0)
	var total_threat_used: float = basic_threat_used + elite_threat_used
	var remainder_threat: float = maxf(0.0, threat_budget - total_threat_used)

	var composition: Array[Dictionary] = []
	if basic_count > 0:
		composition.append({
			"enemy_id": basic_enemy.id,
			"count": basic_count,
			"lane_hint": ""
		})
	if elite_count > 0 and elite_enemy != null:
		composition.append({
			"enemy_id": elite_enemy.id,
			"count": elite_count,
			"lane_hint": ""
		})

	return {
		"success": true,
		"family_id": fam,
		"threat_budget": threat_budget,
		"basic_allocation": basic_budget,
		"elite_allocation": elite_budget,
		"basic_enemy_id": basic_enemy.id,
		"basic_count": basic_count,
		"basic_threat_used": basic_threat_used,
		"elite_enemy_id": elite_enemy.id if elite_enemy != null else "",
		"elite_count": elite_count,
		"elite_threat_used": elite_threat_used,
		"total_threat_used": total_threat_used,
		"remainder_threat": remainder_threat,
		"composition": composition
	}


## Skeleton Boss Wave sementara untuk Phase 8B (Wave 1-100 progression final tetap Phase 8D).
## Dullahan ditambahkan DI LUAR Threat Budget.
static func build_skeleton_boss_wave(
	registry: ContentRegistryScript,
	wave_number: int = 10,
	threat_budget: float = 400.0
) -> WaveContentDataScript:
	var alloc: Dictionary = allocate_family_wave_composition(registry, MonsterTaxonomyScript.FAMILY_SKELETON, threat_budget)
	var comp: Array = alloc.get("composition", [])
	return WaveContentDataScript.new(
		"wave.skeleton_boss_%03d" % wave_number,
		wave_number,
		{"days_until_arrival": 3, "arrival_day": 0, "approach_distance": 2},
		comp,
		ID_BOSS_DULLAHAN,
		1,
		threat_budget,
		["SKELETON_FAMILY", "BOSS_WAVE", "DELAYED_BOSS_SPAWN"],
		{"gold_multiplier": 1.0, "bonus_gold": 0, "bonus_basic_material": 0, "bonus_rare_material": 0},
		{"difficulty_label": "BOSS", "notes": "Temporary Phase 8B Skeleton Boss Wave (Dullahan)"},
		{
			"phase": "8B",
			"boss_outside_threat_budget": true,
			"basic_threat_used": alloc.get("basic_threat_used", 0.0),
			"elite_threat_used": alloc.get("elite_threat_used", 0.0),
			"remainder_threat": alloc.get("remainder_threat", 0.0)
		},
		MonsterTaxonomyScript.FAMILY_SKELETON
	)
