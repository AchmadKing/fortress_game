class_name MonsterTaxonomy
extends RefCounted

## MonsterTaxonomy
## Otoritas taksonomi monster Phase 8B (Pure Domain Layer).
## Memisahkan secara tegas:
## - Monster Family (goblin, skeleton, orc, golem, bat) -> 1 wave = 1 family
## - Monster Type (HUMANOID, UNDEAD, CONSTRUCT, BEAST; extensible untuk DRAGON di masa depan)
## - Monster Class (BASIC, ELITE, BOSS)
## - Monster Core Classification (BASIC_MONSTER_CORE, ELITE_MONSTER_CORE, BOSS_MONSTER_CORE)
## - Unified Target Priority (NEAREST_UNIT_IN_LANE_THEN_WALL)
## Bebas dari dependensi Node, SceneTree, UI, dan file I/O.

# Active Monster Families (Phase 8B)
const FAMILY_GOBLIN: String = "goblin"
const FAMILY_SKELETON: String = "skeleton"
const FAMILY_ORC: String = "orc"
const FAMILY_GOLEM: String = "golem"
const FAMILY_BAT: String = "bat"

const ACTIVE_FAMILIES: Array[String] = [
	FAMILY_GOBLIN,
	FAMILY_SKELETON,
	FAMILY_ORC,
	FAMILY_GOLEM,
	FAMILY_BAT
]

# Monster Types (family != type; extensible untuk DRAGON tanpa rombak sistem)
const TYPE_HUMANOID: String = "HUMANOID"
const TYPE_UNDEAD: String = "UNDEAD"
const TYPE_CONSTRUCT: String = "CONSTRUCT"
const TYPE_BEAST: String = "BEAST"
# Reserved extensible type — belum aktif sebagai content di Phase 8B
const TYPE_DRAGON_RESERVED: String = "DRAGON"

const ACTIVE_TYPES: Array[String] = [
	TYPE_HUMANOID,
	TYPE_UNDEAD,
	TYPE_CONSTRUCT,
	TYPE_BEAST
]

const EXTENSIBLE_TYPES: Array[String] = [
	TYPE_HUMANOID,
	TYPE_UNDEAD,
	TYPE_CONSTRUCT,
	TYPE_BEAST,
	TYPE_DRAGON_RESERVED
]

# Monster Classification
const CLASS_BASIC: String = "BASIC"
const CLASS_ELITE: String = "ELITE"
const CLASS_BOSS: String = "BOSS"

const VALID_CLASSES: Array[String] = [
	CLASS_BASIC,
	CLASS_ELITE,
	CLASS_BOSS
]

# Movement Domains
const MOVEMENT_GROUND: String = "GROUND"
const MOVEMENT_AIR: String = "AIR"

const VALID_MOVEMENT_DOMAINS: Array[String] = [
	MOVEMENT_GROUND,
	MOVEMENT_AIR
]

# Monster Core Classification (terpisah dari Monster Material)
const CORE_BASIC: String = "BASIC_MONSTER_CORE"
const CORE_ELITE: String = "ELITE_MONSTER_CORE"
const CORE_BOSS: String = "BOSS_MONSTER_CORE"

const VALID_MONSTER_CORES: Array[String] = [
	CORE_BASIC,
	CORE_ELITE,
	CORE_BOSS
]

const RESERVED_CORE_IDENTIFIERS: Array[String] = [
	CORE_BASIC,
	CORE_ELITE,
	CORE_BOSS,
	"MONSTER_CORE"
]

# Canonical Targeting (berlaku untuk seluruh Basic, Elite, dan Boss Phase 8B)
const TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL: String = "NEAREST_UNIT_IN_LANE_THEN_WALL"

# Speed Tier Labels -> Deterministic Tick Interval
const SPEED_VERY_FAST: String = "VERY_FAST"
const SPEED_FAST: String = "FAST"
const SPEED_MEDIUM: String = "MEDIUM"
const SPEED_MEDIUM_SLOW: String = "MEDIUM_SLOW"
const SPEED_SLOW: String = "SLOW"
const SPEED_VERY_SLOW: String = "VERY_SLOW"


static func is_active_family(family_id: String) -> bool:
	return family_id.strip_edges().to_lower() in ACTIVE_FAMILIES


static func is_active_type(monster_type: String) -> bool:
	return monster_type.strip_edges().to_upper() in ACTIVE_TYPES


static func is_extensible_type(monster_type: String) -> bool:
	return monster_type.strip_edges().to_upper() in EXTENSIBLE_TYPES


static func is_valid_class(monster_class: String) -> bool:
	return monster_class.strip_edges().to_upper() in VALID_CLASSES


static func is_valid_movement_domain(domain: String) -> bool:
	return domain.strip_edges().to_upper() in VALID_MOVEMENT_DOMAINS


static func is_valid_monster_core_type(core_type: String) -> bool:
	return core_type.strip_edges().to_upper() in VALID_MONSTER_CORES


static func is_reserved_core_identifier(identifier: String) -> bool:
	return identifier.strip_edges().to_upper() in RESERVED_CORE_IDENTIFIERS


static func get_core_type_for_class(monster_class: String) -> String:
	match monster_class.strip_edges().to_upper():
		CLASS_BASIC:
			return CORE_BASIC
		CLASS_ELITE:
			return CORE_ELITE
		CLASS_BOSS:
			return CORE_BOSS
		_:
			return ""


static func speed_label_to_ticks(speed_label: String) -> int:
	match speed_label.strip_edges().to_upper():
		SPEED_VERY_FAST, SPEED_FAST:
			return 1
		SPEED_MEDIUM:
			return 2
		SPEED_MEDIUM_SLOW, SPEED_SLOW:
			return 3
		SPEED_VERY_SLOW:
			return 4
		_:
			return 2
