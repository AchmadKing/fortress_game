class_name MerchantModel
extends RefCounted

## MerchantModel
## Model domain murni untuk sistem Merchant / Supply Depot (Phase 7D).
## Mengelola inventaris slot terbatas (4-6 slot), stok material, konfigurasi harga terpusat,
## serta penyegaran stok deterministik berbasis seed dan gelombang tanpa global RNG atau timer.
##
## ATURAN KERAS ARSITEKTUR:
## - Tidak menyimpan saldo Gold atau material milik pemain (Single Source of Truth = ResourceLedger).
## - Hanya menyediakan BASIC_MATERIAL dan RARE_MATERIAL.
## - Tidak menjual Gold, Monster Core, Monster Material, Equipment, Hero, Soldier, atau Building.
## - Seluruh angka harga dan rentang stok diklasifikasikan sebagai PROVISIONAL / CONFIG CANDIDATE.

const ResourceLedger = preload("res://scripts/domain/model/resource_ledger.gd")

# Sumber daya yang diizinkan untuk dibeli dari Merchant (strict whitelist)
const ALLOWED_RESOURCE_TYPES: Array[String] = [
	ResourceLedger.RESOURCE_BASIC_MATERIAL,
	ResourceLedger.RESOURCE_RARE_MATERIAL
]

# Sumber daya yang diizinkan untuk dijual pemain ke Market (centralized pricing authority)
const SELLABLE_RESOURCE_TYPES: Array[String] = [
	ResourceLedger.RESOURCE_BASIC_MATERIAL,
	ResourceLedger.RESOURCE_RARE_MATERIAL,
	ResourceLedger.RESOURCE_MONSTER_MATERIAL,
	ResourceLedger.RESOURCE_MONSTER_CORE
]

const PROVISIONAL_SELL_PRICE_CONFIG: Dictionary = {
	ResourceLedger.RESOURCE_BASIC_MATERIAL: 8,
	ResourceLedger.RESOURCE_RARE_MATERIAL: 60,
	ResourceLedger.RESOURCE_MONSTER_MATERIAL: 10,
	ResourceLedger.RESOURCE_MONSTER_CORE: 25
}

# ==============================================================================
# CENTRALIZED MERCHANT CONFIGURATION (PROVISIONAL / CONFIG CANDIDATE)
# ==============================================================================
# Seluruh nilai di bawah ini adalah balancing candidate yang mudah dikonfigurasi
# dari satu lokasi otoritas dan BUKAN nilai ekonomi kanonikal permanen.

const PROVISIONAL_MIN_SLOT_COUNT: int = 4
const PROVISIONAL_MAX_SLOT_COUNT: int = 6

const PROVISIONAL_PRICE_CONFIG: Dictionary = {
	ResourceLedger.RESOURCE_BASIC_MATERIAL: {
		"base_price": 15,
		"min_price": 12,
		"max_price": 20
	},
	ResourceLedger.RESOURCE_RARE_MATERIAL: {
		"base_price": 120,
		"min_price": 100,
		"max_price": 150
	}
}

const PROVISIONAL_STOCK_CONFIG: Dictionary = {
	ResourceLedger.RESOURCE_BASIC_MATERIAL: {
		"min_stock": 5,
		"max_stock": 12
	},
	ResourceLedger.RESOURCE_RARE_MATERIAL: {
		"min_stock": 1,
		"max_stock": 4
	}
}

# Parameter seed deterministik (PROVISIONAL)
const PROVISIONAL_SEED_SESSION_MULTIPLIER: int = 31
const PROVISIONAL_SEED_WAVE_MULTIPLIER: int = 101
const PROVISIONAL_SEED_REFRESH_MULTIPLIER: int = 997

var current_wave: int = 1
var session_seed: int = 12345
var refresh_count: int = 0
var last_refresh_seed: int = 0
var _slots: Array = [] # Array[Dictionary]


func _init(p_wave: int = 1, p_seed: int = 12345, p_auto_generate: bool = true) -> void:
	current_wave = maxi(1, p_wave)
	session_seed = p_seed
	refresh_count = 0
	last_refresh_seed = 0
	_slots = []
	if p_auto_generate:
		refresh_stock(current_wave, session_seed, 0)


# ==============================================================================
# STATIC AUTHORITY & VALIDATION HELPERS
# ==============================================================================

static func is_allowed_resource_type(res_type: String) -> bool:
	var norm: String = ResourceLedger.normalize_resource_type(res_type)
	return norm in ALLOWED_RESOURCE_TYPES


static func is_sellable_resource_type(res_type: String) -> bool:
	var norm: String = ResourceLedger.normalize_resource_type(res_type)
	return norm in SELLABLE_RESOURCE_TYPES


static func get_sell_price_config() -> Dictionary:
	return PROVISIONAL_SELL_PRICE_CONFIG.duplicate(true)


static func get_sell_unit_price(res_type: String) -> int:
	var norm: String = ResourceLedger.normalize_resource_type(res_type)
	return int(PROVISIONAL_SELL_PRICE_CONFIG.get(norm, 0))


static func get_price_config() -> Dictionary:
	return PROVISIONAL_PRICE_CONFIG.duplicate(true)


static func get_stock_config() -> Dictionary:
	return PROVISIONAL_STOCK_CONFIG.duplicate(true)


static func get_base_unit_price(res_type: String) -> int:
	var norm: String = ResourceLedger.normalize_resource_type(res_type)
	if not PROVISIONAL_PRICE_CONFIG.has(norm):
		return 0
	return int((PROVISIONAL_PRICE_CONFIG[norm] as Dictionary).get("base_price", 0))


static func is_valid_price(unit_price: int, res_type: String = "") -> bool:
	if unit_price <= 0:
		return false
	if not res_type.is_empty() and not is_allowed_resource_type(res_type):
		return false
	return true


static func validate_slot(slot: Dictionary) -> bool:
	if slot.is_empty():
		return false
	if not (slot.has("slot_id") and slot.has("resource_type") and slot.has("stock_quantity") and slot.has("unit_price") and slot.has("availability")):
		return false
	if not (slot["slot_id"] is String) or str(slot["slot_id"]).strip_edges().is_empty():
		return false
	if not (slot["resource_type"] is String):
		return false
	var res_type: String = ResourceLedger.normalize_resource_type(str(slot["resource_type"]))
	if not is_allowed_resource_type(res_type):
		return false
	if not (slot["stock_quantity"] is int):
		return false
	var stock_qty: int = int(slot["stock_quantity"])
	if stock_qty < 0:
		return false
	if not (slot["unit_price"] is int):
		return false
	var price_val: int = int(slot["unit_price"])
	if price_val <= 0:
		return false
	if not (slot["availability"] is bool):
		return false
	if bool(slot["availability"]) != (stock_qty > 0):
		return false
	if slot.has("max_stock"):
		if not (slot["max_stock"] is int):
			return false
		var max_s: int = int(slot["max_stock"])
		if max_s < stock_qty or max_s < 0:
			return false
	return true


static func is_valid_inventory_array(slots_arr: Array) -> bool:
	if slots_arr.is_empty():
		return false
	var seen_ids: Dictionary = {}
	for item in slots_arr:
		if not (item is Dictionary):
			return false
		var slot_dict: Dictionary = item as Dictionary
		if not validate_slot(slot_dict):
			return false
		var sid: String = str(slot_dict["slot_id"]).strip_edges()
		if seen_ids.has(sid):
			return false
		seen_ids[sid] = true
	return true


static func compute_refresh_seed(p_wave: int, p_seed: int, p_refresh_index: int = 0) -> int:
	return (p_seed * PROVISIONAL_SEED_SESSION_MULTIPLIER) + (p_wave * PROVISIONAL_SEED_WAVE_MULTIPLIER) + (p_refresh_index * PROVISIONAL_SEED_REFRESH_MULTIPLIER)


static func _deterministic_hash(seed_in: int, salt: int) -> int:
	# Pure integer mixing hash (tanpa memanggil modul global RNG)
	var h: int = (seed_in * 374761393 + salt * 668265263) ^ 0x5bf03635
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return abs(h)


static func _deterministic_range_int(seed_in: int, salt: int, min_val: int, max_val: int) -> int:
	if max_val <= min_val:
		return min_val
	var span: int = (max_val - min_val) + 1
	return min_val + (_deterministic_hash(seed_in, salt) % span)


# ==============================================================================
# DETERMINISTIC STOCK GENERATION / REFRESH
# ==============================================================================

func refresh_stock(p_wave: int, p_seed: int, p_refresh_index: int = 0) -> bool:
	if p_wave < 1 or p_refresh_index < 0:
		return false

	var gen_seed: int = compute_refresh_seed(p_wave, p_seed, p_refresh_index)
	var slot_count: int = _deterministic_range_int(gen_seed, 1, PROVISIONAL_MIN_SLOT_COUNT, PROVISIONAL_MAX_SLOT_COUNT)

	var generated: Array = []
	for i in range(slot_count):
		var slot_num: int = i + 1
		var sid: String = "slot_%d" % slot_num
		var res_type: String = ResourceLedger.RESOURCE_BASIC_MATERIAL

		# Garansi minimal 2 slot BASIC_MATERIAL dan minimal 1 slot RARE_MATERIAL
		if i < 2:
			res_type = ResourceLedger.RESOURCE_BASIC_MATERIAL
		elif i == 2:
			res_type = ResourceLedger.RESOURCE_RARE_MATERIAL
		else:
			var roll_type: int = _deterministic_hash(gen_seed, 100 + slot_num) % 3
			res_type = ResourceLedger.RESOURCE_RARE_MATERIAL if roll_type == 0 else ResourceLedger.RESOURCE_BASIC_MATERIAL

		var p_cfg: Dictionary = PROVISIONAL_PRICE_CONFIG[res_type]
		var s_cfg: Dictionary = PROVISIONAL_STOCK_CONFIG[res_type]

		var unit_price: int = _deterministic_range_int(
			gen_seed,
			200 + slot_num * 7,
			int(p_cfg["min_price"]),
			int(p_cfg["max_price"])
		)
		var stock_qty: int = _deterministic_range_int(
			gen_seed,
			300 + slot_num * 13,
			int(s_cfg["min_stock"]),
			int(s_cfg["max_stock"])
		)

		generated.append({
			"slot_id": sid,
			"resource_type": res_type,
			"stock_quantity": stock_qty,
			"max_stock": stock_qty,
			"unit_price": unit_price,
			"availability": stock_qty > 0
		})

	if not is_valid_inventory_array(generated):
		return false

	current_wave = p_wave
	session_seed = p_seed
	refresh_count = p_refresh_index
	last_refresh_seed = gen_seed
	_slots = generated
	return true


# ==============================================================================
# INVENTORY ACCESSORS & SAFE MUTATION
# ==============================================================================

func get_slots() -> Array:
	return _slots.duplicate(true)


func get_slot_count() -> int:
	return _slots.size()


func has_slot(slot_id: String) -> bool:
	return _find_slot_index(slot_id) != -1


func get_slot(slot_id: String) -> Dictionary:
	var idx: int = _find_slot_index(slot_id)
	if idx == -1:
		return {}
	return (_slots[idx] as Dictionary).duplicate(true)


func get_total_stock_for_resource(res_type: String) -> int:
	var norm: String = ResourceLedger.normalize_resource_type(res_type)
	var total: int = 0
	for s in _slots:
		if s is Dictionary and str(s.get("resource_type", "")) == norm:
			total += int(s.get("stock_quantity", 0))
	return total


func add_slot(slot_dict: Dictionary) -> bool:
	if not validate_slot(slot_dict):
		return false
	var sid: String = str(slot_dict["slot_id"]).strip_edges()
	if has_slot(sid):
		return false
	var clean_slot: Dictionary = _normalize_slot_dict(slot_dict)
	_slots.append(clean_slot)
	return true


func set_inventory(new_slots: Array) -> bool:
	if not is_valid_inventory_array(new_slots):
		return false
	var normalized: Array = []
	for item in new_slots:
		normalized.append(_normalize_slot_dict(item as Dictionary))
	_slots = normalized
	return true


func can_reduce_stock(slot_id: String, quantity: int) -> bool:
	if quantity <= 0:
		return false
	var idx: int = _find_slot_index(slot_id)
	if idx == -1:
		return false
	var slot: Dictionary = _slots[idx]
	if not validate_slot(slot):
		return false
	var current_stock: int = int(slot["stock_quantity"])
	return bool(slot["availability"]) and current_stock >= quantity


func reduce_stock(slot_id: String, quantity: int) -> bool:
	if not can_reduce_stock(slot_id, quantity):
		return false
	var idx: int = _find_slot_index(slot_id)
	var slot: Dictionary = _slots[idx]
	var new_stock: int = int(slot["stock_quantity"]) - quantity
	slot["stock_quantity"] = new_stock
	slot["availability"] = new_stock > 0
	return true


func restore_stock(slot_id: String, quantity: int) -> bool:
	# Digunakan secara eksklusif untuk rollback transaksi atomik
	if quantity <= 0:
		return false
	var idx: int = _find_slot_index(slot_id)
	if idx == -1:
		return false
	var slot: Dictionary = _slots[idx]
	var restored: int = int(slot["stock_quantity"]) + quantity
	slot["stock_quantity"] = restored
	slot["max_stock"] = maxi(int(slot.get("max_stock", restored)), restored)
	slot["availability"] = restored > 0
	return true


func validate_invariants() -> bool:
	if current_wave < 1 or refresh_count < 0:
		return false
	return is_valid_inventory_array(_slots)


func clone() -> MerchantModel:
	var script = load("res://scripts/domain/model/merchant_model.gd")
	var copy = script.new(current_wave, session_seed, false)
	copy.refresh_count = refresh_count
	copy.last_refresh_seed = last_refresh_seed
	copy._slots = _slots.duplicate(true)
	return copy


func to_dictionary() -> Dictionary:
	return {
		"current_wave": current_wave,
		"session_seed": session_seed,
		"refresh_count": refresh_count,
		"last_refresh_seed": last_refresh_seed,
		"slots": _slots.duplicate(true)
	}


static func from_dictionary(data: Dictionary) -> MerchantModel:
	var script = load("res://scripts/domain/model/merchant_model.gd")
	var p_wave: int = maxi(1, int(data.get("current_wave", 1)))
	var p_seed: int = int(data.get("session_seed", 12345))
	var p_refresh: int = maxi(0, int(data.get("refresh_count", 0)))
	var p_last_seed: int = int(data.get("last_refresh_seed", compute_refresh_seed(p_wave, p_seed, p_refresh)))

	var model = script.new(p_wave, p_seed, false)
	model.refresh_count = p_refresh
	model.last_refresh_seed = p_last_seed

	if data.has("slots") and data["slots"] is Array and is_valid_inventory_array(data["slots"] as Array):
		model.set_inventory(data["slots"] as Array)
	else:
		model.refresh_stock(p_wave, p_seed, p_refresh)
	return model


# ==============================================================================
# INTERNAL HELPERS
# ==============================================================================

func _find_slot_index(slot_id: String) -> int:
	var target: String = slot_id.strip_edges()
	if target.is_empty():
		return -1
	for i in range(_slots.size()):
		if _slots[i] is Dictionary and str((_slots[i] as Dictionary).get("slot_id", "")) == target:
			return i
	return -1


func _normalize_slot_dict(slot_dict: Dictionary) -> Dictionary:
	var stock_qty: int = int(slot_dict["stock_quantity"])
	var max_s: int = int(slot_dict.get("max_stock", stock_qty))
	return {
		"slot_id": str(slot_dict["slot_id"]).strip_edges(),
		"resource_type": ResourceLedger.normalize_resource_type(str(slot_dict["resource_type"])),
		"stock_quantity": stock_qty,
		"max_stock": maxi(max_s, stock_qty),
		"unit_price": int(slot_dict["unit_price"]),
		"availability": stock_qty > 0
	}
