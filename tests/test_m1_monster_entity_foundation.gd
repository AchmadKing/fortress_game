extends SceneTree

## Test Suite: Individual Monster Architecture — M1: MonsterEntity Foundation
## Memverifikasi fondasi entitas monster individual murni:
## 1. Unique ID unik per instance (termasuk 100 entitas identik).
## 2. Pemisahan data statis monster catalog vs runtime state per instance.
## 3. HP independen & isolasi damage antar-monster.
## 4. Perilaku damage dasar (HP 30 - 10 = 20, HP 0 -> mati, tidak pernah negatif).
## 5. Konsistensi status mati (dead monster tidak menerima damage lanjutan).
## 6. Kepatuhan data HP & stats terhadap Phase8BMonsterCatalog (Basic, Elite, Boss).
## 7. Isolasi runtime state penuh (lane, posisi, movement, target, combat, alive/dead).
## 8. Isolasi pure-domain (bukan Node, tanpa quantity / current_hp_pool).

const MonsterEntityScript = preload("res://scripts/domain/model/monster_entity.gd")
const Phase8BMonsterCatalogScript = preload("res://scripts/domain/content/phase8b_monster_catalog.gd")
const ContentRegistryScript = preload("res://scripts/domain/content/content_registry.gd")
const MonsterTaxonomyScript = preload("res://scripts/domain/content/monster_taxonomy.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("================================================================")
	print("RUNNING INDIVIDUAL MONSTER ARCHITECTURE — M1 FOUNDATION TESTS")
	print("================================================================")

	_run_test("test_01_two_monsters_have_distinct_unique_ids", _test_01_two_monsters_have_distinct_unique_ids)
	_run_test("test_02_each_monster_has_independent_hp", _test_02_each_monster_has_independent_hp)
	_run_test("test_03_damage_to_monster_a_does_not_reduce_monster_b_hp", _test_03_damage_to_monster_a_does_not_reduce_monster_b_hp)
	_run_test("test_04_hp_30_taking_10_damage_leaves_20_hp", _test_04_hp_30_taking_10_damage_leaves_20_hp)
	_run_test("test_05_hp_reaching_zero_marks_monster_dead", _test_05_hp_reaching_zero_marks_monster_dead)
	_run_test("test_06_dead_monster_ignores_further_damage_and_preserves_state", _test_06_dead_monster_ignores_further_damage_and_preserves_state)
	_run_test("test_07_damage_never_makes_hp_negative", _test_07_damage_never_makes_hp_negative)
	_run_test("test_08_new_monsters_match_phase8b_catalog_stats", _test_08_new_monsters_match_phase8b_catalog_stats)
	_run_test("test_09_same_type_instances_have_isolated_runtime_state", _test_09_same_type_instances_have_isolated_runtime_state)
	_run_test("test_10_death_of_one_monster_does_not_affect_other_monsters", _test_10_death_of_one_monster_does_not_affect_other_monsters)
	_run_test("test_11_explicit_mark_dead_is_idempotent_and_clears_target", _test_11_explicit_mark_dead_is_idempotent_and_clears_target)
	_run_test("test_12_boss_and_elite_trait_metadata_preserved_read_only", _test_12_boss_and_elite_trait_metadata_preserved_read_only)
	_run_test("test_13_clone_and_dictionary_roundtrip_preserve_isolation", _test_13_clone_and_dictionary_roundtrip_preserve_isolation)
	_run_test("test_14_pure_domain_isolation_and_no_aggregate_pool_fields", _test_14_pure_domain_isolation_and_no_aggregate_pool_fields)

	print("================================================================")
	print("M1 FOUNDATION TESTS SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [_passed, _failed, _passed + _failed])
	print("================================================================")
	quit(0 if _failed == 0 else 1)


func _run_test(test_name: String, test_fn: Callable) -> void:
	var ok: bool = bool(test_fn.call())
	if ok:
		_passed += 1
		print("[PASS] %s" % test_name)
	else:
		_failed += 1
		printerr("[FAIL] %s" % test_name)


func _test_01_two_monsters_have_distinct_unique_ids() -> bool:
	MonsterEntityScript.reset_id_sequence_for_testing()
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()

	var m_a: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN)
	var m_b: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN)
	if m_a == null or m_b == null:
		return false
	if m_a.entity_id.is_empty() or m_b.entity_id.is_empty():
		return false
	if m_a.entity_id == m_b.entity_id:
		return false

	# Verifikasi 100 Goblin individual semuanya memiliki Unique ID berbeda
	var seen_ids: Dictionary = {m_a.entity_id: true, m_b.entity_id: true}
	for i in range(98):
		var g: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN)
		if g == null or g.entity_id.is_empty() or seen_ids.has(g.entity_id):
			return false
		seen_ids[g.entity_id] = true

	return seen_ids.size() == 100


func _test_02_each_monster_has_independent_hp() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var orc_1: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_ORC)
	var orc_2: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_ORC)
	var orc_3: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_ORC)

	if orc_1.get_remaining_hp() != 90 or orc_2.get_remaining_hp() != 90 or orc_3.get_remaining_hp() != 90:
		return false

	orc_1.apply_damage(20)
	orc_2.apply_damage(55)

	if orc_1.get_remaining_hp() != 70:
		return false
	if orc_2.get_remaining_hp() != 35:
		return false
	if orc_3.get_remaining_hp() != 90:
		return false
	return orc_1.validate_invariants() and orc_2.validate_invariants() and orc_3.validate_invariants()


func _test_03_damage_to_monster_a_does_not_reduce_monster_b_hp() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var goblin_a: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN)
	var goblin_b: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN)

	var initial_b_hp: int = goblin_b.get_remaining_hp()
	var dealt: int = goblin_a.apply_damage(15)

	if dealt != 15:
		return false
	if goblin_a.get_remaining_hp() != (goblin_a.get_max_hp() - 15):
		return false
	if goblin_b.get_remaining_hp() != initial_b_hp:
		return false
	if not goblin_b.is_entity_alive():
		return false
	return true


func _test_04_hp_30_taking_10_damage_leaves_20_hp() -> bool:
	var m := MonsterEntityScript.new("enemy.test_unit", 30, 5, 1, 0, 1.0, 1, MonsterEntityScript.LANE_LEFT)
	if m.get_max_hp() != 30 or m.get_remaining_hp() != 30:
		return false
	var dealt: int = m.apply_damage(10)
	if dealt != 10:
		return false
	if m.get_remaining_hp() != 20:
		return false
	if not m.is_entity_alive() or m.is_dead():
		return false
	return m.validate_invariants()


func _test_05_hp_reaching_zero_marks_monster_dead() -> bool:
	var m := MonsterEntityScript.new("enemy.test_unit", 30, 5, 0, 0, 1.0, 1, MonsterEntityScript.LANE_CENTER)
	var dealt: int = m.apply_damage(30, 12)
	if dealt != 30:
		return false
	if m.get_remaining_hp() != 0:
		return false
	if m.is_entity_alive() or not m.is_dead() or m.is_alive:
		return false
	if m.combat_state != MonsterEntityScript.COMBAT_DEAD:
		return false
	if m.movement_state != MonsterEntityScript.MOVE_STOPPED:
		return false
	if m.death_tick != 12:
		return false
	return m.validate_invariants()


func _test_06_dead_monster_ignores_further_damage_and_preserves_state() -> bool:
	var m := MonsterEntityScript.new("enemy.test_unit", 30, 5, 0, 0, 1.0, 1, MonsterEntityScript.LANE_RIGHT)
	m.apply_damage(30, 7)
	if not m.is_dead() or m.death_tick != 7:
		return false

	# Damage tambahan setelah mati tidak boleh mengubah HP, status, atau death_tick
	var second_hit: int = m.apply_damage(50, 19)
	if second_hit != 0:
		return false
	if m.get_remaining_hp() != 0:
		return false
	if not m.is_dead() or m.is_alive:
		return false
	if m.combat_state != MonsterEntityScript.COMBAT_DEAD:
		return false
	if m.death_tick != 7:
		return false

	# Operasi set_target / set_combat_state / set_movement_state juga ditolak saat mati
	if m.set_target(MonsterEntityScript.TARGET_WALL, "WALL"):
		return false
	if m.set_combat_state(MonsterEntityScript.COMBAT_ENGAGED):
		return false
	if m.set_movement_state(MonsterEntityScript.MOVE_ADVANCING):
		return false
	return m.validate_invariants()


func _test_07_damage_never_makes_hp_negative() -> bool:
	var m := MonsterEntityScript.new("enemy.test_unit", 30, 5, 0, 0, 1.0, 1, MonsterEntityScript.LANE_CENTER)

	# Damage <= 0 tidak boleh mengubah HP
	if m.apply_damage(0) != 0 or m.get_remaining_hp() != 30:
		return false
	if m.apply_damage(-25) != 0 or m.get_remaining_hp() != 30:
		return false

	# Overkill damage 100 terhadap HP 30 -> actual_damage = 30, HP = 0 (tidak negatif)
	var actual: int = m.apply_damage(100, 4)
	if actual != 30:
		return false
	if m.get_remaining_hp() != 0 or m.current_hp < 0:
		return false
	if not m.is_dead():
		return false
	return m.validate_invariants()


func _test_08_new_monsters_match_phase8b_catalog_stats() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()

	# Verifikasi seluruh 5 Basic + 5 Elite terhadap katalog Phase 8B
	var expected_enemies: Array[String] = [
		Phase8BMonsterCatalogScript.ID_GOBLIN,
		Phase8BMonsterCatalogScript.ID_SKELETON,
		Phase8BMonsterCatalogScript.ID_ORC,
		Phase8BMonsterCatalogScript.ID_GOLEM,
		Phase8BMonsterCatalogScript.ID_BAT,
		Phase8BMonsterCatalogScript.ID_GOBLIN_WARLORD,
		Phase8BMonsterCatalogScript.ID_SKELETON_KNIGHT,
		Phase8BMonsterCatalogScript.ID_ORC_BERSERKER,
		Phase8BMonsterCatalogScript.ID_CRYSTAL_GOLEM,
		Phase8BMonsterCatalogScript.ID_BLOODWING_BAT
	]

	for cid in expected_enemies:
		var catalog_data = reg.get_enemy(cid)
		var ent: MonsterEntityScript = MonsterEntityScript.from_registry(reg, cid)
		if catalog_data == null or ent == null:
			return false
		if ent.monster_id != catalog_data.id:
			return false
		if ent.max_hp != int(catalog_data.base_stats.get("hp", 0)):
			return false
		if ent.current_hp != ent.max_hp:
			return false
		if ent.atk != int(catalog_data.base_stats.get("atk", 0)):
			return false
		if ent.def != int(catalog_data.base_stats.get("def", 0)):
			return false
		if ent.mdef != int(catalog_data.base_stats.get("mdef", 0)):
			return false
		if not is_equal_approx(ent.attack_speed, float(catalog_data.base_stats.get("aspd", 1.0))):
			return false
		if ent.attack_range != int(catalog_data.base_stats.get("range", 1)):
			return false
		if ent.family_id != catalog_data.family_id:
			return false
		if ent.monster_class != catalog_data.monster_class:
			return false
		if ent.is_boss:
			return false
		if not ent.validate_invariants():
			return false

	# Verifikasi Boss Dullahan terhadap katalog Phase 8B
	var boss_data = reg.get_boss(Phase8BMonsterCatalogScript.ID_BOSS_DULLAHAN)
	var dullahan: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_BOSS_DULLAHAN)
	if boss_data == null or dullahan == null:
		return false
	if not dullahan.is_boss or dullahan.monster_class != MonsterTaxonomyScript.CLASS_BOSS:
		return false
	if dullahan.max_hp != int(boss_data.base_stats.get("hp", 0)) or dullahan.current_hp != dullahan.max_hp:
		return false
	if dullahan.atk != int(boss_data.base_stats.get("atk", 0)):
		return false
	if dullahan.def != int(boss_data.base_stats.get("def", 0)):
		return false
	if dullahan.mdef != int(boss_data.base_stats.get("mdef", 0)):
		return false
	if not dullahan.outside_threat_budget:
		return false
	return dullahan.validate_invariants()


func _test_09_same_type_instances_have_isolated_runtime_state() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var g1: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN, MonsterEntityScript.LANE_LEFT, 2, "", 0)
	var g2: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN, MonsterEntityScript.LANE_RIGHT, 1, "", 3)

	# Ubah seluruh runtime state g1
	g1.tactical_zone = 1
	g1.position_in_lane = 2.75
	g1.lateral_offset = -18.5
	g1.set_movement_state(MonsterEntityScript.MOVE_HOLDING)
	g1.set_target(MonsterEntityScript.TARGET_HERO, "hero.aldric")
	g1.set_combat_state(MonsterEntityScript.COMBAT_ENGAGED)
	g1.attack_cooldown = 0.65
	g1.apply_damage(12)

	# Pastikan g2 tidak terpengaruh sama sekali
	if g2.lane != MonsterEntityScript.LANE_RIGHT:
		return false
	if g2.tactical_zone != 0 or g2.approach_distance != 1 or g2.arrival_delay_ticks != 3:
		return false
	if not is_equal_approx(g2.position_in_lane, 0.0) or not is_equal_approx(g2.lateral_offset, 0.0):
		return false
	if g2.movement_state != MonsterEntityScript.MOVE_QUEUED:
		return false
	if g2.target_kind != MonsterEntityScript.TARGET_NONE or not g2.target_id.is_empty():
		return false
	if g2.combat_state != MonsterEntityScript.COMBAT_IDLE:
		return false
	if not is_equal_approx(g2.attack_cooldown, 0.0):
		return false
	if g2.get_remaining_hp() != g2.get_max_hp():
		return false

	# Pastikan mutasi metadata/array pada g1 tidak memutasi data statis katalog
	g1.traits.append("MUTATED_LOCAL_ONLY")
	var catalog_goblin = reg.get_enemy(Phase8BMonsterCatalogScript.ID_GOBLIN)
	if not catalog_goblin.traits.is_empty():
		return false
	return g1.validate_invariants() and g2.validate_invariants()


func _test_10_death_of_one_monster_does_not_affect_other_monsters() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var squad: Array = []
	for i in range(5):
		squad.append(MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_SKELETON, MonsterEntityScript.LANE_CENTER))

	var victim: MonsterEntityScript = squad[2] as MonsterEntityScript
	victim.apply_damage(999, 10)
	if not victim.is_dead():
		return false

	for i in range(5):
		if i == 2:
			continue
		var survivor: MonsterEntityScript = squad[i] as MonsterEntityScript
		if not survivor.is_entity_alive() or survivor.is_dead():
			return false
		if survivor.get_remaining_hp() != 40:
			return false
		if survivor.combat_state == MonsterEntityScript.COMBAT_DEAD:
			return false
	return true


func _test_11_explicit_mark_dead_is_idempotent_and_clears_target() -> bool:
	var m := MonsterEntityScript.new("enemy.test_unit", 50, 10, 2, 1, 1.0, 1, MonsterEntityScript.LANE_LEFT)
	m.set_target(MonsterEntityScript.TARGET_SOLDIER, "comp_001")
	m.set_combat_state(MonsterEntityScript.COMBAT_ENGAGED)

	m.mark_dead(15)
	if not m.is_dead() or m.get_remaining_hp() != 0:
		return false
	if m.target_kind != MonsterEntityScript.TARGET_NONE or not m.target_id.is_empty():
		return false
	if m.combat_state != MonsterEntityScript.COMBAT_DEAD or m.movement_state != MonsterEntityScript.MOVE_STOPPED:
		return false
	if m.death_tick != 15:
		return false

	# Panggilan kedua dengan tick berbeda tidak boleh merusak death_tick awal
	m.mark_dead(99)
	if m.death_tick != 15 or m.get_remaining_hp() != 0:
		return false
	return m.validate_invariants()


func _test_12_boss_and_elite_trait_metadata_preserved_read_only() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()

	var sk_knight: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_SKELETON_KNIGHT)
	var warlord: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN_WARLORD)
	var dullahan: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_BOSS_DULLAHAN)

	if sk_knight == null or warlord == null or dullahan == null:
		return false
	# Metadata trait dari katalog tersimpan untuk kompatibilitas migrasi M3
	if sk_knight.traits.is_empty() or sk_knight.trait_definitions.is_empty():
		return false
	if warlord.traits.is_empty() or warlord.trait_definitions.is_empty():
		return false
	if dullahan.mechanics_config.is_empty():
		return false
	if not dullahan.mechanics_config.has("resurrection") or not dullahan.mechanics_config.has("phase_2") or not dullahan.mechanics_config.has("aura"):
		return false

	# Pastikan mutasi mechanics_config pada instance Dullahan tidak merusak katalog
	dullahan.mechanics_config["injected_test_key"] = true
	var boss_catalog = reg.get_boss(Phase8BMonsterCatalogScript.ID_BOSS_DULLAHAN)
	if boss_catalog.mechanics_config.has("injected_test_key"):
		return false

	# Pada M1, apply_damage murni menurunkan HP tanpa re-implementasi trait resurrection di M1
	sk_knight.apply_damage(sk_knight.max_hp, 5)
	if not sk_knight.is_dead() or sk_knight.get_remaining_hp() != 0:
		return false
	return true


func _test_13_clone_and_dictionary_roundtrip_preserve_isolation() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var orig: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_ORC_BERSERKER, MonsterEntityScript.LANE_LEFT, 1, "w10_orc_berserker_001")
	orig.tactical_zone = 4
	orig.position_in_lane = 4.25
	orig.set_target(MonsterEntityScript.TARGET_WALL, "WALL")
	orig.set_combat_state(MonsterEntityScript.COMBAT_ATTACKING_WALL)
	orig.apply_damage(45)

	# Clone dengan ID baru
	var fresh_clone: MonsterEntityScript = orig.clone(false)
	if fresh_clone.entity_id == orig.entity_id:
		return false
	if fresh_clone.get_remaining_hp() != orig.get_remaining_hp():
		return false
	fresh_clone.apply_damage(30)
	if orig.get_remaining_hp() == fresh_clone.get_remaining_hp():
		return false

	# Round-trip serialization
	var data: Dictionary = orig.to_dictionary()
	var restored: MonsterEntityScript = MonsterEntityScript.from_dictionary(data)
	if restored == null:
		return false
	if restored.entity_id != orig.entity_id or restored.monster_id != orig.monster_id:
		return false
	if restored.get_remaining_hp() != orig.get_remaining_hp() or restored.max_hp != orig.max_hp:
		return false
	if restored.lane != orig.lane or restored.tactical_zone != orig.tactical_zone:
		return false
	if restored.target_kind != orig.target_kind or restored.target_id != orig.target_id:
		return false
	if restored.combat_state != orig.combat_state:
		return false
	return restored.validate_invariants()


func _test_14_pure_domain_isolation_and_no_aggregate_pool_fields() -> bool:
	var m := MonsterEntityScript.new("enemy.goblin", 25, 5, 0, 0, 1.15, 1, MonsterEntityScript.LANE_CENTER)
	if not (m is RefCounted):
		return false
	var obj: Object = m
	if obj is Node:
		return false

	# Tidak boleh ada konsep agregat quantity / current_hp_pool / max_hp_pool
	var d: Dictionary = m.to_dictionary()
	if d.has("quantity") or d.has("current_hp_pool") or d.has("max_hp_pool"):
		return false
	if m.get("quantity") != null or m.get("current_hp_pool") != null or m.get("max_hp_pool") != null:
		return false
	return m.validate_invariants()
