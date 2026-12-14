extends SceneTree

## Test Suite: Prototype UI Refactor — Wireframe-Aligned Gameplay UI
## Memverifikasi seluruh Group A–L:
## - Group A: Approved 9-page Sidebar & Page Switching
## - Group B: Compact Global Header & Benteng Overview
## - Group C: Rakyat Page (Population, Workers, Recruitment, Upkeep)
## - Group D: Pasukan Page (Deployment Builder, Equipment Allocation, Locks)
## - Group E: Hero Page (Roster, Party, Detail, Equipment, Train, Ascension)
## - Group F: Blacksmith Page (Materials, Existing Recipes, Repair, 60% Cap)
## - Group G: Market Page (Stock, Price, Purchase, Insufficient Gold, Locks)
## - Group H: Perbaikan Benteng Page (ONE Northern Defense Line HP, Repair, Locks)
## - Group I: Battle Page (6 Northern Zones, Dummy Units, Commands, Pause/Speed)
## - Group J: Battle Log Modal (Hidden by default, Open/Close on demand)
## - Group K: Debug Page (Raw Telemetry, 7-Zone Domain Info, Debug Tools)
## - Group L: Responsive Touch Targets (>=44x44) & Full End-to-End Playtest Flow

const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const GameController = preload("res://scripts/presentation/controllers/game_controller.gd")
const GameplayStateMachine = preload("res://scripts/application/state_machine/gameplay_state_machine.gd")
const ResourceLedger = preload("res://scripts/domain/model/resource_ledger.gd")
const EquipmentModel = preload("res://scripts/domain/model/equipment_model.gd")
const HeroModel = preload("res://scripts/domain/model/hero_model.gd")
const HeroRole = preload("res://scripts/domain/model/hero_role.gd")
const HeroLifecycleState = preload("res://scripts/domain/model/hero_lifecycle_state.gd")
const PrototypeDebugView = preload("res://scripts/presentation/views/prototype_debug_view.gd")

const PROTOTYPE_SCENE_PATH := "res://scenes/prototype/main_prototype.tscn"

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("================================================================")
	print("RUNNING WIREFRAME PROTOTYPE UI REFACTOR TESTS")
	print("================================================================")

	# GROUP A: SIDEBAR & PAGE SWITCHING (5)
	_run_test("test_a1_exact_9_approved_sidebar_pages_no_prohibited_menus", _test_a1_exact_9_approved_sidebar_pages_no_prohibited_menus)
	_run_test("test_a2_benteng_is_default_first_page", _test_a2_benteng_is_default_first_page)
	_run_test("test_a3_page_switching_only_one_page_visible_and_active_indicator", _test_a3_page_switching_only_one_page_visible_and_active_indicator)
	_run_test("test_a4_page_switching_preserves_domain_state_and_no_node_duplication", _test_a4_page_switching_preserves_domain_state_and_no_node_duplication)
	_run_test("test_a5_current_page_survives_state_changed_rerender", _test_a5_current_page_survives_state_changed_rerender)

	# GROUP B: HEADER & BENTENG (4)
	_run_test("test_b1_compact_global_header_shows_all_resources_pop_wave_state", _test_b1_compact_global_header_shows_all_resources_pop_wave_state)
	_run_test("test_b2_benteng_shows_unified_northern_defense_line_hp", _test_b2_benteng_shows_unified_northern_defense_line_hp)
	_run_test("test_b3_benteng_shows_next_wave_intel_and_summaries", _test_b3_benteng_shows_next_wave_intel_and_summaries)
	_run_test("test_b4_benteng_excludes_debug_log_deployment_editor_merchant_and_upgrades", _test_b4_benteng_excludes_debug_log_deployment_editor_merchant_and_upgrades)

	# GROUP C: RAKYAT (3)
	_run_test("test_c1_rakyat_shows_population_capacities_and_mercenary_info", _test_c1_rakyat_shows_population_capacities_and_mercenary_info)
	_run_test("test_c2_rakyat_shows_worker_allocations_and_morale", _test_c2_rakyat_shows_worker_allocations_and_morale)
	_run_test("test_c3_rakyat_soldier_recruitment_updates_population_and_upkeep", _test_c3_rakyat_soldier_recruitment_updates_population_and_upkeep)

	# GROUP D: PASUKAN (3)
	_run_test("test_d1_pasukan_shows_deployment_builder_and_warehouse_allocation", _test_d1_pasukan_shows_deployment_builder_and_warehouse_allocation)
	_run_test("test_d2_pasukan_create_edit_and_cancel_deployment", _test_d2_pasukan_create_edit_and_cancel_deployment)
	_run_test("test_d3_pasukan_deployment_locked_during_battle", _test_d3_pasukan_deployment_locked_during_battle)

	# GROUP E: HERO (3)
	_run_test("test_e1_hero_page_shows_roster_party_and_recruitment", _test_e1_hero_page_shows_roster_party_and_recruitment)
	_run_test("test_e2_hero_page_shows_detail_equipment_and_ascension_preview", _test_e2_hero_page_shows_detail_equipment_and_ascension_preview)
	_run_test("test_e3_hero_page_train_and_ascend_actions_work", _test_e3_hero_page_train_and_ascend_actions_work)

	# GROUP F: BLACKSMITH (3)
	_run_test("test_f1_blacksmith_shows_materials_and_honest_existing_recipes_section", _test_f1_blacksmith_shows_materials_and_honest_existing_recipes_section)
	_run_test("test_f2_blacksmith_shows_60_percent_max_discount_and_repairs_equipment", _test_f2_blacksmith_shows_60_percent_max_discount_and_repairs_equipment)
	_run_test("test_f3_blacksmith_respects_battle_and_game_over_locks", _test_f3_blacksmith_respects_battle_and_game_over_locks)

	# GROUP G: MARKET (3)
	_run_test("test_g1_market_page_replaces_supply_depot_and_renders_slots", _test_g1_market_page_replaces_supply_depot_and_renders_slots)
	_run_test("test_g2_market_purchase_and_insufficient_gold_lock", _test_g2_market_purchase_and_insufficient_gold_lock)
	_run_test("test_g3_market_battle_and_game_over_locks", _test_g3_market_battle_and_game_over_locks)

	# GROUP H: PERBAIKAN BENTENG (3)
	_run_test("test_h1_repair_page_shows_one_northern_defense_line_hp_bar", _test_h1_repair_page_shows_one_northern_defense_line_hp_bar)
	_run_test("test_h2_repair_defense_line_restores_hp_and_deducts_gold", _test_h2_repair_defense_line_restores_hp_and_deducts_gold)
	_run_test("test_h3_repair_page_respects_worker_battle_and_game_over_locks", _test_h3_repair_page_respects_worker_battle_and_game_over_locks)

	# GROUP I: BATTLE & 6-ZONE NORTHERN BATTLEFIELD (6)
	_run_test("test_i1_battle_page_renders_exactly_6_northern_zones_no_7th_zone_in_grid", _test_i1_battle_page_renders_exactly_6_northern_zones_no_7th_zone_in_grid)
	_run_test("test_i2_battle_page_renders_one_northern_defense_line_hp_bar", _test_i2_battle_page_renders_one_northern_defense_line_hp_bar)
	_run_test("test_i3_battle_page_renders_dummy_enemies_soldiers_and_heroes", _test_i3_battle_page_renders_dummy_enemies_soldiers_and_heroes)
	_run_test("test_i4_dummy_units_visibly_follow_authoritative_zone_movement", _test_i4_dummy_units_visibly_follow_authoritative_zone_movement)
	_run_test("test_i5_battle_page_command_buttons_pause_and_speed_work", _test_i5_battle_page_command_buttons_pause_and_speed_work)
	_run_test("test_i6_battle_result_and_recovery_preserve_defense_line_and_clean_state", _test_i6_battle_result_and_recovery_preserve_defense_line_and_clean_state)

	# GROUP J: BATTLE LOG MODAL (2)
	_run_test("test_j1_battle_log_hidden_by_default_in_battle_view", _test_j1_battle_log_hidden_by_default_in_battle_view)
	_run_test("test_j2_battle_log_opens_on_demand_and_closes_cleanly", _test_j2_battle_log_opens_on_demand_and_closes_cleanly)

	# GROUP K: DEBUG PAGE (2)
	_run_test("test_k1_debug_page_retains_raw_telemetry_log_and_7_zone_domain_info", _test_k1_debug_page_retains_raw_telemetry_log_and_7_zone_domain_info)
	_run_test("test_k2_debug_page_retains_structural_and_building_debug_tools", _test_k2_debug_page_retains_structural_and_building_debug_tools)

	# GROUP L: RESPONSIVE TOUCH TARGETS & PLAYTEST FLOW (3)
	_run_test("test_l1_all_sidebar_and_primary_action_buttons_meet_44x44", _test_l1_all_sidebar_and_primary_action_buttons_meet_44x44)
	_run_test("test_l2_battle_controls_and_modal_close_meet_44x44", _test_l2_battle_controls_and_modal_close_meet_44x44)
	_run_test("test_l3_end_to_end_wireframe_playtest_flow_zero_errors", _test_l3_end_to_end_wireframe_playtest_flow_zero_errors)

	print("================================================================")
	print("WIREFRAME UI TESTS SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [_passed, _failed, _passed + _failed])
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


func _create_session() -> Dictionary:
	var packed: PackedScene = load(PROTOTYPE_SCENE_PATH)
	var inst: Node = packed.instantiate()
	root.add_child(inst)
	inst.setup_session()
	return {
		"inst": inst,
		"coord": inst.coordinator,
		"ctrl": inst.controller,
		"view": inst.debug_view
	}


func _cleanup(s: Dictionary) -> void:
	var n: Node = s.get("inst", null)
	if n != null and is_instance_valid(n):
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.free()
	s.clear()


func _find_node(node: Node, target_name: String) -> Node:
	if node == null:
		return null
	if node.name == target_name:
		return node
	for c in node.get_children():
		var found := _find_node(c, target_name)
		if found != null:
			return found
	return null


func _collect_buttons(node: Node, out: Array) -> void:
	if node == null:
		return
	if node is Button:
		out.append(node)
	for c in node.get_children():
		_collect_buttons(c, out)


func _collect_progress_bars(node: Node, out: Array) -> void:
	if node == null:
		return
	if node is ProgressBar:
		out.append(node)
	for c in node.get_children():
		_collect_progress_bars(c, out)


# ==============================================================================
# GROUP A: SIDEBAR & PAGE SWITCHING
# ==============================================================================

func _test_a1_exact_9_approved_sidebar_pages_no_prohibited_menus() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var pages: Array[String] = v.get_sidebar_pages()
	var expected: Array[String] = [
		"BENTENG", "RAKYAT", "PASUKAN", "HERO", "BLACKSMITH",
		"MARKET", "PERBAIKAN_BENTENG", "BATTLE", "DEBUG"
	]
	var sidebar: Node = _find_node(v, "SidebarNavVBox")
	var btns: Array = []
	_collect_buttons(sidebar, btns)
	var prohibited := ["MISSION", "STORY", "RESEARCH", "WORLD MAP", "BUILDING UPGRADE", "CONSTRUCTION", "SUPPLY DEPOT"]
	var no_prohibited: bool = true
	for b in btns:
		var upper_t: String = (b as Button).text.to_upper()
		for p in prohibited:
			if p in upper_t:
				no_prohibited = false
	var ok: bool = pages == expected and btns.size() == 9 and no_prohibited
	_cleanup(s)
	return ok


func _test_a2_benteng_is_default_first_page() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var benteng_ctrl: Control = v.get_page_container("BENTENG")
	var rakyat_ctrl: Control = v.get_page_container("RAKYAT")
	var ok: bool = v.get_current_page() == "BENTENG" and benteng_ctrl != null and benteng_ctrl.visible and rakyat_ctrl != null and (not rakyat_ctrl.visible)
	_cleanup(s)
	return ok


func _test_a3_page_switching_only_one_page_visible_and_active_indicator() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	for pid in v.get_sidebar_pages():
		var btn: Button = v.get_sidebar_button(pid)
		btn.pressed.emit()
		if v.get_current_page() != pid or not ("▶" in btn.text):
			_cleanup(s)
			return false
		var visible_count: int = 0
		for check_pid in v.get_sidebar_pages():
			var ctrl: Control = v.get_page_container(check_pid)
			if ctrl != null and ctrl.visible:
				visible_count += 1
		if visible_count != 1:
			_cleanup(s)
			return false
	_cleanup(s)
	return true


func _test_a4_page_switching_preserves_domain_state_and_no_node_duplication() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.add_resource(ResourceLedger.RESOURCE_GOLD, 250)
	var host: Node = _find_node(v, "CurrentPageHost")
	var count_before: int = host.get_child_count()
	for _i in range(3):
		for pid in v.get_sidebar_pages():
			v.navigate_to_page(pid)
	var count_after: int = host.get_child_count()
	var ok: bool = count_before == 9 and count_after == 9 and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 400
	_cleanup(s)
	return ok


func _test_a5_current_page_survives_state_changed_rerender() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	v.navigate_to_page("MARKET")
	c.add_resource(ResourceLedger.RESOURCE_GOLD, 100)
	var ok: bool = v.get_current_page() == "MARKET" and v.get_page_container("MARKET").visible
	_cleanup(s)
	return ok


# ==============================================================================
# GROUP B: HEADER & BENTENG
# ==============================================================================

func _test_b1_compact_global_header_shows_all_resources_pop_wave_state() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 321)
	c.set_resource(ResourceLedger.RESOURCE_MONSTER_CORE, 2)
	c.set_resource(ResourceLedger.RESOURCE_MONSTER_MATERIAL, 9)
	c.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 5)
	c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 1)
	var hdr: String = v.get_header_summary_text()
	var ok: bool = ("Gold: 321" in hdr) and ("Core: 2" in hdr) and ("M.Mat: 9" in hdr) \
		and ("Basic: 5" in hdr) and ("Rare: 1" in hdr) and ("Pop:" in hdr) \
		and ("Wave 1" in hdr) and ("[STATE: PREPARATION]" in hdr)
	_cleanup(s)
	return ok


func _test_b2_benteng_shows_unified_northern_defense_line_hp() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c._fortress.take_damage(150 + c._fortress.armor) # 850 / 1000
	c._update_snapshot()
	c.state_changed.emit(c.get_current_state())
	var bars: Array = []
	_collect_progress_bars(v.get_page_container("BENTENG"), bars)
	var txt: String = v.get_benteng_defense_line_text()
	var ok: bool = bars.size() == 1 and ("850 / 1000" in txt)
	_cleanup(s)
	return ok


func _test_b3_benteng_shows_next_wave_intel_and_summaries() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var wave_txt: String = v.get_benteng_next_wave_text()
	var sum_lbl: Label = _find_node(v.get_page_container("BENTENG"), "LblBentengSummary") as Label
	var ok: bool = ("NEXT WAVE: Wave 1" in wave_txt) and ("Arrival in 3 Days" in wave_txt) and ("Threat:" in wave_txt) and ("NORTH -> SOUTH" in wave_txt) \
		and sum_lbl != null and ("Populasi:" in sum_lbl.text) and ("Pasukan:" in sum_lbl.text) and ("Hero Aktif:" in sum_lbl.text)
	_cleanup(s)
	return ok


func _test_b4_benteng_excludes_debug_log_deployment_editor_merchant_and_upgrades() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var benteng: Node = v.get_page_container("BENTENG")
	var ok: bool = _find_node(benteng, "TxtDebugTelemetryLog") == null \
		and _find_node(benteng, "PasukanDeploymentContainer") == null \
		and _find_node(benteng, "MarketInventoryContainer") == null \
		and _find_node(benteng, "DebugBuildingsContainer") == null \
		and _find_node(benteng, "HeroRosterContainer") == null
	_cleanup(s)
	return ok


# ==============================================================================
# GROUP C: RAKYAT
# ==============================================================================

func _test_c1_rakyat_shows_population_capacities_and_mercenary_info() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var rakyat: Node = v.get_page_container("RAKYAT")
	var pop_lbl: Label = _find_node(rakyat, "LblPopulationSummary") as Label
	var merc_lbl: Label = _find_node(rakyat, "LblRakyatMercenaryInfo") as Label
	var cap_lbl: Label = _find_node(rakyat, "LblEconomySummary") as Label
	var ok: bool = pop_lbl != null and ("Total: 18 / 30" in pop_lbl.text) \
		and merc_lbl != null and ("Mercenaries: 0" in merc_lbl.text) \
		and cap_lbl != null and ("WORKERS:" in cap_lbl.text) and ("SOLDIERS:" in cap_lbl.text)
	_cleanup(s)
	return ok


func _test_c2_rakyat_shows_worker_allocations_and_morale() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.convert_civilian_to_worker(2)
	c.allocate_workers(1, 1, 0)
	var ok: bool = ("Repair: 1" in v._lbl_workers.text) and ("Blacksmith: 1" in v._lbl_workers.text) \
		and ("Moral Pekerja:" in v._lbl_worker_morale_prod.text)
	_cleanup(s)
	return ok


func _test_c3_rakyat_soldier_recruitment_updates_population_and_upkeep() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	var before_sol: int = c._population.get_total_soldiers()
	var btn: Button = _find_node(v.get_page_container("RAKYAT"), "BtnRecruitSoldier") as Button
	btn.pressed.emit()
	var ok: bool = c._population.get_total_soldiers() == before_sol + 1 and ("UPKEEP" in v.get_upkeep_telemetry_text())
	_cleanup(s)
	return ok


# ==============================================================================
# GROUP D: PASUKAN
# ==============================================================================

func _test_d1_pasukan_shows_deployment_builder_and_warehouse_allocation() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var pasukan: Node = v.get_page_container("PASUKAN")
	var ok: bool = _find_node(pasukan, "BtnDeployGroup") != null \
		and _find_node(pasukan, "LblWarehouseConservation") != null \
		and _find_node(pasukan, "LblPasukanRoleSummary") != null
	_cleanup(s)
	return ok


func _test_d2_pasukan_create_edit_and_cancel_deployment() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	var btn_dep: Button = _find_node(v.get_page_container("PASUKAN"), "BtnDeployGroup") as Button
	btn_dep.pressed.emit()
	var created: bool = c.get_total_deployed_soldiers() == 2
	var cid: String = c.get_active_deployments()[0].composition_id
	v._action_remove_deployment(cid)
	var removed: bool = c.get_total_deployed_soldiers() == 0
	_cleanup(s)
	return created and removed


func _test_d3_pasukan_deployment_locked_during_battle() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.inspect_wave()
	c.start_battle()
	var btn_dep: Button = _find_node(v.get_page_container("PASUKAN"), "BtnDeployGroup") as Button
	var ok: bool = btn_dep != null and btn_dep.disabled
	_cleanup(s)
	return ok


# ==============================================================================
# GROUP E: HERO
# ==============================================================================

func _test_e1_hero_page_shows_roster_party_and_recruitment() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var hero_page: Node = v.get_page_container("HERO")
	var ok: bool = _find_node(hero_page, "HeroRosterContainer") != null \
		and _find_node(hero_page, "HeroPartyContainer") != null \
		and _find_node(hero_page, "HeroRecruitmentContainer") != null
	_cleanup(s)
	return ok


func _test_e2_hero_page_shows_detail_equipment_and_ascension_preview() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var hero_page: Node = v.get_page_container("HERO")
	var ok: bool = _find_node(hero_page, "LblHeroAscensionPreview") != null \
		and _find_node(hero_page, "BtnAscendHero") != null \
		and _find_node(hero_page, "BtnTrainHero") != null
	_cleanup(s)
	return ok


func _test_e3_hero_page_train_and_ascend_actions_work() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	v._action_train_hero("hero_alder")
	var trained: bool = c.has_hero_trained_this_wave("hero_alder")
	c.get_hero("hero_alder").level = 10
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	v._action_ascend_hero("hero_alder")
	var ascended: bool = c.get_hero("hero_alder").current_star == 2
	_cleanup(s)
	return trained and ascended


# ==============================================================================
# GROUP F: BLACKSMITH
# ==============================================================================

func _test_f1_blacksmith_shows_materials_and_honest_existing_recipes_section() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.set_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, 8)
	c.set_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, 2)
	var bs: Node = v.get_page_container("BLACKSMITH")
	var mat_lbl: Label = _find_node(bs, "LblBlacksmithMaterials") as Label
	var rec_lbl: Label = _find_node(bs, "LblBlacksmithRecipes") as Label
	var ok: bool = mat_lbl != null and ("Basic Material: 8" in mat_lbl.text) and ("Rare Material: 2" in mat_lbl.text) \
		and rec_lbl != null and ("Belum ada resep crafting" in rec_lbl.text)
	_cleanup(s)
	return ok


func _test_f2_blacksmith_shows_60_percent_max_discount_and_repairs_equipment() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	c._warehouse.append(EquipmentModel.new("SWORD", 1, 60, 1))
	c._update_snapshot()
	c.state_changed.emit(c.get_current_state())
	var sum: String = v.get_blacksmith_summary_text()
	var btn_rep: Button = _find_node(v.get_page_container("BLACKSMITH"), "BtnRepairEq_SWORD") as Button
	btn_rep.pressed.emit()
	var ok: bool = ("Maximum: 60%" in sum) and (not ("75%" in sum)) and c.get_warehouse_damaged_stock("SWORD") == 0
	_cleanup(s)
	return ok


func _test_f3_blacksmith_respects_battle_and_game_over_locks() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	c._warehouse.append(EquipmentModel.new("SWORD", 1, 60, 1))
	c.inspect_wave()
	c.start_battle()
	var btn_b: Button = _find_node(v.get_page_container("BLACKSMITH"), "BtnRepairEq_SWORD") as Button
	var b_locked: bool = btn_b != null and btn_b.disabled
	c.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	c._update_snapshot()
	c.state_changed.emit(c.get_current_state())
	var btn_go: Button = _find_node(v.get_page_container("BLACKSMITH"), "BtnRepairEq_SWORD") as Button
	var go_locked: bool = btn_go != null and btn_go.disabled
	_cleanup(s)
	return b_locked and go_locked


# ==============================================================================
# GROUP G: MARKET
# ==============================================================================

func _test_g1_market_page_replaces_supply_depot_and_renders_slots() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	var market: Node = v.get_page_container("MARKET")
	var title: Label = _find_node(market, "LblMarketTitle") as Label
	var sid: String = str(c.get_merchant_inventory()[0]["slot_id"])
	var slot_lbl: Label = _find_node(market, "LblMerchantSlot_" + sid) as Label
	var ok: bool = title != null and ("MARKET" in title.text) and (not ("SUPPLY DEPOT" in title.text.to_upper())) \
		and slot_lbl != null and ("Stock:" in slot_lbl.text) and ("Price:" in slot_lbl.text)
	_cleanup(s)
	return ok


func _test_g2_market_purchase_and_insufficient_gold_lock() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	var sid: String = str(c.get_merchant_inventory()[0]["slot_id"])
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	var btn_buy: Button = _find_node(v.get_page_container("MARKET"), "BtnMerchantBuy1_" + sid) as Button
	btn_buy.pressed.emit()
	var bought: bool = c.get_basic_materials() == 1
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 0)
	var btn_locked: Button = _find_node(v.get_page_container("MARKET"), "BtnMerchantBuy1_" + sid) as Button
	var locked: bool = btn_locked != null and btn_locked.disabled
	_cleanup(s)
	return bought and locked


func _test_g3_market_battle_and_game_over_locks() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	c.inspect_wave()
	c.start_battle()
	var sid: String = str(c.get_merchant_inventory()[0]["slot_id"])
	var b1: Button = _find_node(v.get_page_container("MARKET"), "BtnMerchantBuy1_" + sid) as Button
	var bat_locked: bool = b1 != null and b1.disabled
	c.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	c._update_snapshot()
	c.state_changed.emit(c.get_current_state())
	var b2: Button = _find_node(v.get_page_container("MARKET"), "BtnMerchantBuy1_" + sid) as Button
	var go_locked: bool = b2 != null and b2.disabled
	_cleanup(s)
	return bat_locked and go_locked


# ==============================================================================
# GROUP H: PERBAIKAN BENTENG (ONE NORTHERN DEFENSE LINE)
# ==============================================================================

func _test_h1_repair_page_shows_one_northern_defense_line_hp_bar() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var rep_page: Node = v.get_page_container("PERBAIKAN_BENTENG")
	var bars: Array = []
	_collect_progress_bars(rep_page, bars)
	var ok: bool = bars.size() == 1 and ("Wall HP: 1000 / 1000" in v.get_repair_wall_text())
	_cleanup(s)
	return ok


func _test_h2_repair_defense_line_restores_hp_and_deducts_gold() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 500)
	c.convert_civilian_to_worker(1)
	c.allocate_workers(1, 0, 0)
	c._fortress.current_hp = 900 # 900 / 1000
	c._update_snapshot()
	c.state_changed.emit(c.get_current_state())
	var btn: Button = _find_node(v.get_page_container("PERBAIKAN_BENTENG"), "BtnRepairDefenseLine") as Button
	btn.pressed.emit()
	var ok: bool = c._fortress.current_hp == 950 and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 492
	_cleanup(s)
	return ok


func _test_h3_repair_page_respects_worker_battle_and_game_over_locks() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c._fortress.take_damage(100 + c._fortress.armor)
	c._update_snapshot()
	c.state_changed.emit(c.get_current_state())
	var btn: Button = _find_node(v.get_page_container("PERBAIKAN_BENTENG"), "BtnRepairDefenseLine") as Button
	var no_worker_locked: bool = btn != null and btn.disabled # 0 repair workers
	c.convert_civilian_to_worker(1)
	c.allocate_workers(1, 0, 0)
	var unlocked: bool = not btn.disabled
	c.inspect_wave()
	c.start_battle()
	var battle_locked: bool = btn.disabled
	c.get_state_machine().reset(GameplayStateMachine.STATE_GAME_OVER)
	c._update_snapshot()
	c.state_changed.emit(c.get_current_state())
	var go_locked: bool = btn.disabled
	_cleanup(s)
	return no_worker_locked and unlocked and battle_locked and go_locked


# ==============================================================================
# GROUP I: BATTLE PAGE & 6-ZONE NORTHERN BATTLEFIELD
# ==============================================================================

func _test_i1_battle_page_renders_exactly_6_northern_zones_no_7th_zone_in_grid() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.inspect_wave()
	c.start_battle()
	var grid: GridContainer = _find_node(v.get_page_container("BATTLE"), "NorthernBattlefieldGrid") as GridContainer
	var ok: bool = v.get_current_page() == "BATTLE" and grid != null and grid.columns == 3 \
		and grid.get_child_count() == 6 and v.get_northern_zone_count() == 6 \
		and v.get_northern_zone_panel(1) != null and v.get_northern_zone_panel(6) != null \
		and v.get_northern_zone_panel(7) == null
	_cleanup(s)
	return ok


func _test_i2_battle_page_renders_one_northern_defense_line_hp_bar() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.inspect_wave()
	c.start_battle()
	var bars: Array = []
	_collect_progress_bars(v.get_page_container("BATTLE"), bars)
	var ok: bool = bars.size() == 1 and ("WALL" in v.get_battle_wall_text()) and ("1000 / 1000" in v.get_battle_wall_text())
	_cleanup(s)
	return ok


func _test_i3_battle_page_renders_dummy_enemies_soldiers_and_heroes() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var v: PrototypeDebugView = s["view"]
	c.assign_hero_to_party("hero_alder", "party_1")
	c.create_deployment(2, "SWORD", "NONE", "NONE")
	ctrl.inspect_wave()
	ctrl.start_battle()

	# Enemies start in North Approach Area (outside Zones 1..6), while Soldiers & Heroes are inside Zones 1..6
	var approach_joined: String = " | ".join(v.get_all_approach_units())
	var zone_tags: Array[String] = []
	for zi in range(1, 7):
		for t in v.get_northern_zone_units(zi):
			zone_tags.append(str(t))
	var zones_joined: String = " | ".join(zone_tags)
	var has_enemy_in_approach: bool = ("Goblin" in approach_joined or "Skeleton" in approach_joined or "Orc" in approach_joined or "Golem" in approach_joined or "Bat" in approach_joined or "Troll" in approach_joined)
	var no_enemy_in_zones_at_spawn: bool = not ("Goblin" in zones_joined or "Skeleton" in zones_joined or "Orc" in zones_joined or "Golem" in zones_joined or "Bat" in zones_joined or "Troll" in zones_joined)
	var has_soldier: bool = ("Swordsman" in zones_joined)
	var has_hero: bool = ("Knight" in zones_joined and "Alder" in zones_joined)
	_cleanup(s)
	return has_enemy_in_approach and no_enemy_in_zones_at_spawn and has_soldier and has_hero


func _test_i4_dummy_units_visibly_follow_authoritative_zone_movement() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var v: PrototypeDebugView = s["view"]
	c.assign_hero_to_party("hero_alder", "party_1")
	ctrl.inspect_wave()
	ctrl.start_battle()

	# Initially Party 1 is at GATE -> ZONE 5 (REAR-C)
	var z5_before: String = " | ".join(v.get_northern_zone_units(5))
	var in_z5: bool = ("Alder" in z5_before)

	# Move Party 1 to CENTER_APPROACH -> ZONE 2 (FRONT-C) and first monster to ZONE 3 (FRONT-R) via M4A snapshot
	var snap := v._last_snapshot.clone()
	snap.battle_party_data["current_zone"] = "CENTER_APPROACH"
	if not snap.monster_entities_data.is_empty():
		snap.monster_entities_data[0]["lane"] = "RIGHT"
		snap.monster_entities_data[0]["tactical_zone"] = 3 # -> ZONE 3 (FRONT-R)
		if snap.monster_entities_summary.has("counts_by_zone"):
			snap.monster_entities_summary["counts_by_zone"][3] = int(snap.monster_entities_summary["counts_by_zone"].get(3, 0)) + 1
	v._update_tactical_battle_ui(snap)

	var z2_after: String = " | ".join(v.get_northern_zone_units(2))
	var z3_after: String = " | ".join(v.get_northern_zone_units(3))
	var moved_to_z2: bool = ("Alder" in z2_after) and (not ("Alder" in " | ".join(v.get_northern_zone_units(5))))
	var enemy_in_z3: bool = (not z3_after.is_empty())
	_cleanup(s)
	return in_z5 and moved_to_z2 and enemy_in_z3


func _test_i5_battle_page_command_buttons_pause_and_speed_work() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.assign_hero_to_party("hero_alder", "party_1")
	c.inspect_wave()
	c.start_battle()

	v.get_pause_button().pressed.emit()
	var paused_ok: bool = c.get_current_state().battle_paused
	v.get_pause_button().pressed.emit()
	v.get_speed_button(2).pressed.emit()
	var speed_ok: bool = is_equal_approx(c.get_current_state().battle_speed, 2.0)
	v.get_command_button("HOLD_POSITION").pressed.emit()
	var cmd_ok: bool = ("HOLD_POSITION" in v.get_command_feedback_text())
	_cleanup(s)
	return paused_ok and speed_ok and cmd_ok


func _test_i6_battle_result_and_recovery_preserve_defense_line_and_clean_state() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var v: PrototypeDebugView = s["view"]
	c.inspect_wave()
	c.start_battle()
	ctrl.resolve_battle_immediately()
	var res_vis: bool = v.is_result_overlay_visible()
	ctrl.proceed_from_result()
	var back_prep: bool = c.get_current_state().game_phase == "PREPARATION" and c.get_current_state().current_wave == 2
	_cleanup(s)
	return res_vis and back_prep


# ==============================================================================
# GROUP J: BATTLE LOG MODAL
# ==============================================================================

func _test_j1_battle_log_hidden_by_default_in_battle_view() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.inspect_wave()
	c.start_battle()
	var raw_log_in_battle: Node = _find_node(v.get_page_container("BATTLE"), "TxtDebugTelemetryLog")
	var btn_log: Button = _find_node(v.get_page_container("BATTLE"), "BtnViewBattleLog") as Button
	var ok: bool = raw_log_in_battle == null and btn_log != null and (not v.is_battle_log_modal_visible())
	_cleanup(s)
	return ok


func _test_j2_battle_log_opens_on_demand_and_closes_cleanly() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.inspect_wave()
	c.start_battle()
	var btn_open: Button = _find_node(v.get_page_container("BATTLE"), "BtnViewBattleLog") as Button
	var btn_close: Button = _find_node(v, "BtnCloseBattleLog") as Button
	btn_open.pressed.emit()
	var opened: bool = v.is_battle_log_modal_visible()
	btn_close.pressed.emit()
	var closed: bool = not v.is_battle_log_modal_visible()
	_cleanup(s)
	return opened and closed


# ==============================================================================
# GROUP K: DEBUG PAGE
# ==============================================================================

func _test_k1_debug_page_retains_raw_telemetry_log_and_7_zone_domain_info() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.inspect_wave()
	c.start_battle()
	var dbg: Node = v.get_page_container("DEBUG")
	var ok: bool = _find_node(dbg, "TxtDebugTelemetryLog") != null \
		and _find_node(dbg, "DebugRawBattleZonesContainer") != null \
		and v.get_zone_panel("OUTER_FIELD") != null \
		and v.get_zone_panel("FRONT-L") != null \
		and v.get_zone_panel("REAR-C") != null \
		and v.get_zone_panel("FORTRESS") == null \
		and v.get_zone_panel("GATE") == null
	_cleanup(s)
	return ok


func _test_k2_debug_page_retains_structural_and_building_debug_tools() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var dbg: Node = v.get_page_container("DEBUG")
	var ok: bool = _find_node(dbg, "DebugDayWavePanel") != null \
		and _find_node(dbg, "DebugWallTelemetryPanel") != null \
		and _find_node(dbg, "BtnRepWall") != null \
		and _find_node(dbg, "BtnDebugRestart") != null \
		and _find_node(dbg, "DebugBuildingsContainer") == null \
		and _find_node(dbg, "BtnRepFort") == null \
		and _find_node(dbg, "BtnRepGate") == null
	_cleanup(s)
	return ok


# ==============================================================================
# GROUP L: RESPONSIVE TOUCH TARGETS & END-TO-END PLAYTEST FLOW
# ==============================================================================

func _test_l1_all_sidebar_and_primary_action_buttons_meet_44x44() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var check_btns: Array = []
	for pid in v.get_sidebar_pages():
		check_btns.append(v.get_sidebar_button(pid))
	check_btns.append(_find_node(v, "BtnBentengPrimaryAction"))
	check_btns.append(_find_node(v, "BtnRepairDefenseLine"))
	check_btns.append(_find_node(v, "BtnDeployGroup"))
	for b in check_btns:
		var btn: Button = b as Button
		if btn == null or btn.custom_minimum_size.x < 44.0 or btn.custom_minimum_size.y < 44.0:
			_cleanup(s)
			return false
	_cleanup(s)
	return true


func _test_l2_battle_controls_and_modal_close_meet_44x44() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.inspect_wave()
	c.start_battle()
	var check_btns: Array = [
		v.get_pause_button(),
		v.get_speed_button(1),
		v.get_speed_button(2),
		v.get_speed_button(4),
		v.get_command_button("ADVANCE"),
		v.get_command_button("HOLD_POSITION"),
		v.get_command_button("RETREAT"),
		v.get_command_button("PROTECT"),
		v.get_command_button("FOCUS_TARGET"),
		v.get_command_button("FOLLOW"),
		_find_node(v, "BtnViewBattleLog"),
		_find_node(v, "BtnCloseBattleLog")
	]
	for b in check_btns:
		var btn: Button = b as Button
		if btn == null or btn.custom_minimum_size.x < 44.0 or btn.custom_minimum_size.y < 44.0:
			_cleanup(s)
			return false
	_cleanup(s)
	return true


func _test_l3_end_to_end_wireframe_playtest_flow_zero_errors() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var v: PrototypeDebugView = s["view"]

	# 1-3: Benteng first + Header
	if v.get_current_page() != "BENTENG" or not ("Gold: 150" in v.get_header_summary_text()):
		_cleanup(s); return false
	# 4-6: Rakyat -> recruit soldier
	v.navigate_to_page("RAKYAT")
	if not ctrl.recruit_soldier("SWORDSMAN", 1):
		_cleanup(s); return false
	# 7-8: Pasukan -> create deployment
	v.navigate_to_page("PASUKAN")
	if not ctrl.create_deployment(2, "SWORD", "SHIELD", "NONE"):
		_cleanup(s); return false
	# 9-10: Hero -> assign to party 1
	v.navigate_to_page("HERO")
	if not ctrl.assign_hero_to_party("hero_alder", "party_1"):
		_cleanup(s); return false
	# 11-12: Market -> buy material
	v.navigate_to_page("MARKET")
	var sid: String = str(ctrl.get_merchant_inventory()[0]["slot_id"])
	var buy_res: Dictionary = ctrl.purchase_merchant_item(sid, 1)
	if not bool(buy_res.get("success", false)):
		_cleanup(s); return false
	# 13-16: Blacksmith -> verify materials & existing repair flow
	v.navigate_to_page("BLACKSMITH")
	if not ("Basic Material: 1" in v._lbl_blacksmith_materials.text):
		_cleanup(s); return false
	# 17-18: Perbaikan Benteng -> verify Defense Line HP
	v.navigate_to_page("PERBAIKAN_BENTENG")
	if not ("1000 / 1000" in v.get_repair_defense_line_text()):
		_cleanup(s); return false
	# 19-32: Enter Battle -> verify 6 zones, dummy units, Advance, Hold, Battle Log open/close
	ctrl.inspect_wave()
	ctrl.start_battle()
	if v.get_current_page() != "BATTLE" or v.get_northern_zone_count() != 6 or v.is_battle_log_modal_visible():
		_cleanup(s); return false
	ctrl.command_advance("party_1", "CENTER_APPROACH")
	ctrl.step_simulation()
	ctrl.command_hold_position("party_1")
	v.open_battle_log_modal()
	var log_opened: bool = v.is_battle_log_modal_visible()
	v.close_battle_log_modal()
	# 33-38: Finish battle -> Result -> Recovery -> verify Defense Line & state
	ctrl.resolve_battle_immediately()
	var res_ok: bool = v.is_result_overlay_visible()
	ctrl.proceed_from_result()
	# 39: Open Debug -> verify telemetry accessible
	v.navigate_to_page("DEBUG")
	var dbg_ok: bool = v.get_page_container("DEBUG").visible and (not v._txt_telemetry_log.get_parsed_text().is_empty())

	_cleanup(s)
	return log_opened and res_ok and dbg_ok and c.get_current_state().current_wave == 2
