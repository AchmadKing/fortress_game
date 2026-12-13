class_name FortressModel
extends RefCounted

## FortressModel
## Model integritas pertahanan berbasis Wall-only HP (Single Source of Truth, domain layer).
##
## Keputusan Desain Final:
## - WALL adalah SATU-SATUNYA objek HP pertahanan (`_wall_hp` / `_wall_max_hp`).
## - TIDAK ada Gate HP terpisah dan TIDAK ada Fortress HP terpisah sebagai sumber Game Over.
## - Kondisi Game Over: `wall_hp <= 0` (`is_wall_destroyed()`).
## - Alias legacy (`current_hp`, `max_hp`, `gate_hp`, `gate_max_hp`, `take_damage`, `repair`,
##   `is_destroyed`, `is_wall_breached`, `is_gate_breached`) seluruhnya menunjuk pada sumber
##   kebenaran `_wall_hp` / `_wall_max_hp` yang sama tanpa menyimpan HP kedua.
## - `damage_gate()` dan `repair_gate()` dipertahankan sebagai deprecated no-op (return 0)
##   agar tidak pernah menimbulkan Gate damage atau sumber HP terpisah.

# Single Authoritative Defense HP Source of Truth (Wall-only)
var _wall_max_hp: int = 1000
var _wall_hp: int = 1000

var armor: int = 40
var upgrade_tier: int = 1

# Primary Wall HP API
var wall_max_hp: int:
	get:
		return _wall_max_hp
	set(value):
		_wall_max_hp = value

var wall_hp: int:
	get:
		return _wall_hp
	set(value):
		_wall_hp = value

# Legacy Compatibility Aliases (ZERO independent storage — selalu membaca/menulis Wall HP)
var max_hp: int:
	get:
		return _wall_max_hp
	set(value):
		_wall_max_hp = value

var current_hp: int:
	get:
		return _wall_hp
	set(value):
		_wall_hp = value

# Read-only compatibility aliases for legacy Gate readers (setter no-op agar Gate tidak pernah
# dapat membuat HP independen atau merusak Wall HP secara tidak sengaja)
var gate_max_hp: int:
	get:
		return _wall_max_hp
	set(_value):
		pass

var gate_hp: int:
	get:
		return _wall_hp
	set(_value):
		pass


func _init(p_max_hp: int = 1000, p_armor: int = 40, _p_legacy_wall_max_hp: int = -1, _p_legacy_gate_max_hp: int = -1) -> void:
	_wall_max_hp = maxi(100, p_max_hp)
	_wall_hp = _wall_max_hp
	armor = maxi(0, p_armor)
	upgrade_tier = 1


## Satu-satunya kondisi kehancuran pertahanan / Game Over: Wall HP <= 0.
func is_wall_destroyed() -> bool:
	return _wall_hp <= 0


## Alias kompatibilitas untuk is_wall_destroyed() (selalu memeriksa wall_hp <= 0).
func is_destroyed() -> bool:
	return is_wall_destroyed()


## Alias kompatibilitas untuk is_wall_destroyed() (selalu memeriksa wall_hp <= 0).
func is_wall_breached() -> bool:
	return is_wall_destroyed()


## Alias kompatibilitas legacy — tidak ada Gate HP terpisah.
func is_gate_breached() -> bool:
	return is_wall_destroyed()


## Menerapkan damage serangan musuh ke Wall HP dengan mitigasi armor pertahanan.
## Invarian wajib: actual_damage = min(calculated_damage_after_armor, wall_hp_before).
func take_wall_damage(raw_damage: int) -> int:
	if is_wall_destroyed() or raw_damage <= 0:
		return 0
	# Penyerapan armor pertahanan: armor / (armor + 150)
	var reduction_pct: float = float(armor) / float(armor + 150)
	var absorbed: float = float(raw_damage) * (1.0 - reduction_pct)
	var calculated_damage: int = maxi(1, int(floor(absorbed)))
	var actual_damage: int = mini(calculated_damage, _wall_hp)
	_wall_hp = clampi(_wall_hp - actual_damage, 0, _wall_max_hp)
	return actual_damage


## Alias kompatibilitas untuk take_wall_damage().
func take_damage(raw_damage: int) -> int:
	return take_wall_damage(raw_damage)


## Menerapkan damage langsung (unarmored) ke Wall HP (clamped ke [0, wall_max_hp]).
func damage_wall(amount: int) -> int:
	if is_wall_destroyed() or amount <= 0:
		return 0
	var actual: int = mini(_wall_hp, amount)
	_wall_hp = clampi(_wall_hp - actual, 0, _wall_max_hp)
	return actual


## Memulihkan Wall HP hingga batas maksimum wall_max_hp.
func repair_wall(amount: int) -> int:
	if is_wall_destroyed() or amount <= 0:
		return 0
	var needed: int = _wall_max_hp - _wall_hp
	var actual: int = mini(needed, amount)
	_wall_hp = clampi(_wall_hp + actual, 0, _wall_max_hp)
	return actual


## Alias kompatibilitas untuk repair_wall().
func repair(repaired_hp: int) -> int:
	return repair_wall(repaired_hp)


## Deprecated compatibility no-op: tidak ada Gate HP terpisah dan tidak boleh ada Gate damage.
func damage_gate(_amount: int) -> int:
	return 0


## Deprecated compatibility no-op: tidak ada jalur repair Gate terpisah.
func repair_gate(_amount: int) -> int:
	return 0


func upgrade_wall(hp_bonus: int = 150) -> void:
	if hp_bonus <= 0:
		return
	_wall_max_hp += hp_bonus
	_wall_hp = clampi(_wall_hp + hp_bonus, 0, _wall_max_hp)


func upgrade_fortress(hp_bonus: int = 350, armor_bonus: int = 15) -> void:
	if hp_bonus > 0:
		_wall_max_hp += hp_bonus
		_wall_hp = clampi(_wall_hp + hp_bonus, 0, _wall_max_hp)
	armor += maxi(0, armor_bonus)
	upgrade_tier += 1


## Upgrade fasilitas Gate memperkuat kapasitas Wall HP tunggal tanpa membuat HP pool kedua.
func upgrade_gate(hp_bonus: int = 100) -> void:
	upgrade_wall(hp_bonus)


func validate_invariants() -> bool:
	if _wall_max_hp <= 0 or _wall_hp < 0 or _wall_hp > _wall_max_hp:
		return false
	if armor < 0 or upgrade_tier < 1:
		return false
	return true


func clone() -> FortressModel:
	var f := FortressModel.new(_wall_max_hp, armor)
	f._wall_hp = _wall_hp
	f.upgrade_tier = upgrade_tier
	return f
