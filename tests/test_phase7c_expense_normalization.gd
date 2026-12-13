extends SceneTree

## TestPhase7CExpenseNormalization
## Test suite otomatis untuk memvalidasi implementasi Phase 7C:
## Expense Normalization & Dynamic Sinks (ResourceLedger, EconomyManager, GameCoordinator, GameController).
##
## Memvalidasi 38 pengujian fungsional, integritas, deterministik, dan stres yang terbagi dalam 7 kelompok:
## Group A: Gold Authority & Invariants (Tests A1-A5)
## Group B: Structure Repair Normalization (Tests B1-B6)
## Group C: Equipment Repair Normalization (Tests C1-C6)
## Group D: Hero & Recruitment Sinks (Tests D1-D7)
## Group E: Upkeep, Salary & Deficit Behavior (Tests E1-E7)
## Group F: Snapshot & View State Integration (Tests F1-F4)
## Group G: Stress & Reward Integration (Tests G1-G3)

const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const GameController = preload("res://scripts/presentation/controllers/game_controller.gd")
const ResourceLedger = preload("res://scripts/domain/model/resource_ledger.gd")
const GameStateSnapshot = preload("res://scripts/domain/state/game_state_snapshot.gd")
const GameplayStateMachine = preload("res://scripts/application/state_machine/gameplay_state_machine.gd")
const EconomyManager = preload("res://scripts/simulation/economy_manager.gd")
const PopulationModel = preload("res://scripts/domain/model/population_model.gd")
const FortressModel = preload("res://scripts/domain/model/fortress_model.gd")
const EquipmentModel = preload("res://scripts/domain/model/equipment_model.gd")
const HeroModel = preload("res://scripts/domain/model/hero_model.gd")
const HeroRole = preload("res://scripts/domain/model/hero_role.gd")
const HeroLifecycleState = preload("res://scripts/domain/model/hero_lifecycle_state.gd")


func _init() -> void:
	print("================================================================")
	print("RUNNING PHASE 7C EXPENSE NORMALIZATION & DYNAMIC SINKS TESTS")
	print("================================================================")

	var passed: int = 0
	var failed: int = 0

	var test_list: Array = [
		# Group A: Gold Authority & Invariants
		{"name": "test_a1_all_sinks_consume_from_resource_ledger", "fn": Callable(self, "_test_a1_all_sinks_consume_from_resource_ledger")},
		{"name": "test_a2_no_sink_allows_negative_gold", "fn": Callable(self, "_test_a2_no_sink_allows_negative_gold")},
		{"name": "test_a3_can_afford_strictly_checks_balance", "fn": Callable(self, "_test_a3_can_afford_strictly_checks_balance")},
		{"name": "test_a4_atomic_failure_on_insufficient_gold", "fn": Callable(self, "_test_a4_atomic_failure_on_insufficient_gold")},
		{"name": "test_a5_game_over_rejects_all_expense_sinks", "fn": Callable(self, "_test_a5_game_over_rejects_all_expense_sinks")},

		# Group B: Structure Repair Normalization
		{"name": "test_b1_fortress_repair_spends_gold_from_ledger", "fn": Callable(self, "_test_b1_fortress_repair_spends_gold_from_ledger")},
		{"name": "test_b2_wall_repair_spends_gold_from_ledger", "fn": Callable(self, "_test_b2_wall_repair_spends_gold_from_ledger")},
		{"name": "test_b3_gate_repair_spends_gold_from_ledger", "fn": Callable(self, "_test_b3_gate_repair_spends_gold_from_ledger")},
		{"name": "test_b4_structure_repair_insufficient_gold_fails_atomically", "fn": Callable(self, "_test_b4_structure_repair_insufficient_gold_fails_atomically")},
		{"name": "test_b5_structure_repair_full_hp_rejected", "fn": Callable(self, "_test_b5_structure_repair_full_hp_rejected")},
		{"name": "test_b6_structure_repair_rollback_on_zero_repair", "fn": Callable(self, "_test_b6_structure_repair_rollback_on_zero_repair")},

		# Group C: Equipment Repair Normalization
		{"name": "test_c1_equipment_repair_tier_based_cost_calculation", "fn": Callable(self, "_test_c1_equipment_repair_tier_based_cost_calculation")},
		{"name": "test_c2_equipment_repair_blacksmith_discount_applied", "fn": Callable(self, "_test_c2_equipment_repair_blacksmith_discount_applied")},
		{"name": "test_c3_equipment_repair_spends_from_ledger", "fn": Callable(self, "_test_c3_equipment_repair_spends_from_ledger")},
		{"name": "test_c4_equipment_repair_insufficient_gold_fails_atomically", "fn": Callable(self, "_test_c4_equipment_repair_insufficient_gold_fails_atomically")},
		{"name": "test_c5_equipment_repair_warehouse_conservation", "fn": Callable(self, "_test_c5_equipment_repair_warehouse_conservation")},
		{"name": "test_c6_equipment_repair_battle_lock", "fn": Callable(self, "_test_c6_equipment_repair_battle_lock")},

		# Group D: Hero & Recruitment Sinks
		{"name": "test_d1_hero_recruitment_spends_500_gold_from_ledger", "fn": Callable(self, "_test_d1_hero_recruitment_spends_500_gold_from_ledger")},
		{"name": "test_d2_hero_recruitment_insufficient_gold_fails_atomically", "fn": Callable(self, "_test_d2_hero_recruitment_insufficient_gold_fails_atomically")},
		{"name": "test_d3_hero_ascension_spends_star_x_150_gold", "fn": Callable(self, "_test_d3_hero_ascension_spends_star_x_150_gold")},
		{"name": "test_d4_hero_ascension_insufficient_gold_fails_atomically", "fn": Callable(self, "_test_d4_hero_ascension_insufficient_gold_fails_atomically")},
		{"name": "test_d5_hero_training_fatigue_and_exp_without_gold_drain", "fn": Callable(self, "_test_d5_hero_training_fatigue_and_exp_without_gold_drain")},
		{"name": "test_d6_soldier_recruitment_converts_civilians_zero_sum", "fn": Callable(self, "_test_d6_soldier_recruitment_converts_civilians_zero_sum")},
		{"name": "test_d7_construction_spends_gold_and_refunds_on_cancel", "fn": Callable(self, "_test_d7_construction_spends_gold_and_refunds_on_cancel")},

		# Group E: Upkeep, Salary & Deficit Behavior
		{"name": "test_e1_process_cycle_normal_upkeep_paid_in_full", "fn": Callable(self, "_test_e1_process_cycle_normal_upkeep_paid_in_full")},
		{"name": "test_e2_process_cycle_insufficient_gold_triggers_deficit", "fn": Callable(self, "_test_e2_process_cycle_insufficient_gold_triggers_deficit")},
		{"name": "test_e3_process_cycle_deficit_records_unpaid_amount", "fn": Callable(self, "_test_e3_process_cycle_deficit_records_unpaid_amount")},
		{"name": "test_e4_process_cycle_deficit_applies_deterministic_morale_penalty", "fn": Callable(self, "_test_e4_process_cycle_deficit_applies_deterministic_morale_penalty")},
		{"name": "test_e5_process_cycle_zero_gold_no_infinite_debt", "fn": Callable(self, "_test_e5_process_cycle_zero_gold_no_infinite_debt")},
		{"name": "test_e6_process_cycle_recovery_when_funds_restored", "fn": Callable(self, "_test_e6_process_cycle_recovery_when_funds_restored")},
		{"name": "test_e7_repair_workers_skip_when_budget_insufficient", "fn": Callable(self, "_test_e7_repair_workers_skip_when_budget_insufficient")},

		# Group F: Snapshot & View State Integration
		{"name": "test_f1_snapshot_reflects_deficit_telemetry", "fn": Callable(self, "_test_f1_snapshot_reflects_deficit_telemetry")},
		{"name": "test_f2_snapshot_serialization_roundtrip_with_deficit", "fn": Callable(self, "_test_f2_snapshot_serialization_roundtrip_with_deficit")},
		{"name": "test_f3_controller_delegates_deficit_queries", "fn": Callable(self, "_test_f3_controller_delegates_deficit_queries")},
		{"name": "test_f4_zero_desync_between_ledger_and_economy_manager", "fn": Callable(self, "_test_f4_zero_desync_between_ledger_and_economy_manager")},

		# Group G: Stress & Reward Integration
		{"name": "test_g1_repeated_transactions_and_expenses_conservation", "fn": Callable(self, "_test_g1_repeated_transactions_and_expenses_conservation")},
		{"name": "test_g2_phase7b_victory_rewards_flow_into_phase7c_upkeep", "fn": Callable(self, "_test_g2_phase7b_victory_rewards_flow_into_phase7c_upkeep")},
		{"name": "test_g3_50_wave_economic_simulation_with_sinks", "fn": Callable(self, "_test_g3_50_wave_economic_simulation_with_sinks")}
	]

	for t in test_list:
		var ok: bool = false
		var err_msg: String = ""
		var fn: Callable = t["fn"]
		var res = fn.call()
		if res is bool:
			ok = res
		else:
			ok = false
			err_msg = "Test did not return boolean."

		if ok:
			passed += 1
			print("[PASS] %s" % t["name"])
		else:
			failed += 1
			printerr("[FAIL] %s %s" % [t["name"], err_msg])

	print("================================================================")
	print("PHASE 7C TESTS SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [passed, failed, test_list.size()])
	print("================================================================")

	if failed > 0:
		quit(1)
	else:
		quit(0)


# ==============================================================================
# TEST SESSION HELPERS
# ==============================================================================

func _create_test_session() -> Dictionary:
	var coord := GameCoordinator.new()
	var ctrl := GameController.new()
	ctrl.setup(coord)
	coord.start_new_session()
	return {"coordinator": coord, "controller": ctrl}


func _cleanup_session(s: Dictionary) -> void:
	if s.has("controller") and is_instance_valid(s["controller"]):
		s["controller"].free()
	s.clear()


# ==============================================================================
# GROUP A: GOLD AUTHORITY & INVARIANTS
# ==============================================================================

func _test_a1_all_sinks_consume_from_resource_ledger() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	var initial_gold: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	# 1. Rekrut hero (500 gold)
	var h := coord.recruit_hero(HeroRole.KNIGHT)
	if h == null:
		_cleanup_session(session)
		return false
	var after_hero: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)
	if after_hero != initial_gold - 500:
		_cleanup_session(session)
		return false

	# 2. Mulai konstruksi (50 gold)
	coord.allocate_workers(0, 0, 2)
	var ok_c: bool = coord.start_construction("barracks", 50, 100)
	var after_constr: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return ok_c and after_constr == after_hero - 50


func _test_a2_no_sink_allows_negative_gold() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 30)

	# Coba rekrut hero (500 gold saat saldo 30)
	var h := coord.recruit_hero(HeroRole.KNIGHT)
	var gold_after: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return h == null and gold_after == 30


func _test_a3_can_afford_strictly_checks_balance() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 100)
	var afford_100: bool = coord.can_afford_resource(ResourceLedger.RESOURCE_GOLD, 100)
	var afford_101: bool = coord.can_afford_resource(ResourceLedger.RESOURCE_GOLD, 101)

	_cleanup_session(session)
	return afford_100 == true and afford_101 == false


func _test_a4_atomic_failure_on_insufficient_gold() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 10)
	var heroes_before: int = coord._heroes.size()

	var h := coord.recruit_hero(HeroRole.MAGE)
	var heroes_after: int = coord._heroes.size()
	var gold_after: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return h == null and heroes_after == heroes_before and gold_after == 10


func _test_a5_game_over_rejects_all_expense_sinks() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	coord.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)

	var ok_rec: bool = coord.can_recruit_hero()
	var ok_rep_str: bool = coord.can_repair_structure("FORTRESS", 50)
	var ok_rep_eq: bool = coord.repair_equipment("SWORD", 1)

	var gold_after: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return ok_rec == false and ok_rep_str == false and ok_rep_eq == false and gold_after == 1000


# ==============================================================================
# GROUP B: STRUCTURE REPAIR NORMALIZATION
# ==============================================================================

func _test_b1_fortress_repair_spends_gold_from_ledger() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 200)
	coord.allocate_workers(2, 0, 0)
	coord._fortress.current_hp = 900 # HP berkurang 100

	# 50 HP repair = ceil(50 * 0.15) = 8 Gold
	var ok: bool = coord.repair_structure("FORTRESS", 50)
	var cur_hp: int = coord._fortress.current_hp
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return ok and cur_hp == 950 and gold_end == 192


func _test_b2_wall_repair_spends_gold_from_ledger() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 100)
	coord.allocate_workers(2, 0, 0)
	coord._fortress.damage_wall(80) # Wall HP 920/1000

	# 40 HP repair = ceil(40 * 0.15) = 6 Gold
	var ok: bool = coord.repair_structure("WALL", 40)
	var wall_hp: int = coord._fortress.wall_hp
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return ok and wall_hp == 960 and gold_end == 94


func _test_b3_gate_repair_spends_gold_from_ledger() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 100)
	coord.allocate_workers(2, 0, 0)
	# Wall-only HP: damage_gate no-op & repair_structure("GATE") ditolak tanpa memotong Gold
	var gate_dmg: int = coord._fortress.damage_gate(60)
	coord._fortress.damage_wall(60) # Wall HP 940/1000
	var ok_gate_rep: bool = coord.repair_structure("GATE", 20)
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return gate_dmg == 0 and (not ok_gate_rep) and coord._fortress.wall_hp == 940 and gold_end == 100


func _test_b4_structure_repair_insufficient_gold_fails_atomically() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 2)
	coord.allocate_workers(2, 0, 0)
	coord._fortress.current_hp = 900 # HP 900

	# 50 HP repair butuh 8 Gold, kas cuma 2
	var ok: bool = coord.repair_structure("FORTRESS", 50)
	var cur_hp: int = coord._fortress.current_hp
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return ok == false and cur_hp == 900 and gold_end == 2


func _test_b5_structure_repair_full_hp_rejected() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 150)
	# Benteng sudah full 1000/1000
	var can_rep: bool = coord.can_repair_structure("FORTRESS", 50)
	var ok: bool = coord.repair_structure("FORTRESS", 50)
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return can_rep == false and ok == false and gold_end == 150


func _test_b6_structure_repair_rollback_on_zero_repair() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 150)
	# Coba repair invalid amount (0)
	var ok: bool = coord.repair_structure("FORTRESS", 0)
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return ok == false and gold_end == 150


# ==============================================================================
# GROUP C: EQUIPMENT REPAIR NORMALIZATION
# ==============================================================================

func _test_c1_equipment_repair_tier_based_cost_calculation() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	# Masukkan 1 damaged sword tier 1 (durability 60, max 100 -> missing 40)
	# Tier 1 cost per point = 0.20 -> 40 * 0.20 = 8 Gold
	coord.allocate_workers(0, 0, 0) # 0 blacksmith -> 0% discount
	var damaged_sword := EquipmentModel.new("SWORD", 1, 60, 1)
	coord._warehouse.append(damaged_sword)

	var cost: int = coord.get_equipment_repair_cost("SWORD", 1)
	_cleanup_session(session)
	return cost == 8


func _test_c2_equipment_repair_blacksmith_discount_applied() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	# Alokasikan 3 blacksmith worker -> discount = 3 * 0.12 = 0.36 (36%)
	coord.allocate_workers(0, 3, 0)
	var damaged_sword := EquipmentModel.new("SWORD", 1, 60, 1) # missing 40
	coord._warehouse.append(damaged_sword)

	# 40 * 0.20 * (1 - 0.36) = 8.0 * 0.64 = 5.12 -> ceil = 6 Gold
	var cost: int = coord.get_equipment_repair_cost("SWORD", 1)
	_cleanup_session(session)
	return cost == 6


func _test_c3_equipment_repair_spends_from_ledger() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 100)
	coord.allocate_workers(0, 0, 0)
	var damaged_sword := EquipmentModel.new("SWORD", 1, 60, 1)
	coord._warehouse.append(damaged_sword)

	var ok: bool = coord.repair_equipment("SWORD", 1)
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	# Biaya 8 gold, saldo 100 - 8 = 92
	return ok and gold_end == 92


func _test_c4_equipment_repair_insufficient_gold_fails_atomically() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 3) # Kurang dari 8 gold
	coord.allocate_workers(0, 0, 0)
	var damaged_sword := EquipmentModel.new("SWORD", 1, 60, 1)
	coord._warehouse.append(damaged_sword)

	var ok: bool = coord.repair_equipment("SWORD", 1)
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)
	var damaged_stock: int = coord.get_warehouse_damaged_stock("SWORD")

	_cleanup_session(session)
	return ok == false and gold_end == 3 and damaged_stock == 1


func _test_c5_equipment_repair_warehouse_conservation() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 100)
	var damaged_item := EquipmentModel.new("SPEAR", 1, 60, 3)
	coord._warehouse.append(damaged_item)

	var usable_before: int = coord.get_warehouse_usable_stock("SPEAR")
	var damaged_before: int = coord.get_warehouse_damaged_stock("SPEAR")

	# Reparasi tepat 2 dari 3
	var ok: bool = coord.repair_equipment("SPEAR", 2)

	var usable_after: int = coord.get_warehouse_usable_stock("SPEAR")
	var damaged_after: int = coord.get_warehouse_damaged_stock("SPEAR")

	_cleanup_session(session)
	return ok and usable_after == usable_before + 2 and damaged_after == damaged_before - 2


func _test_c6_equipment_repair_battle_lock() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	var damaged_item := EquipmentModel.new("BOW", 1, 50, 1)
	coord._warehouse.append(damaged_item)

	coord.get_state_machine().reset(GameplayStateMachine.STATE_BATTLE)

	var ok: bool = coord.repair_equipment("BOW", 1)
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return ok == false and gold_end == 500


# ==============================================================================
# GROUP D: HERO & RECRUITMENT SINKS
# ==============================================================================

func _test_d1_hero_recruitment_spends_500_gold_from_ledger() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 600)
	var hero := coord.recruit_hero(HeroRole.PRIEST)

	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)
	_cleanup_session(session)
	return hero != null and gold_end == 100


func _test_d2_hero_recruitment_insufficient_gold_fails_atomically() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 499)
	var count_before: int = coord._heroes.size()

	var hero := coord.recruit_hero(HeroRole.PRIEST)
	var count_after: int = coord._heroes.size()
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return hero == null and count_after == count_before and gold_end == 499


func _test_d3_hero_ascension_spends_star_x_150_gold() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 300)
	var hero: HeroModel = coord.get_hero("hero_alder") # Star 1, level cap 20
	hero.level = 20 # Memenuhi level cap untuk ascension

	# Ascension star 1 -> 2: biaya 1 * 150 = 150 Gold
	var cost: int = hero.get_ascension_cost()
	var ok: bool = coord.ascend_hero("hero_alder")
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return cost == 150 and ok == true and hero.current_star == 2 and gold_end == 150


func _test_d4_hero_ascension_insufficient_gold_fails_atomically() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 100) # Kurang dari 150
	var hero: HeroModel = coord.get_hero("hero_alder")
	hero.level = 20

	var ok: bool = coord.ascend_hero("hero_alder")
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return ok == false and hero.current_star == 1 and gold_end == 100


func _test_d5_hero_training_fatigue_and_exp_without_gold_drain() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 150)
	var hero: HeroModel = coord.get_hero("hero_alder")
	var exp_before: int = hero.current_exp
	var fatigue_before: int = hero.fatigue

	var ok: bool = coord.train_hero("hero_alder")
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return ok and hero.current_exp == exp_before + 40 and hero.fatigue == fatigue_before + 15 and gold_end == 150


func _test_d6_soldier_recruitment_converts_civilians_zero_sum() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 150)
	var civ_before: int = coord._population.get_civilian_count()
	var sol_before: int = coord._population.get_soldier_count()

	var ok: bool = coord.recruit_soldier("SWORDSMAN", 2)
	var civ_after: int = coord._population.get_civilian_count()
	var sol_after: int = coord._population.get_soldier_count()
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	# Konversi warga sipil zero-sum tanpa biaya emas di muka
	return ok and civ_after == civ_before - 2 and sol_after == sol_before + 2 and gold_end == 150


func _test_d7_construction_spends_gold_and_refunds_on_cancel() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 200)
	coord.allocate_workers(0, 0, 2)
	# Mulai proyek konstruksi 50 Gold
	var ok_start: bool = coord.start_construction("barracks", 50, 100)
	var gold_mid: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	# Batalkan konstruksi -> refund 50 Gold
	var ok_cancel: bool = coord.cancel_construction()
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	_cleanup_session(session)
	return ok_start and gold_mid == 150 and ok_cancel and gold_end == 200


# ==============================================================================
# GROUP E: UPKEEP, SALARY & DEFICIT BEHAVIOR
# ==============================================================================

func _test_e1_process_cycle_normal_upkeep_paid_in_full() -> bool:
	var pop := PopulationModel.new(10, 30, 100) # 10 warga * 3 = 30 civ upkeep
	var fort := FortressModel.new(1000, 40)
	var econ := EconomyManager.new(100) # 100 gold
	econ.set_worker_allocation(0, 0, 0, 10)

	var res: Dictionary = econ.process_cycle(pop, fort)

	return res["has_deficit"] == false and res["unpaid_amount"] == 0 and res["treasury_after"] == 70 and pop.morale == 100


func _test_e2_process_cycle_insufficient_gold_triggers_deficit() -> bool:
	var pop := PopulationModel.new(10, 30, 100) # Upkeep 30
	var fort := FortressModel.new(1000, 40)
	var econ := EconomyManager.new(10) # Saldo 10, kurang 20
	econ.set_worker_allocation(0, 0, 0, 10)

	var res: Dictionary = econ.process_cycle(pop, fort)

	return res["has_deficit"] == true and res["unpaid_amount"] == 20 and res["treasury_after"] == 0


func _test_e3_process_cycle_deficit_records_unpaid_amount() -> bool:
	var pop := PopulationModel.new(10, 30, 100)
	pop.recruit_soldier("HEAVY_INFANTRY", 4) # 4 serdadu * 10 = 40 military upkeep
	# 6 civilians * 3 = 18 civ upkeep -> total 58 upkeep
	var fort := FortressModel.new(1000, 40)
	var econ := EconomyManager.new(20)
	econ.set_worker_allocation(0, 0, 0, 6)

	var res: Dictionary = econ.process_cycle(pop, fort)

	# Total 58, ada 20 -> unpaid 38
	return res["has_deficit"] == true and res["unpaid_amount"] == 38 and econ.has_economic_deficit == true and econ.unpaid_upkeep_amount == 38


func _test_e4_process_cycle_deficit_applies_deterministic_morale_penalty() -> bool:
	var pop := PopulationModel.new(10, 30, 100)
	var fort := FortressModel.new(1000, 40)
	var econ := EconomyManager.new(5) # Defisit
	econ.set_worker_allocation(0, 0, 0, 10)

	var res: Dictionary = econ.process_cycle(pop, fort)

	# Morale harus turun 15 point deterministik (100 -> 85)
	return res["morale_penalty"] == 15 and pop.morale == 85


func _test_e5_process_cycle_zero_gold_no_infinite_debt() -> bool:
	var pop := PopulationModel.new(10, 30, 85)
	var fort := FortressModel.new(1000, 40)
	var econ := EconomyManager.new(0) # 0 gold
	econ.set_worker_allocation(0, 0, 0, 10)

	var res: Dictionary = econ.process_cycle(pop, fort)

	# Kas tetap 0, tidak menjadi minus / hutang
	return res["treasury_after"] == 0 and econ.treasury_gold == 0 and res["has_deficit"] == true and res["unpaid_amount"] == 30


func _test_e6_process_cycle_recovery_when_funds_restored() -> bool:
	var pop := PopulationModel.new(10, 30, 70)
	var fort := FortressModel.new(1000, 40)
	var econ := EconomyManager.new(0)
	econ.set_worker_allocation(0, 0, 0, 10)

	# Siklus 1: defisit
	econ.process_cycle(pop, fort)
	var def1: bool = econ.has_economic_deficit

	# Pemulihan kas (misal dari battle loot)
	econ.treasury_gold = 200

	# Siklus 2: bayar penuh
	var res2: Dictionary = econ.process_cycle(pop, fort)

	return def1 == true and res2["has_deficit"] == false and econ.has_economic_deficit == false and res2["unpaid_amount"] == 0 and res2["treasury_after"] == 170


func _test_e7_repair_workers_skip_when_budget_insufficient() -> bool:
	var pop := PopulationModel.new(10, 30, 100) # 30 civ upkeep
	var fort := FortressModel.new(1000, 40)
	fort.current_hp = 800
	var econ := EconomyManager.new(20) # 20 gold < 30 upkeep
	econ.set_worker_allocation(4, 0, 0, 10) # 4 repair worker

	var res: Dictionary = econ.process_cycle(pop, fort)

	# Karena dana untuk gaji saja defisit, reparasi benteng tidak membebankan material
	return res["repair_cost"] == 0 and res["hp_repaired"] == 0 and fort.current_hp == 800


# ==============================================================================
# GROUP F: SNAPSHOT & VIEW STATE INTEGRATION
# ==============================================================================

func _test_f1_snapshot_reflects_deficit_telemetry() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 5) # Pasti defisit saat process_cycle
	coord.process_cycle()

	var snap: GameStateSnapshot = coord.get_current_state()

	_cleanup_session(session)
	return snap.has_economic_deficit == true and snap.unpaid_upkeep_amount > 0 and (snap.economy_data.get("has_economic_deficit") == true)


func _test_f2_snapshot_serialization_roundtrip_with_deficit() -> bool:
	var snap := GameStateSnapshot.new(1, "test_session", "RECOVERY")
	snap.has_economic_deficit = true
	snap.unpaid_upkeep_amount = 45
	snap.last_upkeep_attempt = {"total_expense": 100, "unpaid_amount": 45}

	var dict: Dictionary = snap.to_dictionary()
	var restored := GameStateSnapshot.from_dictionary(dict)

	return restored.has_economic_deficit == true and restored.unpaid_upkeep_amount == 45 and int(restored.last_upkeep_attempt.get("unpaid_amount", 0)) == 45


func _test_f3_controller_delegates_deficit_queries() -> bool:
	var session: Dictionary = _create_test_session()
	var ctrl: GameController = session["controller"]
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 0)
	ctrl.process_cycle()

	var has_def: bool = ctrl.has_economic_deficit()
	var unpaid: int = ctrl.get_unpaid_upkeep_amount()
	var last_att: Dictionary = ctrl.get_last_upkeep_attempt()

	_cleanup_session(session)
	return has_def == true and unpaid > 0 and (not last_att.is_empty())


func _test_f4_zero_desync_between_ledger_and_economy_manager() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	var ledger_gold: int = coord.get_resource_ledger().get_gold()
	var econ_gold: int = coord._economy.treasury_gold

	coord.repair_structure("FORTRESS", 20)

	var ledger_after: int = coord.get_resource_ledger().get_gold()
	var econ_after: int = coord._economy.treasury_gold

	_cleanup_session(session)
	return ledger_gold == econ_gold and ledger_after == econ_after


# ==============================================================================
# GROUP G: STRESS & REWARD INTEGRATION
# ==============================================================================

func _test_g1_repeated_transactions_and_expenses_conservation() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 300)

	for i in range(100):
		# Alternating sink operations
		if i % 3 == 0:
			coord.repair_structure("FORTRESS", 10)
		elif i % 3 == 1:
			coord.add_resource(ResourceLedger.RESOURCE_GOLD, 15)
		else:
			coord.spend_resource(ResourceLedger.RESOURCE_GOLD, 5)

		var g: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)
		if g < 0:
			_cleanup_session(session)
			return false

	_cleanup_session(session)
	return true


func _test_g2_phase7b_victory_rewards_flow_into_phase7c_upkeep() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	# Set saldo awal rendah (10 Gold)
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 10)

	# Simulasikan hasil pertempuran kemenangan Wave 1 dengan reward 130 Gold
	var battle_res: Dictionary = {
		"victory": true,
		"game_over": false,
		"settlement_id": "wave_1_integration_g2",
		"loot_gold": 130,
		"loot_monster_core": 2,
		"loot_monster_material": 5,
		"is_settled": false
	}

	# Settlement reward Phase 7B
	var ok_settle: bool = coord.settle_battle_rewards(battle_res)
	if not ok_settle:
		_cleanup_session(session)
		return false

	# Saldo setelah battle: 10 + 130 = 140 Gold
	var gold_before_upkeep: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)
	if gold_before_upkeep != 140:
		_cleanup_session(session)
		return false

	# Eksekusi upkeep via process_cycle Phase 7C
	var cycle_res: Dictionary = coord.process_cycle()

	var gold_after_upkeep: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)
	var has_def: bool = coord.has_economic_deficit()

	_cleanup_session(session)
	# Upkeep (~54 gold) terbayar lunas dari reward pertempuran tanpa defisit
	return has_def == false and gold_after_upkeep > 0 and gold_after_upkeep < 140


func _test_g3_50_wave_economic_simulation_with_sinks() -> bool:
	var session: Dictionary = _create_test_session()
	var coord: GameCoordinator = session["coordinator"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 150)

	for w in range(1, 51):
		# 1. Simulasikan kemenangan wave (Phase 7B)
		var threat: int = 50 + (w * 10)
		var reward_gold: int = int(floor(float(threat) * 1.30))
		var wave_res: Dictionary = {
			"victory": true,
			"game_over": false,
			"settlement_id": "sim_wave_%d" % w,
			"loot_gold": reward_gold,
			"loot_monster_core": 1,
			"loot_monster_material": 3,
			"is_settled": false
		}
		var settled: bool = coord.settle_battle_rewards(wave_res)
		if not settled:
			_cleanup_session(session)
			return false

		# 2. Eksekusi pengeluaran siklus (Phase 7C Upkeep)
		var cycle_res: Dictionary = coord.process_cycle()

		# 3. Validasi invarian: saldo tidak pernah negatif dan tidak pernah crash
		var current_gold: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)
		if current_gold < 0:
			_cleanup_session(session)
			return false

	_cleanup_session(session)
	return true
