extends SceneTree

## Test Suite: Phase 8E — Content Integration (E1–E24)
## Verifies all Phase 8E integration requirements without modifying existing systems' contracts:
## - E1: Content enemy stat consumption
## - E2: DEF mitigation (physical attacks vs content enemy DEF; legacy content_id=="" untouched)
## - E3: MDEF mitigation (magic attacks from Mage/Priest vs content enemy MDEF)
## - E4: Goblin Warlord aura (ATK +10%, ASPD +10% in live CombatEngine pressure)
## - E5: Orc Berserker DEF bonus (+50% DEF at HP <= 50% mitigates incoming physical damage)
## - E6: Crystal Golem defensive bonus (+50% DEF & +50% MDEF at HP >= 75%)
## - E7: Dullahan Skeleton Aura (+10% DEF to Skeleton family mitigates incoming physical damage)
## - E8: Bloodwing Bat damage attribution (vs soldier, multi-bat, + Basic Bat isolation, mitigation)
## - E9: Bloodwing Bat Wall drain (heals 100% of own actual Wall damage; Basic Bat excluded)
## - E10: Classified Monster Core persistence & aggregate parity (MONSTER_CORE == BASIC + ELITE + BOSS)
## - E11: Per-ID Monster Material persistence & strict separation from Monster Core
## - E12: Dullahan Boss Core single award (resurrection does NOT duplicate Boss Core)
## - E13: Auto-resolve reward parity (Wave 1, Elite wave, Wave 10 Skeleton + Dullahan)
## - E14: Phase 8 Focus Target (CommanderCommand + CombatEngine content_id priority)
## - E15: Legacy Focus Target compatibility (ORC_FRONTLINE / enemy_group_3)
## - E16: Battle header metadata (Wave, Family, Threat/Remaining, Boss Status; no Stage leak)
## - E17: Wave Preview metadata (Phase 8B display names, Threat, Family, lanes; no Stage leak)
## - E18: Battle Result reward breakdown & tactical equipment loss/damage (no double-roll)
## - E19: ContentRegistry lazy initialization (Phase 8B + 8C + 8D all registered before session start)
## - E20: Phase 8 legacy containment across normal Battle UI, Focus Target, Wave Preview, Debug & Recruit
## - E21: Hero content stat integration (MDEF/ASPD/Range/Title/Skill on HeroModel + Snapshot + UI; legacy starters intact)
## - E22: No duplicate settlement (classified cores, aggregate cores, and per-ID materials protected)
## - E23: Phase 8D regression (W1=200, W10=400 Skeleton + delayed Dullahan, Day != Wave)
## - E24: Phase 8C recruitment & Archer equipment restriction regression

const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const GameController = preload("res://scripts/presentation/controllers/game_controller.gd")
const PrototypeDebugView = preload("res://scripts/presentation/views/prototype_debug_view.gd")
const CombatEngine = preload("res://scripts/simulation/combat_engine.gd")
const WaveGenerator = preload("res://scripts/simulation/wave_generator.gd")
const EnemyGroup = preload("res://scripts/domain/model/enemy_group.gd")
const HeroModel = preload("res://scripts/domain/model/hero_model.gd")
const HeroRole = preload("res://scripts/domain/model/hero_role.gd")
const FortressModel = preload("res://scripts/domain/model/fortress_model.gd")
const DeploymentComposition = preload("res://scripts/domain/model/deployment_composition.gd")
const CommanderCommand = preload("res://scripts/domain/command/commander_command.gd")
const ResourceLedger = preload("res://scripts/domain/model/resource_ledger.gd")
const EquipmentModel = preload("res://scripts/domain/model/equipment_model.gd")
const BattlefieldZone = preload("res://scripts/domain/model/battlefield_zone.gd")
const MonsterTaxonomy = preload("res://scripts/domain/content/monster_taxonomy.gd")
const Phase8BMonsterCatalog = preload("res://scripts/domain/content/phase8b_monster_catalog.gd")
const Phase8CHeroCatalog = preload("res://scripts/domain/content/phase8c_hero_catalog.gd")
const ContentRegistry = preload("res://scripts/domain/content/content_registry.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("================================================================")
	print("RUNNING PHASE 8E — CONTENT INTEGRATION TESTS (E1–E24)")
	print("================================================================")

	_run_test("test_e01_content_enemy_stat_consumption", _test_e01_content_enemy_stat_consumption)
	_run_test("test_e02_def_mitigation_physical_and_legacy_compat", _test_e02_def_mitigation_physical_and_legacy_compat)
	_run_test("test_e03_mdef_mitigation_magic_attackers", _test_e03_mdef_mitigation_magic_attackers)
	_run_test("test_e04_goblin_warlord_aura_in_live_combat_pressure", _test_e04_goblin_warlord_aura_in_live_combat_pressure)
	_run_test("test_e05_orc_berserker_def_bonus_mitigates_damage", _test_e05_orc_berserker_def_bonus_mitigates_damage)
	_run_test("test_e06_crystal_golem_def_and_mdef_bonus_above_75pct", _test_e06_crystal_golem_def_and_mdef_bonus_above_75pct)
	_run_test("test_e07_dullahan_skeleton_aura_def_bonus_mitigates_damage", _test_e07_dullahan_skeleton_aura_def_bonus_mitigates_damage)
	_run_test("test_e08_bloodwing_bat_damage_attribution_and_mitigation", _test_e08_bloodwing_bat_damage_attribution_and_mitigation)
	_run_test("test_e09_bloodwing_bat_wall_blood_drain", _test_e09_bloodwing_bat_wall_blood_drain)
	_run_test("test_e10_classified_core_settlement_and_aggregate_parity", _test_e10_classified_core_settlement_and_aggregate_parity)
	_run_test("test_e11_material_by_id_settlement_separate_from_core", _test_e11_material_by_id_settlement_separate_from_core)
	_run_test("test_e12_dullahan_boss_core_single_award_across_resurrection", _test_e12_dullahan_boss_core_single_award_across_resurrection)
	_run_test("test_e13_auto_resolve_reward_parity_w1_elite_w10", _test_e13_auto_resolve_reward_parity_w1_elite_w10)
	_run_test("test_e14_phase8_focus_target_command_and_combat_selection", _test_e14_phase8_focus_target_command_and_combat_selection)
	_run_test("test_e15_legacy_focus_target_compatibility_preserved", _test_e15_legacy_focus_target_compatibility_preserved)
	_run_test("test_e16_battle_header_displays_wave_family_threat_boss_no_stage", _test_e16_battle_header_displays_wave_family_threat_boss_no_stage)
	_run_test("test_e17_wave_preview_displays_enemy_names_and_lanes_no_stage", _test_e17_wave_preview_displays_enemy_names_and_lanes_no_stage)
	_run_test("test_e18_battle_result_classified_loot_and_tactical_gear_loss", _test_e18_battle_result_classified_loot_and_tactical_gear_loss)
	_run_test("test_e19_content_registry_lazy_initialization_complete", _test_e19_content_registry_lazy_initialization_complete)
	_run_test("test_e20_phase8_legacy_containment_in_normal_runtime_ui", _test_e20_phase8_legacy_containment_in_normal_runtime_ui)
	_run_test("test_e21_hero_content_stats_flow_and_legacy_starters_intact", _test_e21_hero_content_stats_flow_and_legacy_starters_intact)
	_run_test("test_e22_no_duplicate_settlement_for_classified_loot", _test_e22_no_duplicate_settlement_for_classified_loot)
	_run_test("test_e23_phase8d_wave1_wave10_and_day_ne_wave_regression", _test_e23_phase8d_wave1_wave10_and_day_ne_wave_regression)
	_run_test("test_e24_phase8c_recruitment_and_archer_restriction_regression", _test_e24_phase8c_recruitment_and_archer_restriction_regression)

	print("================================================================")
	print("PHASE 8E TESTS SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [_passed, _failed, _passed + _failed])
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


func _make_soldier_dep(id: String, count: int, zone_id: String, tz: int) -> DeploymentComposition:
	var dc := DeploymentComposition.new(count, "SWORD", "NONE", "NONE", zone_id, "FRONTLINE")
	dc.composition_id = id
	dc.tactical_zone = tz
	return dc


func _find_label_or_btn_with_text(node: Node, substr: String) -> Node:
	if node == null or node.is_queued_for_deletion():
		return null
	if node is Label and substr in (node as Label).text:
		return node
	if node is Button and substr in (node as Button).text:
		return node
	for child in node.get_children():
		var f: Node = _find_label_or_btn_with_text(child, substr)
		if f != null:
			return f
	return null


# ==============================================================================
# E1 — CONTENT ENEMY STAT CONSUMPTION
# ==============================================================================

func _test_e01_content_enemy_stat_consumption() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var g_data = reg.get_enemy(Phase8BMonsterCatalog.ID_GOLEM)
	var cg_data = reg.get_enemy(Phase8BMonsterCatalog.ID_CRYSTAL_GOLEM)
	var d_data = reg.get_boss(Phase8BMonsterCatalog.ID_BOSS_DULLAHAN)
	if g_data == null or cg_data == null or d_data == null:
		return false

	var eg_g := EnemyGroup.from_enemy_content("g_golem", g_data, 2, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var eg_cg := EnemyGroup.from_enemy_content("g_cg", cg_data, 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	var eg_d := EnemyGroup.from_boss_content("g_boss", d_data, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)

	return eg_g.content_id == "enemy.golem" and eg_g.base_hp_per_unit == 200 and eg_g.base_def_per_unit == 15 \
		and eg_g.base_mdef_per_unit == 3 and is_equal_approx(eg_g.base_aspd, 0.40) and eg_g.monster_material_id == "material.golem_stone" \
		and eg_cg.content_id == "enemy.crystal_golem" and eg_cg.base_def_per_unit == 28 and eg_cg.monster_core_type == MonsterTaxonomy.CORE_ELITE \
		and eg_d.content_id == "boss.dullahan" and eg_d.outside_threat_budget and eg_d.monster_core_type == MonsterTaxonomy.CORE_BOSS \
		and eg_d.monster_material_id == "material.dullahan_reins"


# ==============================================================================
# E2 — DEF MITIGATION (PHYSICAL ATTACKS & LEGACY COMPAT)
# ==============================================================================

func _test_e02_def_mitigation_physical_and_legacy_compat() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var engine := CombatEngine.new()
	var fort := FortressModel.new()

	# Physical defender: 20 Swordsmen in Zone 2 (CENTER_APPROACH)
	var dep := _make_soldier_dep("dep_phys", 20, BattlefieldZone.ZONE_CENTER_APPROACH, 2)

	# 1. Goblin (DEF=0) vs Golem (DEF=15)
	var eg_gob := EnemyGroup.from_enemy_content("g_gob", reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN), 20, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	eg_gob.tactical_zone = 2
	var eg_gol := EnemyGroup.from_enemy_content("g_gol", reg.get_enemy(Phase8BMonsterCatalog.ID_GOLEM), 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	eg_gol.tactical_zone = 2

	var gob_hp_before: int = eg_gob.current_hp_pool
	var gol_hp_before: int = eg_gol.current_hp_pool

	engine.step_simulation_tick(0, {
		"enemy_groups": [eg_gob],
		"deployments": [_make_soldier_dep("d1", 20, BattlefieldZone.ZONE_CENTER_APPROACH, 2)],
		"party_heroes": [],
		"fortress": fort.clone(),
		"battle_seed": 42
	})
	engine.step_simulation_tick(0, {
		"enemy_groups": [eg_gol],
		"deployments": [dep],
		"party_heroes": [],
		"fortress": fort.clone(),
		"battle_seed": 42
	})

	var dmg_to_gob: int = gob_hp_before - eg_gob.current_hp_pool
	var dmg_to_gol: int = gol_hp_before - eg_gol.current_hp_pool
	var expected_gol: int = CombatEngine.calculate_mitigated_damage(dmg_to_gob, 15.0)

	# 2. Legacy EnemyGroup (content_id == "") must take unmitigated dmg_to_gob
	var eg_legacy := EnemyGroup.new("g_leg", "ORC_FRONTLINE", 10, BattlefieldZone.ZONE_CENTER_APPROACH, false, EnemyGroup.LANE_CENTER, 0)
	eg_legacy.base_def_per_unit = 15
	eg_legacy.tactical_zone = 2
	var leg_hp_before: int = eg_legacy.current_hp_pool
	engine.step_simulation_tick(0, {
		"enemy_groups": [eg_legacy],
		"deployments": [_make_soldier_dep("d_leg", 20, BattlefieldZone.ZONE_CENTER_APPROACH, 2)],
		"party_heroes": [],
		"fortress": fort.clone(),
		"battle_seed": 42
	})
	var dmg_to_leg: int = leg_hp_before - eg_legacy.current_hp_pool

	return dmg_to_gob > 0 and dmg_to_gol < dmg_to_gob and dmg_to_gol == expected_gol and dmg_to_leg == dmg_to_gob


# ==============================================================================
# E3 — MDEF MITIGATION (MAGIC ATTACKERS)
# ==============================================================================

func _test_e03_mdef_mitigation_magic_attackers() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var hreg := Phase8CHeroCatalog.create_populated_registry()
	var engine := CombatEngine.new()
	var fort := FortressModel.new()

	# Elyndra (MAGE, magic attacker) vs Golem (DEF=15, MDEF=3) vs Skeleton Knight (DEF=9, MDEF=7)
	# Golem has MUCH higher DEF (15 vs 9) but LOWER MDEF (3 vs 7)!
	# So Magic attacks MUST deal MORE damage to Golem than to Skeleton Knight!
	var elyndra: HeroModel = hreg.get_hero("hero.elyndra").to_hero_model()
	elyndra.level = 10 # high ATK for clear integer delta

	var eg_gol := EnemyGroup.from_enemy_content("g_gol", reg.get_enemy(Phase8BMonsterCatalog.ID_GOLEM), 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	eg_gol.tactical_zone = 2
	var eg_sk := EnemyGroup.from_enemy_content("g_sk", reg.get_enemy(Phase8BMonsterCatalog.ID_SKELETON_KNIGHT), 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	eg_sk.tactical_zone = 2

	var gol_before: int = eg_gol.current_hp_pool
	var sk_before: int = eg_sk.current_hp_pool

	engine.step_simulation_tick(0, {
		"enemy_groups": [eg_gol],
		"deployments": [],
		"party_heroes": [elyndra.clone()],
		"party_zone": BattlefieldZone.ZONE_CENTER_APPROACH,
		"party_tactical_zone": 2,
		"fortress": fort.clone(),
		"battle_seed": 77
	})
	engine.step_simulation_tick(0, {
		"enemy_groups": [eg_sk],
		"deployments": [],
		"party_heroes": [elyndra.clone()],
		"party_zone": BattlefieldZone.ZONE_CENTER_APPROACH,
		"party_tactical_zone": 2,
		"fortress": fort.clone(),
		"battle_seed": 77
	})

	var dmg_gol: int = gol_before - eg_gol.current_hp_pool
	var dmg_sk: int = sk_before - eg_sk.current_hp_pool
	return dmg_gol > 0 and dmg_sk > 0 and dmg_gol > dmg_sk


# ==============================================================================
# E4 — GOBLIN WARLORD AURA (+10% ATK, +10% ASPD TO GOBLIN BASIC)
# ==============================================================================

func _test_e04_goblin_warlord_aura_in_live_combat_pressure() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var engine := CombatEngine.new()

	var eg_gob := EnemyGroup.from_enemy_content("g_gob", reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN), 20, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	eg_gob.tactical_zone = 2
	var eg_wl := EnemyGroup.from_enemy_content("g_wl", reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN_WARLORD), 1, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	eg_wl.tactical_zone = 2

	var p_alone: int = engine._calculate_single_group_pressure_with_context(eg_gob, [eg_gob])
	var p_aura: int = engine._calculate_single_group_pressure_with_context(eg_gob, [eg_gob, eg_wl])
	eg_wl.apply_damage(eg_wl.current_hp_pool)
	var p_after_death: int = engine._calculate_single_group_pressure_with_context(eg_gob, [eg_gob, eg_wl])

	return p_aura > p_alone and p_after_death == p_alone


# ==============================================================================
# E5 — ORC BERSERKER DEF BONUS (+50% DEF AT HP <= 50%)
# ==============================================================================

func _test_e05_orc_berserker_def_bonus_mitigates_damage() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var engine := CombatEngine.new()
	var fort := FortressModel.new()
	var orc_data = reg.get_enemy(Phase8BMonsterCatalog.ID_ORC_BERSERKER)

	# Full HP (>50%): DEF = 5.0
	var eg_high := EnemyGroup.from_enemy_content("g_orc_hi", orc_data, 10, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	eg_high.tactical_zone = 2
	var hp_hi_before: int = eg_high.current_hp_pool

	# <=50% HP: Berserk active -> DEF = 7.5 (+50%)
	var eg_low := EnemyGroup.from_enemy_content("g_orc_lo", orc_data, 10, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	eg_low.tactical_zone = 2
	eg_low.current_hp_pool = int(eg_low.max_hp_pool / 2)
	eg_low.quantity = int(ceil(float(eg_low.current_hp_pool) / float(eg_low.base_hp_per_unit)))
	var hp_lo_before: int = eg_low.current_hp_pool

	engine.step_simulation_tick(0, {
		"enemy_groups": [eg_high],
		"deployments": [_make_soldier_dep("d1", 40, BattlefieldZone.ZONE_CENTER_APPROACH, 2)],
		"party_heroes": [],
		"fortress": fort.clone(),
		"battle_seed": 11
	})
	engine.step_simulation_tick(0, {
		"enemy_groups": [eg_low],
		"deployments": [_make_soldier_dep("d2", 40, BattlefieldZone.ZONE_CENTER_APPROACH, 2)],
		"party_heroes": [],
		"fortress": fort.clone(),
		"battle_seed": 11
	})

	var dmg_high: int = hp_hi_before - eg_high.current_hp_pool
	var dmg_low: int = hp_lo_before - eg_low.current_hp_pool
	return dmg_high > 0 and dmg_low > 0 and dmg_low < dmg_high


# ==============================================================================
# E6 — CRYSTAL GOLEM DEF & MDEF BONUS (+50% AT HP >= 75%)
# ==============================================================================

func _test_e06_crystal_golem_def_and_mdef_bonus_above_75pct() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var hreg := Phase8CHeroCatalog.create_populated_registry()
	var engine := CombatEngine.new()
	var fort := FortressModel.new()
	var cg_data = reg.get_enemy(Phase8BMonsterCatalog.ID_CRYSTAL_GOLEM)

	# Physical check: HP 100% (>=75%, DEF=42) vs HP 50% (<75%, DEF=28)
	var cg_p_hi := EnemyGroup.from_enemy_content("cg_p_hi", cg_data, 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	cg_p_hi.tactical_zone = 2
	var cg_p_lo := EnemyGroup.from_enemy_content("cg_p_lo", cg_data, 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	cg_p_lo.tactical_zone = 2
	cg_p_lo.current_hp_pool = int(cg_p_lo.max_hp_pool * 0.50)
	cg_p_lo.quantity = int(ceil(float(cg_p_lo.current_hp_pool) / float(cg_p_lo.base_hp_per_unit)))

	var p_hi_before: int = cg_p_hi.current_hp_pool
	var p_lo_before: int = cg_p_lo.current_hp_pool
	engine.step_simulation_tick(0, {
		"enemy_groups": [cg_p_hi],
		"deployments": [_make_soldier_dep("d1", 40, BattlefieldZone.ZONE_CENTER_APPROACH, 2)],
		"party_heroes": [],
		"fortress": fort.clone(),
		"battle_seed": 21
	})
	engine.step_simulation_tick(0, {
		"enemy_groups": [cg_p_lo],
		"deployments": [_make_soldier_dep("d2", 40, BattlefieldZone.ZONE_CENTER_APPROACH, 2)],
		"party_heroes": [],
		"fortress": fort.clone(),
		"battle_seed": 21
	})
	var phys_dmg_hi: int = p_hi_before - cg_p_hi.current_hp_pool
	var phys_dmg_lo: int = p_lo_before - cg_p_lo.current_hp_pool

	# Magic check: HP 100% (>=75%, MDEF=7.5) vs HP 50% (<75%, MDEF=5.0)
	var elyndra: HeroModel = hreg.get_hero("hero.elyndra").to_hero_model()
	elyndra.level = 20
	var cg_m_hi := EnemyGroup.from_enemy_content("cg_m_hi", cg_data, 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	cg_m_hi.tactical_zone = 2
	var cg_m_lo := EnemyGroup.from_enemy_content("cg_m_lo", cg_data, 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	cg_m_lo.tactical_zone = 2
	cg_m_lo.current_hp_pool = int(cg_m_lo.max_hp_pool * 0.50)
	cg_m_lo.quantity = int(ceil(float(cg_m_lo.current_hp_pool) / float(cg_m_lo.base_hp_per_unit)))

	var m_hi_before: int = cg_m_hi.current_hp_pool
	var m_lo_before: int = cg_m_lo.current_hp_pool
	engine.step_simulation_tick(0, {
		"enemy_groups": [cg_m_hi],
		"deployments": [],
		"party_heroes": [elyndra.clone()],
		"party_zone": BattlefieldZone.ZONE_CENTER_APPROACH,
		"party_tactical_zone": 2,
		"fortress": fort.clone(),
		"battle_seed": 22
	})
	engine.step_simulation_tick(0, {
		"enemy_groups": [cg_m_lo],
		"deployments": [],
		"party_heroes": [elyndra.clone()],
		"party_zone": BattlefieldZone.ZONE_CENTER_APPROACH,
		"party_tactical_zone": 2,
		"fortress": fort.clone(),
		"battle_seed": 22
	})
	var magic_dmg_hi: int = m_hi_before - cg_m_hi.current_hp_pool
	var magic_dmg_lo: int = m_lo_before - cg_m_lo.current_hp_pool

	return phys_dmg_hi < phys_dmg_lo and magic_dmg_hi < magic_dmg_lo


# ==============================================================================
# E7 — DULLAHAN SKELETON AURA (+10% DEF TO SKELETON FAMILY)
# ==============================================================================

func _test_e07_dullahan_skeleton_aura_def_bonus_mitigates_damage() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var engine := CombatEngine.new()
	var fort := FortressModel.new()
	var sk_data = reg.get_enemy(Phase8BMonsterCatalog.ID_SKELETON_KNIGHT)
	var boss_data = reg.get_boss(Phase8BMonsterCatalog.ID_BOSS_DULLAHAN)

	# Without Dullahan: DEF = 9.0
	var sk_no_aura := EnemyGroup.from_enemy_content("sk_1", sk_data, 10, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	sk_no_aura.tactical_zone = 2
	var hp1_before: int = sk_no_aura.current_hp_pool

	# With Dullahan in same lane (Zone 5 REAR_CENTER, still same lane & tactical_zone > 0 -> aura active, but defender only hits Zone 2!)
	var sk_with_aura := EnemyGroup.from_enemy_content("sk_2", sk_data, 10, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	sk_with_aura.tactical_zone = 2
	var dullahan := EnemyGroup.from_boss_content("boss_d", boss_data, BattlefieldZone.ZONE_GATE, EnemyGroup.LANE_CENTER, 0)
	dullahan.tactical_zone = 5
	var hp2_before: int = sk_with_aura.current_hp_pool

	engine.step_simulation_tick(0, {
		"enemy_groups": [sk_no_aura],
		"deployments": [_make_soldier_dep("d1", 60, BattlefieldZone.ZONE_CENTER_APPROACH, 2)],
		"party_heroes": [],
		"fortress": fort.clone(),
		"battle_seed": 31
	})
	engine.step_simulation_tick(0, {
		"enemy_groups": [sk_with_aura, dullahan],
		"deployments": [_make_soldier_dep("d2", 60, BattlefieldZone.ZONE_CENTER_APPROACH, 2)],
		"party_heroes": [],
		"fortress": fort.clone(),
		"battle_seed": 31
	})

	var dmg_no_aura: int = hp1_before - sk_no_aura.current_hp_pool
	var dmg_with_aura: int = hp2_before - sk_with_aura.current_hp_pool
	return dmg_no_aura > 0 and dmg_with_aura > 0 and dmg_with_aura < dmg_no_aura


# ==============================================================================
# E8 — BLOODWING BAT DAMAGE ATTRIBUTION & MITIGATION
# ==============================================================================

func _test_e08_bloodwing_bat_damage_attribution_and_mitigation() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var engine := CombatEngine.new()
	var fort := FortressModel.new()
	var bw_data = reg.get_enemy(Phase8BMonsterCatalog.ID_BLOODWING_BAT)
	var bat_data = reg.get_enemy(Phase8BMonsterCatalog.ID_BAT)

	# 1. Bloodwing vs Soldier (mitigated damage < raw pressure -> heals exact post-mitigation amount)
	var bw1 := EnemyGroup.from_enemy_content("bw_1", bw_data, 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	bw1.tactical_zone = 2
	bw1.current_hp_pool = 100
	bw1.quantity = 2
	var res1: Dictionary = engine.step_simulation_tick(0, {
		"enemy_groups": [bw1],
		"deployments": [_make_soldier_dep("d_low", 1, BattlefieldZone.ZONE_CENTER_APPROACH, 2)],
		"party_heroes": [],
		"fortress": fort.clone(),
		"battle_seed": 41
	})
	var heal1: int = 0
	var dmg1: int = 0
	for ev in res1.get("events", []):
		if ev.get("type") == "BLOOD_DRAIN_HEAL" and ev.get("group_id") == "bw_1":
			heal1 = int(ev.get("healed", 0))
			dmg1 = int(ev.get("actual_damage", 0))
	if heal1 <= 0 or heal1 != dmg1:
		return false

	# 2. High defender DEF mitigation reduces Blood Drain proportionally (or to 0 if fully absorbed)
	var bw_mit := EnemyGroup.from_enemy_content("bw_mit", bw_data, 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	bw_mit.tactical_zone = 2
	bw_mit.current_hp_pool = 100
	bw_mit.quantity = 2
	var shield_dep := DeploymentComposition.new(10, "SWORD", "SHIELD", "HEAVY_ARMOR", BattlefieldZone.ZONE_CENTER_APPROACH, "FRONTLINE")
	shield_dep.composition_id = "d_sh"
	shield_dep.tactical_zone = 2
	var res_mit: Dictionary = engine.step_simulation_tick(0, {
		"enemy_groups": [bw_mit],
		"deployments": [shield_dep],
		"party_heroes": [],
		"fortress": fort.clone(),
		"battle_seed": 41
	})
	var heal_mit: int = 0
	for ev in res_mit.get("events", []):
		if ev.get("type") == "BLOOD_DRAIN_HEAL":
			heal_mit += int(ev.get("healed", 0))
	if heal_mit >= heal1:
		return false

	# 3. Bloodwing + huge Basic Bat group in same zone: Basic Bat damage MUST NOT inflate Bloodwing Bat heal!
	var bw_mix := EnemyGroup.from_enemy_content("bw_mix", bw_data, 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	bw_mix.tactical_zone = 2
	bw_mix.current_hp_pool = 100
	bw_mix.quantity = 2
	var basic_bats := EnemyGroup.from_enemy_content("bat_mix", bat_data, 40, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	basic_bats.tactical_zone = 2
	var res_mix: Dictionary = engine.step_simulation_tick(0, {
		"enemy_groups": [bw_mix, basic_bats],
		"deployments": [_make_soldier_dep("d_mix", 1, BattlefieldZone.ZONE_CENTER_APPROACH, 2)],
		"party_heroes": [],
		"fortress": fort.clone(),
		"battle_seed": 41
	})
	var heal_mix: int = 0
	for ev in res_mix.get("events", []):
		if ev.get("type") == "BLOOD_DRAIN_HEAL" and ev.get("group_id") == "bw_mix":
			heal_mix = int(ev.get("healed", 0))
	# Bloodwing alone dealt raw press <= 42 (2 * 14 * 1.50 = 42); Basic Bats dealt 40 * 5 * 1.25 = 250!
	# Bloodwing's heal MUST NEVER exceed its own raw pressure (42), proving Basic Bats did NOT feed it!
	if heal_mix <= 0 or heal_mix > 42:
		return false

	# 4. Multiple Bloodwing Bat groups in same zone each heal only their own share
	var bw_a := EnemyGroup.from_enemy_content("bw_a", bw_data, 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	bw_a.tactical_zone = 2
	bw_a.current_hp_pool = 100
	bw_a.quantity = 2
	var bw_b := EnemyGroup.from_enemy_content("bw_b", bw_data, 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	bw_b.tactical_zone = 2
	bw_b.current_hp_pool = 100
	bw_b.quantity = 2
	var res_multi: Dictionary = engine.step_simulation_tick(0, {
		"enemy_groups": [bw_a, bw_b],
		"deployments": [_make_soldier_dep("d_mul", 1, BattlefieldZone.ZONE_CENTER_APPROACH, 2)],
		"party_heroes": [],
		"fortress": fort.clone(),
		"battle_seed": 41
	})
	var ha: int = 0
	var hb: int = 0
	for ev in res_multi.get("events", []):
		if ev.get("type") == "BLOOD_DRAIN_HEAL":
			if ev.get("group_id") == "bw_a": ha = int(ev.get("healed", 0))
			if ev.get("group_id") == "bw_b": hb = int(ev.get("healed", 0))
	return ha > 0 and hb > 0 and ha == hb and ha <= 42


# ==============================================================================
# E9 — BLOODWING BAT WALL DRAIN
# ==============================================================================

func _test_e09_bloodwing_bat_wall_blood_drain() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var engine := CombatEngine.new()
	var bw_data = reg.get_enemy(Phase8BMonsterCatalog.ID_BLOODWING_BAT)
	var bat_data = reg.get_enemy(Phase8BMonsterCatalog.ID_BAT)

	# 1. Bloodwing Bat alone hitting Wall in Rear Zone 5 (no defenders) -> heals exact actual_wall_dmg
	var fort1 := FortressModel.new()
	var bw_solo := EnemyGroup.from_enemy_content("bw_wall", bw_data, 5, BattlefieldZone.ZONE_GATE, EnemyGroup.LANE_CENTER, 0)
	bw_solo.tactical_zone = 5
	bw_solo.at_wall = true
	bw_solo.current_hp_pool = 130
	bw_solo.quantity = 2
	var hp_before: int = bw_solo.current_hp_pool
	var res1: Dictionary = engine.step_simulation_tick(0, {
		"enemy_groups": [bw_solo],
		"deployments": [],
		"party_heroes": [],
		"fortress": fort1,
		"battle_seed": 51
	})
	var wall_dmg1: int = int(res1.get("wall_damage", 0))
	var healed_wall1: int = bw_solo.current_hp_pool - hp_before
	var saw_wall_drain_ev: bool = false
	for ev in res1.get("events", []):
		if ev.get("type") == "BLOOD_DRAIN_HEAL" and ev.get("target") == "WALL" and int(ev.get("healed", 0)) == wall_dmg1:
			saw_wall_drain_ev = true
	if wall_dmg1 <= 0 or healed_wall1 != wall_dmg1 or not saw_wall_drain_ev:
		return false

	# 2. Bloodwing + huge Basic Bat hitting Wall -> Bloodwing heals ONLY its own share, NOT Basic Bat's wall damage
	var fort2 := FortressModel.new()
	var bw_w2 := EnemyGroup.from_enemy_content("bw_w2", bw_data, 5, BattlefieldZone.ZONE_GATE, EnemyGroup.LANE_CENTER, 0)
	bw_w2.tactical_zone = 5
	bw_w2.at_wall = true
	bw_w2.current_hp_pool = 130
	bw_w2.quantity = 2
	var basic_w2 := EnemyGroup.from_enemy_content("bat_w2", bat_data, 50, BattlefieldZone.ZONE_GATE, EnemyGroup.LANE_CENTER, 0)
	basic_w2.tactical_zone = 5
	basic_w2.at_wall = true
	var hp2_before: int = bw_w2.current_hp_pool
	var res2: Dictionary = engine.step_simulation_tick(0, {
		"enemy_groups": [bw_w2, basic_w2],
		"deployments": [],
		"party_heroes": [],
		"fortress": fort2,
		"battle_seed": 51
	})
	var total_wall_dmg2: int = int(res2.get("wall_damage", 0))
	var healed_wall2: int = bw_w2.current_hp_pool - hp2_before
	return total_wall_dmg2 > wall_dmg1 and healed_wall2 > 0 and healed_wall2 <= wall_dmg1


# ==============================================================================
# E10 — CLASSIFIED CORE SETTLEMENT & AGGREGATE PARITY
# ==============================================================================

func _test_e10_classified_core_settlement_and_aggregate_parity() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8e_e10", 42)
	coord._current_wave_num = 10
	coord.inspect_wave()
	coord.start_battle(true)

	# Defeat all regular skeletons + Dullahan (past resurrection)
	for g in coord.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		while not eg.is_defeated():
			eg.apply_damage(eg.base_hp_per_unit)
	coord.step_simulation() # Spawns Dullahan
	for g in coord.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		if eg.is_boss:
			eg.apply_damage_with_mechanics(2000, 42, 1) # Revives 1x
			eg.apply_damage_with_mechanics(2000, 42, 2) # Final defeat
	coord.step_simulation() # Finalizes victory -> RESULT
	coord.proceed_from_result() # Settles rewards

	var basic_c: int = coord.get_classified_monster_core(ResourceLedger.CORE_BASIC)
	var elite_c: int = coord.get_classified_monster_core(ResourceLedger.CORE_ELITE)
	var boss_c: int = coord.get_classified_monster_core(ResourceLedger.CORE_BOSS)
	var agg_c: int = coord.get_monster_cores()
	var snap: GameStateSnapshot = coord.get_current_state()

	return basic_c == 240 and elite_c == 6 and boss_c == 1 \
		and agg_c == (basic_c + elite_c + boss_c) \
		and int(snap.classified_monster_cores_data.get(ResourceLedger.CORE_BASIC, 0)) == 240 \
		and int(snap.classified_monster_cores_data.get(ResourceLedger.CORE_ELITE, 0)) == 6 \
		and int(snap.classified_monster_cores_data.get(ResourceLedger.CORE_BOSS, 0)) == 1 \
		and coord.get_resource_ledger().validate_invariants()


# ==============================================================================
# E11 — PER-ID MATERIAL SETTLEMENT SEPARATE FROM MONSTER CORE
# ==============================================================================

func _test_e11_material_by_id_settlement_separate_from_core() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8e_e11", 42)
	coord._current_wave_num = 10
	coord.inspect_wave()
	coord.start_battle(true)

	for g in coord.get_battle_enemy_groups():
		var eg_e11: EnemyGroup = g as EnemyGroup
		while not eg_e11.is_defeated():
			eg_e11.apply_damage(eg_e11.base_hp_per_unit)
	coord.step_simulation()
	for g in coord.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		if eg.is_boss:
			eg.apply_damage_with_mechanics(2000, 42, 1)
			eg.apply_damage_with_mechanics(2000, 42, 2)
	coord.step_simulation()
	coord.proceed_from_result()

	var mats: Dictionary = coord.get_monster_materials_by_id()
	var snap: GameStateSnapshot = coord.get_current_state()
	# Verify exact material IDs persisted & NO core IDs leaked into materials
	for k in mats:
		if MonsterTaxonomy.is_reserved_core_identifier(str(k)):
			return false
	# Verify ResourceLedger rejects core IDs as materials
	if coord.get_resource_ledger().add_monster_materials_by_id({"BASIC_MONSTER_CORE": 1}):
		return false

	return coord.get_monster_material_count("material.skeleton_bone") == 240 \
		and coord.get_monster_material_count("material.skeleton_knight_plate") == 6 \
		and coord.get_monster_material_count("material.dullahan_reins") == 1 \
		and int(snap.monster_materials_by_id_data.get("material.dullahan_reins", 0)) == 1


# ==============================================================================
# E12 — DULLAHAN BOSS CORE SINGLE AWARD ACROSS RESURRECTION
# ==============================================================================

func _test_e12_dullahan_boss_core_single_award_across_resurrection() -> bool:
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var boss_eg := EnemyGroup.from_boss_content("boss_d", reg.get_boss(Phase8BMonsterCatalog.ID_BOSS_DULLAHAN))

	# First lethal hit -> resurrects! Must NOT award Boss Core yet
	var r1: Dictionary = boss_eg.apply_damage_with_mechanics(2000, 42, 1)
	if not bool(r1.get("resurrected", false)) or boss_eg.is_defeated():
		return false
	var rew_mid: Dictionary = CombatEngine.calculate_classified_battle_rewards([{"group": boss_eg, "initial_quantity": 1}], true, false)
	if int(rew_mid.get("monster_cores", {}).get(MonsterTaxonomy.CORE_BOSS, -1)) != 0:
		return false

	# Second lethal hit -> final defeat! Awards EXACTLY 1 Boss Core & 1 material.dullahan_reins
	var r2: Dictionary = boss_eg.apply_damage_with_mechanics(2000, 42, 2)
	if not bool(r2.get("defeated", false)) or not boss_eg.is_defeated():
		return false
	var rew_end: Dictionary = CombatEngine.calculate_classified_battle_rewards([{"group": boss_eg, "initial_quantity": 1}], true, false)
	return int(rew_end.get("monster_cores", {}).get(MonsterTaxonomy.CORE_BOSS, 0)) == 1 \
		and int(rew_end.get("monster_materials", {}).get("material.dullahan_reins", 0)) == 1


# ==============================================================================
# E13 — AUTO-RESOLVE REWARD PARITY (WAVE 1, ELITE WAVE, WAVE 10 BOSS)
# ==============================================================================

func _test_e13_auto_resolve_reward_parity_w1_elite_w10() -> bool:
	# Helper to run auto-resolve on a given wave with overwhelming defender strength so victory is guaranteed
	for wave_num in [1, 6, 10]:
		var coord := GameCoordinator.new()
		coord.start_new_session("test_8e_e13_w%d" % wave_num, 101)
		coord._population.mercenaries = 100 # Guarantees victory in auto-resolve
		coord._current_wave_num = wave_num
		coord.inspect_wave()
		var w_data: Dictionary = coord.get_current_state().current_wave_data
		coord.start_battle(false)
		var res: Dictionary = coord.execute_battle(101)
		if not bool(res.get("victory", false)):
			return false

		var cores: Dictionary = res.get("monster_cores_by_class", {})
		var mats: Dictionary = res.get("monster_materials_by_id", {})
		var exp_b: int = int(w_data.get("basic_count", 0))
		var exp_e: int = int(w_data.get("elite_count", 0))
		var exp_boss: int = 1 if wave_num == 10 else 0
		if int(cores.get(MonsterTaxonomy.CORE_BASIC, -1)) != exp_b: return false
		if int(cores.get(MonsterTaxonomy.CORE_ELITE, -1)) != exp_e: return false
		if int(cores.get(MonsterTaxonomy.CORE_BOSS, -1)) != exp_boss: return false
		if int(res.get("loot_monster_core", -1)) != (exp_b + exp_e + exp_boss): return false
		if mats.is_empty(): return false

		# Settle into ResourceLedger and confirm persistence matches result
		coord.proceed_from_result()
		if coord.get_classified_monster_core(ResourceLedger.CORE_BASIC) != exp_b: return false
		if coord.get_classified_monster_core(ResourceLedger.CORE_ELITE) != exp_e: return false
		if coord.get_classified_monster_core(ResourceLedger.CORE_BOSS) != exp_boss: return false
		if wave_num == 10 and coord.get_monster_material_count("material.dullahan_reins") != 1:
			return false
	return true


# ==============================================================================
# E14 — PHASE 8 FOCUS TARGET COMMAND & COMBAT SELECTION
# ==============================================================================

func _test_e14_phase8_focus_target_command_and_combat_selection() -> bool:
	var cmd_enemy := CommanderCommand.new("FOCUS_TARGET", "party_1", "enemy.goblin_warlord")
	var cmd_boss := CommanderCommand.new("FOCUS_TARGET", "party_1", "boss.dullahan")
	if cmd_enemy.target_enemy_id != "enemy.goblin_warlord" or cmd_boss.target_enemy_id != "boss.dullahan":
		return false

	# CombatEngine MUST direct all zone damage to focused content_id (enemy.goblin_warlord), leaving enemy.goblin untouched!
	var reg := Phase8BMonsterCatalog.create_populated_registry()
	var engine := CombatEngine.new()
	var eg_gob := EnemyGroup.from_enemy_content("g_gob", reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN), 10, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	eg_gob.tactical_zone = 2
	var eg_wl := EnemyGroup.from_enemy_content("g_wl", reg.get_enemy(Phase8BMonsterCatalog.ID_GOBLIN_WARLORD), 5, BattlefieldZone.ZONE_CENTER_APPROACH, EnemyGroup.LANE_CENTER, 0)
	eg_wl.tactical_zone = 2
	var gob_hp_before: int = eg_gob.current_hp_pool
	var wl_hp_before: int = eg_wl.current_hp_pool

	engine.step_simulation_tick(0, {
		"enemy_groups": [eg_gob, eg_wl],
		"deployments": [_make_soldier_dep("d_f", 20, BattlefieldZone.ZONE_CENTER_APPROACH, 2)],
		"party_heroes": [],
		"fortress": FortressModel.new(),
		"commander_intents": {"d_f": {"intent": CommanderCommand.TYPE_FOCUS_TARGET, "focus_target": "enemy.goblin_warlord"}},
		"battle_seed": 61
	})
	return eg_gob.current_hp_pool == gob_hp_before and eg_wl.current_hp_pool < wl_hp_before


# ==============================================================================
# E15 — LEGACY FOCUS TARGET COMPATIBILITY PRESERVED
# ==============================================================================

func _test_e15_legacy_focus_target_compatibility_preserved() -> bool:
	var cmd_orc := CommanderCommand.new("FOCUS_TARGET", "party_1", "ORC_FRONTLINE")
	var cmd_grp := CommanderCommand.new("FOCUS_TARGET", "party_1", "enemy_group_3")
	if cmd_orc.target_enemy_id != "ORC_FRONTLINE" or cmd_grp.target_enemy_id != "enemy_group_3":
		return false

	var engine := CombatEngine.new()
	var eg_a := EnemyGroup.new("enemy_group_1", "GOBLIN_SWARM", 10, BattlefieldZone.ZONE_CENTER_APPROACH, false, EnemyGroup.LANE_CENTER, 0)
	eg_a.tactical_zone = 2
	var eg_b := EnemyGroup.new("enemy_group_3", "ORC_FRONTLINE", 10, BattlefieldZone.ZONE_CENTER_APPROACH, false, EnemyGroup.LANE_CENTER, 0)
	eg_b.tactical_zone = 2
	var a_before: int = eg_a.current_hp_pool
	var b_before: int = eg_b.current_hp_pool

	engine.step_simulation_tick(0, {
		"enemy_groups": [eg_a, eg_b],
		"deployments": [_make_soldier_dep("d_leg", 15, BattlefieldZone.ZONE_CENTER_APPROACH, 2)],
		"party_heroes": [],
		"fortress": FortressModel.new(),
		"commander_intents": {"d_leg": {"intent": CommanderCommand.TYPE_FOCUS_TARGET, "focus_target": "ORC_FRONTLINE"}},
		"battle_seed": 62
	})
	return eg_a.current_hp_pool == a_before and eg_b.current_hp_pool < b_before


# ==============================================================================
# E16 — BATTLE HEADER METADATA (WAVE, FAMILY, THREAT, BOSS, NO STAGE)
# ==============================================================================

func _test_e16_battle_header_displays_wave_family_threat_boss_no_stage() -> bool:
	var coord := GameCoordinator.new()
	var ctrl := GameController.new()
	var view := PrototypeDebugView.new()
	root.add_child(ctrl)
	root.add_child(view)
	coord.start_new_session("test_8e_e16", 42)
	ctrl.setup(coord)
	view.setup(coord, ctrl)

	coord._current_wave_num = 10
	coord.inspect_wave()
	coord.start_battle(true)

	var hdr_txt: String = view._lbl_battle_telemetry_header.text if view._lbl_battle_telemetry_header != null else ""
	var ok: bool = ("GELOMBANG: 10" in hdr_txt) \
		and ("Family: Skeleton" in hdr_txt) \
		and ("Threat: 400" in hdr_txt) \
		and ("Remaining:" in hdr_txt) \
		and ("Boss Status: PENDING" in hdr_txt) \
		and (not ("stage" in hdr_txt.to_lower()))

	view.free()
	ctrl.free()
	return ok


# ==============================================================================
# E17 — WAVE PREVIEW METADATA (DISPLAY NAMES, THREAT, FAMILY, LANES, NO STAGE)
# ==============================================================================

func _test_e17_wave_preview_displays_enemy_names_and_lanes_no_stage() -> bool:
	var coord := GameCoordinator.new()
	var ctrl := GameController.new()
	var view := PrototypeDebugView.new()
	root.add_child(ctrl)
	root.add_child(view)
	coord.start_new_session("test_8e_e17", 42)
	ctrl.setup(coord)
	view.setup(coord, ctrl)

	coord._current_wave_num = 10
	coord.inspect_wave()

	var preview_lbl: Node = _find_label_or_btn_with_text(view._panel_stage_actions, "Threat Budget: 400")
	var txt: String = (preview_lbl as Label).text if preview_lbl is Label else ""
	var ok: bool = ("Family: Skeleton" in txt) \
		and ("Skeleton x240" in txt) \
		and ("Skeleton Knight x6" in txt) \
		and ("Dullahan" in txt) \
		and ("LEFT " in txt and "CENTER " in txt and "RIGHT " in txt) \
		and (not ("stage" in txt.to_lower()))

	view.free()
	ctrl.free()
	return ok


# ==============================================================================
# E18 — BATTLE RESULT CLASSIFIED LOOT & TACTICAL GEAR LOSS (NO DOUBLE-ROLL)
# ==============================================================================

func _test_e18_battle_result_classified_loot_and_tactical_gear_loss() -> bool:
	var coord := GameCoordinator.new()
	var ctrl := GameController.new()
	var view := PrototypeDebugView.new()
	root.add_child(ctrl)
	root.add_child(view)
	coord.start_new_session("test_8e_e18", 42)
	ctrl.setup(coord)
	view.setup(coord, ctrl)

	# Deploy 4 Swordsmen so casualty equipment loss/damage can be tested cleanly
	coord.create_deployment(4, "SWORD", "NONE", "NONE")
	coord._current_wave_num = 10
	coord.inspect_wave()
	coord.start_battle(true)

	# Simulate 2 soldier casualties in tactical deployment, then defeat wave + Dullahan
	var dep: DeploymentComposition = coord._active_deployments[0] as DeploymentComposition
	dep.count = 2
	coord._battle_casualties["SWORDSMAN"] = 2
	coord._battle_casualties["dead_soldiers"] = 2
	coord._population.apply_casualties({"SWORDSMAN": 2})

	for g in coord.get_battle_enemy_groups():
		var eg_e18: EnemyGroup = g as EnemyGroup
		while not eg_e18.is_defeated():
			eg_e18.apply_damage(eg_e18.base_hp_per_unit)
	coord.step_simulation()
	for g in coord.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		if eg.is_boss:
			eg.apply_damage_with_mechanics(2000, 42, 1)
			eg.apply_damage_with_mechanics(2000, 42, 2)
	coord.step_simulation() # Enters RESULT

	var last_res: Dictionary = coord.get_last_battle_result()
	var eq_lost: int = int(last_res.get("equipment_lost", 0))
	var eq_dmg: int = int(last_res.get("equipment_damaged", 0))
	var body_txt: String = view._lbl_result_body.text if view._lbl_result_body != null else ""

	# 2 dead soldiers with 1 slot each (SWORD) => eq_lost + eq_dmg MUST equal 2!
	var result_ui_ok: bool = (eq_lost + eq_dmg == 2) \
		and ("Basic Monster Core +240" in body_txt) \
		and ("Elite Monster Core +6" in body_txt) \
		and ("Boss Monster Core +1" in body_txt) \
		and ("material.skeleton_bone +240" in body_txt) \
		and ("material.skeleton_knight_plate +6" in body_txt) \
		and ("material.dullahan_reins +1" in body_txt)

	# Now proceed_from_result() must apply the EXACT same precomputed counts (no double-roll!)
	coord.proceed_from_result()
	var wh_damaged: int = coord.get_warehouse_damaged_stock("SWORD")
	var total_owned: int = coord.get_total_owned_stock("SWORD")
	# Initial 10 SWORD - eq_lost destroyed == total_owned; wh_damaged == eq_dmg
	var no_double_roll_ok: bool = (wh_damaged == eq_dmg) and (total_owned == 10 - eq_lost)

	view.free()
	ctrl.free()
	return result_ui_ok and no_double_roll_ok


# ==============================================================================
# E19 — CONTENT REGISTRY LAZY INITIALIZATION COMPLETE (8B + 8C + 8D)
# ==============================================================================

func _test_e19_content_registry_lazy_initialization_complete() -> bool:
	# Fresh GameCoordinator WITHOUT start_new_session()
	var c1 := GameCoordinator.new()
	var wc = c1.get_phase8d_wave_content(1, 42)
	var reg1: ContentRegistry = c1.get_content_registry()
	if wc == null or reg1.get_all_enemy_ids().size() != 10 or reg1.get_all_boss_ids().size() != 1 \
		or reg1.get_all_hero_ids().size() != 6 or reg1.get_all_progression_stage_ids().size() != 10:
		return false

	var c2 := GameCoordinator.new()
	var st = c2.get_hidden_stage_for_wave(10)
	var reg2: ContentRegistry = c2.get_content_registry()
	return st != null and reg2.get_all_enemy_ids().size() == 10 and reg2.get_all_boss_ids().size() == 1 \
		and reg2.get_all_hero_ids().size() == 6 and reg2.get_all_progression_stage_ids().size() == 10


# ==============================================================================
# E20 — PHASE 8 LEGACY CONTAINMENT IN NORMAL RUNTIME UI
# ==============================================================================

func _test_e20_phase8_legacy_containment_in_normal_runtime_ui() -> bool:
	var coord := GameCoordinator.new()
	var ctrl := GameController.new()
	var view := PrototypeDebugView.new()
	root.add_child(ctrl)
	root.add_child(view)
	coord.start_new_session("test_8e_e20", 101)
	ctrl.setup(coord)
	view.setup(coord, ctrl)

	coord.inspect_wave()
	coord.start_battle(true)

	var forbidden := ["MINION", "RAIDER", "BRUTE", "FLYER", "SIEGE", "GOBLIN_SWARM", "ORC_FRONTLINE", "TROLL_TANK", "FLYING_BYPASS", "SIEGE_MONSTER", "recruit_knight"]
	var opt: OptionButton = view._opt_cmd_target_entity
	if opt == null or opt.item_count < 4:
		view.free()
		ctrl.free()
		return false

	var has_phase8_enemy: bool = false
	for i in range(opt.item_count):
		var meta: String = str(opt.get_item_metadata(i))
		var lbl: String = opt.get_item_text(i)
		if meta.begins_with("enemy.") or meta.begins_with("boss."):
			has_phase8_enemy = true
		for bad in forbidden:
			if bad in meta or bad in lbl:
				view.free()
				ctrl.free()
				return false

	var dbg_txt: String = view.get_debug_wave_telemetry_text()
	for bad in forbidden:
		if bad in dbg_txt:
			view.free()
			ctrl.free()
			return false

	var first_meta: String = str(opt.get_item_metadata(0))
	view.free()
	ctrl.free()
	return has_phase8_enemy and first_meta == "FORTRESS"


# ==============================================================================
# E21 — HERO CONTENT STAT INTEGRATION & LEGACY STARTERS INTACT
# ==============================================================================

func _test_e21_hero_content_stats_flow_and_legacy_starters_intact() -> bool:
	var coord := GameCoordinator.new()
	var ctrl := GameController.new()
	var view := PrototypeDebugView.new()
	root.add_child(ctrl)
	root.add_child(view)
	coord.start_new_session("test_8e_e21", 42)
	ctrl.setup(coord)
	view.setup(coord, ctrl)

	# Legacy starter contracts preserved
	if coord.get_hero("hero_alder") == null or coord.get_hero("hero_lyra") == null:
		view.free()
		ctrl.free()
		return false

	coord.set_treasury_gold(1000)
	var elyndra: HeroModel = coord.recruit_hero_by_content_id("hero.elyndra")
	if elyndra == null:
		view.free()
		ctrl.free()
		return false

	var model_ok: bool = elyndra.content_id == "hero.elyndra" \
		and elyndra.base_mdef == 20 \
		and is_equal_approx(elyndra.base_aspd, 0.75) \
		and elyndra.attack_range == 4 \
		and elyndra.primary_content_skill_id == "ARCANE_BURST"

	view._selected_hero_id = "hero.elyndra"
	view._render_hero_detail_panel(coord.get_current_state())
	var ui_ok: bool = _find_label_or_btn_with_text(view._hero_detail_container, "MDEF: 20 | ASPD: 0.75 | Range: 4") != null \
		and _find_label_or_btn_with_text(view._hero_detail_container, "Skill: ARCANE_BURST") != null

	view.free()
	ctrl.free()
	return model_ok and ui_ok


# ==============================================================================
# E22 — NO DUPLICATE SETTLEMENT FOR CLASSIFIED LOOT
# ==============================================================================

func _test_e22_no_duplicate_settlement_for_classified_loot() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8e_e22", 42)
	var fake_res := {
		"victory": true,
		"game_over": false,
		"wave": 1,
		"loot_gold": 260,
		"loot_monster_core": 25,
		"loot_monster_material": 12,
		"monster_cores_by_class": {
			MonsterTaxonomy.CORE_BASIC: 20,
			MonsterTaxonomy.CORE_ELITE: 5,
			MonsterTaxonomy.CORE_BOSS: 0
		},
		"monster_materials_by_id": {
			"material.goblin_ear": 20,
			"material.goblin_warlord_crest": 5
		},
		"settlement_id": "dup_test_8e_w1",
		"is_settled": false
	}

	var ok1: bool = coord.settle_battle_rewards(fake_res)
	var ok2: bool = coord.settle_battle_rewards(fake_res) # Duplicate must be rejected!
	var fake_copy := fake_res.duplicate(true)
	fake_copy["is_settled"] = false
	var ok3: bool = coord.settle_battle_rewards(fake_copy) # Same settlement_id must also be rejected!

	return ok1 and (not ok2) and (not ok3) \
		and coord.get_classified_monster_core(ResourceLedger.CORE_BASIC) == 20 \
		and coord.get_classified_monster_core(ResourceLedger.CORE_ELITE) == 5 \
		and coord.get_monster_cores() == 25 \
		and coord.get_monster_material_count("material.goblin_ear") == 20 \
		and coord.get_monster_material_count("material.goblin_warlord_crest") == 5


# ==============================================================================
# E23 — PHASE 8D REGRESSION (W1=200, W10=400 SKELETON+DULLAHAN, DAY != WAVE)
# ==============================================================================

func _test_e23_phase8d_wave1_wave10_and_day_ne_wave_regression() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8e_e23", 101)
	var intel1: Dictionary = coord.get_next_wave_intel()
	var tel1: Dictionary = coord.get_wave_debug_telemetry()
	if int(intel1.get("threat_budget", 0)) != 200 or int(tel1.get("threat_budget", 0)) != 200:
		return false
	if str(intel1.get("family", "")) != str(tel1.get("family", "")):
		return false

	# Day != Wave check
	var d_res: Dictionary = coord.next_day()
	if not bool(d_res.get("success", false)) or coord.get_current_day() != 2 or coord.get_current_state().current_wave != 1:
		return false

	# Wave 10 Skeleton + Dullahan
	var w10 = coord.get_phase8d_wave_content(10, 101)
	return w10 != null and int(w10.threat_budget) == 400 and w10.family_id == MonsterTaxonomy.FAMILY_SKELETON and w10.boss_ref == Phase8BMonsterCatalog.ID_BOSS_DULLAHAN


# ==============================================================================
# E24 — PHASE 8C RECRUITMENT & ARCHER RESTRICTION REGRESSION
# ==============================================================================

func _test_e24_phase8c_recruitment_and_archer_restriction_regression() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_8e_e24", 42)
	coord.set_treasury_gold(2000)

	var h1: HeroModel = coord.recruit_hero()
	if h1 == null or h1.hero_id != "hero.aldric" or "Recruit Knight" in h1.hero_name:
		return false
	var lyra: HeroModel = coord.recruit_hero(HeroRole.ARCHER)
	if lyra == null or lyra.hero_id != "hero.lyra":
		return false

	# Lyra Archer restrictions still authoritatively enforced
	if coord.equip_hero("hero.lyra", "PRIMARY", "SWORD"): return false
	if coord.equip_hero("hero.lyra", "PRIMARY", "SPEAR"): return false
	if coord.equip_hero("hero.lyra", "SECONDARY", "SHIELD"): return false
	if coord.equip_hero("hero.lyra", "ARMOR", "HEAVY_ARMOR"): return false
	return coord.equip_hero("hero.lyra", "PRIMARY", "BOW")
