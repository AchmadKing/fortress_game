class_name EnemyGroup
extends RefCounted

## EnemyGroup
## Aggregate domain model untuk sekelompok musuh di medan pertempuran (Phase 6A).
## Mematuhi prinsip "No Individual Entity": musuh dikelompokkan secara agregat per arketipe.
## Tidak berupa Node di SceneTree, tidak mengalokasikan visual, dan sepenuhnya serializable.
## Mengelola kuantitas hidup, kolam HP teragregasi, posisi zona, dan status bos.

const LANE_LEFT: String = "LEFT"
const LANE_CENTER: String = "CENTER"
const LANE_RIGHT: String = "RIGHT"
const VALID_LANES: Array[String] = [LANE_LEFT, LANE_CENTER, LANE_RIGHT]

var group_id: String = ""
var enemy_type: String = ""
var quantity: int = 0
var current_zone: String = BattlefieldZone.ZONE_OUTER_FIELD
var target_zone: String = ""
var lane: String = LANE_CENTER
var tactical_zone: int = 0 # 0 = North Approach Area (outside Zones 1..6), 1..6 = Player Defensive Zones
var approach_distance: int = 0 # Steps remaining in North Approach Area before entering Front Zone
var at_wall: bool = false
var base_hp_per_unit: int = 10
var base_atk_per_unit: int = 1
var base_def_per_unit: int = 0
var move_speed_ticks: int = 1
var ticks_until_advance: int = 1
var current_hp_pool: int = 10
var max_hp_pool: int = 10
var special_trait: String = ""
var target_priority: String = ""
var is_boss: bool = false


func _init(
	p_group_id: String = "",
	p_enemy_type: String = EnemyArchetype.ARCHETYPE_GOBLIN_SWARM,
	p_quantity: int = 1,
	p_current_zone: String = BattlefieldZone.ZONE_OUTER_FIELD,
	p_is_boss: bool = false,
	p_lane: String = "",
	p_approach_distance: int = 0
) -> void:
	group_id = p_group_id.strip_edges()
	enemy_type = p_enemy_type.strip_edges().to_upper()
	quantity = maxi(0, p_quantity)
	current_zone = p_current_zone.strip_edges().to_upper()
	target_zone = ""
	is_boss = p_is_boss
	lane = _resolve_initial_lane(p_lane, current_zone)
	tactical_zone = resolve_tactical_zone(current_zone, lane)
	approach_distance = maxi(0, p_approach_distance) if current_zone == BattlefieldZone.ZONE_OUTER_FIELD else 0
	at_wall = current_zone in [BattlefieldZone.ZONE_WALL, BattlefieldZone.ZONE_GATE, BattlefieldZone.ZONE_FORTRESS]
	
	if EnemyArchetype.is_valid_archetype(enemy_type):
		var def: Dictionary = EnemyArchetype.get_definition(enemy_type)
		base_hp_per_unit = int(def.get("base_hp", 10))
		base_atk_per_unit = int(def.get("base_atk", 1))
		base_def_per_unit = int(def.get("base_def", 0))
		move_speed_ticks = int(def.get("move_speed_ticks", 1))
		special_trait = str(def.get("special_trait", ""))
		target_priority = str(def.get("target_priority", ""))
	else:
		base_hp_per_unit = 10
		base_atk_per_unit = 1
		base_def_per_unit = 0
		move_speed_ticks = 1
		special_trait = ""
		target_priority = ""
		
	# Scaling atribut khusus jika merupakan bos
	if is_boss:
		base_hp_per_unit = int(base_hp_per_unit * 2.5)
		base_atk_per_unit = int(base_atk_per_unit * 1.5)
		base_def_per_unit = int(base_def_per_unit * 1.25)
		special_trait = "BOSS_ELITE" if special_trait == "" else special_trait + "_BOSS"
		
	max_hp_pool = base_hp_per_unit * quantity
	current_hp_pool = max_hp_pool
	ticks_until_advance = move_speed_ticks


func apply_damage(amount: int) -> int:
	if amount <= 0 or current_hp_pool <= 0:
		return 0
	var actual_damage: int = mini(amount, current_hp_pool)
	current_hp_pool -= actual_damage
	if current_hp_pool <= 0:
		current_hp_pool = 0
		quantity = 0
	else:
		quantity = int(ceil(float(current_hp_pool) / float(maxi(1, base_hp_per_unit))))
	return actual_damage


func is_defeated() -> bool:
	return quantity <= 0 or current_hp_pool <= 0


static func is_valid_lane(p_lane: String) -> bool:
	return p_lane.strip_edges().to_upper() in VALID_LANES


static func _resolve_initial_lane(p_lane: String, p_zone: String) -> String:
	var cleaned: String = p_lane.strip_edges().to_upper()
	if is_valid_lane(cleaned):
		return cleaned
	match p_zone.strip_edges().to_upper():
		BattlefieldZone.ZONE_LEFT_FLANK, BattlefieldZone.ZONE_WALL:
			return LANE_LEFT
		BattlefieldZone.ZONE_RIGHT_FLANK:
			return LANE_RIGHT
		_:
			return LANE_CENTER


static func resolve_tactical_zone(p_zone: String, p_lane: String) -> int:
	var z: String = p_zone.strip_edges().to_upper()
	var l: String = p_lane.strip_edges().to_upper()
	match z:
		BattlefieldZone.ZONE_OUTER_FIELD:
			return 0
		BattlefieldZone.ZONE_LEFT_FLANK:
			return 1
		BattlefieldZone.ZONE_CENTER_APPROACH:
			return 2
		BattlefieldZone.ZONE_RIGHT_FLANK:
			return 3
		BattlefieldZone.ZONE_WALL:
			if l == LANE_RIGHT:
				return 6
			return 4
		BattlefieldZone.ZONE_GATE, BattlefieldZone.ZONE_FORTRESS:
			if l == LANE_LEFT:
				return 4
			if l == LANE_RIGHT:
				return 6
			return 5
		_:
			return 0


func get_front_zone_for_lane() -> String:
	match lane:
		LANE_LEFT:
			return BattlefieldZone.ZONE_LEFT_FLANK
		LANE_RIGHT:
			return BattlefieldZone.ZONE_RIGHT_FLANK
		_:
			return BattlefieldZone.ZONE_CENTER_APPROACH


func get_front_tactical_zone_for_lane() -> int:
	match lane:
		LANE_LEFT:
			return 1
		LANE_RIGHT:
			return 3
		_:
			return 2


func get_rear_zone_for_lane() -> String:
	match lane:
		LANE_LEFT, LANE_RIGHT:
			return BattlefieldZone.ZONE_WALL
		_:
			return BattlefieldZone.ZONE_GATE


func get_rear_tactical_zone_for_lane() -> int:
	match lane:
		LANE_LEFT:
			return 4
		LANE_RIGHT:
			return 6
		_:
			return 5


func get_approach_stage_label() -> String:
	if tactical_zone == 0:
		if approach_distance >= 2:
			return "FAR"
		elif approach_distance == 1:
			return "MID"
		else:
			return "NEAR"
	if at_wall:
		return "AT_WALL"
	return "Z%d" % tactical_zone


func validate_invariants() -> bool:
	if group_id.is_empty():
		return false
	if not EnemyArchetype.is_valid_archetype(enemy_type):
		return false
	if quantity < 0:
		return false
	if not BattlefieldZone.is_valid_zone(current_zone):
		return false
	if target_zone != "" and not BattlefieldZone.is_valid_zone(target_zone):
		return false
	if not is_valid_lane(lane):
		return false
	if tactical_zone < 0 or tactical_zone > 6:
		return false
	if approach_distance < 0:
		return false
	if base_hp_per_unit <= 0:
		return false
	if base_atk_per_unit < 0:
		return false
	if base_def_per_unit < 0:
		return false
	if move_speed_ticks <= 0:
		return false
	if current_hp_pool < 0 or current_hp_pool > max_hp_pool:
		return false
	if max_hp_pool < 0:
		return false
	# Invarian relasi kuantitas dan HP
	if quantity == 0 and current_hp_pool != 0:
		return false
	if quantity > 0 and current_hp_pool == 0:
		return false
	return true


func clone() -> EnemyGroup:
	var copy = EnemyGroup.new(group_id, enemy_type, quantity, current_zone, is_boss, lane, approach_distance)
	copy.target_zone = target_zone
	copy.lane = lane
	copy.tactical_zone = tactical_zone
	copy.approach_distance = approach_distance
	copy.at_wall = at_wall
	copy.base_hp_per_unit = base_hp_per_unit
	copy.base_atk_per_unit = base_atk_per_unit
	copy.base_def_per_unit = base_def_per_unit
	copy.move_speed_ticks = move_speed_ticks
	copy.ticks_until_advance = ticks_until_advance
	copy.max_hp_pool = max_hp_pool
	copy.current_hp_pool = current_hp_pool
	copy.special_trait = special_trait
	copy.target_priority = target_priority
	return copy


func to_dictionary() -> Dictionary:
	return {
		"group_id": group_id,
		"enemy_type": enemy_type,
		"quantity": quantity,
		"current_zone": current_zone,
		"target_zone": target_zone,
		"lane": lane,
		"tactical_zone": tactical_zone,
		"approach_distance": approach_distance,
		"approach_stage": get_approach_stage_label(),
		"at_wall": at_wall,
		"base_hp_per_unit": base_hp_per_unit,
		"base_atk_per_unit": base_atk_per_unit,
		"base_def_per_unit": base_def_per_unit,
		"move_speed_ticks": move_speed_ticks,
		"ticks_until_advance": ticks_until_advance,
		"current_hp_pool": current_hp_pool,
		"max_hp_pool": max_hp_pool,
		"special_trait": special_trait,
		"target_priority": target_priority,
		"is_boss": is_boss
	}


static func from_dictionary(dict: Dictionary) -> EnemyGroup:
	if dict.is_empty():
		return null
	var gid: String = str(dict.get("group_id", ""))
	var etype: String = str(dict.get("enemy_type", EnemyArchetype.ARCHETYPE_GOBLIN_SWARM))
	var qty: int = int(dict.get("quantity", 0))
	var czone: String = str(dict.get("current_zone", BattlefieldZone.ZONE_OUTER_FIELD))
	var boss: bool = bool(dict.get("is_boss", false))
	var pl: String = str(dict.get("lane", ""))
	var app_dist: int = int(dict.get("approach_distance", 0))

	var eg := EnemyGroup.new(gid, etype, qty, czone, boss, pl, app_dist)
	eg.target_zone = str(dict.get("target_zone", ""))
	if dict.has("tactical_zone"):
		eg.tactical_zone = clampi(int(dict.get("tactical_zone", eg.tactical_zone)), 0, 6)
	eg.at_wall = bool(dict.get("at_wall", eg.at_wall))
	eg.base_hp_per_unit = int(dict.get("base_hp_per_unit", eg.base_hp_per_unit))
	eg.base_atk_per_unit = int(dict.get("base_atk_per_unit", eg.base_atk_per_unit))
	eg.base_def_per_unit = int(dict.get("base_def_per_unit", eg.base_def_per_unit))
	eg.move_speed_ticks = int(dict.get("move_speed_ticks", eg.move_speed_ticks))
	eg.ticks_until_advance = int(dict.get("ticks_until_advance", eg.ticks_until_advance))
	eg.max_hp_pool = int(dict.get("max_hp_pool", eg.max_hp_pool))
	eg.current_hp_pool = int(dict.get("current_hp_pool", eg.current_hp_pool))
	eg.special_trait = str(dict.get("special_trait", eg.special_trait))
	eg.target_priority = str(dict.get("target_priority", eg.target_priority))
	return eg
