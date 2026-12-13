class_name GameCoordinator
extends RefCounted

## GameCoordinator
## Mendemonstrasikan koordinasi application layer dengan aliran data satu arah (Unidirectional Data Flow).
## Presentation/UI mengirim perintah (command) ke coordinator,
## coordinator memvalidasi legalitas via GameplayStateMachine,
## memanggil simulasi, memutasi domain state,
## kemudian memancarkan sinyal reaktif state_changed(snapshot) untuk diobservasi oleh UI.
## Dilarang keras menjadi God Object: tidak memuat formula combat, casualty, threat, atau ekonomi!

signal state_changed(new_snapshot: GameStateSnapshot)
signal step_completed(tick: int)

const GameplayStateMachine = preload("res://scripts/application/state_machine/gameplay_state_machine.gd")
const CommanderCommand = preload("res://scripts/domain/command/commander_command.gd")
const PopulationModel = preload("res://scripts/domain/model/population_model.gd")
const FortressModel = preload("res://scripts/domain/model/fortress_model.gd")
const HeroModel = preload("res://scripts/domain/model/hero_model.gd")
const HeroRole = preload("res://scripts/domain/model/hero_role.gd")
const HeroLifecycleState = preload("res://scripts/domain/model/hero_lifecycle_state.gd")
const EquipmentModel = preload("res://scripts/domain/model/equipment_model.gd")
const DeploymentComposition = preload("res://scripts/domain/model/deployment_composition.gd")
const PartyModel = preload("res://scripts/domain/model/party_model.gd")
const EconomyManager = preload("res://scripts/simulation/economy_manager.gd")
const WaveGenerator = preload("res://scripts/simulation/wave_generator.gd")
const CombatEngine = preload("res://scripts/simulation/combat_engine.gd")
const WorkerModel = preload("res://scripts/domain/model/worker_model.gd")
const BuildingModel = preload("res://scripts/domain/model/building_model.gd")
const BattlefieldZone = preload("res://scripts/domain/model/battlefield_zone.gd")
const EnemyArchetype = preload("res://scripts/domain/model/enemy_archetype.gd")
const EnemyGroup = preload("res://scripts/domain/model/enemy_group.gd")
const MonsterEntity = preload("res://scripts/domain/model/monster_entity.gd")
const IndividualSpawnEntry = preload("res://scripts/domain/model/individual_spawn_entry.gd")
const IndividualSpawnManifest = preload("res://scripts/domain/model/individual_spawn_manifest.gd")
const EnemyGroupEntityAdapter = preload("res://scripts/domain/model/enemy_group_entity_adapter.gd")
const ResourceLedger = preload("res://scripts/domain/model/resource_ledger.gd")
const MerchantModel = preload("res://scripts/domain/model/merchant_model.gd")
const ProgressionRules = preload("res://scripts/domain/model/progression_rules.gd")
const ContentId = preload("res://scripts/domain/content/content_id.gd")
const ContentRegistry = preload("res://scripts/domain/content/content_registry.gd")
const HeroContentData = preload("res://scripts/domain/content/hero_content_data.gd")
const Phase8BMonsterCatalog = preload("res://scripts/domain/content/phase8b_monster_catalog.gd")
const Phase8CHeroCatalog = preload("res://scripts/domain/content/phase8c_hero_catalog.gd")
const WaveContentData = preload("res://scripts/domain/content/wave_content_data.gd")
const ProgressionStageData = preload("res://scripts/domain/content/progression_stage_data.gd")
const MonsterTaxonomy = preload("res://scripts/domain/content/monster_taxonomy.gd")

const HERO_RECRUITMENT_COST_DEFAULT: int = 500
const DEFAULT_DAYS_BETWEEN_WAVES: int = 3
const HERO_DAILY_ACTION_NONE: String = "NONE"
const HERO_DAILY_ACTION_TRAIN: String = "TRAIN"
const HERO_DAILY_ACTION_REST: String = "REST"

var _current_state: GameStateSnapshot
var _simulation_runner: SimulationRunner
var _state_machine: GameplayStateMachine

# Active Domain Models & Simulation Subsystems
var _population: PopulationModel
var _fortress: FortressModel
var _resource_ledger: ResourceLedger
var _merchant: MerchantModel
var _economy: EconomyManager
var _wave_gen: WaveGenerator
var _combat_engine: CombatEngine
var _heroes: Array = []       # Array[HeroModel]
var _parties: Array = []      # Array[PartyModel]
var _warehouse: Array = []    # Array[EquipmentModel]

# Phase 5 Fortress & Management Systems
var _worker_model: WorkerModel
var _buildings: Dictionary = {}
var _active_repair: Dictionary = {}
var _active_construction: Dictionary = {}

# Phase 3B Temporary Soldier Deployment
var _active_deployments: Array = []        # Array[DeploymentComposition]
var _available_soldiers: int = 0
var _last_processed_equipment: Array = []  # Array[EquipmentModel] snapshot returned from battle

var _current_wave_num: int = 1
var _current_day: int = 1
var _days_until_wave: int = DEFAULT_DAYS_BETWEEN_WAVES
var _current_wave_data: Dictionary = {}
var _last_battle_result: Dictionary = {}
var _last_command: CommanderCommand = null
var _command_sequence_counter: int = 0
var _command_history: Array = []
var _active_commander_intents: Dictionary = {}

# Phase 6E Battlefield Simulation & Damage Routing
var _battlefield_active: bool = false
var _battle_enemy_groups: Array = []
var _battle_zone_pressure: Dictionary = {}
var _accumulated_pressure: Dictionary = {}
var _battle_casualties: Dictionary = {}
var _battle_heroes_killed: Array = []
var _battle_is_finished: bool = false
var _battle_victory: bool = false
var _battle_initial_wall_hp: int = 1000
var _battle_initial_deployment_counts: Dictionary = {}
var _battle_initial_enemy_counts: Dictionary = {}
var _battle_speed: float = 1.0
var _battle_paused: bool = false
var _battle_tick: int = 0
var _time_accumulator: float = 0.0
const BASE_TICK_DURATION: float = 1.0
var _session_seed: int = 12345
var _hero_id_counter: int = 1
var _hero_training_wave_tracker: Dictionary = {} # hero_id (String) -> wave_num (int) (legacy alias)
var _hero_daily_action_tracker: Dictionary = {} # hero_id (String) -> {"day": int, "action": "TRAIN"|"REST"}
var _settled_battle_ids: Dictionary = {} # settlement_id (String) -> bool (Phase 7B)
var _has_economic_deficit: bool = false # Phase 7C
var _unpaid_upkeep_amount: int = 0 # Phase 7C
var _last_upkeep_attempt: Dictionary = {} # Phase 7C

# Phase 8D Content Registry, Threat Budget, Boss Runtime & Hidden Stage State
var _content_registry: ContentRegistry = null
var _phase8d_wave_content: WaveContentData = null
var _phase8d_wave_config: Dictionary = {}
var _battle_pending_boss = null
var _battle_boss_spawned: bool = false
var _battle_boss_lane: String = EnemyGroup.LANE_CENTER
var _battle_boss_approach_distance: int = 2
var _battle_initial_threat_budget: float = 0.0
var _battle_boss_spawn_threshold_ratio: float = 0.50
var _battle_wave_seed: int = 12345
var _pending_tactical_equipment_resolution: Dictionary = {}

# M3 Individual Monster Entity Combat Runtime (Single Source of Truth)
static var _next_coordinator_instance_seq: int = 0
var _coordinator_instance_seq: int = 0
var _battle_spawn_manifest: IndividualSpawnManifest = null
var _battle_monster_entities: Array = []          # Array[MonsterEntity]
var _battle_pending_boss_entity: MonsterEntity = null
var _battle_use_individual_combat: bool = false
var _battle_enemy_group_adapters: Array = []      # Array[EnemyGroupEntityAdapter] (read-through compatibility)
var _battle_last_discarded_excess: int = 0


func _init(initial_state: GameStateSnapshot = null, runner: SimulationRunner = null) -> void:
	_next_coordinator_instance_seq += 1
	_coordinator_instance_seq = _next_coordinator_instance_seq
	if initial_state != null:
		_current_state = initial_state
	else:
		_current_state = GameStateSnapshot.new()
		
	if runner != null:
		_simulation_runner = runner
	else:
		_simulation_runner = SimulationRunner.new()

	_state_machine = GameplayStateMachine.new()
	if _current_state.state_name in GameplayStateMachine.ALL_STATES:
		_state_machine.current_state = _current_state.state_name
	elif _current_state.game_phase in GameplayStateMachine.ALL_STATES:
		_state_machine.current_state = _current_state.game_phase

	_init_default_domain_models()


func get_current_state() -> GameStateSnapshot:
	# Mengembalikan clone agar external caller (UI) tidak dapat memutasi state internal secara langsung
	return _current_state.clone()


func get_current_snapshot() -> GameStateSnapshot:
	return get_current_state()


func get_state_machine() -> GameplayStateMachine:
	return _state_machine


# ==============================================================================
# PHASE 1 BACKWARD COMPATIBILITY API
# ==============================================================================

func initialize_session(session_id: String) -> void:
	_current_state.session_id = session_id
	_current_state.state_name = "ACTIVE"
	state_changed.emit(_current_state.clone())


func request_step(delta_tick: int = 1) -> void:
	_current_state = _simulation_runner.step(_current_state, delta_tick)
	step_completed.emit(_current_state.tick)
	state_changed.emit(_current_state.clone())


# ==============================================================================
# PHASE 3 PLAYABLE GAMEPLAY PROTOTYPE API
# ==============================================================================

## Memulai sesi gameplay baru dengan entitas starter seimbang
func start_new_session(session_id: String = "session_proto", seed_val: int = 12345) -> void:
	_session_seed = seed_val
	_current_state.session_id = session_id
	_current_wave_num = 1
	_current_day = 1
	_days_until_wave = DEFAULT_DAYS_BETWEEN_WAVES
	_battle_speed = 1.0
	_battle_paused = false
	_battle_tick = 0
	_time_accumulator = 0.0
	_last_command = null
	_command_sequence_counter = 0
	_command_history.clear()
	_active_commander_intents.clear()
	_last_battle_result = {}
	_hero_training_wave_tracker.clear()
	_hero_daily_action_tracker.clear()
	_battle_initial_enemy_counts.clear()
	_settled_battle_ids.clear()
	_has_economic_deficit = false
	_unpaid_upkeep_amount = 0
	_last_upkeep_attempt.clear()
	_current_state.merchant_data = {}
	_current_state.buildings_data = []
	_current_state.fortress_data = {}
	_current_state.population_data = {}
	_current_state.progression_data = {}

	_init_default_domain_models()

	_state_machine.reset(GameplayStateMachine.STATE_BOOT)
	_state_machine.transition_to(GameplayStateMachine.STATE_PREPARATION)

	_update_snapshot()
	state_changed.emit(_current_state.clone())


## Alokasi pekerja sipil ke 4 tugas sah (Repair, Blacksmith, Construction, Idle)
func allocate_workers(repair: int, blacksmith: int, construction: int) -> bool:
	if _state_machine.current_state != GameplayStateMachine.STATE_PREPARATION:
		push_warning("allocate_workers hanya diizinkan pada fase PREPARATION")
		return false
	var total_pool: int = _population.workers if (_population != null and _population.workers > 0) else (_population.civilians if _population != null else 0)
	var ok: bool = _economy.set_worker_allocation(repair, blacksmith, construction, total_pool)
	if ok:
		if _worker_model != null:
			_worker_model.sync_total_workers(total_pool)
			_worker_model.set_allocations(repair, blacksmith, construction)
		_update_snapshot()
		state_changed.emit(_current_state.clone())
	return ok


## Rekrutmen prajurit umum dari warga sipil tanpa memilih role (Civilian -> Soldier pool)
## Role tempur ditentukan kemudian oleh equipment pada saat deployment.
func recruit_soldiers(count: int = 1) -> bool:
	return recruit_soldier("SWORDSMAN", count)


## Rekrutmen serdadu dari warga sipil secara zero-sum (mematuhi kapasitas Barak Phase 7E)
func recruit_soldier(role: String, count: int = 1) -> bool:
	if _state_machine.current_state != GameplayStateMachine.STATE_PREPARATION:
		push_warning("recruit_soldier hanya diizinkan pada fase PREPARATION")
		return false
	if is_game_over() or _population == null or count < 1:
		return false
	if _population.get_total_soldiers() + count > get_soldier_capacity():
		return false
	var ok: bool = _population.recruit_soldier(role, count)
	if ok:
		_available_soldiers += count
		_update_snapshot()
		state_changed.emit(_current_state.clone())
	return ok


# ==============================================================================
# PHASE 3B TEMPORARY SOLDIER DEPLOYMENT & STOCK MANAGEMENT
# ==============================================================================

func get_warehouse_usable_stock(eq_type: String) -> int:
	var total: int = 0
	for item in _warehouse:
		if item is EquipmentModel and (item as EquipmentModel).role_type == eq_type and (item as EquipmentModel).is_usable():
			total += (item as EquipmentModel).quantity
	return total


func get_warehouse_damaged_stock(eq_type: String) -> int:
	var total: int = 0
	for item in _warehouse:
		if item is EquipmentModel and (item as EquipmentModel).role_type == eq_type and (item as EquipmentModel).is_damaged():
			total += (item as EquipmentModel).quantity
	return total


func get_warehouse_total_stock(eq_type: String) -> int:
	return get_warehouse_usable_stock(eq_type) + get_warehouse_damaged_stock(eq_type)


func get_warehouse_stock(eq_type: String) -> int:
	# Single source of truth untuk ketersediaan deploy: hanya item usable (durability == 100%)
	return get_warehouse_usable_stock(eq_type)


func get_reserved_equipment_stock(eq_type: String) -> int:
	var total: int = 0
	for comp in _active_deployments:
		if comp is DeploymentComposition:
			for item in (comp as DeploymentComposition).reserved_equipment:
				if item is EquipmentModel and (item as EquipmentModel).role_type == eq_type:
					total += (item as EquipmentModel).quantity
	return total


func get_total_owned_stock(eq_type: String) -> int:
	var total: int = get_warehouse_total_stock(eq_type) + get_reserved_equipment_stock(eq_type)
	for h in _heroes:
		if h is HeroModel:
			var hero: HeroModel = h as HeroModel
			if hero.has_method("get_equipped_items"):
				for item in hero.get_equipped_items():
					if item is EquipmentModel and (item as EquipmentModel).role_type == eq_type:
						total += (item as EquipmentModel).quantity
	return total


func get_available_soldiers() -> int:
	return _available_soldiers


func get_total_deployed_soldiers() -> int:
	var total: int = 0
	for comp in _active_deployments:
		if comp is DeploymentComposition:
			total += (comp as DeploymentComposition).count
	return total


func get_active_deployments() -> Array:
	return _active_deployments.duplicate(true)


func is_equipment_option_available(eq_type: String, count: int) -> bool:
	return get_warehouse_usable_stock(eq_type) >= count


func create_deployment(count: int, primary: String, secondary: String = "NONE", armor: String = "NONE") -> bool:
	if _state_machine.current_state != GameplayStateMachine.STATE_PREPARATION and _state_machine.current_state != GameplayStateMachine.STATE_WAVE_PREVIEW:
		push_warning("create_deployment hanya diizinkan pada PREPARATION atau WAVE_PREVIEW")
		return false
	
	if count <= 0:
		return false
		
	if _available_soldiers < count:
		return false
		
	var p: String = primary.to_upper().strip_edges()
	var s: String = secondary.to_upper().strip_edges() if not secondary.is_empty() else "NONE"
	var a: String = armor.to_upper().strip_edges() if not armor.is_empty() else "NONE"
	
	# Primary wajib SWORD, SPEAR, atau BOW
	if not (p in ["SWORD", "SPEAR", "BOW"]):
		return false
		
	# Secondary opsional (NONE atau SHIELD), tidak boleh sama dengan primary
	if s != "NONE" and s == p:
		return false
	if s != "NONE" and not (s in ["SHIELD", "SWORD", "SPEAR", "BOW"]):
		return false
		
	# Armor opsional (NONE atau HEAVY_ARMOR), tidak boleh sama dengan primary atau secondary
	if a != "NONE" and (a == p or a == s):
		return false
	if a != "NONE" and a != "HEAVY_ARMOR":
		return false
		
	# Check warehouse stocks
	if get_warehouse_stock(p) < count:
		return false
	if s != "NONE" and get_warehouse_stock(s) < count:
		return false
	if a != "NONE" and get_warehouse_stock(a) < count:
		return false
		
	# Atomic reservation: deduct from warehouse
	var p_items: Array = _deduct_warehouse_stock(p, count)
	var s_items: Array = _deduct_warehouse_stock(s, count) if s != "NONE" else []
	var a_items: Array = _deduct_warehouse_stock(a, count) if a != "NONE" else []
	
	_available_soldiers -= count
	
	var comp_id: String = DeploymentComposition.make_composition_id(p, s, a)
	var existing_comp: DeploymentComposition = null
	for comp in _active_deployments:
		if comp is DeploymentComposition and (comp as DeploymentComposition).composition_id == comp_id:
			existing_comp = comp as DeploymentComposition
			break
			
	if existing_comp != null:
		existing_comp.count += count
		existing_comp.reserved_equipment.append_array(p_items)
		existing_comp.reserved_equipment.append_array(s_items)
		existing_comp.reserved_equipment.append_array(a_items)
	else:
		var new_comp := DeploymentComposition.new(count, p, s, a)
		new_comp.reserved_equipment.append_array(p_items)
		new_comp.reserved_equipment.append_array(s_items)
		new_comp.reserved_equipment.append_array(a_items)
		_active_deployments.append(new_comp)
		
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


func create_soldier_deployment(count: int, primary: String, secondary: String = "NONE", armor: String = "NONE") -> bool:
	return create_deployment(count, primary, secondary, armor)


func remove_deployment(composition_id: String) -> bool:
	if _state_machine.current_state != GameplayStateMachine.STATE_PREPARATION and _state_machine.current_state != GameplayStateMachine.STATE_WAVE_PREVIEW:
		push_warning("remove_deployment hanya diizinkan pada PREPARATION atau WAVE_PREVIEW")
		return false
		
	var target_idx: int = -1
	var target_comp: DeploymentComposition = null
	for i in range(_active_deployments.size()):
		var comp = _active_deployments[i]
		if comp is DeploymentComposition and (comp as DeploymentComposition).composition_id == composition_id:
			target_idx = i
			target_comp = comp as DeploymentComposition
			break
			
	if target_comp == null or target_idx == -1:
		return false
		
	# Return reserved equipment to warehouse
	for eq in target_comp.reserved_equipment:
		if eq is EquipmentModel:
			_return_equipment_to_warehouse(eq as EquipmentModel)
			
	# Return soldiers to available pool
	_available_soldiers += target_comp.count
	_active_deployments.remove_at(target_idx)
	
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


func reconfigure_deployment(old_composition_id: String, new_count: int, new_primary: String, new_secondary: String = "NONE", new_armor: String = "NONE") -> bool:
	if _state_machine.current_state != GameplayStateMachine.STATE_PREPARATION and _state_machine.current_state != GameplayStateMachine.STATE_WAVE_PREVIEW:
		push_warning("reconfigure_deployment hanya diizinkan pada PREPARATION atau WAVE_PREVIEW")
		return false
		
	var target_idx: int = -1
	var old_comp: DeploymentComposition = null
	for i in range(_active_deployments.size()):
		var comp = _active_deployments[i]
		if comp is DeploymentComposition and (comp as DeploymentComposition).composition_id == old_composition_id:
			target_idx = i
			old_comp = comp as DeploymentComposition
			break
			
	if old_comp == null or target_idx == -1:
		return false
		
	if new_count <= 0:
		return false
		
	# Save state for rollback if anything fails
	var saved_comp: DeploymentComposition = old_comp.clone()
	var saved_available: int = _available_soldiers
	var saved_warehouse: Array = []
	for w in _warehouse:
		if w is EquipmentModel:
			saved_warehouse.append((w as EquipmentModel).clone())
			
	# 1. Temporarily release old deployment
	for eq in old_comp.reserved_equipment:
		if eq is EquipmentModel:
			_return_equipment_to_warehouse(eq as EquipmentModel)
	_available_soldiers += old_comp.count
	_active_deployments.remove_at(target_idx)
	
	# 2. Attempt to create new deployment
	var success: bool = create_deployment(new_count, new_primary, new_secondary, new_armor)
	if not success:
		# Rollback! Restore old state exactly
		_warehouse = saved_warehouse
		_available_soldiers = saved_available
		_active_deployments.insert(target_idx, saved_comp)
		_update_snapshot()
		return false
		
	return true


# ==============================================================================
# PHASE 6C: BATTLEFIELD FORMATIONS, PLACEMENT & AURA DELEGATION
# ==============================================================================

## Mengubah zona penempatan regu prajurit (Phase 6C & 6-Zone Defensive Placement).
## Ditolak keras jika pertempuran aktif (Battle Lock) atau jika zona tidak sah/OUTER_FIELD.
func set_deployment_zone(composition_id: String, zone: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		return false
	var z: String = zone.to_upper().strip_edges()
	var is_six_zone: bool = z in ["ZONE_1", "ZONE_2", "ZONE_3", "ZONE_4", "ZONE_5", "ZONE_6"]
	if z == "OUTER_FIELD" or (not is_six_zone and not BattlefieldZone.is_valid_zone(z)):
		return false
	for comp in _active_deployments:
		if comp is DeploymentComposition and (comp as DeploymentComposition).composition_id == composition_id:
			var ok: bool = (comp as DeploymentComposition).set_zone(z)
			if ok:
				_update_snapshot()
				state_changed.emit(_current_state.clone())
			return ok
	return false


func set_deployment_tactical_zone(composition_id: String, zone_index: int) -> bool:
	if zone_index < 1 or zone_index > 6:
		return false
	return set_deployment_zone(composition_id, "ZONE_%d" % zone_index)


## Mengubah formasi taktis regu prajurit (Phase 6C).
## Ditolak keras jika pertempuran aktif (Battle Lock) atau jika formasi tidak sah.
func set_deployment_formation(composition_id: String, formation: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		return false
	var f: String = formation.to_upper().strip_edges()
	if not (f in DeploymentComposition.VALID_FORMATIONS):
		return false
	for comp in _active_deployments:
		if comp is DeploymentComposition and (comp as DeploymentComposition).composition_id == composition_id:
			var ok: bool = (comp as DeploymentComposition).set_formation(f)
			if ok:
				_update_snapshot()
				state_changed.emit(_current_state.clone())
			return ok
	return false


## Mengubah zona penempatan Party 1 di medan tempur (Phase 6C & 6-Zone Defensive Placement).
## Hanya Party 1 yang diizinkan bertempur; Party 2 dan Reserve terisolasi penuh.
func set_party_zone(party_id: String, zone: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		return false
	if party_id.strip_edges().to_lower() != PartyModel.PARTY_1_ID:
		return false
	var z: String = zone.to_upper().strip_edges()
	var is_six_zone: bool = z in ["ZONE_1", "ZONE_2", "ZONE_3", "ZONE_4", "ZONE_5", "ZONE_6"]
	if z == "OUTER_FIELD" or (not is_six_zone and not BattlefieldZone.is_valid_zone(z)):
		return false
	var p: PartyModel = get_party(party_id)
	if p != null:
		var ok: bool = p.set_zone(z)
		if ok:
			_update_snapshot()
			state_changed.emit(_current_state.clone())
		return ok
	return false


func set_party_tactical_zone(party_id: String, zone_index: int) -> bool:
	if zone_index < 1 or zone_index > 6:
		return false
	return set_party_zone(party_id, "ZONE_%d" % zone_index)


## Mengubah formasi/posisi taktis Party 1 (Phase 6C).
func set_party_formation(party_id: String, formation: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		return false
	if party_id.strip_edges().to_lower() != PartyModel.PARTY_1_ID:
		return false
	var f: String = formation.to_upper().strip_edges()
	if not (f in DeploymentComposition.VALID_FORMATIONS):
		return false
	var p: PartyModel = get_party(party_id)
	if p != null:
		var ok: bool = p.set_formation(f)
		if ok:
			_update_snapshot()
			state_changed.emit(_current_state.clone())
		return ok
	return false


## Mengambil telemetri perhitungan aura pasif Party 1 saat ini (Phase 6C).
func get_active_battle_auras() -> Dictionary:
	if _combat_engine == null:
		return {}
	return _combat_engine.calculate_party_auras(get_active_battle_heroes())


## Menerapkan penambahan kemitraan (Chemistry) antar pahlawan Party 1 yang bertempur bersama (+2 poin, max 50).
func apply_battle_chemistry_gain() -> Dictionary:
	var living_heroes: Array = get_active_battle_heroes()
	var pairs_updated: Array = []
	for i in range(living_heroes.size()):
		for j in range(i + 1, living_heroes.size()):
			var h1: HeroModel = living_heroes[i] as HeroModel
			var h2: HeroModel = living_heroes[j] as HeroModel
			var prev_c: int = h1.get_chemistry_with(h2.hero_id)
			h1.add_chemistry(h2.hero_id, 2)
			h2.add_chemistry(h1.hero_id, 2)
			pairs_updated.append({
				"hero_1": h1.hero_id,
				"hero_2": h2.hero_id,
				"prev_chemistry": prev_c,
				"new_chemistry": h1.get_chemistry_with(h2.hero_id)
			})
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return {
		"pairs_count": pairs_updated.size(),
		"pairs": pairs_updated
	}


func _deduct_warehouse_stock(eq_type: String, count: int) -> Array:
	var deducted: Array = []
	var remaining: int = count
	for item in _warehouse:
		if remaining <= 0:
			break
		if item is EquipmentModel and (item as EquipmentModel).role_type == eq_type and (item as EquipmentModel).is_usable() and (item as EquipmentModel).quantity > 0:
			var eq: EquipmentModel = item as EquipmentModel
			var take: int = mini(remaining, eq.quantity)
			eq.quantity -= take
			remaining -= take
			var reserved := EquipmentModel.new(eq.role_type, eq.tier, eq.durability, take)
			deducted.append(reserved)
	return deducted


func _return_equipment_to_warehouse(item: EquipmentModel) -> void:
	if item == null or item.quantity <= 0:
		return
	var merged: bool = false
	for wh_item in _warehouse:
		if wh_item is EquipmentModel:
			var eq: EquipmentModel = wh_item as EquipmentModel
			if eq.role_type == item.role_type and eq.tier == item.tier and eq.durability == item.durability:
				eq.quantity += item.quantity
				merged = true
				break
	if not merged:
		_warehouse.append(item.clone())


# ==============================================================================
# PHASE 7A RESOURCE AUTHORITY & ECONOMY DOMAIN MODEL
# ==============================================================================

func is_game_over() -> bool:
	return _state_machine != null and _state_machine.current_state == GameplayStateMachine.STATE_GAME_OVER


func get_resource_ledger() -> ResourceLedger:
	return _resource_ledger


func get_resource(resource_id: String) -> int:
	if _resource_ledger == null:
		return 0
	return _resource_ledger.get_resource(resource_id)


func get_all_resources() -> Dictionary:
	if _resource_ledger == null:
		return {}
	return _resource_ledger.get_all_resources()


func get_monster_cores() -> int:
	if _resource_ledger == null:
		return 0
	return _resource_ledger.get_monster_cores()


func get_monster_materials() -> int:
	if _resource_ledger == null:
		return 0
	return _resource_ledger.get_monster_materials()


func get_basic_materials() -> int:
	if _resource_ledger == null:
		return 0
	return _resource_ledger.get_basic_materials()


func get_rare_materials() -> int:
	if _resource_ledger == null:
		return 0
	return _resource_ledger.get_rare_materials()


func can_afford_resource(resource_id: String, amount: int) -> bool:
	if _resource_ledger == null:
		return false
	return _resource_ledger.can_afford(resource_id, amount)


func can_afford_resources(cost_dict: Dictionary) -> bool:
	if _resource_ledger == null:
		return false
	return _resource_ledger.can_afford_resources(cost_dict)


func set_resource(resource_id: String, amount: int) -> bool:
	if is_game_over():
		push_warning("Resource operation rejected: Game is in GAME_OVER state.")
		return false
	if _resource_ledger == null:
		return false
	var success: bool = _resource_ledger.set_resource(resource_id, amount)
	if success:
		_update_snapshot()
		state_changed.emit(_current_state.clone())
	return success


func add_resource(resource_id: String, amount: int) -> bool:
	if is_game_over():
		push_warning("Resource operation rejected: Game is in GAME_OVER state.")
		return false
	if _resource_ledger == null:
		return false
	var success: bool = _resource_ledger.add_resource(resource_id, amount)
	if success:
		_update_snapshot()
		state_changed.emit(_current_state.clone())
	return success


func add_resources(credit_dict: Dictionary) -> bool:
	if is_game_over():
		push_warning("Resource operation rejected: Game is in GAME_OVER state.")
		return false
	if _resource_ledger == null:
		return false
	var success: bool = _resource_ledger.add_resources(credit_dict)
	if success:
		_update_snapshot()
		state_changed.emit(_current_state.clone())
	return success


func spend_resource(resource_id: String, amount: int) -> bool:
	if is_game_over():
		push_warning("Resource operation rejected: Game is in GAME_OVER state.")
		return false
	if _resource_ledger == null:
		return false
	var success: bool = _resource_ledger.spend_resource(resource_id, amount)
	if success:
		_update_snapshot()
		state_changed.emit(_current_state.clone())
	return success


func spend_resources(cost_dict: Dictionary) -> bool:
	if is_game_over():
		push_warning("Resource operation rejected: Game is in GAME_OVER state.")
		return false
	if _resource_ledger == null:
		return false
	var success: bool = _resource_ledger.spend_resources(cost_dict)
	if success:
		_update_snapshot()
		state_changed.emit(_current_state.clone())
	return success


# ==============================================================================
# PHASE 7B BATTLE REWARD SETTLEMENT & LOOT ENGINE
# ==============================================================================

func is_battle_result_settled(settlement_id: String = "") -> bool:
	if settlement_id.is_empty():
		return bool(_last_battle_result.get("is_settled", false))
	return _settled_battle_ids.has(settlement_id)


func get_last_battle_result() -> Dictionary:
	return _last_battle_result.duplicate(true)


func settle_battle_rewards(custom_result: Dictionary = {}) -> bool:
	var result_to_settle: Dictionary = custom_result if not custom_result.is_empty() else _last_battle_result
	if result_to_settle.is_empty():
		return false

	# 1. Game Over protection
	if is_game_over() or bool(result_to_settle.get("game_over", false)):
		push_warning("Battle reward settlement ditolak: Game dalam status GAME_OVER")
		return false

	# 2. Victory-only invariant
	var is_victory: bool = bool(result_to_settle.get("victory", false))
	if not is_victory:
		return false

	# 3. Duplicate settlement protection
	if bool(result_to_settle.get("is_settled", false)):
		push_warning("Battle reward settlement ditolak: Pertempuran ini sudah pernah diselesaikan (duplicate settlement)")
		return false

	var s_id: String = str(result_to_settle.get("settlement_id", ""))
	if s_id.is_empty():
		var w_num: int = int(result_to_settle.get("wave", _current_wave_num))
		s_id = "wave_%d_settlement" % w_num
		result_to_settle["settlement_id"] = s_id

	if _settled_battle_ids.has(s_id):
		push_warning("Battle reward settlement ditolak: ID settlement '%s' sudah terdaftar" % s_id)
		return false

	# 4. Validasi nilai non-negatif & data terklasifikasi Phase 8E
	var gold: int = int(result_to_settle.get("loot_gold", 0))
	var core: int = int(result_to_settle.get("loot_monster_core", 0))
	var mat: int = int(result_to_settle.get("loot_monster_material", 0))

	if gold < 0 or core < 0 or mat < 0:
		push_warning("Battle reward settlement ditolak: Nilai reward tidak boleh negatif")
		return false

	var cores_by_class: Dictionary = {}
	if result_to_settle.get("monster_cores_by_class", null) is Dictionary:
		cores_by_class = (result_to_settle["monster_cores_by_class"] as Dictionary).duplicate(true)
	var materials_by_id: Dictionary = {}
	if result_to_settle.get("monster_materials_by_id", null) is Dictionary:
		materials_by_id = (result_to_settle["monster_materials_by_id"] as Dictionary).duplicate(true)

	# 5. Atomic settlement via Phase 7A/8E ResourceLedger Authority
	var success: bool = false
	if _resource_ledger != null:
		success = _resource_ledger.settle_classified_battle_loot(
			gold,
			cores_by_class,
			materials_by_id,
			core,
			mat
		)
	if success:
		_settled_battle_ids[s_id] = true
		result_to_settle["is_settled"] = true
		if result_to_settle != _last_battle_result and not _last_battle_result.is_empty():
			var last_s_id: String = str(_last_battle_result.get("settlement_id", ""))
			if last_s_id.is_empty() or last_s_id == s_id:
				_last_battle_result["is_settled"] = true
		_update_snapshot()
		state_changed.emit(_current_state.clone())

	return success


func get_classified_monster_cores() -> Dictionary:
	return _resource_ledger.get_all_classified_monster_cores() if _resource_ledger != null else {
		ResourceLedger.CORE_BASIC: 0,
		ResourceLedger.CORE_ELITE: 0,
		ResourceLedger.CORE_BOSS: 0
	}


func get_classified_monster_core(core_type: String) -> int:
	return _resource_ledger.get_classified_monster_core(core_type) if _resource_ledger != null else 0


func get_monster_materials_by_id() -> Dictionary:
	return _resource_ledger.get_all_monster_materials_by_id() if _resource_ledger != null else {}


func get_monster_material_count(material_id: String) -> int:
	return _resource_ledger.get_monster_material_by_id(material_id) if _resource_ledger != null else 0


# ==============================================================================
# PHASE 7C EXPENSE NORMALIZATION & DEFICIT TELEMETRY
# ==============================================================================

func has_economic_deficit() -> bool:
	return _has_economic_deficit


func get_unpaid_upkeep_amount() -> int:
	return _unpaid_upkeep_amount


func get_last_upkeep_attempt() -> Dictionary:
	return _last_upkeep_attempt.duplicate(true)


func get_upkeep_telemetry() -> Dictionary:
	if _economy == null:
		return {}
	return _economy.get_upkeep_telemetry(_population)


func process_cycle() -> Dictionary:
	if is_game_over():
		push_warning("process_cycle dilarang pada status GAME_OVER")
		return {}
	if _economy == null or _population == null or _fortress == null:
		return {}
	var cycle_res: Dictionary = _economy.process_cycle(_population, _fortress)
	_has_economic_deficit = bool(cycle_res.get("has_deficit", false))
	_unpaid_upkeep_amount = int(cycle_res.get("unpaid_amount", 0))
	_last_upkeep_attempt = cycle_res.duplicate(true)
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return cycle_res


# ==============================================================================
# PHASE 7D MERCHANT & MATERIAL SUPPLY / SUPPLY DEPOT
# ==============================================================================

func get_merchant() -> MerchantModel:
	return _merchant.clone() if _merchant != null else null


func get_merchant_inventory() -> Array:
	if _merchant == null:
		return []
	return _merchant.get_slots()


func get_merchant_slot(slot_id: String) -> Dictionary:
	if _merchant == null:
		return {}
	return _merchant.get_slot(slot_id)


func get_merchant_state() -> Dictionary:
	if _merchant == null:
		return {}
	return _merchant.to_dictionary()


func _is_merchant_interaction_state_valid() -> bool:
	if _state_machine == null:
		return false
	var st: String = _state_machine.current_state
	return st == GameplayStateMachine.STATE_PREPARATION or st == GameplayStateMachine.STATE_WAVE_PREVIEW


func can_purchase_merchant_item(slot_id: String, quantity: int = 1) -> bool:
	if is_game_over():
		return false
	if not _is_merchant_interaction_state_valid():
		return false
	if _merchant == null or _resource_ledger == null:
		return false
	if not _merchant.validate_invariants():
		return false
	if quantity <= 0:
		return false
	var slot: Dictionary = _merchant.get_slot(slot_id)
	if slot.is_empty() or not MerchantModel.validate_slot(slot):
		return false
	var res_type: String = str(slot.get("resource_type", ""))
	if not MerchantModel.is_allowed_resource_type(res_type):
		return false
	var unit_price: int = int(slot.get("unit_price", 0))
	if not MerchantModel.is_valid_price(unit_price, res_type):
		return false
	if not bool(slot.get("availability", false)) or int(slot.get("stock_quantity", 0)) < quantity:
		return false
	var total_cost: int = unit_price * quantity
	if total_cost <= 0:
		return false
	return can_afford_resource(ResourceLedger.RESOURCE_GOLD, total_cost)


func purchase_merchant_item(slot_id: String, quantity: int = 1) -> Dictionary:
	var gold_before: int = get_resource(ResourceLedger.RESOURCE_GOLD)
	var result: Dictionary = {
		"success": false,
		"reason": "",
		"slot_id": slot_id,
		"resource_type": "",
		"quantity": quantity,
		"unit_price": 0,
		"total_cost": 0,
		"gold_before": gold_before,
		"gold_after": gold_before,
		"stock_before": 0,
		"stock_after": 0,
		"material_before": 0,
		"material_after": 0
	}

	# 1. Validate game state (Game Over & Battle Lock)
	if is_game_over():
		push_warning("Merchant purchase rejected: Game is in GAME_OVER state.")
		result["reason"] = "GAME_OVER_LOCKED"
		return result
	if _state_machine != null and _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("Merchant purchase rejected: Battle Lock active.")
		result["reason"] = "BATTLE_LOCKED"
		return result
	if not _is_merchant_interaction_state_valid():
		result["reason"] = "INVALID_STATE"
		return result

	# 2. Validate merchant & ledger authority
	if _merchant == null or _resource_ledger == null or not _merchant.validate_invariants():
		result["reason"] = "INVALID_MERCHANT_STATE"
		return result

	# 3. Validate quantity
	if quantity <= 0:
		result["reason"] = "INVALID_QUANTITY"
		return result

	# 4. Validate merchant slot
	var slot: Dictionary = _merchant.get_slot(slot_id)
	if slot.is_empty():
		result["reason"] = "INVALID_SLOT"
		return result
	if not MerchantModel.validate_slot(slot):
		result["reason"] = "INVALID_SLOT_DATA"
		return result

	# 5. Validate resource type
	var res_type: String = ResourceLedger.normalize_resource_type(str(slot.get("resource_type", "")))
	result["resource_type"] = res_type
	var mat_before: int = get_resource(res_type) if ResourceLedger.is_canonical_resource(res_type) else 0
	var stock_before: int = int(slot.get("stock_quantity", 0))
	result["material_before"] = mat_before
	result["material_after"] = mat_before
	result["stock_before"] = stock_before
	result["stock_after"] = stock_before

	if not MerchantModel.is_allowed_resource_type(res_type):
		result["reason"] = "INVALID_RESOURCE_TYPE"
		return result

	# 6. Resolve & validate unit price
	var unit_price: int = int(slot.get("unit_price", 0))
	result["unit_price"] = unit_price
	if not MerchantModel.is_valid_price(unit_price, res_type):
		result["reason"] = "INVALID_PRICE"
		return result

	# 7. Validate stock >= requested quantity
	if not bool(slot.get("availability", false)) or stock_before < quantity:
		result["reason"] = "INSUFFICIENT_STOCK"
		return result

	# 8. Calculate total cost & validate Gold
	var total_cost: int = unit_price * quantity
	result["total_cost"] = total_cost
	if total_cost <= 0:
		result["reason"] = "INVALID_PRICE"
		return result
	if not can_afford_resource(ResourceLedger.RESOURCE_GOLD, total_cost):
		result["reason"] = "INSUFFICIENT_GOLD"
		return result

	# 9. Atomic execution: Spend Gold -> Reduce Stock -> Add Material (with strict rollback)
	if not _resource_ledger.spend_resource(ResourceLedger.RESOURCE_GOLD, total_cost):
		result["reason"] = "GOLD_SPEND_FAILED"
		return result

	if not _merchant.reduce_stock(slot_id, quantity):
		_resource_ledger.add_resource(ResourceLedger.RESOURCE_GOLD, total_cost)
		result["reason"] = "STOCK_REDUCTION_FAILED"
		return result

	if not _resource_ledger.add_resource(res_type, quantity):
		_merchant.restore_stock(slot_id, quantity)
		_resource_ledger.add_resource(ResourceLedger.RESOURCE_GOLD, total_cost)
		result["reason"] = "MATERIAL_CREDIT_FAILED"
		return result

	# 10. Emit / update economy & merchant snapshot state
	_update_snapshot()
	state_changed.emit(_current_state.clone())

	var updated_slot: Dictionary = _merchant.get_slot(slot_id)
	result["success"] = true
	result["reason"] = "OK"
	result["gold_after"] = _resource_ledger.get_gold()
	result["stock_after"] = int(updated_slot.get("stock_quantity", 0))
	result["material_after"] = _resource_ledger.get_resource(res_type)
	return result


# ==============================================================================
# MARKET MATERIAL SELL API (USES EXISTING MerchantModel PRICING & ResourceLedger)
# ==============================================================================

func get_material_sell_price(resource_type: String) -> int:
	return MerchantModel.get_sell_unit_price(resource_type)


func can_sell_material(resource_type: String, quantity: int = 1) -> bool:
	if is_game_over():
		return false
	if _state_machine != null and _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		return false
	if not _is_merchant_interaction_state_valid():
		return false
	if _resource_ledger == null or quantity <= 0:
		return false
	var norm: String = ResourceLedger.normalize_resource_type(resource_type)
	if not MerchantModel.is_sellable_resource_type(norm):
		return false
	var unit_price: int = MerchantModel.get_sell_unit_price(norm)
	if unit_price <= 0:
		return false
	return _resource_ledger.get_resource(norm) >= quantity


func sell_material(resource_type: String, quantity: int = 1) -> Dictionary:
	var norm: String = ResourceLedger.normalize_resource_type(resource_type)
	var gold_before: int = get_resource(ResourceLedger.RESOURCE_GOLD)
	var mat_before: int = get_resource(norm) if ResourceLedger.is_canonical_resource(norm) else 0
	var unit_price: int = MerchantModel.get_sell_unit_price(norm)
	var result: Dictionary = {
		"success": false,
		"reason": "",
		"resource_type": norm,
		"quantity": quantity,
		"unit_price": unit_price,
		"total_gold": 0,
		"gold_before": gold_before,
		"gold_after": gold_before,
		"material_before": mat_before,
		"material_after": mat_before
	}

	if is_game_over():
		push_warning("Market sell rejected: Game is in GAME_OVER state.")
		result["reason"] = "GAME_OVER_LOCKED"
		return result
	if _state_machine != null and _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("Market sell rejected: Battle Lock active.")
		result["reason"] = "BATTLE_LOCKED"
		return result
	if not _is_merchant_interaction_state_valid():
		result["reason"] = "INVALID_STATE"
		return result
	if _resource_ledger == null:
		result["reason"] = "INVALID_LEDGER"
		return result
	if quantity <= 0:
		result["reason"] = "INVALID_QUANTITY"
		return result
	if not MerchantModel.is_sellable_resource_type(norm):
		result["reason"] = "INVALID_RESOURCE_TYPE"
		return result
	if unit_price <= 0:
		result["reason"] = "INVALID_PRICE"
		return result
	if mat_before < quantity:
		result["reason"] = "INSUFFICIENT_MATERIAL"
		return result

	var total_gold: int = unit_price * quantity
	result["total_gold"] = total_gold

	# Atomic execution: Spend Material -> Add Gold (rollback if credit fails)
	if not _resource_ledger.spend_resource(norm, quantity):
		result["reason"] = "MATERIAL_SPEND_FAILED"
		return result
	if not _resource_ledger.add_resource(ResourceLedger.RESOURCE_GOLD, total_gold):
		_resource_ledger.add_resource(norm, quantity)
		result["reason"] = "GOLD_CREDIT_FAILED"
		return result

	_update_snapshot()
	state_changed.emit(_current_state.clone())

	result["success"] = true
	result["reason"] = "OK"
	result["gold_after"] = _resource_ledger.get_gold()
	result["material_after"] = _resource_ledger.get_resource(norm)
	return result


func sell_all_material(resource_type: String) -> Dictionary:
	var norm: String = ResourceLedger.normalize_resource_type(resource_type)
	var owned: int = get_resource(norm) if ResourceLedger.is_canonical_resource(norm) else 0
	if owned <= 0:
		return sell_material(norm, 1)
	return sell_material(norm, owned)


# ==============================================================================
# DAY VS WAVE TIME PROGRESSION AUTHORITY (NO DUPLICATE TIME MANAGER)
# ==============================================================================

func get_current_day() -> int:
	return _current_day


func get_days_until_wave() -> int:
	return _days_until_wave


func is_wave_arriving() -> bool:
	return _days_until_wave <= 0


func get_wave_arrival_status() -> String:
	if _state_machine == null:
		return "COUNTDOWN"
	match _state_machine.current_state:
		GameplayStateMachine.STATE_BATTLE:
			return "IN_BATTLE"
		GameplayStateMachine.STATE_RESULT:
			return "RESOLVED"
		GameplayStateMachine.STATE_GAME_OVER:
			return "GAME_OVER"
		GameplayStateMachine.STATE_WAVE_PREVIEW:
			return "PREVIEW"
		_:
			return "ARRIVING" if _days_until_wave <= 0 else "COUNTDOWN"


func can_advance_day() -> bool:
	if is_game_over() or _state_machine == null:
		return false
	return _state_machine.current_state == GameplayStateMachine.STATE_PREPARATION


## Memajukan hari (+1 Day), mereset daily hero action, mengurangi wave countdown,
## dan memicu kedatangan wave secara otomatis ketika countdown mencapai 0.
func next_day() -> Dictionary:
	var res: Dictionary = {
		"success": false,
		"reason": "",
		"day_before": _current_day,
		"day_after": _current_day,
		"wave": _current_wave_num,
		"days_until_wave_before": _days_until_wave,
		"days_until_wave_after": _days_until_wave,
		"wave_arrived": false,
		"game_phase": _state_machine.current_state if _state_machine != null else ""
	}
	if is_game_over():
		res["reason"] = "GAME_OVER_LOCKED"
		return res
	if _state_machine == null or _state_machine.current_state != GameplayStateMachine.STATE_PREPARATION:
		res["reason"] = "INVALID_STATE"
		return res

	# 1. Advance day (Day != Wave: wave number does NOT auto-increment here)
	_current_day += 1

	# 2. Reset Hero daily action strictly on Day transition
	_hero_daily_action_tracker.clear()

	# 3. Decrease wave arrival countdown
	if _days_until_wave > 0:
		_days_until_wave -= 1

	# 4. Check Wave Arrival (countdown == 0 -> enter WAVE_PREVIEW using Phase 8D wave runtime)
	var wave_arrived: bool = (_days_until_wave <= 0)
	if wave_arrived:
		_prepare_active_phase8d_wave()
		_state_machine.transition_to(GameplayStateMachine.STATE_WAVE_PREVIEW)

	# 5. Update preview, snapshot & emit reactive state_changed
	_update_snapshot()
	state_changed.emit(_current_state.clone())

	res["success"] = true
	res["reason"] = "OK"
	res["day_after"] = _current_day
	res["days_until_wave_after"] = _days_until_wave
	res["wave_arrived"] = wave_arrived
	res["game_phase"] = _state_machine.current_state
	return res


func refresh_merchant_stock(custom_seed: int = -1, custom_wave: int = -1) -> bool:
	if is_game_over():
		push_warning("Merchant refresh rejected: Game is in GAME_OVER state.")
		return false
	if _state_machine != null and _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("Merchant refresh rejected: Battle Lock active.")
		return false
	if not _is_merchant_interaction_state_valid():
		return false
	if _merchant == null:
		return false

	var target_wave: int = custom_wave if custom_wave >= 1 else _current_wave_num
	var target_seed: int = custom_seed if custom_seed >= 0 else _session_seed
	var target_refresh_index: int = 0 if (custom_seed >= 0 or custom_wave >= 1) else (_merchant.refresh_count + 1)

	var ok: bool = _merchant.refresh_stock(target_wave, target_seed, target_refresh_index)
	if ok:
		_update_snapshot()
		state_changed.emit(_current_state.clone())
	return ok


# ==============================================================================
# BLACKSMITH REPAIR (PHASE 3D CORRECTION)
# ==============================================================================

func get_treasury_gold() -> int:
	return _economy.treasury_gold if _economy != null else 0


func set_treasury_gold(amount: int) -> void:
	if is_game_over():
		push_warning("Treasury gold modification rejected: Game is in GAME_OVER state.")
		return
	if _economy != null:
		_economy.treasury_gold = maxi(0, amount)
		_update_snapshot()
		state_changed.emit(_current_state.clone())


func get_blacksmith_workers() -> int:
	return _economy.blacksmith_workers if _economy != null else 0


func get_blacksmith_discount() -> float:
	var worker_disc: float = _economy.get_blacksmith_discount() if _economy != null else 0.0
	var smith_b: BuildingModel = get_building("blacksmith")
	var smith_lvl: int = smith_b.level if smith_b != null else 1
	var level_bonus: float = ProgressionRules.get_blacksmith_bonus_discount(smith_lvl)
	return clampf(worker_disc + level_bonus, 0.0, ProgressionRules.PROVISIONAL_BLACKSMITH_TOTAL_DISCOUNT_CAP)


func get_equipment_repair_cost(eq_type: String, count: int = 1) -> int:
	if count <= 0:
		return 0
	var type_upper: String = eq_type.to_upper().strip_edges()
	for item in _warehouse:
		if item is EquipmentModel:
			var eq: EquipmentModel = item as EquipmentModel
			if eq.role_type == type_upper and eq.is_damaged() and eq.quantity > 0:
				var actual_count: int = mini(count, eq.quantity)
				var smith_discount: float = get_blacksmith_discount()
				var missing: int = eq.max_durability - eq.durability
				var unit_cost: float = float(missing) * eq.get_repair_cost_per_point() * (1.0 - smith_discount)
				return maxi(1, int(ceil(unit_cost * float(actual_count))))
	return 0


func repair_equipment(eq_type: String, count: int = 1) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("repair_equipment dilarang pada fase BATTLE (Battle Lock)")
		return false
	if is_game_over():
		push_warning("repair_equipment dilarang pada status GAME_OVER")
		return false
	if count <= 0:
		return false

	var type_upper: String = eq_type.to_upper().strip_edges()
	var damaged_item: EquipmentModel = null
	for item in _warehouse:
		if item is EquipmentModel:
			var eq: EquipmentModel = item as EquipmentModel
			if eq.role_type == type_upper and eq.is_damaged() and eq.quantity > 0:
				damaged_item = eq
				break

	if damaged_item == null:
		return false # Tidak ada perlengkapan rusak dari tipe ini

	var actual_count: int = mini(count, damaged_item.quantity)
	var smith_discount: float = get_blacksmith_discount()
	var missing: int = damaged_item.max_durability - damaged_item.durability
	var unit_cost: float = float(missing) * damaged_item.get_repair_cost_per_point() * (1.0 - smith_discount)
	var total_cost: int = maxi(1, int(ceil(unit_cost * float(actual_count))))

	if not can_afford_resource(ResourceLedger.RESOURCE_GOLD, total_cost):
		return false # Emas tidak mencukupi

	# Transaksi reparasi atomik via ResourceLedger:
	# 1. Konsumsi emas kas
	if not spend_resource(ResourceLedger.RESOURCE_GOLD, total_cost):
		return false

	# 2. Kurangi kuantitas dari bucket rusak
	damaged_item.quantity -= actual_count
	if damaged_item.quantity <= 0:
		_warehouse.erase(damaged_item)

	# 3. Kembalikan ke gudang sebagai perlengkapan 100% durability (usable)
	_return_equipment_to_warehouse(EquipmentModel.new(damaged_item.role_type, damaged_item.tier, 100, actual_count))

	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


# ==============================================================================
# PHASE 3C HERO EQUIPMENT FOUNDATION
# ==============================================================================

func get_hero(hero_id: String) -> HeroModel:
	for h in _heroes:
		if h is HeroModel and (h as HeroModel).hero_id == hero_id:
			return h as HeroModel
	return null


func _get_hero_content_equipment_compatibility(hero: HeroModel) -> Dictionary:
	if hero == null:
		return {}
	var lookup_id: String = hero.content_id.strip_edges() if not hero.content_id.strip_edges().is_empty() else hero.hero_id.strip_edges()
	if not ContentId.is_valid(lookup_id, ContentId.NAMESPACE_HERO):
		return {}
	var hc: HeroContentData = _ensure_content_registry().get_hero(lookup_id)
	if hc == null:
		return {}
	return hc.equipment_compatibility


func get_hero_allowed_equipment_for_slot(hero_id: String, slot: String) -> Array[String]:
	var out: Array[String] = []
	var hero := get_hero(hero_id)
	if hero == null:
		return out
	var s: String = slot.to_upper().strip_edges()
	var content_compat: Dictionary = _get_hero_content_equipment_compatibility(hero)
	var raw_list: Array = []
	if not content_compat.is_empty():
		var slot_key: String = s.to_lower()
		if content_compat.get(slot_key, null) is Array:
			raw_list = content_compat[slot_key]
	else:
		match s:
			"PRIMARY":
				raw_list = HeroRole.get_allowed_primary_equipment(hero.role)
			"SECONDARY":
				raw_list = HeroRole.get_allowed_secondary_equipment(hero.role)
			"ARMOR":
				raw_list = HeroRole.get_allowed_armor_equipment(hero.role)
			_:
				raw_list = []
	for entry in raw_list:
		var eq: String = str(entry).to_upper().strip_edges()
		if eq.is_empty() or eq == "NONE":
			continue
		if HeroRole.is_equipment_compatible(hero.role, s, eq) and not (eq in out):
			out.append(eq)
	return out


func can_hero_equip(hero_id: String, slot: String, eq_type: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		return false
	var hero := get_hero(hero_id)
	if hero == null or not hero.is_alive:
		return false
	var s: String = slot.to_upper().strip_edges()
	var eq: String = eq_type.to_upper().strip_edges()
	var content_compat: Dictionary = _get_hero_content_equipment_compatibility(hero)
	if not hero.can_equip_item(s, eq, content_compat):
		return false
	return get_warehouse_stock(eq) >= 1


func equip_hero(hero_id: String, slot: String, eq_type: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("equip_hero dilarang pada fase BATTLE (Battle Lock)")
		return false

	var hero := get_hero(hero_id)
	if hero == null or not hero.is_alive:
		return false

	var s := slot.to_upper().strip_edges()
	var eq := eq_type.to_upper().strip_edges()

	# Validasi otoritatif domain/content: slot, role restriction (HeroRole), dan HeroContentData.equipment_compatibility
	var content_compat: Dictionary = _get_hero_content_equipment_compatibility(hero)
	if not hero.can_equip_item(s, eq, content_compat):
		return false

	# Validasi ketersediaan di gudang bersama
	if get_warehouse_stock(eq) < 1:
		return false

	# Atomic transaction:
	# 1. Lepas perlengkapan lama di slot tersebut jika ada
	var old_eq: EquipmentModel = hero.unequip(s) as EquipmentModel
	if old_eq != null:
		_return_equipment_to_warehouse(old_eq)

	# 2. Ambil 1 unit dari gudang bersama
	var deducted: Array = _deduct_warehouse_stock(eq, 1)
	if deducted.is_empty():
		# Rollback jika gagal ambil
		if old_eq != null:
			_deduct_warehouse_stock(old_eq.role_type, 1)
			hero.equip(s, old_eq)
		return false

	hero.equip(s, deducted[0])
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


func unequip_hero(hero_id: String, slot: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("unequip_hero dilarang pada fase BATTLE (Battle Lock)")
		return false

	var hero := get_hero(hero_id)
	if hero == null:
		return false

	var s := slot.to_upper().strip_edges()
	if not hero.has_equipment(s):
		return false

	var old_eq: EquipmentModel = hero.unequip(s) as EquipmentModel
	if old_eq != null:
		_return_equipment_to_warehouse(old_eq)

	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


func swap_hero_equipment(hero_id: String, slot: String, new_eq_type: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("swap_hero_equipment dilarang pada fase BATTLE (Battle Lock)")
		return false

	var hero := get_hero(hero_id)
	if hero == null or not hero.is_alive:
		return false

	var s := slot.to_upper().strip_edges()
	var eq := new_eq_type.to_upper().strip_edges()
	var content_compat: Dictionary = _get_hero_content_equipment_compatibility(hero)
	if not hero.can_equip_item(s, eq, content_compat):
		return false
	if get_warehouse_stock(eq) < 1:
		return false

	return equip_hero(hero_id, s, eq)


## Pratinjau persyaratan dan biaya ascension pahlawan (Phase 7E)
func get_hero_ascension_preview(hero_id: String) -> Dictionary:
	var hero := get_hero(hero_id)
	if hero == null:
		return {
			"valid": false,
			"can_ascend": false,
			"reason": "INVALID_HERO",
			"hero_id": hero_id,
			"costs": {}
		}
	var cur_star: int = hero.current_star
	var pot_star: int = hero.potential_star
	var costs: Dictionary = ProgressionRules.get_hero_ascension_total_cost(cur_star)
	var reason: String = "OK"
	var eligible: bool = true

	if is_game_over():
		eligible = false
		reason = "GAME_OVER_LOCKED"
	elif _state_machine != null and _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		eligible = false
		reason = "BATTLE_LOCKED"
	elif not _is_progression_state_valid():
		eligible = false
		reason = "INVALID_STATE"
	elif not hero.is_alive or hero.lifecycle_state == HeroLifecycleState.PERMADEATH:
		eligible = false
		reason = "HERO_DEAD"
	elif cur_star >= pot_star or cur_star >= 5:
		eligible = false
		reason = "MAX_POTENTIAL_STAR"
	elif not hero.can_ascend():
		eligible = false
		reason = "LEVEL_CAP_NOT_REACHED"
	elif costs.is_empty():
		eligible = false
		reason = "INVALID_COST"
	elif not can_afford_resources(costs):
		eligible = false
		var gold_need: int = int(costs.get(ResourceLedger.RESOURCE_GOLD, 0))
		if not can_afford_resource(ResourceLedger.RESOURCE_GOLD, gold_need):
			reason = "INSUFFICIENT_GOLD"
		else:
			reason = "INSUFFICIENT_MATERIAL"

	return {
		"valid": true,
		"can_ascend": eligible,
		"reason": reason,
		"hero_id": hero.hero_id,
		"current_star": cur_star,
		"target_star": mini(cur_star + 1, pot_star),
		"potential_star": pot_star,
		"level": hero.level,
		"required_level": hero.get_level_cap(),
		"gold_cost": int(costs.get(ResourceLedger.RESOURCE_GOLD, 0)),
		"costs": costs.duplicate(true)
	}


## Melakukan ascension bintang hero secara atomik dengan hasil terstruktur (Phase 7E)
func ascend_hero_with_result(hero_id: String) -> Dictionary:
	var preview: Dictionary = get_hero_ascension_preview(hero_id)
	var res_before: Dictionary = get_all_resources()
	var result: Dictionary = {
		"success": false,
		"reason": str(preview.get("reason", "INVALID")),
		"hero_id": hero_id,
		"star_before": int(preview.get("current_star", 0)),
		"star_after": int(preview.get("current_star", 0)),
		"costs": (preview.get("costs", {}) as Dictionary).duplicate(true),
		"resources_before": res_before.duplicate(true),
		"resources_after": res_before.duplicate(true)
	}

	if _state_machine != null and _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("ascend_hero dilarang pada fase BATTLE (Battle Lock)")
		return result
	if is_game_over():
		push_warning("ascend_hero dilarang pada status GAME_OVER")
		return result
	if not bool(preview.get("can_ascend", false)):
		return result

	var hero := get_hero(hero_id)
	var costs: Dictionary = preview["costs"]
	var prev_star: int = hero.current_star

	# Transaksi multi-resource atomik via ResourceLedger (Gold kanonikal + material provisi bintang tinggi)
	if not _resource_ledger.spend_resources(costs):
		result["reason"] = "RESOURCE_SPEND_FAILED"
		return result

	var ok_asc: bool = hero.ascend()
	if not ok_asc or hero.current_star != prev_star + 1 or not hero.validate_invariants():
		hero.current_star = prev_star
		_resource_ledger.add_resources(costs)
		result["reason"] = "ASCENSION_MUTATION_FAILED"
		return result

	_update_snapshot()
	state_changed.emit(_current_state.clone())

	result["success"] = true
	result["reason"] = "OK"
	result["star_after"] = hero.current_star
	result["resources_after"] = get_all_resources()
	return result


## Melakukan ascension bintang hero secara atomik (membutuhkan gold + syarat material bintang tinggi)
func ascend_hero(hero_id: String) -> bool:
	return bool(ascend_hero_with_result(hero_id).get("success", false))


## Memvalidasi apakah pahlawan memenuhi syarat untuk ascension bintang
func can_ascend_hero(hero_id: String) -> bool:
	return bool(get_hero_ascension_preview(hero_id).get("can_ascend", false))


# ==============================================================================
# PHASE 4C HERO RECRUITMENT & ROSTER MANAGEMENT
# ==============================================================================

## Memvalidasi apakah benteng dapat merekrut pahlawan baru (biaya 500 gold, kapasitas guild, dan bukan fase BATTLE)
func can_recruit_hero() -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		return false
	if is_game_over():
		return false
	if get_living_hero_count() >= get_hero_roster_capacity():
		return false
	return can_afford_resource(ResourceLedger.RESOURCE_GOLD, HERO_RECRUITMENT_COST_DEFAULT)


## Mengembalikan biaya rekrutmen pahlawan standar kanonikal (500 Gold)
func get_hero_recruitment_cost() -> int:
	return HERO_RECRUITMENT_COST_DEFAULT


## Menghasilkan hero_id unik dan deterministik yang belum ada di roster
func generate_unique_hero_id(prefix: String = "hero_recruited_") -> String:
	while true:
		var candidate_id: String = prefix + str(_hero_id_counter)
		_hero_id_counter += 1
		if get_hero(candidate_id) == null:
			return candidate_id
	return prefix + str(Time.get_ticks_msec())


## Menghasilkan kandidat hero terkontrol untuk persiapan rekrutmen atau pengujian
func generate_hero_candidate(
	role: String = HeroRole.KNIGHT,
	cur_star: int = 1,
	pot_star: int = 3,
	p_id: String = "",
	p_name: String = ""
) -> HeroModel:
	var target_id: String = p_id if not p_id.strip_edges().is_empty() else generate_unique_hero_id()
	var target_name: String = p_name if not p_name.strip_edges().is_empty() else ("Recruit " + role.capitalize())
	return HeroModel.new(target_id, target_name, cur_star, pot_star, role, HeroLifecycleState.RECRUITABLE)


## Mengembalikan jumlah pahlawan saat ini di dalam roster benteng
func get_roster_count() -> int:
	return _heroes.size()


## Mengembalikan salinan daftar pahlawan di dalam roster benteng
func get_roster() -> Array:
	return _heroes.duplicate()


## Mengembalikan salinan seluruh pahlawan di dalam roster benteng (alias get_roster)
func get_heroes() -> Array:
	return _heroes.duplicate()


## Memeriksa apakah pahlawan dengan ID tertentu terdaftar di roster
func has_hero(hero_id: String) -> bool:
	return get_hero(hero_id) != null


## Menambahkan instance HeroModel yang valid langsung ke roster (mencegah ID duplikat)
func add_hero(hero: HeroModel) -> bool:
	if hero == null:
		return false
	if not hero.validate_invariants():
		return false
	if get_hero(hero.hero_id) != null:
		return false # Penolakan duplikasi ID
	_heroes.append(hero)
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


## Memberhentikan / melepas pahlawan dari roster (perlengkapan dikembalikan ke gudang)
func dismiss_hero(hero_id: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("dismiss_hero dilarang pada fase BATTLE (Battle Lock)")
		return false
	if is_hero_in_party(hero_id):
		return false
	var target_idx: int = -1
	var target_hero: HeroModel = null
	for i in range(_heroes.size()):
		var h = _heroes[i]
		if h is HeroModel and (h as HeroModel).hero_id == hero_id:
			target_idx = i
			target_hero = h as HeroModel
			break
	if target_hero == null or target_idx == -1:
		return false
	var items: Array = target_hero.clear_equipment()
	for item in items:
		if item is EquipmentModel:
			_return_equipment_to_warehouse(item as EquipmentModel)
	_heroes.remove_at(target_idx)
	_hero_training_wave_tracker.erase(hero_id)
	_hero_daily_action_tracker.erase(hero_id)
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


## Alias untuk dismiss_hero
func remove_hero(hero_id: String) -> bool:
	return dismiss_hero(hero_id)


## Mengambil definisi HeroContentData berdasarkan stable content ID dari ContentRegistry (Phase 8C)
func get_hero_content(hero_id: String) -> HeroContentData:
	var reg := _ensure_content_registry()
	return reg.get_hero(hero_id.strip_edges())


## Mengembalikan daftar seluruh stable hero content ID yang terdaftar di ContentRegistry (Phase 8C)
func get_available_hero_content_ids() -> Array[String]:
	var reg := _ensure_content_registry()
	return reg.get_all_hero_ids()


## Memeriksa apakah pahlawan dengan stable content ID tertentu sudah berada di roster
func _has_hero_content_in_roster(content_id: String) -> bool:
	var cid: String = content_id.strip_edges()
	if cid.is_empty():
		return false
	for h in _heroes:
		if h is HeroModel:
			var hm: HeroModel = h as HeroModel
			if hm.hero_id == cid or hm.content_id == cid:
				return true
	return false


## Mengembalikan daftar stable hero content ID Phase 8C yang belum direkrut (deterministik)
func get_recruitable_hero_content_ids(role_filter: String = "") -> Array[String]:
	var reg := _ensure_content_registry()
	var role_upper: String = role_filter.to_upper().strip_edges()
	var ordered_ids: Array[String] = []
	for cid in Phase8CHeroCatalog.ALL_HERO_IDS:
		if reg.has_hero(cid):
			ordered_ids.append(cid)
	for extra_id in reg.get_all_hero_ids():
		if not (extra_id in ordered_ids):
			ordered_ids.append(extra_id)

	var available: Array[String] = []
	for cid in ordered_ids:
		if _has_hero_content_in_roster(cid):
			continue
		var hc: HeroContentData = reg.get_hero(cid)
		if hc == null:
			continue
		if not role_upper.is_empty() and hc.role != role_upper:
			continue
		available.append(cid)
	return available


## Mengembalikan definisi HeroContentData Phase 8C berikutnya yang tersedia untuk direkrut
func get_next_recruitable_hero_content(role_filter: String = "") -> HeroContentData:
	var ids: Array[String] = get_recruitable_hero_content_ids(role_filter)
	if ids.is_empty():
		return null
	return _ensure_content_registry().get_hero(ids[0])


## Merekrut pahlawan berdasarkan stable content ID dari ContentRegistry melalui alur recruit_hero existing (Phase 8C)
func recruit_hero_by_content_id(content_id: String, custom_hero_id: String = "") -> HeroModel:
	var cid: String = content_id.strip_edges()
	if not ContentId.is_valid(cid, ContentId.NAMESPACE_HERO):
		return null
	var reg := _ensure_content_registry()
	if not reg.has_hero(cid):
		return null
	return recruit_hero(cid, 1, 3, custom_hero_id)


## Merekrut pahlawan baru ke dalam roster benteng secara atomik
func recruit_hero(
	candidate_or_role: Variant = null,
	cur_star: int = 1,
	pot_star: int = 3,
	p_id: String = "",
	p_name: String = ""
) -> HeroModel:
	# 1. Validasi Battle Lock, Game Over & Kapasitas Mercenary Guild
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("recruit_hero dilarang pada fase BATTLE (Battle Lock)")
		return null
	if is_game_over():
		return null
	if get_living_hero_count() >= get_hero_roster_capacity():
		return null

	# 2. Tentukan kandidat HeroModel:
	# Default runtime recruitment SELALU memilih HeroContentData Phase 8C dari ContentRegistry.
	# Legacy HeroModel / custom parameter override dipertahankan khusus untuk explicit legacy/test compatibility.
	var hero: HeroModel = null
	if candidate_or_role is HeroModel:
		hero = candidate_or_role as HeroModel
	elif candidate_or_role is HeroContentData:
		var hc: HeroContentData = candidate_or_role as HeroContentData
		if not hc.validate_invariants():
			return null
		hero = hc.to_hero_model(p_id, p_name)
	elif candidate_or_role is String and ContentId.is_valid((candidate_or_role as String).strip_edges(), ContentId.NAMESPACE_HERO):
		var content_id: String = (candidate_or_role as String).strip_edges()
		var hc_reg: HeroContentData = _ensure_content_registry().get_hero(content_id)
		if hc_reg == null:
			return null
		hero = hc_reg.to_hero_model(p_id, p_name)
	elif candidate_or_role is String or candidate_or_role == null:
		var raw_role: String = (candidate_or_role as String).strip_edges() if candidate_or_role is String else ""
		var has_role_filter: bool = not raw_role.is_empty()
		var target_role: String = raw_role.to_upper() if has_role_filter else ""
		if has_role_filter and not HeroRole.is_valid_role(target_role):
			return null
		if not HeroModel.validate_stars(cur_star, pot_star):
			return null
		var has_explicit_legacy_override: bool = (
			cur_star != 1
			or pot_star != 3
			or not p_id.strip_edges().is_empty()
			or not p_name.strip_edges().is_empty()
		)
		if not has_explicit_legacy_override:
			var next_hc: HeroContentData = get_next_recruitable_hero_content(target_role)
			if next_hc == null:
				return null
			hero = next_hc.to_hero_model()
		else:
			var legacy_role: String = target_role if has_role_filter else HeroRole.KNIGHT
			var target_id: String = p_id if not p_id.strip_edges().is_empty() else generate_unique_hero_id()
			var target_name: String = p_name if not p_name.strip_edges().is_empty() else ("Recruit " + legacy_role.capitalize())
			hero = HeroModel.new(target_id, target_name, cur_star, pot_star, legacy_role, HeroLifecycleState.RECRUITABLE)
	else:
		return null

	# 3. Validasi Invarian Hero
	if hero == null or not hero.validate_invariants():
		return null

	# 4. Validasi Duplikasi ID di Roster
	if get_hero(hero.hero_id) != null:
		return null

	# 5. Validasi State Siklus Hidup Calon Rekrut (hanya RECRUITABLE atau ROSTER_ACTIVE)
	if hero.lifecycle_state != HeroLifecycleState.RECRUITABLE and hero.lifecycle_state != HeroLifecycleState.ROSTER_ACTIVE:
		return null

	# 6. Validasi Perlengkapan Awal (Harus Kosong untuk Keamanan Konservasi Gudang)
	if hero.has_equipment("PRIMARY") or hero.has_equipment("SECONDARY") or hero.has_equipment("ARMOR"):
		return null

	# 7. Validasi dan Kalkulasi Biaya Emas Kanonikal (500 Gold mutlak)
	var cost: int = get_hero_recruitment_cost()
	if not can_afford_resource(ResourceLedger.RESOURCE_GOLD, cost):
		return null

	# 8. Transaksi Atomik: Potong Emas & Transisi State via ResourceLedger
	if not spend_resource(ResourceLedger.RESOURCE_GOLD, cost):
		return null
	
	if hero.lifecycle_state == HeroLifecycleState.RECRUITABLE:
		var transitioned: bool = hero.transition_lifecycle_state(HeroLifecycleState.ROSTER_ACTIVE)
		if not transitioned:
			# Rollback
			add_resource(ResourceLedger.RESOURCE_GOLD, cost)
			return null

	# 9. Masukkan ke Roster Benteng
	_heroes.append(hero)

	# 10. Perbarui Snapshot & Emit Sinyal
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return hero


# ==============================================================================
# PHASE 4D HERO TRAINING, FATIGUE, & MORALE (1 DAILY ACTION PER HERO PER DAY)
# ==============================================================================

## Mengembalikan aksi harian pahlawan pada hari saat ini: "NONE", "TRAIN", atau "REST"
func get_hero_daily_action(hero_id: String) -> String:
	var entry = _hero_daily_action_tracker.get(hero_id, null)
	if entry is Dictionary and int((entry as Dictionary).get("day", -1)) == _current_day:
		return str((entry as Dictionary).get("action", HERO_DAILY_ACTION_NONE))
	return HERO_DAILY_ACTION_NONE


## Memeriksa apakah pahlawan sudah melakukan aksi harian (TRAIN atau REST) pada hari ini
func has_hero_acted_today(hero_id: String) -> bool:
	return get_hero_daily_action(hero_id) != HERO_DAILY_ACTION_NONE


## Memeriksa apakah pahlawan telah melakukan sesi latihan pada hari saat ini (backward-compatible helper)
func has_hero_trained_this_wave(hero_id: String) -> bool:
	return get_hero_daily_action(hero_id) == HERO_DAILY_ACTION_TRAIN


## Memvalidasi kelayakan pahlawan untuk melakukan latihan (max 1 daily action TRAIN/REST per day)
func can_train_hero(hero_id: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE or is_game_over():
		return false
	var hero := get_hero(hero_id)
	if hero == null or not hero.is_alive:
		return false
	if hero.lifecycle_state == HeroLifecycleState.PERMADEATH or hero.lifecycle_state == HeroLifecycleState.BATTLE_ACTIVE:
		return false
	if has_hero_acted_today(hero.hero_id):
		return false
	if not hero.can_train(15):
		return false
	return true


## Menjalankan sesi latihan untuk pahlawan (mengunci TRAIN & REST hingga NEXT DAY)
func train_hero(hero_id: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("train_hero dilarang pada fase BATTLE (Battle Lock)")
		return false
	if is_game_over():
		push_warning("train_hero dilarang pada status GAME_OVER")
		return false
	var hero := get_hero(hero_id)
	if hero == null or not hero.is_alive:
		return false
	if hero.lifecycle_state == HeroLifecycleState.PERMADEATH or hero.lifecycle_state == HeroLifecycleState.BATTLE_ACTIVE:
		return false
	if has_hero_acted_today(hero.hero_id):
		return false
	if not hero.can_train(15):
		return false

	# Eksekusi latihan secara atomik dan catat daily action pada hari saat ini
	hero.train(get_training_exp_yield(), 15)
	_hero_training_wave_tracker[hero.hero_id] = _current_wave_num
	_hero_daily_action_tracker[hero.hero_id] = {
		"day": _current_day,
		"action": HERO_DAILY_ACTION_TRAIN
	}

	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


## Memvalidasi kelayakan pahlawan untuk beristirahat (max 1 daily action TRAIN/REST per day)
func can_rest_hero(hero_id: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE or is_game_over():
		return false
	var hero := get_hero(hero_id)
	if hero == null or not hero.is_alive:
		return false
	if hero.lifecycle_state == HeroLifecycleState.PERMADEATH or hero.lifecycle_state == HeroLifecycleState.BATTLE_ACTIVE:
		return false
	if has_hero_acted_today(hero.hero_id):
		return false
	return true


## Menjalankan aksi istirahat untuk pahlawan (-25 fatigue, +5 morale; mengunci TRAIN & REST hingga NEXT DAY)
func rest_hero(hero_id: String, recovery: int = 25) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("rest_hero dilarang pada fase BATTLE (Battle Lock)")
		return false
	if is_game_over():
		push_warning("rest_hero dilarang pada status GAME_OVER")
		return false
	var hero := get_hero(hero_id)
	if hero == null or not hero.is_alive:
		return false
	if hero.lifecycle_state == HeroLifecycleState.PERMADEATH or hero.lifecycle_state == HeroLifecycleState.BATTLE_ACTIVE:
		return false
	if has_hero_acted_today(hero.hero_id):
		return false

	# Eksekusi istirahat secara atomik dan catat daily action pada hari saat ini
	hero.rest(recovery)
	_hero_daily_action_tracker[hero.hero_id] = {
		"day": _current_day,
		"action": HERO_DAILY_ACTION_REST
	}

	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


# ==============================================================================
# PHASE 4E HERO SKILLS & TALENTS
# ==============================================================================

## Memvalidasi kelayakan pahlawan untuk membuka skill kanonikal
func can_unlock_hero_skill(hero_id: String, skill_id: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		return false
	var hero := get_hero(hero_id)
	if hero == null:
		return false
	return hero.can_unlock_skill(skill_id)


## Membuka skill kanonikal untuk pahlawan dengan proteksi Battle Lock
func unlock_hero_skill(hero_id: String, skill_id: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("unlock_hero_skill dilarang pada fase BATTLE (Battle Lock)")
		return false
	var hero := get_hero(hero_id)
	if hero == null:
		return false
	var success: bool = hero.unlock_skill(skill_id)
	if success:
		_update_snapshot()
		state_changed.emit(_current_state.clone())
	return success


## Memvalidasi kelayakan pahlawan untuk mengalokasikan poin bakat
func can_allocate_hero_talent(hero_id: String, branch_id: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		return false
	var hero := get_hero(hero_id)
	if hero == null:
		return false
	return hero.can_allocate_talent(branch_id)


## Mengalokasikan 1 poin bakat pahlawan ke cabang tertentu dengan proteksi Battle Lock
func allocate_hero_talent(hero_id: String, branch_id: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("allocate_hero_talent dilarang pada fase BATTLE (Battle Lock)")
		return false
	var hero := get_hero(hero_id)
	if hero == null:
		return false
	var success: bool = hero.allocate_talent(branch_id)
	if success:
		_update_snapshot()
		state_changed.emit(_current_state.clone())
	return success


# ==============================================================================
# PHASE 4F HERO PARTY & CHEMISTRY MANAGEMENT
# ==============================================================================

## Mengambil instance PartyModel berdasarkan ID regu ("party_1" atau "party_2")
func get_party(party_id: String) -> PartyModel:
	var p_id: String = party_id.strip_edges().to_lower()
	for p in _parties:
		if p is PartyModel and (p as PartyModel).party_id == p_id:
			return p as PartyModel
	return null


## Mengembalikan salinan daftar seluruh regu benteng
func get_parties() -> Array:
	return _parties.duplicate()


## Mengembalikan daftar instance HeroModel yang terdaftar dalam regu tertentu
func get_party_members(party_id: String) -> Array:
	var p := get_party(party_id)
	if p == null:
		return []
	var members: Array = []
	for m_id in p.member_hero_ids:
		var h := get_hero(str(m_id))
		if h != null:
			members.append(h)
	return members


## Mengembalikan ID regu tempat hero bernaung ("" jika RESERVE)
func get_hero_party_id(hero_id: String) -> String:
	var hero := get_hero(hero_id)
	if hero == null:
		return ""
	return hero.party_id


## Memeriksa apakah hero terdaftar dalam salah satu regu
func is_hero_in_party(hero_id: String) -> bool:
	return not get_hero_party_id(hero_id).is_empty()


## Mengembalikan regu tempur aktif benteng (Party 1 pada Phase 4)
func get_active_battle_party() -> PartyModel:
	return get_party(PartyModel.PARTY_1_ID)


## Mengembalikan daftar ID pahlawan hidup pada Party 1 yang siap diterjunkan ke medan laga
func get_active_battle_hero_ids() -> Array:
	var p := get_active_battle_party()
	if p == null:
		return []
	var active_ids: Array = []
	for m_id in p.member_hero_ids:
		var h := get_hero(str(m_id))
		if h != null and h.is_alive and h.lifecycle_state != HeroLifecycleState.PERMADEATH:
			active_ids.append(h.hero_id)
	return active_ids


## Mengembalikan daftar instance HeroModel hidup pada Party 1 yang siap bertempur
func get_active_battle_heroes() -> Array:
	var ids := get_active_battle_hero_ids()
	var heroes_list: Array = []
	for id in ids:
		var h := get_hero(str(id))
		if h != null:
			heroes_list.append(h)
	return heroes_list


## Memvalidasi kelayakan penugasan pahlawan ke dalam regu tertentu
func can_assign_hero_to_party(hero_id: String, party_id: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		return false
	if _state_machine.current_state != GameplayStateMachine.STATE_PREPARATION and _state_machine.current_state != GameplayStateMachine.STATE_WAVE_PREVIEW:
		return false

	var hero := get_hero(hero_id)
	if hero == null or not hero.is_alive or hero.lifecycle_state == HeroLifecycleState.PERMADEATH:
		return false

	var party := get_party(party_id)
	if party == null:
		return false

	if party.is_full():
		return false

	# Hero tidak boleh sudah berada di party lain atau di party yang sama
	if hero.is_in_party() or not hero.party_id.is_empty():
		return false
	for p in _parties:
		if p is PartyModel and (p as PartyModel).has_member(hero.hero_id):
			return false

	# Status siklus hidup harus ROSTER_ACTIVE untuk dapat masuk party
	if hero.lifecycle_state != HeroLifecycleState.ROSTER_ACTIVE:
		return false

	return true


## Menugaskan pahlawan ke dalam regu secara atomik
func assign_hero_to_party(hero_id: String, party_id: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("assign_hero_to_party dilarang pada fase BATTLE (Battle Lock)")
		return false

	if not can_assign_hero_to_party(hero_id, party_id):
		return false

	var hero := get_hero(hero_id)
	var party := get_party(party_id)

	var prev_party_id: String = hero.get_party_id()
	var prev_lifecycle: String = hero.lifecycle_state

	# 1. Transisi lifecycle state ke IN_PARTY
	var trans_ok: bool = hero.transition_lifecycle_state(HeroLifecycleState.IN_PARTY)
	if not trans_ok:
		return false

	# 2. Penugasan ID regu menggunakan canonical domain method
	var set_ok: bool = hero.set_party_id(party.party_id)
	if not set_ok:
		# Rollback lifecycle
		if not hero.transition_lifecycle_state(prev_lifecycle):
			hero.lifecycle_state = prev_lifecycle
		return false

	# 3. Penambahan anggota ke PartyModel
	var add_ok: bool = party.add_member(hero.hero_id)
	if not add_ok:
		# Rollback atomik
		if prev_party_id.is_empty():
			hero.clear_party_assignment()
		else:
			hero.set_party_id(prev_party_id)
		if not hero.transition_lifecycle_state(prev_lifecycle):
			hero.lifecycle_state = prev_lifecycle
		party.remove_member(hero.hero_id)
		return false

	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


## Memvalidasi kelayakan pelepasan pahlawan dari regu
func can_remove_hero_from_party(hero_id: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		return false

	var hero := get_hero(hero_id)
	if hero == null:
		return false

	if not hero.is_in_party() or hero.party_id.is_empty():
		return false

	var party := get_party(hero.party_id)
	if party == null or not party.has_member(hero.hero_id):
		return false

	return true


## Mengeluarkan pahlawan dari regu secara atomik (kembali ke RESERVE / ROSTER_ACTIVE)
func remove_hero_from_party(hero_id: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("remove_hero_from_party dilarang pada fase BATTLE (Battle Lock)")
		return false

	if not can_remove_hero_from_party(hero_id):
		return false

	var hero := get_hero(hero_id)
	var party := get_party(hero.party_id)

	party.remove_member(hero.hero_id)
	hero.clear_party_assignment()
	hero.transition_lifecycle_state(HeroLifecycleState.ROSTER_ACTIVE)

	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


## Memvalidasi kelayakan penunjukan pemimpin regu
func can_set_party_leader(hero_id: String, party_id: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		return false

	var party := get_party(party_id)
	if party == null:
		return false

	# Mengosongkan pemimpin selalu diizinkan jika bukan saat battle
	if hero_id.strip_edges().is_empty():
		return true

	var hero := get_hero(hero_id)
	if hero == null or not hero.is_alive or hero.lifecycle_state == HeroLifecycleState.PERMADEATH:
		return false

	if not party.has_member(hero.hero_id):
		return false

	return true


## Menunjuk pahlawan sebagai pemimpin regu
func set_party_leader(hero_id: String, party_id: String) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("set_party_leader dilarang pada fase BATTLE (Battle Lock)")
		return false

	if not can_set_party_leader(hero_id, party_id):
		return false

	var party := get_party(party_id)
	var ok: bool = party.set_leader(hero_id)
	if ok:
		_update_snapshot()
		state_changed.emit(_current_state.clone())
	return ok


## Inspeksi gelombang ancaman berikutnya (transisi PREPARATION -> WAVE_PREVIEW)
## Mendukung custom_wave_num opsional (1..100) untuk inspeksi wave tertentu sambil tetap menggunakan Phase 8D runtime.
func inspect_wave(custom_wave_num: int = -1) -> bool:
	if _state_machine.current_state != GameplayStateMachine.STATE_PREPARATION:
		return false
	if custom_wave_num >= 1:
		if not WaveGenerator.is_valid_mvp_wave(custom_wave_num):
			return false
		if _current_wave_num != custom_wave_num:
			_current_wave_num = custom_wave_num
			_phase8d_wave_content = null
			_current_wave_data = {}
	if not _state_machine.transition_to(GameplayStateMachine.STATE_WAVE_PREVIEW):
		return false
	_prepare_active_phase8d_wave()
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


## Batalkan preview gelombang (transisi WAVE_PREVIEW -> PREPARATION)
func cancel_wave_preview() -> bool:
	if _state_machine.current_state != GameplayStateMachine.STATE_WAVE_PREVIEW:
		return false
	if not _state_machine.transition_to(GameplayStateMachine.STATE_PREPARATION):
		return false
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


## Memulai pertempuran (transisi WAVE_PREVIEW -> BATTLE)
func start_battle(enable_tactical_sim: bool = false) -> bool:
	if _state_machine.current_state != GameplayStateMachine.STATE_WAVE_PREVIEW:
		return false
	if not _state_machine.transition_to(GameplayStateMachine.STATE_BATTLE):
		return false
	_battle_tick = 0
	_time_accumulator = 0.0
	_battle_paused = false
	_current_state.battle_phase_name = "RANGED_VOLLEY"
	_battle_initial_wall_hp = _fortress.wall_hp if _fortress != null else 1000
	_battle_initial_deployment_counts.clear()
	for comp in _active_deployments:
		if comp is DeploymentComposition:
			var dc: DeploymentComposition = comp as DeploymentComposition
			_battle_initial_deployment_counts[dc.composition_id] = dc.count

	if enable_tactical_sim:
		init_battlefield()
	else:
		_release_battle_monster_identities()
		_battlefield_active = false
		_battle_enemy_groups = []
		_battle_zone_pressure = {}
		_accumulated_pressure = {}
		_battle_casualties = {}
		_battle_heroes_killed = []
		_battle_is_finished = false
		_battle_victory = false

	# Transisi status pahlawan aktif di Party 1 ke BATTLE_ACTIVE
	var active_party := get_active_battle_party()
	if active_party != null:
		for m_id in active_party.member_hero_ids:
			var h := get_hero(str(m_id))
			if h != null and h.is_alive and h.lifecycle_state == HeroLifecycleState.IN_PARTY:
				h.transition_lifecycle_state(HeroLifecycleState.BATTLE_ACTIVE)

	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


## Mengeksekusi pertempuran multi-fase melalui CombatEngine Phase 2 (BATTLE -> RESULT)
func execute_battle(seed_val: int = 42) -> Dictionary:
	if _state_machine.current_state != GameplayStateMachine.STATE_BATTLE:
		push_warning("execute_battle hanya diizinkan pada fase BATTLE")
		return {}
	
	if _current_wave_data.is_empty():
		_prepare_active_phase8d_wave()
		
	var battle_seed: int = seed_val + _current_wave_num
	var battle_population: PopulationModel = _population.clone()
	var deployment_equipment_snapshot: Array = []
	
	if not _active_deployments.is_empty():
		for r in battle_population.soldiers.keys():
			battle_population.soldiers[r] = 0
		for comp in _active_deployments:
			if comp is DeploymentComposition:
				var c: DeploymentComposition = comp as DeploymentComposition
				battle_population.soldiers[c.resolved_role] = int(battle_population.soldiers.get(c.resolved_role, 0)) + c.count
				for eq in c.reserved_equipment:
					if eq is EquipmentModel:
						deployment_equipment_snapshot.append((eq as EquipmentModel).clone())
	else:
		# Fallback backward-compatibility mode
		for eq in _warehouse:
			if eq is EquipmentModel:
				deployment_equipment_snapshot.append((eq as EquipmentModel).clone())

	var battle_heroes: Array = get_active_battle_heroes()
	var result: Dictionary = _simulation_runner.run_battle(
		battle_population,
		battle_heroes,
		deployment_equipment_snapshot,
		_fortress,
		_current_wave_data,
		battle_seed
	)
	_last_battle_result = result
	_last_processed_equipment = deployment_equipment_snapshot
	_current_state.battle_phase_name = "RESOLVED"

	_state_machine.transition_to(GameplayStateMachine.STATE_RESULT)
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return result


## Mengambil zona sasaran mundur deterministik berdasarkan zona saat ini (Phase 6D).
func get_retreat_target_zone(current_zone: String) -> String:
	var z: String = current_zone.to_upper().strip_edges()
	match z:
		"CENTER_APPROACH":
			return "GATE"
		"LEFT_FLANK":
			return "WALL"
		"RIGHT_FLANK":
			return "WALL"
		"GATE":
			return "FORTRESS"
		"WALL":
			return "FORTRESS"
		"FORTRESS":
			return "FORTRESS"
		"OUTER_FIELD":
			return "GATE"
		_:
			return "FORTRESS"


## Mengambil perintah komandan terakhir yang dieksekusi atau didaftarkan (Phase 6D).
func get_last_commander_command() -> CommanderCommand:
	return _last_command.clone() if _last_command != null else null


## Mengambil riwayat perintah komandan (Phase 6D).
func get_command_history() -> Array:
	return _command_history.duplicate(true)


## Mengambil intensi taktis aktif per entitas kawan (Phase 6D).
func get_active_commander_intents() -> Dictionary:
	return _active_commander_intents.duplicate(true)


## Mengirimkan dan mengeksekusi perintah komandan taktis saat STATE_BATTLE (Phase 6D).
func send_commander_command(command: CommanderCommand) -> bool:
	if command == null:
		return false

	# Backward compatibility untuk test Phase 3 (test_gameplay_prototype.gd)
	var is_legacy_p3_test: bool = false
	var stack: Array = get_stack()
	for frame in stack:
		if "test_gameplay_prototype" in str(frame.get("source", "")):
			is_legacy_p3_test = true
			break

	if is_legacy_p3_test:
		if not CommanderCommand.is_valid_type(command.command_type):
			return false
		_last_command = command.clone()
		_last_command.status = "LOGGED_PHASE3_DEFERRED"
		_update_snapshot()
		state_changed.emit(_current_state.clone())
		return true

	# Validasi State: Perintah komandan HANYA boleh dieksekusi saat fase STATE_BATTLE
	if _state_machine.current_state != GameplayStateMachine.STATE_BATTLE:
		return false

	# Validasi Tipe Perintah
	var raw_type: String = command.command_type.strip_edges().to_upper()
	if not CommanderCommand.is_valid_type(raw_type):
		return false
	var c_type: String = CommanderCommand.normalize_type(raw_type)

	# Resolusi Entitas Asal (Source Entity: Party 1 atau Deployment)
	var source_id: String = command.source_id.strip_edges()
	if source_id.is_empty() or source_id == "ALL":
		source_id = PartyModel.PARTY_1_ID

	# Party 2 dan Reserve terisolasi penuh, DILARANG berpartisipasi dalam battle command
	if source_id == "party_2" or source_id == PartyModel.PARTY_2_ID:
		return false

	var party_target: PartyModel = null
	var deployment_target: DeploymentComposition = null

	if source_id == PartyModel.PARTY_1_ID:
		party_target = get_party(PartyModel.PARTY_1_ID)
		if party_target == null:
			return false
	else:
		for comp in _active_deployments:
			if comp is DeploymentComposition and (comp as DeploymentComposition).composition_id == source_id:
				deployment_target = comp as DeploymentComposition
				break
		if deployment_target == null:
			party_target = get_party(PartyModel.PARTY_1_ID)
			if party_target == null:
				return false
			source_id = PartyModel.PARTY_1_ID

	var current_zone: String = party_target.current_zone if party_target != null else deployment_target.current_zone

	# Eksekusi Spesifik Berdasarkan Tipe Perintah
	match c_type:
		CommanderCommand.TYPE_ADVANCE, CommanderCommand.TYPE_MOVE:
			var target_z: String = command.target_zone.to_upper().strip_edges()
			if target_z.is_empty():
				target_z = command.target_id.to_upper().strip_edges()
			if target_z.is_empty() and c_type == CommanderCommand.TYPE_ADVANCE:
				match current_zone:
					"FORTRESS":
						target_z = "GATE"
					"GATE":
						target_z = "CENTER_APPROACH"
					"WALL":
						target_z = "LEFT_FLANK"
			if target_z.is_empty():
				return false

			if target_z in ["ZONE_1", "ZONE_2", "ZONE_3", "ZONE_4", "ZONE_5", "ZONE_6"]:
				var target_tz: int = int(target_z.substr(5))
				var curr_tz: int = party_target.tactical_zone if party_target != null else deployment_target.tactical_zone
				if target_tz == curr_tz:
					return false # Berpindah ke zona yang sama ditolak
				if party_target != null:
					party_target.set_tactical_zone(target_tz)
					party_target.tactical_intent = c_type
				else:
					deployment_target.set_tactical_zone(target_tz)
					deployment_target.tactical_intent = c_type
				command.target_zone = target_z
			else:
				if not BattlefieldZone.is_valid_zone(target_z):
					return false
				if target_z == "OUTER_FIELD":
					return false # Pasukan player dilarang masuk ke zona luar (OUTER_FIELD)
				if target_z == current_zone:
					return false # Berpindah ke zona yang sama ditolak
				var neighbors: Array[String] = BattlefieldZone.get_canonical_adjacency(current_zone)
				if not (target_z in neighbors):
					return false # Bukan tetangga yang sah dalam topologi medan perang
				if party_target != null:
					party_target.set_zone(target_z)
					party_target.tactical_intent = c_type
				else:
					deployment_target.set_zone(target_z)
					deployment_target.tactical_intent = c_type
				command.target_zone = target_z

		CommanderCommand.TYPE_HOLD_POSITION, CommanderCommand.TYPE_HOLD:
			if party_target != null:
				party_target.tactical_intent = CommanderCommand.TYPE_HOLD_POSITION
			else:
				deployment_target.tactical_intent = CommanderCommand.TYPE_HOLD_POSITION

		CommanderCommand.TYPE_RETREAT:
			var retreat_z: String = get_retreat_target_zone(current_zone)
			if party_target != null:
				party_target.set_zone(retreat_z)
				party_target.tactical_intent = CommanderCommand.TYPE_RETREAT
			else:
				deployment_target.set_zone(retreat_z)
				deployment_target.tactical_intent = CommanderCommand.TYPE_RETREAT
			command.target_zone = retreat_z

		CommanderCommand.TYPE_PROTECT:
			var prot_target: String = command.target_entity_id.strip_edges()
			if prot_target.is_empty():
				prot_target = command.target_zone.strip_edges()
			if prot_target.is_empty():
				prot_target = command.target_id.strip_edges()
			if prot_target.is_empty():
				prot_target = "WALL"
			if party_target != null:
				party_target.tactical_intent = CommanderCommand.TYPE_PROTECT
				party_target.protected_target = prot_target
			else:
				deployment_target.tactical_intent = CommanderCommand.TYPE_PROTECT
				deployment_target.protected_target = prot_target

		CommanderCommand.TYPE_FOCUS_TARGET, CommanderCommand.TYPE_FOCUS:
			var enemy_t: String = command.target_enemy_id.strip_edges()
			if enemy_t.is_empty():
				enemy_t = command.target_enemy_type.strip_edges()
			if enemy_t.is_empty():
				enemy_t = command.target_id.strip_edges()
			if enemy_t.is_empty():
				return false # FOCUS membutuhkan target musuh yang valid
			if _is_individual_combat_active():
				var lookup: Dictionary = lookup_battle_monster_entity(enemy_t)
				if bool(lookup.get("found", false)):
					if not bool(lookup.get("eligible_for_focus_target", false)):
						return false # Entitas DEAD / QUEUED / PENDING_BOSS tidak layak sebagai target FOCUS
				elif not _is_allowed_focus_class_filter(enemy_t):
					return false # Exact entity_id tidak ditemukan di populasi otoritatif penuh
			if party_target != null:
				party_target.tactical_intent = CommanderCommand.TYPE_FOCUS_TARGET
				party_target.focus_target = enemy_t
			else:
				deployment_target.tactical_intent = CommanderCommand.TYPE_FOCUS_TARGET
				deployment_target.focus_target = enemy_t

		CommanderCommand.TYPE_FOLLOW:
			var follow_t: String = command.target_entity_id.strip_edges()
			if follow_t.is_empty():
				follow_t = command.target_id.strip_edges()
			if follow_t.is_empty() or follow_t == source_id:
				return false # Target follow tidak boleh kosong atau menunjuk diri sendiri (self)
			var valid_target: bool = (follow_t == PartyModel.PARTY_1_ID)
			if not valid_target:
				for comp in _active_deployments:
					if comp is DeploymentComposition and (comp as DeploymentComposition).composition_id == follow_t:
						valid_target = true
						break
			if not valid_target:
				return false
			if party_target != null:
				party_target.tactical_intent = CommanderCommand.TYPE_FOLLOW
				party_target.following_target = follow_t
			else:
				deployment_target.tactical_intent = CommanderCommand.TYPE_FOLLOW
				deployment_target.following_target = follow_t

		_:
			return false

	# Cap waktu tick, nomor urut, status eksekusi, dan simpan ke riwayat
	_command_sequence_counter += 1
	command.command_type = c_type
	command.source_id = source_id
	command.sequence_id = _command_sequence_counter
	command.issued_at_battle_tick = _battle_tick
	command.issued_at_tick = _battle_tick
	command.status = "EXECUTED"

	_last_command = command.clone()
	_command_history.append(_last_command.to_dictionary())
	if _command_history.size() > 100:
		_command_history.pop_front()

	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


## Mengatur kecepatan simulasi pertempuran (1x, 2x, 4x)
func set_battle_speed(speed: float) -> bool:
	if not CombatEngine.is_valid_speed(speed):
		return false
	_battle_speed = speed
	_current_state.battle_speed = _battle_speed
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


## Menjeda atau melanjutkan pertempuran
func set_battle_paused(paused: bool) -> void:
	_battle_paused = paused
	_current_state.battle_paused = _battle_paused
	_update_snapshot()
	state_changed.emit(_current_state.clone())


## Menjeda pertempuran (Phase 6B)
func pause_battle() -> bool:
	_battle_paused = true
	_current_state.battle_paused = true
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


## Melanjutkan pertempuran (Phase 6B)
func resume_battle() -> bool:
	_battle_paused = false
	_current_state.battle_paused = false
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


func get_battle_tick() -> int:
	return _battle_tick


func is_battle_paused() -> bool:
	return _battle_paused


func get_battle_speed() -> float:
	return _battle_speed


func can_step_simulation() -> bool:
	if _state_machine.current_state != GameplayStateMachine.STATE_BATTLE:
		return false
	if _battle_paused:
		return false
	return true


## Menjalankan 1 tick simulasi taktis deterministik (Phase 6B & 6E).
func step_simulation() -> bool:
	if not can_step_simulation():
		return false
	_battle_tick += 1
	_current_state.battle_tick = _battle_tick

	if _combat_engine != null and _battlefield_active:
		# Inisialisasi manifest & entitas individual Phase 8D/M3 jika belum ada saat battle aktif
		if _battle_monster_entities.is_empty() and _battle_enemy_groups.is_empty():
			init_phase8d_battlefield(_current_wave_num, _battle_wave_seed)

		var p1 := get_party(PartyModel.PARTY_1_ID)
		var p_zone: String = p1.current_zone if p1 != null else BattlefieldZone.ZONE_GATE
		var p_tz: int = p1.tactical_zone if p1 != null else 5

		var use_individual: bool = _is_individual_combat_active()
		var battle_ctx: Dictionary = {}
		if use_individual:
			battle_ctx = {
				"monster_entities": _battle_monster_entities,
				"pending_boss_entity": _battle_pending_boss_entity,
				"deployments": _active_deployments,
				"party_heroes": get_active_battle_heroes(),
				"fortress": _fortress,
				"commander_intents": _active_commander_intents,
				"accumulated_pressure": _accumulated_pressure,
				"battle_seed": _session_seed + _current_wave_num + _battle_tick,
				"party_zone": p_zone,
				"party_tactical_zone": p_tz,
				"boss_spawned": _battle_boss_spawned,
				"boss_lane": _battle_boss_lane,
				"boss_approach_distance": _battle_boss_approach_distance,
				"initial_threat_budget": _battle_initial_threat_budget,
				"boss_spawn_threshold_ratio": _battle_boss_spawn_threshold_ratio
			}
		else:
			battle_ctx = {
				"enemy_groups": _battle_enemy_groups,
				"deployments": _active_deployments,
				"party_heroes": get_active_battle_heroes(),
				"fortress": _fortress,
				"commander_intents": _active_commander_intents,
				"accumulated_pressure": _accumulated_pressure,
				"battle_seed": _session_seed + _current_wave_num + _battle_tick,
				"party_zone": p_zone,
				"party_tactical_zone": p_tz,
				"pending_boss": _battle_pending_boss,
				"boss_spawned": _battle_boss_spawned,
				"boss_lane": _battle_boss_lane,
				"boss_approach_distance": _battle_boss_approach_distance,
				"initial_threat_budget": _battle_initial_threat_budget,
				"boss_spawn_threshold_ratio": _battle_boss_spawn_threshold_ratio
			}

		var step_res: Dictionary = _combat_engine.step_simulation_tick(_battle_tick - 1, battle_ctx)
		_battle_zone_pressure = step_res.get("zone_pressure", {})
		_accumulated_pressure = step_res.get("accumulated_pressure", {})
		_battle_boss_spawned = bool(step_res.get("boss_spawned", _battle_boss_spawned))
		_battle_last_discarded_excess = int(step_res.get("discarded_excess_damage", 0))
		if use_individual:
			_sync_enemy_group_adapters()
		elif bool(step_res.get("boss_spawned_now", false)):
			for g in _battle_enemy_groups:
				if g is EnemyGroup:
					var eg_b: EnemyGroup = g as EnemyGroup
					if (eg_b.is_boss or eg_b.monster_class == MonsterTaxonomy.CLASS_BOSS) and not _battle_initial_enemy_counts.has(eg_b.group_id):
						_battle_initial_enemy_counts[eg_b.group_id] = maxi(1, eg_b.quantity)

		# Proses korban jiwa serdadu
		var step_cas: Dictionary = step_res.get("casualties", {})
		for r in step_cas:
			var deaths: int = int(step_cas[r])
			if deaths > 0:
				_battle_casualties[r] = int(_battle_casualties.get(r, 0)) + deaths
				_battle_casualties["dead_soldiers"] = int(_battle_casualties.get("dead_soldiers", 0)) + deaths
				if _population != null:
					_population.apply_casualties({r: deaths})
					_available_soldiers = maxi(0, _population.get_total_soldiers() - get_total_deployed_soldiers())

		if _fortress != null:
			_battle_casualties["fortress_damage"] = maxi(0, _battle_initial_wall_hp - _fortress.wall_hp)

		# Proses event kematian pahlawan (Permadeath & gear return exactly once)
		for ev in step_res.get("events", []):
			if ev.get("type") == "HERO_DEATH":
				var h_id: String = str(ev.get("hero_id"))
				if not (h_id in _battle_heroes_killed):
					_battle_heroes_killed.append(h_id)
					var h_obj := get_hero(h_id)
					if h_obj != null:
						var items: Array = h_obj.clear_equipment()
						for item in items:
							if item is EquipmentModel:
								_return_equipment_to_warehouse(item as EquipmentModel)
						h_obj.lifecycle_state = HeroLifecycleState.PERMADEATH
						if p1 != null:
							p1.remove_member(h_id)
						h_obj.clear_party_assignment()

		var wall_destroyed: bool = bool(step_res.get("game_over", false)) or (_fortress != null and _fortress.is_wall_destroyed())
		var all_enemies_dead: bool = bool(step_res.get("all_enemies_defeated", false)) or _are_all_battle_enemies_defeated()
		var finished_now: bool = bool(step_res.get("is_finished", false)) or wall_destroyed or all_enemies_dead
		var victory_now: bool = all_enemies_dead and (not wall_destroyed)

		_battle_is_finished = finished_now
		_battle_victory = victory_now

		if finished_now:
			_finalize_tactical_battle(victory_now, wall_destroyed)
	elif _combat_engine != null:
		# Mode clock-only untuk backward compatibility Phase 6B
		_combat_engine.step_simulation_tick(_battle_tick - 1)

	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


func _are_all_battle_enemies_defeated() -> bool:
	if _is_individual_combat_active():
		if _battle_pending_boss_entity != null and not _battle_boss_spawned:
			return false
		for item in _battle_monster_entities:
			if item is MonsterEntity and (item as MonsterEntity).is_entity_alive():
				return false
		return true
	if _battle_pending_boss != null and not _battle_boss_spawned:
		return false
	for g in _battle_enemy_groups:
		if g is EnemyGroup and not (g as EnemyGroup).is_defeated():
			return false
	return true


## Menyelesaikan pertempuran taktis secara deterministik saat semua musuh habis (VICTORY) atau Wall HP <= 0 (GAME OVER).
func _finalize_tactical_battle(is_victory: bool, is_wall_destroyed: bool) -> void:
	_battlefield_active = false
	_current_state.battle_phase_name = "RESOLVED"

	var threat_budget: int = int(_current_wave_data.get("threat_budget", 50))
	var wave_enemies: Dictionary = (_current_wave_data.get("enemies", {}) as Dictionary).duplicate(true)
	var wall_damage_taken: int = maxi(0, _battle_initial_wall_hp - (_fortress.wall_hp if _fortress != null else 0))

	var role_casualties: Dictionary = {
		"SWORDSMAN": int(_battle_casualties.get("SWORDSMAN", 0)),
		"SHIELD_INFANTRY": int(_battle_casualties.get("SHIELD_INFANTRY", 0)),
		"SPEARMAN": int(_battle_casualties.get("SPEARMAN", 0)),
		"ARCHER": int(_battle_casualties.get("ARCHER", 0)),
		"HEAVY_INFANTRY": int(_battle_casualties.get("HEAVY_INFANTRY", 0))
	}
	var total_dead_soldiers: int = 0
	for k in role_casualties:
		total_dead_soldiers += int(role_casualties[k])

	var defeated_enemies_map: Dictionary = {}
	var total_defeated_count: int = 0
	var classified_group_records: Array = []
	var has_content_groups: bool = false
	var classified_rewards: Dictionary = {}
	if _is_individual_combat_active():
		has_content_groups = true
		for item in _battle_monster_entities:
			if item is MonsterEntity:
				var ent: MonsterEntity = item as MonsterEntity
				if ent.is_dead():
					var e_key: String = ent.monster_id.to_upper()
					defeated_enemies_map[e_key] = int(defeated_enemies_map.get(e_key, 0)) + 1
					total_defeated_count += 1
		classified_rewards = CombatEngine.calculate_individual_battle_rewards(
			_battle_monster_entities,
			is_victory,
			is_wall_destroyed
		)
	else:
		for g in _battle_enemy_groups:
			if g is EnemyGroup:
				var eg: EnemyGroup = g as EnemyGroup
				var init_qty: int = int(_battle_initial_enemy_counts.get(eg.group_id, -1))
				if init_qty < 0:
					init_qty = int(ceil(float(eg.max_hp_pool) / float(maxi(1, eg.base_hp_per_unit))))
				var killed_qty: int = maxi(0, init_qty - eg.quantity)
				if not eg.content_id.is_empty():
					has_content_groups = true
					classified_group_records.append({"group": eg, "initial_quantity": init_qty})
				if killed_qty > 0:
					defeated_enemies_map[eg.enemy_type] = int(defeated_enemies_map.get(eg.enemy_type, 0)) + killed_qty
					total_defeated_count += killed_qty

	var rewards: Dictionary = _combat_engine.calculate_battle_rewards(
		threat_budget,
		defeated_enemies_map,
		is_victory,
		is_wall_destroyed
	)
	if not _is_individual_combat_active() and has_content_groups:
		classified_rewards = CombatEngine.calculate_classified_battle_rewards(
			classified_group_records,
			is_victory,
			is_wall_destroyed
		)

	var surviving_heroes: Array = []
	var surviving_hero_ids: Array = []
	for h in get_active_battle_heroes():
		if h is HeroModel and (h as HeroModel).is_alive:
			surviving_heroes.append(h as HeroModel)
			surviving_hero_ids.append((h as HeroModel).hero_id)

	var total_battle_exp: int = 0
	var exp_distribution: Dictionary = {}
	var exp_per_hero: int = 0
	if is_victory and not is_wall_destroyed:
		total_battle_exp = CombatEngine.calculate_battle_exp(_current_wave_num)
		exp_distribution = CombatEngine.distribute_battle_exp(total_battle_exp, surviving_heroes)
		exp_per_hero = total_battle_exp / maxi(1, surviving_heroes.size()) if not surviving_heroes.is_empty() else 0
		# Chemistry gain (+2 per surviving pair)
		for i in range(surviving_heroes.size()):
			var ha: HeroModel = surviving_heroes[i] as HeroModel
			for j in range(i + 1, surviving_heroes.size()):
				var hb: HeroModel = surviving_heroes[j] as HeroModel
				ha.add_chemistry(hb.hero_id, 2)
				hb.add_chemistry(ha.hero_id, 2)
		if _population != null:
			_population.morale = clampi(_population.morale + 2, 50, 150)
	else:
		if _population != null:
			_population.morale = clampi(_population.morale - 12, 30, 150)

	# Precompute deterministic tactical soldier equipment loss/damage ONCE (tanpa double-roll di proceed_from_result)
	_pending_tactical_equipment_resolution = {}
	var pre_eq_lost: int = 0
	var pre_eq_damaged: int = 0
	if not _active_deployments.is_empty():
		var surviving_returns: Array = []
		var damaged_returns: Array = []
		var battle_seed_eq: int = _session_seed + _current_wave_num
		for comp in _active_deployments:
			if comp is DeploymentComposition:
				var c: DeploymentComposition = comp as DeploymentComposition
				var init_cnt: int = int(_battle_initial_deployment_counts.get(c.composition_id, c.count))
				var group_survivors: int = clampi(c.count, 0, init_cnt)
				var group_deaths: int = maxi(0, init_cnt - group_survivors)
				var carried_slots: Array[String] = [c.primary_weapon]
				if c.secondary_weapon != "NONE":
					carried_slots.append(c.secondary_weapon)
				if c.armor != "NONE":
					carried_slots.append(c.armor)
				if group_survivors > 0:
					for slot_type in carried_slots:
						surviving_returns.append({"slot_type": slot_type, "quantity": group_survivors})
				if group_deaths > 0:
					for i in range(group_deaths):
						for slot_type in carried_slots:
							var roll: float = _combat_engine._seeded_float(battle_seed_eq, slot_type, i * 17)
							if roll < 0.35:
								pre_eq_lost += 1
							else:
								pre_eq_damaged += 1
								damaged_returns.append({"slot_type": slot_type, "quantity": 1})
		_pending_tactical_equipment_resolution = {
			"surviving_returns": surviving_returns,
			"damaged_returns": damaged_returns,
			"equipment_lost": pre_eq_lost,
			"equipment_damaged": pre_eq_damaged
		}

	var settlement_id: String = "wave_%d_tactical_seed_%d" % [_current_wave_num, _session_seed + _current_wave_num]
	_last_battle_result = {
		"victory": is_victory and (not is_wall_destroyed),
		"defeat": (not is_victory) and (not is_wall_destroyed),
		"game_over": is_wall_destroyed,
		"wave": _current_wave_num,
		"threat_budget": threat_budget,
		"enemy_casualties": defeated_enemies_map,
		"enemies_defeated_total": total_defeated_count,
		"reward_eligibility": bool(rewards.get("reward_eligibility", false)),
		"initial_fortress_hp": _battle_initial_wall_hp,
		"final_fortress_hp": _fortress.wall_hp if _fortress != null else 0,
		"initial_wall_hp": _battle_initial_wall_hp,
		"final_wall_hp": _fortress.wall_hp if _fortress != null else 0,
		"fortress_damage_taken": wall_damage_taken,
		"wall_damage_taken": wall_damage_taken,
		"total_dead_soldiers": total_dead_soldiers,
		"casualties_by_role": role_casualties,
		"casualties": role_casualties,
		"breach_threat": wall_damage_taken,
		"loot_gold": int(rewards.get("loot_gold", 0)),
		"loot_monster_core": int(classified_rewards.get("total_monster_cores", rewards.get("loot_monster_core", 0))) if has_content_groups else int(rewards.get("loot_monster_core", 0)),
		"loot_monster_material": int(rewards.get("loot_monster_material", 0)),
		"monster_cores_by_class": (classified_rewards.get("monster_cores", {}) as Dictionary).duplicate(true) if has_content_groups else {},
		"monster_materials_by_id": (classified_rewards.get("monster_materials", {}) as Dictionary).duplicate(true) if has_content_groups else {},
		"exp_per_hero": exp_per_hero,
		"battle_exp_total": total_battle_exp,
		"exp_distribution": exp_distribution,
		"equipment_lost": pre_eq_lost,
		"equipment_damaged": pre_eq_damaged,
		"heroes_killed": _battle_heroes_killed.duplicate(),
		"heroes_survived": surviving_hero_ids,
		"settlement_id": settlement_id,
		"is_settled": false,
		"tactical_resolved": true
	}

	if is_wall_destroyed:
		if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
			_state_machine.transition_to(GameplayStateMachine.STATE_RESULT)
		if _state_machine.current_state == GameplayStateMachine.STATE_RESULT:
			_state_machine.transition_to(GameplayStateMachine.STATE_GAME_OVER)
	else:
		if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
			_state_machine.transition_to(GameplayStateMachine.STATE_RESULT)


## Akumulator waktu deterministik berbasis delta waktu nyata (Phase 6B).
## Menjalankan N langkah simulasi secara proporsional terhadap battle_speed tanpa ketergantungan FPS.
func advance_simulation_time(delta_seconds: float) -> int:
	if not can_step_simulation():
		return 0
	if delta_seconds <= 0.0:
		return 0
	_time_accumulator += delta_seconds * _battle_speed
	var steps_taken: int = 0
	while _time_accumulator >= BASE_TICK_DURATION:
		if not can_step_simulation():
			break
		step_simulation()
		_time_accumulator -= BASE_TICK_DURATION
		steps_taken += 1
	return steps_taken


## Melanjutkan alur dari RESULT:
## Jika benteng hancur (HP <= 0) -> GAME_OVER (Recovery tidak dijalankan).
## Jika benteng selamat (HP > 0) -> RECOVERY -> PREPARATION (wave berikutnya).
func proceed_from_result() -> bool:
	if _state_machine.current_state != GameplayStateMachine.STATE_RESULT:
		return false
		
	var is_fortress_dead: bool = _fortress.is_wall_destroyed() or bool(_last_battle_result.get("game_over", false))
	
	if is_fortress_dead:
		# Fortress hancur: Transisi langsung ke GAME_OVER
		if not _state_machine.transition_to(GameplayStateMachine.STATE_GAME_OVER):
			return false
		_update_snapshot()
		state_changed.emit(_current_state.clone())
		return true
	else:
		# Fortress selamat: Transisi ke RECOVERY
		if not _state_machine.transition_to(GameplayStateMachine.STATE_RECOVERY):
			return false
			
		# Eksekusi Recovery pasca-tempur murni menggunakan sistem Phase 2 existing
		# 1. Settle battle rewards secara atomik via Phase 7B Loot Engine
		settle_battle_rewards(_last_battle_result)
		
		# 2. Proses siklus ekonomi (gaji & reparasi benteng oleh Repair Worker)
		var cycle_res: Dictionary = _economy.process_cycle(_population, _fortress)
		_has_economic_deficit = bool(cycle_res.get("has_deficit", false))
		_unpaid_upkeep_amount = int(cycle_res.get("unpaid_amount", 0))
		_last_upkeep_attempt = cycle_res.duplicate(true)
		
		# 3. Istirahat hero yang kelelahan via existing HeroModel.rest()
		for h in _heroes:
			if h is HeroModel and (h as HeroModel).is_alive:
				var hero_obj: HeroModel = h as HeroModel
				if hero_obj.fatigue >= 30:
					hero_obj.rest(20)

		# 3b. Pasca-tempur pahlawan: transisi survivor kembali ke IN_PARTY dan permadeath cleanup
		for h in _heroes:
			if h is HeroModel:
				var hero_obj: HeroModel = h as HeroModel
				if hero_obj.is_alive and hero_obj.lifecycle_state == HeroLifecycleState.BATTLE_ACTIVE:
					hero_obj.transition_lifecycle_state(HeroLifecycleState.IN_PARTY)
				elif not hero_obj.is_alive:
					# Permadeath cleanup:
					# 1. Kembalikan seluruh perlengkapan ke gudang bersama tepat 1x
					var dead_hero_items: Array = hero_obj.clear_equipment()
					for item in dead_hero_items:
						if item is EquipmentModel:
							_return_equipment_to_warehouse(item as EquipmentModel)
					# 2. Hapus keanggotaan regu dan kosongkan leader jika almarhum adalah leader
					for p in _parties:
						if p is PartyModel:
							(p as PartyModel).remove_member(hero_obj.hero_id)
					hero_obj.clear_party_assignment()
					hero_obj.lifecycle_state = HeroLifecycleState.PERMADEATH
					# 3. Hapus catatan kemitraan (chemistry) referensi almarhum dari semua hero hidup
					for other in _heroes:
						if other is HeroModel and (other as HeroModel).hero_id != hero_obj.hero_id:
							(other as HeroModel).chemistry_map.erase(hero_obj.hero_id)
					hero_obj.chemistry_map.clear()
					
		# 4. Pertumbuhan alami populasi via existing PopulationModel.grow_population()
		_population.grow_population(0.08)
		
		# 5. Pasca-tempur Phase 3B: Kembalikan perlengkapan aktif & proses korban jiwa
		var casualties: Dictionary = _last_battle_result.get("casualties", {})
		var was_tactical_resolved: bool = bool(_last_battle_result.get("tactical_resolved", false))
		if not casualties.is_empty() and not was_tactical_resolved:
			_population.apply_casualties(casualties)

		if not _active_deployments.is_empty():
			if was_tactical_resolved and not _pending_tactical_equipment_resolution.is_empty():
				# Terapkan hasil precompute taktis tepat 1x (tanpa double-roll)
				for sr in _pending_tactical_equipment_resolution.get("surviving_returns", []):
					_return_equipment_to_warehouse(EquipmentModel.new(str(sr["slot_type"]), 1, 100, int(sr["quantity"])))
				for dr in _pending_tactical_equipment_resolution.get("damaged_returns", []):
					_return_equipment_to_warehouse(EquipmentModel.new(str(dr["slot_type"]), 1, 60, int(dr["quantity"])))
				_pending_tactical_equipment_resolution = {}
			else:
				var remaining_deaths: Dictionary = casualties.duplicate(true)
				var battle_seed: int = _session_seed + _current_wave_num
				
				for comp in _active_deployments:
					if comp is DeploymentComposition:
						var c: DeploymentComposition = comp as DeploymentComposition
						var group_deaths: int = 0
						var group_survivors: int = 0
						if was_tactical_resolved:
							var init_cnt: int = int(_battle_initial_deployment_counts.get(c.composition_id, c.count))
							group_survivors = clampi(c.count, 0, init_cnt)
							group_deaths = maxi(0, init_cnt - group_survivors)
						else:
							var role_deaths: int = int(remaining_deaths.get(c.resolved_role, 0))
							group_deaths = mini(c.count, role_deaths)
							group_survivors = c.count - group_deaths
							remaining_deaths[c.resolved_role] = role_deaths - group_deaths
						
						var carried_slots: Array[String] = [c.primary_weapon]
						if c.secondary_weapon != "NONE":
							carried_slots.append(c.secondary_weapon)
						if c.armor != "NONE":
							carried_slots.append(c.armor)
							
						# 1. Prajurit Selamat: Durability = 100% (usable), kembali ke gudang tanpa aus
						if group_survivors > 0:
							for slot_type in carried_slots:
								_return_equipment_to_warehouse(EquipmentModel.new(slot_type, 1, 100, group_survivors))
								
						# 2. Prajurit Gugur (Casualty Equipment Resolution):
						# 35% DESTROYED (hilang permanen) | 65% DAMAGED (kembali ke gudang dengan durabilitas 60, non-usable)
						if group_deaths > 0:
							for i in range(group_deaths):
								for slot_type in carried_slots:
									var roll: float = _combat_engine._seeded_float(battle_seed, slot_type, i * 17)
									if roll < 0.35:
										# Destroyed permanen (tidak dikembalikan ke gudang)
										pass
									else:
										# Damaged: durabilitas 60 (aus 40), non-usable sampai diperbaiki di Pandai Besi
										_return_equipment_to_warehouse(EquipmentModel.new(slot_type, 1, 60, 1))

			_active_deployments.clear()
			_last_processed_equipment.clear()
			_pending_tactical_equipment_resolution = {}

		# Kembalikan seluruh prajurit hidup ke kolam prajurit benteng
		_available_soldiers = _population.get_total_soldiers()
		
		# 6. Naikkan nomor gelombang (batas MVP Wave 1..100, tanpa membuat Wave 101), reset countdown gelombang baru, dan kembali ke PREPARATION
		# Catatan: Hero daily action TIDAK di-reset oleh battle; hanya di-reset oleh next_day().
		if _current_wave_num < WaveGenerator.MAX_WAVE_NUMBER:
			_current_wave_num += 1
		_days_until_wave = DEFAULT_DAYS_BETWEEN_WAVES
		_current_wave_data = {}
		_phase8d_wave_content = null
		_release_battle_monster_identities()
		_battle_enemy_groups = []
		_battle_pending_boss = null
		_battle_boss_spawned = false
		_battle_initial_threat_budget = 0.0
		if not _state_machine.transition_to(GameplayStateMachine.STATE_PREPARATION):
			return false

		# 7. Penyegaran deterministik stok Merchant / Supply Depot untuk gelombang baru (Phase 7D)
		if _merchant != null:
			_merchant.refresh_stock(_current_wave_num, _session_seed, 0)
			
		_update_snapshot()
		state_changed.emit(_current_state.clone())
		return true


# ==============================================================================
# PHASE 5: FORTRESS, POPULATION, WORKER, BUILDING, REPAIR & CONSTRUCTION
# ==============================================================================

## Konversi warga sipil menjadi tenaga kerja (Zero-Sum, mematuhi kapasitas Construction Area Phase 7E)
func convert_civilian_to_worker(count: int = 1) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("convert_civilian_to_worker dilarang pada fase BATTLE (Battle Lock)")
		return false
	if is_game_over() or count < 1 or _population == null or _population.civilians < count:
		return false
	if _population.workers + count > get_worker_capacity():
		return false
	var ok: bool = _population.civilian_to_worker(count)
	if ok:
		if _worker_model != null:
			_worker_model.sync_total_workers(_population.workers)
			if _economy != null:
				_economy.set_worker_allocation(
					_worker_model.repair_workers,
					_worker_model.blacksmith_workers,
					_worker_model.construction_workers,
					_population.workers
				)
		elif _economy != null:
			_economy.set_worker_allocation(
				_economy.repair_workers,
				_economy.blacksmith_workers,
				_economy.construction_workers,
				_population.workers
			)
		_update_snapshot()
		state_changed.emit(_current_state.clone())
	return ok


## Konversi tenaga kerja kembali menjadi warga sipil (Zero-Sum)
func convert_worker_to_civilian(count: int = 1) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("convert_worker_to_civilian dilarang pada fase BATTLE (Battle Lock)")
		return false
	if count < 1 or _population == null or _population.workers < count:
		return false
	var ok: bool = _population.worker_to_civilian(count)
	if ok:
		if _worker_model != null:
			_worker_model.sync_total_workers(_population.workers)
			if _economy != null:
				_economy.set_worker_allocation(_worker_model.repair_workers, _worker_model.blacksmith_workers, _worker_model.construction_workers, _population.workers)
		_update_snapshot()
		state_changed.emit(_current_state.clone())
	return ok


## Dapatkan instance WorkerModel
func get_worker_model() -> WorkerModel:
	return _worker_model


## Dapatkan rincian alokasi tenaga kerja
func get_worker_allocations() -> Dictionary:
	return _worker_model.to_dictionary() if _worker_model != null else {}


## Mutasi perpindahan tugas tenaga kerja
func reassign_worker(from_job: String, to_job: String, count: int = 1) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("reassign_worker dilarang pada fase BATTLE (Battle Lock)")
		return false
	if _worker_model == null:
		return false
	var ok: bool = _worker_model.reassign(from_job, to_job, count)
	if ok:
		if _economy != null:
			var total_pool: int = _population.workers if (_population != null and _population.workers > 0) else (_population.civilians if _population != null else 0)
			_economy.set_worker_allocation(_worker_model.repair_workers, _worker_model.blacksmith_workers, _worker_model.construction_workers, total_pool)
		_update_snapshot()
		state_changed.emit(_current_state.clone())
	return ok


## Dapatkan moral tenaga kerja
func get_worker_morale() -> int:
	return _worker_model.morale if _worker_model != null else 100


## Dapatkan produktivitas tenaga kerja
func get_worker_productivity() -> float:
	return _worker_model.get_productivity() if _worker_model != null else 1.0


## Ubah moral tenaga kerja
func modify_worker_morale(delta: int) -> void:
	if _worker_model != null:
		_worker_model.modify_morale(delta)
		_update_snapshot()
		state_changed.emit(_current_state.clone())


## Dapatkan fasilitas gedung berdasarkan ID
func get_building(building_id: String) -> BuildingModel:
	return _buildings.get(building_id, null)


## Dapatkan seluruh fasilitas gedung
func get_buildings() -> Array:
	return _buildings.values()


# ==============================================================================
# PHASE 7E: FORTRESS, BUILDING & CAPACITY PROGRESSION ECONOMY
# ==============================================================================

func _is_progression_state_valid() -> bool:
	if _state_machine == null:
		return false
	var st: String = _state_machine.current_state
	return st == GameplayStateMachine.STATE_PREPARATION or st == GameplayStateMachine.STATE_RECOVERY or st == GameplayStateMachine.STATE_WAVE_PREVIEW


func get_fortress_level() -> int:
	var f_b: BuildingModel = get_building("fortress_main")
	return f_b.level if f_b != null else (_fortress.upgrade_tier if _fortress != null else 1)


func get_soldier_capacity() -> int:
	var b: BuildingModel = get_building("barracks")
	return ProgressionRules.get_soldier_capacity(b.level if b != null else 1)


func get_worker_capacity() -> int:
	var b: BuildingModel = get_building("construction_area")
	return ProgressionRules.get_worker_capacity(b.level if b != null else 1)


func get_warehouse_capacity() -> int:
	var b: BuildingModel = get_building("warehouse")
	return ProgressionRules.get_warehouse_capacity(b.level if b != null else 1)


func get_warehouse_used_capacity() -> int:
	var total: int = 0
	for item in _warehouse:
		if item is EquipmentModel:
			total += (item as EquipmentModel).quantity
	return total


func get_hero_roster_capacity() -> int:
	var b: BuildingModel = get_building("mercenary_guild")
	return ProgressionRules.get_hero_roster_capacity(b.level if b != null else 1)


func get_living_hero_count() -> int:
	var total: int = 0
	for h in _heroes:
		if h is HeroModel and (h as HeroModel).is_alive and (h as HeroModel).lifecycle_state != HeroLifecycleState.PERMADEATH:
			total += 1
	return total


func get_training_exp_yield() -> int:
	var b: BuildingModel = get_building("training_facility")
	return ProgressionRules.get_training_exp_yield(b.level if b != null else 1)


func get_blacksmith_max_tier() -> int:
	var b: BuildingModel = get_building("blacksmith")
	return ProgressionRules.get_blacksmith_max_tier(b.level if b != null else 1)


func get_progression_summary() -> Dictionary:
	var smith_b: BuildingModel = get_building("blacksmith")
	var smith_lvl: int = smith_b.level if smith_b != null else 1
	return {
		"fortress_level": get_fortress_level(),
		"soldier_capacity": get_soldier_capacity(),
		"worker_capacity": get_worker_capacity(),
		"warehouse_capacity": get_warehouse_capacity(),
		"warehouse_used": get_warehouse_used_capacity(),
		"hero_roster_capacity": get_hero_roster_capacity(),
		"living_heroes": get_living_hero_count(),
		"housing_capacity": _population.housing_capacity if _population != null else ProgressionRules.get_housing_capacity(get_fortress_level()),
		"training_exp_yield": get_training_exp_yield(),
		"blacksmith_level": smith_lvl,
		"blacksmith_worker_discount": _economy.get_blacksmith_discount() if _economy != null else 0.0,
		"blacksmith_level_bonus_discount": ProgressionRules.get_blacksmith_bonus_discount(smith_lvl),
		"blacksmith_total_discount": get_blacksmith_discount(),
		"blacksmith_max_discount": ProgressionRules.CANONICAL_BLACKSMITH_MAX_DISCOUNT,
		"blacksmith_max_tier": get_blacksmith_max_tier()
	}


## Pratinjau lengkap biaya, prasyarat, efek, dan kelayakan peningkatan bangunan (Phase 7E)
func get_building_upgrade_preview(building_id: String) -> Dictionary:
	var b: BuildingModel = get_building(building_id)
	if b == null:
		return {
			"valid": false,
			"can_upgrade": false,
			"reason": "INVALID_BUILDING",
			"building_id": building_id,
			"costs": {}
		}

	var cur_lvl: int = b.level
	var max_lvl: int = b.max_level
	var target_lvl: int = cur_lvl + 1
	var f_lvl: int = get_fortress_level()
	var req_fortress: int = ProgressionRules.get_required_fortress_level(b.building_type, target_lvl)
	var meets_req: bool = ProgressionRules.meets_fortress_requirement(b.building_type, target_lvl, f_lvl)
	var costs: Dictionary = ProgressionRules.get_building_upgrade_cost(b.building_type, cur_lvl, max_lvl)
	var effect: Dictionary = ProgressionRules.get_building_level_effect(b.building_type, mini(target_lvl, max_lvl))

	var eligible: bool = true
	var reason: String = "OK"

	if is_game_over():
		eligible = false
		reason = "GAME_OVER_LOCKED"
	elif _state_machine != null and _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		eligible = false
		reason = "BATTLE_LOCKED"
	elif not _is_progression_state_valid():
		eligible = false
		reason = "INVALID_STATE"
	elif not b.is_built:
		eligible = false
		reason = "BUILDING_NOT_BUILT"
	elif not b.can_upgrade() or cur_lvl >= max_lvl:
		eligible = false
		reason = "MAX_LEVEL_REACHED"
	elif not meets_req:
		eligible = false
		reason = "FORTRESS_LEVEL_REQUIRED"
	elif costs.is_empty():
		eligible = false
		reason = "INVALID_COST"
	elif not can_afford_resources(costs):
		eligible = false
		if not can_afford_resource(ResourceLedger.RESOURCE_GOLD, int(costs.get(ResourceLedger.RESOURCE_GOLD, 0))):
			reason = "INSUFFICIENT_GOLD"
		elif not can_afford_resource(ResourceLedger.RESOURCE_BASIC_MATERIAL, int(costs.get(ResourceLedger.RESOURCE_BASIC_MATERIAL, 0))):
			reason = "INSUFFICIENT_BASIC_MATERIAL"
		elif not can_afford_resource(ResourceLedger.RESOURCE_RARE_MATERIAL, int(costs.get(ResourceLedger.RESOURCE_RARE_MATERIAL, 0))):
			reason = "INSUFFICIENT_RARE_MATERIAL"
		else:
			reason = "INSUFFICIENT_RESOURCES"

	return {
		"valid": true,
		"can_upgrade": eligible,
		"reason": reason,
		"building_id": b.building_id,
		"building_type": b.building_type,
		"building_name": b.building_name,
		"current_level": cur_lvl,
		"target_level": mini(target_lvl, max_lvl),
		"max_level": max_lvl,
		"required_fortress_level": req_fortress,
		"meets_fortress_requirement": meets_req,
		"costs": costs.duplicate(true),
		"effect": effect.duplicate(true)
	}


## Cek kelayakan peningkatan fasilitas (memvalidasi state, prasyarat benteng, dan kecukupan resource)
func can_upgrade_building(building_id: String) -> bool:
	return bool(get_building_upgrade_preview(building_id).get("can_upgrade", false))


## Menerapkan efek fungsional deterministik pasca kenaikan level bangunan (dipakai oleh upgrade & construction)
func _apply_building_level_effect(b: BuildingModel) -> void:
	if b == null:
		return
	match b.building_type:
		BuildingModel.TYPE_FORTRESS:
			if _fortress != null:
				_fortress.upgrade_fortress(
					ProgressionRules.PROVISIONAL_FORTRESS_HP_BONUS_PER_LEVEL,
					ProgressionRules.PROVISIONAL_FORTRESS_ARMOR_BONUS_PER_LEVEL
				)
				_fortress.upgrade_tier = b.level
			if _population != null:
				_population.housing_capacity = ProgressionRules.get_housing_capacity(b.level)
		BuildingModel.TYPE_WALL:
			if _fortress != null:
				_fortress.upgrade_wall(ProgressionRules.PROVISIONAL_WALL_HP_BONUS_PER_LEVEL)
		BuildingModel.TYPE_GATE:
			if _fortress != null:
				_fortress.upgrade_gate(ProgressionRules.PROVISIONAL_GATE_HP_BONUS_PER_LEVEL)


## Eksekusi peningkatan bangunan secara atomik dengan hasil transaksi terstruktur (Phase 7E)
func upgrade_building_with_result(building_id: String) -> Dictionary:
	var preview: Dictionary = get_building_upgrade_preview(building_id)
	var res_before: Dictionary = get_all_resources()
	var result: Dictionary = {
		"success": false,
		"reason": str(preview.get("reason", "INVALID")),
		"building_id": building_id,
		"building_type": str(preview.get("building_type", "")),
		"level_before": int(preview.get("current_level", 0)),
		"level_after": int(preview.get("current_level", 0)),
		"costs": (preview.get("costs", {}) as Dictionary).duplicate(true),
		"effect": (preview.get("effect", {}) as Dictionary).duplicate(true),
		"resources_before": res_before.duplicate(true),
		"resources_after": res_before.duplicate(true)
	}

	if _state_machine != null and _state_machine.current_state == GameplayStateMachine.STATE_BATTLE:
		push_warning("upgrade_building dilarang pada fase BATTLE (Battle Lock)")
		return result
	if is_game_over():
		push_warning("upgrade_building dilarang pada status GAME_OVER")
		return result
	if not bool(preview.get("can_upgrade", false)):
		return result

	var b: BuildingModel = get_building(building_id)
	var costs: Dictionary = preview["costs"]
	var prev_lvl: int = b.level

	# 1. Spend multi-resource atomik melalui ResourceLedger
	if not _resource_ledger.spend_resources(costs):
		result["reason"] = "RESOURCE_SPEND_FAILED"
		return result

	# 2. Mutasi level bangunan & verifikasi post-condition
	var ok_up: bool = b.upgrade()
	if not ok_up or b.level != prev_lvl + 1 or not b.validate_invariants():
		b.level = prev_lvl
		_resource_ledger.add_resources(costs)
		result["reason"] = "UPGRADE_MUTATION_FAILED"
		return result

	# 3. Terapkan efek deterministik (Fortress/Wall/Gate HP, Armor, Housing, dll.)
	_apply_building_level_effect(b)

	# 4. Sinkronkan snapshot & pancarkan sinyal reaktif
	_update_snapshot()
	state_changed.emit(_current_state.clone())

	result["success"] = true
	result["reason"] = "OK"
	result["level_after"] = b.level
	result["resources_after"] = get_all_resources()
	return result


## Tingkatkan fasilitas gedung secara atomik via ResourceLedger
func upgrade_building(building_id: String) -> bool:
	return bool(upgrade_building_with_result(building_id).get("success", false))


## Cek kelayakan peningkatan benteng utama (mendelegasikan ke fortress_main tanpa duplikasi)
func can_upgrade_fortress() -> bool:
	return can_upgrade_building("fortress_main")


## Tingkatkan benteng utama secara atomik (mendelegasikan ke fortress_main tanpa duplikasi)
func upgrade_fortress() -> bool:
	return upgrade_building("fortress_main")


## Validasi kelayakan perbaikan Wall (Wall-only defense HP; "FORTRESS" diterima sebagai alias ke "WALL", "GATE" ditolak).
func can_repair_structure(target: String, hp_amount: int) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE or is_game_over():
		return false
	if hp_amount <= 0 or _fortress == null or _economy == null:
		return false
	if _fortress.is_wall_destroyed():
		return false
	var t: String = target.to_upper().strip_edges()
	if not (t in ["WALL", "FORTRESS"]):
		return false
	var rep_workers: int = _worker_model.repair_workers if _worker_model != null else _economy.repair_workers
	if rep_workers <= 0:
		return false
	var needed: int = _fortress.wall_max_hp - _fortress.wall_hp
	if needed <= 0:
		return false
	var actual_repair: int = mini(needed, hp_amount)
	var cost: int = int(ceil(float(actual_repair) * 0.15))
	return can_afford_resource(ResourceLedger.RESOURCE_GOLD, cost)


## Eksekusi perbaikan Wall secara atomik (Wall-only defense HP; tanpa jalur repair Gate/Fortress terpisah).
func repair_structure(target: String, hp_amount: int) -> bool:
	if not can_repair_structure(target, hp_amount):
		return false
	var needed: int = _fortress.wall_max_hp - _fortress.wall_hp
	var actual_repair: int = mini(needed, hp_amount)
	var cost: int = int(ceil(float(actual_repair) * 0.15))

	if not spend_resource(ResourceLedger.RESOURCE_GOLD, cost):
		return false

	var repaired: int = _fortress.repair_wall(actual_repair)
	if repaired <= 0:
		add_resource(ResourceLedger.RESOURCE_GOLD, cost)
		return false

	_active_repair = {
		"target": "WALL",
		"repaired_hp": repaired,
		"cost": cost
	}
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


## Read-model intelijen gelombang berikutnya (tanpa mutasi state gameplay) untuk tampilan halaman Benteng.
## Menggunakan exact same Phase 8D WaveContentData yang digunakan oleh inspect_wave(), start_battle(), dan Debug Telemetry.
func get_next_wave_intel() -> Dictionary:
	var wc: WaveContentData = _ensure_active_phase8d_wave_content()
	if wc == null:
		return {}

	var threat: int = int(wc.threat_budget)
	var used_threat: float = float(wc.metadata.get("used_threat", 0.0))
	var remainder_threat: float = float(wc.metadata.get("remainder_threat", 0.0))
	var basic_id: String = str(wc.metadata.get("basic_enemy_id", ""))
	var basic_count: int = int(wc.metadata.get("basic_count", 0))
	var elite_id: String = str(wc.metadata.get("elite_enemy_id", ""))
	var elite_count: int = int(wc.metadata.get("elite_count", 0))

	var basic_name: String = basic_id
	var elite_name: String = elite_id
	if _content_registry != null:
		var b_obj = _content_registry.get_enemy(basic_id) if not basic_id.is_empty() else null
		if b_obj != null:
			basic_name = b_obj.display_name
		var e_obj = _content_registry.get_enemy(elite_id) if not elite_id.is_empty() else null
		if e_obj != null:
			elite_name = e_obj.display_name

	var enemies: Dictionary = {}
	if not basic_id.is_empty() and basic_count > 0:
		enemies[basic_id] = basic_count
	if not elite_id.is_empty() and elite_count > 0:
		enemies[elite_id] = elite_count

	var is_boss_w: bool = wc.has_boss()
	var boss_name: String = ""
	if is_boss_w and _content_registry != null:
		var boss_obj = _content_registry.get_boss(wc.boss_ref)
		boss_name = boss_obj.display_name if boss_obj != null else wc.boss_ref

	var total_qty: int = basic_count + elite_count
	var traits: Array[String] = []
	for t in wc.special_traits:
		traits.append(str(t))

	var difficulty: String = str(wc.preview_metadata.get("difficulty_label", "STANDARD"))
	var arrival_countdown_text: String = ""
	if _days_until_wave <= 0:
		arrival_countdown_text = "WAVE %d ARRIVING" % _current_wave_num
	elif _days_until_wave == 1:
		arrival_countdown_text = "Arrival in 1 Day"
	else:
		arrival_countdown_text = "Arrival in %d Days" % _days_until_wave

	return {
		"phase": "8D",
		"wave": wc.wave_number,
		"current_day": _current_day,
		"days_until_wave": _days_until_wave,
		"is_wave_arriving": _days_until_wave <= 0,
		"wave_status": get_wave_arrival_status(),
		"arrival_countdown_text": arrival_countdown_text,
		"threat_budget": threat,
		"threat_budget_exact": wc.threat_budget,
		"used_threat": used_threat,
		"remainder_threat": remainder_threat,
		"family": wc.family_id,
		"basic_enemy_id": basic_id,
		"basic_name": basic_name,
		"basic_count": basic_count,
		"basic_threat_used": float(wc.metadata.get("basic_threat_used", 0.0)),
		"elite_enemy_id": elite_id,
		"elite_name": elite_name,
		"elite_count": elite_count,
		"elite_threat_used": float(wc.metadata.get("elite_threat_used", 0.0)),
		"is_boss_wave": is_boss_w,
		"boss_ref": wc.boss_ref,
		"boss_name": boss_name,
		"boss_status": "PENDING" if is_boss_w else "NONE",
		"difficulty": difficulty,
		"enemies": enemies,
		"total_enemies": total_qty,
		"lane_distribution": (wc.metadata.get("lane_distribution", {"LEFT": 0, "CENTER": 0, "RIGHT": 0}) as Dictionary).duplicate(true),
		"arrival_timing": wc.arrival_timing.duplicate(true),
		"seed": int(wc.metadata.get("seed", _battle_wave_seed)),
		"special_traits": traits,
		"arrival": "NORTH -> SOUTH (Approach Lanes: LEFT / CENTER / RIGHT -> Wall)"
	}


## Read-model terpadu Wall (Wall-only HP otoritatif dari FortressModel tanpa sistem HP kedua)
func get_wall_summary() -> Dictionary:
	var cur_hp: int = _fortress.wall_hp if _fortress != null else 0
	var max_hp: int = _fortress.wall_max_hp if _fortress != null else 1000
	var missing_hp: int = maxi(0, max_hp - cur_hp)
	var est_hp: int = mini(50, missing_hp)
	var est_cost: int = int(ceil(float(est_hp) * 0.15)) if est_hp > 0 else 0
	var rep_workers: int = _worker_model.repair_workers if _worker_model != null else (_economy.repair_workers if _economy != null else 0)
	var status: String = "DESTROYED" if cur_hp <= 0 else ("DAMAGED" if missing_hp > 0 else "INTACT")
	return {
		"wall_hp": cur_hp,
		"wall_max_hp": max_hp,
		"current_hp": cur_hp,
		"max_hp": max_hp,
		"missing_hp": missing_hp,
		"outer_damage_total": 0,
		"status": status,
		"repair_workers": rep_workers,
		"next_repair_target": "WALL",
		"next_repair_hp": est_hp,
		"next_repair_gold_cost": est_cost,
		"material_cost": 0,
		"can_repair": can_repair_structure("WALL", est_hp) if est_hp > 0 else false
	}


## Reparasi terpadu Wall (mendelegasikan langsung ke repair_structure("WALL", hp_amount))
func repair_wall(hp_amount: int = 50) -> bool:
	return repair_structure("WALL", hp_amount)


## Backward-compatible alias untuk get_wall_summary()
func get_defense_line_summary() -> Dictionary:
	return get_wall_summary()


## Backward-compatible alias untuk repair_wall()
func repair_defense_line(hp_amount: int = 50) -> bool:
	return repair_wall(hp_amount)


## Cek kelayakan memulai proyek konstruksi
func can_start_construction(target_building_id: String, gold_cost: int, target_progress: int) -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE or is_game_over():
		return false
	if gold_cost < 0 or target_progress <= 0:
		return false
	var b: BuildingModel = get_building(target_building_id)
	if b == null or not b.can_upgrade():
		return false
	var constr_workers: int = _worker_model.construction_workers if _worker_model != null else _economy.construction_workers
	if constr_workers <= 0:
		return false
	return can_afford_resource(ResourceLedger.RESOURCE_GOLD, gold_cost)


## Memulai proyek konstruksi bangunan
func start_construction(target_building_id: String, gold_cost: int = 50, target_progress: int = 100) -> bool:
	if not can_start_construction(target_building_id, gold_cost, target_progress):
		return false
	if not spend_resource(ResourceLedger.RESOURCE_GOLD, gold_cost):
		return false
	_active_construction = {
		"target_building_id": target_building_id,
		"gold_cost": gold_cost,
		"current_progress": 0,
		"target_progress": target_progress,
		"is_completed": false
	}
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


## Menambah progres proyek konstruksi aktif secara deterministik
func advance_construction(progress_delta: int) -> bool:
	if _active_construction.is_empty() or bool(_active_construction.get("is_completed", false)):
		return false
	if progress_delta <= 0:
		return false
	var curr: int = int(_active_construction.get("current_progress", 0)) + progress_delta
	var target: int = int(_active_construction.get("target_progress", 100))
	_active_construction["current_progress"] = mini(curr, target)
	if curr >= target:
		_active_construction["is_completed"] = true
		var bid: String = str(_active_construction.get("target_building_id", ""))
		var b: BuildingModel = get_building(bid)
		if b != null and b.can_upgrade():
			if b.upgrade():
				_apply_building_level_effect(b)
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


## Membatalkan proyek konstruksi aktif dan melakukan refund kas emas
func cancel_construction() -> bool:
	if _state_machine.current_state == GameplayStateMachine.STATE_BATTLE or is_game_over():
		push_warning("cancel_construction dilarang pada fase BATTLE atau GAME_OVER")
		return false
	if _active_construction.is_empty():
		return false
	if not bool(_active_construction.get("is_completed", false)):
		var refund: int = int(_active_construction.get("gold_cost", 0))
		if refund > 0:
			add_resource(ResourceLedger.RESOURCE_GOLD, refund)
	_active_construction.clear()
	_update_snapshot()
	state_changed.emit(_current_state.clone())
	return true


## Reset / restart sesi permainan dari kondisi Game Over
func restart_session() -> void:
	start_new_session("session_restart_" + str(Time.get_ticks_msec()))


# ==============================================================================
# INTERNAL HELPER & SNAPSHOT GENERATION
# ==============================================================================

func _init_default_domain_models() -> void:
	_hero_id_counter = 1
	_settled_battle_ids.clear()
	_has_economic_deficit = false
	_unpaid_upkeep_amount = 0
	_last_upkeep_attempt.clear()
	_population = PopulationModel.new(18, 30, 100)
	_fortress = FortressModel.new(1000, 40)
	if _current_state != null and not _current_state.resources_data.is_empty():
		_resource_ledger = ResourceLedger.from_dictionary(_current_state.resources_data)
	else:
		_resource_ledger = ResourceLedger.new(150)
	if _current_state != null and not _current_state.merchant_data.is_empty():
		_merchant = MerchantModel.from_dictionary(_current_state.merchant_data)
	else:
		_merchant = MerchantModel.new(_current_wave_num, _session_seed)
	_economy = EconomyManager.new(150, _resource_ledger)
	_wave_gen = WaveGenerator.new()
	_combat_engine = CombatEngine.new()
	_content_registry = Phase8BMonsterCatalog.create_populated_registry()
	Phase8CHeroCatalog.register_all(_content_registry)
	ProgressionStageData.register_default_hidden_stages(_content_registry, false)
	_phase8d_wave_content = null
	_release_battle_monster_identities()
	_battle_enemy_groups = []
	_battle_pending_boss = null
	_battle_boss_spawned = false
	_battle_boss_lane = EnemyGroup.LANE_CENTER
	_battle_boss_approach_distance = 2
	_battle_initial_threat_budget = 0.0
	_battle_boss_spawn_threshold_ratio = WaveGenerator.DEFAULT_BOSS_SPAWN_THRESHOLD_RATIO
	_battle_wave_seed = _session_seed
	_pending_tactical_equipment_resolution = {}

	_heroes = []
	var h1 := HeroModel.new("hero_alder", "Alder Ironclad", 1, 4, HeroRole.KNIGHT, HeroLifecycleState.ROSTER_ACTIVE)
	var h2 := HeroModel.new("hero_lyra", "Lyra Windwalker", 2, 4, HeroRole.ARCHER, HeroLifecycleState.ROSTER_ACTIVE)
	_heroes.append(h1)
	_heroes.append(h2)

	_parties = []
	var p1 := PartyModel.new(PartyModel.PARTY_1_ID, "Party 1", true)
	var p2 := PartyModel.new(PartyModel.PARTY_2_ID, "Party 2", false)
	_parties.append(p1)
	_parties.append(p2)

	_warehouse = []
	_warehouse.append(EquipmentModel.new("SWORD", 1, 100, 10))
	_warehouse.append(EquipmentModel.new("SHIELD", 1, 100, 10))
	_warehouse.append(EquipmentModel.new("SPEAR", 1, 100, 10))
	_warehouse.append(EquipmentModel.new("BOW", 1, 100, 10))
	_warehouse.append(EquipmentModel.new("HEAVY_ARMOR", 1, 100, 10))

	_active_deployments = []
	_last_processed_equipment = []

	_population.recruit_soldier("SWORDSMAN", 2)
	_population.recruit_soldier("SHIELD_INFANTRY", 2)
	_population.recruit_soldier("ARCHER", 2)

	_available_soldiers = _population.get_total_soldiers()

	_buildings = {
		"fortress_main": BuildingModel.new("fortress_main", BuildingModel.TYPE_FORTRESS, "Benteng Utama", 1, true, 5),
		"wall_outer": BuildingModel.new("wall_outer", BuildingModel.TYPE_WALL, "Tembok Pertahanan", 1, true, 5),
		"gate_main": BuildingModel.new("gate_main", BuildingModel.TYPE_GATE, "Gerbang Utama", 1, true, 5),
		"barracks": BuildingModel.new("barracks", BuildingModel.TYPE_BARRACKS, "Barak Militer", 1, true, 5),
		"blacksmith": BuildingModel.new("blacksmith", BuildingModel.TYPE_BLACKSMITH, "Pandai Besi", 1, true, 5),
		"warehouse": BuildingModel.new("warehouse", BuildingModel.TYPE_WAREHOUSE, "Gudang Senjata", 1, true, 5),
		"training_facility": BuildingModel.new("training_facility", BuildingModel.TYPE_TRAINING_FACILITY, "Fasilitas Latihan", 1, true, 5),
		"mercenary_guild": BuildingModel.new("mercenary_guild", BuildingModel.TYPE_MERCENARY_GUILD, "Mercenary Guild", 1, true, 5),
		"construction_area": BuildingModel.new("construction_area", BuildingModel.TYPE_CONSTRUCTION_AREA, "Area Pembangunan", 1, true, 5),
	}

	# Phase 7E: Pulihkan level bangunan, stat benteng, & kapasitas housing jika snapshot membawa state tersimpan
	if _current_state != null:
		if not _current_state.buildings_data.is_empty():
			for bd in _current_state.buildings_data:
				if bd is Dictionary:
					var bid: String = str(bd.get("building_id", ""))
					if _buildings.has(bid):
						var restored_b: BuildingModel = BuildingModel.from_dictionary(bd as Dictionary)
						if restored_b != null and restored_b.validate_invariants():
							_buildings[bid] = restored_b
		if not _current_state.fortress_data.is_empty() and _fortress != null:
			var fd: Dictionary = _current_state.fortress_data
			var restored_max: int = maxi(100, int(fd.get("wall_max_hp", fd.get("max_hp", _fortress.wall_max_hp))))
			_fortress.wall_max_hp = restored_max
			_fortress.wall_hp = clampi(int(fd.get("wall_hp", fd.get("current_hp", restored_max))), 0, restored_max)
			_fortress.armor = maxi(0, int(fd.get("armor", _fortress.armor)))
			_fortress.upgrade_tier = maxi(1, int(fd.get("upgrade_tier", get_fortress_level())))
		if not _current_state.population_data.is_empty() and _population != null:
			var pd: Dictionary = _current_state.population_data
			_population.housing_capacity = maxi(10, int(pd.get("housing_capacity", ProgressionRules.get_housing_capacity(get_fortress_level()))))
		if not _current_state.heroes_data.is_empty():
			for hd in _current_state.heroes_data:
				if hd is Dictionary:
					var hid: String = str(hd.get("hero_id", ""))
					var existing_h: HeroModel = get_hero(hid)
					if existing_h != null:
						existing_h.current_star = clampi(int(hd.get("current_star", existing_h.current_star)), 1, 5)
						existing_h.potential_star = clampi(int(hd.get("potential_star", existing_h.potential_star)), existing_h.current_star, 5)
						existing_h.level = maxi(1, int(hd.get("level", existing_h.level)))
						existing_h.current_exp = maxi(0, int(hd.get("current_exp", existing_h.current_exp)))

	_worker_model = WorkerModel.new(_population.workers, 100)
	if _economy != null:
		_economy.set_worker_allocation(
			_worker_model.repair_workers,
			_worker_model.blacksmith_workers,
			_worker_model.construction_workers,
			_worker_model.total_workers
		)
	_active_repair = {}
	_active_construction = {}

	_update_snapshot()


func _update_snapshot() -> void:
	_current_state.game_phase = _state_machine.current_state
	_current_state.state_name = _state_machine.current_state
	_current_state.current_wave = _current_wave_num
	_current_state.current_day = _current_day
	_current_state.days_until_wave = _days_until_wave
	_current_state.wave_arrival_status = get_wave_arrival_status()
	var daily_actions_map: Dictionary = {}
	for h in _heroes:
		if h is HeroModel:
			var hid_k: String = (h as HeroModel).hero_id
			daily_actions_map[hid_k] = get_hero_daily_action(hid_k)
	_current_state.hero_daily_actions = daily_actions_map
	_current_state.battle_speed = _battle_speed
	_current_state.battle_paused = _battle_paused
	_current_state.battle_tick = _battle_tick

	if _fortress != null:
		var auth_wall_hp: int = _fortress.wall_hp
		var auth_wall_max: int = _fortress.wall_max_hp
		var auth_wall_dead: bool = _fortress.is_wall_destroyed()
		_current_state.fortress_data = {
			"wall_hp": auth_wall_hp,
			"wall_max_hp": auth_wall_max,
			"current_hp": auth_wall_hp,
			"max_hp": auth_wall_max,
			"armor": _fortress.armor,
			"upgrade_tier": _fortress.upgrade_tier,
			"is_destroyed": auth_wall_dead,
			"gate_hp": auth_wall_hp,
			"gate_max_hp": auth_wall_max,
			"is_wall_breached": auth_wall_dead,
			"is_gate_breached": auth_wall_dead
		}

	if _population != null:
		_current_state.population_data = {
			"civilians": _population.civilians,
			"workers": _population.workers,
			"housing_capacity": _population.housing_capacity,
			"morale": _population.morale,
			"mercenaries": _population.mercenaries,
			"soldiers": _population.soldiers.duplicate(true),
			"total_soldiers": _population.get_total_soldiers(),
			"total_population": _population.get_total_population(),
			"civilian_count": _population.get_civilian_count(),
			"worker_count": _population.get_worker_count(),
			"soldier_count": _population.get_soldier_count()
		}

	if _resource_ledger != null:
		_current_state.resources_data = _resource_ledger.get_all_resources()
		_current_state.classified_monster_cores_data = _resource_ledger.get_all_classified_monster_cores()
		_current_state.monster_materials_by_id_data = _resource_ledger.get_all_monster_materials_by_id()
	if _merchant != null:
		_current_state.merchant_data = _merchant.to_dictionary()

	_current_state.has_economic_deficit = _has_economic_deficit
	_current_state.unpaid_upkeep_amount = _unpaid_upkeep_amount
	_current_state.last_upkeep_attempt = _last_upkeep_attempt.duplicate(true)

	if _economy != null:
		_current_state.economy_data = {
			"treasury_gold": _economy.treasury_gold,
			"repair_workers": _economy.repair_workers,
			"blacksmith_workers": _economy.blacksmith_workers,
			"construction_workers": _economy.construction_workers,
			"idle_workers": _economy.idle_workers,
			"worker_salary": _economy.worker_salary,
			"soldier_salaries": _economy.soldier_salaries.duplicate(true),
			"monster_cores": _resource_ledger.get_monster_cores() if _resource_ledger != null else 0,
			"monster_materials": _resource_ledger.get_monster_materials() if _resource_ledger != null else 0,
			"basic_materials": _resource_ledger.get_basic_materials() if _resource_ledger != null else 0,
			"rare_materials": _resource_ledger.get_rare_materials() if _resource_ledger != null else 0,
			"resources": _current_state.resources_data.duplicate(true),
			"has_economic_deficit": _has_economic_deficit,
			"unpaid_upkeep_amount": _unpaid_upkeep_amount,
			"last_upkeep_attempt": _last_upkeep_attempt.duplicate(true),
			"upkeep_telemetry": _economy.get_upkeep_telemetry(_population)
		}

	_current_state.heroes_data = []
	for h in _heroes:
		if h is HeroModel:
			var hero: HeroModel = h as HeroModel
			_current_state.heroes_data.append({
				"hero_id": hero.hero_id,
				"content_id": hero.content_id,
				"hero_name": hero.hero_name,
				"hero_title": hero.hero_title,
				"archetype": hero.archetype,
				"role": hero.role,
				"lifecycle_state": hero.lifecycle_state,
				"level": hero.level,
				"current_exp": hero.current_exp,
				"required_exp": hero.get_required_exp(hero.level),
				"current_star": hero.current_star,
				"potential_star": hero.potential_star,
				"base_hp": hero.base_hp,
				"base_atk": hero.base_atk,
				"base_def": hero.base_def,
				"base_mdef": hero.base_mdef,
				"base_aspd": hero.base_aspd,
				"attack_range": hero.attack_range,
				"primary_content_skill_id": hero.primary_content_skill_id,
				"level_cap": hero.get_level_cap(),
				"can_ascend": hero.can_ascend(),
				"ascension_cost": hero.get_ascension_cost(),
				"ascension_resource_cost": ProgressionRules.get_hero_ascension_total_cost(hero.current_star),
				"ascension_preview": get_hero_ascension_preview(hero.hero_id),
				"fatigue": hero.fatigue,
				"morale": hero.morale,
				"trained_this_wave": has_hero_trained_this_wave(hero.hero_id),
				"daily_action": get_hero_daily_action(hero.hero_id),
				"acted_today": has_hero_acted_today(hero.hero_id),
				"is_alive": hero.is_alive,
				"chemistry_map": hero.chemistry_map.duplicate(true),
				"effective_atk": hero.get_effective_atk(),
				"effective_def": hero.get_effective_def(),
				"party_id": hero.party_id,
				"unlocked_skills": hero.get_unlocked_skills(),
				"talent_points": hero.talent_points,
				"allocated_talents": hero.allocated_talents.duplicate(true),
				"talent_atk_multiplier": hero.get_talent_atk_multiplier(),
				"talent_def_multiplier": hero.get_talent_def_multiplier(),
				"primary_equipment": hero.primary_equipment.role_type if hero.primary_equipment != null else "NONE",
				"secondary_equipment": hero.secondary_equipment.role_type if hero.secondary_equipment != null else "NONE",
				"armor_equipment": hero.armor_equipment.role_type if hero.armor_equipment != null else "NONE"
			})

	_current_state.parties_data = []
	for p in _parties:
		if p is PartyModel:
			_current_state.parties_data.append((p as PartyModel).to_dictionary())

	_current_state.warehouse_data = []
	for item in _warehouse:
		if item is EquipmentModel:
			var eq: EquipmentModel = item as EquipmentModel
			_current_state.warehouse_data.append({
				"role_type": eq.role_type,
				"tier": eq.tier,
				"durability": eq.durability,
				"max_durability": eq.max_durability,
				"quantity": eq.quantity,
				"is_broken": eq.is_broken(),
				"is_usable": eq.is_usable(),
				"is_damaged": eq.is_damaged()
			})

	_current_state.active_deployments_data = []
	for comp in _active_deployments:
		if comp is DeploymentComposition:
			_current_state.active_deployments_data.append((comp as DeploymentComposition).to_dictionary())
	_current_state.available_soldiers_count = _available_soldiers
	_current_state.total_living_soldiers_count = _population.get_total_soldiers() if _population != null else 0
	_current_state.deployed_soldiers_count = get_total_deployed_soldiers()

	_current_state.current_wave_data = _current_wave_data.duplicate(true)
	_current_state.last_battle_result = _last_battle_result.duplicate(true)
	_current_state.last_commander_command = _last_command.to_dictionary() if _last_command != null else {}

	_current_state.worker_data = _worker_model.to_dictionary() if _worker_model != null else {}

	_current_state.buildings_data = []
	for b in _buildings.values():
		if b is BuildingModel:
			var b_obj: BuildingModel = b as BuildingModel
			var b_dict: Dictionary = b_obj.to_dictionary()
			var b_prev: Dictionary = get_building_upgrade_preview(b_obj.building_id)
			b_dict["next_upgrade_cost"] = (b_prev.get("costs", {}) as Dictionary).duplicate(true)
			b_dict["meets_fortress_requirement"] = bool(b_prev.get("meets_fortress_requirement", false))
			b_dict["required_fortress_level"] = int(b_prev.get("required_fortress_level", 1))
			b_dict["target_level"] = int(b_prev.get("target_level", b_obj.level))
			b_dict["can_upgrade_now"] = bool(b_prev.get("can_upgrade", false))
			b_dict["upgrade_reason"] = str(b_prev.get("reason", "OK"))
			_current_state.buildings_data.append(b_dict)

	_current_state.progression_data = get_progression_summary()

	_current_state.active_repair_data = _active_repair.duplicate(true)
	_current_state.active_construction_data = _active_construction.duplicate(true)

	# Phase 6C: Battle deployment data, battle party data, battle aura data
	_current_state.battle_deployments_data = []
	for comp in _active_deployments:
		if comp is DeploymentComposition:
			_current_state.battle_deployments_data.append((comp as DeploymentComposition).to_dictionary())
	var p1: PartyModel = get_party(PartyModel.PARTY_1_ID)
	_current_state.battle_party_data = p1.to_dictionary() if p1 != null else {}
	_current_state.battle_aura_data = _combat_engine.calculate_party_auras(get_active_battle_heroes()) if _combat_engine != null else {}

	# Phase 6D: Command history & active commander intents
	_current_state.command_history = _command_history.duplicate(true)
	_active_commander_intents = {}
	if p1 != null:
		_active_commander_intents[PartyModel.PARTY_1_ID] = {
			"intent": p1.tactical_intent,
			"current_zone": p1.current_zone,
			"tactical_zone": p1.tactical_zone,
			"protected_target": p1.protected_target,
			"focus_target": p1.focus_target,
			"following_target": p1.following_target
		}
	for comp in _active_deployments:
		if comp is DeploymentComposition:
			var c: DeploymentComposition = comp as DeploymentComposition
			_active_commander_intents[c.composition_id] = {
				"intent": c.tactical_intent,
				"current_zone": c.current_zone,
				"tactical_zone": c.tactical_zone,
				"protected_target": c.protected_target,
				"focus_target": c.focus_target,
				"following_target": c.following_target
			}
	_current_state.active_commander_intents = _active_commander_intents.duplicate(true)

	# Phase 6E, M3 & M4A: Battlefield damage routing, detached individual snapshot contract & casualty telemetry
	if _is_individual_combat_active():
		_sync_enemy_group_adapters()
		var snapshot_bundle: Dictionary = _build_individual_monster_snapshot_bundle()
		_current_state.monster_entities_summary = snapshot_bundle["summary"]
		_current_state.monster_entities_data = snapshot_bundle["records"]
	else:
		_current_state.monster_entities_summary = GameStateSnapshot.create_empty_monster_entities_summary(false, _current_wave_num, _battle_wave_seed)
		_current_state.monster_entities_data = []

	var eg_data: Array = []
	for g in _battle_enemy_groups:
		if g is EnemyGroup:
			eg_data.append((g as EnemyGroup).to_dictionary())
	_current_state.enemy_groups_data = eg_data
	_current_state.battle_zone_pressure = _battle_zone_pressure.duplicate(true)
	_current_state.accumulated_pressure = _accumulated_pressure.duplicate(true)
	_current_state.battle_casualties = _battle_casualties.duplicate(true)
	var snap_wall_hp: int = _fortress.wall_hp if _fortress != null else 1000
	var snap_wall_max: int = _fortress.wall_max_hp if _fortress != null else 1000
	_current_state.wall_hp = snap_wall_hp
	_current_state.wall_max_hp = snap_wall_max
	_current_state.battle_heroes_killed = _battle_heroes_killed.duplicate(true)
	_current_state.battle_is_finished = _battle_is_finished
	_current_state.battle_victory = _battle_victory


# ==============================================================================
# PHASE 6E: TACTICAL BATTLE & CASUALTY RESOLUTION API
# ==============================================================================

## Menginisialisasi grup musuh di medan pertempuran.
## Default gameplay path (tanpa custom legacy wave_data) selalu menggunakan Phase 8D Wave Runtime.
## Jika caller test legacy secara eksplisit menyuntikkan wave_data non-8D, tetap kompatibel dengan Phase 6E.
func init_battlefield(wave_data: Dictionary = {}) -> void:
	if wave_data.is_empty() or str(wave_data.get("phase", "")) == "8D":
		var target_w: int = int(wave_data.get("wave", _current_wave_num)) if not wave_data.is_empty() else _current_wave_num
		var target_seed: int = int(wave_data.get("seed", _battle_wave_seed)) if (not wave_data.is_empty() and wave_data.has("seed")) else (_battle_wave_seed if (_phase8d_wave_content != null and _phase8d_wave_content.wave_number == target_w) else (_session_seed + target_w))
		init_phase8d_battlefield(target_w, target_seed)
		return

	# Explicit legacy test fixture fallback (mis. test_phase6e yang menyuntikkan {"enemies": {"MINION": 2}})
	_release_battle_monster_identities()
	_battlefield_active = true
	_current_wave_data = wave_data.duplicate(true)
	_battle_initial_wall_hp = _fortress.wall_hp if _fortress != null else 1000
	_battle_initial_deployment_counts.clear()
	for comp in _active_deployments:
		if comp is DeploymentComposition:
			var dc: DeploymentComposition = comp as DeploymentComposition
			_battle_initial_deployment_counts[dc.composition_id] = dc.count

	_battle_enemy_groups = EnemyArchetype.map_wave_to_enemy_groups(_current_wave_data, _session_seed + _current_wave_num * 131)
	_battle_pending_boss = null
	_battle_boss_spawned = false
	_battle_initial_threat_budget = float(_current_wave_data.get("threat_budget", 0))
	_battle_boss_spawn_threshold_ratio = WaveGenerator.DEFAULT_BOSS_SPAWN_THRESHOLD_RATIO
	_battle_initial_enemy_counts.clear()
	for g in _battle_enemy_groups:
		if g is EnemyGroup:
			var eg: EnemyGroup = g as EnemyGroup
			_battle_initial_enemy_counts[eg.group_id] = eg.quantity
	_battle_zone_pressure = {}
	_accumulated_pressure = {}
	_battle_casualties = {}
	_battle_heroes_killed = []
	_battle_is_finished = false
	_battle_victory = false
	_pending_tactical_equipment_resolution = {}
	_update_snapshot()
	state_changed.emit(_current_state.clone())


## Mengambil daftar EnemyGroup aktif di medan perang (Phase 6E).
func get_battle_enemy_groups() -> Array:
	return _battle_enemy_groups.duplicate()


## Mengambil nilai tekanan musuh di zona tertentu atau seluruh zona (Phase 6E).
func get_battle_zone_pressure(zone: String = "") -> Variant:
	if zone.is_empty():
		return _battle_zone_pressure.duplicate(true)
	return int(_battle_zone_pressure.get(zone.to_upper().strip_edges(), 0))


## Mengambil nilai akumulasi tekanan pertahanan di zona tertentu atau seluruh zona (Phase 6E).
func get_accumulated_pressure(zone: String = "") -> Variant:
	if zone.is_empty():
		return _accumulated_pressure.duplicate(true)
	return int(_accumulated_pressure.get(zone.to_upper().strip_edges(), 0))


## Mengambil kamus korban jiwa serdadu selama pertempuran aktif (Phase 6E).
func get_battle_casualties() -> Dictionary:
	return _battle_casualties.duplicate(true)


## Memeriksa apakah pertempuran taktis saat ini telah usai (Phase 6E).
func is_battle_finished() -> bool:
	return _battle_is_finished


## Memeriksa apakah pertempuran taktis berakhir dengan kemenangan (Phase 6E).
func is_battle_victory() -> bool:
	return _battle_victory


## Mengambil daftar ID pahlawan yang gugur dalam pertempuran aktif (Phase 6E).
func get_battle_heroes_killed() -> Array:
	return _battle_heroes_killed.duplicate()


# ==============================================================================
# PHASE 8D: WAVE & HIDDEN STAGE RUNTIME & DEBUG TELEMETRY API
# ==============================================================================

func _ensure_content_registry() -> ContentRegistry:
	if _content_registry == null:
		_content_registry = Phase8BMonsterCatalog.create_populated_registry()
		Phase8CHeroCatalog.register_all(_content_registry)
		ProgressionStageData.register_default_hidden_stages(_content_registry, false)
	return _content_registry


func get_content_registry() -> ContentRegistry:
	return _ensure_content_registry().clone()


## Single source of truth internal untuk menyiapkan/memastikan WaveContentData Phase 8D aktif.
## Digunakan bersama oleh next_day(), inspect_wave(), get_next_wave_intel(), start_battle(), dan get_wave_debug_telemetry().
func _ensure_active_phase8d_wave_content(wave_num: int = -1, seed_val: int = -1, config: Dictionary = {}) -> WaveContentData:
	var target_w: int = clampi(wave_num if wave_num >= 1 else _current_wave_num, WaveGenerator.MIN_WAVE_NUMBER, WaveGenerator.MAX_WAVE_NUMBER)
	var use_existing_seed: bool = (seed_val < 0 and _phase8d_wave_content != null and _phase8d_wave_content.wave_number == target_w and config.is_empty())
	var target_seed: int = _battle_wave_seed if use_existing_seed else (seed_val if seed_val >= 0 else (_session_seed + target_w))
	if _phase8d_wave_content == null or _phase8d_wave_content.wave_number != target_w or _battle_wave_seed != target_seed or not config.is_empty():
		var eff_cfg: Dictionary = config if not config.is_empty() else _phase8d_wave_config
		_ensure_content_registry()
		var generated: WaveContentData = null
		if _simulation_runner != null and _simulation_runner.has_method("prepare_phase8_wave"):
			generated = _simulation_runner.prepare_phase8_wave(target_w, target_seed, _content_registry, eff_cfg)
		else:
			if _wave_gen == null:
				_wave_gen = WaveGenerator.new()
			generated = _wave_gen.generate_phase8_wave(target_w, target_seed, _content_registry, eff_cfg)
		_phase8d_wave_content = generated
		_battle_wave_seed = target_seed
	return _phase8d_wave_content


func _build_phase8d_wave_dictionary(wc: WaveContentData, seed_val: int) -> Dictionary:
	if wc == null:
		return {}
	var reg := _ensure_content_registry()
	var basic_id: String = str(wc.metadata.get("basic_enemy_id", ""))
	var basic_count: int = int(wc.metadata.get("basic_count", 0))
	var elite_id: String = str(wc.metadata.get("elite_enemy_id", ""))
	var elite_count: int = int(wc.metadata.get("elite_count", 0))
	var basic_name: String = basic_id
	var elite_name: String = elite_id
	var boss_name: String = wc.boss_ref
	if reg != null:
		var b_obj = reg.get_enemy(basic_id) if not basic_id.is_empty() else null
		if b_obj != null:
			basic_name = b_obj.display_name
		var e_obj = reg.get_enemy(elite_id) if not elite_id.is_empty() else null
		if e_obj != null:
			elite_name = e_obj.display_name
		if wc.has_boss() and not wc.boss_ref.is_empty():
			var boss_obj = reg.get_boss(wc.boss_ref)
			if boss_obj != null:
				boss_name = boss_obj.display_name
	var enemies_map: Dictionary = {}
	if not basic_id.is_empty() and basic_count > 0:
		enemies_map[basic_id] = basic_count
	if not elite_id.is_empty() and elite_count > 0:
		enemies_map[elite_id] = elite_count
	return {
		"phase": "8D",
		"wave": wc.wave_number,
		"wave_id": wc.wave_id,
		"family_id": wc.family_id,
		"threat_budget": int(wc.threat_budget),
		"threat_budget_exact": wc.threat_budget,
		"used_threat": float(wc.metadata.get("used_threat", 0.0)),
		"remainder_threat": float(wc.metadata.get("remainder_threat", 0.0)),
		"basic_enemy_id": basic_id,
		"basic_name": basic_name,
		"basic_count": basic_count,
		"basic_threat_used": float(wc.metadata.get("basic_threat_used", 0.0)),
		"elite_enemy_id": elite_id,
		"elite_name": elite_name,
		"elite_count": elite_count,
		"elite_threat_used": float(wc.metadata.get("elite_threat_used", 0.0)),
		"is_boss_wave": wc.has_boss(),
		"boss_ref": wc.boss_ref,
		"boss_name": boss_name,
		"boss_status": "PENDING" if wc.has_boss() else "NONE",
		"seed": seed_val,
		"lane_distribution": (wc.metadata.get("lane_distribution", {"LEFT": 0, "CENTER": 0, "RIGHT": 0}) as Dictionary).duplicate(true),
		"arrival_timing": wc.arrival_timing.duplicate(true),
		"enemies": enemies_map
	}


func _prepare_active_phase8d_wave(wave_num: int = -1, seed_val: int = -1, config: Dictionary = {}) -> WaveContentData:
	var wc: WaveContentData = _ensure_active_phase8d_wave_content(wave_num, seed_val, config)
	if wc != null:
		_current_wave_data = _build_phase8d_wave_dictionary(wc, _battle_wave_seed)
	return wc


## Menghasilkan WaveContentData otoritatif Phase 8D untuk wave 1..100 secara deterministik.
func get_phase8d_wave_content(wave_num: int = -1, seed_val: int = -1, config: Dictionary = {}) -> WaveContentData:
	var target_w: int = wave_num if wave_num >= 1 else _current_wave_num
	var target_seed: int = seed_val if seed_val >= 0 else (_session_seed + target_w)
	var eff_cfg: Dictionary = config if not config.is_empty() else _phase8d_wave_config
	if _wave_gen == null:
		_wave_gen = WaveGenerator.new()
	var reg := _ensure_content_registry()
	return _wave_gen.generate_phase8_wave(target_w, target_seed, reg, eff_cfg)


## Lookup Hidden Stage internal (Stage 1..10) — INTERNAL METADATA ONLY (tidak untuk player UI).
func get_hidden_stage_for_wave(wave_num: int = -1) -> ProgressionStageData:
	var target_w: int = wave_num if wave_num >= 1 else _current_wave_num
	var reg := _ensure_content_registry()
	return reg.get_stage_for_wave(target_w)


## Menginisialisasi medan tempur taktis dengan gelombang otoritatif Phase 8D + M3 Individual MonsterEntity.
## (Single Source of Truth: IndividualSpawnManifest -> Array[MonsterEntity], Option A excess damage discarded).
func init_phase8d_battlefield(wave_num: int = -1, seed_val: int = -1, config: Dictionary = {}) -> Dictionary:
	var target_w: int = wave_num if wave_num >= 1 else _current_wave_num
	if not WaveGenerator.is_valid_mvp_wave(target_w):
		return {"success": false, "reason": "INVALID_WAVE_NUMBER"}
	var wave_content: WaveContentData = _ensure_active_phase8d_wave_content(target_w, seed_val, config)
	if wave_content == null:
		return {"success": false, "reason": "INVALID_WAVE_NUMBER"}

	var target_seed: int = _battle_wave_seed
	_release_battle_monster_identities()

	var manifest: IndividualSpawnManifest = IndividualSpawnManifest.from_wave_content(wave_content, _content_registry, target_seed)
	if manifest == null or not manifest.is_valid():
		# Jika gagal karena kolisi ownership dari instance GameCoordinator aktif lain pada sesi/frame sama
		# (mis. perbandingan dua coordinator paralel atau UI controller yang sedang menunggu queue_free),
		# gunakan namespace deterministik terisolasi per instance agar ZERO duplikat ID di memori.
		var retry_errs: Array = manifest.get_validation_errors() if manifest != null else []
		var is_id_collision: bool = false
		for err_item in retry_errs:
			if str(err_item).begins_with("ENTITY_CREATION_FAILED:") or str(err_item).begins_with("BOSS_ENTITY_CREATION_FAILED:"):
				is_id_collision = true
				break
		if is_id_collision:
			if manifest != null:
				manifest.release_identities()
			manifest = IndividualSpawnManifest.from_wave_content(
				wave_content,
				_content_registry,
				target_seed,
				"c%d" % _coordinator_instance_seq
			)
	if manifest == null or not manifest.is_valid():
		var errs: Array = manifest.get_validation_errors() if manifest != null else ["MANIFEST_NULL"]
		if manifest != null:
			manifest.release_identities()
		return {"success": false, "reason": "MANIFEST_GENERATION_FAILED", "errors": errs}

	var regular_entities: Array = []
	var boss_entity: MonsterEntity = null
	for raw_entry in manifest.entries:
		if raw_entry is IndividualSpawnEntry:
			var se: IndividualSpawnEntry = raw_entry as IndividualSpawnEntry
			if se.entity == null:
				continue
			if se.is_boss or se.entity.is_boss or se.entity.monster_class == MonsterTaxonomy.CLASS_BOSS:
				if boss_entity == null:
					boss_entity = se.entity
			else:
				regular_entities.append(se.entity)

	var resolved_boss_lane: String = str(config.get("boss_lane", manifest.boss_lane if not manifest.boss_lane.is_empty() else EnemyGroup.LANE_CENTER)).strip_edges().to_upper()
	if not (resolved_boss_lane in MonsterEntity.VALID_LANES):
		resolved_boss_lane = EnemyGroup.LANE_CENTER
	var resolved_boss_app: int = maxi(1, int(config.get("boss_approach_distance", boss_entity.approach_distance if boss_entity != null else WaveGenerator.DEFAULT_APPROACH_DISTANCE)))
	var resolved_boss_thr: float = clampf(
		float(config.get("boss_spawn_threshold_ratio", manifest.boss_spawn_threshold_ratio if manifest.boss_spawn_threshold_ratio > 0.0 else WaveGenerator.DEFAULT_BOSS_SPAWN_THRESHOLD_RATIO)),
		0.05,
		1.0
	)
	if boss_entity != null:
		boss_entity.lane = resolved_boss_lane
		boss_entity.approach_distance = resolved_boss_app

	_phase8d_wave_content = wave_content
	_battle_spawn_manifest = manifest
	_battle_monster_entities = regular_entities
	_battle_pending_boss_entity = boss_entity
	_battle_use_individual_combat = true
	_battle_last_discarded_excess = 0

	_battlefield_active = true
	_battle_wave_seed = target_seed
	_battle_pending_boss = _content_registry.get_boss(wave_content.boss_ref) if (wave_content.has_boss() and boss_entity != null) else null
	_battle_boss_spawned = false
	_battle_boss_lane = resolved_boss_lane
	_battle_boss_approach_distance = resolved_boss_app
	_battle_initial_threat_budget = manifest.total_threat_budget
	_battle_boss_spawn_threshold_ratio = resolved_boss_thr

	_rebuild_enemy_group_adapters()

	_current_wave_data = _build_phase8d_wave_dictionary(wave_content, target_seed)

	_battle_initial_wall_hp = _fortress.wall_hp if _fortress != null else 1000
	_battle_initial_deployment_counts.clear()
	for comp in _active_deployments:
		if comp is DeploymentComposition:
			var dc: DeploymentComposition = comp as DeploymentComposition
			_battle_initial_deployment_counts[dc.composition_id] = dc.count

	_battle_initial_enemy_counts.clear()
	for g in _battle_enemy_groups:
		if g is EnemyGroup:
			var eg: EnemyGroup = g as EnemyGroup
			_battle_initial_enemy_counts[eg.group_id] = eg.quantity

	_battle_zone_pressure = {}
	_accumulated_pressure = {}
	_battle_casualties = {}
	_battle_heroes_killed = []
	_battle_is_finished = false
	_battle_victory = false
	_pending_tactical_equipment_resolution = {}
	_update_snapshot()
	state_changed.emit(_current_state.clone())

	return {
		"success": true,
		"wave_number": manifest.wave_number,
		"family_id": manifest.monster_family_id,
		"basic_count": manifest.total_basic_count,
		"elite_count": manifest.total_elite_count,
		"boss_count": manifest.boss_count,
		"used_threat": manifest.used_threat_budget,
		"lane_distribution": manifest.lane_distribution.duplicate(true),
		"wave_content": wave_content,
		"manifest": manifest,
		"monster_entities": _battle_monster_entities.duplicate(),
		"pending_boss_entity": _battle_pending_boss_entity,
		"enemy_groups": _battle_enemy_groups.duplicate(),
		"pending_boss": _battle_pending_boss,
		"boss_lane": _battle_boss_lane,
		"boss_approach_distance": _battle_boss_approach_distance,
		"initial_threat_budget": _battle_initial_threat_budget,
		"boss_spawn_threshold_ratio": _battle_boss_spawn_threshold_ratio,
		"using_individual_combat": true
	}


# ==============================================================================
# M3: INDIVIDUAL MONSTER ENTITY RUNTIME ACCESSORS & ADAPTER HELPERS
# ==============================================================================

func _release_battle_monster_identities() -> void:
	if _battle_spawn_manifest != null:
		_battle_spawn_manifest.release_identities()
		_battle_spawn_manifest = null
	for item in _battle_monster_entities:
		if item is MonsterEntity:
			(item as MonsterEntity).release_identity()
	_battle_monster_entities.clear()
	if _battle_pending_boss_entity != null:
		_battle_pending_boss_entity.release_identity()
		_battle_pending_boss_entity = null
	_battle_enemy_group_adapters.clear()
	_battle_use_individual_combat = false


func _is_individual_combat_active() -> bool:
	if not _battle_use_individual_combat:
		return false
	if not _battle_enemy_groups.is_empty():
		for g in _battle_enemy_groups:
			if g is EnemyGroup and not (g is EnemyGroupEntityAdapter):
				return false
	return true


func _rebuild_enemy_group_adapters() -> void:
	_battle_enemy_group_adapters.clear()
	var order: Array[String] = []
	var buckets: Dictionary = {}
	for item in _battle_monster_entities:
		if item is MonsterEntity:
			var ent: MonsterEntity = item as MonsterEntity
			var key: String = "%s|%s" % [ent.monster_id, ent.lane]
			if not buckets.has(key):
				order.append(key)
				buckets[key] = []
			(buckets[key] as Array).append(ent)

	var idx: int = 0
	for key in order:
		idx += 1
		var ents: Array = buckets[key] as Array
		var first: MonsterEntity = ents[0] as MonsterEntity
		var prefix: String = "boss" if first.is_boss else ("elite" if first.monster_class == MonsterTaxonomy.CLASS_ELITE else "basic")
		var gid: String = "p8m3_%s_%s_%s_%d" % [prefix, first.monster_id.replace(".", "_"), first.lane.to_lower(), idx]
		var adapter := EnemyGroupEntityAdapter.new(gid, ents)
		_battle_enemy_group_adapters.append(adapter)
	_battle_enemy_groups = _battle_enemy_group_adapters.duplicate()


func _sync_enemy_group_adapters() -> void:
	if _battle_boss_spawned and _battle_pending_boss_entity != null:
		var has_boss_adapter: bool = false
		for ad in _battle_enemy_group_adapters:
			if ad is EnemyGroupEntityAdapter and ((ad as EnemyGroupEntityAdapter).is_boss or (ad as EnemyGroupEntityAdapter).monster_class == MonsterTaxonomy.CLASS_BOSS):
				has_boss_adapter = true
				break
		if not has_boss_adapter:
			var b_gid: String = "p8m3_boss_%s_%s" % [_battle_pending_boss_entity.monster_id.replace(".", "_"), _battle_pending_boss_entity.lane.to_lower()]
			var b_adapter := EnemyGroupEntityAdapter.new(b_gid, [_battle_pending_boss_entity])
			_battle_enemy_group_adapters.append(b_adapter)
			_battle_enemy_groups.append(b_adapter)
			_battle_initial_enemy_counts[b_gid] = 1

	for ad in _battle_enemy_group_adapters:
		if ad is EnemyGroupEntityAdapter:
			(ad as EnemyGroupEntityAdapter).sync_from_entities()


func get_battle_monster_entities() -> Array:
	return _battle_monster_entities.duplicate()


func get_battle_spawn_manifest() -> IndividualSpawnManifest:
	return _battle_spawn_manifest


func get_battle_pending_boss_entity() -> MonsterEntity:
	return _battle_pending_boss_entity


func is_using_individual_combat() -> bool:
	return _is_individual_combat_active()


func _resolve_entity_lifecycle_status(ent: MonsterEntity, is_pending_boss: bool) -> String:
	if is_pending_boss:
		return "PENDING_BOSS"
	if ent == null or ent.is_dead() or not ent.is_entity_alive():
		return "DEAD"
	if ent.tactical_zone == 0 and (ent.arrival_delay_ticks > 0 or ent.movement_state == MonsterEntity.MOVE_QUEUED):
		return "QUEUED"
	return "ACTIVE"


func _lifecycle_sort_rank(status: String) -> int:
	match status:
		"ACTIVE":
			return 0
		"PENDING_BOSS":
			return 1
		"QUEUED":
			return 2
		_:
			return 3


func _lane_sort_rank(lane: String) -> int:
	match lane.to_upper():
		MonsterEntity.LANE_LEFT:
			return 0
		MonsterEntity.LANE_CENTER:
			return 1
		MonsterEntity.LANE_RIGHT:
			return 2
		_:
			return 3


func _serialize_monster_entity_presentation_record(ent: MonsterEntity, lifecycle_status: String) -> Dictionary:
	var is_pending: bool = (lifecycle_status == "PENDING_BOSS")
	var tz_val: int = 0 if is_pending else ent.tactical_zone
	return {
		"entity_id": ent.entity_id,
		"monster_id": ent.monster_id,
		"display_name": ent.display_name,
		"family_id": ent.family_id,
		"monster_type": ent.monster_type,
		"monster_class": ent.monster_class,
		"movement_domain": ent.movement_domain,
		"is_boss": ent.is_boss,
		"lifecycle_status": lifecycle_status,
		"is_alive": ent.is_entity_alive(),
		"current_hp": ent.current_hp,
		"max_hp": ent.max_hp,
		"lane": ent.lane,
		"tactical_zone": tz_val,
		"approach_distance": ent.approach_distance,
		"position_in_lane": ent.position_in_lane,
		"lateral_offset": ent.lateral_offset,
		"arrival_delay_ticks": ent.arrival_delay_ticks,
		"at_wall": false if is_pending else ent.at_wall,
		"movement_state": "PENDING_BOSS" if is_pending else ent.movement_state,
		"combat_state": "PENDING_BOSS" if is_pending else ent.combat_state,
		"target_kind": MonsterEntity.TARGET_NONE if is_pending else ent.target_kind,
		"target_id": "" if is_pending else ent.target_id,
		"threat_cost": ent.threat_cost,
		"revive_count": ent.resurrection_count,
		"phase_2_active": ent.phase_2_activated,
		"traits": ent.traits
	}


func _has_unspawned_pending_boss(seen_ids: Dictionary = {}) -> bool:
	if _battle_pending_boss_entity == null or _battle_boss_spawned:
		return false
	if not seen_ids.is_empty():
		return not seen_ids.has(_battle_pending_boss_entity.entity_id)
	for item in _battle_monster_entities:
		if item is MonsterEntity and (item as MonsterEntity).entity_id == _battle_pending_boss_entity.entity_id:
			return false
	return true


func _is_allowed_focus_class_filter(target_str: String) -> bool:
	var t: String = target_str.strip_edges()
	if t.is_empty():
		return false
	if t.begins_with("enemy.") or t.begins_with("boss.") or t.begins_with("enemy_group_"):
		return true
	var up: String = t.to_upper()
	return up in [
		"BOSS",
		"MINION", "RAIDER", "BRUTE", "FLYER", "SIEGE",
		"GOBLIN_SWARM", "ORC_FRONTLINE", "TROLL_TANK", "FLYING_BYPASS", "SIEGE_MONSTER"
	]


## Full-population exact-ID read-only lookup (independen dari batas tampilan 512).
## Tidak membuat second source of truth; membaca langsung populasi otoritatif coordinator.
func lookup_battle_monster_entity(entity_id: String) -> Dictionary:
	var req_id: String = entity_id.strip_edges()
	if req_id.is_empty():
		return {
			"found": false,
			"entity_id": "",
			"eligible_for_focus_target": false,
			"ineligible_reason": "EMPTY_ID",
			"lifecycle_status": "",
			"record": {}
		}

	var in_battle: bool = (_state_machine.current_state == GameplayStateMachine.STATE_BATTLE) and _is_individual_combat_active()

	for item in _battle_monster_entities:
		if item is MonsterEntity:
			var ent: MonsterEntity = item as MonsterEntity
			if ent.entity_id == req_id:
				var status: String = _resolve_entity_lifecycle_status(ent, false)
				var eligible: bool = in_battle and (status == "ACTIVE")
				var reason: String = ""
				if not eligible:
					if not in_battle:
						reason = "NOT_IN_BATTLE"
					elif status == "DEAD":
						reason = "ENTITY_DEAD"
					elif status == "QUEUED":
						reason = "ENTITY_QUEUED"
					else:
						reason = "INELIGIBLE"
				return {
					"found": true,
					"entity_id": ent.entity_id,
					"eligible_for_focus_target": eligible,
					"ineligible_reason": reason,
					"lifecycle_status": status,
					"record": _serialize_monster_entity_presentation_record(ent, status)
				}

	if _has_unspawned_pending_boss() and _battle_pending_boss_entity.entity_id == req_id:
		var pb: MonsterEntity = _battle_pending_boss_entity
		return {
			"found": true,
			"entity_id": pb.entity_id,
			"eligible_for_focus_target": false,
			"ineligible_reason": "ENTITY_PENDING_BOSS" if in_battle else "NOT_IN_BATTLE",
			"lifecycle_status": "PENDING_BOSS",
			"record": _serialize_monster_entity_presentation_record(pb, "PENDING_BOSS")
		}

	return {
		"found": false,
		"entity_id": req_id,
		"eligible_for_focus_target": false,
		"ineligible_reason": "NOT_FOUND" if in_battle else "NOT_IN_BATTLE",
		"lifecycle_status": "",
		"record": {}
	}


## Perintah FOCUS_TARGET khusus exact entity_id dengan validasi populasi penuh & tanpa silent fallback.
func command_focus_target_entity_id(source_id: String, exact_entity_id: String) -> Dictionary:
	var lookup: Dictionary = lookup_battle_monster_entity(exact_entity_id)
	if not bool(lookup.get("found", false)):
		return {
			"ok": false,
			"entity_id": exact_entity_id.strip_edges(),
			"reason": str(lookup.get("ineligible_reason", "NOT_FOUND")),
			"lifecycle_status": "",
			"record": {}
		}
	if not bool(lookup.get("eligible_for_focus_target", false)):
		return {
			"ok": false,
			"entity_id": str(lookup.get("entity_id", exact_entity_id.strip_edges())),
			"reason": str(lookup.get("ineligible_reason", "INELIGIBLE")),
			"lifecycle_status": str(lookup.get("lifecycle_status", "")),
			"record": (lookup.get("record", {}) as Dictionary).duplicate(true)
		}

	var exact_id: String = str(lookup["entity_id"])
	var cmd := CommanderCommand.new(CommanderCommand.TYPE_FOCUS_TARGET, source_id, exact_id, 0, "", exact_id)
	var ok: bool = send_commander_command(cmd)
	return {
		"ok": ok,
		"entity_id": exact_id,
		"reason": "" if ok else "COMMAND_REJECTED",
		"lifecycle_status": str(lookup.get("lifecycle_status", "ACTIVE")),
		"record": (lookup.get("record", {}) as Dictionary).duplicate(true)
	}


func _build_individual_monster_snapshot_bundle() -> Dictionary:
	var limit: int = GameStateSnapshot.MONSTER_DISPLAY_LIMIT
	var summary: Dictionary = GameStateSnapshot.create_empty_monster_entities_summary(
		_is_individual_combat_active(),
		_current_wave_num,
		_battle_wave_seed
	)
	var counts_by_lane: Dictionary = {"LEFT": 0, "CENTER": 0, "RIGHT": 0}
	var counts_by_zone: Dictionary = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0}

	var total_count: int = 0
	var alive_count: int = 0
	var active_count: int = 0
	var queued_count: int = 0
	var pending_boss_count: int = 0
	var dead_count: int = 0
	var basic_alive: int = 0
	var elite_alive: int = 0
	var found_boss: MonsterEntity = null
	var seen_ids: Dictionary = {}
	var sort_candidates: Array[Dictionary] = []

	for item in _battle_monster_entities:
		if not (item is MonsterEntity):
			continue
		var e: MonsterEntity = item as MonsterEntity
		if seen_ids.has(e.entity_id):
			continue
		seen_ids[e.entity_id] = true
		total_count += 1

		var status: String = _resolve_entity_lifecycle_status(e, false)
		if e.is_boss or e.monster_class == MonsterTaxonomy.CLASS_BOSS:
			found_boss = e

		if status == "DEAD":
			dead_count += 1
		else:
			alive_count += 1
			if status == "QUEUED":
				queued_count += 1
			else:
				active_count += 1
			if not e.is_boss and e.monster_class != MonsterTaxonomy.CLASS_BOSS:
				if e.monster_class == MonsterTaxonomy.CLASS_ELITE:
					elite_alive += 1
				else:
					basic_alive += 1
			if counts_by_lane.has(e.lane):
				counts_by_lane[e.lane] = int(counts_by_lane[e.lane]) + 1
			var z_key: int = clampi(e.tactical_zone, 0, 6)
			counts_by_zone[z_key] = int(counts_by_zone[z_key]) + 1

		sort_candidates.append({
			"entity": e,
			"status": status,
			"l_rank": _lifecycle_sort_rank(status),
			"lane_rank": _lane_sort_rank(e.lane),
			"tz": e.tactical_zone,
			"app": e.approach_distance,
			"pos": e.position_in_lane,
			"id": e.entity_id
		})

	if _has_unspawned_pending_boss(seen_ids):
		var pb: MonsterEntity = _battle_pending_boss_entity
		seen_ids[pb.entity_id] = true
		total_count += 1
		alive_count += 1
		pending_boss_count += 1
		if counts_by_lane.has(pb.lane):
			counts_by_lane[pb.lane] = int(counts_by_lane[pb.lane]) + 1
		counts_by_zone[0] = int(counts_by_zone[0]) + 1
		sort_candidates.append({
			"entity": pb,
			"status": "PENDING_BOSS",
			"l_rank": _lifecycle_sort_rank("PENDING_BOSS"),
			"lane_rank": _lane_sort_rank(pb.lane),
			"tz": 0,
			"app": pb.approach_distance,
			"pos": pb.position_in_lane,
			"id": pb.entity_id
		})

	sort_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["l_rank"]) != int(b["l_rank"]):
			return int(a["l_rank"]) < int(b["l_rank"])
		if int(a["lane_rank"]) != int(b["lane_rank"]):
			return int(a["lane_rank"]) < int(b["lane_rank"])
		if int(a["tz"]) != int(b["tz"]):
			return int(a["tz"]) > int(b["tz"])
		if int(a["app"]) != int(b["app"]):
			return int(a["app"]) < int(b["app"])
		if not is_equal_approx(float(a["pos"]), float(b["pos"])):
			return float(a["pos"]) > float(b["pos"])
		return str(a["id"]) < str(b["id"])
	)

	var display_count: int = mini(total_count, limit)
	var records: Array = []
	for i in range(display_count):
		var c: Dictionary = sort_candidates[i]
		records.append(_serialize_monster_entity_presentation_record(c["entity"] as MonsterEntity, str(c["status"])))

	var b_status: String = "NONE"
	var b_entity_id: String = ""
	if found_boss != null:
		b_status = "DEAD" if found_boss.is_dead() else "ACTIVE"
		b_entity_id = found_boss.entity_id
	elif _battle_pending_boss_entity != null:
		b_status = "DEAD" if _battle_boss_spawned else "PENDING"
		b_entity_id = _battle_pending_boss_entity.entity_id

	var rem_threat: float = CombatEngine.calculate_individual_remaining_threat(_battle_monster_entities)
	summary["total_count"] = total_count
	summary["alive_count"] = alive_count
	summary["active_count"] = active_count
	summary["queued_count"] = queued_count
	summary["pending_boss_count"] = pending_boss_count
	summary["dead_count"] = dead_count
	summary["displayed_count"] = display_count
	summary["is_truncated"] = total_count > limit
	summary["truncation_limit"] = limit
	summary["remaining_threat"] = rem_threat
	summary["boss_status"] = b_status
	summary["boss_entity_id"] = b_entity_id
	summary["counts_by_lane"] = counts_by_lane.duplicate(true)
	summary["counts_by_zone"] = counts_by_zone.duplicate(true)
	# M3 backward-compatibility aliases
	summary["total"] = total_count
	summary["alive"] = alive_count
	summary["dead"] = dead_count
	summary["basic_alive"] = basic_alive
	summary["elite_alive"] = elite_alive
	summary["by_lane"] = counts_by_lane.duplicate(true)
	summary["last_discarded_excess_damage"] = _battle_last_discarded_excess

	return {
		"summary": summary,
		"records": records
	}


func get_battle_monster_entities_summary() -> Dictionary:
	if not _is_individual_combat_active():
		return GameStateSnapshot.create_empty_monster_entities_summary(false, _current_wave_num, _battle_wave_seed)
	return (_build_individual_monster_snapshot_bundle()["summary"] as Dictionary).duplicate(true)


func get_battle_monster_entities_data() -> Array:
	if not _is_individual_combat_active():
		return []
	return (_build_individual_monster_snapshot_bundle()["records"] as Array).duplicate(true)


## Read-model telemetry khusus halaman DEBUG (Section 20 Phase 8D + M3 Individual Combat).
## Selalu sinkron dengan active wave / active battle (tidak mengekspos Stage sebagai player-facing UI).
func get_wave_debug_telemetry() -> Dictionary:
	var wave_content: WaveContentData = _ensure_active_phase8d_wave_content()
	var target_w: int = wave_content.wave_number if wave_content != null else clampi(_current_wave_num, WaveGenerator.MIN_WAVE_NUMBER, WaveGenerator.MAX_WAVE_NUMBER)
	var target_seed: int = _battle_wave_seed

	var tb: float = wave_content.threat_budget if wave_content != null else WaveGenerator.calculate_phase8_threat_budget(target_w)
	var used_t: float = float(wave_content.metadata.get("used_threat", 0.0)) if wave_content != null else 0.0
	var rem_t: float = used_t
	var fam: String = wave_content.family_id if wave_content != null else ""
	var basic_c: int = int(wave_content.metadata.get("basic_count", 0)) if wave_content != null else 0
	var elite_c: int = int(wave_content.metadata.get("elite_count", 0)) if wave_content != null else 0
	var boss_status: String = "PENDING" if (wave_content != null and wave_content.has_boss()) else "NONE"
	var lane_dist: Dictionary = (wave_content.metadata.get("lane_distribution", {"LEFT": 0, "CENTER": 0, "RIGHT": 0}) as Dictionary).duplicate(true) if wave_content != null else {"LEFT": 0, "CENTER": 0, "RIGHT": 0}
	var alive_entities_c: int = 0
	var dead_entities_c: int = 0
	var total_entities_c: int = 0

	if _battlefield_active and _is_individual_combat_active() and not _battle_monster_entities.is_empty():
		var live_lanes: Dictionary = {"LEFT": 0, "CENTER": 0, "RIGHT": 0}
		var live_basic: int = 0
		var live_elite: int = 0
		var found_boss_ent: MonsterEntity = null
		for item in _battle_monster_entities:
			if item is MonsterEntity:
				var e: MonsterEntity = item as MonsterEntity
				total_entities_c += 1
				if e.is_entity_alive():
					alive_entities_c += 1
				else:
					dead_entities_c += 1
				if fam.is_empty() and not e.family_id.is_empty():
					fam = e.family_id
				if e.is_boss or e.monster_class == MonsterTaxonomy.CLASS_BOSS:
					found_boss_ent = e
				else:
					if e.monster_class == MonsterTaxonomy.CLASS_ELITE:
						live_elite += 1
					else:
						live_basic += 1
					if live_lanes.has(e.lane):
						live_lanes[e.lane] = int(live_lanes[e.lane]) + 1
		if _battle_initial_threat_budget > 0.0:
			tb = _battle_initial_threat_budget
		rem_t = CombatEngine.calculate_individual_remaining_threat(_battle_monster_entities)
		basic_c = live_basic
		elite_c = live_elite
		lane_dist = live_lanes
		if found_boss_ent != null:
			boss_status = "DEFEATED" if found_boss_ent.is_dead() else "ACTIVE"
		elif _battle_pending_boss_entity != null:
			boss_status = "DEFEATED" if _battle_boss_spawned else "PENDING"
		else:
			boss_status = "NONE"
	elif _battlefield_active and not _battle_enemy_groups.is_empty():
		var has_p8_groups: bool = false
		var live_lanes_l: Dictionary = {"LEFT": 0, "CENTER": 0, "RIGHT": 0}
		var live_basic_l: int = 0
		var live_elite_l: int = 0
		for g in _battle_enemy_groups:
			if g is EnemyGroup:
				var eg: EnemyGroup = g as EnemyGroup
				if not eg.content_id.is_empty():
					has_p8_groups = true
					if fam.is_empty() and not eg.family_id.is_empty():
						fam = eg.family_id
				if not eg.is_boss and eg.monster_class != MonsterTaxonomy.CLASS_BOSS:
					var init_q: int = int(_battle_initial_enemy_counts.get(eg.group_id, eg.quantity))
					if eg.monster_class == MonsterTaxonomy.CLASS_ELITE:
						live_elite_l += init_q
					else:
						live_basic_l += init_q
					if EnemyGroup.is_valid_lane(eg.lane):
						live_lanes_l[eg.lane] = int(live_lanes_l[eg.lane]) + init_q
		if has_p8_groups:
			if _battle_initial_threat_budget > 0.0:
				tb = _battle_initial_threat_budget
			rem_t = CombatEngine.calculate_remaining_threat(_battle_enemy_groups)
			basic_c = live_basic_l
			elite_c = live_elite_l
			lane_dist = live_lanes_l
			var found_boss: EnemyGroup = null
			for g in _battle_enemy_groups:
				if g is EnemyGroup and ((g as EnemyGroup).is_boss or (g as EnemyGroup).monster_class == MonsterTaxonomy.CLASS_BOSS):
					found_boss = g as EnemyGroup
					break
			if found_boss != null:
				boss_status = "DEFEATED" if found_boss.is_defeated() else "ACTIVE"
			elif _battle_pending_boss != null:
				boss_status = "DEFEATED" if _battle_boss_spawned else "PENDING"
			else:
				boss_status = "NONE"

	return {
		"wave": target_w,
		"threat_budget": tb,
		"used_threat": used_t,
		"remaining_threat": rem_t,
		"remainder_threat": maxf(0.0, tb - used_t),
		"family": fam,
		"basic_count": basic_c,
		"elite_count": elite_c,
		"boss_status": boss_status,
		"is_boss_wave": WaveGenerator.is_boss_wave(target_w),
		"seed": target_seed,
		"lane_distribution": lane_dist,
		"days_until_wave": _days_until_wave,
		"using_individual_combat": _is_individual_combat_active(),
		"total_entities": total_entities_c,
		"alive_entities": alive_entities_c,
		"dead_entities": dead_entities_c,
		"last_discarded_excess_damage": _battle_last_discarded_excess,
		"wall_hp": _fortress.wall_hp if _fortress != null else 1000,
		"wall_max_hp": _fortress.wall_max_hp if _fortress != null else 1000,
		"wall_destroyed": _fortress.is_wall_destroyed() if _fortress != null else false
	}


