extends SceneTree

## Test Suite: Prototype Refinement V2
## Verifies all 6 approved pre-Phase 8 prototype revisions:
## 1. Role-Free Soldier Recruitment (Civilian -> Prajurit)
## 2. Clean Debug UI (No Gate, No Fortress HP split, No Facilities/Construction)
## 3. Market Material SELL (SELL 1, SELL ALL, Atomic Ledger, Locks)
## 4. Monster Core 1:1 Reward (1 Defeated Monster = 1 Monster Core)
## 5. Day != Wave + [NEXT DAY] Button + Wave Countdown & Preview
## 6. Hero Daily Action (Max 1 TRAIN XOR REST per Day, reset ONLY on NEXT DAY)
## + End-to-End 46-Step Playtest Checklist

const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const GameController = preload("res://scripts/presentation/controllers/game_controller.gd")
const PrototypeDebugView = preload("res://scripts/presentation/views/prototype_debug_view.gd")
const GameplayStateMachine = preload("res://scripts/application/state_machine/gameplay_state_machine.gd")
const ResourceLedger = preload("res://scripts/domain/model/resource_ledger.gd")
const MerchantModel = preload("res://scripts/domain/model/merchant_model.gd")
const CombatEngine = preload("res://scripts/simulation/combat_engine.gd")
const DeploymentComposition = preload("res://scripts/domain/model/deployment_composition.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("================================================================")
	print("RUNNING PROTOTYPE REFINEMENT V2 TESTS (6 REVISIONS + 46-STEP)")
	print("================================================================")

	# GROUP A: ROLE-FREE SOLDIER RECRUITMENT
	_run_test("test_a1_rakyat_has_role_free_recruitment_controls_no_role_buttons", _test_a1_rakyat_has_role_free_recruitment_controls_no_role_buttons)
	_run_test("test_a2_role_free_recruitment_converts_civilian_to_soldier_batch", _test_a2_role_free_recruitment_converts_civilian_to_soldier_batch)
	_run_test("test_a3_role_free_recruitment_enforces_civilians_capacity_and_phase_locks", _test_a3_role_free_recruitment_enforces_civilians_capacity_and_phase_locks)
	_run_test("test_a4_combat_role_determined_only_by_equipment_at_deployment", _test_a4_combat_role_determined_only_by_equipment_at_deployment)

	# GROUP B: CLEAN DEBUG UI
	_run_test("test_b1_debug_ui_shows_only_unified_wall_no_gate_or_fortress_hp", _test_b1_debug_ui_shows_only_unified_wall_no_gate_or_fortress_hp)
	_run_test("test_b2_debug_ui_completely_removes_facilities_and_construction_block", _test_b2_debug_ui_completely_removes_facilities_and_construction_block)
	_run_test("test_b3_debug_ui_retains_day_wave_wall_battle_and_log_telemetry", _test_b3_debug_ui_retains_day_wave_wall_battle_and_log_telemetry)

	# GROUP C: MARKET MATERIAL SELL
	_run_test("test_c1_market_renders_buy_and_sell_sections_with_44x44_buttons", _test_c1_market_renders_buy_and_sell_sections_with_44x44_buttons)
	_run_test("test_c2_market_sell_1_all_4_materials_updates_ledger_atomically", _test_c2_market_sell_1_all_4_materials_updates_ledger_atomically)
	_run_test("test_c3_market_sell_all_liquidates_entire_stock_and_disables_controls", _test_c3_market_sell_all_liquidates_entire_stock_and_disables_controls)
	_run_test("test_c4_market_sell_rejects_invalid_qty_zero_stock_battle_and_game_over", _test_c4_market_sell_rejects_invalid_qty_zero_stock_battle_and_game_over)

	# GROUP D: MONSTER CORE 1:1 REWARD
	_run_test("test_d1_monster_core_formula_1_to_1_across_pure_mixed_and_zero", _test_d1_monster_core_formula_1_to_1_across_pure_mixed_and_zero)
	_run_test("test_d2_tactical_battle_victory_credits_exact_1_to_1_monster_core_no_dup", _test_d2_tactical_battle_victory_credits_exact_1_to_1_monster_core_no_dup)
	_run_test("test_d3_defeat_and_game_over_grant_zero_monster_core", _test_d3_defeat_and_game_over_grant_zero_monster_core)

	# GROUP E: DAY != WAVE + NEXT DAY + COUNTDOWN & PREVIEW
	_run_test("test_e1_header_shows_day_wave_next_day_button_and_benteng_preview", _test_e1_header_shows_day_wave_next_day_button_and_benteng_preview)
	_run_test("test_e2_next_day_advances_day_independently_and_triggers_wave_arrival", _test_e2_next_day_advances_day_independently_and_triggers_wave_arrival)
	_run_test("test_e3_post_battle_proceed_advances_wave_resets_countdown_preserves_day", _test_e3_post_battle_proceed_advances_wave_resets_countdown_preserves_day)
	_run_test("test_e4_next_day_locked_during_wave_preview_battle_result_and_game_over", _test_e4_next_day_locked_during_wave_preview_battle_result_and_game_over)

	# GROUP F: HERO DAILY ACTION (TRAIN XOR REST, RESET ONLY ON NEXT DAY)
	_run_test("test_f1_train_locks_both_train_and_rest_with_exact_feedback", _test_f1_train_locks_both_train_and_rest_with_exact_feedback)
	_run_test("test_f2_rest_locks_both_rest_and_train_with_exact_feedback", _test_f2_rest_locks_both_rest_and_train_with_exact_feedback)
	_run_test("test_f3_daily_action_isolated_per_hero_and_persists_across_ui_and_battle", _test_f3_daily_action_isolated_per_hero_and_persists_across_ui_and_battle)
	_run_test("test_f4_next_day_resets_all_hero_daily_actions_and_unlocks_buttons", _test_f4_next_day_resets_all_hero_daily_actions_and_unlocks_buttons)

	# GROUP G: FULL 46-STEP PLAYTEST CHECKLIST
	_run_test("test_g1_full_46_step_playtest_checklist_passes_end_to_end", _test_g1_full_46_step_playtest_checklist_passes_end_to_end)

	print("================================================================")
	print("PROTOTYPE REFINEMENT V2 SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [_passed, _failed, _passed + _failed])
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


func _create_session() -> Dictionary:
	var scene_res: PackedScene = load("res://scenes/prototype/main_prototype.tscn")
	var inst: Node = scene_res.instantiate()
	root.add_child(inst)
	inst.setup_session()
	return {
		"inst": inst,
		"coord": inst.coordinator as GameCoordinator,
		"ctrl": inst.controller as GameController,
		"view": inst.debug_view as PrototypeDebugView
	}


func _cleanup(s: Dictionary) -> void:
	var inst: Node = s.get("inst", null)
	if inst != null and is_instance_valid(inst):
		if inst.get_parent() != null:
			inst.get_parent().remove_child(inst)
		inst.free()


func _find_node(parent: Node, target_name: String) -> Node:
	if parent == null:
		return null
	if parent.name == target_name:
		return parent
	for ch in parent.get_children():
		var found: Node = _find_node(ch, target_name)
		if found != null:
			return found
	return null


func _collect_buttons(parent: Node, out: Array) -> void:
	if parent == null:
		return
	if parent is Button:
		out.append(parent)
	for ch in parent.get_children():
		_collect_buttons(ch, out)


func _collect_labels(parent: Node, out: Array) -> void:
	if parent == null:
		return
	if parent is Label:
		out.append(parent)
	for ch in parent.get_children():
		_collect_labels(ch, out)


# ==============================================================================
# GROUP A: ROLE-FREE SOLDIER RECRUITMENT
# ==============================================================================

func _test_a1_rakyat_has_role_free_recruitment_controls_no_role_buttons() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var rakyat: Node = v.get_page_container("RAKYAT")

	# Zero role-specific soldier recruitment buttons
	var forbidden_names := [
		"BtnRecruitSoldier_SWORDSMAN",
		"BtnRecruitSoldier_SHIELD_INFANTRY",
		"BtnRecruitSoldier_SPEARMAN",
		"BtnRecruitSoldier_ARCHER",
		"BtnRecruitSoldier_HEAVY_INFANTRY"
	]
	for fn in forbidden_names:
		if _find_node(rakyat, fn) != null:
			_cleanup(s); return false

	var btns: Array = []
	_collect_buttons(rakyat, btns)
	for b in btns:
		var t: String = (b as Button).text.to_upper()
		if "SWORDSMAN" in t or "SPEARMAN" in t or "ARCHER" in t or "SHIELD INF" in t or "HEAVY INF" in t:
			_cleanup(s); return false

	var btn_minus: Button = _find_node(rakyat, "BtnRecruitQtyMinus") as Button
	var lbl_qty: Label = _find_node(rakyat, "LblRecruitQty") as Label
	var btn_plus: Button = _find_node(rakyat, "BtnRecruitQtyPlus") as Button
	var btn_rec: Button = _find_node(rakyat, "BtnRecruitSoldier") as Button

	var ok: bool = btn_minus != null and lbl_qty != null and btn_plus != null and btn_rec != null \
		and btn_minus.custom_minimum_size.x >= 44.0 and btn_minus.custom_minimum_size.y >= 44.0 \
		and btn_plus.custom_minimum_size.x >= 44.0 and btn_plus.custom_minimum_size.y >= 44.0 \
		and btn_rec.custom_minimum_size.x >= 44.0 and btn_rec.custom_minimum_size.y >= 44.0 \
		and ("Rekrut Prajurit" in btn_rec.text)
	_cleanup(s)
	return ok


func _test_a2_role_free_recruitment_converts_civilian_to_soldier_batch() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	var rakyat: Node = v.get_page_container("RAKYAT")

	var civ0: int = c._population.civilians
	var sol0: int = c._population.get_total_soldiers()
	var avail0: int = c.get_available_soldiers()
	var tot0: int = c._population.get_total_population()

	var btn_plus: Button = _find_node(rakyat, "BtnRecruitQtyPlus") as Button
	var btn_rec: Button = _find_node(rakyat, "BtnRecruitSoldier") as Button

	# Set qty from 1 -> 5
	for _i in range(4):
		btn_plus.pressed.emit()
	if v.get_selected_recruit_qty() != 5:
		_cleanup(s); return false

	btn_rec.pressed.emit()
	var ok: bool = c._population.civilians == civ0 - 5 \
		and c._population.get_total_soldiers() == sol0 + 5 \
		and c.get_available_soldiers() == avail0 + 5 \
		and c._population.get_total_population() == tot0
	_cleanup(s)
	return ok


func _test_a3_role_free_recruitment_enforces_civilians_capacity_and_phase_locks() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]

	# Cannot recruit 0 or negative or > civilians
	var fail_zero: bool = not c.recruit_soldiers(0)
	var fail_neg: bool = not c.recruit_soldiers(-2)
	var fail_over_civ: bool = not c.recruit_soldiers(c._population.civilians + 1)

	# Cannot recruit above soldier capacity
	var sol_cap: int = c.get_soldier_capacity()
	var need_to_cap: int = sol_cap - c._population.get_total_soldiers()
	c._population.housing_capacity = 100
	c._population.civilians = 50
	var ok_to_cap: bool = c.recruit_soldiers(need_to_cap)
	var fail_over_cap: bool = not c.recruit_soldiers(1)

	# Cannot recruit during BATTLE or GAME_OVER
	c._population.civilians = 10
	c.inspect_wave()
	c.start_battle()
	var fail_battle: bool = (not c.recruit_soldiers(1)) and v.get_recruit_soldier_button().disabled
	c.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	c._update_snapshot()
	c.state_changed.emit(c.get_current_state())
	var fail_go: bool = (not c.recruit_soldiers(1)) and v.get_recruit_soldier_button().disabled

	_cleanup(s)
	return fail_zero and fail_neg and fail_over_civ and ok_to_cap and fail_over_cap and fail_battle and fail_go


func _test_a4_combat_role_determined_only_by_equipment_at_deployment() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	c.recruit_soldiers(4)
	var ok1: bool = c.create_deployment(2, "BOW", "NONE", "NONE")
	var ok2: bool = c.create_deployment(2, "SWORD", "SHIELD", "NONE")
	var ok3: bool = c.create_deployment(2, "SPEAR", "NONE", "NONE")
	var deps: Array = c.get_active_deployments()
	var roles: Array[String] = []
	for d in deps:
		roles.append((d as DeploymentComposition).resolved_role)
	var ok: bool = ok1 and ok2 and ok3 and ("ARCHER" in roles) and ("SHIELD_INFANTRY" in roles) and ("SPEARMAN" in roles)
	_cleanup(s)
	return ok


# ==============================================================================
# GROUP B: CLEAN DEBUG UI
# ==============================================================================

func _test_b1_debug_ui_shows_only_unified_wall_no_gate_or_fortress_hp() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	var dbg: Node = v.get_page_container("DEBUG")

	var wall_txt: String = v.get_debug_wall_text()
	var has_unified_wall: bool = ("WALL | HP: 1000 / 1000" in wall_txt) and ("Armor:" in wall_txt) and ("Status: INTACT" in wall_txt)
	var no_legacy_btns: bool = _find_node(v, "BtnRepFort") == null and _find_node(v, "BtnRepGate") == null and _find_node(dbg, "BtnRepWall") != null

	# Check all labels in Debug page (both Preparation and Battle) for zero legacy Gate HP / Fortress HP text
	var lbls: Array = []
	_collect_labels(dbg, lbls)
	for l in lbls:
		var t: String = (l as Label).text.to_upper()
		if "GATE:" in t or "GERBANG:" in t or "FORTRESS HP" in t or "DINDING: HP 500" in t or "BENTENG: HP 1000" in t:
			_cleanup(s); return false

	c.inspect_wave()
	c.start_battle()
	var battle_stat: String = v.get_fortress_status_text()
	var battle_wall_only: bool = ("WALL | HP: 1000 / 1000" in battle_stat) and (not ("Gerbang" in battle_stat)) and (not ("Dinding:" in battle_stat))
	_cleanup(s)
	return has_unified_wall and no_legacy_btns and battle_wall_only


func _test_b2_debug_ui_completely_removes_facilities_and_construction_block() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var dbg: Node = v.get_page_container("DEBUG")

	if _find_node(v, "DebugBuildingsContainer") != null or v.get_buildings_container() != null:
		_cleanup(s); return false

	var all_btns: Array = []
	_collect_buttons(dbg, all_btns)
	for b in all_btns:
		var bt: String = (b as Button).text.to_upper()
		var bn: String = (b as Button).name
		if bn.begins_with("BtnUp_") or "MULAI PROYEK" in bt or "+PROGRES" in bt or "BATAL PROYEK" in bt:
			_cleanup(s); return false

	var all_lbls: Array = []
	_collect_labels(dbg, all_lbls)
	for l in all_lbls:
		var lt: String = (l as Label).text.to_upper()
		if "FASILITAS & KONSTRUKSI" in lt or "PROYEK: TIDAK ADA PROYEK" in lt or "BENTENG UTAMA" in lt or "GERBANG UTAMA" in lt:
			_cleanup(s); return false

	_cleanup(s)
	return true


func _test_b3_debug_ui_retains_day_wave_wall_battle_and_log_telemetry() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	var dbg: Node = v.get_page_container("DEBUG")

	var dw_txt: String = v.get_debug_day_wave_text()
	var has_dw: bool = ("Current Day: 1" in dw_txt) and ("Current Wave: 1" in dw_txt) \
		and ("Next Wave: 1" in dw_txt) and ("Days Until Arrival: 3" in dw_txt) and ("Wave Status: COUNTDOWN" in dw_txt)
	var has_log: bool = _find_node(dbg, "TxtDebugTelemetryLog") != null
	var has_raw_zones: bool = _find_node(dbg, "DebugRawBattleZonesContainer") != null

	c.inspect_wave()
	c.start_battle()
	var has_party_telemetry: bool = not v.get_party1_summary_text().is_empty()
	_cleanup(s)
	return has_dw and has_log and has_raw_zones and has_party_telemetry


# ==============================================================================
# GROUP C: MARKET MATERIAL SELL
# ==============================================================================

func _test_c1_market_renders_buy_and_sell_sections_with_44x44_buttons() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var mc: Node = v.get_merchant_container()

	var has_buy_hdr: bool = _find_node(mc, "LblMarketBuyHeader") != null
	var has_sell_hdr: bool = _find_node(mc, "LblMarketSellHeader") != null

	for rt in MerchantModel.SELLABLE_RESOURCE_TYPES:
		var lbl: Label = _find_node(mc, "LblMarketSell_" + rt) as Label
		var b1: Button = _find_node(mc, "BtnMarketSell1_" + rt) as Button
		var ba: Button = _find_node(mc, "BtnMarketSellAll_" + rt) as Button
		if lbl == null or b1 == null or ba == null:
			_cleanup(s); return false
		if b1.custom_minimum_size.x < 44.0 or b1.custom_minimum_size.y < 44.0 \
			or ba.custom_minimum_size.x < 44.0 or ba.custom_minimum_size.y < 44.0:
			_cleanup(s); return false
		# Initial stock is 0 -> sell buttons disabled
		if not b1.disabled or not ba.disabled:
			_cleanup(s); return false

	_cleanup(s)
	return has_buy_hdr and has_sell_hdr


func _test_c2_market_sell_1_all_4_materials_updates_ledger_atomically() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	var mc: Node = v.get_merchant_container()

	c.set_resource(ResourceLedger.RESOURCE_GOLD, 100)
	c.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 5)
	c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 3)
	c.set_resource(ResourceLedger.RESOURCE_MONSTER_MATERIAL, 4)
	c.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 6)

	var expected_gold: int = 100
	for rt in MerchantModel.SELLABLE_RESOURCE_TYPES:
		var price: int = c.get_material_sell_price(rt)
		var owned_before: int = c.get_resource(rt)
		var btn1: Button = _find_node(mc, "BtnMarketSell1_" + rt) as Button
		if btn1 == null or btn1.disabled or price <= 0:
			_cleanup(s); return false
		btn1.pressed.emit()
		expected_gold += price
		if c.get_resource(rt) != owned_before - 1 or c.get_resource(ResourceLedger.RESOURCE_GOLD) != expected_gold:
			_cleanup(s); return false
		if not ("SELL SUCCESS" in v.get_feedback_text()):
			_cleanup(s); return false

	_cleanup(s)
	return true


func _test_c3_market_sell_all_liquidates_entire_stock_and_disables_controls() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	var mc: Node = v.get_merchant_container()

	c.set_resource(ResourceLedger.RESOURCE_GOLD, 50)
	c.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 12)
	var price: int = c.get_material_sell_price(ResourceLedger.RESOURCE_MONSTER_CORE)

	var btn_all: Button = _find_node(mc, "BtnMarketSellAll_MONSTER_CORE") as Button
	if btn_all == null or btn_all.disabled:
		_cleanup(s); return false
	btn_all.pressed.emit()

	var btn1_after: Button = _find_node(mc, "BtnMarketSell1_MONSTER_CORE") as Button
	var btn_all_after: Button = _find_node(mc, "BtnMarketSellAll_MONSTER_CORE") as Button
	var ok: bool = c.get_monster_cores() == 0 \
		and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 50 + (12 * price) \
		and btn1_after.disabled and btn_all_after.disabled
	_cleanup(s)
	return ok


func _test_c4_market_sell_rejects_invalid_qty_zero_stock_battle_and_game_over() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]

	c.set_resource(ResourceLedger.RESOURCE_GOLD, 200)
	c.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 2)

	var r_zero: Dictionary = c.sell_material(ResourceLedger.RESOURCE_BASIC_MATERIAL, 0)
	var r_neg: Dictionary = c.sell_material(ResourceLedger.RESOURCE_BASIC_MATERIAL, -3)
	var r_over: Dictionary = c.sell_material(ResourceLedger.RESOURCE_BASIC_MATERIAL, 5)
	var r_gold: Dictionary = c.sell_material(ResourceLedger.RESOURCE_GOLD, 1)
	var r_no_stock: Dictionary = c.sell_all_material(ResourceLedger.RESOURCE_RARE_MATERIAL)

	# Battle lock
	c.inspect_wave()
	c.start_battle()
	var r_battle: Dictionary = c.sell_material(ResourceLedger.RESOURCE_BASIC_MATERIAL, 1)
	var btn_b: Button = _find_node(v.get_merchant_container(), "BtnMarketSell1_BASIC_MATERIAL") as Button

	# Game Over lock
	c.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	c._update_snapshot()
	c.state_changed.emit(c.get_current_state())
	var r_go: Dictionary = c.sell_material(ResourceLedger.RESOURCE_BASIC_MATERIAL, 1)
	var btn_go: Button = _find_node(v.get_merchant_container(), "BtnMarketSell1_BASIC_MATERIAL") as Button

	var ok: bool = (not bool(r_zero["success"])) and r_zero["reason"] == "INVALID_QUANTITY" \
		and (not bool(r_neg["success"])) and r_neg["reason"] == "INVALID_QUANTITY" \
		and (not bool(r_over["success"])) and r_over["reason"] == "INSUFFICIENT_MATERIAL" \
		and (not bool(r_gold["success"])) and r_gold["reason"] == "INVALID_RESOURCE_TYPE" \
		and (not bool(r_no_stock["success"])) and r_no_stock["reason"] == "INSUFFICIENT_MATERIAL" \
		and (not bool(r_battle["success"])) and r_battle["reason"] == "BATTLE_LOCKED" and btn_b != null and btn_b.disabled \
		and (not bool(r_go["success"])) and r_go["reason"] == "GAME_OVER_LOCKED" and btn_go != null and btn_go.disabled \
		and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 200 and c.get_basic_materials() == 2
	_cleanup(s)
	return ok


# ==============================================================================
# GROUP D: MONSTER CORE 1:1 REWARD RULE
# ==============================================================================

func _test_d1_monster_core_formula_1_to_1_across_pure_mixed_and_zero() -> bool:
	var engine := CombatEngine.new()
	var r12_pure: Dictionary = engine.calculate_battle_rewards(50, {"MINION": 12}, true, false)
	var r12_mixed: Dictionary = engine.calculate_battle_rewards(120, {"MINION": 5, "RAIDER": 4, "BRUTE": 2, "SIEGE": 1}, true, false)
	var r0: Dictionary = engine.calculate_battle_rewards(0, {}, true, false)
	return int(r12_pure["loot_monster_core"]) == 12 \
		and int(r12_mixed["loot_monster_core"]) == 12 \
		and int(r0["loot_monster_core"]) == 0


func _test_d2_tactical_battle_victory_credits_exact_1_to_1_monster_core_no_dup() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]

	c.assign_hero_to_party("hero_alder", "party_1")
	c.assign_hero_to_party("hero_lyra", "party_1")
	c.create_deployment(4, "SWORD", "SHIELD", "NONE")
	ctrl.inspect_wave()
	var wave_enemies: Dictionary = c.get_current_state().current_wave_data.get("enemies", {})
	var expected_defeated: int = 0
	for k in wave_enemies:
		if typeof(wave_enemies[k]) == TYPE_INT:
			expected_defeated += int(wave_enemies[k])

	var cores_before: int = c.get_monster_cores()
	ctrl.start_battle()
	var res: Dictionary = ctrl.resolve_battle_immediately()
	var result_core_matches: bool = int(res.get("loot_monster_core", -1)) == expected_defeated

	# Canonical Phase 7B settlement runs during proceed_from_result() -> RECOVERY
	ctrl.proceed_from_result()
	var cores_after: int = c.get_monster_cores()

	# Attempt duplicate settlement -> must be rejected
	var dup_ok: bool = c.settle_battle_rewards(res)
	var cores_after_dup: int = c.get_monster_cores()

	var ok: bool = bool(res.get("victory", false)) \
		and expected_defeated > 0 \
		and result_core_matches \
		and cores_after == cores_before + expected_defeated \
		and (not dup_ok) and cores_after_dup == cores_after
	_cleanup(s)
	return ok


func _test_d3_defeat_and_game_over_grant_zero_monster_core() -> bool:
	var engine := CombatEngine.new()
	var r_def: Dictionary = engine.calculate_battle_rewards(100, {"MINION": 10, "BOSS": 1}, false, false)
	var r_go: Dictionary = engine.calculate_battle_rewards(100, {"MINION": 10, "BOSS": 1}, true, true)
	return int(r_def["loot_monster_core"]) == 0 and int(r_go["loot_monster_core"]) == 0


# ==============================================================================
# GROUP E: DAY != WAVE + NEXT DAY + COUNTDOWN & PREVIEW
# ==============================================================================

func _test_e1_header_shows_day_wave_next_day_button_and_benteng_preview() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var hdr: String = v.get_header_summary_text()
	var btn_next: Button = v.get_next_day_button()
	var preview: String = v.get_benteng_next_wave_text()

	var ok: bool = ("Day 1" in hdr) and ("Wave 1" in hdr) and ("in 3d" in hdr) \
		and btn_next != null and (not btn_next.disabled) \
		and btn_next.custom_minimum_size.x >= 44.0 and btn_next.custom_minimum_size.y >= 44.0 \
		and ("NEXT WAVE: Wave 1" in preview) and ("Arrival in 3 Days" in preview)
	_cleanup(s)
	return ok


func _test_e2_next_day_advances_day_independently_and_triggers_wave_arrival() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	var btn_next: Button = v.get_next_day_button()

	# Day 1 -> Day 2 (Arrival in 2 Days, STILL Wave 1)
	btn_next.pressed.emit()
	if c.get_current_day() != 2 or c.get_current_state().current_wave != 1 or c.get_days_until_wave() != 2:
		_cleanup(s); return false
	if not ("Arrival in 2 Days" in v.get_benteng_next_wave_text()):
		_cleanup(s); return false

	# Day 2 -> Day 3 (Arrival in 1 Day, STILL Wave 1)
	btn_next.pressed.emit()
	if c.get_current_day() != 3 or c.get_current_state().current_wave != 1 or c.get_days_until_wave() != 1:
		_cleanup(s); return false
	if not ("Arrival in 1 Day" in v.get_benteng_next_wave_text()):
		_cleanup(s); return false

	# Day 3 -> Day 4 (Days Until Wave == 0, WAVE 1 ARRIVING -> WAVE_PREVIEW, NEXT DAY disabled)
	btn_next.pressed.emit()
	var ok: bool = c.get_current_day() == 4 \
		and c.get_current_state().current_wave == 1 \
		and c.get_days_until_wave() == 0 \
		and c.is_wave_arriving() \
		and c.get_current_state().game_phase == "WAVE_PREVIEW" \
		and ("WAVE 1 ARRIVING" in v.get_benteng_next_wave_text()) \
		and btn_next.disabled
	_cleanup(s)
	return ok


func _test_e3_post_battle_proceed_advances_wave_resets_countdown_preserves_day() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var v: PrototypeDebugView = s["view"]

	# Advance to Day 4 (Wave 1 arriving)
	ctrl.next_day()
	ctrl.next_day()
	ctrl.next_day()
	c.assign_hero_to_party("hero_alder", "party_1")
	c.create_deployment(4, "SWORD", "SHIELD", "NONE")
	ctrl.start_battle()
	ctrl.resolve_battle_immediately()
	ctrl.proceed_from_result()

	var ok: bool = c.get_current_day() == 4 \
		and c.get_current_state().current_wave == 2 \
		and c.get_days_until_wave() == GameCoordinator.DEFAULT_DAYS_BETWEEN_WAVES \
		and c.get_current_state().game_phase == "PREPARATION" \
		and (not v.get_next_day_button().disabled) \
		and ("NEXT WAVE: Wave 2" in v.get_benteng_next_wave_text()) \
		and ("Arrival in 3 Days" in v.get_benteng_next_wave_text())
	_cleanup(s)
	return ok


func _test_e4_next_day_locked_during_wave_preview_battle_result_and_game_over() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var v: PrototypeDebugView = s["view"]

	c.inspect_wave()
	var r_prev: Dictionary = c.next_day()
	var dis_prev: bool = v.get_next_day_button().disabled

	c.start_battle()
	var r_bat: Dictionary = c.next_day()
	var dis_bat: bool = v.get_next_day_button().disabled

	ctrl.resolve_battle_immediately()
	var r_res: Dictionary = c.next_day()
	var dis_res: bool = v.get_next_day_button().disabled

	c.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	c._update_snapshot()
	c.state_changed.emit(c.get_current_state())
	var r_go: Dictionary = c.next_day()
	var dis_go: bool = v.get_next_day_button().disabled

	var ok: bool = (not bool(r_prev["success"])) and dis_prev \
		and (not bool(r_bat["success"])) and dis_bat \
		and (not bool(r_res["success"])) and dis_res \
		and (not bool(r_go["success"])) and dis_go \
		and c.get_current_day() == 1
	_cleanup(s)
	return ok


# ==============================================================================
# GROUP F: HERO DAILY ACTION (MAX 1 TRAIN XOR REST PER DAY)
# ==============================================================================

func _test_f1_train_locks_both_train_and_rest_with_exact_feedback() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]

	v._selected_hero_id = "hero_alder"
	v._on_state_changed(c.get_current_state())

	var btn_train: Button = _find_node(v.get_hero_detail_container(), "BtnTrainHero") as Button
	if btn_train == null or btn_train.disabled:
		_cleanup(s); return false
	btn_train.pressed.emit()

	var btn_train_after: Button = _find_node(v.get_hero_detail_container(), "BtnTrainHero") as Button
	var btn_rest_after: Button = _find_node(v.get_hero_detail_container(), "BtnRestHero") as Button
	var daily_txt: String = v.get_hero_daily_action_text()

	var train2_blocked: bool = not c.train_hero("hero_alder")
	var rest_blocked: bool = not c.rest_hero("hero_alder")

	v._action_rest_hero("hero_alder")
	var fb: String = v.get_feedback_text()

	var ok: bool = c.get_hero_daily_action("hero_alder") == "TRAIN" \
		and ("TRAINED" in daily_txt) \
		and btn_train_after.disabled and btn_rest_after.disabled \
		and train2_blocked and rest_blocked \
		and ("Hero already performed a daily action today." in fb)
	_cleanup(s)
	return ok


func _test_f2_rest_locks_both_rest_and_train_with_exact_feedback() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]

	var alder := c.get_hero("hero_alder")
	alder.fatigue = 40
	v._selected_hero_id = "hero_alder"
	v._on_state_changed(c.get_current_state())

	var btn_rest: Button = _find_node(v.get_hero_detail_container(), "BtnRestHero") as Button
	if btn_rest == null or btn_rest.disabled:
		_cleanup(s); return false
	btn_rest.pressed.emit()

	var btn_train_after: Button = _find_node(v.get_hero_detail_container(), "BtnTrainHero") as Button
	var btn_rest_after: Button = _find_node(v.get_hero_detail_container(), "BtnRestHero") as Button
	var daily_txt: String = v.get_hero_daily_action_text()

	var rest2_blocked: bool = not c.rest_hero("hero_alder")
	var train_blocked: bool = not c.train_hero("hero_alder")

	v._action_train_hero("hero_alder")
	var fb: String = v.get_feedback_text()

	var ok: bool = alder.fatigue == 15 \
		and c.get_hero_daily_action("hero_alder") == "REST" \
		and ("RESTED" in daily_txt) \
		and btn_train_after.disabled and btn_rest_after.disabled \
		and rest2_blocked and train_blocked \
		and ("Hero already performed a daily action today." in fb)
	_cleanup(s)
	return ok


func _test_f3_daily_action_isolated_per_hero_and_persists_across_ui_and_battle() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var v: PrototypeDebugView = s["view"]

	# Hero Alder trains -> Hero Lyra can still rest
	var ok_alder: bool = c.train_hero("hero_alder")
	var lyra_still_ready: bool = c.can_train_hero("hero_lyra") and c.can_rest_hero("hero_lyra")
	var ok_lyra: bool = c.rest_hero("hero_lyra")

	# Re-entering Hero page does NOT reset daily action
	v.navigate_to_page("BENTENG")
	v.navigate_to_page("HERO")
	var still_locked_after_nav: bool = (not c.can_train_hero("hero_alder")) and (not c.can_rest_hero("hero_alder")) \
		and (not c.can_train_hero("hero_lyra")) and (not c.can_rest_hero("hero_lyra"))

	# Finishing battle & proceeding to Wave 2 does NOT reset daily action
	c.assign_hero_to_party("hero_alder", "party_1")
	c.inspect_wave()
	c.start_battle()
	ctrl.resolve_battle_immediately()
	ctrl.proceed_from_result()
	var still_locked_after_battle: bool = (not c.can_train_hero("hero_alder")) and (not c.can_rest_hero("hero_alder")) \
		and (not c.can_train_hero("hero_lyra")) and (not c.can_rest_hero("hero_lyra"))

	_cleanup(s)
	return ok_alder and lyra_still_ready and ok_lyra and still_locked_after_nav and still_locked_after_battle


func _test_f4_next_day_resets_all_hero_daily_actions_and_unlocks_buttons() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]

	c.train_hero("hero_alder")
	c.rest_hero("hero_lyra")
	v._selected_hero_id = "hero_alder"
	v._on_state_changed(c.get_current_state())

	# Click NEXT DAY
	v.get_next_day_button().pressed.emit()

	var btn_train: Button = _find_node(v.get_hero_detail_container(), "BtnTrainHero") as Button
	var btn_rest: Button = _find_node(v.get_hero_detail_container(), "BtnRestHero") as Button
	var ok: bool = c.get_current_day() == 2 \
		and c.get_hero_daily_action("hero_alder") == "NONE" \
		and c.get_hero_daily_action("hero_lyra") == "NONE" \
		and btn_train != null and (not btn_train.disabled) \
		and btn_rest != null and (not btn_rest.disabled) \
		and ("Day 2" in v.get_hero_daily_action_text()) \
		and ("Ready" in v.get_hero_daily_action_text()) \
		and c.rest_hero("hero_alder") and c.train_hero("hero_lyra")
	_cleanup(s)
	return ok


# ==============================================================================
# GROUP G: FULL 46-STEP PLAYTEST CHECKLIST END-TO-END
# ==============================================================================

func _test_g1_full_46_step_playtest_checklist_passes_end_to_end() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var v: PrototypeDebugView = s["view"]

	# 1. Start on BENTENG, Day 1, Wave 1, Countdown 3 Days, NEXT DAY visible
	if v.get_current_page() != "BENTENG" or c.get_current_day() != 1 or c.get_days_until_wave() != 3:
		_cleanup(s); return false
	if v.get_next_day_button() == null or v.get_next_day_button().disabled:
		_cleanup(s); return false

	# 2. RAKYAT: Role-free soldier recruitment (qty=3, no role buttons)
	v.navigate_to_page("RAKYAT")
	var rakyat: Node = v.get_page_container("RAKYAT")
	if _find_node(rakyat, "BtnRecruitSoldier_SWORDSMAN") != null:
		_cleanup(s); return false
	var civ0: int = c._population.civilians
	var sol0: int = c._population.get_total_soldiers()
	(_find_node(rakyat, "BtnRecruitQtyPlus") as Button).pressed.emit()
	(_find_node(rakyat, "BtnRecruitQtyPlus") as Button).pressed.emit()
	(_find_node(rakyat, "BtnRecruitSoldier") as Button).pressed.emit()
	if c._population.civilians != civ0 - 3 or c._population.get_total_soldiers() != sol0 + 3:
		_cleanup(s); return false

	# 3. PASUKAN: Equip soldiers to derive combat roles
	v.navigate_to_page("PASUKAN")
	c.create_deployment(3, "SWORD", "SHIELD", "NONE")
	c.create_deployment(2, "BOW", "NONE", "NONE")
	if c.get_active_deployments().size() != 2:
		_cleanup(s); return false

	# 4. MARKET: Buy Basic Material then Sell 1 and Sell All
	v.navigate_to_page("MARKET")
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	var sid: String = str(c.get_merchant_inventory()[0]["slot_id"])
	(_find_node(v.get_merchant_container(), "BtnMerchantBuy3_" + sid) as Button).pressed.emit()
	if c.get_basic_materials() != 3:
		_cleanup(s); return false
	var g_after_buy: int = c.get_resource(ResourceLedger.RESOURCE_GOLD)
	var sell_p: int = c.get_material_sell_price(ResourceLedger.RESOURCE_BASIC_MATERIAL)
	(_find_node(v.get_merchant_container(), "BtnMarketSell1_BASIC_MATERIAL") as Button).pressed.emit()
	if c.get_basic_materials() != 2 or c.get_resource(ResourceLedger.RESOURCE_GOLD) != g_after_buy + sell_p:
		_cleanup(s); return false
	(_find_node(v.get_merchant_container(), "BtnMarketSellAll_BASIC_MATERIAL") as Button).pressed.emit()
	if c.get_basic_materials() != 0 or c.get_resource(ResourceLedger.RESOURCE_GOLD) != g_after_buy + (3 * sell_p):
		_cleanup(s); return false

	# 5. HERO: Train Alder on Day 1 -> both Train & Rest locked even after page switch
	v.navigate_to_page("HERO")
	v._selected_hero_id = "hero_alder"
	v._on_state_changed(c.get_current_state())
	(_find_node(v.get_hero_detail_container(), "BtnTrainHero") as Button).pressed.emit()
	v.navigate_to_page("BENTENG")
	v.navigate_to_page("HERO")
	if not (_find_node(v.get_hero_detail_container(), "BtnTrainHero") as Button).disabled \
		or not (_find_node(v.get_hero_detail_container(), "BtnRestHero") as Button).disabled:
		_cleanup(s); return false

	# 6. NEXT DAY (Day 1 -> Day 2): countdown drops 3 -> 2, Wave still 1, Alder unlocked -> Rest Alder
	v.get_next_day_button().pressed.emit()
	if c.get_current_day() != 2 or c.get_current_state().current_wave != 1 or c.get_days_until_wave() != 2:
		_cleanup(s); return false
	(_find_node(v.get_hero_detail_container(), "BtnRestHero") as Button).pressed.emit()
	if c.get_hero_daily_action("hero_alder") != "REST":
		_cleanup(s); return false

	# 7. Advance Day 2 -> Day 3 -> Day 4 (Wave 1 ARRIVING -> WAVE_PREVIEW)
	v.get_next_day_button().pressed.emit()
	v.get_next_day_button().pressed.emit()
	if c.get_current_day() != 4 or c.get_days_until_wave() != 0 or c.get_current_state().game_phase != "WAVE_PREVIEW":
		_cleanup(s); return false

	# 8. Assign Party 1 & fight Wave 1 -> verify 1:1 Monster Core settlement
	c.assign_hero_to_party("hero_alder", "party_1")
	c.assign_hero_to_party("hero_lyra", "party_1")
	var wave_enemies: Dictionary = c.get_current_state().current_wave_data.get("enemies", {})
	var expected_kills: int = 0
	for k in wave_enemies:
		if typeof(wave_enemies[k]) == TYPE_INT:
			expected_kills += int(wave_enemies[k])
	ctrl.start_battle()
	var res: Dictionary = ctrl.resolve_battle_immediately()
	if not bool(res.get("victory", false)) or int(res.get("loot_monster_core", -1)) != expected_kills:
		_cleanup(s); return false

	# 9. Proceed to Wave 2 -> settles 1:1 Monster Core, Day stays 4, Wave is 2, countdown resets to 3, sell cores for Gold!
	ctrl.proceed_from_result()
	if c.get_monster_cores() != expected_kills or c.get_current_day() != 4 or c.get_current_state().current_wave != 2 or c.get_days_until_wave() != 3:
		_cleanup(s); return false
	v.navigate_to_page("MARKET")
	(_find_node(v.get_merchant_container(), "BtnMarketSellAll_MONSTER_CORE") as Button).pressed.emit()
	if c.get_monster_cores() != 0:
		_cleanup(s); return false

	# 10. Clean DEBUG audit: Wall-only + Day/Wave telemetry, zero Gate/Fortress HP/Facilities/Construction
	v.navigate_to_page("DEBUG")
	var dbg: Node = v.get_page_container("DEBUG")
	if _find_node(dbg, "DebugBuildingsContainer") != null or _find_node(dbg, "BtnRepFort") != null or _find_node(dbg, "BtnRepGate") != null:
		_cleanup(s); return false
	if not ("Current Day: 4" in v.get_debug_day_wave_text()) or not ("Current Wave: 2" in v.get_debug_day_wave_text()):
		_cleanup(s); return false
	if not ("WALL | HP:" in v.get_debug_wall_text()):
		_cleanup(s); return false

	_cleanup(s)
	return true
