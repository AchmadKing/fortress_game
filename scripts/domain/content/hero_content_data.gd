class_name HeroContentData
extends RefCounted

## HeroContentData
## Skema data murni (Phase 8A) untuk definisi konten Hero secara data-driven.
## Selaras penuh dengan Hero Domain Phase 4 (HeroModel, HeroRole, HeroSkill, HeroLifecycleState).
## TIDAK membuat Hero System kedua dan TIDAK mengisi 6 hero final (scope Phase 8C).

const ContentIdScript = preload("res://scripts/domain/content/content_id.gd")
const HeroModelScript = preload("res://scripts/domain/model/hero_model.gd")
const HeroRoleScript = preload("res://scripts/domain/model/hero_role.gd")
const HeroSkillScript = preload("res://scripts/domain/model/hero_skill.gd")
const HeroLifecycleStateScript = preload("res://scripts/domain/model/hero_lifecycle_state.gd")

var id: String = ""
var display_name: String = ""
var role: String = HeroRoleScript.KNIGHT
var base_stats: Dictionary = {}
var starting_star: int = 1
var potential_star: int = 3
var skill_ids: Array[String] = []
var equipment_compatibility: Dictionary = {}
var recruitment_metadata: Dictionary = {}
var metadata: Dictionary = {}


func _init(
	p_id: String = "",
	p_display_name: String = "",
	p_role: String = HeroRoleScript.KNIGHT,
	p_base_stats: Dictionary = {},
	p_starting_star: int = 1,
	p_potential_star: int = 3,
	p_skill_ids: Array = [],
	p_equipment_compatibility: Dictionary = {},
	p_recruitment_metadata: Dictionary = {},
	p_metadata: Dictionary = {}
) -> void:
	id = p_id
	display_name = p_display_name.strip_edges()
	role = p_role.strip_edges().to_upper()

	base_stats = {
		"hp": int(p_base_stats.get("hp", 250)),
		"atk": int(p_base_stats.get("atk", 35)),
		"def": int(p_base_stats.get("def", 20))
	}

	starting_star = p_starting_star
	potential_star = p_potential_star

	skill_ids = []
	for sid in p_skill_ids:
		var cleaned: String = str(sid).strip_edges().to_lower()
		skill_ids.append(cleaned)

	if p_equipment_compatibility.is_empty() and HeroRoleScript.is_valid_role(role):
		equipment_compatibility = {
			"primary": Array(HeroRoleScript.get_allowed_primary_equipment(role)),
			"secondary": Array(HeroRoleScript.get_allowed_secondary_equipment(role)),
			"armor": Array(HeroRoleScript.get_allowed_armor_equipment(role))
		}
	else:
		equipment_compatibility = {
			"primary": _copy_string_array(p_equipment_compatibility.get("primary", [])),
			"secondary": _copy_string_array(p_equipment_compatibility.get("secondary", [])),
			"armor": _copy_string_array(p_equipment_compatibility.get("armor", []))
		}

	recruitment_metadata = {
		"cost_gold": int(p_recruitment_metadata.get("cost_gold", 500)),
		"initial_lifecycle_state": str(p_recruitment_metadata.get("initial_lifecycle_state", HeroLifecycleStateScript.RECRUITABLE)).strip_edges().to_upper(),
		"is_starter": bool(p_recruitment_metadata.get("is_starter", false)),
		"pool_tags": _copy_string_array(p_recruitment_metadata.get("pool_tags", []))
	}

	metadata = p_metadata.duplicate(true)


static func _copy_string_array(raw_val) -> Array:
	var out: Array = []
	if raw_val is Array:
		for item in raw_val:
			out.append(str(item).strip_edges().to_upper())
	return out


func validate() -> Dictionary:
	var errors: Array[String] = []

	var id_check: Dictionary = ContentIdScript.validate_with_reason(id, ContentIdScript.NAMESPACE_HERO)
	if not bool(id_check.get("valid", false)):
		errors.append("INVALID_ID:%s" % str(id_check.get("reason", "UNKNOWN")))

	if display_name.is_empty():
		errors.append("EMPTY_DISPLAY_NAME")

	if not HeroRoleScript.is_valid_role(role):
		errors.append("INVALID_HERO_ROLE:%s" % role)

	if not HeroModelScript.validate_stars(starting_star, potential_star):
		errors.append("INVALID_STAR_RANGE:%d/%d" % [starting_star, potential_star])

	var hp_val: int = int(base_stats.get("hp", 0))
	var atk_val: int = int(base_stats.get("atk", -1))
	var def_val: int = int(base_stats.get("def", -1))
	if hp_val <= 0:
		errors.append("INVALID_BASE_HP")
	if atk_val < 0:
		errors.append("NEGATIVE_BASE_ATK")
	if def_val < 0:
		errors.append("NEGATIVE_BASE_DEF")

	# Validasi referensi skill terhadap katalog kanonikal Phase 4E
	var seen_skills: Dictionary = {}
	for sid in skill_ids:
		if sid.is_empty():
			errors.append("EMPTY_SKILL_ID")
			continue
		if seen_skills.has(sid):
			errors.append("DUPLICATE_SKILL_ID:%s" % sid)
			continue
		seen_skills[sid] = true
		if not HeroSkillScript.is_canonical_skill(sid):
			errors.append("INVALID_SKILL_REFERENCE:%s" % sid)
		elif HeroRoleScript.is_valid_role(role):
			var sk = HeroSkillScript.get_canonical_skill(sid)
			if sk != null and sk.required_role != role:
				errors.append("SKILL_ROLE_MISMATCH:%s" % sid)

	# Validasi kompatibilitas equipment minimal memiliki daftar primary yang valid
	var prim_list = equipment_compatibility.get("primary", [])
	if not (prim_list is Array) or (prim_list as Array).is_empty():
		errors.append("EMPTY_PRIMARY_EQUIPMENT_COMPATIBILITY")

	var cost_gold: int = int(recruitment_metadata.get("cost_gold", -1))
	if cost_gold < 0:
		errors.append("NEGATIVE_RECRUITMENT_COST")

	var init_state: String = str(recruitment_metadata.get("initial_lifecycle_state", "")).strip_edges().to_upper()
	if not HeroLifecycleStateScript.is_valid_state(init_state) or init_state == HeroLifecycleStateScript.PERMADEATH:
		errors.append("INVALID_INITIAL_LIFECYCLE_STATE:%s" % init_state)

	return {
		"valid": errors.is_empty(),
		"errors": errors
	}


func validate_invariants() -> bool:
	return bool(validate().get("valid", false))


## Mengonversi definisi HeroContentData yang valid ke HeroModel Phase 4 tanpa duplikasi Hero System
func to_hero_model() -> HeroModelScript:
	if not validate_invariants():
		return null
	var init_state: String = str(recruitment_metadata.get("initial_lifecycle_state", HeroLifecycleStateScript.RECRUITABLE))
	var model := HeroModelScript.new(id, display_name, starting_star, potential_star, role, init_state)
	model.base_hp = int(base_stats.get("hp", 250))
	model.base_atk = int(base_stats.get("atk", 35))
	model.base_def = int(base_stats.get("def", 20))
	return model


func clone() -> HeroContentData:
	var s_copy: Array = []
	for sid in skill_ids:
		s_copy.append(sid)
	return new(
		id,
		display_name,
		role,
		base_stats.duplicate(true),
		starting_star,
		potential_star,
		s_copy,
		equipment_compatibility.duplicate(true),
		recruitment_metadata.duplicate(true),
		metadata.duplicate(true)
	)


func to_dictionary() -> Dictionary:
	var s_out: Array = []
	for sid in skill_ids:
		s_out.append(sid)
	return {
		"id": id,
		"display_name": display_name,
		"role": role,
		"base_stats": base_stats.duplicate(true),
		"starting_star": starting_star,
		"potential_star": potential_star,
		"skill_ids": s_out,
		"equipment_compatibility": equipment_compatibility.duplicate(true),
		"recruitment_metadata": recruitment_metadata.duplicate(true),
		"metadata": metadata.duplicate(true)
	}


static func from_dictionary(data: Dictionary) -> HeroContentData:
	if data.is_empty():
		return new()
	var bs: Dictionary = data.get("base_stats", {}) if data.get("base_stats", null) is Dictionary else {}
	var sk: Array = data.get("skill_ids", []) if data.get("skill_ids", null) is Array else []
	var eq: Dictionary = data.get("equipment_compatibility", {}) if data.get("equipment_compatibility", null) is Dictionary else {}
	var rec: Dictionary = data.get("recruitment_metadata", {}) if data.get("recruitment_metadata", null) is Dictionary else {}
	var md: Dictionary = data.get("metadata", {}) if data.get("metadata", null) is Dictionary else {}
	return new(
		str(data.get("id", "")),
		str(data.get("display_name", "")),
		str(data.get("role", HeroRoleScript.KNIGHT)),
		bs,
		int(data.get("starting_star", 1)),
		int(data.get("potential_star", 3)),
		sk,
		eq,
		rec,
		md
	)
