class_name MonsterEntity
extends RefCounted

## MonsterEntity
## Pure-domain model untuk SATU entitas monster individual (Individual Monster Architecture — M1).
##
## Prinsip Arsitektur (LOCKED):
## - Setiap instance merepresentasikan TEPAT SATU monster individual.
## - Tidak memiliki `quantity` maupun shared `current_hp_pool`.
## - Memisahkan data statis (disalin read-only dari Monster Catalog / ContentRegistry)
##   dari runtime state (HP, posisi, lane, movement, target, combat state, alive/dead)
##   yang dimiliki secara independen oleh masing-masing instance.
## - Bebas dari dependensi Node, SceneTree, UI, visual, maupun file I/O.
##
## Catatan Ruang Lingkup M1:
## - Tidak mengimplementasikan ulang trait combat khusus (resurrection, aura, phase 2)
##   maupun kebijakan overflow damage (dipisahkan untuk pembahasan desain sebelum M3).
## - Menyimpan metadata trait/mechanics dari katalog secara read-only untuk kompatibilitas M2–M3.

const MonsterTaxonomyScript = preload("res://scripts/domain/content/monster_taxonomy.gd")
const EnemyContentDataScript = preload("res://scripts/domain/content/enemy_content_data.gd")
const BossContentDataScript = preload("res://scripts/domain/content/boss_content_data.gd")
const ContentRegistryScript = preload("res://scripts/domain/content/content_registry.gd")

# Canonical Lanes (selaras dengan sistem NORTH -> SOUTH eksisting)
const LANE_LEFT: String = "LEFT"
const LANE_CENTER: String = "CENTER"
const LANE_RIGHT: String = "RIGHT"
const VALID_LANES: Array[String] = [LANE_LEFT, LANE_CENTER, LANE_RIGHT]

# Individual Movement States
const MOVE_QUEUED: String = "QUEUED"
const MOVE_ADVANCING: String = "ADVANCING"
const MOVE_HOLDING: String = "HOLDING"
const MOVE_AT_WALL: String = "AT_WALL"
const MOVE_STOPPED: String = "STOPPED"
const VALID_MOVEMENT_STATES: Array[String] = [
	MOVE_QUEUED,
	MOVE_ADVANCING,
	MOVE_HOLDING,
	MOVE_AT_WALL,
	MOVE_STOPPED
]

# Individual Target Kinds
const TARGET_NONE: String = "NONE"
const TARGET_HERO: String = "HERO"
const TARGET_SOLDIER: String = "SOLDIER"
const TARGET_WALL: String = "WALL"
const VALID_TARGET_KINDS: Array[String] = [
	TARGET_NONE,
	TARGET_HERO,
	TARGET_SOLDIER,
	TARGET_WALL
]

# Individual Combat States
const COMBAT_IDLE: String = "IDLE"
const COMBAT_APPROACHING: String = "APPROACHING"
const COMBAT_ENGAGED: String = "ENGAGED"
const COMBAT_ATTACKING_WALL: String = "ATTACKING_WALL"
const COMBAT_DEAD: String = "DEAD"
const VALID_COMBAT_STATES: Array[String] = [
	COMBAT_IDLE,
	COMBAT_APPROACHING,
	COMBAT_ENGAGED,
	COMBAT_ATTACKING_WALL,
	COMBAT_DEAD
]

# Monotonic sequence counter untuk menjamin Unique ID bebas tabrakan antar-instance
static var _next_instance_seq: int = 0

# ==============================================================================
# 1. IDENTITAS UNIK INSTANCE
# ==============================================================================
var entity_id: String = ""

# ==============================================================================
# 2. DATA STATIS MONSTER (DISALIN DARI MONSTER CATALOG — TIDAK MEMUTASI KATALOG)
# ==============================================================================
var monster_id: String = ""
var display_name: String = ""
var family_id: String = ""
var monster_type: String = ""
var monster_class: String = MonsterTaxonomyScript.CLASS_BASIC
var movement_domain: String = MonsterTaxonomyScript.MOVEMENT_GROUND
var is_boss: bool = false

var max_hp: int = 1
var atk: int = 0
var def: int = 0
var mdef: int = 0
var attack_speed: float = 1.0
var attack_range: int = 1
var move_speed_ticks: int = 1
var threat_cost: float = 1.0
var outside_threat_budget: bool = false
var target_priority: String = MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL

# Metadata katalog yang dipertahankan untuk kompatibilitas migrasi M2–M3 (belum dieksekusi di M1)
var monster_core_type: String = MonsterTaxonomyScript.CORE_BASIC
var monster_material_id: String = ""
var traits: Array[String] = []
var trait_definitions: Array[Dictionary] = []
var mechanics_config: Dictionary = {}

# ==============================================================================
# 3. RUNTIME STATE INDIVIDUAL (MILIK EKSKLUSIF INSTANCE INI)
# ==============================================================================
var current_hp: int = 1
var is_alive: bool = true
var death_tick: int = -1

# Posisi & Lane Individual (NORTH -> SOUTH; Zone 0 = North Approach, Zone 1..6 = Defensive Zones)
var lane: String = LANE_CENTER
var tactical_zone: int = 0
var approach_distance: int = 2
var position_in_lane: float = 0.0
var lateral_offset: float = 0.0
var arrival_delay_ticks: int = 0
var at_wall: bool = false

# Movement State Individual
var movement_state: String = MOVE_ADVANCING
var ticks_until_advance: int = 1

# Target & Combat State Individual
var target_kind: String = TARGET_NONE
var target_id: String = ""
var combat_state: String = COMBAT_APPROACHING
var attack_cooldown: float = 0.0


func _init(
	p_monster_id: String = "",
	p_max_hp: int = 1,
	p_atk: int = 0,
	p_def: int = 0,
	p_mdef: int = 0,
	p_attack_speed: float = 1.0,
	p_attack_range: int = 1,
	p_lane: String = LANE_CENTER,
	p_entity_id: String = ""
) -> void:
	monster_id = p_monster_id.strip_edges()
	var clean_id: String = p_entity_id.strip_edges()
	entity_id = clean_id if not clean_id.is_empty() else generate_unique_id(monster_id)

	max_hp = maxi(1, p_max_hp)
	current_hp = max_hp
	atk = maxi(0, p_atk)
	def = maxi(0, p_def)
	mdef = maxi(0, p_mdef)
	attack_speed = p_attack_speed if (not is_nan(p_attack_speed) and not is_inf(p_attack_speed) and p_attack_speed > 0.0) else 1.0
	attack_range = maxi(1, p_attack_range)
	move_speed_ticks = 1
	ticks_until_advance = move_speed_ticks

	lane = _sanitize_lane(p_lane)
	tactical_zone = 0
	approach_distance = 2
	position_in_lane = 0.0
	lateral_offset = 0.0
	arrival_delay_ticks = 0
	at_wall = false

	is_alive = true
	death_tick = -1
	movement_state = MOVE_ADVANCING
	target_kind = TARGET_NONE
	target_id = ""
	combat_state = COMBAT_APPROACHING
	attack_cooldown = 0.0

	traits = []
	trait_definitions = []
	mechanics_config = {}


# ==============================================================================
# UNIQUE ID GENERATOR (DETERMINISTIK & BEBAS TABRAKAN)
# ==============================================================================

static func generate_unique_id(p_prefix: String = "monster") -> String:
	_next_instance_seq += 1
	var slug: String = _extract_id_slug(p_prefix)
	return "%s_%06d" % [slug, _next_instance_seq]


static func reset_id_sequence_for_testing() -> void:
	_next_instance_seq = 0


static func _extract_id_slug(p_raw: String) -> String:
	var cleaned: String = p_raw.strip_edges().to_lower()
	if cleaned.is_empty():
		return "monster"
	var dot_idx: int = cleaned.rfind(".")
	if dot_idx >= 0 and dot_idx + 1 < cleaned.length():
		cleaned = cleaned.substr(dot_idx + 1)
	var result: String = ""
	for i in range(cleaned.length()):
		var ch: String = cleaned.substr(i, 1)
		var code: int = ch.unicode_at(0)
		var is_alpha: bool = (code >= 97 and code <= 122)
		var is_digit: bool = (code >= 48 and code <= 57)
		if is_alpha or is_digit or ch == "_":
			result += ch
	return result if not result.is_empty() else "monster"


# ==============================================================================
# CATALOG-DRIVEN FACTORIES & INITIALIZERS (STATIC DATA != RUNTIME STATE)
# ==============================================================================

static func from_enemy_content(
	data: EnemyContentDataScript,
	p_lane: String = LANE_CENTER,
	p_approach_distance: int = -1,
	p_entity_id: String = "",
	p_arrival_delay_ticks: int = 0
) -> MonsterEntity:
	if data == null:
		return null
	var entity: MonsterEntity = new()
	if not entity.initialize_from_enemy_content(data, p_lane, p_approach_distance, p_entity_id, p_arrival_delay_ticks):
		return null
	return entity


static func from_boss_content(
	data: BossContentDataScript,
	p_lane: String = LANE_CENTER,
	p_approach_distance: int = -1,
	p_entity_id: String = "",
	p_arrival_delay_ticks: int = 0
) -> MonsterEntity:
	if data == null:
		return null
	var entity: MonsterEntity = new()
	if not entity.initialize_from_boss_content(data, p_lane, p_approach_distance, p_entity_id, p_arrival_delay_ticks):
		return null
	return entity


static func from_registry(
	registry: ContentRegistryScript,
	p_monster_id: String,
	p_lane: String = LANE_CENTER,
	p_approach_distance: int = -1,
	p_entity_id: String = "",
	p_arrival_delay_ticks: int = 0
) -> MonsterEntity:
	if registry == null:
		return null
	var clean_id: String = p_monster_id.strip_edges()
	if clean_id.is_empty():
		return null
	var enemy_data: EnemyContentDataScript = registry.get_enemy(clean_id)
	if enemy_data != null:
		return from_enemy_content(enemy_data, p_lane, p_approach_distance, p_entity_id, p_arrival_delay_ticks)
	var boss_data: BossContentDataScript = registry.get_boss(clean_id)
	if boss_data != null:
		return from_boss_content(boss_data, p_lane, p_approach_distance, p_entity_id, p_arrival_delay_ticks)
	return null


func initialize_from_enemy_content(
	data: EnemyContentDataScript,
	p_lane: String = LANE_CENTER,
	p_approach_distance: int = -1,
	p_entity_id: String = "",
	p_arrival_delay_ticks: int = 0
) -> bool:
	if data == null:
		return false
	var hp_from_catalog: int = int(data.base_stats.get("hp", 0))
	if hp_from_catalog <= 0:
		return false

	# Identitas unik
	var clean_id: String = p_entity_id.strip_edges()
	entity_id = clean_id if not clean_id.is_empty() else generate_unique_id(data.id)

	# Salinan data statis dari katalog (detached — mutasi instance tidak mengubah katalog)
	monster_id = data.id
	display_name = data.display_name
	family_id = data.family_id
	monster_type = data.monster_type
	monster_class = data.monster_class
	movement_domain = data.movement_domain
	is_boss = false

	max_hp = hp_from_catalog
	atk = maxi(0, int(data.base_stats.get("atk", 0)))
	def = maxi(0, int(data.base_stats.get("def", 0)))
	mdef = maxi(0, int(data.base_stats.get("mdef", 0)))
	var aspd_raw: float = float(data.base_stats.get("aspd", 1.0))
	attack_speed = aspd_raw if (not is_nan(aspd_raw) and not is_inf(aspd_raw) and aspd_raw > 0.0) else 1.0
	attack_range = maxi(1, int(data.base_stats.get("range", 1)))
	move_speed_ticks = maxi(1, int(data.movement_profile.get("move_speed_ticks", 1)))
	threat_cost = data.threat_cost
	outside_threat_budget = false
	target_priority = str(data.attack_profile.get("target_priority", MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL))

	monster_core_type = str(data.reward_profile.get("monster_core_type", MonsterTaxonomyScript.get_core_type_for_class(data.monster_class)))
	monster_material_id = str(data.reward_profile.get("monster_material_id", ""))
	traits = _copy_string_array(data.traits)
	trait_definitions = _copy_dict_array(data.trait_definitions)
	mechanics_config = {}

	var resolved_approach: int = p_approach_distance if p_approach_distance >= 0 else int(data.movement_profile.get("approach_distance", 2))
	_reset_runtime_state(p_lane, resolved_approach, p_arrival_delay_ticks)
	return true


func initialize_from_boss_content(
	data: BossContentDataScript,
	p_lane: String = LANE_CENTER,
	p_approach_distance: int = -1,
	p_entity_id: String = "",
	p_arrival_delay_ticks: int = 0
) -> bool:
	if data == null:
		return false
	var hp_from_catalog: int = int(data.base_stats.get("hp", 0))
	if hp_from_catalog <= 0:
		return false

	# Identitas unik
	var clean_id: String = p_entity_id.strip_edges()
	entity_id = clean_id if not clean_id.is_empty() else generate_unique_id(data.id)

	# Salinan data statis dari katalog Boss (detached)
	monster_id = data.id
	display_name = data.display_name
	family_id = data.family_id
	monster_type = data.monster_type
	monster_class = MonsterTaxonomyScript.CLASS_BOSS
	movement_domain = data.movement_domain
	is_boss = true

	max_hp = hp_from_catalog
	atk = maxi(0, int(data.base_stats.get("atk", 0)))
	def = maxi(0, int(data.base_stats.get("def", 0)))
	mdef = maxi(0, int(data.base_stats.get("mdef", 0)))
	var aspd_raw: float = float(data.base_stats.get("aspd", 1.0))
	attack_speed = aspd_raw if (not is_nan(aspd_raw) and not is_inf(aspd_raw) and aspd_raw > 0.0) else 1.0
	attack_range = maxi(1, int(data.base_stats.get("range", 1)))
	move_speed_ticks = maxi(1, int(data.movement_profile.get("move_speed_ticks", 2)))
	threat_cost = data.threat_cost
	outside_threat_budget = data.outside_threat_budget
	target_priority = str(data.attack_profile.get("target_priority", MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL))

	monster_core_type = str(data.reward_profile.get("monster_core_type", MonsterTaxonomyScript.CORE_BOSS))
	monster_material_id = str(data.reward_profile.get("monster_material_id", ""))
	traits = _copy_string_array(data.traits)
	trait_definitions = []
	mechanics_config = data.mechanics_config.duplicate(true)

	var resolved_approach: int = p_approach_distance if p_approach_distance >= 0 else int(data.movement_profile.get("approach_distance", 2))
	_reset_runtime_state(p_lane, resolved_approach, p_arrival_delay_ticks)
	return true


func _reset_runtime_state(p_lane: String, p_approach_distance: int, p_arrival_delay_ticks: int) -> void:
	current_hp = max_hp
	is_alive = true
	death_tick = -1

	lane = _sanitize_lane(p_lane)
	tactical_zone = 0
	approach_distance = maxi(0, p_approach_distance)
	position_in_lane = 0.0
	lateral_offset = 0.0
	arrival_delay_ticks = maxi(0, p_arrival_delay_ticks)
	at_wall = false

	movement_state = MOVE_QUEUED if arrival_delay_ticks > 0 else MOVE_ADVANCING
	ticks_until_advance = move_speed_ticks

	target_kind = TARGET_NONE
	target_id = ""
	combat_state = COMBAT_IDLE if arrival_delay_ticks > 0 else COMBAT_APPROACHING
	attack_cooldown = 0.0


# ==============================================================================
# OPERASI DASAR ENTITAS INDIVIDUAL (M1)
# ==============================================================================

## Menerapkan damage hanya ke HP monster ini sendiri.
## - Tidak pernah menghasilkan HP negatif (clamp ke 0).
## - Jika monster sudah mati atau damage <= 0, tidak mengubah state apa pun dan mengembalikan 0.
## - Jika HP mencapai 0, otomatis menandai monster sebagai mati via mark_dead().
## - Mengembalikan actual damage yang diserap monster ini (kebijakan overflow damage
##   antar-monster secara sengaja tidak diputuskan di M1 — ditunda ke diskusi pra-M3).
func apply_damage(amount: int, p_tick: int = -1) -> int:
	if amount <= 0:
		return 0
	if is_dead():
		return 0

	var actual_damage: int = mini(amount, current_hp)
	current_hp = maxi(0, current_hp - actual_damage)
	if current_hp == 0:
		mark_dead(p_tick)
	return actual_damage


func get_remaining_hp() -> int:
	return current_hp


func get_max_hp() -> int:
	return max_hp


func get_hp_ratio() -> float:
	if max_hp <= 0:
		return 0.0
	return float(current_hp) / float(max_hp)


func is_entity_alive() -> bool:
	return is_alive and current_hp > 0


func is_dead() -> bool:
	return (not is_alive) or current_hp <= 0


## Menandai entitas ini sebagai mati secara idempoten dan konsisten.
func mark_dead(p_death_tick: int = -1) -> void:
	var was_alive: bool = is_alive
	current_hp = 0
	is_alive = false
	combat_state = COMBAT_DEAD
	movement_state = MOVE_STOPPED
	target_kind = TARGET_NONE
	target_id = ""
	if was_alive and p_death_tick >= 0:
		death_tick = p_death_tick
	elif death_tick < 0 and p_death_tick >= 0:
		death_tick = p_death_tick


# ==============================================================================
# HELPER RUNTIME STATE INDIVIDUAL (POSISI, TARGET, MOVEMENT, COMBAT)
# ==============================================================================

func set_target(p_target_kind: String, p_target_id: String = "") -> bool:
	if is_dead():
		return false
	var clean_kind: String = p_target_kind.strip_edges().to_upper()
	if not (clean_kind in VALID_TARGET_KINDS):
		return false
	target_kind = clean_kind
	target_id = "" if clean_kind == TARGET_NONE else p_target_id.strip_edges()
	return true


func clear_target() -> void:
	target_kind = TARGET_NONE
	target_id = ""


func set_movement_state(p_state: String) -> bool:
	if is_dead():
		return false
	var clean_state: String = p_state.strip_edges().to_upper()
	if not (clean_state in VALID_MOVEMENT_STATES):
		return false
	movement_state = clean_state
	return true


func set_combat_state(p_state: String) -> bool:
	if is_dead():
		return false
	var clean_state: String = p_state.strip_edges().to_upper()
	if not (clean_state in VALID_COMBAT_STATES) or clean_state == COMBAT_DEAD:
		return false
	combat_state = clean_state
	return true


# ==============================================================================
# VALIDASI INVARIAN, CLONE & SERIALISASI (PURE DOMAIN)
# ==============================================================================

func validate_invariants() -> bool:
	if entity_id.strip_edges().is_empty():
		return false
	if monster_id.strip_edges().is_empty():
		return false
	if not (lane in VALID_LANES):
		return false
	if tactical_zone < 0 or tactical_zone > 6:
		return false
	if approach_distance < 0 or arrival_delay_ticks < 0:
		return false
	if max_hp <= 0:
		return false
	if current_hp < 0 or current_hp > max_hp:
		return false
	if atk < 0 or def < 0 or mdef < 0:
		return false
	if is_nan(attack_speed) or is_inf(attack_speed) or attack_speed <= 0.0:
		return false
	if attack_range < 1 or move_speed_ticks < 1:
		return false
	if not (movement_state in VALID_MOVEMENT_STATES):
		return false
	if not (target_kind in VALID_TARGET_KINDS):
		return false
	if not (combat_state in VALID_COMBAT_STATES):
		return false
	# Konsistensi ketat status hidup / mati
	if is_alive and current_hp <= 0:
		return false
	if not is_alive and current_hp != 0:
		return false
	if not is_alive and combat_state != COMBAT_DEAD:
		return false
	if is_alive and combat_state == COMBAT_DEAD:
		return false
	return true


func clone(p_preserve_id: bool = true) -> MonsterEntity:
	var target_id_str: String = entity_id if p_preserve_id else generate_unique_id(monster_id)
	var copy: MonsterEntity = new(monster_id, max_hp, atk, def, mdef, attack_speed, attack_range, lane, target_id_str)
	copy.display_name = display_name
	copy.family_id = family_id
	copy.monster_type = monster_type
	copy.monster_class = monster_class
	copy.movement_domain = movement_domain
	copy.is_boss = is_boss
	copy.move_speed_ticks = move_speed_ticks
	copy.threat_cost = threat_cost
	copy.outside_threat_budget = outside_threat_budget
	copy.target_priority = target_priority
	copy.monster_core_type = monster_core_type
	copy.monster_material_id = monster_material_id
	copy.traits = _copy_string_array(traits)
	copy.trait_definitions = _copy_dict_array(trait_definitions)
	copy.mechanics_config = mechanics_config.duplicate(true)

	copy.current_hp = current_hp
	copy.is_alive = is_alive
	copy.death_tick = death_tick
	copy.tactical_zone = tactical_zone
	copy.approach_distance = approach_distance
	copy.position_in_lane = position_in_lane
	copy.lateral_offset = lateral_offset
	copy.arrival_delay_ticks = arrival_delay_ticks
	copy.at_wall = at_wall
	copy.movement_state = movement_state
	copy.ticks_until_advance = ticks_until_advance
	copy.target_kind = target_kind
	copy.target_id = target_id
	copy.combat_state = combat_state
	copy.attack_cooldown = attack_cooldown
	return copy


func to_dictionary() -> Dictionary:
	return {
		"entity_id": entity_id,
		"monster_id": monster_id,
		"display_name": display_name,
		"family_id": family_id,
		"monster_type": monster_type,
		"monster_class": monster_class,
		"movement_domain": movement_domain,
		"is_boss": is_boss,
		"max_hp": max_hp,
		"current_hp": current_hp,
		"atk": atk,
		"def": def,
		"mdef": mdef,
		"attack_speed": attack_speed,
		"attack_range": attack_range,
		"move_speed_ticks": move_speed_ticks,
		"threat_cost": threat_cost,
		"outside_threat_budget": outside_threat_budget,
		"target_priority": target_priority,
		"monster_core_type": monster_core_type,
		"monster_material_id": monster_material_id,
		"traits": _copy_string_array(traits),
		"trait_definitions": _copy_dict_array(trait_definitions),
		"mechanics_config": mechanics_config.duplicate(true),
		"is_alive": is_alive,
		"death_tick": death_tick,
		"lane": lane,
		"tactical_zone": tactical_zone,
		"approach_distance": approach_distance,
		"position_in_lane": position_in_lane,
		"lateral_offset": lateral_offset,
		"arrival_delay_ticks": arrival_delay_ticks,
		"at_wall": at_wall,
		"movement_state": movement_state,
		"ticks_until_advance": ticks_until_advance,
		"target_kind": target_kind,
		"target_id": target_id,
		"combat_state": combat_state,
		"attack_cooldown": attack_cooldown
	}


static func from_dictionary(dict: Dictionary) -> MonsterEntity:
	if dict.is_empty():
		return null
	var mid: String = str(dict.get("monster_id", "")).strip_edges()
	var eid: String = str(dict.get("entity_id", "")).strip_edges()
	var mhp: int = maxi(1, int(dict.get("max_hp", 1)))
	var ent: MonsterEntity = new(
		mid,
		mhp,
		int(dict.get("atk", 0)),
		int(dict.get("def", 0)),
		int(dict.get("mdef", 0)),
		float(dict.get("attack_speed", 1.0)),
		int(dict.get("attack_range", 1)),
		str(dict.get("lane", LANE_CENTER)),
		eid
	)
	ent.display_name = str(dict.get("display_name", ""))
	ent.family_id = str(dict.get("family_id", ""))
	ent.monster_type = str(dict.get("monster_type", ""))
	ent.monster_class = str(dict.get("monster_class", MonsterTaxonomyScript.CLASS_BASIC))
	ent.movement_domain = str(dict.get("movement_domain", MonsterTaxonomyScript.MOVEMENT_GROUND))
	ent.is_boss = bool(dict.get("is_boss", false))
	ent.move_speed_ticks = maxi(1, int(dict.get("move_speed_ticks", 1)))
	ent.threat_cost = float(dict.get("threat_cost", 1.0))
	ent.outside_threat_budget = bool(dict.get("outside_threat_budget", ent.is_boss))
	ent.target_priority = str(dict.get("target_priority", MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL))
	ent.monster_core_type = str(dict.get("monster_core_type", MonsterTaxonomyScript.get_core_type_for_class(ent.monster_class)))
	ent.monster_material_id = str(dict.get("monster_material_id", ""))
	if dict.get("traits") is Array:
		ent.traits = _copy_string_array(dict.get("traits") as Array)
	if dict.get("trait_definitions") is Array:
		ent.trait_definitions = _copy_dict_array(dict.get("trait_definitions") as Array)
	if dict.get("mechanics_config") is Dictionary:
		ent.mechanics_config = (dict.get("mechanics_config") as Dictionary).duplicate(true)

	ent.tactical_zone = clampi(int(dict.get("tactical_zone", 0)), 0, 6)
	ent.approach_distance = maxi(0, int(dict.get("approach_distance", 2)))
	ent.position_in_lane = float(dict.get("position_in_lane", 0.0))
	ent.lateral_offset = float(dict.get("lateral_offset", 0.0))
	ent.arrival_delay_ticks = maxi(0, int(dict.get("arrival_delay_ticks", 0)))
	ent.at_wall = bool(dict.get("at_wall", false))
	ent.ticks_until_advance = maxi(0, int(dict.get("ticks_until_advance", ent.move_speed_ticks)))
	ent.attack_cooldown = maxf(0.0, float(dict.get("attack_cooldown", 0.0)))

	var loaded_hp: int = clampi(int(dict.get("current_hp", mhp)), 0, mhp)
	var loaded_alive: bool = bool(dict.get("is_alive", loaded_hp > 0))
	var loaded_death_tick: int = int(dict.get("death_tick", -1))

	if not loaded_alive or loaded_hp <= 0:
		ent.mark_dead(loaded_death_tick)
	else:
		ent.current_hp = loaded_hp
		ent.is_alive = true
		ent.death_tick = -1
		var loaded_move: String = str(dict.get("movement_state", MOVE_ADVANCING)).strip_edges().to_upper()
		ent.movement_state = loaded_move if (loaded_move in VALID_MOVEMENT_STATES) else MOVE_ADVANCING
		var loaded_combat: String = str(dict.get("combat_state", COMBAT_APPROACHING)).strip_edges().to_upper()
		ent.combat_state = loaded_combat if (loaded_combat in VALID_COMBAT_STATES and loaded_combat != COMBAT_DEAD) else COMBAT_APPROACHING
		var loaded_tk: String = str(dict.get("target_kind", TARGET_NONE)).strip_edges().to_upper()
		ent.target_kind = loaded_tk if (loaded_tk in VALID_TARGET_KINDS) else TARGET_NONE
		ent.target_id = "" if ent.target_kind == TARGET_NONE else str(dict.get("target_id", "")).strip_edges()

	return ent


static func _sanitize_lane(p_lane: String) -> String:
	var cleaned: String = p_lane.strip_edges().to_upper()
	if cleaned in VALID_LANES:
		return cleaned
	return LANE_CENTER


static func _copy_string_array(source: Array) -> Array[String]:
	var copy: Array[String] = []
	for item in source:
		copy.append(str(item))
	return copy


static func _copy_dict_array(source: Array) -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for item in source:
		if item is Dictionary:
			copy.append((item as Dictionary).duplicate(true))
	return copy
