extends SceneTree

## Test Suite: Phase 8B — Enemy & Boss Content
## Verifies:
## - 5 Basic Monsters, 5 Elite Monsters, 1 Boss (Dullahan)
## - Taxonomy (Family, Type, Class, Core vs Material, Unified Targeting)
## - Single-Family Wave & Boss Family Validation
## - 90% Basic / 10% Elite Threat Allocation & Boss Outside Threat Budget
## - Delayed Boss Spawn at <= 50% Remaining Threat (once per battle)
## - All 5 Elite Traits (Berserker Aura, Undead Revive, Berserk, Crystal Armor, Blood Drain)
## - All Dullahan Mechanics (Delayed Spawn, 1x Resurrection at 50% HP, Phase 2 non-stacking, Skeleton Aura, Boss Core only on final defeat)
## - Classified Monster Core (BASIC/ELITE/BOSS) & Separate Family Monster Materials

const MonsterTaxonomy = preload("res://scripts/domain/content/monster_taxonomy.gd")
const EnemyContentData = preload("res://scripts/domain/content/enemy_content_data.gd")
const BossContentData = preload("res://scripts/domain/content/boss_content_data.gd")
const WaveContentData = preload("res://scripts/domain/content/wave_content_data.gd")
const ContentRegistry = preload("res://scripts/domain/content/content_registry.gd")
const Phase8BMonsterCatalog = preload("res://scripts/domain/content/phase8b_monster_catalog.gd")
const EnemyGroup = preload("res://scripts/domain/model/enemy_group.gd")
const BattlefieldZone = preload("res://scripts/domain/model/battlefield_zone.gd")
const DeploymentComposition = preload("res://scripts/domain/model/deployment_composition.gd")
const HeroModel = preload("res://scripts/domain/model/hero_model.gd")
const FortressModel = preload("res://scripts/domain/model/fortress_model.gd")
const CombatEngine = preload("res://scripts/simulation/combat_engine.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("================================================================")
	print("RUNNING PHASE 8B — ENEMY & BOSS CONTENT TESTS")
	print("================================================================")

	# GROUP A: CONTENT REGISTRATION & TAXONOMY
	_run_test("test_a1_five_basic_monsters_registered_with_exact_stats_and_no_traits", _test_a1_five_basic_monsters_registered_with_exact_stats_and_no_traits)
	_run_test("test_a2_five_elite_monsters_registered_with_exact_stats_and_threat_cost", _test_a2_five_elite_monsters_registered_with_exact_stats_and_threat_cost)
	_run_test("test_a3_dullahan_boss_registered_no_other_boss_dragon_extensible", _test_a3_dullahan_boss_registered_no_other_boss_dragon_extensible)
	_run_test("test_a4_family_type_class_core_and_separate_material_mappings", _test_a4_family_type_class_core_and_separate_material_mappings)

	# GROUP B: WAVE FAMILY VALIDATION
	_run_test("test_b1_single_family_basic_elite_and_skeleton_boss_waves_valid", _test_b1_single_family_basic_elite_and_skeleton_boss_waves_valid)
	_run_test("test_b2_mixed_family_wave_rejected_by_registry", _test_b2_mixed_family_wave_rejected_by_registry)
	_run_test("test_b3_boss_with_different_wave_family_rejected", _test_b3_boss_with_different_wave_family_rejected)

	# GROUP C: THREAT BUDGET, 90/10 ALLOCATION & DELAYED BOSS TRIGGER
	_run_test("test_c1_90_10_allocation_respects_threat_cost_remainder_and_boss_outside_budget", _test_c1_90_10_allocation_respects_threat_cost_remainder_and_boss_outside_budget)
	_run_test("test_c2_remaining_threat_deterministic_and_excludes_boss", _test_c2_remaining_threat_deterministic_and_excludes_boss)
	_run_test("test_c3_boss_spawn_triggers_at_or_below_50_percent_once_including_overshoot", _test_c3_boss_spawn_triggers_at_or_below_50_percent_once_including_overshoot)

	# GROUP D: UNIFIED LANE TARGETING
	_run_test("test_d1_all_monsters_target_nearest_unit_in_lane", _test_d1_all_monsters_target_nearest_unit_in_lane)
	_run_test("test_d2_empty_lane_targets_wall_no_legacy_special_targeting", _test_d2_empty_lane_targets_wall_no_legacy_special_targeting)

	# GROUP E: ELITE TRAITS
	_run_test("test_e1_goblin_warlord_berserker_aura_buffs_goblin_basic_only_and_clears_on_death", _test_e1_goblin_warlord_berserker_aura_buffs_goblin_basic_only_and_clears_on_death)
	_run_test("test_e2_skeleton_knight_undead_revives_up_to_2x_100_and_70_percent", _test_e2_skeleton_knight_undead_revives_up_to_2x_100_and_70_percent)
	_run_test("test_e3_orc_berserker_berserk_triggers_at_lte_50_percent_non_stacking", _test_e3_orc_berserker_berserk_triggers_at_lte_50_percent_non_stacking)
	_run_test("test_e4_crystal_golem_crystal_armor_active_at_gte_75_percent_non_stacking", _test_e4_crystal_golem_crystal_armor_active_at_gte_75_percent_non_stacking)
	_run_test("test_e5_bloodwing_bat_blood_drain_heals_100_percent_actual_post_mitigation_damage", _test_e5_bloodwing_bat_blood_drain_heals_100_percent_actual_post_mitigation_damage)

	# GROUP F: DULLAHAN BOSS MECHANICS
	_run_test("test_f1_dullahan_delayed_spawn_in_simulation_tick_exactly_once", _test_f1_dullahan_delayed_spawn_in_simulation_tick_exactly_once)
	_run_test("test_f2_dullahan_resurrects_once_at_exact_50_percent_hp_second_death_permanent", _test_f2_dullahan_resurrects_once_at_exact_50_percent_hp_second_death_permanent)
	_run_test("test_f3_dullahan_phase_2_activates_once_below_50_percent_never_stacks", _test_f3_dullahan_phase_2_activates_once_below_50_percent_never_stacks)
	_run_test("test_f4_dullahan_skeleton_aura_def_10_percent_only_skeletons_clears_on_death", _test_f4_dullahan_skeleton_aura_def_10_percent_only_skeletons_clears_on_death)
	_run_test("test_f5_dullahan_boss_core_awarded_only_after_final_defeat", _test_f5_dullahan_boss_core_awarded_only_after_final_defeat)

	# GROUP G: CLASSIFIED REWARDS (CORES VS MATERIALS)
	_run_test("test_g1_classified_cores_basic_elite_boss_from_actual_defeated_only", _test_g1_classified_cores_basic_elite_boss_from_actual_defeated_only)
	_run_test("test_g2_monster_materials_separate_from_cores_and_per_monster_family", _test_g2_monster_materials_separate_from_cores_and_per_monster_family)

	print("================================================================")
	print("PHASE 8B TESTS SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [_passed, _failed, _passed + _failed])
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
# GROUP A: CONTENT REGISTRATION & TAXONOMY
# ==============================================================================

func _test_a1_five_basic_monsters_registered_with_exact_stats_and_no_traits() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	if not bool(reg.validate_all(false)["valid"]):
		return false

	var expected := {
		"enemy.goblin":   {"hp": 25,  "atk": 5,  "def": 0,  "mdef": 0, "aspd": 1.15, "range": 1, "tc": 1.0, "dom": "GROUND"},
		"enemy.skeleton": {"hp": 40,  "atk": 7,  "def": 4,  "mdef": 3, "aspd": 0.85, "range": 2, "tc": 1.5, "dom": "GROUND"},
		"enemy.orc":      {"hp": 90,  "atk": 15, "def": 7,  "mdef": 2, "aspd": 0.75, "range": 2, "tc": 3.0, "dom": "GROUND"},
		"enemy.golem":    {"hp": 200, "atk": 18, "def": 15, "mdef": 3, "aspd": 0.40, "range": 1, "tc": 6.0, "dom": "GROUND"},
		"enemy.bat":      {"hp": 20,  "atk": 5,  "def": 0,  "mdef": 0, "aspd": 1.25, "range": 1, "tc": 1.5, "dom": "AIR"}
	}
	for eid in expected:
		var e: EnemyContentData = reg.get_enemy(eid)
		if e == null or e.monster_class != MonsterTaxonomy.CLASS_BASIC:
			return false
		if not e.traits.is_empty(): # Basic Trait = NONE
			return false
		var ex: Dictionary = expected[eid]
		if int(e.base_stats["hp"]) != int(ex["hp"]) \
			or int(e.base_stats["atk"]) != int(ex["atk"]) \
			or int(e.base_stats["def"]) != int(ex["def"]) \
			or int(e.base_stats["mdef"]) != int(ex["mdef"]) \
			or not is_equal_approx(float(e.base_stats["aspd"]), float(ex["aspd"])) \
			or int(e.base_stats["range"]) != int(ex["range"]) \
			or not is_equal_approx(e.threat_cost, float(ex["tc"])) \
			or e.movement_domain != str(ex["dom"]):
			return false
		if str(e.attack_profile["target_priority"]) != MonsterTaxonomy.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL:
			return false
	return true


func _test_a2_five_elite_monsters_registered_with_exact_stats_and_threat_cost() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var expected := {
		"enemy.goblin_warlord":  {"hp": 75,  "atk": 12, "def": 3,  "mdef": 3, "aspd": 1.05, "range": 1, "tc": 4.0,  "trait": "BERSERKER_AURA"},
		"enemy.skeleton_knight": {"hp": 110, "atk": 14, "def": 9,  "mdef": 7, "aspd": 0.75, "range": 2, "tc": 6.0,  "trait": "UNDEAD_REVIVE"},
		"enemy.orc_berserker":   {"hp": 130, "atk": 24, "def": 5,  "mdef": 4, "aspd": 0.90, "range": 2, "tc": 7.5,  "trait": "BERSERK"},
		"enemy.crystal_golem":   {"hp": 350, "atk": 28, "def": 28, "mdef": 5, "aspd": 0.30, "range": 1, "tc": 12.0, "trait": "CRYSTAL_ARMOR"},
		"enemy.bloodwing_bat":   {"hp": 65,  "atk": 14, "def": 2,  "mdef": 2, "aspd": 1.50, "range": 1, "tc": 5.0,  "trait": "BLOOD_DRAIN"}
	}
	for eid in expected:
		var e: EnemyContentData = reg.get_enemy(eid)
		if e == null or e.monster_class != MonsterTaxonomy.CLASS_ELITE:
			return false
		var ex: Dictionary = expected[eid]
		if int(e.base_stats["hp"]) != int(ex["hp"]) \
			or int(e.base_stats["atk"]) != int(ex["atk"]) \
			or int(e.base_stats["def"]) != int(ex["def"]) \
			or int(e.base_stats["mdef"]) != int(ex["mdef"]) \
			or not is_equal_approx(float(e.base_stats["aspd"]), float(ex["aspd"])) \
			or int(e.base_stats["range"]) != int(ex["range"]) \
			or not is_equal_approx(e.threat_cost, float(ex["tc"])) \
			or not (str(ex["trait"]) in e.traits):
			return false
		if str(e.attack_profile["target_priority"]) != MonsterTaxonomy.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL:
			return false
	return true


func _test_a3_dullahan_boss_registered_no_other_boss_dragon_extensible() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	if reg.get_all_boss_ids() != ["boss.dullahan"]:
		return false
	var b: BossContentData = reg.get_boss("boss.dullahan")
	if b == null:
		return false
	var boss_ok: bool = b.display_name == "Dullahan — The Headless Knight" \
		and b.family_id == MonsterTaxonomy.FAMILY_SKELETON \
		and b.monster_type == MonsterTaxonomy.TYPE_UNDEAD \
		and b.monster_class == MonsterTaxonomy.CLASS_BOSS \
		and b.outside_threat_budget \
		and str(b.attack_profile["target_priority"]) == MonsterTaxonomy.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL \
		and str(b.reward_profile["monster_core_type"]) == MonsterTaxonomy.CORE_BOSS

	# Dragon is NOT active in Phase 8B, but taxonomy structure is extensible for DRAGON
	var dragon_not_active: bool = not MonsterTaxonomy.is_active_type("DRAGON")
	var dragon_extensible: bool = MonsterTaxonomy.is_extensible_type("DRAGON")
	return boss_ok and dragon_not_active and dragon_extensible


func _test_a4_family_type_class_core_and_separate_material_mappings() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var mapping := [
		["enemy.goblin",          "goblin",   "HUMANOID",  "BASIC", "BASIC_MONSTER_CORE"],
		["enemy.goblin_warlord",  "goblin",   "HUMANOID",  "ELITE", "ELITE_MONSTER_CORE"],
		["enemy.skeleton",        "skeleton", "UNDEAD",    "BASIC", "BASIC_MONSTER_CORE"],
		["enemy.skeleton_knight", "skeleton", "UNDEAD",    "ELITE", "ELITE_MONSTER_CORE"],
		["enemy.orc",             "orc",      "HUMANOID",  "BASIC", "BASIC_MONSTER_CORE"],
		["enemy.orc_berserker",   "orc",      "HUMANOID",  "ELITE", "ELITE_MONSTER_CORE"],
		["enemy.golem",           "golem",    "CONSTRUCT", "BASIC", "BASIC_MONSTER_CORE"],
		["enemy.crystal_golem",   "golem",    "CONSTRUCT", "ELITE", "ELITE_MONSTER_CORE"],
		["enemy.bat",             "bat",      "BEAST",     "BASIC", "BASIC_MONSTER_CORE"],
		["enemy.bloodwing_bat",   "bat",      "BEAST",     "ELITE", "ELITE_MONSTER_CORE"]
	]
	var seen_materials: Dictionary = {}
	for row in mapping:
		var e: EnemyContentData = reg.get_enemy(str(row[0]))
		if e == null:
			return false
		var mat_id: String = str(e.reward_profile.get("monster_material_id", ""))
		var core_t: String = str(e.reward_profile.get("monster_core_type", ""))
		if e.family_id != str(row[1]) or e.monster_type != str(row[2]) or e.monster_class != str(row[3]) or core_t != str(row[4]):
			return false
		if e.family_id.to_upper() == e.monster_type: # family != type
			return false
		if mat_id.is_empty() or mat_id == core_t or MonsterTaxonomy.is_reserved_core_identifier(mat_id):
			return false
		seen_materials[mat_id] = true

	var boss := reg.get_boss("boss.dullahan")
	var boss_mat: String = str(boss.reward_profile.get("monster_material_id", ""))
	if boss_mat.is_empty() or boss_mat == MonsterTaxonomy.CORE_BOSS or seen_materials.has(boss_mat):
		return false
	seen_materials[boss_mat] = true
	# All 11 monsters have distinct monster_material_id values
	return seen_materials.size() == 11


# ==============================================================================
# GROUP B: WAVE FAMILY VALIDATION
# ==============================================================================

func _test_b1_single_family_basic_elite_and_skeleton_boss_waves_valid() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var w_orc := WaveContentData.new(
		"wave.test_orc_007", 7, {},
		[{"enemy_id": "enemy.orc", "count": 10}, {"enemy_id": "enemy.orc_berserker", "count": 2}],
		"", 0, 45.0, [], {}, {}, {}, "orc"
	)
	var w_skel_boss := Phase8BMonsterCatalog.build_skeleton_boss_wave(reg, 10, 400.0)
	var r1: Dictionary = reg.register_wave(w_orc, true)
	var r2: Dictionary = reg.register_wave(w_skel_boss, true)
	return bool(r1["success"]) and bool(r2["success"]) and bool(reg.validate_all(true)["valid"])


func _test_b2_mixed_family_wave_rejected_by_registry() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var mixed_wave := WaveContentData.new(
		"wave.test_mixed_001", 1, {},
		[{"enemy_id": "enemy.goblin", "count": 5}, {"enemy_id": "enemy.skeleton", "count": 3}],
		"", 0, 20.0
	)
	var r: Dictionary = reg.register_wave(mixed_wave, true)
	var errs_joined: String = " | ".join(r.get("errors", []))
	return (not bool(r["success"])) and r["reason"] == "INVALID_REFERENCE" and ("MIXED_MONSTER_FAMILY" in errs_joined)


func _test_b3_boss_with_different_wave_family_rejected() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var mismatched_boss_wave := WaveContentData.new(
		"wave.test_mismatch_010", 10, {},
		[{"enemy_id": "enemy.goblin", "count": 20}, {"enemy_id": "enemy.goblin_warlord", "count": 2}],
		"boss.dullahan", 1, 100.0, [], {}, {}, {}, "goblin"
	)
	var r: Dictionary = reg.register_wave(mismatched_boss_wave, true)
	var errs_joined: String = " | ".join(r.get("errors", []))
	return (not bool(r["success"])) and r["reason"] == "INVALID_REFERENCE" and ("BOSS_FAMILY_MISMATCH" in errs_joined)


# ==============================================================================
# GROUP C: THREAT BUDGET, 90/10 ALLOCATION & DELAYED BOSS TRIGGER
# ==============================================================================

func _test_c1_90_10_allocation_respects_threat_cost_remainder_and_boss_outside_budget() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()

	# Skeleton with budget 400: 90% = 360 (TC 1.5 -> 240 Skeleton), 10% = 40 (TC 6.0 -> 6 Skeleton Knight = 36, rem = 4.0)
	var skel_alloc: Dictionary = Phase8BMonsterCatalog.allocate_family_wave_composition(reg, "skeleton", 400.0)
	if not bool(skel_alloc["success"]):
		return false
	if int(skel_alloc["basic_count"]) != 240 or int(skel_alloc["elite_count"]) != 6:
		return false
	if not is_equal_approx(float(skel_alloc["basic_threat_used"]), 360.0):
		return false
	if not is_equal_approx(float(skel_alloc["elite_threat_used"]), 36.0):
		return false
	if not is_equal_approx(float(skel_alloc["remainder_threat"]), 4.0):
		return false

	# Boss Wave does NOT reduce Basic/Elite budget when adding Dullahan
	var boss_wave := Phase8BMonsterCatalog.build_skeleton_boss_wave(reg, 10, 400.0)
	if boss_wave.boss_ref != "boss.dullahan" or boss_wave.boss_count != 1:
		return false
	if int(boss_wave.enemy_composition[0]["count"]) != 240 or int(boss_wave.enemy_composition[1]["count"]) != 6:
		return false

	# Verify all 5 families produce non-negative remainder & deterministic output
	for fam in MonsterTaxonomy.ACTIVE_FAMILIES:
		var a1: Dictionary = Phase8BMonsterCatalog.allocate_family_wave_composition(reg, fam, 100.0)
		var a2: Dictionary = Phase8BMonsterCatalog.allocate_family_wave_composition(reg, fam, 100.0)
		if a1 != a2 or float(a1["remainder_threat"]) < 0.0 or float(a1["total_threat_used"]) > 100.0:
			return false
	return true


func _test_c2_remaining_threat_deterministic_and_excludes_boss() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var g_skel := EnemyGroup.from_enemy_content("g_skel", reg.get_enemy("enemy.skeleton"), 10, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var g_knight := EnemyGroup.from_enemy_content("g_knight", reg.get_enemy("enemy.skeleton_knight"), 2, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var g_boss := EnemyGroup.from_boss_content("g_dullahan", reg.get_boss("boss.dullahan"), BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)

	# 10 * 1.5 + 2 * 6.0 = 27.0; Dullahan outside budget contributes 0.0
	var rem1: float = CombatEngine.calculate_remaining_threat([g_skel, g_knight])
	var rem2: float = CombatEngine.calculate_remaining_threat([g_skel, g_knight, g_boss])
	return is_equal_approx(rem1, 27.0) and is_equal_approx(rem2, 27.0) and is_equal_approx(g_boss.get_remaining_threat(), 0.0)


func _test_c3_boss_spawn_triggers_at_or_below_50_percent_once_including_overshoot() -> bool:
	# Initial budget 400 -> threshold 200
	var above_240: bool = CombatEngine.should_trigger_boss_spawn(240.0, 400.0, 0.50, false)
	var above_201: bool = CombatEngine.should_trigger_boss_spawn(201.0, 400.0, 0.50, false)
	var exact_200: bool = CombatEngine.should_trigger_boss_spawn(200.0, 400.0, 0.50, false)
	# Single big kill jumps 240 -> 180 (overshoot past 200) -> still eligible!
	var overshoot_180: bool = CombatEngine.should_trigger_boss_spawn(180.0, 400.0, 0.50, false)
	# Already spawned -> NEVER triggers a second time!
	var repeat_blocked: bool = CombatEngine.should_trigger_boss_spawn(100.0, 400.0, 0.50, true)
	return (not above_240) and (not above_201) and exact_200 and overshoot_180 and (not repeat_blocked)


# ==============================================================================
# GROUP D: UNIFIED LANE TARGETING
# ==============================================================================

func _test_d1_all_monsters_target_nearest_unit_in_lane() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var engine := CombatEngine.new()

	var dep_front := DeploymentComposition.new(3, "SWORD", "SHIELD", "NONE")
	dep_front.set_tactical_zone(2) # FRONT-C (CENTER lane)
	var dep_rear := DeploymentComposition.new(3, "BOW", "NONE", "NONE")
	dep_rear.set_tactical_zone(5) # REAR-C (CENTER lane)

	# Test every Basic, Elite, and Boss on CENTER lane at Front -> must pick nearest unit (Zone 2)
	for eid in reg.get_all_enemy_ids():
		var eg := EnemyGroup.from_enemy_content("t_" + eid, reg.get_enemy(eid), 2, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
		var tgt: Dictionary = engine.select_monster_target(eg, [dep_front, dep_rear], [], 1)
		if str(tgt["target_type"]) != "PLAYER_UNIT" or int(tgt["tactical_zone"]) != 2:
			return false

	var boss_eg := EnemyGroup.from_boss_content("t_boss", reg.get_boss("boss.dullahan"), BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var b_tgt: Dictionary = engine.select_monster_target(boss_eg, [dep_front, dep_rear], [], 1)
	return str(b_tgt["target_type"]) == "PLAYER_UNIT" and int(b_tgt["tactical_zone"]) == 2


func _test_d2_empty_lane_targets_wall_no_legacy_special_targeting() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var engine := CombatEngine.new()

	# Defenders ONLY on LEFT lane (Zone 1), CENTER lane is empty
	var dep_left := DeploymentComposition.new(4, "SWORD", "SHIELD", "NONE")
	dep_left.set_tactical_zone(1)
	var hero := HeroModel.new("h1", "Alder", 1, 3, "KNIGHT")

	# Bat, Bloodwing Bat, Orc, Golem, Dullahan on empty CENTER lane -> ALL target WALL
	for eid in ["enemy.bat", "enemy.bloodwing_bat", "enemy.orc", "enemy.golem"]:
		var eg := EnemyGroup.from_enemy_content("empty_" + eid, reg.get_enemy(eid), 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
		var tgt: Dictionary = engine.select_monster_target(eg, [dep_left], [hero], 1)
		if str(tgt["target_type"]) != "WALL":
			return false

	var boss_eg := EnemyGroup.from_boss_content("empty_boss", reg.get_boss("boss.dullahan"), BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var b_tgt: Dictionary = engine.select_monster_target(boss_eg, [dep_left], [hero], 1)
	return str(b_tgt["target_type"]) == "WALL"


# ==============================================================================
# GROUP E: ELITE TRAITS
# ==============================================================================

func _test_e1_goblin_warlord_berserker_aura_buffs_goblin_basic_only_and_clears_on_death() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var goblin := EnemyGroup.from_enemy_content("g_gob", reg.get_enemy("enemy.goblin"), 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var warlord := EnemyGroup.from_enemy_content("g_war", reg.get_enemy("enemy.goblin_warlord"), 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var orc := EnemyGroup.from_enemy_content("g_orc", reg.get_enemy("enemy.orc"), 2, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)

	var all_groups := [goblin, warlord, orc]
	var gob_buffed: Dictionary = goblin.get_effective_combat_stats(all_groups)
	var war_self: Dictionary = warlord.get_effective_combat_stats(all_groups)
	var orc_other: Dictionary = orc.get_effective_combat_stats(all_groups)

	var buffed_ok: bool = is_equal_approx(float(gob_buffed["atk_multiplier"]), 1.10) \
		and is_equal_approx(float(gob_buffed["aspd_multiplier"]), 1.10)
	var no_self_buff: bool = is_equal_approx(float(war_self["atk_multiplier"]), 1.0)
	var no_cross_family: bool = is_equal_approx(float(orc_other["atk_multiplier"]), 1.0)

	# Kill Warlord -> aura disappears immediately
	warlord.apply_damage(9999)
	var gob_after: Dictionary = goblin.get_effective_combat_stats(all_groups)
	var cleared_ok: bool = is_equal_approx(float(gob_after["atk_multiplier"]), 1.0) \
		and is_equal_approx(float(gob_after["aspd_multiplier"]), 1.0)
	return buffed_ok and no_self_buff and no_cross_family and cleared_ok


func _test_e2_skeleton_knight_undead_revives_up_to_2x_100_and_70_percent() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var sk := EnemyGroup.from_enemy_content("g_sk", reg.get_enemy("enemy.skeleton_knight"), 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)

	# 1st death: 100% guaranteed revive
	var r1: Dictionary = sk.apply_damage_with_mechanics(999, 100, 1)
	if not bool(r1["resurrected"]) or sk.resurrection_count != 1 or sk.is_defeated():
		return false

	# Find a deterministic seed where 2nd death (70% chance) revives AND verify 3rd death is ALWAYS permanent (max 2 revives)
	var saw_second_revive: bool = false
	var saw_second_no_revive: bool = false
	for seed_try in range(1, 40):
		var sk_t := EnemyGroup.from_enemy_content("g_sk_s", reg.get_enemy("enemy.skeleton_knight"), 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
		sk_t.apply_damage_with_mechanics(999, seed_try, 1) # 1st revive (100%)
		var r2: Dictionary = sk_t.apply_damage_with_mechanics(999, seed_try, 2) # 2nd revive (70%)
		if bool(r2["resurrected"]):
			saw_second_revive = true
			if sk_t.resurrection_count != 2 or sk_t.is_defeated():
				return false
			# 3rd kill MUST be permanent (never revives a 3rd time)
			var r3: Dictionary = sk_t.apply_damage_with_mechanics(999, seed_try, 3)
			if bool(r3["resurrected"]) or not sk_t.is_defeated():
				return false
		else:
			saw_second_no_revive = true
			if not sk_t.is_defeated():
				return false
	return saw_second_revive and saw_second_no_revive


func _test_e3_orc_berserker_berserk_triggers_at_lte_50_percent_non_stacking() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var ob := EnemyGroup.from_enemy_content("g_ob", reg.get_enemy("enemy.orc_berserker"), 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	# Full HP (130/130) -> Berserk NOT active
	var s_full: Dictionary = ob.get_effective_combat_stats([ob])
	if not is_equal_approx(float(s_full["atk_multiplier"]), 1.0):
		return false

	# Drop to exact 50% HP (65/130) -> Berserk ACTIVE (+50% ATK, +50% DEF, +50% ASPD)
	ob.apply_damage(65)
	var s_half_1: Dictionary = ob.get_effective_combat_stats([ob])
	var s_half_2: Dictionary = ob.get_effective_combat_stats([ob])
	var s_half_3: Dictionary = ob.get_effective_combat_stats([ob])

	var active_ok: bool = is_equal_approx(float(s_half_1["atk_multiplier"]), 1.50) \
		and is_equal_approx(float(s_half_1["def_multiplier"]), 1.50) \
		and is_equal_approx(float(s_half_1["aspd_multiplier"]), 1.50) \
		and int(s_half_1["atk"]) == 36 # 24 * 1.5
	# Base stats untouched & no stacking across repeated queries
	var no_stack: bool = ob.base_atk_per_unit == 24 and s_half_1 == s_half_2 and s_half_2 == s_half_3
	return active_ok and no_stack


func _test_e4_crystal_golem_crystal_armor_active_at_gte_75_percent_non_stacking() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var cg := EnemyGroup.from_enemy_content("g_cg", reg.get_enemy("enemy.crystal_golem"), 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	# Full HP (350/350 >= 75%) -> Crystal Armor ACTIVE (+50% DEF, +50% MDEF)
	var s_high_1: Dictionary = cg.get_effective_combat_stats([cg])
	var s_high_2: Dictionary = cg.get_effective_combat_stats([cg])
	var active_ok: bool = is_equal_approx(float(s_high_1["def_multiplier"]), 1.50) \
		and is_equal_approx(float(s_high_1["mdef_multiplier"]), 1.50) \
		and int(s_high_1["def"]) == 42 \
		and s_high_1 == s_high_2 \
		and cg.base_def_per_unit == 28

	# Drop below 75% (e.g., 200/350 = 57.1%) -> Crystal Armor INACTIVE
	cg.apply_damage(150)
	var s_low: Dictionary = cg.get_effective_combat_stats([cg])
	var inactive_ok: bool = is_equal_approx(float(s_low["def_multiplier"]), 1.0) \
		and is_equal_approx(float(s_low["mdef_multiplier"]), 1.0) \
		and int(s_low["def"]) == 28
	return active_ok and inactive_ok


func _test_e5_bloodwing_bat_blood_drain_heals_100_percent_actual_post_mitigation_damage() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var bb := EnemyGroup.from_enemy_content("g_bb", reg.get_enemy("enemy.bloodwing_bat"), 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	# Damage bat from 65 -> 35
	bb.apply_damage(30)
	# Suppose raw ATK is 14, but post-mitigation actual damage dealt is 8 -> heals exact 8 (NOT raw 14)
	var healed_8: int = bb.apply_blood_drain(8)
	if healed_8 != 8 or bb.current_hp_pool != 43:
		return false
	# Post-mitigation damage 0 -> heals 0
	if bb.apply_blood_drain(0) != 0 or bb.current_hp_pool != 43:
		return false
	# Huge damage heals clamped to max HP (65)
	var healed_cap: int = bb.apply_blood_drain(100)
	return healed_cap == 22 and bb.current_hp_pool == 65


# ==============================================================================
# GROUP F: DULLAHAN BOSS MECHANICS
# ==============================================================================

func _test_f1_dullahan_delayed_spawn_in_simulation_tick_exactly_once() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var engine := CombatEngine.new()
	var fortress := FortressModel.new()

	# Initial threat = 100.0 (10 Skeleton * 1.5 = 15 + 10 Skeleton * 1.5 = 15, let's use 40 Skeleton = 60.0 + 40 Skeleton = 60.0 -> initial_tb = 120.0)
	var g1 := EnemyGroup.from_enemy_content("g_s1", reg.get_enemy("enemy.skeleton"), 40, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var g2 := EnemyGroup.from_enemy_content("g_s2", reg.get_enemy("enemy.skeleton"), 40, BattlefieldZone.ZONE_LEFT_FLANK, EnemyGroup.LANE_LEFT, 0)
	var groups: Array = [g1, g2]

	# At start: Dullahan is pending, NOT in enemy_groups
	var dep := DeploymentComposition.new(10, "SWORD", "SHIELD", "HEAVY_ARMOR")
	dep.set_tactical_zone(2) # CENTER front

	var ctx := {
		"enemy_groups": groups,
		"deployments": [dep],
		"party_heroes": [],
		"fortress": fortress,
		"commander_intents": {},
		"accumulated_pressure": {},
		"battle_seed": 42,
		"party_zone": BattlefieldZone.ZONE_GATE,
		"party_tactical_zone": 5,
		"pending_boss": reg.get_boss("boss.dullahan"),
		"initial_threat_budget": 120.0,
		"boss_spawn_threshold_ratio": 0.50,
		"boss_spawned": false
	}

	# Tick 1: remaining threat still > 60 -> Dullahan must NOT spawn yet
	var res1: Dictionary = engine.step_simulation_tick(0, ctx)
	if bool(res1["boss_spawned"]) or groups.size() != 2:
		return false

	# Wipe g1 (drops remaining threat from 120 -> 60 == 50% threshold!)
	g1.apply_damage(99999)
	var res2: Dictionary = engine.step_simulation_tick(1, ctx)
	if not bool(res2["boss_spawned_now"]) or not bool(res2["boss_spawned"]) or groups.size() != 3:
		return false

	# Subsequent ticks at even lower threat -> Dullahan NEVER spawns a second time!
	g2.apply_damage(99999)
	var res3: Dictionary = engine.step_simulation_tick(2, ctx)
	return (not bool(res3["boss_spawned_now"])) and groups.size() == 3


func _test_f2_dullahan_resurrects_once_at_exact_50_percent_hp_second_death_permanent() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var dull := EnemyGroup.from_boss_content("g_dull", reg.get_boss("boss.dullahan"), BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var max_hp: int = dull.max_hp_pool # 800

	# First lethal hit -> resurrect ONCE to exact 50% Max HP (400)
	var r1: Dictionary = dull.apply_damage_with_mechanics(max_hp + 500, 42, 1)
	if not bool(r1["resurrected"]) or dull.resurrection_count != 1 or dull.current_hp_pool != int(max_hp * 0.50) or dull.is_defeated():
		return false

	# Second lethal hit -> permanent defeat (cannot resurrect again!)
	var r2: Dictionary = dull.apply_damage_with_mechanics(dull.current_hp_pool + 100, 42, 2)
	return (not bool(r2["resurrected"])) and dull.resurrection_count == 1 and dull.current_hp_pool == 0 and dull.is_defeated()


func _test_f3_dullahan_phase_2_activates_once_below_50_percent_never_stacks() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var dull := EnemyGroup.from_boss_content("g_dull", reg.get_boss("boss.dullahan"), BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)

	# Above 50% HP (500/800) -> Phase 2 NOT active
	dull.apply_damage_with_mechanics(300, 42, 1)
	if dull.phase_2_activated:
		return false

	# Drop below 50% HP (399/800) -> Phase 2 activates ONCE (+25% ATK, +15% ASPD)
	var p2_res: Dictionary = dull.apply_damage_with_mechanics(101, 42, 2)
	if not bool(p2_res["phase_2_triggered_now"]) or not dull.phase_2_activated:
		return false
	var st1: Dictionary = dull.get_effective_combat_stats([dull])

	# Simulate HP rising back above 50% and dropping below 50% again -> MUST NOT re-trigger or stack!
	dull.current_hp_pool = 600
	var p2_again: Dictionary = dull.apply_damage_with_mechanics(250, 42, 3)
	var st2: Dictionary = dull.get_effective_combat_stats([dull])

	return (not bool(p2_again["phase_2_triggered_now"])) \
		and is_equal_approx(float(st1["atk_multiplier"]), 1.25) \
		and is_equal_approx(float(st1["aspd_multiplier"]), 1.15) \
		and st1 == st2


func _test_f4_dullahan_skeleton_aura_def_10_percent_only_skeletons_clears_on_death() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var dull := EnemyGroup.from_boss_content("g_dull", reg.get_boss("boss.dullahan"), BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var skel := EnemyGroup.from_enemy_content("g_skel", reg.get_enemy("enemy.skeleton"), 4, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var sk_k := EnemyGroup.from_enemy_content("g_sk", reg.get_enemy("enemy.skeleton_knight"), 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var gob := EnemyGroup.from_enemy_content("g_gob", reg.get_enemy("enemy.goblin"), 4, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var orc := EnemyGroup.from_enemy_content("g_orc", reg.get_enemy("enemy.orc"), 2, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var golem := EnemyGroup.from_enemy_content("g_gol", reg.get_enemy("enemy.golem"), 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var bat := EnemyGroup.from_enemy_content("g_bat", reg.get_enemy("enemy.bat"), 3, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)

	var all_g := [dull, skel, sk_k, gob, orc, golem, bat]
	var skel_st: Dictionary = skel.get_effective_combat_stats(all_g)
	var sk_k_st: Dictionary = sk_k.get_effective_combat_stats(all_g)
	var dull_st: Dictionary = dull.get_effective_combat_stats(all_g)
	var gob_st: Dictionary = gob.get_effective_combat_stats(all_g)
	var orc_st: Dictionary = orc.get_effective_combat_stats(all_g)
	var golem_st: Dictionary = golem.get_effective_combat_stats(all_g)
	var bat_st: Dictionary = bat.get_effective_combat_stats(all_g)

	var skeletons_buffed: bool = is_equal_approx(float(skel_st["def_multiplier"]), 1.10) \
		and is_equal_approx(float(sk_k_st["def_multiplier"]), 1.10)
	var others_unaffected: bool = is_equal_approx(float(dull_st["def_multiplier"]), 1.0) \
		and is_equal_approx(float(gob_st["def_multiplier"]), 1.0) \
		and is_equal_approx(float(orc_st["def_multiplier"]), 1.0) \
		and is_equal_approx(float(golem_st["def_multiplier"]), 1.0) \
		and is_equal_approx(float(bat_st["def_multiplier"]), 1.0)

	# Kill Dullahan permanently (2 kills) -> aura disappears immediately
	dull.apply_damage_with_mechanics(9999, 42, 1) # revive
	dull.apply_damage_with_mechanics(9999, 42, 2) # final death
	var skel_after: Dictionary = skel.get_effective_combat_stats(all_g)
	var sk_k_after: Dictionary = sk_k.get_effective_combat_stats(all_g)
	var aura_cleared: bool = is_equal_approx(float(skel_after["def_multiplier"]), 1.0) \
		and is_equal_approx(float(sk_k_after["def_multiplier"]), 1.0)
	return skeletons_buffed and others_unaffected and aura_cleared


func _test_f5_dullahan_boss_core_awarded_only_after_final_defeat() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var dull := EnemyGroup.from_boss_content("g_dull", reg.get_boss("boss.dullahan"), BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)

	# 1st death -> resurrected -> NOT defeated -> Boss Core MUST be 0!
	dull.apply_damage_with_mechanics(9999, 42, 1)
	var mid_rew: Dictionary = CombatEngine.calculate_classified_battle_rewards([{"group": dull, "initial_quantity": 1}], true, false)
	if int(mid_rew["monster_cores"][MonsterTaxonomy.CORE_BOSS]) != 0:
		return false

	# 2nd death -> permanently defeated -> Boss Core MUST be 1!
	dull.apply_damage_with_mechanics(9999, 42, 2)
	var final_rew: Dictionary = CombatEngine.calculate_classified_battle_rewards([{"group": dull, "initial_quantity": 1}], true, false)
	return int(final_rew["monster_cores"][MonsterTaxonomy.CORE_BOSS]) == 1 \
		and int(final_rew["monster_materials"].get("material.dullahan_reins", 0)) == 1


# ==============================================================================
# GROUP G: CLASSIFIED REWARDS (CORES VS MATERIALS)
# ==============================================================================

func _test_g1_classified_cores_basic_elite_boss_from_actual_defeated_only() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var skel := EnemyGroup.from_enemy_content("g_s", reg.get_enemy("enemy.skeleton"), 10, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var sk_k := EnemyGroup.from_enemy_content("g_k", reg.get_enemy("enemy.skeleton_knight"), 3, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var dull := EnemyGroup.from_boss_content("g_d", reg.get_boss("boss.dullahan"), BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)

	# Defeat only 6 of 10 Skeletons, 2 of 3 Skeleton Knights, and permanently defeat Dullahan
	skel.quantity = 4
	skel.current_hp_pool = 4 * skel.base_hp_per_unit
	sk_k.quantity = 1
	sk_k.current_hp_pool = 1 * sk_k.base_hp_per_unit
	dull.apply_damage_with_mechanics(9999, 42, 1)
	dull.apply_damage_with_mechanics(9999, 42, 2)

	var records := [
		{"group": skel, "initial_quantity": 10},
		{"group": sk_k, "initial_quantity": 3},
		{"group": dull, "initial_quantity": 1}
	]
	var rew: Dictionary = CombatEngine.calculate_classified_battle_rewards(records, true, false)
	var cores: Dictionary = rew["monster_cores"]

	# Defeat / Game Over -> 0 cores
	var rew_defeat: Dictionary = CombatEngine.calculate_classified_battle_rewards(records, false, false)
	var rew_go: Dictionary = CombatEngine.calculate_classified_battle_rewards(records, true, true)

	return int(cores[MonsterTaxonomy.CORE_BASIC]) == 6 \
		and int(cores[MonsterTaxonomy.CORE_ELITE]) == 2 \
		and int(cores[MonsterTaxonomy.CORE_BOSS]) == 1 \
		and int(rew["total_monster_cores"]) == 9 \
		and int(rew_defeat["total_monster_cores"]) == 0 \
		and int(rew_go["total_monster_cores"]) == 0


func _test_g2_monster_materials_separate_from_cores_and_per_monster_family() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var gob := EnemyGroup.from_enemy_content("g_gob", reg.get_enemy("enemy.goblin"), 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var war := EnemyGroup.from_enemy_content("g_war", reg.get_enemy("enemy.goblin_warlord"), 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var bat := EnemyGroup.from_enemy_content("g_bat", reg.get_enemy("enemy.bat"), 4, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	gob.apply_damage(9999)
	war.apply_damage(9999)
	bat.apply_damage(9999)

	var gob_rew: Dictionary = CombatEngine.calculate_classified_battle_rewards([
		{"group": gob, "initial_quantity": 5},
		{"group": war, "initial_quantity": 1}
	], true, false)
	var bat_rew: Dictionary = CombatEngine.calculate_classified_battle_rewards([
		{"group": bat, "initial_quantity": 4}
	], true, false)

	var gob_mats: Dictionary = gob_rew["monster_materials"]
	var bat_mats: Dictionary = bat_rew["monster_materials"]

	# Materials differ per monster/family and never contain Monster Core keys
	for k in gob_mats:
		if MonsterTaxonomy.is_reserved_core_identifier(str(k)):
			return false
	for k in bat_mats:
		if MonsterTaxonomy.is_reserved_core_identifier(str(k)):
			return false

	return int(gob_mats.get("material.goblin_ear", 0)) == 5 \
		and int(gob_mats.get("material.goblin_warlord_crest", 0)) == 1 \
		and int(bat_mats.get("material.bat_wing", 0)) == 4 \
		and (not bat_mats.has("material.goblin_ear"))
