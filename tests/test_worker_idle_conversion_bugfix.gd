extends SceneTree

## Regression Test Suite — Bugfix: Civilian -> Worker Idle Worker Update
## Memverifikasi:
## - Case A: Basic conversion (Civilian=10, Worker=2, Idle=1 -> convert 1 -> Civ=9, Worker=3, Idle=2)
## - Case B: Multiple conversion (convert 3 -> Civ-=3, Worker+=3, Idle+=3; batch & sequential)
## - Case C: Worker assignment from Idle -> Blacksmith (Total unchanged, Idle-=1, Blacksmith+=1)
## - Case D: Failed conversion (N > available civilians, N <= 0, capacity overflow, BATTLE lock -> atomic, no partial mutation)
## - Case E: Existing worker regression (Repair/Blacksmith/Construction preserved, WorkerModel == EconomyManager, UI Rakyat sync, zero-sum pop)

const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const GameController = preload("res://scripts/presentation/controllers/game_controller.gd")
const WorkerModel = preload("res://scripts/domain/model/worker_model.gd")
const PrototypeDebugView = preload("res://scripts/presentation/views/prototype_debug_view.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("=== RUNNING WORKER IDLE CONVERSION BUGFIX TESTS ===")
	_run_test("case_a_basic_conversion_updates_all_three_layers_and_ui", _test_case_a_basic_conversion)
	_run_test("case_b_multiple_conversion_updates_population_worker_and_economy", _test_case_b_multiple_conversion)
	_run_test("case_c_existing_assignments_5_to_7_preserved_idle_2_to_4", _test_case_c_existing_assignments_preserved)
	_run_test("case_c2_worker_assignment_idle_to_blacksmith", _test_case_c_worker_assignment)
	_run_test("case_d_failed_conversion_is_atomic_across_all_layers", _test_case_d_failed_conversion)
	_run_test("case_e_existing_worker_regression_and_sync_invariants", _test_case_e_existing_worker_regression)
	print("=== WORKER BUGFIX SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _run_test(name: String, fn: Callable) -> void:
	var ok: bool = bool(fn.call())
	if ok:
		_passed += 1
		print("[PASS] %s" % name)
	else:
		_failed += 1
		printerr("[FAIL] %s" % name)


func _create_ui_session() -> Dictionary:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_worker_idle", 42)
	var ctrl := GameController.new()
	ctrl.coordinator = coord
	var view := PrototypeDebugView.new()
	root.add_child(view)
	view.setup(coord, ctrl)
	return {"coord": coord, "ctrl": ctrl, "view": view}


func _cleanup_ui_session(s: Dictionary) -> void:
	var view: PrototypeDebugView = s["view"]
	var ctrl: GameController = s["ctrl"]
	if view != null:
		if view.get_parent() == root:
			root.remove_child(view)
		view.free()
	if ctrl != null:
		ctrl.free()


## Case A: Civilian=10, Worker=2, Idle=1 -> convert 1 -> Civilian=9, Worker=3, Idle=2
func _test_case_a_basic_conversion() -> bool:
	var s := _create_ui_session()
	var coord: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var view: PrototypeDebugView = s["view"]

	# Default start_new_session has 12 civilians, 0 workers, 6 soldiers -> convert 2 to get Civ=10, Worker=2
	if not ctrl.convert_civilian_to_worker(2):
		_cleanup_ui_session(s)
		return false
	# Assign 1 worker to Blacksmith -> Blacksmith=1, Idle=1
	if not ctrl.allocate_workers(0, 1, 0):
		_cleanup_ui_session(s)
		return false

	var pre := coord.get_current_state()
	if int(pre.population_data["civilians"]) != 10 or int(pre.population_data["workers"]) != 2:
		_cleanup_ui_session(s)
		return false
	if int(pre.worker_data["idle_workers"]) != 1 or int(pre.economy_data["idle_workers"]) != 1:
		_cleanup_ui_session(s)
		return false

	var emitted_count: Array[int] = [0]
	coord.state_changed.connect(func(_snap): emitted_count[0] += 1)

	# Convert 1 Civilian -> Worker
	var ok_conv: bool = ctrl.convert_civilian_to_worker(1)
	if not ok_conv or emitted_count[0] < 1:
		_cleanup_ui_session(s)
		return false

	var post := coord.get_current_state()
	# Verifikasi eksplisit ketiga layer domain: PopulationModel, WorkerModel, EconomyManager
	var layers_ok: bool = coord._population.civilians == 9 \
		and coord._population.workers == 3 \
		and coord.get_worker_model().total_workers == 3 \
		and coord.get_worker_model().idle_workers == 2 \
		and coord.get_worker_model().blacksmith_workers == 1 \
		and coord.get_worker_model().repair_workers == 0 \
		and coord.get_worker_model().construction_workers == 0 \
		and coord._economy.idle_workers == 2 \
		and coord._economy.blacksmith_workers == 1 \
		and coord._economy.repair_workers == 0 \
		and coord._economy.construction_workers == 0
	var civ_ok: bool = int(post.population_data["civilians"]) == 9
	var wrk_ok: bool = int(post.population_data["workers"]) == 3 and int(post.worker_data["total_workers"]) == 3
	var idle_ok: bool = int(post.worker_data["idle_workers"]) == 2 and int(post.economy_data["idle_workers"]) == 2
	var assign_unchanged: bool = int(post.worker_data["blacksmith_workers"]) == 1 \
		and int(post.worker_data["repair_workers"]) == 0 \
		and int(post.worker_data["construction_workers"]) == 0 \
		and int(post.economy_data["blacksmith_workers"]) == 1 \
		and int(post.economy_data["repair_workers"]) == 0 \
		and int(post.economy_data["construction_workers"]) == 0
	var ui_ok: bool = ("Total: 3" in view._lbl_workers.text) \
		and ("Blacksmith: 1" in view._lbl_workers.text) \
		and ("Repair: 0" in view._lbl_workers.text) \
		and ("Idle: 2" in view._lbl_workers.text)
	var inv_ok: bool = coord.get_worker_model().validate_invariants()

	_cleanup_ui_session(s)
	return layers_ok and civ_ok and wrk_ok and idle_ok and assign_unchanged and ui_ok and inv_ok


## Case B: Multiple conversion (convert 3 civilians -> Civ-=3, Worker+=3, Idle+=3)
func _test_case_b_multiple_conversion() -> bool:
	var s := _create_ui_session()
	var coord: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var view: PrototypeDebugView = s["view"]

	# Batch conversion of 3
	var civ_before: int = coord._population.civilians
	var wrk_before: int = coord._population.workers
	var idle_before: int = coord.get_worker_model().idle_workers

	if not ctrl.convert_civilian_to_worker(3):
		_cleanup_ui_session(s)
		return false

	var snap1 := coord.get_current_state()
	var batch_ok: bool = coord._population.workers == wrk_before + 3 \
		and coord.get_worker_model().idle_workers == idle_before + 3 \
		and coord._economy.idle_workers == idle_before + 3 \
		and int(snap1.population_data["civilians"]) == civ_before - 3 \
		and int(snap1.population_data["workers"]) == wrk_before + 3 \
		and int(snap1.worker_data["total_workers"]) == wrk_before + 3 \
		and int(snap1.worker_data["idle_workers"]) == idle_before + 3 \
		and int(snap1.economy_data["idle_workers"]) == idle_before + 3 \
		and ("Total: 3" in view._lbl_workers.text) \
		and ("Idle: 3" in view._lbl_workers.text)

	# Sequential conversions (+1, +1, +1) -> Total=6, Idle=6
	var seq_ok: bool = ctrl.convert_civilian_to_worker(1) \
		and ctrl.convert_civilian_to_worker(1) \
		and ctrl.convert_civilian_to_worker(1)
	var snap2 := coord.get_current_state()
	seq_ok = seq_ok \
		and coord._population.workers == wrk_before + 6 \
		and coord.get_worker_model().idle_workers == idle_before + 6 \
		and coord._economy.idle_workers == idle_before + 6 \
		and int(snap2.population_data["civilians"]) == civ_before - 6 \
		and int(snap2.population_data["workers"]) == wrk_before + 6 \
		and int(snap2.worker_data["idle_workers"]) == idle_before + 6 \
		and int(snap2.economy_data["idle_workers"]) == idle_before + 6 \
		and ("Total: 6" in view._lbl_workers.text) \
		and ("Idle: 6" in view._lbl_workers.text)

	_cleanup_ui_session(s)
	return batch_ok and seq_ok


## Case C: Existing assignments (Total=5, Blacksmith=2, Repair=1, Construction=0, Idle=2 -> convert 2 -> Total=7, Idle=4)
func _test_case_c_existing_assignments_preserved() -> bool:
	var s := _create_ui_session()
	var coord: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var view: PrototypeDebugView = s["view"]

	if not ctrl.convert_civilian_to_worker(5):
		_cleanup_ui_session(s)
		return false
	if not ctrl.allocate_workers(1, 2, 0):
		_cleanup_ui_session(s)
		return false

	# Pre-check: Total=5, Blacksmith=2, Repair=1, Construction=0, Idle=2
	if coord._population.workers != 5 or coord.get_worker_model().idle_workers != 2 or coord._economy.idle_workers != 2:
		_cleanup_ui_session(s)
		return false

	# Convert 2 civilians -> Total=7, Blacksmith=2, Repair=1, Construction=0, Idle=4
	if not ctrl.convert_civilian_to_worker(2):
		_cleanup_ui_session(s)
		return false

	var post := coord.get_current_state()
	var ok: bool = coord._population.workers == 7 \
		and coord.get_worker_model().total_workers == 7 \
		and coord.get_worker_model().blacksmith_workers == 2 \
		and coord.get_worker_model().repair_workers == 1 \
		and coord.get_worker_model().construction_workers == 0 \
		and coord.get_worker_model().idle_workers == 4 \
		and coord._economy.blacksmith_workers == 2 \
		and coord._economy.repair_workers == 1 \
		and coord._economy.construction_workers == 0 \
		and coord._economy.idle_workers == 4 \
		and int(post.worker_data["total_workers"]) == 7 \
		and int(post.worker_data["idle_workers"]) == 4 \
		and int(post.economy_data["idle_workers"]) == 4 \
		and ("Total: 7" in view._lbl_workers.text) \
		and ("Blacksmith: 2" in view._lbl_workers.text) \
		and ("Repair: 1" in view._lbl_workers.text) \
		and ("Idle: 4" in view._lbl_workers.text)

	_cleanup_ui_session(s)
	return ok


## Case C: Worker assignment from Idle=2 -> assign 1 to Blacksmith -> Total unchanged, Idle=1, Blacksmith=+1
func _test_case_c_worker_assignment() -> bool:
	var s := _create_ui_session()
	var coord: GameCoordinator = s["coord"]
	var ctrl: GameController = s["ctrl"]
	var view: PrototypeDebugView = s["view"]

	# Convert 3 civilians -> Worker=3, Idle=3, assign 1 to Repair -> Idle=2
	if not ctrl.convert_civilian_to_worker(3):
		_cleanup_ui_session(s)
		return false
	if not ctrl.allocate_workers(1, 0, 0):
		_cleanup_ui_session(s)
		return false

	var pre := coord.get_current_state()
	if int(pre.worker_data["total_workers"]) != 3 or int(pre.worker_data["idle_workers"]) != 2:
		_cleanup_ui_session(s)
		return false

	# Assign 1 idle worker to Blacksmith via reassign_worker
	if not ctrl.reassign_worker(WorkerModel.JOB_IDLE, WorkerModel.JOB_BLACKSMITH, 1):
		_cleanup_ui_session(s)
		return false

	var post1 := coord.get_current_state()
	var r1_ok: bool = int(post1.worker_data["total_workers"]) == 3 \
		and int(post1.worker_data["idle_workers"]) == 1 \
		and int(post1.worker_data["blacksmith_workers"]) == 1 \
		and int(post1.worker_data["repair_workers"]) == 1 \
		and int(post1.economy_data["idle_workers"]) == 1 \
		and int(post1.economy_data["blacksmith_workers"]) == 1 \
		and ("Total: 3" in view._lbl_workers.text) \
		and ("Blacksmith: 1" in view._lbl_workers.text) \
		and ("Idle: 1" in view._lbl_workers.text)

	# Assign remaining 1 idle worker to Blacksmith via allocate_workers (UI button path)
	if not ctrl.allocate_workers(1, 2, 0):
		_cleanup_ui_session(s)
		return false

	var post2 := coord.get_current_state()
	var r2_ok: bool = int(post2.worker_data["total_workers"]) == 3 \
		and int(post2.worker_data["idle_workers"]) == 0 \
		and int(post2.worker_data["blacksmith_workers"]) == 2 \
		and int(post2.economy_data["idle_workers"]) == 0 \
		and int(post2.economy_data["blacksmith_workers"]) == 2 \
		and ("Blacksmith: 2" in view._lbl_workers.text) \
		and ("Idle: 0" in view._lbl_workers.text)

	_cleanup_ui_session(s)
	return r1_ok and r2_ok


## Case D: Failed conversion (N > civilians, N <= 0, exceeds worker cap, BATTLE lock) -> atomic, zero mutation
func _test_case_d_failed_conversion() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_failed_conv", 77)
	coord.convert_civilian_to_worker(2)
	coord.allocate_workers(0, 1, 0) # Civ=10, Worker=2, Blacksmith=1, Idle=1

	var before := coord.get_current_state()

	# 1. N > available civilians
	if coord.convert_civilian_to_worker(99):
		return false
	# 2. N <= 0
	if coord.convert_civilian_to_worker(0) or coord.convert_civilian_to_worker(-2):
		return false
	# 3. Exceeds worker capacity (default capacity at Construction Area Lv1 is 8; 2 + 7 = 9 > 8)
	var cap: int = coord.get_worker_capacity()
	if coord.convert_civilian_to_worker(cap):
		return false

	var after := coord.get_current_state()
	var unchanged: bool = coord._population.civilians == 10 \
		and coord._population.workers == 2 \
		and coord.get_worker_model().total_workers == 2 \
		and coord.get_worker_model().idle_workers == 1 \
		and coord.get_worker_model().blacksmith_workers == 1 \
		and coord._economy.idle_workers == 1 \
		and coord._economy.blacksmith_workers == 1 \
		and int(after.population_data["civilians"]) == int(before.population_data["civilians"]) \
		and int(after.population_data["workers"]) == int(before.population_data["workers"]) \
		and int(after.worker_data["total_workers"]) == int(before.worker_data["total_workers"]) \
		and int(after.worker_data["idle_workers"]) == int(before.worker_data["idle_workers"]) \
		and int(after.economy_data["idle_workers"]) == int(before.economy_data["idle_workers"]) \
		and int(after.worker_data["blacksmith_workers"]) == int(before.worker_data["blacksmith_workers"])

	# 4. Battle Lock rejects conversion without partial state mutation
	coord.inspect_wave()
	coord.start_battle()
	if coord.convert_civilian_to_worker(1):
		return false
	var during_battle := coord.get_current_state()
	var battle_unchanged: bool = int(during_battle.population_data["civilians"]) == 10 \
		and int(during_battle.population_data["workers"]) == 2 \
		and int(during_battle.worker_data["idle_workers"]) == 1 \
		and int(during_battle.economy_data["idle_workers"]) == 1

	return unchanged and battle_unchanged


## Case E: Existing worker regression (Repair/Blacksmith/Construction preserved, zero-sum pop, Blacksmith discount, sync)
func _test_case_e_existing_worker_regression() -> bool:
	var coord := GameCoordinator.new()
	coord.start_new_session("test_worker_reg", 99)
	var initial_total_pop: int = coord._population.get_total_population()

	# Convert 4 civilians -> 4 idle workers
	if not coord.convert_civilian_to_worker(4):
		return false
	# Assign 1 Repair, 2 Blacksmith, 1 Construction -> Idle=0
	if not coord.allocate_workers(1, 2, 1):
		return false

	var discount_before: float = coord._economy.get_blacksmith_discount()
	# Convert 2 more civilians -> existing 1/2/1 MUST remain unchanged, Idle becomes 2!
	if not coord.convert_civilian_to_worker(2):
		return false

	var snap := coord.get_current_state()
	var wm: WorkerModel = coord.get_worker_model()
	var pop_zero_sum: bool = coord._population.get_total_population() == initial_total_pop
	var jobs_preserved: bool = wm.repair_workers == 1 and wm.blacksmith_workers == 2 and wm.construction_workers == 1 and wm.idle_workers == 2
	var econ_synced: bool = int(snap.economy_data["repair_workers"]) == 1 \
		and int(snap.economy_data["blacksmith_workers"]) == 2 \
		and int(snap.economy_data["construction_workers"]) == 1 \
		and int(snap.economy_data["idle_workers"]) == 2
	var discount_preserved: bool = is_equal_approx(coord._economy.get_blacksmith_discount(), discount_before)
	var invariants_ok: bool = wm.validate_invariants() and coord._population.validate_invariants()

	return pop_zero_sum and jobs_preserved and econ_synced and discount_preserved and invariants_ok
