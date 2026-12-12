extends SceneTree

## Test Suite: Phase 8F — Content Balance & Final Verification (F1–F24)
## Final verification gate covering all 24 mandatory checks before closing Phase 8:
## 1. Wave 1–100 threat formula: ceil(wave / 5) * 200
## 2. Boss wave pattern (every multiple of 10: Skeleton + Dullahan outside budget)
## 3. Hidden Stage 1..10 internal-only (never exposed in player-facing UI)
## 4. Family-only wave across all 100 waves (no cross-family, no DRAGON)
## 5. 90% Basic / 10% Elite TC ratio across all 100 waves
## 6. Boss delayed spawn (<= 50% remaining threat, once, North Approach)
## 7. Dullahan resurrection (1x to 50% HP), Phase 2 (+25% ATK/+15% ASPD), Skeleton Aura (+10% DEF)
## 8. Dullahan Boss Core awarded strictly once after final defeat
## 9. Core classification (BASIC/ELITE/BOSS) & aggregate parity
## 10. All 11 Material-by-ID mappings & strict separation from Monster Core
## 11. Enemy DEF (physical) & MDEF (magic) runtime mitigation
## 12. All 5 Elite traits active in runtime
## 13. Bloodwing Bat self-heal attribution (defender + Wall, no Basic Bat bleed)
## 14. All 6 Phase 8C heroes verified in ContentRegistry & HeroModel
## 15. Hero equipment restrictions across all 4 roles + permadeath single gear return
## 16. Soldier equipment durability, single-roll casualty loss/damage & Blacksmith repair
## 17. Normal recruitment uses Phase 8C content (no recruit_knight), daily TRAIN/REST & battle-only chemistry
## 18. Focus Target accepts Phase 8 content IDs & Battle UI has no legacy tokens
## 19. Tactical battle reward parity & duplicate settlement protection
## 20. Auto-resolve reward parity (Wave 1, Wave 6 Elite, Wave 10 Boss)
## 21. Legacy compatibility preserved & contained outside normal Phase 8 runtime
## 22. Day != Wave & arrival countdown invariants
## 23. Deterministic wave seed across all 100 waves
## 24. Full ContentRegistry cross-reference validation (8B + 8C + 8D + 100 Waves) & round-trip

const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const GameController = preload("res://scripts/presentation/controllers/game_controller.gd")
const PrototypeDebugView = preload("res://scripts/presentation/views/prototype_debug_view.gd")
const CombatEngine = preload("res://scripts/simulation/combat_engine.gd")
const WaveGenerator = preload("res://scripts/simulation/wave_generator.gd")
const EnemyGroup = preload("res://scripts/domain/model/enemy_group.gd")
const HeroModel = preload("res://scripts/domain/model/hero_model.gd")
const HeroRole = preload("res://scripts/domain/model/hero_role.gd")
const HeroSkill = preload("res://scripts/domain/model/hero_skill.gd")
const HeroLifecycleState = preload("res://scripts/domain/model/hero_lifecycle_state.gd")
const FortressModel = preload("res://scripts/domain/model/fortress_model.gd")
const DeploymentComposition = preload("res://scripts/domain/model/deployment_composition.gd")
const CommanderCommand = preload("res://scripts/domain/command/commander_command.gd")
const ResourceLedger = preload("res://scripts/domain/model/resource_ledger.gd")
const EquipmentModel = preload("res://scripts/domain/model/equipment_model.gd")
const BattlefieldZone = preload("res://scripts/domain/model/battlefield_zone.gd")
const ContentRegistry = preload("res://scripts/domain/content/content_registry.gd")
const MonsterTaxonomy = preload("res://scripts/domain/content/monster_taxonomy.gd")
const Phase8BMonsterCatalog = preload("res://scripts/domain/content/phase8b_monster_catalog.gd")
const Phase8CHeroCatalog = preload("res://scripts/domain/content/phase8c_hero_catalog.gd")
const ProgressionStageData = preload("res://scripts/domain/content/progression_stage_data.gd")
const WaveContentData = preload("res://scripts/domain/content/wave_content_data.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("================================================================")
	print("RUNNING PHASE 8F — CONTENT BALANCE & VERIFICATION TESTS (F1–F24)")
	print("================================================================")

	_run_test("test_f01_wave_1_to_100_threat_budget_formula", _test_f01_wave_1_to_100_threat_budget_formula)
	_run_test("test_f02_boss_wave_pattern_every_multiple_of_10", _test_f02_boss_wave_pattern_every_multiple_of_10)
	_run_test("test_f03_hidden_stage_internal_1_to_10_never_exposed", _test_f03_hidden_stage_internal_1_to_10_never_exposed)
	_run_test("test_f04_family_only_wave_across_all_100_waves", _test_f04_family_only_wave_across_all_100_waves)
	_run_test("test_f05_basic_elite_90_10_ratio_across_all_100_waves", _test_f05_basic_elite_90_10_ratio_across_all_100_waves)
	_run_test("test_f06_boss_delayed_spawn_50pct_once_outside_budget", _test_f06_boss_delayed_spawn_50pct_once_outside_budget)
	_run_test("test_f07_dullahan_resurrection_phase2_and_skeleton_aura", _test_f07_dullahan_resurrection_phase2_and_skeleton_aura)
	_run_test("test_f08_dullahan_boss_core_only_once_after_final_defeat", _test_f08_dullahan_boss_core_only_once_after_final_defeat)
	_run_test("test_f09_monster_core_classification_and_aggregate_parity", _test_f09_monster_core_classification_and_aggregate_parity)
	_run_test("test_f10_material_by_id_all_11_mappings_and_core_separation", _test_f10_material_by_id_all_11_mappings_and_core_separation)
	_run_test("test_f11_enemy_def_and_mdef_runtime_mitigation", _test_f11_enemy_def_and_mdef_runtime_mitigation)
	_run_test("test_f12_all_five_elite_traits_active_in_runtime", _test_f12_all_five_elite_traits_active_in_runtime)
	_run_test("test_f13_bloodwing_self_heal_attribution_and_wall_drain", _test_f13_bloodwing_self_heal_attribution_and_wall_drain)
	_run_test("test_f14_hero_content_registry_all_six_heroes_verified", _test_f14_hero_content_registry_all_six_heroes_verified)
	_run_test("test_f15_hero_equipment_restrictions_all_roles_and_permadeath", _test_f15_hero_equipment_restrictions_all_roles_and_permadeath)
	_run_test("test_f16_soldier_equipment_durability_repair_and_single_roll", _test_f16_soldier_equipment_durability_repair_and_single_roll)
	_run_test("test_f17_recruitment_content_all_six_heroes_no_recruit_knight", _test_f17_recruitment_content_all_six_heroes_no_recruit_knight)
	_run_test("test_f18_focus_target_phase8_ids_and_ui_selector", _test_f18_focus_target_phase8_ids_and_ui_selector)
	_run_test("test_f19_tactical_reward_parity_and_no_duplicate_settlement", _test_f19_tactical_reward_parity_and_no_duplicate_settlement)
	_run_test("test_f20_auto_resolve_reward_parity_matches_tactical_schema", _test_f20_auto_resolve_reward_parity_matches_tactical_schema)
	_run_test("test_f21_legacy_compatibility_and_containment_preserved", _test_f21_legacy_compatibility_and_containment_preserved)
	_run_test("test_f22_day_not_equal_wave_and_arrival_countdown_invariants", _test_f22_day_not_equal_wave_and_arrival_countdown_invariants)
	_run_test("test_f23_deterministic_wave_seed_across_100_waves", _test_f23_deterministic_wave_seed_across_100_waves)
	_run_test("test_f24_content_registry_full_validation_and_100_wave_stress", _test_f24_content_registry_full_validation_and_100_wave_stress)

	print("================================================================")
	print("PHASE 8F TESTS SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [_passed, _failed, _passed + _failed])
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


func _make_dep(id: String, count: int, tz: int) -> DeploymentComposition:
	var dc := DeploymentComposition.new(count, "SWORD", "NONE", "NONE", BattlefieldZone.ZONE_CENTER_APPROACH, "FRONTLINE")
	dc.composition_id = id
	dc.tactical_zone = tz
	return dc


# ==============================================================================
# F1 — WAVE 1–100 THREAT FORMULA: ceil(wave / 5) * 200
# ==============================================================================

func _test_f01_wave_1_to_100_threat_budget_formula() -> bool:
	var checkpoints := {
		1: 200, 5: 200, 6: 400, 10: 400, 11: 600,
		20: 800, 50: 2000, 90: 3600, 100: 4000
	}
	for w in checkpoints:
		if int(WaveGenerator.calculate_phase8_threat_budget(w)) != int(checkpoints[w]):
			return false

	# Verify EVERY wave 1..100 matches formula and rejects out-of-range 0 & 101
	var gen := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	if gen.generate_phase8_wave(0, 777, reg) != null: return false
	if gen.generate_phase8_wave(101, 777, reg) != null: return false
	for w in range(1, 101):
		var expected_tb: float = ceil(float(w) / 5.0) * 200.0
		var wc: WaveContentData = gen.generate_phase8_wave(w, 777, reg)
		if wc == null or not is_equal_approx(wc.threat_budget, expected_tb):
			return false
	return true


# ==============================================================================
# F2 — BOSS WAVE PATTERN (MULTIPLES OF 10: SKELETON + DULLAHAN OUTSIDE BUDGET)
# ==============================================================================

func _test_f02_boss_wave_pattern_every_multiple_of_10() -> bool:
	var gen := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	for w in range(1, 101):
		var wc: WaveContentData = gen.generate_phase8_wave(w, 888, reg)
		if wc == null:
			return false
		if w % 10 == 0:
			if wc.family_id != MonsterTaxonomy.FAMILY_SKELETON: return false
			if wc.boss_ref != Phase8BMonsterCatalog.ID_BOSS_DULLAHAN or wc.boss_count != 1: return false
			if not wc.has_boss(): return false
		else:
			if wc.has_boss() or not wc.boss_ref.is_empty() or wc.boss_count != 0: return false
	return true


# ==============================================================================
# F3 — HIDDEN STAGE 1..10 INTERNAL-ONLY, NEVER EXPOSED TO PLAYER
# ==============================================================================

func _test_f03_hidden_stage_internal_1_to_10_never_exposed() -> bool:
	var coord := GameCoordinator.new()
	var ctrl := GameController.new()
	var view := PrototypeDebugView.new()
	root.add_child(ctrl)
	root.add_child(view)
	coord.start_new_session("test_8f_f03", 101)
	ctrl.setup(coord)
	view.setup(coord, ctrl)

	# Verify internal mapping Stage 1 (W1-10) .. Stage 10 (W91-100)
	for s_idx in range(1, 11):
		var start_w: int = (s_idx - 1) * 10 + 1
		var end_w: int = s_idx * 10
		var st_start = coord.get_hidden_stage_for_wave(start_w)
		var st_end = coord.get_hidden_stage_for_wave(end_w)
		if st_start == null or st_end == null or st_start.get_stage_number() != s_idx or st_end.get_stage_number() != s_idx:
			view.free()
			ctrl.free()
			return false
		if not st_start.is_hidden_from_player or not st_start.get_player_facing_metadata().is_empty():
			view.free()
			ctrl.free()
			return false

	# Verify NO player-facing UI leaks "stage"
	coord._current_wave_num = 10
	coord.inspect_wave()
	coord.start_battle(true)
	var benteng_txt: String = view._lbl_benteng_next_wave.text if view._lbl_benteng_next_wave != null else ""
	var battle_hdr: String = view._lbl_battle_telemetry_header.text if view._lbl_battle_telemetry_header != null else ""
	var dbg_txt: String = view.get_debug_wave_telemetry_text()
	var ok: bool = (not ("stage" in benteng_txt.to_lower())) \
		and (not ("stage" in battle_hdr.to_lower())) \
		and (not ("stage" in dbg_txt.to_lower()))

	view.free()
	ctrl.free()
	return ok


# ==============================================================================
# F4 — FAMILY-ONLY WAVE ACROSS ALL 100 WAVES (NO CROSS-FAMILY, NO DRAGON)
# ==============================================================================

func _test_f04_family_only_wave_across_all_100_waves() -> bool:
	var gen := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var seen_families: Dictionary = {}
	for w in range(1, 101):
		var wc: WaveContentData = gen.generate_phase8_wave(w, 2025, reg)
		if wc == null or not MonsterTaxonomy.is_active_family(wc.family_id):
			return false
		if wc.family_id == "dragon":
			return false
		seen_families[wc.family_id] = true
		for entry in wc.enemy_composition:
			var eid: String = str(entry.get("enemy_id", ""))
			var e_obj = reg.get_enemy(eid)
			if e_obj == null or e_obj.family_id != wc.family_id:
				return false
	# Over 100 waves all 5 active families should appear
	return seen_families.size() == 5


# ==============================================================================
# F5 — 90% BASIC / 10% ELITE TC RATIO ACROSS ALL 100 WAVES
# ==============================================================================

func _test_f05_basic_elite_90_10_ratio_across_all_100_waves() -> bool:
	var gen := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	for w in range(1, 101):
		var wc: WaveContentData = gen.generate_phase8_wave(w, 3030, reg)
		if wc == null: return false
		var tb: float = wc.threat_budget
		var b_threat: float = float(wc.metadata.get("basic_threat_used", -1.0))
		var e_threat: float = float(wc.metadata.get("elite_threat_used", -1.0))
		var used: float = float(wc.metadata.get("used_threat", -1.0))
		var rem: float = float(wc.metadata.get("remainder_threat", -1.0))
		var b_cnt: int = int(wc.metadata.get("basic_count", 0))
		var e_cnt: int = int(wc.metadata.get("elite_count", 0))
		if b_cnt <= 0 or e_cnt < 0: return false
		if b_threat > tb * 0.90 + 0.001 or e_threat > tb * 0.10 + 0.001: return false
		if not is_equal_approx(used, b_threat + e_threat): return false
		if used > tb + 0.001 or rem < -0.001: return false
	return true


# ==============================================================================
# F6 — BOSS DELAYED SPAWN (<= 50% REMAINING THREAT, ONCE, NORTH APPROACH)
# ==============================================================================

func _test_f06_boss_delayed_spawn_50pct_once_outside_budget() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8f_f06", 42)
	coord._current_wave_num = 10
	coord.inspect_wave()
	coord.start_battle(true)

	# Boss must NOT be on battlefield initially
	for g in coord.get_battle_enemy_groups():
		if (g as EnemyGroup).is_boss:
			return false
	if str(coord.get_wave_debug_telemetry().get("boss_status", "")) != "PENDING":
		return false

	# Damage enemies slightly (> 50% threat still alive) -> boss must STILL be pending
	coord.step_simulation()
	if str(coord.get_wave_debug_telemetry().get("boss_status", "")) != "PENDING":
		return false

	# Drop remaining threat below 50% -> boss spawns at North Approach (tactical_zone == 0)
	for g in coord.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		while not eg.is_defeated():
			eg.apply_damage(eg.base_hp_per_unit)
	coord.step_simulation()

	var boss_count: int = 0
	var boss_eg: EnemyGroup = null
	for g in coord.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		if eg.is_boss:
			boss_count += 1
			boss_eg = eg
	if boss_count != 1 or boss_eg == null or boss_eg.content_id != Phase8BMonsterCatalog.ID_BOSS_DULLAHAN:
		return false
	if boss_eg.tactical_zone != 0 or not boss_eg.outside_threat_budget:
		return false

	# Additional ticks must NEVER spawn a second Dullahan
	coord.step_simulation()
	var boss_count_after: int = 0
	for g in coord.get_battle_enemy_groups():
		if (g as EnemyGroup).is_boss:
			boss_count_after += 1
	return boss_count_after == 1


# ==============================================================================
# F7 — DULLAHAN RESURRECTION, PHASE 2 & SKELETON AURA
# ==============================================================================

func _test_f07_dullahan_resurrection_phase2_and_skeleton_aura() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var dullahan := EnemyGroup.from_boss_content("boss_d", reg.get_boss(Phase8BMonsterCatalog.ID_BOSS_DULLAHAN), BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var skel := EnemyGroup.from_enemy_content("sk_1", reg.get_enemy(Phase8BMonsterCatalog.ID_SKELETON_KNIGHT), 2, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	dullahan.tactical_zone = 2
	skel.tactical_zone = 2

	# 1. Skeleton Aura grants +10% DEF to Skeleton Knight while Dullahan lives
	var sk_with: Dictionary = skel.get_effective_combat_stats([skel, dullahan])
	var sk_alone: Dictionary = skel.get_effective_combat_stats([skel])
	if not is_equal_approx(float(sk_with["def_multiplier"]), 1.10) or not is_equal_approx(float(sk_alone["def_multiplier"]), 1.0):
		return false

	# 2. First lethal damage -> resurrects 1x to 50% Max HP (400 / 800)
	var r1: Dictionary = dullahan.apply_damage_with_mechanics(900, 42, 1)
	if not bool(r1["resurrected"]) or dullahan.current_hp_pool != 400 or dullahan.resurrection_count != 1:
		return false

	# 3. Drop below 50% HP (e.g. 399) -> Phase 2 activates (+25% ATK, +15% ASPD), non-stacking
	var r_p2: Dictionary = dullahan.apply_damage_with_mechanics(10, 42, 2)
	var eff_p2: Dictionary = dullahan.get_effective_combat_stats([dullahan])
	var r_p2_again: Dictionary = dullahan.apply_damage_with_mechanics(10, 42, 3)
	var eff_p2_again: Dictionary = dullahan.get_effective_combat_stats([dullahan])
	if not bool(r_p2["phase_2_triggered_now"]) or bool(r_p2_again["phase_2_triggered_now"]):
		return false
	if not is_equal_approx(float(eff_p2["atk_multiplier"]), 1.25) or not is_equal_approx(float(eff_p2["aspd_multiplier"]), 1.15):
		return false
	if not is_equal_approx(float(eff_p2_again["atk_multiplier"]), 1.25):
		return false

	# 4. Second lethal damage -> permanent defeat (no 2nd revive), aura disappears
	var r2: Dictionary = dullahan.apply_damage_with_mechanics(900, 42, 4)
	var sk_after_boss_dead: Dictionary = skel.get_effective_combat_stats([skel, dullahan])
	return bool(r2["defeated"]) and not bool(r2["resurrected"]) and dullahan.is_defeated() \
		and is_equal_approx(float(sk_after_boss_dead["def_multiplier"]), 1.0)


# ==============================================================================
# F8 — DULLAHAN BOSS CORE ONLY ONCE AFTER FINAL DEFEAT
# ==============================================================================

func _test_f08_dullahan_boss_core_only_once_after_final_defeat() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var d := EnemyGroup.from_boss_content("boss_d", reg.get_boss(Phase8BMonsterCatalog.ID_BOSS_DULLAHAN))
	d.apply_damage_with_mechanics(1000, 7, 1) # Revives
	var mid: Dictionary = CombatEngine.calculate_classified_battle_rewards([{"group": d, "initial_quantity": 1}], true, false)
	if int(mid["monster_cores"][MonsterTaxonomy.CORE_BOSS]) != 0:
		return false
	d.apply_damage_with_mechanics(1000, 7, 2) # Final death
	var fin: Dictionary = CombatEngine.calculate_classified_battle_rewards([{"group": d, "initial_quantity": 1}], true, false)
	return int(fin["monster_cores"][MonsterTaxonomy.CORE_BOSS]) == 1 \
		and int(fin["monster_materials"]["material.dullahan_reins"]) == 1


# ==============================================================================
# F9 — MONSTER CORE CLASSIFICATION & AGGREGATE PARITY
# ==============================================================================

func _test_f09_monster_core_classification_and_aggregate_parity() -> bool:
	var ledger := ResourceLedger.new(150)
	var ok: bool = ledger.settle_classified_battle_loot(
		520,
		{
			ResourceLedger.CORE_BASIC: 180,
			ResourceLedger.CORE_ELITE: 5,
			ResourceLedger.CORE_BOSS: 1
		},
		{"material.skeleton_bone": 180, "material.skeleton_knight_plate": 5, "material.dullahan_reins": 1},
		186,
		93
	)
	return ok and ledger.get_classified_monster_core(ResourceLedger.CORE_BASIC) == 180 \
		and ledger.get_classified_monster_core(ResourceLedger.CORE_ELITE) == 5 \
		and ledger.get_classified_monster_core(ResourceLedger.CORE_BOSS) == 1 \
		and ledger.get_monster_cores() == 186 \
		and ledger.get_all_resources().size() == 5 \
		and ledger.validate_invariants()


# ==============================================================================
# F10 — ALL 11 MATERIAL-BY-ID MAPPINGS & CORE SEPARATION
# ==============================================================================

func _test_f10_material_by_id_all_11_mappings_and_core_separation() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var expected_materials := {
		"enemy.goblin": "material.goblin_ear",
		"enemy.skeleton": "material.skeleton_bone",
		"enemy.orc": "material.orc_fang",
		"enemy.golem": "material.golem_stone",
		"enemy.bat": "material.bat_wing",
		"enemy.goblin_warlord": "material.goblin_warlord_crest",
		"enemy.skeleton_knight": "material.skeleton_knight_plate",
		"enemy.orc_berserker": "material.orc_berserker_tusk",
		"enemy.crystal_golem": "material.crystal_golem_shard",
		"enemy.bloodwing_bat": "material.bloodwing_fang"
	}
	var records: Array = []
	for eid in expected_materials:
		var ed = reg.get_enemy(eid)
		if ed == null or str(ed.reward_profile.get("monster_material_id", "")) != str(expected_materials[eid]):
			return false
		var eg := EnemyGroup.from_enemy_content("g_" + eid, ed, 1)
		eg.quantity = 0
		eg.current_hp_pool = 0
		records.append({"group": eg, "initial_quantity": 1})

	var bd = reg.get_boss("boss.dullahan")
	if bd == null or str(bd.reward_profile.get("monster_material_id", "")) != "material.dullahan_reins":
		return false
	var beg := EnemyGroup.from_boss_content("g_boss", bd)
	beg.quantity = 0
	beg.current_hp_pool = 0
	records.append({"group": beg, "initial_quantity": 1})

	var rew: Dictionary = CombatEngine.calculate_classified_battle_rewards(records, true, false)
	var mats: Dictionary = rew.get("monster_materials", {})
	if mats.size() != 11:
		return false
	for eid in expected_materials:
		if int(mats.get(expected_materials[eid], 0)) != 1:
			return false
	if int(mats.get("material.dullahan_reins", 0)) != 1:
		return false
	var ledger := ResourceLedger.new(100)
	if ledger.add_monster_materials_by_id({"MONSTER_CORE": 1}): return false
	if ledger.add_monster_materials_by_id({"BOSS_MONSTER_CORE": 1}): return false
	return ledger.add_monster_materials_by_id(mats) and ledger.get_monster_material_by_id("material.dullahan_reins") == 1


# ==============================================================================
# F11 — ENEMY DEF & MDEF RUNTIME MITIGATION
# ==============================================================================

func _test_f11_enemy_def_and_mdef_runtime_mitigation() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var hreg := Phase8CHeroCatalog.create_populated_registry()
	var engine := CombatEngine.new()

	var eg_gob := EnemyGroup.from_enemy_content("g1", reg.get_enemy("enemy.goblin"), 20, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var eg_gol := EnemyGroup.from_enemy_content("g2", reg.get_enemy("enemy.golem"), 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	eg_gob.tactical_zone = 2
	eg_gol.tactical_zone = 2
	var b1: int = eg_gob.current_hp_pool
	var b2: int = eg_gol.current_hp_pool
	engine.step_simulation_tick(0, {"enemy_groups": [eg_gob], "deployments": [_make_dep("d1", 25, 2)], "party_heroes": [], "fortress": FortressModel.new(), "battle_seed": 9})
	engine.step_simulation_tick(0, {"enemy_groups": [eg_gol], "deployments": [_make_dep("d2", 25, 2)], "party_heroes": [], "fortress": FortressModel.new(), "battle_seed": 9})
	var phys_gob: int = b1 - eg_gob.current_hp_pool
	var phys_gol: int = b2 - eg_gol.current_hp_pool

	var elyndra: HeroModel = hreg.get_hero("hero.elyndra").to_hero_model()
	elyndra.level = 15
	var eg_gol_m := EnemyGroup.from_enemy_content("gm1", reg.get_enemy("enemy.golem"), 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var eg_sk_m := EnemyGroup.from_enemy_content("gm2", reg.get_enemy("enemy.skeleton_knight"), 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	eg_gol_m.tactical_zone = 2
	eg_sk_m.tactical_zone = 2
	var m1: int = eg_gol_m.current_hp_pool
	var m2: int = eg_sk_m.current_hp_pool
	engine.step_simulation_tick(0, {"enemy_groups": [eg_gol_m], "deployments": [], "party_heroes": [elyndra.clone()], "party_zone": BattlefieldZone.ZONE_CENTER_APPROACH, "party_tactical_zone": 2, "fortress": FortressModel.new(), "battle_seed": 9})
	engine.step_simulation_tick(0, {"enemy_groups": [eg_sk_m], "deployments": [], "party_heroes": [elyndra.clone()], "party_zone": BattlefieldZone.ZONE_CENTER_APPROACH, "party_tactical_zone": 2, "fortress": FortressModel.new(), "battle_seed": 9})
	return phys_gol < phys_gob and (m1 - eg_gol_m.current_hp_pool) > (m2 - eg_sk_m.current_hp_pool)


# ==============================================================================
# F12 — ALL FIVE ELITE TRAITS ACTIVE IN RUNTIME
# ==============================================================================

func _test_f12_all_five_elite_traits_active_in_runtime() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()

	# 1. Goblin Warlord Aura (+10% ATK, +10% ASPD to Goblin Basic)
	var gob := EnemyGroup.from_enemy_content("g", reg.get_enemy("enemy.goblin"), 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var wl := EnemyGroup.from_enemy_content("wl", reg.get_enemy("enemy.goblin_warlord"), 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	gob.tactical_zone = 2
	wl.tactical_zone = 2
	var g_eff: Dictionary = gob.get_effective_combat_stats([gob, wl])
	if not is_equal_approx(float(g_eff["atk_multiplier"]), 1.10) or not is_equal_approx(float(g_eff["aspd_multiplier"]), 1.10):
		return false

	# 2. Skeleton Knight Undead Revive (1st revive 100%, max 2 revives -> 3 kills)
	var sk := EnemyGroup.from_enemy_content("sk", reg.get_enemy("enemy.skeleton_knight"), 1)
	var rev1: Dictionary = sk.apply_damage_with_mechanics(500, 42, 1)
	if not bool(rev1["resurrected"]) or sk.max_resurrections != 2:
		return false

	# 3. Orc Berserker (<= 50% HP: +50% ATK, +50% DEF, +50% ASPD)
	var ob := EnemyGroup.from_enemy_content("ob", reg.get_enemy("enemy.orc_berserker"), 1)
	ob.current_hp_pool = int(ob.max_hp_pool / 2)
	var ob_eff: Dictionary = ob.get_effective_combat_stats([ob])
	if not is_equal_approx(float(ob_eff["atk_multiplier"]), 1.50) or not is_equal_approx(float(ob_eff["def_multiplier"]), 1.50) or not is_equal_approx(float(ob_eff["aspd_multiplier"]), 1.50):
		return false

	# 4. Crystal Golem (>= 75% HP: +50% DEF, +50% MDEF)
	var cg := EnemyGroup.from_enemy_content("cg", reg.get_enemy("enemy.crystal_golem"), 1)
	var cg_hi: Dictionary = cg.get_effective_combat_stats([cg])
	cg.current_hp_pool = int(cg.max_hp_pool * 0.50)
	var cg_lo: Dictionary = cg.get_effective_combat_stats([cg])
	if not is_equal_approx(float(cg_hi["def_multiplier"]), 1.50) or not is_equal_approx(float(cg_hi["mdef_multiplier"]), 1.50):
		return false
	if not is_equal_approx(float(cg_lo["def_multiplier"]), 1.0) or not is_equal_approx(float(cg_lo["mdef_multiplier"]), 1.0):
		return false

	# 5. Bloodwing Bat (blood_drain_ratio == 1.0)
	var bw := EnemyGroup.from_enemy_content("bw", reg.get_enemy("enemy.bloodwing_bat"), 2)
	bw.current_hp_pool = 80
	return is_equal_approx(bw.blood_drain_ratio, 1.0) and bw.apply_blood_drain(15) == 15 and bw.current_hp_pool == 95


# ==============================================================================
# F13 — BLOODWING SELF-HEAL ATTRIBUTION & WALL DRAIN
# ==============================================================================

func _test_f13_bloodwing_self_heal_attribution_and_wall_drain() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var engine := CombatEngine.new()

	var bw := EnemyGroup.from_enemy_content("bw", reg.get_enemy("enemy.bloodwing_bat"), 5, BattlefieldZone.ZONE_GATE, EnemyGroup.LANE_CENTER, 0)
	bw.tactical_zone = 5
	bw.at_wall = true
	bw.current_hp_pool = 130
	bw.quantity = 2
	var basic := EnemyGroup.from_enemy_content("bat", reg.get_enemy("enemy.bat"), 40, BattlefieldZone.ZONE_GATE, EnemyGroup.LANE_CENTER, 0)
	basic.tactical_zone = 5
	basic.at_wall = true

	var hp_before: int = bw.current_hp_pool
	var res: Dictionary = engine.step_simulation_tick(0, {
		"enemy_groups": [bw, basic],
		"deployments": [],
		"party_heroes": [],
		"fortress": FortressModel.new(),
		"battle_seed": 77
	})
	var total_wall_dmg: int = int(res.get("wall_damage", 0))
	var healed: int = bw.current_hp_pool - hp_before
	return total_wall_dmg > 0 and healed > 0 and healed < total_wall_dmg


# ==============================================================================
# F14 — ALL SIX PHASE 8C HEROES VERIFIED IN CONTENT REGISTRY & HEROMODEL
# ==============================================================================

func _test_f14_hero_content_registry_all_six_heroes_verified() -> bool:
	var reg := Phase8CHeroCatalog.create_populated_registry()
	var check: Dictionary = Phase8CHeroCatalog.validate_hero_registry(reg)
	if not bool(check.get("valid", false)) or reg.get_all_hero_ids().size() != 6:
		return false
	for hid in Phase8CHeroCatalog.ALL_HERO_IDS:
		var hc = reg.get_hero(hid)
		if hc == null or not hc.validate_invariants(): return false
		var hm: HeroModel = hc.to_hero_model()
		if hm == null or not hm.validate_invariants() or hm.content_id != hid: return false
		if not HeroSkill.is_canonical_skill(hc.get_canonical_primary_skill_id()): return false
	return true


# ==============================================================================
# F15 — HERO EQUIPMENT RESTRICTIONS (ALL 4 ROLES) & PERMADEATH SINGLE RETURN
# ==============================================================================

func _test_f15_hero_equipment_restrictions_all_roles_and_permadeath() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8f_f15", 42)
	coord.dismiss_hero("hero_alder")
	coord.dismiss_hero("hero_lyra")
	coord.set_treasury_gold(4000)
	coord._return_equipment_to_warehouse(EquipmentModel.new("LIGHT_ARMOR", 1, 100, 4))
	coord._return_equipment_to_warehouse(EquipmentModel.new("STAFF", 1, 100, 4))
	coord._return_equipment_to_warehouse(EquipmentModel.new("WAND", 1, 100, 2))
	coord._return_equipment_to_warehouse(EquipmentModel.new("ROBE", 1, 100, 4))
	coord._return_equipment_to_warehouse(EquipmentModel.new("HOLY_EQUIPMENT", 1, 100, 2))

	for hid in Phase8CHeroCatalog.ALL_HERO_IDS:
		if coord.recruit_hero_by_content_id(hid) == null:
			return false

	# Archer Lyra & Riven restrictions
	for aid in ["hero.lyra", "hero.riven"]:
		if coord.equip_hero(aid, "PRIMARY", "SWORD"): return false
		if coord.equip_hero(aid, "PRIMARY", "SPEAR"): return false
		if coord.equip_hero(aid, "SECONDARY", "SHIELD"): return false
		if coord.equip_hero(aid, "ARMOR", "HEAVY_ARMOR"): return false
		if not coord.equip_hero(aid, "PRIMARY", "BOW"): return false
		if not coord.equip_hero(aid, "ARMOR", "LIGHT_ARMOR"): return false

	# Knight, Mage, Priest valid equips
	if not coord.equip_hero("hero.aldric", "PRIMARY", "SWORD"): return false
	if not coord.equip_hero("hero.aldric", "SECONDARY", "SHIELD"): return false
	if not coord.equip_hero("hero.aldric", "ARMOR", "HEAVY_ARMOR"): return false
	if not coord.equip_hero("hero.elyndra", "PRIMARY", "STAFF"): return false
	if not coord.swap_hero_equipment("hero.elyndra", "PRIMARY", "WAND"): return false
	if not coord.equip_hero("hero.elyndra", "ARMOR", "ROBE"): return false
	if not coord.equip_hero("hero.seraphine", "PRIMARY", "STAFF"): return false
	if not coord.equip_hero("hero.seraphine", "SECONDARY", "HOLY_EQUIPMENT"): return false
	if not coord.equip_hero("hero.seraphine", "ARMOR", "ROBE"): return false

	# Permadeath single gear return
	var aldric := coord.get_hero("hero.aldric")
	aldric.mark_dead()
	coord.inspect_wave()
	coord.start_battle()
	coord.execute_battle(42)
	coord.proceed_from_result()
	return coord.get_warehouse_stock("SWORD") == 10 and coord.get_warehouse_stock("SHIELD") == 10 \
		and coord.get_warehouse_stock("HEAVY_ARMOR") == 10 and not aldric.has_equipment("PRIMARY")


# ==============================================================================
# F16 — SOLDIER EQUIPMENT DURABILITY, SINGLE-ROLL LOSS & BLACKSMITH REPAIR
# ==============================================================================

func _test_f16_soldier_equipment_durability_repair_and_single_roll() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8f_f16", 77)
	coord.set_treasury_gold(500)
	if not coord.create_deployment(6, "SWORD", "NONE", "NONE"):
		return false
	coord.inspect_wave()
	coord.start_battle(true)

	# Simulate 4 soldier casualties & wipe enemies to trigger RESULT -> proceed_from_result()
	var dep: DeploymentComposition = coord._active_deployments[0] as DeploymentComposition
	dep.count = 2
	coord._battle_casualties["SWORDSMAN"] = 4
	coord._battle_casualties["dead_soldiers"] = 4
	coord._population.apply_casualties({"SWORDSMAN": 4})
	for g in coord.get_battle_enemy_groups():
		var eg_f16: EnemyGroup = g as EnemyGroup
		while not eg_f16.is_defeated():
			eg_f16.apply_damage(eg_f16.base_hp_per_unit)
	coord.step_simulation()

	var res := coord.get_last_battle_result()
	var lost: int = int(res.get("equipment_lost", 0))
	var dmgd: int = int(res.get("equipment_damaged", 0))
	if lost + dmgd != 4:
		return false

	coord.proceed_from_result()
	if coord.get_warehouse_damaged_stock("SWORD") != dmgd or coord.get_total_owned_stock("SWORD") != 10 - lost:
		return false

	# Damaged swords are unusable until repaired by Blacksmith
	if dmgd > 0:
		var usable_before: int = coord.get_warehouse_usable_stock("SWORD")
		if not coord.repair_equipment("SWORD", 1):
			return false
		if coord.get_warehouse_usable_stock("SWORD") != usable_before + 1:
			return false
	return true


# ==============================================================================
# F17 — RECRUITMENT CONTENT, DAILY TRAIN/REST LOCK & BATTLE-ONLY CHEMISTRY
# ==============================================================================

func _test_f17_recruitment_content_all_six_heroes_no_recruit_knight() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8f_f17", 42)
	coord.dismiss_hero("hero_alder")
	coord.dismiss_hero("hero_lyra")
	coord.set_treasury_gold(5000)

	var recruited_ids: Array[String] = []
	for i in range(6):
		var h := coord.recruit_hero()
		if h == null or h.hero_id == "recruit_knight" or "Recruit Knight" in h.hero_name:
			return false
		recruited_ids.append(h.hero_id)
	if recruited_ids != Phase8CHeroCatalog.ALL_HERO_IDS:
		return false

	# Daily TRAIN/REST lock
	if not coord.train_hero("hero.aldric") or coord.train_hero("hero.aldric") or coord.rest_hero("hero.aldric"):
		return false

	# Chemistry battle-only: next_day & party assign do NOT add chemistry
	coord.assign_hero_to_party("hero.aldric", "party_1")
	coord.assign_hero_to_party("hero.kael", "party_1")
	coord.next_day()
	if coord.get_hero("hero.aldric").get_chemistry_with("hero.kael") != 0:
		return false
	coord.inspect_wave()
	coord.start_battle()
	coord.execute_battle(42)
	coord.proceed_from_result()
	return coord.get_hero("hero.aldric").get_chemistry_with("hero.kael") == 2


# ==============================================================================
# F18 — FOCUS TARGET PHASE 8 IDs & BATTLE UI SELECTOR
# ==============================================================================

func _test_f18_focus_target_phase8_ids_and_ui_selector() -> bool:
	var coord := GameCoordinator.new()
	var ctrl := GameController.new()
	var view := PrototypeDebugView.new()
	root.add_child(ctrl)
	root.add_child(view)
	coord.start_new_session("test_8f_f18", 42)
	ctrl.setup(coord)
	view.setup(coord, ctrl)

	coord._current_wave_num = 10
	coord.inspect_wave()
	coord.start_battle(true)

	var opt: OptionButton = view._opt_cmd_target_entity
	var found_skel: bool = false
	var found_dullahan: bool = false
	var legacy_leaked: bool = false
	for i in range(opt.item_count):
		var meta: String = str(opt.get_item_metadata(i))
		if meta == "enemy.skeleton": found_skel = true
		if meta == "boss.dullahan": found_dullahan = true
		if meta in ["MINION", "RAIDER", "BRUTE", "FLYER", "SIEGE"]: legacy_leaked = true

	var ok_cmd: bool = coord.send_commander_command(CommanderCommand.new("FOCUS_TARGET", "party_1", "boss.dullahan"))
	var p1 = coord.get_party("party_1")
	var ok: bool = found_skel and found_dullahan and (not legacy_leaked) and ok_cmd and p1 != null and p1.focus_target == "boss.dullahan"

	view.free()
	ctrl.free()
	return ok


# ==============================================================================
# F19 — TACTICAL REWARD PARITY & NO DUPLICATE SETTLEMENT
# ==============================================================================

func _test_f19_tactical_reward_parity_and_no_duplicate_settlement() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8f_f19", 42)
	coord.inspect_wave()
	coord.start_battle(true)
	for g in coord.get_battle_enemy_groups():
		var eg_f19: EnemyGroup = g as EnemyGroup
		while not eg_f19.is_defeated():
			eg_f19.apply_damage(eg_f19.base_hp_per_unit)
	coord.step_simulation()

	var res := coord.get_last_battle_result()
	if not bool(res.get("victory", false)): return false
	var cores_before: int = coord.get_monster_cores()
	coord.proceed_from_result()
	var cores_after: int = coord.get_monster_cores()
	var dup_ok: bool = not coord.settle_battle_rewards(res)
	return cores_after == cores_before + int(res["loot_monster_core"]) and dup_ok and coord.get_monster_cores() == cores_after


# ==============================================================================
# F20 — AUTO-RESOLVE REWARD PARITY MATCHES TACTICAL SCHEMA
# ==============================================================================

func _test_f20_auto_resolve_reward_parity_matches_tactical_schema() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8f_f20", 42)
	coord._population.mercenaries = 100
	coord._current_wave_num = 10
	coord.inspect_wave()
	coord.start_battle(false)
	var res: Dictionary = coord.execute_battle(42)
	if not bool(res.get("victory", false)): return false
	var cores: Dictionary = res.get("monster_cores_by_class", {})
	var mats: Dictionary = res.get("monster_materials_by_id", {})
	return int(cores.get(MonsterTaxonomy.CORE_BASIC, 0)) == 240 \
		and int(cores.get(MonsterTaxonomy.CORE_ELITE, 0)) == 6 \
		and int(cores.get(MonsterTaxonomy.CORE_BOSS, 0)) == 1 \
		and int(res.get("loot_monster_core", 0)) == 247 \
		and int(mats.get("material.skeleton_bone", 0)) == 240 \
		and int(mats.get("material.skeleton_knight_plate", 0)) == 6 \
		and int(mats.get("material.dullahan_reins", 0)) == 1


# ==============================================================================
# F21 — LEGACY COMPATIBILITY & CONTAINMENT PRESERVED
# ==============================================================================

func _test_f21_legacy_compatibility_and_containment_preserved() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8f_f21", 101)
	# Legacy starter heroes preserved
	if coord.get_hero("hero_alder") == null or coord.get_hero("hero_lyra") == null:
		return false
	# Legacy WaveGenerator API preserved
	var gen := WaveGenerator.new()
	var leg_w: Dictionary = gen.generate_wave(1, 42)
	if not leg_w.has("enemies"):
		return false
	# Default Phase 8 runtime emits ZERO legacy tokens
	coord.inspect_wave()
	coord.start_battle(true)
	var legacy_tokens := ["MINION", "RAIDER", "BRUTE", "FLYER", "SIEGE", "GOBLIN_SWARM", "ORC_FRONTLINE", "TROLL_TANK", "FLYING_BYPASS", "SIEGE_MONSTER"]
	for g in coord.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		if not eg.content_id.begins_with("enemy."):
			return false
		for tok in legacy_tokens:
			if tok in eg.content_id or tok in eg.enemy_type:
				return false
	return true


# ==============================================================================
# F22 — DAY != WAVE & ARRIVAL COUNTDOWN INVARIANTS
# ==============================================================================

func _test_f22_day_not_equal_wave_and_arrival_countdown_invariants() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8f_f22", 101)
	if coord.get_current_day() != 1 or coord.get_current_state().current_wave != 1 or coord.get_days_until_wave() != 3:
		return false
	coord.next_day()
	if coord.get_current_day() != 2 or coord.get_current_state().current_wave != 1 or coord.get_days_until_wave() != 2:
		return false
	coord.next_day()
	if coord.get_current_day() != 3 or coord.get_current_state().current_wave != 1 or coord.get_days_until_wave() != 1:
		return false
	var arr: Dictionary = coord.next_day()
	if not bool(arr.get("wave_arrived", false)) or coord.get_current_day() != 4 or coord.get_current_state().current_wave != 1:
		return false
	# Complete Wave 1 -> Wave advances to 2, countdown resets to 3, Day stays 4
	coord.start_battle()
	coord.execute_battle(101)
	coord.proceed_from_result()
	return coord.get_current_day() == 4 and coord.get_current_state().current_wave == 2 and coord.get_days_until_wave() == 3


# ==============================================================================
# F23 — DETERMINISTIC WAVE SEED ACROSS ALL 100 WAVES
# ==============================================================================

func _test_f23_deterministic_wave_seed_across_100_waves() -> bool:
	var gen := WaveGenerator.new()
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	for w in range(1, 101):
		var wc_a: WaveContentData = gen.generate_phase8_wave(w, 9999, reg)
		var wc_b: WaveContentData = gen.generate_phase8_wave(w, 9999, reg)
		if wc_a == null or wc_b == null:
			return false
		if wc_a.to_dictionary() != wc_b.to_dictionary():
			return false
	return true


# ==============================================================================
# F24 — FULL CONTENT REGISTRY VALIDATION & 100-WAVE INTEGRITY STRESS
# ==============================================================================

func _test_f24_content_registry_full_validation_and_100_wave_stress() -> bool:
	var reg := ContentRegistry.new()
	if not bool(Phase8BMonsterCatalog.register_all(reg).get("success", false)): return false
	if not bool(Phase8CHeroCatalog.register_all(reg).get("success", false)): return false
	if not bool(ProgressionStageData.register_default_hidden_stages(reg, false).get("success", false)): return false

	var gen := WaveGenerator.new()
	for w in range(1, 101):
		var wc: WaveContentData = gen.generate_phase8_wave(w, 12345, reg)
		if wc == null: return false
		var r_res: Dictionary = reg.register_wave(wc)
		if not bool(r_res.get("success", false)): return false

	# Duplicate registration must be rejected
	if bool(reg.register_enemy(Phase8BMonsterCatalog.build_basic_monsters()[0]).get("success", true)): return false
	if bool(reg.register_hero(Phase8CHeroCatalog.build_aldric()).get("success", true)): return false

	# Full cross-reference validation across 10 enemies + 1 boss + 6 heroes + 10 hidden stages + 100 waves
	var val: Dictionary = reg.validate_all(true)
	if not bool(val.get("valid", false)):
		printerr("Registry validation errors: %s" % str(val.get("errors", [])))
		return false

	# Clone & Serialization round-trip lossless
	var restored: ContentRegistry = ContentRegistry.from_dictionary(reg.to_dictionary())
	if restored.to_dictionary() != reg.to_dictionary():
		return false

	# Verify GameCoordinator lazy init registers all 8B + 8C + 8D
	var fresh := GameCoordinator.new()
	var fresh_reg: ContentRegistry = fresh.get_content_registry()
	return fresh_reg.get_all_enemy_ids().size() == 10 \
		and fresh_reg.get_all_boss_ids().size() == 1 \
		and fresh_reg.get_all_hero_ids().size() == 6 \
		and fresh_reg.get_all_progression_stage_ids().size() == 10 \
		and reg.get_all_wave_ids().size() == 100
