class_name ContentRegistry
extends RefCounted

## ContentRegistry
## Otoritas katalog tunggal (Phase 8A) untuk menyimpan, mencari, memvalidasi, dan menyerialisasi
## seluruh skema konten data-driven Phase 8:
## - enemies (EnemyContentData)
## - bosses (BossContentData)
## - heroes (HeroContentData)
## - waves (WaveContentData)
## - progression (ProgressionStageData — internal/hidden dari player)
##
## Prinsip:
## - Pure domain RefCounted, deterministik, bebas Node/SceneTree/UI/I/O.
## - Deep clone saat registrasi & lookup (zero accidental mutable reference leaks).
## - Menolak duplicate ID, invalid format, invalid numeric values, dan invalid cross-references.

const ContentIdScript = preload("res://scripts/domain/content/content_id.gd")
const EnemyContentDataScript = preload("res://scripts/domain/content/enemy_content_data.gd")
const BossContentDataScript = preload("res://scripts/domain/content/boss_content_data.gd")
const HeroContentDataScript = preload("res://scripts/domain/content/hero_content_data.gd")
const WaveContentDataScript = preload("res://scripts/domain/content/wave_content_data.gd")
const ProgressionStageDataScript = preload("res://scripts/domain/content/progression_stage_data.gd")
const EnemyArchetypeScript = preload("res://scripts/domain/model/enemy_archetype.gd")

var _enemies: Dictionary = {}             # id -> EnemyContentData
var _bosses: Dictionary = {}              # id -> BossContentData
var _heroes: Dictionary = {}              # id -> HeroContentData
var _waves: Dictionary = {}               # wave_id -> WaveContentData
var _wave_number_index: Dictionary = {}   # wave_number (int) -> wave_id (String)
var _progression_stages: Dictionary = {}  # stage_id -> ProgressionStageData
var _global_ids: Dictionary = {}          # content_id -> namespace


func clear() -> void:
	_enemies.clear()
	_bosses.clear()
	_heroes.clear()
	_waves.clear()
	_wave_number_index.clear()
	_progression_stages.clear()
	_global_ids.clear()


func has_id(content_id: String) -> bool:
	return _global_ids.has(content_id)


func get_registered_namespace(content_id: String) -> String:
	return str(_global_ids.get(content_id, ""))


# ==============================================================================
# REGISTRATION API (ATOMIC VALIDATION + DUPLICATE REJECTION + CLONE ON WRITE)
# ==============================================================================

func register_enemy(data: EnemyContentDataScript) -> Dictionary:
	if data == null:
		return {"success": false, "reason": "NULL_DATA", "errors": ["NULL_DATA"]}
	var check: Dictionary = data.validate()
	if not bool(check.get("valid", false)):
		return {"success": false, "reason": "SCHEMA_VALIDATION_FAILED", "errors": check.get("errors", [])}
	if _global_ids.has(data.id):
		return {"success": false, "reason": "DUPLICATE_ID", "errors": ["DUPLICATE_ID:%s" % data.id]}

	_enemies[data.id] = data.clone()
	_global_ids[data.id] = ContentIdScript.NAMESPACE_ENEMY
	return {"success": true, "reason": "OK", "errors": []}


func register_boss(data: BossContentDataScript) -> Dictionary:
	if data == null:
		return {"success": false, "reason": "NULL_DATA", "errors": ["NULL_DATA"]}
	var check: Dictionary = data.validate()
	if not bool(check.get("valid", false)):
		return {"success": false, "reason": "SCHEMA_VALIDATION_FAILED", "errors": check.get("errors", [])}
	if _global_ids.has(data.id):
		return {"success": false, "reason": "DUPLICATE_ID", "errors": ["DUPLICATE_ID:%s" % data.id]}

	_bosses[data.id] = data.clone()
	_global_ids[data.id] = ContentIdScript.NAMESPACE_BOSS
	return {"success": true, "reason": "OK", "errors": []}


func register_hero(data: HeroContentDataScript) -> Dictionary:
	if data == null:
		return {"success": false, "reason": "NULL_DATA", "errors": ["NULL_DATA"]}
	var check: Dictionary = data.validate()
	if not bool(check.get("valid", false)):
		return {"success": false, "reason": "SCHEMA_VALIDATION_FAILED", "errors": check.get("errors", [])}
	if _global_ids.has(data.id):
		return {"success": false, "reason": "DUPLICATE_ID", "errors": ["DUPLICATE_ID:%s" % data.id]}

	_heroes[data.id] = data.clone()
	_global_ids[data.id] = ContentIdScript.NAMESPACE_HERO
	return {"success": true, "reason": "OK", "errors": []}


func register_wave(data: WaveContentDataScript, validate_references_now: bool = false) -> Dictionary:
	if data == null:
		return {"success": false, "reason": "NULL_DATA", "errors": ["NULL_DATA"]}
	var check: Dictionary = data.validate()
	if not bool(check.get("valid", false)):
		return {"success": false, "reason": "SCHEMA_VALIDATION_FAILED", "errors": check.get("errors", [])}
	if _global_ids.has(data.wave_id):
		return {"success": false, "reason": "DUPLICATE_ID", "errors": ["DUPLICATE_ID:%s" % data.wave_id]}
	if _wave_number_index.has(data.wave_number):
		return {"success": false, "reason": "DUPLICATE_WAVE_NUMBER", "errors": ["DUPLICATE_WAVE_NUMBER:%d" % data.wave_number]}

	if validate_references_now:
		var ref_errors: Array[String] = _validate_wave_references(data)
		if not ref_errors.is_empty():
			return {"success": false, "reason": "INVALID_REFERENCE", "errors": ref_errors}

	_waves[data.wave_id] = data.clone()
	_wave_number_index[data.wave_number] = data.wave_id
	_global_ids[data.wave_id] = ContentIdScript.NAMESPACE_WAVE
	return {"success": true, "reason": "OK", "errors": []}


func register_progression_stage(data: ProgressionStageDataScript, validate_references_now: bool = false) -> Dictionary:
	if data == null:
		return {"success": false, "reason": "NULL_DATA", "errors": ["NULL_DATA"]}
	var check: Dictionary = data.validate()
	if not bool(check.get("valid", false)):
		return {"success": false, "reason": "SCHEMA_VALIDATION_FAILED", "errors": check.get("errors", [])}
	if _global_ids.has(data.stage_id):
		return {"success": false, "reason": "DUPLICATE_ID", "errors": ["DUPLICATE_ID:%s" % data.stage_id]}

	# Tolak overlap rentang wave dengan stage tersembunyi yang sudah terdaftar
	for existing_id in _progression_stages:
		var existing_stage: ProgressionStageDataScript = _progression_stages[existing_id] as ProgressionStageDataScript
		if existing_stage != null and data.overlaps_with(existing_stage):
			return {
				"success": false,
				"reason": "OVERLAPPING_STAGE_RANGE",
				"errors": ["OVERLAPPING_STAGE_RANGE:%s_VS_%s" % [data.stage_id, existing_stage.stage_id]]
			}

	if validate_references_now:
		var ref_errors: Array[String] = _validate_stage_references(data)
		if not ref_errors.is_empty():
			return {"success": false, "reason": "INVALID_REFERENCE", "errors": ref_errors}

	_progression_stages[data.stage_id] = data.clone()
	_global_ids[data.stage_id] = ContentIdScript.NAMESPACE_PROGRESSION
	return {"success": true, "reason": "OK", "errors": []}


# ==============================================================================
# DETERMINISTIC LOOKUP API (CLONE ON READ)
# ==============================================================================

func get_enemy(enemy_id: String) -> EnemyContentDataScript:
	var item = _enemies.get(enemy_id, null)
	return (item as EnemyContentDataScript).clone() if item is EnemyContentDataScript else null


func get_boss(boss_id: String) -> BossContentDataScript:
	var item = _bosses.get(boss_id, null)
	return (item as BossContentDataScript).clone() if item is BossContentDataScript else null


func get_hero(hero_id: String) -> HeroContentDataScript:
	var item = _heroes.get(hero_id, null)
	return (item as HeroContentDataScript).clone() if item is HeroContentDataScript else null


func has_hero(hero_id: String) -> bool:
	return _heroes.has(hero_id)


func get_heroes_by_role(p_role: String) -> Array:
	var r: String = p_role.strip_edges().to_upper()
	var out: Array = []
	for hid in get_all_hero_ids():
		var h: HeroContentDataScript = _heroes[hid] as HeroContentDataScript
		if h != null and h.role == r:
			out.append(h.clone())
	return out


func validate_required_heroes(expected_hero_ids: Array) -> Dictionary:
	var errors: Array[String] = []
	for raw_id in expected_hero_ids:
		var hid: String = str(raw_id).strip_edges()
		if hid.is_empty():
			errors.append("EMPTY_EXPECTED_HERO_ID")
			continue
		if not _heroes.has(hid):
			errors.append("UNREGISTERED_HERO:%s" % hid)
			continue
		var h: HeroContentDataScript = _heroes[hid] as HeroContentDataScript
		if h == null:
			errors.append("NULL_REGISTERED_HERO:%s" % hid)
			continue
		var check: Dictionary = h.validate()
		if not bool(check.get("valid", false)):
			for err in check.get("errors", []):
				errors.append("HERO[%s]:%s" % [hid, str(err)])
	return {
		"valid": errors.is_empty(),
		"errors": errors,
		"registered_count": _heroes.size()
	}


func get_wave(wave_id: String) -> WaveContentDataScript:
	var item = _waves.get(wave_id, null)
	return (item as WaveContentDataScript).clone() if item is WaveContentDataScript else null


func get_wave_by_number(wave_number: int) -> WaveContentDataScript:
	if not _wave_number_index.has(wave_number):
		return null
	return get_wave(str(_wave_number_index[wave_number]))


func get_progression_stage(stage_id: String) -> ProgressionStageDataScript:
	var item = _progression_stages.get(stage_id, null)
	return (item as ProgressionStageDataScript).clone() if item is ProgressionStageDataScript else null


func get_stage_for_wave(wave_number: int) -> ProgressionStageDataScript:
	var stage_ids: Array[String] = get_all_progression_stage_ids()
	for sid in stage_ids:
		var st: ProgressionStageDataScript = _progression_stages[sid] as ProgressionStageDataScript
		if st != null and st.contains_wave(wave_number):
			return st.clone()
	return null


func get_all_enemy_ids() -> Array[String]:
	return _sorted_keys(_enemies)


func get_all_boss_ids() -> Array[String]:
	return _sorted_keys(_bosses)


func get_all_hero_ids() -> Array[String]:
	return _sorted_keys(_heroes)


func get_all_wave_ids() -> Array[String]:
	return _sorted_keys(_waves)


func get_all_progression_stage_ids() -> Array[String]:
	return _sorted_keys(_progression_stages)


func get_enemies_by_family(p_family_id: String, p_monster_class: String = "") -> Array:
	var fam: String = p_family_id.strip_edges().to_lower()
	var cls: String = p_monster_class.strip_edges().to_upper()
	var out: Array = []
	for eid in get_all_enemy_ids():
		var e: EnemyContentDataScript = _enemies[eid] as EnemyContentDataScript
		if e != null and e.family_id == fam:
			if cls.is_empty() or e.monster_class == cls:
				out.append(e.clone())
	return out


func get_bosses_by_family(p_family_id: String) -> Array:
	var fam: String = p_family_id.strip_edges().to_lower()
	var out: Array = []
	for bid in get_all_boss_ids():
		var b: BossContentDataScript = _bosses[bid] as BossContentDataScript
		if b != null and b.family_id == fam:
			out.append(b.clone())
	return out


static func _sorted_keys(dict: Dictionary) -> Array[String]:
	var keys_raw: Array = dict.keys()
	keys_raw.sort()
	var out: Array[String] = []
	for k in keys_raw:
		out.append(str(k))
	return out


# ==============================================================================
# CROSS-REFERENCE & INTEGRITY VALIDATION AUTHORITY
# ==============================================================================

func _validate_wave_references(wave: WaveContentDataScript) -> Array[String]:
	var errors: Array[String] = []
	var expected_family: String = wave.family_id.strip_edges().to_lower()
	var seen_families: Dictionary = {}

	for i in range(wave.enemy_composition.size()):
		var eid: String = str(wave.enemy_composition[i].get("enemy_id", ""))
		if not _enemies.has(eid):
			errors.append("MISSING_ENEMY_REF:%s->%s" % [wave.wave_id, eid])
		else:
			var e_obj: EnemyContentDataScript = _enemies[eid] as EnemyContentDataScript
			if e_obj != null and not e_obj.family_id.is_empty():
				seen_families[e_obj.family_id] = true
				if not expected_family.is_empty() and e_obj.family_id != expected_family:
					errors.append("ENEMY_FAMILY_MISMATCH:%s->%s(%s!=%s)" % [wave.wave_id, eid, e_obj.family_id, expected_family])

	if seen_families.size() > 1:
		errors.append("MIXED_MONSTER_FAMILY:%s(%s)" % [wave.wave_id, ",".join(_sorted_keys(seen_families))])

	if not wave.boss_ref.is_empty():
		if not _bosses.has(wave.boss_ref):
			errors.append("MISSING_BOSS_REF:%s->%s" % [wave.wave_id, wave.boss_ref])
		else:
			var b_obj: BossContentDataScript = _bosses[wave.boss_ref] as BossContentDataScript
			if b_obj != null and not b_obj.family_id.is_empty():
				var resolved_fam: String = expected_family
				if resolved_fam.is_empty() and seen_families.size() == 1:
					resolved_fam = _sorted_keys(seen_families)[0]
				if not resolved_fam.is_empty() and b_obj.family_id != resolved_fam:
					errors.append("BOSS_FAMILY_MISMATCH:%s->%s(%s!=%s)" % [wave.wave_id, wave.boss_ref, b_obj.family_id, resolved_fam])
	return errors


func _validate_stage_references(stage: ProgressionStageDataScript) -> Array[String]:
	var errors: Array[String] = []
	var pool: Dictionary = stage.content_pool_ref
	for eid in pool.get("enemy_ids", []):
		var eid_s: String = str(eid)
		if not _enemies.has(eid_s):
			errors.append("MISSING_STAGE_ENEMY_REF:%s->%s" % [stage.stage_id, eid_s])
	for bid in pool.get("boss_ids", []):
		var bid_s: String = str(bid)
		if not _bosses.has(bid_s):
			errors.append("MISSING_STAGE_BOSS_REF:%s->%s" % [stage.stage_id, bid_s])
	for wid in pool.get("wave_ids", []):
		var wid_s: String = str(wid)
		if not _waves.has(wid_s):
			errors.append("MISSING_STAGE_WAVE_REF:%s->%s" % [stage.stage_id, wid_s])
		else:
			var w_obj: WaveContentDataScript = _waves[wid_s] as WaveContentDataScript
			if w_obj != null and not stage.contains_wave(w_obj.wave_number):
				errors.append("STAGE_WAVE_OUT_OF_RANGE:%s->%s(wave_%d)" % [stage.stage_id, wid_s, w_obj.wave_number])
	return errors


func validate_all(enforce_boss_wave_multiple_of_10: bool = false) -> Dictionary:
	var errors: Array[String] = []

	for eid in get_all_enemy_ids():
		var e: EnemyContentDataScript = _enemies[eid] as EnemyContentDataScript
		var res: Dictionary = e.validate()
		if not bool(res.get("valid", false)):
			for err in res.get("errors", []):
				errors.append("ENEMY[%s]:%s" % [eid, str(err)])

	for bid in get_all_boss_ids():
		var b: BossContentDataScript = _bosses[bid] as BossContentDataScript
		var res: Dictionary = b.validate()
		if not bool(res.get("valid", false)):
			for err in res.get("errors", []):
				errors.append("BOSS[%s]:%s" % [bid, str(err)])

	for hid in get_all_hero_ids():
		var h: HeroContentDataScript = _heroes[hid] as HeroContentDataScript
		var res: Dictionary = h.validate()
		if not bool(res.get("valid", false)):
			for err in res.get("errors", []):
				errors.append("HERO[%s]:%s" % [hid, str(err)])

	for wid in get_all_wave_ids():
		var w: WaveContentDataScript = _waves[wid] as WaveContentDataScript
		var res: Dictionary = w.validate()
		if not bool(res.get("valid", false)):
			for err in res.get("errors", []):
				errors.append("WAVE[%s]:%s" % [wid, str(err)])
		for r_err in _validate_wave_references(w):
			errors.append(r_err)
		if enforce_boss_wave_multiple_of_10 and WaveContentDataScript.is_boss_wave_number(w.wave_number) and not w.has_boss():
			errors.append("BOSS_WAVE_MISSING_BOSS:%s(wave_%d)" % [wid, w.wave_number])

	var stage_ids: Array[String] = get_all_progression_stage_ids()
	for i in range(stage_ids.size()):
		var sid: String = stage_ids[i]
		var st: ProgressionStageDataScript = _progression_stages[sid] as ProgressionStageDataScript
		var res: Dictionary = st.validate()
		if not bool(res.get("valid", false)):
			for err in res.get("errors", []):
				errors.append("PROGRESSION[%s]:%s" % [sid, str(err)])
		for r_err in _validate_stage_references(st):
			errors.append(r_err)
		for j in range(i + 1, stage_ids.size()):
			var other_st: ProgressionStageDataScript = _progression_stages[stage_ids[j]] as ProgressionStageDataScript
			if st.overlaps_with(other_st):
				errors.append("OVERLAPPING_STAGE_RANGE:%s_VS_%s" % [sid, stage_ids[j]])

	return {
		"valid": errors.is_empty(),
		"errors": errors,
		"counts": {
			"enemies": _enemies.size(),
			"bosses": _bosses.size(),
			"heroes": _heroes.size(),
			"waves": _waves.size(),
			"progression_stages": _progression_stages.size()
		}
	}


# ==============================================================================
# SERIALIZATION, CLONE & BASELINE COMPATIBILITY FIXTURE HELPER
# ==============================================================================

func get_summary() -> Dictionary:
	return {
		"enemy_ids": get_all_enemy_ids(),
		"boss_ids": get_all_boss_ids(),
		"hero_ids": get_all_hero_ids(),
		"wave_ids": get_all_wave_ids(),
		"hidden_stage_count": _progression_stages.size()
	}


func to_dictionary() -> Dictionary:
	var enemies_arr: Array = []
	for eid in get_all_enemy_ids():
		enemies_arr.append((_enemies[eid] as EnemyContentDataScript).to_dictionary())

	var bosses_arr: Array = []
	for bid in get_all_boss_ids():
		bosses_arr.append((_bosses[bid] as BossContentDataScript).to_dictionary())

	var heroes_arr: Array = []
	for hid in get_all_hero_ids():
		heroes_arr.append((_heroes[hid] as HeroContentDataScript).to_dictionary())

	var waves_arr: Array = []
	for wid in get_all_wave_ids():
		waves_arr.append((_waves[wid] as WaveContentDataScript).to_dictionary())

	var stages_arr: Array = []
	for sid in get_all_progression_stage_ids():
		stages_arr.append((_progression_stages[sid] as ProgressionStageDataScript).to_dictionary())

	return {
		"enemies": enemies_arr,
		"bosses": bosses_arr,
		"heroes": heroes_arr,
		"waves": waves_arr,
		"progression_stages": stages_arr
	}


static func from_dictionary(data: Dictionary) -> ContentRegistry:
	var reg := new()
	if data.is_empty():
		return reg

	for item in data.get("enemies", []):
		if item is Dictionary:
			reg.register_enemy(EnemyContentDataScript.from_dictionary(item as Dictionary))

	for item in data.get("bosses", []):
		if item is Dictionary:
			reg.register_boss(BossContentDataScript.from_dictionary(item as Dictionary))

	for item in data.get("heroes", []):
		if item is Dictionary:
			reg.register_hero(HeroContentDataScript.from_dictionary(item as Dictionary))

	for item in data.get("waves", []):
		if item is Dictionary:
			reg.register_wave(WaveContentDataScript.from_dictionary(item as Dictionary), false)

	for item in data.get("progression_stages", []):
		if item is Dictionary:
			reg.register_progression_stage(ProgressionStageDataScript.from_dictionary(item as Dictionary), false)

	return reg


func clone() -> ContentRegistry:
	return from_dictionary(to_dictionary())


## Helper fixture kompatibilitas opsional untuk pengujian / referensi baseline Phase 6A.
## BUKAN roster enemy final (roster final ditentukan di Design Gate 8B).
static func build_baseline_enemy_compatibility_fixtures() -> Array:
	var fixtures: Array = []
	for arch_id in EnemyArchetypeScript.get_all_archetype_ids():
		var def: Dictionary = EnemyArchetypeScript.get_definition(arch_id)
		var slug: String = arch_id.to_lower()
		var trait_arr: Array = []
		var raw_trait: String = str(def.get("special_trait", "")).strip_edges()
		if not raw_trait.is_empty():
			trait_arr.append(raw_trait)
		var item := EnemyContentDataScript.new(
			ContentIdScript.make(ContentIdScript.NAMESPACE_ENEMY, slug),
			str(def.get("display_name", arch_id)),
			str(def.get("role_category", "STANDARD")),
			{
				"hp": int(def.get("base_hp", 20)),
				"atk": int(def.get("base_atk", 4)),
				"def": int(def.get("base_def", 2))
			},
			{
				"move_speed_ticks": int(def.get("move_speed_ticks", 1)),
				"lane_behavior": "PERSISTENT_LANE",
				"approach_distance": 2,
				"can_bypass_frontline": (raw_trait == "BYPASS_BARRIER")
			},
			{
				"target_priority": str(def.get("target_priority", "NEAREST")),
				"attack_pattern": "BASELINE_REFERENCE",
				"range_type": "RANGED" if raw_trait == "RANGED" else "MELEE",
				"structure_damage_multiplier": 1.5 if raw_trait == "STRUCTURE_DAMAGE" else 1.0
			},
			trait_arr,
			int(def.get("threat_cost", 1)),
			{
				"monster_core_per_unit": 1,
				"monster_material_weight": 0.5,
				"gold_bonus": 0
			},
			arch_id,
			{"fixture_kind": "PHASE_6A_BASELINE_REFERENCE"}
		)
		fixtures.append(item)
	return fixtures
