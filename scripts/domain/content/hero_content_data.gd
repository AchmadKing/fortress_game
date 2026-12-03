class_name HeroContentData
extends RefCounted

## HeroContentData
## Skema data murni (Phase 8A + extended Phase 8C) untuk definisi konten Hero secara data-driven.
## Selaras penuh dengan Hero Domain Phase 4 (HeroModel, HeroRole, HeroSkill, HeroLifecycleState).
## TIDAK membuat Hero System kedua dan TIDAK menyimpan UI state atau runtime state.

const ContentIdScript = preload("res://scripts/domain/content/content_id.gd")
const HeroModelScript = preload("res://scripts/domain/model/hero_model.gd")
const HeroRoleScript = preload("res://scripts/domain/model/hero_role.gd")
const HeroSkillScript = preload("res://scripts/domain/model/hero_skill.gd")
const HeroLifecycleStateScript = preload("res://scripts/domain/model/hero_lifecycle_state.gd")

const ARCHETYPE_TANK: String = "TANK"
const ARCHETYPE_BRUISER: String = "BRUISER"
const ARCHETYPE_DPS: String = "DPS"
const ARCHETYPE_AOE_DPS: String = "AOE_DPS"
const ARCHETYPE_SUPPORT: String = "SUPPORT"
const ARCHETYPE_BURST: String = "BURST"

const VALID_ARCHETYPES: Array[String] = [
	ARCHETYPE_TANK,
	ARCHETYPE_BRUISER,
	ARCHETYPE_DPS,
	ARCHETYPE_AOE_DPS,
	ARCHETYPE_SUPPORT,
	ARCHETYPE_BURST
]

var id: String = ""
var display_name: String = ""
var title: String = ""
var role: String = HeroRoleScript.KNIGHT
var archetype: String = ""
var base_stats: Dictionary = {}
var starting_star: int = 1
var potential_star: int = 3
var starting_level: int = 1
var starting_exp: int = 0
var skill_ids: Array[String] = []
var primary_skill: Dictionary = {}
var equipment_compatibility: Dictionary = {}
var recruitment_metadata: Dictionary = {}
var content_tags: Array[String] = []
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
	p_metadata: Dictionary = {},
	p_title: String = "",
	p_archetype: String = "",
	p_starting_level: int = 1,
	p_starting_exp: int = 0,
	p_primary_skill: Dictionary = {},
	p_content_tags: Array = []
) -> void:
	id = p_id
	display_name = p_display_name.strip_edges()
	title = p_title.strip_edges()
	role = p_role.strip_edges().to_upper()
	archetype = p_archetype.strip_edges().to_upper()

	base_stats = {
		"hp": int(p_base_stats.get("hp", 250)),
		"atk": int(p_base_stats.get("atk", 35)),
		"def": int(p_base_stats.get("def", 20)),
		"mdef": int(p_base_stats.get("mdef", 0)),
		"aspd": float(p_base_stats.get("aspd", 1.0)),
		"range": int(p_base_stats.get("range", 1))
	}

	starting_star = p_starting_star
	potential_star = p_potential_star
	starting_level = p_starting_level
	starting_exp = p_starting_exp

	skill_ids = []
	for sid in p_skill_ids:
		var cleaned: String = str(sid).strip_edges().to_lower()
		skill_ids.append(cleaned)

	if p_primary_skill.is_empty():
		primary_skill = {}
	else:
		primary_skill = {
			"content_skill_id": str(p_primary_skill.get("content_skill_id", "")).strip_edges().to_upper(),
			"canonical_skill_id": str(p_primary_skill.get("canonical_skill_id", "")).strip_edges().to_lower(),
			"display_name": str(p_primary_skill.get("display_name", "")).strip_edges(),
			"category": str(p_primary_skill.get("category", "")).strip_edges().to_upper(),
			"description": str(p_primary_skill.get("description", "")).strip_edges(),
			"commander_synergy": _copy_string_array(p_primary_skill.get("commander_synergy", []))
		}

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

	content_tags = []
	if p_content_tags is Array:
		for tag in p_content_tags:
			var cleaned_tag: String = str(tag).strip_edges().to_upper()
			if not cleaned_tag.is_empty():
				content_tags.append(cleaned_tag)

	metadata = p_metadata.duplicate(true)


static func is_valid_archetype(p_archetype: String) -> bool:
	var a: String = p_archetype.strip_edges().to_upper()
	return not a.is_empty() and (a in VALID_ARCHETYPES)


static func _copy_string_array(raw_val) -> Array:
	var out: Array = []
	if raw_val is Array:
		for item in raw_val:
			out.append(str(item).strip_edges().to_upper())
	return out


func get_display_title() -> String:
	if title.is_empty():
		return display_name
	return "%s — %s" % [display_name, title]


func get_primary_skill_id() -> String:
	return str(primary_skill.get("content_skill_id", ""))


func get_canonical_primary_skill_id() -> String:
	var mapped: String = str(primary_skill.get("canonical_skill_id", "")).strip_edges().to_lower()
	if not mapped.is_empty():
		return mapped
	if not skill_ids.is_empty():
		return skill_ids[0]
	return ""


func validate() -> Dictionary:
	var errors: Array[String] = []

	var id_check: Dictionary = ContentIdScript.validate_with_reason(id, ContentIdScript.NAMESPACE_HERO)
	if not bool(id_check.get("valid", false)):
		errors.append("INVALID_ID:%s" % str(id_check.get("reason", "UNKNOWN")))

	if display_name.is_empty():
		errors.append("EMPTY_DISPLAY_NAME")

	if not HeroRoleScript.is_valid_role(role):
		errors.append("INVALID_HERO_ROLE:%s" % role)

	if not archetype.is_empty() and not is_valid_archetype(archetype):
		errors.append("INVALID_HERO_ARCHETYPE:%s" % archetype)

	if not HeroModelScript.validate_stars(starting_star, potential_star):
		errors.append("INVALID_STAR_RANGE:%d/%d" % [starting_star, potential_star])

	if starting_level < 1:
		errors.append("INVALID_STARTING_LEVEL:%d" % starting_level)
	elif starting_star >= 1 and starting_level > starting_star * 10:
		errors.append("STARTING_LEVEL_EXCEEDS_STAR_CAP:%d>%d" % [starting_level, starting_star * 10])

	if starting_exp < 0:
		errors.append("NEGATIVE_STARTING_EXP:%d" % starting_exp)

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

	# Validasi content-level primary_skill mapping jika didefinisikan (Phase 8C)
	if not primary_skill.is_empty():
		var content_sk_id: String = str(primary_skill.get("content_skill_id", "")).strip_edges().to_upper()
		var canon_sk_id: String = str(primary_skill.get("canonical_skill_id", "")).strip_edges().to_lower()
		if content_sk_id.is_empty():
			errors.append("EMPTY_PRIMARY_SKILL_ID")
		if canon_sk_id.is_empty() or not HeroSkillScript.is_canonical_skill(canon_sk_id):
			errors.append("INVALID_PRIMARY_SKILL_CANONICAL_REF:%s" % canon_sk_id)
		elif HeroRoleScript.is_valid_role(role):
			var psk = HeroSkillScript.get_canonical_skill(canon_sk_id)
			if psk != null and psk.required_role != role:
				errors.append("PRIMARY_SKILL_ROLE_MISMATCH:%s" % canon_sk_id)
		if not skill_ids.is_empty() and not canon_sk_id.is_empty() and not (canon_sk_id in skill_ids):
			errors.append("PRIMARY_SKILL_NOT_IN_SKILL_IDS:%s" % canon_sk_id)

	# Validasi kompatibilitas equipment terhadap taksonomi HeroRole existing
	var prim_list = equipment_compatibility.get("primary", [])
	var sec_list = equipment_compatibility.get("secondary", [])
	var arm_list = equipment_compatibility.get("armor", [])
	if not (prim_list is Array) or (prim_list as Array).is_empty():
		errors.append("EMPTY_PRIMARY_EQUIPMENT_COMPATIBILITY")
	if not (sec_list is Array) or (sec_list as Array).is_empty():
		errors.append("EMPTY_SECONDARY_EQUIPMENT_COMPATIBILITY")
	if not (arm_list is Array) or (arm_list as Array).is_empty():
		errors.append("EMPTY_ARMOR_EQUIPMENT_COMPATIBILITY")

	var slot_map: Dictionary = {
		"PRIMARY": prim_list,
		"SECONDARY": sec_list,
		"ARMOR": arm_list
	}
	for slot_name in slot_map:
		var slot_val = slot_map[slot_name]
		if not (slot_val is Array):
			continue
		var seen_eq: Dictionary = {}
		for raw_eq in (slot_val as Array):
			var eq_str: String = str(raw_eq).strip_edges().to_upper()
			if eq_str.is_empty():
				errors.append("EMPTY_EQUIPMENT_ENTRY:%s" % slot_name)
				continue
			if seen_eq.has(eq_str):
				errors.append("DUPLICATE_EQUIPMENT_ENTRY:%s:%s" % [slot_name, eq_str])
				continue
			seen_eq[eq_str] = true
			if slot_name == "PRIMARY" and eq_str == "NONE":
				errors.append("INVALID_PRIMARY_EQUIPMENT_NONE")
			elif HeroRoleScript.is_valid_role(role) and not HeroRoleScript.is_equipment_compatible(role, slot_name, eq_str):
				errors.append("INVALID_EQUIPMENT_RESTRICTION:%s:%s" % [slot_name, eq_str])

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
func to_hero_model(p_override_id: String = "", p_override_name: String = "") -> HeroModelScript:
	if not validate_invariants():
		return null
	var init_state: String = str(recruitment_metadata.get("initial_lifecycle_state", HeroLifecycleStateScript.RECRUITABLE))
	var resolved_id: String = p_override_id.strip_edges() if not p_override_id.strip_edges().is_empty() else id
	var resolved_name: String = p_override_name.strip_edges() if not p_override_name.strip_edges().is_empty() else display_name
	var model := HeroModelScript.new(resolved_id, resolved_name, starting_star, potential_star, role, init_state)
	model.content_id = id
	model.hero_title = title
	model.archetype = archetype
	model.level = starting_level
	model.current_exp = starting_exp
	model.base_hp = int(base_stats.get("hp", 250))
	model.base_atk = int(base_stats.get("atk", 35))
	model.base_def = int(base_stats.get("def", 20))
	model.base_mdef = int(base_stats.get("mdef", 0))
	model.base_aspd = float(base_stats.get("aspd", 1.0))
	model.attack_range = int(base_stats.get("range", 1))
	model.primary_content_skill_id = get_primary_skill_id()
	return model


func clone() -> HeroContentData:
	var s_copy: Array = []
	for sid in skill_ids:
		s_copy.append(sid)
	var t_copy: Array = []
	for tag in content_tags:
		t_copy.append(tag)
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
		metadata.duplicate(true),
		title,
		archetype,
		starting_level,
		starting_exp,
		primary_skill.duplicate(true),
		t_copy
	)


func to_dictionary() -> Dictionary:
	var s_out: Array = []
	for sid in skill_ids:
		s_out.append(sid)
	var t_out: Array = []
	for tag in content_tags:
		t_out.append(tag)
	return {
		"id": id,
		"display_name": display_name,
		"title": title,
		"role": role,
		"archetype": archetype,
		"base_stats": base_stats.duplicate(true),
		"starting_star": starting_star,
		"potential_star": potential_star,
		"starting_level": starting_level,
		"starting_exp": starting_exp,
		"skill_ids": s_out,
		"primary_skill": primary_skill.duplicate(true),
		"equipment_compatibility": equipment_compatibility.duplicate(true),
		"recruitment_metadata": recruitment_metadata.duplicate(true),
		"content_tags": t_out,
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
	var psk: Dictionary = data.get("primary_skill", {}) if data.get("primary_skill", null) is Dictionary else {}
	var tags: Array = data.get("content_tags", []) if data.get("content_tags", null) is Array else []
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
		md,
		str(data.get("title", "")),
		str(data.get("archetype", "")),
		int(data.get("starting_level", 1)),
		int(data.get("starting_exp", 0)),
		psk,
		tags
	)
