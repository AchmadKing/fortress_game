extends SceneTree

## Test Suite M3 — Individual Monster Combat Integration & Performance Benchmarks
## Memverifikasi:
## - Single Source of Truth: Individual MonsterEntity di CombatEngine, GameCoordinator, Snapshot, dan Debug Telemetry
## - LOCKED Overflow Damage Policy: OPTION A — Excess Damage Is Discarded
## - Seluruh mekanik individual (Goblin Warlord, Skeleton Knight, Orc Berserker, Crystal Golem, Bloodwing Bat, Dullahan)
## - Aturan battlefield (NORTH->SOUTH, 3 lanes, 6 zones, nearest unit->Wall, Wall HP 0 = Game Over, Pause/1x/2x/4x)
## - Reward strictly once per final death, zero duplicate entity_id, determinism, dan benchmark Wave 1 / 10 / 99 / 100.

const MonsterEntity = preload("res://scripts/domain/model/monster_entity.gd")
const IndividualSpawnManifest = preload("res://scripts/domain/model/individual_spawn_manifest.gd")
const EnemyGroup = preload("res://scripts/domain/model/enemy_group.gd")
const EnemyGroupEntityAdapter = preload("res://scripts/domain/model/enemy_group_entity_adapter.gd")
const CombatEngine = preload("res://scripts/simulation/combat_engine.gd")
const WaveGenerator = preload("res://scripts/simulation/wave_generator.gd")
const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const FortressModel = preload("res://scripts/domain/model/fortress_model.gd")
const HeroModel = preload("res://scripts/domain/model/hero_model.gd")
const HeroRole = preload("res://scripts/domain/model/hero_role.gd")
const HeroLifecycleState = preload("res://scripts/domain/model/hero_lifecycle_state.gd")
const DeploymentComposition = preload("res://scripts/domain/model/deployment_composition.gd")
const BattlefieldZone = preload("res://scripts/domain/model/battlefield_zone.gd")
const Phase8BMonsterCatalog = preload("res://scripts/domain/content/phase8b_monster_catalog.gd")
const MonsterTaxonomy = preload("res://scripts/domain/content/monster_taxonomy.gd")
const ContentRegistry = preload("res://scripts/domain/content/content_registry.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("================================================================")
	print("RUNNING INDIVIDUAL MONSTER ARCHITECTURE — M3 COMBAT INTEGRATION")
	print("================================================================")

	_run_test("test_01_damage_to_one_monster_does_not_reduce_other_hp", _test_01_damage_to_one_monster_does_not_reduce_other_hp)
	_run_test("test_02_killing_one_monster_does_not_kill_another", _test_02_killing_one_monster_does_not_kill_another)
	_run_test("test_03_option_a_excess_damage_discarded_no_spillover", _test_03_option_a_excess_damage_discarded_no_spillover)
	_run_test("test_04_exact_lethal_damage_zero_discarded_excess", _test_04_exact_lethal_damage_zero_discarded_excess)
	_run_test("test_05_zero_negative_nan_infinity_damage_safely_rejected", _test_05_zero_negative_nan_infinity_damage_safely_rejected)
	_run_test("test_06_reward_claimed_strictly_once_per_final_death", _test_06_reward_claimed_strictly_once_per_final_death)
	_run_test("test_07_living_monster_and_defeat_yield_zero_reward", _test_07_living_monster_and_defeat_yield_zero_reward)
	_run_test("test_08_targeting_nearest_living_defender_in_same_lane", _test_08_targeting_nearest_living_defender_in_same_lane)
	_run_test("test_09_empty_lane_enemy_advances_to_wall_and_attacks", _test_09_empty_lane_enemy_advances_to_wall_and_attacks)
	_run_test("test_10_enemy_never_switches_lane_automatically", _test_10_enemy_never_switches_lane_automatically)
	_run_test("test_11_independent_per_monster_movement_and_interception", _test_11_independent_per_monster_movement_and_interception)
	_run_test("test_12_boss_delayed_spawn_at_lte_50pct_threat_and_individual_fight", _test_12_boss_delayed_spawn_at_lte_50pct_threat_and_individual_fight)
	_run_test("test_13_skeleton_knight_individual_resurrection_and_single_final_reward", _test_13_skeleton_knight_individual_resurrection_and_single_final_reward)
	_run_test("test_14_goblin_warlord_individual_aura_applied_and_removed_on_death", _test_14_goblin_warlord_individual_aura_applied_and_removed_on_death)
	_run_test("test_15_dullahan_phase2_resurrection_and_skeleton_aura_individual", _test_15_dullahan_phase2_resurrection_and_skeleton_aura_individual)
	_run_test("test_16_wall_hp_damage_and_game_over_beats_same_tick_victory", _test_16_wall_hp_damage_and_game_over_beats_same_tick_victory)
	_run_test("test_17_pause_1x_2x_4x_controls_with_individual_combat", _test_17_pause_1x_2x_4x_controls_with_individual_combat)
	_run_test("test_18_snapshot_and_debug_telemetry_consistent_with_individual_state", _test_18_snapshot_and_debug_telemetry_consistent_with_individual_state)
	_run_test("test_19_deterministic_manifest_and_combat_ticks_for_same_seed", _test_19_deterministic_manifest_and_combat_ticks_for_same_seed)
	_run_test("test_20_zero_duplicate_entity_id_and_zero_double_reward_full_wave", _test_20_zero_duplicate_entity_id_and_zero_double_reward_full_wave)
	_run_test("test_21_orc_berserker_crystal_golem_bloodwing_bat_individual_mechanics", _test_21_orc_berserker_crystal_golem_bloodwing_bat_individual_mechanics)
	_run_test("test_22_wave_1_10_99_100_performance_and_memory_benchmarks", _test_22_wave_1_10_99_100_performance_and_memory_benchmarks)
	_run_test("test_23_adapter_overkill_kills_only_one_monster_option_a", _test_23_adapter_overkill_kills_only_one_monster_option_a)
	_run_test("test_24_adapter_second_monster_hp_untouched_and_actual_damage_exact", _test_24_adapter_second_monster_hp_untouched_and_actual_damage_exact)
	_run_test("test_25_adapter_excess_damage_never_spills_across_sequential_strikes", _test_25_adapter_excess_damage_never_spills_across_sequential_strikes)
	_run_test("test_26_adapter_read_model_syncs_quantity_hp_pool_max_hp_pool", _test_26_adapter_read_model_syncs_quantity_hp_pool_max_hp_pool)
	_run_test("test_27_adapter_dead_backing_entities_ignore_damage_and_never_revive", _test_27_adapter_dead_backing_entities_ignore_damage_and_never_revive)
	_run_test("test_28_adapter_apply_damage_with_mechanics_no_spillover", _test_28_adapter_apply_damage_with_mechanics_no_spillover)
	_run_test("test_29_adapter_blood_drain_and_read_model_never_create_dual_truth", _test_29_adapter_blood_drain_and_read_model_never_create_dual_truth)
	_run_test("test_30_adapter_individual_reward_claimed_strictly_once", _test_30_adapter_individual_reward_claimed_strictly_once)
	_run_test("test_31_wall_hp_is_single_defense_hp_source_of_truth", _test_31_wall_hp_is_single_defense_hp_source_of_truth)
	_run_test("test_32_monsters_in_zones_4_5_6_all_attack_wall_zero_gate_damage", _test_32_monsters_in_zones_4_5_6_all_attack_wall_zero_gate_damage)
	_run_test("test_33_no_separate_fortress_or_gate_hp_controls_game_over", _test_33_no_separate_fortress_or_gate_hp_controls_game_over)
	_run_test("test_34_wall_hp_zero_game_over_and_beats_same_tick_victory", _test_34_wall_hp_zero_game_over_and_beats_same_tick_victory)
	_run_test("test_35_repair_restores_wall_hp_within_max_and_rejects_gate_repair", _test_35_repair_restores_wall_hp_within_max_and_rejects_gate_repair)
	_run_test("test_36_snapshot_and_debug_telemetry_read_same_wall_hp", _test_36_snapshot_and_debug_telemetry_read_same_wall_hp)
	_run_test("test_37_wall_take_damage_caps_actual_damage_to_remaining_hp", _test_37_wall_take_damage_caps_actual_damage_to_remaining_hp)
	_run_test("test_38_wall_overkill_telemetry_and_blood_drain_use_actual_hp_lost", _test_38_wall_overkill_telemetry_and_blood_drain_use_actual_hp_lost)

	MonsterEntity.reset_id_registry_for_testing()
	print("================================================================")
	print("M3 INDIVIDUAL COMBAT SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [_passed, _failed, _passed + _failed])
	print("================================================================")
	quit(1 if _failed > 0 else 0)


func _run_test(test_name: String, fn: Callable) -> void:
	MonsterEntity.reset_id_registry_for_testing()
	var ok: bool = bool(fn.call())
	if ok:
		_passed += 1
		print("[PASS] %s" % test_name)
	else:
		_failed += 1
		print("[FAIL] %s" % test_name)


func _make_registry() -> ContentRegistry:
	return Phase8BMonsterCatalog.create_populated_registry()


func _advance_to_wave_preview(coord: GameCoordinator, target_wave: int = 1) -> void:
	coord._current_wave_num = target_wave
	coord.inspect_wave()


# ==============================================================================
# TEST 01: Damage pada 1 monster tidak mengubah HP monster lain
# ==============================================================================
func _test_01_damage_to_one_monster_does_not_reduce_other_hp() -> bool:
	var reg := _make_registry()
	var goblin_data = reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN)
	var m_a := MonsterEntity.from_enemy_content(goblin_data, MonsterEntity.LANE_CENTER, 1, "t01_goblin_a")
	var m_b := MonsterEntity.from_enemy_content(goblin_data, MonsterEntity.LANE_CENTER, 1, "t01_goblin_b")
	var engine := CombatEngine.new()

	var hp_a_before: int = m_a.current_hp
	var hp_b_before: int = m_b.current_hp
	var res: Dictionary = engine.apply_individual_attack_damage(m_a, 10, 42, 1, 0, [], 1.0, 0.0, false)
	if int(res.get("actual_damage", 0)) != 10:
		return false
	if m_a.current_hp != hp_a_before - 10:
		return false
	if m_b.current_hp != hp_b_before or not m_b.is_entity_alive():
		return false
	return true


# ==============================================================================
# TEST 02: Membunuh 1 monster tidak membunuh monster lain
# ==============================================================================
func _test_02_killing_one_monster_does_not_kill_another() -> bool:
	var reg := _make_registry()
	var goblin_data = reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN)
	var m_a := MonsterEntity.from_enemy_content(goblin_data, MonsterEntity.LANE_LEFT, 1, "t02_goblin_a")
	var m_b := MonsterEntity.from_enemy_content(goblin_data, MonsterEntity.LANE_LEFT, 1, "t02_goblin_b")
	var m_c := MonsterEntity.from_enemy_content(goblin_data, MonsterEntity.LANE_LEFT, 1, "t02_goblin_c")
	var engine := CombatEngine.new()

	var res := engine.apply_individual_attack_damage(m_a, m_a.max_hp, 42, 2, 0, [], 1.0, 0.0, false)
	if not bool(res.get("defeated", false)) or not m_a.is_dead() or m_a.current_hp != 0:
		return false
	if not m_b.is_entity_alive() or m_b.current_hp != m_b.max_hp:
		return false
	if not m_c.is_entity_alive() or m_c.current_hp != m_c.max_hp:
		return false
	return true


# ==============================================================================
# TEST 03: OPTION A LOCKED — Excess damage dibuang, tidak merembet ke Monster B
# ==============================================================================
func _test_03_option_a_excess_damage_discarded_no_spillover() -> bool:
	var m_a := MonsterEntity.new("enemy.goblin", 30, 8, 0, 0, 1.0, 1, MonsterEntity.LANE_CENTER, "t03_a")
	var m_b := MonsterEntity.new("enemy.goblin", 30, 8, 0, 0, 1.0, 1, MonsterEntity.LANE_CENTER, "t03_b")
	var engine := CombatEngine.new()

	# A. Uji langsung apply_individual_attack_damage: 100 damage ke 30 HP -> 30 actual, 70 discarded!
	var res := engine.apply_individual_attack_damage(m_a, 100, 42, 1, 0, [], 1.0, 0.0, false)
	if int(res.get("actual_damage", -1)) != 30:
		return false
	if int(res.get("discarded_excess", -1)) != 70:
		return false
	if not m_a.is_dead() or m_a.current_hp != 0:
		return false
	if not m_b.is_entity_alive() or m_b.current_hp != 30:
		return false

	# B. Uji live step_simulation_tick: 1 Hero dengan ATK super besar (800 -> raw strike 200) di Zone 2 melawan 2 Goblin 30 HP!
	# Dengan 1 striker (1 Hero, 0 soldier), HANYA 1 serangan terjadi -> m_c mati, excess 170 dibuang, m_d tetap 30 HP!
	var m_c := MonsterEntity.new("enemy.goblin", 30, 5, 0, 0, 1.0, 1, MonsterEntity.LANE_CENTER, "t03_c")
	var m_d := MonsterEntity.new("enemy.goblin", 30, 5, 0, 0, 1.0, 1, MonsterEntity.LANE_CENTER, "t03_d")
	m_c.tactical_zone = 2
	m_d.tactical_zone = 2
	var hero := HeroModel.new("h_test_03", "Test Striker", 1, 5, HeroRole.KNIGHT, HeroLifecycleState.BATTLE_ACTIVE)
	hero.base_atk = 800
	var fort := FortressModel.new(1000, 20)
	var tick_res := engine.step_simulation_tick(0, {
		"monster_entities": [m_c, m_d],
		"deployments": [],
		"party_heroes": [hero],
		"fortress": fort,
		"party_tactical_zone": 2,
		"battle_seed": 100
	})
	if not m_c.is_dead() or m_c.current_hp != 0:
		return false
	if not m_d.is_entity_alive() or m_d.current_hp != 30:
		return false
	if int(tick_res.get("discarded_excess_damage", 0)) <= 0:
		return false
	return true


# ==============================================================================
# TEST 04: Exact lethal damage (0 discarded excess)
# ==============================================================================
func _test_04_exact_lethal_damage_zero_discarded_excess() -> bool:
	var m := MonsterEntity.new("enemy.goblin", 30, 8, 0, 0, 1.0, 1, MonsterEntity.LANE_CENTER, "t04_exact")
	var engine := CombatEngine.new()
	var res := engine.apply_individual_attack_damage(m, 30, 42, 3, 0, [], 1.0, 0.0, false)
	if int(res.get("actual_damage", -1)) != 30:
		return false
	if int(res.get("discarded_excess", -1)) != 0:
		return false
	if not m.is_dead() or m.current_hp != 0 or m.death_tick != 3:
		return false
	return true


# ==============================================================================
# TEST 05: Zero, negative, NaN, Infinity damage ditolak dengan aman
# ==============================================================================
func _test_05_zero_negative_nan_infinity_damage_safely_rejected() -> bool:
	var m := MonsterEntity.new("enemy.goblin", 30, 8, 0, 0, 1.0, 1, MonsterEntity.LANE_CENTER, "t05_guard")
	var engine := CombatEngine.new()

	var invalid_inputs: Array = [0, -1, -999, NAN, INF, -INF, 0.0, -0.5]
	for bad_dmg in invalid_inputs:
		var r1 := engine.apply_individual_attack_damage(m, bad_dmg, 42, 1, 0, [], 1.0, 0.0, false)
		if int(r1.get("actual_damage", -1)) != 0 or int(r1.get("discarded_excess", -1)) != 0:
			return false
		if m.current_hp != 30 or not m.is_entity_alive():
			return false
		var r2 := m.apply_damage_option_a(bad_dmg, 1)
		if int(r2.get("actual_damage", -1)) != 0 or m.current_hp != 30 or not m.is_entity_alive():
			return false
	return true


# ==============================================================================
# TEST 06: Reward diberikan tepat 1x per kematian final (tidak ada double reward)
# ==============================================================================
func _test_06_reward_claimed_strictly_once_per_final_death() -> bool:
	var reg := _make_registry()
	var goblin_data = reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN)
	var orc_elite_data = reg.get_enemy(Phase8BMonsterCatalog.ID_ORC_BERSERKER)
	var m1 := MonsterEntity.from_enemy_content(goblin_data, MonsterEntity.LANE_LEFT, 1, "t06_g1")
	var m2 := MonsterEntity.from_enemy_content(orc_elite_data, MonsterEntity.LANE_CENTER, 1, "t06_o1")
	m1.apply_damage(m1.max_hp, 1)
	m2.apply_damage(m2.max_hp, 2)

	var first := CombatEngine.calculate_individual_battle_rewards([m1, m2], true, false)
	if int(first.get("total_monster_cores", 0)) != 2:
		return false
	var c1: Dictionary = first.get("monster_cores", {})
	if int(c1.get(MonsterTaxonomy.CORE_BASIC, 0)) != 1 or int(c1.get(MonsterTaxonomy.CORE_ELITE, 0)) != 1:
		return false
	var mat1: Dictionary = first.get("monster_materials", {})
	if int(mat1.get(m1.monster_material_id, 0)) != 1 or int(mat1.get(m2.monster_material_id, 0)) != 1:
		return false

	# Panggilan kedua HARUS menghasilkan 0 reward (anti double-reward guard!)
	var second := CombatEngine.calculate_individual_battle_rewards([m1, m2], true, false)
	if int(second.get("total_monster_cores", -1)) != 0:
		return false
	if not (second.get("monster_materials", {}) as Dictionary).is_empty():
		return false
	return true


# ==============================================================================
# TEST 07: Monster hidup & battle kalah/game-over mendapat 0 reward
# ==============================================================================
func _test_07_living_monster_and_defeat_yield_zero_reward() -> bool:
	var reg := _make_registry()
	var goblin_data = reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN)
	var alive_m := MonsterEntity.from_enemy_content(goblin_data, MonsterEntity.LANE_LEFT, 1, "t07_alive")
	var dead_m := MonsterEntity.from_enemy_content(goblin_data, MonsterEntity.LANE_LEFT, 1, "t07_dead")
	dead_m.apply_damage(dead_m.max_hp, 1)

	# Defeat/Game Over -> 0 reward dan tidak mengunci reward_settled
	var on_defeat := CombatEngine.calculate_individual_battle_rewards([alive_m, dead_m], false, false)
	if int(on_defeat.get("total_monster_cores", -1)) != 0 or bool(on_defeat.get("reward_eligibility", true)):
		return false
	if dead_m.reward_settled:
		return false

	# Victory dengan 1 hidup + 1 mati -> HANYA 1 core dari yang mati
	var on_vic := CombatEngine.calculate_individual_battle_rewards([alive_m, dead_m], true, false)
	if int(on_vic.get("total_monster_cores", -1)) != 1:
		return false
	if alive_m.reward_settled or not dead_m.reward_settled:
		return false
	return true


# ==============================================================================
# TEST 08: Targeting memilih defender hidup terdekat di lane yang sama
# ==============================================================================
func _test_08_targeting_nearest_living_defender_in_same_lane() -> bool:
	var engine := CombatEngine.new()
	var m_left := MonsterEntity.new("enemy.goblin", 30, 8, 2, 1, 1.0, 1, MonsterEntity.LANE_LEFT, "t08_left")
	var dep_front_left := DeploymentComposition.new(5, "SWORD", "NONE", "NONE", "", "FRONTLINE")
	dep_front_left.composition_id = "dep_z1"
	dep_front_left.set_tactical_zone(1) # LEFT front
	var dep_rear_left := DeploymentComposition.new(5, "SWORD", "NONE", "NONE", "", "FRONTLINE")
	dep_rear_left.composition_id = "dep_z4"
	dep_rear_left.set_tactical_zone(4) # LEFT rear
	var dep_center := DeploymentComposition.new(5, "SWORD", "NONE", "NONE", "", "FRONTLINE")
	dep_center.composition_id = "dep_z2"
	dep_center.set_tactical_zone(2) # CENTER front

	# Saat mendekat dari utara (tz=0), defender terdekat di lane LEFT adalah Zone 1 (front)
	var t1 := engine.select_individual_monster_target(m_left, [dep_front_left, dep_rear_left, dep_center], [], 5)
	if str(t1.get("target_type", "")) != "PLAYER_UNIT" or int(t1.get("tactical_zone", 0)) != 1 or str(t1.get("target_id", "")) != "dep_z1":
		return false

	# Jika Zone 1 habis (count=0), target pindah ke Zone 4 (rear LEFT), bukan Zone 2 (CENTER)
	dep_front_left.count = 0
	var t2 := engine.select_individual_monster_target(m_left, [dep_front_left, dep_rear_left, dep_center], [], 5)
	if str(t2.get("target_type", "")) != "PLAYER_UNIT" or int(t2.get("tactical_zone", 0)) != 4 or str(t2.get("target_id", "")) != "dep_z4":
		return false

	# Jika lane LEFT kosong total (hanya ada defender di CENTER Zone 2 & Party di CENTER Zone 5) -> target = WALL (Zone 4)
	dep_rear_left.count = 0
	var hero := HeroModel.new("h_c", "Center Hero", 1, 5, HeroRole.KNIGHT, HeroLifecycleState.BATTLE_ACTIVE)
	var t3 := engine.select_individual_monster_target(m_left, [dep_center], [hero], 5)
	if str(t3.get("target_type", "")) != "WALL" or int(t3.get("tactical_zone", 0)) != 4:
		return false
	return true


# ==============================================================================
# TEST 09: Lane kosong -> musuh maju NORTH->SOUTH sampai Wall dan menyerang Wall
# ==============================================================================
func _test_09_empty_lane_enemy_advances_to_wall_and_attacks() -> bool:
	var reg := _make_registry()
	var orc_data = reg.get_enemy(Phase8BMonsterCatalog.ID_ORC)
	var m := MonsterEntity.from_enemy_content(orc_data, MonsterEntity.LANE_RIGHT, 2, "t09_orc_r")
	var fort := FortressModel.new(500, 10)
	var engine := CombatEngine.new()

	var start_hp: int = fort.current_hp
	var hit_wall: bool = false
	for tick in range(15):
		var res := engine.step_simulation_tick(tick, {
			"monster_entities": [m],
			"deployments": [],
			"party_heroes": [],
			"fortress": fort,
			"party_tactical_zone": 2, # Party berada di CENTER, lane RIGHT kosong
			"battle_seed": 42 + tick
		})
		if int(res.get("wall_damage", 0)) > 0:
			hit_wall = true
			break
	if not hit_wall or fort.current_hp >= start_hp:
		return false
	if m.tactical_zone != 6 or not m.at_wall or m.lane != MonsterEntity.LANE_RIGHT:
		return false
	return true


# ==============================================================================
# TEST 10: Musuh tidak pernah berpindah lane secara otomatis
# ==============================================================================
func _test_10_enemy_never_switches_lane_automatically() -> bool:
	var reg := _make_registry()
	var g_data = reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN)
	var m_l := MonsterEntity.from_enemy_content(g_data, MonsterEntity.LANE_LEFT, 2, "t10_l")
	var m_c := MonsterEntity.from_enemy_content(g_data, MonsterEntity.LANE_CENTER, 2, "t10_c")
	var m_r := MonsterEntity.from_enemy_content(g_data, MonsterEntity.LANE_RIGHT, 2, "t10_r")
	var fort := FortressModel.new(5000, 10)
	var dep_c := DeploymentComposition.new(20, "SWORD", "SHIELD", "HEAVY_ARMOR", "", "FRONTLINE")
	dep_c.set_tactical_zone(2) # Hanya bertahan di CENTER
	var engine := CombatEngine.new()

	for tick in range(8):
		engine.step_simulation_tick(tick, {
			"monster_entities": [m_l, m_c, m_r],
			"deployments": [dep_c],
			"party_heroes": [],
			"fortress": fort,
			"party_tactical_zone": 5,
			"battle_seed": 77 + tick
		})
		if m_l.lane != MonsterEntity.LANE_LEFT or m_c.lane != MonsterEntity.LANE_CENTER or m_r.lane != MonsterEntity.LANE_RIGHT:
			return false
		if m_l.tactical_zone in [2, 3, 5, 6] or m_c.tactical_zone in [1, 3, 4, 6] or m_r.tactical_zone in [1, 2, 4, 5]:
			return false
	return true


# ==============================================================================
# TEST 11: Pergerakan individual independen per monster (delay & blokir lane terpisah)
# ==============================================================================
func _test_11_independent_per_monster_movement_and_interception() -> bool:
	var reg := _make_registry()
	var g_data = reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN)
	# m_fast langsung jalan di lane LEFT (delay=0), m_delayed tertunda 3 tick di lane LEFT, m_blocked di CENTER dicegat Zone 2
	var m_fast := MonsterEntity.from_enemy_content(g_data, MonsterEntity.LANE_LEFT, 1, "t11_fast", 0)
	var m_delayed := MonsterEntity.from_enemy_content(g_data, MonsterEntity.LANE_LEFT, 1, "t11_delayed", 3)
	var m_blocked := MonsterEntity.from_enemy_content(g_data, MonsterEntity.LANE_CENTER, 1, "t11_blocked", 0)

	var dep_c := DeploymentComposition.new(5, "SWORD", "SHIELD", "HEAVY_ARMOR", "", "FRONTLINE")
	dep_c.set_tactical_zone(2)
	var fort := FortressModel.new(5000, 10)
	var engine := CombatEngine.new()

	for tick in range(3):
		engine.step_simulation_tick(tick, {
			"monster_entities": [m_fast, m_delayed, m_blocked],
			"deployments": [dep_c],
			"party_heroes": [],
			"fortress": fort,
			"party_tactical_zone": 5,
			"battle_seed": 200 + tick
		})
	# Setelah 3 tick:
	# - m_fast sudah sampai Zone 4 (rear LEFT / at_wall)
	# - m_delayed masih di Zone 0 (baru habis delay)
	# - m_blocked tertahan di Zone 2 (engaged dengan defender) dan TIDAK melompat ke Zone 5
	if m_fast.tactical_zone != 4 or not m_fast.at_wall:
		return false
	if m_delayed.tactical_zone != 0:
		return false
	if m_blocked.tactical_zone != 2 or m_blocked.at_wall:
		return false
	return true


# ==============================================================================
# TEST 12: Boss Dullahan spawn <=50% remaining threat & bertarung individual
# ==============================================================================
func _test_12_boss_delayed_spawn_at_lte_50pct_threat_and_individual_fight() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("t12_boss", 42)
	_advance_to_wave_preview(coord, 10)
	coord.start_battle(true)

	if not coord.is_using_individual_combat():
		return false
	var ents: Array = coord.get_battle_monster_entities()
	# Wave 10: 240 Basic Skeleton + 6 Elite Skeleton Knight = 246 regular entities (Boss belum spawn!)
	if ents.size() != 246:
		return false
	if coord.get_battle_pending_boss_entity() == null:
		return false

	# Tick 1 saat remaining threat masih 396 (> 200) -> Boss TIDAK boleh spawn
	coord.step_simulation()
	if coord.get_wave_debug_telemetry().get("boss_status") != "PENDING":
		return false
	if coord.get_battle_monster_entities().size() != 246:
		return false

	# Bunuh tepat cukup Skeleton hingga remaining threat <= 200 (400 * 50%)
	var live_ents: Array = coord.get_battle_monster_entities()
	var killed_cnt: int = 0
	for raw_e in live_ents:
		var e: MonsterEntity = raw_e as MonsterEntity
		if not e.is_boss and e.monster_class == MonsterTaxonomy.CLASS_BASIC:
			e.apply_damage(e.max_hp, 2)
			killed_cnt += 1
			if CombatEngine.calculate_individual_remaining_threat(live_ents) <= 200.0:
				break
	if killed_cnt == 0:
		return false

	# Step berikutnya -> Boss Dullahan HARUS spawn tepat 1x sebagai MonsterEntity individual
	coord.step_simulation()
	var post_ents: Array = coord.get_battle_monster_entities()
	if post_ents.size() != 247:
		return false
	var boss_count_found: int = 0
	var boss_ent: MonsterEntity = null
	for raw_e in post_ents:
		var e: MonsterEntity = raw_e as MonsterEntity
		if e.is_boss:
			boss_count_found += 1
			boss_ent = e
	if boss_count_found != 1 or boss_ent == null or boss_ent.monster_id != Phase8BMonsterCatalog.ID_BOSS_DULLAHAN:
		return false
	if coord.get_wave_debug_telemetry().get("boss_status") != "ACTIVE":
		return false

	# Step tambahan -> Boss TIDAK boleh spawn kedua kalinya
	coord.step_simulation()
	if coord.get_battle_monster_entities().size() != 247:
		return false
	return true


# ==============================================================================
# TEST 13: Skeleton Knight resurrection individual (100% / 70% / max 3 kills, reward 1x final)
# ==============================================================================
func _test_13_skeleton_knight_individual_resurrection_and_single_final_reward() -> bool:
	var reg := _make_registry()
	var sk_data = reg.get_enemy(Phase8BMonsterCatalog.ID_SKELETON_KNIGHT)
	var sk_a := MonsterEntity.from_enemy_content(sk_data, MonsterEntity.LANE_CENTER, 1, "t13_sk_a")
	var sk_b := MonsterEntity.from_enemy_content(sk_data, MonsterEntity.LANE_CENTER, 1, "t13_sk_b")
	var engine := CombatEngine.new()

	# Kill #1: 100% resurrect -> sk_a tetap hidup, reward = 0, sk_b tidak tersentuh
	var r1 := engine.apply_individual_attack_damage(sk_a, 500, 42, 1, 0, [], 1.0, 0.0, false)
	if not bool(r1.get("resurrected", false)) or sk_a.is_dead() or sk_a.resurrection_count != 1:
		return false
	if sk_a.current_hp != int(ceil(float(sk_a.max_hp) * 0.50)):
		return false
	if sk_b.current_hp != sk_b.max_hp or sk_b.resurrection_count != 0:
		return false
	var rew_mid := CombatEngine.calculate_individual_battle_rewards([sk_a, sk_b], true, false)
	if int(rew_mid.get("total_monster_cores", -1)) != 0:
		return false

	# Cari seed deterministik agar kill #2 resurrect (70% chance) lalu kill #3 mati final (max_resurrections = 2)
	var revived_second: bool = false
	for test_seed in range(1, 50):
		var sk_test := MonsterEntity.from_enemy_content(sk_data, MonsterEntity.LANE_CENTER, 1, "t13_sk_seed_%d" % test_seed)
		var k1 := engine.apply_individual_attack_damage(sk_test, 500, test_seed, 1, 0, [], 1.0, 0.0, false)
		var k2 := engine.apply_individual_attack_damage(sk_test, 500, test_seed, 2, 1, [], 1.0, 0.0, false)
		if bool(k1.get("resurrected", false)) and bool(k2.get("resurrected", false)):
			# Kill #3 HARUS mati permanen (maksimum 3 kill = 2 resurrection)
			var k3 := engine.apply_individual_attack_damage(sk_test, 500, test_seed, 3, 2, [], 1.0, 0.0, false)
			if not bool(k3.get("defeated", false)) or not sk_test.is_dead() or sk_test.resurrection_count != 2:
				return false
			# Reward final tepat 1 Elite Core + 1 Material
			var rew_final := CombatEngine.calculate_individual_battle_rewards([sk_test], true, false)
			if int(rew_final.get("total_monster_cores", 0)) != 1:
				return false
			if int((rew_final.get("monster_cores", {}) as Dictionary).get(MonsterTaxonomy.CORE_ELITE, 0)) != 1:
				return false
			revived_second = true
			break
	return revived_second


# ==============================================================================
# TEST 14: Goblin Warlord aura individual (+10% ATK / +10% ASPD ke Basic Goblin)
# ==============================================================================
func _test_14_goblin_warlord_individual_aura_applied_and_removed_on_death() -> bool:
	var reg := _make_registry()
	var goblin := MonsterEntity.from_enemy_content(reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN), MonsterEntity.LANE_LEFT, 1, "t14_gob")
	var warlord := MonsterEntity.from_enemy_content(reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN_WARLORD), MonsterEntity.LANE_LEFT, 1, "t14_war")
	var skeleton := MonsterEntity.from_enemy_content(reg.get_enemy(Phase8BMonsterCatalog.ID_SKELETON), MonsterEntity.LANE_LEFT, 1, "t14_skel")

	var base_gob := goblin.get_effective_combat_stats([])
	var buffed_gob := goblin.get_effective_combat_stats([warlord])
	var self_war := warlord.get_effective_combat_stats([warlord])
	var other_skel := skeleton.get_effective_combat_stats([warlord])

	if float(buffed_gob["atk"]) <= float(base_gob["atk"]) * 1.09:
		return false
	if float(buffed_gob["aspd"]) <= float(base_gob["aspd"]) * 1.09:
		return false
	# Warlord tidak mem-buff dirinya sendiri (target_class = BASIC) dan tidak mem-buff family lain
	if absf(float(self_war["atk"]) - float(warlord.atk)) > 0.01:
		return false
	if absf(float(other_skel["atk"]) - float(skeleton.atk)) > 0.01:
		return false

	# Setelah Warlord mati -> aura langsung hilang!
	warlord.apply_damage(warlord.max_hp, 1)
	var after_death_gob := goblin.get_effective_combat_stats([warlord])
	if absf(float(after_death_gob["atk"]) - float(base_gob["atk"])) > 0.01:
		return false
	return true


# ==============================================================================
# TEST 15: Dullahan Phase 2 (<50% HP), 1x Resurrection (50% HP), & Skeleton Aura (+10% DEF)
# ==============================================================================
func _test_15_dullahan_phase2_resurrection_and_skeleton_aura_individual() -> bool:
	var reg := _make_registry()
	var dullahan := MonsterEntity.from_boss_content(reg.get_boss(Phase8BMonsterCatalog.ID_BOSS_DULLAHAN), MonsterEntity.LANE_CENTER, 2, "t15_dul")
	var skel_knight := MonsterEntity.from_enemy_content(reg.get_enemy(Phase8BMonsterCatalog.ID_SKELETON_KNIGHT), MonsterEntity.LANE_CENTER, 2, "t15_skk")
	var engine := CombatEngine.new()

	# 1. Skeleton Aura aktif (+10% DEF untuk family skeleton; Skeleton Knight base DEF 12 -> 13)
	var sk_no_aura := skel_knight.get_effective_combat_stats([])
	var sk_with_aura := skel_knight.get_effective_combat_stats([dullahan])
	if absf(float(sk_with_aura["def_multiplier"]) - 1.10) > 0.001 or int(sk_with_aura["def"]) <= int(sk_no_aura["def"]):
		return false

	# 2. Phase 2 aktif saat HP < 50% (Max HP 800 -> 450 dmg -> sisa 350 HP < 400)
	var d_before := dullahan.get_effective_combat_stats([])
	var p2_res := engine.apply_individual_attack_damage(dullahan, int(ceil(float(dullahan.max_hp) * 0.55)), 42, 1, 0, [], 1.0, 0.0, false)
	if not bool(p2_res.get("phase_2_triggered_now", false)) or not dullahan.phase_2_activated:
		return false
	var d_p2 := dullahan.get_effective_combat_stats([])
	if float(d_p2["atk"]) <= float(d_before["atk"]) * 1.24 or float(d_p2["aspd"]) <= float(d_before["aspd"]) * 1.14:
		return false

	# 3. Kematian pertama -> bangkit tepat 1x dengan 50% Max HP (400 HP), Phase 2 tetap sticky!
	var expected_revive_hp: int = int(ceil(float(dullahan.max_hp) * 0.50))
	var r1 := engine.apply_individual_attack_damage(dullahan, dullahan.max_hp * 2, 42, 2, 1, [], 1.0, 0.0, false)
	if not bool(r1.get("resurrected", false)) or dullahan.is_dead() or dullahan.current_hp != expected_revive_hp or not dullahan.phase_2_activated:
		return false
	# Reward belum boleh diberikan sebelum kematian final
	var rew_pre := CombatEngine.calculate_individual_battle_rewards([dullahan], true, false)
	if int(rew_pre.get("total_monster_cores", -1)) != 0:
		return false

	# 4. Kematian kedua -> mati final, Skeleton Aura hilang, Boss Core = 1
	var r2 := engine.apply_individual_attack_damage(dullahan, 1000, 42, 3, 2, [], 1.0, 0.0, false)
	if not bool(r2.get("defeated", false)) or not dullahan.is_dead():
		return false
	var sk_post := skel_knight.get_effective_combat_stats([dullahan])
	if absf(float(sk_post["def"]) - float(sk_no_aura["def"])) > 0.01:
		return false
	var rew_final := CombatEngine.calculate_individual_battle_rewards([dullahan], true, false)
	if int((rew_final.get("monster_cores", {}) as Dictionary).get(MonsterTaxonomy.CORE_BOSS, 0)) != 1:
		return false
	return true


# ==============================================================================
# TEST 16: Wall HP damage -> Game Over (termasuk tie-breaker Wall 0 mengalahkan Victory)
# ==============================================================================
func _test_16_wall_hp_damage_and_game_over_beats_same_tick_victory() -> bool:
	var reg := _make_registry()
	var engine := CombatEngine.new()
	var fort := FortressModel.new(100, 0) # Wall sangat kritis (5 HP tersisa, hancur dalam 1 serangan Orc 8 dmg)
	fort.take_damage(95)
	# Musuh 1 di Zone 4 (unopposed -> hancurkan Wall), Musuh 2 di Zone 2 (dibunuh Hero di tick yang sama!)
	var m_wall := MonsterEntity.from_enemy_content(reg.get_enemy(Phase8BMonsterCatalog.ID_ORC), MonsterEntity.LANE_LEFT, 1, "t16_wall")
	m_wall.tactical_zone = 4
	m_wall.at_wall = true
	var m_kill := MonsterEntity.from_enemy_content(reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN), MonsterEntity.LANE_CENTER, 1, "t16_kill")
	m_kill.tactical_zone = 2
	var hero := HeroModel.new("h16", "Defender", 1, 5, HeroRole.KNIGHT, HeroLifecycleState.BATTLE_ACTIVE)
	hero.base_atk = 500

	var res := engine.step_simulation_tick(0, {
		"monster_entities": [m_wall, m_kill],
		"deployments": [],
		"party_heroes": [hero],
		"fortress": fort,
		"party_tactical_zone": 2,
		"battle_seed": 42
	})
	if not fort.is_destroyed() or not bool(res.get("game_over", false)) or bool(res.get("victory", true)):
		return false

	# Juga uji tie tepat ketika m_wall sudah mati setelah Wall HP menjadi 0 pada tick sama
	var fort2 := FortressModel.new(100, 0)
	fort2.take_damage(100) # Wall sudah 0
	var m_dead := MonsterEntity.from_enemy_content(reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN), MonsterEntity.LANE_CENTER, 1, "t16_dead")
	m_dead.apply_damage(m_dead.max_hp, 0)
	var tie_res := engine.step_simulation_tick(1, {
		"monster_entities": [m_dead],
		"deployments": [],
		"party_heroes": [hero],
		"fortress": fort2,
		"party_tactical_zone": 2,
		"battle_seed": 43
	})
	if not bool(tie_res.get("game_over", false)) or bool(tie_res.get("victory", true)) or not bool(tie_res.get("is_finished", false)):
		return false
	return true


# ==============================================================================
# TEST 17: Pause, 1x, 2x, 4x controls bekerja penuh dengan individual combat
# ==============================================================================
func _test_17_pause_1x_2x_4x_controls_with_individual_combat() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("t17_speed", 123)
	_advance_to_wave_preview(coord, 1)
	coord.start_battle(true)

	# Pause -> 0 steps
	coord.pause_battle()
	if coord.advance_simulation_time(5.0) != 0 or coord.get_battle_tick() != 0:
		return false

	# Resume 1x -> 1.0s = 1 step
	coord.resume_battle()
	if not coord.set_battle_speed(1.0):
		return false
	if coord.advance_simulation_time(1.0) != 1 or coord.get_battle_tick() != 1:
		return false

	# 2x -> 1.0s = 2 steps
	if not coord.set_battle_speed(2.0):
		return false
	if coord.advance_simulation_time(1.0) != 2 or coord.get_battle_tick() != 3:
		return false

	# 4x -> 1.0s = 4 steps
	if not coord.set_battle_speed(4.0):
		return false
	if coord.advance_simulation_time(1.0) != 4 or coord.get_battle_tick() != 7:
		return false
	return coord.is_using_individual_combat()


# ==============================================================================
# TEST 18: Snapshot & Debug Telemetry konsisten dengan individual entity state
# ==============================================================================
func _test_18_snapshot_and_debug_telemetry_consistent_with_individual_state() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("t18_snap", 555)
	_advance_to_wave_preview(coord, 1)
	coord.start_battle(true)

	var ents: Array = coord.get_battle_monster_entities()
	var total_n: int = ents.size()
	if total_n <= 0:
		return false

	# Bunuh tepat 3 entitas individual secara langsung lalu step 1 tick
	for i in range(mini(3, total_n)):
		(ents[i] as MonsterEntity).apply_damage((ents[i] as MonsterEntity).max_hp, 1)
	coord.step_simulation()

	var snap := coord.get_current_state()
	var summary: Dictionary = snap.monster_entities_summary
	var telem: Dictionary = coord.get_wave_debug_telemetry()

	if not bool(summary.get("using_individual_combat", false)):
		return false
	if not bool(telem.get("using_individual_combat", false)):
		return false
	if int(summary.get("total", -1)) != total_n or int(telem.get("total_entities", -1)) != total_n:
		return false
	if int(summary.get("dead", -1)) < 3 or int(summary.get("dead", -1)) != int(telem.get("dead_entities", -2)):
		return false
	if int(summary.get("alive", -1)) + int(summary.get("dead", -1)) != total_n:
		return false
	if absf(float(summary.get("remaining_threat", -1.0)) - float(telem.get("remaining_threat", -2.0))) > 0.001:
		return false
	# Verifikasi snapshot clone/roundtrip mempertahankan monster_entities_summary & monster_entities_data
	var rt := GameStateSnapshot.from_dictionary(snap.to_dictionary())
	if int(rt.monster_entities_summary.get("total", -1)) != total_n:
		return false
	if rt.monster_entities_data.size() != total_n:
		return false
	return true


# ==============================================================================
# TEST 19: Manifest & simulasi combat individual 100% deterministik untuk seed sama
# ==============================================================================
func _test_19_deterministic_manifest_and_combat_ticks_for_same_seed() -> bool:
	var run_once := func(seed_v: int) -> Dictionary:
		MonsterEntity.reset_id_registry_for_testing()
		var c := GameCoordinator.new()
		c.start_new_session("t19_det", seed_v)
		_advance_to_wave_preview(c, 1)
		c.start_battle(true)
		var ids: Array[String] = []
		for e in c.get_battle_monster_entities():
			ids.append((e as MonsterEntity).entity_id)
		for _i in range(5):
			if not c.is_battle_finished():
				c.step_simulation()
		var snap := c.get_current_state()
		var hp_list: Array[int] = []
		var tz_list: Array[int] = []
		for e in c.get_battle_monster_entities():
			var me: MonsterEntity = e as MonsterEntity
			hp_list.append(me.current_hp)
			tz_list.append(me.tactical_zone)
		return {
			"ids": ids,
			"hp": hp_list,
			"tz": tz_list,
			"wall_hp": snap.fortress_hp,
			"rem_threat": float(c.get_wave_debug_telemetry().get("remaining_threat", 0.0))
		}

	var r_a: Dictionary = run_once.call(8888)
	var r_b: Dictionary = run_once.call(8888)
	if r_a["ids"] != r_b["ids"]:
		return false
	if r_a["hp"] != r_b["hp"]:
		return false
	if r_a["tz"] != r_b["tz"]:
		return false
	if int(r_a["wall_hp"]) != int(r_b["wall_hp"]):
		return false
	if absf(float(r_a["rem_threat"]) - float(r_b["rem_threat"])) > 0.0001:
		return false
	return true


# ==============================================================================
# TEST 20: Zero duplicate entity_id dan zero double reward dalam full wave battle
# ==============================================================================
func _test_20_zero_duplicate_entity_id_and_zero_double_reward_full_wave() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("t20_full", 999)
	_advance_to_wave_preview(coord, 10)
	coord.start_battle(true)

	# Pastikan seluruh entity_id (regular + pending boss) 100% unik
	var seen_ids: Dictionary = {}
	var ents: Array = coord.get_battle_monster_entities()
	var pending_boss: MonsterEntity = coord.get_battle_pending_boss_entity()
	for raw_e in ents:
		var e: MonsterEntity = raw_e as MonsterEntity
		if e.entity_id.is_empty() or seen_ids.has(e.entity_id):
			return false
		seen_ids[e.entity_id] = true
	if pending_boss == null or seen_ids.has(pending_boss.entity_id):
		return false
	seen_ids[pending_boss.entity_id] = true

	# Kalahkan seluruh regular -> trigger Dullahan -> kalahkan Dullahan 2x -> VICTORY
	for raw_e in ents:
		var e: MonsterEntity = raw_e as MonsterEntity
		e.apply_damage(e.max_hp, 1)
	coord.step_simulation() # Dullahan spawn!

	var boss_ent: MonsterEntity = null
	for raw_e in coord.get_battle_monster_entities():
		var e: MonsterEntity = raw_e as MonsterEntity
		if e.is_boss:
			boss_ent = e
			break
	if boss_ent == null:
		return false
	boss_ent.apply_damage_with_mechanics(2000, 999, 1) # Resurrect 1x
	boss_ent.apply_damage_with_mechanics(2000, 999, 2) # Final death
	coord.step_simulation() # Victory!

	if not coord.is_battle_finished() or not coord.is_battle_victory():
		return false
	var res: Dictionary = coord.get_current_state().last_battle_result
	var cores: Dictionary = res.get("monster_cores_by_class", {})
	# Wave 10: 240 Basic + 6 Elite + 1 Boss = 247 cores tepat (zero double reward!)
	if int(res.get("loot_monster_core", -1)) != 247:
		return false
	if int(cores.get(MonsterTaxonomy.CORE_BASIC, -1)) != 240:
		return false
	if int(cores.get(MonsterTaxonomy.CORE_ELITE, -1)) != 6:
		return false
	if int(cores.get(MonsterTaxonomy.CORE_BOSS, -1)) != 1:
		return false

	# Settlement duplicate guard
	var s1: bool = coord.settle_battle_rewards(res)
	var s2: bool = coord.settle_battle_rewards(res)
	if not s1 or s2:
		return false
	return true


# ==============================================================================
# TEST 21: Orc Berserker, Crystal Golem, & Bloodwing Bat mechanics individual
# ==============================================================================
func _test_21_orc_berserker_crystal_golem_bloodwing_bat_individual_mechanics() -> bool:
	var reg := _make_registry()
	var engine := CombatEngine.new()

	# A. Orc Berserker: HP <= 50% -> +50% ATK, +50% DEF, +50% ASPD
	var orc_b := MonsterEntity.from_enemy_content(reg.get_enemy(Phase8BMonsterCatalog.ID_ORC_BERSERKER), MonsterEntity.LANE_CENTER, 1, "t21_orcb")
	var ob_full := orc_b.get_effective_combat_stats([])
	orc_b.apply_damage(int(ceil(float(orc_b.max_hp) * 0.55)), 1)
	var ob_enraged := orc_b.get_effective_combat_stats([])
	if float(ob_enraged["atk"]) <= float(ob_full["atk"]) * 1.49:
		return false
	if float(ob_enraged["def"]) <= float(ob_full["def"]) * 1.49:
		return false
	if float(ob_enraged["aspd"]) <= float(ob_full["aspd"]) * 1.49:
		return false

	# B. Crystal Golem: HP >= 75% -> +50% DEF, +50% MDEF; di bawah 75% hilang
	var cg := MonsterEntity.from_enemy_content(reg.get_enemy(Phase8BMonsterCatalog.ID_CRYSTAL_GOLEM), MonsterEntity.LANE_CENTER, 1, "t21_cg")
	var cg_high := cg.get_effective_combat_stats([])
	if float(cg_high["def"]) <= float(cg.def) * 1.49 or float(cg_high["mdef"]) <= float(cg.mdef) * 1.49:
		return false
	cg.apply_damage(int(ceil(float(cg.max_hp) * 0.30)), 1)
	var cg_low := cg.get_effective_combat_stats([])
	if absf(float(cg_low["def"]) - float(cg.def)) > 0.01 or absf(float(cg_low["mdef"]) - float(cg.mdef)) > 0.01:
		return false

	# C. Bloodwing Bat: heal 100% dari damage post-mitigasi MILIKNYA SENDIRI (baik vs Defender maupun vs Wall)
	var bat := MonsterEntity.from_enemy_content(reg.get_enemy(Phase8BMonsterCatalog.ID_BLOODWING_BAT), MonsterEntity.LANE_RIGHT, 1, "t21_bat")
	bat.tactical_zone = 6
	bat.at_wall = true
	bat.apply_damage(50, 1)
	var hp_damaged: int = bat.current_hp
	var fort := FortressModel.new(1000, 0)
	var tick_wall := engine.step_simulation_tick(0, {
		"monster_entities": [bat],
		"deployments": [],
		"party_heroes": [],
		"fortress": fort,
		"party_tactical_zone": 2,
		"battle_seed": 77
	})
	var wall_dmg: int = int(tick_wall.get("wall_damage", 0))
	if wall_dmg <= 0 or bat.current_hp != mini(bat.max_hp, hp_damaged + wall_dmg):
		return false
	return true


# ==============================================================================
# TEST 22: Performance & Memory Benchmarks (Wave 1, Wave 10, Wave 99 = 3.700, Wave 100 = 2.467)
# ==============================================================================
func _test_22_wave_1_10_99_100_performance_and_memory_benchmarks() -> bool:
	var reg := _make_registry()
	var engine := CombatEngine.new()
	var wave_gen := WaveGenerator.new()

	var scenarios: Array[Dictionary] = [
		{"label": "Wave 1 (Goblin 185)", "wave": 1, "seed": 1001, "cfg": {"wave_family_overrides": {1: MonsterTaxonomy.FAMILY_GOBLIN}}},
		{"label": "Wave 10 (Skeleton+Boss 247)", "wave": 10, "seed": 1010, "cfg": {}},
		{"label": "Wave 99 (Goblin 3700)", "wave": 99, "seed": 1099, "cfg": {"wave_family_overrides": {99: MonsterTaxonomy.FAMILY_GOBLIN}}},
		{"label": "Wave 100 (Skeleton+Boss 2467)", "wave": 100, "seed": 1100, "cfg": {}}
	]

	for sc in scenarios:
		MonsterEntity.reset_id_registry_for_testing()
		var w_num: int = int(sc["wave"])
		var s_val: int = int(sc["seed"])
		var cfg: Dictionary = sc["cfg"] as Dictionary

		var mem_before: int = OS.get_static_memory_usage()
		var t_gen0: int = Time.get_ticks_usec()
		var manifest: IndividualSpawnManifest = IndividualSpawnManifest.generate_for_wave(w_num, s_val, reg, cfg)
		var gen_ms: float = float(Time.get_ticks_usec() - t_gen0) / 1000.0
		var mem_after: int = OS.get_static_memory_usage()
		var mem_delta_kb: float = float(maxi(0, mem_after - mem_before)) / 1024.0

		if manifest == null or not manifest.is_valid():
			printerr("Benchmark manifest invalid for %s: %s" % [sc["label"], str(manifest.get_validation_errors() if manifest != null else [])])
			return false

		var entities: Array = []
		var pending_boss: MonsterEntity = null
		for se in manifest.entries:
			var ent: MonsterEntity = se.entity
			var obj_ref: Object = ent
			if obj_ref is Node:
				printerr("MonsterEntity must NOT be a Node!")
				return false
			if se.is_boss:
				pending_boss = ent
			else:
				entities.append(ent)

		# Benchmark target selection across all regular entities
		var dep_l := DeploymentComposition.new(10, "SWORD", "SHIELD", "HEAVY_ARMOR", "", "FRONTLINE")
		dep_l.set_tactical_zone(1)
		var dep_c := DeploymentComposition.new(10, "SWORD", "NONE", "NONE", "", "FRONTLINE")
		dep_c.set_tactical_zone(2)
		var hero := HeroModel.new("b_h", "Bench Hero", 1, 5, HeroRole.KNIGHT, HeroLifecycleState.BATTLE_ACTIVE)
		var t_tgt0: int = Time.get_ticks_usec()
		for raw_e in entities:
			engine.select_individual_monster_target(raw_e as MonsterEntity, [dep_l, dep_c], [hero], 5)
		var tgt_ms: float = float(Time.get_ticks_usec() - t_tgt0) / 1000.0

		# Benchmark 5 individual combat simulation ticks (memaksa entitas masuk approach -> zone 1..6)
		var fort := FortressModel.new(500000, 10)
		var tick_ctx: Dictionary = {
			"monster_entities": entities,
			"pending_boss_entity": pending_boss,
			"deployments": [dep_l, dep_c],
			"party_heroes": [hero],
			"fortress": fort,
			"party_tactical_zone": 5,
			"boss_spawned": false,
			"initial_threat_budget": manifest.total_threat_budget,
			"boss_spawn_threshold_ratio": 0.50,
			"battle_seed": s_val
		}
		var t_sim0: int = Time.get_ticks_usec()
		for t_i in range(5):
			tick_ctx["battle_seed"] = s_val + t_i
			engine.step_simulation_tick(t_i, tick_ctx)
		var sim_total_ms: float = float(Time.get_ticks_usec() - t_sim0) / 1000.0
		var sim_avg_ms: float = sim_total_ms / 5.0

		# Legacy EnemyGroup aggregate tick baseline comparison untuk wave yang sama
		var wc = wave_gen.generate_phase8_wave(w_num, s_val, reg, cfg)
		var legacy_ctx: Dictionary = wave_gen.build_battle_runtime_context(wc, reg, s_val, cfg)
		var fort_leg := FortressModel.new(500000, 10)
		var dep_l2 := DeploymentComposition.new(10, "SWORD", "SHIELD", "HEAVY_ARMOR", "", "FRONTLINE")
		dep_l2.set_tactical_zone(1)
		var dep_c2 := DeploymentComposition.new(10, "SWORD", "NONE", "NONE", "", "FRONTLINE")
		dep_c2.set_tactical_zone(2)
		var l_step_ctx: Dictionary = {
			"enemy_groups": legacy_ctx.get("enemy_groups", []),
			"pending_boss": legacy_ctx.get("pending_boss", null),
			"deployments": [dep_l2, dep_c2],
			"party_heroes": [hero],
			"fortress": fort_leg,
			"party_tactical_zone": 5,
			"boss_spawned": false,
			"initial_threat_budget": manifest.total_threat_budget,
			"boss_spawn_threshold_ratio": 0.50,
			"battle_seed": s_val
		}
		var t_leg0: int = Time.get_ticks_usec()
		for t_i in range(5):
			l_step_ctx["battle_seed"] = s_val + t_i
			engine.step_simulation_tick(t_i, l_step_ctx)
		var leg_avg_ms: float = float(Time.get_ticks_usec() - t_leg0) / 1000.0 / 5.0

		print("[BENCH] %s | entities=%d | gen=%.2fms | target_all=%.2fms | ind_tick_avg=%.2fms | legacy_tick_avg=%.2fms | mem_delta=%.1fKB" % [
			sc["label"], manifest.entries.size(), gen_ms, tgt_ms, sim_avg_ms, leg_avg_ms, mem_delta_kb
		])

		# Pastikan batas kesehatan Wave 99 & 100 terpenuhi
		if w_num == 99 and manifest.entries.size() != 3700:
			return false
		if w_num == 100 and manifest.entries.size() != 2467:
			return false

		manifest.release_identities()
		if MonsterEntity.get_registered_id_count() != 0:
			return false
	return true


# ==============================================================================
# TEST 23–30: COMPATIBILITY ADAPTER OPTION A & SINGLE-SOURCE-OF-TRUTH REGRESSION
# ==============================================================================

func _test_23_adapter_overkill_kills_only_one_monster_option_a() -> bool:
	var m1 := MonsterEntity.new("enemy.goblin", 30, 8, 2, 1, 1.0, 1, MonsterEntity.LANE_LEFT, "t23_m1")
	var m2 := MonsterEntity.new("enemy.goblin", 30, 8, 2, 1, 1.0, 1, MonsterEntity.LANE_LEFT, "t23_m2")
	var m3 := MonsterEntity.new("enemy.goblin", 30, 8, 2, 1, 1.0, 1, MonsterEntity.LANE_LEFT, "t23_m3")
	var adapter := EnemyGroupEntityAdapter.new("ad_t23", [m1, m2, m3])

	# Satu serangan overkill 100 damage ke adapter -> HANYA m1 yang mati, m2 & m3 utuh!
	var dealt: int = adapter.apply_damage(100)
	if dealt != 30:
		return false
	if not m1.is_dead() or m1.current_hp != 0:
		return false
	if not m2.is_entity_alive() or m2.current_hp != 30:
		return false
	if not m3.is_entity_alive() or m3.current_hp != 30:
		return false
	if adapter.is_defeated() or adapter.quantity != 2:
		return false
	return true


func _test_24_adapter_second_monster_hp_untouched_and_actual_damage_exact() -> bool:
	var m1 := MonsterEntity.new("enemy.goblin", 30, 8, 2, 1, 1.0, 1, MonsterEntity.LANE_CENTER, "t24_m1")
	var m2 := MonsterEntity.new("enemy.goblin", 30, 8, 2, 1, 1.0, 1, MonsterEntity.LANE_CENTER, "t24_m2")
	var adapter := EnemyGroupEntityAdapter.new("ad_t24", [m1, m2])

	# Kurangi dulu m1 menjadi 12 HP, lalu serang 100 damage -> actual_damage wajib tepat 12, m2 tetap 30 HP!
	var d1: int = adapter.apply_damage(18)
	if d1 != 18 or m1.current_hp != 12 or m2.current_hp != 30:
		return false
	var d2: int = adapter.apply_damage(100)
	if d2 != 12:
		return false
	if not m1.is_dead() or m1.current_hp != 0:
		return false
	if not m2.is_entity_alive() or m2.current_hp != 30:
		return false
	return true


func _test_25_adapter_excess_damage_never_spills_across_sequential_strikes() -> bool:
	var m1 := MonsterEntity.new("enemy.goblin", 30, 8, 2, 1, 1.0, 1, MonsterEntity.LANE_RIGHT, "t25_m1")
	var m2 := MonsterEntity.new("enemy.goblin", 30, 8, 2, 1, 1.0, 1, MonsterEntity.LANE_RIGHT, "t25_m2")
	var adapter := EnemyGroupEntityAdapter.new("ad_t25", [m1, m2])

	# Serangan 1: 9999 damage -> bunuh m1 saja (actual 30), 9969 excess dibuang, m2 tetap 30 HP
	if adapter.apply_damage(9999) != 30:
		return false
	if not m1.is_dead() or m2.current_hp != 30 or not m2.is_entity_alive():
		return false
	# Serangan 2: 10 damage -> mengenai m2 sekarang (actual 10, sisa 20 HP)
	if adapter.apply_damage(10) != 10:
		return false
	if m2.current_hp != 20 or not m2.is_entity_alive():
		return false
	# Serangan 3: 500 damage -> bunuh m2 (actual 20), 480 excess dibuang
	if adapter.apply_damage(500) != 20:
		return false
	if not m2.is_dead() or m2.current_hp != 0 or not adapter.is_defeated():
		return false
	return true


func _test_26_adapter_read_model_syncs_quantity_hp_pool_max_hp_pool() -> bool:
	var m1 := MonsterEntity.new("enemy.goblin", 30, 8, 2, 1, 1.0, 1, MonsterEntity.LANE_LEFT, "t26_m1")
	var m2 := MonsterEntity.new("enemy.goblin", 30, 8, 2, 1, 1.0, 1, MonsterEntity.LANE_LEFT, "t26_m2")
	var adapter := EnemyGroupEntityAdapter.new("ad_t26", [m1, m2])

	if adapter.quantity != 2 or adapter.current_hp_pool != 60 or adapter.max_hp_pool != 60:
		return false

	# Serangan overkill ke m1 -> quantity=1, current_hp_pool=30, max_hp_pool tetap 60
	adapter.apply_damage(100)
	if adapter.quantity != 1 or adapter.current_hp_pool != 30 or adapter.max_hp_pool != 60:
		return false

	# Mutasi langsung pada m2 -> to_dictionary() & get_hp_ratio() wajib menyinkronkan dari backing entity
	m2.apply_damage(15, 3)
	var d: Dictionary = adapter.to_dictionary()
	if int(d.get("quantity", -1)) != 1 or int(d.get("current_hp_pool", -1)) != 15 or int(d.get("max_hp_pool", -1)) != 60:
		return false
	if absf(adapter.get_hp_ratio() - 0.25) > 0.001:
		return false

	# Bunuh m2 -> quantity=0, current_hp_pool=0, max_hp_pool=60, is_defeated=true
	adapter.apply_damage(999)
	if adapter.quantity != 0 or adapter.current_hp_pool != 0 or adapter.max_hp_pool != 60 or not adapter.is_defeated():
		return false
	return true


func _test_27_adapter_dead_backing_entities_ignore_damage_and_never_revive() -> bool:
	var m1 := MonsterEntity.new("enemy.goblin", 30, 8, 2, 1, 1.0, 1, MonsterEntity.LANE_CENTER, "t27_m1")
	var m2 := MonsterEntity.new("enemy.goblin", 30, 8, 2, 1, 1.0, 1, MonsterEntity.LANE_CENTER, "t27_m2")
	m1.apply_damage(30, 1)
	m2.apply_damage(30, 2)
	var adapter := EnemyGroupEntityAdapter.new("ad_t27", [m1, m2])

	if not adapter.is_defeated() or adapter.quantity != 0 or adapter.current_hp_pool != 0:
		return false
	# Serangan berulang & damage negatif/0 tidak boleh menghidupkan atau mengubah HP apa pun
	if adapter.apply_damage(100) != 0 or adapter.apply_damage(0) != 0 or adapter.apply_damage(-50) != 0:
		return false
	var mech_res := adapter.apply_damage_with_mechanics(100, 42, 0)
	if int(mech_res.get("actual_damage", -1)) != 0 or not bool(mech_res.get("defeated", false)):
		return false
	if adapter.apply_blood_drain(50) != 0:
		return false
	if not m1.is_dead() or m1.current_hp != 0 or not m2.is_dead() or m2.current_hp != 0:
		return false
	if not adapter.is_defeated() or adapter.quantity != 0 or adapter.current_hp_pool != 0:
		return false
	return true


func _test_28_adapter_apply_damage_with_mechanics_no_spillover() -> bool:
	var reg := _make_registry()
	var sk_data = reg.get_enemy(Phase8BMonsterCatalog.ID_SKELETON_KNIGHT)
	var sk1 := MonsterEntity.from_enemy_content(sk_data, MonsterEntity.LANE_CENTER, 1, "t28_sk1")
	var sk2 := MonsterEntity.from_enemy_content(sk_data, MonsterEntity.LANE_CENTER, 1, "t28_sk2")
	var adapter := EnemyGroupEntityAdapter.new("ad_t28", [sk1, sk2])

	# Overkill 1000 damage melalui apply_damage_with_mechanics -> HANYA sk1 yang terkena & resurrect 1x, sk2 tetap full HP!
	var r1: Dictionary = adapter.apply_damage_with_mechanics(1000, 42, 0)
	if int(r1.get("actual_damage", 0)) != sk1.max_hp:
		return false
	if int(r1.get("discarded_excess", 0)) != (1000 - sk1.max_hp):
		return false
	if not bool(r1.get("resurrected", false)) or sk1.resurrection_count != 1:
		return false
	if sk2.current_hp != sk2.max_hp or sk2.resurrection_count != 0 or not sk2.is_entity_alive():
		return false

	# Non-resurrect monsters via apply_damage_with_mechanics -> excess dibuang, monster ke-2 tidak tersentuh
	var g1 := MonsterEntity.new("enemy.goblin", 30, 8, 2, 1, 1.0, 1, MonsterEntity.LANE_LEFT, "t28_g1")
	var g2 := MonsterEntity.new("enemy.goblin", 30, 8, 2, 1, 1.0, 1, MonsterEntity.LANE_LEFT, "t28_g2")
	var ad_g := EnemyGroupEntityAdapter.new("ad_t28_g", [g1, g2])
	var rg: Dictionary = ad_g.apply_damage_with_mechanics(100, 42, 1)
	if int(rg.get("actual_damage", -1)) != 30 or int(rg.get("discarded_excess", -1)) != 70:
		return false
	if not g1.is_dead() or g1.current_hp != 0:
		return false
	if not g2.is_entity_alive() or g2.current_hp != 30:
		return false
	if ad_g.is_defeated() or ad_g.quantity != 1 or ad_g.current_hp_pool != 30:
		return false
	return true


func _test_29_adapter_blood_drain_and_read_model_never_create_dual_truth() -> bool:
	var reg := _make_registry()
	var bat_data = reg.get_enemy(Phase8BMonsterCatalog.ID_BLOODWING_BAT)
	var b1 := MonsterEntity.from_enemy_content(bat_data, MonsterEntity.LANE_RIGHT, 1, "t29_b1")
	var b2 := MonsterEntity.from_enemy_content(bat_data, MonsterEntity.LANE_RIGHT, 1, "t29_b2")
	b1.apply_damage(20, 1)
	b2.apply_damage(20, 1)
	var hp1_before: int = b1.current_hp
	var hp2_before: int = b2.current_hp
	var adapter := EnemyGroupEntityAdapter.new("ad_t29", [b1, b2])

	# Blood drain via adapter HANYA menyembuhkan b1 (target tunggal), bukan b2, dan sinkron ke adapter
	var healed: int = adapter.apply_blood_drain(15)
	if healed != 15 or b1.current_hp != hp1_before + 15 or b2.current_hp != hp2_before:
		return false
	if adapter.current_hp_pool != (b1.current_hp + b2.current_hp):
		return false

	# Clone dari adapter tidak memutasi backing entity asli
	var snap_clone: EnemyGroup = adapter.clone()
	snap_clone.apply_damage(999)
	if b1.current_hp != hp1_before + 15 or b2.current_hp != hp2_before:
		return false
	return true


func _test_30_adapter_individual_reward_claimed_strictly_once() -> bool:
	var reg := _make_registry()
	var g_data = reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN)
	var g1 := MonsterEntity.from_enemy_content(g_data, MonsterEntity.LANE_LEFT, 1, "t30_g1")
	var g2 := MonsterEntity.from_enemy_content(g_data, MonsterEntity.LANE_LEFT, 1, "t30_g2")
	var adapter := EnemyGroupEntityAdapter.new("ad_t30", [g1, g2])

	# Bunuh hanya g1 melalui adapter -> g2 masih hidup
	if adapter.apply_damage(1000) != g1.max_hp:
		return false
	if not g1.is_dead() or not g2.is_entity_alive():
		return false

	# Reward pertama: hanya g1 yang diklaim (1 core, 1 material); g2 hidup = 0 reward
	var rew1 := CombatEngine.calculate_individual_battle_rewards([g1, g2], true, false)
	if int(rew1.get("total_monster_cores", -1)) != 1:
		return false
	if not g1.reward_settled or g2.reward_settled:
		return false

	# Panggilan kedua sebelum g2 mati -> 0 reward (g1 tidak diklaim ulang)
	var rew2 := CombatEngine.calculate_individual_battle_rewards([g1, g2], true, false)
	if int(rew2.get("total_monster_cores", -1)) != 0:
		return false

	# Bunuh g2 melalui adapter -> klaim berikutnya hanya untuk g2 (+1 core, bukan 2!)
	if adapter.apply_damage(1000) != g2.max_hp:
		return false
	var rew3 := CombatEngine.calculate_individual_battle_rewards([g1, g2], true, false)
	if int(rew3.get("total_monster_cores", -1)) != 1 or not g2.reward_settled:
		return false

	# Panggilan keempat -> 0 reward
	var rew4 := CombatEngine.calculate_individual_battle_rewards([g1, g2], true, false)
	if int(rew4.get("total_monster_cores", -1)) != 0:
		return false
	return true


# ==============================================================================
# TEST 31–36: WALL-ONLY DEFENSE HP SINGLE SOURCE OF TRUTH REGRESSION
# ==============================================================================

func _test_31_wall_hp_is_single_defense_hp_source_of_truth() -> bool:
	var fort := FortressModel.new(1000, 40, 500, 300)
	# Satu sumber kebenaran: wall_hp == current_hp == gate_hp == 1000
	if fort.wall_max_hp != 1000 or fort.wall_hp != 1000:
		return false
	if fort.max_hp != 1000 or fort.current_hp != 1000:
		return false
	if fort.gate_max_hp != 1000 or fort.gate_hp != 1000:
		return false

	# damage_gate & repair_gate adalah deprecated no-op (tidak boleh membuat Gate HP atau mengubah Wall HP)
	if fort.damage_gate(250) != 0 or fort.wall_hp != 1000:
		return false
	fort.gate_hp = 0 # Setter no-op -> tidak boleh merusak Wall HP!
	if fort.wall_hp != 1000 or fort.is_wall_destroyed() or fort.is_destroyed():
		return false

	# Damage ke Wall mengurangi wall_hp & semua alias membaca nilai Wall yang sama
	var dealt: int = fort.damage_wall(120)
	if dealt != 120 or fort.wall_hp != 880 or fort.current_hp != 880 or fort.gate_hp != 880:
		return false
	if fort.repair_gate(50) != 0 or fort.wall_hp != 880:
		return false
	if fort.repair_wall(60) != 60 or fort.wall_hp != 940 or fort.current_hp != 940:
		return false
	return fort.validate_invariants()


func _test_32_monsters_in_zones_4_5_6_all_attack_wall_zero_gate_damage() -> bool:
	var reg := _make_registry()
	var orc_data = reg.get_enemy(Phase8BMonsterCatalog.ID_ORC)
	var engine := CombatEngine.new()

	var zone_lane_pairs: Array[Dictionary] = [
		{"tz": 4, "lane": MonsterEntity.LANE_LEFT, "eid": "t32_z4"},
		{"tz": 5, "lane": MonsterEntity.LANE_CENTER, "eid": "t32_z5"},
		{"tz": 6, "lane": MonsterEntity.LANE_RIGHT, "eid": "t32_z6"}
	]

	for pair in zone_lane_pairs:
		var fort := FortressModel.new(500, 0)
		var m := MonsterEntity.from_enemy_content(orc_data, str(pair["lane"]), 1, str(pair["eid"]))
		m.tactical_zone = int(pair["tz"])
		m.at_wall = true

		var res := engine.step_simulation_tick(0, {
			"monster_entities": [m],
			"deployments": [],
			"party_heroes": [],
			"fortress": fort,
			"party_tactical_zone": 1, # Defender berada di front, rear zone kosong
			"battle_seed": 42 + int(pair["tz"])
		})
		var w_dmg: int = int(res.get("wall_damage", 0))
		if w_dmg <= 0 or fort.wall_hp != 500 - w_dmg:
			return false
		# Tidak ada Gate HP terpisah yang menyimpang dari Wall HP
		if fort.gate_hp != fort.wall_hp or fort.current_hp != fort.wall_hp:
			return false
		# Semua event damage bertarget "WALL" (bukan "GATE" / "FORTRESS")
		var found_wall_ev: bool = false
		for ev in res.get("events", []):
			if str(ev.get("type", "")) == "WALL_DAMAGE":
				if str(ev.get("target", "")) != "WALL" or int(ev.get("tactical_zone", 0)) != int(pair["tz"]):
					return false
				if int(ev.get("wall_hp", -1)) != fort.wall_hp:
					return false
				found_wall_ev = true
			if str(ev.get("target", "")) == "GATE":
				return false
		if not found_wall_ev:
			return false
	return true


func _test_33_no_separate_fortress_or_gate_hp_controls_game_over() -> bool:
	var reg := _make_registry()
	var goblin_data = reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN)
	var engine := CombatEngine.new()

	var fort := FortressModel.new(200, 0)
	fort.gate_hp = 0 # No-op: tidak boleh memicu Game Over sementara Wall HP > 0
	var m := MonsterEntity.from_enemy_content(goblin_data, MonsterEntity.LANE_CENTER, 1, "t33_g")
	m.tactical_zone = 5
	m.at_wall = true

	# Wall masih punya 200 HP -> 1 tick goblin (~4 dmg) -> Wall HP masih positif -> BUKAN Game Over!
	var res_alive := engine.step_simulation_tick(0, {
		"monster_entities": [m],
		"deployments": [],
		"party_heroes": [],
		"fortress": fort,
		"party_tactical_zone": 1,
		"battle_seed": 111
	})
	if fort.wall_hp <= 0 or fort.is_wall_destroyed() or bool(res_alive.get("game_over", true)) or bool(res_alive.get("is_finished", true)):
		return false

	# Turunkan Wall HP ke 1 lalu 1 serangan lagi -> Wall HP 0 -> Game Over!
	fort.damage_wall(fort.wall_hp - 1)
	var res_dead := engine.step_simulation_tick(1, {
		"monster_entities": [m],
		"deployments": [],
		"party_heroes": [],
		"fortress": fort,
		"party_tactical_zone": 1,
		"battle_seed": 112
	})
	if fort.wall_hp != 0 or not fort.is_wall_destroyed() or not bool(res_dead.get("game_over", false)) or not bool(res_dead.get("is_finished", false)):
		return false
	return not bool(res_dead.get("victory", true))


func _test_34_wall_hp_zero_game_over_and_beats_same_tick_victory() -> bool:
	var reg := _make_registry()
	var engine := CombatEngine.new()
	var fort := FortressModel.new(100, 0)
	fort.damage_wall(96) # Wall HP tersisa 4

	# Musuh 1 di Zone 5 menghancurkan sisa 4 Wall HP; Musuh 2 di Zone 2 dibunuh Hero pada tick SAMA!
	var m_wall := MonsterEntity.from_enemy_content(reg.get_enemy(Phase8BMonsterCatalog.ID_ORC), MonsterEntity.LANE_CENTER, 1, "t34_w")
	m_wall.tactical_zone = 5
	m_wall.at_wall = true
	var m_kill := MonsterEntity.from_enemy_content(reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN), MonsterEntity.LANE_CENTER, 1, "t34_k")
	m_kill.tactical_zone = 2
	var hero := HeroModel.new("h34", "Slayer", 1, 5, HeroRole.KNIGHT, HeroLifecycleState.BATTLE_ACTIVE)
	hero.base_atk = 500

	var res := engine.step_simulation_tick(0, {
		"monster_entities": [m_wall, m_kill],
		"deployments": [],
		"party_heroes": [hero],
		"fortress": fort,
		"party_tactical_zone": 2,
		"battle_seed": 34
	})
	if fort.wall_hp != 0 or not fort.is_wall_destroyed():
		return false
	if not bool(res.get("game_over", false)) or bool(res.get("victory", true)) or not bool(res.get("is_finished", false)):
		return false

	# Verifikasi exact tie: seluruh musuh sudah mati saat Wall HP == 0 -> Game Over tetap mengalahkan Victory
	m_wall.apply_damage(m_wall.max_hp, 1)
	var tie := engine.step_simulation_tick(1, {
		"monster_entities": [m_wall, m_kill],
		"deployments": [],
		"party_heroes": [hero],
		"fortress": fort,
		"party_tactical_zone": 2,
		"battle_seed": 35
	})
	return bool(tie.get("all_enemies_defeated", false)) and bool(tie.get("game_over", false)) and (not bool(tie.get("victory", true)))


func _test_35_repair_restores_wall_hp_within_max_and_rejects_gate_repair() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("t35_repair", 42)
	coord.set_treasury_gold(500)
	coord.allocate_workers(2, 0, 0)

	# Kurangi Wall HP 120 -> 880 / 1000
	coord._fortress.damage_wall(120)
	if coord._fortress.wall_hp != 880:
		return false

	# Jalur repair GATE ditolak (tidak ada Gate HP terpisah)
	if coord.can_repair_structure("GATE", 50) or coord.repair_structure("GATE", 50):
		return false
	if coord._fortress.wall_hp != 880:
		return false

	# repair_wall(50) memulihkan Wall HP -> 930
	if not coord.repair_wall(50) or coord._fortress.wall_hp != 930:
		return false

	# Over-repair 200 -> hanya memulihkan 70 hingga cap wall_max_hp (1000)
	if not coord.repair_wall(200) or coord._fortress.wall_hp != 1000:
		return false

	# Sudah penuh -> repair ditolak
	if coord.can_repair_structure("WALL", 10) or coord.repair_wall(10):
		return false
	return true


func _test_36_snapshot_and_debug_telemetry_read_same_wall_hp() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("t36_sync", 77)
	coord.set_treasury_gold(500)
	coord.allocate_workers(2, 0, 0)

	# 1. Awal sesi: semua sumber baca = 1000
	var s0 := coord.get_current_state()
	var t0 := coord.get_wave_debug_telemetry()
	if s0.wall_hp != 1000 or s0.wall_max_hp != 1000 or s0.fortress_hp != 1000 or s0.gate_hp != 1000:
		return false
	if int(s0.fortress_data.get("wall_hp", -1)) != 1000 or int(s0.fortress_data.get("current_hp", -1)) != 1000:
		return false
	if int(t0.get("wall_hp", -1)) != 1000 or int(t0.get("wall_max_hp", -1)) != 1000:
		return false

	# 2. Masuk battle, biarkan musuh maju hingga menyerang Wall (hingga 30 tick untuk family lambat seperti Golem)
	_advance_to_wave_preview(coord, 1)
	coord.start_battle(true)
	for _i in range(30):
		if not coord.is_battle_finished():
			coord.step_simulation()
			if coord._fortress.wall_hp < 1000:
				break
	if coord._fortress.wall_hp >= 1000:
		return false

	var s1 := coord.get_current_state()
	var t1 := coord.get_wave_debug_telemetry()
	var expected_hp: int = coord._fortress.wall_hp
	if s1.wall_hp != expected_hp or s1.fortress_hp != expected_hp or s1.gate_hp != expected_hp:
		return false
	if int(s1.fortress_data.get("wall_hp", -1)) != expected_hp or int(s1.fortress_data.get("current_hp", -1)) != expected_hp:
		return false
	if int(t1.get("wall_hp", -1)) != expected_hp:
		return false
	# Roundtrip GameStateSnapshot tetap konsisten
	var rt := GameStateSnapshot.from_dictionary(s1.to_dictionary())
	return rt.wall_hp == expected_hp and rt.wall_max_hp == coord._fortress.wall_max_hp and rt.fortress_hp == expected_hp


# ==============================================================================
# TEST 37–38: WALL OVERKILL DAMAGE ACCOUNTING & BLOOD DRAIN ACCURACY
# ==============================================================================

func _test_37_wall_take_damage_caps_actual_damage_to_remaining_hp() -> bool:
	# 1. Normal damage (armor 0): Wall 100 HP, 30 dmg -> Wall 70, return 30
	var f_norm := FortressModel.new(100, 0)
	if f_norm.take_wall_damage(30) != 30 or f_norm.wall_hp != 70:
		return false
	# Damage nol dan negatif ditolak aman (return 0, HP tidak berubah)
	if f_norm.take_wall_damage(0) != 0 or f_norm.take_wall_damage(-50) != 0 or f_norm.wall_hp != 70:
		return false

	# 2. Overkill dengan sisa Wall HP lebih kecil dari damage (armor 0): Wall 10 HP, 100 dmg -> Wall 0, return 10
	var f_over := FortressModel.new(100, 0)
	f_over.damage_wall(90)
	if f_over.wall_hp != 10:
		return false
	var actual_over: int = f_over.take_wall_damage(100)
	if actual_over != 10 or f_over.wall_hp != 0 or not f_over.is_wall_destroyed():
		return false
	# Wall sudah 0 HP -> return 0
	if f_over.take_wall_damage(100) != 0 or f_over.wall_hp != 0:
		return false

	# 3. Overkill dengan armor (armor 40): Wall 10 HP, raw 100 -> post-armor 78 > 10 -> return 10, Wall 0
	var f_arm := FortressModel.new(100, 40)
	f_arm.damage_wall(90)
	if f_arm.take_wall_damage(100) != 10 or f_arm.wall_hp != 0 or not f_arm.is_wall_destroyed():
		return false

	# 4. Wall HP tepat 1 -> overkill 500 dmg -> return tepat 1, Wall 0
	var f_one := FortressModel.new(100, 40)
	f_one.damage_wall(99)
	if f_one.wall_hp != 1:
		return false
	var actual_one: int = f_one.take_wall_damage(500)
	if actual_one != 1 or f_one.wall_hp != 0 or not f_one.is_wall_destroyed():
		return false
	return f_one.take_wall_damage(500) == 0


func _test_38_wall_overkill_telemetry_and_blood_drain_use_actual_hp_lost() -> bool:
	var reg := _make_registry()
	var engine := CombatEngine.new()

	# A. Bloodwing Bat menyerang Wall bersisa 3 HP (overkill: wall_raw = 10 > 3)
	# -> wall_damage == 3, event WALL_DAMAGE.damage == 3, Blood Drain heal tepat 3 (bukan 10)!
	var fort := FortressModel.new(100, 0)
	fort.damage_wall(97) # Sisa tepat 3 HP
	var bat := MonsterEntity.from_enemy_content(reg.get_enemy(Phase8BMonsterCatalog.ID_BLOODWING_BAT), MonsterEntity.LANE_RIGHT, 1, "t38_bat")
	bat.tactical_zone = 6
	bat.at_wall = true
	bat.apply_damage(30, 1)
	var bat_hp_before: int = bat.current_hp

	var res := engine.step_simulation_tick(0, {
		"monster_entities": [bat],
		"deployments": [],
		"party_heroes": [],
		"fortress": fort,
		"party_tactical_zone": 1,
		"battle_seed": 38
	})
	if fort.wall_hp != 0 or not fort.is_wall_destroyed() or not bool(res.get("game_over", false)):
		return false
	if int(res.get("wall_damage", -1)) != 3:
		return false
	if bat.current_hp != bat_hp_before + 3:
		return false

	var wall_ev_ok: bool = false
	var drain_ev_ok: bool = false
	for ev in res.get("events", []):
		var et: String = str(ev.get("type", ""))
		if et == "WALL_DAMAGE":
			wall_ev_ok = int(ev.get("damage", -1)) == 3 and int(ev.get("wall_hp", -1)) == 0 and bool(ev.get("destroyed", false))
		elif et == "BLOOD_DRAIN_HEAL":
			drain_ev_ok = int(ev.get("healed", -1)) == 3 and int(ev.get("actual_damage", -1)) == 3 and str(ev.get("target", "")) == "WALL"
	if not wall_ev_ok or not drain_ev_ok:
		return false

	# B. Dua lane menyerang Wall bersisa 5 HP pada tick yang sama:
	# Zone 4 Orc menghancurkan 5 HP terakhir -> Zone 6 Bloodwing Bat menemui Wall 0 HP -> 0 damage & 0 Blood Drain!
	var fort2 := FortressModel.new(100, 0)
	fort2.damage_wall(95) # Sisa 5 HP
	var orc_z4 := MonsterEntity.from_enemy_content(reg.get_enemy(Phase8BMonsterCatalog.ID_ORC), MonsterEntity.LANE_LEFT, 1, "t38_orc")
	orc_z4.tactical_zone = 4
	orc_z4.at_wall = true
	var bat_z6 := MonsterEntity.from_enemy_content(reg.get_enemy(Phase8BMonsterCatalog.ID_BLOODWING_BAT), MonsterEntity.LANE_RIGHT, 1, "t38_bat2")
	bat_z6.tactical_zone = 6
	bat_z6.at_wall = true
	bat_z6.apply_damage(30, 1)
	var bat2_hp_before: int = bat_z6.current_hp

	var res2 := engine.step_simulation_tick(1, {
		"monster_entities": [orc_z4, bat_z6],
		"deployments": [],
		"party_heroes": [],
		"fortress": fort2,
		"party_tactical_zone": 2,
		"battle_seed": 39
	})
	if fort2.wall_hp != 0 or not bool(res2.get("game_over", false)):
		return false
	if int(res2.get("wall_damage", -1)) != 5:
		return false
	if bat_z6.current_hp != bat2_hp_before:
		return false
	for ev in res2.get("events", []):
		if str(ev.get("type", "")) == "BLOOD_DRAIN_HEAL":
			return false
	return true
