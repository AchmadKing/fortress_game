extends SceneTree

## Test Suite: Individual Monster Architecture — M1: MonsterEntity Foundation (Hardened)
## Memverifikasi:
## 1. Unique Entity ID hardening (auto setelah eksplisit, auto setelah deserialisasi,
##    penolakan duplikat & ID ilegal, clone preserve ID vs clone ID baru, 1000+ entitas).
## 2. Proteksi static catalog data (getter-only + defensive deep copy untuk Array/Dictionary,
##    isolasi mutasi antar-instance & terhadap katalog, isolasi runtime state vs static data).
## 3. Validasi deserialisasi ketat tanpa sanitasi diam-diam (empty dict, monster_id kosong,
##    max_hp/current_hp invalid, lane/combat_state/movement_state invalid, alive/dead kontradiktif,
##    NaN/Infinity, duplikat entity_id).
## 4. Konsistensi apply_damage & death state (isolasi HP, non-negatif, dead ignore damage,
##    death hanya 1x, death_tick tidak tertimpa, pembersihan target & movement).
## 5. Isolasi pure-domain (bukan Node, tanpa quantity / current_hp_pool).

const MonsterEntityScript = preload("res://scripts/domain/model/monster_entity.gd")
const Phase8BMonsterCatalogScript = preload("res://scripts/domain/content/phase8b_monster_catalog.gd")
const ContentRegistryScript = preload("res://scripts/domain/content/content_registry.gd")
const MonsterTaxonomyScript = preload("res://scripts/domain/content/monster_taxonomy.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("================================================================")
	print("RUNNING INDIVIDUAL MONSTER ARCHITECTURE — M1 HARDENED TESTS")
	print("================================================================")

	# GROUP A: CORE M1 FOUNDATION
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
	_run_test("test_12_boss_and_elite_trait_metadata_preserved_detached", _test_12_boss_and_elite_trait_metadata_preserved_detached)
	_run_test("test_13_clone_and_dictionary_roundtrip_preserve_isolation", _test_13_clone_and_dictionary_roundtrip_preserve_isolation)
	_run_test("test_14_pure_domain_isolation_and_no_aggregate_pool_fields", _test_14_pure_domain_isolation_and_no_aggregate_pool_fields)

	# GROUP B: UNIQUE ENTITY ID HARDENING
	_run_test("test_15_auto_id_after_explicit_id_never_collides", _test_15_auto_id_after_explicit_id_never_collides)
	_run_test("test_16_auto_id_after_deserialization_never_collides", _test_16_auto_id_after_deserialization_never_collides)
	_run_test("test_17_duplicate_and_invalid_explicit_ids_rejected", _test_17_duplicate_and_invalid_explicit_ids_rejected)
	_run_test("test_18_clone_preserve_id_vs_new_id_safety", _test_18_clone_preserve_id_vs_new_id_safety)
	_run_test("test_19_thousand_entities_have_zero_id_collisions", _test_19_thousand_entities_have_zero_id_collisions)

	# GROUP C: STATIC CATALOG DATA PROTECTION
	_run_test("test_20_traits_mutation_on_a_does_not_affect_b_or_self", _test_20_traits_mutation_on_a_does_not_affect_b_or_self)
	_run_test("test_21_nested_trait_definitions_mutation_isolated", _test_21_nested_trait_definitions_mutation_isolated)
	_run_test("test_22_mechanics_config_nested_mutation_isolated_from_catalog", _test_22_mechanics_config_nested_mutation_isolated_from_catalog)
	_run_test("test_23_runtime_state_changes_do_not_affect_static_data", _test_23_runtime_state_changes_do_not_affect_static_data)

	# GROUP D: DESERIALIZATION VALIDATION
	_run_test("test_24_deserialize_rejects_empty_dict_and_empty_monster_id", _test_24_deserialize_rejects_empty_dict_and_empty_monster_id)
	_run_test("test_25_deserialize_rejects_invalid_max_hp_and_current_hp", _test_25_deserialize_rejects_invalid_max_hp_and_current_hp)
	_run_test("test_26_deserialize_rejects_invalid_lane_movement_combat_target", _test_26_deserialize_rejects_invalid_lane_movement_combat_target)
	_run_test("test_27_deserialize_rejects_inconsistent_alive_dead_states", _test_27_deserialize_rejects_inconsistent_alive_dead_states)
	_run_test("test_28_deserialize_rejects_nan_and_infinity_numeric_values", _test_28_deserialize_rejects_nan_and_infinity_numeric_values)
	_run_test("test_29_deserialize_rejects_duplicate_and_missing_entity_id", _test_29_deserialize_rejects_duplicate_and_missing_entity_id)

	# GROUP E: DEATH STATE CONSISTENCY HARDENING
	_run_test("test_30_death_occurs_once_and_never_overwrites_death_tick", _test_30_death_occurs_once_and_never_overwrites_death_tick)

	# GROUP F: FINAL AUDIT — ID REGISTRY OWNERSHIP & LIFECYCLE
	_run_test("test_31_unregister_without_owner_blocked_while_monster_a_alive", _test_31_unregister_without_owner_blocked_while_monster_a_alive)
	_run_test("test_32_release_identity_retires_a_before_b_can_claim_id", _test_32_release_identity_retires_a_before_b_can_claim_id)
	_run_test("test_33_register_without_owner_or_double_claim_rejected", _test_33_register_without_owner_or_double_claim_rejected)
	_run_test("test_34_deserialization_rejects_live_or_dead_owned_id_and_leaves_no_leak", _test_34_deserialization_rejects_live_or_dead_owned_id_and_leaves_no_leak)
	_run_test("test_35_reset_registry_invalidates_stale_entities", _test_35_reset_registry_invalidates_stale_entities)
	_run_test("test_36_freed_entity_owner_auto_pruned_and_auto_id_still_skips", _test_36_freed_entity_owner_auto_pruned_and_auto_id_still_skips)

	print("================================================================")
	print("M1 FOUNDATION TESTS SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [_passed, _failed, _passed + _failed])
	print("================================================================")
	quit(0 if _failed == 0 else 1)


func _run_test(test_name: String, test_fn: Callable) -> void:
	MonsterEntityScript.reset_id_registry_for_testing()
	var ok: bool = bool(test_fn.call())
	if ok:
		_passed += 1
		print("[PASS] %s" % test_name)
	else:
		_failed += 1
		printerr("[FAIL] %s" % test_name)


func _make_valid_serialized_dict(p_entity_id: String = "goblin_000001") -> Dictionary:
	return {
		"entity_id": p_entity_id,
		"monster_id": Phase8BMonsterCatalogScript.ID_GOBLIN,
		"display_name": "Goblin",
		"family_id": MonsterTaxonomyScript.FAMILY_GOBLIN,
		"monster_type": MonsterTaxonomyScript.TYPE_HUMANOID,
		"monster_class": MonsterTaxonomyScript.CLASS_BASIC,
		"movement_domain": MonsterTaxonomyScript.MOVEMENT_GROUND,
		"is_boss": false,
		"max_hp": 25,
		"current_hp": 25,
		"atk": 5,
		"def": 0,
		"mdef": 0,
		"attack_speed": 1.15,
		"attack_range": 1,
		"move_speed_ticks": 1,
		"threat_cost": 1.0,
		"outside_threat_budget": false,
		"target_priority": MonsterTaxonomyScript.TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL,
		"monster_core_type": MonsterTaxonomyScript.CORE_BASIC,
		"monster_material_id": "material.goblin_ear",
		"traits": [],
		"trait_definitions": [],
		"mechanics_config": {},
		"is_alive": true,
		"death_tick": -1,
		"lane": MonsterEntityScript.LANE_CENTER,
		"tactical_zone": 0,
		"approach_distance": 2,
		"position_in_lane": 0.0,
		"lateral_offset": 0.0,
		"arrival_delay_ticks": 0,
		"at_wall": false,
		"movement_state": MonsterEntityScript.MOVE_ADVANCING,
		"ticks_until_advance": 1,
		"target_kind": MonsterEntityScript.TARGET_NONE,
		"target_id": "",
		"combat_state": MonsterEntityScript.COMBAT_APPROACHING,
		"attack_cooldown": 0.0
	}


# ==============================================================================
# GROUP A: CORE M1 FOUNDATION
# ==============================================================================

func _test_01_two_monsters_have_distinct_unique_ids() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()

	var m_a: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN)
	var m_b: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN)
	if m_a == null or m_b == null:
		return false
	if m_a.entity_id.is_empty() or m_b.entity_id.is_empty():
		return false
	if m_a.entity_id == m_b.entity_id:
		return false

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
	var m: MonsterEntityScript = MonsterEntityScript.create("enemy.test_unit", 30, 5, 1, 0, 1.0, 1, MonsterEntityScript.LANE_LEFT)
	if m == null or m.get_max_hp() != 30 or m.get_remaining_hp() != 30:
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
	var m: MonsterEntityScript = MonsterEntityScript.create("enemy.test_unit", 30, 5, 0, 0, 1.0, 1, MonsterEntityScript.LANE_CENTER)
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
	var m: MonsterEntityScript = MonsterEntityScript.create("enemy.test_unit", 30, 5, 0, 0, 1.0, 1, MonsterEntityScript.LANE_RIGHT)
	m.apply_damage(30, 7)
	if not m.is_dead() or m.death_tick != 7:
		return false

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

	if m.set_target(MonsterEntityScript.TARGET_WALL, "WALL"):
		return false
	if m.set_combat_state(MonsterEntityScript.COMBAT_ENGAGED):
		return false
	if m.set_movement_state(MonsterEntityScript.MOVE_ADVANCING):
		return false
	return m.validate_invariants()


func _test_07_damage_never_makes_hp_negative() -> bool:
	var m: MonsterEntityScript = MonsterEntityScript.create("enemy.test_unit", 30, 5, 0, 0, 1.0, 1, MonsterEntityScript.LANE_CENTER)

	if m.apply_damage(0) != 0 or m.get_remaining_hp() != 30:
		return false
	if m.apply_damage(-25) != 0 or m.get_remaining_hp() != 30:
		return false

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

	g1.tactical_zone = 1
	g1.position_in_lane = 2.75
	g1.lateral_offset = -18.5
	g1.set_movement_state(MonsterEntityScript.MOVE_HOLDING)
	g1.set_target(MonsterEntityScript.TARGET_HERO, "hero.aldric")
	g1.set_combat_state(MonsterEntityScript.COMBAT_ENGAGED)
	g1.attack_cooldown = 0.65
	g1.apply_damage(12)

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
	var m: MonsterEntityScript = MonsterEntityScript.create("enemy.test_unit", 50, 10, 2, 1, 1.0, 1, MonsterEntityScript.LANE_LEFT)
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

	m.mark_dead(99)
	if m.death_tick != 15 or m.get_remaining_hp() != 0:
		return false
	return m.validate_invariants()


func _test_12_boss_and_elite_trait_metadata_preserved_detached() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()

	var sk_knight: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_SKELETON_KNIGHT)
	var warlord: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN_WARLORD)
	var dullahan: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_BOSS_DULLAHAN)

	if sk_knight == null or warlord == null or dullahan == null:
		return false
	if sk_knight.traits.is_empty() or sk_knight.trait_definitions.is_empty():
		return false
	if warlord.traits.is_empty() or warlord.trait_definitions.is_empty():
		return false
	if dullahan.mechanics_config.is_empty():
		return false
	if not dullahan.mechanics_config.has("resurrection") or not dullahan.mechanics_config.has("phase_2") or not dullahan.mechanics_config.has("aura"):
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

	# Clone dengan ID baru (default aman)
	var fresh_clone: MonsterEntityScript = orig.clone(false)
	if fresh_clone == null or fresh_clone.entity_id == orig.entity_id:
		return false
	if fresh_clone.get_remaining_hp() != orig.get_remaining_hp():
		return false
	fresh_clone.apply_damage(30)
	if orig.get_remaining_hp() == fresh_clone.get_remaining_hp():
		return false

	# Round-trip serialization ke sesi baru (lepas ID asal seperti saat save/load sesi baru)
	var data: Dictionary = orig.to_dictionary()
	MonsterEntityScript.reset_id_registry_for_testing()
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
	var m: MonsterEntityScript = MonsterEntityScript.create("enemy.goblin", 25, 5, 0, 0, 1.15, 1, MonsterEntityScript.LANE_CENTER)
	if m == null or not (m is RefCounted):
		return false
	var obj: Object = m
	if obj is Node:
		return false

	var d: Dictionary = m.to_dictionary()
	if d.has("quantity") or d.has("current_hp_pool") or d.has("max_hp_pool"):
		return false
	if m.get("quantity") != null or m.get("current_hp_pool") != null or m.get("max_hp_pool") != null:
		return false
	return m.validate_invariants()


# ==============================================================================
# GROUP B: UNIQUE ENTITY ID HARDENING
# ==============================================================================

func _test_15_auto_id_after_explicit_id_never_collides() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	# Buat entity dengan ID eksplisit yang persis sama dengan kandidat auto-ID pertama ("goblin_000001")
	var explicit_ent: MonsterEntityScript = MonsterEntityScript.from_registry(
		reg,
		Phase8BMonsterCatalogScript.ID_GOBLIN,
		MonsterEntityScript.LANE_LEFT,
		2,
		"goblin_000001"
	)
	if explicit_ent == null or explicit_ent.entity_id != "goblin_000001":
		return false

	# Pembuatan otomatis berikutnya wajib melewati "goblin_000001" dan menghasilkan ID unik baru
	var auto_ent: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN)
	if auto_ent == null:
		return false
	if auto_ent.entity_id == explicit_ent.entity_id:
		return false
	if auto_ent.entity_id != "goblin_000002":
		return false
	return explicit_ent.validate_invariants() and auto_ent.validate_invariants()


func _test_16_auto_id_after_deserialization_never_collides() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var serialized: Dictionary = _make_valid_serialized_dict("goblin_000001")
	var loaded: MonsterEntityScript = MonsterEntityScript.from_dictionary(serialized)
	if loaded == null or loaded.entity_id != "goblin_000001":
		return false

	# Generator otomatis harus memperhitungkan ID hasil deserialisasi
	var spawned_after: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN)
	if spawned_after == null:
		return false
	if spawned_after.entity_id == loaded.entity_id:
		return false
	if spawned_after.entity_id != "goblin_000002":
		return false
	return loaded.validate_invariants() and spawned_after.validate_invariants()


func _test_17_duplicate_and_invalid_explicit_ids_rejected() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()

	var first: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_ORC, MonsterEntityScript.LANE_CENTER, 2, "w01_orc_0001")
	if first == null or first.entity_id != "w01_orc_0001":
		return false

	# Duplikat ID eksplisit harus gagal secara eksplisit (null)
	var dup_registry: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_ORC, MonsterEntityScript.LANE_CENTER, 2, "w01_orc_0001")
	if dup_registry != null:
		return false

	var dup_create: MonsterEntityScript = MonsterEntityScript.create("enemy.orc", 90, 15, 7, 2, 0.75, 2, MonsterEntityScript.LANE_CENTER, "w01_orc_0001")
	if dup_create != null:
		return false

	var dup_explicit: MonsterEntityScript = MonsterEntityScript.create_with_explicit_id("w01_orc_0001", "enemy.orc", 90)
	if dup_explicit != null:
		return false

	# ID eksplisit kosong, spasi, atau berkarakter spasi di tengah harus ditolak
	if MonsterEntityScript.create_with_explicit_id("", "enemy.orc", 90) != null:
		return false
	if MonsterEntityScript.create_with_explicit_id("   ", "enemy.orc", 90) != null:
		return false
	if MonsterEntityScript.create_with_explicit_id("orc 001", "enemy.orc", 90) != null:
		return false
	if MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_ORC, MonsterEntityScript.LANE_CENTER, 2, "   ") != null:
		return false

	# Direct .new() dengan ID duplikat tidak boleh menghasilkan entity valid
	var raw_dup := MonsterEntityScript.new("enemy.orc", 90, 15, 7, 2, 0.75, 2, MonsterEntityScript.LANE_CENTER, "w01_orc_0001")
	if raw_dup.validate_invariants():
		return false

	return first.validate_invariants()


func _test_18_clone_preserve_id_vs_new_id_safety() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var orig: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_SKELETON, MonsterEntityScript.LANE_LEFT, 2, "w02_skeleton_0001")
	if orig == null or not orig.is_active_owner():
		return false

	# Clone preserve ID saat orig masih aktif/terdaftar HARUS ditolak (tidak boleh buat 2 entitas aktif ber-ID sama)
	var illegal_dup_clone: MonsterEntityScript = orig.clone(true)
	if illegal_dup_clone != null:
		return false

	# Clone dengan ID baru (default false) harus berhasil dengan ID unik; kedua entitas tetap aktif terpisah
	var new_id_clone: MonsterEntityScript = orig.clone(false)
	if new_id_clone == null or new_id_clone.entity_id == orig.entity_id:
		return false
	if not new_id_clone.is_active_owner() or not orig.is_active_owner():
		return false
	if not MonsterEntityScript.is_entity_id_registered(new_id_clone.entity_id):
		return false

	# Preserve ID yang aman: gunakan transfer ownership atomik (orig dinonaktifkan, replacement jadi satu-satunya pemilik)
	var replacement_clone: MonsterEntityScript = orig.clone_with_ownership_transfer()
	if replacement_clone == null or replacement_clone.entity_id != "w02_skeleton_0001":
		return false
	if not replacement_clone.is_active_owner() or not replacement_clone.is_entity_alive() or not replacement_clone.validate_invariants():
		return false
	# Pastikan orig sudah dicabut kepemilikannya dan TIDAK bisa aktif bersamaan dengan replacement
	if orig.is_active_owner() or orig.is_entity_alive() or orig.validate_invariants():
		return false
	if orig.apply_damage(10) != 0:
		return false

	# Pemanggilan transfer ulang pada orig atau clone(true) pada replacement harus ditolak
	if orig.clone_with_ownership_transfer() != null:
		return false
	if replacement_clone.clone(true) != null:
		return false
	return true


func _test_19_thousand_entities_have_zero_id_collisions() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var seen: Dictionary = {}

	# Campuran 200 explicit ID (termasuk pola yg mirip auto-ID) + 800 auto ID + 50 clone = 1.050 entitas
	for i in range(200):
		var exp_id: String = "goblin_%06d" % ((i + 1) * 3) # 000003, 000006, 000009, ...
		var e: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN, MonsterEntityScript.LANE_LEFT, 2, exp_id)
		if e == null or seen.has(e.entity_id):
			return false
		seen[e.entity_id] = true

	var last_ent: MonsterEntityScript = null
	for i in range(800):
		var cid: String = Phase8BMonsterCatalogScript.ID_GOBLIN if (i % 2 == 0) else Phase8BMonsterCatalogScript.ID_SKELETON
		var e: MonsterEntityScript = MonsterEntityScript.from_registry(reg, cid)
		if e == null or seen.has(e.entity_id):
			return false
		seen[e.entity_id] = true
		last_ent = e

	for i in range(50):
		var c: MonsterEntityScript = last_ent.clone(false)
		if c == null or seen.has(c.entity_id):
			return false
		seen[c.entity_id] = true

	return seen.size() == 1050


# ==============================================================================
# GROUP C: STATIC CATALOG DATA PROTECTION
# ==============================================================================

func _test_20_traits_mutation_on_a_does_not_affect_b_or_self() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var a: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN_WARLORD)
	var b: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN_WARLORD)

	var a_traits_before: int = a.traits.size()
	var b_traits_before: int = b.traits.size()
	var cat_traits_before: int = reg.get_enemy(Phase8BMonsterCatalogScript.ID_GOBLIN_WARLORD).traits.size()

	# Mutasi array yang dikembalikan getter a.traits
	var copy_from_a: Array[String] = a.traits
	copy_from_a.append("HACKED_TRAIT")
	copy_from_a.clear()

	if a.traits.size() != a_traits_before:
		return false
	if b.traits.size() != b_traits_before:
		return false
	if reg.get_enemy(Phase8BMonsterCatalogScript.ID_GOBLIN_WARLORD).traits.size() != cat_traits_before:
		return false
	return true


func _test_21_nested_trait_definitions_mutation_isolated() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var a: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_SKELETON_KNIGHT)
	var b: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_SKELETON_KNIGHT)

	var defs_a: Array[Dictionary] = a.trait_definitions
	if defs_a.is_empty():
		return false

	# Mutasi nested Dictionary & Array di dalam trait_definitions
	var original_max_rev: int = int(defs_a[0].get("max_resurrections", -1))
	defs_a[0]["max_resurrections"] = 999
	defs_a[0]["injected_nested"] = {"bad": true}
	if defs_a[0].has("chances") and defs_a[0]["chances"] is Array:
		(defs_a[0]["chances"] as Array).append(0.01)

	# Instance a, instance b, dan katalog sumber harus tetap utuh
	if int(a.trait_definitions[0].get("max_resurrections", -1)) != original_max_rev:
		return false
	if a.trait_definitions[0].has("injected_nested"):
		return false
	if int(b.trait_definitions[0].get("max_resurrections", -1)) != original_max_rev:
		return false
	if b.trait_definitions[0].has("injected_nested"):
		return false

	var cat_defs: Array = reg.get_enemy(Phase8BMonsterCatalogScript.ID_SKELETON_KNIGHT).trait_definitions
	if int(cat_defs[0].get("max_resurrections", -1)) != original_max_rev:
		return false
	if cat_defs[0].has("injected_nested"):
		return false
	return true


func _test_22_mechanics_config_nested_mutation_isolated_from_catalog() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var d1: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_BOSS_DULLAHAN)
	var d2: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_BOSS_DULLAHAN)

	var mc: Dictionary = d1.mechanics_config
	var orig_max_res: int = int((mc["resurrection"] as Dictionary).get("max_resurrections", -1))
	(mc["resurrection"] as Dictionary)["max_resurrections"] = 99
	mc["top_level_hack"] = "corrupted"

	# d1, d2, dan BossContentData di ContentRegistry tidak boleh berubah
	if int((d1.mechanics_config["resurrection"] as Dictionary).get("max_resurrections", -1)) != orig_max_res:
		return false
	if d1.mechanics_config.has("top_level_hack"):
		return false
	if int((d2.mechanics_config["resurrection"] as Dictionary).get("max_resurrections", -1)) != orig_max_res:
		return false
	var cat_boss = reg.get_boss(Phase8BMonsterCatalogScript.ID_BOSS_DULLAHAN)
	if int((cat_boss.mechanics_config["resurrection"] as Dictionary).get("max_resurrections", -1)) != orig_max_res:
		return false
	if cat_boss.mechanics_config.has("top_level_hack"):
		return false
	return true


func _test_23_runtime_state_changes_do_not_affect_static_data() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var g: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_CRYSTAL_GOLEM, MonsterEntityScript.LANE_LEFT)
	var static_before: Dictionary = g.get_static_data_snapshot()

	# Ubah seluruh runtime state hingga mati
	g.lane = MonsterEntityScript.LANE_RIGHT
	g.tactical_zone = 6
	g.position_in_lane = 5.5
	g.lateral_offset = 12.0
	g.set_target(MonsterEntityScript.TARGET_WALL, "WALL")
	g.set_movement_state(MonsterEntityScript.MOVE_AT_WALL)
	g.set_combat_state(MonsterEntityScript.COMBAT_ATTACKING_WALL)
	g.attack_cooldown = 1.2
	g.apply_damage(100)
	g.apply_damage(9999, 25)

	var static_after: Dictionary = g.get_static_data_snapshot()
	if static_before != static_after:
		return false
	if g.max_hp != int(static_before["max_hp"]):
		return false
	if g.get_runtime_state_snapshot()["is_alive"] != false:
		return false
	return g.validate_invariants()


# ==============================================================================
# GROUP D: DESERIALIZATION VALIDATION
# ==============================================================================

func _test_24_deserialize_rejects_empty_dict_and_empty_monster_id() -> bool:
	# Empty dictionary
	var empty_res: Dictionary = MonsterEntityScript.from_dictionary_validated({})
	if bool(empty_res.get("success", true)) or empty_res.get("entity") != null:
		return false
	if MonsterEntityScript.from_dictionary({}) != null:
		return false

	# Empty monster_id
	var d_empty_mid: Dictionary = _make_valid_serialized_dict("goblin_000010")
	d_empty_mid["monster_id"] = ""
	if MonsterEntityScript.from_dictionary(d_empty_mid) != null:
		return false

	# Whitespace-only monster_id
	var d_ws_mid: Dictionary = _make_valid_serialized_dict("goblin_000011")
	d_ws_mid["monster_id"] = "   "
	if MonsterEntityScript.from_dictionary(d_ws_mid) != null:
		return false

	# Missing monster_id
	var d_no_mid: Dictionary = _make_valid_serialized_dict("goblin_000012")
	d_no_mid.erase("monster_id")
	if MonsterEntityScript.from_dictionary(d_no_mid) != null:
		return false

	# Pastikan ID dari deserialisasi yang gagal TIDAK ikut terdaftar
	if MonsterEntityScript.is_entity_id_registered("goblin_000010"):
		return false
	return true


func _test_25_deserialize_rejects_invalid_max_hp_and_current_hp() -> bool:
	# max_hp == 0
	var d_zero_max: Dictionary = _make_valid_serialized_dict("goblin_000020")
	d_zero_max["max_hp"] = 0
	d_zero_max["current_hp"] = 0
	if MonsterEntityScript.from_dictionary(d_zero_max) != null:
		return false

	# max_hp negatif
	var d_neg_max: Dictionary = _make_valid_serialized_dict("goblin_000021")
	d_neg_max["max_hp"] = -15
	d_neg_max["current_hp"] = 0
	if MonsterEntityScript.from_dictionary(d_neg_max) != null:
		return false

	# current_hp > max_hp
	var d_over_hp: Dictionary = _make_valid_serialized_dict("goblin_000022")
	d_over_hp["max_hp"] = 25
	d_over_hp["current_hp"] = 30
	if MonsterEntityScript.from_dictionary(d_over_hp) != null:
		return false

	# current_hp negatif
	var d_neg_hp: Dictionary = _make_valid_serialized_dict("goblin_000023")
	d_neg_hp["current_hp"] = -1
	if MonsterEntityScript.from_dictionary(d_neg_hp) != null:
		return false

	return MonsterEntityScript.get_registered_id_count() == 0


func _test_26_deserialize_rejects_invalid_lane_movement_combat_target() -> bool:
	var d_lane: Dictionary = _make_valid_serialized_dict("goblin_000030")
	d_lane["lane"] = "DIAGONAL_INVALID"
	if MonsterEntityScript.from_dictionary(d_lane) != null:
		return false

	var d_move: Dictionary = _make_valid_serialized_dict("goblin_000031")
	d_move["movement_state"] = "TELEPORTING"
	if MonsterEntityScript.from_dictionary(d_move) != null:
		return false

	var d_combat: Dictionary = _make_valid_serialized_dict("goblin_000032")
	d_combat["combat_state"] = "BERSERK_INVALID"
	if MonsterEntityScript.from_dictionary(d_combat) != null:
		return false

	var d_target: Dictionary = _make_valid_serialized_dict("goblin_000033")
	d_target["target_kind"] = "TOWER_INVALID"
	if MonsterEntityScript.from_dictionary(d_target) != null:
		return false

	return MonsterEntityScript.get_registered_id_count() == 0


func _test_27_deserialize_rejects_inconsistent_alive_dead_states() -> bool:
	# Hidup tetapi current_hp == 0
	var d_alive_zero: Dictionary = _make_valid_serialized_dict("goblin_000040")
	d_alive_zero["is_alive"] = true
	d_alive_zero["current_hp"] = 0
	if MonsterEntityScript.from_dictionary(d_alive_zero) != null:
		return false

	# Mati tetapi current_hp > 0
	var d_dead_pos: Dictionary = _make_valid_serialized_dict("goblin_000041")
	d_dead_pos["is_alive"] = false
	d_dead_pos["current_hp"] = 10
	d_dead_pos["combat_state"] = MonsterEntityScript.COMBAT_DEAD
	d_dead_pos["movement_state"] = MonsterEntityScript.MOVE_STOPPED
	if MonsterEntityScript.from_dictionary(d_dead_pos) != null:
		return false

	# Hidup tetapi combat_state == DEAD
	var d_alive_dead_cs: Dictionary = _make_valid_serialized_dict("goblin_000042")
	d_alive_dead_cs["is_alive"] = true
	d_alive_dead_cs["combat_state"] = MonsterEntityScript.COMBAT_DEAD
	if MonsterEntityScript.from_dictionary(d_alive_dead_cs) != null:
		return false

	# Mati tetapi combat_state != DEAD
	var d_dead_active_cs: Dictionary = _make_valid_serialized_dict("goblin_000043")
	d_dead_active_cs["is_alive"] = false
	d_dead_active_cs["current_hp"] = 0
	d_dead_active_cs["combat_state"] = MonsterEntityScript.COMBAT_ENGAGED
	d_dead_active_cs["movement_state"] = MonsterEntityScript.MOVE_STOPPED
	if MonsterEntityScript.from_dictionary(d_dead_active_cs) != null:
		return false

	# Hidup tetapi death_tick >= 0
	var d_alive_dt: Dictionary = _make_valid_serialized_dict("goblin_000044")
	d_alive_dt["is_alive"] = true
	d_alive_dt["death_tick"] = 5
	if MonsterEntityScript.from_dictionary(d_alive_dt) != null:
		return false

	# Mati tetapi movement_state masih ADVANCING
	var d_dead_moving: Dictionary = _make_valid_serialized_dict("goblin_000045")
	d_dead_moving["is_alive"] = false
	d_dead_moving["current_hp"] = 0
	d_dead_moving["combat_state"] = MonsterEntityScript.COMBAT_DEAD
	d_dead_moving["movement_state"] = MonsterEntityScript.MOVE_ADVANCING
	if MonsterEntityScript.from_dictionary(d_dead_moving) != null:
		return false

	# Mati yang valid & konsisten HARUS diterima
	var d_dead_valid: Dictionary = _make_valid_serialized_dict("goblin_000046")
	d_dead_valid["is_alive"] = false
	d_dead_valid["current_hp"] = 0
	d_dead_valid["combat_state"] = MonsterEntityScript.COMBAT_DEAD
	d_dead_valid["movement_state"] = MonsterEntityScript.MOVE_STOPPED
	d_dead_valid["death_tick"] = 14
	var dead_ent: MonsterEntityScript = MonsterEntityScript.from_dictionary(d_dead_valid)
	if dead_ent == null or not dead_ent.is_dead() or dead_ent.death_tick != 14:
		return false
	return dead_ent.validate_invariants()


func _test_28_deserialize_rejects_nan_and_infinity_numeric_values() -> bool:
	var numeric_keys: Array[String] = [
		"max_hp",
		"current_hp",
		"attack_speed",
		"threat_cost",
		"position_in_lane",
		"lateral_offset",
		"attack_cooldown"
	]
	var bad_values: Array = [NAN, INF, -INF]
	var idx: int = 0
	for k in numeric_keys:
		for bv in bad_values:
			idx += 1
			var d: Dictionary = _make_valid_serialized_dict("goblin_nan_%03d" % idx)
			d[k] = bv
			var res: Dictionary = MonsterEntityScript.from_dictionary_validated(d)
			if bool(res.get("success", true)) or res.get("entity") != null:
				return false
	return MonsterEntityScript.get_registered_id_count() == 0


func _test_29_deserialize_rejects_duplicate_and_missing_entity_id() -> bool:
	# Missing entity_id
	var d_missing: Dictionary = _make_valid_serialized_dict("goblin_000060")
	d_missing.erase("entity_id")
	if MonsterEntityScript.from_dictionary(d_missing) != null:
		return false

	# Empty / whitespace entity_id
	var d_empty: Dictionary = _make_valid_serialized_dict("")
	if MonsterEntityScript.from_dictionary(d_empty) != null:
		return false
	var d_ws: Dictionary = _make_valid_serialized_dict("   ")
	if MonsterEntityScript.from_dictionary(d_ws) != null:
		return false

	# Load pertama berhasil
	var d_ok: Dictionary = _make_valid_serialized_dict("goblin_000061")
	var first: MonsterEntityScript = MonsterEntityScript.from_dictionary(d_ok)
	if first == null:
		return false

	# Load kedua dengan entity_id sama HARUS ditolak sebagai konflik ID
	var dup_res: Dictionary = MonsterEntityScript.from_dictionary_validated(d_ok)
	if bool(dup_res.get("success", true)) or dup_res.get("entity") != null:
		return false
	var errs: Array = dup_res.get("errors", [])
	var has_dup_err: bool = false
	for e in errs:
		if str(e).begins_with("DUPLICATE_ENTITY_ID:"):
			has_dup_err = true
	return has_dup_err


# ==============================================================================
# GROUP E: DEATH STATE CONSISTENCY HARDENING
# ==============================================================================

func _test_30_death_occurs_once_and_never_overwrites_death_tick() -> bool:
	# Kasus 1: Mati tanpa tick eksplisit (death_tick == -1) -> panggilan mark_dead(42) berikutnya TIDAK boleh menimpa death_tick
	var m1: MonsterEntityScript = MonsterEntityScript.create("enemy.goblin", 25, 5, 0, 0, 1.15, 1, MonsterEntityScript.LANE_LEFT)
	m1.set_target(MonsterEntityScript.TARGET_HERO, "hero.aldric")
	m1.set_combat_state(MonsterEntityScript.COMBAT_ENGAGED)
	var dealt: int = m1.apply_damage(25) # default p_tick = -1
	if dealt != 25 or not m1.is_dead() or m1.death_tick != -1:
		return false
	if m1.target_kind != MonsterEntityScript.TARGET_NONE or not m1.target_id.is_empty():
		return false
	if m1.movement_state != MonsterEntityScript.MOVE_STOPPED or m1.combat_state != MonsterEntityScript.COMBAT_DEAD:
		return false

	m1.mark_dead(42)
	if m1.death_tick != -1:
		return false
	if m1.apply_damage(10, 50) != 0 or m1.death_tick != -1 or m1.get_remaining_hp() != 0:
		return false

	# Kasus 2: Mati pada tick 10 -> panggilan mark_dead(99) dan apply_damage(10, 120) tidak menimpa death_tick
	var m2: MonsterEntityScript = MonsterEntityScript.create("enemy.goblin", 25, 5, 0, 0, 1.15, 1, MonsterEntityScript.LANE_RIGHT)
	m2.set_target(MonsterEntityScript.TARGET_WALL, "WALL")
	m2.apply_damage(100, 10)
	if not m2.is_dead() or m2.death_tick != 10:
		return false
	m2.mark_dead(99)
	m2.apply_damage(50, 120)
	if m2.death_tick != 10 or m2.get_remaining_hp() != 0:
		return false

	return m1.validate_invariants() and m2.validate_invariants()


# ==============================================================================
# GROUP F: FINAL AUDIT — ID REGISTRY OWNERSHIP & LIFECYCLE
# ==============================================================================

func _test_31_unregister_without_owner_blocked_while_monster_a_alive() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()

	# 1. Buat Monster A dengan ID "goblin_000001"
	var monster_a: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN, MonsterEntityScript.LANE_LEFT, 2, "goblin_000001")
	var intruder: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN, MonsterEntityScript.LANE_RIGHT, 2, "goblin_000099")
	if monster_a == null or intruder == null:
		return false

	# 2. Panggil unregister_entity_id("goblin_000001") tanpa pemilik sah & dengan pemilik salah -> WAJIB DITOLAK
	if MonsterEntityScript.unregister_entity_id("goblin_000001"):
		return false
	if MonsterEntityScript.unregister_entity_id("goblin_000001", intruder):
		return false

	# 3. Percobaan membuat Monster B dengan ID identik "goblin_000001" -> WAJIB GAGAL (null)
	var monster_b: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN, MonsterEntityScript.LANE_CENTER, 2, "goblin_000001")
	if monster_b != null:
		return false

	# 4. Monster A tetap hidup, sah sebagai satu-satunya pemilik "goblin_000001"
	if not monster_a.is_active_owner() or not monster_a.is_entity_alive() or not monster_a.validate_invariants():
		return false
	return MonsterEntityScript.is_entity_id_registered("goblin_000001")


func _test_32_release_identity_retires_a_before_b_can_claim_id() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()

	var monster_a: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN, MonsterEntityScript.LANE_LEFT, 2, "goblin_000001")
	if monster_a == null or not monster_a.is_active_owner():
		return false

	# Pelepasan identitas oleh pemilik sah menonaktifkan Monster A secara atomik
	if not monster_a.release_identity():
		return false
	if monster_a.is_active_owner() or monster_a.is_entity_alive() or monster_a.validate_invariants():
		return false
	if monster_a.apply_damage(10) != 0:
		return false
	if monster_a.release_identity(): # Idempoten / sudah tidak punya ownership
		return false

	# Kini Monster B boleh mengklaim ID tersebut secara eksklusif; Monster A sudah tidak aktif
	var monster_b: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN, MonsterEntityScript.LANE_CENTER, 2, "goblin_000001")
	if monster_b == null:
		return false
	if not monster_b.is_active_owner() or not monster_b.is_entity_alive() or not monster_b.validate_invariants():
		return false
	if monster_a.is_active_owner() or monster_a.is_entity_alive():
		return false

	# Generator otomatis tetap melewati "goblin_000001"
	var monster_c: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN)
	if monster_c == null or monster_c.entity_id == "goblin_000001":
		return false
	return monster_c.validate_invariants()


func _test_33_register_without_owner_or_double_claim_rejected() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	# Registrasi tanpa pemilik harus ditolak
	if MonsterEntityScript.register_entity_id("orphan_000001"):
		return false
	if MonsterEntityScript.is_entity_id_registered("orphan_000001"):
		return false

	# Entitas yang sudah memiliki ID aktif tidak boleh mengklaim ID kedua
	var a: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_ORC, MonsterEntityScript.LANE_CENTER, 2, "orc_000001")
	if a == null:
		return false
	if MonsterEntityScript.register_entity_id("orc_000002", a):
		return false
	if MonsterEntityScript.is_entity_id_registered("orc_000002"):
		return false
	return a.is_active_owner() and a.entity_id == "orc_000001"


func _test_34_deserialization_rejects_live_or_dead_owned_id_and_leaves_no_leak() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var live_ent: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN, MonsterEntityScript.LANE_CENTER, 2, "goblin_000077")
	if live_ent == null:
		return false

	# Deserialisasi dengan ID milik entitas hidup ditolak
	var res_live: Dictionary = MonsterEntityScript.from_dictionary_validated(live_ent.to_dictionary())
	if bool(res_live.get("success", true)) or res_live.get("entity") != null:
		return false

	# Meskipun mati dalam combat, entitas masih pemilik ID (mis. untuk reward settlement) -> deserialisasi duplikat tetap ditolak
	live_ent.apply_damage(999, 8)
	if not live_ent.is_dead() or not live_ent.is_active_owner() or not live_ent.validate_invariants():
		return false
	var res_dead: Dictionary = MonsterEntityScript.from_dictionary_validated(live_ent.to_dictionary())
	if bool(res_dead.get("success", true)) or res_dead.get("entity") != null:
		return false

	# Deserialisasi invalid tidak boleh meninggalkan ID di active owners maupun issued session IDs
	var bad_dict: Dictionary = _make_valid_serialized_dict("goblin_bad_001")
	bad_dict["attack_speed"] = NAN
	if MonsterEntityScript.from_dictionary(bad_dict) != null:
		return false
	if MonsterEntityScript.is_entity_id_registered("goblin_bad_001"):
		return false
	if MonsterEntityScript.is_entity_id_issued_in_session("goblin_bad_001"):
		return false
	return true


func _test_35_reset_registry_invalidates_stale_entities() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var stale: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN, MonsterEntityScript.LANE_LEFT, 2, "goblin_000001")
	if stale == null or not stale.is_active_owner():
		return false

	MonsterEntityScript.reset_id_registry_for_testing()
	# Setelah reset (khusus test), entitas lama otomatis tidak dianggap pemilik aktif lagi
	if stale.is_active_owner() or stale.is_entity_alive() or stale.validate_invariants():
		return false
	if stale.apply_damage(10) != 0:
		return false

	var fresh: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN, MonsterEntityScript.LANE_LEFT, 2, "goblin_000001")
	if fresh == null or not fresh.is_active_owner() or not fresh.validate_invariants():
		return false
	return true


func _spawn_ephemeral_entity(reg: ContentRegistryScript, p_id: String) -> bool:
	var temp: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN, MonsterEntityScript.LANE_CENTER, 2, p_id)
	return temp != null and temp.is_active_owner()


func _test_36_freed_entity_owner_auto_pruned_and_auto_id_still_skips() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	if not _spawn_ephemeral_entity(reg, "goblin_000001"):
		return false
	# Setelah keluar dari _spawn_ephemeral_entity, RefCounted langsung freed oleh Godot
	# Pemilik aktif otomatis dibersihkan (is_instance_id_valid == false)
	if MonsterEntityScript.is_entity_id_registered("goblin_000001"):
		return false
	# Namun sesi tetap mengingat ID tersebut sehingga auto-ID tidak mengulang "goblin_000001"
	if not MonsterEntityScript.is_entity_id_issued_in_session("goblin_000001"):
		return false
	var next_auto: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOBLIN)
	if next_auto == null or next_auto.entity_id != "goblin_000002":
		return false
	return next_auto.validate_invariants()
