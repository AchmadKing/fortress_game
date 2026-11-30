class_name WaveContentData
extends RefCounted

## WaveContentData
## Skema data murni (Phase 8A) untuk definisi konten Wave secara data-driven.
## Tidak mengunci kurva progresi wave final, randomization rules, maupun komposisi wave final (scope Design Gate 8D).
## Mencatat constraint terkunci: Day != Wave & Boss pada wave kelipatan 10 (Wave 10, 20, ..., 100).

const ContentIdScript = preload("res://scripts/domain/content/content_id.gd")
const MonsterTaxonomyScript = preload("res://scripts/domain/content/monster_taxonomy.gd")
const EnemyGroupScript = preload("res://scripts/domain/model/enemy_group.gd")

const BOSS_WAVE_INTERVAL: int = 10

var wave_id: String = ""
var wave_number: int = 1
var family_id: String = "" # Single monster family per wave (Phase 8B; "" optional for legacy 8A fixtures)
var arrival_timing: Dictionary = {}
var enemy_composition: Array[Dictionary] = []
var boss_ref: String = ""
var boss_count: int = 0
var threat_budget: float = 0.0
var special_traits: Array[String] = []
var reward_metadata: Dictionary = {}
var preview_metadata: Dictionary = {}
var metadata: Dictionary = {}


func _init(
	p_wave_id: String = "",
	p_wave_number: int = 1,
	p_arrival_timing: Dictionary = {},
	p_enemy_composition: Array = [],
	p_boss_ref: String = "",
	p_boss_count: int = 0,
	p_threat_budget: float = 0.0,
	p_special_traits: Array = [],
	p_reward_metadata: Dictionary = {},
	p_preview_metadata: Dictionary = {},
	p_metadata: Dictionary = {},
	p_family_id: String = ""
) -> void:
	wave_id = p_wave_id
	wave_number = p_wave_number
	family_id = p_family_id.strip_edges().to_lower()

	arrival_timing = {
		"days_until_arrival": int(p_arrival_timing.get("days_until_arrival", 3)),
		"arrival_day": int(p_arrival_timing.get("arrival_day", 0)),
		"approach_distance": int(p_arrival_timing.get("approach_distance", 2))
	}
	if p_arrival_timing.has("lane_schedule") and p_arrival_timing["lane_schedule"] is Dictionary:
		arrival_timing["lane_schedule"] = (p_arrival_timing["lane_schedule"] as Dictionary).duplicate(true)

	enemy_composition = []
	for entry in p_enemy_composition:
		if entry is Dictionary:
			var e_dict: Dictionary = entry as Dictionary
			var normalized_entry: Dictionary = {
				"enemy_id": str(e_dict.get("enemy_id", "")),
				"count": int(e_dict.get("count", 0)),
				"lane_hint": str(e_dict.get("lane_hint", "")).strip_edges().to_upper()
			}
			if e_dict.has("approach_distance"):
				normalized_entry["approach_distance"] = int(e_dict.get("approach_distance", 2))
			if e_dict.has("arrival_delay_ticks"):
				normalized_entry["arrival_delay_ticks"] = int(e_dict.get("arrival_delay_ticks", 0))
			enemy_composition.append(normalized_entry)

	boss_ref = p_boss_ref
	boss_count = p_boss_count if not boss_ref.is_empty() else p_boss_count
	threat_budget = p_threat_budget

	special_traits = []
	for t in p_special_traits:
		var cleaned: String = str(t).strip_edges().to_upper()
		if not cleaned.is_empty():
			special_traits.append(cleaned)

	reward_metadata = {
		"gold_multiplier": float(p_reward_metadata.get("gold_multiplier", 1.0)),
		"bonus_gold": int(p_reward_metadata.get("bonus_gold", 0)),
		"bonus_basic_material": int(p_reward_metadata.get("bonus_basic_material", 0)),
		"bonus_rare_material": int(p_reward_metadata.get("bonus_rare_material", 0))
	}

	preview_metadata = {
		"difficulty_label": str(p_preview_metadata.get("difficulty_label", "")).strip_edges().to_upper(),
		"notes": str(p_preview_metadata.get("notes", "")).strip_edges()
	}

	metadata = p_metadata.duplicate(true)


## Constraint desain terkunci: Boss muncul setiap wave kelipatan 10 (10, 20, 30, ..., 100)
static func is_boss_wave_number(p_wave_number: int) -> bool:
	return p_wave_number >= BOSS_WAVE_INTERVAL and (p_wave_number % BOSS_WAVE_INTERVAL == 0)


func has_boss() -> bool:
	return not boss_ref.is_empty() and boss_count > 0


func get_total_enemy_units() -> int:
	var total: int = 0
	for entry in enemy_composition:
		total += maxi(0, int(entry.get("count", 0)))
	if has_boss():
		total += maxi(0, boss_count)
	return total


func validate() -> Dictionary:
	var errors: Array[String] = []

	var id_check: Dictionary = ContentIdScript.validate_with_reason(wave_id, ContentIdScript.NAMESPACE_WAVE)
	if not bool(id_check.get("valid", false)):
		errors.append("INVALID_WAVE_ID:%s" % str(id_check.get("reason", "UNKNOWN")))

	if wave_number < 1:
		errors.append("INVALID_WAVE_NUMBER:%d" % wave_number)

	if not family_id.is_empty() and not MonsterTaxonomyScript.is_active_family(family_id):
		errors.append("INVALID_WAVE_FAMILY:%s" % family_id)

	var days_until: int = int(arrival_timing.get("days_until_arrival", -1))
	var arr_day: int = int(arrival_timing.get("arrival_day", -1))
	var app_dist: int = int(arrival_timing.get("approach_distance", -1))
	if days_until < 0:
		errors.append("NEGATIVE_DAYS_UNTIL_ARRIVAL")
	if arr_day < 0:
		errors.append("NEGATIVE_ARRIVAL_DAY")
	if app_dist < 0:
		errors.append("NEGATIVE_APPROACH_DISTANCE")

	if is_nan(threat_budget) or is_inf(threat_budget) or threat_budget < 0.0:
		errors.append("NEGATIVE_THREAT_BUDGET")

	# Validasi komposisi enemy
	for i in range(enemy_composition.size()):
		var entry: Dictionary = enemy_composition[i]
		var eid: String = str(entry.get("enemy_id", ""))
		var cnt: int = int(entry.get("count", 0))
		var lane_h: String = str(entry.get("lane_hint", "")).strip_edges().to_upper()
		if not ContentIdScript.is_valid(eid, ContentIdScript.NAMESPACE_ENEMY):
			errors.append("INVALID_COMPOSITION_ENEMY_ID[%d]:%s" % [i, eid])
		if cnt < 1:
			errors.append("INVALID_COMPOSITION_COUNT[%d]:%d" % [i, cnt])
		if not lane_h.is_empty() and not EnemyGroupScript.is_valid_lane(lane_h):
			errors.append("INVALID_LANE_HINT[%d]:%s" % [i, lane_h])
		if entry.has("approach_distance") and int(entry.get("approach_distance", 0)) < 0:
			errors.append("NEGATIVE_COMPOSITION_APPROACH_DISTANCE[%d]" % i)
		if entry.has("arrival_delay_ticks") and int(entry.get("arrival_delay_ticks", 0)) < 0:
			errors.append("NEGATIVE_COMPOSITION_ARRIVAL_DELAY[%d]" % i)

	# Validasi referensi boss
	if not boss_ref.is_empty():
		var b_check: Dictionary = ContentIdScript.validate_with_reason(boss_ref, ContentIdScript.NAMESPACE_BOSS)
		if not bool(b_check.get("valid", false)):
			errors.append("INVALID_BOSS_REF:%s" % str(b_check.get("reason", "UNKNOWN")))
		if boss_count < 1:
			errors.append("INVALID_BOSS_COUNT_WITH_REF:%d" % boss_count)
	else:
		if boss_count != 0:
			errors.append("BOSS_COUNT_WITHOUT_BOSS_REF:%d" % boss_count)

	# Wave harus memiliki setidaknya 1 enemy atau 1 boss
	if enemy_composition.is_empty() and boss_ref.is_empty():
		errors.append("EMPTY_WAVE_ENEMIES_AND_BOSS")

	var seen_traits: Dictionary = {}
	for t in special_traits:
		if t.is_empty():
			errors.append("EMPTY_SPECIAL_TRAIT")
		elif seen_traits.has(t):
			errors.append("DUPLICATE_SPECIAL_TRAIT:%s" % t)
		else:
			seen_traits[t] = true

	var g_mult: float = float(reward_metadata.get("gold_multiplier", -1.0))
	var b_gold: int = int(reward_metadata.get("bonus_gold", -1))
	var b_basic: int = int(reward_metadata.get("bonus_basic_material", -1))
	var b_rare: int = int(reward_metadata.get("bonus_rare_material", -1))
	if is_nan(g_mult) or is_inf(g_mult) or g_mult < 0.0:
		errors.append("INVALID_GOLD_MULTIPLIER")
	if b_gold < 0:
		errors.append("NEGATIVE_BONUS_GOLD")
	if b_basic < 0:
		errors.append("NEGATIVE_BONUS_BASIC_MATERIAL")
	if b_rare < 0:
		errors.append("NEGATIVE_BONUS_RARE_MATERIAL")

	return {
		"valid": errors.is_empty(),
		"errors": errors
	}


func validate_invariants() -> bool:
	return bool(validate().get("valid", false))


func clone() -> WaveContentData:
	var comp_copy: Array = []
	for e in enemy_composition:
		comp_copy.append(e.duplicate(true))
	var traits_copy: Array = []
	for t in special_traits:
		traits_copy.append(t)
	return new(
		wave_id,
		wave_number,
		arrival_timing.duplicate(true),
		comp_copy,
		boss_ref,
		boss_count,
		threat_budget,
		traits_copy,
		reward_metadata.duplicate(true),
		preview_metadata.duplicate(true),
		metadata.duplicate(true),
		family_id
	)


func to_dictionary() -> Dictionary:
	var comp_out: Array = []
	for e in enemy_composition:
		comp_out.append(e.duplicate(true))
	var traits_out: Array = []
	for t in special_traits:
		traits_out.append(t)
	return {
		"wave_id": wave_id,
		"wave_number": wave_number,
		"family_id": family_id,
		"arrival_timing": arrival_timing.duplicate(true),
		"enemy_composition": comp_out,
		"boss_ref": boss_ref,
		"boss_count": boss_count,
		"threat_budget": threat_budget,
		"special_traits": traits_out,
		"reward_metadata": reward_metadata.duplicate(true),
		"preview_metadata": preview_metadata.duplicate(true),
		"metadata": metadata.duplicate(true)
	}


static func from_dictionary(data: Dictionary) -> WaveContentData:
	if data.is_empty():
		return new()
	var at: Dictionary = data.get("arrival_timing", {}) if data.get("arrival_timing", null) is Dictionary else {}
	var ec: Array = data.get("enemy_composition", []) if data.get("enemy_composition", null) is Array else []
	var st: Array = data.get("special_traits", []) if data.get("special_traits", null) is Array else []
	var rm: Dictionary = data.get("reward_metadata", {}) if data.get("reward_metadata", null) is Dictionary else {}
	var pm: Dictionary = data.get("preview_metadata", {}) if data.get("preview_metadata", null) is Dictionary else {}
	var md: Dictionary = data.get("metadata", {}) if data.get("metadata", null) is Dictionary else {}
	return new(
		str(data.get("wave_id", "")),
		int(data.get("wave_number", 1)),
		at,
		ec,
		str(data.get("boss_ref", "")),
		int(data.get("boss_count", 0)),
		float(data.get("threat_budget", 0.0)),
		st,
		rm,
		pm,
		md,
		str(data.get("family_id", ""))
	)
