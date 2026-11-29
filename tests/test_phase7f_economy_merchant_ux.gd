extends SceneTree

## Test Suite Phase 7F — Economy & Merchant UX Integration
## Memvalidasi seluruh Group A–K pada PrototypeDebugView + GameController + GameCoordinator:
## - Group A: Treasury Card (5 resource kanonikal + deficit banner)
## - Group B: Economy Summary (Population, Soldiers, Workers, Heroes, Warehouse capacities)
## - Group C: Upkeep / Wage Telemetry (Paid, Deficit, Unpaid, konsistensi EconomyManager)
## - Group D: Merchant / Supply Depot UX (Inventory, Stock, Price, Buy 1, Bulk Buy 3, Locks, Refresh)
## - Group E: Building Progression UX (Level, Max, Cost, Fortress Req, Locked, Success/Fail Feedback)
## - Group F: Hero Progression UX (Stars, Gold + Material Cost, Locked, Success, Max Potential)
## - Group G: Training UX (Dynamic EXP yield, Fatigue, Locks)
## - Group H: Blacksmith UX (Effective Discount, Canonical 60% Max Cap, Repair Cost Display)
## - Group I: Mobile Touch Targets (>= 44x44 px pada seluruh tombol ekonomi, merchant, progresi)
## - Group J: UX State Locks (PREPARATION, WAVE_PREVIEW, RECOVERY, BATTLE, RESULT, GAME_OVER)
## - Group K: Snapshot / Reactive Update & Warehouse Conservation Display

const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const GameController = preload("res://scripts/presentation/controllers/game_controller.gd")
const GameplayStateMachine = preload("res://scripts/application/state_machine/gameplay_state_machine.gd")
const ResourceLedger = preload("res://scripts/domain/model/resource_ledger.gd")
const HeroModel = preload("res://scripts/domain/model/hero_model.gd")
const HeroRole = preload("res://scripts/domain/model/hero_role.gd")
const HeroLifecycleState = preload("res://scripts/domain/model/hero_lifecycle_state.gd")
const EquipmentModel = preload("res://scripts/domain/model/equipment_model.gd")
const PrototypeDebugView = preload("res://scripts/presentation/views/prototype_debug_view.gd")


func _init() -> void:
	print("================================================================")
	print("RUNNING PHASE 7F ECONOMY & MERCHANT UX INTEGRATION TESTS")
	print("================================================================")

	var passed: int = 0
	var failed: int = 0

	var test_list: Array[Dictionary] = [
		# Group A — Treasury
		{"name": "test_a1_treasury_displays_gold", "fn": Callable(self, "_test_a1_treasury_displays_gold")},
		{"name": "test_a2_treasury_displays_monster_core", "fn": Callable(self, "_test_a2_treasury_displays_monster_core")},
		{"name": "test_a3_treasury_displays_monster_material", "fn": Callable(self, "_test_a3_treasury_displays_monster_material")},
		{"name": "test_a4_treasury_displays_basic_material", "fn": Callable(self, "_test_a4_treasury_displays_basic_material")},
		{"name": "test_a5_treasury_displays_rare_material", "fn": Callable(self, "_test_a5_treasury_displays_rare_material")},
		{"name": "test_a6_treasury_displays_and_clears_deficit_banner", "fn": Callable(self, "_test_a6_treasury_displays_and_clears_deficit_banner")},

		# Group B — Economy Summary
		{"name": "test_b1_economy_summary_displays_population_capacity", "fn": Callable(self, "_test_b1_economy_summary_displays_population_capacity")},
		{"name": "test_b2_economy_summary_displays_soldier_capacity", "fn": Callable(self, "_test_b2_economy_summary_displays_soldier_capacity")},
		{"name": "test_b3_economy_summary_displays_worker_capacity", "fn": Callable(self, "_test_b3_economy_summary_displays_worker_capacity")},
		{"name": "test_b4_economy_summary_displays_hero_capacity", "fn": Callable(self, "_test_b4_economy_summary_displays_hero_capacity")},
		{"name": "test_b5_economy_summary_displays_warehouse_capacity", "fn": Callable(self, "_test_b5_economy_summary_displays_warehouse_capacity")},

		# Group C — Upkeep
		{"name": "test_c1_upkeep_telemetry_displays_paid_status", "fn": Callable(self, "_test_c1_upkeep_telemetry_displays_paid_status")},
		{"name": "test_c2_upkeep_telemetry_displays_deficit_status", "fn": Callable(self, "_test_c2_upkeep_telemetry_displays_deficit_status")},
		{"name": "test_c3_upkeep_telemetry_displays_unpaid_amount", "fn": Callable(self, "_test_c3_upkeep_telemetry_displays_unpaid_amount")},
		{"name": "test_c4_upkeep_telemetry_consistent_with_economy_manager", "fn": Callable(self, "_test_c4_upkeep_telemetry_consistent_with_economy_manager")},

		# Group D — Merchant
		{"name": "test_d1_merchant_inventory_renders_all_slots", "fn": Callable(self, "_test_d1_merchant_inventory_renders_all_slots")},
		{"name": "test_d2_merchant_renders_price_per_slot", "fn": Callable(self, "_test_d2_merchant_renders_price_per_slot")},
		{"name": "test_d3_merchant_renders_stock_and_max_stock", "fn": Callable(self, "_test_d3_merchant_renders_stock_and_max_stock")},
		{"name": "test_d4_merchant_ui_buy_1_succeeds_with_feedback", "fn": Callable(self, "_test_d4_merchant_ui_buy_1_succeeds_with_feedback")},
		{"name": "test_d5_merchant_ui_bulk_buy_3_succeeds", "fn": Callable(self, "_test_d5_merchant_ui_bulk_buy_3_succeeds")},
		{"name": "test_d6_merchant_ui_insufficient_gold_disables_button_and_shows_state", "fn": Callable(self, "_test_d6_merchant_ui_insufficient_gold_disables_button_and_shows_state")},
		{"name": "test_d7_merchant_ui_out_of_stock_disables_button_and_shows_state", "fn": Callable(self, "_test_d7_merchant_ui_out_of_stock_disables_button_and_shows_state")},
		{"name": "test_d8_merchant_ui_battle_lock_disables_all_controls", "fn": Callable(self, "_test_d8_merchant_ui_battle_lock_disables_all_controls")},
		{"name": "test_d9_merchant_ui_game_over_lock_disables_all_controls", "fn": Callable(self, "_test_d9_merchant_ui_game_over_lock_disables_all_controls")},
		{"name": "test_d10_merchant_debug_refresh_button_labeled_and_works", "fn": Callable(self, "_test_d10_merchant_debug_refresh_button_labeled_and_works")},

		# Group E — Building Progression UX
		{"name": "test_e1_building_ux_displays_level_and_cost", "fn": Callable(self, "_test_e1_building_ux_displays_level_and_cost")},
		{"name": "test_e2_building_ux_displays_max_level", "fn": Callable(self, "_test_e2_building_ux_displays_max_level")},
		{"name": "test_e3_building_ux_displays_fortress_requirement_and_locked", "fn": Callable(self, "_test_e3_building_ux_displays_fortress_requirement_and_locked")},
		{"name": "test_e4_building_ux_upgrade_success_updates_ui_and_feedback", "fn": Callable(self, "_test_e4_building_ux_upgrade_success_updates_ui_and_feedback")},
		{"name": "test_e5_building_ux_upgrade_failure_displays_specific_reason", "fn": Callable(self, "_test_e5_building_ux_upgrade_failure_displays_specific_reason")},

		# Group F — Hero Progression UX
		{"name": "test_f1_hero_ux_displays_current_and_potential_star", "fn": Callable(self, "_test_f1_hero_ux_displays_current_and_potential_star")},
		{"name": "test_f2_hero_ux_displays_gold_cost_for_1_to_2_star", "fn": Callable(self, "_test_f2_hero_ux_displays_gold_cost_for_1_to_2_star")},
		{"name": "test_f3_hero_ux_displays_gold_and_material_cost_for_high_star", "fn": Callable(self, "_test_f3_hero_ux_displays_gold_and_material_cost_for_high_star")},
		{"name": "test_f4_hero_ux_insufficient_material_locks_ascend_with_reason", "fn": Callable(self, "_test_f4_hero_ux_insufficient_material_locks_ascend_with_reason")},
		{"name": "test_f5_hero_ux_ascension_success_and_max_potential_lock", "fn": Callable(self, "_test_f5_hero_ux_ascension_success_and_max_potential_lock")},

		# Group G — Training
		{"name": "test_g1_training_button_displays_dynamic_exp_yield", "fn": Callable(self, "_test_g1_training_button_displays_dynamic_exp_yield")},
		{"name": "test_g2_training_button_displays_fatigue_and_action_feedback", "fn": Callable(self, "_test_g2_training_button_displays_fatigue_and_action_feedback")},
		{"name": "test_g3_training_lock_disables_button_after_use_and_in_battle", "fn": Callable(self, "_test_g3_training_lock_disables_button_after_use_and_in_battle")},

		# Group H — Blacksmith
		{"name": "test_h1_blacksmith_ux_displays_effective_discount_and_bonus", "fn": Callable(self, "_test_h1_blacksmith_ux_displays_effective_discount_and_bonus")},
		{"name": "test_h2_blacksmith_ux_displays_canonical_60_percent_max_not_75", "fn": Callable(self, "_test_h2_blacksmith_ux_displays_canonical_60_percent_max_not_75")},
		{"name": "test_h3_blacksmith_ux_displays_repair_cost_and_respects_locks", "fn": Callable(self, "_test_h3_blacksmith_ux_displays_repair_cost_and_respects_locks")},

		# Group I — Touch Targets (>= 44x44)
		{"name": "test_i1_economy_and_repair_buttons_meet_44x44_touch_target", "fn": Callable(self, "_test_i1_economy_and_repair_buttons_meet_44x44_touch_target")},
		{"name": "test_i2_merchant_buttons_meet_44x44_touch_target", "fn": Callable(self, "_test_i2_merchant_buttons_meet_44x44_touch_target")},
		{"name": "test_i3_progression_hero_buttons_meet_44x44_touch_target", "fn": Callable(self, "_test_i3_progression_hero_buttons_meet_44x44_touch_target")},

		# Group J — State Locks
		{"name": "test_j1_preparation_wave_preview_recovery_allow_controls", "fn": Callable(self, "_test_j1_preparation_wave_preview_recovery_allow_controls")},
		{"name": "test_j2_battle_and_result_disable_economy_mutation_controls", "fn": Callable(self, "_test_j2_battle_and_result_disable_economy_mutation_controls")},
		{"name": "test_j3_game_over_disables_all_economy_merchant_progression_controls", "fn": Callable(self, "_test_j3_game_over_disables_all_economy_merchant_progression_controls")},

		# Group K — Snapshot / Reactive Update & Warehouse
		{"name": "test_k1_reactive_treasury_refresh_no_stale_state", "fn": Callable(self, "_test_k1_reactive_treasury_refresh_no_stale_state")},
		{"name": "test_k2_reactive_merchant_and_progression_refresh", "fn": Callable(self, "_test_k2_reactive_merchant_and_progression_refresh")},
		{"name": "test_k3_warehouse_ux_displays_capacity_and_conservation_table", "fn": Callable(self, "_test_k3_warehouse_ux_displays_capacity_and_conservation_table")}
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
	print("PHASE 7F TESTS SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [passed, failed, test_list.size()])
	print("================================================================")

	if failed > 0:
		quit(1)
	else:
		quit(0)


# ==============================================================================
# HELPERS
# ==============================================================================

func _create_scene_session() -> Dictionary:
	var scene_res: PackedScene = load("res://scenes/prototype/main_prototype.tscn")
	var instance: Node = scene_res.instantiate()
	root.add_child(instance)
	instance.setup_session()
	return {
		"instance": instance,
		"coordinator": instance.coordinator,
		"controller": instance.controller,
		"view": instance.debug_view
	}


func _cleanup_scene(s: Dictionary) -> void:
	if s.has("instance") and is_instance_valid(s["instance"]):
		s["instance"].queue_free()
	s.clear()


func _find_button_by_name(container: Node, target_name: String) -> Button:
	if container == null:
		return null
	if container is Button and container.name == target_name:
		return container as Button
	for c in container.get_children():
		var found := _find_button_by_name(c, target_name)
		if found != null:
			return found
	return null


func _find_label_by_name(container: Node, target_name: String) -> Label:
	if container == null:
		return null
	if container is Label and container.name == target_name:
		return container as Label
	for c in container.get_children():
		var found := _find_label_by_name(c, target_name)
		if found != null:
			return found
	return null


func _collect_buttons(container: Node, out_list: Array) -> void:
	if container == null:
		return
	if container is Button:
		out_list.append(container as Button)
	for c in container.get_children():
		_collect_buttons(c, out_list)


func _grant_abundant(coord: GameCoordinator) -> void:
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 50000)
	coord.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 500)
	coord.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 50)
	coord.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 20)
	coord.set_resource(ResourceLedger.RESOURCE_MONSTER_MATERIAL, 100)


# ==============================================================================
# GROUP A: TREASURY
# ==============================================================================

func _test_a1_treasury_displays_gold() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 1250)
	var ok: bool = ("1250" in view.get_treasury_summary_text()) and ("Gold" in view.get_treasury_summary_text())
	_cleanup_scene(s)
	return ok


func _test_a2_treasury_displays_monster_core() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 12)
	var txt: String = view.get_treasury_summary_text()
	var ok: bool = ("Monster Core" in txt) and ("12" in txt)
	_cleanup_scene(s)
	return ok


func _test_a3_treasury_displays_monster_material() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.set_resource(ResourceLedger.RESOURCE_MONSTER_MATERIAL, 35)
	var txt: String = view.get_treasury_summary_text()
	var ok: bool = ("Monster Material" in txt) and ("35" in txt)
	_cleanup_scene(s)
	return ok


func _test_a4_treasury_displays_basic_material() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 80)
	var txt: String = view.get_treasury_summary_text()
	var ok: bool = ("Basic Material" in txt) and ("80" in txt)
	_cleanup_scene(s)
	return ok


func _test_a5_treasury_displays_rare_material() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 6)
	var txt: String = view.get_treasury_summary_text()
	var ok: bool = ("Rare Material" in txt) and ("6" in txt)
	_cleanup_scene(s)
	return ok


func _test_a6_treasury_displays_and_clears_deficit_banner() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	var initial_empty: bool = view.get_deficit_banner_text().is_empty()

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 0)
	coord.process_cycle()
	var def_txt: String = view.get_deficit_banner_text()
	var shown: bool = ("ECONOMIC DEFICIT" in def_txt) and ("Unpaid Upkeep" in def_txt)

	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	coord.process_cycle()
	var cleared: bool = view.get_deficit_banner_text().is_empty()

	_cleanup_scene(s)
	return initial_empty and shown and cleared


# ==============================================================================
# GROUP B: ECONOMY SUMMARY
# ==============================================================================

func _test_b1_economy_summary_displays_population_capacity() -> bool:
	var s := _create_scene_session()
	var view: PrototypeDebugView = s["view"]
	var txt: String = view.get_economy_summary_text()
	var ok: bool = ("POPULATION" in txt) and ("18 / 30" in txt)
	_cleanup_scene(s)
	return ok


func _test_b2_economy_summary_displays_soldier_capacity() -> bool:
	var s := _create_scene_session()
	var view: PrototypeDebugView = s["view"]
	var txt: String = view.get_economy_summary_text()
	var ok: bool = ("SOLDIERS" in txt) and ("6 / 18" in txt)
	_cleanup_scene(s)
	return ok


func _test_b3_economy_summary_displays_worker_capacity() -> bool:
	var s := _create_scene_session()
	var view: PrototypeDebugView = s["view"]
	var txt: String = view.get_economy_summary_text()
	var ok: bool = ("WORKERS" in txt) and ("0 / 18" in txt)
	_cleanup_scene(s)
	return ok


func _test_b4_economy_summary_displays_hero_capacity() -> bool:
	var s := _create_scene_session()
	var view: PrototypeDebugView = s["view"]
	var txt: String = view.get_economy_summary_text()
	var ok: bool = ("HEROES" in txt) and ("2 / 6" in txt)
	_cleanup_scene(s)
	return ok


func _test_b5_economy_summary_displays_warehouse_capacity() -> bool:
	var s := _create_scene_session()
	var view: PrototypeDebugView = s["view"]
	var txt: String = view.get_economy_summary_text()
	var ok: bool = ("WAREHOUSE" in txt) and ("50 / 100" in txt)
	_cleanup_scene(s)
	return ok


# ==============================================================================
# GROUP C: UPKEEP TELEMETRY
# ==============================================================================

func _test_c1_upkeep_telemetry_displays_paid_status() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	coord.process_cycle()
	var txt: String = view.get_upkeep_telemetry_text()
	var ok: bool = ("UPKEEP" in txt) and ("Civilian" in txt) and ("Soldiers" in txt) and ("Mercenaries" in txt) and ("Status: PAID" in txt)
	_cleanup_scene(s)
	return ok


func _test_c2_upkeep_telemetry_displays_deficit_status() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 5)
	coord.process_cycle()
	var txt: String = view.get_upkeep_telemetry_text()
	var ok: bool = ("Status: DEFICIT" in txt)
	_cleanup_scene(s)
	return ok


func _test_c3_upkeep_telemetry_displays_unpaid_amount() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 10)
	coord.process_cycle()
	var unpaid: int = coord.get_unpaid_upkeep_amount()
	var txt: String = view.get_upkeep_telemetry_text()
	var ok: bool = unpaid > 0 and ("Unpaid: %d G" % unpaid in txt)
	_cleanup_scene(s)
	return ok


func _test_c4_upkeep_telemetry_consistent_with_economy_manager() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var ctrl: GameController = s["controller"]
	var view: PrototypeDebugView = s["view"]
	var tel: Dictionary = ctrl.get_upkeep_telemetry()
	var txt: String = view.get_upkeep_telemetry_text()
	var ok: bool = ("-%d G" % int(tel["civilian_upkeep"]) in txt) \
		and ("-%d G" % int(tel["soldier_upkeep"]) in txt) \
		and ("-%d G" % int(tel["total_upkeep"]) in txt)
	_cleanup_scene(s)
	return ok


# ==============================================================================
# GROUP D: MERCHANT UX
# ==============================================================================

func _test_d1_merchant_inventory_renders_all_slots() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	var inv: Array = coord.get_merchant_inventory()
	for slot in inv:
		var lbl := _find_label_by_name(view.get_merchant_container(), "LblMerchantSlot_" + str(slot["slot_id"]))
		if lbl == null:
			_cleanup_scene(s)
			return false
	_cleanup_scene(s)
	return inv.size() >= 4 and inv.size() <= 6


func _test_d2_merchant_renders_price_per_slot() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	var slot: Dictionary = coord.get_merchant_inventory()[0]
	var lbl := _find_label_by_name(view.get_merchant_container(), "LblMerchantSlot_" + str(slot["slot_id"]))
	var ok: bool = lbl != null and ("Price: %d Gold" % int(slot["unit_price"]) in lbl.text)
	_cleanup_scene(s)
	return ok


func _test_d3_merchant_renders_stock_and_max_stock() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	var slot: Dictionary = coord.get_merchant_inventory()[0]
	var lbl := _find_label_by_name(view.get_merchant_container(), "LblMerchantSlot_" + str(slot["slot_id"]))
	var expected: String = "Stock: %d / %d" % [int(slot["stock_quantity"]), int(slot["max_stock"])]
	var ok: bool = lbl != null and (expected in lbl.text)
	_cleanup_scene(s)
	return ok


func _test_d4_merchant_ui_buy_1_succeeds_with_feedback() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	var slot: Dictionary = coord.get_merchant_inventory()[0]
	var sid: String = str(slot["slot_id"])
	view._action_purchase_merchant(sid, 1)
	var fb: String = view.get_feedback_text()
	var ok: bool = ("PURCHASE SUCCESS" in fb) and (coord.get_basic_materials() == 1 or coord.get_rare_materials() == 1)
	_cleanup_scene(s)
	return ok


func _test_d5_merchant_ui_bulk_buy_3_succeeds() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	var sid: String = str(coord.get_merchant_inventory()[0]["slot_id"]) # slot_1 selalu BASIC_MATERIAL dengan stock >= 5
	view._action_purchase_merchant(sid, 3)
	var ok: bool = ("PURCHASE SUCCESS" in view.get_feedback_text()) and coord.get_basic_materials() == 3
	_cleanup_scene(s)
	return ok


func _test_d6_merchant_ui_insufficient_gold_disables_button_and_shows_state() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 0)
	var sid: String = str(coord.get_merchant_inventory()[0]["slot_id"])
	var lbl := _find_label_by_name(view.get_merchant_container(), "LblMerchantSlot_" + sid)
	var btn := _find_button_by_name(view.get_merchant_container(), "BtnMerchantBuy1_" + sid)
	var ok: bool = lbl != null and ("INSUFFICIENT GOLD" in lbl.text) and btn != null and btn.disabled and ("Gold" in btn.tooltip_text)
	_cleanup_scene(s)
	return ok


func _test_d7_merchant_ui_out_of_stock_disables_button_and_shows_state() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 5000)
	var slot: Dictionary = coord.get_merchant_inventory()[0]
	var sid: String = str(slot["slot_id"])
	coord.purchase_merchant_item(sid, int(slot["stock_quantity"])) # Habiskan stok
	var lbl := _find_label_by_name(view.get_merchant_container(), "LblMerchantSlot_" + sid)
	var btn := _find_button_by_name(view.get_merchant_container(), "BtnMerchantBuy1_" + sid)
	var ok: bool = lbl != null and ("OUT OF STOCK" in lbl.text) and btn != null and btn.disabled
	_cleanup_scene(s)
	return ok


func _test_d8_merchant_ui_battle_lock_disables_all_controls() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	coord.inspect_wave()
	coord.start_battle()
	var btns: Array = []
	_collect_buttons(view.get_merchant_container(), btns)
	var all_disabled: bool = btns.size() > 0
	for b in btns:
		if not (b as Button).disabled:
			all_disabled = false
	var header := _find_label_by_name(view.get_merchant_container(), "LblMerchantHeader")
	var ok: bool = all_disabled and header != null and ("BATTLE LOCK" in header.text)
	_cleanup_scene(s)
	return ok


func _test_d9_merchant_ui_game_over_lock_disables_all_controls() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	coord.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	coord._update_snapshot()
	coord.state_changed.emit(coord.get_current_state())
	var btns: Array = []
	_collect_buttons(view.get_merchant_container(), btns)
	var all_disabled: bool = btns.size() > 0
	for b in btns:
		if not (b as Button).disabled:
			all_disabled = false
	var header := _find_label_by_name(view.get_merchant_container(), "LblMerchantHeader")
	var ok: bool = all_disabled and header != null and ("GAME OVER" in header.text)
	_cleanup_scene(s)
	return ok


func _test_d10_merchant_debug_refresh_button_labeled_and_works() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	var btn := _find_button_by_name(view.get_merchant_container(), "BtnMerchantRefreshDebug")
	var labeled: bool = btn != null and ("[DEBUG]" in btn.text) and (not btn.disabled)
	var before_count: int = int(coord.get_merchant_state().get("refresh_count", 0))
	view._action_refresh_merchant()
	var after_count: int = int(coord.get_merchant_state().get("refresh_count", 0))
	_cleanup_scene(s)
	return labeled and after_count == before_count + 1


# ==============================================================================
# GROUP E: BUILDING PROGRESSION UX
# ==============================================================================

func _test_e1_building_ux_displays_level_and_cost() -> bool:
	var s := _create_scene_session()
	var view: PrototypeDebugView = s["view"]
	var lbl := _find_label_by_name(view.get_buildings_container(), "LblBld_fortress_main")
	var ok: bool = lbl != null and ("Level 1 / 5" in lbl.text) and ("75 Gold" in lbl.text) and ("5 Basic Material" in lbl.text)
	_cleanup_scene(s)
	return ok


func _test_e2_building_ux_displays_max_level() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	_grant_abundant(coord)
	for i in range(4):
		coord.upgrade_fortress()
	var lbl := _find_label_by_name(view.get_buildings_container(), "LblBld_fortress_main")
	var btn := _find_button_by_name(view.get_buildings_container(), "BtnUp_fortress_main")
	var ok: bool = lbl != null and ("Level 5 / 5 [MAX]" in lbl.text) and btn != null and btn.disabled and ("MAX" in btn.text)
	_cleanup_scene(s)
	return ok


func _test_e3_building_ux_displays_fortress_requirement_and_locked() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	_grant_abundant(coord)
	var lbl := _find_label_by_name(view.get_buildings_container(), "LblBld_barracks")
	var btn := _find_button_by_name(view.get_buildings_container(), "BtnUp_barracks")
	var ok: bool = lbl != null and ("Fortress Lv 2" in lbl.text) and btn != null and btn.disabled and ("LOCKED" in btn.text) and ("Fortress Level 2" in btn.tooltip_text)
	_cleanup_scene(s)
	return ok


func _test_e4_building_ux_upgrade_success_updates_ui_and_feedback() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	_grant_abundant(coord)
	view._action_upgrade_building("fortress_main")
	var lbl := _find_label_by_name(view.get_buildings_container(), "LblBld_fortress_main")
	var fb: String = view.get_feedback_text()
	var ok: bool = ("UPGRADE SUCCESS" in fb) and ("Lv 1 -> Lv 2" in fb) and lbl != null and ("Level 2 / 5" in lbl.text)
	_cleanup_scene(s)
	return ok


func _test_e5_building_ux_upgrade_failure_displays_specific_reason() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	coord.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 0)
	view._action_upgrade_building("fortress_main")
	var fb: String = view.get_feedback_text()
	var ok: bool = ("UPGRADE FAILED" in fb) and ("Basic Material" in fb)
	_cleanup_scene(s)
	return ok


# ==============================================================================
# GROUP F: HERO PROGRESSION UX
# ==============================================================================

func _test_f1_hero_ux_displays_current_and_potential_star() -> bool:
	var s := _create_scene_session()
	var view: PrototypeDebugView = s["view"]
	view._selected_hero_id = "hero_alder"
	view._on_state_changed(s["coordinator"].get_current_state())
	var lbl := _find_label_by_name(view.get_hero_detail_container(), "LblHeroAscensionPreview")
	var ok: bool = lbl != null and ("★ -> ★★" in lbl.text)
	_cleanup_scene(s)
	return ok


func _test_f2_hero_ux_displays_gold_cost_for_1_to_2_star() -> bool:
	var s := _create_scene_session()
	var view: PrototypeDebugView = s["view"]
	view._selected_hero_id = "hero_alder"
	view._on_state_changed(s["coordinator"].get_current_state())
	var lbl := _find_label_by_name(view.get_hero_detail_container(), "LblHeroAscensionPreview")
	var ok: bool = lbl != null and ("150 Gold" in lbl.text)
	_cleanup_scene(s)
	return ok


func _test_f3_hero_ux_displays_gold_and_material_cost_for_high_star() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	var h := HeroModel.new("h_high", "HighHero", 4, 5, HeroRole.KNIGHT, HeroLifecycleState.ROSTER_ACTIVE)
	h.level = 40
	coord.add_hero(h)
	view._selected_hero_id = "h_high"
	view._on_state_changed(coord.get_current_state())
	var lbl := _find_label_by_name(view.get_hero_detail_container(), "LblHeroAscensionPreview")
	var ok: bool = lbl != null and ("600 Gold" in lbl.text) and ("2 Rare Material" in lbl.text) and ("1 Monster Core" in lbl.text)
	_cleanup_scene(s)
	return ok


func _test_f4_hero_ux_insufficient_material_locks_ascend_with_reason() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	var h := HeroModel.new("h_mat", "MatHero", 3, 5, HeroRole.MAGE, HeroLifecycleState.ROSTER_ACTIVE)
	h.level = 30
	coord.add_hero(h)
	coord.set_resource(ResourceLedger.RESOURCE_GOLD, 1000)
	coord.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 0)
	view._selected_hero_id = "h_mat"
	view._on_state_changed(coord.get_current_state())
	var lbl := _find_label_by_name(view.get_hero_detail_container(), "LblHeroAscensionPreview")
	var btn := _find_button_by_name(view.get_hero_detail_container(), "BtnAscendHero")
	var ok: bool = lbl != null and ("LOCKED" in lbl.text) and ("1 Rare Material" in lbl.text) and btn != null and btn.disabled
	_cleanup_scene(s)
	return ok


func _test_f5_hero_ux_ascension_success_and_max_potential_lock() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	_grant_abundant(coord)
	var h := HeroModel.new("h_maxp", "MaxP", 2, 3, HeroRole.ARCHER, HeroLifecycleState.ROSTER_ACTIVE)
	h.level = 20
	coord.add_hero(h)
	view._selected_hero_id = "h_maxp"
	view._action_ascend_hero("h_maxp")
	var fb_ok: bool = ("ASCENSION SUCCESS" in view.get_feedback_text()) and h.current_star == 3
	var lbl := _find_label_by_name(view.get_hero_detail_container(), "LblHeroAscensionPreview")
	var btn := _find_button_by_name(view.get_hero_detail_container(), "BtnAscendHero")
	var max_locked: bool = lbl != null and ("MAX POTENTIAL" in lbl.text) and btn != null and btn.disabled
	_cleanup_scene(s)
	return fb_ok and max_locked


# ==============================================================================
# GROUP G: TRAINING UX
# ==============================================================================

func _test_g1_training_button_displays_dynamic_exp_yield() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	_grant_abundant(coord)
	view._selected_hero_id = "hero_alder"
	view._on_state_changed(coord.get_current_state())
	var btn1 := _find_button_by_name(view.get_hero_detail_container(), "BtnTrainHero")
	var lv1_ok: bool = btn1 != null and ("+40 EXP" in btn1.text)

	coord.upgrade_fortress() # Lv 2
	coord.upgrade_building("training_facility") # Lv 2
	coord.upgrade_fortress() # Lv 3
	coord.upgrade_building("training_facility") # Lv 3 -> +60 EXP
	var btn3 := _find_button_by_name(view.get_hero_detail_container(), "BtnTrainHero")
	var lv3_ok: bool = btn3 != null and ("+60 EXP" in btn3.text)

	_cleanup_scene(s)
	return lv1_ok and lv3_ok


func _test_g2_training_button_displays_fatigue_and_action_feedback() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	_grant_abundant(coord)
	coord.upgrade_fortress()
	coord.upgrade_building("training_facility") # Lv 2 -> +50 EXP
	view._selected_hero_id = "hero_alder"
	view._on_state_changed(coord.get_current_state())
	var btn := _find_button_by_name(view.get_hero_detail_container(), "BtnTrainHero")
	var has_fat: bool = btn != null and ("+15 Fat" in btn.text)
	view._action_train_hero("hero_alder")
	var fb_ok: bool = ("+50 EXP" in view.get_feedback_text()) and ("+15 Fatigue" in view.get_feedback_text())
	_cleanup_scene(s)
	return has_fat and fb_ok


func _test_g3_training_lock_disables_button_after_use_and_in_battle() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	view._selected_hero_id = "hero_alder"
	view._action_train_hero("hero_alder")
	var btn_used := _find_button_by_name(view.get_hero_detail_container(), "BtnTrainHero")
	var locked_after_use: bool = btn_used != null and btn_used.disabled

	view._selected_hero_id = "hero_lyra"
	coord.inspect_wave()
	coord.start_battle()
	var btn_battle := _find_button_by_name(view.get_hero_detail_container(), "BtnTrainHero")
	var locked_battle: bool = btn_battle != null and btn_battle.disabled

	_cleanup_scene(s)
	return locked_after_use and locked_battle


# ==============================================================================
# GROUP H: BLACKSMITH UX
# ==============================================================================

func _test_h1_blacksmith_ux_displays_effective_discount_and_bonus() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	_grant_abundant(coord)
	coord.allocate_workers(0, 2, 0) # 24%
	coord.upgrade_fortress()
	coord.upgrade_building("blacksmith") # Lv 2 -> +5% = 29%
	var txt: String = view.get_blacksmith_summary_text()
	var ok: bool = ("BLACKSMITH Lv 2" in txt) and ("Worker Discount: 24%" in txt) and ("Building Bonus: +5%" in txt) and ("Effective Discount: 29%" in txt)
	_cleanup_scene(s)
	return ok


func _test_h2_blacksmith_ux_displays_canonical_60_percent_max_not_75() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	_grant_abundant(coord)
	for i in range(4):
		coord.upgrade_fortress()
		coord.upgrade_building("blacksmith")
	coord.allocate_workers(0, 5, 0) # 60% + 20% -> clamped 60%
	var txt: String = view.get_blacksmith_summary_text()
	var ok: bool = ("Effective Discount: 60%" in txt) and ("Maximum: 60%" in txt) and (not ("75%" in txt))
	_cleanup_scene(s)
	return ok


func _test_h3_blacksmith_ux_displays_repair_cost_and_respects_locks() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord._warehouse.append(EquipmentModel.new("SWORD", 5, 50, 1))
	coord._update_snapshot()
	coord.state_changed.emit(coord.get_current_state())
	var btn := _find_button_by_name(view.get_blacksmith_container(), "BtnRepairEq_SWORD")
	var shows_cost: bool = btn != null and ("225 Gold" in btn.text)

	coord.inspect_wave()
	coord.start_battle()
	var btn_battle := _find_button_by_name(view.get_blacksmith_container(), "BtnRepairEq_SWORD")
	var battle_locked: bool = btn_battle != null and btn_battle.disabled and ("BATTLE LOCK" in btn_battle.text)

	_cleanup_scene(s)
	return shows_cost and battle_locked


# ==============================================================================
# GROUP I: MOBILE TOUCH TARGETS (>= 44x44)
# ==============================================================================

func _test_i1_economy_and_repair_buttons_meet_44x44_touch_target() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord._warehouse.append(EquipmentModel.new("SWORD", 1, 60, 1))
	coord._update_snapshot()
	coord.state_changed.emit(coord.get_current_state())

	var btn_rep_eq := _find_button_by_name(view.get_blacksmith_container(), "BtnRepairEq_SWORD")
	var btn_rep_fort := _find_button_by_name(view, "BtnRepFort")
	var btn_rep_wall := _find_button_by_name(view, "BtnRepWall")
	var btn_rep_gate := _find_button_by_name(view, "BtnRepGate")
	var btn_rec := _find_button_by_name(view, "BtnRecruitHero")

	var check_btns: Array = [btn_rep_eq, btn_rep_fort, btn_rep_wall, btn_rep_gate, btn_rec]
	for b in check_btns:
		if b == null or b.custom_minimum_size.x < 44.0 or b.custom_minimum_size.y < 44.0:
			_cleanup_scene(s)
			return false
	_cleanup_scene(s)
	return true


func _test_i2_merchant_buttons_meet_44x44_touch_target() -> bool:
	var s := _create_scene_session()
	var view: PrototypeDebugView = s["view"]
	var btns: Array = []
	_collect_buttons(view.get_merchant_container(), btns)
	if btns.is_empty():
		_cleanup_scene(s)
		return false
	for b in btns:
		var btn: Button = b as Button
		if btn.custom_minimum_size.x < 44.0 or btn.custom_minimum_size.y < 44.0:
			_cleanup_scene(s)
			return false
	_cleanup_scene(s)
	return true


func _test_i3_progression_hero_buttons_meet_44x44_touch_target() -> bool:
	var s := _create_scene_session()
	var view: PrototypeDebugView = s["view"]
	view._selected_hero_id = "hero_alder"
	view._on_state_changed(s["coordinator"].get_current_state())

	var bld_btns: Array = []
	_collect_buttons(view.get_buildings_container(), bld_btns)
	if bld_btns.size() < 9:
		_cleanup_scene(s)
		return false
	for b in bld_btns:
		var btn: Button = b as Button
		if btn.custom_minimum_size.x < 44.0 or btn.custom_minimum_size.y < 44.0:
			_cleanup_scene(s)
			return false

	var hero_btns: Array = [
		_find_button_by_name(view.get_hero_detail_container(), "BtnAscendHero"),
		_find_button_by_name(view.get_hero_detail_container(), "BtnTrainHero"),
		_find_button_by_name(view.get_hero_detail_container(), "BtnRestHero")
	]
	for hb in hero_btns:
		if hb == null or hb.custom_minimum_size.x < 44.0 or hb.custom_minimum_size.y < 44.0:
			_cleanup_scene(s)
			return false

	_cleanup_scene(s)
	return true


# ==============================================================================
# GROUP J: STATE LOCKS
# ==============================================================================

func _test_j1_preparation_wave_preview_recovery_allow_controls() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	_grant_abundant(coord)

	# PREPARATION
	var btn_prep := _find_button_by_name(view.get_buildings_container(), "BtnUp_fortress_main")
	var prep_ok: bool = btn_prep != null and (not btn_prep.disabled)

	# WAVE_PREVIEW
	coord.inspect_wave()
	var btn_prev := _find_button_by_name(view.get_buildings_container(), "BtnUp_fortress_main")
	var prev_ok: bool = btn_prev != null and (not btn_prev.disabled)

	# RECOVERY
	coord.get_state_machine().reset(GameplayStateMachine.STATE_RECOVERY)
	coord._update_snapshot()
	coord.state_changed.emit(coord.get_current_state())
	var btn_rec := _find_button_by_name(view.get_buildings_container(), "BtnUp_fortress_main")
	var rec_ok: bool = btn_rec != null and (not btn_rec.disabled)

	_cleanup_scene(s)
	return prep_ok and prev_ok and rec_ok


func _test_j2_battle_and_result_disable_economy_mutation_controls() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	_grant_abundant(coord)

	# BATTLE
	coord.inspect_wave()
	coord.start_battle()
	var b_up := _find_button_by_name(view.get_buildings_container(), "BtnUp_fortress_main")
	var b_m := _find_button_by_name(view.get_merchant_container(), "BtnMerchantRefreshDebug")
	var battle_ok: bool = b_up != null and b_up.disabled and b_m != null and b_m.disabled

	# RESULT
	coord.get_state_machine().reset(GameplayStateMachine.STATE_RESULT)
	coord._update_snapshot()
	coord.state_changed.emit(coord.get_current_state())
	var r_up := _find_button_by_name(view.get_buildings_container(), "BtnUp_fortress_main")
	var r_m := _find_button_by_name(view.get_merchant_container(), "BtnMerchantRefreshDebug")
	var result_ok: bool = r_up != null and r_up.disabled and r_m != null and r_m.disabled

	_cleanup_scene(s)
	return battle_ok and result_ok


func _test_j3_game_over_disables_all_economy_merchant_progression_controls() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	_grant_abundant(coord)
	coord.get_hero("hero_alder").level = 10
	view._selected_hero_id = "hero_alder"

	coord.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	coord._update_snapshot()
	coord.state_changed.emit(coord.get_current_state())

	var btn_up := _find_button_by_name(view.get_buildings_container(), "BtnUp_fortress_main")
	var btn_m := _find_button_by_name(view.get_merchant_container(), "BtnMerchantRefreshDebug")
	var btn_asc := _find_button_by_name(view.get_hero_detail_container(), "BtnAscendHero")
	var btn_rec := _find_button_by_name(view, "BtnRecruitHero")

	var ok: bool = btn_up != null and btn_up.disabled \
		and btn_m != null and btn_m.disabled \
		and btn_asc != null and btn_asc.disabled \
		and btn_rec != null and btn_rec.disabled
	_cleanup_scene(s)
	return ok


# ==============================================================================
# GROUP K: SNAPSHOT / REACTIVE UPDATE & WAREHOUSE
# ==============================================================================

func _test_k1_reactive_treasury_refresh_no_stale_state() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	coord.add_resource(ResourceLedger.RESOURCE_GOLD, 333)
	var after_add: bool = ("483" in view.get_treasury_summary_text())
	coord.spend_resource(ResourceLedger.RESOURCE_GOLD, 83)
	var after_spend: bool = ("400" in view.get_treasury_summary_text()) and (not ("483" in view.get_treasury_summary_text()))
	_cleanup_scene(s)
	return after_add and after_spend


func _test_k2_reactive_merchant_and_progression_refresh() -> bool:
	var s := _create_scene_session()
	var coord: GameCoordinator = s["coordinator"]
	var view: PrototypeDebugView = s["view"]
	_grant_abundant(coord)

	var slot: Dictionary = coord.get_merchant_inventory()[0]
	var sid: String = str(slot["slot_id"])
	var orig_stock: int = int(slot["stock_quantity"])
	coord.purchase_merchant_item(sid, 2)
	var m_lbl := _find_label_by_name(view.get_merchant_container(), "LblMerchantSlot_" + sid)
	var merchant_refreshed: bool = m_lbl != null and ("Stock: %d / %d" % [orig_stock - 2, int(slot["max_stock"])] in m_lbl.text)

	coord.upgrade_fortress()
	coord.upgrade_building("barracks")
	var econ_refreshed: bool = ("6 / 28" in view.get_economy_summary_text())

	_cleanup_scene(s)
	return merchant_refreshed and econ_refreshed


func _test_k3_warehouse_ux_displays_capacity_and_conservation_table() -> bool:
	var s := _create_scene_session()
	var view: PrototypeDebugView = s["view"]
	var txt: String = view.get_warehouse_summary_text()
	var ok: bool = ("Warehouse Capacity: 50 / 100" in txt) \
		and ("USBL" in txt) and ("DMGD" in txt) and ("HERO" in txt) and ("REGD" in txt) and ("TOTAL" in txt)
	_cleanup_scene(s)
	return ok
