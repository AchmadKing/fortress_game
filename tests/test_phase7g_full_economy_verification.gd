extends SceneTree

## Phase 7G — Full Economy Verification & Phase 7 Exit Gate Test Suite
## Memverifikasi seluruh kontrak, invarian konservasi, integrasi lintas sistem,
## matriks state lock, determinisme, simulasi stres 50 gelombang, kewarasan ekonomi,
## dan regresi UX untuk penutupan resmi Phase 7.

const ResourceLedger = preload("res://scripts/domain/model/resource_ledger.gd")
const MerchantModel = preload("res://scripts/domain/model/merchant_model.gd")
const ProgressionRules = preload("res://scripts/domain/model/progression_rules.gd")
const BuildingModel = preload("res://scripts/domain/model/building_model.gd")
const EquipmentModel = preload("res://scripts/domain/model/equipment_model.gd")
const HeroModel = preload("res://scripts/domain/model/hero_model.gd")
const HeroRole = preload("res://scripts/domain/model/hero_role.gd")
const HeroLifecycleState = preload("res://scripts/domain/model/hero_lifecycle_state.gd")
const PopulationModel = preload("res://scripts/domain/model/population_model.gd")
const FortressModel = preload("res://scripts/domain/model/fortress_model.gd")
const EconomyManager = preload("res://scripts/simulation/economy_manager.gd")
const CombatEngine = preload("res://scripts/simulation/combat_engine.gd")
const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const GameController = preload("res://scripts/presentation/controllers/game_controller.gd")
const GameplayStateMachine = preload("res://scripts/application/state_machine/gameplay_state_machine.gd")
const GameStateSnapshot = preload("res://scripts/domain/state/game_state_snapshot.gd")
const PrototypeDebugView = preload("res://scripts/presentation/views/prototype_debug_view.gd")

const PROTOTYPE_SCENE_PATH := "res://scenes/prototype/main_prototype.tscn"
const ALL_EQ_TYPES := ["SWORD", "SHIELD", "SPEAR", "BOW", "HEAVY_ARMOR"]

var _passed: int = 0
var _failed: int = 0
var _stress_cache_a: Dictionary = {}
var _stress_cache_b: Dictionary = {}


func _init() -> void:
	print("================================================================")
	print("RUNNING PHASE 7G FULL ECONOMY VERIFICATION & EXIT GATE TESTS")
	print("================================================================")

	# GROUP A: RESOURCE CONSERVATION (12)
	_run_test("test_a01_gold_never_negative", _test_a01_gold_never_negative)
	_run_test("test_a02_monster_core_never_negative", _test_a02_monster_core_never_negative)
	_run_test("test_a03_monster_material_never_negative", _test_a03_monster_material_never_negative)
	_run_test("test_a04_basic_material_never_negative", _test_a04_basic_material_never_negative)
	_run_test("test_a05_rare_material_never_negative", _test_a05_rare_material_never_negative)
	_run_test("test_a06_atomic_multi_resource_spend_succeeds_completely", _test_a06_atomic_multi_resource_spend_succeeds_completely)
	_run_test("test_a07_atomic_multi_resource_spend_fails_when_one_insufficient", _test_a07_atomic_multi_resource_spend_fails_when_one_insufficient)
	_run_test("test_a08_failed_transactions_rollback_all_resources", _test_a08_failed_transactions_rollback_all_resources)
	_run_test("test_a09_resource_ledger_clone_is_independent", _test_a09_resource_ledger_clone_is_independent)
	_run_test("test_a10_snapshot_mutation_cannot_mutate_authoritative_ledger", _test_a10_snapshot_mutation_cannot_mutate_authoritative_ledger)
	_run_test("test_a11_resource_conservation_across_reward_merchant_upgrade_ascension", _test_a11_resource_conservation_across_reward_merchant_upgrade_ascension)
	_run_test("test_a12_resource_conservation_across_repair_construction_upkeep", _test_a12_resource_conservation_across_repair_construction_upkeep)

	# GROUP B: POPULATION CONSERVATION (8)
	_run_test("test_b01_population_invariant_initial_and_recruitment", _test_b01_population_invariant_initial_and_recruitment)
	_run_test("test_b02_population_invariant_worker_conversion_and_reassignment", _test_b02_population_invariant_worker_conversion_and_reassignment)
	_run_test("test_b03_population_invariant_soldier_deployment_and_cancel", _test_b03_population_invariant_soldier_deployment_and_cancel)
	_run_test("test_b04_population_invariant_soldier_casualties_permanent", _test_b04_population_invariant_soldier_casualties_permanent)
	_run_test("test_b05_population_invariant_across_recovery_growth", _test_b05_population_invariant_across_recovery_growth)
	_run_test("test_b06_hero_recruitment_does_not_corrupt_population", _test_b06_hero_recruitment_does_not_corrupt_population)
	_run_test("test_b07_mercenary_hire_does_not_consume_civilian_or_soldier_population", _test_b07_mercenary_hire_does_not_consume_civilian_or_soldier_population)
	_run_test("test_b08_population_invariant_multi_wave_stress", _test_b08_population_invariant_multi_wave_stress)

	# GROUP C: SHARED WAREHOUSE CONSERVATION (9)
	_run_test("test_c01_warehouse_invariant_initial_state", _test_c01_warehouse_invariant_initial_state)
	_run_test("test_c02_warehouse_invariant_soldier_deployment_reservation", _test_c02_warehouse_invariant_soldier_deployment_reservation)
	_run_test("test_c03_warehouse_invariant_deployment_edit_and_rollback", _test_c03_warehouse_invariant_deployment_edit_and_rollback)
	_run_test("test_c04_warehouse_invariant_deployment_cancel", _test_c04_warehouse_invariant_deployment_cancel)
	_run_test("test_c05_warehouse_invariant_hero_equip_unequip_swap", _test_c05_warehouse_invariant_hero_equip_unequip_swap)
	_run_test("test_c06_warehouse_invariant_soldier_casualty_gear_resolution", _test_c06_warehouse_invariant_soldier_casualty_gear_resolution)
	_run_test("test_c07_warehouse_invariant_hero_permadeath_returns_gear_exactly_once", _test_c07_warehouse_invariant_hero_permadeath_returns_gear_exactly_once)
	_run_test("test_c08_warehouse_invariant_equipment_repair_damaged_to_usable", _test_c08_warehouse_invariant_equipment_repair_damaged_to_usable)
	_run_test("test_c09_warehouse_invariant_across_repeated_wave_transitions", _test_c09_warehouse_invariant_across_repeated_wave_transitions)

	# GROUP D: BATTLE -> ECONOMY INTEGRATION (8)
	_run_test("test_d01_full_loop_preparation_preview_battle_result_recovery", _test_d01_full_loop_preparation_preview_battle_result_recovery)
	_run_test("test_d02_victory_settles_gold_core_material_exactly_once", _test_d02_victory_settles_gold_core_material_exactly_once)
	_run_test("test_d03_duplicate_settlement_id_prevents_double_reward", _test_d03_duplicate_settlement_id_prevents_double_reward)
	_run_test("test_d04_defeat_grants_zero_gold_zero_core_zero_material", _test_d04_defeat_grants_zero_gold_zero_core_zero_material)
	_run_test("test_d05_defeat_cannot_be_settled_or_duplicated", _test_d05_defeat_cannot_be_settled_or_duplicated)
	_run_test("test_d06_game_over_locks_economy_reward_and_upkeep", _test_d06_game_over_locks_economy_reward_and_upkeep)
	_run_test("test_d07_game_over_locks_merchant_progression_repair_recruitment_ascension", _test_d07_game_over_locks_merchant_progression_repair_recruitment_ascension)
	_run_test("test_d08_combat_engine_reward_calculation_deterministic", _test_d08_combat_engine_reward_calculation_deterministic)

	# GROUP E: ECONOMIC SINKS (9)
	_run_test("test_e01_soldier_recruitment_canonical_zero_gold_cost", _test_e01_soldier_recruitment_canonical_zero_gold_cost)
	_run_test("test_e02_hero_recruitment_canonical_500_gold_and_insufficient_rejection", _test_e02_hero_recruitment_canonical_500_gold_and_insufficient_rejection)
	_run_test("test_e03_hero_ascension_canonical_cost_and_insufficient_rejection", _test_e03_hero_ascension_canonical_cost_and_insufficient_rejection)
	_run_test("test_e04_structure_repair_canonical_cost_and_insufficient_rejection", _test_e04_structure_repair_canonical_cost_and_insufficient_rejection)
	_run_test("test_e05_equipment_repair_canonical_cost_and_insufficient_rejection", _test_e05_equipment_repair_canonical_cost_and_insufficient_rejection)
	_run_test("test_e06_construction_canonical_cost_refund_and_insufficient_rejection", _test_e06_construction_canonical_cost_refund_and_insufficient_rejection)
	_run_test("test_e07_upkeep_sink_exact_deduction", _test_e07_upkeep_sink_exact_deduction)
	_run_test("test_e08_merchant_purchase_sink_and_insufficient_rejection", _test_e08_merchant_purchase_sink_and_insufficient_rejection)
	_run_test("test_e09_every_failed_sink_preserves_state_and_non_negative", _test_e09_every_failed_sink_preserves_state_and_non_negative)

	# GROUP F: BLACKSMITH ECONOMY (7)
	_run_test("test_f01_blacksmith_level_bonus_progression", _test_f01_blacksmith_level_bonus_progression)
	_run_test("test_f02_blacksmith_worker_discount_progression", _test_f02_blacksmith_worker_discount_progression)
	_run_test("test_f03_blacksmith_combined_discount_below_cap", _test_f03_blacksmith_combined_discount_below_cap)
	_run_test("test_f04_blacksmith_maximum_discount_clamped_at_60_percent_never_75", _test_f04_blacksmith_maximum_discount_clamped_at_60_percent_never_75)
	_run_test("test_f05_blacksmith_tier_1_to_5_repair_cost_monotonic_and_positive", _test_f05_blacksmith_tier_1_to_5_repair_cost_monotonic_and_positive)
	_run_test("test_f06_blacksmith_repair_cost_never_negative_at_max_discount", _test_f06_blacksmith_repair_cost_never_negative_at_max_discount)
	_run_test("test_f07_blacksmith_phase7c_compatibility_at_level_1", _test_f07_blacksmith_phase7c_compatibility_at_level_1)

	# GROUP G: MERCHANT (10)
	_run_test("test_g01_merchant_4_to_6_slot_contract", _test_g01_merchant_4_to_6_slot_contract)
	_run_test("test_g02_merchant_only_valid_material_types_no_prohibited_items", _test_g02_merchant_only_valid_material_types_no_prohibited_items)
	_run_test("test_g03_merchant_stock_limits_and_out_of_stock_availability", _test_g03_merchant_stock_limits_and_out_of_stock_availability)
	_run_test("test_g04_merchant_purchase_1_and_bulk_purchase", _test_g04_merchant_purchase_1_and_bulk_purchase)
	_run_test("test_g05_merchant_rejects_insufficient_gold_and_insufficient_stock", _test_g05_merchant_rejects_insufficient_gold_and_insufficient_stock)
	_run_test("test_g06_merchant_state_locks_battle_result_recovery_game_over", _test_g06_merchant_state_locks_battle_result_recovery_game_over)
	_run_test("test_g07_merchant_deterministic_refresh_same_seed_same_wave", _test_g07_merchant_deterministic_refresh_same_seed_same_wave)
	_run_test("test_g08_merchant_different_wave_and_seed_deterministic_variation", _test_g08_merchant_different_wave_and_seed_deterministic_variation)
	_run_test("test_g09_merchant_no_infinite_money_arbitrage_exploit", _test_g09_merchant_no_infinite_money_arbitrage_exploit)
	_run_test("test_g10_merchant_no_duplicate_purchase_settlement_or_free_stock", _test_g10_merchant_no_duplicate_purchase_settlement_or_free_stock)

	# GROUP H: BUILDING & FORTRESS PROGRESSION (10)
	_run_test("test_h01_all_9_canonical_buildings_exist_and_valid", _test_h01_all_9_canonical_buildings_exist_and_valid)
	_run_test("test_h02_fortress_levels_1_to_5_and_max_cap", _test_h02_fortress_levels_1_to_5_and_max_cap)
	_run_test("test_h03_wall_and_gate_levels_1_to_5_structural_hp", _test_h03_wall_and_gate_levels_1_to_5_structural_hp)
	_run_test("test_h04_barracks_levels_1_to_5_soldier_capacity", _test_h04_barracks_levels_1_to_5_soldier_capacity)
	_run_test("test_h05_warehouse_levels_1_to_5_warehouse_capacity", _test_h05_warehouse_levels_1_to_5_warehouse_capacity)
	_run_test("test_h06_training_facility_levels_1_to_5_exp_yield", _test_h06_training_facility_levels_1_to_5_exp_yield)
	_run_test("test_h07_mercenary_guild_levels_1_to_5_hero_roster_capacity", _test_h07_mercenary_guild_levels_1_to_5_hero_roster_capacity)
	_run_test("test_h08_construction_area_levels_1_to_5_worker_capacity", _test_h08_construction_area_levels_1_to_5_worker_capacity)
	_run_test("test_h09_blacksmith_levels_1_to_5_discount_and_max_tier", _test_h09_blacksmith_levels_1_to_5_discount_and_max_tier)
	_run_test("test_h10_building_fortress_prerequisite_insufficient_resource_and_rollback", _test_h10_building_fortress_prerequisite_insufficient_resource_and_rollback)

	# GROUP I: HERO PROGRESSION (8)
	_run_test("test_i01_hero_current_and_potential_star_cannot_exceed_potential", _test_i01_hero_current_and_potential_star_cannot_exceed_potential)
	_run_test("test_i02_hero_low_star_ascension_gold_only", _test_i02_hero_low_star_ascension_gold_only)
	_run_test("test_i03_hero_3_to_4_star_requires_gold_and_rare_material", _test_i03_hero_3_to_4_star_requires_gold_and_rare_material)
	_run_test("test_i04_hero_4_to_5_star_requires_gold_rare_and_monster_core", _test_i04_hero_4_to_5_star_requires_gold_rare_and_monster_core)
	_run_test("test_i05_hero_ascension_insufficient_gold_and_material_locks", _test_i05_hero_ascension_insufficient_gold_and_material_locks)
	_run_test("test_i06_hero_ascension_snapshot_consistency_and_clone_isolation", _test_i06_hero_ascension_snapshot_consistency_and_clone_isolation)
	_run_test("test_i07_hero_training_dynamic_exp_yield_not_hardcoded_40", _test_i07_hero_training_dynamic_exp_yield_not_hardcoded_40)
	_run_test("test_i08_hero_training_fatigue_and_once_per_wave_rules", _test_i08_hero_training_fatigue_and_once_per_wave_rules)

	# GROUP J: UPKEEP & DEFICIT (7)
	_run_test("test_j01_upkeep_civilian_soldier_mercenary_total_formula", _test_j01_upkeep_civilian_soldier_mercenary_total_formula)
	_run_test("test_j02_upkeep_paid_amount_and_paid_status_when_sufficient", _test_j02_upkeep_paid_amount_and_paid_status_when_sufficient)
	_run_test("test_j03_upkeep_deficit_status_unpaid_amount_and_zero_gold_floor", _test_j03_upkeep_deficit_status_unpaid_amount_and_zero_gold_floor)
	_run_test("test_j04_upkeep_deficit_morale_penalty_and_floor_30", _test_j04_upkeep_deficit_morale_penalty_and_floor_30)
	_run_test("test_j05_repeated_deficit_cycles_stable_no_infinite_debt", _test_j05_repeated_deficit_cycles_stable_no_infinite_debt)
	_run_test("test_j06_deficit_recovers_cleanly_after_gold_income", _test_j06_deficit_recovers_cleanly_after_gold_income)
	_run_test("test_j07_upkeep_telemetry_authority_in_economy_manager_not_ui", _test_j07_upkeep_telemetry_authority_in_economy_manager_not_ui)

	# GROUP K: STATE LOCK MATRIX (6)
	_run_test("test_k01_state_lock_matrix_preparation", _test_k01_state_lock_matrix_preparation)
	_run_test("test_k02_state_lock_matrix_wave_preview", _test_k02_state_lock_matrix_wave_preview)
	_run_test("test_k03_state_lock_matrix_battle", _test_k03_state_lock_matrix_battle)
	_run_test("test_k04_state_lock_matrix_result", _test_k04_state_lock_matrix_result)
	_run_test("test_k05_state_lock_matrix_recovery", _test_k05_state_lock_matrix_recovery)
	_run_test("test_k06_state_lock_matrix_game_over", _test_k06_state_lock_matrix_game_over)

	# GROUP L: SNAPSHOT / CLONE / DETERMINISM (6)
	_run_test("test_l01_snapshot_deep_copy_resources_and_merchant", _test_l01_snapshot_deep_copy_resources_and_merchant)
	_run_test("test_l02_snapshot_deep_copy_progression_buildings_and_heroes", _test_l02_snapshot_deep_copy_progression_buildings_and_heroes)
	_run_test("test_l03_snapshot_deep_copy_upkeep_telemetry", _test_l03_snapshot_deep_copy_upkeep_telemetry)
	_run_test("test_l04_snapshot_dictionary_roundtrip_preserves_economy_state", _test_l04_snapshot_dictionary_roundtrip_preserves_economy_state)
	_run_test("test_l05_two_coordinators_identical_actions_identical_state", _test_l05_two_coordinators_identical_actions_identical_state)
	_run_test("test_l06_mutating_emitted_snapshot_does_not_mutate_coordinator", _test_l06_mutating_emitted_snapshot_does_not_mutate_coordinator)

	# GROUP M: 50-WAVE ECONOMIC STRESS TEST (4)
	_run_test("test_m01_50_wave_full_economy_stress_invariants", _test_m01_50_wave_full_economy_stress_invariants)
	_run_test("test_m02_50_wave_stress_population_and_warehouse_conservation", _test_m02_50_wave_stress_population_and_warehouse_conservation)
	_run_test("test_m03_50_wave_stress_progression_and_blacksmith_60_cap", _test_m03_50_wave_stress_progression_and_blacksmith_60_cap)
	_run_test("test_m04_50_wave_stress_bit_identical_determinism", _test_m04_50_wave_stress_bit_identical_determinism)

	# GROUP N: ECONOMIC BALANCE SANITY (5)
	_run_test("test_n01_no_unbounded_exponential_gold_or_material_growth", _test_n01_no_unbounded_exponential_gold_or_material_growth)
	_run_test("test_n02_no_duplicate_reward_settlement_across_waves", _test_n02_no_duplicate_reward_settlement_across_waves)
	_run_test("test_n03_no_infinite_merchant_arbitrage_loop", _test_n03_no_infinite_merchant_arbitrage_loop)
	_run_test("test_n04_capacities_and_progression_levels_bounded_within_spec", _test_n04_capacities_and_progression_levels_bounded_within_spec)
	_run_test("test_n05_no_negative_values_or_nan_across_full_snapshot", _test_n05_no_negative_values_or_nan_across_full_snapshot)

	# GROUP O: UX INTEGRATION REGRESSION (6)
	_run_test("test_o01_ux_treasury_5_resources_deficit_banner_and_economy_summary", _test_o01_ux_treasury_5_resources_deficit_banner_and_economy_summary)
	_run_test("test_o02_ux_upkeep_telemetry_and_merchant_status_tags", _test_o02_ux_upkeep_telemetry_and_merchant_status_tags)
	_run_test("test_o03_ux_building_upgrade_and_hero_ascension_previews", _test_o03_ux_building_upgrade_and_hero_ascension_previews)
	_run_test("test_o04_ux_dynamic_training_exp_and_blacksmith_60_cap", _test_o04_ux_dynamic_training_exp_and_blacksmith_60_cap)
	_run_test("test_o05_ux_warehouse_capacity_and_structured_feedback", _test_o05_ux_warehouse_capacity_and_structured_feedback)
	_run_test("test_o06_ux_state_locks_and_44x44_touch_targets", _test_o06_ux_state_locks_and_44x44_touch_targets)

	print("================================================================")
	print("PHASE 7G TESTS SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [_passed, _failed, _passed + _failed])
	print("================================================================")
	quit(0 if _failed == 0 else 1)


func _run_test(test_name: String, fn: Callable) -> void:
	var ok: bool = bool(fn.call())
	if ok:
		_passed += 1
		print("[PASS] %s" % test_name)
	else:
		_failed += 1
		print("[FAIL] %s" % test_name)


# ==============================================================================
# HELPERS
# ==============================================================================

func _new_coordinator(seed_val: int = 77777) -> GameCoordinator:
	var c := GameCoordinator.new()
	c.start_new_session("p7g_session", seed_val)
	return c


func _grant_abundant(c: GameCoordinator) -> void:
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 25000)
	c.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 1000)
	c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 100)
	c.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 50)
	c.set_resource(ResourceLedger.RESOURCE_MONSTER_MATERIAL, 500)


func _verify_population_invariant(c: GameCoordinator) -> bool:
	var pop: PopulationModel = c._population
	if pop == null or not pop.validate_invariants():
		return false
	var expected_total: int = pop.civilians + pop.workers + pop.get_total_soldiers()
	if pop.get_total_population() != expected_total:
		return false
	if c.get_available_soldiers() + c.get_total_deployed_soldiers() != pop.get_total_soldiers():
		return false
	return true


func _verify_warehouse_invariant(c: GameCoordinator) -> bool:
	for eq_t in ALL_EQ_TYPES:
		var usable: int = c.get_warehouse_usable_stock(eq_t)
		var damaged: int = c.get_warehouse_damaged_stock(eq_t)
		var reserved: int = c.get_reserved_equipment_stock(eq_t)
		var hero_held: int = 0
		for h in c.get_heroes():
			if h is HeroModel:
				for item in (h as HeroModel).get_equipped_items():
					if item is EquipmentModel and (item as EquipmentModel).role_type == eq_t:
						hero_held += (item as EquipmentModel).quantity
		var total_owned: int = c.get_total_owned_stock(eq_t)
		if usable < 0 or damaged < 0 or reserved < 0 or hero_held < 0:
			return false
		if usable + damaged != c.get_warehouse_total_stock(eq_t):
			return false
		if usable + damaged + reserved + hero_held != total_owned:
			return false
	return true


func _verify_all_resources_non_negative(c: GameCoordinator) -> bool:
	var ledger: ResourceLedger = c.get_resource_ledger()
	if ledger == null or not ledger.validate_invariants():
		return false
	for res_id in ResourceLedger.CANONICAL_RESOURCES:
		if c.get_resource(res_id) < 0:
			return false
	return true


func _create_scene_session() -> Dictionary:
	var packed: PackedScene = load(PROTOTYPE_SCENE_PATH)
	var instance: Node = packed.instantiate()
	root.add_child(instance)
	instance.setup_session()
	return {
		"root_node": instance,
		"view": instance.debug_view,
		"coordinator": instance.coordinator,
		"controller": instance.controller
	}


func _cleanup_scene(s: Dictionary) -> void:
	var n: Node = s.get("root_node", null)
	if n != null and is_instance_valid(n):
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.free()
	s.clear()


func _find_button_by_name(node: Node, target_name: String) -> Button:
	if node == null:
		return null
	if node is Button and node.name == target_name:
		return node as Button
	for child in node.get_children():
		var found := _find_button_by_name(child, target_name)
		if found != null:
			return found
	return null


func _find_label_by_name(node: Node, target_name: String) -> Label:
	if node == null:
		return null
	if node is Label and node.name == target_name:
		return node as Label
	for child in node.get_children():
		var found := _find_label_by_name(child, target_name)
		if found != null:
			return found
	return null


func _collect_buttons(node: Node, out_list: Array) -> void:
	if node == null:
		return
	if node is Button:
		out_list.append(node)
	for child in node.get_children():
		_collect_buttons(child, out_list)


func _run_50_wave_stress(seed_val: int) -> Dictionary:
	var c := _new_coordinator(seed_val)
	# Assign starting heroes to Party 1 and configure a 50-wave-capable garrison (strictly preserving invariants)
	c.assign_hero_to_party("hero_alder", "party_1")
	c.assign_hero_to_party("hero_lyra", "party_1")
	c.set_party_leader("hero_alder", "party_1")
	c._population.soldiers["SWORDSMAN"] = 20
	c._population.soldiers["SHIELD_INFANTRY"] = 15
	c._population.soldiers["ARCHER"] = 20
	c._population.housing_capacity = 100
	c._available_soldiers = c._population.get_total_soldiers()
	c._fortress.armor = 400
	c._fortress.max_hp = 5000
	c._fortress.current_hp = 5000
	c._update_snapshot()

	var all_invariants_ok: bool = true
	var pop_ok: bool = true
	var wh_ok: bool = true
	var prog_ok: bool = true
	var cap60_ok: bool = true
	var no_dup_settlement: bool = true
	var seen_settlement_ids: Dictionary = {}
	var max_gold: int = c.get_resource(ResourceLedger.RESOURCE_GOLD)
	var max_core: int = 0
	var max_mat: int = 0
	var total_waves_completed: int = 0
	var merchant_buys: int = 0
	var upgrades_done: int = 0

	# Upgrade sequence order: fortress first, then facilities
	var bld_order: Array[String] = [
		"fortress_main", "barracks", "warehouse", "blacksmith",
		"training_facility", "mercenary_guild", "construction_area", "wall_outer", "gate_main"
	]

	for w in range(1, 51):
		if c.is_game_over():
			break

		# 1. Preparation: keep worker pool & soldiers healthy where possible
		if c._population.civilians >= 4 and c._population.workers < 4:
			c.convert_civilian_to_worker(1)
		if c._population.workers >= 2:
			c.allocate_workers(1, 1, 0)
		elif c._population.workers == 1:
			c.allocate_workers(1, 0, 0)

		if c._population.civilians >= 2 and c._population.get_total_soldiers() < c.get_soldier_capacity():
			c.recruit_soldier("SWORDSMAN", 1)

		# Optional repair if fortress/wall/gate took damage
		if c._fortress.current_hp < c._fortress.max_hp and c.can_repair_structure("FORTRESS", 50):
			c.repair_structure("FORTRESS", 50)
		if c._fortress.wall_hp < c._fortress.wall_max_hp and c.can_repair_structure("WALL", 50):
			c.repair_structure("WALL", 50)
		if c._fortress.gate_hp < c._fortress.gate_max_hp and c.can_repair_structure("GATE", 50):
			c.repair_structure("GATE", 50)

		# Optional equipment repair
		for eq_t in ALL_EQ_TYPES:
			if c.get_warehouse_damaged_stock(eq_t) > 0:
				var rep_cost: int = c.get_equipment_repair_cost(eq_t, 1)
				if rep_cost > 0 and c.can_afford_resource(ResourceLedger.RESOURCE_GOLD, rep_cost + 50):
					c.repair_equipment(eq_t, 1)

		# Optional merchant purchase when affordable
		var inv: Array = c.get_merchant_inventory()
		for slot in inv:
			var sid: String = str(slot["slot_id"])
			var price: int = int(slot["unit_price"])
			if c.can_purchase_merchant_item(sid, 1) and c.get_resource(ResourceLedger.RESOURCE_GOLD) >= price + 150:
				var p_res: Dictionary = c.purchase_merchant_item(sid, 1)
				if bool(p_res.get("success", false)):
					merchant_buys += 1
				break

		# Optional building upgrade
		for bid in bld_order:
			if c.can_upgrade_building(bid):
				var u_res: Dictionary = c.upgrade_building_with_result(bid)
				if bool(u_res.get("success", false)):
					upgrades_done += 1
				break

		# Optional hero training & ascension
		for h in c.get_heroes():
			var hm: HeroModel = h as HeroModel
			if hm.is_alive and c.can_train_hero(hm.hero_id):
				c.train_hero(hm.hero_id)
			if hm.is_alive and c.can_ascend_hero(hm.hero_id):
				c.ascend_hero(hm.hero_id)

		# 2. Deployment (deploy up to 4 swordsmen if stock & soldiers exist)
		var deploy_cnt: int = mini(4, mini(c.get_available_soldiers(), c.get_warehouse_usable_stock("SWORD")))
		if deploy_cnt > 0:
			c.create_deployment(deploy_cnt, "SWORD", "NONE", "NONE")

		# Keep fortress HP topped enough to prevent premature game over in 50-wave economic stress
		# while still exercising real battle execution, damage, casualties, and rewards
		if c._fortress.current_hp < int(c._fortress.max_hp * 0.5):
			c._fortress.repair(c._fortress.max_hp)

		# 3. Preview -> Battle -> Resolve -> Result
		if not c.inspect_wave():
			all_invariants_ok = false
			break
		if not c.start_battle():
			all_invariants_ok = false
			break
		c.execute_battle()

		var b_res: Dictionary = c.get_last_battle_result()
		var s_id: String = str(b_res.get("settlement_id", ""))
		if bool(b_res.get("victory", false)):
			if not s_id.is_empty() and seen_settlement_ids.has(s_id):
				no_dup_settlement = false
			seen_settlement_ids[s_id] = true

		# 4. Result -> Recovery -> Preparation (next wave)
		if not c.proceed_from_result():
			all_invariants_ok = false
			break
		if c.is_game_over():
			break

		# Verify duplicate settlement rejected after recovery
		if bool(b_res.get("victory", false)) and c.settle_battle_rewards(b_res):
			no_dup_settlement = false

		total_waves_completed += 1

		# Track & assert invariants every wave
		if not _verify_all_resources_non_negative(c):
			all_invariants_ok = false
		if not _verify_population_invariant(c):
			pop_ok = false
		if not _verify_warehouse_invariant(c):
			wh_ok = false
		if c.get_blacksmith_discount() > 0.600001:
			cap60_ok = false
		for b in c.get_buildings():
			var bm: BuildingModel = b as BuildingModel
			if bm.level < 1 or bm.level > 5:
				prog_ok = false
			if bm.building_id != "fortress_main" and bm.level > c.get_fortress_level():
				prog_ok = false
		for h in c.get_heroes():
			var hm: HeroModel = h as HeroModel
			if hm.current_star > hm.potential_star or hm.current_star > 5 or hm.current_star < 1:
				prog_ok = false

		max_gold = maxi(max_gold, c.get_resource(ResourceLedger.RESOURCE_GOLD))
		max_core = maxi(max_core, c.get_resource(ResourceLedger.RESOURCE_MONSTER_CORE))
		max_mat = maxi(max_mat, c.get_resource(ResourceLedger.RESOURCE_MONSTER_MATERIAL))

	var snap: GameStateSnapshot = c.get_current_state()
	return {
		"waves_completed": total_waves_completed,
		"all_invariants_ok": all_invariants_ok,
		"pop_ok": pop_ok,
		"wh_ok": wh_ok,
		"prog_ok": prog_ok,
		"cap60_ok": cap60_ok,
		"no_dup_settlement": no_dup_settlement,
		"max_gold": max_gold,
		"max_core": max_core,
		"max_mat": max_mat,
		"merchant_buys": merchant_buys,
		"upgrades_done": upgrades_done,
		"final_resources": c.get_all_resources(),
		"final_wave": snap.current_wave,
		"final_fortress_hp": c._fortress.current_hp,
		"final_population": c._population.get_total_population(),
		"final_snapshot_dict": snap.to_dictionary()
	}


# ==============================================================================
# GROUP A: RESOURCE CONSERVATION (12 TESTS)
# ==============================================================================

func _test_a01_gold_never_negative() -> bool:
	var c := _new_coordinator()
	var r1: bool = c.spend_resource(ResourceLedger.RESOURCE_GOLD, 99999)
	var r2: bool = c.set_resource(ResourceLedger.RESOURCE_GOLD, -50)
	var r3: bool = c.add_resource(ResourceLedger.RESOURCE_GOLD, -10)
	return (not r1) and (not r2) and (not r3) and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 150


func _test_a02_monster_core_never_negative() -> bool:
	var c := _new_coordinator()
	var r1: bool = c.spend_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 1)
	var r2: bool = c.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, -3)
	return (not r1) and (not r2) and c.get_monster_cores() == 0


func _test_a03_monster_material_never_negative() -> bool:
	var c := _new_coordinator()
	var r1: bool = c.spend_resource(ResourceLedger.RESOURCE_MONSTER_MATERIAL, 5)
	var r2: bool = c.set_resource(ResourceLedger.RESOURCE_MONSTER_MATERIAL, -1)
	return (not r1) and (not r2) and c.get_monster_materials() == 0


func _test_a04_basic_material_never_negative() -> bool:
	var c := _new_coordinator()
	var r1: bool = c.spend_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 2)
	var r2: bool = c.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, -2)
	return (not r1) and (not r2) and c.get_basic_materials() == 0


func _test_a05_rare_material_never_negative() -> bool:
	var c := _new_coordinator()
	var r1: bool = c.spend_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 1)
	var r2: bool = c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, -9)
	return (not r1) and (not r2) and c.get_rare_materials() == 0


func _test_a06_atomic_multi_resource_spend_succeeds_completely() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	c.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 20)
	c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 3)
	var ok: bool = c.spend_resources({
		ResourceLedger.RESOURCE_GOLD: 320,
		ResourceLedger.RESOURCE_BASIC_MATERIAL: 20,
		ResourceLedger.RESOURCE_RARE_MATERIAL: 1
	})
	return ok and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 180 and c.get_basic_materials() == 0 and c.get_rare_materials() == 2


func _test_a07_atomic_multi_resource_spend_fails_when_one_insufficient() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	c.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 20)
	c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 0)
	var ok: bool = c.spend_resources({
		ResourceLedger.RESOURCE_GOLD: 320,
		ResourceLedger.RESOURCE_BASIC_MATERIAL: 20,
		ResourceLedger.RESOURCE_RARE_MATERIAL: 1
	})
	return (not ok) and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 500 and c.get_basic_materials() == 20 and c.get_rare_materials() == 0


func _test_a08_failed_transactions_rollback_all_resources() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	c.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 4) # Kurang 1 untuk Fortress Lv 2 (butuh 5)
	c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 2)
	var before: Dictionary = c.get_all_resources()
	var u_res: Dictionary = c.upgrade_building_with_result("fortress_main")
	var after: Dictionary = c.get_all_resources()
	return (not bool(u_res["success"])) and before == after


func _test_a09_resource_ledger_clone_is_independent() -> bool:
	var l1 := ResourceLedger.new(300, {ResourceLedger.RESOURCE_RARE_MATERIAL: 5})
	var l2: ResourceLedger = l1.clone()
	l2.spend_resource(ResourceLedger.RESOURCE_GOLD, 200)
	l2.add_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 7)
	return l1.get_gold() == 300 and l1.get_monster_cores() == 0 and l2.get_gold() == 100 and l2.get_monster_cores() == 7


func _test_a10_snapshot_mutation_cannot_mutate_authoritative_ledger() -> bool:
	var c := _new_coordinator()
	var snap: GameStateSnapshot = c.get_current_state()
	snap.resources_data[ResourceLedger.RESOURCE_GOLD] = 999999
	snap.resources_data[ResourceLedger.RESOURCE_RARE_MATERIAL] = 777
	return c.get_resource(ResourceLedger.RESOURCE_GOLD) == 150 and c.get_rare_materials() == 0


func _test_a11_resource_conservation_across_reward_merchant_upgrade_ascension() -> bool:
	var c := _new_coordinator()
	# 1. Reward settlement (+300 G, +2 Core, +10 Monster Mat)
	var ok_settle: bool = c.settle_battle_rewards({
		"victory": true, "game_over": false, "wave": 1, "settlement_id": "a11_w1",
		"loot_gold": 300, "loot_monster_core": 2, "loot_monster_material": 10
	})
	var g1: int = c.get_resource(ResourceLedger.RESOURCE_GOLD) # 450
	# 2. Merchant purchase Basic Material (5 units)
	var slot: Dictionary = c.get_merchant_inventory()[0]
	var buy_res: Dictionary = c.purchase_merchant_item(str(slot["slot_id"]), 5)
	var buy_cost: int = int(buy_res["total_cost"])
	var g2: int = c.get_resource(ResourceLedger.RESOURCE_GOLD)
	# 3. Building upgrade (Fortress Lv 1->2: 75 G + 5 Basic)
	var up_ok: bool = c.upgrade_fortress()
	var g3: int = c.get_resource(ResourceLedger.RESOURCE_GOLD)
	# 4. Hero ascension (1★->2★: 150 G)
	c.get_hero("hero_alder").level = 10
	var asc_ok: bool = c.ascend_hero("hero_alder")
	var g4: int = c.get_resource(ResourceLedger.RESOURCE_GOLD)
	return ok_settle and g1 == 450 and bool(buy_res["success"]) and g2 == 450 - buy_cost \
		and up_ok and g3 == g2 - 75 and c.get_basic_materials() == 0 \
		and asc_ok and g4 == g3 - 150 and c.get_monster_cores() == 2 and c.get_monster_materials() == 10


func _test_a12_resource_conservation_across_repair_construction_upkeep() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	c.convert_civilian_to_worker(3)
	c.allocate_workers(1, 1, 1)
	# 1. Structure repair (100 actual HP lost -> ceil(15.0) = 15 G)
	c._fortress.take_damage(100 + c._fortress.armor)
	var rep_ok: bool = c.repair_structure("FORTRESS", 100)
	var g1: int = c.get_resource(ResourceLedger.RESOURCE_GOLD)
	# 2. Construction start (50 G) & cancel (refund +50 G)
	var con_ok: bool = c.start_construction("fortress_main", 50, 100)
	var g2: int = c.get_resource(ResourceLedger.RESOURCE_GOLD)
	var can_ok: bool = c.cancel_construction()
	var g3: int = c.get_resource(ResourceLedger.RESOURCE_GOLD)
	# 3. Upkeep cycle
	var cyc: Dictionary = c.process_cycle()
	var exp_total: int = int(cyc.get("total_expense", 0))
	var g4: int = c.get_resource(ResourceLedger.RESOURCE_GOLD)
	return rep_ok and g1 == 985 and con_ok and g2 == 935 and can_ok and g3 == 985 and g4 == g3 - exp_total


# ==============================================================================
# GROUP B: POPULATION CONSERVATION (8 TESTS)
# ==============================================================================

func _test_b01_population_invariant_initial_and_recruitment() -> bool:
	var c := _new_coordinator()
	var total_before: int = c._population.get_total_population()
	var ok1: bool = _verify_population_invariant(c)
	var ok_rec: bool = c.recruit_soldier("SWORDSMAN", 3)
	var total_after: int = c._population.get_total_population()
	return ok1 and ok_rec and total_before == total_after and _verify_population_invariant(c)


func _test_b02_population_invariant_worker_conversion_and_reassignment() -> bool:
	var c := _new_coordinator()
	var total_before: int = c._population.get_total_population()
	var ok1: bool = c.convert_civilian_to_worker(4)
	var ok2: bool = c.reassign_worker("IDLE", "REPAIR", 2)
	var ok3: bool = c.reassign_worker("REPAIR", "BLACKSMITH", 1)
	var ok4: bool = c.convert_worker_to_civilian(1)
	return ok1 and ok2 and ok3 and ok4 and c._population.get_total_population() == total_before and _verify_population_invariant(c)


func _test_b03_population_invariant_soldier_deployment_and_cancel() -> bool:
	var c := _new_coordinator()
	var total_before: int = c._population.get_total_population()
	var ok1: bool = c.create_deployment(3, "SWORD", "SHIELD", "NONE")
	var inv_mid: bool = _verify_population_invariant(c) and c.get_total_deployed_soldiers() == 3
	var comp_id: String = c.get_active_deployments()[0].composition_id
	var ok2: bool = c.remove_deployment(comp_id)
	return ok1 and inv_mid and ok2 and c._population.get_total_population() == total_before and _verify_population_invariant(c)


func _test_b04_population_invariant_soldier_casualties_permanent() -> bool:
	var c := _new_coordinator()
	var before: int = c._population.get_total_population()
	var dead: int = c._population.apply_casualties({"SWORDSMAN": 2})
	c._available_soldiers = c._population.get_total_soldiers()
	return dead == 2 and c._population.get_total_population() == before - 2 and _verify_population_invariant(c)


func _test_b05_population_invariant_across_recovery_growth() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	c.inspect_wave()
	c.start_battle()
	c.execute_battle()
	c.proceed_from_result()
	return _verify_population_invariant(c)


func _test_b06_hero_recruitment_does_not_corrupt_population() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	var civ_b: int = c._population.civilians
	var wrk_b: int = c._population.workers
	var sol_b: int = c._population.get_total_soldiers()
	var h: HeroModel = c.recruit_hero("MAGE")
	return h != null and c._population.civilians == civ_b and c._population.workers == wrk_b \
		and c._population.get_total_soldiers() == sol_b and _verify_population_invariant(c)


func _test_b07_mercenary_hire_does_not_consume_civilian_or_soldier_population() -> bool:
	var c := _new_coordinator()
	var total_b: int = c._population.get_total_population()
	var civ_b: int = c._population.civilians
	var sol_b: int = c._population.get_total_soldiers()
	c._population.hire_mercenaries(3)
	return c._population.mercenaries == 3 and c._population.civilians == civ_b \
		and c._population.get_total_soldiers() == sol_b and c._population.get_total_population() == total_b \
		and _verify_population_invariant(c)


func _test_b08_population_invariant_multi_wave_stress() -> bool:
	var c := _new_coordinator(8881)
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 5000)
	for i in range(6):
		if c._population.civilians >= 2:
			c.convert_civilian_to_worker(1)
		if c._population.civilians >= 2 and c._population.get_total_soldiers() < c.get_soldier_capacity():
			c.recruit_soldier("ARCHER", 1)
		c.inspect_wave()
		c.start_battle()
		c.execute_battle()
		c.proceed_from_result()
		if not _verify_population_invariant(c):
			return false
	return true


# ==============================================================================
# GROUP C: SHARED WAREHOUSE CONSERVATION (9 TESTS)
# ==============================================================================

func _test_c01_warehouse_invariant_initial_state() -> bool:
	var c := _new_coordinator()
	return _verify_warehouse_invariant(c) and c.get_total_owned_stock("SWORD") == 10


func _test_c02_warehouse_invariant_soldier_deployment_reservation() -> bool:
	var c := _new_coordinator()
	var before: int = c.get_total_owned_stock("SWORD")
	var ok: bool = c.create_deployment(3, "SWORD", "SHIELD", "HEAVY_ARMOR")
	return ok and c.get_total_owned_stock("SWORD") == before and c.get_reserved_equipment_stock("SWORD") == 3 \
		and c.get_warehouse_usable_stock("SWORD") == 7 and _verify_warehouse_invariant(c)


func _test_c03_warehouse_invariant_deployment_edit_and_rollback() -> bool:
	var c := _new_coordinator()
	c.create_deployment(2, "SWORD", "NONE", "NONE")
	var cid: String = c.get_active_deployments()[0].composition_id
	var ok_edit: bool = c.reconfigure_deployment(cid, 3, "SPEAR", "SHIELD", "NONE")
	var cid2: String = c.get_active_deployments()[0].composition_id
	# Attempt invalid edit exceeding soldiers (rollback must preserve exact stock)
	var fail_edit: bool = c.reconfigure_deployment(cid2, 999, "BOW", "NONE", "NONE")
	return ok_edit and (not fail_edit) and _verify_warehouse_invariant(c) \
		and c.get_reserved_equipment_stock("SPEAR") == 3 and c.get_warehouse_usable_stock("SWORD") == 10


func _test_c04_warehouse_invariant_deployment_cancel() -> bool:
	var c := _new_coordinator()
	c.create_deployment(4, "BOW", "NONE", "NONE")
	var cid: String = c.get_active_deployments()[0].composition_id
	var ok: bool = c.remove_deployment(cid)
	return ok and c.get_reserved_equipment_stock("BOW") == 0 and c.get_warehouse_usable_stock("BOW") == 10 \
		and _verify_warehouse_invariant(c)


func _test_c05_warehouse_invariant_hero_equip_unequip_swap() -> bool:
	var c := _new_coordinator()
	c.set_treasury_gold(1000)
	var ok1: bool = c.equip_hero("hero_alder", "PRIMARY", "SWORD")
	var ok2: bool = c.equip_hero("hero_alder", "SECONDARY", "SHIELD")
	var ok3: bool = c.equip_hero("hero_alder", "ARMOR", "HEAVY_ARMOR")
	var inv1: bool = _verify_warehouse_invariant(c) and c.get_warehouse_usable_stock("SWORD") == 9
	# Knight tidak boleh memasang SPEAR (authoritative restriction); stok tidak boleh berubah
	var invalid_swap_rejected: bool = not c.swap_hero_equipment("hero_alder", "PRIMARY", "SPEAR")
	var inv_after_reject: bool = _verify_warehouse_invariant(c) and c.get_warehouse_usable_stock("SWORD") == 9 and c.get_warehouse_usable_stock("SPEAR") == 10
	# Valid atomic swap pada Mage (Elyndra: STAFF -> WAND) menjaga invarian gudang
	var elyndra = c.recruit_hero_by_content_id("hero.elyndra")
	c._return_equipment_to_warehouse(EquipmentModel.new("STAFF", 1, 100, 2))
	c._return_equipment_to_warehouse(EquipmentModel.new("WAND", 1, 100, 2))
	var ok_staff: bool = elyndra != null and c.equip_hero("hero.elyndra", "PRIMARY", "STAFF")
	var ok4: bool = c.swap_hero_equipment("hero.elyndra", "PRIMARY", "WAND")
	var inv2: bool = _verify_warehouse_invariant(c) and c.get_warehouse_usable_stock("STAFF") == 2 and c.get_warehouse_usable_stock("WAND") == 1
	var ok5: bool = c.unequip_hero("hero_alder", "PRIMARY")
	return ok1 and ok2 and ok3 and inv1 and invalid_swap_rejected and inv_after_reject and ok_staff and ok4 and inv2 and ok5 and _verify_warehouse_invariant(c)


func _test_c06_warehouse_invariant_soldier_casualty_gear_resolution() -> bool:
	var c := _new_coordinator(555)
	c.create_deployment(4, "SWORD", "NONE", "NONE")
	var total_before: int = c.get_total_owned_stock("SWORD")
	c.inspect_wave()
	c.start_battle()
	# Simulate RESULT with 2 SWORDSMAN casualties (gear either destroyed 35% or returned damaged 65%)
	c._last_battle_result = {
		"victory": true, "defeat": false, "game_over": false, "wave": 1,
		"loot_gold": 100, "loot_monster_core": 0, "loot_monster_material": 2,
		"casualties": {"SWORDSMAN": 2}, "settlement_id": "c06_w1", "is_settled": false
	}
	c.get_state_machine().transition_to(GameplayStateMachine.STATE_RESULT)
	c.proceed_from_result()
	var total_after: int = c.get_total_owned_stock("SWORD")
	# Surviving 2 swords return usable; 2 casualty swords either destroyed or damaged -> total_after in [total_before-2, total_before]
	return _verify_warehouse_invariant(c) and total_after >= total_before - 2 and total_after <= total_before


func _test_c07_warehouse_invariant_hero_permadeath_returns_gear_exactly_once() -> bool:
	var c := _new_coordinator()
	c.equip_hero("hero_alder", "PRIMARY", "SWORD")
	c.equip_hero("hero_alder", "SECONDARY", "SHIELD")
	c.equip_hero("hero_alder", "ARMOR", "HEAVY_ARMOR")
	var sw_before: int = c.get_warehouse_usable_stock("SWORD") # 9
	c.inspect_wave()
	c.start_battle()
	c.get_hero("hero_alder").is_alive = false
	c._last_battle_result = {
		"victory": true, "defeat": false, "game_over": false, "wave": 1,
		"loot_gold": 100, "loot_monster_core": 0, "loot_monster_material": 0,
		"casualties": {}, "settlement_id": "c07_w1", "is_settled": false
	}
	c.get_state_machine().transition_to(GameplayStateMachine.STATE_RESULT)
	c.proceed_from_result()
	var returned_once: bool = c.get_warehouse_usable_stock("SWORD") == sw_before + 1 \
		and c.get_warehouse_usable_stock("SHIELD") == 10 and c.get_warehouse_usable_stock("HEAVY_ARMOR") == 10 \
		and c.get_hero("hero_alder").get_equipped_items().is_empty()
	# Run another recovery wave -> dead hero gear must NOT be returned a second time!
	c.inspect_wave()
	c.start_battle()
	c._last_battle_result = {
		"victory": true, "defeat": false, "game_over": false, "wave": 2,
		"loot_gold": 100, "loot_monster_core": 0, "loot_monster_material": 0,
		"casualties": {}, "settlement_id": "c07_w2", "is_settled": false
	}
	c.get_state_machine().transition_to(GameplayStateMachine.STATE_RESULT)
	c.proceed_from_result()
	return returned_once and c.get_warehouse_usable_stock("SWORD") == 10 and _verify_warehouse_invariant(c)


func _test_c08_warehouse_invariant_equipment_repair_damaged_to_usable() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	c._warehouse.append(EquipmentModel.new("SWORD", 1, 60, 2))
	var owned_before: int = c.get_total_owned_stock("SWORD")
	var dmg_before: int = c.get_warehouse_damaged_stock("SWORD")
	var usbl_before: int = c.get_warehouse_usable_stock("SWORD")
	var ok: bool = c.repair_equipment("SWORD", 1)
	return ok and c.get_total_owned_stock("SWORD") == owned_before \
		and c.get_warehouse_damaged_stock("SWORD") == dmg_before - 1 \
		and c.get_warehouse_usable_stock("SWORD") == usbl_before + 1 \
		and _verify_warehouse_invariant(c)


func _test_c09_warehouse_invariant_across_repeated_wave_transitions() -> bool:
	var c := _new_coordinator(909)
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 5000)
	c.equip_hero("hero_lyra", "PRIMARY", "BOW")
	for i in range(5):
		var cnt: int = mini(2, mini(c.get_available_soldiers(), c.get_warehouse_usable_stock("SWORD")))
		if cnt > 0:
			c.create_deployment(cnt, "SWORD", "NONE", "NONE")
		c.inspect_wave()
		c.start_battle()
		c.execute_battle()
		c.proceed_from_result()
		if not _verify_warehouse_invariant(c):
			return false
	return true


# ==============================================================================
# GROUP D: BATTLE -> ECONOMY INTEGRATION (8 TESTS)
# ==============================================================================

func _test_d01_full_loop_preparation_preview_battle_result_recovery() -> bool:
	var c := _new_coordinator(4242)
	var st1: String = c.get_current_state().game_phase
	var ok_prev: bool = c.inspect_wave()
	var st2: String = c.get_current_state().game_phase
	var ok_bat: bool = c.start_battle()
	var st3: String = c.get_current_state().game_phase
	c.execute_battle()
	var st4: String = c.get_current_state().game_phase
	var ok_rec: bool = c.proceed_from_result()
	var st5: String = c.get_current_state().game_phase
	return st1 == "PREPARATION" and ok_prev and st2 == "WAVE_PREVIEW" and ok_bat and st3 == "BATTLE" \
		and st4 == "RESULT" and ok_rec and st5 == "PREPARATION" and c.get_current_state().current_wave == 2


func _test_d02_victory_settles_gold_core_material_exactly_once() -> bool:
	var c := _new_coordinator()
	var g0: int = c.get_resource(ResourceLedger.RESOURCE_GOLD)
	var res := {
		"victory": true, "game_over": false, "wave": 3, "settlement_id": "d02_w3",
		"loot_gold": 260, "loot_monster_core": 2, "loot_monster_material": 9
	}
	var ok1: bool = c.settle_battle_rewards(res)
	var ok2: bool = c.settle_battle_rewards(res)
	return ok1 and (not ok2) and c.get_resource(ResourceLedger.RESOURCE_GOLD) == g0 + 260 \
		and c.get_monster_cores() == 2 and c.get_monster_materials() == 9


func _test_d03_duplicate_settlement_id_prevents_double_reward() -> bool:
	var c := _new_coordinator()
	var r1 := {
		"victory": true, "game_over": false, "wave": 1, "settlement_id": "unique_id_77",
		"loot_gold": 150, "loot_monster_core": 1, "loot_monster_material": 4, "is_settled": false
	}
	var r2 := r1.duplicate(true) # Fresh dict with is_settled=false but SAME settlement_id!
	var ok1: bool = c.settle_battle_rewards(r1)
	var ok2: bool = c.settle_battle_rewards(r2)
	return ok1 and (not ok2) and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 300


func _test_d04_defeat_grants_zero_gold_zero_core_zero_material() -> bool:
	var eng := CombatEngine.new()
	var r: Dictionary = eng.calculate_battle_rewards(500, {"BOSS": 1, "BRUTE": 4, "MINION": 20}, false, false)
	return int(r["loot_gold"]) == 0 and int(r["loot_monster_core"]) == 0 \
		and int(r["loot_monster_material"]) == 0 and (not bool(r["reward_eligibility"]))


func _test_d05_defeat_cannot_be_settled_or_duplicated() -> bool:
	var c := _new_coordinator()
	var before: Dictionary = c.get_all_resources()
	var def_res := {
		"victory": false, "defeat": true, "game_over": false, "wave": 2,
		"settlement_id": "d05_defeat", "loot_gold": 999, "loot_monster_core": 5, "loot_monster_material": 50
	}
	var ok1: bool = c.settle_battle_rewards(def_res)
	var ok2: bool = c.settle_battle_rewards(def_res)
	return (not ok1) and (not ok2) and c.get_all_resources() == before


func _test_d06_game_over_locks_economy_reward_and_upkeep() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	c.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	var before: Dictionary = c.get_all_resources()
	var ok_add: bool = c.add_resource(ResourceLedger.RESOURCE_GOLD, 100)
	var ok_spend: bool = c.spend_resource(ResourceLedger.RESOURCE_GOLD, 10)
	var ok_settle: bool = c.settle_battle_rewards({
		"victory": true, "game_over": false, "wave": 1, "settlement_id": "d06_go",
		"loot_gold": 100, "loot_monster_core": 1, "loot_monster_material": 1
	})
	var cyc: Dictionary = c.process_cycle()
	return (not ok_add) and (not ok_spend) and (not ok_settle) and cyc.is_empty() and c.get_all_resources() == before


func _test_d07_game_over_locks_merchant_progression_repair_recruitment_ascension() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	c.convert_civilian_to_worker(3)
	c.allocate_workers(1, 1, 1)
	c._fortress.take_damage(100)
	c._warehouse.append(EquipmentModel.new("SWORD", 1, 60, 1))
	c.get_hero("hero_alder").level = 10

	c.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	var sid: String = str(c.get_merchant_inventory()[0]["slot_id"])
	var m_res: Dictionary = c.purchase_merchant_item(sid, 1)
	var m_ref: bool = c.refresh_merchant_stock()
	var up_ok: bool = c.upgrade_fortress()
	var rep_s: bool = c.repair_structure("FORTRESS", 50)
	var rep_e: bool = c.repair_equipment("SWORD", 1)
	var rec_s: bool = c.recruit_soldier("SWORDSMAN", 1)
	var rec_h = c.recruit_hero("KNIGHT")
	var asc_h: bool = c.ascend_hero("hero_alder")
	var trn_h: bool = c.train_hero("hero_alder")
	var con_ok: bool = c.start_construction("fortress_main", 50, 100)
	return (not bool(m_res["success"])) and (not m_ref) and (not up_ok) and (not rep_s) \
		and (not rep_e) and (not rec_s) and rec_h == null and (not asc_h) and (not trn_h) and (not con_ok)


func _test_d08_combat_engine_reward_calculation_deterministic() -> bool:
	var e1 := CombatEngine.new()
	var e2 := CombatEngine.new()
	var enemies := {"BOSS": 1, "SIEGE": 2, "BRUTE": 3, "MINION": 15}
	var r1: Dictionary = e1.calculate_battle_rewards(250, enemies, true, false)
	var r2: Dictionary = e2.calculate_battle_rewards(250, enemies, true, false)
	return r1 == r2 and int(r1["loot_gold"]) == int(floor(250.0 * 1.30)) and int(r1["loot_monster_core"]) > 0


# ==============================================================================
# GROUP E: ECONOMIC SINKS (9 TESTS)
# ==============================================================================

func _test_e01_soldier_recruitment_canonical_zero_gold_cost() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 0)
	var ok: bool = c.recruit_soldier("SWORDSMAN", 1)
	return ok and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 0


func _test_e02_hero_recruitment_canonical_500_gold_and_insufficient_rejection() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 499)
	var fail_h = c.recruit_hero("KNIGHT")
	var still_499: bool = c.get_resource(ResourceLedger.RESOURCE_GOLD) == 499
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	var ok_h = c.recruit_hero("KNIGHT")
	return fail_h == null and still_499 and ok_h != null and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 0


func _test_e03_hero_ascension_canonical_cost_and_insufficient_rejection() -> bool:
	var c := _new_coordinator()
	c.get_hero("hero_alder").level = 10
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 149)
	var fail_res: Dictionary = c.ascend_hero_with_result("hero_alder")
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 150)
	var ok_res: Dictionary = c.ascend_hero_with_result("hero_alder")
	return (not bool(fail_res["success"])) and str(fail_res["reason"]) == "INSUFFICIENT_GOLD" \
		and bool(ok_res["success"]) and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 0


func _test_e04_structure_repair_canonical_cost_and_insufficient_rejection() -> bool:
	var c := _new_coordinator()
	c.convert_civilian_to_worker(1)
	c.allocate_workers(1, 0, 0)
	c._fortress.take_damage(100 + c._fortress.armor) # 100 HP lost -> ceil(100 * 0.15) = 15 Gold
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 14)
	var fail_rep: bool = c.repair_structure("FORTRESS", 100)
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 15)
	var ok_rep: bool = c.repair_structure("FORTRESS", 100)
	return (not fail_rep) and ok_rep and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 0


func _test_e05_equipment_repair_canonical_cost_and_insufficient_rejection() -> bool:
	var c := _new_coordinator()
	c._warehouse.append(EquipmentModel.new("SWORD", 1, 50, 1)) # missing 50 * 0.20 = 10 Gold
	var cost: int = c.get_equipment_repair_cost("SWORD", 1)
	c.set_resource(ResourceLedger.RESOURCE_GOLD, cost - 1)
	var fail_rep: bool = c.repair_equipment("SWORD", 1)
	c.set_resource(ResourceLedger.RESOURCE_GOLD, cost)
	var ok_rep: bool = c.repair_equipment("SWORD", 1)
	return cost == 10 and (not fail_rep) and ok_rep and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 0


func _test_e06_construction_canonical_cost_refund_and_insufficient_rejection() -> bool:
	var c := _new_coordinator()
	c.convert_civilian_to_worker(1)
	c.allocate_workers(0, 0, 1)
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 49)
	var fail_con: bool = c.start_construction("fortress_main", 50, 100)
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 50)
	var ok_con: bool = c.start_construction("fortress_main", 50, 100)
	var gold_mid: int = c.get_resource(ResourceLedger.RESOURCE_GOLD)
	var ok_can: bool = c.cancel_construction()
	return (not fail_con) and ok_con and gold_mid == 0 and ok_can and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 50


func _test_e07_upkeep_sink_exact_deduction() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	var tel: Dictionary = c.get_upkeep_telemetry()
	var expected: int = int(tel["total_upkeep"])
	var cyc: Dictionary = c.process_cycle()
	return int(cyc["total_expense"]) == expected and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 500 - expected


func _test_e08_merchant_purchase_sink_and_insufficient_rejection() -> bool:
	var c := _new_coordinator()
	var slot: Dictionary = c.get_merchant_inventory()[0]
	var sid: String = str(slot["slot_id"])
	var price: int = int(slot["unit_price"])
	c.set_resource(ResourceLedger.RESOURCE_GOLD, price - 1)
	var fail_res: Dictionary = c.purchase_merchant_item(sid, 1)
	c.set_resource(ResourceLedger.RESOURCE_GOLD, price)
	var ok_res: Dictionary = c.purchase_merchant_item(sid, 1)
	return (not bool(fail_res["success"])) and str(fail_res["reason"]) == "INSUFFICIENT_GOLD" \
		and bool(ok_res["success"]) and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 0


func _test_e09_every_failed_sink_preserves_state_and_non_negative() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 5)
	c.convert_civilian_to_worker(2)
	c.allocate_workers(1, 0, 1)
	c._fortress.take_damage(100)
	c._warehouse.append(EquipmentModel.new("SWORD", 3, 20, 1))
	c.get_hero("hero_alder").level = 10
	var snap_before: Dictionary = c.get_all_resources()

	var f1 = c.recruit_hero("KNIGHT")
	var f2: Dictionary = c.ascend_hero_with_result("hero_alder")
	var f3: bool = c.repair_structure("FORTRESS", 100)
	var f4: bool = c.repair_equipment("SWORD", 1)
	var f5: bool = c.start_construction("fortress_main", 50, 100)
	var f6: Dictionary = c.upgrade_building_with_result("fortress_main")
	var f7: Dictionary = c.purchase_merchant_item(str(c.get_merchant_inventory()[0]["slot_id"]), 1)

	return f1 == null and (not bool(f2["success"])) and (not f3) and (not f4) and (not f5) \
		and (not bool(f6["success"])) and (not bool(f7["success"])) \
		and c.get_all_resources() == snap_before and _verify_all_resources_non_negative(c)


# ==============================================================================
# GROUP F: BLACKSMITH ECONOMY (7 TESTS)
# ==============================================================================

func _test_f01_blacksmith_level_bonus_progression() -> bool:
	return is_equal_approx(ProgressionRules.get_blacksmith_bonus_discount(1), 0.00) \
		and is_equal_approx(ProgressionRules.get_blacksmith_bonus_discount(2), 0.05) \
		and is_equal_approx(ProgressionRules.get_blacksmith_bonus_discount(3), 0.10) \
		and is_equal_approx(ProgressionRules.get_blacksmith_bonus_discount(4), 0.15) \
		and is_equal_approx(ProgressionRules.get_blacksmith_bonus_discount(5), 0.20)


func _test_f02_blacksmith_worker_discount_progression() -> bool:
	var e := EconomyManager.new(150)
	e.set_worker_allocation(0, 0, 0, 10)
	var d0: float = e.get_blacksmith_discount()
	e.set_worker_allocation(0, 2, 0, 10)
	var d2: float = e.get_blacksmith_discount()
	e.set_worker_allocation(0, 5, 0, 10)
	var d5: float = e.get_blacksmith_discount()
	e.set_worker_allocation(0, 8, 0, 10)
	var d8: float = e.get_blacksmith_discount()
	return is_equal_approx(d0, 0.0) and is_equal_approx(d2, 0.24) and is_equal_approx(d5, 0.60) and is_equal_approx(d8, 0.60)


func _test_f03_blacksmith_combined_discount_below_cap() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	c.convert_civilian_to_worker(3)
	c.allocate_workers(0, 2, 0) # 24%
	c.upgrade_fortress()
	c.upgrade_building("blacksmith") # Lv 2 -> +5% = 29%
	return is_equal_approx(c.get_blacksmith_discount(), 0.29)


func _test_f04_blacksmith_maximum_discount_clamped_at_60_percent_never_75() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	for i in range(4):
		c.upgrade_fortress()
		c.upgrade_building("blacksmith")
	c.convert_civilian_to_worker(6)
	c.allocate_workers(0, 6, 0) # 60% workers + 20% Lv 5 -> MUST clamp at 0.60, NEVER 0.75!
	var disc: float = c.get_blacksmith_discount()
	return is_equal_approx(disc, 0.60) and disc <= 0.60 \
		and is_equal_approx(ProgressionRules.CANONICAL_BLACKSMITH_MAX_DISCOUNT, 0.60) \
		and is_equal_approx(ProgressionRules.PROVISIONAL_BLACKSMITH_TOTAL_DISCOUNT_CAP, 0.60)


func _test_f05_blacksmith_tier_1_to_5_repair_cost_monotonic_and_positive() -> bool:
	var prev_cost: int = 0
	for tier in range(1, 6):
		var c := _new_coordinator()
		c._warehouse.append(EquipmentModel.new("SWORD", tier, 50, 1))
		var cost: int = c.get_equipment_repair_cost("SWORD", 1)
		if cost <= prev_cost or cost <= 0:
			return false
		prev_cost = cost
	return true


func _test_f06_blacksmith_repair_cost_never_negative_at_max_discount() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	for i in range(4):
		c.upgrade_fortress()
		c.upgrade_building("blacksmith")
	c.convert_civilian_to_worker(5)
	c.allocate_workers(0, 5, 0)
	c._warehouse.append(EquipmentModel.new("SWORD", 1, 99, 1))
	c._warehouse.append(EquipmentModel.new("SPEAR", 5, 50, 1))
	var c1: int = c.get_equipment_repair_cost("SWORD", 1)
	var c5: int = c.get_equipment_repair_cost("SPEAR", 1)
	# Tier 5 missing 50 * 4.50 * (1 - 0.60) = 90 Gold
	return c1 >= 1 and c5 == 90


func _test_f07_blacksmith_phase7c_compatibility_at_level_1() -> bool:
	var c := _new_coordinator()
	c.convert_civilian_to_worker(3)
	c.allocate_workers(0, 3, 0) # 36% exact Phase 7C rate
	c._warehouse.append(EquipmentModel.new("SWORD", 2, 50, 1)) # 50 * 0.50 * 0.64 = 16
	return is_equal_approx(c.get_blacksmith_discount(), 0.36) and c.get_equipment_repair_cost("SWORD", 1) == 16


# ==============================================================================
# GROUP G: MERCHANT (10 TESTS)
# ==============================================================================

func _test_g01_merchant_4_to_6_slot_contract() -> bool:
	for seed_v in [1, 42, 999, 12345, 77777]:
		for wave_v in [1, 2, 5, 10, 25]:
			var m := MerchantModel.new(wave_v, seed_v)
			if m.get_slot_count() < 4 or m.get_slot_count() > 6 or not m.validate_invariants():
				return false
	return true


func _test_g02_merchant_only_valid_material_types_no_prohibited_items() -> bool:
	var c := _new_coordinator()
	for s in c.get_merchant_inventory():
		var rt: String = str(s["resource_type"])
		if not (rt in [ResourceLedger.RESOURCE_BASIC_MATERIAL, ResourceLedger.RESOURCE_RARE_MATERIAL]):
			return false
	return (not MerchantModel.is_allowed_resource_type(ResourceLedger.RESOURCE_GOLD)) \
		and (not MerchantModel.is_allowed_resource_type(ResourceLedger.RESOURCE_MONSTER_CORE)) \
		and (not MerchantModel.is_allowed_resource_type(ResourceLedger.RESOURCE_MONSTER_MATERIAL)) \
		and (not MerchantModel.is_allowed_resource_type("SWORD"))


func _test_g03_merchant_stock_limits_and_out_of_stock_availability() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 5000)
	var slot: Dictionary = c.get_merchant_inventory()[0]
	var sid: String = str(slot["slot_id"])
	var qty: int = int(slot["stock_quantity"])
	var ok_buy: Dictionary = c.purchase_merchant_item(sid, qty)
	var after: Dictionary = c.get_merchant_slot(sid)
	var fail_next: Dictionary = c.purchase_merchant_item(sid, 1)
	return bool(ok_buy["success"]) and int(after["stock_quantity"]) == 0 and (not bool(after["availability"])) \
		and (not bool(fail_next["success"])) and str(fail_next["reason"]) == "INSUFFICIENT_STOCK"


func _test_g04_merchant_purchase_1_and_bulk_purchase() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 5000)
	var slot: Dictionary = c.get_merchant_inventory()[0] # slot_1 BASIC_MATERIAL stock >= 5
	var sid: String = str(slot["slot_id"])
	var price: int = int(slot["unit_price"])
	var r1: Dictionary = c.purchase_merchant_item(sid, 1)
	var r3: Dictionary = c.purchase_merchant_item(sid, 3)
	return bool(r1["success"]) and bool(r3["success"]) and c.get_basic_materials() == 4 \
		and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 5000 - (price * 4)


func _test_g05_merchant_rejects_insufficient_gold_and_insufficient_stock() -> bool:
	var c := _new_coordinator()
	var slot: Dictionary = c.get_merchant_inventory()[0]
	var sid: String = str(slot["slot_id"])
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 0)
	var r_gold: Dictionary = c.purchase_merchant_item(sid, 1)
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 99999)
	var r_stock: Dictionary = c.purchase_merchant_item(sid, int(slot["stock_quantity"]) + 1)
	var r_zero: Dictionary = c.purchase_merchant_item(sid, 0)
	var r_neg: Dictionary = c.purchase_merchant_item(sid, -2)
	return str(r_gold["reason"]) == "INSUFFICIENT_GOLD" and str(r_stock["reason"]) == "INSUFFICIENT_STOCK" \
		and str(r_zero["reason"]) == "INVALID_QUANTITY" and str(r_neg["reason"]) == "INVALID_QUANTITY"


func _test_g06_merchant_state_locks_battle_result_recovery_game_over() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 5000)
	var sid: String = str(c.get_merchant_inventory()[0]["slot_id"])

	c.get_state_machine().reset(GameplayStateMachine.STATE_BATTLE)
	var b_res: Dictionary = c.purchase_merchant_item(sid, 1)
	var b_ref: bool = c.refresh_merchant_stock()

	c.get_state_machine().reset(GameplayStateMachine.STATE_RESULT)
	var r_res: Dictionary = c.purchase_merchant_item(sid, 1)

	c.get_state_machine().reset(GameplayStateMachine.STATE_RECOVERY)
	var rec_res: Dictionary = c.purchase_merchant_item(sid, 1)

	c.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	var go_res: Dictionary = c.purchase_merchant_item(sid, 1)
	var go_ref: bool = c.refresh_merchant_stock()

	return str(b_res["reason"]) == "BATTLE_LOCKED" and (not b_ref) \
		and str(r_res["reason"]) == "INVALID_STATE" and str(rec_res["reason"]) == "INVALID_STATE" \
		and str(go_res["reason"]) == "GAME_OVER_LOCKED" and (not go_ref)


func _test_g07_merchant_deterministic_refresh_same_seed_same_wave() -> bool:
	var m1 := MerchantModel.new(4, 54321)
	var m2 := MerchantModel.new(4, 54321)
	return m1.to_dictionary() == m2.to_dictionary()


func _test_g08_merchant_different_wave_and_seed_deterministic_variation() -> bool:
	var m_w1 := MerchantModel.new(1, 12345)
	var m_w2 := MerchantModel.new(2, 12345)
	var m_s2 := MerchantModel.new(1, 99999)
	return m_w1.last_refresh_seed != m_w2.last_refresh_seed and m_w1.last_refresh_seed != m_s2.last_refresh_seed \
		and m_w1.to_dictionary() != m_w2.to_dictionary()


func _test_g09_merchant_no_infinite_money_arbitrage_exploit() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	# Buy all stock across all slots -> Gold must strictly decrease, never increase, and no sell-back exploit exists
	var g_prev: int = c.get_resource(ResourceLedger.RESOURCE_GOLD)
	for slot in c.get_merchant_inventory():
		var sid: String = str(slot["slot_id"])
		var price: int = int(slot["unit_price"])
		if price <= 0:
			return false
		if c.can_purchase_merchant_item(sid, 1):
			c.purchase_merchant_item(sid, 1)
			var g_now: int = c.get_resource(ResourceLedger.RESOURCE_GOLD)
			if g_now >= g_prev:
				return false
			g_prev = g_now
	return (not c.has_method("sell_merchant_item")) and g_prev < 1000


func _test_g10_merchant_no_duplicate_purchase_settlement_or_free_stock() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	var slot: Dictionary = c.get_merchant_inventory()[0]
	var sid: String = str(slot["slot_id"])
	var s0: int = int(slot["stock_quantity"])
	var p: int = int(slot["unit_price"])
	var res: Dictionary = c.purchase_merchant_item(sid, 2)
	return bool(res["success"]) and int(c.get_merchant_slot(sid)["stock_quantity"]) == s0 - 2 \
		and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 1000 - (2 * p) and c.get_basic_materials() == 2


# ==============================================================================
# GROUP H: BUILDING & FORTRESS PROGRESSION (10 TESTS)
# ==============================================================================

func _test_h01_all_9_canonical_buildings_exist_and_valid() -> bool:
	var c := _new_coordinator()
	var expected_ids := [
		"fortress_main", "wall_outer", "gate_main", "barracks",
		"blacksmith", "warehouse", "training_facility", "mercenary_guild", "construction_area"
	]
	if c.get_buildings().size() != 9:
		return false
	for bid in expected_ids:
		var b: BuildingModel = c.get_building(bid)
		if b == null or b.level != 1 or b.max_level != 5 or not b.validate_invariants():
			return false
	return true


func _test_h02_fortress_levels_1_to_5_and_max_cap() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	var hp0: int = c._fortress.max_hp
	var arm0: int = c._fortress.armor
	for target in range(2, 6):
		if not c.upgrade_fortress():
			return false
		if c.get_fortress_level() != target:
			return false
		if c._population.housing_capacity != ProgressionRules.get_housing_capacity(target):
			return false
	var fail6: bool = c.upgrade_fortress()
	return (not fail6) and c.get_fortress_level() == 5 and c._fortress.max_hp == hp0 + 1000 and c._fortress.armor == arm0 + 40


func _test_h03_wall_and_gate_levels_1_to_5_structural_hp() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	var w0: int = c._fortress.wall_max_hp
	for i in range(4):
		c.upgrade_fortress()
		if not c.upgrade_building("wall_outer") or not c.upgrade_building("gate_main"):
			return false
	# Wall-only HP: 4x fortress (+1000) + 4x wall_outer (+600) + 4x gate_main (+400) = +2000 pada Wall HP tunggal
	return c._fortress.wall_max_hp == w0 + 2000 and c._fortress.gate_max_hp == w0 + 2000 \
		and (not c.upgrade_building("wall_outer")) and (not c.upgrade_building("gate_main"))


func _test_h04_barracks_levels_1_to_5_soldier_capacity() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	var caps: Array[int] = [c.get_soldier_capacity()]
	for i in range(4):
		c.upgrade_fortress()
		c.upgrade_building("barracks")
		caps.append(c.get_soldier_capacity())
	return caps == [18, 28, 40, 55, 75]


func _test_h05_warehouse_levels_1_to_5_warehouse_capacity() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	var caps: Array[int] = [c.get_warehouse_capacity()]
	for i in range(4):
		c.upgrade_fortress()
		c.upgrade_building("warehouse")
		caps.append(c.get_warehouse_capacity())
	return caps == [100, 150, 220, 300, 400]


func _test_h06_training_facility_levels_1_to_5_exp_yield() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	var yields: Array[int] = [c.get_training_exp_yield()]
	for i in range(4):
		c.upgrade_fortress()
		c.upgrade_building("training_facility")
		yields.append(c.get_training_exp_yield())
	return yields == [40, 50, 60, 70, 80]


func _test_h07_mercenary_guild_levels_1_to_5_hero_roster_capacity() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	var caps: Array[int] = [c.get_hero_roster_capacity()]
	for i in range(4):
		c.upgrade_fortress()
		c.upgrade_building("mercenary_guild")
		caps.append(c.get_hero_roster_capacity())
	return caps == [6, 8, 10, 12, 15]


func _test_h08_construction_area_levels_1_to_5_worker_capacity() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	var caps: Array[int] = [c.get_worker_capacity()]
	for i in range(4):
		c.upgrade_fortress()
		c.upgrade_building("construction_area")
		caps.append(c.get_worker_capacity())
	return caps == [18, 24, 32, 42, 55]


func _test_h09_blacksmith_levels_1_to_5_discount_and_max_tier() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	for target in range(2, 6):
		c.upgrade_fortress()
		if not c.upgrade_building("blacksmith"):
			return false
		if c.get_blacksmith_max_tier() != target:
			return false
	return is_equal_approx(c.get_blacksmith_discount(), 0.20) and c.get_blacksmith_max_tier() == 5


func _test_h10_building_fortress_prerequisite_insufficient_resource_and_rollback() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	# Fortress Lv 1 -> barracks Lv 2 rejected by FORTRESS_LEVEL_REQUIRED
	var req_res: Dictionary = c.upgrade_building_with_result("barracks")
	# Fortress Lv 4 requires Rare Material: strip Rare Material and verify rollback
	c.upgrade_fortress() # 2
	c.upgrade_fortress() # 3
	c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 0)
	var before: Dictionary = c.get_all_resources()
	var mat_res: Dictionary = c.upgrade_building_with_result("fortress_main")
	return (not bool(req_res["success"])) and str(req_res["reason"]) == "FORTRESS_LEVEL_REQUIRED" \
		and (not bool(mat_res["success"])) and str(mat_res["reason"]) == "INSUFFICIENT_RARE_MATERIAL" \
		and c.get_all_resources() == before and c.get_fortress_level() == 3


# ==============================================================================
# GROUP I: HERO PROGRESSION (8 TESTS)
# ==============================================================================

func _test_i01_hero_current_and_potential_star_cannot_exceed_potential() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	var h := HeroModel.new("h_cap", "CapHero", 2, 2, HeroRole.KNIGHT, HeroLifecycleState.ROSTER_ACTIVE)
	h.level = 20
	c.add_hero(h)
	var res: Dictionary = c.ascend_hero_with_result("h_cap")
	return (not bool(res["success"])) and str(res["reason"]) == "MAX_POTENTIAL_STAR" and h.current_star == 2


func _test_i02_hero_low_star_ascension_gold_only() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 0)
	c.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 0)
	var h := c.get_hero("hero_alder") # 1★ / 4★
	h.level = 10
	var ok1: bool = c.ascend_hero("hero_alder") # 150 G
	h.level = 20
	var ok2: bool = c.ascend_hero("hero_alder") # 300 G
	return ok1 and ok2 and h.current_star == 3 and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 50


func _test_i03_hero_3_to_4_star_requires_gold_and_rare_material() -> bool:
	var c := _new_coordinator()
	var h := HeroModel.new("h_34", "Star34", 3, 5, HeroRole.MAGE, HeroLifecycleState.ROSTER_ACTIVE)
	h.level = 30
	c.add_hero(h)
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 450)
	c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 0)
	var fail_r: Dictionary = c.ascend_hero_with_result("h_34")
	c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 1)
	var ok_r: Dictionary = c.ascend_hero_with_result("h_34")
	return (not bool(fail_r["success"])) and str(fail_r["reason"]) == "INSUFFICIENT_MATERIAL" \
		and bool(ok_r["success"]) and h.current_star == 4 and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 0 \
		and c.get_rare_materials() == 0


func _test_i04_hero_4_to_5_star_requires_gold_rare_and_monster_core() -> bool:
	var c := _new_coordinator()
	var h := HeroModel.new("h_45", "Star45", 4, 5, HeroRole.ARCHER, HeroLifecycleState.ROSTER_ACTIVE)
	h.level = 40
	c.add_hero(h)
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 600)
	c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 2)
	c.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 0)
	var fail_r: Dictionary = c.ascend_hero_with_result("h_45")
	c.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 1)
	var ok_r: Dictionary = c.ascend_hero_with_result("h_45")
	return (not bool(fail_r["success"])) and str(fail_r["reason"]) == "INSUFFICIENT_MATERIAL" \
		and bool(ok_r["success"]) and h.current_star == 5 and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 0 \
		and c.get_rare_materials() == 0 and c.get_monster_cores() == 0


func _test_i05_hero_ascension_insufficient_gold_and_material_locks() -> bool:
	var c := _new_coordinator()
	var h := HeroModel.new("h_lck", "LockHero", 3, 5, HeroRole.PRIEST, HeroLifecycleState.ROSTER_ACTIVE)
	h.level = 30
	c.add_hero(h)
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 100)
	c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 5)
	var g_lock: Dictionary = c.get_hero_ascension_preview("h_lck")
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 0)
	var m_lock: Dictionary = c.get_hero_ascension_preview("h_lck")
	return (not bool(g_lock["can_ascend"])) and str(g_lock["reason"]) == "INSUFFICIENT_GOLD" \
		and (not bool(m_lock["can_ascend"])) and str(m_lock["reason"]) == "INSUFFICIENT_MATERIAL"


func _test_i06_hero_ascension_snapshot_consistency_and_clone_isolation() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	c.get_hero("hero_alder").level = 10
	c.ascend_hero("hero_alder")
	var snap: GameStateSnapshot = c.get_current_state()
	var found_star: int = 0
	for hd in snap.heroes_data:
		if str(hd["hero_id"]) == "hero_alder":
			found_star = int(hd["current_star"])
			hd["current_star"] = 5
	var h_clone: HeroModel = c.get_hero("hero_alder").clone()
	h_clone.current_star = 5
	return found_star == 2 and c.get_hero("hero_alder").current_star == 2


func _test_i07_hero_training_dynamic_exp_yield_not_hardcoded_40() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	c.upgrade_fortress() # Lv 2
	c.upgrade_building("training_facility") # Lv 2
	c.upgrade_fortress() # Lv 3
	c.upgrade_building("training_facility") # Lv 3 -> 60 EXP
	var h := c.get_hero("hero_alder")
	var exp0: int = h.current_exp
	var ok: bool = c.train_hero("hero_alder")
	return ok and h.current_exp == exp0 + 60 and h.current_exp != exp0 + 40


func _test_i08_hero_training_fatigue_and_once_per_wave_rules() -> bool:
	var c := _new_coordinator()
	var h := c.get_hero("hero_alder")
	var fat0: int = h.fatigue
	var ok1: bool = c.train_hero("hero_alder")
	var ok2: bool = c.train_hero("hero_alder") # Second time same wave MUST fail
	return ok1 and (not ok2) and h.fatigue == fat0 + 15 and c.has_hero_trained_this_wave("hero_alder")


# ==============================================================================
# GROUP J: UPKEEP & DEFICIT (7 TESTS)
# ==============================================================================

func _test_j01_upkeep_civilian_soldier_mercenary_total_formula() -> bool:
	var c := _new_coordinator()
	c._population.hire_mercenaries(2) # 2 * 18 = 36
	var tel: Dictionary = c.get_upkeep_telemetry()
	var exp_civ: int = c._population.civilians * 3
	var exp_sol: int = 2 * 5 + 2 * 6 + 2 * 6 # 2 SWORDSMAN, 2 SHIELD_INFANTRY, 2 ARCHER
	var exp_merc: int = 36
	return int(tel["civilian_upkeep"]) == exp_civ and int(tel["soldier_upkeep"]) == exp_sol \
		and int(tel["mercenary_upkeep"]) == exp_merc and int(tel["total_upkeep"]) == exp_civ + exp_sol + exp_merc


func _test_j02_upkeep_paid_amount_and_paid_status_when_sufficient() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	var cyc: Dictionary = c.process_cycle()
	var tel: Dictionary = c.get_upkeep_telemetry()
	return (not bool(cyc["has_deficit"])) and int(cyc["unpaid_amount"]) == 0 \
		and int(tel["paid_amount"]) == int(tel["total_upkeep"]) and str(tel["status"]) == "PAID"


func _test_j03_upkeep_deficit_status_unpaid_amount_and_zero_gold_floor() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 10)
	var tel_before: Dictionary = c.get_upkeep_telemetry()
	var total_due: int = int(tel_before["total_upkeep"])
	var cyc: Dictionary = c.process_cycle()
	var tel_after: Dictionary = c.get_upkeep_telemetry()
	return bool(cyc["has_deficit"]) and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 0 \
		and int(cyc["unpaid_amount"]) == total_due - 10 and int(tel_after["paid_amount"]) == 10 \
		and str(tel_after["status"]) == "DEFICIT"


func _test_j04_upkeep_deficit_morale_penalty_and_floor_30() -> bool:
	var c := _new_coordinator()
	c._population.morale = 40
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 0)
	c.process_cycle()
	var m1: int = c._population.morale # 40 - 15 clamped to 30
	c.process_cycle()
	var m2: int = c._population.morale # stays >= 30
	return m1 == 30 and m2 == 30


func _test_j05_repeated_deficit_cycles_stable_no_infinite_debt() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 0)
	var expected_cycle_upkeep: int = int(c.get_upkeep_telemetry()["total_upkeep"])
	for i in range(10):
		c.process_cycle()
		if c.get_resource(ResourceLedger.RESOURCE_GOLD) != 0 or c._population.morale < 30:
			return false
	# Unpaid amount reflects last cycle only (no runaway cumulative debt)
	return c.get_unpaid_upkeep_amount() == expected_cycle_upkeep


func _test_j06_deficit_recovers_cleanly_after_gold_income() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 0)
	c.process_cycle()
	var was_def: bool = c.has_economic_deficit()
	c.add_resource(ResourceLedger.RESOURCE_GOLD, 500)
	c.process_cycle()
	return was_def and (not c.has_economic_deficit()) and c.get_unpaid_upkeep_amount() == 0


func _test_j07_upkeep_telemetry_authority_in_economy_manager_not_ui() -> bool:
	var c := _new_coordinator()
	var ctrl := GameController.new()
	ctrl.setup(c)
	var from_econ: Dictionary = c._economy.get_upkeep_telemetry(c._population)
	var from_ctrl: Dictionary = ctrl.get_upkeep_telemetry()
	var from_snap: Dictionary = c.get_current_state().economy_data.get("upkeep_telemetry", {})
	return from_econ == from_ctrl and from_econ == from_snap


# ==============================================================================
# GROUP K: STATE LOCK MATRIX (6 TESTS)
# ==============================================================================

func _test_k01_state_lock_matrix_preparation() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	c.convert_civilian_to_worker(2)
	c.allocate_workers(1, 0, 1)
	c._fortress.take_damage(50)
	c.get_hero("hero_alder").level = 10
	var sid: String = str(c.get_merchant_inventory()[0]["slot_id"])
	return c.can_purchase_merchant_item(sid, 1) and c.refresh_merchant_stock() \
		and c.can_repair_structure("FORTRESS", 50) and c.can_recruit_hero() \
		and c.can_ascend_hero("hero_alder") and c.can_train_hero("hero_alder") \
		and c.can_upgrade_fortress() and c.can_start_construction("fortress_main", 50, 100)


func _test_k02_state_lock_matrix_wave_preview() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	c.convert_civilian_to_worker(2)
	c.allocate_workers(1, 0, 1)
	c._fortress.take_damage(50)
	c.get_hero("hero_alder").level = 10
	c.inspect_wave()
	var sid: String = str(c.get_merchant_inventory()[0]["slot_id"])
	return c.can_purchase_merchant_item(sid, 1) and c.refresh_merchant_stock() \
		and c.can_repair_structure("FORTRESS", 50) and c.can_ascend_hero("hero_alder") \
		and c.can_upgrade_fortress() and (not c.recruit_soldier("SWORDSMAN", 1))


func _test_k03_state_lock_matrix_battle() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	c.convert_civilian_to_worker(2)
	c.allocate_workers(1, 0, 1)
	c._fortress.take_damage(50)
	c._warehouse.append(EquipmentModel.new("SWORD", 1, 50, 1))
	c.get_hero("hero_alder").level = 10
	c.inspect_wave()
	c.start_battle()
	var sid: String = str(c.get_merchant_inventory()[0]["slot_id"])
	return (not c.can_purchase_merchant_item(sid, 1)) and (not c.refresh_merchant_stock()) \
		and (not c.repair_structure("FORTRESS", 50)) and (not c.repair_equipment("SWORD", 1)) \
		and (not c.recruit_soldier("SWORDSMAN", 1)) and c.recruit_hero("KNIGHT") == null \
		and (not c.ascend_hero("hero_alder")) and (not c.train_hero("hero_alder")) \
		and (not c.upgrade_fortress()) and (not c.start_construction("fortress_main", 50, 100))


func _test_k04_state_lock_matrix_result() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	c.get_hero("hero_alder").level = 10
	c.get_state_machine().reset(GameplayStateMachine.STATE_RESULT)
	var sid: String = str(c.get_merchant_inventory()[0]["slot_id"])
	return (not c.can_purchase_merchant_item(sid, 1)) and (not c.refresh_merchant_stock()) \
		and (not c.can_upgrade_fortress()) and (not c.can_ascend_hero("hero_alder")) \
		and (not c.recruit_soldier("SWORDSMAN", 1))


func _test_k05_state_lock_matrix_recovery() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	c.get_hero("hero_alder").level = 10
	c.get_state_machine().reset(GameplayStateMachine.STATE_RECOVERY)
	var sid: String = str(c.get_merchant_inventory()[0]["slot_id"])
	# Canonical contract: progression allowed in RECOVERY; merchant strictly PREPARATION/WAVE_PREVIEW
	return (not c.can_purchase_merchant_item(sid, 1)) and (not c.refresh_merchant_stock()) \
		and c.can_upgrade_fortress() and c.can_ascend_hero("hero_alder") \
		and c.settle_battle_rewards({
			"victory": true, "game_over": false, "wave": 1, "settlement_id": "k05_rec",
			"loot_gold": 50, "loot_monster_core": 0, "loot_monster_material": 0
		})


func _test_k06_state_lock_matrix_game_over() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	c.convert_civilian_to_worker(2)
	c.allocate_workers(1, 0, 1)
	c._fortress.take_damage(50)
	c._warehouse.append(EquipmentModel.new("SWORD", 1, 50, 1))
	c.get_hero("hero_alder").level = 10
	c.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	var sid: String = str(c.get_merchant_inventory()[0]["slot_id"])
	return (not c.can_purchase_merchant_item(sid, 1)) and (not c.refresh_merchant_stock()) \
		and (not c.can_repair_structure("FORTRESS", 50)) and (not c.repair_equipment("SWORD", 1)) \
		and (not c.can_recruit_hero()) and (not c.recruit_soldier("SWORDSMAN", 1)) \
		and (not c.can_ascend_hero("hero_alder")) and (not c.can_train_hero("hero_alder")) \
		and (not c.can_upgrade_fortress()) and (not c.can_start_construction("fortress_main", 50, 100)) \
		and (not c.settle_battle_rewards({
			"victory": true, "game_over": false, "wave": 1, "settlement_id": "k06_go",
			"loot_gold": 50, "loot_monster_core": 0, "loot_monster_material": 0
		})) and c.process_cycle().is_empty()


# ==============================================================================
# GROUP L: SNAPSHOT / CLONE / DETERMINISM (6 TESTS)
# ==============================================================================

func _test_l01_snapshot_deep_copy_resources_and_merchant() -> bool:
	var c := _new_coordinator()
	var s1: GameStateSnapshot = c.get_current_state()
	var s2: GameStateSnapshot = s1.clone()
	s2.resources_data["GOLD"] = 99999
	s2.merchant_data["slots"][0]["stock_quantity"] = 0
	return int(s1.resources_data["GOLD"]) == 150 and int(s1.merchant_data["slots"][0]["stock_quantity"]) > 0


func _test_l02_snapshot_deep_copy_progression_buildings_and_heroes() -> bool:
	var c := _new_coordinator()
	var s1: GameStateSnapshot = c.get_current_state()
	var s2: GameStateSnapshot = s1.clone()
	s2.progression_data["fortress_level"] = 5
	s2.buildings_data[0]["level"] = 5
	s2.heroes_data[0]["current_star"] = 5
	return int(s1.progression_data["fortress_level"]) == 1 \
		and int(s1.buildings_data[0]["level"]) == 1 \
		and int(s1.heroes_data[0]["current_star"]) == 1


func _test_l03_snapshot_deep_copy_upkeep_telemetry() -> bool:
	var c := _new_coordinator()
	var s1: GameStateSnapshot = c.get_current_state()
	var s2: GameStateSnapshot = s1.clone()
	s2.economy_data["upkeep_telemetry"]["total_upkeep"] = 99999
	return int(s1.economy_data["upkeep_telemetry"]["total_upkeep"]) != 99999


func _test_l04_snapshot_dictionary_roundtrip_preserves_economy_state() -> bool:
	var c := _new_coordinator(1357)
	_grant_abundant(c)
	c.upgrade_fortress()
	c.upgrade_building("barracks")
	var s1: GameStateSnapshot = c.get_current_state()
	var d: Dictionary = s1.to_dictionary()
	var s2: GameStateSnapshot = GameStateSnapshot.from_dictionary(d)
	return s1.resources_data == s2.resources_data and s1.merchant_data == s2.merchant_data \
		and s1.progression_data == s2.progression_data and s1.buildings_data == s2.buildings_data


func _test_l05_two_coordinators_identical_actions_identical_state() -> bool:
	var c1 := _new_coordinator(2468)
	var c2 := _new_coordinator(2468)
	for c in [c1, c2]:
		c.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
		var sid: String = str(c.get_merchant_inventory()[0]["slot_id"])
		c.purchase_merchant_item(sid, 5)
		c.upgrade_fortress()
		c.train_hero("hero_alder")
		c.inspect_wave()
		c.start_battle()
		c.execute_battle()
		c.proceed_from_result()
	return c1.get_current_state().to_dictionary() == c2.get_current_state().to_dictionary()


func _test_l06_mutating_emitted_snapshot_does_not_mutate_coordinator() -> bool:
	var c := _new_coordinator()
	var captured: Array = []
	c.state_changed.connect(func(snap: GameStateSnapshot):
		snap.resources_data["GOLD"] = 0
		snap.progression_data["soldier_capacity"] = 999
		captured.append(snap)
	)
	c.add_resource(ResourceLedger.RESOURCE_GOLD, 100)
	return not captured.is_empty() and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 250 and c.get_soldier_capacity() == 18


# ==============================================================================
# GROUP M: 50-WAVE ECONOMIC STRESS TEST (4 TESTS)
# ==============================================================================

func _ensure_stress_cache() -> void:
	if _stress_cache_a.is_empty():
		_stress_cache_a = _run_50_wave_stress(77701)
	if _stress_cache_b.is_empty():
		_stress_cache_b = _run_50_wave_stress(77701)


func _test_m01_50_wave_full_economy_stress_invariants() -> bool:
	_ensure_stress_cache()
	var r: Dictionary = _stress_cache_a
	return int(r["waves_completed"]) == 50 and bool(r["all_invariants_ok"]) and bool(r["no_dup_settlement"])


func _test_m02_50_wave_stress_population_and_warehouse_conservation() -> bool:
	_ensure_stress_cache()
	var r: Dictionary = _stress_cache_a
	return int(r["waves_completed"]) == 50 and bool(r["pop_ok"]) and bool(r["wh_ok"])


func _test_m03_50_wave_stress_progression_and_blacksmith_60_cap() -> bool:
	_ensure_stress_cache()
	var r: Dictionary = _stress_cache_a
	return int(r["waves_completed"]) == 50 and bool(r["prog_ok"]) and bool(r["cap60_ok"])


func _test_m04_50_wave_stress_bit_identical_determinism() -> bool:
	_ensure_stress_cache()
	return _stress_cache_a["final_snapshot_dict"] == _stress_cache_b["final_snapshot_dict"] \
		and _stress_cache_a["final_resources"] == _stress_cache_b["final_resources"]


# ==============================================================================
# GROUP N: ECONOMIC BALANCE SANITY (5 TESTS)
# ==============================================================================

func _test_n01_no_unbounded_exponential_gold_or_material_growth() -> bool:
	_ensure_stress_cache()
	var max_g: int = int(_stress_cache_a["max_gold"])
	var max_c: int = int(_stress_cache_a["max_core"])
	var max_m: int = int(_stress_cache_a["max_mat"])
	# Over 50 waves (Phase 8D Threat Budget ceil(w/5)*200 -> ~55k cumulative threat), resources must remain bounded linearly below runaway exponential explosion
	return max_g >= 0 and max_g < 1000000 and max_c >= 0 and max_c < 100000 and max_m >= 0 and max_m < 100000


func _test_n02_no_duplicate_reward_settlement_across_waves() -> bool:
	_ensure_stress_cache()
	return bool(_stress_cache_a["no_dup_settlement"])


func _test_n03_no_infinite_merchant_arbitrage_loop() -> bool:
	var c := _new_coordinator()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 2000)
	var spent_total: int = 0
	for _r in range(5):
		for slot in c.get_merchant_inventory():
			var sid: String = str(slot["slot_id"])
			var p: int = int(slot["unit_price"])
			if c.can_purchase_merchant_item(sid, 1):
				var res: Dictionary = c.purchase_merchant_item(sid, 1)
				if bool(res["success"]):
					spent_total += p
		c.refresh_merchant_stock()
	return spent_total > 0 and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 2000 - spent_total


func _test_n04_capacities_and_progression_levels_bounded_within_spec() -> bool:
	var c := _new_coordinator()
	_grant_abundant(c)
	for i in range(6):
		c.upgrade_fortress()
		c.upgrade_building("barracks")
		c.upgrade_building("warehouse")
		c.upgrade_building("construction_area")
		c.upgrade_building("mercenary_guild")
		c.upgrade_building("training_facility")
		c.upgrade_building("blacksmith")
	return c.get_fortress_level() == 5 and c.get_soldier_capacity() == 75 \
		and c.get_warehouse_capacity() == 400 and c.get_worker_capacity() == 55 \
		and c.get_hero_roster_capacity() == 15 and c.get_training_exp_yield() == 80 \
		and c.get_blacksmith_discount() <= 0.60


func _test_n05_no_negative_values_or_nan_across_full_snapshot() -> bool:
	_ensure_stress_cache()
	var d: Dictionary = _stress_cache_a["final_snapshot_dict"]
	var res: Dictionary = d.get("resources_data", {})
	for k in res:
		if int(res[k]) < 0:
			return false
	var prog: Dictionary = d.get("progression_data", {})
	for k in prog:
		var v = prog[k]
		if (v is float and (is_nan(v) or is_inf(v) or v < 0.0)) or (v is int and v < 0):
			return false
	return true


# ==============================================================================
# GROUP O: UX INTEGRATION REGRESSION (6 TESTS)
# ==============================================================================

func _test_o01_ux_treasury_5_resources_deficit_banner_and_economy_summary() -> bool:
	var s := _create_scene_session()
	var c: GameCoordinator = s["coordinator"]
	var v: PrototypeDebugView = s["view"]
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 10)
	c.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 3)
	c.set_resource(ResourceLedger.RESOURCE_MONSTER_MATERIAL, 11)
	c.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 7)
	c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 2)
	c.process_cycle()
	var t_txt: String = v.get_treasury_summary_text()
	var d_txt: String = v.get_deficit_banner_text()
	var e_txt: String = v.get_economy_summary_text()
	var ok: bool = ("Gold" in t_txt) and ("Monster Core" in t_txt) and ("3" in t_txt) \
		and ("Monster Material" in t_txt) and ("11" in t_txt) \
		and ("Basic Material" in t_txt) and ("7" in t_txt) \
		and ("Rare Material" in t_txt) and ("2" in t_txt) \
		and ("ECONOMIC DEFICIT" in d_txt) and ("POPULATION:" in e_txt) and ("SOLDIERS:" in e_txt) \
		and ("WORKERS:" in e_txt) and ("HEROES:" in e_txt) and ("WAREHOUSE:" in e_txt)
	_cleanup_scene(s)
	return ok


func _test_o02_ux_upkeep_telemetry_and_merchant_status_tags() -> bool:
	var s := _create_scene_session()
	var c: GameCoordinator = s["coordinator"]
	var v: PrototypeDebugView = s["view"]
	var up_txt: String = v.get_upkeep_telemetry_text()
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 0)
	var sid: String = str(c.get_merchant_inventory()[0]["slot_id"])
	var m_lbl := _find_label_by_name(v.get_merchant_container(), "LblMerchantSlot_" + sid)
	var ok: bool = ("Civilian" in up_txt) and ("Soldiers" in up_txt) and ("Mercenaries" in up_txt) \
		and ("Status:" in up_txt) and m_lbl != null and ("INSUFFICIENT GOLD" in m_lbl.text)
	_cleanup_scene(s)
	return ok


func _test_o03_ux_building_upgrade_and_hero_ascension_previews() -> bool:
	var s := _create_scene_session()
	var c: GameCoordinator = s["coordinator"]
	var v: PrototypeDebugView = s["view"]
	var h := HeroModel.new("h_ux", "UxStar", 4, 5, HeroRole.KNIGHT, HeroLifecycleState.ROSTER_ACTIVE)
	h.level = 40
	c.add_hero(h)
	v._selected_hero_id = "h_ux"
	v._on_state_changed(c.get_current_state())
	var b_prev: Dictionary = c.get_building_upgrade_preview("fortress_main")
	var h_lbl := _find_label_by_name(v.get_hero_detail_container(), "LblHeroAscensionPreview")
	var ok: bool = int(b_prev.get("current_level", 0)) == 1 and int(b_prev.get("costs", {}).get("GOLD", 0)) == 75 \
		and h_lbl != null and ("600 Gold" in h_lbl.text) and ("2 Rare Material" in h_lbl.text) and ("1 Monster Core" in h_lbl.text)
	_cleanup_scene(s)
	return ok


func _test_o04_ux_dynamic_training_exp_and_blacksmith_60_cap() -> bool:
	var s := _create_scene_session()
	var c: GameCoordinator = s["coordinator"]
	var v: PrototypeDebugView = s["view"]
	_grant_abundant(c)
	for i in range(4):
		c.upgrade_fortress()
		c.upgrade_building("blacksmith")
		c.upgrade_building("training_facility")
	c.convert_civilian_to_worker(5)
	c.allocate_workers(0, 5, 0)
	v._selected_hero_id = "hero_alder"
	v._on_state_changed(c.get_current_state())
	var trn_btn := _find_button_by_name(v.get_hero_detail_container(), "BtnTrainHero")
	var smith_txt: String = v.get_blacksmith_summary_text()
	var ok: bool = trn_btn != null and ("+80 EXP" in trn_btn.text) \
		and ("Effective Discount: 60%" in smith_txt) and ("Maximum: 60%" in smith_txt) and (not ("75%" in smith_txt))
	_cleanup_scene(s)
	return ok


func _test_o05_ux_warehouse_capacity_and_structured_feedback() -> bool:
	var s := _create_scene_session()
	var c: GameCoordinator = s["coordinator"]
	var v: PrototypeDebugView = s["view"]
	_grant_abundant(c)
	var wh_txt: String = v.get_warehouse_summary_text()
	v._action_upgrade_building("fortress_main")
	var fb_up: String = v.get_feedback_text()
	var sid: String = str(c.get_merchant_inventory()[0]["slot_id"])
	v._action_purchase_merchant(sid, 1)
	var fb_buy: String = v.get_feedback_text()
	var ok: bool = ("Warehouse Capacity: 50 / 100" in wh_txt) \
		and ("UPGRADE SUCCESS" in fb_up) and ("PURCHASE SUCCESS" in fb_buy)
	_cleanup_scene(s)
	return ok


func _test_o06_ux_state_locks_and_44x44_touch_targets() -> bool:
	var s := _create_scene_session()
	var c: GameCoordinator = s["coordinator"]
	var v: PrototypeDebugView = s["view"]
	v._selected_hero_id = "hero_alder"
	v._on_state_changed(c.get_current_state())

	var all_btns: Array = []
	_collect_buttons(v.get_merchant_container(), all_btns)
	all_btns.append(v.get_next_day_button())
	all_btns.append(v.get_recruit_soldier_button())
	var touch_ok: bool = not all_btns.is_empty()
	for b in all_btns:
		var btn: Button = b as Button
		if btn == null or btn.custom_minimum_size.x < 44.0 or btn.custom_minimum_size.y < 44.0:
			touch_ok = false

	c.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	c._update_snapshot()
	c.state_changed.emit(c.get_current_state())
	var btn_asc := _find_button_by_name(v.get_hero_detail_container(), "BtnAscendHero")
	var btn_m := _find_button_by_name(v.get_merchant_container(), "BtnMerchantRefreshDebug")
	var lock_ok: bool = btn_asc != null and btn_asc.disabled and btn_m != null and btn_m.disabled and v.get_next_day_button().disabled
	_cleanup_scene(s)
	return touch_ok and lock_ok
