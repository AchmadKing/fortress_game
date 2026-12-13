class_name GameController
extends Node

## GameController
## Menghubungkan input pengguna dan lifecycle Godot ke GameCoordinator.
## Mengelola timer tempo simulasi pertempuran untuk kecepatan 1x, 2x, 4x, dan pause/resume.
## Tidak menyimpan state otoritatif gameplay (state murni milik coordinator/domain).

signal battle_step_triggered(step_index: int)

const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const CommanderCommand = preload("res://scripts/domain/command/commander_command.gd")

var coordinator: GameCoordinator
var _battle_timer: Timer
var _battle_step_index: int = 0


func _ready() -> void:
	_ensure_timer()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _battle_timer != null and not _battle_timer.is_inside_tree():
			_battle_timer.free()


func _ensure_timer() -> void:
	if _battle_timer == null:
		_battle_timer = Timer.new()
		_battle_timer.one_shot = true
		_battle_timer.timeout.connect(_on_battle_timer_timeout)
	if not _battle_timer.is_inside_tree() and is_inside_tree():
		add_child(_battle_timer)


func setup(p_coordinator: GameCoordinator) -> void:
	coordinator = p_coordinator
	_ensure_timer()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return
		
	var key_event := event as InputEventKey
	match key_event.keycode:
		KEY_SPACE:
			toggle_pause()
		KEY_1:
			set_speed(1.0)
		KEY_2:
			set_speed(2.0)
		KEY_3, KEY_4:
			set_speed(4.0)


# ==============================================================================
# PLAYER ACTIONS & COMMAND HANDLERS
# ==============================================================================

func allocate_workers(repair: int, blacksmith: int, construction: int) -> bool:
	if coordinator == null:
		return false
	return coordinator.allocate_workers(repair, blacksmith, construction)


func recruit_soldiers(count: int = 1) -> bool:
	if coordinator == null:
		return false
	return coordinator.recruit_soldiers(count)


func recruit_soldier(role: String, count: int = 1) -> bool:
	if coordinator == null:
		return false
	return coordinator.recruit_soldier(role, count)


func create_deployment(count: int, primary: String, secondary: String = "NONE", armor: String = "NONE") -> bool:
	if coordinator == null:
		return false
	return coordinator.create_deployment(count, primary, secondary, armor)


func create_soldier_deployment(count: int, primary: String, secondary: String = "NONE", armor: String = "NONE") -> bool:
	return create_deployment(count, primary, secondary, armor)


func remove_deployment(composition_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.remove_deployment(composition_id)


func reconfigure_deployment(old_composition_id: String, new_count: int, new_primary: String, new_secondary: String = "NONE", new_armor: String = "NONE") -> bool:
	if coordinator == null:
		return false
	return coordinator.reconfigure_deployment(old_composition_id, new_count, new_primary, new_secondary, new_armor)


func get_warehouse_stock(eq_type: String) -> int:
	if coordinator == null:
		return 0
	return coordinator.get_warehouse_stock(eq_type)


func get_warehouse_usable_stock(eq_type: String) -> int:
	if coordinator == null:
		return 0
	return coordinator.get_warehouse_usable_stock(eq_type)


func get_warehouse_damaged_stock(eq_type: String) -> int:
	if coordinator == null:
		return 0
	return coordinator.get_warehouse_damaged_stock(eq_type)


func get_warehouse_total_stock(eq_type: String) -> int:
	if coordinator == null:
		return 0
	return coordinator.get_warehouse_total_stock(eq_type)


func get_reserved_equipment_stock(eq_type: String) -> int:
	if coordinator == null:
		return 0
	return coordinator.get_reserved_equipment_stock(eq_type)


func get_total_owned_stock(eq_type: String) -> int:
	if coordinator == null:
		return 0
	return coordinator.get_total_owned_stock(eq_type)


func get_hero_held_equipment_stock(eq_type: String) -> int:
	if coordinator == null:
		return 0
	return get_total_owned_stock(eq_type) - get_warehouse_total_stock(eq_type) - get_reserved_equipment_stock(eq_type)


func get_available_soldiers() -> int:
	if coordinator == null:
		return 0
	return coordinator.get_available_soldiers()


func get_total_deployed_soldiers() -> int:
	if coordinator == null:
		return 0
	return coordinator.get_total_deployed_soldiers()


func get_active_deployments() -> Array:
	if coordinator == null:
		return []
	return coordinator.get_active_deployments()


func get_blacksmith_workers() -> int:
	if coordinator == null:
		return 0
	return coordinator.get_blacksmith_workers()


func get_blacksmith_discount() -> float:
	if coordinator == null:
		return 0.0
	return coordinator.get_blacksmith_discount()


func get_equipment_repair_cost(eq_type: String, count: int = 1) -> int:
	if coordinator == null:
		return 0
	return coordinator.get_equipment_repair_cost(eq_type, count)


func repair_equipment(eq_type: String, count: int = 1) -> bool:
	if coordinator == null:
		return false
	return coordinator.repair_equipment(eq_type, count)


func get_hero(hero_id: String) -> RefCounted:
	if coordinator == null:
		return null
	return coordinator.get_hero(hero_id)


func is_equipment_option_available(eq_type: String, count: int) -> bool:
	if coordinator == null:
		return false
	return coordinator.is_equipment_option_available(eq_type, count)


func can_hero_equip(hero_id: String, slot: String, eq_type: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_hero_equip(hero_id, slot, eq_type)


func get_hero_allowed_equipment_for_slot(hero_id: String, slot: String) -> Array[String]:
	if coordinator == null:
		return []
	return coordinator.get_hero_allowed_equipment_for_slot(hero_id, slot)


func equip_hero(hero_id: String, slot: String, eq_type: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.equip_hero(hero_id, slot, eq_type)


func unequip_hero(hero_id: String, slot: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.unequip_hero(hero_id, slot)


func swap_hero_equipment(hero_id: String, slot: String, new_eq_type: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.swap_hero_equipment(hero_id, slot, new_eq_type)


# ==============================================================================
# PHASE 4G HERO MANAGEMENT ACTIONS & FORWARDING
# ==============================================================================

func get_heroes() -> Array:
	if coordinator == null:
		return []
	return coordinator.get_heroes()


func can_recruit_hero() -> bool:
	if coordinator == null:
		return false
	return coordinator.can_recruit_hero()


func recruit_hero(candidate_or_role: Variant = null, cur_star: int = 1, pot_star: int = 3, p_id: String = "", p_name: String = "") -> RefCounted:
	if coordinator == null:
		return null
	return coordinator.recruit_hero(candidate_or_role, cur_star, pot_star, p_id, p_name)


func recruit_hero_by_content_id(content_id: String, custom_hero_id: String = "") -> RefCounted:
	if coordinator == null:
		return null
	return coordinator.recruit_hero_by_content_id(content_id, custom_hero_id)


func get_hero_content(hero_id: String) -> RefCounted:
	if coordinator == null:
		return null
	return coordinator.get_hero_content(hero_id)


func get_available_hero_content_ids() -> Array[String]:
	if coordinator == null:
		return []
	return coordinator.get_available_hero_content_ids()


func get_recruitable_hero_content_ids(role_filter: String = "") -> Array[String]:
	if coordinator == null:
		return []
	return coordinator.get_recruitable_hero_content_ids(role_filter)


func get_next_recruitable_hero_content(role_filter: String = "") -> RefCounted:
	if coordinator == null:
		return null
	return coordinator.get_next_recruitable_hero_content(role_filter)


func can_ascend_hero(hero_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_ascend_hero(hero_id)


func ascend_hero(hero_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.ascend_hero(hero_id)


func can_train_hero(hero_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_train_hero(hero_id)


func train_hero(hero_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.train_hero(hero_id)


func can_rest_hero(hero_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_rest_hero(hero_id)


func rest_hero(hero_id: String, recovery: int = 25) -> bool:
	if coordinator == null:
		return false
	return coordinator.rest_hero(hero_id, recovery)


func get_hero_daily_action(hero_id: String) -> String:
	if coordinator == null:
		return "NONE"
	return coordinator.get_hero_daily_action(hero_id)


func has_hero_acted_today(hero_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.has_hero_acted_today(hero_id)


func can_unlock_hero_skill(hero_id: String, skill_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_unlock_hero_skill(hero_id, skill_id)


func unlock_hero_skill(hero_id: String, skill_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.unlock_hero_skill(hero_id, skill_id)


func can_allocate_hero_talent(hero_id: String, branch_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_allocate_hero_talent(hero_id, branch_id)


func allocate_hero_talent(hero_id: String, branch_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.allocate_hero_talent(hero_id, branch_id)


func get_party(party_id: String) -> RefCounted:
	if coordinator == null:
		return null
	return coordinator.get_party(party_id)


func get_parties() -> Array:
	if coordinator == null:
		return []
	return coordinator.get_parties()


func can_assign_hero_to_party(hero_id: String, party_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_assign_hero_to_party(hero_id, party_id)


func assign_hero_to_party(hero_id: String, party_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.assign_hero_to_party(hero_id, party_id)


func can_remove_hero_from_party(hero_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_remove_hero_from_party(hero_id)


func remove_hero_from_party(hero_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.remove_hero_from_party(hero_id)


func can_set_party_leader(hero_id: String, party_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_set_party_leader(hero_id, party_id)


func set_party_leader(hero_id: String, party_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.set_party_leader(hero_id, party_id)


# ==============================================================================
# PHASE 5: FORTRESS & MANAGEMENT SYSTEMS DELEGATION
# ==============================================================================

func convert_civilian_to_worker(count: int = 1) -> bool:
	if coordinator == null:
		return false
	return coordinator.convert_civilian_to_worker(count)


func convert_worker_to_civilian(count: int = 1) -> bool:
	if coordinator == null:
		return false
	return coordinator.convert_worker_to_civilian(count)


func reassign_worker(from_job: String, to_job: String, count: int = 1) -> bool:
	if coordinator == null:
		return false
	return coordinator.reassign_worker(from_job, to_job, count)


func get_worker_allocations() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_worker_allocations()


func get_worker_morale() -> int:
	if coordinator == null:
		return 100
	return coordinator.get_worker_morale()


func get_worker_productivity() -> float:
	if coordinator == null:
		return 1.0
	return coordinator.get_worker_productivity()


func modify_worker_morale(delta: int) -> void:
	if coordinator != null:
		coordinator.modify_worker_morale(delta)


func get_building(building_id: String) -> RefCounted:
	if coordinator == null:
		return null
	return coordinator.get_building(building_id)


func get_buildings() -> Array:
	if coordinator == null:
		return []
	return coordinator.get_buildings()


func can_upgrade_building(building_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_upgrade_building(building_id)


func upgrade_building(building_id: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.upgrade_building(building_id)


func can_repair_structure(target: String, hp_amount: int) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_repair_structure(target, hp_amount)


func repair_structure(target: String, hp_amount: int) -> bool:
	if coordinator == null:
		return false
	return coordinator.repair_structure(target, hp_amount)


func can_start_construction(target_building_id: String, gold_cost: int, target_progress: int) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_start_construction(target_building_id, gold_cost, target_progress)


func start_construction(target_building_id: String, gold_cost: int = 50, target_progress: int = 100) -> bool:
	if coordinator == null:
		return false
	return coordinator.start_construction(target_building_id, gold_cost, target_progress)


func advance_construction(progress_delta: int) -> bool:
	if coordinator == null:
		return false
	return coordinator.advance_construction(progress_delta)


func cancel_construction() -> bool:
	if coordinator == null:
		return false
	return coordinator.cancel_construction()


func inspect_wave(custom_wave_num: int = -1) -> bool:
	if coordinator == null:
		return false
	return coordinator.inspect_wave(custom_wave_num)


func cancel_wave_preview() -> bool:
	if coordinator == null:
		return false
	return coordinator.cancel_wave_preview()


func start_battle(enable_tactical_sim: bool = true) -> bool:
	if coordinator == null:
		return false
	var ok: bool = coordinator.start_battle(enable_tactical_sim)
	if ok:
		_battle_step_index = 0
		_schedule_next_battle_step()
	return ok


func send_commander_command(command_type: String, target_group: String = "ALL", target_id: String = "", target_zone: String = "", target_enemy: String = "", target_entity: String = "") -> bool:
	if coordinator == null:
		return false
	var cmd := CommanderCommand.new(command_type, target_group, target_id, 0, target_zone, target_enemy, target_entity)
	return coordinator.send_commander_command(cmd)


func command_hold_position(source_id: String = "party_1") -> bool:
	return command_hold(source_id)


func command_focus(source_id: String = "party_1", enemy_target: String = "") -> bool:
	return command_focus_target(source_id, enemy_target)


# ==============================================================================
# PHASE 6D: COMMANDER COMMANDS CONVENIENCE METHODS
# ==============================================================================

func command_advance(source_id: String = "party_1", target_zone: String = "") -> bool:
	return send_commander_command(CommanderCommand.TYPE_ADVANCE, source_id, target_zone, target_zone)


func command_move(source_id: String = "party_1", target_zone: String = "") -> bool:
	return send_commander_command(CommanderCommand.TYPE_MOVE, source_id, target_zone, target_zone)


func command_hold(source_id: String = "party_1") -> bool:
	return send_commander_command(CommanderCommand.TYPE_HOLD_POSITION, source_id)


func command_retreat(source_id: String = "party_1") -> bool:
	return send_commander_command(CommanderCommand.TYPE_RETREAT, source_id)


func command_protect(source_id: String = "party_1", target: String = "WALL") -> bool:
	return send_commander_command(CommanderCommand.TYPE_PROTECT, source_id, target, "", "", target)


func command_focus_target(source_id: String = "party_1", enemy_target: String = "") -> bool:
	return send_commander_command(CommanderCommand.TYPE_FOCUS_TARGET, source_id, enemy_target, "", enemy_target)


func lookup_battle_monster_entity(entity_id: String) -> Dictionary:
	if coordinator == null:
		return {
			"found": false,
			"entity_id": entity_id.strip_edges(),
			"eligible_for_focus_target": false,
			"ineligible_reason": "NO_COORDINATOR",
			"lifecycle_status": "",
			"record": {}
		}
	return coordinator.lookup_battle_monster_entity(entity_id)


func command_focus_target_entity_id(source_id: String = "party_1", exact_entity_id: String = "") -> Dictionary:
	if coordinator == null:
		return {
			"ok": false,
			"entity_id": exact_entity_id.strip_edges(),
			"reason": "NO_COORDINATOR",
			"lifecycle_status": "",
			"record": {}
		}
	return coordinator.command_focus_target_entity_id(source_id, exact_entity_id)


func get_battle_monster_entities_summary() -> Dictionary:
	if coordinator == null:
		return GameStateSnapshot.create_empty_monster_entities_summary()
	return coordinator.get_battle_monster_entities_summary()


func get_battle_monster_entities_data() -> Array:
	if coordinator == null:
		return []
	return coordinator.get_battle_monster_entities_data()


func command_follow(source_id: String = "party_1", friendly_target: String = "") -> bool:
	return send_commander_command(CommanderCommand.TYPE_FOLLOW, source_id, friendly_target, "", "", friendly_target)


func get_last_commander_command() -> CommanderCommand:
	if coordinator == null:
		return null
	return coordinator.get_last_commander_command()


func get_command_history() -> Array:
	if coordinator == null:
		return []
	return coordinator.get_command_history()


func get_active_commander_intents() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_active_commander_intents()


func get_retreat_target_zone(current_zone: String) -> String:
	if coordinator == null:
		return "FORTRESS"
	return coordinator.get_retreat_target_zone(current_zone)


# ==============================================================================
# PHASE 6E: TACTICAL BATTLE & CASUALTY CONVENIENCE METHODS
# ==============================================================================

func get_battle_enemy_groups() -> Array:
	if coordinator == null:
		return []
	return coordinator.get_battle_enemy_groups()


func get_battle_zone_pressure(zone: String = "") -> Variant:
	if coordinator == null:
		return {} if zone.is_empty() else 0
	return coordinator.get_battle_zone_pressure(zone)


func get_accumulated_pressure(zone: String = "") -> Variant:
	if coordinator == null:
		return {} if zone.is_empty() else 0
	return coordinator.get_accumulated_pressure(zone)


func get_battle_casualties() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_battle_casualties()


func is_battle_finished() -> bool:
	if coordinator == null:
		return false
	return coordinator.is_battle_finished()


func is_battle_victory() -> bool:
	if coordinator == null:
		return false
	return coordinator.is_battle_victory()


func get_battle_heroes_killed() -> Array:
	if coordinator == null:
		return []
	return coordinator.get_battle_heroes_killed()


func toggle_pause() -> void:
	if coordinator == null:
		return
	if coordinator.is_battle_paused():
		resume_battle()
	else:
		pause_battle()


func pause_battle() -> bool:
	if coordinator == null:
		return false
	var ok: bool = coordinator.pause_battle()
	if ok and _battle_timer != null and _battle_timer.is_inside_tree():
		_battle_timer.paused = true
	return ok


func resume_battle() -> bool:
	if coordinator == null:
		return false
	var ok: bool = coordinator.resume_battle()
	if ok and _battle_timer != null and _battle_timer.is_inside_tree():
		_battle_timer.paused = false
		if _battle_timer.is_stopped() and coordinator.get_current_state().game_phase == "BATTLE":
			_schedule_next_battle_step()
	return ok


func toggle_battle_pause() -> bool:
	if coordinator == null:
		return false
	if coordinator.is_battle_paused():
		return resume_battle()
	else:
		return pause_battle()


func set_speed(speed: float) -> bool:
	if coordinator == null:
		return false
	var ok: bool = coordinator.set_battle_speed(speed)
	# Sesuaikan sisa waktu timer jika timer aktif
	if ok and _battle_timer != null and _battle_timer.is_inside_tree() and not _battle_timer.is_stopped() and not _battle_timer.paused:
		var base_delay: float = 1.0 / maxf(0.5, speed)
		_battle_timer.start(base_delay)
	return ok


func set_battle_speed(speed: float) -> bool:
	return set_speed(speed)


func step_simulation() -> bool:
	if coordinator == null:
		return false
	return coordinator.step_simulation()


func step_battle_tick() -> bool:
	return step_simulation()


func advance_simulation_time(delta_seconds: float) -> int:
	if coordinator == null:
		return 0
	return coordinator.advance_simulation_time(delta_seconds)


func get_battle_tick() -> int:
	if coordinator == null:
		return 0
	return coordinator.get_battle_tick()


func is_battle_paused() -> bool:
	if coordinator == null:
		return false
	return coordinator.is_battle_paused()


func get_battle_speed() -> float:
	if coordinator == null:
		return 1.0
	return coordinator.get_battle_speed()


func resolve_battle_immediately() -> Dictionary:
	if coordinator == null:
		return {}
	if _battle_timer != null and _battle_timer.is_inside_tree():
		_battle_timer.stop()
	return coordinator.execute_battle()


func proceed_from_result() -> bool:
	if coordinator == null:
		return false
	return coordinator.proceed_from_result()


# ==============================================================================
# PHASE 6C: BATTLEFIELD FORMATIONS, PLACEMENT & AURA DELEGATIONS
# ==============================================================================

func set_deployment_zone(composition_id: String, zone: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.set_deployment_zone(composition_id, zone)


func set_deployment_tactical_zone(composition_id: String, zone_index: int) -> bool:
	if coordinator == null:
		return false
	return coordinator.set_deployment_tactical_zone(composition_id, zone_index)


func set_deployment_formation(composition_id: String, formation: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.set_deployment_formation(composition_id, formation)


func set_party_zone(party_id: String, zone: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.set_party_zone(party_id, zone)


func set_party_tactical_zone(party_id: String, zone_index: int) -> bool:
	if coordinator == null:
		return false
	return coordinator.set_party_tactical_zone(party_id, zone_index)


func set_party_formation(party_id: String, formation: String) -> bool:
	if coordinator == null:
		return false
	return coordinator.set_party_formation(party_id, formation)


func get_active_battle_auras() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_active_battle_auras()


func apply_battle_chemistry_gain() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.apply_battle_chemistry_gain()


func restart_session() -> void:
	if coordinator == null:
		return
	if _battle_timer != null and _battle_timer.is_inside_tree():
		_battle_timer.stop()
	coordinator.restart_session()


# ==============================================================================
# BATTLE TIMER PACING
# ==============================================================================

func _schedule_next_battle_step() -> void:
	if coordinator == null or _battle_timer == null:
		return
	var snapshot: GameStateSnapshot = coordinator.get_current_state()
	if snapshot.game_phase != "BATTLE":
		if _battle_timer.is_inside_tree():
			_battle_timer.stop()
		return
		
	var speed: float = snapshot.battle_speed
	var delay: float = 1.0 / maxf(0.5, speed)
	_battle_timer.paused = snapshot.battle_paused
	if _battle_timer.is_inside_tree():
		_battle_timer.start(delay)


func _on_battle_timer_timeout() -> void:
	if coordinator == null:
		return
	var snapshot: GameStateSnapshot = coordinator.get_current_state()
	if snapshot.game_phase != "BATTLE":
		if _battle_timer != null and _battle_timer.is_inside_tree():
			_battle_timer.stop()
		return

	# Eksekusi tepat satu langkah simulasi kanonikal via coordinator
	var stepped: bool = coordinator.step_simulation()
	if not stepped:
		# Jika gagal step (misal karena jeda/pause atau state berubah), hentikan timer jika bukan pause
		if coordinator.is_battle_paused():
			return
		if _battle_timer != null and _battle_timer.is_inside_tree():
			_battle_timer.stop()
		return

	_battle_step_index = coordinator.get_battle_tick()
	battle_step_triggered.emit(_battle_step_index)

	# Selama fase tetap BATTLE, jadwalkan tick simulasi berikutnya (tidak auto-resolve execute_battle)
	var post_snapshot: GameStateSnapshot = coordinator.get_current_state()
	if post_snapshot.game_phase == "BATTLE":
		_schedule_next_battle_step()
	else:
		if _battle_timer != null and _battle_timer.is_inside_tree():
			_battle_timer.stop()


# ==============================================================================
# PHASE 7A RESOURCE AUTHORITY DELEGATION
# ==============================================================================

func get_resource(resource_id: String) -> int:
	if coordinator == null:
		return 0
	return coordinator.get_resource(resource_id)


func get_all_resources() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_all_resources()


func get_monster_cores() -> int:
	if coordinator == null:
		return 0
	return coordinator.get_monster_cores()


func get_monster_materials() -> int:
	if coordinator == null:
		return 0
	return coordinator.get_monster_materials()


func get_classified_monster_cores() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_classified_monster_cores()


func get_classified_monster_core(core_type: String) -> int:
	if coordinator == null:
		return 0
	return coordinator.get_classified_monster_core(core_type)


func get_monster_materials_by_id() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_monster_materials_by_id()


func get_monster_material_count(material_id: String) -> int:
	if coordinator == null:
		return 0
	return coordinator.get_monster_material_count(material_id)


func get_basic_materials() -> int:
	if coordinator == null:
		return 0
	return coordinator.get_basic_materials()


func get_rare_materials() -> int:
	if coordinator == null:
		return 0
	return coordinator.get_rare_materials()


func can_afford_resource(resource_id: String, amount: int) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_afford_resource(resource_id, amount)


func can_afford_resources(cost_dict: Dictionary) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_afford_resources(cost_dict)


func add_resource(resource_id: String, amount: int) -> bool:
	if coordinator == null:
		return false
	return coordinator.add_resource(resource_id, amount)


func add_resources(credit_dict: Dictionary) -> bool:
	if coordinator == null:
		return false
	return coordinator.add_resources(credit_dict)


func spend_resource(resource_id: String, amount: int) -> bool:
	if coordinator == null:
		return false
	return coordinator.spend_resource(resource_id, amount)


func spend_resources(cost_dict: Dictionary) -> bool:
	if coordinator == null:
		return false
	return coordinator.spend_resources(cost_dict)


# ==============================================================================
# PHASE 7B BATTLE REWARD SETTLEMENT & LOOT ENGINE DELEGATION
# ==============================================================================

func settle_battle_rewards(custom_result: Dictionary = {}) -> bool:
	if coordinator == null:
		return false
	return coordinator.settle_battle_rewards(custom_result)


func is_battle_result_settled(settlement_id: String = "") -> bool:
	if coordinator == null:
		return false
	return coordinator.is_battle_result_settled(settlement_id)


func get_last_battle_result() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_last_battle_result()


# ==============================================================================
# PHASE 7C EXPENSE NORMALIZATION & DEFICIT DELEGATION
# ==============================================================================

func has_economic_deficit() -> bool:
	if coordinator == null:
		return false
	return coordinator.has_economic_deficit()


func get_unpaid_upkeep_amount() -> int:
	if coordinator == null:
		return 0
	return coordinator.get_unpaid_upkeep_amount()


func get_last_upkeep_attempt() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_last_upkeep_attempt()


func get_upkeep_telemetry() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_upkeep_telemetry()


func process_cycle() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.process_cycle()


# ==============================================================================
# PHASE 7D MERCHANT & MATERIAL SUPPLY DELEGATION
# ==============================================================================

func get_merchant_inventory() -> Array:
	if coordinator == null:
		return []
	return coordinator.get_merchant_inventory()


func get_merchant_slot(slot_id: String) -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_merchant_slot(slot_id)


func get_merchant_state() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_merchant_state()


func can_purchase_merchant_item(slot_id: String, quantity: int = 1) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_purchase_merchant_item(slot_id, quantity)


func purchase_merchant_item(slot_id: String, quantity: int = 1) -> Dictionary:
	if coordinator == null:
		return {"success": false, "reason": "NO_COORDINATOR"}
	return coordinator.purchase_merchant_item(slot_id, quantity)


func refresh_merchant_stock(custom_seed: int = -1, custom_wave: int = -1) -> bool:
	if coordinator == null:
		return false
	return coordinator.refresh_merchant_stock(custom_seed, custom_wave)


func get_material_sell_price(resource_type: String) -> int:
	if coordinator == null:
		return 0
	return coordinator.get_material_sell_price(resource_type)


func can_sell_material(resource_type: String, quantity: int = 1) -> bool:
	if coordinator == null:
		return false
	return coordinator.can_sell_material(resource_type, quantity)


func sell_material(resource_type: String, quantity: int = 1) -> Dictionary:
	if coordinator == null:
		return {"success": false, "reason": "NO_COORDINATOR"}
	return coordinator.sell_material(resource_type, quantity)


func sell_all_material(resource_type: String) -> Dictionary:
	if coordinator == null:
		return {"success": false, "reason": "NO_COORDINATOR"}
	return coordinator.sell_all_material(resource_type)


func get_current_day() -> int:
	if coordinator == null:
		return 1
	return coordinator.get_current_day()


func get_days_until_wave() -> int:
	if coordinator == null:
		return 3
	return coordinator.get_days_until_wave()


func is_wave_arriving() -> bool:
	if coordinator == null:
		return false
	return coordinator.is_wave_arriving()


func get_wave_arrival_status() -> String:
	if coordinator == null:
		return "COUNTDOWN"
	return coordinator.get_wave_arrival_status()


func can_advance_day() -> bool:
	if coordinator == null:
		return false
	return coordinator.can_advance_day()


func next_day() -> Dictionary:
	if coordinator == null:
		return {"success": false, "reason": "NO_COORDINATOR"}
	return coordinator.next_day()


# ==============================================================================
# PHASE 7E FORTRESS & HERO PROGRESSION ECONOMY DELEGATION
# ==============================================================================

func get_fortress_level() -> int:
	if coordinator == null:
		return 1
	return coordinator.get_fortress_level()


func get_soldier_capacity() -> int:
	if coordinator == null:
		return 18
	return coordinator.get_soldier_capacity()


func get_worker_capacity() -> int:
	if coordinator == null:
		return 18
	return coordinator.get_worker_capacity()


func get_warehouse_capacity() -> int:
	if coordinator == null:
		return 100
	return coordinator.get_warehouse_capacity()


func get_warehouse_used_capacity() -> int:
	if coordinator == null:
		return 0
	return coordinator.get_warehouse_used_capacity()


func get_hero_roster_capacity() -> int:
	if coordinator == null:
		return 6
	return coordinator.get_hero_roster_capacity()


func get_training_exp_yield() -> int:
	if coordinator == null:
		return 40
	return coordinator.get_training_exp_yield()


func get_blacksmith_max_tier() -> int:
	if coordinator == null:
		return 1
	return coordinator.get_blacksmith_max_tier()


func get_progression_summary() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_progression_summary()


func get_building_upgrade_preview(building_id: String) -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_building_upgrade_preview(building_id)


func upgrade_building_with_result(building_id: String) -> Dictionary:
	if coordinator == null:
		return {"success": false, "reason": "NO_COORDINATOR"}
	return coordinator.upgrade_building_with_result(building_id)


func can_upgrade_fortress() -> bool:
	if coordinator == null:
		return false
	return coordinator.can_upgrade_fortress()


func upgrade_fortress() -> bool:
	if coordinator == null:
		return false
	return coordinator.upgrade_fortress()


func get_hero_ascension_preview(hero_id: String) -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_hero_ascension_preview(hero_id)


func ascend_hero_with_result(hero_id: String) -> Dictionary:
	if coordinator == null:
		return {"success": false, "reason": "NO_COORDINATOR"}
	return coordinator.ascend_hero_with_result(hero_id)


func get_next_wave_intel() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_next_wave_intel()


func get_wall_summary() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_wall_summary()


func repair_wall(hp_amount: int = 50) -> bool:
	if coordinator == null:
		return false
	return coordinator.repair_wall(hp_amount)


func get_defense_line_summary() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_defense_line_summary()


func repair_defense_line(hp_amount: int = 50) -> bool:
	if coordinator == null:
		return false
	return coordinator.repair_defense_line(hp_amount)


# ==============================================================================
# PHASE 8D: WAVE & HIDDEN STAGE DELEGATIONS
# ==============================================================================

func get_phase8d_wave_content(wave_num: int = -1, seed_val: int = -1, config: Dictionary = {}):
	if coordinator == null:
		return null
	return coordinator.get_phase8d_wave_content(wave_num, seed_val, config)


func get_hidden_stage_for_wave(wave_num: int = -1):
	if coordinator == null:
		return null
	return coordinator.get_hidden_stage_for_wave(wave_num)


func init_phase8d_battlefield(wave_num: int = -1, seed_val: int = -1, config: Dictionary = {}) -> Dictionary:
	if coordinator == null:
		return {"success": false, "reason": "NO_COORDINATOR"}
	return coordinator.init_phase8d_battlefield(wave_num, seed_val, config)


func get_wave_debug_telemetry() -> Dictionary:
	if coordinator == null:
		return {}
	return coordinator.get_wave_debug_telemetry()
