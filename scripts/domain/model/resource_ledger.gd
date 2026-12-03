class_name ResourceLedger
extends RefCounted

## ResourceLedger
## Model domain murni perbendaharaan dan otoritas sumber daya benteng (Phase 7A).
## Berfungsi sebagai Single Source of Truth untuk seluruh saldo kas dan material benteng.
## Menjamin transaksi atomik zero-sum, non-negatif, validasi kecukupan saldo,
## serta pencegahan mutasi parsial pada kegagalan transaksi.

const MonsterTaxonomyScript = preload("res://scripts/domain/content/monster_taxonomy.gd")

# Konstanta Sumber Daya Kanonikal Phase 7
const RESOURCE_GOLD: String = "GOLD"
const RESOURCE_MONSTER_CORE: String = "MONSTER_CORE"
const RESOURCE_MONSTER_MATERIAL: String = "MONSTER_MATERIAL"
const RESOURCE_BASIC_MATERIAL: String = "BASIC_MATERIAL"
const RESOURCE_RARE_MATERIAL: String = "RARE_MATERIAL"

# Phase 8E: Klasifikasi Monster Core Persisten (MONSTER_CORE == BASIC + ELITE + BOSS)
const CORE_BASIC: String = "BASIC_MONSTER_CORE"
const CORE_ELITE: String = "ELITE_MONSTER_CORE"
const CORE_BOSS: String = "BOSS_MONSTER_CORE"
const VALID_CORE_CLASSES: Array[String] = [
	CORE_BASIC,
	CORE_ELITE,
	CORE_BOSS
]

# Alias Kanonikal
const ALIAS_TREASURY_GOLD: String = "TREASURY_GOLD"
const ALIAS_MONSTER_CORES: String = "MONSTER_CORES"
const ALIAS_MONSTER_MATERIALS: String = "MONSTER_MATERIALS"
const ALIAS_BASIC_MATERIALS: String = "BASIC_MATERIALS"
const ALIAS_RARE_MATERIALS: String = "RARE_MATERIALS"

const CANONICAL_RESOURCES: Array[String] = [
	RESOURCE_GOLD,
	RESOURCE_MONSTER_CORE,
	RESOURCE_MONSTER_MATERIAL,
	RESOURCE_BASIC_MATERIAL,
	RESOURCE_RARE_MATERIAL
]

var _resources: Dictionary = {}
var _classified_monster_cores: Dictionary = {}
var _monster_materials_by_id: Dictionary = {}


func _init(initial_gold: int = 150, initial_resources: Dictionary = {}) -> void:
	# Inisialisasi seluruh 5 sumber daya kanonikal ke default
	_resources[RESOURCE_GOLD] = maxi(0, initial_gold)
	_resources[RESOURCE_MONSTER_CORE] = 0
	_resources[RESOURCE_MONSTER_MATERIAL] = 0
	_resources[RESOURCE_BASIC_MATERIAL] = 0
	_resources[RESOURCE_RARE_MATERIAL] = 0

	_classified_monster_cores = {
		CORE_BASIC: 0,
		CORE_ELITE: 0,
		CORE_BOSS: 0
	}
	_monster_materials_by_id = {}
	
	# Muat sumber daya tambahan jika disediakan
	for k in initial_resources:
		var norm_k: String = normalize_resource_type(str(k))
		if is_canonical_resource(norm_k):
			_resources[norm_k] = maxi(0, int(initial_resources[k]))
	_classified_monster_cores[CORE_BASIC] = int(_resources[RESOURCE_MONSTER_CORE])


static func normalize_resource_type(res_type: String) -> String:
	var clean: String = res_type.strip_edges().to_upper()
	match clean:
		ALIAS_TREASURY_GOLD:
			return RESOURCE_GOLD
		ALIAS_MONSTER_CORES:
			return RESOURCE_MONSTER_CORE
		ALIAS_MONSTER_MATERIALS:
			return RESOURCE_MONSTER_MATERIAL
		ALIAS_BASIC_MATERIALS:
			return RESOURCE_BASIC_MATERIAL
		ALIAS_RARE_MATERIALS:
			return RESOURCE_RARE_MATERIAL
		_:
			return clean


static func is_canonical_resource(res_type: String) -> bool:
	var norm: String = normalize_resource_type(res_type)
	return norm in CANONICAL_RESOURCES


func get_resource(resource_id: String) -> int:
	var norm: String = normalize_resource_type(resource_id)
	if not is_canonical_resource(norm):
		push_warning("ResourceLedger: resource tidak dikenal '%s'" % resource_id)
		return 0
	return int(_resources.get(norm, 0))


func set_resource(resource_id: String, amount: int) -> bool:
	var norm: String = normalize_resource_type(resource_id)
	if not is_canonical_resource(norm):
		push_warning("ResourceLedger: gagal set_resource, tipe '%s' tidak sah" % resource_id)
		return false
	if amount < 0:
		push_warning("ResourceLedger: saldo tidak boleh bernilai negatif (%d)" % amount)
		return false
	_resources[norm] = amount
	if norm == RESOURCE_MONSTER_CORE:
		_classified_monster_cores[CORE_BASIC] = amount
		_classified_monster_cores[CORE_ELITE] = 0
		_classified_monster_cores[CORE_BOSS] = 0
	return true


func can_afford(resource_id: String, amount: int) -> bool:
	if amount < 0:
		return false
	var norm: String = normalize_resource_type(resource_id)
	if not is_canonical_resource(norm):
		return false
	return get_resource(norm) >= amount


func can_afford_resources(cost_dict: Dictionary) -> bool:
	if cost_dict.is_empty():
		return true
	for k in cost_dict:
		var cost: int = int(cost_dict[k])
		if cost < 0:
			return false
		if not can_afford(str(k), cost):
			return false
	return true


func _deduct_classified_cores_aggregate(amount: int) -> void:
	var remaining: int = maxi(0, amount)
	for cls in VALID_CORE_CLASSES:
		if remaining <= 0:
			break
		var cur: int = int(_classified_monster_cores.get(cls, 0))
		var take: int = mini(cur, remaining)
		_classified_monster_cores[cls] = cur - take
		remaining -= take


func spend_resource(resource_id: String, amount: int) -> bool:
	if amount < 0:
		push_warning("ResourceLedger: spend_resource jumlah tidak boleh negatif (%d)" % amount)
		return false
	if not can_afford(resource_id, amount):
		return false
	var norm: String = normalize_resource_type(resource_id)
	_resources[norm] = int(_resources.get(norm, 0)) - amount
	if norm == RESOURCE_MONSTER_CORE:
		_deduct_classified_cores_aggregate(amount)
	return true


func spend_resources(cost_dict: Dictionary) -> bool:
	if cost_dict.is_empty():
		return true
	# 1. Validasi atomik: pastikan seluruh sumber daya mencukupi sebelum memutasi
	if not can_afford_resources(cost_dict):
		return false
	# 2. Mutasi atomik: kurangi seluruh sumber daya
	for k in cost_dict:
		var cost: int = int(cost_dict[k])
		var norm: String = normalize_resource_type(str(k))
		_resources[norm] = int(_resources.get(norm, 0)) - cost
		if norm == RESOURCE_MONSTER_CORE:
			_deduct_classified_cores_aggregate(cost)
	return true


func add_resource(resource_id: String, amount: int) -> bool:
	if amount < 0:
		push_warning("ResourceLedger: add_resource jumlah tidak boleh negatif (%d)" % amount)
		return false
	var norm: String = normalize_resource_type(resource_id)
	if not is_canonical_resource(norm):
		push_warning("ResourceLedger: gagal add_resource, tipe '%s' tidak sah" % resource_id)
		return false
	_resources[norm] = int(_resources.get(norm, 0)) + amount
	if norm == RESOURCE_MONSTER_CORE:
		_classified_monster_cores[CORE_BASIC] = int(_classified_monster_cores.get(CORE_BASIC, 0)) + amount
	return true


func add_resources(credit_dict: Dictionary) -> bool:
	if credit_dict.is_empty():
		return true
	# 1. Validasi atomik: pastikan semua tipe valid dan jumlah >= 0
	for k in credit_dict:
		var amt: int = int(credit_dict[k])
		if amt < 0 or not is_canonical_resource(str(k)):
			push_warning("ResourceLedger: add_resources kredit tidak valid untuk '%s' (%d)" % [str(k), amt])
			return false
	# 2. Mutasi atomik
	for k in credit_dict:
		var amt: int = int(credit_dict[k])
		var norm: String = normalize_resource_type(str(k))
		_resources[norm] = int(_resources.get(norm, 0)) + amt
		if norm == RESOURCE_MONSTER_CORE:
			_classified_monster_cores[CORE_BASIC] = int(_classified_monster_cores.get(CORE_BASIC, 0)) + amt
	return true


# ==============================================================================
# PHASE 8E: CLASSIFIED MONSTER CORES & PER-ID MONSTER MATERIALS PERSISTENCE
# ==============================================================================

func get_classified_monster_core(core_type: String) -> int:
	var c: String = core_type.strip_edges().to_upper()
	if not (c in VALID_CORE_CLASSES):
		return 0
	return int(_classified_monster_cores.get(c, 0))


func get_all_classified_monster_cores() -> Dictionary:
	return _classified_monster_cores.duplicate(true)


func get_monster_material_by_id(material_id: String) -> int:
	var m: String = material_id.strip_edges().to_lower()
	if m.is_empty():
		return 0
	return int(_monster_materials_by_id.get(m, 0))


func get_all_monster_materials_by_id() -> Dictionary:
	return _monster_materials_by_id.duplicate(true)


func add_classified_monster_cores(cores_dict: Dictionary) -> bool:
	if cores_dict.is_empty():
		return true
	var total_add: int = 0
	for k in cores_dict:
		var cls: String = str(k).strip_edges().to_upper()
		var amt: int = int(cores_dict[k])
		if not (cls in VALID_CORE_CLASSES) or amt < 0:
			return false
		total_add += amt
	for k in cores_dict:
		var cls: String = str(k).strip_edges().to_upper()
		var amt: int = int(cores_dict[k])
		_classified_monster_cores[cls] = int(_classified_monster_cores.get(cls, 0)) + amt
	_resources[RESOURCE_MONSTER_CORE] = int(_resources.get(RESOURCE_MONSTER_CORE, 0)) + total_add
	return true


func add_monster_materials_by_id(materials_dict: Dictionary, update_aggregate: bool = true) -> bool:
	if materials_dict.is_empty():
		return true
	var total_add: int = 0
	for k in materials_dict:
		var mat_id: String = str(k).strip_edges().to_lower()
		var amt: int = int(materials_dict[k])
		if mat_id.is_empty() or MonsterTaxonomyScript.is_reserved_core_identifier(mat_id) or amt < 0:
			return false
		total_add += amt
	for k in materials_dict:
		var mat_id: String = str(k).strip_edges().to_lower()
		var amt: int = int(materials_dict[k])
		if amt > 0:
			_monster_materials_by_id[mat_id] = int(_monster_materials_by_id.get(mat_id, 0)) + amt
	if update_aggregate:
		_resources[RESOURCE_MONSTER_MATERIAL] = int(_resources.get(RESOURCE_MONSTER_MATERIAL, 0)) + total_add
	return true


## Transaksi penyelesaian loot pertempuran atomik:
## Memvalidasi seluruh Gold, Classified Monster Cores, dan Per-ID Materials sebelum mutasi apa pun.
func settle_classified_battle_loot(
	gold: int,
	cores_by_class: Dictionary,
	materials_by_id: Dictionary,
	aggregate_core_fallback: int = 0,
	aggregate_material_override: int = -1
) -> bool:
	if gold < 0 or aggregate_core_fallback < 0:
		return false
	if aggregate_material_override < -1:
		return false

	var classified_core_sum: int = 0
	var has_classified_cores: bool = not cores_by_class.is_empty()
	for k in cores_by_class:
		var cls: String = str(k).strip_edges().to_upper()
		var amt: int = int(cores_by_class[k])
		if not (cls in VALID_CORE_CLASSES) or amt < 0:
			return false
		classified_core_sum += amt

	var materials_sum: int = 0
	for k in materials_by_id:
		var mat_id: String = str(k).strip_edges().to_lower()
		var amt: int = int(materials_by_id[k])
		if mat_id.is_empty() or MonsterTaxonomyScript.is_reserved_core_identifier(mat_id) or amt < 0:
			return false
		materials_sum += amt

	# Mutasi atomik setelah seluruh validasi lulus
	_resources[RESOURCE_GOLD] = int(_resources.get(RESOURCE_GOLD, 0)) + gold
	if has_classified_cores:
		for k in cores_by_class:
			var cls: String = str(k).strip_edges().to_upper()
			var amt: int = int(cores_by_class[k])
			_classified_monster_cores[cls] = int(_classified_monster_cores.get(cls, 0)) + amt
		_resources[RESOURCE_MONSTER_CORE] = int(_resources.get(RESOURCE_MONSTER_CORE, 0)) + classified_core_sum
	elif aggregate_core_fallback > 0:
		_classified_monster_cores[CORE_BASIC] = int(_classified_monster_cores.get(CORE_BASIC, 0)) + aggregate_core_fallback
		_resources[RESOURCE_MONSTER_CORE] = int(_resources.get(RESOURCE_MONSTER_CORE, 0)) + aggregate_core_fallback

	for k in materials_by_id:
		var mat_id: String = str(k).strip_edges().to_lower()
		var amt: int = int(materials_by_id[k])
		if amt > 0:
			_monster_materials_by_id[mat_id] = int(_monster_materials_by_id.get(mat_id, 0)) + amt

	var mat_agg_add: int = aggregate_material_override if aggregate_material_override >= 0 else materials_sum
	_resources[RESOURCE_MONSTER_MATERIAL] = int(_resources.get(RESOURCE_MONSTER_MATERIAL, 0)) + mat_agg_add
	return true


func get_all_resources() -> Dictionary:
	return _resources.duplicate(true)


# Convenience Getters
func get_gold() -> int:
	return get_resource(RESOURCE_GOLD)


func get_monster_cores() -> int:
	return get_resource(RESOURCE_MONSTER_CORE)


func get_monster_materials() -> int:
	return get_resource(RESOURCE_MONSTER_MATERIAL)


func get_basic_materials() -> int:
	return get_resource(RESOURCE_BASIC_MATERIAL)


func get_rare_materials() -> int:
	return get_resource(RESOURCE_RARE_MATERIAL)


func validate_invariants() -> bool:
	for res in CANONICAL_RESOURCES:
		if not _resources.has(res):
			return false
		if int(_resources[res]) < 0:
			return false
	var classified_sum: int = 0
	for cls in VALID_CORE_CLASSES:
		var c_val: int = int(_classified_monster_cores.get(cls, 0))
		if c_val < 0:
			return false
		classified_sum += c_val
	if classified_sum != int(_resources.get(RESOURCE_MONSTER_CORE, 0)):
		return false
	for mat_id in _monster_materials_by_id:
		if MonsterTaxonomyScript.is_reserved_core_identifier(str(mat_id)):
			return false
		if int(_monster_materials_by_id[mat_id]) < 0:
			return false
	return true


func clone() -> ResourceLedger:
	var script = load("res://scripts/domain/model/resource_ledger.gd")
	var copy = script.new(_resources[RESOURCE_GOLD])
	for k in _resources:
		copy._resources[k] = _resources[k]
	copy._classified_monster_cores = _classified_monster_cores.duplicate(true)
	copy._monster_materials_by_id = _monster_materials_by_id.duplicate(true)
	return copy


func to_dictionary() -> Dictionary:
	var d: Dictionary = _resources.duplicate(true)
	d["classified_monster_cores"] = _classified_monster_cores.duplicate(true)
	d["monster_materials_by_id"] = _monster_materials_by_id.duplicate(true)
	return d


static func from_dictionary(dict: Dictionary) -> ResourceLedger:
	var script = load("res://scripts/domain/model/resource_ledger.gd")
	var init_gold: int = int(dict.get(RESOURCE_GOLD, 150))
	var ledger = script.new(init_gold)
	for k in dict:
		var norm: String = normalize_resource_type(str(k))
		if is_canonical_resource(norm):
			ledger.set_resource(norm, maxi(0, int(dict[k])))
	if dict.has("classified_monster_cores") and dict["classified_monster_cores"] is Dictionary:
		var cc: Dictionary = dict["classified_monster_cores"] as Dictionary
		var cc_sum: int = 0
		for cls in VALID_CORE_CLASSES:
			var v: int = maxi(0, int(cc.get(cls, 0)))
			ledger._classified_monster_cores[cls] = v
			cc_sum += v
		if cc_sum == int(ledger._resources.get(RESOURCE_MONSTER_CORE, 0)):
			pass
		else:
			ledger._resources[RESOURCE_MONSTER_CORE] = cc_sum
	if dict.has("monster_materials_by_id") and dict["monster_materials_by_id"] is Dictionary:
		var mm: Dictionary = dict["monster_materials_by_id"] as Dictionary
		for mk in mm:
			var mid: String = str(mk).strip_edges().to_lower()
			var mv: int = maxi(0, int(mm[mk]))
			if not mid.is_empty() and not MonsterTaxonomyScript.is_reserved_core_identifier(mid) and mv > 0:
				ledger._monster_materials_by_id[mid] = mv
	return ledger
