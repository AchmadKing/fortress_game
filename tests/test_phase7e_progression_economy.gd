extends SceneTree

## Test Suite Phase 7E — Fortress & Hero Progression Economy
## Memvalidasi secara komprehensif seluruh Group A–Q:
## - Building Level Model, Upgrade Cost Config, Resource Requirements, Fortress Level Gating
## - Atomic Multi-Resource Upgrade & Rollback, Resource Conservation
## - Fortress / Wall / Gate / Barracks / Blacksmith / Warehouse / Training Facility / Mercenary Guild / Construction Area
## - Capacity Progression (Soldier, Worker, Warehouse, Hero Roster, Housing) & Population Invariant
## - Hero Progression Preservation & Ascension Economy (Canonical Gold + High-Star Provisional Materials)
## - State Locks (PREPARATION, RECOVERY, WAVE_PREVIEW vs BATTLE, RESULT, BOOT, GAME_OVER)
## - Snapshot / Clone Isolation & SaveSnapshotDto Roundtrip
## - Integration (ResourceLedger, Merchant 7D, Construction, Repair, Recruitment, Battle Flow, Debug UI)
## - Determinism & 50-Wave / Full-9-Building Stress

const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const GameController = preload("res://scripts/presentation/controllers/game_controller.gd")
const GameplayStateMachine = preload("res://scripts/application/state_machine/gameplay_state_machine.gd")
const GameStateSnapshot = preload("res://scripts/domain/state/game_state_snapshot.gd")
const SaveSnapshotDto = preload("res://scripts/infrastructure/persistence/save_snapshot_dto.gd")
const ResourceLedger = preload("res://scripts/domain/model/resource_ledger.gd")
const BuildingModel = preload("res://scripts/domain/model/building_model.gd")
const FortressModel = preload("res://scripts/domain/model/fortress_model.gd")
const HeroModel = preload("res://scripts/domain/model/hero_model.gd")
const HeroRole = preload("res://scripts/domain/model/hero_role.gd")
const HeroLifecycleState = preload("res://scripts/domain/model/hero_lifecycle_state.gd")
const EquipmentModel = preload("res://scripts/domain/model/equipment_model.gd")
const ProgressionRules = preload("res://scripts/domain/model/progression_rules.gd")
const PrototypeDebugView = preload("res://scripts/presentation/views/prototype_debug_view.gd")


func _init() -> void:
	print("================================================================")
	print("RUNNING PHASE 7E FORTRESS & HERO PROGRESSION ECONOMY TESTS")
	print("================================================================")

	var passed: int = 0
	var failed: int = 0

	var test_list: Array[Dictionary] = [
		# Group A — Building Level Model
		{"name": "test_a1_building_valid_upgrade_and_max_level", "fn": Callable(self, "_test_a1_building_valid_upgrade_and_max_level")},
		{"name": "test_a2_building_invalid_level_and_unbuilt_rejected", "fn": Callable(self, "_test_a2_building_invalid_level_and_unbuilt_rejected")},
		{"name": "test_a3_building_clone_and_serialization_roundtrip", "fn": Callable(self, "_test_a3_building_clone_and_serialization_roundtrip")},

		# Group B — Upgrade Cost
		{"name": "test_b1_upgrade_costs_levels_1_to_5_progressive", "fn": Callable(self, "_test_b1_upgrade_costs_levels_1_to_5_progressive")},
		{"name": "test_b2_upgrade_cost_deterministic_and_isolated", "fn": Callable(self, "_test_b2_upgrade_cost_deterministic_and_isolated")},
		{"name": "test_b3_upgrade_cost_invalid_target_or_type_empty", "fn": Callable(self, "_test_b3_upgrade_cost_invalid_target_or_type_empty")},
		{"name": "test_b4_fortress_level_requirement_rules", "fn": Callable(self, "_test_b4_fortress_level_requirement_rules")},

		# Group C — Resource Requirements
		{"name": "test_c1_sufficient_and_insufficient_gold_validation", "fn": Callable(self, "_test_c1_sufficient_and_insufficient_gold_validation")},
		{"name": "test_c2_sufficient_and_insufficient_basic_material_validation", "fn": Callable(self, "_test_c2_sufficient_and_insufficient_basic_material_validation")},
		{"name": "test_c3_sufficient_and_insufficient_rare_material_validation", "fn": Callable(self, "_test_c3_sufficient_and_insufficient_rare_material_validation")},
		{"name": "test_c4_fortress_level_gate_blocks_building_exceeding_fortress", "fn": Callable(self, "_test_c4_fortress_level_gate_blocks_building_exceeding_fortress")},

		# Group D — Atomicity & Resource Conservation
		{"name": "test_d1_failed_upgrade_leaves_all_resources_and_state_unchanged", "fn": Callable(self, "_test_d1_failed_upgrade_leaves_all_resources_and_state_unchanged")},
		{"name": "test_d2_upgrade_resource_conservation_exact_math", "fn": Callable(self, "_test_d2_upgrade_resource_conservation_exact_math")},
		{"name": "test_d3_atomic_rollback_on_invalid_building_mutation", "fn": Callable(self, "_test_d3_atomic_rollback_on_invalid_building_mutation")},

		# Group E — Fortress, Wall & Gate Progression
		{"name": "test_e1_valid_fortress_upgrade_increases_hp_armor_tier_housing", "fn": Callable(self, "_test_e1_valid_fortress_upgrade_increases_hp_armor_tier_housing")},
		{"name": "test_e2_fortress_capped_at_max_level_5", "fn": Callable(self, "_test_e2_fortress_capped_at_max_level_5")},
		{"name": "test_e3_wall_and_gate_upgrades_increase_max_hp", "fn": Callable(self, "_test_e3_wall_and_gate_upgrades_increase_max_hp")},
		{"name": "test_e4_fortress_upgrade_preserves_invariants_and_no_combat_regression", "fn": Callable(self, "_test_e4_fortress_upgrade_preserves_invariants_and_no_combat_regression")},

		# Group F — Barracks & Soldier Capacity
		{"name": "test_f1_barracks_upgrade_increases_soldier_capacity", "fn": Callable(self, "_test_f1_barracks_upgrade_increases_soldier_capacity")},
		{"name": "test_f2_soldier_recruitment_enforces_barracks_capacity_and_unlocks", "fn": Callable(self, "_test_f2_soldier_recruitment_enforces_barracks_capacity_and_unlocks")},
		{"name": "test_f3_population_conservation_preserved_across_capacity_upgrades", "fn": Callable(self, "_test_f3_population_conservation_preserved_across_capacity_upgrades")},

		# Group G — Blacksmith
		{"name": "test_g1_blacksmith_level_1_preserves_exact_phase7c_discount", "fn": Callable(self, "_test_g1_blacksmith_level_1_preserves_exact_phase7c_discount")},
		{"name": "test_g2_blacksmith_upgrade_increases_repair_discount_and_max_tier", "fn": Callable(self, "_test_g2_blacksmith_upgrade_increases_repair_discount_and_max_tier")},
		{"name": "test_g3_blacksmith_upgrade_reduces_equipment_repair_cost_deterministically", "fn": Callable(self, "_test_g3_blacksmith_upgrade_reduces_equipment_repair_cost_deterministically")},
		{"name": "test_g4_blacksmith_total_discount_clamped_at_canonical_60_percent", "fn": Callable(self, "_test_g4_blacksmith_total_discount_clamped_at_canonical_60_percent")},

		# Group H — Warehouse
		{"name": "test_h1_warehouse_upgrade_increases_warehouse_capacity", "fn": Callable(self, "_test_h1_warehouse_upgrade_increases_warehouse_capacity")},
		{"name": "test_h2_warehouse_upgrade_preserves_shared_warehouse_conservation", "fn": Callable(self, "_test_h2_warehouse_upgrade_preserves_shared_warehouse_conservation")},

		# Group I — Training Facility
		{"name": "test_i1_training_facility_level_1_gives_40_exp_compat", "fn": Callable(self, "_test_i1_training_facility_level_1_gives_40_exp_compat")},
		{"name": "test_i2_training_facility_upgrade_increases_hero_training_exp", "fn": Callable(self, "_test_i2_training_facility_upgrade_increases_hero_training_exp")},
		{"name": "test_i3_training_facility_preserves_fatigue_and_once_per_wave", "fn": Callable(self, "_test_i3_training_facility_preserves_fatigue_and_once_per_wave")},

		# Group J — Mercenary Guild & Construction Area
		{"name": "test_j1_mercenary_guild_upgrade_increases_hero_roster_capacity", "fn": Callable(self, "_test_j1_mercenary_guild_upgrade_increases_hero_roster_capacity")},
		{"name": "test_j2_hero_recruitment_enforces_guild_cap_and_unlocks_on_upgrade", "fn": Callable(self, "_test_j2_hero_recruitment_enforces_guild_cap_and_unlocks_on_upgrade")},
		{"name": "test_j3_construction_area_upgrade_increases_worker_capacity", "fn": Callable(self, "_test_j3_construction_area_upgrade_increases_worker_capacity")},

		# Group K — Hero Progression Preservation
		{"name": "test_k1_current_star_and_potential_star_remain_distinct", "fn": Callable(self, "_test_k1_current_star_and_potential_star_remain_distinct")},
		{"name": "test_k2_ascension_blocked_at_potential_star", "fn": Callable(self, "_test_k2_ascension_blocked_at_potential_star")},
		{"name": "test_k3_ascension_preserves_exp_fatigue_morale_chemistry_equipment", "fn": Callable(self, "_test_k3_ascension_preserves_exp_fatigue_morale_chemistry_equipment")},
		{"name": "test_k4_dead_hero_ascension_rejected_without_resource_loss", "fn": Callable(self, "_test_k4_dead_hero_ascension_rejected_without_resource_loss")},

		# Group L — Ascension Economy
		{"name": "test_l1_canonical_gold_formula_1_to_3_star_gold_only", "fn": Callable(self, "_test_l1_canonical_gold_formula_1_to_3_star_gold_only")},
		{"name": "test_l2_high_star_ascension_3_to_4_requires_gold_and_rare_material", "fn": Callable(self, "_test_l2_high_star_ascension_3_to_4_requires_gold_and_rare_material")},
		{"name": "test_l3_high_star_ascension_4_to_5_requires_gold_rare_and_core", "fn": Callable(self, "_test_l3_high_star_ascension_4_to_5_requires_gold_rare_and_core")},
		{"name": "test_l4_ascension_insufficient_material_atomic_rollback", "fn": Callable(self, "_test_l4_ascension_insufficient_material_atomic_rollback")},

		# Group M — State Locks
		{"name": "test_m1_preparation_recovery_wave_preview_allow_progression", "fn": Callable(self, "_test_m1_preparation_recovery_wave_preview_allow_progression")},
		{"name": "test_m2_battle_result_boot_reject_building_and_hero_progression", "fn": Callable(self, "_test_m2_battle_result_boot_reject_building_and_hero_progression")},
		{"name": "test_m3_game_over_rejects_building_fortress_and_hero_progression", "fn": Callable(self, "_test_m3_game_over_rejects_building_fortress_and_hero_progression")},

		# Group N — Snapshot / Clone
		{"name": "test_n1_progression_snapshot_deep_copy_isolation", "fn": Callable(self, "_test_n1_progression_snapshot_deep_copy_isolation")},
		{"name": "test_n2_snapshot_and_dto_roundtrip_restores_building_and_capacities", "fn": Callable(self, "_test_n2_snapshot_and_dto_roundtrip_restores_building_and_capacities")},
		{"name": "test_n3_snapshot_restores_fortress_and_hero_star_progression", "fn": Callable(self, "_test_n3_snapshot_restores_fortress_and_hero_star_progression")},

		# Group O — Integration
		{"name": "test_o1_merchant_buy_materials_then_upgrade_fortress_and_barracks", "fn": Callable(self, "_test_o1_merchant_buy_materials_then_upgrade_fortress_and_barracks")},
		{"name": "test_o2_construction_completion_applies_identical_building_effect", "fn": Callable(self, "_test_o2_construction_completion_applies_identical_building_effect")},
		{"name": "test_o3_controller_delegation_and_debug_ui_progression_rendering", "fn": Callable(self, "_test_o3_controller_delegation_and_debug_ui_progression_rendering")},

		# Group P — Determinism
		{"name": "test_p1_deterministic_cost_requirement_and_result_two_coordinators", "fn": Callable(self, "_test_p1_deterministic_cost_requirement_and_result_two_coordinators")},
		{"name": "test_p2_progression_rules_zero_randomness_repeated_queries", "fn": Callable(self, "_test_p2_progression_rules_zero_randomness_repeated_queries")},

		# Group Q — Stress / Boundary
		{"name": "test_q1_full_9_buildings_level_1_to_5_conservation_stress", "fn": Callable(self, "_test_q1_full_9_buildings_level_1_to_5_conservation_stress")},
		{"name": "test_q2_repeated_failed_upgrades_never_corrupt_ledger_or_levels", "fn": Callable(self, "_test_q2_repeated_failed_upgrades_never_corrupt_ledger_or_levels")},
		{"name": "test_q3_50_wave_progression_merchant_combat_economy_stress", "fn": Callable(self, "_test_q3_50_wave_progression_merchant_combat_economy_stress")}
	]

	for t in test_list:
		var ok: bool = false
		var fn: Callable = t["fn"]
		var res = fn.call()
		if res is bool:
			ok = res
		if ok:
			passed += 1
			print("[PASS] %s" % t["name"])
		else:
			failed += 1
			printerr("[FAIL] %s" % t["name"])

	print("================================================================")
	print("PHASE 7E TESTS SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [passed, failed, test_list.size()])
	print("================================================================")

	if failed > 0:
		quit(1)
	else:
		quit(0)


# ==============================================================================
# HELPERS
# ==============================================================================

func _create_session(seed_val: int = 12345) -> Dictionary:
	var coord := GameCoordinator.new()
	var ctrl := GameController.new()
	ctrl.setup(coord)
	coord.start_new_session("test_7e_session", seed_val)
	return {"coordinator": coord, "controller": ctrl}


func _cleanup_session(s: Dictionary) -> void:
	if s.has("controller") and is_instance_valid(s["controller"]):
		s["controller"].free()
	s.clear()


func _grant_abundant_resources(coord: GameCoordinator) -> void:
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 50000)
	coord.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 2000)
	coord.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 200)
	coord.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 100)
	coord.set_resource(ResourceLedger.RESOURCE_MONSTER_MATERIAL, 500)


# ==============================================================================
# GROUP A: BUILDING LEVEL MODEL
# ==============================================================================

func _test_a1_building_valid_upgrade_and_max_level() -> bool:
	var b := BuildingModel.new("barracks", BuildingModel.TYPE_BARRACKS, "Barak Militer", 1, true, 5)
	for expected in range(2, 6):
		if not b.can_upgrade() or not b.upgrade() or b.level != expected:
			return false
	return (not b.can_upgrade()) and (not b.upgrade()) and b.level == 5


func _test_a2_building_invalid_level_and_unbuilt_rejected() -> bool:
	var unbuilt := BuildingModel.new("wh", BuildingModel.TYPE_WAREHOUSE, "Gudang", 1, false, 5)
	var bad_b := BuildingModel.new("x", "NON_EXISTENT", "Bad", 1, true, 5)
	var out_of_range := BuildingModel.new("b1", BuildingModel.TYPE_BARRACKS, "B", 6, true, 5)
	return (not unbuilt.can_upgrade()) and (not unbuilt.upgrade()) and (not bad_b.validate_invariants()) and (not out_of_range.validate_invariants())


func _test_a3_building_clone_and_serialization_roundtrip() -> bool:
	var b := BuildingModel.new("blacksmith", BuildingModel.TYPE_BLACKSMITH, "Pandai Besi", 3, true, 5)
	var cl: BuildingModel = b.clone()
	cl.upgrade()
	var dict: Dictionary = b.to_dictionary()
	var restored: BuildingModel = BuildingModel.from_dictionary(dict)
	return b.level == 3 and cl.level == 4 and restored.level == 3 and restored.building_type == BuildingModel.TYPE_BLACKSMITH


# ==============================================================================
# GROUP B: UPGRADE COST
# ==============================================================================

func _test_b1_upgrade_costs_levels_1_to_5_progressive() -> bool:
	var c12: Dictionary = ProgressionRules.get_building_upgrade_cost(BuildingModel.TYPE_BARRACKS, 1, 5)
	var c23: Dictionary = ProgressionRules.get_building_upgrade_cost(BuildingModel.TYPE_BARRACKS, 2, 5)
	var c34: Dictionary = ProgressionRules.get_building_upgrade_cost(BuildingModel.TYPE_BARRACKS, 3, 5)
	var c45: Dictionary = ProgressionRules.get_building_upgrade_cost(BuildingModel.TYPE_BARRACKS, 4, 5)

	var gold_inc: bool = int(c12["GOLD"]) < int(c23["GOLD"]) and int(c23["GOLD"]) < int(c34["GOLD"]) and int(c34["GOLD"]) < int(c45["GOLD"])
	var basic_inc: bool = int(c12["BASIC_MATERIAL"]) < int(c23["BASIC_MATERIAL"]) and int(c23["BASIC_MATERIAL"]) < int(c34["BASIC_MATERIAL"]) and int(c34["BASIC_MATERIAL"]) < int(c45["BASIC_MATERIAL"])
	var rare_pattern: bool = (not c12.has("RARE_MATERIAL")) and (not c23.has("RARE_MATERIAL")) and int(c34.get("RARE_MATERIAL", 0)) >= 1 and int(c45.get("RARE_MATERIAL", 0)) > int(c34.get("RARE_MATERIAL", 0))
	return gold_inc and basic_inc and rare_pattern


func _test_b2_upgrade_cost_deterministic_and_isolated() -> bool:
	var a: Dictionary = ProgressionRules.get_building_upgrade_cost(BuildingModel.TYPE_FORTRESS, 1, 5)
	var b: Dictionary = ProgressionRules.get_building_upgrade_cost(BuildingModel.TYPE_FORTRESS, 1, 5)
	a["GOLD"] = 99999
	var c: Dictionary = ProgressionRules.get_building_upgrade_cost(BuildingModel.TYPE_FORTRESS, 1, 5)
	return b == c and int(c["GOLD"]) != 99999


func _test_b3_upgrade_cost_invalid_target_or_type_empty() -> bool:
	var c_max: Dictionary = ProgressionRules.get_building_upgrade_cost(BuildingModel.TYPE_BARRACKS, 5, 5)
	var c_zero: Dictionary = ProgressionRules.get_building_upgrade_cost(BuildingModel.TYPE_BARRACKS, 0, 5)
	var c_bad: Dictionary = ProgressionRules.get_building_upgrade_cost("UNKNOWN_BLD", 1, 5)
	return c_max.is_empty() and c_zero.is_empty() and c_bad.is_empty()


func _test_b4_fortress_level_requirement_rules() -> bool:
	var f_ok: bool = ProgressionRules.meets_fortress_requirement(BuildingModel.TYPE_FORTRESS, 2, 1)
	var b_blocked: bool = ProgressionRules.meets_fortress_requirement(BuildingModel.TYPE_BARRACKS, 2, 1)
	var b_allowed: bool = ProgressionRules.meets_fortress_requirement(BuildingModel.TYPE_BARRACKS, 2, 2)
	return f_ok and (not b_blocked) and b_allowed


# ==============================================================================
# GROUP C: RESOURCE REQUIREMENTS
# ==============================================================================

func _test_c1_sufficient_and_insufficient_gold_validation() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	var cost: Dictionary = ProgressionRules.get_building_upgrade_cost(BuildingModel.TYPE_FORTRESS, 1, 5)
	var gold_req: int = int(cost["GOLD"])
	var basic_req: int = int(cost["BASIC_MATERIAL"])

	coord.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, basic_req)
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, gold_req - 1)
	var fail_res: Dictionary = coord.upgrade_building_with_result("fortress_main")

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, gold_req)
	var ok_res: Dictionary = coord.upgrade_building_with_result("fortress_main")

	var ok: bool = (not bool(fail_res["success"])) and fail_res["reason"] == "INSUFFICIENT_GOLD" and bool(ok_res["success"]) and coord.get_fortress_level() == 2
	_cleanup_session(s)
	return ok


func _test_c2_sufficient_and_insufficient_basic_material_validation() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	var cost: Dictionary = ProgressionRules.get_building_upgrade_cost(BuildingModel.TYPE_FORTRESS, 1, 5)
	var gold_req: int = int(cost["GOLD"])
	var basic_req: int = int(cost["BASIC_MATERIAL"])

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, gold_req + 100)
	coord.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, basic_req - 1)
	var fail_res: Dictionary = coord.upgrade_building_with_result("fortress_main")

	coord.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, basic_req)
	var ok_res: Dictionary = coord.upgrade_building_with_result("fortress_main")

	var ok: bool = (not bool(fail_res["success"])) and fail_res["reason"] == "INSUFFICIENT_BASIC_MATERIAL" and bool(ok_res["success"]) and coord.get_basic_materials() == 0
	_cleanup_session(s)
	return ok


func _test_c3_sufficient_and_insufficient_rare_material_validation() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	coord.upgrade_fortress() # Lv 2
	coord.upgrade_fortress() # Lv 3

	var cost34: Dictionary = ProgressionRules.get_building_upgrade_cost(BuildingModel.TYPE_FORTRESS, 3, 5)
	var rare_req: int = int(cost34["RARE_MATERIAL"])
	coord.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, rare_req - 1)
	var fail_res: Dictionary = coord.upgrade_building_with_result("fortress_main")

	coord.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, rare_req)
	var ok_res: Dictionary = coord.upgrade_building_with_result("fortress_main")

	var ok: bool = (not bool(fail_res["success"])) and fail_res["reason"] == "INSUFFICIENT_RARE_MATERIAL" and bool(ok_res["success"]) and coord.get_fortress_level() == 4
	_cleanup_session(s)
	return ok


func _test_c4_fortress_level_gate_blocks_building_exceeding_fortress() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)

	# Fortress masih Lv 1 -> barracks tidak boleh naik ke Lv 2
	var blocked: Dictionary = coord.upgrade_building_with_result("barracks")
	# Naikkan Fortress ke Lv 2 -> barracks kini boleh naik ke Lv 2
	var ok_f: bool = coord.upgrade_fortress()
	var allowed: Dictionary = coord.upgrade_building_with_result("barracks")

	var ok: bool = (not bool(blocked["success"])) and blocked["reason"] == "FORTRESS_LEVEL_REQUIRED" \
		and ok_f and bool(allowed["success"]) and coord.get_building("barracks").level == 2
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP D: ATOMICITY & RESOURCE CONSERVATION
# ==============================================================================

func _test_d1_failed_upgrade_leaves_all_resources_and_state_unchanged() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	coord.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 2) # Kurang dari 5
	coord.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 3)

	var before_res: Dictionary = coord.get_all_resources()
	var before_hp: int = coord._fortress.max_hp
	var before_lvl: int = coord.get_fortress_level()
	var before_cap: int = coord.get_soldier_capacity()

	var ok_up: bool = coord.upgrade_building("fortress_main")

	var ok: bool = (not ok_up) and coord.get_all_resources() == before_res \
		and coord._fortress.max_hp == before_hp \
		and coord.get_fortress_level() == before_lvl \
		and coord.get_soldier_capacity() == before_cap
	_cleanup_session(s)
	return ok


func _test_d2_upgrade_resource_conservation_exact_math() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 1500)
	coord.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 100)
	coord.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 10)

	var total_gold_cost: int = 0
	var total_basic_cost: int = 0
	var total_rare_cost: int = 0

	for step in range(4): # Lv 1 -> 5
		var res: Dictionary = coord.upgrade_building_with_result("fortress_main")
		if not bool(res["success"]):
			_cleanup_session(s)
			return false
		var c: Dictionary = res["costs"]
		total_gold_cost += int(c.get("GOLD", 0))
		total_basic_cost += int(c.get("BASIC_MATERIAL", 0))
		total_rare_cost += int(c.get("RARE_MATERIAL", 0))

	var ok: bool = (1500 == coord.get_resource("GOLD") + total_gold_cost) \
		and (100 == coord.get_basic_materials() + total_basic_cost) \
		and (10 == coord.get_rare_materials() + total_rare_cost) \
		and coord.get_resource("GOLD") == coord._economy.treasury_gold
	_cleanup_session(s)
	return ok


func _test_d3_atomic_rollback_on_invalid_building_mutation() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	var before_res: Dictionary = coord.get_all_resources()

	# Buat gedung tidak terbangun (is_built = false) -> ditolak atomik
	coord.get_building("fortress_main").is_built = false
	var res: Dictionary = coord.upgrade_building_with_result("fortress_main")
	var ok: bool = (not bool(res["success"])) and res["reason"] == "BUILDING_NOT_BUILT" \
		and coord.get_all_resources() == before_res \
		and coord.get_fortress_level() == 1
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP E: FORTRESS, WALL & GATE PROGRESSION
# ==============================================================================

func _test_e1_valid_fortress_upgrade_increases_hp_armor_tier_housing() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)

	var hp_pre: int = coord._fortress.max_hp
	var armor_pre: int = coord._fortress.armor
	var house_pre: int = coord._population.housing_capacity

	var ok_up: bool = coord.upgrade_fortress()
	var ok: bool = ok_up and coord.get_fortress_level() == 2 \
		and coord._fortress.upgrade_tier == 2 \
		and coord._fortress.max_hp == hp_pre + ProgressionRules.PROVISIONAL_FORTRESS_HP_BONUS_PER_LEVEL \
		and coord._fortress.current_hp == hp_pre + ProgressionRules.PROVISIONAL_FORTRESS_HP_BONUS_PER_LEVEL \
		and coord._fortress.armor == armor_pre + ProgressionRules.PROVISIONAL_FORTRESS_ARMOR_BONUS_PER_LEVEL \
		and coord._population.housing_capacity == house_pre + ProgressionRules.PROVISIONAL_FORTRESS_HOUSING_BONUS_PER_LEVEL
	_cleanup_session(s)
	return ok


func _test_e2_fortress_capped_at_max_level_5() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)

	for i in range(4):
		if not coord.upgrade_fortress():
			_cleanup_session(s)
			return false

	var res_before: Dictionary = coord.get_all_resources()
	var can_more: bool = coord.can_upgrade_fortress()
	var fail_res: Dictionary = coord.upgrade_building_with_result("fortress_main")

	var ok: bool = coord.get_fortress_level() == 5 and (not can_more) \
		and (not bool(fail_res["success"])) and fail_res["reason"] == "MAX_LEVEL_REACHED" \
		and coord.get_all_resources() == res_before
	_cleanup_session(s)
	return ok


func _test_e3_wall_and_gate_upgrades_increase_max_hp() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	coord.upgrade_fortress() # Lv 2

	var wall_pre: int = coord._fortress.wall_max_hp

	var ok_w: bool = coord.upgrade_building("wall_outer")
	var ok_g: bool = coord.upgrade_building("gate_main")

	# Wall-only HP: upgrade wall_outer (+150) & gate_main (+100) memperkuat Wall HP tunggal yang sama
	var expected_wall_max: int = wall_pre + ProgressionRules.PROVISIONAL_WALL_HP_BONUS_PER_LEVEL + ProgressionRules.PROVISIONAL_GATE_HP_BONUS_PER_LEVEL
	var ok: bool = ok_w and ok_g \
		and coord._fortress.wall_max_hp == expected_wall_max \
		and coord._fortress.wall_hp == expected_wall_max \
		and coord._fortress.gate_max_hp == expected_wall_max \
		and coord._fortress.gate_hp == expected_wall_max
	_cleanup_session(s)
	return ok


func _test_e4_fortress_upgrade_preserves_invariants_and_no_combat_regression() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	coord.upgrade_fortress()
	coord.upgrade_building("wall_outer")
	coord.upgrade_building("gate_main")

	# Jalankan 1 siklus tempur penuh untuk memastikan tidak merusak combat routing/defeat
	coord.inspect_wave()
	coord.start_battle()
	var b_res: Dictionary = coord.execute_battle(42)
	var ok_proc: bool = coord.proceed_from_result()

	var ok: bool = (not b_res.is_empty()) and ok_proc and coord._fortress.validate_invariants() and coord.get_current_state().current_wave == 2
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP F: BARRACKS & SOLDIER CAPACITY
# ==============================================================================

func _test_f1_barracks_upgrade_increases_soldier_capacity() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)

	var cap1: int = coord.get_soldier_capacity()
	coord.upgrade_fortress() # Lv 2
	coord.upgrade_building("barracks") # Lv 2
	var cap2: int = coord.get_soldier_capacity()
	coord.upgrade_fortress() # Lv 3
	coord.upgrade_building("barracks") # Lv 3
	var cap3: int = coord.get_soldier_capacity()

	_cleanup_session(s)
	return cap1 == 18 and cap2 == 28 and cap3 == 40 and cap1 < cap2 and cap2 < cap3


func _test_f2_soldier_recruitment_enforces_barracks_capacity_and_unlocks() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)

	# Pastikan tersedia banyak sipil (30 sipil, 6 serdadu starter -> total serdadu cap Lv 1 = 18)
	coord._population.civilians = 30
	var ok_fill: bool = coord.recruit_soldier("SWORDSMAN", 12) # 6 + 12 = 18 (penuh)
	var blocked_over: bool = coord.recruit_soldier("SWORDSMAN", 1) # Melebihi 18 -> ditolak

	# Upgrade Fortress + Barracks ke Lv 2 (cap = 28) -> kini berhasil rekrut lagi
	coord.upgrade_fortress()
	coord.upgrade_building("barracks")
	var ok_after: bool = coord.recruit_soldier("SWORDSMAN", 5) # 18 + 5 = 23 <= 28

	var ok: bool = ok_fill and (not blocked_over) and ok_after and coord._population.get_total_soldiers() == 23
	_cleanup_session(s)
	return ok


func _test_f3_population_conservation_preserved_across_capacity_upgrades() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	var total_before: int = coord._population.get_total_population()

	coord.upgrade_fortress()
	coord.upgrade_building("barracks")
	coord.recruit_soldier("ARCHER", 3)
	coord.convert_civilian_to_worker(2)

	var pop = coord._population
	var total_after: int = pop.civilians + pop.workers + pop.get_total_soldiers()
	_cleanup_session(s)
	return total_after == total_before and pop.validate_invariants()


# ==============================================================================
# GROUP G: BLACKSMITH
# ==============================================================================

func _test_g1_blacksmith_level_1_preserves_exact_phase7c_discount() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.allocate_workers(0, 2, 0) # 2 blacksmith workers -> 24%
	var disc: float = coord.get_blacksmith_discount()
	_cleanup_session(s)
	return is_equal_approx(disc, 0.24)


func _test_g2_blacksmith_upgrade_increases_repair_discount_and_max_tier() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	coord.allocate_workers(0, 2, 0) # 24% base

	var disc1: float = coord.get_blacksmith_discount()
	var tier1: int = coord.get_blacksmith_max_tier()

	coord.upgrade_fortress()
	coord.upgrade_building("blacksmith") # Lv 2 -> +5% = 29%
	var disc2: float = coord.get_blacksmith_discount()
	var tier2: int = coord.get_blacksmith_max_tier()

	_cleanup_session(s)
	return tier1 == 1 and tier2 == 2 and is_equal_approx(disc1, 0.24) and is_equal_approx(disc2, 0.29)


func _test_g3_blacksmith_upgrade_reduces_equipment_repair_cost_deterministically() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	# Tier 5 (4.50 exact binary float): Missing 50 * 4.50 = 225 Gold at Lv 1 (0 workers)
	coord._warehouse.append(EquipmentModel.new("SWORD", 5, 50, 1))

	var cost_lv1: int = coord.get_equipment_repair_cost("SWORD", 1)
	coord.upgrade_fortress()
	coord.upgrade_building("blacksmith") # Lv 2 -> 5% discount -> ceil(225 * 0.95) = ceil(213.75) = 214
	var cost_lv2: int = coord.get_equipment_repair_cost("SWORD", 1)
	var ok_rep: bool = coord.repair_equipment("SWORD", 1)

	_cleanup_session(s)
	return cost_lv1 == 225 and cost_lv2 == 214 and cost_lv2 < cost_lv1 and ok_rep


func _test_g4_blacksmith_total_discount_clamped_at_canonical_60_percent() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	# Upgrade Fortress & Blacksmith ke Lv 5 (+20% level bonus)
	for i in range(4):
		coord.upgrade_fortress()
		coord.upgrade_building("blacksmith")
	# Alokasikan 5 blacksmith worker (+60% worker discount -> 60% + 20% = 80%, WAJIB clamped ke 60%)
	coord.allocate_workers(0, 5, 0)
	var eff_disc: float = coord.get_blacksmith_discount()

	# Tier 5 (4.50): Missing 50 * 4.50 = 225 Gold; pada cap 60% -> ceil(225 * 0.40) = 90 Gold (TIDAK boleh < 90)
	coord._warehouse.append(EquipmentModel.new("SWORD", 5, 50, 1))
	var rep_cost: int = coord.get_equipment_repair_cost("SWORD", 1)

	_cleanup_session(s)
	return is_equal_approx(eff_disc, 0.60) and eff_disc <= 0.6001 and rep_cost == 90


# ==============================================================================
# GROUP H: WAREHOUSE
# ==============================================================================

func _test_h1_warehouse_upgrade_increases_warehouse_capacity() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)

	var cap1: int = coord.get_warehouse_capacity()
	coord.upgrade_fortress()
	coord.upgrade_building("warehouse")
	var cap2: int = coord.get_warehouse_capacity()

	_cleanup_session(s)
	return cap1 == 100 and cap2 == 150 and cap2 > cap1


func _test_h2_warehouse_upgrade_preserves_shared_warehouse_conservation() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	var swords_before: int = coord.get_total_owned_stock("SWORD")
	var used_before: int = coord.get_warehouse_used_capacity()

	coord.upgrade_fortress()
	coord.upgrade_building("warehouse")

	var ok: bool = coord.get_total_owned_stock("SWORD") == swords_before and coord.get_warehouse_used_capacity() == used_before
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP I: TRAINING FACILITY
# ==============================================================================

func _test_i1_training_facility_level_1_gives_40_exp_compat() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	var alder: HeroModel = coord.get_hero("hero_alder")
	var exp_before: int = alder.current_exp

	var ok: bool = coord.train_hero("hero_alder")
	var gained: int = alder.current_exp - exp_before
	_cleanup_session(s)
	return ok and coord.get_training_exp_yield() == 40 and gained == 40


func _test_i2_training_facility_upgrade_increases_hero_training_exp() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	coord.upgrade_fortress() # Lv 2
	coord.upgrade_building("training_facility") # Lv 2 -> 50 EXP
	coord.upgrade_fortress() # Lv 3
	coord.upgrade_building("training_facility") # Lv 3 -> 60 EXP

	var alder: HeroModel = coord.get_hero("hero_alder")
	var exp_before: int = alder.current_exp
	var ok: bool = coord.train_hero("hero_alder")
	var gained: int = alder.current_exp - exp_before
	_cleanup_session(s)
	return ok and coord.get_training_exp_yield() == 60 and gained == 60


func _test_i3_training_facility_preserves_fatigue_and_once_per_wave() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	coord.upgrade_fortress()
	coord.upgrade_building("training_facility")

	var alder: HeroModel = coord.get_hero("hero_alder")
	var fat_before: int = alder.fatigue
	var first_ok: bool = coord.train_hero("hero_alder")
	var second_fail: bool = coord.train_hero("hero_alder") # Ditolak 1x/wave
	var ok: bool = first_ok and (not second_fail) and alder.fatigue == fat_before + 15
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP J: MERCENARY GUILD & CONSTRUCTION AREA
# ==============================================================================

func _test_j1_mercenary_guild_upgrade_increases_hero_roster_capacity() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)

	var cap1: int = coord.get_hero_roster_capacity()
	coord.upgrade_fortress()
	coord.upgrade_building("mercenary_guild")
	var cap2: int = coord.get_hero_roster_capacity()

	_cleanup_session(s)
	return cap1 == 6 and cap2 == 8 and cap2 > cap1


func _test_j2_hero_recruitment_enforces_guild_cap_and_unlocks_on_upgrade() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)

	# Starter 2 hero; rekrut 4 hero konten Phase 8C -> mencapai cap Lv 1 = 6
	var roles_to_fill := [HeroRole.KNIGHT, HeroRole.KNIGHT, HeroRole.ARCHER, HeroRole.ARCHER]
	for r in roles_to_fill:
		if coord.recruit_hero(r) == null:
			_cleanup_session(s)
			return false

	# Rekrut hero ke-7 harus ditolak saat guild masih Lv 1
	var blocked_can: bool = coord.can_recruit_hero()
	var blocked_hero = coord.recruit_hero(HeroRole.MAGE)

	# Upgrade Fortress & Mercenary Guild ke Lv 2 (cap = 8) -> rekrut ke-7 berhasil (500 Gold kanonikal)
	coord.upgrade_fortress()
	coord.upgrade_building("mercenary_guild")
	var gold_before: int = coord.get_resource("GOLD")
	var h7 = coord.recruit_hero(HeroRole.MAGE)
	var gold_after: int = coord.get_resource("GOLD")

	var ok: bool = (not blocked_can) and blocked_hero == null and h7 != null and gold_after == gold_before - 500 and coord.get_living_hero_count() == 7
	_cleanup_session(s)
	return ok


func _test_j3_construction_area_upgrade_increases_worker_capacity() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)

	var cap1: int = coord.get_worker_capacity() # 18
	coord._population.civilians = 30
	var ok_fill: bool = coord.convert_civilian_to_worker(18)
	var blocked_over: bool = coord.convert_civilian_to_worker(1)

	coord.upgrade_fortress()
	coord.upgrade_building("construction_area") # Lv 2 -> 24
	var cap2: int = coord.get_worker_capacity()
	var ok_after: bool = coord.convert_civilian_to_worker(4)

	var ok: bool = cap1 == 18 and cap2 == 24 and ok_fill and (not blocked_over) and ok_after and coord._population.workers == 22
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP K: HERO PROGRESSION PRESERVATION
# ==============================================================================

func _test_k1_current_star_and_potential_star_remain_distinct() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	var alder: HeroModel = coord.get_hero("hero_alder") # 1★ / 4★
	alder.level = 10
	coord.ascend_hero("hero_alder")
	var ok: bool = alder.current_star == 2 and alder.potential_star == 4 and alder.get_level_cap() == 20
	_cleanup_session(s)
	return ok


func _test_k2_ascension_blocked_at_potential_star() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	var h := HeroModel.new("h_cap", "Cap Hero", 3, 3, HeroRole.MAGE, HeroLifecycleState.ROSTER_ACTIVE)
	h.level = 30
	coord.add_hero(h)

	var res_before: Dictionary = coord.get_all_resources()
	var res: Dictionary = coord.ascend_hero_with_result("h_cap")
	var ok: bool = (not bool(res["success"])) and res["reason"] == "MAX_POTENTIAL_STAR" and h.current_star == 3 and coord.get_all_resources() == res_before
	_cleanup_session(s)
	return ok


func _test_k3_ascension_preserves_exp_fatigue_morale_chemistry_equipment() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	var alder: HeroModel = coord.get_hero("hero_alder")
	alder.level = 10
	alder.current_exp = 123
	alder.fatigue = 25
	alder.morale = 115
	alder.add_chemistry("hero_lyra", 12)
	coord.equip_hero("hero_alder", "PRIMARY", "SWORD")

	var ok_asc: bool = coord.ascend_hero("hero_alder")
	var ok: bool = ok_asc and alder.current_star == 2 and alder.current_exp == 123 \
		and alder.fatigue == 25 and alder.morale == 115 \
		and alder.get_chemistry_with("hero_lyra") == 12 and alder.has_equipment("PRIMARY")
	_cleanup_session(s)
	return ok


func _test_k4_dead_hero_ascension_rejected_without_resource_loss() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	var alder: HeroModel = coord.get_hero("hero_alder")
	alder.level = 10
	alder.mark_dead()

	var before_res: Dictionary = coord.get_all_resources()
	var res: Dictionary = coord.ascend_hero_with_result("hero_alder")
	var ok: bool = (not bool(res["success"])) and res["reason"] == "HERO_DEAD" and coord.get_all_resources() == before_res
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP L: ASCENSION ECONOMY
# ==============================================================================

func _test_l1_canonical_gold_formula_1_to_3_star_gold_only() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	coord.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 0)
	coord.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 0)

	var alder: HeroModel = coord.get_hero("hero_alder") # 1★ / 4★
	alder.level = 10
	var ok1: bool = coord.ascend_hero("hero_alder") # 150 G -> sisa 350
	alder.level = 20
	var ok2: bool = coord.ascend_hero("hero_alder") # 300 G -> sisa 50

	var ok: bool = ok1 and ok2 and alder.current_star == 3 and coord.get_resource("GOLD") == 50
	_cleanup_session(s)
	return ok


func _test_l2_high_star_ascension_3_to_4_requires_gold_and_rare_material() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	var h := HeroModel.new("h_star3", "Veteran", 3, 5, HeroRole.KNIGHT, HeroLifecycleState.ROSTER_ACTIVE)
	h.level = 30
	coord.add_hero(h)

	# Gold cukup (450) tapi Rare Material 0 -> ditolak
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	coord.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 0)
	var fail_res: Dictionary = coord.ascend_hero_with_result("h_star3")

	# Beri 1 Rare Material -> berhasil (450 G + 1 Rare)
	coord.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 1)
	var ok_res: Dictionary = coord.ascend_hero_with_result("h_star3")

	var ok: bool = (not bool(fail_res["success"])) and fail_res["reason"] == "INSUFFICIENT_MATERIAL" \
		and bool(ok_res["success"]) and h.current_star == 4 \
		and coord.get_resource("GOLD") == 50 and coord.get_rare_materials() == 0
	_cleanup_session(s)
	return ok


func _test_l3_high_star_ascension_4_to_5_requires_gold_rare_and_core() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	var h := HeroModel.new("h_star4", "Legend", 4, 5, HeroRole.ARCHER, HeroLifecycleState.ROSTER_ACTIVE)
	h.level = 40
	coord.add_hero(h)

	# 4★ -> 5★ butuh 600 G + 2 Rare Material + 1 Monster Core
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 700)
	coord.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 2)
	coord.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 0)
	var fail_core: Dictionary = coord.ascend_hero_with_result("h_star4")

	coord.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 1)
	var ok_res: Dictionary = coord.ascend_hero_with_result("h_star4")

	var ok: bool = (not bool(fail_core["success"])) and fail_core["reason"] == "INSUFFICIENT_MATERIAL" \
		and bool(ok_res["success"]) and h.current_star == 5 \
		and coord.get_resource("GOLD") == 100 and coord.get_rare_materials() == 0 and coord.get_monster_cores() == 0
	_cleanup_session(s)
	return ok


func _test_l4_ascension_insufficient_material_atomic_rollback() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	var h := HeroModel.new("h_rb", "RB Hero", 4, 5, HeroRole.PRIEST, HeroLifecycleState.ROSTER_ACTIVE)
	h.level = 40
	coord.add_hero(h)

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 600)
	coord.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 1) # Butuh 2
	coord.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 5)
	var before_res: Dictionary = coord.get_all_resources()

	var ok_asc: bool = coord.ascend_hero("h_rb")
	var ok: bool = (not ok_asc) and h.current_star == 4 and coord.get_all_resources() == before_res
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP M: STATE LOCKS
# ==============================================================================

func _test_m1_preparation_recovery_wave_preview_allow_progression() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)

	# PREPARATION -> upgrade fortress Lv 2
	var ok_prep: bool = coord.upgrade_fortress()

	# WAVE_PREVIEW -> upgrade barracks Lv 2
	coord.inspect_wave()
	var ok_preview: bool = coord.upgrade_building("barracks")

	# RECOVERY -> upgrade warehouse Lv 2
	coord.get_state_machine().reset(GameplayStateMachine.STATE_RECOVERY)
	var ok_rec: bool = coord.upgrade_building("warehouse")

	_cleanup_session(s)
	return ok_prep and ok_preview and ok_rec and coord.get_fortress_level() == 2 and coord.get_building("barracks").level == 2 and coord.get_building("warehouse").level == 2


func _test_m2_battle_result_boot_reject_building_and_hero_progression() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	var alder: HeroModel = coord.get_hero("hero_alder")
	alder.level = 10
	var before_res: Dictionary = coord.get_all_resources()

	# BATTLE
	coord.inspect_wave()
	coord.start_battle()
	var b_up: bool = coord.upgrade_fortress()
	var b_asc: bool = coord.ascend_hero("hero_alder")

	# RESULT
	coord.get_state_machine().reset(GameplayStateMachine.STATE_RESULT)
	var r_up: bool = coord.upgrade_fortress()
	var r_asc: bool = coord.ascend_hero("hero_alder")

	# BOOT
	coord.get_state_machine().reset(GameplayStateMachine.STATE_BOOT)
	var bt_up: bool = coord.upgrade_fortress()
	var bt_asc: bool = coord.ascend_hero("hero_alder")

	var ok: bool = (not b_up) and (not b_asc) and (not r_up) and (not r_asc) and (not bt_up) and (not bt_asc) \
		and coord.get_all_resources() == before_res and coord.get_fortress_level() == 1 and alder.current_star == 1
	_cleanup_session(s)
	return ok


func _test_m3_game_over_rejects_building_fortress_and_hero_progression() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	var alder: HeroModel = coord.get_hero("hero_alder")
	alder.level = 10
	var before_res: Dictionary = coord.get_all_resources()

	coord.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	var res_f: Dictionary = coord.upgrade_building_with_result("fortress_main")
	var res_h: Dictionary = coord.ascend_hero_with_result("hero_alder")
	var ok_c: bool = coord.start_construction("barracks", 50, 100)

	var ok: bool = (not bool(res_f["success"])) and res_f["reason"] == "GAME_OVER_LOCKED" \
		and (not bool(res_h["success"])) and res_h["reason"] == "GAME_OVER_LOCKED" \
		and (not ok_c) and coord.get_all_resources() == before_res
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP N: SNAPSHOT / CLONE
# ==============================================================================

func _test_n1_progression_snapshot_deep_copy_isolation() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	coord.upgrade_fortress()

	var snap1: GameStateSnapshot = coord.get_current_state()
	var snap1_clone: GameStateSnapshot = snap1.clone()
	snap1_clone.progression_data["fortress_level"] = 99
	snap1_clone.buildings_data[0]["level"] = 99

	var ok: bool = int(snap1.progression_data.get("fortress_level", 0)) == 2 \
		and coord.get_fortress_level() == 2 \
		and int(coord.get_current_state().progression_data.get("fortress_level", 0)) == 2
	_cleanup_session(s)
	return ok


func _test_n2_snapshot_and_dto_roundtrip_restores_building_and_capacities() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	coord.upgrade_fortress() # Lv 2
	coord.upgrade_building("barracks") # Lv 2 -> sol cap 25
	coord.upgrade_building("warehouse") # Lv 2 -> wh cap 150
	coord.upgrade_building("mercenary_guild") # Lv 2 -> hero cap 8

	var snap: GameStateSnapshot = coord.get_current_state()
	var dto: SaveSnapshotDto = SaveSnapshotDto.from_snapshot(snap)
	var restored_snap: GameStateSnapshot = SaveSnapshotDto.deserialize(dto.serialize()).to_snapshot()
	var restored_coord := GameCoordinator.new(restored_snap)

	var ok: bool = restored_coord.get_fortress_level() == 2 \
		and restored_coord.get_soldier_capacity() == 28 \
		and restored_coord.get_warehouse_capacity() == 150 \
		and restored_coord.get_hero_roster_capacity() == 8
	_cleanup_session(s)
	return ok


func _test_n3_snapshot_restores_fortress_and_hero_star_progression() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	coord.upgrade_fortress() # max_hp 1250, armor 50, housing 40
	var alder: HeroModel = coord.get_hero("hero_alder")
	alder.level = 10
	coord.ascend_hero("hero_alder") # 2★

	var snap: GameStateSnapshot = coord.get_current_state()
	var restored_snap: GameStateSnapshot = GameStateSnapshot.from_dictionary(snap.to_dictionary())
	var restored_coord := GameCoordinator.new(restored_snap)

	var ok: bool = restored_coord._fortress.max_hp == 1250 \
		and restored_coord._fortress.armor == 50 \
		and restored_coord._population.housing_capacity == 40 \
		and restored_coord.get_hero("hero_alder").current_star == 2
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP O: INTEGRATION
# ==============================================================================

func _test_o1_merchant_buy_materials_then_upgrade_fortress_and_barracks() -> bool:
	var s := _create_session(777)
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)

	# Beli >= 10 Basic Material dari Merchant Phase 7D
	var bought: int = 0
	for slot in coord.get_merchant_inventory():
		if str(slot["resource_type"]) == ResourceLedger.RESOURCE_BASIC_MATERIAL:
			var need: int = mini(int(slot["stock_quantity"]), 10 - bought)
			if need > 0:
				var r: Dictionary = coord.purchase_merchant_item(str(slot["slot_id"]), need)
				if bool(r["success"]):
					bought += need
		if bought >= 10:
			break

	# Gunakan material hasil belanja Merchant untuk upgrade Fortress & Barracks ke Lv 2
	var ok_f: bool = coord.upgrade_fortress()
	var ok_b: bool = coord.upgrade_building("barracks")
	var ok: bool = bought >= 10 and ok_f and ok_b and coord.get_fortress_level() == 2 and coord.get_soldier_capacity() == 28
	_cleanup_session(s)
	return ok


func _test_o2_construction_completion_applies_identical_building_effect() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 200)
	coord.allocate_workers(0, 0, 2)

	var hp_pre: int = coord._fortress.max_hp
	var ok_start: bool = coord.start_construction("fortress_main", 50, 100)
	var ok_adv: bool = coord.advance_construction(100)

	var ok: bool = ok_start and ok_adv and coord.get_fortress_level() == 2 \
		and coord._fortress.max_hp == hp_pre + ProgressionRules.PROVISIONAL_FORTRESS_HP_BONUS_PER_LEVEL
	_cleanup_session(s)
	return ok


func _test_o3_controller_delegation_and_debug_ui_progression_rendering() -> bool:
	var scene_res: PackedScene = load("res://scenes/prototype/main_prototype.tscn")
	if scene_res == null:
		return false
	var instance: Node = scene_res.instantiate()
	root.add_child(instance)
	instance.setup_session()

	var coord: GameCoordinator = instance.coordinator
	var ctrl: GameController = instance.controller
	var view: PrototypeDebugView = instance.debug_view
	_grant_abundant_resources(coord)

	var prev_f: Dictionary = ctrl.get_building_upgrade_preview("fortress_main")
	var ok_up: bool = ctrl.upgrade_fortress()
	var summary: Dictionary = ctrl.get_progression_summary()
	var econ_txt: String = view.get_economy_summary_text()
	var has_cap_ui: bool = ("POPULATION:" in econ_txt) and ("SOLDIERS:" in econ_txt) and ("WORKERS:" in econ_txt)

	instance.queue_free()
	return bool(prev_f["can_upgrade"]) and ok_up and int(summary["fortress_level"]) == 2 and has_cap_ui


# ==============================================================================
# GROUP P: DETERMINISM
# ==============================================================================

func _test_p1_deterministic_cost_requirement_and_result_two_coordinators() -> bool:
	var s1 := _create_session(555)
	var s2 := _create_session(555)
	var c1: GameCoordinator = s1["coordinator"]
	var c2: GameCoordinator = s2["coordinator"]
	_grant_abundant_resources(c1)
	_grant_abundant_resources(c2)

	var seq: Array[String] = ["fortress_main", "barracks", "wall_outer", "gate_main", "blacksmith", "fortress_main", "training_facility"]
	for bid in seq:
		var r1: Dictionary = c1.upgrade_building_with_result(bid)
		var r2: Dictionary = c2.upgrade_building_with_result(bid)
		if r1 != r2:
			_cleanup_session(s1)
			_cleanup_session(s2)
			return false

	var same_summary: bool = c1.get_progression_summary() == c2.get_progression_summary()
	var same_res: bool = c1.get_all_resources() == c2.get_all_resources()
	_cleanup_session(s1)
	_cleanup_session(s2)
	return same_summary and same_res


func _test_p2_progression_rules_zero_randomness_repeated_queries() -> bool:
	var first_cost: Dictionary = ProgressionRules.get_building_upgrade_cost(BuildingModel.TYPE_WAREHOUSE, 3, 5)
	var first_eff: Dictionary = ProgressionRules.get_building_level_effect(BuildingModel.TYPE_BARRACKS, 4)
	var first_asc: Dictionary = ProgressionRules.get_hero_ascension_total_cost(4)
	for i in range(20):
		if ProgressionRules.get_building_upgrade_cost(BuildingModel.TYPE_WAREHOUSE, 3, 5) != first_cost:
			return false
		if ProgressionRules.get_building_level_effect(BuildingModel.TYPE_BARRACKS, 4) != first_eff:
			return false
		if ProgressionRules.get_hero_ascension_total_cost(4) != first_asc:
			return false
	return true


# ==============================================================================
# GROUP Q: STRESS / BOUNDARY
# ==============================================================================

func _test_q1_full_9_buildings_level_1_to_5_conservation_stress() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	_grant_abundant_resources(coord)
	var init_gold: int = coord.get_resource("GOLD")
	var init_basic: int = coord.get_basic_materials()
	var init_rare: int = coord.get_rare_materials()

	var spent_gold: int = 0
	var spent_basic: int = 0
	var spent_rare: int = 0

	# 1. Naikkan fortress_main ke Lv 5 dahulu, lalu seluruh 8 gedung lain ke Lv 5 (total 36 upgrade)
	var ids: Array[String] = [
		"fortress_main", "wall_outer", "gate_main", "barracks",
		"blacksmith", "warehouse", "training_facility", "mercenary_guild", "construction_area"
	]
	for bid in ids:
		for step in range(4):
			var r: Dictionary = coord.upgrade_building_with_result(bid)
			if not bool(r["success"]):
				_cleanup_session(s)
				return false
			var c: Dictionary = r["costs"]
			spent_gold += int(c.get("GOLD", 0))
			spent_basic += int(c.get("BASIC_MATERIAL", 0))
			spent_rare += int(c.get("RARE_MATERIAL", 0))
		if coord.get_building(bid).level != 5:
			_cleanup_session(s)
			return false

	var ok: bool = (init_gold == coord.get_resource("GOLD") + spent_gold) \
		and (init_basic == coord.get_basic_materials() + spent_basic) \
		and (init_rare == coord.get_rare_materials() + spent_rare) \
		and coord.get_soldier_capacity() == 75 \
		and coord.get_warehouse_capacity() == 400 \
		and coord.get_worker_capacity() == 55 \
		and coord.get_hero_roster_capacity() == 15 \
		and coord.get_training_exp_yield() == 80
	_cleanup_session(s)
	return ok


func _test_q2_repeated_failed_upgrades_never_corrupt_ledger_or_levels() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 10)
	coord.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 0)
	coord.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 0)
	var before_res: Dictionary = coord.get_all_resources()

	for i in range(30):
		if coord.upgrade_building("fortress_main"):
			_cleanup_session(s)
			return false
		if coord.upgrade_building("barracks"):
			_cleanup_session(s)
			return false
		if coord.upgrade_building("non_existent"):
			_cleanup_session(s)
			return false

	var ok: bool = coord.get_all_resources() == before_res and coord.get_fortress_level() == 1 and coord.get_building("barracks").level == 1
	_cleanup_session(s)
	return ok


func _test_q3_50_wave_progression_merchant_combat_economy_stress() -> bool:
	var s := _create_session(2026)
	var coord: GameCoordinator = s["coordinator"]
	coord.assign_hero_to_party("hero_alder", "party_1")
	coord._population.soldiers["SWORDSMAN"] = 60
	coord._population.soldiers["ARCHER"] = 60
	coord._population.soldiers["SHIELD_INFANTRY"] = 40
	coord._fortress.armor = 500
	coord._fortress.max_hp = 5000
	coord._fortress.current_hp = 5000

	for wave in range(1, 51):
		# Beli material dari merchant bila kas berlebih
		if coord.get_resource("GOLD") >= 250:
			for slot in coord.get_merchant_inventory():
				if coord.can_purchase_merchant_item(str(slot["slot_id"]), 1):
					coord.purchase_merchant_item(str(slot["slot_id"]), 1)
					break

		# Coba upgrade bangunan bila mampu
		if coord.can_upgrade_fortress():
			coord.upgrade_fortress()
		elif coord.can_upgrade_building("barracks"):
			coord.upgrade_building("barracks")
		elif coord.can_upgrade_building("blacksmith"):
			coord.upgrade_building("blacksmith")

		# Coba ascend hero bila memenuhi syarat
		if coord.can_ascend_hero("hero_alder"):
			coord.ascend_hero("hero_alder")

		# Pertahankan survival selama 50 wave stress
		var alder: HeroModel = coord.get_hero("hero_alder")
		if alder != null and alder.is_alive:
			alder.fatigue = 0
			alder.base_def = 500

		coord.inspect_wave()
		coord.start_battle()
		coord.execute_battle(wave * 19)
		coord._fortress.current_hp = coord._fortress.max_hp
		if not coord.proceed_from_result():
			_cleanup_session(s)
			return false

		# Cek invarian ketat di setiap gelombang
		if not coord.get_resource_ledger().validate_invariants():
			_cleanup_session(s)
			return false
		if coord.get_resource("GOLD") != coord._economy.treasury_gold:
			_cleanup_session(s)
			return false
		if not coord._fortress.validate_invariants() or not coord._population.validate_invariants():
			_cleanup_session(s)
			return false

	var ok: bool = coord.get_current_state().current_wave == 51 and coord.get_fortress_level() >= 2
	_cleanup_session(s)
	return ok
