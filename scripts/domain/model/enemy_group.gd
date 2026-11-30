class_name EnemyGroup
extends RefCounted

## EnemyGroup
## Aggregate domain model untuk sekelompok musuh di medan pertempuran (Phase 6A).
## Mematuhi prinsip "No Individual Entity": musuh dikelompokkan secara agregat per arketipe.
## Tidak berupa Node di SceneTree, tidak mengalokasikan visual, dan sepenuhnya serializable.
## Mengelola kuantitas hidup, kolam HP teragregasi, posisi zona, dan status bos.

const MonsterTaxonomyScript = preload("res://scripts/domain/content/monster_taxonomy.gd")
const EnemyContentDataScript = preload("res://scripts/domain/content/enemy_content_data.gd")
const BossContentDataScript = preload("res://scripts/domain/content/boss_content_data.gd")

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
var arrival_delay_ticks: int = 0 # Phase 8D: Optional ticks before group starts advancing in North Approach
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

# Phase 8B Data-Driven Content & Combat Mechanics Fields (backward-compatible defaults)
var content_id: String = ""
var family_id: String = ""
var monster_type: String = ""
var monster_class: String = MonsterTaxonomyScript.CLASS_BASIC
var movement_domain: String = MonsterTaxonomyScript.MOVEMENT_GROUND
var base_mdef_per_unit: int = 0
var base_aspd: float = 1.0
var attack_range: int = 1
var threat_cost_per_unit: float = 1.0
var outside_threat_budget: bool = false
var monster_core_type: String = MonsterTaxonomyScript.CORE_BASIC
var monster_material_id: String = ""
var trait_definitions: Array = []

# Runtime Deterministic Trait / Boss Mechanics State
var resurrection_count: int = 0
var max_resurrections: int = 0
var resurrection_restore_ratio: float = 0.50
var resurrection_chances: Array = []
var phase_2_activated: bool = false
var phase_2_hp_threshold: float = 0.50
var phase_2_atk_bonus: float = 0.0
var phase_2_aspd_bonus: float = 0.0
var aura_config: Dictionary = {}
var blood_drain_ratio: float = 0.0
var hp_threshold_buffs: Array = []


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


# ==============================================================================
# PHASE 8B DATA-DRIVEN FACTORIES & DETERMINISTIC COMBAT MECHANICS
# ==============================================================================

static func from_enemy_content(
	p_group_id: String,
	data: EnemyContentDataScript,
	p_quantity: int = 1,
	p_current_zone: String = BattlefieldZone.ZONE_OUTER_FIELD,
	p_lane: String = LANE_CENTER,
	p_approach_distance: int = 2,
	p_arrival_delay_ticks: int = 0
) -> EnemyGroup:
	if data == null:
		return null
	var legacy_type: String = data.legacy_archetype_ref if not data.legacy_archetype_ref.is_empty() else data.id.to_upper()
	var eg := EnemyGroup.new(p_group_id, legacy_type, p_quantity, p_current_zone, false, p_lane, p_approach_distance)
	eg.arrival_delay_ticks = maxi(0, p_arrival_delay_ticks)
	eg.content_id = data.id
	eg.family_id = data.family_id
	eg.monster_type = data.monster_type
	eg.monster_class = data.monster_class
	eg.movement_domain = data.movement_domain
	eg.base_hp_per_unit = int(data.base_stats.get("hp", 10))
	eg.base_atk_per_unit = int(data.base_stats.get("atk", 1))
	eg.base_def_per_unit = int(data.base_stats.get("def", 0))
	eg.base_mdef_per_unit = int(data.base_stats.get("mdef", 0))
	eg.base_aspd = float(data.base_stats.get("aspd", 1.0))
	eg.attack_range = int(data.base_stats.get("range", 1))
	eg.move_speed_ticks = int(data.movement_profile.get("move_speed_ticks", 1))
	eg.ticks_until_advance = eg.move_speed_ticks
	eg.target_priority = str(data.attack_profile.get("target_priority", MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL))
	eg.special_trait = ",".join(data.traits) if not data.traits.is_empty() else ""
	eg.threat_cost_per_unit = data.threat_cost
	eg.outside_threat_budget = false
	eg.monster_core_type = str(data.reward_profile.get("monster_core_type", MonsterTaxonomyScript.get_core_type_for_class(data.monster_class)))
	eg.monster_material_id = str(data.reward_profile.get("monster_material_id", ""))
	eg.max_hp_pool = eg.base_hp_per_unit * eg.quantity
	eg.current_hp_pool = eg.max_hp_pool
	eg._configure_traits_from_list(data.trait_definitions)
	return eg


static func from_boss_content(
	p_group_id: String,
	data: BossContentDataScript,
	p_current_zone: String = BattlefieldZone.ZONE_OUTER_FIELD,
	p_lane: String = LANE_CENTER,
	p_approach_distance: int = 2,
	p_arrival_delay_ticks: int = 0
) -> EnemyGroup:
	if data == null:
		return null
	var eg := EnemyGroup.new(p_group_id, data.id.to_upper(), 1, p_current_zone, true, p_lane, p_approach_distance)
	eg.arrival_delay_ticks = maxi(0, p_arrival_delay_ticks)
	eg.content_id = data.id
	eg.family_id = data.family_id
	eg.monster_type = data.monster_type
	eg.monster_class = MonsterTaxonomyScript.CLASS_BOSS
	eg.movement_domain = data.movement_domain
	eg.base_hp_per_unit = int(data.base_stats.get("hp", 100))
	eg.base_atk_per_unit = int(data.base_stats.get("atk", 10))
	eg.base_def_per_unit = int(data.base_stats.get("def", 0))
	eg.base_mdef_per_unit = int(data.base_stats.get("mdef", 0))
	eg.base_aspd = float(data.base_stats.get("aspd", 1.0))
	eg.attack_range = int(data.base_stats.get("range", 1))
	eg.move_speed_ticks = int(data.movement_profile.get("move_speed_ticks", 2))
	eg.ticks_until_advance = eg.move_speed_ticks
	eg.target_priority = str(data.attack_profile.get("target_priority", MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL))
	eg.special_trait = ",".join(data.traits) if not data.traits.is_empty() else "BOSS"
	eg.threat_cost_per_unit = data.threat_cost
	eg.outside_threat_budget = data.outside_threat_budget
	eg.monster_core_type = str(data.reward_profile.get("monster_core_type", MonsterTaxonomyScript.CORE_BOSS))
	eg.monster_material_id = str(data.reward_profile.get("monster_material_id", ""))
	eg.max_hp_pool = eg.base_hp_per_unit
	eg.current_hp_pool = eg.max_hp_pool

	var mc: Dictionary = data.mechanics_config
	if mc.has("resurrection") and mc["resurrection"] is Dictionary:
		var r_cfg: Dictionary = mc["resurrection"] as Dictionary
		eg.max_resurrections = int(r_cfg.get("max_resurrections", 0))
		eg.resurrection_restore_ratio = float(r_cfg.get("restore_hp_ratio", 0.50))
		eg.resurrection_chances = (r_cfg.get("chances", [1.0]) as Array).duplicate(true)
	if mc.has("phase_2") and mc["phase_2"] is Dictionary:
		var p2_cfg: Dictionary = mc["phase_2"] as Dictionary
		eg.phase_2_hp_threshold = float(p2_cfg.get("hp_threshold_ratio", 0.50))
		eg.phase_2_atk_bonus = float(p2_cfg.get("atk_bonus", 0.0))
		eg.phase_2_aspd_bonus = float(p2_cfg.get("aspd_bonus", 0.0))
	if mc.has("aura") and mc["aura"] is Dictionary:
		eg.aura_config = (mc["aura"] as Dictionary).duplicate(true)
	return eg


func _configure_traits_from_list(p_defs: Array) -> void:
	trait_definitions = p_defs.duplicate(true)
	aura_config = {}
	blood_drain_ratio = 0.0
	hp_threshold_buffs = []
	max_resurrections = 0
	resurrection_chances = []
	for item in trait_definitions:
		if not (item is Dictionary):
			continue
		var td: Dictionary = item as Dictionary
		var kind: String = str(td.get("kind", "")).strip_edges().to_upper()
		match kind:
			"AURA":
				aura_config = td.duplicate(true)
			"RESURRECTION":
				max_resurrections = int(td.get("max_resurrections", 0))
				resurrection_restore_ratio = float(td.get("restore_hp_ratio", 0.50))
				resurrection_chances = (td.get("chances", [1.0]) as Array).duplicate(true)
			"ON_HIT_LIFESTEAL":
				blood_drain_ratio = float(td.get("heal_ratio_of_actual_damage", 0.0))
			"HP_THRESHOLD_BUFF":
				hp_threshold_buffs.append(td.duplicate(true))


## Remaining Threat aktual berdasarkan monster hidup yang termasuk dalam Threat Budget.
## Boss di luar Threat Budget mengembalikan 0.0.
func get_remaining_threat() -> float:
	if outside_threat_budget or is_defeated():
		return 0.0
	return float(quantity) * threat_cost_per_unit


func get_hp_ratio() -> float:
	if max_hp_pool <= 0:
		return 0.0
	return clampf(float(current_hp_pool) / float(max_hp_pool), 0.0, 1.0)


func has_active_aura() -> bool:
	return (not is_defeated()) and (not aura_config.is_empty())


## Evaluasi deterministic seeded roll [0.0, 1.0) tanpa memanggil global RNG
static func _deterministic_roll(seed_val: int, salt: String, index_val: int) -> float:
	var h: int = abs(("%d|%s|%d" % [seed_val, salt, index_val]).hash())
	return float(h % 10000) / 10000.0


## Menerapkan damage sekaligus memproses mekanik Resurrection (Dullahan 1x, Skeleton Knight 2x)
## dan Dullahan Phase 2 (sekali aktif saat HP < 50% Max HP, tidak pernah stack ulang).
func apply_damage_with_mechanics(amount: int, seed_val: int = 42, roll_index: int = 0) -> Dictionary:
	if amount <= 0 or current_hp_pool <= 0:
		return {
			"actual_damage": 0,
			"resurrected": false,
			"phase_2_triggered_now": false,
			"defeated": is_defeated()
		}

	var actual_damage: int = mini(amount, current_hp_pool)
	current_hp_pool -= actual_damage

	var resurrected: bool = false
	var phase_2_now: bool = false

	if current_hp_pool <= 0:
		current_hp_pool = 0
		if resurrection_count < max_resurrections:
			var chance: float = 1.0
			if resurrection_count < resurrection_chances.size():
				chance = clampf(float(resurrection_chances[resurrection_count]), 0.0, 1.0)
			var roll: float = _deterministic_roll(seed_val, group_id + "_revive", resurrection_count * 31 + roll_index)
			if chance >= 1.0 or roll < chance:
				resurrection_count += 1
				current_hp_pool = maxi(1, int(floor(float(max_hp_pool) * resurrection_restore_ratio)))
				quantity = maxi(1, int(ceil(float(current_hp_pool) / float(maxi(1, base_hp_per_unit)))))
				resurrected = true
			else:
				quantity = 0
		else:
			quantity = 0
	else:
		quantity = int(ceil(float(current_hp_pool) / float(maxi(1, base_hp_per_unit))))

	# Evaluasi trigger Dullahan Phase 2 (hanya saat masih hidup & belum pernah aktif)
	if not is_defeated() and (not phase_2_activated) and (phase_2_atk_bonus > 0.0 or phase_2_aspd_bonus > 0.0):
		if get_hp_ratio() < phase_2_hp_threshold:
			phase_2_activated = true
			phase_2_now = true

	return {
		"actual_damage": actual_damage,
		"resurrected": resurrected,
		"resurrection_count": resurrection_count,
		"phase_2_triggered_now": phase_2_now,
		"phase_2_activated": phase_2_activated,
		"defeated": is_defeated()
	}


## Blood Drain (Bloodwing Bat): heal berdasarkan damage aktual setelah mitigasi, bukan raw ATK.
func apply_blood_drain(actual_post_mitigation_damage: int) -> int:
	if blood_drain_ratio <= 0.0 or actual_post_mitigation_damage <= 0 or is_defeated():
		return 0
	var heal_raw: int = int(floor(float(actual_post_mitigation_damage) * blood_drain_ratio))
	if heal_raw <= 0:
		return 0
	var before_hp: int = current_hp_pool
	current_hp_pool = mini(max_hp_pool, current_hp_pool + heal_raw)
	quantity = maxi(1, int(ceil(float(current_hp_pool) / float(maxi(1, base_hp_per_unit)))))
	return current_hp_pool - before_hp


## Menghitung stat tempur efektif secara deterministik dari base stat (tanpa merusak base stat
## dan tanpa stacking tiap frame): mencakup Berserk, Crystal Armor, Phase 2, dan Aura family.
func get_effective_combat_stats(all_battle_groups: Array = []) -> Dictionary:
	var atk_mult: float = 1.0
	var def_mult: float = 1.0
	var mdef_mult: float = 1.0
	var aspd_mult: float = 1.0

	var hp_ratio: float = get_hp_ratio()

	# 1. Self HP-threshold traits (Orc Berserker <= 50%, Crystal Golem >= 75%)
	for buff in hp_threshold_buffs:
		if not (buff is Dictionary):
			continue
		var b: Dictionary = buff as Dictionary
		var cond: String = str(b.get("condition", "")).to_upper()
		var thresh: float = float(b.get("hp_threshold_ratio", 0.50))
		var active: bool = false
		match cond:
			"HP_LTE":
				active = (not is_defeated()) and (hp_ratio <= thresh + 0.0001)
			"HP_LT":
				active = (not is_defeated()) and (hp_ratio < thresh)
			"HP_GTE":
				active = (not is_defeated()) and (hp_ratio >= thresh - 0.0001)
			"HP_GT":
				active = (not is_defeated()) and (hp_ratio > thresh)
		if active:
			atk_mult += float(b.get("atk_bonus", 0.0))
			def_mult += float(b.get("def_bonus", 0.0))
			mdef_mult += float(b.get("mdef_bonus", 0.0))
			aspd_mult += float(b.get("aspd_bonus", 0.0))

	# 2. Sticky Boss Phase 2 (diterapkan tepat 1x, tidak pernah stack ulang)
	if phase_2_activated:
		atk_mult += phase_2_atk_bonus
		aspd_mult += phase_2_aspd_bonus

	# 3. Family Auras dari unit hidup pada battlefield/zone area (Goblin Warlord & Dullahan)
	# Tidak pernah berlaku lintas family dan langsung hilang saat sumber aura mati.
	var applied_aura_ids: Dictionary = {}
	for other in all_battle_groups:
		if not (other is EnemyGroup):
			continue
		var src: EnemyGroup = other as EnemyGroup
		if not src.has_active_aura():
			continue
		var ac: Dictionary = src.aura_config
		var aura_id: String = str(ac.get("trait_id", src.group_id))
		if applied_aura_ids.has(aura_id):
			continue
		if bool(ac.get("exclude_self", true)) and src == self:
			continue
		var target_fam: String = str(ac.get("target_family", "")).strip_edges().to_lower()
		if target_fam.is_empty() or family_id != target_fam:
			continue
		var target_classes: Array = ac.get("target_classes", [])
		if not target_classes.is_empty() and not (monster_class in target_classes):
			continue
		# Gunakan relasi zone/lane eksisting: zona sama atau lane sama saat sudah turun ke medan perang
		var same_area: bool = (src.tactical_zone == tactical_zone) or (src.current_zone == current_zone) or (src.lane == lane and src.tactical_zone > 0 and tactical_zone > 0)
		if not same_area:
			continue
		applied_aura_ids[aura_id] = true
		atk_mult += float(ac.get("atk_bonus", 0.0))
		def_mult += float(ac.get("def_bonus", 0.0))
		mdef_mult += float(ac.get("mdef_bonus", 0.0))
		aspd_mult += float(ac.get("aspd_bonus", 0.0))

	return {
		"atk": int(round(float(base_atk_per_unit) * atk_mult)),
		"def": int(round(float(base_def_per_unit) * def_mult)),
		"mdef": int(round(float(base_mdef_per_unit) * mdef_mult)),
		"aspd": snappedf(base_aspd * aspd_mult, 0.001),
		"atk_multiplier": atk_mult,
		"def_multiplier": def_mult,
		"mdef_multiplier": mdef_mult,
		"aspd_multiplier": aspd_mult,
		"active_auras": applied_aura_ids.keys()
	}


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
	if content_id.is_empty() and not EnemyArchetype.is_valid_archetype(enemy_type):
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
	if arrival_delay_ticks < 0:
		return false
	if base_hp_per_unit <= 0:
		return false
	if base_atk_per_unit < 0:
		return false
	if base_def_per_unit < 0:
		return false
	if base_mdef_per_unit < 0:
		return false
	if base_aspd <= 0.0:
		return false
	if attack_range < 1:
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
	copy.arrival_delay_ticks = arrival_delay_ticks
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
	copy.content_id = content_id
	copy.family_id = family_id
	copy.monster_type = monster_type
	copy.monster_class = monster_class
	copy.movement_domain = movement_domain
	copy.base_mdef_per_unit = base_mdef_per_unit
	copy.base_aspd = base_aspd
	copy.attack_range = attack_range
	copy.threat_cost_per_unit = threat_cost_per_unit
	copy.outside_threat_budget = outside_threat_budget
	copy.monster_core_type = monster_core_type
	copy.monster_material_id = monster_material_id
	copy.trait_definitions = trait_definitions.duplicate(true)
	copy.resurrection_count = resurrection_count
	copy.max_resurrections = max_resurrections
	copy.resurrection_restore_ratio = resurrection_restore_ratio
	copy.resurrection_chances = resurrection_chances.duplicate(true)
	copy.phase_2_activated = phase_2_activated
	copy.phase_2_hp_threshold = phase_2_hp_threshold
	copy.phase_2_atk_bonus = phase_2_atk_bonus
	copy.phase_2_aspd_bonus = phase_2_aspd_bonus
	copy.aura_config = aura_config.duplicate(true)
	copy.blood_drain_ratio = blood_drain_ratio
	copy.hp_threshold_buffs = hp_threshold_buffs.duplicate(true)
	return copy


func to_dictionary() -> Dictionary:
	return {
		"group_id": group_id,
		"enemy_type": enemy_type,
		"content_id": content_id,
		"family_id": family_id,
		"monster_type": monster_type,
		"monster_class": monster_class,
		"movement_domain": movement_domain,
		"quantity": quantity,
		"current_zone": current_zone,
		"target_zone": target_zone,
		"lane": lane,
		"tactical_zone": tactical_zone,
		"approach_distance": approach_distance,
		"arrival_delay_ticks": arrival_delay_ticks,
		"approach_stage": get_approach_stage_label(),
		"at_wall": at_wall,
		"base_hp_per_unit": base_hp_per_unit,
		"base_atk_per_unit": base_atk_per_unit,
		"base_def_per_unit": base_def_per_unit,
		"base_mdef_per_unit": base_mdef_per_unit,
		"base_aspd": base_aspd,
		"attack_range": attack_range,
		"move_speed_ticks": move_speed_ticks,
		"ticks_until_advance": ticks_until_advance,
		"current_hp_pool": current_hp_pool,
		"max_hp_pool": max_hp_pool,
		"special_trait": special_trait,
		"target_priority": target_priority,
		"is_boss": is_boss,
		"threat_cost_per_unit": threat_cost_per_unit,
		"outside_threat_budget": outside_threat_budget,
		"monster_core_type": monster_core_type,
		"monster_material_id": monster_material_id,
		"resurrection_count": resurrection_count,
		"max_resurrections": max_resurrections,
		"phase_2_activated": phase_2_activated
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
	eg.arrival_delay_ticks = maxi(0, int(dict.get("arrival_delay_ticks", 0)))
	eg.target_zone = str(dict.get("target_zone", ""))
	if dict.has("tactical_zone"):
		eg.tactical_zone = clampi(int(dict.get("tactical_zone", eg.tactical_zone)), 0, 6)
	eg.at_wall = bool(dict.get("at_wall", eg.at_wall))
	eg.base_hp_per_unit = int(dict.get("base_hp_per_unit", eg.base_hp_per_unit))
	eg.base_atk_per_unit = int(dict.get("base_atk_per_unit", eg.base_atk_per_unit))
	eg.base_def_per_unit = int(dict.get("base_def_per_unit", eg.base_def_per_unit))
	eg.base_mdef_per_unit = int(dict.get("base_mdef_per_unit", eg.base_mdef_per_unit))
	eg.base_aspd = float(dict.get("base_aspd", eg.base_aspd))
	eg.attack_range = int(dict.get("attack_range", eg.attack_range))
	eg.move_speed_ticks = int(dict.get("move_speed_ticks", eg.move_speed_ticks))
	eg.ticks_until_advance = int(dict.get("ticks_until_advance", eg.ticks_until_advance))
	eg.max_hp_pool = int(dict.get("max_hp_pool", eg.max_hp_pool))
	eg.current_hp_pool = int(dict.get("current_hp_pool", eg.current_hp_pool))
	eg.special_trait = str(dict.get("special_trait", eg.special_trait))
	eg.target_priority = str(dict.get("target_priority", eg.target_priority))
	eg.content_id = str(dict.get("content_id", ""))
	eg.family_id = str(dict.get("family_id", ""))
	eg.monster_type = str(dict.get("monster_type", ""))
	eg.monster_class = str(dict.get("monster_class", MonsterTaxonomyScript.CLASS_BOSS if boss else MonsterTaxonomyScript.CLASS_BASIC))
	eg.movement_domain = str(dict.get("movement_domain", MonsterTaxonomyScript.MOVEMENT_GROUND))
	eg.threat_cost_per_unit = float(dict.get("threat_cost_per_unit", eg.threat_cost_per_unit))
	eg.outside_threat_budget = bool(dict.get("outside_threat_budget", boss))
	eg.monster_core_type = str(dict.get("monster_core_type", MonsterTaxonomyScript.get_core_type_for_class(eg.monster_class)))
	eg.monster_material_id = str(dict.get("monster_material_id", ""))
	eg.resurrection_count = int(dict.get("resurrection_count", 0))
	eg.max_resurrections = int(dict.get("max_resurrections", 0))
	eg.phase_2_activated = bool(dict.get("phase_2_activated", false))
	return eg
