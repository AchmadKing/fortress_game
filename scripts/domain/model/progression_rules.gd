class_name ProgressionRules
extends RefCounted

## ProgressionRules
## Otoritas domain murni untuk aturan, biaya, prasyarat, dan efek progresi benteng & pahlawan (Phase 7E).
## Stateless, 100% deterministik (tanpa random), tanpa wallet sendiri, dan tanpa dependensi Node/SceneTree.
## ResourceLedger tetap menjadi Single Source of Truth untuk seluruh saldo dan transaksi sumber daya.
##
## KLASIFIKASI NILAI:
## - CANONICAL:
##     • Hero ascension Gold formula: current_star * 150 Gold
##     • Hero recruitment cost: 500 Gold
##     • Base Fortress stats (1000 HP, 40 Armor, 500 Wall HP, 300 Gate HP, 30 Housing)
##     • Base Training yield at Level 1: 40 EXP
## - PROVISIONAL / CONFIG CANDIDATE:
##     • Tabel biaya upgrade bangunan (Lv 1 -> Lv 5)
##     • Syarat material ascension bintang tinggi (3★->4★, 4★->5★)
##     • Kurva kapasitas & bonus stat bangunan per level

const BuildingModel = preload("res://scripts/domain/model/building_model.gd")
const ResourceLedger = preload("res://scripts/domain/model/resource_ledger.gd")

const MIN_BUILDING_LEVEL: int = 1
const MAX_BUILDING_LEVEL: int = 5

# ==============================================================================
# CENTRALIZED BUILDING UPGRADE COSTS (PROVISIONAL / CONFIG CANDIDATE)
# Key = target_level (2..5)
# ==============================================================================
const PROVISIONAL_BUILDING_UPGRADE_COSTS: Dictionary = {
	2: {
		ResourceLedger.RESOURCE_GOLD: 75,
		ResourceLedger.RESOURCE_BASIC_MATERIAL: 5
	},
	3: {
		ResourceLedger.RESOURCE_GOLD: 160,
		ResourceLedger.RESOURCE_BASIC_MATERIAL: 12
	},
	4: {
		ResourceLedger.RESOURCE_GOLD: 320,
		ResourceLedger.RESOURCE_BASIC_MATERIAL: 20,
		ResourceLedger.RESOURCE_RARE_MATERIAL: 1
	},
	5: {
		ResourceLedger.RESOURCE_GOLD: 600,
		ResourceLedger.RESOURCE_BASIC_MATERIAL: 35,
		ResourceLedger.RESOURCE_RARE_MATERIAL: 2
	}
}

# ==============================================================================
# CENTRALIZED CAPACITY & EFFECT CURVES (PROVISIONAL / CONFIG CANDIDATE)
# ==============================================================================
const PROVISIONAL_FORTRESS_HP_BONUS_PER_LEVEL: int = 250
const PROVISIONAL_FORTRESS_ARMOR_BONUS_PER_LEVEL: int = 10
const PROVISIONAL_FORTRESS_HOUSING_BONUS_PER_LEVEL: int = 10
const PROVISIONAL_WALL_HP_BONUS_PER_LEVEL: int = 150
const PROVISIONAL_GATE_HP_BONUS_PER_LEVEL: int = 100

const PROVISIONAL_SOLDIER_CAPACITY_BY_LEVEL: Dictionary = {
	1: 18,
	2: 28,
	3: 40,
	4: 55,
	5: 75
}

const PROVISIONAL_WAREHOUSE_CAPACITY_BY_LEVEL: Dictionary = {
	1: 100,
	2: 150,
	3: 220,
	4: 300,
	5: 400
}

const PROVISIONAL_WORKER_CAPACITY_BY_LEVEL: Dictionary = {
	1: 18,
	2: 24,
	3: 32,
	4: 42,
	5: 55
}

const PROVISIONAL_HERO_ROSTER_CAPACITY_BY_LEVEL: Dictionary = {
	1: 6,
	2: 8,
	3: 10,
	4: 12,
	5: 15
}

# Level 1 = 40 EXP (COMPATIBILITY dengan kontrak Phase 4D/7C)
const PROVISIONAL_TRAINING_EXP_BY_LEVEL: Dictionary = {
	1: 40,
	2: 50,
	3: 60,
	4: 70,
	5: 80
}

# Level 1 = 0.0 bonus (COMPATIBILITY penuh dengan diskon Pandai Besi Phase 3D/7C)
const PROVISIONAL_BLACKSMITH_BONUS_DISCOUNT_BY_LEVEL: Dictionary = {
	1: 0.00,
	2: 0.05,
	3: 0.10,
	4: 0.15,
	5: 0.20
}

# Canonical Phase 7C maximum Blacksmith repair discount cap = 60% (7E corrective compatibility fix)
const CANONICAL_BLACKSMITH_MAX_DISCOUNT: float = 0.60
const PROVISIONAL_BLACKSMITH_TOTAL_DISCOUNT_CAP: float = CANONICAL_BLACKSMITH_MAX_DISCOUNT

# ==============================================================================
# HERO ASCENSION MATERIAL REQUIREMENTS (PROVISIONAL / CONFIG CANDIDATE)
# Gold cost tetap CANONICAL: current_star * 150 Gold
# 1★->2★ dan 2★->3★ tetap 0 material (100% kompatibel dengan kontrak Phase 4B-7C)
# ==============================================================================
const PROVISIONAL_HERO_ASCENSION_MATERIAL_COSTS: Dictionary = {
	1: {},
	2: {},
	3: {
		ResourceLedger.RESOURCE_RARE_MATERIAL: 1
	},
	4: {
		ResourceLedger.RESOURCE_RARE_MATERIAL: 2,
		ResourceLedger.RESOURCE_MONSTER_CORE: 1
	}
}


# ==============================================================================
# BUILDING UPGRADE COST & REQUIREMENT QUERIES
# ==============================================================================

static func get_building_upgrade_cost(building_type: String, current_level: int, max_level: int = MAX_BUILDING_LEVEL) -> Dictionary:
	var b_type: String = building_type.to_upper().strip_edges()
	if not BuildingModel.is_valid_type(b_type):
		return {}
	if current_level < MIN_BUILDING_LEVEL or current_level >= max_level:
		return {}
	var target_level: int = current_level + 1
	if not PROVISIONAL_BUILDING_UPGRADE_COSTS.has(target_level):
		return {}
	return (PROVISIONAL_BUILDING_UPGRADE_COSTS[target_level] as Dictionary).duplicate(true)


static func get_required_fortress_level(building_type: String, target_level: int) -> int:
	var b_type: String = building_type.to_upper().strip_edges()
	if not BuildingModel.is_valid_type(b_type) or target_level < MIN_BUILDING_LEVEL:
		return 0
	if b_type == BuildingModel.TYPE_FORTRESS:
		return 1
	return clampi(target_level, MIN_BUILDING_LEVEL, MAX_BUILDING_LEVEL)


static func meets_fortress_requirement(building_type: String, target_level: int, fortress_level: int) -> bool:
	var b_type: String = building_type.to_upper().strip_edges()
	if not BuildingModel.is_valid_type(b_type):
		return false
	if target_level <= MIN_BUILDING_LEVEL or target_level > MAX_BUILDING_LEVEL:
		return false
	if b_type == BuildingModel.TYPE_FORTRESS:
		return true
	return fortress_level >= target_level


# ==============================================================================
# DETERMINISTIC CAPACITY & EFFECT QUERIES
# ==============================================================================

static func get_soldier_capacity(barracks_level: int) -> int:
	var lvl: int = clampi(barracks_level, MIN_BUILDING_LEVEL, MAX_BUILDING_LEVEL)
	return int(PROVISIONAL_SOLDIER_CAPACITY_BY_LEVEL.get(lvl, 18))


static func get_warehouse_capacity(warehouse_level: int) -> int:
	var lvl: int = clampi(warehouse_level, MIN_BUILDING_LEVEL, MAX_BUILDING_LEVEL)
	return int(PROVISIONAL_WAREHOUSE_CAPACITY_BY_LEVEL.get(lvl, 100))


static func get_worker_capacity(construction_area_level: int) -> int:
	var lvl: int = clampi(construction_area_level, MIN_BUILDING_LEVEL, MAX_BUILDING_LEVEL)
	return int(PROVISIONAL_WORKER_CAPACITY_BY_LEVEL.get(lvl, 18))


static func get_hero_roster_capacity(mercenary_guild_level: int) -> int:
	var lvl: int = clampi(mercenary_guild_level, MIN_BUILDING_LEVEL, MAX_BUILDING_LEVEL)
	return int(PROVISIONAL_HERO_ROSTER_CAPACITY_BY_LEVEL.get(lvl, 6))


static func get_training_exp_yield(training_facility_level: int) -> int:
	var lvl: int = clampi(training_facility_level, MIN_BUILDING_LEVEL, MAX_BUILDING_LEVEL)
	return int(PROVISIONAL_TRAINING_EXP_BY_LEVEL.get(lvl, 40))


static func get_blacksmith_bonus_discount(blacksmith_level: int) -> float:
	var lvl: int = clampi(blacksmith_level, MIN_BUILDING_LEVEL, MAX_BUILDING_LEVEL)
	return float(PROVISIONAL_BLACKSMITH_BONUS_DISCOUNT_BY_LEVEL.get(lvl, 0.0))


static func get_blacksmith_max_tier(blacksmith_level: int) -> int:
	return clampi(blacksmith_level, MIN_BUILDING_LEVEL, MAX_BUILDING_LEVEL)


static func get_housing_capacity(fortress_level: int) -> int:
	var lvl: int = clampi(fortress_level, MIN_BUILDING_LEVEL, MAX_BUILDING_LEVEL)
	return 30 + (lvl - 1) * PROVISIONAL_FORTRESS_HOUSING_BONUS_PER_LEVEL


static func get_building_level_effect(building_type: String, target_level: int) -> Dictionary:
	var b_type: String = building_type.to_upper().strip_edges()
	var lvl: int = clampi(target_level, MIN_BUILDING_LEVEL, MAX_BUILDING_LEVEL)
	match b_type:
		BuildingModel.TYPE_FORTRESS:
			return {
				"hp_bonus": PROVISIONAL_FORTRESS_HP_BONUS_PER_LEVEL,
				"armor_bonus": PROVISIONAL_FORTRESS_ARMOR_BONUS_PER_LEVEL,
				"housing_bonus": PROVISIONAL_FORTRESS_HOUSING_BONUS_PER_LEVEL,
				"housing_capacity": get_housing_capacity(lvl),
				"unlocks_building_level": lvl
			}
		BuildingModel.TYPE_WALL:
			return {
				"wall_hp_bonus": PROVISIONAL_WALL_HP_BONUS_PER_LEVEL
			}
		BuildingModel.TYPE_GATE:
			return {
				"gate_hp_bonus": PROVISIONAL_GATE_HP_BONUS_PER_LEVEL
			}
		BuildingModel.TYPE_BARRACKS:
			return {
				"soldier_capacity": get_soldier_capacity(lvl)
			}
		BuildingModel.TYPE_WAREHOUSE:
			return {
				"warehouse_capacity": get_warehouse_capacity(lvl)
			}
		BuildingModel.TYPE_CONSTRUCTION_AREA:
			return {
				"worker_capacity": get_worker_capacity(lvl)
			}
		BuildingModel.TYPE_MERCENARY_GUILD:
			return {
				"hero_roster_capacity": get_hero_roster_capacity(lvl)
			}
		BuildingModel.TYPE_TRAINING_FACILITY:
			return {
				"training_exp_yield": get_training_exp_yield(lvl)
			}
		BuildingModel.TYPE_BLACKSMITH:
			return {
				"blacksmith_bonus_discount": get_blacksmith_bonus_discount(lvl),
				"max_supported_tier": get_blacksmith_max_tier(lvl)
			}
		_:
			return {}


# ==============================================================================
# HERO ASCENSION ECONOMY RULES
# ==============================================================================

static func get_hero_ascension_gold_cost(current_star: int) -> int:
	if current_star < 1 or current_star >= 5:
		return 0
	# CANONICAL FORMULA: current_star * 150 Gold
	return current_star * 150


static func get_hero_ascension_material_cost(current_star: int) -> Dictionary:
	if current_star < 1 or current_star >= 5:
		return {}
	if not PROVISIONAL_HERO_ASCENSION_MATERIAL_COSTS.has(current_star):
		return {}
	return (PROVISIONAL_HERO_ASCENSION_MATERIAL_COSTS[current_star] as Dictionary).duplicate(true)


static func get_hero_ascension_total_cost(current_star: int) -> Dictionary:
	if current_star < 1 or current_star >= 5:
		return {}
	var cost: Dictionary = {
		ResourceLedger.RESOURCE_GOLD: get_hero_ascension_gold_cost(current_star)
	}
	var mats: Dictionary = get_hero_ascension_material_cost(current_star)
	for k in mats:
		var amt: int = int(mats[k])
		if amt > 0:
			cost[k] = amt
	return cost
