class_name MonsterEntity
extends RefCounted

## MonsterEntity
## Pure-domain model untuk SATU entitas monster individual (Individual Monster Architecture — M1).
##
## Prinsip Arsitektur (LOCKED):
## - Setiap instance merepresentasikan TEPAT SATU monster individual.
## - Tidak memiliki `quantity` maupun shared `current_hp_pool`.
## - Setiap instance memiliki `entity_id` unik yang dijaga oleh session ID registry
##   sehingga ID otomatis, ID eksplisit, clone, dan deserialisasi tidak pernah bertabrakan.
## - Data statis dari Monster Catalog disimpan terpisah di backing fields privat (`_...`)
##   dan diekspos melalui getter-only properties (dengan defensive deep-copy untuk Array/Dictionary).
##   Catatan jujur GDScript 4: GDScript tidak menerapkan compile-time private access pada backing
##   fields berawalan `_`, sehingga perlindungan penuh mengikuti pola getter-only public API +
##   detached immutable-by-convention.
## - Bebas dari dependensi Node, SceneTree, UI, visual, maupun file I/O.
##
## Catatan Ruang Lingkup M1:
## - Tidak mengimplementasikan ulang trait combat khusus (resurrection, aura, phase 2)
##   maupun kebijakan overflow damage (dipisahkan untuk pembahasan desain sebelum M3).
## - Menyimpan metadata trait/mechanics dari katalog secara terpisah (detached) untuk kompatibilitas M2–M3.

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

# Session-scoped monotonic counters + ownership registry berbasis ObjectID & token (hanya int, zero ObjectDB leak)
static var _next_instance_seq: int = 0
static var _next_ownership_token: int = 0
static var _registry_generation: int = 1
# entity_id (String) -> {"owner_instance_id": int, "token": int}
static var _active_entity_owners: Dictionary = {}
# entity_id (String) -> true (mencegah auto-ID mengulang ID yang pernah dipakai/dideserialisasi pada sesi ini)
static var _issued_session_ids: Dictionary = {}

# Internal construction / ownership lifecycle flags
var _initialized_valid: bool = false
var _ownership_token: int = 0
var _owner_generation: int = 0
var _identity_released: bool = false

# ==============================================================================
# 1. IDENTITAS UNIK INSTANCE (BACKING PRIVAT + PUBLIC GETTER-ONLY)
# ==============================================================================
var _entity_id: String = ""
var entity_id: String:
	get:
		return _entity_id

# ==============================================================================
# 2. DATA STATIS MONSTER (DETACHED DARI CATALOG — GETTER-ONLY + DEFENSIVE COPY)
# ==============================================================================
var _monster_id: String = ""
var monster_id: String:
	get:
		return _monster_id

var _display_name: String = ""
var display_name: String:
	get:
		return _display_name

var _family_id: String = ""
var family_id: String:
	get:
		return _family_id

var _monster_type: String = ""
var monster_type: String:
	get:
		return _monster_type

var _monster_class: String = MonsterTaxonomyScript.CLASS_BASIC
var monster_class: String:
	get:
		return _monster_class

var _movement_domain: String = MonsterTaxonomyScript.MOVEMENT_GROUND
var movement_domain: String:
	get:
		return _movement_domain

var _is_boss: bool = false
var is_boss: bool:
	get:
		return _is_boss

var _max_hp: int = 1
var max_hp: int:
	get:
		return _max_hp

var _atk: int = 0
var atk: int:
	get:
		return _atk

var _def: int = 0
var def: int:
	get:
		return _def

var _mdef: int = 0
var mdef: int:
	get:
		return _mdef

var _attack_speed: float = 1.0
var attack_speed: float:
	get:
		return _attack_speed

var _attack_range: int = 1
var attack_range: int:
	get:
		return _attack_range

var _move_speed_ticks: int = 1
var move_speed_ticks: int:
	get:
		return _move_speed_ticks

var _threat_cost: float = 1.0
var threat_cost: float:
	get:
		return _threat_cost

var _outside_threat_budget: bool = false
var outside_threat_budget: bool:
	get:
		return _outside_threat_budget

var _target_priority: String = MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL
var target_priority: String:
	get:
		return _target_priority

var _monster_core_type: String = MonsterTaxonomyScript.CORE_BASIC
var monster_core_type: String:
	get:
		return _monster_core_type

var _monster_material_id: String = ""
var monster_material_id: String:
	get:
		return _monster_material_id

# Metadata katalog untuk kompatibilitas migrasi M2–M3 (getter selalu mengembalikan deep copy)
var _traits: Array[String] = []
var traits: Array[String]:
	get:
		return _copy_string_array(_traits)

var _trait_definitions: Array[Dictionary] = []
var trait_definitions: Array[Dictionary]:
	get:
		return _copy_dict_array(_trait_definitions)

var _mechanics_config: Dictionary = {}
var mechanics_config: Dictionary:
	get:
		return _mechanics_config.duplicate(true)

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

# M3 Individual Mechanics & Reward Settlement Runtime State (eksklusif per entitas)
var resurrection_count: int = 0
var max_resurrections: int = 0
var resurrection_restore_ratio: float = 0.50
var resurrection_chances: Array = []
var phase_2_activated: bool = false
var phase_2_hp_threshold: float = 0.50
var phase_2_atk_bonus: float = 0.0
var phase_2_aspd_bonus: float = 0.0
var aura_config: Dictionary = {}
var blood_drain_ratio: float = 0.0
var hp_threshold_buffs: Array = []
var reward_settled: bool = false


func _init(
	p_monster_id: String = "",
	p_max_hp: int = 1,
	p_atk: int = 0,
	p_def: int = 0,
	p_mdef: int = 0,
	p_attack_speed: float = 1.0,
	p_attack_range: int = 1,
	p_lane: String = LANE_CENTER,
	p_entity_id: String = "",
	p_defer_identity: bool = false
) -> void:
	if p_defer_identity:
		# Jalur internal untuk static factory agar validasi berjalan sebelum alokasi ID.
		_initialized_valid = false
		return

	var clean_mid: String = p_monster_id.strip_edges()
	var clean_lane: String = p_lane.strip_edges().to_upper()
	var numeric_ok: bool = (
		not clean_mid.is_empty()
		and p_max_hp > 0
		and p_atk >= 0
		and p_def >= 0
		and p_mdef >= 0
		and not is_nan(p_attack_speed)
		and not is_inf(p_attack_speed)
		and p_attack_speed > 0.0
		and p_attack_range >= 1
		and (clean_lane in VALID_LANES)
	)
	if not numeric_ok:
		_initialized_valid = false
		return

	var resolved_id: String = _acquire_entity_id(p_entity_id, clean_mid, self)
	if resolved_id.is_empty():
		_initialized_valid = false
		return

	_entity_id = resolved_id
	_identity_released = false
	_monster_id = clean_mid
	_max_hp = p_max_hp
	_atk = p_atk
	_def = p_def
	_mdef = p_mdef
	_attack_speed = p_attack_speed
	_attack_range = p_attack_range
	_move_speed_ticks = 1
	_threat_cost = 1.0
	_outside_threat_budget = false
	_target_priority = MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL
	_monster_core_type = MonsterTaxonomyScript.CORE_BASIC
	_monster_material_id = ""
	_traits = []
	_trait_definitions = []
	_mechanics_config = {}

	_reset_runtime_state(clean_lane, 2, 0)
	_initialized_valid = true


# ==============================================================================
# UNIQUE ID REGISTRY, OWNERSHIP & GENERATOR (DETERMINISTIK & ANTI-TABRAKAN)
# ==============================================================================

## Memvalidasi format ID eksplisit:
## - Tidak boleh kosong atau hanya spasi.
## - Tidak boleh memiliki whitespace di awal/akhir/tengah.
## - Hanya mengizinkan karakter aman [A-Za-z0-9_.-] (kompatibel dengan ID manifest M2).
static func is_valid_explicit_id(p_id: String) -> bool:
	if p_id.is_empty():
		return false
	if p_id.strip_edges() != p_id:
		return false
	for i in range(p_id.length()):
		var ch: String = p_id.substr(i, 1)
		var code: int = ch.unicode_at(0)
		var is_upper: bool = (code >= 65 and code <= 90)
		var is_lower: bool = (code >= 97 and code <= 122)
		var is_digit: bool = (code >= 48 and code <= 57)
		var is_punct: bool = (ch == "_" or ch == "-" or ch == ".")
		if not (is_upper or is_lower or is_digit or is_punct):
			return false
	return true


## Mengembalikan instance pemilik aktif yang masih hidup untuk p_id, atau null jika kosong/sudah freed.
static func _get_live_owner(p_id: String) -> MonsterEntity:
	if not _active_entity_owners.has(p_id):
		return null
	var entry: Dictionary = _active_entity_owners[p_id] as Dictionary
	var iid: int = int(entry.get("owner_instance_id", 0))
	var tok: int = int(entry.get("token", 0))
	if iid == 0 or tok <= 0 or not is_instance_id_valid(iid):
		_active_entity_owners.erase(p_id)
		return null
	var obj: Object = instance_from_id(iid)
	if obj == null or not (obj is MonsterEntity):
		_active_entity_owners.erase(p_id)
		return null
	var ent: MonsterEntity = obj as MonsterEntity
	if ent._identity_released or ent._ownership_token != tok or ent._entity_id != p_id:
		_active_entity_owners.erase(p_id)
		return null
	return ent


static func _prune_stale_owners() -> void:
	var keys: Array = _active_entity_owners.keys()
	for k in keys:
		_get_live_owner(str(k))


## Mengecek apakah p_id sedang dimiliki secara aktif oleh suatu MonsterEntity hidup.
static func is_entity_id_registered(p_id: String) -> bool:
	return _get_live_owner(p_id) != null


## Mengecek apakah p_id pernah dipakai/diterbitkan dalam sesi ini (untuk proteksi auto-ID).
static func is_entity_id_issued_in_session(p_id: String) -> bool:
	return _issued_session_ids.has(p_id)


static func get_registered_id_count() -> int:
	_prune_stale_owners()
	return _active_entity_owners.size()


## Mendaftarkan kepemilikan ID secara atomik untuk p_owner yang valid.
## Gagal (false) jika p_owner == null, ID invalid, p_owner sudah punya ID aktif lain,
## atau ID sudah dimiliki entitas aktif lain.
static func register_entity_id(p_id: String, p_owner: MonsterEntity = null) -> bool:
	if p_owner == null:
		return false
	if not is_valid_explicit_id(p_id):
		return false
	if p_owner._ownership_token > 0 and not p_owner._identity_released and _get_live_owner(p_owner._entity_id) == p_owner:
		return false
	if _get_live_owner(p_id) != null:
		return false
	_next_ownership_token += 1
	var tok: int = _next_ownership_token
	p_owner._entity_id = p_id
	p_owner._ownership_token = tok
	p_owner._owner_generation = _registry_generation
	p_owner._identity_released = false
	_active_entity_owners[p_id] = {
		"owner_instance_id": p_owner.get_instance_id(),
		"token": tok
	}
	_issued_session_ids[p_id] = true
	return true


## Melepaskan kepemilikan ID secara aman berbasis ownership:
## - Jika ID dimiliki entitas aktif yang masih hidup dan p_owner BUKAN pemilik sah -> MENOLAK (return false).
## - Jika p_owner adalah pemilik sah -> mencabut status aktif p_owner (retirement atomik) lalu menghapus dari active owners.
## - Jika entitas pemilik sudah freed (garbage-collected) -> membersihkan entri basi dan return true.
static func unregister_entity_id(p_id: String, p_owner: MonsterEntity = null) -> bool:
	if not _active_entity_owners.has(p_id):
		return false
	var live_owner: MonsterEntity = _get_live_owner(p_id)
	if live_owner == null:
		# Sudah otomatis dibersihkan oleh _get_live_owner karena objek asal sudah freed
		return true
	if p_owner == null or p_owner != live_owner:
		return false
	var entry: Dictionary = _active_entity_owners[p_id] as Dictionary
	if p_owner._ownership_token != int(entry.get("token", 0)):
		return false
	_active_entity_owners.erase(p_id)
	p_owner._revoke_ownership()
	return true


## Menghasilkan ID unik otomatis yang dijamin tidak bertabrakan dengan:
## - ID otomatis sebelumnya,
## - ID eksplisit yang pernah digunakan, maupun
## - ID yang berasal dari proses deserialisasi dalam sesi ini.
static func generate_unique_id(p_prefix: String = "monster") -> String:
	var slug: String = _extract_id_slug(p_prefix)
	while true:
		_next_instance_seq += 1
		var candidate: String = "%s_%06d" % [slug, _next_instance_seq]
		if not _issued_session_ids.has(candidate) and _get_live_owner(candidate) == null:
			_issued_session_ids[candidate] = true
			return candidate
	return ""


## KHUSUS ISOLATED UNIT TESTING — DILARANG dipanggil pada gameplay runtime.
## Mereset sequence & registry sesi; entitas pra-reset otomatis kehilangan ownership aktif.
static func reset_id_registry_for_testing() -> void:
	_next_instance_seq = 0
	_next_ownership_token = 0
	_registry_generation += 1
	_active_entity_owners.clear()
	_issued_session_ids.clear()


## Alias kompatibilitas M1 (khusus isolated unit testing).
static func reset_id_sequence_for_testing() -> void:
	reset_id_registry_for_testing()


static func _acquire_entity_id(p_explicit_id: String, p_auto_prefix: String, p_owner: MonsterEntity) -> String:
	if p_owner == null:
		return ""
	# Default "" berarti minta auto-generated ID.
	# String berisi spasi ("   ") atau karakter ilegal ditolak eksplisit.
	if p_explicit_id == "":
		var generated: String = generate_unique_id(p_auto_prefix)
		if generated.is_empty():
			return ""
		if not register_entity_id(generated, p_owner):
			return ""
		return generated
	if not register_entity_id(p_explicit_id, p_owner):
		return ""
	return p_explicit_id


func _revoke_ownership() -> void:
	_ownership_token = 0
	_owner_generation = 0
	_identity_released = true
	_initialized_valid = false
	current_hp = 0
	is_alive = false
	combat_state = COMBAT_DEAD
	movement_state = MOVE_STOPPED
	target_kind = TARGET_NONE
	target_id = ""


## Mengecek apakah instance ini masih merupakan pemilik sah dan satu-satunya atas entity_id-nya.
## O(1) generation-checked ownership (ekivalen penuh dengan registry aktif tanpa lookup Dictionary per tick).
func is_active_owner() -> bool:
	return (not _identity_released) and _ownership_token > 0 and _owner_generation == _registry_generation and (not _entity_id.is_empty())


## Melepaskan kepemilikan ID secara atomik dan menonaktifkan instance ini sehingga
## tidak pernah ada dua entitas aktif dengan entity_id yang sama.
func release_identity() -> bool:
	if not is_active_owner():
		return false
	return unregister_entity_id(_entity_id, self)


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
# SAFE FACTORIES & CATALOG INITIALIZERS (STATIC DATA != RUNTIME STATE)
# ==============================================================================

## Factory aman untuk pembuatan langsung dengan validasi ketat (mengembalikan null bila gagal).
static func create(
	p_monster_id: String,
	p_max_hp: int,
	p_atk: int = 0,
	p_def: int = 0,
	p_mdef: int = 0,
	p_attack_speed: float = 1.0,
	p_attack_range: int = 1,
	p_lane: String = LANE_CENTER,
	p_entity_id: String = ""
) -> MonsterEntity:
	var ent: MonsterEntity = new(
		p_monster_id,
		p_max_hp,
		p_atk,
		p_def,
		p_mdef,
		p_attack_speed,
		p_attack_range,
		p_lane,
		p_entity_id,
		false
	)
	if not ent._initialized_valid or not ent.validate_invariants():
		return null
	return ent


## Factory khusus ketika pemanggil mewajibkan ID eksplisit (menolak "" dan duplikat).
static func create_with_explicit_id(
	p_entity_id: String,
	p_monster_id: String,
	p_max_hp: int,
	p_atk: int = 0,
	p_def: int = 0,
	p_mdef: int = 0,
	p_attack_speed: float = 1.0,
	p_attack_range: int = 1,
	p_lane: String = LANE_CENTER
) -> MonsterEntity:
	if not is_valid_explicit_id(p_entity_id):
		return null
	return create(
		p_monster_id,
		p_max_hp,
		p_atk,
		p_def,
		p_mdef,
		p_attack_speed,
		p_attack_range,
		p_lane,
		p_entity_id
	)


static func from_enemy_content(
	data: EnemyContentDataScript,
	p_lane: String = LANE_CENTER,
	p_approach_distance: int = -1,
	p_entity_id: String = "",
	p_arrival_delay_ticks: int = 0
) -> MonsterEntity:
	if data == null:
		return null
	var entity: MonsterEntity = new("", 1, 0, 0, 0, 1.0, 1, LANE_CENTER, "", true)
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
	var entity: MonsterEntity = new("", 1, 0, 0, 0, 1.0, 1, LANE_CENTER, "", true)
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
	# Tidak mengizinkan re-inisialisasi instance yang sudah aktif agar data statis & ID terjaga.
	if _initialized_valid:
		return false
	if data == null:
		return false
	var clean_mid: String = data.id.strip_edges()
	var clean_lane: String = p_lane.strip_edges().to_upper()
	if clean_mid.is_empty() or not (clean_lane in VALID_LANES):
		return false
	if p_arrival_delay_ticks < 0:
		return false

	var hp_raw: Variant = data.base_stats.get("hp", 0)
	var atk_raw: Variant = data.base_stats.get("atk", 0)
	var def_raw: Variant = data.base_stats.get("def", 0)
	var mdef_raw: Variant = data.base_stats.get("mdef", 0)
	var aspd_raw: Variant = data.base_stats.get("aspd", 1.0)
	var range_raw: Variant = data.base_stats.get("range", 1)
	var speed_raw: Variant = data.movement_profile.get("move_speed_ticks", 1)
	var approach_raw: Variant = p_approach_distance if p_approach_distance >= 0 else data.movement_profile.get("approach_distance", 2)

	if not _is_finite_int(hp_raw) or int(hp_raw) <= 0:
		return false
	if not _is_finite_int(atk_raw) or int(atk_raw) < 0:
		return false
	if not _is_finite_int(def_raw) or int(def_raw) < 0:
		return false
	if not _is_finite_int(mdef_raw) or int(mdef_raw) < 0:
		return false
	if not _is_finite_number(aspd_raw) or float(aspd_raw) <= 0.0:
		return false
	if not _is_finite_int(range_raw) or int(range_raw) < 1:
		return false
	if not _is_finite_int(speed_raw) or int(speed_raw) < 1:
		return false
	if not _is_finite_int(approach_raw) or int(approach_raw) < 0:
		return false
	if is_nan(data.threat_cost) or is_inf(data.threat_cost) or data.threat_cost <= 0.0:
		return false

	# Reservasi ID + ownership hanya setelah seluruh validasi data statis lulus
	var resolved_id: String = _acquire_entity_id(p_entity_id, clean_mid, self)
	if resolved_id.is_empty():
		return false

	_entity_id = resolved_id
	_identity_released = false
	_monster_id = clean_mid
	_display_name = data.display_name
	_family_id = data.family_id
	_monster_type = data.monster_type
	_monster_class = data.monster_class
	_movement_domain = data.movement_domain
	_is_boss = false

	_max_hp = int(hp_raw)
	_atk = int(atk_raw)
	_def = int(def_raw)
	_mdef = int(mdef_raw)
	_attack_speed = float(aspd_raw)
	_attack_range = int(range_raw)
	_move_speed_ticks = int(speed_raw)
	_threat_cost = data.threat_cost
	_outside_threat_budget = false
	_target_priority = str(data.attack_profile.get("target_priority", MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL))

	_monster_core_type = str(data.reward_profile.get("monster_core_type", MonsterTaxonomyScript.get_core_type_for_class(data.monster_class)))
	_monster_material_id = str(data.reward_profile.get("monster_material_id", ""))
	_traits = _copy_string_array(data.traits)
	_trait_definitions = _copy_dict_array(data.trait_definitions)
	_mechanics_config = {}
	_configure_enemy_mechanics_from_traits(_trait_definitions)

	_reset_runtime_state(clean_lane, int(approach_raw), p_arrival_delay_ticks)
	_initialized_valid = true
	return true


func initialize_from_boss_content(
	data: BossContentDataScript,
	p_lane: String = LANE_CENTER,
	p_approach_distance: int = -1,
	p_entity_id: String = "",
	p_arrival_delay_ticks: int = 0
) -> bool:
	if _initialized_valid:
		return false
	if data == null:
		return false
	var clean_mid: String = data.id.strip_edges()
	var clean_lane: String = p_lane.strip_edges().to_upper()
	if clean_mid.is_empty() or not (clean_lane in VALID_LANES):
		return false
	if p_arrival_delay_ticks < 0:
		return false

	var hp_raw: Variant = data.base_stats.get("hp", 0)
	var atk_raw: Variant = data.base_stats.get("atk", 0)
	var def_raw: Variant = data.base_stats.get("def", 0)
	var mdef_raw: Variant = data.base_stats.get("mdef", 0)
	var aspd_raw: Variant = data.base_stats.get("aspd", 1.0)
	var range_raw: Variant = data.base_stats.get("range", 1)
	var speed_raw: Variant = data.movement_profile.get("move_speed_ticks", 2)
	var approach_raw: Variant = p_approach_distance if p_approach_distance >= 0 else data.movement_profile.get("approach_distance", 2)

	if not _is_finite_int(hp_raw) or int(hp_raw) <= 0:
		return false
	if not _is_finite_int(atk_raw) or int(atk_raw) < 0:
		return false
	if not _is_finite_int(def_raw) or int(def_raw) < 0:
		return false
	if not _is_finite_int(mdef_raw) or int(mdef_raw) < 0:
		return false
	if not _is_finite_number(aspd_raw) or float(aspd_raw) <= 0.0:
		return false
	if not _is_finite_int(range_raw) or int(range_raw) < 1:
		return false
	if not _is_finite_int(speed_raw) or int(speed_raw) < 1:
		return false
	if not _is_finite_int(approach_raw) or int(approach_raw) < 0:
		return false
	if is_nan(data.threat_cost) or is_inf(data.threat_cost) or data.threat_cost < 0.0:
		return false

	var resolved_id: String = _acquire_entity_id(p_entity_id, clean_mid, self)
	if resolved_id.is_empty():
		return false

	_entity_id = resolved_id
	_identity_released = false
	_monster_id = clean_mid
	_display_name = data.display_name
	_family_id = data.family_id
	_monster_type = data.monster_type
	_monster_class = MonsterTaxonomyScript.CLASS_BOSS
	_movement_domain = data.movement_domain
	_is_boss = true

	_max_hp = int(hp_raw)
	_atk = int(atk_raw)
	_def = int(def_raw)
	_mdef = int(mdef_raw)
	_attack_speed = float(aspd_raw)
	_attack_range = int(range_raw)
	_move_speed_ticks = int(speed_raw)
	_threat_cost = data.threat_cost
	_outside_threat_budget = data.outside_threat_budget
	_target_priority = str(data.attack_profile.get("target_priority", MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL))

	_monster_core_type = str(data.reward_profile.get("monster_core_type", MonsterTaxonomyScript.CORE_BOSS))
	_monster_material_id = str(data.reward_profile.get("monster_material_id", ""))
	_traits = _copy_string_array(data.traits)
	_trait_definitions = []
	_mechanics_config = data.mechanics_config.duplicate(true)
	_configure_boss_mechanics(_mechanics_config)

	_reset_runtime_state(clean_lane, int(approach_raw), p_arrival_delay_ticks)
	_initialized_valid = true
	return true


func _reset_runtime_state(p_lane: String, p_approach_distance: int, p_arrival_delay_ticks: int) -> void:
	current_hp = _max_hp
	is_alive = true
	death_tick = -1

	lane = p_lane
	tactical_zone = 0
	approach_distance = maxi(0, p_approach_distance)
	position_in_lane = 0.0
	lateral_offset = 0.0
	arrival_delay_ticks = maxi(0, p_arrival_delay_ticks)
	at_wall = false

	movement_state = MOVE_QUEUED if arrival_delay_ticks > 0 else MOVE_ADVANCING
	ticks_until_advance = _move_speed_ticks

	target_kind = TARGET_NONE
	target_id = ""
	combat_state = COMBAT_IDLE if arrival_delay_ticks > 0 else COMBAT_APPROACHING
	attack_cooldown = 0.0
	resurrection_count = 0
	phase_2_activated = false
	reward_settled = false


func _configure_enemy_mechanics_from_traits(p_defs: Array) -> void:
	aura_config = {}
	blood_drain_ratio = 0.0
	hp_threshold_buffs = []
	max_resurrections = 0
	resurrection_restore_ratio = 0.50
	resurrection_chances = []
	phase_2_hp_threshold = 0.50
	phase_2_atk_bonus = 0.0
	phase_2_aspd_bonus = 0.0
	for item in p_defs:
		if not (item is Dictionary):
			continue
		var td: Dictionary = item as Dictionary
		var kind: String = str(td.get("kind", "")).strip_edges().to_upper()
		match kind:
			"AURA":
				aura_config = td.duplicate(true)
			"RESURRECTION":
				max_resurrections = int(td.get("max_resurrections", 0))
				resurrection_restore_ratio = float(td.get("restore_hp_ratio", 0.50))
				resurrection_chances = (td.get("chances", [1.0]) as Array).duplicate(true)
			"ON_HIT_LIFESTEAL":
				blood_drain_ratio = float(td.get("heal_ratio_of_actual_damage", 0.0))
			"HP_THRESHOLD_BUFF":
				hp_threshold_buffs.append(td.duplicate(true))


func _configure_boss_mechanics(p_mc: Dictionary) -> void:
	aura_config = {}
	blood_drain_ratio = 0.0
	hp_threshold_buffs = []
	max_resurrections = 0
	resurrection_restore_ratio = 0.50
	resurrection_chances = []
	phase_2_hp_threshold = 0.50
	phase_2_atk_bonus = 0.0
	phase_2_aspd_bonus = 0.0
	if p_mc.has("resurrection") and p_mc["resurrection"] is Dictionary:
		var r_cfg: Dictionary = p_mc["resurrection"] as Dictionary
		max_resurrections = int(r_cfg.get("max_resurrections", 0))
		resurrection_restore_ratio = float(r_cfg.get("restore_hp_ratio", 0.50))
		resurrection_chances = (r_cfg.get("chances", [1.0]) as Array).duplicate(true)
	if p_mc.has("phase_2") and p_mc["phase_2"] is Dictionary:
		var p2_cfg: Dictionary = p_mc["phase_2"] as Dictionary
		phase_2_hp_threshold = float(p2_cfg.get("hp_threshold_ratio", 0.50))
		phase_2_atk_bonus = float(p2_cfg.get("atk_bonus", 0.0))
		phase_2_aspd_bonus = float(p2_cfg.get("aspd_bonus", 0.0))
	if p_mc.has("aura") and p_mc["aura"] is Dictionary:
		aura_config = (p_mc["aura"] as Dictionary).duplicate(true)


# ==============================================================================
# SNAPSHOT PEMISAHAN STATIC DATA VS RUNTIME STATE
# ==============================================================================

func get_static_data_snapshot() -> Dictionary:
	return {
		"monster_id": _monster_id,
		"display_name": _display_name,
		"family_id": _family_id,
		"monster_type": _monster_type,
		"monster_class": _monster_class,
		"movement_domain": _movement_domain,
		"is_boss": _is_boss,
		"max_hp": _max_hp,
		"atk": _atk,
		"def": _def,
		"mdef": _mdef,
		"attack_speed": _attack_speed,
		"attack_range": _attack_range,
		"move_speed_ticks": _move_speed_ticks,
		"threat_cost": _threat_cost,
		"outside_threat_budget": _outside_threat_budget,
		"target_priority": _target_priority,
		"monster_core_type": _monster_core_type,
		"monster_material_id": _monster_material_id,
		"traits": _copy_string_array(_traits),
		"trait_definitions": _copy_dict_array(_trait_definitions),
		"mechanics_config": _mechanics_config.duplicate(true)
	}


func get_runtime_state_snapshot() -> Dictionary:
	return {
		"entity_id": _entity_id,
		"current_hp": current_hp,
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
		"attack_cooldown": attack_cooldown,
		"resurrection_count": resurrection_count,
		"phase_2_activated": phase_2_activated,
		"reward_settled": reward_settled
	}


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
	if not _initialized_valid or not is_active_owner():
		return 0
	if amount <= 0:
		return 0
	if is_dead():
		return 0

	var actual_damage: int = mini(amount, current_hp)
	current_hp = maxi(0, current_hp - actual_damage)
	if current_hp == 0:
		mark_dead(p_tick)
	return actual_damage


## OPTION A (LOCKED): Menerapkan damage individual di mana excess damage DIBUANG.
## Menolak damage non-finite (NaN/Inf), <= 0, atau saat entitas sudah mati/non-owner.
func apply_damage_option_a(incoming_damage: Variant, p_tick: int = -1) -> Dictionary:
	if not _initialized_valid or not is_active_owner() or is_dead():
		return {
			"actual_damage": 0,
			"discarded_excess": 0,
			"killed": is_dead()
		}
	if not _is_finite_number(incoming_damage):
		return {
			"actual_damage": 0,
			"discarded_excess": 0,
			"killed": false
		}
	var dmg_int: int = int(floor(float(incoming_damage)))
	if dmg_int <= 0:
		return {
			"actual_damage": 0,
			"discarded_excess": 0,
			"killed": false
		}
	var actual_damage: int = mini(dmg_int, current_hp)
	var discarded_excess: int = maxi(0, dmg_int - actual_damage)
	current_hp = maxi(0, current_hp - actual_damage)
	if current_hp == 0:
		mark_dead(p_tick)
	return {
		"actual_damage": actual_damage,
		"discarded_excess": discarded_excess,
		"killed": is_dead()
	}


## Menerapkan damage dengan OPTION A (excess damage dibuang) sekaligus memproses
## mekanik individual (Skeleton Knight resurrection, Dullahan resurrection & Phase 2).
## Resurrection TIDAK menandai final death dan TIDAK mengklaim reward.
func apply_damage_with_mechanics(
	incoming_damage: Variant,
	seed_val: int = 42,
	roll_index: int = 0,
	p_tick: int = -1
) -> Dictionary:
	if not _initialized_valid or not is_active_owner() or is_dead():
		return {
			"actual_damage": 0,
			"discarded_excess": 0,
			"resurrected": false,
			"resurrection_count": resurrection_count,
			"phase_2_triggered_now": false,
			"phase_2_activated": phase_2_activated,
			"defeated": is_dead()
		}
	if not _is_finite_number(incoming_damage):
		return {
			"actual_damage": 0,
			"discarded_excess": 0,
			"resurrected": false,
			"resurrection_count": resurrection_count,
			"phase_2_triggered_now": false,
			"phase_2_activated": phase_2_activated,
			"defeated": false
		}
	var dmg_int: int = int(floor(float(incoming_damage)))
	if dmg_int <= 0:
		return {
			"actual_damage": 0,
			"discarded_excess": 0,
			"resurrected": false,
			"resurrection_count": resurrection_count,
			"phase_2_triggered_now": false,
			"phase_2_activated": phase_2_activated,
			"defeated": false
		}

	var actual_damage: int = mini(dmg_int, current_hp)
	var discarded_excess: int = maxi(0, dmg_int - actual_damage)
	current_hp = maxi(0, current_hp - actual_damage)

	var resurrected: bool = false
	var phase_2_now: bool = false

	if current_hp <= 0:
		current_hp = 0
		if resurrection_count < max_resurrections:
			var chance: float = 1.0
			if resurrection_count < resurrection_chances.size():
				chance = clampf(float(resurrection_chances[resurrection_count]), 0.0, 1.0)
			var roll: float = _deterministic_roll(seed_val, _entity_id + "_revive", resurrection_count * 31 + roll_index)
			if chance >= 1.0 or roll < chance:
				resurrection_count += 1
				current_hp = maxi(1, int(floor(float(_max_hp) * resurrection_restore_ratio)))
				is_alive = true
				death_tick = -1
				resurrected = true
			else:
				mark_dead(p_tick)
		else:
			mark_dead(p_tick)

	# Evaluasi Dullahan Phase 2 (sekali aktif saat HP < 50% Max HP & masih hidup, tidak pernah stack)
	if is_entity_alive() and (not phase_2_activated) and (phase_2_atk_bonus > 0.0 or phase_2_aspd_bonus > 0.0):
		if get_hp_ratio() < phase_2_hp_threshold:
			phase_2_activated = true
			phase_2_now = true

	return {
		"actual_damage": actual_damage,
		"discarded_excess": discarded_excess,
		"resurrected": resurrected,
		"resurrection_count": resurrection_count,
		"phase_2_triggered_now": phase_2_now,
		"phase_2_activated": phase_2_activated,
		"defeated": is_dead()
	}


## Blood Drain individual (Bloodwing Bat): heal hanya HP entitas ini sendiri
## sebesar 100% actual post-mitigation damage yang dihasilkan entitas ini sendiri.
func apply_blood_drain(actual_post_mitigation_damage: int) -> int:
	if blood_drain_ratio <= 0.0 or actual_post_mitigation_damage <= 0 or is_dead():
		return 0
	var heal_raw: int = int(floor(float(actual_post_mitigation_damage) * blood_drain_ratio))
	if heal_raw <= 0:
		return 0
	var before_hp: int = current_hp
	current_hp = mini(_max_hp, current_hp + heal_raw)
	return current_hp - before_hp


## Menghitung stat tempur efektif entitas individual secara deterministik:
## - Orc Berserker (HP <= 50%: +50% ATK/DEF/ASPD)
## - Crystal Golem (HP >= 75%: +50% DEF/MDEF)
## - Dullahan Phase 2 (HP < 50%: +25% ATK, +15% ASPD)
## - Family Auras (Goblin Warlord & Dullahan) dari sumber aura hidup pada area/lane sama.
func get_effective_combat_stats(aura_sources: Array = []) -> Dictionary:
	var atk_mult: float = 1.0
	var def_mult: float = 1.0
	var mdef_mult: float = 1.0
	var aspd_mult: float = 1.0

	var hp_ratio: float = get_hp_ratio()
	var alive_now: bool = is_entity_alive()

	for buff in hp_threshold_buffs:
		if not (buff is Dictionary):
			continue
		var b: Dictionary = buff as Dictionary
		var cond: String = str(b.get("condition", "")).to_upper()
		var thresh: float = float(b.get("hp_threshold_ratio", 0.50))
		var active: bool = false
		match cond:
			"HP_LTE":
				active = alive_now and (hp_ratio <= thresh + 0.0001)
			"HP_LT":
				active = alive_now and (hp_ratio < thresh)
			"HP_GTE":
				active = alive_now and (hp_ratio >= thresh - 0.0001)
			"HP_GT":
				active = alive_now and (hp_ratio > thresh)
		if active:
			atk_mult += float(b.get("atk_bonus", 0.0))
			def_mult += float(b.get("def_bonus", 0.0))
			mdef_mult += float(b.get("mdef_bonus", 0.0))
			aspd_mult += float(b.get("aspd_bonus", 0.0))

	if phase_2_activated:
		atk_mult += phase_2_atk_bonus
		aspd_mult += phase_2_aspd_bonus

	var applied_aura_ids: Dictionary = {}
	for other in aura_sources:
		if not (other is MonsterEntity):
			continue
		var src: MonsterEntity = other as MonsterEntity
		if not src.has_active_aura():
			continue
		var ac: Dictionary = src.aura_config
		var aura_id: String = str(ac.get("trait_id", src.entity_id))
		if applied_aura_ids.has(aura_id):
			continue
		if bool(ac.get("exclude_self", true)) and src == self:
			continue
		var target_fam: String = str(ac.get("target_family", "")).strip_edges().to_lower()
		if target_fam.is_empty() or _family_id != target_fam:
			continue
		var target_classes: Array = ac.get("target_classes", [])
		if not target_classes.is_empty() and not (_monster_class in target_classes):
			continue
		var same_area: bool = (src.tactical_zone == tactical_zone) or (src.lane == lane and src.tactical_zone > 0 and tactical_zone > 0)
		if not same_area:
			continue
		applied_aura_ids[aura_id] = true
		atk_mult += float(ac.get("atk_bonus", 0.0))
		def_mult += float(ac.get("def_bonus", 0.0))
		mdef_mult += float(ac.get("mdef_bonus", 0.0))
		aspd_mult += float(ac.get("aspd_bonus", 0.0))

	return {
		"atk": int(round(float(_atk) * atk_mult)),
		"def": int(round(float(_def) * def_mult)),
		"mdef": int(round(float(_mdef) * mdef_mult)),
		"aspd": snappedf(_attack_speed * aspd_mult, 0.001),
		"atk_multiplier": atk_mult,
		"def_multiplier": def_mult,
		"mdef_multiplier": mdef_mult,
		"aspd_multiplier": aspd_mult,
		"active_auras": applied_aura_ids.keys()
	}


func has_active_aura() -> bool:
	return is_entity_alive() and (not aura_config.is_empty())


## Jalur zero-allocation untuk menghitung attack pressure efektif per entitas pada hot loop Wave 99/100.
## Identik secara matematis dengan get_effective_combat_stats(aura_sources) untuk atk & aspd.
func compute_effective_pressure_fast(aura_sources: Array) -> int:
	var atk_mult: float = 1.0
	var aspd_mult: float = 1.0
	if phase_2_activated:
		atk_mult += phase_2_atk_bonus
		aspd_mult += phase_2_aspd_bonus
	if not hp_threshold_buffs.is_empty():
		var ratio: float = float(current_hp) / float(_max_hp) if _max_hp > 0 else 0.0
		for buff in hp_threshold_buffs:
			var cond: String = str(buff.get("condition", ""))
			var thr: float = float(buff.get("hp_threshold_ratio", 0.0))
			var active: bool = (ratio <= thr + 0.0001) if cond == "HP_LTE" else ((ratio >= thr - 0.0001) if cond == "HP_GTE" else false)
			if active:
				atk_mult += float(buff.get("atk_bonus", 0.0))
				aspd_mult += float(buff.get("aspd_bonus", 0.0))
	if not aura_sources.is_empty():
		var applied_id_1: String = ""
		var applied_id_2: String = ""
		for other in aura_sources:
			var src: MonsterEntity = other as MonsterEntity
			if src == null or not src.has_active_aura():
				continue
			var ac: Dictionary = src.aura_config
			var aura_id: String = str(ac.get("trait_id", src._entity_id))
			if aura_id == applied_id_1 or aura_id == applied_id_2:
				continue
			if bool(ac.get("exclude_self", true)) and src == self:
				continue
			if _family_id != str(ac.get("target_family", "")):
				continue
			var target_classes: Array = ac.get("target_classes", [])
			if not target_classes.is_empty() and not (_monster_class in target_classes):
				continue
			if src.tactical_zone != tactical_zone and not (src.lane == lane and src.tactical_zone > 0 and tactical_zone > 0):
				continue
			if applied_id_1.is_empty():
				applied_id_1 = aura_id
			else:
				applied_id_2 = aura_id
			atk_mult += float(ac.get("atk_bonus", 0.0))
			aspd_mult += float(ac.get("aspd_bonus", 0.0))
	var eff_atk: int = int(round(float(_atk) * atk_mult))
	var eff_aspd: float = snappedf(_attack_speed * aspd_mult, 0.001)
	return maxi(1, int(ceil(float(eff_atk) * eff_aspd)))


func has_combat_mechanics() -> bool:
	return max_resurrections > 0 or phase_2_atk_bonus > 0.0 or phase_2_aspd_bonus > 0.0


## Remaining Threat aktual entitas individual ini (Boss luar Threat Budget = 0.0).
func get_remaining_threat() -> float:
	if _outside_threat_budget or is_dead():
		return 0.0
	return _threat_cost


## Mengklaim reward kematian TEPAT SATU KALI setelah entitas benar-benar mati final.
## Tidak pernah memberi reward saat hidup, saat resurrect, atau lebih dari sekali.
func claim_death_reward_once() -> Dictionary:
	if not _initialized_valid or not is_active_owner():
		return {"claimed": false}
	if is_entity_alive() or reward_settled:
		return {"claimed": false}
	reward_settled = true
	return {
		"claimed": true,
		"entity_id": _entity_id,
		"monster_id": _monster_id,
		"monster_class": _monster_class,
		"is_boss": _is_boss,
		"core_type": _monster_core_type,
		"material_id": _monster_material_id
	}


func get_front_tactical_zone_for_lane() -> int:
	match lane:
		LANE_LEFT:
			return 1
		LANE_RIGHT:
			return 3
		_:
			return 2


func get_rear_tactical_zone_for_lane() -> int:
	match lane:
		LANE_LEFT:
			return 4
		LANE_RIGHT:
			return 6
		_:
			return 5


static func _deterministic_roll(seed_val: int, salt: String, index_val: int) -> float:
	var h: int = abs(("%d|%s|%d" % [seed_val, salt, index_val]).hash())
	return float(h % 10000) / 10000.0


func get_remaining_hp() -> int:
	return current_hp


func get_max_hp() -> int:
	return _max_hp


func get_hp_ratio() -> float:
	if _max_hp <= 0:
		return 0.0
	return float(current_hp) / float(_max_hp)


func is_entity_alive() -> bool:
	return _initialized_valid and is_active_owner() and is_alive and current_hp > 0


func is_dead() -> bool:
	return (not _initialized_valid) or (not is_active_owner()) or (not is_alive) or current_hp <= 0


## Menandai entitas ini sebagai mati tepat satu kali secara konsisten.
## Pemanggilan berulang setelah mati TIDAK menimpa death_tick awal.
func mark_dead(p_death_tick: int = -1) -> void:
	if not is_alive:
		current_hp = 0
		combat_state = COMBAT_DEAD
		movement_state = MOVE_STOPPED
		target_kind = TARGET_NONE
		target_id = ""
		return
	current_hp = 0
	is_alive = false
	combat_state = COMBAT_DEAD
	movement_state = MOVE_STOPPED
	target_kind = TARGET_NONE
	target_id = ""
	death_tick = p_death_tick if p_death_tick >= 0 else -1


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
# VALIDASI INVARIAN, CLONE & SERIALISASI KETAT (PURE DOMAIN)
# ==============================================================================

func validate_invariants() -> bool:
	if not _initialized_valid:
		return false
	if not is_active_owner():
		return false
	if not is_valid_explicit_id(_entity_id):
		return false
	if _monster_id.strip_edges().is_empty():
		return false
	if not (lane in VALID_LANES):
		return false
	if tactical_zone < 0 or tactical_zone > 6:
		return false
	if approach_distance < 0 or arrival_delay_ticks < 0 or ticks_until_advance < 0:
		return false
	if is_nan(position_in_lane) or is_inf(position_in_lane):
		return false
	if is_nan(lateral_offset) or is_inf(lateral_offset):
		return false
	if is_nan(attack_cooldown) or is_inf(attack_cooldown) or attack_cooldown < 0.0:
		return false
	if _max_hp <= 0:
		return false
	if current_hp < 0 or current_hp > _max_hp:
		return false
	if _atk < 0 or _def < 0 or _mdef < 0:
		return false
	if is_nan(_attack_speed) or is_inf(_attack_speed) or _attack_speed <= 0.0:
		return false
	if _attack_range < 1 or _move_speed_ticks < 1:
		return false
	if is_nan(_threat_cost) or is_inf(_threat_cost) or _threat_cost < 0.0:
		return false
	if not (movement_state in VALID_MOVEMENT_STATES):
		return false
	if not (target_kind in VALID_TARGET_KINDS):
		return false
	if not (combat_state in VALID_COMBAT_STATES):
		return false
	if death_tick < -1:
		return false
	# Konsistensi ketat status hidup / mati
	if is_alive:
		if current_hp <= 0:
			return false
		if combat_state == COMBAT_DEAD:
			return false
		if death_tick != -1:
			return false
	else:
		if current_hp != 0:
			return false
		if combat_state != COMBAT_DEAD:
			return false
		if movement_state != MOVE_STOPPED:
			return false
		if target_kind != TARGET_NONE or not target_id.is_empty():
			return false
	return true


## Membuat salinan independen dari MonsterEntity ini.
## - Default `p_preserve_id = false`: menghasilkan ID unik baru dengan ownership baru untuk salinan;
##   entitas asal tetap aktif dengan ID-nya sendiri.
## - Jika `p_preserve_id = true`: SELALU menolak (return null) karena entitas asal masih merupakan
##   pemilik aktif atas `_entity_id` — mencegah dua entitas aktif ber-ID identik.
##   Untuk pemindahan identitas terkontrol (mengganti entitas asal), gunakan `clone_with_ownership_transfer()`.
func clone(p_preserve_id: bool = false) -> MonsterEntity:
	if not validate_invariants():
		return null
	if p_preserve_id:
		# Entitas asal masih pemilik aktif _entity_id -> dilarang keras menduplikasi identitas aktif.
		return null

	var copy: MonsterEntity = new("", 1, 0, 0, 0, 1.0, 1, LANE_CENTER, "", true)
	var new_id: String = _acquire_entity_id("", _monster_id, copy)
	if new_id.is_empty():
		return null
	_copy_fields_to(copy)
	copy._initialized_valid = true
	return copy


## Membuat salinan dengan `entity_id` yang sama melalui transfer ownership atomik:
## - Entitas asal dicabut kepemilikannya dan dinonaktifkan (`is_active_owner() == false`,
##   `is_entity_alive() == false`, `validate_invariants() == false`).
## - Salinan baru menjadi SATU-SATUNYA pemilik aktif atas `entity_id` tersebut.
func clone_with_ownership_transfer() -> MonsterEntity:
	if not validate_invariants():
		return null
	var preserved_id: String = _entity_id
	var copy: MonsterEntity = new("", 1, 0, 0, 0, 1.0, 1, LANE_CENTER, "", true)
	_copy_fields_to(copy)
	# Cabut kepemilikan asal secara atomik, lalu klaim ulang untuk salinan baru
	if not unregister_entity_id(preserved_id, self):
		return null
	if not register_entity_id(preserved_id, copy):
		return null
	copy._initialized_valid = true
	return copy


func _copy_fields_to(copy: MonsterEntity) -> void:
	copy._monster_id = _monster_id
	copy._display_name = _display_name
	copy._family_id = _family_id
	copy._monster_type = _monster_type
	copy._monster_class = _monster_class
	copy._movement_domain = _movement_domain
	copy._is_boss = _is_boss
	copy._max_hp = _max_hp
	copy._atk = _atk
	copy._def = _def
	copy._mdef = _mdef
	copy._attack_speed = _attack_speed
	copy._attack_range = _attack_range
	copy._move_speed_ticks = _move_speed_ticks
	copy._threat_cost = _threat_cost
	copy._outside_threat_budget = _outside_threat_budget
	copy._target_priority = _target_priority
	copy._monster_core_type = _monster_core_type
	copy._monster_material_id = _monster_material_id
	copy._traits = _copy_string_array(_traits)
	copy._trait_definitions = _copy_dict_array(_trait_definitions)
	copy._mechanics_config = _mechanics_config.duplicate(true)

	copy.current_hp = current_hp
	copy.is_alive = is_alive
	copy.death_tick = death_tick
	copy.lane = lane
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
	copy.resurrection_count = resurrection_count
	copy.max_resurrections = max_resurrections
	copy.resurrection_restore_ratio = resurrection_restore_ratio
	copy.resurrection_chances = resurrection_chances.duplicate(true)
	copy.phase_2_activated = phase_2_activated
	copy.phase_2_hp_threshold = phase_2_hp_threshold
	copy.phase_2_atk_bonus = phase_2_atk_bonus
	copy.phase_2_aspd_bonus = phase_2_aspd_bonus
	copy.aura_config = aura_config.duplicate(true)
	copy.blood_drain_ratio = blood_drain_ratio
	copy.hp_threshold_buffs = hp_threshold_buffs.duplicate(true)
	copy.reward_settled = reward_settled


func to_dictionary() -> Dictionary:
	return {
		"entity_id": _entity_id,
		"monster_id": _monster_id,
		"display_name": _display_name,
		"family_id": _family_id,
		"monster_type": _monster_type,
		"monster_class": _monster_class,
		"movement_domain": _movement_domain,
		"is_boss": _is_boss,
		"max_hp": _max_hp,
		"current_hp": current_hp,
		"atk": _atk,
		"def": _def,
		"mdef": _mdef,
		"attack_speed": _attack_speed,
		"attack_range": _attack_range,
		"move_speed_ticks": _move_speed_ticks,
		"threat_cost": _threat_cost,
		"outside_threat_budget": _outside_threat_budget,
		"target_priority": _target_priority,
		"monster_core_type": _monster_core_type,
		"monster_material_id": _monster_material_id,
		"traits": _copy_string_array(_traits),
		"trait_definitions": _copy_dict_array(_trait_definitions),
		"mechanics_config": _mechanics_config.duplicate(true),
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
		"attack_cooldown": attack_cooldown,
		"resurrection_count": resurrection_count,
		"phase_2_activated": phase_2_activated,
		"reward_settled": reward_settled
	}


## Memvalidasi Dictionary serialisasi secara ketat TANPA sanitasi diam-diam.
static func validate_dictionary(dict: Dictionary, p_check_id_conflict: bool = true) -> Dictionary:
	var errors: Array[String] = []
	if dict.is_empty():
		errors.append("EMPTY_DICTIONARY")
		return {"valid": false, "errors": errors}

	# 1. Validasi entity_id & konflik ID
	if not dict.has("entity_id") or typeof(dict["entity_id"]) != TYPE_STRING:
		errors.append("MISSING_OR_INVALID_ENTITY_ID")
	else:
		var eid: String = str(dict["entity_id"])
		if not is_valid_explicit_id(eid):
			errors.append("INVALID_ENTITY_ID:%s" % eid)
		elif p_check_id_conflict and _get_live_owner(eid) != null:
			errors.append("DUPLICATE_ENTITY_ID:%s" % eid)

	# 2. Validasi monster_id
	if not dict.has("monster_id") or typeof(dict["monster_id"]) != TYPE_STRING:
		errors.append("MISSING_OR_INVALID_MONSTER_ID")
	else:
		var mid: String = str(dict["monster_id"]).strip_edges()
		if mid.is_empty():
			errors.append("EMPTY_MONSTER_ID")

	# 3. Validasi max_hp & current_hp
	var mhp_valid: bool = false
	var mhp: int = 0
	if not dict.has("max_hp") or not _is_finite_int(dict["max_hp"]):
		errors.append("INVALID_MAX_HP")
	else:
		mhp = int(dict["max_hp"])
		if mhp <= 0:
			errors.append("NON_POSITIVE_MAX_HP")
		else:
			mhp_valid = true

	var chp_valid: bool = false
	var chp: int = 0
	if not dict.has("current_hp") or not _is_finite_int(dict["current_hp"]):
		errors.append("INVALID_CURRENT_HP")
	else:
		chp = int(dict["current_hp"])
		if chp < 0:
			errors.append("NEGATIVE_CURRENT_HP")
		elif mhp_valid and chp > mhp:
			errors.append("CURRENT_HP_EXCEEDS_MAX_HP")
		else:
			chp_valid = true

	# 4. Validasi properti numerik lain (menolak NaN, Infinity, tipe non-numerik, dan rentang salah)
	for int_nonneg_key in ["atk", "def", "mdef", "approach_distance", "arrival_delay_ticks", "ticks_until_advance"]:
		if dict.has(int_nonneg_key):
			if not _is_finite_int(dict[int_nonneg_key]) or int(dict[int_nonneg_key]) < 0:
				errors.append("INVALID_%s" % str(int_nonneg_key).to_upper())

	for int_pos_key in ["attack_range", "move_speed_ticks"]:
		if dict.has(int_pos_key):
			if not _is_finite_int(dict[int_pos_key]) or int(dict[int_pos_key]) < 1:
				errors.append("INVALID_%s" % str(int_pos_key).to_upper())

	if dict.has("tactical_zone"):
		if not _is_finite_int(dict["tactical_zone"]):
			errors.append("INVALID_TACTICAL_ZONE")
		else:
			var tz: int = int(dict["tactical_zone"])
			if tz < 0 or tz > 6:
				errors.append("OUT_OF_RANGE_TACTICAL_ZONE")

	if dict.has("attack_speed"):
		if not _is_finite_number(dict["attack_speed"]) or float(dict["attack_speed"]) <= 0.0:
			errors.append("INVALID_ATTACK_SPEED")

	if dict.has("threat_cost"):
		if not _is_finite_number(dict["threat_cost"]) or float(dict["threat_cost"]) < 0.0:
			errors.append("INVALID_THREAT_COST")

	for float_any_key in ["position_in_lane", "lateral_offset"]:
		if dict.has(float_any_key):
			if not _is_finite_number(dict[float_any_key]):
				errors.append("INVALID_%s" % str(float_any_key).to_upper())

	if dict.has("attack_cooldown"):
		if not _is_finite_number(dict["attack_cooldown"]) or float(dict["attack_cooldown"]) < 0.0:
			errors.append("INVALID_ATTACK_COOLDOWN")

	var dt_val: int = -1
	var dt_valid: bool = true
	if dict.has("death_tick"):
		if not _is_finite_int(dict["death_tick"]) or int(dict["death_tick"]) < -1:
			errors.append("INVALID_DEATH_TICK")
			dt_valid = false
		else:
			dt_val = int(dict["death_tick"])

	# 5. Validasi enum ketat: lane, movement_state, combat_state, target_kind
	if not dict.has("lane") or typeof(dict["lane"]) != TYPE_STRING:
		errors.append("MISSING_OR_INVALID_LANE")
	else:
		var lane_str: String = str(dict["lane"])
		if not (lane_str in VALID_LANES):
			errors.append("INVALID_LANE:%s" % lane_str)

	var move_str: String = ""
	var move_valid: bool = false
	if not dict.has("movement_state") or typeof(dict["movement_state"]) != TYPE_STRING:
		errors.append("MISSING_OR_INVALID_MOVEMENT_STATE")
	else:
		move_str = str(dict["movement_state"])
		if not (move_str in VALID_MOVEMENT_STATES):
			errors.append("INVALID_MOVEMENT_STATE:%s" % move_str)
		else:
			move_valid = true

	var combat_str: String = ""
	var combat_valid: bool = false
	if not dict.has("combat_state") or typeof(dict["combat_state"]) != TYPE_STRING:
		errors.append("MISSING_OR_INVALID_COMBAT_STATE")
	else:
		combat_str = str(dict["combat_state"])
		if not (combat_str in VALID_COMBAT_STATES):
			errors.append("INVALID_COMBAT_STATE:%s" % combat_str)
		else:
			combat_valid = true

	var tk_str: String = TARGET_NONE
	var tk_valid: bool = true
	if dict.has("target_kind"):
		if typeof(dict["target_kind"]) != TYPE_STRING:
			errors.append("INVALID_TARGET_KIND")
			tk_valid = false
		else:
			tk_str = str(dict["target_kind"])
			if not (tk_str in VALID_TARGET_KINDS):
				errors.append("INVALID_TARGET_KIND:%s" % tk_str)
				tk_valid = false

	# 6. Konsistensi ketat is_alive <-> current_hp <-> combat_state <-> death_tick <-> movement/target
	if not dict.has("is_alive") or typeof(dict["is_alive"]) != TYPE_BOOL:
		errors.append("MISSING_OR_INVALID_IS_ALIVE")
	else:
		var alive_flag: bool = bool(dict["is_alive"])
		if alive_flag:
			if chp_valid and chp <= 0:
				errors.append("INCONSISTENT_ALIVE_WITH_ZERO_HP")
			if combat_valid and combat_str == COMBAT_DEAD:
				errors.append("INCONSISTENT_ALIVE_WITH_DEAD_COMBAT_STATE")
			if dt_valid and dt_val != -1:
				errors.append("INCONSISTENT_ALIVE_WITH_DEATH_TICK")
		else:
			if chp_valid and chp > 0:
				errors.append("INCONSISTENT_DEAD_WITH_POSITIVE_HP")
			if combat_valid and combat_str != COMBAT_DEAD:
				errors.append("INCONSISTENT_DEAD_WITH_NON_DEAD_COMBAT_STATE")
			if move_valid and move_str != MOVE_STOPPED:
				errors.append("INCONSISTENT_DEAD_WITH_ACTIVE_MOVEMENT_STATE")
			if tk_valid and tk_str != TARGET_NONE:
				errors.append("INCONSISTENT_DEAD_WITH_ACTIVE_TARGET")
			if dict.has("target_id") and typeof(dict["target_id"]) == TYPE_STRING and not str(dict["target_id"]).strip_edges().is_empty():
				errors.append("INCONSISTENT_DEAD_WITH_TARGET_ID")

	# 7. Validasi tipe koleksi metadata opsional
	if dict.has("traits") and not (dict["traits"] is Array):
		errors.append("INVALID_TRAITS_TYPE")
	if dict.has("trait_definitions") and not (dict["trait_definitions"] is Array):
		errors.append("INVALID_TRAIT_DEFINITIONS_TYPE")
	if dict.has("mechanics_config") and not (dict["mechanics_config"] is Dictionary):
		errors.append("INVALID_MECHANICS_CONFIG_TYPE")

	return {
		"valid": errors.is_empty(),
		"errors": errors
	}


## Deserialisasi dengan hasil terstruktur (`{"success": bool, "entity": MonsterEntity, "errors": Array[String]}`).
static func from_dictionary_validated(dict: Dictionary) -> Dictionary:
	var check: Dictionary = validate_dictionary(dict, true)
	if not bool(check.get("valid", false)):
		return {
			"success": false,
			"entity": null,
			"errors": check.get("errors", [])
		}

	var eid: String = str(dict["entity_id"])
	var was_issued_before: bool = _issued_session_ids.has(eid)
	var ent: MonsterEntity = new("", 1, 0, 0, 0, 1.0, 1, LANE_CENTER, "", true)
	if not register_entity_id(eid, ent):
		return {
			"success": false,
			"entity": null,
			"errors": ["DUPLICATE_ENTITY_ID:%s" % eid]
		}
	ent._monster_id = str(dict["monster_id"]).strip_edges()
	ent._display_name = str(dict.get("display_name", ""))
	ent._family_id = str(dict.get("family_id", ""))
	ent._monster_type = str(dict.get("monster_type", ""))
	ent._monster_class = str(dict.get("monster_class", MonsterTaxonomyScript.CLASS_BASIC))
	ent._movement_domain = str(dict.get("movement_domain", MonsterTaxonomyScript.MOVEMENT_GROUND))
	ent._is_boss = bool(dict.get("is_boss", false))
	ent._max_hp = int(dict["max_hp"])
	ent._atk = int(dict.get("atk", 0))
	ent._def = int(dict.get("def", 0))
	ent._mdef = int(dict.get("mdef", 0))
	ent._attack_speed = float(dict.get("attack_speed", 1.0))
	ent._attack_range = int(dict.get("attack_range", 1))
	ent._move_speed_ticks = int(dict.get("move_speed_ticks", 1))
	ent._threat_cost = float(dict.get("threat_cost", 1.0))
	ent._outside_threat_budget = bool(dict.get("outside_threat_budget", ent._is_boss))
	ent._target_priority = str(dict.get("target_priority", MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL))
	ent._monster_core_type = str(dict.get("monster_core_type", MonsterTaxonomyScript.get_core_type_for_class(ent._monster_class)))
	ent._monster_material_id = str(dict.get("monster_material_id", ""))
	ent._traits = _copy_string_array(dict["traits"] as Array) if dict.has("traits") else []
	ent._trait_definitions = _copy_dict_array(dict["trait_definitions"] as Array) if dict.has("trait_definitions") else []
	ent._mechanics_config = (dict["mechanics_config"] as Dictionary).duplicate(true) if dict.has("mechanics_config") else {}

	ent.current_hp = int(dict["current_hp"])
	ent.is_alive = bool(dict["is_alive"])
	ent.death_tick = int(dict.get("death_tick", -1))
	ent.lane = str(dict["lane"])
	ent.tactical_zone = int(dict.get("tactical_zone", 0))
	ent.approach_distance = int(dict.get("approach_distance", 2))
	ent.position_in_lane = float(dict.get("position_in_lane", 0.0))
	ent.lateral_offset = float(dict.get("lateral_offset", 0.0))
	ent.arrival_delay_ticks = int(dict.get("arrival_delay_ticks", 0))
	ent.at_wall = bool(dict.get("at_wall", false))
	ent.movement_state = str(dict["movement_state"])
	ent.ticks_until_advance = int(dict.get("ticks_until_advance", ent._move_speed_ticks))
	ent.target_kind = str(dict.get("target_kind", TARGET_NONE))
	ent.target_id = "" if ent.target_kind == TARGET_NONE else str(dict.get("target_id", "")).strip_edges()
	ent.combat_state = str(dict["combat_state"])
	ent.attack_cooldown = float(dict.get("attack_cooldown", 0.0))
	if ent._is_boss:
		ent._configure_boss_mechanics(ent._mechanics_config)
	else:
		ent._configure_enemy_mechanics_from_traits(ent._trait_definitions)
	ent.resurrection_count = maxi(0, int(dict.get("resurrection_count", 0)))
	ent.phase_2_activated = bool(dict.get("phase_2_activated", false))
	ent.reward_settled = bool(dict.get("reward_settled", false))
	ent._initialized_valid = true

	if not ent.validate_invariants():
		unregister_entity_id(eid, ent)
		if not was_issued_before:
			_issued_session_ids.erase(eid)
		return {
			"success": false,
			"entity": null,
			"errors": ["INVARIANT_CHECK_FAILED"]
		}

	return {
		"success": true,
		"entity": ent,
		"errors": []
	}


## Signature kompatibel yang mendelegasikan penuh ke validasi ketat `from_dictionary_validated()`.
static func from_dictionary(dict: Dictionary) -> MonsterEntity:
	var res: Dictionary = from_dictionary_validated(dict)
	if not bool(res.get("success", false)):
		return null
	return res.get("entity", null) as MonsterEntity


# ==============================================================================
# INTERNAL HELPERS
# ==============================================================================

static func _is_finite_number(val: Variant) -> bool:
	var t: int = typeof(val)
	if t == TYPE_INT:
		return true
	if t == TYPE_FLOAT:
		var f: float = float(val)
		return (not is_nan(f)) and (not is_inf(f))
	return false


static func _is_finite_int(val: Variant) -> bool:
	var t: int = typeof(val)
	if t == TYPE_INT:
		return true
	if t == TYPE_FLOAT:
		var f: float = float(val)
		if is_nan(f) or is_inf(f):
			return false
		return floor(f) == f
	return false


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
