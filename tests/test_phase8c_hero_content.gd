extends SceneTree

## Test Suite: Phase 8C — Hero Content Implementation
## Verifies C1–C16:
## - C1: Roster count (exactly 6 heroes)
## - C2: Stable IDs (hero.aldric, hero.kael, hero.lyra, hero.elyndra, hero.seraphine, hero.riven)
## - C3: Names, Titles & Archetypes
## - C4: Roles (reusing existing HeroRole)
## - C5: Base stats & HeroModel stat mapping
## - C6: Initial / Potential stars, Level 1, EXP 0
## - C7: Skill mapping & Phase 4E HeroSkill compatibility
## - C8: Equipment restrictions & HeroRole taxonomy compatibility
## - C9: Single ContentRegistry integration, determinism, clone isolation & serialization
## - C10: Strict content validation (all invalid cases rejected)
## - C11: Existing recruitment integration & backward-compatible API
## - C12: Existing Hero lifecycle/progression/snapshot integration
## - C13: Shared warehouse regression
## - C14: Daily action (TRAIN / REST once per day) regression
## - C15: Chemistry (battle together only) regression
## - C16: Permanent death (no resurrection, single gear return, no soldier destruction) regression

const ContentId = preload("res://scripts/domain/content/content_id.gd")
const ContentRegistry = preload("res://scripts/domain/content/content_registry.gd")
const HeroContentData = preload("res://scripts/domain/content/hero_content_data.gd")
const Phase8CHeroCatalog = preload("res://scripts/domain/content/phase8c_hero_catalog.gd")
const HeroModel = preload("res://scripts/domain/model/hero_model.gd")
const HeroRole = preload("res://scripts/domain/model/hero_role.gd")
const HeroSkill = preload("res://scripts/domain/model/hero_skill.gd")
const HeroLifecycleState = preload("res://scripts/domain/model/hero_lifecycle_state.gd")
const EquipmentModel = preload("res://scripts/domain/model/equipment_model.gd")
const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const GameController = preload("res://scripts/presentation/controllers/game_controller.gd")
const PrototypeDebugView = preload("res://scripts/presentation/views/prototype_debug_view.gd")
const EnemyGroup = preload("res://scripts/domain/model/enemy_group.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("================================================================")
	print("RUNNING PHASE 8C — HERO CONTENT TESTS (C1–C28)")
	print("================================================================")

	_run_test("test_c1_roster_count_exactly_six", _test_c1_roster_count_exactly_six)
	_run_test("test_c2_stable_ids_present_and_deterministic", _test_c2_stable_ids_present_and_deterministic)
	_run_test("test_c3_names_titles_and_archetypes", _test_c3_names_titles_and_archetypes)
	_run_test("test_c4_roles_use_existing_hero_role_taxonomy", _test_c4_roles_use_existing_hero_role_taxonomy)
	_run_test("test_c5_base_stats_exact_and_mapped_to_hero_model", _test_c5_base_stats_exact_and_mapped_to_hero_model)
	_run_test("test_c6_stars_level_and_exp_baselines", _test_c6_stars_level_and_exp_baselines)
	_run_test("test_c7_skill_mappings_valid_and_phase4e_compatible", _test_c7_skill_mappings_valid_and_phase4e_compatible)
	_run_test("test_c8_equipment_restrictions_valid_and_role_compatible", _test_c8_equipment_restrictions_valid_and_role_compatible)
	_run_test("test_c9_registry_lookup_duplicate_clone_and_roundtrip", _test_c9_registry_lookup_duplicate_clone_and_roundtrip)
	_run_test("test_c10_validation_rejects_all_invalid_hero_content", _test_c10_validation_rejects_all_invalid_hero_content)
	_run_test("test_c11_recruitment_integration_by_content_id_and_legacy_compat", _test_c11_recruitment_integration_by_content_id_and_legacy_compat)
	_run_test("test_c12_hero_lifecycle_progression_and_snapshot_integration", _test_c12_hero_lifecycle_progression_and_snapshot_integration)
	_run_test("test_c13_shared_warehouse_regression", _test_c13_shared_warehouse_regression)
	_run_test("test_c14_daily_action_train_rest_once_per_day_regression", _test_c14_daily_action_train_rest_once_per_day_regression)
	_run_test("test_c15_chemistry_increases_only_after_fighting_together", _test_c15_chemistry_increases_only_after_fighting_together)
	_run_test("test_c16_permanent_death_no_resurrection_single_gear_return", _test_c16_permanent_death_no_resurrection_single_gear_return)
	_run_test("test_c17_default_recruitment_replaces_recruit_knight_with_phase8c_heroes", _test_c17_default_recruitment_replaces_recruit_knight_with_phase8c_heroes)
	_run_test("test_c18_all_six_phase8c_heroes_recruited_via_normal_role_and_ui_flow", _test_c18_all_six_phase8c_heroes_recruited_via_normal_role_and_ui_flow)
	_run_test("test_c19_lyra_archer_equipment_allowed_and_forbidden_authoritative", _test_c19_lyra_archer_equipment_allowed_and_forbidden_authoritative)
	_run_test("test_c20_riven_archer_equipment_allowed_and_forbidden_authoritative", _test_c20_riven_archer_equipment_allowed_and_forbidden_authoritative)
	_run_test("test_c21_invalid_equip_preserves_warehouse_stock_and_hero_equipment", _test_c21_invalid_equip_preserves_warehouse_stock_and_hero_equipment)
	_run_test("test_c22_knight_aldric_and_kael_equipment_restrictions_valid", _test_c22_knight_aldric_and_kael_equipment_restrictions_valid)
	_run_test("test_c23_mage_elyndra_equipment_restrictions_valid", _test_c23_mage_elyndra_equipment_restrictions_valid)
	_run_test("test_c24_priest_seraphine_equipment_restrictions_valid", _test_c24_priest_seraphine_equipment_restrictions_valid)
	_run_test("test_c25_soldier_equipment_deployment_unchanged_shared_warehouse", _test_c25_soldier_equipment_deployment_unchanged_shared_warehouse)
	_run_test("test_c26_ui_equipment_controls_respect_archer_restrictions", _test_c26_ui_equipment_controls_respect_archer_restrictions)
	_run_test("test_c27_phase8d_wave1_unchanged_and_no_legacy_enemy_ids", _test_c27_phase8d_wave1_unchanged_and_no_legacy_enemy_ids)
	_run_test("test_c28_phase8d_wave10_skeleton_and_delayed_dullahan_unchanged", _test_c28_phase8d_wave10_skeleton_and_delayed_dullahan_unchanged)

	print("================================================================")
	print("PHASE 8C TESTS SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [_passed, _failed, _passed + _failed])
	print("================================================================")
	quit(0 if _failed == 0 else 1)


func _run_test(test_name: String, test_fn: Callable) -> void:
	var ok: bool = bool(test_fn.call())
	if ok:
		_passed += 1
		print("[PASS] %s" % test_name)
	else:
		_failed += 1
		printerr("[FAIL] %s" % test_name)


# ==============================================================================
# C1 — ROSTER COUNT
# ==============================================================================

func _test_c1_roster_count_exactly_six() -> bool:
	var all_heroes: Array = Phase8CHeroCatalog.build_all_heroes()
	var reg: ContentRegistry = Phase8CHeroCatalog.create_populated_registry()
	var reg_ids: Array[String] = reg.get_all_hero_ids()
	var check: Dictionary = Phase8CHeroCatalog.validate_hero_registry(reg)
	return all_heroes.size() == 6 and reg_ids.size() == 6 and bool(check.get("valid", false))


# ==============================================================================
# C2 — STABLE IDs
# ==============================================================================

func _test_c2_stable_ids_present_and_deterministic() -> bool:
	var expected_sorted: Array[String] = [
		"hero.aldric",
		"hero.elyndra",
		"hero.kael",
		"hero.lyra",
		"hero.riven",
		"hero.seraphine"
	]
	var reg: ContentRegistry = Phase8CHeroCatalog.create_populated_registry()
	if reg.get_all_hero_ids() != expected_sorted:
		return false
	for hid in expected_sorted:
		if not ContentId.is_valid(hid, ContentId.NAMESPACE_HERO):
			return false
		if not reg.has_hero(hid):
			return false
	return true


# ==============================================================================
# C3 — NAMES, TITLES & ARCHETYPES
# ==============================================================================

func _test_c3_names_titles_and_archetypes() -> bool:
	var reg: ContentRegistry = Phase8CHeroCatalog.create_populated_registry()
	var expected := {
		"hero.aldric":    {"name": "Aldric",    "title": "Iron Warden",      "full": "Aldric — Iron Warden",      "arch": "TANK"},
		"hero.kael":      {"name": "Kael",      "title": "Crimson Vanguard", "full": "Kael — Crimson Vanguard",   "arch": "BRUISER"},
		"hero.lyra":      {"name": "Lyra",      "title": "Windrunner",       "full": "Lyra — Windrunner",         "arch": "DPS"},
		"hero.elyndra":   {"name": "Elyndra",   "title": "Arcane Sage",      "full": "Elyndra — Arcane Sage",     "arch": "AOE_DPS"},
		"hero.seraphine": {"name": "Seraphine", "title": "Dawn Priest",      "full": "Seraphine — Dawn Priest",   "arch": "SUPPORT"},
		"hero.riven":     {"name": "Riven",     "title": "Shadow Hunter",    "full": "Riven — Shadow Hunter",     "arch": "BURST"}
	}
	for hid in expected:
		var h: HeroContentData = reg.get_hero(hid)
		if h == null:
			return false
		var ex: Dictionary = expected[hid]
		if h.display_name != str(ex["name"]):
			return false
		if h.title != str(ex["title"]):
			return false
		if h.get_display_title() != str(ex["full"]):
			return false
		if h.archetype != str(ex["arch"]):
			return false
	return true


# ==============================================================================
# C4 — ROLES
# ==============================================================================

func _test_c4_roles_use_existing_hero_role_taxonomy() -> bool:
	var reg: ContentRegistry = Phase8CHeroCatalog.create_populated_registry()
	var expected_roles := {
		"hero.aldric":    HeroRole.KNIGHT,
		"hero.kael":      HeroRole.KNIGHT,
		"hero.lyra":      HeroRole.ARCHER,
		"hero.elyndra":   HeroRole.MAGE,
		"hero.seraphine": HeroRole.PRIEST,
		"hero.riven":     HeroRole.ARCHER
	}
	for hid in expected_roles:
		var h: HeroContentData = reg.get_hero(hid)
		if h == null or h.role != str(expected_roles[hid]) or not HeroRole.is_valid_role(h.role):
			return false
	# Verify role queries on ContentRegistry
	return reg.get_heroes_by_role(HeroRole.KNIGHT).size() == 2 \
		and reg.get_heroes_by_role(HeroRole.ARCHER).size() == 2 \
		and reg.get_heroes_by_role(HeroRole.MAGE).size() == 1 \
		and reg.get_heroes_by_role(HeroRole.PRIEST).size() == 1


# ==============================================================================
# C5 — BASE STATS
# ==============================================================================

func _test_c5_base_stats_exact_and_mapped_to_hero_model() -> bool:
	var reg: ContentRegistry = Phase8CHeroCatalog.create_populated_registry()
	var expected_stats := {
		"hero.aldric":    {"hp": 220, "atk": 18, "def": 24, "mdef": 12, "aspd": 0.80, "range": 1},
		"hero.kael":      {"hp": 180, "atk": 28, "def": 17, "mdef": 9,  "aspd": 0.95, "range": 1},
		"hero.lyra":      {"hp": 110, "atk": 30, "def": 7,  "mdef": 8,  "aspd": 1.10, "range": 4},
		"hero.elyndra":   {"hp": 85,  "atk": 38, "def": 4,  "mdef": 20, "aspd": 0.75, "range": 4},
		"hero.seraphine": {"hp": 100, "atk": 12, "def": 6,  "mdef": 22, "aspd": 0.85, "range": 4},
		"hero.riven":     {"hp": 100, "atk": 40, "def": 6,  "mdef": 7,  "aspd": 0.90, "range": 4}
	}
	for hid in expected_stats:
		var h: HeroContentData = reg.get_hero(hid)
		if h == null:
			return false
		var ex: Dictionary = expected_stats[hid]
		if int(h.base_stats["hp"]) != int(ex["hp"]) \
			or int(h.base_stats["atk"]) != int(ex["atk"]) \
			or int(h.base_stats["def"]) != int(ex["def"]) \
			or int(h.base_stats["mdef"]) != int(ex["mdef"]) \
			or not is_equal_approx(float(h.base_stats["aspd"]), float(ex["aspd"])) \
			or int(h.base_stats["range"]) != int(ex["range"]):
			return false
		# Map to existing HeroModel fields cleanly
		var model: HeroModel = h.to_hero_model()
		if model == null or not model.validate_invariants():
			return false
		if model.base_hp != int(ex["hp"]) or model.base_atk != int(ex["atk"]) or model.base_def != int(ex["def"]):
			return false
	return true


# ==============================================================================
# C6 — STARS, LEVEL & EXP
# ==============================================================================

func _test_c6_stars_level_and_exp_baselines() -> bool:
	var reg: ContentRegistry = Phase8CHeroCatalog.create_populated_registry()
	var expected_stars := {
		"hero.aldric":    [3, 5],
		"hero.kael":      [3, 5],
		"hero.lyra":      [3, 4],
		"hero.elyndra":   [3, 5],
		"hero.seraphine": [3, 5],
		"hero.riven":     [3, 4]
	}
	for hid in expected_stars:
		var h: HeroContentData = reg.get_hero(hid)
		if h == null:
			return false
		var cur_s: int = int(expected_stars[hid][0])
		var pot_s: int = int(expected_stars[hid][1])
		if h.starting_star != cur_s or h.potential_star != pot_s:
			return false
		if h.starting_star > h.potential_star:
			return false
		if h.starting_level != 1 or h.starting_exp != 0:
			return false
		var model: HeroModel = h.to_hero_model()
		if model == null or model.current_star != cur_s or model.potential_star != pot_s:
			return false
		if model.level != 1 or model.current_exp != 0:
			return false
	return true


# ==============================================================================
# C7 — SKILLS
# ==============================================================================

func _test_c7_skill_mappings_valid_and_phase4e_compatible() -> bool:
	var reg: ContentRegistry = Phase8CHeroCatalog.create_populated_registry()
	var expected_skills := {
		"hero.aldric":    {"content": "IRON_WALL",       "canonical": "knight_defense",    "role": HeroRole.KNIGHT},
		"hero.kael":      {"content": "VANGUARD_STRIKE", "canonical": "knight_offense",    "role": HeroRole.KNIGHT},
		"hero.lyra":      {"content": "PRECISE_SHOT",    "canonical": "archer_offense",    "role": HeroRole.ARCHER},
		"hero.elyndra":   {"content": "ARCANE_BURST",    "canonical": "mage_offense",      "role": HeroRole.MAGE},
		"hero.seraphine": {"content": "DAWN_HEAL",       "canonical": "priest_leadership", "role": HeroRole.PRIEST},
		"hero.riven":     {"content": "SHADOW_MARK",     "canonical": "archer_leadership", "role": HeroRole.ARCHER}
	}
	for hid in expected_skills:
		var h: HeroContentData = reg.get_hero(hid)
		if h == null:
			return false
		var ex: Dictionary = expected_skills[hid]
		if h.get_primary_skill_id() != str(ex["content"]):
			return false
		var canon_id: String = h.get_canonical_primary_skill_id()
		if canon_id != str(ex["canonical"]):
			return false
		if not HeroSkill.is_canonical_skill(canon_id):
			return false
		var sk: HeroSkill = HeroSkill.get_canonical_skill(canon_id)
		if sk == null or sk.required_role != str(ex["role"]) or not sk.validate_invariants():
			return false
		if not (canon_id in h.skill_ids):
			return false
	# Ensure Phase 4E canonical skill catalog untouched (still 3 skills per role)
	return HeroSkill.get_skills_for_role(HeroRole.KNIGHT).size() == 3 \
		and HeroSkill.get_skills_for_role(HeroRole.ARCHER).size() == 3 \
		and HeroSkill.get_skills_for_role(HeroRole.MAGE).size() == 3 \
		and HeroSkill.get_skills_for_role(HeroRole.PRIEST).size() == 3


# ==============================================================================
# C8 — EQUIPMENT RESTRICTIONS
# ==============================================================================

func _test_c8_equipment_restrictions_valid_and_role_compatible() -> bool:
	var reg: ContentRegistry = Phase8CHeroCatalog.create_populated_registry()
	var expected_eq := {
		"hero.aldric":    {"primary": ["SWORD"],         "secondary": ["SHIELD"],                 "armor": ["HEAVY_ARMOR"]},
		"hero.kael":      {"primary": ["SWORD"],         "secondary": ["SHIELD", "NONE"],         "armor": ["HEAVY_ARMOR"]},
		"hero.lyra":      {"primary": ["BOW"],           "secondary": ["NONE"],                   "armor": ["LIGHT_ARMOR"]},
		"hero.elyndra":   {"primary": ["STAFF", "WAND"], "secondary": ["NONE"],                   "armor": ["ROBE"]},
		"hero.seraphine": {"primary": ["STAFF"],         "secondary": ["HOLY_EQUIPMENT", "NONE"], "armor": ["ROBE"]},
		"hero.riven":     {"primary": ["BOW"],           "secondary": ["NONE"],                   "armor": ["LIGHT_ARMOR"]}
	}
	for hid in expected_eq:
		var h: HeroContentData = reg.get_hero(hid)
		if h == null:
			return false
		var ex: Dictionary = expected_eq[hid]
		if h.equipment_compatibility.get("primary", []) != ex["primary"]:
			return false
		if h.equipment_compatibility.get("secondary", []) != ex["secondary"]:
			return false
		if h.equipment_compatibility.get("armor", []) != ex["armor"]:
			return false
		# Every configured equipment entry MUST be compatible with HeroRole & HeroModel
		var model: HeroModel = h.to_hero_model()
		for p_eq in h.equipment_compatibility["primary"]:
			if not model.is_equipment_compatible("PRIMARY", str(p_eq)):
				return false
		for s_eq in h.equipment_compatibility["secondary"]:
			if not model.is_equipment_compatible("SECONDARY", str(s_eq)):
				return false
		for a_eq in h.equipment_compatibility["armor"]:
			if not model.is_equipment_compatible("ARMOR", str(a_eq)):
				return false
	return true


# ==============================================================================
# C9 — REGISTRY (DETERMINISTIC, DUPLICATE REJECTION, CLONE, SERIALIZATION)
# ==============================================================================

func _test_c9_registry_lookup_duplicate_clone_and_roundtrip() -> bool:
	var reg_a: ContentRegistry = Phase8CHeroCatalog.create_populated_registry()
	var reg_b: ContentRegistry = ContentRegistry.new()
	# Register in reverse order -> to_dictionary() must be bit-identical
	var reversed_heroes: Array = Phase8CHeroCatalog.build_all_heroes()
	reversed_heroes.reverse()
	for h in reversed_heroes:
		if not bool(reg_b.register_hero(h)["success"]):
			return false

	if reg_a.to_dictionary() != reg_b.to_dictionary():
		return false

	# Duplicate hero ID must be rejected
	var dup_res: Dictionary = reg_a.register_hero(Phase8CHeroCatalog.build_aldric())
	if bool(dup_res["success"]) or str(dup_res["reason"]) != "DUPLICATE_ID":
		return false

	# Lookup returns deep clone (no mutable reference leak)
	var fetched: HeroContentData = reg_a.get_hero("hero.aldric")
	fetched.display_name = "MUTATED"
	fetched.base_stats["hp"] = 99999
	if reg_a.get_hero("hero.aldric").display_name != "Aldric":
		return false
	if int(reg_a.get_hero("hero.aldric").base_stats["hp"]) != 220:
		return false

	# Serialization round-trip lossless & isolated from Node
	var restored: ContentRegistry = ContentRegistry.from_dictionary(reg_a.to_dictionary())
	if restored.to_dictionary() != reg_a.to_dictionary():
		return false
	if not bool(restored.validate_all(false)["valid"]):
		return false

	var catalog_obj: Object = Phase8CHeroCatalog.new()
	return (catalog_obj is RefCounted) and not (catalog_obj is Node)


# ==============================================================================
# C10 — VALIDATION (ALL INVALID HERO CONTENT REJECTED)
# ==============================================================================

func _test_c10_validation_rejects_all_invalid_hero_content() -> bool:
	# 1. Empty hero ID
	var bad_empty_id := Phase8CHeroCatalog.build_aldric()
	bad_empty_id.id = ""
	if bad_empty_id.validate_invariants(): return false

	# 2. Empty display name
	var bad_empty_name := Phase8CHeroCatalog.build_aldric()
	bad_empty_name.display_name = ""
	if bad_empty_name.validate_invariants(): return false

	# 3. Invalid role
	var bad_role := Phase8CHeroCatalog.build_aldric()
	bad_role.role = "PALADIN"
	if bad_role.validate_invariants(): return false

	# 4. Invalid archetype
	var bad_arch := Phase8CHeroCatalog.build_aldric()
	bad_arch.archetype = "ASSASSIN_GOD"
	if bad_arch.validate_invariants(): return false

	# 5. Initial star < 1
	var bad_star_low := Phase8CHeroCatalog.build_aldric()
	bad_star_low.starting_star = 0
	if bad_star_low.validate_invariants(): return false

	# 6. Potential star < initial star
	var bad_star_pot := Phase8CHeroCatalog.build_aldric()
	bad_star_pot.starting_star = 4
	bad_star_pot.potential_star = 3
	if bad_star_pot.validate_invariants(): return false

	# 7. Level < 1
	var bad_level := Phase8CHeroCatalog.build_aldric()
	bad_level.starting_level = 0
	if bad_level.validate_invariants(): return false

	# 8. EXP < 0
	var bad_exp := Phase8CHeroCatalog.build_aldric()
	bad_exp.starting_exp = -10
	if bad_exp.validate_invariants(): return false

	# 9. Negative / invalid stats
	var bad_hp := Phase8CHeroCatalog.build_aldric()
	bad_hp.base_stats["hp"] = -5
	if bad_hp.validate_invariants(): return false
	var bad_atk := Phase8CHeroCatalog.build_aldric()
	bad_atk.base_stats["atk"] = -1
	if bad_atk.validate_invariants(): return false
	var bad_def := Phase8CHeroCatalog.build_aldric()
	bad_def.base_stats["def"] = -1
	if bad_def.validate_invariants(): return false
	var bad_mdef := Phase8CHeroCatalog.build_aldric()
	bad_mdef.base_stats["mdef"] = -1
	if bad_mdef.validate_invariants(): return false
	var bad_aspd := Phase8CHeroCatalog.build_aldric()
	bad_aspd.base_stats["aspd"] = -0.5
	if bad_aspd.validate_invariants(): return false
	var bad_range := Phase8CHeroCatalog.build_aldric()
	bad_range.base_stats["range"] = 0
	if bad_range.validate_invariants(): return false

	# 10. Invalid skill ID & role-mismatched primary skill
	var bad_skill := Phase8CHeroCatalog.build_aldric()
	bad_skill.skill_ids = ["invalid_skill_xyz"]
	if bad_skill.validate_invariants(): return false
	var bad_primary_skill := Phase8CHeroCatalog.build_aldric()
	bad_primary_skill.primary_skill["canonical_skill_id"] = "mage_offense"
	if bad_primary_skill.validate_invariants(): return false

	# 11. Invalid equipment restriction (wrong role weapon/armor/secondary or unknown item)
	var bad_eq_weapon := Phase8CHeroCatalog.build_aldric()
	bad_eq_weapon.equipment_compatibility["primary"] = ["BOW"] # KNIGHT cannot use BOW
	if bad_eq_weapon.validate_invariants(): return false
	var bad_eq_armor := Phase8CHeroCatalog.build_elyndra()
	bad_eq_armor.equipment_compatibility["armor"] = ["HEAVY_ARMOR"] # MAGE cannot use HEAVY_ARMOR
	if bad_eq_armor.validate_invariants(): return false
	var bad_eq_sec := Phase8CHeroCatalog.build_lyra()
	bad_eq_sec.equipment_compatibility["secondary"] = ["SHIELD"] # ARCHER cannot use SHIELD
	if bad_eq_sec.validate_invariants(): return false
	var bad_eq_unknown := Phase8CHeroCatalog.build_riven()
	bad_eq_unknown.equipment_compatibility["primary"] = ["LASER_CANNON"]
	if bad_eq_unknown.validate_invariants(): return false

	# 12. Hero not registered in ContentRegistry detected
	var partial_reg := ContentRegistry.new()
	partial_reg.register_hero(Phase8CHeroCatalog.build_aldric())
	var req_check: Dictionary = Phase8CHeroCatalog.validate_hero_registry(partial_reg)
	if bool(req_check.get("valid", true)):
		return false
	var errs_joined: String = " | ".join(req_check.get("errors", []))
	return ("UNREGISTERED_HERO:hero.kael" in errs_joined) and ("UNREGISTERED_HERO:hero.riven" in errs_joined)


# ==============================================================================
# C11 — RECRUITMENT INTEGRATION & LEGACY API COMPATIBILITY
# ==============================================================================

func _test_c11_recruitment_integration_by_content_id_and_legacy_compat() -> bool:
	var coord := GameCoordinator.new()
	var ctrl := GameController.new()
	coord.start_new_session("test_8c_recruit")
	ctrl.setup(coord)

	# Coordinator's ContentRegistry has all 6 Phase 8C heroes registered
	if ctrl.get_available_hero_content_ids().size() != 6:
		ctrl.free()
		return false

	# Dismiss 2 legacy starter heroes so we can test recruiting all 6 Phase 8C heroes within Lv1 guild cap (6)
	coord.dismiss_hero("hero_alder")
	coord.dismiss_hero("hero_lyra")
	coord.set_treasury_gold(5000)

	# 1. Recruit Aldric via GameCoordinator.recruit_hero("hero.aldric")
	var aldric: HeroModel = coord.recruit_hero("hero.aldric")
	if aldric == null or aldric.hero_id != "hero.aldric" or aldric.hero_name != "Aldric":
		ctrl.free()
		return false
	if aldric.role != HeroRole.KNIGHT or aldric.base_hp != 220 or aldric.base_atk != 18 or aldric.base_def != 24:
		ctrl.free()
		return false
	if aldric.current_star != 3 or aldric.potential_star != 5 or aldric.level != 1 or aldric.current_exp != 0:
		ctrl.free()
		return false
	if aldric.lifecycle_state != HeroLifecycleState.ROSTER_ACTIVE or coord.get_treasury_gold() != 4500:
		ctrl.free()
		return false

	# 2. Duplicate recruitment of hero.aldric MUST fail & NOT spend gold
	var dup_aldric: HeroModel = coord.recruit_hero_by_content_id("hero.aldric")
	if dup_aldric != null or coord.get_treasury_gold() != 4500:
		ctrl.free()
		return false

	# 3. Unregistered hero content ID MUST fail & NOT spend gold
	var unknown_hero: HeroModel = coord.recruit_hero_by_content_id("hero.does_not_exist")
	if unknown_hero != null or coord.get_treasury_gold() != 4500:
		ctrl.free()
		return false

	# 4. Recruit remaining 5 heroes via GameController.recruit_hero_by_content_id()
	for hid in ["hero.kael", "hero.lyra", "hero.elyndra", "hero.seraphine", "hero.riven"]:
		var rec: HeroModel = ctrl.recruit_hero_by_content_id(hid) as HeroModel
		if rec == null or rec.hero_id != hid:
			ctrl.free()
			return false
		if rec.has_equipment("PRIMARY") or rec.has_equipment("SECONDARY") or rec.has_equipment("ARMOR"):
			ctrl.free()
			return false

	# All 6 recruited: 6 * 500 = 3000 gold spent -> 2000 remaining, roster count = 6
	if coord.get_roster_count() != 6 or coord.get_treasury_gold() != 2000:
		ctrl.free()
		return false

	# 5. Legacy recruitment API still works cleanly (dismiss 1 to make room, then recruit by role string)
	coord.dismiss_hero("hero.riven")
	var legacy_hero: HeroModel = coord.recruit_hero(HeroRole.MAGE, 1, 3, "hero_legacy_compat", "Legacy Mage")
	ctrl.free()
	return legacy_hero != null and legacy_hero.hero_id == "hero_legacy_compat" \
		and legacy_hero.role == HeroRole.MAGE and coord.get_treasury_gold() == 1500


# ==============================================================================
# C12 — EXISTING HERO LIFECYCLE, PROGRESSION & SNAPSHOT INTEGRATION
# ==============================================================================

func _test_c12_hero_lifecycle_progression_and_snapshot_integration() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8c_lifecycle")
	coord.set_treasury_gold(2000)

	var kael: HeroModel = coord.recruit_hero_by_content_id("hero.kael")
	if kael == null:
		return false

	# Party assignment -> lifecycle IN_PARTY
	if not coord.assign_hero_to_party("hero.kael", "party_1"):
		return false
	if kael.lifecycle_state != HeroLifecycleState.IN_PARTY or kael.party_id != "party_1":
		return false

	# Level up Kael to Lv 3 via EXP -> unlocks 1 talent point & eligible for canonical skill knight_offense
	var exp_to_lv3: int = kael.get_required_exp(1) + kael.get_required_exp(2)
	kael.add_exp(exp_to_lv3)
	if kael.level != 3 or kael.talent_points != 1:
		return false
	var kael_content: HeroContentData = coord.get_hero_content("hero.kael")
	if not coord.unlock_hero_skill("hero.kael", kael_content.get_canonical_primary_skill_id()):
		return false
	if not coord.allocate_hero_talent("hero.kael", HeroModel.TALENT_BRANCH_OFFENSE):
		return false

	# Snapshot preserves Kael's identity, stats, stars, skill, talent
	var snap: GameStateSnapshot = coord.get_current_state()
	var found_kael: Dictionary = {}
	for hd in snap.heroes_data:
		if str(hd.get("hero_id", "")) == "hero.kael":
			found_kael = hd
			break
	if found_kael.is_empty():
		return false
	return str(found_kael["hero_name"]) == "Kael" \
		and str(found_kael["role"]) == HeroRole.KNIGHT \
		and int(found_kael["base_hp"]) == 180 \
		and int(found_kael["base_atk"]) == 28 \
		and int(found_kael["base_def"]) == 17 \
		and int(found_kael["current_star"]) == 3 \
		and int(found_kael["potential_star"]) == 5 \
		and ("knight_offense" in found_kael["unlocked_skills"]) \
		and int(found_kael["allocated_talents"]["OFFENSE"]) == 1


# ==============================================================================
# C13 — SHARED WAREHOUSE REGRESSION
# ==============================================================================

func _test_c13_shared_warehouse_regression() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8c_warehouse")
	coord.set_treasury_gold(2000)

	var aldric: HeroModel = coord.recruit_hero_by_content_id("hero.aldric")
	if aldric == null:
		return false

	var sword_total_before: int = coord.get_total_owned_stock("SWORD")
	var shield_total_before: int = coord.get_total_owned_stock("SHIELD")
	var armor_total_before: int = coord.get_total_owned_stock("HEAVY_ARMOR")

	var wh_sword_before: int = coord.get_warehouse_stock("SWORD")
	var wh_shield_before: int = coord.get_warehouse_stock("SHIELD")
	var wh_armor_before: int = coord.get_warehouse_stock("HEAVY_ARMOR")

	# Equip Aldric from shared warehouse
	if not coord.equip_hero("hero.aldric", "PRIMARY", "SWORD"): return false
	if not coord.equip_hero("hero.aldric", "SECONDARY", "SHIELD"): return false
	if not coord.equip_hero("hero.aldric", "ARMOR", "HEAVY_ARMOR"): return false

	# Warehouse usable decremented by 1 each; total owned conserved!
	if coord.get_warehouse_stock("SWORD") != wh_sword_before - 1: return false
	if coord.get_warehouse_stock("SHIELD") != wh_shield_before - 1: return false
	if coord.get_warehouse_stock("HEAVY_ARMOR") != wh_armor_before - 1: return false
	if coord.get_total_owned_stock("SWORD") != sword_total_before: return false
	if coord.get_total_owned_stock("SHIELD") != shield_total_before: return false
	if coord.get_total_owned_stock("HEAVY_ARMOR") != armor_total_before: return false

	# Soldier deployment shares the EXACT same warehouse pool
	if not coord.create_deployment(2, "SWORD", "SHIELD", "HEAVY_ARMOR"): return false
	if coord.get_warehouse_stock("SWORD") != wh_sword_before - 3: return false

	# Unequipping Aldric returns items to the shared warehouse
	if not coord.unequip_hero("hero.aldric", "PRIMARY"): return false
	return coord.get_warehouse_stock("SWORD") == wh_sword_before - 2 \
		and coord.get_total_owned_stock("SWORD") == sword_total_before


# ==============================================================================
# C14 — DAILY ACTION (TRAIN / REST ONCE PER DAY) REGRESSION
# ==============================================================================

func _test_c14_daily_action_train_rest_once_per_day_regression() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8c_daily")
	coord.set_treasury_gold(2000)

	var aldric: HeroModel = coord.recruit_hero_by_content_id("hero.aldric")
	var lyra: HeroModel = coord.recruit_hero_by_content_id("hero.lyra")
	if aldric == null or lyra == null:
		return false

	# Day 1: Aldric chooses TRAIN -> locks BOTH TRAIN and REST for Day 1
	if not coord.train_hero("hero.aldric"): return false
	if coord.get_hero_daily_action("hero.aldric") != GameCoordinator.HERO_DAILY_ACTION_TRAIN: return false
	if coord.can_train_hero("hero.aldric") or coord.train_hero("hero.aldric"): return false
	if coord.can_rest_hero("hero.aldric") or coord.rest_hero("hero.aldric"): return false
	if aldric.current_exp != 40 or aldric.fatigue != 15: return false

	# Day 1: Lyra chooses REST -> locks BOTH REST and TRAIN for Day 1
	lyra.fatigue = 40
	if not coord.rest_hero("hero.lyra"): return false
	if coord.get_hero_daily_action("hero.lyra") != GameCoordinator.HERO_DAILY_ACTION_REST: return false
	if coord.can_rest_hero("hero.lyra") or coord.rest_hero("hero.lyra"): return false
	if coord.can_train_hero("hero.lyra") or coord.train_hero("hero.lyra"): return false
	if lyra.fatigue != 15 or lyra.morale != 105: return false

	# Next Day (Day 2): daily actions reset; Aldric can now REST and Lyra can now TRAIN
	var day_res: Dictionary = coord.next_day()
	if not bool(day_res.get("success", false)): return false
	if coord.has_hero_acted_today("hero.aldric") or coord.has_hero_acted_today("hero.lyra"): return false
	if not coord.rest_hero("hero.aldric"): return false
	if not coord.train_hero("hero.lyra"): return false

	# Locked again for Day 2
	return (not coord.can_train_hero("hero.aldric")) and (not coord.can_rest_hero("hero.lyra"))


# ==============================================================================
# C15 — CHEMISTRY REGRESSION
# ==============================================================================

func _test_c15_chemistry_increases_only_after_fighting_together() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8c_chemistry")
	coord.set_treasury_gold(3000)

	var aldric: HeroModel = coord.recruit_hero_by_content_id("hero.aldric")
	var lyra: HeroModel = coord.recruit_hero_by_content_id("hero.lyra")
	var seraphine: HeroModel = coord.recruit_hero_by_content_id("hero.seraphine")
	if aldric == null or lyra == null or seraphine == null:
		return false

	# Recruitment / roster ownership / party assignment / next_day MUST NOT increase chemistry
	coord.assign_hero_to_party("hero.aldric", "party_1")
	coord.assign_hero_to_party("hero.lyra", "party_1")
	coord.assign_hero_to_party("hero.seraphine", "party_2") # Party 2 does NOT fight
	coord.next_day()
	if not aldric.chemistry_map.is_empty() or not lyra.chemistry_map.is_empty() or not seraphine.chemistry_map.is_empty():
		return false

	# Fight together in Party 1 -> Aldric & Lyra gain exact +2 symmetric chemistry; Seraphine (Party 2) stays 0
	coord.inspect_wave()
	coord.start_battle()
	coord.execute_battle(42)
	coord.proceed_from_result()

	var pair_ok: bool = aldric.get_chemistry_with("hero.lyra") == 2 and lyra.get_chemistry_with("hero.aldric") == 2
	var non_combat_zero: bool = seraphine.chemistry_map.is_empty() \
		and aldric.get_chemistry_with("hero.seraphine") == 0 \
		and lyra.get_chemistry_with("hero.seraphine") == 0
	return pair_ok and non_combat_zero


# ==============================================================================
# C16 — PERMANENT DEATH REGRESSION
# ==============================================================================

func _test_c16_permanent_death_no_resurrection_single_gear_return() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8c_permadeath")
	coord.set_treasury_gold(2000)

	var aldric: HeroModel = coord.recruit_hero_by_content_id("hero.aldric")
	if aldric == null:
		return false

	var init_sword: int = coord.get_warehouse_stock("SWORD")
	var init_shield: int = coord.get_warehouse_stock("SHIELD")
	var init_armor: int = coord.get_warehouse_stock("HEAVY_ARMOR")

	# Equip Aldric with 3 items from shared warehouse and place in Party 1
	coord.equip_hero("hero.aldric", "PRIMARY", "SWORD")
	coord.equip_hero("hero.aldric", "SECONDARY", "SHIELD")
	coord.equip_hero("hero.aldric", "ARMOR", "HEAVY_ARMOR")
	coord.assign_hero_to_party("hero.aldric", "party_1")

	if coord.get_warehouse_stock("SWORD") != init_sword - 1: return false
	if coord.get_warehouse_stock("SHIELD") != init_shield - 1: return false
	if coord.get_warehouse_stock("HEAVY_ARMOR") != init_armor - 1: return false

	# Simulate Aldric dying in battle
	aldric.mark_dead()
	if aldric.is_alive or aldric.lifecycle_state != HeroLifecycleState.PERMADEATH:
		return false

	# Permadeath is terminal — NO resurrection allowed
	if aldric.transition_lifecycle_state(HeroLifecycleState.ROSTER_ACTIVE): return false
	if aldric.transition_lifecycle_state(HeroLifecycleState.IN_PARTY): return false
	if coord.assign_hero_to_party("hero.aldric", "party_1"): return false

	# Proceed through Wave 1 battle & recovery -> all 3 hero items returned undamaged (100% usable, NO soldier destruction rule!)
	coord.inspect_wave()
	coord.start_battle()
	coord.execute_battle(50)
	coord.proceed_from_result()

	var returned_once_ok: bool = coord.get_warehouse_stock("SWORD") == init_sword \
		and coord.get_warehouse_stock("SHIELD") == init_shield \
		and coord.get_warehouse_stock("HEAVY_ARMOR") == init_armor \
		and coord.get_warehouse_damaged_stock("SWORD") == 0 \
		and coord.get_warehouse_damaged_stock("SHIELD") == 0 \
		and coord.get_warehouse_damaged_stock("HEAVY_ARMOR") == 0 \
		and not aldric.has_equipment("PRIMARY") \
		and not aldric.has_equipment("SECONDARY") \
		and not aldric.has_equipment("ARMOR")

	# Repeated Wave 2 recovery MUST NOT double-return dead hero's equipment!
	coord.inspect_wave()
	coord.start_battle()
	coord.execute_battle(51)
	coord.proceed_from_result()

	var no_double_return: bool = coord.get_warehouse_stock("SWORD") == init_sword \
		and coord.get_warehouse_stock("SHIELD") == init_shield \
		and coord.get_warehouse_stock("HEAVY_ARMOR") == init_armor \
		and (not aldric.is_alive) \
		and (aldric.lifecycle_state == HeroLifecycleState.PERMADEATH)

	return returned_once_ok and no_double_return


# ==============================================================================
# C17–C28 — PHASE 8C FIX: RECRUITMENT INTEGRATION & AUTHORITATIVE EQUIPMENT
# ==============================================================================

func _find_ui_text(node: Node, substr: String) -> Node:
	if node == null or node.is_queued_for_deletion():
		return null
	if node is Label and substr in (node as Label).text:
		return node
	if node is Button and substr in (node as Button).text:
		return node
	for child in node.get_children():
		var found: Node = _find_ui_text(child, substr)
		if found != null:
			return found
	return null


func _test_c17_default_recruitment_replaces_recruit_knight_with_phase8c_heroes() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8c_fix_default_rec")
	coord.set_treasury_gold(3000)

	# 1. Default recruit_hero() must produce hero.aldric (NEVER recruit_knight / Recruit Knight)
	var h1: HeroModel = coord.recruit_hero()
	if h1 == null: return false
	if h1.hero_id == "recruit_knight" or "Recruit Knight" in h1.hero_name or h1.hero_id.begins_with("hero_recruited_"):
		return false
	if h1.hero_id != "hero.aldric" or h1.content_id != "hero.aldric" or h1.hero_name != "Aldric":
		return false
	if h1.role != HeroRole.KNIGHT or h1.base_hp != 220 or h1.base_atk != 18 or h1.base_def != 24:
		return false
	if h1.current_star != 3 or h1.potential_star != 5 or h1.lifecycle_state != HeroLifecycleState.ROSTER_ACTIVE:
		return false

	# 2. Normal role-based recruit_hero("KNIGHT") produces next unrecruited Knight: hero.kael
	var h2: HeroModel = coord.recruit_hero(HeroRole.KNIGHT)
	if h2 == null or h2.hero_id != "hero.kael" or h2.content_id != "hero.kael" or h2.hero_name != "Kael":
		return false
	if h2.base_hp != 180 or h2.base_atk != 28 or h2.base_def != 17:
		return false

	# 3. Once both Knights (Aldric & Kael) are recruited, another normal KNIGHT recruit must NOT fallback to recruit_knight
	var h3: HeroModel = coord.recruit_hero(HeroRole.KNIGHT)
	return h3 == null and coord.get_treasury_gold() == 2000


func _test_c18_all_six_phase8c_heroes_recruited_via_normal_role_and_ui_flow() -> bool:
	var coord := GameCoordinator.new()
	var ctrl := GameController.new()
	var view := PrototypeDebugView.new()
	root.add_child(ctrl)
	root.add_child(view)
	coord.start_new_session("test_8c_fix_ui_rec")
	ctrl.setup(coord)
	view.setup(coord, ctrl)

	# Dismiss 2 starter heroes to recruit all 6 Phase 8C heroes within Lv1 guild cap (6)
	coord.dismiss_hero("hero_alder")
	coord.dismiss_hero("hero_lyra")
	coord.set_treasury_gold(5000)

	# Candidate label must show Phase 8C Aldric, never "Recruit Knight"
	if _find_ui_text(view._recruitment_container, "Recruit Knight") != null:
		view.free()
		ctrl.free()
		return false
	if _find_ui_text(view._recruitment_container, "Aldric") == null:
		view.free()
		ctrl.free()
		return false

	var recruit_plan: Array = [
		{"role": HeroRole.KNIGHT, "id": "hero.aldric",    "name": "Aldric",    "hp": 220},
		{"role": HeroRole.KNIGHT, "id": "hero.kael",      "name": "Kael",      "hp": 180},
		{"role": HeroRole.ARCHER, "id": "hero.lyra",      "name": "Lyra",      "hp": 110},
		{"role": HeroRole.ARCHER, "id": "hero.riven",     "name": "Riven",     "hp": 100},
		{"role": HeroRole.MAGE,   "id": "hero.elyndra",   "name": "Elyndra",   "hp": 85},
		{"role": HeroRole.PRIEST, "id": "hero.seraphine", "name": "Seraphine", "hp": 100}
	]

	for step in recruit_plan:
		view._selected_recruit_role = str(step["role"])
		view._action_recruit_hero()
		var rec: HeroModel = coord.get_hero(str(step["id"]))
		if rec == null:
			view.free()
			ctrl.free()
			return false
		if rec.content_id != str(step["id"]) or rec.hero_name != str(step["name"]) or rec.base_hp != int(step["hp"]):
			view.free()
			ctrl.free()
			return false
		if rec.lifecycle_state != HeroLifecycleState.ROSTER_ACTIVE or not rec.validate_invariants():
			view.free()
			ctrl.free()
			return false

	var ok: bool = coord.get_roster_count() == 6 and coord.get_recruitable_hero_content_ids().is_empty() and coord.get_treasury_gold() == 2000
	view.free()
	ctrl.free()
	return ok


func _test_c19_lyra_archer_equipment_allowed_and_forbidden_authoritative() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8c_fix_lyra_eq")
	coord.set_treasury_gold(1000)
	coord._return_equipment_to_warehouse(EquipmentModel.new("LIGHT_ARMOR", 1, 100, 4))

	var lyra: HeroModel = coord.recruit_hero_by_content_id("hero.lyra")
	if lyra == null: return false

	# Forbidden items for Lyra (Phase 8C hero.lyra & starter Archer hero_lyra) MUST REJECT
	for target_id in ["hero.lyra", "hero_lyra"]:
		if coord.equip_hero(target_id, "PRIMARY", "SWORD"): return false
		if coord.equip_hero(target_id, "PRIMARY", "SPEAR"): return false
		if coord.equip_hero(target_id, "SECONDARY", "SHIELD"): return false
		if coord.equip_hero(target_id, "SECONDARY", "SWORD"): return false
		if coord.equip_hero(target_id, "SECONDARY", "SPEAR"): return false
		if coord.equip_hero(target_id, "ARMOR", "HEAVY_ARMOR"): return false
		if coord.equip_hero(target_id, "PRIMARY", "HEAVY_ARMOR"): return false

	# Direct domain HeroModel.equip() MUST also reject Sword & Spear on Lyra
	lyra.equip("PRIMARY", EquipmentModel.new("SWORD", 1, 100, 1))
	lyra.equip("PRIMARY", EquipmentModel.new("SPEAR", 1, 100, 1))
	if lyra.has_equipment("PRIMARY"): return false

	# Allowed items for Lyra: BOW (Primary) and LIGHT_ARMOR (Armor) MUST PASS
	if not coord.equip_hero("hero.lyra", "PRIMARY", "BOW"): return false
	if not coord.equip_hero("hero.lyra", "ARMOR", "LIGHT_ARMOR"): return false
	if not coord.equip_hero("hero_lyra", "PRIMARY", "BOW"): return false
	if not coord.equip_hero("hero_lyra", "ARMOR", "LIGHT_ARMOR"): return false

	return lyra.get_equipment("PRIMARY").role_type == "BOW" \
		and lyra.get_equipment("ARMOR").role_type == "LIGHT_ARMOR" \
		and not lyra.has_equipment("SECONDARY")


func _test_c20_riven_archer_equipment_allowed_and_forbidden_authoritative() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8c_fix_riven_eq")
	coord.set_treasury_gold(1000)
	coord._return_equipment_to_warehouse(EquipmentModel.new("LIGHT_ARMOR", 1, 100, 2))

	var riven: HeroModel = coord.recruit_hero_by_content_id("hero.riven")
	if riven == null: return false

	# Riven forbidden: Sword, Spear, Shield, Heavy Armor
	if coord.equip_hero("hero.riven", "PRIMARY", "SWORD"): return false
	if coord.equip_hero("hero.riven", "PRIMARY", "SPEAR"): return false
	if coord.equip_hero("hero.riven", "SECONDARY", "SHIELD"): return false
	if coord.equip_hero("hero.riven", "ARMOR", "HEAVY_ARMOR"): return false

	# Riven allowed: Bow & Light Armor
	if not coord.equip_hero("hero.riven", "PRIMARY", "BOW"): return false
	if not coord.equip_hero("hero.riven", "ARMOR", "LIGHT_ARMOR"): return false

	return riven.get_equipment("PRIMARY").role_type == "BOW" \
		and riven.get_equipment("ARMOR").role_type == "LIGHT_ARMOR" \
		and not riven.has_equipment("SECONDARY")


func _test_c21_invalid_equip_preserves_warehouse_stock_and_hero_equipment() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8c_fix_nomut")
	coord.set_treasury_gold(1000)
	coord._return_equipment_to_warehouse(EquipmentModel.new("LIGHT_ARMOR", 1, 100, 2))

	var lyra: HeroModel = coord.recruit_hero_by_content_id("hero.lyra")
	if lyra == null: return false
	if not coord.equip_hero("hero.lyra", "PRIMARY", "BOW"): return false
	if not coord.equip_hero("hero.lyra", "ARMOR", "LIGHT_ARMOR"): return false

	var stocks_before := {
		"SWORD": coord.get_warehouse_stock("SWORD"),
		"SPEAR": coord.get_warehouse_stock("SPEAR"),
		"SHIELD": coord.get_warehouse_stock("SHIELD"),
		"BOW": coord.get_warehouse_stock("BOW"),
		"HEAVY_ARMOR": coord.get_warehouse_stock("HEAVY_ARMOR"),
		"LIGHT_ARMOR": coord.get_warehouse_stock("LIGHT_ARMOR")
	}

	# Attempt invalid equips & invalid swaps against already-equipped Lyra
	if coord.equip_hero("hero.lyra", "PRIMARY", "SWORD"): return false
	if coord.equip_hero("hero.lyra", "PRIMARY", "SPEAR"): return false
	if coord.swap_hero_equipment("hero.lyra", "PRIMARY", "SWORD"): return false
	if coord.swap_hero_equipment("hero.lyra", "PRIMARY", "SPEAR"): return false
	if coord.equip_hero("hero.lyra", "SECONDARY", "SHIELD"): return false
	if coord.equip_hero("hero.lyra", "ARMOR", "HEAVY_ARMOR"): return false
	if coord.swap_hero_equipment("hero.lyra", "ARMOR", "HEAVY_ARMOR"): return false

	# Verify EVERY warehouse stock count is 100% unchanged
	for eq_type in stocks_before:
		if coord.get_warehouse_stock(eq_type) != int(stocks_before[eq_type]):
			return false

	# Verify Lyra's equipped gear is 100% unchanged
	return lyra.get_equipment("PRIMARY").role_type == "BOW" \
		and lyra.get_equipment("ARMOR").role_type == "LIGHT_ARMOR" \
		and not lyra.has_equipment("SECONDARY")


func _test_c22_knight_aldric_and_kael_equipment_restrictions_valid() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8c_fix_knight_eq")
	coord.set_treasury_gold(2000)
	coord._return_equipment_to_warehouse(EquipmentModel.new("LIGHT_ARMOR", 1, 100, 2))
	coord._return_equipment_to_warehouse(EquipmentModel.new("STAFF", 1, 100, 2))
	coord._return_equipment_to_warehouse(EquipmentModel.new("ROBE", 1, 100, 2))

	var aldric: HeroModel = coord.recruit_hero_by_content_id("hero.aldric")
	var kael: HeroModel = coord.recruit_hero_by_content_id("hero.kael")
	if aldric == null or kael == null: return false

	# Aldric: Sword + Shield + Heavy Armor allowed; Bow/Spear/Staff/Light Armor/Robe rejected
	if not coord.equip_hero("hero.aldric", "PRIMARY", "SWORD"): return false
	if not coord.equip_hero("hero.aldric", "SECONDARY", "SHIELD"): return false
	if not coord.equip_hero("hero.aldric", "ARMOR", "HEAVY_ARMOR"): return false
	if coord.equip_hero("hero.aldric", "PRIMARY", "BOW"): return false
	if coord.equip_hero("hero.aldric", "PRIMARY", "SPEAR"): return false
	if coord.equip_hero("hero.aldric", "PRIMARY", "STAFF"): return false
	if coord.equip_hero("hero.aldric", "ARMOR", "LIGHT_ARMOR"): return false
	if coord.equip_hero("hero.aldric", "ARMOR", "ROBE"): return false

	# Kael: Sword + optional Shield + Heavy Armor allowed; Spear/Bow rejected
	if not coord.equip_hero("hero.kael", "PRIMARY", "SWORD"): return false
	if not coord.equip_hero("hero.kael", "ARMOR", "HEAVY_ARMOR"): return false
	if not coord.equip_hero("hero.kael", "SECONDARY", "SHIELD"): return false
	if not coord.unequip_hero("hero.kael", "SECONDARY"): return false
	if coord.equip_hero("hero.kael", "PRIMARY", "SPEAR"): return false
	if coord.equip_hero("hero.kael", "PRIMARY", "BOW"): return false

	return aldric.get_equipment("PRIMARY").role_type == "SWORD" \
		and aldric.get_equipment("SECONDARY").role_type == "SHIELD" \
		and aldric.get_equipment("ARMOR").role_type == "HEAVY_ARMOR" \
		and kael.get_equipment("PRIMARY").role_type == "SWORD" \
		and not kael.has_equipment("SECONDARY") \
		and kael.get_equipment("ARMOR").role_type == "HEAVY_ARMOR"


func _test_c23_mage_elyndra_equipment_restrictions_valid() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8c_fix_mage_eq")
	coord.set_treasury_gold(1000)
	coord._return_equipment_to_warehouse(EquipmentModel.new("STAFF", 1, 100, 2))
	coord._return_equipment_to_warehouse(EquipmentModel.new("WAND", 1, 100, 2))
	coord._return_equipment_to_warehouse(EquipmentModel.new("ROBE", 1, 100, 2))
	coord._return_equipment_to_warehouse(EquipmentModel.new("LIGHT_ARMOR", 1, 100, 2))

	var elyndra: HeroModel = coord.recruit_hero_by_content_id("hero.elyndra")
	if elyndra == null: return false

	# Forbidden for Mage
	if coord.equip_hero("hero.elyndra", "PRIMARY", "SWORD"): return false
	if coord.equip_hero("hero.elyndra", "PRIMARY", "SPEAR"): return false
	if coord.equip_hero("hero.elyndra", "PRIMARY", "BOW"): return false
	if coord.equip_hero("hero.elyndra", "SECONDARY", "SHIELD"): return false
	if coord.equip_hero("hero.elyndra", "ARMOR", "HEAVY_ARMOR"): return false
	if coord.equip_hero("hero.elyndra", "ARMOR", "LIGHT_ARMOR"): return false

	# Allowed for Mage: STAFF / WAND (Primary) + ROBE (Armor)
	if not coord.equip_hero("hero.elyndra", "PRIMARY", "STAFF"): return false
	if not coord.swap_hero_equipment("hero.elyndra", "PRIMARY", "WAND"): return false
	if not coord.equip_hero("hero.elyndra", "ARMOR", "ROBE"): return false

	return elyndra.get_equipment("PRIMARY").role_type == "WAND" \
		and elyndra.get_equipment("ARMOR").role_type == "ROBE" \
		and not elyndra.has_equipment("SECONDARY") \
		and coord.get_warehouse_stock("STAFF") == 2 \
		and coord.get_warehouse_stock("WAND") == 1


func _test_c24_priest_seraphine_equipment_restrictions_valid() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8c_fix_priest_eq")
	coord.set_treasury_gold(1000)
	coord._return_equipment_to_warehouse(EquipmentModel.new("STAFF", 1, 100, 2))
	coord._return_equipment_to_warehouse(EquipmentModel.new("HOLY_EQUIPMENT", 1, 100, 2))
	coord._return_equipment_to_warehouse(EquipmentModel.new("ROBE", 1, 100, 2))
	coord._return_equipment_to_warehouse(EquipmentModel.new("WAND", 1, 100, 2))
	coord._return_equipment_to_warehouse(EquipmentModel.new("LIGHT_ARMOR", 1, 100, 2))

	var seraphine: HeroModel = coord.recruit_hero_by_content_id("hero.seraphine")
	if seraphine == null: return false

	# Forbidden for Priest
	if coord.equip_hero("hero.seraphine", "PRIMARY", "SWORD"): return false
	if coord.equip_hero("hero.seraphine", "PRIMARY", "SPEAR"): return false
	if coord.equip_hero("hero.seraphine", "PRIMARY", "BOW"): return false
	if coord.equip_hero("hero.seraphine", "PRIMARY", "WAND"): return false
	if coord.equip_hero("hero.seraphine", "SECONDARY", "SHIELD"): return false
	if coord.equip_hero("hero.seraphine", "ARMOR", "HEAVY_ARMOR"): return false
	if coord.equip_hero("hero.seraphine", "ARMOR", "LIGHT_ARMOR"): return false

	# Allowed for Priest: STAFF (Primary), HOLY_EQUIPMENT (Secondary), ROBE (Armor)
	if not coord.equip_hero("hero.seraphine", "PRIMARY", "STAFF"): return false
	if not coord.equip_hero("hero.seraphine", "SECONDARY", "HOLY_EQUIPMENT"): return false
	if not coord.equip_hero("hero.seraphine", "ARMOR", "ROBE"): return false

	return seraphine.get_equipment("PRIMARY").role_type == "STAFF" \
		and seraphine.get_equipment("SECONDARY").role_type == "HOLY_EQUIPMENT" \
		and seraphine.get_equipment("ARMOR").role_type == "ROBE"


func _test_c25_soldier_equipment_deployment_unchanged_shared_warehouse() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8c_fix_soldier_reg")
	coord.set_treasury_gold(1500)

	var aldric: HeroModel = coord.recruit_hero_by_content_id("hero.aldric")
	var lyra: HeroModel = coord.recruit_hero_by_content_id("hero.lyra")
	if aldric == null or lyra == null: return false

	# Heroes equip from shared warehouse
	if not coord.equip_hero("hero.aldric", "PRIMARY", "SWORD"): return false
	if not coord.equip_hero("hero.lyra", "PRIMARY", "BOW"): return false

	# Soldiers still use existing deployment composition (SWORD, SPEAR, BOW, SHIELD, HEAVY_ARMOR)
	if not coord.create_deployment(2, "SPEAR", "NONE", "NONE"): return false
	if not coord.create_deployment(2, "SWORD", "SHIELD", "HEAVY_ARMOR"): return false
	if not coord.create_deployment(2, "BOW", "NONE", "NONE"): return false

	# Conservation invariant holds across shared warehouse + hero + soldier reservations
	return coord.get_warehouse_stock("SWORD") == 7 \
		and coord.get_warehouse_stock("SPEAR") == 8 \
		and coord.get_warehouse_stock("BOW") == 7 \
		and coord.get_total_owned_stock("SWORD") == 10 \
		and coord.get_total_owned_stock("SPEAR") == 10 \
		and coord.get_total_owned_stock("BOW") == 10


func _test_c26_ui_equipment_controls_respect_archer_restrictions() -> bool:
	var coord := GameCoordinator.new()
	var ctrl := GameController.new()
	var view := PrototypeDebugView.new()
	root.add_child(ctrl)
	root.add_child(view)
	coord.start_new_session("test_8c_fix_ui_eq")
	ctrl.setup(coord)
	view.setup(coord, ctrl)
	coord.set_treasury_gold(1000)

	var lyra: HeroModel = coord.recruit_hero_by_content_id("hero.lyra")
	if lyra == null:
		view.free()
		ctrl.free()
		return false

	view._selected_hero_id = "hero.lyra"
	view._render_hero_detail_panel(coord.get_current_state())

	var has_bow: bool = _find_ui_text(view._hero_detail_container, "+BOW") != null
	var has_light_armor: bool = _find_ui_text(view._hero_detail_container, "+LIGHT_ARMOR") != null
	var no_sword: bool = _find_ui_text(view._hero_detail_container, "+SWORD") == null
	var no_spear: bool = _find_ui_text(view._hero_detail_container, "+SPEAR") == null
	var no_shield: bool = _find_ui_text(view._hero_detail_container, "+SHIELD") == null
	var no_heavy: bool = _find_ui_text(view._hero_detail_container, "+HEAVY_ARMOR") == null

	view.free()
	ctrl.free()
	return has_bow and has_light_armor and no_sword and no_spear and no_shield and no_heavy


func _test_c27_phase8d_wave1_unchanged_and_no_legacy_enemy_ids() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8c_fix_8d_w1", 101)
	coord.inspect_wave()
	var wc = coord.get_phase8d_wave_content()
	if wc == null or wc.wave_number != 1 or int(wc.threat_budget) != 200:
		return false
	if not coord.start_battle(true):
		return false
	var legacy_tokens := ["GOBLIN_SWARM", "MINION", "RAIDER", "BRUTE", "FLYER", "SIEGE"]
	var groups: Array = coord.get_battle_enemy_groups()
	if groups.is_empty():
		return false
	for g in groups:
		var eg: EnemyGroup = g as EnemyGroup
		if eg == null or not eg.content_id.begins_with("enemy."):
			return false
		for tok in legacy_tokens:
			if tok in eg.content_id or tok in eg.enemy_type:
				return false
	return true


func _test_c28_phase8d_wave10_skeleton_and_delayed_dullahan_unchanged() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8c_fix_8d_w10", 101)
	coord._current_wave_num = 10
	coord.inspect_wave()
	var wc = coord.get_phase8d_wave_content()
	if wc == null or wc.wave_number != 10 or int(wc.threat_budget) != 400:
		return false
	if wc.family_id != "skeleton" or wc.boss_count != 1 or wc.boss_ref != "boss.dullahan":
		return false
	if not coord.start_battle(true):
		return false
	# Verify skeleton family and Boss Dullahan PENDING (delayed until <= 50% remaining threat)
	var tel_start: Dictionary = coord.get_wave_debug_telemetry()
	if str(tel_start.get("family", "")) != "skeleton":
		return false
	if str(tel_start.get("boss_status", "")) != "PENDING":
		return false
	# Defeat all regular skeletons -> triggers delayed Dullahan spawn!
	for g in coord.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		if eg != null and not eg.is_boss:
			while not eg.is_defeated():
				eg.apply_damage(eg.base_hp_per_unit)
	coord.step_simulation()
	var boss_found: bool = false
	for g in coord.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		if eg != null and eg.is_boss and eg.content_id == "boss.dullahan":
			boss_found = true
			break
	return boss_found
