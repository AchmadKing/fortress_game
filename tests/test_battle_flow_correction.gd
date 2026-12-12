extends SceneTree

## Test Suite: Prototype UI Refactor + Battle Flow Correction
## Memverifikasi seluruh revisi gameplay & UI sebelum Phase 8:
## - Group A: Wall Normalization (Single Unified Wall HP, No Separate Gate/Fortress/Defense Line)
## - Group B: Population One-Way Flow (Civilian -> Worker / Soldier, No Demote Back)
## - Group C: Enemy Spawn Outside 6 Zones, Persistent Lanes & Randomized Conservation Distribution
## - Group D: Enemy Priority (Player Unit -> Wall; Advance when Empty; Engage when Present; Resume when Left)
## - Group E: Pre-Battle 6-Zone Deployment & In-Battle Party/Soldier Movement
## - Group F: Battle Completion (All Enemies Dead -> Victory, No Infinite Loop, Single Settlement, Wall HP 0 -> Game Over)
## - Group G: 3-Layer Battle UI & Full 31-Step Manual Playtest Verification

const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const GameController = preload("res://scripts/presentation/controllers/game_controller.gd")
const CombatEngine = preload("res://scripts/simulation/combat_engine.gd")
const WaveGenerator = preload("res://scripts/simulation/wave_generator.gd")
const EnemyArchetype = preload("res://scripts/domain/model/enemy_archetype.gd")
const EnemyGroup = preload("res://scripts/domain/model/enemy_group.gd")
const BattlefieldZone = preload("res://scripts/domain/model/battlefield_zone.gd")
const DeploymentComposition = preload("res://scripts/domain/model/deployment_composition.gd")
const ResourceLedger = preload("res://scripts/domain/model/resource_ledger.gd")
const PrototypeDebugView = preload("res://scripts/presentation/views/prototype_debug_view.gd")

const PROTOTYPE_SCENE_PATH := "res://scenes/prototype/main_prototype.tscn"

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("================================================================")
	print("RUNNING BATTLE FLOW CORRECTION & WALL/LANE/DEPLOYMENT TESTS")
	print("================================================================")

	# GROUP A: WALL NORMALIZATION
	_run_test("test_a1_gameplay_pages_show_only_wall_hp_single_bar", _test_a1_gameplay_pages_show_only_wall_hp_single_bar)
	_run_test("test_a2_wall_repair_restores_wall_hp_and_spends_gold", _test_a2_wall_repair_restores_wall_hp_and_spends_gold)
	_run_test("test_a3_unopposed_enemies_damage_wall_hp_to_game_over", _test_a3_unopposed_enemies_damage_wall_hp_to_game_over)

	# GROUP B: POPULATION ONE-WAY FLOW
	_run_test("test_b1_civilian_to_worker_one_way_transition", _test_b1_civilian_to_worker_one_way_transition)
	_run_test("test_b2_civilian_to_soldier_one_way_transition", _test_b2_civilian_to_soldier_one_way_transition)
	_run_test("test_b3_rakyat_ui_has_no_demote_worker_or_soldier_to_civilian_button", _test_b3_rakyat_ui_has_no_demote_worker_or_soldier_to_civilian_button)
	_run_test("test_b4_insufficient_civilian_rejected_for_worker_and_soldier", _test_b4_insufficient_civilian_rejected_for_worker_and_soldier)

	# GROUP C: ENEMY SPAWN, PERSISTENT LANES & RANDOMIZED CONSERVATION DISTRIBUTION
	_run_test("test_c1_enemies_spawn_in_north_approach_outside_6_zones", _test_c1_enemies_spawn_in_north_approach_outside_6_zones)
	_run_test("test_c2_all_enemies_have_valid_lane_left_center_right", _test_c2_all_enemies_have_valid_lane_left_center_right)
	_run_test("test_c3_distribution_total_always_equals_total_enemy", _test_c3_distribution_total_always_equals_total_enemy)
	_run_test("test_c4_distribution_varies_across_seeds_and_deterministic_for_same_seed", _test_c4_distribution_varies_across_seeds_and_deterministic_for_same_seed)
	_run_test("test_c5_enemies_persist_on_assigned_lane_no_cross_lane_teleport", _test_c5_enemies_persist_on_assigned_lane_no_cross_lane_teleport)

	# GROUP D: ENEMY PRIORITY (PLAYER UNIT -> WALL)
	_run_test("test_d1_no_player_unit_enemy_advances_continuously_to_wall", _test_d1_no_player_unit_enemy_advances_continuously_to_wall)
	_run_test("test_d2_player_unit_present_enemy_engages_and_stops_advancing", _test_d2_player_unit_present_enemy_engages_and_stops_advancing)
	_run_test("test_d3_player_unit_leaves_zone_enemy_resumes_advancing_to_wall", _test_d3_player_unit_leaves_zone_enemy_resumes_advancing_to_wall)

	# GROUP E: PRE-BATTLE 6-ZONE DEPLOYMENT & IN-BATTLE MOVEMENT
	_run_test("test_e1_battle_page_shows_party_and_soldier_group_6_zone_deployment", _test_e1_battle_page_shows_party_and_soldier_group_6_zone_deployment)
	_run_test("test_e2_prebattle_deploy_party_and_soldiers_to_all_6_zones", _test_e2_prebattle_deploy_party_and_soldiers_to_all_6_zones)
	_run_test("test_e3_inbattle_move_party_between_zones_updates_state_and_ui", _test_e3_inbattle_move_party_between_zones_updates_state_and_ui)
	_run_test("test_e4_inbattle_move_soldier_group_between_zones_updates_state_and_ui", _test_e4_inbattle_move_soldier_group_between_zones_updates_state_and_ui)
	_run_test("test_e5_inbattle_move_dynamically_intercepts_enemy_lane", _test_e5_inbattle_move_dynamically_intercepts_enemy_lane)

	# GROUP F: BATTLE COMPLETION & NO INFINITE LOOP
	_run_test("test_f1_all_enemies_dead_triggers_victory_and_result_phase", _test_f1_all_enemies_dead_triggers_victory_and_result_phase)
	_run_test("test_f2_combat_killing_all_enemies_finishes_with_no_infinite_loop", _test_f2_combat_killing_all_enemies_finishes_with_no_infinite_loop)
	_run_test("test_f3_victory_settlement_and_recovery_execute_exactly_once", _test_f3_victory_settlement_and_recovery_execute_exactly_once)
	_run_test("test_f4_same_tick_wall_zero_and_all_enemies_dead_resolves_game_over", _test_f4_same_tick_wall_zero_and_all_enemies_dead_resolves_game_over)

	# GROUP G: 3-LAYER BATTLE UI & FULL 31-STEP PLAYTEST CHECKLIST
	_run_test("test_g1_battle_ui_renders_3_layers_approach_6zones_and_wall", _test_g1_battle_ui_renders_3_layers_approach_6zones_and_wall)
	_run_test("test_g2_full_31_step_playtest_checklist_passes_end_to_end", _test_g2_full_31_step_playtest_checklist_passes_end_to_end)

	print("================================================================")
	print("BATTLE FLOW CORRECTION SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [_passed, _failed, _passed + _failed])
	print("================================================================")
	quit(0 if _failed == 0 else 1)


func _run_test(test_name: String, fn: Callable) -> void:
	var ok: bool = bool(fn.call())
	if ok:
		_passed += 1
		print("[PASS] %s" % test_name)
	else:
		_failed += 1
		printerr("[FAIL] %s" % test_name)


func _create_session(seed_val: int = 12345) -> Dictionary:
	var packed: PackedScene = load(PROTOTYPE_SCENE_PATH)
	var inst: Node = packed.instantiate()
	root.add_child(inst)
	inst.setup_session()
	if seed_val != 12345:
		inst.coordinator.start_new_session("battle_flow_test", seed_val)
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
		var f := _find_node(c, target_name)
		if f != null:
			return f
	return null


func _collect_buttons(node: Node, out: Array) -> void:
	if node == null:
		return
	if node is Button:
		out.append(node)
	for c in node.get_children():
		_collect_buttons(c, out)


func _collect_labels(node: Node, out: Array) -> void:
	if node == null:
		return
	if node is Label:
		out.append(node)
	for c in node.get_children():
		_collect_labels(c, out)


func _collect_progress_bars(node: Node, out: Array) -> void:
	if node == null:
		return
	if node is ProgressBar:
		out.append(node)
	for c in node.get_children():
		_collect_progress_bars(c, out)


# ==============================================================================
# GROUP A: WALL NORMALIZATION
# ==============================================================================

func _test_a1_gameplay_pages_show_only_wall_hp_single_bar() -> bool:
	var s := _create_session()
	var ctrl: GameController = s["ctrl"]
	var v: PrototypeDebugView = s["view"]

	var b_bars: Array = []
	_collect_progress_bars(v.get_page_container("BENTENG"), b_bars)
	var r_bars: Array = []
	_collect_progress_bars(v.get_page_container("PERBAIKAN_BENTENG"), r_bars)

	ctrl.inspect_wave()
	ctrl.start_battle()
	var bat_bars: Array = []
	_collect_progress_bars(v.get_page_container("BATTLE"), bat_bars)

	var all_lbls: Array = []
	_collect_labels(v.get_page_container("BENTENG"), all_lbls)
	_collect_labels(v.get_page_container("PERBAIKAN_BENTENG"), all_lbls)
	_collect_labels(v.get_page_container("BATTLE"), all_lbls)
	var no_forbidden_terms: bool = true
	for l in all_lbls:
		var t: String = (l as Label).text.to_upper()
		if "GATE HP" in t or "FORTRESS HP" in t or "DEFENSE LINE" in t:
			no_forbidden_terms = false
			break

	var ok: bool = b_bars.size() == 1 and r_bars.size() == 1 and bat_bars.size() == 1 \
		and ("Wall HP:" in v.get_benteng_wall_text()) \
		and ("Wall HP:" in v.get_repair_wall_text()) \
		and ("WALL · HP:" in v.get_battle_wall_text()) \
		and no_forbidden_terms
	_cleanup(s)
	return ok


func _test_a2_wall_repair_restores_wall_hp_and_spends_gold() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 200)
	c.convert_civilian_to_worker(1)
	c.allocate_workers(1, 0, 0)
	c._fortress.current_hp = 850
	var ok_rep: bool = ctrl.repair_wall(50)
	var ok: bool = ok_rep and c._fortress.current_hp == 900 and c.get_resource(ResourceLedger.RESOURCE_GOLD) == 192
	_cleanup(s)
	return ok


func _test_a3_unopposed_enemies_damage_wall_hp_to_game_over() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	c._fortress.current_hp = 25
	ctrl.inspect_wave()
	ctrl.start_battle(true)

	# 0 defenders deployed -> enemies approach, traverse zones, and destroy Wall HP -> GAME OVER
	var safety: int = 0
	while c.get_current_state().game_phase == "BATTLE" and safety < 60:
		c.step_simulation()
		safety += 1

	var snap = c.get_current_state()
	var ok: bool = snap.game_phase == "GAME_OVER" and snap.fortress_hp == 0 and c.is_battle_finished() and (not c.is_battle_victory())
	_cleanup(s)
	return ok


# ==============================================================================
# GROUP B: POPULATION ONE-WAY FLOW
# ==============================================================================

func _test_b1_civilian_to_worker_one_way_transition() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	var civ_before: int = c._population.civilians
	var wrk_before: int = c._population.workers
	var btn: Button = _find_node(v.get_page_container("RAKYAT"), "BtnCivToWorker") as Button
	btn.pressed.emit()
	btn.pressed.emit()
	var ok: bool = c._population.civilians == civ_before - 2 and c._population.workers == wrk_before + 2
	_cleanup(s)
	return ok


func _test_b2_civilian_to_soldier_one_way_transition() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	var civ_before: int = c._population.civilians
	var sol_before: int = c._population.get_total_soldiers()
	var btn: Button = _find_node(v.get_page_container("RAKYAT"), "BtnRecruitSoldier") as Button
	btn.pressed.emit()
	btn.pressed.emit()
	btn.pressed.emit()
	var ok: bool = c._population.civilians == civ_before - 3 and c._population.get_total_soldiers() == sol_before + 3
	_cleanup(s)
	return ok


func _test_b3_rakyat_ui_has_no_demote_worker_or_soldier_to_civilian_button() -> bool:
	var s := _create_session()
	var v: PrototypeDebugView = s["view"]
	var rakyat: Node = v.get_page_container("RAKYAT")
	var has_old_btn: bool = _find_node(rakyat, "BtnWorkerToCiv") != null
	var btns: Array = []
	_collect_buttons(rakyat, btns)
	var has_demote_label: bool = false
	for b in btns:
		var t: String = (b as Button).text.to_upper()
		if "PEKERJA→SIPIL" in t or "PEKERJA -> SIPIL" in t or "DEMOTE" in t or "SOLDIER->CIVILIAN" in t or "-1 PEKERJA" in t:
			has_demote_label = true
			break
	# Also verify no soldier_to_civilian method exists on PopulationModel / Coordinator
	var no_sol_demote_method: bool = (not s["coord"].has_method("convert_soldier_to_civilian")) and (not s["coord"]._population.has_method("soldier_to_civilian"))
	var ok: bool = (not has_old_btn) and (not has_demote_label) and no_sol_demote_method
	_cleanup(s)
	return ok


func _test_b4_insufficient_civilian_rejected_for_worker_and_soldier() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	c._population.civilians = 0
	var w_ok: bool = c.convert_civilian_to_worker(1)
	var s_ok: bool = c.recruit_soldier("SWORDSMAN", 1)
	var ok: bool = (not w_ok) and (not s_ok) and c._population.civilians == 0
	_cleanup(s)
	return ok


# ==============================================================================
# GROUP C: ENEMY SPAWN, PERSISTENT LANES & RANDOMIZED CONSERVATION DISTRIBUTION
# ==============================================================================

func _test_c1_enemies_spawn_in_north_approach_outside_6_zones() -> bool:
	var s := _create_session(777)
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var v: PrototypeDebugView = s["view"]
	ctrl.inspect_wave()
	ctrl.start_battle(true)

	var groups: Array = c.get_battle_enemy_groups()
	if groups.is_empty():
		_cleanup(s)
		return false

	for g in groups:
		var eg: EnemyGroup = g as EnemyGroup
		if eg.current_zone != BattlefieldZone.ZONE_OUTER_FIELD or eg.tactical_zone != 0 or eg.approach_distance <= 0:
			_cleanup(s)
			return false

	# UI check: enemies rendered in EnemyApproachArea, NONE inside Zones 1..6
	var app_units: Array = v.get_all_approach_units()
	var zone_has_enemy: bool = false
	for zi in range(1, 7):
		for tag in v.get_northern_zone_units(zi):
			var st: String = str(tag)
			if "Goblin" in st or "Orc" in st or "Troll" in st or "Siege" in st or "Flyer" in st:
				zone_has_enemy = true
				break
	var ok: bool = (not app_units.is_empty()) and (not zone_has_enemy)
	_cleanup(s)
	return ok


func _test_c2_all_enemies_have_valid_lane_left_center_right() -> bool:
	var wg := WaveGenerator.new()
	for w in [1, 3, 7, 10, 15]:
		var wd: Dictionary = wg.generate_wave(w, 900 + w)
		var groups: Array = EnemyArchetype.map_wave_to_enemy_groups(wd, 1000 + w)
		for g in groups:
			var eg: EnemyGroup = g as EnemyGroup
			if not (eg.lane in [EnemyGroup.LANE_LEFT, EnemyGroup.LANE_CENTER, EnemyGroup.LANE_RIGHT]):
				return false
	return true


func _test_c3_distribution_total_always_equals_total_enemy() -> bool:
	var wg := WaveGenerator.new()
	for w in range(1, 16):
		var wd: Dictionary = wg.generate_wave(w, 4200 + w)
		var expected_total: int = 0
		var e_dict: Dictionary = wd.get("enemies", {})
		for k in e_dict:
			expected_total += maxi(0, int(e_dict[k]))

		var groups: Array = EnemyArchetype.map_wave_to_enemy_groups(wd, 8888 + w * 13)
		var lane_totals := {"LEFT": 0, "CENTER": 0, "RIGHT": 0}
		for g in groups:
			var eg: EnemyGroup = g as EnemyGroup
			lane_totals[eg.lane] = int(lane_totals[eg.lane]) + eg.quantity
		var actual_total: int = int(lane_totals["LEFT"]) + int(lane_totals["CENTER"]) + int(lane_totals["RIGHT"])
		if actual_total != expected_total:
			printerr("Wave %d conservation mismatch: %d != %d" % [w, actual_total, expected_total])
			return false
	return true


func _test_c4_distribution_varies_across_seeds_and_deterministic_for_same_seed() -> bool:
	var d_a1: Dictionary = EnemyArchetype.distribute_count_across_lanes(12, 111, "MINION")
	var d_a2: Dictionary = EnemyArchetype.distribute_count_across_lanes(12, 111, "MINION")
	if d_a1 != d_a2:
		return false

	var seen_patterns: Dictionary = {}
	for seed_i in range(1, 20):
		var d: Dictionary = EnemyArchetype.distribute_count_across_lanes(12, seed_i * 97, "MINION")
		var sum_val: int = int(d["LEFT"]) + int(d["CENTER"]) + int(d["RIGHT"])
		if sum_val != 12:
			return false
		var key: String = "%d-%d-%d" % [int(d["LEFT"]), int(d["CENTER"]), int(d["RIGHT"])]
		seen_patterns[key] = true
	return seen_patterns.size() >= 3


func _test_c5_enemies_persist_on_assigned_lane_no_cross_lane_teleport() -> bool:
	var engine := CombatEngine.new()
	var fort := FortressModel.new(5000, 40)
	var e_left := EnemyGroup.new("el", EnemyArchetype.ARCHETYPE_GOBLIN_SWARM, 3, BattlefieldZone.ZONE_OUTER_FIELD, false, EnemyGroup.LANE_LEFT, 2)
	var e_center := EnemyGroup.new("ec", EnemyArchetype.ARCHETYPE_GOBLIN_SWARM, 3, BattlefieldZone.ZONE_OUTER_FIELD, false, EnemyGroup.LANE_CENTER, 2)
	var e_right := EnemyGroup.new("er", EnemyArchetype.ARCHETYPE_GOBLIN_SWARM, 3, BattlefieldZone.ZONE_OUTER_FIELD, false, EnemyGroup.LANE_RIGHT, 2)

	var left_zones: Array[int] = [e_left.tactical_zone]
	var center_zones: Array[int] = [e_center.tactical_zone]
	var right_zones: Array[int] = [e_right.tactical_zone]

	var ctx := {"enemy_groups": [e_left, e_center, e_right], "fortress": fort}
	for tick in range(8):
		engine.step_simulation_tick(tick, ctx)
		if e_left.lane != EnemyGroup.LANE_LEFT or e_center.lane != EnemyGroup.LANE_CENTER or e_right.lane != EnemyGroup.LANE_RIGHT:
			return false
		if not (e_left.tactical_zone in [0, 1, 4]):
			return false
		if not (e_center.tactical_zone in [0, 2, 5]):
			return false
		if not (e_right.tactical_zone in [0, 3, 6]):
			return false
		left_zones.append(e_left.tactical_zone)
		center_zones.append(e_center.tactical_zone)
		right_zones.append(e_right.tactical_zone)

	return (1 in left_zones and 4 in left_zones) \
		and (2 in center_zones and 5 in center_zones) \
		and (3 in right_zones and 6 in right_zones)


# ==============================================================================
# GROUP D: ENEMY PRIORITY (PLAYER UNIT -> WALL)
# ==============================================================================

func _test_d1_no_player_unit_enemy_advances_continuously_to_wall() -> bool:
	var engine := CombatEngine.new()
	var fort := FortressModel.new(1000, 0)
	var eg := EnemyGroup.new("e_solo", EnemyArchetype.ARCHETYPE_GOBLIN_SWARM, 4, BattlefieldZone.ZONE_LEFT_FLANK, false, EnemyGroup.LANE_LEFT, 0)
	var ctx := {"enemy_groups": [eg], "deployments": [], "party_heroes": [], "fortress": fort}
	engine.step_simulation_tick(0, ctx) # Advances Zone 1 -> Zone 4 (at Wall) and strikes Wall
	var reached_rear: bool = eg.tactical_zone == 4 and eg.at_wall
	var damaged_wall: bool = fort.current_hp < 1000
	return reached_rear and damaged_wall


func _test_d2_player_unit_present_enemy_engages_and_stops_advancing() -> bool:
	var engine := CombatEngine.new()
	var fort := FortressModel.new(1000, 0)
	var eg := EnemyGroup.new("e_block", EnemyArchetype.ARCHETYPE_TROLL_TANK, 2, BattlefieldZone.ZONE_LEFT_FLANK, false, EnemyGroup.LANE_LEFT, 0)
	eg.move_speed_ticks = 1
	eg.ticks_until_advance = 1
	var dep := DeploymentComposition.new(4, "SWORD", "SHIELD", "NONE", "ZONE_1", "FRONTLINE")
	var ctx := {"enemy_groups": [eg], "deployments": [dep], "party_heroes": [], "fortress": fort}
	engine.step_simulation_tick(0, ctx)
	engine.step_simulation_tick(1, ctx)
	# Enemy stayed in Zone 1 engaged with Soldier Group, took damage, and Wall was NOT damaged!
	return eg.tactical_zone == 1 and eg.current_hp_pool < eg.max_hp_pool and fort.current_hp == 1000


func _test_d3_player_unit_leaves_zone_enemy_resumes_advancing_to_wall() -> bool:
	var engine := CombatEngine.new()
	var fort := FortressModel.new(1000, 0)
	var eg := EnemyGroup.new("e_resume", EnemyArchetype.ARCHETYPE_TROLL_TANK, 2, BattlefieldZone.ZONE_LEFT_FLANK, false, EnemyGroup.LANE_LEFT, 0)
	eg.move_speed_ticks = 1
	eg.ticks_until_advance = 1
	var dep := DeploymentComposition.new(4, "SWORD", "SHIELD", "NONE", "ZONE_1", "FRONTLINE")
	var ctx := {"enemy_groups": [eg], "deployments": [dep], "party_heroes": [], "fortress": fort}
	engine.step_simulation_tick(0, ctx)
	var held_in_z1: bool = (eg.tactical_zone == 1)

	# Player unit moves away to Zone 2 -> Zone 1 is now empty!
	dep.set_tactical_zone(2)
	engine.step_simulation_tick(1, ctx)
	var resumed_to_z4: bool = (eg.tactical_zone == 4 and eg.at_wall and fort.current_hp < 1000)
	return held_in_z1 and resumed_to_z4


# ==============================================================================
# GROUP E: PRE-BATTLE 6-ZONE DEPLOYMENT & IN-BATTLE MOVEMENT
# ==============================================================================

func _test_e1_battle_page_shows_party_and_soldier_group_6_zone_deployment() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.assign_hero_to_party("hero_alder", "party_1")
	c.create_deployment(2, "SWORD", "SHIELD", "NONE")
	c.create_deployment(2, "BOW", "NONE", "NONE")
	v.navigate_to_page("BATTLE")

	var dep_box: Control = v.get_prebattle_deployment_container()
	var ok: bool = dep_box != null \
		and _find_node(dep_box, "BtnDeployParty1_Z1") != null \
		and _find_node(dep_box, "BtnDeployParty1_Z6") != null \
		and _find_node(dep_box, "BtnDeployGroup_1_Z1") != null \
		and _find_node(dep_box, "BtnDeployGroup_2_Z6") != null
	_cleanup(s)
	return ok


func _test_e2_prebattle_deploy_party_and_soldiers_to_all_6_zones() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var v: PrototypeDebugView = s["view"]
	c.assign_hero_to_party("hero_alder", "party_1")
	c.create_deployment(2, "SWORD", "SHIELD", "NONE")
	c.create_deployment(2, "BOW", "NONE", "NONE")
	v.navigate_to_page("BATTLE")

	# Click Zone 2 for Party 1, Zone 1 for Group 1, Zone 6 for Group 2
	(_find_node(v.get_prebattle_deployment_container(), "BtnDeployParty1_Z2") as Button).pressed.emit()
	(_find_node(v.get_prebattle_deployment_container(), "BtnDeployGroup_1_Z1") as Button).pressed.emit()
	(_find_node(v.get_prebattle_deployment_container(), "BtnDeployGroup_2_Z6") as Button).pressed.emit()

	var p1 = c.get_party("party_1")
	var deps: Array = c.get_active_deployments()
	var ok: bool = p1.tactical_zone == 2 \
		and (deps[0] as DeploymentComposition).tactical_zone == 1 \
		and (deps[1] as DeploymentComposition).tactical_zone == 6
	_cleanup(s)
	return ok


func _test_e3_inbattle_move_party_between_zones_updates_state_and_ui() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var v: PrototypeDebugView = s["view"]
	c.assign_hero_to_party("hero_alder", "party_1")
	c.set_party_tactical_zone("party_1", 1)
	ctrl.inspect_wave()
	ctrl.start_battle(true)

	var in_z1_before: bool = "Alder" in (" | ".join(v.get_northern_zone_units(1)))
	var moved: bool = ctrl.command_move("party_1", "ZONE_2")
	var in_z2_after: bool = "Alder" in (" | ".join(v.get_northern_zone_units(2)))
	var left_z1: bool = not ("Alder" in (" | ".join(v.get_northern_zone_units(1))))
	var moved_to_z6: bool = ctrl.command_move("party_1", "ZONE_6")
	var in_z6_after: bool = "Alder" in (" | ".join(v.get_northern_zone_units(6)))
	var ok: bool = in_z1_before and moved and in_z2_after and left_z1 and moved_to_z6 and in_z6_after
	_cleanup(s)
	return ok


func _test_e4_inbattle_move_soldier_group_between_zones_updates_state_and_ui() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var v: PrototypeDebugView = s["view"]
	c.create_deployment(3, "SWORD", "NONE", "NONE")
	var cid: String = (c.get_active_deployments()[0] as DeploymentComposition).composition_id
	c.set_deployment_tactical_zone(cid, 4)
	ctrl.inspect_wave()
	ctrl.start_battle(true)

	var in_z4_before: bool = "Swordsman" in (" | ".join(v.get_northern_zone_units(4)))
	var moved: bool = ctrl.command_move(cid, "ZONE_5")
	var in_z5_after: bool = "Swordsman" in (" | ".join(v.get_northern_zone_units(5)))
	var left_z4: bool = not ("Swordsman" in (" | ".join(v.get_northern_zone_units(4))))
	var ok: bool = in_z4_before and moved and in_z5_after and left_z4
	_cleanup(s)
	return ok


func _test_e5_inbattle_move_dynamically_intercepts_enemy_lane() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	c.assign_hero_to_party("hero_alder", "party_1")
	c.assign_hero_to_party("hero_lyra", "party_1")
	c.set_party_tactical_zone("party_1", 1) # Start in LEFT lane (Zone 1)
	ctrl.inspect_wave()
	ctrl.start_battle(true)

	# Place one strong enemy directly in CENTER lane (Zone 2)
	var center_e := EnemyGroup.new("e_center_test", EnemyArchetype.ARCHETYPE_ORC_FRONTLINE, 2, BattlefieldZone.ZONE_CENTER_APPROACH, false, EnemyGroup.LANE_CENTER, 0)
	center_e.move_speed_ticks = 2
	center_e.ticks_until_advance = 2
	c._battle_enemy_groups = [center_e]

	# Move Party 1 from Zone 1 -> Zone 2 to intercept!
	var moved: bool = ctrl.command_move("party_1", "ZONE_2")
	var hp_before: int = center_e.current_hp_pool
	c.step_simulation()
	var intercepted_and_damaged: bool = center_e.current_hp_pool < hp_before and center_e.tactical_zone == 2
	_cleanup(s)
	return moved and intercepted_and_damaged


# ==============================================================================
# GROUP F: BATTLE COMPLETION & NO INFINITE LOOP
# ==============================================================================

func _test_f1_all_enemies_dead_triggers_victory_and_result_phase() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	c.assign_hero_to_party("hero_alder", "party_1")
	ctrl.inspect_wave()
	ctrl.start_battle(true)

	for eg in c.get_battle_enemy_groups():
		var g_ref: EnemyGroup = eg as EnemyGroup
		while not g_ref.is_defeated():
			g_ref.apply_damage(g_ref.base_hp_per_unit)
	c.step_simulation()

	var snap = c.get_current_state()
	var ok: bool = snap.game_phase == "RESULT" \
		and c.is_battle_finished() \
		and c.is_battle_victory() \
		and bool(snap.last_battle_result.get("victory", false)) \
		and int(snap.last_battle_result.get("loot_gold", 0)) > 0 \
		and (not c.step_simulation()) # Cannot keep ticking in RESULT!
	_cleanup(s)
	return ok


func _test_f2_combat_killing_all_enemies_finishes_with_no_infinite_loop() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	c.assign_hero_to_party("hero_alder", "party_1")
	c.assign_hero_to_party("hero_lyra", "party_1")
	c.set_party_tactical_zone("party_1", 2)
	ctrl.inspect_wave()
	ctrl.start_battle(true)

	# Single small group in CENTER lane -> approaches -> enters Zone 2 -> Party 1 defeats them -> VICTORY!
	var g := EnemyGroup.new("e_finish", EnemyArchetype.ARCHETYPE_GOBLIN_SWARM, 3, BattlefieldZone.ZONE_OUTER_FIELD, false, EnemyGroup.LANE_CENTER, 1)
	c._battle_enemy_groups = [g]

	var ticks: int = 0
	while c.get_current_state().game_phase == "BATTLE" and ticks < 50:
		c.step_simulation()
		ticks += 1

	var ok: bool = c.get_current_state().game_phase == "RESULT" \
		and c.is_battle_victory() \
		and g.is_defeated() \
		and ticks < 50 \
		and (not c.step_simulation()) # No infinite loop!
	_cleanup(s)
	return ok


func _test_f3_victory_settlement_and_recovery_execute_exactly_once() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	c.assign_hero_to_party("hero_alder", "party_1")
	c.create_deployment(2, "SWORD", "NONE", "NONE")
	c.set_resource(ResourceLedger.RESOURCE_GOLD, 200)
	var swords_before: int = c.get_total_owned_stock("SWORD")
	ctrl.inspect_wave()
	ctrl.start_battle(true)

	for eg in c.get_battle_enemy_groups():
		var g_ref: EnemyGroup = eg as EnemyGroup
		while not g_ref.is_defeated():
			g_ref.apply_damage(g_ref.base_hp_per_unit)
	c.step_simulation()

	var result_data: Dictionary = c.get_last_battle_result()
	var loot_g: int = int(result_data.get("loot_gold", 0))
	var ok_proc: bool = ctrl.proceed_from_result()
	var gold_after_once: int = c.get_resource(ResourceLedger.RESOURCE_GOLD)
	var dup_settled: bool = c.settle_battle_rewards(result_data)
	var gold_after_dup: int = c.get_resource(ResourceLedger.RESOURCE_GOLD)

	var ok: bool = ok_proc \
		and loot_g > 0 \
		and c.get_current_state().game_phase == "PREPARATION" \
		and c.get_current_state().current_wave == 2 \
		and (not dup_settled) \
		and gold_after_once == gold_after_dup \
		and c.get_total_owned_stock("SWORD") == swords_before
	_cleanup(s)
	return ok


func _test_f4_same_tick_wall_zero_and_all_enemies_dead_resolves_game_over() -> bool:
	var s := _create_session()
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	ctrl.inspect_wave()
	ctrl.start_battle(true)

	c._fortress.current_hp = 0
	for eg in c.get_battle_enemy_groups():
		var g_ref: EnemyGroup = eg as EnemyGroup
		while not g_ref.is_defeated():
			g_ref.apply_damage(g_ref.base_hp_per_unit)
	c.step_simulation()

	var snap = c.get_current_state()
	var ok: bool = snap.game_phase == "GAME_OVER" and (not c.is_battle_victory()) and bool(snap.last_battle_result.get("game_over", false))
	_cleanup(s)
	return ok


# ==============================================================================
# GROUP G: 3-LAYER BATTLE UI & FULL 31-STEP PLAYTEST CHECKLIST
# ==============================================================================

func _test_g1_battle_ui_renders_3_layers_approach_6zones_and_wall() -> bool:
	var s := _create_session()
	var ctrl: GameController = s["ctrl"]
	var v: PrototypeDebugView = s["view"]
	ctrl.inspect_wave()
	ctrl.start_battle(true)

	var bat_page: Node = v.get_page_container("BATTLE")
	var layer_a: Node = _find_node(bat_page, "EnemyApproachArea")
	var layer_b: Node = _find_node(bat_page, "NorthernBattlefieldGrid")
	var layer_c: Node = _find_node(bat_page, "BattleWallPanel")
	var ok: bool = layer_a != null and layer_b != null and layer_c != null \
		and (layer_b as GridContainer).get_child_count() == 6 \
		and _find_node(layer_a, "ApproachLanePanel_LEFT") != null \
		and _find_node(layer_a, "ApproachLanePanel_CENTER") != null \
		and _find_node(layer_a, "ApproachLanePanel_RIGHT") != null \
		and _find_node(bat_page, "BtnQuickMove_Z1") != null \
		and _find_node(bat_page, "BtnQuickMove_Z6") != null
	_cleanup(s)
	return ok


func _test_g2_full_31_step_playtest_checklist_passes_end_to_end() -> bool:
	var s := _create_session(2026)
	var c: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var v: PrototypeDebugView = s["view"]

	# Steps 1-2: Start prototype & open Benteng
	if v.get_current_page() != "BENTENG" or not ("Wall HP:" in v.get_benteng_wall_text()):
		_cleanup(s); return false

	# Steps 3-6: Rakyat -> Recruit Workers from Civilian (one-way, no demote button)
	v.navigate_to_page("RAKYAT")
	var civ0: int = c._population.civilians
	(_find_node(v.get_page_container("RAKYAT"), "BtnCivToWorker") as Button).pressed.emit()
	(_find_node(v.get_page_container("RAKYAT"), "BtnCivToWorker") as Button).pressed.emit()
	if c._population.civilians != civ0 - 2 or _find_node(v.get_page_container("RAKYAT"), "BtnWorkerToCiv") != null:
		_cleanup(s); return false

	# Steps 7-9: Recruit Soldiers from Civilian (one-way, role-free)
	var civ1: int = c._population.civilians
	(_find_node(v.get_page_container("RAKYAT"), "BtnRecruitSoldier") as Button).pressed.emit()
	if c._population.civilians != civ1 - 1:
		_cleanup(s); return false

	# Setup Hero in Party 1 & Soldier Group in Pasukan
	c.assign_hero_to_party("hero_alder", "party_1")
	c.assign_hero_to_party("hero_lyra", "party_1")
	c.create_deployment(3, "SWORD", "SHIELD", "NONE")
	var cid: String = (c.get_active_deployments()[0] as DeploymentComposition).composition_id

	# Steps 10-13: Open Battle, see Party & Soldier Group, place into 6 zones
	v.navigate_to_page("BATTLE")
	if v.get_prebattle_deployment_container() == null:
		_cleanup(s); return false
	(_find_node(v.get_prebattle_deployment_container(), "BtnDeployParty1_Z2") as Button).pressed.emit()
	(_find_node(v.get_prebattle_deployment_container(), "BtnDeployGroup_1_Z1") as Button).pressed.emit()
	if c.get_party("party_1").tactical_zone != 2 or (c.get_active_deployments()[0] as DeploymentComposition).tactical_zone != 1:
		_cleanup(s); return false

	# Step 14: Inspect wave & Start Battle
	ctrl.inspect_wave()
	ctrl.start_battle(true)

	# Steps 15-17: Enemies spawn in North Approach Area (outside Zones 1..6), distributed L/C/R
	if v.get_all_approach_units().is_empty():
		_cleanup(s); return false
	for g in c.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		if eg.tactical_zone != 0 or not (eg.lane in ["LEFT", "CENTER", "RIGHT"]):
			_cleanup(s); return false

	# Steps 18-24: Advance, verify lane persistence, MOVE Party & Soldier Group, UI follows
	var initial_lanes: Dictionary = {}
	for g in c.get_battle_enemy_groups():
		initial_lanes[(g as EnemyGroup).group_id] = (g as EnemyGroup).lane

	for _t in range(2):
		if c.get_current_state().game_phase == "BATTLE":
			c.step_simulation()

	for g in c.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		if eg.lane != str(initial_lanes[eg.group_id]):
			_cleanup(s); return false

	if c.get_current_state().game_phase == "BATTLE":
		if not ctrl.command_move("party_1", "ZONE_3"):
			_cleanup(s); return false
		if not ("Alder" in (" | ".join(v.get_northern_zone_units(3)))):
			_cleanup(s); return false
		if not ctrl.command_move(cid, "ZONE_5"):
			_cleanup(s); return false
		if not ("Shield" in (" | ".join(v.get_northern_zone_units(5)))):
			_cleanup(s); return false

	# Steps 25-27: Eliminate remaining enemies -> automatic VICTORY (no stuck)
	for g in c.get_battle_enemy_groups():
		var eg: EnemyGroup = g as EnemyGroup
		while not eg.is_defeated():
			eg.apply_damage(eg.base_hp_per_unit)
	if c.get_current_state().game_phase == "BATTLE":
		c.step_simulation()
	if c.get_current_state().game_phase != "RESULT" or not c.is_battle_victory():
		_cleanup(s); return false
	ctrl.proceed_from_result()
	if c.get_current_state().game_phase != "PREPARATION":
		_cleanup(s); return false

	# Steps 28-29: Test Wall HP -> 0 -> GAME OVER
	c._fortress.current_hp = 10
	ctrl.inspect_wave()
	ctrl.start_battle(true)
	var go_ticks: int = 0
	while c.get_current_state().game_phase == "BATTLE" and go_ticks < 60:
		c.step_simulation()
		go_ticks += 1
	if c.get_current_state().game_phase != "GAME_OVER":
		_cleanup(s); return false

	# Steps 30-31: Debug page retains dev-only telemetry
	v.navigate_to_page("DEBUG")
	var has_dbg: bool = _find_node(v.get_page_container("DEBUG"), "TxtDebugTelemetryLog") != null \
		and _find_node(v.get_page_container("DEBUG"), "BtnRepWall") != null
	_cleanup(s)
	return has_dbg
