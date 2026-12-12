class_name EnemyGroupEntityAdapter
extends EnemyGroup

## EnemyGroupEntityAdapter
## Read-through compatibility boundary (M3) antara API legacy `EnemyGroup` (UI debug &
## test fixtures lama) dengan daftar `MonsterEntity` individual sebagai SINGLE SOURCE OF TRUTH.
##
## Prinsip:
## - TIDAK menyimpan HP pool independen sebagai kebenaran combat.
## - Seluruh properti `quantity`, `current_hp_pool`, `tactical_zone`, `approach_distance`,
##   `is_defeated()`, dan `get_remaining_threat()` diturunkan langsung dari `_backing_entities`.
## - Jika pemanggil test legacy memanggil `apply_damage()` atau `apply_damage_with_mechanics()`,
##   mutasi diteruskan langsung ke entitas `MonsterEntity` individual yang mendasarinya.

const MonsterEntityScript = preload("res://scripts/domain/model/monster_entity.gd")
const BattlefieldZoneScript = preload("res://scripts/domain/model/battlefield_zone.gd")

var _backing_entities: Array = []


func _init(p_group_id: String = "", p_entities: Array = []) -> void:
	super._init(p_group_id, "ADAPTER", maxi(1, p_entities.size()), BattlefieldZoneScript.ZONE_OUTER_FIELD, false, LANE_CENTER, 2)
	_backing_entities = p_entities.duplicate()
	sync_from_entities()


func get_backing_entities() -> Array:
	return _backing_entities.duplicate()


func sync_from_entities() -> void:
	var alive_count: int = 0
	var hp_sum: int = 0
	var max_hp_sum: int = 0
	var lead_entity: MonsterEntityScript = null
	var first_entity: MonsterEntityScript = null

	for item in _backing_entities:
		if item is MonsterEntityScript:
			var e: MonsterEntityScript = item as MonsterEntityScript
			if first_entity == null:
				first_entity = e
			max_hp_sum += e.max_hp
			if e.is_entity_alive():
				alive_count += 1
				hp_sum += e.current_hp
				if lead_entity == null:
					lead_entity = e
				elif e.tactical_zone > lead_entity.tactical_zone \
					or (e.tactical_zone == lead_entity.tactical_zone and e.approach_distance < lead_entity.approach_distance):
					lead_entity = e

	var ref_ent: MonsterEntityScript = lead_entity if lead_entity != null else first_entity
	if ref_ent != null:
		content_id = ref_ent.monster_id
		enemy_type = ref_ent.monster_id.to_upper()
		family_id = ref_ent.family_id
		monster_type = ref_ent.monster_type
		monster_class = ref_ent.monster_class
		movement_domain = ref_ent.movement_domain
		is_boss = ref_ent.is_boss
		lane = ref_ent.lane
		tactical_zone = ref_ent.tactical_zone
		approach_distance = ref_ent.approach_distance
		arrival_delay_ticks = ref_ent.arrival_delay_ticks
		at_wall = ref_ent.at_wall
		current_zone = _tz_to_zone(ref_ent.tactical_zone)
		base_hp_per_unit = ref_ent.max_hp
		base_atk_per_unit = ref_ent.atk
		base_def_per_unit = ref_ent.def
		base_mdef_per_unit = ref_ent.mdef
		base_aspd = ref_ent.attack_speed
		attack_range = ref_ent.attack_range
		move_speed_ticks = ref_ent.move_speed_ticks
		ticks_until_advance = ref_ent.ticks_until_advance
		threat_cost_per_unit = ref_ent.threat_cost
		outside_threat_budget = ref_ent.outside_threat_budget
		target_priority = ref_ent.target_priority
		monster_core_type = ref_ent.monster_core_type
		monster_material_id = ref_ent.monster_material_id
		special_trait = ",".join(ref_ent.traits) if not ref_ent.traits.is_empty() else ("BOSS" if ref_ent.is_boss else "")
		resurrection_count = ref_ent.resurrection_count
		max_resurrections = ref_ent.max_resurrections
		phase_2_activated = ref_ent.phase_2_activated

	quantity = alive_count
	max_hp_pool = max_hp_sum
	current_hp_pool = hp_sum


func apply_damage(amount: int) -> int:
	if amount <= 0:
		return 0
	var remaining: int = amount
	var total_dealt: int = 0
	for item in _backing_entities:
		if remaining <= 0:
			break
		if item is MonsterEntityScript:
			var e: MonsterEntityScript = item as MonsterEntityScript
			if e.is_entity_alive():
				var dealt: int = e.apply_damage(mini(remaining, e.current_hp))
				total_dealt += dealt
				remaining -= dealt
	sync_from_entities()
	return total_dealt


func apply_damage_with_mechanics(amount: int, seed_val: int = 42, roll_index: int = 0) -> Dictionary:
	if amount <= 0:
		sync_from_entities()
		return {
			"actual_damage": 0,
			"resurrected": false,
			"resurrection_count": resurrection_count,
			"phase_2_triggered_now": false,
			"phase_2_activated": phase_2_activated,
			"defeated": is_defeated()
		}
	var last_res: Dictionary = {}
	for item in _backing_entities:
		if item is MonsterEntityScript:
			var e: MonsterEntityScript = item as MonsterEntityScript
			if e.is_entity_alive():
				last_res = e.apply_damage_with_mechanics(amount, seed_val, roll_index)
				break
	sync_from_entities()
	if last_res.is_empty():
		return {
			"actual_damage": 0,
			"resurrected": false,
			"resurrection_count": resurrection_count,
			"phase_2_triggered_now": false,
			"phase_2_activated": phase_2_activated,
			"defeated": is_defeated()
		}
	last_res["defeated"] = is_defeated()
	return last_res


func is_defeated() -> bool:
	for item in _backing_entities:
		if item is MonsterEntityScript and (item as MonsterEntityScript).is_entity_alive():
			return false
	return true


func get_remaining_threat() -> float:
	var total: float = 0.0
	for item in _backing_entities:
		if item is MonsterEntityScript:
			total += (item as MonsterEntityScript).get_remaining_threat()
	return total


static func _tz_to_zone(tz: int) -> String:
	match tz:
		0: return BattlefieldZoneScript.ZONE_OUTER_FIELD
		1: return BattlefieldZoneScript.ZONE_LEFT_FLANK
		2: return BattlefieldZoneScript.ZONE_CENTER_APPROACH
		3: return BattlefieldZoneScript.ZONE_RIGHT_FLANK
		4, 6: return BattlefieldZoneScript.ZONE_WALL
		5: return BattlefieldZoneScript.ZONE_GATE
		_: return BattlefieldZoneScript.ZONE_OUTER_FIELD
