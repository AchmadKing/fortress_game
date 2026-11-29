extends SceneTree

## Test Suite Phase 7D — Merchant & Material Supply / Supply Depot
## Memvalidasi secara komprehensif:
## Group A-D: MerchantModel, Slot Validation, Centralized Price Config, Resource Whitelist
## Group E-H: ResourceLedger Authority, Basic/Rare/Bulk Purchase
## Group I-M: Insufficient Gold/Stock, Invalid Input, Atomicity, Rollback, Conservation
## Group N-P: Deterministic Refresh, Wave Transition Refresh, Purchase + Refresh Interaction
## Group Q-S: Game Over & Battle Lock, Snapshot/Clone Isolation, Controller/Coordinator/UI Integration
## Group T: 60+ Transaction Stress & Full Merchant Lifecycle

const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const GameController = preload("res://scripts/presentation/controllers/game_controller.gd")
const GameplayStateMachine = preload("res://scripts/application/state_machine/gameplay_state_machine.gd")
const GameStateSnapshot = preload("res://scripts/domain/state/game_state_snapshot.gd")
const SaveSnapshotDto = preload("res://scripts/infrastructure/persistence/save_snapshot_dto.gd")
const ResourceLedger = preload("res://scripts/domain/model/resource_ledger.gd")
const MerchantModel = preload("res://scripts/domain/model/merchant_model.gd")
const PrototypeDebugView = preload("res://scripts/presentation/views/prototype_debug_view.gd")


func _init() -> void:
	print("================================================================")
	print("RUNNING PHASE 7D MERCHANT & MATERIAL SUPPLY TESTS")
	print("================================================================")

	var passed: int = 0
	var failed: int = 0

	var test_list: Array[Dictionary] = [
		# Group A: Merchant Inventory Model
		{"name": "test_a1_default_inventory_has_4_to_6_slots", "fn": Callable(self, "_test_a1_default_inventory_has_4_to_6_slots")},
		{"name": "test_a2_slot_schema_has_required_fields", "fn": Callable(self, "_test_a2_slot_schema_has_required_fields")},
		{"name": "test_a3_inventory_guarantees_basic_and_rare_presence", "fn": Callable(self, "_test_a3_inventory_guarantees_basic_and_rare_presence")},

		# Group B: Slot Validation
		{"name": "test_b1_unique_slot_ids_and_duplicate_slot_prevention", "fn": Callable(self, "_test_b1_unique_slot_ids_and_duplicate_slot_prevention")},
		{"name": "test_b2_malformed_inventory_rejection_preserves_state", "fn": Callable(self, "_test_b2_malformed_inventory_rejection_preserves_state")},
		{"name": "test_b3_availability_synced_strictly_with_stock", "fn": Callable(self, "_test_b3_availability_synced_strictly_with_stock")},

		# Group C: Price Validation
		{"name": "test_c1_centralized_price_config_authority", "fn": Callable(self, "_test_c1_centralized_price_config_authority")},
		{"name": "test_c2_boundary_prices_zero_and_negative_rejected", "fn": Callable(self, "_test_c2_boundary_prices_zero_and_negative_rejected")},
		{"name": "test_c3_valid_boundary_price_1_gold_accepted", "fn": Callable(self, "_test_c3_valid_boundary_price_1_gold_accepted")},

		# Group D: Resource Type Validation
		{"name": "test_d1_only_basic_and_rare_material_allowed", "fn": Callable(self, "_test_d1_only_basic_and_rare_material_allowed")},
		{"name": "test_d2_forbidden_resources_rejected_gold_core_monster_eq_hero", "fn": Callable(self, "_test_d2_forbidden_resources_rejected_gold_core_monster_eq_hero")},

		# Group E: Gold Authority
		{"name": "test_e1_merchant_has_no_gold_wallet_uses_resource_ledger", "fn": Callable(self, "_test_e1_merchant_has_no_gold_wallet_uses_resource_ledger")},
		{"name": "test_e2_no_economy_manager_desync_on_merchant_purchase", "fn": Callable(self, "_test_e2_no_economy_manager_desync_on_merchant_purchase")},
		{"name": "test_e3_no_negative_gold_invariant", "fn": Callable(self, "_test_e3_no_negative_gold_invariant")},

		# Group F: Basic Material Purchase
		{"name": "test_f1_basic_material_valid_purchase", "fn": Callable(self, "_test_f1_basic_material_valid_purchase")},
		{"name": "test_f2_basic_material_exact_gold_purchase", "fn": Callable(self, "_test_f2_basic_material_exact_gold_purchase")},

		# Group G: Rare Material Purchase
		{"name": "test_g1_rare_material_valid_purchase", "fn": Callable(self, "_test_g1_rare_material_valid_purchase")},
		{"name": "test_g2_rare_material_exact_stock_purchase_depletes_availability", "fn": Callable(self, "_test_g2_rare_material_exact_stock_purchase_depletes_availability")},

		# Group H: Bulk Purchase
		{"name": "test_h1_bulk_purchase_exact_math", "fn": Callable(self, "_test_h1_bulk_purchase_exact_math")},
		{"name": "test_h2_bulk_purchase_insufficient_gold_rejected_unchanged", "fn": Callable(self, "_test_h2_bulk_purchase_insufficient_gold_rejected_unchanged")},
		{"name": "test_h3_bulk_purchase_insufficient_stock_rejected_unchanged", "fn": Callable(self, "_test_h3_bulk_purchase_insufficient_stock_rejected_unchanged")},

		# Group I: Insufficient Gold
		{"name": "test_i1_insufficient_gold_zero_mutation_and_no_crash", "fn": Callable(self, "_test_i1_insufficient_gold_zero_mutation_and_no_crash")},
		{"name": "test_i2_insufficient_gold_recovery_allows_purchase_later", "fn": Callable(self, "_test_i2_insufficient_gold_recovery_allows_purchase_later")},

		# Group J: Insufficient Stock
		{"name": "test_j1_purchase_exceeding_stock_rejected_no_negative_stock", "fn": Callable(self, "_test_j1_purchase_exceeding_stock_rejected_no_negative_stock")},
		{"name": "test_j2_purchase_on_empty_stock_slot_rejected", "fn": Callable(self, "_test_j2_purchase_on_empty_stock_slot_rejected")},

		# Group K: Invalid Input
		{"name": "test_k1_invalid_slot_id_rejected", "fn": Callable(self, "_test_k1_invalid_slot_id_rejected")},
		{"name": "test_k2_zero_and_negative_quantity_rejected", "fn": Callable(self, "_test_k2_zero_and_negative_quantity_rejected")},
		{"name": "test_k3_invalid_merchant_state_and_corrupted_slot_rejected", "fn": Callable(self, "_test_k3_invalid_merchant_state_and_corrupted_slot_rejected")},

		# Group L: Atomicity & Rollback
		{"name": "test_l1_atomic_failure_preserves_gold_stock_material", "fn": Callable(self, "_test_l1_atomic_failure_preserves_gold_stock_material")},
		{"name": "test_l2_failed_transaction_rollback_integrity", "fn": Callable(self, "_test_l2_failed_transaction_rollback_integrity")},

		# Group M: Resource Conservation
		{"name": "test_m1_gold_conservation_across_multiple_purchases", "fn": Callable(self, "_test_m1_gold_conservation_across_multiple_purchases")},
		{"name": "test_m2_stock_conservation_across_purchases", "fn": Callable(self, "_test_m2_stock_conservation_across_purchases")},
		{"name": "test_m3_material_conservation_across_purchases", "fn": Callable(self, "_test_m3_material_conservation_across_purchases")},

		# Group N: Merchant Refresh
		{"name": "test_n1_wave_transition_auto_refreshes_merchant_stock", "fn": Callable(self, "_test_n1_wave_transition_auto_refreshes_merchant_stock")},
		{"name": "test_n2_refresh_produces_valid_inventory_without_mutating_ledger", "fn": Callable(self, "_test_n2_refresh_produces_valid_inventory_without_mutating_ledger")},
		{"name": "test_n3_repeated_refresh_remains_valid_and_safe", "fn": Callable(self, "_test_n3_repeated_refresh_remains_valid_and_safe")},

		# Group O: Refresh Determinism
		{"name": "test_o1_deterministic_refresh_same_seed_identical_inventory", "fn": Callable(self, "_test_o1_deterministic_refresh_same_seed_identical_inventory")},
		{"name": "test_o2_deterministic_refresh_different_seed_valid_variation", "fn": Callable(self, "_test_o2_deterministic_refresh_different_seed_valid_variation")},
		{"name": "test_o3_deterministic_same_state_simulation_two_coordinators", "fn": Callable(self, "_test_o3_deterministic_same_state_simulation_two_coordinators")},

		# Group P: Purchase + Refresh Interaction
		{"name": "test_p1_purchase_then_refresh_preserves_player_gold_and_material", "fn": Callable(self, "_test_p1_purchase_then_refresh_preserves_player_gold_and_material")},
		{"name": "test_p2_purchase_after_refresh_succeeds_cleanly", "fn": Callable(self, "_test_p2_purchase_after_refresh_succeeds_cleanly")},

		# Group Q: Game Over & Battle Lock
		{"name": "test_q1_game_over_rejects_merchant_purchase", "fn": Callable(self, "_test_q1_game_over_rejects_merchant_purchase")},
		{"name": "test_q2_game_over_locks_merchant_refresh", "fn": Callable(self, "_test_q2_game_over_locks_merchant_refresh")},
		{"name": "test_q3_battle_lock_rejects_purchase_and_refresh", "fn": Callable(self, "_test_q3_battle_lock_rejects_purchase_and_refresh")},

		# Group R: Snapshot / Clone Isolation
		{"name": "test_r1_merchant_model_clone_has_zero_shared_references", "fn": Callable(self, "_test_r1_merchant_model_clone_has_zero_shared_references")},
		{"name": "test_r2_snapshot_isolation_and_roundtrip_preserves_depleted_stock", "fn": Callable(self, "_test_r2_snapshot_isolation_and_roundtrip_preserves_depleted_stock")},

		# Group S: Controller / Coordinator / UI Integration
		{"name": "test_s1_controller_delegates_all_merchant_operations", "fn": Callable(self, "_test_s1_controller_delegates_all_merchant_operations")},
		{"name": "test_s2_battle_reward_to_merchant_purchase_to_upkeep_flow", "fn": Callable(self, "_test_s2_battle_reward_to_merchant_purchase_to_upkeep_flow")},
		{"name": "test_s3_debug_ui_renders_merchant_panel_and_handles_purchase", "fn": Callable(self, "_test_s3_debug_ui_renders_merchant_panel_and_handles_purchase")},

		# Group T: Stress / Boundary & Full Lifecycle
		{"name": "test_t1_60_transaction_stress_and_full_merchant_lifecycle", "fn": Callable(self, "_test_t1_60_transaction_stress_and_full_merchant_lifecycle")}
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
	print("PHASE 7D TESTS SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [passed, failed, test_list.size()])
	print("================================================================")

	if failed > 0:
		quit(1)
	else:
		quit(0)


# ==============================================================================
# TEST HELPERS
# ==============================================================================

func _create_session(seed_val: int = 12345) -> Dictionary:
	var coord := GameCoordinator.new()
	var ctrl := GameController.new()
	ctrl.setup(coord)
	coord.start_new_session("test_7d_session", seed_val)
	return {"coordinator": coord, "controller": ctrl}


func _cleanup_session(s: Dictionary) -> void:
	if s.has("controller") and is_instance_valid(s["controller"]):
		s["controller"].free()
	s.clear()


func _find_slot_by_resource(coord: GameCoordinator, res_type: String) -> Dictionary:
	for s in coord.get_merchant_inventory():
		if str(s.get("resource_type", "")) == res_type and int(s.get("stock_quantity", 0)) > 0:
			return s
	return {}


func _make_custom_slot(sid: String, res_type: String, stock: int, price: int) -> Dictionary:
	return {
		"slot_id": sid,
		"resource_type": res_type,
		"stock_quantity": stock,
		"max_stock": stock,
		"unit_price": price,
		"availability": stock > 0
	}


# ==============================================================================
# GROUP A: MERCHANT INVENTORY MODEL
# ==============================================================================

func _test_a1_default_inventory_has_4_to_6_slots() -> bool:
	for w in range(1, 15):
		var m := MerchantModel.new(w, 777 + w * 13)
		var cnt: int = m.get_slot_count()
		if cnt < 4 or cnt > 6 or not m.validate_invariants():
			return false
	return true


func _test_a2_slot_schema_has_required_fields() -> bool:
	var m := MerchantModel.new(1, 12345)
	var slots: Array = m.get_slots()
	if slots.is_empty():
		return false
	for s in slots:
		if not (s.has("slot_id") and s.has("resource_type") and s.has("stock_quantity") and s.has("unit_price") and s.has("availability")):
			return false
		if not MerchantModel.validate_slot(s):
			return false
	return true


func _test_a3_inventory_guarantees_basic_and_rare_presence() -> bool:
	for seed_i in range(1, 25):
		var m := MerchantModel.new(seed_i, seed_i * 97)
		var basic_count: int = 0
		var rare_count: int = 0
		for s in m.get_slots():
			if s["resource_type"] == ResourceLedger.RESOURCE_BASIC_MATERIAL:
				basic_count += 1
			elif s["resource_type"] == ResourceLedger.RESOURCE_RARE_MATERIAL:
				rare_count += 1
		if basic_count < 2 or rare_count < 1:
			return false
	return true


# ==============================================================================
# GROUP B: SLOT VALIDATION
# ==============================================================================

func _test_b1_unique_slot_ids_and_duplicate_slot_prevention() -> bool:
	var m := MerchantModel.new(1, 12345, false)
	var s1 := _make_custom_slot("slot_a", ResourceLedger.RESOURCE_BASIC_MATERIAL, 5, 15)
	var dup_s1 := _make_custom_slot("slot_a", ResourceLedger.RESOURCE_RARE_MATERIAL, 2, 120)

	var ok1: bool = m.add_slot(s1)
	var ok_dup_add: bool = m.add_slot(dup_s1)
	var ok_dup_set: bool = m.set_inventory([s1, dup_s1])

	return ok1 == true and ok_dup_add == false and ok_dup_set == false and m.get_slot_count() == 1


func _test_b2_malformed_inventory_rejection_preserves_state() -> bool:
	var m := MerchantModel.new(1, 12345)
	var original_slots: Array = m.get_slots()

	var malformed_empty: bool = m.set_inventory([])
	var malformed_missing_key: bool = m.set_inventory([{"slot_id": "x", "resource_type": "BASIC_MATERIAL"}])
	var malformed_neg_stock: bool = m.set_inventory([_make_custom_slot("s1", "BASIC_MATERIAL", -3, 15)])
	var malformed_bad_avail: bool = m.set_inventory([{
		"slot_id": "s1",
		"resource_type": "BASIC_MATERIAL",
		"stock_quantity": 0,
		"unit_price": 15,
		"availability": true # inkonsisten: stock 0 tapi available true
	}])

	var after_slots: Array = m.get_slots()
	return (not malformed_empty) and (not malformed_missing_key) and (not malformed_neg_stock) and (not malformed_bad_avail) and after_slots == original_slots


func _test_b3_availability_synced_strictly_with_stock() -> bool:
	var m := MerchantModel.new(1, 12345, false)
	m.add_slot(_make_custom_slot("slot_sync", ResourceLedger.RESOURCE_BASIC_MATERIAL, 2, 15))
	var before: Dictionary = m.get_slot("slot_sync")
	m.reduce_stock("slot_sync", 2)
	var depleted: Dictionary = m.get_slot("slot_sync")
	m.restore_stock("slot_sync", 1)
	var restored: Dictionary = m.get_slot("slot_sync")

	return before["availability"] == true and depleted["stock_quantity"] == 0 and depleted["availability"] == false and restored["stock_quantity"] == 1 and restored["availability"] == true


# ==============================================================================
# GROUP C: PRICE VALIDATION
# ==============================================================================

func _test_c1_centralized_price_config_authority() -> bool:
	var cfg: Dictionary = MerchantModel.get_price_config()
	var has_basic: bool = cfg.has(ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var has_rare: bool = cfg.has(ResourceLedger.RESOURCE_RARE_MATERIAL)
	var basic_base: int = MerchantModel.get_base_unit_price(ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var rare_base: int = MerchantModel.get_base_unit_price(ResourceLedger.RESOURCE_RARE_MATERIAL)
	var unknown_base: int = MerchantModel.get_base_unit_price("GOLD")

	# Pastikan mutasi return copy tidak merusak konstanta terpusat
	cfg[ResourceLedger.RESOURCE_BASIC_MATERIAL]["base_price"] = 9999
	var unchanged: bool = MerchantModel.get_base_unit_price(ResourceLedger.RESOURCE_BASIC_MATERIAL) == basic_base

	return has_basic and has_rare and basic_base > 0 and rare_base > basic_base and unknown_base == 0 and unchanged


func _test_c2_boundary_prices_zero_and_negative_rejected() -> bool:
	var valid_zero: bool = MerchantModel.is_valid_price(0, ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var valid_neg: bool = MerchantModel.is_valid_price(-10, ResourceLedger.RESOURCE_RARE_MATERIAL)
	var slot_zero := _make_custom_slot("s0", ResourceLedger.RESOURCE_BASIC_MATERIAL, 5, 0)
	var slot_neg := _make_custom_slot("sneg", ResourceLedger.RESOURCE_BASIC_MATERIAL, 5, -5)
	return (not valid_zero) and (not valid_neg) and (not MerchantModel.validate_slot(slot_zero)) and (not MerchantModel.validate_slot(slot_neg))


func _test_c3_valid_boundary_price_1_gold_accepted() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord._merchant.set_inventory([_make_custom_slot("slot_min_p", ResourceLedger.RESOURCE_BASIC_MATERIAL, 5, 1)])
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 1)

	var res: Dictionary = coord.purchase_merchant_item("slot_min_p", 1)
	var ok: bool = bool(res.get("success", false)) and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 0 and coord.get_basic_materials() == 1
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP D: RESOURCE TYPE VALIDATION
# ==============================================================================

func _test_d1_only_basic_and_rare_material_allowed() -> bool:
	var basic_ok: bool = MerchantModel.is_allowed_resource_type(ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var rare_ok: bool = MerchantModel.is_allowed_resource_type(ResourceLedger.RESOURCE_RARE_MATERIAL)
	var alias_basic_ok: bool = MerchantModel.is_allowed_resource_type("BASIC_MATERIALS")
	var alias_rare_ok: bool = MerchantModel.is_allowed_resource_type("RARE_MATERIALS")
	return basic_ok and rare_ok and alias_basic_ok and alias_rare_ok


func _test_d2_forbidden_resources_rejected_gold_core_monster_eq_hero() -> bool:
	var forbidden: Array[String] = [
		ResourceLedger.RESOURCE_GOLD,
		ResourceLedger.RESOURCE_MONSTER_CORE,
		ResourceLedger.RESOURCE_MONSTER_MATERIAL,
		"SWORD",
		"BOW",
		"HERO",
		"SOLDIER",
		"BUILDING",
		"UNKNOWN_ITEM",
		""
	]
	for f in forbidden:
		if MerchantModel.is_allowed_resource_type(f):
			return false
		var bad_slot := _make_custom_slot("bad_" + f, f, 5, 20)
		if MerchantModel.validate_slot(bad_slot):
			return false
	return true


# ==============================================================================
# GROUP E: GOLD AUTHORITY
# ==============================================================================

func _test_e1_merchant_has_no_gold_wallet_uses_resource_ledger() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	var m_dict: Dictionary = coord.get_merchant_state()
	var has_no_gold_field: bool = (not m_dict.has("gold")) and (not m_dict.has("treasury_gold")) and (not m_dict.has("wallet"))

	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var price: int = int(slot["unit_price"])
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 200)

	var res: Dictionary = coord.purchase_merchant_item(str(slot["slot_id"]), 1)
	var ledger_gold: int = coord.get_resource_ledger().get_gold()
	_cleanup_session(s)
	return has_no_gold_field and bool(res["success"]) and ledger_gold == 200 - price


func _test_e2_no_economy_manager_desync_on_merchant_purchase() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_BASIC_MATERIAL)

	coord.purchase_merchant_item(str(slot["slot_id"]), 2)
	var ledger_gold: int = coord.get_resource_ledger().get_gold()
	var econ_gold: int = coord._economy.treasury_gold
	var snap_gold: int = int(coord.get_current_state().resources_data.get("GOLD", -1))
	var snap_econ_gold: int = int(coord.get_current_state().economy_data.get("treasury_gold", -1))

	_cleanup_session(s)
	return ledger_gold == econ_gold and ledger_gold == snap_gold and ledger_gold == snap_econ_gold


func _test_e3_no_negative_gold_invariant() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 10)
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_RARE_MATERIAL)

	var res: Dictionary = coord.purchase_merchant_item(str(slot["slot_id"]), 1)
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)
	_cleanup_session(s)
	return (not bool(res["success"])) and gold_end == 10 and gold_end >= 0


# ==============================================================================
# GROUP F: BASIC MATERIAL PURCHASE
# ==============================================================================

func _test_f1_basic_material_valid_purchase() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 300)
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var sid: String = str(slot["slot_id"])
	var price: int = int(slot["unit_price"])
	var stock_before: int = int(slot["stock_quantity"])

	var res: Dictionary = coord.purchase_merchant_item(sid, 1)
	var ok: bool = bool(res["success"]) and res["reason"] == "OK" \
		and res["resource_type"] == ResourceLedger.RESOURCE_BASIC_MATERIAL \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 300 - price \
		and coord.get_basic_materials() == 1 \
		and int(coord.get_merchant_slot(sid)["stock_quantity"]) == stock_before - 1

	_cleanup_session(s)
	return ok


func _test_f2_basic_material_exact_gold_purchase() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var sid: String = str(slot["slot_id"])
	var price: int = int(slot["unit_price"])
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, price)

	var res: Dictionary = coord.purchase_merchant_item(sid, 1)
	var ok: bool = bool(res["success"]) and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 0 and coord.get_basic_materials() == 1
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP G: RARE MATERIAL PURCHASE
# ==============================================================================

func _test_g1_rare_material_valid_purchase() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_RARE_MATERIAL)
	var sid: String = str(slot["slot_id"])
	var price: int = int(slot["unit_price"])
	var stock_before: int = int(slot["stock_quantity"])

	var res: Dictionary = coord.purchase_merchant_item(sid, 1)
	var ok: bool = bool(res["success"]) and res["resource_type"] == ResourceLedger.RESOURCE_RARE_MATERIAL \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 500 - price \
		and coord.get_rare_materials() == 1 \
		and int(coord.get_merchant_slot(sid)["stock_quantity"]) == stock_before - 1
	_cleanup_session(s)
	return ok


func _test_g2_rare_material_exact_stock_purchase_depletes_availability() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 5000)
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_RARE_MATERIAL)
	var sid: String = str(slot["slot_id"])
	var stock_all: int = int(slot["stock_quantity"])
	var price: int = int(slot["unit_price"])

	var res: Dictionary = coord.purchase_merchant_item(sid, stock_all)
	var slot_after: Dictionary = coord.get_merchant_slot(sid)
	var ok: bool = bool(res["success"]) \
		and int(slot_after["stock_quantity"]) == 0 \
		and bool(slot_after["availability"]) == false \
		and coord.get_rare_materials() == stock_all \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 5000 - (price * stock_all)
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP H: BULK PURCHASE
# ==============================================================================

func _test_h1_bulk_purchase_exact_math() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord._merchant.set_inventory([_make_custom_slot("bulk_1", ResourceLedger.RESOURCE_BASIC_MATERIAL, 10, 25)])
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 200)

	# Stock = 10, Buy = 3, Price = 25 -> Gold -75 (125), Stock = 7, Material +3
	var res: Dictionary = coord.purchase_merchant_item("bulk_1", 3)
	var ok: bool = bool(res["success"]) \
		and int(res["total_cost"]) == 75 \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 125 \
		and int(coord.get_merchant_slot("bulk_1")["stock_quantity"]) == 7 \
		and coord.get_basic_materials() == 3
	_cleanup_session(s)
	return ok


func _test_h2_bulk_purchase_insufficient_gold_rejected_unchanged() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord._merchant.set_inventory([_make_custom_slot("bulk_1", ResourceLedger.RESOURCE_BASIC_MATERIAL, 10, 25)])
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 50) # Butuh 75 untuk 3 unit

	var res: Dictionary = coord.purchase_merchant_item("bulk_1", 3)
	var ok: bool = (not bool(res["success"])) and res["reason"] == "INSUFFICIENT_GOLD" \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 50 \
		and int(coord.get_merchant_slot("bulk_1")["stock_quantity"]) == 10 \
		and coord.get_basic_materials() == 0
	_cleanup_session(s)
	return ok


func _test_h3_bulk_purchase_insufficient_stock_rejected_unchanged() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord._merchant.set_inventory([_make_custom_slot("bulk_2", ResourceLedger.RESOURCE_BASIC_MATERIAL, 2, 25)])
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)

	var res: Dictionary = coord.purchase_merchant_item("bulk_2", 3)
	var ok: bool = (not bool(res["success"])) and res["reason"] == "INSUFFICIENT_STOCK" \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 500 \
		and int(coord.get_merchant_slot("bulk_2")["stock_quantity"]) == 2 \
		and coord.get_basic_materials() == 0
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP I: INSUFFICIENT GOLD
# ==============================================================================

func _test_i1_insufficient_gold_zero_mutation_and_no_crash() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var sid: String = str(slot["slot_id"])
	var price: int = int(slot["unit_price"])
	var stock_before: int = int(slot["stock_quantity"])

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, price - 1)
	var can_buy: bool = coord.can_purchase_merchant_item(sid, 1)
	var res: Dictionary = coord.purchase_merchant_item(sid, 1)

	var ok: bool = (not can_buy) and (not bool(res["success"])) and res["reason"] == "INSUFFICIENT_GOLD" \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == price - 1 \
		and int(coord.get_merchant_slot(sid)["stock_quantity"]) == stock_before \
		and coord.get_basic_materials() == 0
	_cleanup_session(s)
	return ok


func _test_i2_insufficient_gold_recovery_allows_purchase_later() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var sid: String = str(slot["slot_id"])
	var price: int = int(slot["unit_price"])

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 0)
	var fail_res: Dictionary = coord.purchase_merchant_item(sid, 1)

	# Gold bertambah melalui reward/credit
	coord.add_resource(ResourceLedger.RESOURCE_GOLD, price + 10)
	var ok_res: Dictionary = coord.purchase_merchant_item(sid, 1)

	var ok: bool = (not bool(fail_res["success"])) and bool(ok_res["success"]) \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 10 \
		and coord.get_basic_materials() == 1
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP J: INSUFFICIENT STOCK
# ==============================================================================

func _test_j1_purchase_exceeding_stock_rejected_no_negative_stock() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 10000)
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var sid: String = str(slot["slot_id"])
	var stock_before: int = int(slot["stock_quantity"])

	var res: Dictionary = coord.purchase_merchant_item(sid, stock_before + 1)
	var stock_after: int = int(coord.get_merchant_slot(sid)["stock_quantity"])

	var ok: bool = (not bool(res["success"])) and res["reason"] == "INSUFFICIENT_STOCK" \
		and stock_after == stock_before and stock_after >= 0 \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 10000 \
		and coord.get_basic_materials() == 0
	_cleanup_session(s)
	return ok


func _test_j2_purchase_on_empty_stock_slot_rejected() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord._merchant.set_inventory([_make_custom_slot("empty_1", ResourceLedger.RESOURCE_RARE_MATERIAL, 0, 120)])
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)

	var can_buy: bool = coord.can_purchase_merchant_item("empty_1", 1)
	var res: Dictionary = coord.purchase_merchant_item("empty_1", 1)

	var ok: bool = (not can_buy) and (not bool(res["success"])) and res["reason"] == "INSUFFICIENT_STOCK" \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 1000 \
		and coord.get_rare_materials() == 0
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP K: INVALID INPUT
# ==============================================================================

func _test_k1_invalid_slot_id_rejected() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)

	var r1: Dictionary = coord.purchase_merchant_item("slot_does_not_exist", 1)
	var r2: Dictionary = coord.purchase_merchant_item("", 1)

	var ok: bool = (not bool(r1["success"])) and r1["reason"] == "INVALID_SLOT" \
		and (not bool(r2["success"])) and r2["reason"] == "INVALID_SLOT" \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 500
	_cleanup_session(s)
	return ok


func _test_k2_zero_and_negative_quantity_rejected() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var sid: String = str(slot["slot_id"])
	var stock_before: int = int(slot["stock_quantity"])

	var r_zero: Dictionary = coord.purchase_merchant_item(sid, 0)
	var r_neg: Dictionary = coord.purchase_merchant_item(sid, -5)

	var ok: bool = (not bool(r_zero["success"])) and r_zero["reason"] == "INVALID_QUANTITY" \
		and (not bool(r_neg["success"])) and r_neg["reason"] == "INVALID_QUANTITY" \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 500 \
		and int(coord.get_merchant_slot(sid)["stock_quantity"]) == stock_before
	_cleanup_session(s)
	return ok


func _test_k3_invalid_merchant_state_and_corrupted_slot_rejected() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)

	# Simulasikan korupsi langsung state internal slot untuk memverifikasi defensive guard coordinator
	coord._merchant._slots[0]["unit_price"] = -10
	var r_corrupt: Dictionary = coord.purchase_merchant_item(str(coord._merchant._slots[0]["slot_id"]), 1)

	# Simulasikan merchant null
	coord._merchant = null
	var r_null: Dictionary = coord.purchase_merchant_item("slot_1", 1)

	var ok: bool = (not bool(r_corrupt["success"])) and r_corrupt["reason"] == "INVALID_MERCHANT_STATE" \
		and (not bool(r_null["success"])) and r_null["reason"] == "INVALID_MERCHANT_STATE" \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 500
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP L: ATOMICITY & ROLLBACK
# ==============================================================================

func _test_l1_atomic_failure_preserves_gold_stock_material() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord._merchant.set_inventory([_make_custom_slot("at_1", ResourceLedger.RESOURCE_RARE_MATERIAL, 2, 120)])
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 150)

	# Pembelian 2 unit butuh 240 Gold, kas cuma 150 -> gagal atomik
	var r: Dictionary = coord.purchase_merchant_item("at_1", 2)
	var ok: bool = (not bool(r["success"])) \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 150 \
		and int(coord.get_merchant_slot("at_1")["stock_quantity"]) == 2 \
		and coord.get_rare_materials() == 0
	_cleanup_session(s)
	return ok


func _test_l2_failed_transaction_rollback_integrity() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord._merchant.set_inventory([_make_custom_slot("rb_1", ResourceLedger.RESOURCE_BASIC_MATERIAL, 5, 20)])
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 100)

	# Uji rollback domain restore_stock + validasi konsistensi pasca kegagalan beruntun
	var r_bad1: Dictionary = coord.purchase_merchant_item("rb_1", 6) # stock kurang
	var r_bad2: Dictionary = coord.purchase_merchant_item("rb_1", 0) # qty 0
	var r_bad3: Dictionary = coord.purchase_merchant_item("rb_1", 10) # stock & gold kurang

	# Uji mekanisme restore_stock internal untuk verifikasi rollback path
	var reduced: bool = coord._merchant.reduce_stock("rb_1", 2)
	var restored: bool = coord._merchant.restore_stock("rb_1", 2)
	var final_slot: Dictionary = coord.get_merchant_slot("rb_1")

	var ok: bool = (not bool(r_bad1["success"])) and (not bool(r_bad2["success"])) and (not bool(r_bad3["success"])) \
		and reduced and restored \
		and int(final_slot["stock_quantity"]) == 5 and bool(final_slot["availability"]) == true \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 100 \
		and coord.get_basic_materials() == 0
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP M: RESOURCE CONSERVATION
# ==============================================================================

func _test_m1_gold_conservation_across_multiple_purchases() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	var initial_gold: int = 1000
	var total_spent: int = 0

	for slot in coord.get_merchant_inventory():
		var res: Dictionary = coord.purchase_merchant_item(str(slot["slot_id"]), 1)
		if bool(res["success"]):
			total_spent += int(res["total_cost"])

	var final_gold: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)
	_cleanup_session(s)
	return total_spent > 0 and initial_gold == final_gold + total_spent


func _test_m2_stock_conservation_across_purchases() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 2000)
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var sid: String = str(slot["slot_id"])
	var stock_before: int = int(slot["stock_quantity"])
	var total_bought: int = 0

	for i in range(stock_before):
		var res: Dictionary = coord.purchase_merchant_item(sid, 1)
		if bool(res["success"]):
			total_bought += int(res["quantity"])

	var stock_after: int = int(coord.get_merchant_slot(sid)["stock_quantity"])
	_cleanup_session(s)
	return total_bought == stock_before and stock_before == stock_after + total_bought and stock_after == 0


func _test_m3_material_conservation_across_purchases() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 3000)
	var basic_before: int = coord.get_basic_materials()
	var rare_before: int = coord.get_rare_materials()
	var bought_basic: int = 0
	var bought_rare: int = 0

	for slot in coord.get_merchant_inventory():
		var qty: int = mini(2, int(slot["stock_quantity"]))
		var res: Dictionary = coord.purchase_merchant_item(str(slot["slot_id"]), qty)
		if bool(res["success"]):
			if res["resource_type"] == ResourceLedger.RESOURCE_BASIC_MATERIAL:
				bought_basic += qty
			elif res["resource_type"] == ResourceLedger.RESOURCE_RARE_MATERIAL:
				bought_rare += qty

	var basic_after: int = coord.get_basic_materials()
	var rare_after: int = coord.get_rare_materials()
	_cleanup_session(s)
	return bought_basic > 0 and bought_rare > 0 \
		and basic_after == basic_before + bought_basic \
		and rare_after == rare_before + bought_rare


# ==============================================================================
# GROUP N: MERCHANT REFRESH
# ==============================================================================

func _test_n1_wave_transition_auto_refreshes_merchant_stock() -> bool:
	var s := _create_session(555)
	var coord: GameCoordinator = s["coordinator"]
	var wave1_state: Dictionary = coord.get_merchant_state()

	# Jalankan 1 siklus penuh Wave 1 -> Wave 2
	coord.inspect_wave()
	coord.start_battle()
	coord.execute_battle(555)
	coord._fortress.current_hp = 1000
	var ok_proc: bool = coord.proceed_from_result()

	var wave2_state: Dictionary = coord.get_merchant_state()
	var ok: bool = ok_proc \
		and int(wave1_state["current_wave"]) == 1 \
		and int(wave2_state["current_wave"]) == 2 \
		and int(wave2_state["refresh_count"]) == 0 \
		and int(wave2_state["last_refresh_seed"]) != int(wave1_state["last_refresh_seed"]) \
		and coord._merchant.validate_invariants()
	_cleanup_session(s)
	return ok


func _test_n2_refresh_produces_valid_inventory_without_mutating_ledger() -> bool:
	var s := _create_session(999)
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 250)
	coord.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 7)
	coord.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 2)
	var resources_before: Dictionary = coord.get_all_resources()

	var ok_ref: bool = coord.refresh_merchant_stock()
	var resources_after: Dictionary = coord.get_all_resources()
	var inv: Array = coord.get_merchant_inventory()

	var ok: bool = ok_ref and MerchantModel.is_valid_inventory_array(inv) \
		and resources_before == resources_after \
		and inv.size() >= 4 and inv.size() <= 6
	_cleanup_session(s)
	return ok


func _test_n3_repeated_refresh_remains_valid_and_safe() -> bool:
	var s := _create_session(321)
	var coord: GameCoordinator = s["coordinator"]
	var res_before: Dictionary = coord.get_all_resources()

	for i in range(15):
		if not coord.refresh_merchant_stock():
			_cleanup_session(s)
			return false
		if not coord._merchant.validate_invariants():
			_cleanup_session(s)
			return false

	var ok: bool = int(coord.get_merchant_state()["refresh_count"]) == 15 and coord.get_all_resources() == res_before
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP O: REFRESH DETERMINISM
# ==============================================================================

func _test_o1_deterministic_refresh_same_seed_identical_inventory() -> bool:
	var m1 := MerchantModel.new(1, 100)
	var m2 := MerchantModel.new(1, 100)
	m1.refresh_stock(4, 8888, 2)
	m2.refresh_stock(4, 8888, 2)
	return m1.to_dictionary() == m2.to_dictionary()


func _test_o2_deterministic_refresh_different_seed_valid_variation() -> bool:
	var m1 := MerchantModel.new(1, 1111)
	var m2 := MerchantModel.new(1, 9999)
	var valid_both: bool = m1.validate_invariants() and m2.validate_invariants()
	var different: bool = m1.get_slots() != m2.get_slots()
	return valid_both and different


func _test_o3_deterministic_same_state_simulation_two_coordinators() -> bool:
	var s1 := _create_session(4242)
	var s2 := _create_session(4242)
	var c1: GameCoordinator = s1["coordinator"]
	var c2: GameCoordinator = s2["coordinator"]

	c1.set_resource(ResourceLedger.RESOURCE_GOLD, 600)
	c2.set_resource(ResourceLedger.RESOURCE_GOLD, 600)

	var sid: String = str(c1.get_merchant_inventory()[0]["slot_id"])
	c1.purchase_merchant_item(sid, 2)
	c2.purchase_merchant_item(sid, 2)
	c1.refresh_merchant_stock()
	c2.refresh_merchant_stock()

	var equal_merchant: bool = c1.get_merchant_state() == c2.get_merchant_state()
	var equal_resources: bool = c1.get_all_resources() == c2.get_all_resources()
	_cleanup_session(s1)
	_cleanup_session(s2)
	return equal_merchant and equal_resources


# ==============================================================================
# GROUP P: PURCHASE + REFRESH INTERACTION
# ==============================================================================

func _test_p1_purchase_then_refresh_preserves_player_gold_and_material() -> bool:
	var s := _create_session(707)
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var sid: String = str(slot["slot_id"])
	var price: int = int(slot["unit_price"])

	var buy_res: Dictionary = coord.purchase_merchant_item(sid, 2)
	var gold_post_buy: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)
	var mat_post_buy: int = coord.get_basic_materials()

	# Refresh tidak boleh mengembalikan Gold atau menggandakan material
	var ok_ref: bool = coord.refresh_merchant_stock()
	var gold_post_ref: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)
	var mat_post_ref: int = coord.get_basic_materials()

	var ok: bool = bool(buy_res["success"]) and ok_ref \
		and gold_post_buy == 500 - (price * 2) and gold_post_ref == gold_post_buy \
		and mat_post_buy == 2 and mat_post_ref == 2
	_cleanup_session(s)
	return ok


func _test_p2_purchase_after_refresh_succeeds_cleanly() -> bool:
	var s := _create_session(808)
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 800)

	coord.refresh_merchant_stock()
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_RARE_MATERIAL)
	var sid: String = str(slot["slot_id"])
	var price: int = int(slot["unit_price"])

	var res: Dictionary = coord.purchase_merchant_item(sid, 1)
	var ok: bool = bool(res["success"]) and coord.get_rare_materials() == 1 and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 800 - price
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP Q: GAME OVER & BATTLE LOCK
# ==============================================================================

func _test_q1_game_over_rejects_merchant_purchase() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var sid: String = str(slot["slot_id"])
	var stock_before: int = int(slot["stock_quantity"])

	coord.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	var can_buy: bool = coord.can_purchase_merchant_item(sid, 1)
	var res: Dictionary = coord.purchase_merchant_item(sid, 1)

	var ok: bool = (not can_buy) and (not bool(res["success"])) and res["reason"] == "GAME_OVER_LOCKED" \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 1000 \
		and int(coord.get_merchant_slot(sid)["stock_quantity"]) == stock_before \
		and coord.get_basic_materials() == 0
	_cleanup_session(s)
	return ok


func _test_q2_game_over_locks_merchant_refresh() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	var before_state: Dictionary = coord.get_merchant_state()

	coord.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	var ok_ref: bool = coord.refresh_merchant_stock()
	var after_state: Dictionary = coord.get_merchant_state()

	_cleanup_session(s)
	return (not ok_ref) and before_state == after_state


func _test_q3_battle_lock_rejects_purchase_and_refresh() -> bool:
	var s := _create_session()
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var sid: String = str(slot["slot_id"])
	var before_state: Dictionary = coord.get_merchant_state()

	coord.inspect_wave()
	coord.start_battle()
	var res_buy: Dictionary = coord.purchase_merchant_item(sid, 1)
	var ok_ref: bool = coord.refresh_merchant_stock()

	var ok: bool = (not bool(res_buy["success"])) and res_buy["reason"] == "BATTLE_LOCKED" \
		and (not ok_ref) \
		and coord.get_resource(ResourceLedger.RESOURCE_GOLD) == 1000 \
		and coord.get_merchant_state() == before_state
	_cleanup_session(s)
	return ok


# ==============================================================================
# GROUP R: SNAPSHOT / CLONE ISOLATION
# ==============================================================================

func _test_r1_merchant_model_clone_has_zero_shared_references() -> bool:
	var m := MerchantModel.new(1, 12345)
	var cloned: MerchantModel = m.clone()

	var first_sid: String = str(m.get_slots()[0]["slot_id"])
	var orig_stock: int = int(m.get_slot(first_sid)["stock_quantity"])
	cloned.reduce_stock(first_sid, 1)

	# Mutasi pada clone tidak boleh mempengaruhi original
	var orig_after: int = int(m.get_slot(first_sid)["stock_quantity"])
	var clone_after: int = int(cloned.get_slot(first_sid)["stock_quantity"])
	return orig_after == orig_stock and clone_after == orig_stock - 1


func _test_r2_snapshot_isolation_and_roundtrip_preserves_depleted_stock() -> bool:
	var s := _create_session(654)
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)

	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var sid: String = str(slot["slot_id"])
	var stock_before: int = int(slot["stock_quantity"])
	coord.purchase_merchant_item(sid, 2)

	var snap: GameStateSnapshot = coord.get_current_state()
	# Mutasi hasil snapshot clone tidak boleh mengubah state internal coordinator
	snap.merchant_data["slots"][0]["stock_quantity"] = 9999
	var internal_stock: int = int(coord.get_merchant_slot(sid)["stock_quantity"])

	# Roundtrip GameStateSnapshot + SaveSnapshotDto
	var fresh_snap: GameStateSnapshot = coord.get_current_state()
	var dto: SaveSnapshotDto = SaveSnapshotDto.from_snapshot(fresh_snap)
	var restored_snap: GameStateSnapshot = SaveSnapshotDto.deserialize(dto.serialize()).to_snapshot()
	var restored_coord := GameCoordinator.new(restored_snap)
	var restored_stock: int = int(restored_coord.get_merchant_slot(sid)["stock_quantity"])

	_cleanup_session(s)
	return internal_stock == stock_before - 2 and restored_stock == stock_before - 2


# ==============================================================================
# GROUP S: CONTROLLER / COORDINATOR / UI INTEGRATION
# ==============================================================================

func _test_s1_controller_delegates_all_merchant_operations() -> bool:
	var s := _create_session(2026)
	var coord: GameCoordinator = s["coordinator"]
	var ctrl: GameController = s["controller"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)

	var inv: Array = ctrl.get_merchant_inventory()
	var sid: String = str(inv[0]["slot_id"])
	var can_buy: bool = ctrl.can_purchase_merchant_item(sid, 1)
	var buy_res: Dictionary = ctrl.purchase_merchant_item(sid, 1)
	var slot_after: Dictionary = ctrl.get_merchant_slot(sid)
	var state_dict: Dictionary = ctrl.get_merchant_state()
	var ok_ref: bool = ctrl.refresh_merchant_stock()

	var ok: bool = inv.size() >= 4 and can_buy and bool(buy_res["success"]) \
		and int(slot_after["stock_quantity"]) == int(inv[0]["stock_quantity"]) - 1 \
		and state_dict.has("slots") and ok_ref
	_cleanup_session(s)
	return ok


func _test_s2_battle_reward_to_merchant_purchase_to_upkeep_flow() -> bool:
	var s := _create_session(909)
	var coord: GameCoordinator = s["coordinator"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 10)

	# 1. Battle Reward Settlement Phase 7B -> kredit 250 Gold
	var battle_res: Dictionary = {
		"victory": true,
		"game_over": false,
		"settlement_id": "wave_1_7d_flow",
		"loot_gold": 250,
		"loot_monster_core": 1,
		"loot_monster_material": 4,
		"is_settled": false
	}
	var settled: bool = coord.settle_battle_rewards(battle_res)
	# Gold sekarang 260

	# 2. Beli Basic Material dari Merchant
	var slot: Dictionary = _find_slot_by_resource(coord, ResourceLedger.RESOURCE_BASIC_MATERIAL)
	var sid: String = str(slot["slot_id"])
	var price: int = int(slot["unit_price"])
	var buy_res: Dictionary = coord.purchase_merchant_item(sid, 2)
	var gold_after_buy: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	# 3. Jalankan Upkeep Phase 7C
	var upkeep_res: Dictionary = coord.process_cycle()
	var gold_after_upkeep: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)

	var ok: bool = settled and bool(buy_res["success"]) \
		and gold_after_buy == 260 - (price * 2) \
		and coord.get_basic_materials() == 2 \
		and gold_after_upkeep >= 0 \
		and upkeep_res.has("treasury_after") and int(upkeep_res["treasury_after"]) == gold_after_upkeep
	_cleanup_session(s)
	return ok


func _test_s3_debug_ui_renders_merchant_panel_and_handles_purchase() -> bool:
	var scene_res: PackedScene = load("res://scenes/prototype/main_prototype.tscn")
	if scene_res == null:
		return false
	var instance: Node = scene_res.instantiate()
	root.add_child(instance)
	instance.setup_session()

	var coord: GameCoordinator = instance.coordinator
	var view: PrototypeDebugView = instance.debug_view
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)

	var container: VBoxContainer = view.get_merchant_container()
	var has_children: bool = container != null and container.get_child_count() >= 5
	var has_basic_rare_lbl: bool = view._lbl_treasury != null and ("Basic" in view._lbl_treasury.text) and ("Rare" in view._lbl_treasury.text)

	var sid: String = str(coord.get_merchant_inventory()[0]["slot_id"])
	view._action_purchase_merchant(sid, 1)
	var bought_ok: bool = coord.get_basic_materials() == 1 or coord.get_rare_materials() == 1

	instance.queue_free()
	return has_children and has_basic_rare_lbl and bought_ok


# ==============================================================================
# GROUP T: STRESS / BOUNDARY & FULL MERCHANT LIFECYCLE
# ==============================================================================

func _test_t1_60_transaction_stress_and_full_merchant_lifecycle() -> bool:
	var s := _create_session(7777)
	var coord: GameCoordinator = s["coordinator"]
	var ctrl: GameController = s["controller"]

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 5000)
	var total_gold_spent: int = 0
	var total_basic_bought: int = 0
	var total_rare_bought: int = 0
	var tx_attempts: int = 0

	# 10 gelombang/siklus refresh x ~6 transaksi per gelombang = 60+ transaksi
	for cycle in range(10):
		var inv: Array = ctrl.get_merchant_inventory()
		if inv.size() < 4 or inv.size() > 6:
			_cleanup_session(s)
			return false

		for slot in inv:
			tx_attempts += 1
			var sid: String = str(slot["slot_id"])
			var stock_q: int = int(slot["stock_quantity"])
			var req_q: int = mini(2, stock_q) if (cycle % 2 == 0) else 1
			var res: Dictionary = ctrl.purchase_merchant_item(sid, req_q)
			if bool(res["success"]):
				total_gold_spent += int(res["total_cost"])
				if res["resource_type"] == ResourceLedger.RESOURCE_BASIC_MATERIAL:
					total_basic_bought += req_q
				elif res["resource_type"] == ResourceLedger.RESOURCE_RARE_MATERIAL:
					total_rare_bought += req_q
			# Cek invarian ketat pada setiap transaksi
			if coord.get_resource(ResourceLedger.RESOURCE_GOLD) < 0:
				_cleanup_session(s)
				return false
			if not coord._merchant.validate_invariants():
				_cleanup_session(s)
				return false

		# Tambahkan percobaan gagal yang disengaja tiap siklus (over-stock)
		tx_attempts += 1
		var bad_res: Dictionary = ctrl.purchase_merchant_item(str(inv[0]["slot_id"]), 999)
		if bool(bad_res["success"]):
			_cleanup_session(s)
			return false

		# Refresh stok untuk siklus berikutnya
		if not ctrl.refresh_merchant_stock():
			_cleanup_session(s)
			return false

	# Konservasi akhir di seluruh 60+ transaksi
	var gold_end: int = coord.get_resource(ResourceLedger.RESOURCE_GOLD)
	var basic_end: int = coord.get_basic_materials()
	var rare_end: int = coord.get_rare_materials()
	var ledger_synced: bool = (gold_end == coord._economy.treasury_gold)

	_cleanup_session(s)
	return tx_attempts >= 50 \
		and gold_end == 5000 - total_gold_spent \
		and basic_end == total_basic_bought \
		and rare_end == total_rare_bought \
		and total_basic_bought > 0 and total_rare_bought > 0 \
		and ledger_synced
