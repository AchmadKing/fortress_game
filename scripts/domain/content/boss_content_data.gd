class_name BossContentData
extends RefCounted

## BossContentData
## Skema data murni (Phase 8A + extended Phase 8B) untuk definisi konten Boss secara data-driven.
## Mendukung family_id, monster_type, monster_class ("BOSS"), full 7 combat stats,
## outside_threat_budget, delayed spawn trigger (remaining threat <= 50%),
## resurrection config, phase 2 config, family aura config, BOSS_MONSTER_CORE,
## dan monster_material_id terpisah.
## Bebas dari dependensi Node, SceneTree, UI, dan file I/O.

const ContentIdScript = preload("res://scripts/domain/content/content_id.gd")
const MonsterTaxonomyScript = preload("res://scripts/domain/content/monster_taxonomy.gd")

var id: String = ""
var display_name: String = ""
var family_id: String = ""
var monster_type: String = ""
var monster_class: String = MonsterTaxonomyScript.CLASS_BOSS
var movement_domain: String = MonsterTaxonomyScript.MOVEMENT_GROUND
var outside_threat_budget: bool = true
var base_stats: Dictionary = {}
var movement_profile: Dictionary = {}
var attack_profile: Dictionary = {}
var traits: Array[String] = []
var threat_cost: float = 0.0
var spawn_trigger: Dictionary = {}
var mechanics_config: Dictionary = {}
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
	p_threat_cost: float = 0.0,
	p_reward_profile: Dictionary = {},
	p_special_mechanics_ref: Array = [],
	p_metadata: Dictionary = {},
	p_family_id: String = "",
	p_monster_type: String = "",
	p_movement_domain: String = MonsterTaxonomyScript.MOVEMENT_GROUND,
	p_outside_threat_budget: bool = true,
	p_spawn_trigger: Dictionary = {},
	p_mechanics_config: Dictionary = {}
) -> void:
	id = p_id
	display_name = p_display_name.strip_edges()
	family_id = p_family_id.strip_edges().to_lower()
	monster_type = p_monster_type.strip_edges().to_upper()
	monster_class = MonsterTaxonomyScript.CLASS_BOSS
	movement_domain = p_movement_domain.strip_edges().to_upper()
	if movement_domain.is_empty():
		movement_domain = MonsterTaxonomyScript.MOVEMENT_GROUND
	outside_threat_budget = p_outside_threat_budget

	var speed_lbl: String = str(p_base_stats.get("speed_label", p_movement_profile.get("speed_label", "MEDIUM"))).strip_edges().to_upper()
	base_stats = {
		"hp": int(p_base_stats.get("hp", 0)),
		"atk": int(p_base_stats.get("atk", 0)),
		"def": int(p_base_stats.get("def", p_base_stats.get("pdef", 0))),
		"mdef": int(p_base_stats.get("mdef", 0)),
		"aspd": float(p_base_stats.get("aspd", 1.0)),
		"range": int(p_base_stats.get("range", 1)),
		"speed_label": speed_lbl
	}

	var default_ticks: int = MonsterTaxonomyScript.speed_label_to_ticks(speed_lbl)
	movement_profile = {
		"move_speed_ticks": int(p_movement_profile.get("move_speed_ticks", default_ticks)),
		"speed_label": speed_lbl,
		"movement_domain": movement_domain,
		"lane_behavior": str(p_movement_profile.get("lane_behavior", "PERSISTENT_LANE")).strip_edges().to_upper(),
		"approach_distance": int(p_movement_profile.get("approach_distance", 2))
	}

	attack_profile = {
		"target_priority": str(p_attack_profile.get("target_priority", MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL)).strip_edges().to_upper(),
		"attack_pattern": str(p_attack_profile.get("attack_pattern", "BOSS_STANDARD")).strip_edges().to_upper(),
		"range_type": str(p_attack_profile.get("range_type", "MELEE")).strip_edges().to_upper(),
		"structure_damage_multiplier": float(p_attack_profile.get("structure_damage_multiplier", 1.0))
	}

	traits = []
	for t in p_traits:
		var cleaned: String = str(t).strip_edges().to_upper()
		if not cleaned.is_empty():
			traits.append(cleaned)

	threat_cost = float(p_threat_cost)

	spawn_trigger = {
		"type": str(p_spawn_trigger.get("type", "REMAINING_THREAT_RATIO")).strip_edges().to_upper(),
		"threshold_ratio": float(p_spawn_trigger.get("threshold_ratio", 0.50)),
		"max_spawns_per_battle": int(p_spawn_trigger.get("max_spawns_per_battle", 1))
	}

	mechanics_config = p_mechanics_config.duplicate(true)

	reward_profile = {
		"monster_core_type": str(p_reward_profile.get("monster_core_type", MonsterTaxonomyScript.CORE_BOSS)).strip_edges().to_upper(),
		"monster_core_per_unit": int(p_reward_profile.get("monster_core_per_unit", 1)),
		"monster_material_id": str(p_reward_profile.get("monster_material_id", "")).strip_edges().to_lower(),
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

	if not family_id.is_empty() and not MonsterTaxonomyScript.is_active_family(family_id):
		errors.append("INVALID_MONSTER_FAMILY:%s" % family_id)

	if not monster_type.is_empty() and not MonsterTaxonomyScript.is_active_type(monster_type):
		errors.append("INVALID_MONSTER_TYPE:%s" % monster_type)

	if monster_class != MonsterTaxonomyScript.CLASS_BOSS:
		errors.append("INVALID_BOSS_CLASS:%s" % monster_class)

	if not MonsterTaxonomyScript.is_valid_movement_domain(movement_domain):
		errors.append("INVALID_MOVEMENT_DOMAIN:%s" % movement_domain)

	var hp_val: int = int(base_stats.get("hp", 0))
	var atk_val: int = int(base_stats.get("atk", -1))
	var def_val: int = int(base_stats.get("def", -1))
	var mdef_val: int = int(base_stats.get("mdef", -1))
	var aspd_val: float = float(base_stats.get("aspd", 0.0))
	var range_val: int = int(base_stats.get("range", 0))
	if hp_val <= 0:
		errors.append("INVALID_BASE_HP")
	if atk_val < 0:
		errors.append("NEGATIVE_BASE_ATK")
	if def_val < 0:
		errors.append("NEGATIVE_BASE_DEF")
	if mdef_val < 0:
		errors.append("NEGATIVE_BASE_MDEF")
	if is_nan(aspd_val) or is_inf(aspd_val) or aspd_val <= 0.0:
		errors.append("INVALID_BASE_ASPD")
	if range_val < 1:
		errors.append("INVALID_BASE_RANGE")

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

	if is_nan(threat_cost) or is_inf(threat_cost) or threat_cost < 0.0:
		errors.append("INVALID_THREAT_COST")
	elif not outside_threat_budget and threat_cost < 1.0:
		errors.append("INVALID_THREAT_COST")

	var thresh: float = float(spawn_trigger.get("threshold_ratio", -1.0))
	var max_spawns: int = int(spawn_trigger.get("max_spawns_per_battle", 0))
	if is_nan(thresh) or is_inf(thresh) or thresh <= 0.0 or thresh > 1.0:
		errors.append("INVALID_SPAWN_THRESHOLD_RATIO")
	if max_spawns < 1:
		errors.append("INVALID_MAX_SPAWNS_PER_BATTLE")

	var core_type: String = str(reward_profile.get("monster_core_type", "")).strip_edges().to_upper()
	if core_type != MonsterTaxonomyScript.CORE_BOSS:
		errors.append("BOSS_MUST_AWARD_BOSS_MONSTER_CORE:%s" % core_type)

	var mat_id: String = str(reward_profile.get("monster_material_id", "")).strip_edges()
	if not mat_id.is_empty() and MonsterTaxonomyScript.is_reserved_core_identifier(mat_id):
		errors.append("MONSTER_MATERIAL_CANNOT_BE_CORE:%s" % mat_id)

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
		metadata.duplicate(true),
		family_id,
		monster_type,
		movement_domain,
		outside_threat_budget,
		spawn_trigger.duplicate(true),
		mechanics_config.duplicate(true)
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
		"family_id": family_id,
		"monster_type": monster_type,
		"monster_class": monster_class,
		"movement_domain": movement_domain,
		"outside_threat_budget": outside_threat_budget,
		"base_stats": base_stats.duplicate(true),
		"movement_profile": movement_profile.duplicate(true),
		"attack_profile": attack_profile.duplicate(true),
		"traits": traits_out,
		"threat_cost": threat_cost,
		"spawn_trigger": spawn_trigger.duplicate(true),
		"mechanics_config": mechanics_config.duplicate(true),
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
	var st: Dictionary = data.get("spawn_trigger", {}) if data.get("spawn_trigger", null) is Dictionary else {}
	var mc: Dictionary = data.get("mechanics_config", {}) if data.get("mechanics_config", null) is Dictionary else {}
	return new(
		str(data.get("id", "")),
		str(data.get("display_name", "")),
		bs,
		mp,
		ap,
		tr,
		float(data.get("threat_cost", 0.0)),
		rp,
		sm,
		md,
		str(data.get("family_id", "")),
		str(data.get("monster_type", "")),
		str(data.get("movement_domain", MonsterTaxonomyScript.MOVEMENT_GROUND)),
		bool(data.get("outside_threat_budget", true)),
		st,
		mc
	)
