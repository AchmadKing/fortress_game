class_name BossContentData
extends RefCounted

## BossContentData
## Skema data murni (Phase 8A) untuk definisi konten Boss secara data-driven.
## Tidak menentukan roster boss, nama, stat, skill, maupun behavior final (scope Design Gate 8B).
## Bebas dari dependensi Node, SceneTree, UI, dan file I/O.

const ContentIdScript = preload("res://scripts/domain/content/content_id.gd")

var id: String = ""
var display_name: String = ""
var base_stats: Dictionary = {}
var movement_profile: Dictionary = {}
var attack_profile: Dictionary = {}
var traits: Array[String] = []
var threat_cost: int = 1
var reward_profile: Dictionary = {}
var special_mechanics_reference: Array[String] = []
var metadata: Dictionary = {}


func _init(
	p_id: String = "",
	p_display_name: String = "",
	p_base_stats: Dictionary = {},
	p_movement_profile: Dictionary = {},
	p_attack_profile: Dictionary = {},
	p_traits: Array = [],
	p_threat_cost: int = 100,
	p_reward_profile: Dictionary = {},
	p_special_mechanics_ref: Array = [],
	p_metadata: Dictionary = {}
) -> void:
	id = p_id
	display_name = p_display_name.strip_edges()

	base_stats = {
		"hp": int(p_base_stats.get("hp", 0)),
		"atk": int(p_base_stats.get("atk", 0)),
		"def": int(p_base_stats.get("def", 0))
	}

	movement_profile = {
		"move_speed_ticks": int(p_movement_profile.get("move_speed_ticks", 2)),
		"lane_behavior": str(p_movement_profile.get("lane_behavior", "PERSISTENT_LANE")).strip_edges().to_upper(),
		"approach_distance": int(p_movement_profile.get("approach_distance", 2))
	}

	attack_profile = {
		"target_priority": str(p_attack_profile.get("target_priority", "PLAYER_UNIT_THEN_WALL")).strip_edges().to_upper(),
		"attack_pattern": str(p_attack_profile.get("attack_pattern", "BOSS_STANDARD")).strip_edges().to_upper(),
		"range_type": str(p_attack_profile.get("range_type", "MELEE")).strip_edges().to_upper(),
		"structure_damage_multiplier": float(p_attack_profile.get("structure_damage_multiplier", 1.0))
	}

	traits = []
	for t in p_traits:
		var cleaned: String = str(t).strip_edges().to_upper()
		if not cleaned.is_empty():
			traits.append(cleaned)

	threat_cost = p_threat_cost

	reward_profile = {
		"monster_core_per_unit": int(p_reward_profile.get("monster_core_per_unit", 1)),
		"monster_material_weight": float(p_reward_profile.get("monster_material_weight", 1.0)),
		"gold_bonus": int(p_reward_profile.get("gold_bonus", 0))
	}

	special_mechanics_reference = []
	for m in p_special_mechanics_ref:
		var m_clean: String = str(m).strip_edges()
		if not m_clean.is_empty():
			special_mechanics_reference.append(m_clean)

	metadata = p_metadata.duplicate(true)


func validate() -> Dictionary:
	var errors: Array[String] = []

	var id_check: Dictionary = ContentIdScript.validate_with_reason(id, ContentIdScript.NAMESPACE_BOSS)
	if not bool(id_check.get("valid", false)):
		errors.append("INVALID_ID:%s" % str(id_check.get("reason", "UNKNOWN")))

	if display_name.is_empty():
		errors.append("EMPTY_DISPLAY_NAME")

	var hp_val: int = int(base_stats.get("hp", 0))
	var atk_val: int = int(base_stats.get("atk", -1))
	var def_val: int = int(base_stats.get("def", -1))
	if hp_val <= 0:
		errors.append("INVALID_BASE_HP")
	if atk_val < 0:
		errors.append("NEGATIVE_BASE_ATK")
	if def_val < 0:
		errors.append("NEGATIVE_BASE_DEF")

	var speed_ticks: int = int(movement_profile.get("move_speed_ticks", 0))
	var approach_dist: int = int(movement_profile.get("approach_distance", -1))
	var lane_beh: String = str(movement_profile.get("lane_behavior", "")).strip_edges()
	if speed_ticks < 1:
		errors.append("INVALID_MOVE_SPEED_TICKS")
	if approach_dist < 0:
		errors.append("NEGATIVE_APPROACH_DISTANCE")
	if lane_beh.is_empty():
		errors.append("EMPTY_LANE_BEHAVIOR")

	var tgt_prio: String = str(attack_profile.get("target_priority", "")).strip_edges()
	var atk_pat: String = str(attack_profile.get("attack_pattern", "")).strip_edges()
	var rng_type: String = str(attack_profile.get("range_type", "")).strip_edges()
	var struct_mult: float = float(attack_profile.get("structure_damage_multiplier", -1.0))
	if tgt_prio.is_empty():
		errors.append("EMPTY_TARGET_PRIORITY")
	if atk_pat.is_empty():
		errors.append("EMPTY_ATTACK_PATTERN")
	if rng_type.is_empty():
		errors.append("EMPTY_RANGE_TYPE")
	if is_nan(struct_mult) or is_inf(struct_mult) or struct_mult < 0.0:
		errors.append("INVALID_STRUCTURE_DAMAGE_MULTIPLIER")

	var seen_traits: Dictionary = {}
	for t in traits:
		if t.is_empty():
			errors.append("EMPTY_TRAIT_ENTRY")
		elif seen_traits.has(t):
			errors.append("DUPLICATE_TRAIT:%s" % t)
		else:
			seen_traits[t] = true

	if threat_cost < 1:
		errors.append("INVALID_THREAT_COST")

	var core_per: int = int(reward_profile.get("monster_core_per_unit", -1))
	var mat_weight: float = float(reward_profile.get("monster_material_weight", -1.0))
	var gold_bonus: int = int(reward_profile.get("gold_bonus", -1))
	if core_per < 0:
		errors.append("NEGATIVE_MONSTER_CORE_REWARD")
	if is_nan(mat_weight) or is_inf(mat_weight) or mat_weight < 0.0:
		errors.append("INVALID_MATERIAL_WEIGHT")
	if gold_bonus < 0:
		errors.append("NEGATIVE_GOLD_BONUS")

	var seen_mechs: Dictionary = {}
	for m in special_mechanics_reference:
		if m.is_empty():
			errors.append("EMPTY_SPECIAL_MECHANIC_REF")
		elif seen_mechs.has(m):
			errors.append("DUPLICATE_SPECIAL_MECHANIC_REF:%s" % m)
		else:
			seen_mechs[m] = true

	return {
		"valid": errors.is_empty(),
		"errors": errors
	}


func validate_invariants() -> bool:
	return bool(validate().get("valid", false))


func clone() -> BossContentData:
	var traits_copy: Array = []
	for t in traits:
		traits_copy.append(t)
	var mechs_copy: Array = []
	for m in special_mechanics_reference:
		mechs_copy.append(m)
	return new(
		id,
		display_name,
		base_stats.duplicate(true),
		movement_profile.duplicate(true),
		attack_profile.duplicate(true),
		traits_copy,
		threat_cost,
		reward_profile.duplicate(true),
		mechs_copy,
		metadata.duplicate(true)
	)


func to_dictionary() -> Dictionary:
	var traits_out: Array = []
	for t in traits:
		traits_out.append(t)
	var mechs_out: Array = []
	for m in special_mechanics_reference:
		mechs_out.append(m)
	return {
		"id": id,
		"display_name": display_name,
		"base_stats": base_stats.duplicate(true),
		"movement_profile": movement_profile.duplicate(true),
		"attack_profile": attack_profile.duplicate(true),
		"traits": traits_out,
		"threat_cost": threat_cost,
		"reward_profile": reward_profile.duplicate(true),
		"special_mechanics_reference": mechs_out,
		"metadata": metadata.duplicate(true)
	}


static func from_dictionary(data: Dictionary) -> BossContentData:
	if data.is_empty():
		return new()
	var bs: Dictionary = data.get("base_stats", {}) if data.get("base_stats", null) is Dictionary else {}
	var mp: Dictionary = data.get("movement_profile", {}) if data.get("movement_profile", null) is Dictionary else {}
	var ap: Dictionary = data.get("attack_profile", {}) if data.get("attack_profile", null) is Dictionary else {}
	var tr: Array = data.get("traits", []) if data.get("traits", null) is Array else []
	var rp: Dictionary = data.get("reward_profile", {}) if data.get("reward_profile", null) is Dictionary else {}
	var sm: Array = data.get("special_mechanics_reference", []) if data.get("special_mechanics_reference", null) is Array else []
	var md: Dictionary = data.get("metadata", {}) if data.get("metadata", null) is Dictionary else {}
	return new(
		str(data.get("id", "")),
		str(data.get("display_name", "")),
		bs,
		mp,
		ap,
		tr,
		int(data.get("threat_cost", 100)),
		rp,
		sm,
		md
	)
