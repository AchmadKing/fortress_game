extends SceneTree

## Test Suite: Phase 8A — Content Data Foundation
## Verifies pure-domain data schemas, stable ContentIds, ContentRegistry,
## duplicate/reference/numeric validation, serialization/snapshot safety,
## and architectural isolation without introducing final 8B/8C/8D content.

const ContentId = preload("res://scripts/domain/content/content_id.gd")
const EnemyContentData = preload("res://scripts/domain/content/enemy_content_data.gd")
const BossContentData = preload("res://scripts/domain/content/boss_content_data.gd")
const HeroContentData = preload("res://scripts/domain/content/hero_content_data.gd")
const WaveContentData = preload("res://scripts/domain/content/wave_content_data.gd")
const ProgressionStageData = preload("res://scripts/domain/content/progression_stage_data.gd")
const ContentRegistry = preload("res://scripts/domain/content/content_registry.gd")
const HeroModel = preload("res://scripts/domain/model/hero_model.gd")
const HeroRole = preload("res://scripts/domain/model/hero_role.gd")
const GameStateSnapshot = preload("res://scripts/domain/state/game_state_snapshot.gd")
const SaveSnapshotDto = preload("res://scripts/infrastructure/persistence/save_snapshot_dto.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("================================================================")
	print("RUNNING PHASE 8A — CONTENT DATA FOUNDATION TESTS")
	print("================================================================")

	# GROUP A: CONTENT IDs
	_run_test("test_a1_valid_content_ids_across_all_5_namespaces", _test_a1_valid_content_ids_across_all_5_namespaces)
	_run_test("test_a2_invalid_empty_and_malformed_content_ids_rejected", _test_a2_invalid_empty_and_malformed_content_ids_rejected)
	_run_test("test_a3_content_id_stable_when_display_name_changes", _test_a3_content_id_stable_when_display_name_changes)

	# GROUP B: ENEMY SCHEMA
	_run_test("test_b1_valid_enemy_schema_clone_and_roundtrip", _test_b1_valid_enemy_schema_clone_and_roundtrip)
	_run_test("test_b2_enemy_schema_rejects_invalid_stats_and_fields", _test_b2_enemy_schema_rejects_invalid_stats_and_fields)
	_run_test("test_b3_baseline_enemy_compatibility_fixtures_valid", _test_b3_baseline_enemy_compatibility_fixtures_valid)

	# GROUP C: BOSS SCHEMA
	_run_test("test_c1_valid_boss_schema_clone_and_roundtrip", _test_c1_valid_boss_schema_clone_and_roundtrip)
	_run_test("test_c2_boss_schema_rejects_invalid_data", _test_c2_boss_schema_rejects_invalid_data)

	# GROUP D: HERO SCHEMA (PHASE 4 ALIGNED)
	_run_test("test_d1_valid_hero_schema_and_hero_model_conversion", _test_d1_valid_hero_schema_and_hero_model_conversion)
	_run_test("test_d2_hero_schema_rejects_invalid_skills_role_and_stars", _test_d2_hero_schema_rejects_invalid_skills_role_and_stars)

	# GROUP E: WAVE SCHEMA
	_run_test("test_e1_valid_wave_and_boss_wave_multiple_of_10_helper", _test_e1_valid_wave_and_boss_wave_multiple_of_10_helper)
	_run_test("test_e2_wave_schema_rejects_invalid_numbers_refs_and_negatives", _test_e2_wave_schema_rejects_invalid_numbers_refs_and_negatives)

	# GROUP F: HIDDEN STAGE / PROGRESSION SCHEMA
	_run_test("test_f1_valid_hidden_progression_stage_and_range_queries", _test_f1_valid_hidden_progression_stage_and_range_queries)
	_run_test("test_f2_progression_stage_rejects_player_visible_or_invalid_ranges", _test_f2_progression_stage_rejects_player_visible_or_invalid_ranges)

	# GROUP G: CONTENT REGISTRY, CROSS-REFERENCES & SERIALIZATION
	_run_test("test_g1_registry_register_lookup_and_clone_immutability", _test_g1_registry_register_lookup_and_clone_immutability)
	_run_test("test_g2_registry_rejects_duplicate_ids_and_wave_numbers", _test_g2_registry_rejects_duplicate_ids_and_wave_numbers)
	_run_test("test_g3_registry_detects_missing_wave_enemy_and_boss_references", _test_g3_registry_detects_missing_wave_enemy_and_boss_references)
	_run_test("test_g4_registry_detects_invalid_stage_references_and_overlaps", _test_g4_registry_detects_invalid_stage_references_and_overlaps)
	_run_test("test_g5_registry_optional_boss_wave_multiple_of_10_validation", _test_g5_registry_optional_boss_wave_multiple_of_10_validation)
	_run_test("test_g6_registry_deterministic_serialization_and_snapshot_dto_safety", _test_g6_registry_deterministic_serialization_and_snapshot_dto_safety)
	_run_test("test_g7_all_phase8a_classes_strictly_isolated_from_node", _test_g7_all_phase8a_classes_strictly_isolated_from_node)

	print("================================================================")
	print("PHASE 8A TESTS SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [_passed, _failed, _passed + _failed])
	print("================================================================")
	quit(0 if _failed == 0 else 1)


func _run_test(test_name: String, test_fn: Callable) -> void:
	var ok: bool = bool(test_fn.call())
	if ok:
		_passed += 1
		print("[PASS] %s" % test_name)
	else:
		_failed += 1
		print("[FAIL] %s" % test_name)


# ==============================================================================
# MINIMAL TEST FIXTURE BUILDERS (SCHEMA FIXTURES ONLY — NOT FINAL 8B/8C/8D CONTENT)
# ==============================================================================

func _make_sample_enemy(p_id: String = "enemy.sample_unit", p_name: String = "Sample Enemy") -> EnemyContentData:
	return EnemyContentData.new(
		p_id,
		p_name,
		"TEST_CATEGORY",
		{"hp": 30, "atk": 6, "def": 2},
		{"move_speed_ticks": 1, "lane_behavior": "PERSISTENT_LANE", "approach_distance": 2, "can_bypass_frontline": false},
		{"target_priority": "PLAYER_UNIT_THEN_WALL", "attack_pattern": "MELEE_STANDARD", "range_type": "MELEE", "structure_damage_multiplier": 1.0},
		["TEST_TRAIT"],
		4,
		{"monster_core_per_unit": 1, "monster_material_weight": 0.5, "gold_bonus": 0},
		"",
		{"is_fixture": true}
	)


func _make_sample_boss(p_id: String = "boss.sample_01", p_name: String = "Sample Boss") -> BossContentData:
	return BossContentData.new(
		p_id,
		p_name,
		{"hp": 500, "atk": 40, "def": 15},
		{"move_speed_ticks": 3, "lane_behavior": "PERSISTENT_LANE", "approach_distance": 2},
		{"target_priority": "PLAYER_UNIT_THEN_WALL", "attack_pattern": "BOSS_HEAVY", "range_type": "MELEE", "structure_damage_multiplier": 1.5},
		["BOSS_UNIT"],
		100,
		{"monster_core_per_unit": 1, "monster_material_weight": 1.0, "gold_bonus": 50},
		["mechanic.sample_cleave"],
		{"is_fixture": true}
	)


func _make_sample_hero(p_id: String = "hero.sample_01", p_name: String = "Sample Knight") -> HeroContentData:
	return HeroContentData.new(
		p_id,
		p_name,
		HeroRole.KNIGHT,
		{"hp": 250, "atk": 35, "def": 20},
		1,
		3,
		["knight_offense", "knight_defense"],
		{},
		{"cost_gold": 500, "initial_lifecycle_state": "RECRUITABLE", "is_starter": false, "pool_tags": ["SAMPLE"]},
		{"is_fixture": true}
	)


func _make_sample_wave(p_id: String = "wave.sample_001", p_num: int = 1, p_enemy_id: String = "enemy.sample_unit", p_boss_id: String = "", p_boss_cnt: int = 0) -> WaveContentData:
	return WaveContentData.new(
		p_id,
		p_num,
		{"days_until_arrival": 3, "arrival_day": 0, "approach_distance": 2},
		[{"enemy_id": p_enemy_id, "count": 5, "lane_hint": "CENTER"}],
		p_boss_id,
		p_boss_cnt,
		25,
		["SAMPLE_WAVE"],
		{"gold_multiplier": 1.0, "bonus_gold": 0, "bonus_basic_material": 0, "bonus_rare_material": 0},
		{"difficulty_label": "LOW", "notes": "Fixture wave"},
		{"is_fixture": true}
	)


# ==============================================================================
# GROUP A: CONTENT IDs
# ==============================================================================

func _test_a1_valid_content_ids_across_all_5_namespaces() -> bool:
	var cases := [
		["enemy.goblin", ContentId.NAMESPACE_ENEMY, "goblin"],
		["boss.boss_01", ContentId.NAMESPACE_BOSS, "boss_01"],
		["hero.hero_01", ContentId.NAMESPACE_HERO, "hero_01"],
		["wave.wave_001", ContentId.NAMESPACE_WAVE, "wave_001"],
		["progression.stage_01", ContentId.NAMESPACE_PROGRESSION, "stage_01"]
	]
	for c in cases:
		var cid: String = str(c[0])
		var ns: String = str(c[1])
		var slug: String = str(c[2])
		if not ContentId.is_valid(cid, ns):
			return false
		if ContentId.get_namespace(cid) != ns or ContentId.get_slug(cid) != slug:
			return false
		if ContentId.make(ns, slug) != cid:
			return false
	return true


func _test_a2_invalid_empty_and_malformed_content_ids_rejected() -> bool:
	var bad_ids := [
		"",
		"   ",
		"enemy.",
		".goblin",
		"goblin",
		"enemy.goblin.extra",
		"tower.archer_tower",       # Tower not a valid namespace
		"enemy.Goblin",             # Uppercase rejected
		"enemy.goblin scout",       # Space rejected
		"enemy.goblin-1",           # Hyphen rejected
		"enemy.1goblin",            # Leading digit rejected
		"enemy._goblin",            # Leading underscore rejected
		"enemy.goblin_",            # Trailing underscore rejected
		"enemy.goblin__1",          # Double underscore rejected
		" enemy.goblin"             # Leading whitespace rejected
	]
	for bid in bad_ids:
		if ContentId.is_valid(str(bid)):
			return false
	# Namespace mismatch must fail
	if ContentId.is_valid("enemy.goblin", ContentId.NAMESPACE_BOSS):
		return false
	return true


func _test_a3_content_id_stable_when_display_name_changes() -> bool:
	var reg := ContentRegistry.new()
	var e := _make_sample_enemy("enemy.stable_01", "Original Name")
	reg.register_enemy(e)
	var fetched: EnemyContentData = reg.get_enemy("enemy.stable_01")
	fetched.display_name = "Renamed Display Title"
	return fetched.id == "enemy.stable_01" and fetched.validate_invariants() and reg.get_enemy("enemy.stable_01").display_name == "Original Name"


# ==============================================================================
# GROUP B: ENEMY SCHEMA
# ==============================================================================

func _test_b1_valid_enemy_schema_clone_and_roundtrip() -> bool:
	var e := _make_sample_enemy()
	if not e.validate_invariants():
		return false
	var c: EnemyContentData = e.clone()
	c.base_stats["hp"] = 999
	c.traits.append("MUTATED")
	if int(e.base_stats["hp"]) != 30 or e.traits.size() != 1:
		return false
	var d: Dictionary = e.to_dictionary()
	var restored: EnemyContentData = EnemyContentData.from_dictionary(d)
	return restored.validate_invariants() and restored.to_dictionary() == d


func _test_b2_enemy_schema_rejects_invalid_stats_and_fields() -> bool:
	# Zero / negative HP
	var bad_hp := _make_sample_enemy()
	bad_hp.base_stats["hp"] = 0
	var bad_hp_neg := _make_sample_enemy()
	bad_hp_neg.base_stats["hp"] = -10
	# Negative ATK / DEF / threat_cost
	var bad_atk := _make_sample_enemy()
	bad_atk.base_stats["atk"] = -1
	var bad_def := _make_sample_enemy()
	bad_def.base_stats["def"] = -5
	var bad_threat := _make_sample_enemy()
	bad_threat.threat_cost = 0
	var bad_threat_neg := _make_sample_enemy()
	bad_threat_neg.threat_cost = -3
	# Invalid speed / reward / legacy ref / duplicate trait / wrong namespace
	var bad_speed := _make_sample_enemy()
	bad_speed.movement_profile["move_speed_ticks"] = 0
	var bad_reward := _make_sample_enemy()
	bad_reward.reward_profile["monster_core_per_unit"] = -1
	var bad_legacy := _make_sample_enemy()
	bad_legacy.legacy_archetype_ref = "NON_EXISTENT_ARCHETYPE"
	var bad_traits := _make_sample_enemy()
	bad_traits.traits = ["DUP", "DUP"]
	var bad_ns := _make_sample_enemy("boss.wrong_ns")

	return (not bad_hp.validate_invariants()) and (not bad_hp_neg.validate_invariants()) \
		and (not bad_atk.validate_invariants()) and (not bad_def.validate_invariants()) \
		and (not bad_threat.validate_invariants()) and (not bad_threat_neg.validate_invariants()) \
		and (not bad_speed.validate_invariants()) and (not bad_reward.validate_invariants()) \
		and (not bad_legacy.validate_invariants()) and (not bad_traits.validate_invariants()) \
		and (not bad_ns.validate_invariants())


func _test_b3_baseline_enemy_compatibility_fixtures_valid() -> bool:
	var fixtures: Array = ContentRegistry.build_baseline_enemy_compatibility_fixtures()
	if fixtures.size() != 6:
		return false
	var reg := ContentRegistry.new()
	for f in fixtures:
		if not (f is EnemyContentData):
			return false
		var res: Dictionary = reg.register_enemy(f as EnemyContentData)
		if not bool(res["success"]):
			return false
	return reg.get_all_enemy_ids().size() == 6 and bool(reg.validate_all()["valid"])


# ==============================================================================
# GROUP C: BOSS SCHEMA
# ==============================================================================

func _test_c1_valid_boss_schema_clone_and_roundtrip() -> bool:
	var b := _make_sample_boss()
	if not b.validate_invariants():
		return false
	var c: BossContentData = b.clone()
	c.special_mechanics_reference.append("mutated")
	if b.special_mechanics_reference.size() != 1:
		return false
	var d: Dictionary = b.to_dictionary()
	var restored: BossContentData = BossContentData.from_dictionary(d)
	return restored.validate_invariants() and restored.to_dictionary() == d


func _test_c2_boss_schema_rejects_invalid_data() -> bool:
	var bad_ns := _make_sample_boss("enemy.not_a_boss")
	var bad_hp := _make_sample_boss()
	bad_hp.base_stats["hp"] = -100
	var bad_threat := _make_sample_boss()
	bad_threat.threat_cost = -5
	var bad_name := _make_sample_boss("boss.sample_02", "")
	var bad_mech := _make_sample_boss()
	bad_mech.special_mechanics_reference = ["dup_mech", "dup_mech"]

	return (not bad_ns.validate_invariants()) and (not bad_hp.validate_invariants()) \
		and (not bad_threat.validate_invariants()) and (not bad_name.validate_invariants()) \
		and (not bad_mech.validate_invariants())


# ==============================================================================
# GROUP D: HERO SCHEMA (PHASE 4 ALIGNED)
# ==============================================================================

func _test_d1_valid_hero_schema_and_hero_model_conversion() -> bool:
	var h := _make_sample_hero()
	if not h.validate_invariants():
		return false
	var d: Dictionary = h.to_dictionary()
	var restored: HeroContentData = HeroContentData.from_dictionary(d)
	if not restored.validate_invariants() or restored.to_dictionary() != d:
		return false
	var model: HeroModel = restored.to_hero_model()
	return model != null and model.validate_invariants() \
		and model.hero_id == "hero.sample_01" and model.role == HeroRole.KNIGHT \
		and model.current_star == 1 and model.potential_star == 3


func _test_d2_hero_schema_rejects_invalid_skills_role_and_stars() -> bool:
	var bad_skill := _make_sample_hero()
	bad_skill.skill_ids = ["nonexistent_skill_id"]
	var wrong_role_skill := _make_sample_hero()
	wrong_role_skill.skill_ids = ["mage_offense"] # KNIGHT cannot own MAGE skill
	var bad_role := _make_sample_hero()
	bad_role.role = "PALADIN"
	var bad_star_neg := _make_sample_hero()
	bad_star_neg.starting_star = -1
	var bad_star_order := _make_sample_hero()
	bad_star_order.starting_star = 4
	bad_star_order.potential_star = 2
	var bad_cost := _make_sample_hero()
	bad_cost.recruitment_metadata["cost_gold"] = -100
	var bad_dead := _make_sample_hero()
	bad_dead.recruitment_metadata["initial_lifecycle_state"] = "PERMADEATH"

	return (not bad_skill.validate_invariants()) and (not wrong_role_skill.validate_invariants()) \
		and (not bad_role.validate_invariants()) and (not bad_star_neg.validate_invariants()) \
		and (not bad_star_order.validate_invariants()) and (not bad_cost.validate_invariants()) \
		and (not bad_dead.validate_invariants()) and (bad_skill.to_hero_model() == null)


# ==============================================================================
# GROUP E: WAVE SCHEMA
# ==============================================================================

func _test_e1_valid_wave_and_boss_wave_multiple_of_10_helper() -> bool:
	var w1 := _make_sample_wave("wave.sample_001", 1)
	var w10 := _make_sample_wave("wave.sample_010", 10, "enemy.sample_unit", "boss.sample_01", 1)
	if not w1.validate_invariants() or not w10.validate_invariants():
		return false
	if w1.get_total_enemy_units() != 5 or w10.get_total_enemy_units() != 6:
		return false
	if not w10.has_boss() or w1.has_boss():
		return false
	# Verify Boss Wave multiple-of-10 constraint helper
	for wn in [10, 20, 30, 50, 100]:
		if not WaveContentData.is_boss_wave_number(wn):
			return false
	for wn in [0, 1, 5, 9, 11, 15, 99]:
		if WaveContentData.is_boss_wave_number(wn):
			return false
	var d: Dictionary = w10.to_dictionary()
	return WaveContentData.from_dictionary(d).to_dictionary() == d


func _test_e2_wave_schema_rejects_invalid_numbers_refs_and_negatives() -> bool:
	var bad_num := _make_sample_wave("wave.sample_000", 0)
	var bad_neg := _make_sample_wave("wave.sample_neg", -5)
	var bad_enemy_fmt := _make_sample_wave("wave.sample_002", 2, "invalid_enemy_id")
	var bad_boss_fmt := _make_sample_wave("wave.sample_003", 3, "enemy.sample_unit", "enemy.wrong_boss_ns", 1)
	var bad_boss_cnt0 := _make_sample_wave("wave.sample_004", 4, "enemy.sample_unit", "boss.sample_01", 0)
	var bad_cnt_noboss := _make_sample_wave("wave.sample_005", 5, "enemy.sample_unit", "", 2)
	var bad_empty := WaveContentData.new("wave.sample_006", 6, {}, [], "", 0, 10)
	var bad_threat := _make_sample_wave("wave.sample_007", 7)
	bad_threat.threat_budget = -10
	var bad_lane := _make_sample_wave("wave.sample_008", 8)
	bad_lane.enemy_composition[0]["lane_hint"] = "DIAGONAL"

	return (not bad_num.validate_invariants()) and (not bad_neg.validate_invariants()) \
		and (not bad_enemy_fmt.validate_invariants()) and (not bad_boss_fmt.validate_invariants()) \
		and (not bad_boss_cnt0.validate_invariants()) and (not bad_cnt_noboss.validate_invariants()) \
		and (not bad_empty.validate_invariants()) and (not bad_threat.validate_invariants()) \
		and (not bad_lane.validate_invariants())


# ==============================================================================
# GROUP F: HIDDEN STAGE / PROGRESSION SCHEMA
# ==============================================================================

func _test_f1_valid_hidden_progression_stage_and_range_queries() -> bool:
	var st := ProgressionStageData.new(
		"progression.sample_stage_01",
		1,
		10,
		{
			"enemy_ids": ["enemy.sample_unit"],
			"boss_ids": ["boss.sample_01"],
			"wave_ids": ["wave.sample_001", "wave.sample_010"]
		},
		{"internal_tag": "EARLY_FIXTURE"},
		true
	)
	if not st.validate_invariants():
		return false
	if not st.is_hidden_from_player:
		return false
	if not st.contains_wave(1) or not st.contains_wave(10) or st.contains_wave(11):
		return false
	var st2 := ProgressionStageData.new("progression.sample_stage_02", 11, 20, {}, {}, true)
	if st.overlaps_with(st2):
		return false
	var d: Dictionary = st.to_dictionary()
	return ProgressionStageData.from_dictionary(d).to_dictionary() == d


func _test_f2_progression_stage_rejects_player_visible_or_invalid_ranges() -> bool:
	# Stage exposed to player MUST be rejected!
	var visible_stage := ProgressionStageData.new("progression.exposed_01", 1, 10, {}, {}, false)
	var bad_range := ProgressionStageData.new("progression.bad_range", 10, 5, {}, {}, true)
	var bad_start := ProgressionStageData.new("progression.bad_start", 0, 5, {}, {}, true)
	var bad_pool := ProgressionStageData.new("progression.bad_pool", 1, 5, {"enemy_ids": ["boss.wrong"]}, {}, true)
	var dup_pool := ProgressionStageData.new("progression.dup_pool", 1, 5, {"enemy_ids": ["enemy.a", "enemy.a"]}, {}, true)

	return (not visible_stage.validate_invariants()) and (not bad_range.validate_invariants()) \
		and (not bad_start.validate_invariants()) and (not bad_pool.validate_invariants()) \
		and (not dup_pool.validate_invariants())


# ==============================================================================
# GROUP G: CONTENT REGISTRY, CROSS-REFERENCES & SERIALIZATION
# ==============================================================================

func _test_g1_registry_register_lookup_and_clone_immutability() -> bool:
	var reg := ContentRegistry.new()
	var e := _make_sample_enemy("enemy.alpha", "Alpha")
	var b := _make_sample_boss("boss.omega", "Omega")
	var h := _make_sample_hero("hero.vanguard", "Vanguard")
	var w := _make_sample_wave("wave.w_001", 1, "enemy.alpha")
	var st := ProgressionStageData.new("progression.st_01", 1, 10, {"enemy_ids": ["enemy.alpha"], "boss_ids": ["boss.omega"], "wave_ids": ["wave.w_001"]}, {}, true)

	if not bool(reg.register_enemy(e)["success"]): return false
	if not bool(reg.register_boss(b)["success"]): return false
	if not bool(reg.register_hero(h)["success"]): return false
	if not bool(reg.register_wave(w, true)["success"]): return false
	if not bool(reg.register_progression_stage(st, true)["success"]): return false

	# Mutate inputs after registration -> stored copies unaffected
	e.display_name = "MUTATED_IN"
	if reg.get_enemy("enemy.alpha").display_name != "Alpha":
		return false

	# Mutate returned lookup copy -> stored copies unaffected
	var got_e: EnemyContentData = reg.get_enemy("enemy.alpha")
	got_e.base_stats["hp"] = 99999
	if int(reg.get_enemy("enemy.alpha").base_stats["hp"]) != 30:
		return false

	var check: Dictionary = reg.validate_all(false)
	return bool(check["valid"]) \
		and reg.get_wave_by_number(1).wave_id == "wave.w_001" \
		and reg.get_stage_for_wave(5).stage_id == "progression.st_01"


func _test_g2_registry_rejects_duplicate_ids_and_wave_numbers() -> bool:
	var reg := ContentRegistry.new()
	var e1 := _make_sample_enemy("enemy.dup_test", "First")
	var e2 := _make_sample_enemy("enemy.dup_test", "Second")
	var r1: Dictionary = reg.register_enemy(e1)
	var r2: Dictionary = reg.register_enemy(e2)

	var w1 := _make_sample_wave("wave.w_a", 1, "enemy.dup_test")
	var w2 := _make_sample_wave("wave.w_b", 1, "enemy.dup_test") # Duplicate wave_number 1
	var rw1: Dictionary = reg.register_wave(w1, true)
	var rw2: Dictionary = reg.register_wave(w2, true)

	return bool(r1["success"]) and (not bool(r2["success"])) and r2["reason"] == "DUPLICATE_ID" \
		and reg.get_enemy("enemy.dup_test").display_name == "First" \
		and bool(rw1["success"]) and (not bool(rw2["success"])) and rw2["reason"] == "DUPLICATE_WAVE_NUMBER"


func _test_g3_registry_detects_missing_wave_enemy_and_boss_references() -> bool:
	var reg := ContentRegistry.new()
	reg.register_enemy(_make_sample_enemy("enemy.exists"))

	# Eager validation rejects missing enemy ref
	var bad_enemy_wave := _make_sample_wave("wave.bad_e", 1, "enemy.missing")
	var r_eager_e: Dictionary = reg.register_wave(bad_enemy_wave, true)
	if bool(r_eager_e["success"]) or r_eager_e["reason"] != "INVALID_REFERENCE":
		return false

	# Eager validation rejects missing boss ref
	var bad_boss_wave := _make_sample_wave("wave.bad_b", 10, "enemy.exists", "boss.missing", 1)
	var r_eager_b: Dictionary = reg.register_wave(bad_boss_wave, true)
	if bool(r_eager_b["success"]) or r_eager_b["reason"] != "INVALID_REFERENCE":
		return false

	# Deferred registration still caught by validate_all()
	reg.register_wave(bad_enemy_wave, false)
	reg.register_wave(bad_boss_wave, false)
	var check: Dictionary = reg.validate_all(false)
	var errs_joined: String = " | ".join(check.get("errors", []))
	return (not bool(check["valid"])) \
		and ("MISSING_ENEMY_REF" in errs_joined) \
		and ("MISSING_BOSS_REF" in errs_joined)


func _test_g4_registry_detects_invalid_stage_references_and_overlaps() -> bool:
	var reg := ContentRegistry.new()
	reg.register_enemy(_make_sample_enemy("enemy.e1"))
	reg.register_wave(_make_sample_wave("wave.w_001", 1, "enemy.e1"), true)
	reg.register_wave(_make_sample_wave("wave.w_020", 20, "enemy.e1"), true)

	# Overlapping stage rejected
	var st1 := ProgressionStageData.new("progression.st_1", 1, 10, {"enemy_ids": ["enemy.e1"], "wave_ids": ["wave.w_001"]}, {}, true)
	var st_overlap := ProgressionStageData.new("progression.st_ov", 5, 15, {}, {}, true)
	if not bool(reg.register_progression_stage(st1, true)["success"]):
		return false
	var r_ov: Dictionary = reg.register_progression_stage(st_overlap, true)
	if bool(r_ov["success"]) or r_ov["reason"] != "OVERLAPPING_STAGE_RANGE":
		return false

	# Wave out of stage range rejected
	var st_out := ProgressionStageData.new("progression.st_2", 11, 19, {"wave_ids": ["wave.w_020"]}, {}, true)
	var r_out: Dictionary = reg.register_progression_stage(st_out, true)
	if bool(r_out["success"]) or r_out["reason"] != "INVALID_REFERENCE":
		return false

	# Missing wave ID in stage rejected
	var st_miss := ProgressionStageData.new("progression.st_3", 21, 30, {"wave_ids": ["wave.does_not_exist"]}, {}, true)
	var r_miss: Dictionary = reg.register_progression_stage(st_miss, true)
	return (not bool(r_miss["success"])) and r_miss["reason"] == "INVALID_REFERENCE"


func _test_g5_registry_optional_boss_wave_multiple_of_10_validation() -> bool:
	var reg := ContentRegistry.new()
	reg.register_enemy(_make_sample_enemy("enemy.e1"))
	reg.register_boss(_make_sample_boss("boss.b1"))
	# Wave 10 without boss -> fails when enforce_boss_wave_multiple_of_10 = true
	reg.register_wave(_make_sample_wave("wave.w_010", 10, "enemy.e1", "", 0), true)
	var check_fail: Dictionary = reg.validate_all(true)
	if bool(check_fail["valid"]):
		return false
	# Wave 20 with boss -> valid
	var reg2 := ContentRegistry.new()
	reg2.register_enemy(_make_sample_enemy("enemy.e1"))
	reg2.register_boss(_make_sample_boss("boss.b1"))
	reg2.register_wave(_make_sample_wave("wave.w_020", 20, "enemy.e1", "boss.b1", 1), true)
	return bool(reg2.validate_all(true)["valid"])


func _test_g6_registry_deterministic_serialization_and_snapshot_dto_safety() -> bool:
	# Register same entries in different orders -> to_dictionary() must be bit-identical
	var reg_a := ContentRegistry.new()
	reg_a.register_enemy(_make_sample_enemy("enemy.z_unit", "Z"))
	reg_a.register_enemy(_make_sample_enemy("enemy.a_unit", "A"))
	reg_a.register_boss(_make_sample_boss("boss.b_01", "B1"))
	reg_a.register_hero(_make_sample_hero("hero.h_01", "H1"))
	reg_a.register_wave(_make_sample_wave("wave.w_002", 2, "enemy.z_unit"), false)
	reg_a.register_wave(_make_sample_wave("wave.w_001", 1, "enemy.a_unit"), false)

	var reg_b := ContentRegistry.new()
	reg_b.register_enemy(_make_sample_enemy("enemy.a_unit", "A"))
	reg_b.register_enemy(_make_sample_enemy("enemy.z_unit", "Z"))
	reg_b.register_boss(_make_sample_boss("boss.b_01", "B1"))
	reg_b.register_hero(_make_sample_hero("hero.h_01", "H1"))
	reg_b.register_wave(_make_sample_wave("wave.w_001", 1, "enemy.a_unit"), false)
	reg_b.register_wave(_make_sample_wave("wave.w_002", 2, "enemy.z_unit"), false)

	var dict_a: Dictionary = reg_a.to_dictionary()
	var dict_b: Dictionary = reg_b.to_dictionary()
	if dict_a != dict_b:
		return false

	# Round-trip via ContentRegistry.from_dictionary() and clone()
	var restored: ContentRegistry = ContentRegistry.from_dictionary(dict_a)
	var cloned: ContentRegistry = reg_a.clone()
	if restored.to_dictionary() != dict_a or cloned.to_dictionary() != dict_a:
		return false

	# Snapshot & SaveSnapshotDto serialization safety + mutable reference isolation
	var snap := GameStateSnapshot.new(10, "p8a_sess", "PREPARATION", {"content_catalog": dict_a})
	var snap_clone: GameStateSnapshot = snap.clone()
	snap_clone.metadata["content_catalog"]["enemies"][0]["display_name"] = "CORRUPTED"
	if snap.metadata["content_catalog"]["enemies"][0]["display_name"] != "A":
		return false

	var dto: SaveSnapshotDto = SaveSnapshotDto.from_snapshot(snap)
	var serialized: Dictionary = dto.serialize()
	var dto_back: SaveSnapshotDto = SaveSnapshotDto.deserialize(serialized)
	if dto_back == null:
		return false
	var snap_back: GameStateSnapshot = dto_back.to_snapshot()
	var reg_back: ContentRegistry = ContentRegistry.from_dictionary(snap_back.metadata.get("content_catalog", {}))
	return reg_back.to_dictionary() == dict_a and bool(reg_back.validate_all(false)["valid"])


func _test_g7_all_phase8a_classes_strictly_isolated_from_node() -> bool:
	var objs: Array = [
		ContentId.new(),
		EnemyContentData.new(),
		BossContentData.new(),
		HeroContentData.new(),
		WaveContentData.new(),
		ProgressionStageData.new(),
		ContentRegistry.new()
	]
	for o in objs:
		if not (o is RefCounted) or (o is Node):
			return false
	return true
