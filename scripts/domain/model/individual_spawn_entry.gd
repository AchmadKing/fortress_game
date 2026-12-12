class_name IndividualSpawnEntry
extends RefCounted

## IndividualSpawnEntry
## Pure-domain model untuk SATU entry spawn monster individual dalam IndividualSpawnManifest (M2).
##
## Prinsip:
## - 1 IndividualSpawnEntry = 1 MonsterEntity individual (bukan kelompok/grup).
## - Tidak memiliki `quantity`, `current_hp_pool`, maupun `max_hp_pool`.
## - Bebas dari dependensi Node, SceneTree, UI, visual, maupun file I/O.

const MonsterEntityScript = preload("res://scripts/domain/model/monster_entity.gd")
const MonsterTaxonomyScript = preload("res://scripts/domain/content/monster_taxonomy.gd")

const LANE_CORRIDOR_HALF_WIDTH: float = 44.0
const APPROACH_POSITION_MIN: float = 0.0
const APPROACH_POSITION_MAX: float = 0.90

var spawn_index: int = 0
var entity: MonsterEntityScript = null

var entity_id: String = ""
var monster_id: String = ""
var family_id: String = ""
var monster_class: String = MonsterTaxonomyScript.CLASS_BASIC
var movement_domain: String = MonsterTaxonomyScript.MOVEMENT_GROUND

var lane: String = MonsterEntityScript.LANE_CENTER
var tactical_zone: int = 0 # 0 = Northern Approach (OUTER_FIELD); musuh tidak spawn di defense zones 1..6
var approach_distance: int = 2
var arrival_delay_ticks: int = 0
var spawn_position_in_lane: float = 0.0
var spawn_lateral_offset: float = 0.0

var is_boss: bool = false
var outside_threat_budget: bool = false
var threat_cost: float = 1.0
var boss_spawn_threshold_ratio: float = 0.0


func _init(
	p_spawn_index: int = 0,
	p_entity: MonsterEntityScript = null,
	p_boss_threshold_ratio: float = 0.0
) -> void:
	spawn_index = p_spawn_index
	entity = p_entity
	boss_spawn_threshold_ratio = p_boss_threshold_ratio
	if entity != null:
		entity_id = entity.entity_id
		monster_id = entity.monster_id
		family_id = entity.family_id
		monster_class = entity.monster_class
		movement_domain = entity.movement_domain
		lane = entity.lane
		tactical_zone = entity.tactical_zone
		approach_distance = entity.approach_distance
		arrival_delay_ticks = entity.arrival_delay_ticks
		spawn_position_in_lane = entity.position_in_lane
		spawn_lateral_offset = entity.lateral_offset
		is_boss = entity.is_boss
		outside_threat_budget = entity.outside_threat_budget
		threat_cost = 0.0 if entity.outside_threat_budget else entity.threat_cost


func validate() -> Dictionary:
	var errors: Array[String] = []
	if spawn_index < 0:
		errors.append("NEGATIVE_SPAWN_INDEX")
	if entity == null:
		errors.append("NULL_MONSTER_ENTITY")
		return {"valid": false, "errors": errors}

	if not entity.validate_invariants():
		errors.append("INVALID_MONSTER_ENTITY_INVARIANTS:%s" % entity.entity_id)

	if entity_id.is_empty() or entity_id != entity.entity_id:
		errors.append("ENTITY_ID_MISMATCH")
	if monster_id.is_empty() or monster_id != entity.monster_id:
		errors.append("MONSTER_ID_MISMATCH")
	if family_id != entity.family_id:
		errors.append("FAMILY_ID_MISMATCH")
	if monster_class != entity.monster_class:
		errors.append("MONSTER_CLASS_MISMATCH")
	if movement_domain != entity.movement_domain:
		errors.append("MOVEMENT_DOMAIN_MISMATCH")
	if not (lane in MonsterEntityScript.VALID_LANES) or lane != entity.lane:
		errors.append("INVALID_OR_MISMATCHED_LANE:%s" % lane)
	# Aturan spawn Phase 8D: seluruh monster masuk lewat Northern Approach (tactical_zone == 0)
	if tactical_zone != 0 or entity.tactical_zone != 0:
		errors.append("INVALID_SPAWN_TACTICAL_ZONE:%d" % tactical_zone)
	if approach_distance < 0 or approach_distance != entity.approach_distance:
		errors.append("INVALID_APPROACH_DISTANCE")
	if arrival_delay_ticks < 0 or arrival_delay_ticks != entity.arrival_delay_ticks:
		errors.append("INVALID_ARRIVAL_DELAY_TICKS")
	if is_nan(spawn_position_in_lane) or is_inf(spawn_position_in_lane):
		errors.append("INVALID_SPAWN_POSITION_IN_LANE")
	elif spawn_position_in_lane < APPROACH_POSITION_MIN - 0.0001 or spawn_position_in_lane > APPROACH_POSITION_MAX + 0.0001:
		errors.append("OUT_OF_BOUNDS_SPAWN_POSITION_IN_LANE:%.3f" % spawn_position_in_lane)
	elif not is_equal_approx(spawn_position_in_lane, entity.position_in_lane):
		errors.append("SPAWN_POSITION_IN_LANE_MISMATCH")

	if is_nan(spawn_lateral_offset) or is_inf(spawn_lateral_offset):
		errors.append("INVALID_SPAWN_LATERAL_OFFSET")
	elif spawn_lateral_offset < -LANE_CORRIDOR_HALF_WIDTH - 0.0001 or spawn_lateral_offset > LANE_CORRIDOR_HALF_WIDTH + 0.0001:
		errors.append("OUT_OF_BOUNDS_SPAWN_LATERAL_OFFSET:%.3f" % spawn_lateral_offset)
	elif not is_equal_approx(spawn_lateral_offset, entity.lateral_offset):
		errors.append("SPAWN_LATERAL_OFFSET_MISMATCH")

	if is_boss != entity.is_boss:
		errors.append("IS_BOSS_MISMATCH")
	if outside_threat_budget != entity.outside_threat_budget:
		errors.append("OUTSIDE_THREAT_BUDGET_MISMATCH")
	if is_nan(threat_cost) or is_inf(threat_cost) or threat_cost < 0.0:
		errors.append("INVALID_THREAT_COST")
	if is_boss and not outside_threat_budget:
		errors.append("BOSS_MUST_BE_OUTSIDE_THREAT_BUDGET")
	if is_boss and not is_equal_approx(threat_cost, 0.0):
		errors.append("BOSS_MANIFEST_THREAT_COST_MUST_BE_ZERO")
	if is_boss and (is_nan(boss_spawn_threshold_ratio) or is_inf(boss_spawn_threshold_ratio) or boss_spawn_threshold_ratio <= 0.0 or boss_spawn_threshold_ratio > 1.0):
		errors.append("INVALID_BOSS_SPAWN_THRESHOLD_RATIO")
	if not is_boss and threat_cost <= 0.0:
		errors.append("REGULAR_MONSTER_MUST_HAVE_POSITIVE_THREAT_COST")

	# Pastikan tidak ada properti agregat pada entry maupun entitas
	if get("quantity") != null or get("current_hp_pool") != null or get("max_hp_pool") != null:
		errors.append("AGGREGATE_POOL_FIELD_ON_ENTRY")
	if entity.get("quantity") != null or entity.get("current_hp_pool") != null or entity.get("max_hp_pool") != null:
		errors.append("AGGREGATE_POOL_FIELD_DETECTED")

	return {
		"valid": errors.is_empty(),
		"errors": errors
	}


func to_dictionary() -> Dictionary:
	return {
		"spawn_index": spawn_index,
		"entity_id": entity_id,
		"monster_id": monster_id,
		"family_id": family_id,
		"monster_class": monster_class,
		"movement_domain": movement_domain,
		"lane": lane,
		"tactical_zone": tactical_zone,
		"approach_distance": approach_distance,
		"arrival_delay_ticks": arrival_delay_ticks,
		"spawn_position_in_lane": spawn_position_in_lane,
		"spawn_lateral_offset": spawn_lateral_offset,
		"is_boss": is_boss,
		"outside_threat_budget": outside_threat_budget,
		"threat_cost": threat_cost,
		"boss_spawn_threshold_ratio": boss_spawn_threshold_ratio,
		"entity": entity.to_dictionary() if entity != null else {}
	}
