class_name ProgressionStageData
extends RefCounted

## ProgressionStageData
## Skema data murni (Phase 8A) untuk metadata Stage / Hidden Progression internal.
## LOCKED DESIGN RULE: Stage bersifat INTERNAL / TERSEMBUNYI dan TIDAK ditampilkan kepada player.
## Player melihat Wave, bukan Stage.
## Tidak menentukan batas stage final maupun aturan pool final (scope Design Gate 8D).

const ContentIdScript = preload("res://scripts/domain/content/content_id.gd")

var stage_id: String = ""
var wave_start: int = 1
var wave_end: int = 1
var is_hidden_from_player: bool = true
var content_pool_ref: Dictionary = {}
var progression_metadata: Dictionary = {}


func _init(
	p_stage_id: String = "",
	p_wave_start: int = 1,
	p_wave_end: int = 1,
	p_content_pool_ref: Dictionary = {},
	p_progression_metadata: Dictionary = {},
	p_is_hidden_from_player: bool = true
) -> void:
	stage_id = p_stage_id
	wave_start = p_wave_start
	wave_end = p_wave_end
	is_hidden_from_player = p_is_hidden_from_player

	content_pool_ref = {
		"enemy_ids": _copy_id_array(p_content_pool_ref.get("enemy_ids", [])),
		"boss_ids": _copy_id_array(p_content_pool_ref.get("boss_ids", [])),
		"wave_ids": _copy_id_array(p_content_pool_ref.get("wave_ids", []))
	}

	progression_metadata = p_progression_metadata.duplicate(true)


static func _copy_id_array(raw_val) -> Array:
	var out: Array = []
	if raw_val is Array:
		for item in raw_val:
			out.append(str(item))
	return out


func contains_wave(p_wave_number: int) -> bool:
	return p_wave_number >= wave_start and p_wave_number <= wave_end


func overlaps_with(other: ProgressionStageData) -> bool:
	if other == null:
		return false
	return wave_start <= other.wave_end and other.wave_start <= wave_end


func validate() -> Dictionary:
	var errors: Array[String] = []

	var id_check: Dictionary = ContentIdScript.validate_with_reason(stage_id, ContentIdScript.NAMESPACE_PROGRESSION)
	if not bool(id_check.get("valid", false)):
		errors.append("INVALID_STAGE_ID:%s" % str(id_check.get("reason", "UNKNOWN")))

	if wave_start < 1:
		errors.append("INVALID_WAVE_START:%d" % wave_start)
	if wave_end < 1:
		errors.append("INVALID_WAVE_END:%d" % wave_end)
	if wave_end < wave_start:
		errors.append("WAVE_END_BEFORE_WAVE_START:%d<%d" % [wave_end, wave_start])

	# Invarian terkunci: Stage tidak boleh ditampilkan kepada player
	if not is_hidden_from_player:
		errors.append("STAGE_MUST_BE_HIDDEN_FROM_PLAYER")

	# Validasi format ID referensi pool (tanpa duplikasi)
	_validate_pool_id_list(content_pool_ref.get("enemy_ids", []), ContentIdScript.NAMESPACE_ENEMY, "ENEMY", errors)
	_validate_pool_id_list(content_pool_ref.get("boss_ids", []), ContentIdScript.NAMESPACE_BOSS, "BOSS", errors)
	_validate_pool_id_list(content_pool_ref.get("wave_ids", []), ContentIdScript.NAMESPACE_WAVE, "WAVE", errors)

	return {
		"valid": errors.is_empty(),
		"errors": errors
	}


static func _validate_pool_id_list(raw_list, expected_ns: String, label: String, errors: Array[String]) -> void:
	if not (raw_list is Array):
		errors.append("INVALID_POOL_%s_LIST_TYPE" % label)
		return
	var seen: Dictionary = {}
	for raw_id in raw_list:
		var cid: String = str(raw_id)
		if not ContentIdScript.is_valid(cid, expected_ns):
			errors.append("INVALID_POOL_%s_ID:%s" % [label, cid])
		elif seen.has(cid):
			errors.append("DUPLICATE_POOL_%s_ID:%s" % [label, cid])
		else:
			seen[cid] = true


func validate_invariants() -> bool:
	return bool(validate().get("valid", false))


func clone() -> ProgressionStageData:
	return new(
		stage_id,
		wave_start,
		wave_end,
		content_pool_ref.duplicate(true),
		progression_metadata.duplicate(true),
		is_hidden_from_player
	)


func to_dictionary() -> Dictionary:
	return {
		"stage_id": stage_id,
		"wave_start": wave_start,
		"wave_end": wave_end,
		"is_hidden_from_player": is_hidden_from_player,
		"content_pool_ref": content_pool_ref.duplicate(true),
		"progression_metadata": progression_metadata.duplicate(true)
	}


static func from_dictionary(data: Dictionary) -> ProgressionStageData:
	if data.is_empty():
		return new()
	var pool: Dictionary = data.get("content_pool_ref", {}) if data.get("content_pool_ref", null) is Dictionary else {}
	var pmeta: Dictionary = data.get("progression_metadata", {}) if data.get("progression_metadata", null) is Dictionary else {}
	return new(
		str(data.get("stage_id", "")),
		int(data.get("wave_start", 1)),
		int(data.get("wave_end", 1)),
		pool,
		pmeta,
		bool(data.get("is_hidden_from_player", true))
	)
