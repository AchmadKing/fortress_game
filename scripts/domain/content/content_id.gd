class_name ContentId
extends RefCounted

## ContentId
## Otoritas validasi & normalisasi stable unique Content ID untuk Phase 8 (Domain Layer).
## Format kanonikal: "<namespace>.<slug>"
## Contoh: "enemy.goblin", "boss.boss_01", "hero.hero_01", "wave.wave_001", "progression.stage_01"
## ID bersifat stabil dan independen dari display_name.

const NAMESPACE_ENEMY: String = "enemy"
const NAMESPACE_BOSS: String = "boss"
const NAMESPACE_HERO: String = "hero"
const NAMESPACE_WAVE: String = "wave"
const NAMESPACE_PROGRESSION: String = "progression"

const VALID_NAMESPACES: Array[String] = [
	NAMESPACE_ENEMY,
	NAMESPACE_BOSS,
	NAMESPACE_HERO,
	NAMESPACE_WAVE,
	NAMESPACE_PROGRESSION
]


## Memeriksa apakah namespace terdaftar dalam katalog kanonikal Phase 8
static func is_valid_namespace(ns: String) -> bool:
	return ns.strip_edges().to_lower() in VALID_NAMESPACES


## Membentuk stable ID dari namespace dan slug (tanpa melakukan bypass validasi)
static func make(ns: String, slug: String) -> String:
	var clean_ns: String = ns.strip_edges().to_lower()
	var clean_slug: String = slug.strip_edges().to_lower()
	if clean_ns.is_empty() or clean_slug.is_empty():
		return ""
	return "%s.%s" % [clean_ns, clean_slug]


## Normalisasi ringan (hanya trim spasi pinggir; tidak mengubah huruf besar menjadi kecil secara diam-diam agar ID tidak sah tetap terdeteksi)
static func clean(raw_id: String) -> String:
	return raw_id.strip_edges()


## Mengambil prefix namespace dari content_id ("" jika tidak ada titik)
static func get_namespace(content_id: String) -> String:
	var trimmed: String = content_id.strip_edges()
	var dot_idx: int = trimmed.find(".")
	if dot_idx <= 0:
		return ""
	return trimmed.substr(0, dot_idx)


## Mengambil bagian slug dari content_id ("" jika tidak ada titik)
static func get_slug(content_id: String) -> String:
	var trimmed: String = content_id.strip_edges()
	var dot_idx: int = trimmed.find(".")
	if dot_idx <= 0 or dot_idx >= trimmed.length() - 1:
		return ""
	return trimmed.substr(dot_idx + 1)


## Memvalidasi format stable ContentId dan mengembalikan hasil terstruktur
static func validate_with_reason(content_id: String, expected_namespace: String = "") -> Dictionary:
	if content_id.is_empty():
		return {"valid": false, "reason": "EMPTY_ID"}
	if content_id != content_id.strip_edges():
		return {"valid": false, "reason": "LEADING_OR_TRAILING_WHITESPACE"}

	var parts: PackedStringArray = content_id.split(".", true)
	if parts.size() != 2:
		return {"valid": false, "reason": "INVALID_FORMAT_EXPECTED_NAMESPACE_DOT_SLUG"}

	var ns: String = parts[0]
	var slug: String = parts[1]

	if not (ns in VALID_NAMESPACES):
		return {"valid": false, "reason": "INVALID_NAMESPACE"}

	if not expected_namespace.is_empty() and ns != expected_namespace:
		return {"valid": false, "reason": "NAMESPACE_MISMATCH"}

	if slug.is_empty():
		return {"valid": false, "reason": "EMPTY_SLUG"}

	if slug.begins_with("_") or slug.ends_with("_") or ("__" in slug):
		return {"valid": false, "reason": "INVALID_SLUG_UNDERSCORE_PLACEMENT"}

	var first_code: int = slug.unicode_at(0)
	if first_code < 97 or first_code > 122: # 'a'..'z'
		return {"valid": false, "reason": "SLUG_MUST_START_WITH_LOWERCASE_LETTER"}

	for i in range(slug.length()):
		var ch: int = slug.unicode_at(i)
		var is_lower: bool = (ch >= 97 and ch <= 122)
		var is_digit: bool = (ch >= 48 and ch <= 57)
		var is_under: bool = (ch == 95)
		if not (is_lower or is_digit or is_under):
			return {"valid": false, "reason": "SLUG_CONTAINS_INVALID_CHARACTER"}

	return {"valid": true, "reason": "OK"}


## Validasi boolean ringkas
static func is_valid(content_id: String, expected_namespace: String = "") -> bool:
	return bool(validate_with_reason(content_id, expected_namespace).get("valid", false))
