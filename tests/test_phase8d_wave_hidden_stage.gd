extends SceneTree

## Test Suite Phase 8D — Wave & Hidden Stage System
## Memverifikasi:
## - Group A: Threat Budget Formula (`ceil(wave / 5) * 200`), Wave 1..100 & TC Authority
## - Group B: One-Family-Per-Wave, 90/10 Basic/Elite TC Composition & Deterministic Remainder
## - Group C: Boss Wave (Multiples of 10), Outside Threat Budget, <= 50% Live Threat Delayed Spawn & Dullahan Mechanics
## - Group D: Hidden Stage 1..10 Internal Metadata & Zero Player-Facing Exposure
## - Group E: Deterministic Seed & Safe Controlled Randomization
## - Group F: Lane Distribution (LEFT/CENTER/RIGHT) & Arrival Timing Separation
## - Group G: Registry 100-Wave Validation, Day != Wave, Classified Rewards, Wave 100 Boundary & Debug Telemetry

const MonsterTaxonomy = preload("res://scripts/domain/content/monster_taxonomy.gd")
const EnemyContentData = preload("res://scripts/domain/content/enemy_content_data.gd")
const BossContentData = preload("res://scripts/domain/content/boss_content_data.gd")
const WaveContentData = preload("res://scripts/domain/content/wave_content_data.gd")
const ProgressionStageData = preload("res://scripts/domain/content/progression_stage_data.gd")
const ContentRegistry = preload("res://scripts/domain/content/content_registry.gd")
const Phase8BMonsterCatalog = preload("res://scripts/domain/content/phase8b_monster_catalog.gd")
const BattlefieldZone = preload("res://scripts/domain/model/battlefield_zone.gd")
const EnemyGroup = preload("res://scripts/domain/model/enemy_group.gd")
const FortressModel = preload("res://scripts/domain/model/fortress_model.gd")
const DeploymentComposition = preload("res://scripts/domain/model/deployment_composition.gd")
const WaveGenerator = preload("res://scripts/simulation/wave_generator.gd")
const CombatEngine = preload("res://scripts/simulation/combat_engine.gd")
const SimulationRunner = preload("res://scripts/simulation/simulation_runner.gd")
const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const GameController = preload("res://scripts/presentation/controllers/game_controller.gd")
const PrototypeDebugView = preload("res://scripts/presentation/views/prototype_debug_view.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("=== RUNNING PHASE 8D WAVE & HIDDEN STAGE TESTS ===")

	# Group A: Threat Budget Formula, Wave 1..100 & TC Authority
	_run_test("test_a1_threat_budget_locked_formula_anchors", _test_a1_threat_budget_locked_formula_anchors)
	_run_test("test_a2_wave_1_to_100_valid_and_wave_0_101_rejected", _test_a2_wave_1_to_100_valid_and_wave_0_101_rejected)
	_run_test("test_a3_all_11_monster_tc_match_phase8b_authority", _test_a3_all_11_monster_tc_match_phase8b_authority)

	# Group B: One-Family-Per-Wave, 90/10 TC Composition & Remainder Handling
	_run_test("test_b1_one_family_per_wave_enforced_across_1_to_100", _test_b1_one_family_per_wave_enforced_across_1_to_100)
	_run_test("test_b2_composition_90_basic_10_elite_by_tc_all_5_families", _test_b2_composition_90_basic_10_elite_by_tc_all_5_families)
	_run_test("test_b3_remainder_rounding_deterministic_and_used_threat_matches_live_tc", _test_b3_remainder_rounding_deterministic_and_used_threat_matches_live_tc)
	_run_test("test_b4_data_driven_family_selection_config_rejects_dragon_and_invalid", _test_b4_data_driven_family_selection_config_rejects_dragon_and_invalid)

	# Group C: Boss Wave, Outside Budget, Delayed Spawn & Dullahan Mechanics
	_run_test("test_c1_boss_wave_every_multiple_of_10_and_non_boss_waves", _test_c1_boss_wave_every_multiple_of_10_and_non_boss_waves)
	_run_test("test_c2_boss_outside_threat_budget_and_not_spawned_at_battle_start", _test_c2_boss_outside_threat_budget_and_not_spawned_at_battle_start)
	_run_test("test_c3_boss_delayed_spawn_triggers_once_at_lte_50pct_live_regular_threat", _test_c3_boss_delayed_spawn_triggers_once_at_lte_50pct_live_regular_threat)
	_run_test("test_c4_dullahan_phase8b_mechanics_preserved_in_phase8d_runtime", _test_c4_dullahan_phase8b_mechanics_preserved_in_phase8d_runtime)

	# Group D: Hidden Stage Progression (Internal Only)
	_run_test("test_d1_hidden_stage_mapping_1_to_10_for_waves_1_to_100", _test_d1_hidden_stage_mapping_1_to_10_for_waves_1_to_100)
	_run_test("test_d2_hidden_stage_never_exposed_to_player_facing_data_or_ui", _test_d2_hidden_stage_never_exposed_to_player_facing_data_or_ui)

	# Group E: Determinism & Seeded Randomization
	_run_test("test_e1_same_wave_same_seed_identical_composition_lanes_arrival", _test_e1_same_wave_same_seed_identical_composition_lanes_arrival)
	_run_test("test_e2_different_seeds_vary_safely_within_all_invariants", _test_e2_different_seeds_vary_safely_within_all_invariants)

	# Group F: Lane Distribution & Arrival Timing
	_run_test("test_f1_lane_distribution_left_center_right_valid_and_no_defense_zone_spawn", _test_f1_lane_distribution_left_center_right_valid_and_no_defense_zone_spawn)
	_run_test("test_f2_arrival_timing_separated_from_wave_creation_and_ticks_in_combat_engine", _test_f2_arrival_timing_separated_from_wave_creation_and_ticks_in_combat_engine)

	# Group G: Full 100-Wave Registry, Day != Wave, Coordinator Runtime, Wave 100 Boundary & Debug Telemetry
	_run_test("test_g1_populate_phase8d_registry_100_waves_and_10_stages_passes_validate_all", _test_g1_populate_phase8d_registry_100_waves_and_10_stages_passes_validate_all)
	_run_test("test_g2_day_remains_decoupled_from_wave_scheduler", _test_g2_day_remains_decoupled_from_wave_scheduler)
	_run_test("test_g3_coordinator_phase8d_boss_battle_end_to_end_and_classified_rewards", _test_g3_coordinator_phase8d_boss_battle_end_to_end_and_classified_rewards)
	_run_test("test_g4_wave_100_boundary_does_not_generate_wave_101", _test_g4_wave_100_boundary_does_not_generate_wave_101)
	_run_test("test_g5_debug_telemetry_reports_all_section_20_fields_without_leaking_stage", _test_g5_debug_telemetry_reports_all_section_20_fields_without_leaking_stage)

	# Group H: Default Gameplay Flow Phase 8D Integration (Tests A-G)
	_run_test("test_h1_default_wave_1_flow_uses_phase8d_tb_200", _test_h1_default_wave_1_flow_uses_phase8d_tb_200)
	_run_test("test_h2_default_wave_1_spawned_enemies_have_valid_phase8d_metadata", _test_h2_default_wave_1_spawned_enemies_have_valid_phase8d_metadata)
	_run_test("test_h3_benteng_preview_and_active_battle_strictly_synchronized", _test_h3_benteng_preview_and_active_battle_strictly_synchronized)
	_run_test("test_h4_default_wave_10_flow_uses_skeleton_tb_400_and_pending_dullahan", _test_h4_default_wave_10_flow_uses_skeleton_tb_400_and_pending_dullahan)
	_run_test("test_h5_default_wave_10_dullahan_delayed_spawn_triggers_once_at_lte_200", _test_h5_default_wave_10_dullahan_delayed_spawn_triggers_once_at_lte_200)
	_run_test("test_h6_default_phase8d_battle_produces_zero_legacy_enemy_types", _test_h6_default_phase8d_battle_produces_zero_legacy_enemy_types)
	_run_test("test_h7_debug_telemetry_strictly_matches_active_default_battle", _test_h7_debug_telemetry_strictly_matches_active_default_battle)

	print("=== PHASE 8D SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _run_test(test_name: String, fn: Callable) -> void:
	var ok: bool = bool(fn.call())
	if ok:
		_passed += 1
		print("[PASS] %s" % test_name)
	else:
		_failed += 1
		printerr("[FAIL] %s" % test_name)


# ==============================================================================
# GROUP A: THREAT BUDGET FORMULA, WAVE 1..100 & TC AUTHORITY
# ==============================================================================

func _test_a1_threat_budget_locked_formula_anchors() -> bool:
	var anchors: Dictionary = {
		1: 200.0,
		5: 200.0,
		6: 400.0,
		10: 400.0,
		11: 600.0,
		15: 600.0,
		16: 800.0,
		20: 800.0,
		50: 2000.0,
		95: 3800.0,
		96: 4000.0,
		100: 4000.0
	}
	for w in anchors:
		var got: float = WaveGenerator.calculate_phase8_threat_budget(int(w))
		var expected: float = float(anchors[w])
		if not is_equal_approx(got, expected):
			printerr("Wave %d budget mismatch: got %.1f expected %.1f" % [int(w), got, expected])
			return false

	# Verifikasi seluruh Wave 1..100 konsisten dengan ceil(w / 5) * 200 dan non-decreasing
	var prev: float = 0.0
	for w in range(1, 101):
		var expected_w: float = float(int(ceil(float(w) / 5.0))) * 200.0
		var got_w: float = WaveGenerator.calculate_phase8_threat_budget(w)
		if not is_equal_approx(got_w, expected_w) or got_w < prev:
			return false
		prev = got_w
	return true


func _test_a2_wave_1_to_100_valid_and_wave_0_101_rejected() -> bool:
	var wg := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()

	if WaveGenerator.is_valid_mvp_wave(0) or WaveGenerator.is_valid_mvp_wave(-3) or WaveGenerator.is_valid_mvp_wave(101):
		return false
	if not WaveGenerator.is_valid_mvp_wave(1) or not WaveGenerator.is_valid_mvp_wave(100):
		return false
	if WaveGenerator.calculate_phase8_threat_budget(0) != 0.0:
		return false
	if WaveGenerator.calculate_phase8_threat_budget(101) != 0.0:
		return false
	if wg.generate_phase8_wave(0, 123, reg) != null:
		return false
	if wg.generate_phase8_wave(101, 123, reg) != null:
		return false

	# Wave 1 dan Wave 100 valid
	var w1 := wg.generate_phase8_wave(1, 123, reg)
	var w100 := wg.generate_phase8_wave(100, 123, reg)
	if w1 == null or w100 == null:
		return false
	if not bool(w1.validate().get("valid", false)) or not bool(w100.validate().get("valid", false)):
		return false
	if not is_equal_approx(w100.threat_budget, 4000.0):
		return false
	if not w100.has_boss() or w100.boss_ref != Phase8BMonsterCatalog.ID_BOSS_DULLAHAN:
		return false
	return true


func _test_a3_all_11_monster_tc_match_phase8b_authority() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var expected_tc: Dictionary = {
		Phase8BMonsterCatalog.ID_GOBLIN: 1.0,
		Phase8BMonsterCatalog.ID_SKELETON: 1.5,
		Phase8BMonsterCatalog.ID_ORC: 3.0,
		Phase8BMonsterCatalog.ID_GOLEM: 6.0,
		Phase8BMonsterCatalog.ID_BAT: 1.5,
		Phase8BMonsterCatalog.ID_GOBLIN_WARLORD: 4.0,
		Phase8BMonsterCatalog.ID_SKELETON_KNIGHT: 6.0,
		Phase8BMonsterCatalog.ID_ORC_BERSERKER: 7.5,
		Phase8BMonsterCatalog.ID_CRYSTAL_GOLEM: 12.0,
		Phase8BMonsterCatalog.ID_BLOODWING_BAT: 5.0
	}
	if reg.get_all_enemy_ids().size() != 10 or reg.get_all_boss_ids().size() != 1:
		return false

	for eid in expected_tc:
		var e: EnemyContentData = reg.get_enemy(eid)
		if e == null or not is_equal_approx(e.threat_cost, float(expected_tc[eid])):
			printerr("TC mismatch for %s" % eid)
			return false
		var eg := EnemyGroup.from_enemy_content("test_%s" % eid, e, 4)
		if not is_equal_approx(eg.threat_cost_per_unit, float(expected_tc[eid])):
			return false
		if not is_equal_approx(eg.get_remaining_threat(), 4.0 * float(expected_tc[eid])):
			return false

	var boss: BossContentData = reg.get_boss(Phase8BMonsterCatalog.ID_BOSS_DULLAHAN)
	if boss == null or not boss.outside_threat_budget or not is_equal_approx(boss.threat_cost, 0.0):
		return false
	var boss_eg := EnemyGroup.from_boss_content("test_dullahan", boss)
	if not boss_eg.outside_threat_budget or not is_equal_approx(boss_eg.get_remaining_threat(), 0.0):
		return false
	return true


# ==============================================================================
# GROUP B: ONE-FAMILY-PER-WAVE, 90/10 COMPOSITION & REMAINDER HANDLING
# ==============================================================================

func _test_b1_one_family_per_wave_enforced_across_1_to_100() -> bool:
	var wg := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()

	for seed_val in [101, 2025]:
		for w in range(1, 101):
			var wc := wg.generate_phase8_wave(w, seed_val, reg)
			if wc == null:
				return false
			if not MonsterTaxonomy.is_active_family(wc.family_id):
				return false
			if wc.family_id == "dragon":
				return false
			var seen_families: Dictionary = {}
			for entry in wc.enemy_composition:
				var e: EnemyContentData = reg.get_enemy(str(entry.get("enemy_id", "")))
				if e == null:
					return false
				if e.monster_type == "DRAGON":
					return false
				seen_families[e.family_id] = true
			if seen_families.size() != 1 or not seen_families.has(wc.family_id):
				printerr("Wave %d mixed or mismatched family" % w)
				return false
	return true


func _test_b2_composition_90_basic_10_elite_by_tc_all_5_families() -> bool:
	var wg := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()

	for fam in MonsterTaxonomy.ACTIVE_FAMILIES:
		var basics: Array = reg.get_enemies_by_family(fam, MonsterTaxonomy.CLASS_BASIC)
		var elites: Array = reg.get_enemies_by_family(fam, MonsterTaxonomy.CLASS_ELITE)
		var b_tc: float = (basics[0] as EnemyContentData).threat_cost
		var e_tc: float = (elites[0] as EnemyContentData).threat_cost

		for w in [1, 7, 51, 99]:
			var cfg := {"wave_family_overrides": {w: fam}}
			var wc := wg.generate_phase8_wave(w, 777, reg, cfg)
			if wc == null or wc.family_id != fam:
				return false

			var tb: float = WaveGenerator.calculate_phase8_threat_budget(w)
			var expected_basic: int = int(floor((tb * 0.90) / b_tc))
			var expected_elite: int = int(floor((tb * 0.10) / e_tc))

			var actual_basic: int = 0
			var actual_elite: int = 0
			for entry in wc.enemy_composition:
				var e: EnemyContentData = reg.get_enemy(str(entry.get("enemy_id", "")))
				var cnt: int = int(entry.get("count", 0))
				if cnt <= 0:
					return false
				if e.monster_class == MonsterTaxonomy.CLASS_BASIC:
					actual_basic += cnt
				elif e.monster_class == MonsterTaxonomy.CLASS_ELITE:
					actual_elite += cnt

			if actual_basic != expected_basic or actual_elite != expected_elite:
				printerr("90/10 mismatch for %s W%d: got B=%d E=%d expected B=%d E=%d" % [fam, w, actual_basic, actual_elite, expected_basic, expected_elite])
				return false

			var basic_threat: float = float(actual_basic) * b_tc
			var elite_threat: float = float(actual_elite) * e_tc
			if basic_threat > tb * 0.90 + 0.0001 or elite_threat > tb * 0.10 + 0.0001:
				return false
	return true


func _test_b3_remainder_rounding_deterministic_and_used_threat_matches_live_tc() -> bool:
	var wg := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()

	# Orc Wave 1 (TB=200): Basic 180/3.0=60 (180.0), Elite 20/7.5=2 (15.0) => Used=195.0, Remainder=5.0
	var wc_orc := wg.generate_phase8_wave(1, 55, reg, {"wave_family_overrides": {1: MonsterTaxonomy.FAMILY_ORC}})
	var ctx_orc := wg.build_battle_runtime_context(wc_orc, reg, 55)
	var live_tc: float = CombatEngine.calculate_remaining_threat(ctx_orc.get("enemy_groups", []))

	if not is_equal_approx(float(wc_orc.metadata.get("used_threat", -1.0)), 195.0):
		return false
	if not is_equal_approx(float(wc_orc.metadata.get("remainder_threat", -1.0)), 5.0):
		return false
	if not is_equal_approx(live_tc, 195.0):
		return false
	if not is_equal_approx(float(ctx_orc.get("used_threat", -1.0)), live_tc):
		return false
	if not is_equal_approx(float(ctx_orc.get("remainder_threat", -1.0)), 5.0):
		return false

	# Skeleton Wave 10 (TB=400): Basic 360/1.5=240 (360.0), Elite 40/6.0=6 (36.0) => Used=396.0, Remainder=4.0
	var wc_sk := wg.generate_phase8_wave(10, 55, reg)
	var ctx_sk := wg.build_battle_runtime_context(wc_sk, reg, 55)
	var live_sk: float = CombatEngine.calculate_remaining_threat(ctx_sk.get("enemy_groups", []))
	if not is_equal_approx(live_sk, 396.0) or not is_equal_approx(float(ctx_sk.get("remainder_threat", -1.0)), 4.0):
		return false
	return true


func _test_b4_data_driven_family_selection_config_rejects_dragon_and_invalid() -> bool:
	var wg := WaveGenerator.new()
	var bad_cfg := {
		"active_families": ["dragon", "invalid_family", "orc"],
		"wave_family_overrides": {3: "dragon", 4: "golem"},
		"stage_family_pools": {1: ["dragon", "bat"]}
	}
	# Wave 3 override "dragon" diabaikan, jatuh ke stage_family_pools[1] -> "bat"
	if wg.select_wave_family(3, 42, bad_cfg) != MonsterTaxonomy.FAMILY_BAT:
		return false
	# Wave 4 override "golem" valid
	if wg.select_wave_family(4, 42, bad_cfg) != MonsterTaxonomy.FAMILY_GOLEM:
		return false
	# Wave 11 (Stage 2, tanpa stage pool) jatuh ke active_families valid -> "orc"
	if wg.select_wave_family(11, 42, bad_cfg) != MonsterTaxonomy.FAMILY_ORC:
		return false
	# Boss Wave 10 tetap Skeleton
	if wg.select_wave_family(10, 42, bad_cfg) != MonsterTaxonomy.FAMILY_SKELETON:
		return false
	return true


# ==============================================================================
# GROUP C: BOSS WAVE, OUTSIDE BUDGET, DELAYED SPAWN & DULLAHAN MECHANICS
# ==============================================================================

func _test_c1_boss_wave_every_multiple_of_10_and_non_boss_waves() -> bool:
	var wg := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()

	for w in [10, 20, 30, 40, 50, 60, 70, 80, 90, 100]:
		if not WaveGenerator.is_boss_wave(w):
			return false
		var wc := wg.generate_phase8_wave(w, 999, reg)
		if wc == null or not wc.has_boss() or wc.boss_ref != Phase8BMonsterCatalog.ID_BOSS_DULLAHAN or wc.boss_count != 1:
			return false
		if wc.family_id != MonsterTaxonomy.FAMILY_SKELETON:
			return false

	for w in [1, 5, 9, 11, 19, 49, 51, 99]:
		if WaveGenerator.is_boss_wave(w):
			return false
		var wc := wg.generate_phase8_wave(w, 999, reg)
		if wc == null or wc.has_boss() or not wc.boss_ref.is_empty() or wc.boss_count != 0:
			return false
	return true


func _test_c2_boss_outside_threat_budget_and_not_spawned_at_battle_start() -> bool:
	var wg := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()

	for w in [10, 100]:
		var wc := wg.generate_phase8_wave(w, 1234, reg)
		var ctx := wg.build_battle_runtime_context(wc, reg, 1234)
		var groups: Array = ctx.get("enemy_groups", [])

		# Boss TIDAK boleh ada di enemy_groups saat battle dimulai
		for g in groups:
			var eg: EnemyGroup = g as EnemyGroup
			if eg.is_boss or eg.monster_class == MonsterTaxonomy.CLASS_BOSS:
				return false
		if ctx.get("pending_boss", null) == null:
			return false
		if bool(ctx.get("boss_spawned", true)):
			return false
		if str(ctx.get("boss_status", "")) != "PENDING":
			return false

		# Regular monsters menggunakan 90/10 penuh dari Threat Budget (tidak dipotong oleh Boss)
		var tb: float = WaveGenerator.calculate_phase8_threat_budget(w)
		var expected_basic: int = int(floor((tb * 0.90) / 1.5))
		var expected_elite: int = int(floor((tb * 0.10) / 6.0))
		if int(ctx.get("basic_count", 0)) != expected_basic or int(ctx.get("elite_count", 0)) != expected_elite:
			return false
		var expected_used: float = float(expected_basic) * 1.5 + float(expected_elite) * 6.0
		if not is_equal_approx(float(ctx.get("used_threat", 0.0)), expected_used):
			return false
	return true


func _test_c3_boss_delayed_spawn_triggers_once_at_lte_50pct_live_regular_threat() -> bool:
	var wg := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var engine := CombatEngine.new()

	# Wave 10: Threat Budget = 400.0 -> Boss threshold = 200.0
	var wc := wg.generate_phase8_wave(10, 42, reg)
	var ctx := wg.build_battle_runtime_context(wc, reg, 42)
	var groups: Array = ctx["enemy_groups"]
	var fort := FortressModel.new(5000, 40)

	var battle_ctx: Dictionary = {
		"enemy_groups": groups,
		"deployments": [],
		"party_heroes": [],
		"fortress": fort,
		"pending_boss": ctx["pending_boss"],
		"boss_spawned": false,
		"boss_lane": ctx["boss_lane"],
		"boss_approach_distance": ctx["boss_approach_distance"],
		"initial_threat_budget": ctx["initial_threat_budget"],
		"boss_spawn_threshold_ratio": 0.50,
		"battle_seed": 42
	}

	# 1. Jalankan 5 tick tanpa membunuh musuh -> Boss TIDAK BOLEH spawn meski waktu berlalu!
	for t in range(5):
		var s := engine.step_simulation_tick(t, battle_ctx)
		if bool(s.get("boss_spawned", false)) or bool(s.get("boss_spawned_now", false)):
			printerr("Boss spawned prematurely on elapsed time at tick %d" % (t + 1))
			return false

	# 2. Kurangi regular threat hingga 201.0 (> 200.0) -> Boss BELUM boleh spawn
	var need_to_remove: float = CombatEngine.calculate_remaining_threat(groups) - 201.0
	for g in groups:
		var eg: EnemyGroup = g as EnemyGroup
		while need_to_remove >= eg.threat_cost_per_unit and eg.quantity > 0:
			eg.apply_damage(eg.base_hp_per_unit)
			need_to_remove -= eg.threat_cost_per_unit

	var rem_above: float = CombatEngine.calculate_remaining_threat(groups)
	if rem_above <= 200.0:
		return false
	var s_above := engine.step_simulation_tick(5, battle_ctx)
	if bool(s_above.get("boss_spawned", false)):
		return false

	# 3. Bunuh sedikit lagi hingga remaining regular threat <= 200.0 -> Boss HARUS spawn tepat 1x!
	for g in groups:
		var eg: EnemyGroup = g as EnemyGroup
		if eg.quantity > 0 and CombatEngine.calculate_remaining_threat(groups) > 200.0:
			eg.apply_damage(eg.base_hp_per_unit * 2)
			break

	var rem_at_or_below: float = CombatEngine.calculate_remaining_threat(groups)
	if rem_at_or_below > 200.0:
		return false

	var s_trigger := engine.step_simulation_tick(6, battle_ctx)
	if not bool(s_trigger.get("boss_spawned_now", false)) or not bool(s_trigger.get("boss_spawned", false)):
		return false
	if str(s_trigger.get("boss_status", "")) != "ACTIVE":
		return false

	# Verifikasi Boss berada di North Approach (tactical_zone == 0, OUTER_FIELD, valid lane)
	var boss_count: int = 0
	for g in groups:
		var eg: EnemyGroup = g as EnemyGroup
		if eg.is_boss and eg.content_id == Phase8BMonsterCatalog.ID_BOSS_DULLAHAN:
			boss_count += 1
			if eg.current_zone != BattlefieldZone.ZONE_OUTER_FIELD or eg.tactical_zone != 0:
				return false
			if not EnemyGroup.is_valid_lane(eg.lane):
				return false
	if boss_count != 1:
		return false

	# 4. Bunuh semua regular monster lagi -> Boss TIDAK BOLEH spawn kedua kalinya!
	for g in groups:
		var eg: EnemyGroup = g as EnemyGroup
		if not eg.is_boss:
			eg.apply_damage(eg.current_hp_pool)

	var s_after := engine.step_simulation_tick(7, battle_ctx)
	if bool(s_after.get("boss_spawned_now", false)):
		return false

	var final_boss_count: int = 0
	for g in groups:
		if (g as EnemyGroup).is_boss:
			final_boss_count += 1
	return final_boss_count == 1


func _test_c4_dullahan_phase8b_mechanics_preserved_in_phase8d_runtime() -> bool:
	var wg := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var wc := wg.generate_phase8_wave(20, 88, reg)
	var ctx := wg.build_battle_runtime_context(wc, reg, 88)
	var pending: BossContentData = ctx["pending_boss"] as BossContentData
	if pending == null:
		return false

	var dullahan := EnemyGroup.from_boss_content("boss_dullahan_rt", pending, BattlefieldZone.ZONE_OUTER_FIELD, EnemyGroup.LANE_CENTER, 2)
	var sk_basic := EnemyGroup.from_enemy_content("sk_b", reg.get_enemy(Phase8BMonsterCatalog.ID_SKELETON), 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var sk_elite := EnemyGroup.from_enemy_content("sk_e", reg.get_enemy(Phase8BMonsterCatalog.ID_SKELETON_KNIGHT), 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var orc_basic := EnemyGroup.from_enemy_content("orc_b", reg.get_enemy(Phase8BMonsterCatalog.ID_ORC), 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)

	# 1. Exact locked Phase 8B Dullahan stats
	if dullahan.base_hp_per_unit != 800 or dullahan.base_atk_per_unit != 32 or dullahan.base_def_per_unit != 18 \
		or dullahan.base_mdef_per_unit != 14 or not is_equal_approx(dullahan.base_aspd, 0.85) \
		or dullahan.attack_range != 2 or dullahan.move_speed_ticks != 2:
		return false

	# 2. Skeleton Aura (+10% DEF to Skeleton Basic & Skeleton Knight only; not self, not Orc)
	dullahan.current_zone = BattlefieldZone.ZONE_CENTER_APPROACH
	dullahan.tactical_zone = 2
	var all_groups: Array = [dullahan, sk_basic, sk_elite, orc_basic]
	var sk_b_eff := sk_basic.get_effective_combat_stats(all_groups)
	var sk_e_eff := sk_elite.get_effective_combat_stats(all_groups)
	var orc_eff := orc_basic.get_effective_combat_stats(all_groups)
	var dul_eff := dullahan.get_effective_combat_stats(all_groups)
	if not is_equal_approx(float(sk_b_eff["def_multiplier"]), 1.10):
		return false
	if not is_equal_approx(float(sk_e_eff["def_multiplier"]), 1.10) or int(sk_e_eff["def"]) != int(round(9.0 * 1.10)):
		return false
	if not is_equal_approx(float(orc_eff["def_multiplier"]), 1.0) or not is_equal_approx(float(dul_eff["def_multiplier"]), 1.0):
		return false

	# 3. Phase 2 (< 50% HP: +25% ATK, +15% ASPD)
	var p2_res := dullahan.apply_damage_with_mechanics(450, 77, 1) # HP 350 < 400
	if not bool(p2_res.get("phase_2_triggered_now", false)) or not dullahan.phase_2_activated:
		return false
	var dul_p2 := dullahan.get_effective_combat_stats(all_groups)
	if int(dul_p2["atk"]) != int(round(32.0 * 1.25)) or not is_equal_approx(float(dul_p2["aspd"]), snappedf(0.85 * 1.15, 0.001)):
		return false

	# 4. Resurrection 1x -> 50% Max HP (400), second lethal hit -> permanent defeat
	var r1 := dullahan.apply_damage_with_mechanics(999, 77, 2)
	if not bool(r1.get("resurrected", false)) or dullahan.current_hp_pool != 400 or dullahan.is_defeated():
		return false
	var r2 := dullahan.apply_damage_with_mechanics(999, 77, 3)
	if bool(r2.get("resurrected", true)) or not bool(r2.get("defeated", false)) or not dullahan.is_defeated():
		return false
	return true


# ==============================================================================
# GROUP D: HIDDEN STAGE PROGRESSION (INTERNAL ONLY)
# ==============================================================================

func _test_d1_hidden_stage_mapping_1_to_10_for_waves_1_to_100() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var reg_res := ProgressionStageData.register_default_hidden_stages(reg, true)
	if not bool(reg_res.get("success", false)) or int(reg_res.get("registered_count", 0)) != 10:
		return false

	for w in range(1, 101):
		var expected_stage: int = int(ceil(float(w) / 10.0))
		if WaveGenerator.get_hidden_stage_number(w) != expected_stage:
			return false
		var st := reg.get_stage_for_wave(w)
		if st == null or st.get_stage_number() != expected_stage:
			return false
		if not st.is_hidden_from_player:
			return false

	# Spot check boundary transitions
	if WaveGenerator.get_hidden_stage_number(1) != 1 or WaveGenerator.get_hidden_stage_number(10) != 1:
		return false
	if WaveGenerator.get_hidden_stage_number(11) != 2 or WaveGenerator.get_hidden_stage_number(20) != 2:
		return false
	if WaveGenerator.get_hidden_stage_number(91) != 10 or WaveGenerator.get_hidden_stage_number(100) != 10:
		return false
	if WaveGenerator.get_hidden_stage_number(0) != -1 or WaveGenerator.get_hidden_stage_number(101) != -1:
		return false
	return true


func _test_d2_hidden_stage_never_exposed_to_player_facing_data_or_ui() -> bool:
	var wg := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	ProgressionStageData.register_default_hidden_stages(reg, true)

	for w in [1, 10, 25, 100]:
		var st := reg.get_stage_for_wave(w)
		if st == null or not st.get_player_facing_metadata().is_empty():
			return false
		var wc := wg.generate_phase8_wave(w, 42, reg)
		var prev_str: String = JSON.stringify(wc.preview_metadata).to_lower()
		if "stage" in prev_str:
			return false

	# Cek Coordinator player-facing intel + PrototypeDebugView player-facing labels
	var coord := GameCoordinator.new()
	coord.start_new_session("test_p8d_hidden", 42)
	var intel := coord.get_next_wave_intel()
	if "stage" in JSON.stringify(intel).to_lower():
		return false

	var ctrl := GameController.new()
	ctrl.coordinator = coord
	var view := PrototypeDebugView.new()
	root.add_child(view)
	view.setup(coord, ctrl)
	var benteng_txt: String = view.get_benteng_next_wave_text().to_lower()
	var header_txt: String = view.get_header_summary_text().to_lower()
	root.remove_child(view)
	view.free()
	ctrl.free()
	if "stage" in benteng_txt or "stage" in header_txt:
		return false
	return true


# ==============================================================================
# GROUP E: DETERMINISM & SEEDED RANDOMIZATION
# ==============================================================================

func _test_e1_same_wave_same_seed_identical_composition_lanes_arrival() -> bool:
	var wg := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()

	for w in [1, 7, 10, 33, 50, 100]:
		var a := wg.generate_phase8_wave(w, 98765, reg)
		var b := wg.generate_phase8_wave(w, 98765, reg)
		if a == null or b == null:
			return false
		if a.to_dictionary() != b.to_dictionary():
			printerr("Determinism mismatch on wave %d" % w)
			return false

		var ctx_a := wg.build_battle_runtime_context(a, reg, 98765)
		var ctx_b := wg.build_battle_runtime_context(b, reg, 98765)
		var ga: Array = ctx_a["enemy_groups"]
		var gb: Array = ctx_b["enemy_groups"]
		if ga.size() != gb.size():
			return false
		for i in range(ga.size()):
			if (ga[i] as EnemyGroup).to_dictionary() != (gb[i] as EnemyGroup).to_dictionary():
				return false
	return true


func _test_e2_different_seeds_vary_safely_within_all_invariants() -> bool:
	var wg := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()

	var seen_families: Dictionary = {}
	var seen_lane_patterns: Dictionary = {}
	for s in range(1, 35):
		var wc := wg.generate_phase8_wave(7, s * 137, reg)
		if wc == null or not bool(wc.validate().get("valid", false)):
			return false
		if not MonsterTaxonomy.is_active_family(wc.family_id):
			return false
		seen_families[wc.family_id] = true
		seen_lane_patterns[JSON.stringify(wc.metadata.get("lane_distribution", {}))] = true

		# Invarian budget & 90/10 tidak pernah dilanggar oleh seed apapun
		if float(wc.metadata.get("used_threat", 0.0)) > wc.threat_budget + 0.0001:
			return false
		if float(wc.metadata.get("elite_threat_used", 0.0)) > wc.threat_budget * 0.10 + 0.0001:
			return false
		if wc.has_boss():
			return false

	return seen_families.size() >= 2 and seen_lane_patterns.size() >= 2


# ==============================================================================
# GROUP F: LANE DISTRIBUTION & ARRIVAL TIMING
# ==============================================================================

func _test_f1_lane_distribution_left_center_right_valid_and_no_defense_zone_spawn() -> bool:
	var wg := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()

	for w in [1, 6, 10, 25, 50, 75, 100]:
		var wc := wg.generate_phase8_wave(w, 321 + w, reg)
		var ctx := wg.build_battle_runtime_context(wc, reg, 321 + w)
		var groups: Array = ctx["enemy_groups"]
		if groups.is_empty():
			return false

		var lane_sum: int = 0
		for g in groups:
			var eg: EnemyGroup = g as EnemyGroup
			if not (eg.lane in [EnemyGroup.LANE_LEFT, EnemyGroup.LANE_CENTER, EnemyGroup.LANE_RIGHT]):
				return false
			# TIDAK PERNAH spawn langsung di player defense zones (1..6)
			if eg.current_zone != BattlefieldZone.ZONE_OUTER_FIELD or eg.tactical_zone != 0:
				return false
			if eg.approach_distance < 1:
				return false
			lane_sum += eg.quantity

		var expected_total: int = int(wc.metadata.get("basic_count", 0)) + int(wc.metadata.get("elite_count", 0))
		if lane_sum != expected_total:
			printerr("Lane conservation mismatch on W%d: %d != %d" % [w, lane_sum, expected_total])
			return false
	return true


func _test_f2_arrival_timing_separated_from_wave_creation_and_ticks_in_combat_engine() -> bool:
	var wg := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var engine := CombatEngine.new()

	var cfg := {
		"wave_family_overrides": {1: MonsterTaxonomy.FAMILY_GOBLIN},
		"base_approach_distance": 2,
		"elite_arrival_delay_ticks": 2,
		"lane_stagger_max_ticks": 0
	}
	var wc := wg.generate_phase8_wave(1, 500, reg, cfg)
	if not wc.arrival_timing.has("lane_schedule"):
		return false

	var ctx := wg.build_battle_runtime_context(wc, reg, 500, cfg)
	var groups: Array = ctx["enemy_groups"]
	var elite_group: EnemyGroup = null
	var basic_group: EnemyGroup = null
	for g in groups:
		var eg: EnemyGroup = g as EnemyGroup
		if eg.monster_class == MonsterTaxonomy.CLASS_ELITE and elite_group == null:
			elite_group = eg
		elif eg.monster_class == MonsterTaxonomy.CLASS_BASIC and basic_group == null:
			basic_group = eg
	if elite_group == null or basic_group == null:
		return false
	if elite_group.arrival_delay_ticks != 2 or basic_group.arrival_delay_ticks != 0:
		return false
	if elite_group.tactical_zone != 0 or basic_group.tactical_zone != 0:
		return false

	var fort := FortressModel.new(5000, 40)
	var b_ctx: Dictionary = {
		"enemy_groups": [basic_group, elite_group],
		"deployments": [],
		"party_heroes": [],
		"fortress": fort,
		"battle_seed": 500
	}

	# Tick 1: basic mendekat (approach 2->1), elite menunggu delay (delay 2->1, approach tetap 2)
	var r1 := engine.step_simulation_tick(0, b_ctx)
	if basic_group.approach_distance != 1 or elite_group.approach_distance != 2 or elite_group.arrival_delay_ticks != 1:
		return false
	var saw_pending_event: bool = false
	for ev in r1.get("events", []):
		if str(ev.get("type", "")) == "ENEMY_ARRIVAL_PENDING" and str(ev.get("group_id", "")) == elite_group.group_id:
			saw_pending_event = true
	if not saw_pending_event:
		return false

	# Tick 2 & 3: basic masuk Front Zone (tactical_zone 1..3), elite baru mulai approach setelah delay habis
	engine.step_simulation_tick(1, b_ctx)
	engine.step_simulation_tick(2, b_ctx)
	if not (basic_group.tactical_zone in [1, 2, 3]):
		return false
	if elite_group.tactical_zone != 0 or elite_group.arrival_delay_ticks != 0 or elite_group.approach_distance != 1:
		return false
	return true


# ==============================================================================
# GROUP G: FULL 100-WAVE REGISTRY, DAY != WAVE, COORDINATOR RUNTIME & TELEMETRY
# ==============================================================================

func _test_g1_populate_phase8d_registry_100_waves_and_10_stages_passes_validate_all() -> bool:
	var wg := WaveGenerator.new()
	var reg := ContentRegistry.new()
	var pop_res := wg.populate_phase8d_registry(reg, 2026, {}, true)
	if not bool(pop_res.get("success", false)):
		printerr("populate_phase8d_registry errors: %s" % str(pop_res.get("errors", [])))
		return false
	if int(pop_res.get("waves_registered", 0)) != 100 or int(pop_res.get("stages_registered", 0)) != 10:
		return false
	var val: Dictionary = reg.validate_all(true)
	if not bool(val.get("valid", false)):
		return false
	var counts: Dictionary = val.get("counts", {})
	if int(counts.get("enemies", 0)) != 10 or int(counts.get("bosses", 0)) != 1 \
		or int(counts.get("waves", 0)) != 100 or int(counts.get("progression_stages", 0)) != 10:
		return false
	return true


func _test_g2_day_remains_decoupled_from_wave_scheduler() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_day_wave", 77)
	if coord.get_current_day() != 1 or coord.get_current_state().current_wave != 1 or coord.get_days_until_wave() != 3:
		return false

	var d1 := coord.next_day()
	if not bool(d1.get("success", false)):
		return false
	if coord.get_current_day() != 2 or coord.get_current_state().current_wave != 1 or coord.get_days_until_wave() != 2:
		return false

	var d2 := coord.next_day()
	if not bool(d2.get("success", false)):
		return false
	if coord.get_current_day() != 3 or coord.get_current_state().current_wave != 1 or coord.get_days_until_wave() != 1:
		return false

	var d3 := coord.next_day()
	if not bool(d3.get("wave_arrived", false)):
		return false
	if coord.get_current_day() != 4 or coord.get_current_state().current_wave != 1 or coord.get_days_until_wave() != 0:
		return false
	return true


func _test_g3_coordinator_phase8d_boss_battle_end_to_end_and_classified_rewards() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_p8d_boss_e2e", 42)
	coord._current_wave_num = 10
	coord.inspect_wave()
	coord.start_battle(false)

	var init_res := coord.init_phase8d_battlefield(10, 42)
	if not bool(init_res.get("success", false)):
		return false

	var expected_basic: int = int(init_res.get("basic_count", 0))
	var expected_elite: int = int(init_res.get("elite_count", 0))
	if expected_basic != 240 or expected_elite != 6:
		return false

	# Simulasikan seluruh regular monster dikalahkan pada runtime -> memicu Dullahan spawn!
	for g in coord.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		while not eg.is_defeated():
			eg.apply_damage(eg.base_hp_per_unit)

	# Step 1: Boss Dullahan spawn (battle belum selesai karena Boss baru muncul!)
	coord.step_simulation()
	if coord.is_battle_finished():
		printerr("Battle finished before Boss Dullahan was defeated")
		return false
	var boss_eg: EnemyGroup = null
	for g in coord.get_battle_enemy_groups():
		if (g as EnemyGroup).is_boss:
			boss_eg = g as EnemyGroup
			break
	if boss_eg == null or boss_eg.content_id != Phase8BMonsterCatalog.ID_BOSS_DULLAHAN:
		return false

	# Kematian pertama Dullahan -> bangkit 1x (50% HP), battle tetap belum selesai
	var r1 := boss_eg.apply_damage_with_mechanics(1200, 42, 10)
	if not bool(r1.get("resurrected", false)) or boss_eg.is_defeated():
		return false
	coord.step_simulation()
	if coord.is_battle_finished():
		return false

	# Kematian permanen ke-2 Dullahan -> battle VICTORY dengan reward terklasifikasi
	var r2 := boss_eg.apply_damage_with_mechanics(1200, 42, 11)
	if not bool(r2.get("defeated", false)) or not boss_eg.is_defeated():
		return false
	coord.step_simulation()
	if not coord.is_battle_finished() or not coord.is_battle_victory():
		return false

	var snap := coord.get_current_state()
	var res: Dictionary = snap.last_battle_result
	var cores_by_cls: Dictionary = res.get("monster_cores_by_class", {})
	var mats_by_id: Dictionary = res.get("monster_materials_by_id", {})
	var total_expected_cores: int = expected_basic + expected_elite + 1

	if int(res.get("loot_monster_core", -1)) != total_expected_cores:
		return false
	if int(cores_by_cls.get(MonsterTaxonomy.CORE_BASIC, 0)) != expected_basic:
		return false
	if int(cores_by_cls.get(MonsterTaxonomy.CORE_ELITE, 0)) != expected_elite:
		return false
	if int(cores_by_cls.get(MonsterTaxonomy.CORE_BOSS, 0)) != 1:
		return false
	# Monster Material terpisah dari Monster Core
	if int(mats_by_id.get("material.skeleton_bone", 0)) != expected_basic:
		return false
	if int(mats_by_id.get("material.skeleton_knight_plate", 0)) != expected_elite:
		return false
	if int(mats_by_id.get("material.dullahan_reins", 0)) != 1:
		return false
	return true


func _test_g4_wave_100_boundary_does_not_generate_wave_101() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_w100_cap", 100)
	coord._current_wave_num = 100

	var w100 := coord.get_phase8d_wave_content(100, 100)
	if w100 == null or not is_equal_approx(w100.threat_budget, 4000.0) or not w100.has_boss():
		return false
	var st10 := coord.get_hidden_stage_for_wave(100)
	if st10 == null or st10.get_stage_number() != 10:
		return false

	# Jalankan siklus singkat Wave 100 -> RESULT -> proceed_from_result()
	coord.inspect_wave()
	coord.start_battle(false)
	coord.init_phase8d_battlefield(100, 100)
	for g in coord.get_battle_enemy_groups():
		var eg_w100: EnemyGroup = g as EnemyGroup
		while not eg_w100.is_defeated():
			eg_w100.apply_damage(eg_w100.base_hp_per_unit)
	coord.step_simulation() # Spawn Boss
	for g in coord.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		if eg.is_boss:
			eg.apply_damage_with_mechanics(2000, 100, 1)
			eg.apply_damage_with_mechanics(2000, 100, 2)
	coord.step_simulation() # Victory -> RESULT
	var ok_proceed: bool = coord.proceed_from_result()
	if not ok_proceed:
		return false
	# Wave TIDAK boleh menjadi 101
	if coord.get_current_state().current_wave != 100:
		printerr("Wave exceeded MVP max 100: got %d" % coord.get_current_state().current_wave)
		return false
	return true


func _test_g5_debug_telemetry_reports_all_section_20_fields_without_leaking_stage() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_p8d_telemetry", 515)
	coord._current_wave_num = 10
	coord.inspect_wave()
	coord.start_battle(false)
	coord.init_phase8d_battlefield(10, 515)

	var tel: Dictionary = coord.get_wave_debug_telemetry()
	if int(tel.get("wave", 0)) != 10:
		return false
	if not is_equal_approx(float(tel.get("threat_budget", 0.0)), 400.0):
		return false
	if not is_equal_approx(float(tel.get("used_threat", 0.0)), 396.0):
		return false
	if not is_equal_approx(float(tel.get("remaining_threat", 0.0)), 396.0):
		return false
	if str(tel.get("family", "")) != MonsterTaxonomy.FAMILY_SKELETON:
		return false
	if int(tel.get("basic_count", 0)) != 240 or int(tel.get("elite_count", 0)) != 6:
		return false
	if str(tel.get("boss_status", "")) != "PENDING":
		return false
	if int(tel.get("seed", 0)) != 515:
		return false
	var lanes: Dictionary = tel.get("lane_distribution", {})
	if int(lanes.get("LEFT", 0)) + int(lanes.get("CENTER", 0)) + int(lanes.get("RIGHT", 0)) != 246:
		return false

	# Verifikasi label Debug di PrototypeDebugView memuat seluruh field Section 20 dan tidak membocorkan "Stage"
	var ctrl := GameController.new()
	ctrl.coordinator = coord
	var view := PrototypeDebugView.new()
	root.add_child(view)
	view.setup(coord, ctrl)
	var dbg_txt: String = view.get_debug_wave_telemetry_text()
	root.remove_child(view)
	view.free()
	ctrl.free()

	var ok_txt: bool = ("Wave: 10" in dbg_txt) \
		and ("Threat Budget: 400" in dbg_txt) \
		and ("Used Threat: 396.0" in dbg_txt) \
		and ("Remaining Threat: 396.0" in dbg_txt) \
		and ("Family: skeleton" in dbg_txt) \
		and ("Basic: 240" in dbg_txt) \
		and ("Elite: 6" in dbg_txt) \
		and ("Boss Status: PENDING" in dbg_txt) \
		and ("Seed: 515" in dbg_txt) \
		and ("Lanes: L:" in dbg_txt) \
		and (not ("stage" in dbg_txt.to_lower()))
	return ok_txt


# ==============================================================================
# GROUP H: DEFAULT GAMEPLAY FLOW PHASE 8D INTEGRATION (TESTS A - G)
# ==============================================================================

## Test A — Default Wave 1: next_day() -> inspect_wave() / arrival -> start_battle(true) => TB = 200 (not 25)
func _test_h1_default_wave_1_flow_uses_phase8d_tb_200() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_h1_default_w1", 12345)

	# Jalur normal: next_day() 3x memicu kedatangan Wave 1 (WAVE_PREVIEW)
	coord.next_day()
	coord.next_day()
	var arr := coord.next_day()
	if not bool(arr.get("wave_arrived", false)):
		return false
	if coord.get_current_state().game_phase != "WAVE_PREVIEW":
		return false
	if int(coord.get_current_state().current_wave_data.get("threat_budget", 0)) != 200:
		return false

	# Jalur normal: start_battle(true) -> active Phase 8D battlefield
	if not coord.start_battle(true):
		return false
	var snap := coord.get_current_state()
	if int(snap.current_wave_data.get("threat_budget", 0)) != 200:
		return false
	if str(snap.current_wave_data.get("phase", "")) != "8D":
		return false
	if coord.get_battle_enemy_groups().is_empty():
		return false
	return true


## Test B — Default Wave 1 enemy metadata: content_id != "", family_id != "", threat_cost > 0, valid lane & movement
func _test_h2_default_wave_1_spawned_enemies_have_valid_phase8d_metadata() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_h2_meta", 12345)
	if not coord.inspect_wave():
		return false
	if not coord.start_battle(true):
		return false

	var groups: Array = coord.get_battle_enemy_groups()
	if groups.is_empty():
		return false

	var seen_families: Dictionary = {}
	for g in groups:
		var eg: EnemyGroup = g as EnemyGroup
		if eg == null:
			return false
		if eg.content_id.is_empty() or eg.family_id.is_empty():
			return false
		if eg.threat_cost_per_unit <= 0.0:
			return false
		if not EnemyGroup.is_valid_lane(eg.lane):
			return false
		if eg.movement_domain.is_empty():
			return false
		if eg.tactical_zone != 0 or eg.current_zone != BattlefieldZone.ZONE_OUTER_FIELD:
			return false
		seen_families[eg.family_id] = true

	return seen_families.size() == 1


## Test C — Benteng Preview == Active Battle synchronization (TB, family, basic, elite, lanes)
func _test_h3_benteng_preview_and_active_battle_strictly_synchronized() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_h3_sync", 2026)

	var preview: Dictionary = coord.get_next_wave_intel()
	if int(preview.get("threat_budget", 0)) != 200:
		return false
	if not coord.inspect_wave():
		return false
	if not coord.start_battle(true):
		return false

	var groups: Array = coord.get_battle_enemy_groups()
	var active_basic: int = 0
	var active_elite: int = 0
	var active_fam: String = ""
	var active_lanes: Dictionary = {"LEFT": 0, "CENTER": 0, "RIGHT": 0}
	for g in groups:
		var eg: EnemyGroup = g as EnemyGroup
		active_fam = eg.family_id
		if eg.monster_class == MonsterTaxonomy.CLASS_ELITE:
			active_elite += eg.quantity
		else:
			active_basic += eg.quantity
		active_lanes[eg.lane] = int(active_lanes[eg.lane]) + eg.quantity

	var active_tb: int = int(coord.get_current_state().current_wave_data.get("threat_budget", 0))
	return active_tb == int(preview.get("threat_budget", -1)) \
		and active_fam == str(preview.get("family", "")) \
		and active_basic == int(preview.get("basic_count", -1)) \
		and active_elite == int(preview.get("elite_count", -1)) \
		and active_lanes == (preview.get("lane_distribution", {}) as Dictionary)


## Test D — Default Wave 10: inspect_wave(10) -> start_battle(true) => TB=400, skeleton, B=240, E=6, Boss=PENDING
func _test_h4_default_wave_10_flow_uses_skeleton_tb_400_and_pending_dullahan() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_h4_w10", 777)
	if not coord.inspect_wave(10):
		return false
	if not coord.start_battle(true):
		return false

	var tel: Dictionary = coord.get_wave_debug_telemetry()
	if int(tel.get("wave", 0)) != 10:
		return false
	if not is_equal_approx(float(tel.get("threat_budget", 0.0)), 400.0):
		return false
	if str(tel.get("family", "")) != MonsterTaxonomy.FAMILY_SKELETON:
		return false
	if int(tel.get("basic_count", 0)) != 240 or int(tel.get("elite_count", 0)) != 6:
		return false
	if str(tel.get("boss_status", "")) != "PENDING":
		return false

	# Boss belum boleh spawn di awal battle
	for g in coord.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		if eg.is_boss or eg.monster_class == MonsterTaxonomy.CLASS_BOSS:
			return false
	return true


## Test E — Default Wave 10 Dullahan trigger: regular kills hingga remaining threat <= 200 => tepat 1 Dullahan ACTIVE
func _test_h5_default_wave_10_dullahan_delayed_spawn_triggers_once_at_lte_200() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_h5_boss_trig", 777)
	if not coord.inspect_wave(10):
		return false
	if not coord.start_battle(true):
		return false

	# Kurangi regular threat sampai <= 200.0 (<= 50% of 400)
	for g in coord.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		if CombatEngine.calculate_remaining_threat(coord.get_battle_enemy_groups()) > 200.0:
			var rem_over: float = CombatEngine.calculate_remaining_threat(coord.get_battle_enemy_groups()) - 195.0
			var to_kill: int = mini(eg.quantity, int(ceil(rem_over / maxf(0.1, eg.threat_cost_per_unit))))
			for _k in range(to_kill):
				eg.apply_damage(eg.base_hp_per_unit)

	coord.step_simulation()
	var tel := coord.get_wave_debug_telemetry()
	if str(tel.get("boss_status", "")) != "ACTIVE":
		return false

	var boss_count: int = 0
	for g in coord.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		if eg.is_boss:
			boss_count += 1
			if eg.content_id != Phase8BMonsterCatalog.ID_BOSS_DULLAHAN or eg.family_id != MonsterTaxonomy.FAMILY_SKELETON:
				return false
	if boss_count != 1:
		return false

	# Bunuh sisa regular monster -> tidak boleh spawn Dullahan kedua
	for g in coord.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		if not eg.is_boss:
			while not eg.is_defeated():
				eg.apply_damage(eg.base_hp_per_unit)
	coord.step_simulation()

	var boss_count_after: int = 0
	for g in coord.get_battle_enemy_groups():
		if (g as EnemyGroup).is_boss:
			boss_count_after += 1
	return boss_count_after == 1


## Test F — No legacy enemy types in default Phase 8D battle
func _test_h6_default_phase8d_battle_produces_zero_legacy_enemy_types() -> bool:
	var forbidden: Array[String] = [
		"MINION", "RAIDER", "BRUTE", "FLYER", "SIEGE",
		"GOBLIN_SWARM", "ORC_FRONTLINE", "TROLL_TANK", "FLYING_BYPASS", "SIEGE_MONSTER"
	]
	for w in [1, 5, 10, 20]:
		var coord := GameCoordinator.new()
		coord.start_new_session("test_h6_no_legacy_%d" % w, 1000 + w)
		if not coord.inspect_wave(w):
			return false
		if not coord.start_battle(true):
			return false

		var wave_enemies: Dictionary = coord.get_current_state().current_wave_data.get("enemies", {})
		for k in wave_enemies:
			if str(k).to_upper() in forbidden:
				printerr("Legacy wave key found on W%d: %s" % [w, str(k)])
				return false

		for g in coord.get_battle_enemy_groups():
			var eg: EnemyGroup = g as EnemyGroup
			if eg.enemy_type.to_upper() in forbidden:
				printerr("Legacy enemy_type found on W%d: %s" % [w, eg.enemy_type])
				return false
	return true


## Test G — Debug telemetry strictly matches active default battle (including live remaining threat & UI)
func _test_h7_debug_telemetry_strictly_matches_active_default_battle() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_h7_dbg_sync", 4242)
	var ctrl := GameController.new()
	ctrl.coordinator = coord
	var view := PrototypeDebugView.new()
	root.add_child(view)
	view.setup(coord, ctrl)

	var pre_intel := ctrl.get_next_wave_intel()
	ctrl.inspect_wave()
	ctrl.start_battle(true)

	var groups: Array = coord.get_battle_enemy_groups()
	var live_rem_before: float = CombatEngine.calculate_remaining_threat(groups)
	var tel_before: Dictionary = ctrl.get_wave_debug_telemetry()

	# Kurangi sebagian musuh di active battle -> Remaining Threat pada Debug Telemetry WAJIB ikut turun!
	var first_eg: EnemyGroup = groups[0] as EnemyGroup
	for _k in range(mini(first_eg.quantity, 5)):
		first_eg.apply_damage(first_eg.base_hp_per_unit)
	var live_rem_after: float = CombatEngine.calculate_remaining_threat(groups)
	var tel_after: Dictionary = ctrl.get_wave_debug_telemetry()

	var ok: bool = int(tel_before.get("wave", 0)) == 1 \
		and is_equal_approx(float(tel_before.get("threat_budget", 0.0)), 200.0) \
		and str(tel_before.get("family", "")) == str(pre_intel.get("family", "")) \
		and int(tel_before.get("basic_count", 0)) == int(pre_intel.get("basic_count", -1)) \
		and int(tel_before.get("elite_count", 0)) == int(pre_intel.get("elite_count", -1)) \
		and is_equal_approx(float(tel_before.get("remaining_threat", -1.0)), live_rem_before) \
		and is_equal_approx(float(tel_after.get("remaining_threat", -1.0)), live_rem_after) \
		and live_rem_after < live_rem_before \
		and ("Threat: 200" in view.get_benteng_next_wave_text()) \
		and ("Threat Budget: 200" in view.get_debug_wave_telemetry_text())

	root.remove_child(view)
	view.free()
	ctrl.free()
	return ok
