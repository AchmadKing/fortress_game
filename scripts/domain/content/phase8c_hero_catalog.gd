class_name Phase8CHeroCatalog
extends RefCounted

## Phase8CHeroCatalog
## Otoritas katalog data-driven Phase 8C (Pure Domain Layer) untuk 6 Hero final:
## - hero.aldric     (Aldric — Iron Warden)        | KNIGHT | TANK
## - hero.kael       (Kael — Crimson Vanguard)     | KNIGHT | BRUISER
## - hero.lyra       (Lyra — Windrunner)           | ARCHER | DPS
## - hero.elyndra    (Elyndra — Arcane Sage)       | MAGE   | AOE_DPS
## - hero.seraphine  (Seraphine — Dawn Priest)     | PRIEST | SUPPORT
## - hero.riven      (Riven — Shadow Hunter)       | ARCHER | BURST
##
## Menggunakan HeroRole, HeroSkill, HeroLifecycleState, dan ContentRegistry existing.
## Bebas dari dependensi Node, SceneTree, UI, dan file I/O.

const ContentRegistryScript = preload("res://scripts/domain/content/content_registry.gd")
const HeroContentDataScript = preload("res://scripts/domain/content/hero_content_data.gd")
const HeroRoleScript = preload("res://scripts/domain/model/hero_role.gd")
const HeroLifecycleStateScript = preload("res://scripts/domain/model/hero_lifecycle_state.gd")

# Canonical Phase 8C Stable Hero Content IDs
const ID_ALDRIC: String = "hero.aldric"
const ID_KAEL: String = "hero.kael"
const ID_LYRA: String = "hero.lyra"
const ID_ELYNDRA: String = "hero.elyndra"
const ID_SERAPHINE: String = "hero.seraphine"
const ID_RIVEN: String = "hero.riven"

const ALL_HERO_IDS: Array[String] = [
	ID_ALDRIC,
	ID_KAEL,
	ID_LYRA,
	ID_ELYNDRA,
	ID_SERAPHINE,
	ID_RIVEN
]

# Canonical Phase 8C Content Primary Skill Identifiers
# Mapped to closest existing Phase 4E canonical HeroSkill IDs without modifying HeroSkill enum/catalog.
const SKILL_IRON_WALL: String = "IRON_WALL"
const SKILL_VANGUARD_STRIKE: String = "VANGUARD_STRIKE"
const SKILL_PRECISE_SHOT: String = "PRECISE_SHOT"
const SKILL_ARCANE_BURST: String = "ARCANE_BURST"
const SKILL_DAWN_HEAL: String = "DAWN_HEAL"
const SKILL_SHADOW_MARK: String = "SHADOW_MARK"

const CANONICAL_RECRUITMENT_COST_GOLD: int = 500


## 1. Aldric — Iron Warden (KNIGHT / TANK)
static func build_aldric() -> HeroContentDataScript:
	return HeroContentDataScript.new(
		ID_ALDRIC,
		"Aldric",
		HeroRoleScript.KNIGHT,
		{
			"hp": 220,
			"atk": 18,
			"def": 24,
			"mdef": 12,
			"aspd": 0.80,
			"range": 1
		},
		3, # starting_star
		5, # potential_star
		["knight_defense"],
		{
			"primary": ["SWORD"],
			"secondary": ["SHIELD"],
			"armor": ["HEAVY_ARMOR"]
		},
		{
			"cost_gold": CANONICAL_RECRUITMENT_COST_GOLD,
			"initial_lifecycle_state": HeroLifecycleStateScript.RECRUITABLE,
			"is_starter": true,
			"pool_tags": ["FRONTLINE", "TANK", "PHASE_8C"]
		},
		{
			"phase": "8C",
			"stats_status": "CONTENT_BASELINE",
			"skill_mapping_note": "IRON_WALL mapped to canonical Phase 4E skill knight_defense (Iron Guard)",
			"equipment_note": "Primary SWORD, Secondary SHIELD, Armor HEAVY_ARMOR (HeroRole.KNIGHT taxonomy)"
		},
		"Iron Warden",
		HeroContentDataScript.ARCHETYPE_TANK,
		1, # starting_level
		0, # starting_exp
		{
			"content_skill_id": SKILL_IRON_WALL,
			"canonical_skill_id": "knight_defense",
			"display_name": "Iron Wall",
			"category": "DEFENSIVE_PROTECT",
			"description": "Defensive/protect skill improving self and party survivability; synergizes with Protect and Hold Position commands.",
			"commander_synergy": ["PROTECT", "HOLD_POSITION"]
		},
		["PHASE_8C", "FRONTLINE", "TANK", "KNIGHT"]
	)


## 2. Kael — Crimson Vanguard (KNIGHT / BRUISER)
static func build_kael() -> HeroContentDataScript:
	return HeroContentDataScript.new(
		ID_KAEL,
		"Kael",
		HeroRoleScript.KNIGHT,
		{
			"hp": 180,
			"atk": 28,
			"def": 17,
			"mdef": 9,
			"aspd": 0.95,
			"range": 1
		},
		3, # starting_star
		5, # potential_star
		["knight_offense"],
		{
			"primary": ["SWORD"],
			"secondary": ["SHIELD", "NONE"],
			"armor": ["HEAVY_ARMOR"]
		},
		{
			"cost_gold": CANONICAL_RECRUITMENT_COST_GOLD,
			"initial_lifecycle_state": HeroLifecycleStateScript.RECRUITABLE,
			"is_starter": false,
			"pool_tags": ["FRONTLINE", "BRUISER", "PHASE_8C"]
		},
		{
			"phase": "8C",
			"stats_status": "CONTENT_BASELINE",
			"skill_mapping_note": "VANGUARD_STRIKE mapped to canonical Phase 4E skill knight_offense (Iron Edge)",
			"equipment_note": "Primary SWORD, Secondary optional SHIELD/NONE, Armor HEAVY_ARMOR (HeroRole.KNIGHT taxonomy)"
		},
		"Crimson Vanguard",
		HeroContentDataScript.ARCHETYPE_BRUISER,
		1, # starting_level
		0, # starting_exp
		{
			"content_skill_id": SKILL_VANGUARD_STRIKE,
			"canonical_skill_id": "knight_offense",
			"display_name": "Vanguard Strike",
			"category": "MELEE_OFFENSIVE",
			"description": "Melee offensive skill boosting frontline burst and sustained cleave pressure.",
			"commander_synergy": ["ADVANCE"]
		},
		["PHASE_8C", "FRONTLINE", "BRUISER", "KNIGHT"]
	)


## 3. Lyra — Windrunner (ARCHER / DPS)
static func build_lyra() -> HeroContentDataScript:
	return HeroContentDataScript.new(
		ID_LYRA,
		"Lyra",
		HeroRoleScript.ARCHER,
		{
			"hp": 110,
			"atk": 30,
			"def": 7,
			"mdef": 8,
			"aspd": 1.10,
			"range": 4
		},
		3, # starting_star
		4, # potential_star
		["archer_offense"],
		{
			"primary": ["BOW"],
			"secondary": ["NONE"],
			"armor": ["LIGHT_ARMOR"]
		},
		{
			"cost_gold": CANONICAL_RECRUITMENT_COST_GOLD,
			"initial_lifecycle_state": HeroLifecycleStateScript.RECRUITABLE,
			"is_starter": true,
			"pool_tags": ["BACKLINE", "DPS", "PHASE_8C"]
		},
		{
			"phase": "8C",
			"stats_status": "CONTENT_BASELINE",
			"skill_mapping_note": "PRECISE_SHOT mapped to canonical Phase 4E skill archer_offense (Keen Shot)",
			"equipment_note": "Primary BOW, Secondary NONE, Armor LIGHT_ARMOR (HeroRole.ARCHER taxonomy)"
		},
		"Windrunner",
		HeroContentDataScript.ARCHETYPE_DPS,
		1, # starting_level
		0, # starting_exp
		{
			"content_skill_id": SKILL_PRECISE_SHOT,
			"canonical_skill_id": "archer_offense",
			"display_name": "Precise Shot",
			"category": "RANGED_SUSTAINED_DPS",
			"description": "Single-target ranged skill delivering reliable sustained DPS from the backline.",
			"commander_synergy": ["HOLD_POSITION"]
		},
		["PHASE_8C", "BACKLINE", "DPS", "ARCHER"]
	)


## 4. Elyndra — Arcane Sage (MAGE / AOE_DPS)
static func build_elyndra() -> HeroContentDataScript:
	return HeroContentDataScript.new(
		ID_ELYNDRA,
		"Elyndra",
		HeroRoleScript.MAGE,
		{
			"hp": 85,
			"atk": 38,
			"def": 4,
			"mdef": 20,
			"aspd": 0.75,
			"range": 4
		},
		3, # starting_star
		5, # potential_star
		["mage_offense"],
		{
			"primary": ["STAFF", "WAND"],
			"secondary": ["NONE"],
			"armor": ["ROBE"]
		},
		{
			"cost_gold": CANONICAL_RECRUITMENT_COST_GOLD,
			"initial_lifecycle_state": HeroLifecycleStateScript.RECRUITABLE,
			"is_starter": false,
			"pool_tags": ["BACKLINE", "AOE_DPS", "PHASE_8C"]
		},
		{
			"phase": "8C",
			"stats_status": "CONTENT_BASELINE",
			"skill_mapping_note": "ARCANE_BURST mapped to canonical Phase 4E skill mage_offense (Arcane Power)",
			"equipment_note": "Primary STAFF/WAND, Secondary NONE, Armor ROBE (HeroRole.MAGE taxonomy)"
		},
		"Arcane Sage",
		HeroContentDataScript.ARCHETYPE_AOE_DPS,
		1, # starting_level
		0, # starting_exp
		{
			"content_skill_id": SKILL_ARCANE_BURST,
			"canonical_skill_id": "mage_offense",
			"display_name": "Arcane Burst",
			"category": "AOE_MAGIC_DAMAGE",
			"description": "Area magic damage skill effective against dense enemy waves.",
			"commander_synergy": ["HOLD_POSITION"]
		},
		["PHASE_8C", "BACKLINE", "AOE_DPS", "MAGE"]
	)


## 5. Seraphine — Dawn Priest (PRIEST / SUPPORT)
static func build_seraphine() -> HeroContentDataScript:
	return HeroContentDataScript.new(
		ID_SERAPHINE,
		"Seraphine",
		HeroRoleScript.PRIEST,
		{
			"hp": 100,
			"atk": 12,
			"def": 6,
			"mdef": 22,
			"aspd": 0.85,
			"range": 4
		},
		3, # starting_star
		5, # potential_star
		["priest_leadership"],
		{
			"primary": ["STAFF"],
			"secondary": ["HOLY_EQUIPMENT", "NONE"],
			"armor": ["ROBE"]
		},
		{
			"cost_gold": CANONICAL_RECRUITMENT_COST_GOLD,
			"initial_lifecycle_state": HeroLifecycleStateScript.RECRUITABLE,
			"is_starter": false,
			"pool_tags": ["SUPPORT", "HEALER", "PHASE_8C"]
		},
		{
			"phase": "8C",
			"stats_status": "CONTENT_BASELINE",
			"skill_mapping_note": "DAWN_HEAL mapped to canonical Phase 4E skill priest_leadership (Divine Guidance — party aura support)",
			"equipment_note": "Primary STAFF, Secondary optional HOLY_EQUIPMENT/NONE, Armor ROBE (HeroRole.PRIEST taxonomy)"
		},
		"Dawn Priest",
		HeroContentDataScript.ARCHETYPE_SUPPORT,
		1, # starting_level
		0, # starting_exp
		{
			"content_skill_id": SKILL_DAWN_HEAL,
			"canonical_skill_id": "priest_leadership",
			"display_name": "Dawn Heal",
			"category": "HEALING_SUPPORT",
			"description": "Healing and protective support skill keeping heroes and party members alive.",
			"commander_synergy": ["PROTECT", "FOLLOW"]
		},
		["PHASE_8C", "SUPPORT", "HEALER", "PRIEST"]
	)


## 6. Riven — Shadow Hunter (ARCHER / BURST)
static func build_riven() -> HeroContentDataScript:
	return HeroContentDataScript.new(
		ID_RIVEN,
		"Riven",
		HeroRoleScript.ARCHER,
		{
			"hp": 100,
			"atk": 40,
			"def": 6,
			"mdef": 7,
			"aspd": 0.90,
			"range": 4
		},
		3, # starting_star
		4, # potential_star
		["archer_leadership"],
		{
			"primary": ["BOW"],
			"secondary": ["NONE"],
			"armor": ["LIGHT_ARMOR"]
		},
		{
			"cost_gold": CANONICAL_RECRUITMENT_COST_GOLD,
			"initial_lifecycle_state": HeroLifecycleStateScript.RECRUITABLE,
			"is_starter": false,
			"pool_tags": ["BACKLINE", "BURST", "ANTI_BOSS", "PHASE_8C"]
		},
		{
			"phase": "8C",
			"stats_status": "CONTENT_BASELINE",
			"skill_mapping_note": "SHADOW_MARK mapped to canonical Phase 4E skill archer_leadership (Hunter's Focus)",
			"equipment_note": "Primary BOW, Secondary NONE, Armor LIGHT_ARMOR (HeroRole.ARCHER taxonomy)"
		},
		"Shadow Hunter",
		HeroContentDataScript.ARCHETYPE_BURST,
		1, # starting_level
		0, # starting_exp
		{
			"content_skill_id": SKILL_SHADOW_MARK,
			"canonical_skill_id": "archer_leadership",
			"display_name": "Shadow Mark",
			"category": "TARGET_PRIORITY_BURST",
			"description": "Marks priority targets for bonus burst damage; ideal against Elite and Boss threats.",
			"commander_synergy": ["FOCUS_TARGET"]
		},
		["PHASE_8C", "BACKLINE", "BURST", "ANTI_BOSS", "ARCHER"]
	)


## Membangun daftar seluruh 6 Hero final Phase 8C secara deterministik
static func build_all_heroes() -> Array:
	return [
		build_aldric(),
		build_kael(),
		build_lyra(),
		build_elyndra(),
		build_seraphine(),
		build_riven()
	]


## Mendaftarkan seluruh 6 Hero Phase 8C ke satu ContentRegistry tunggal
static func register_all(registry: ContentRegistryScript) -> Dictionary:
	var errors: Array[String] = []
	if registry == null:
		return {"success": false, "errors": ["NULL_REGISTRY"], "count": 0}

	var registered: int = 0
	for hero_data in build_all_heroes():
		var res: Dictionary = registry.register_hero(hero_data)
		if bool(res.get("success", false)):
			registered += 1
		else:
			errors.append("HERO:%s:%s" % [hero_data.id, str(res.get("reason", ""))])

	return {
		"success": errors.is_empty(),
		"errors": errors,
		"count": registered
	}


## Membuat ContentRegistry baru yang terisi seluruh 6 Hero Phase 8C
static func create_populated_registry() -> ContentRegistryScript:
	var reg := ContentRegistryScript.new()
	register_all(reg)
	return reg


## Memvalidasi kelengkapan dan integritas seluruh 6 Hero Phase 8C di ContentRegistry
static func validate_hero_registry(registry: ContentRegistryScript) -> Dictionary:
	if registry == null:
		return {"valid": false, "errors": ["NULL_REGISTRY"], "registered_count": 0}
	return registry.validate_required_heroes(ALL_HERO_IDS)
