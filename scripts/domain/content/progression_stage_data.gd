class_name ProgressionStageData
extends RefCounted

## ProgressionStageData
## Skema data murni (Phase 8A) untuk metadata Stage / Hidden Progression internal.
## LOCKED DESIGN RULE: Stage bersifat INTERNAL / TERSEMBUNYI dan TIDAK ditampilkan kepada player.
## Player melihat Wave, bukan Stage.
## Tidak menentukan batas stage final maupun aturan pool final (scope Design Gate 8D).

const ContentIdScript = preload("res://scripts/domain/content/content_id.gd")
const MonsterTaxonomyScript = preload("res://scripts/domain/content/monster_taxonomy.gd")

const STAGE_WAVE_SPAN: int = 10
const MIN_STAGE_NUMBER: int = 1
const MAX_STAGE_NUMBER: int = 10
const MIN_MVP_WAVE: int = 1
const MAX_MVP_WAVE: int = 100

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


## Menghitung nomor Hidden Stage internal (1..10) untuk wave 1..100:
## Stage 1 = Wave 1-10, Stage 2 = Wave 11-20, ..., Stage 10 = Wave 91-100.
## Mengembalikan -1 jika wave berada di luar rentang MVP 1..100.
static func calculate_stage_number_for_wave(p_wave_number: int) -> int:
	if p_wave_number < MIN_MVP_WAVE or p_wave_number > MAX_MVP_WAVE:
		return -1
	return int(ceil(float(p_wave_number) / float(STAGE_WAVE_SPAN)))


static func make_internal_stage_id(stage_number: int) -> String:
	return "progression.stage_%02d" % stage_number


func get_stage_number() -> int:
	if progression_metadata.has("stage_number"):
		return int(progression_metadata.get("stage_number", -1))
	return calculate_stage_number_for_wave(wave_start)


## Invarian terkunci: Stage TIDAK pernah diekspos sebagai informasi player-facing.
func get_player_facing_metadata() -> Dictionary:
	return {}


## Membangun 10 Hidden Stage default untuk Wave 1..100 (Stage 1 = W1-10 .. Stage 10 = W91-100).
## Jika registry diberikan dan berisi enemy/boss, pool mereferensi ID terdaftar;
## jika tidak, menggunakan pool kosong yang valid sampai diisi.
static func build_default_hidden_stages(registry = null) -> Array:
	var stages: Array = []
	var enemy_ids: Array = []
	var boss_ids: Array = []
	if registry != null:
		if registry.has_method("get_all_enemy_ids"):
			enemy_ids = registry.get_all_enemy_ids()
		if registry.has_method("get_all_boss_ids"):
			boss_ids = registry.get_all_boss_ids()

	var active_families: Array = []
	for fam in MonsterTaxonomyScript.ACTIVE_FAMILIES:
		active_families.append(fam)

	for stage_num in range(MIN_STAGE_NUMBER, MAX_STAGE_NUMBER + 1):
		var w_start: int = (stage_num - 1) * STAGE_WAVE_SPAN + 1
		var w_end: int = stage_num * STAGE_WAVE_SPAN
		var wave_ids: Array = []
		if registry != null and registry.has_method("get_wave_by_number"):
			for w in range(w_start, w_end + 1):
				var w_data = registry.get_wave_by_number(w)
				if w_data != null and not str(w_data.wave_id).is_empty():
					wave_ids.append(str(w_data.wave_id))

		var tb_min: float = float(int(ceil(float(w_start) / 5.0))) * 200.0
		var tb_max: float = float(int(ceil(float(w_end) / 5.0))) * 200.0
		var st := new(
			make_internal_stage_id(stage_num),
			w_start,
			w_end,
			{
				"enemy_ids": enemy_ids.duplicate(),
				"boss_ids": boss_ids.duplicate(),
				"wave_ids": wave_ids
			},
			{
				"stage_number": stage_num,
				"visibility": "INTERNAL_ONLY",
				"boss_wave_number": w_end,
				"active_families": active_families.duplicate(),
				"threat_budget_min": tb_min,
				"threat_budget_max": tb_max,
				"phase": "8D"
			},
			true # LOCKED: selalu hidden dari player
		)
		stages.append(st)
	return stages


## Mendaftarkan seluruh 10 Hidden Stage default ke ContentRegistry yang sudah ada.
static func register_default_hidden_stages(registry, validate_references_now: bool = false) -> Dictionary:
	if registry == null:
		return {"success": false, "errors": ["NULL_REGISTRY"], "registered_count": 0}
	var errors: Array[String] = []
	var count: int = 0
	for st in build_default_hidden_stages(registry):
		var res: Dictionary = registry.register_progression_stage(st, validate_references_now)
		if bool(res.get("success", false)):
			count += 1
		else:
			errors.append("%s:%s" % [st.stage_id, str(res.get("reason", "UNKNOWN"))])
	return {
		"success": errors.is_empty(),
		"errors": errors,
		"registered_count": count
	}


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
