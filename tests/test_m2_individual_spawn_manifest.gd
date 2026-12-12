extends SceneTree

## Test Suite: Individual Monster Architecture — M2: Individual Spawn Manifest
## Memverifikasi:
## A. Basic generation (Wave 1, 5, 6, 10; penolakan wave invalid).
## B. Composition (90/10 ratio, TC rounding, remainder, Basic/Elite count lintas 5 family).
## C. Family (semua 5 family aktif, 1 family/wave, tanpa Dragon, validator menolak campuran/corrupt).
## D. Boss (Wave 10 & 20, Boss di luar Threat Budget, tidak mengubah rasio 90/10, non-boss = 0).
## E. Determinism (seed sama -> manifest identik, seed berbeda -> variasi valid & tanpa tabrakan ID,
##    independen dari global RNG, penolakan konflik ID jika manifest lama masih aktif).
## F. Individual entity isolation (HP, death, runtime state, traits/metadata terisolasi per entry).
## G. Boundary & Performance (Wave 1, Wave 99 Goblin = 3.700, Wave 100 Skeleton Boss = 2.467,
##    pure RefCounted tanpa Node/SceneTree).

const MonsterEntityScript = preload("res://scripts/domain/model/monster_entity.gd")
const IndividualSpawnEntryScript = preload("res://scripts/domain/model/individual_spawn_entry.gd")
const IndividualSpawnManifestScript = preload("res://scripts/domain/model/individual_spawn_manifest.gd")
const Phase8BMonsterCatalogScript = preload("res://scripts/domain/content/phase8b_monster_catalog.gd")
const ContentRegistryScript = preload("res://scripts/domain/content/content_registry.gd")
const MonsterTaxonomyScript = preload("res://scripts/domain/content/monster_taxonomy.gd")
const WaveGeneratorScript = preload("res://scripts/simulation/wave_generator.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("================================================================")
	print("RUNNING INDIVIDUAL MONSTER ARCHITECTURE — M2 MANIFEST TESTS")
	print("================================================================")

	# GROUP A: BASIC GENERATION
	_run_test("test_a1_wave_1_5_6_10_basic_generation_and_budget", _test_a1_wave_1_5_6_10_basic_generation_and_budget)
	_run_test("test_a2_invalid_wave_numbers_rejected", _test_a2_invalid_wave_numbers_rejected)

	# GROUP B: COMPOSITION (90/10, ROUNDING, REMAINDER)
	_run_test("test_b1_ninety_ten_tc_rounding_and_remainder_all_families", _test_b1_ninety_ten_tc_rounding_and_remainder_all_families)

	# GROUP C: FAMILY & VALIDATION
	_run_test("test_c1_all_five_families_and_catalog_metadata_fidelity", _test_c1_all_five_families_and_catalog_metadata_fidelity)
	_run_test("test_c2_validator_detects_cross_family_null_dup_and_budget_errors", _test_c2_validator_detects_cross_family_null_dup_and_budget_errors)

	# GROUP D: BOSS RULES
	_run_test("test_d1_wave_10_and_20_boss_outside_budget_and_preserves_90_10", _test_d1_wave_10_and_20_boss_outside_budget_and_preserves_90_10)

	# GROUP E: DETERMINISM
	_run_test("test_e1_same_seed_produces_identical_manifest_and_guard_active_conflict", _test_e1_same_seed_produces_identical_manifest_and_guard_active_conflict)
	_run_test("test_e2_different_seeds_produce_valid_variations_without_collisions", _test_e2_different_seeds_produce_valid_variations_without_collisions)

	# GROUP F: INDIVIDUAL ENTITY ISOLATION
	_run_test("test_f1_each_entry_has_isolated_hp_death_and_traits", _test_f1_each_entry_has_isolated_hp_death_and_traits)

	# GROUP G: BOUNDARY & PERFORMANCE
	_run_test("test_g1_wave_1_boundary_entry_by_entry_validation", _test_g1_wave_1_boundary_entry_by_entry_validation)
	_run_test("test_g2_wave_99_goblin_3700_entities_and_perf", _test_g2_wave_99_goblin_3700_entities_and_perf)
	_run_test("test_g3_wave_100_skeleton_boss_2467_entities_and_perf", _test_g3_wave_100_skeleton_boss_2467_entities_and_perf)

	# GROUP H: GATE 1 HARDENING (16-POINT VALIDATOR & OWNERSHIP LIFECYCLE)
	_run_test("test_h1_validator_checks_spawn_index_threat_breakdown_lane_dist_and_corridor", _test_h1_validator_checks_spawn_index_threat_breakdown_lane_dist_and_corridor)
	_run_test("test_h2_mid_generation_failure_rolls_back_all_partial_ids", _test_h2_mid_generation_failure_rolls_back_all_partial_ids)
	_run_test("test_h3_double_release_and_discarded_manifest_leave_zero_id_leaks", _test_h3_double_release_and_discarded_manifest_leave_zero_id_leaks)

	print("================================================================")
	print("M2 MANIFEST TESTS SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [_passed, _failed, _passed + _failed])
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


# ==============================================================================
# GROUP A: BASIC GENERATION
# ==============================================================================

func _test_a1_wave_1_5_6_10_basic_generation_and_budget() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var cases: Array[Dictionary] = [
		{"wave": 1, "expected_tb": 200.0, "expected_boss": 0},
		{"wave": 5, "expected_tb": 200.0, "expected_boss": 0},
		{"wave": 6, "expected_tb": 400.0, "expected_boss": 0},
		{"wave": 10, "expected_tb": 400.0, "expected_boss": 1}
	]

	for c in cases:
		var w: int = int(c["wave"])
		var m: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(w, 12345, reg)
		if m == null or not m.is_valid():
			return false
		if m.wave_number != w:
			return false
		if not is_equal_approx(m.total_threat_budget, float(c["expected_tb"])):
			return false
		if m.boss_count != int(c["expected_boss"]):
			return false
		if m.get_total_monster_count() != (m.total_basic_count + m.total_elite_count + m.boss_count):
			return false
		var m_obj: Object = m
		if not (m is RefCounted) or (m_obj is Node):
			return false
		# Pastikan tidak ada aggregate pool fields di manifest maupun entry
		var m_dict: Dictionary = m.to_dictionary(false)
		if m_dict.has("quantity") or m_dict.has("current_hp_pool") or m_dict.has("max_hp_pool"):
			return false
		m.release_identities()
	return true


func _test_a2_invalid_wave_numbers_rejected() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	for bad_w in [-5, 0, 101, 250]:
		var m: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(bad_w, 12345, reg)
		if m == null or m.is_valid() or m.get_total_monster_count() != 0:
			return false
	return MonsterEntityScript.get_registered_id_count() == 0


# ==============================================================================
# GROUP B: COMPOSITION (90/10, ROUNDING, REMAINDER)
# ==============================================================================

func _test_b1_ninety_ten_tc_rounding_and_remainder_all_families() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	# Ekspektasi eksak sesuai tabel TC Phase 8B & formula floor(90% TB / basic_tc) + floor(10% TB / elite_tc)
	var expected_w1: Dictionary = {
		"goblin":   {"basic": 180, "elite": 5, "used": 200.0, "rem": 0.0},
		"skeleton": {"basic": 120, "elite": 3, "used": 198.0, "rem": 2.0},
		"orc":      {"basic": 60,  "elite": 2, "used": 195.0, "rem": 5.0},
		"golem":    {"basic": 30,  "elite": 1, "used": 192.0, "rem": 8.0},
		"bat":      {"basic": 120, "elite": 4, "used": 200.0, "rem": 0.0}
	}
	var expected_w6: Dictionary = {
		"goblin":   {"basic": 360, "elite": 10, "used": 400.0, "rem": 0.0},
		"skeleton": {"basic": 240, "elite": 6,  "used": 396.0, "rem": 4.0},
		"orc":      {"basic": 120, "elite": 5,  "used": 397.5, "rem": 2.5},
		"golem":    {"basic": 60,  "elite": 3,  "used": 396.0, "rem": 4.0},
		"bat":      {"basic": 240, "elite": 8,  "used": 400.0, "rem": 0.0}
	}

	for fam in expected_w1:
		var exp1: Dictionary = expected_w1[fam]
		var m1: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 777, reg, {"wave_family_overrides": {1: fam}})
		if not m1.is_valid():
			return false
		if m1.total_basic_count != int(exp1["basic"]) or m1.total_elite_count != int(exp1["elite"]):
			return false
		if not is_equal_approx(m1.used_threat_budget, float(exp1["used"])) or not is_equal_approx(m1.remainder_threat_budget, float(exp1["rem"])):
			return false
		m1.release_identities()

		var exp6: Dictionary = expected_w6[fam]
		var m6: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(6, 777, reg, {"wave_family_overrides": {6: fam}})
		if not m6.is_valid():
			return false
		if m6.total_basic_count != int(exp6["basic"]) or m6.total_elite_count != int(exp6["elite"]):
			return false
		if not is_equal_approx(m6.used_threat_budget, float(exp6["used"])) or not is_equal_approx(m6.remainder_threat_budget, float(exp6["rem"])):
			return false
		m6.release_identities()

	return true


# ==============================================================================
# GROUP C: FAMILY & VALIDATION
# ==============================================================================

func _test_c1_all_five_families_and_catalog_metadata_fidelity() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	if MonsterTaxonomyScript.is_active_family("dragon"):
		return false

	for fam in MonsterTaxonomyScript.ACTIVE_FAMILIES:
		var m: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(2, 2026, reg, {"wave_family_overrides": {2: fam}})
		if not m.is_valid() or m.monster_family_id != fam:
			return false
		for raw_entry in m.entries:
			var entry: IndividualSpawnEntryScript = raw_entry as IndividualSpawnEntryScript
			var ent: MonsterEntityScript = entry.entity
			if ent.family_id != fam:
				return false
			var cat = reg.get_enemy(ent.monster_id)
			if cat == null:
				return false
			if ent.max_hp != int(cat.base_stats["hp"]) or ent.current_hp != ent.max_hp:
				return false
			if ent.atk != int(cat.base_stats["atk"]) or ent.def != int(cat.base_stats["def"]) or ent.mdef != int(cat.base_stats["mdef"]):
				return false
			if not is_equal_approx(ent.attack_speed, float(cat.base_stats["aspd"])) or ent.attack_range != int(cat.base_stats["range"]):
				return false
			if ent.move_speed_ticks != int(cat.movement_profile["move_speed_ticks"]):
				return false
			if not is_equal_approx(ent.threat_cost, cat.threat_cost):
				return false
			if ent.monster_class != cat.monster_class or ent.movement_domain != cat.movement_domain:
				return false
			if ent.monster_core_type != str(cat.reward_profile["monster_core_type"]):
				return false
			if ent.monster_material_id != str(cat.reward_profile["monster_material_id"]):
				return false
			if entry.tactical_zone != 0 or ent.tactical_zone != 0:
				return false
		m.release_identities()
	return true


func _test_c2_validator_detects_cross_family_null_dup_and_budget_errors() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()

	# 1. Cross-family injection harus ditolak
	var m_cross: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 100, reg, {"wave_family_overrides": {1: "goblin"}})
	var orc_ent: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_ORC, MonsterEntityScript.LANE_LEFT)
	m_cross.entries.append(IndividualSpawnEntryScript.new(999, orc_ent, 0.0))
	var res_cross: Dictionary = m_cross.validate()
	if bool(res_cross.get("valid", true)):
		return false
	m_cross.release_identities()
	orc_ent.release_identity()

	# 2. Null entry harus ditolak
	var m_null: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 101, reg, {"wave_family_overrides": {1: "golem"}})
	m_null.entries.append(null)
	if bool(m_null.validate().get("valid", true)):
		return false
	m_null.release_identities()

	# 3. Duplicate entry reference (duplikasi entity_id dalam manifest) harus ditolak
	var m_dup: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 102, reg, {"wave_family_overrides": {1: "golem"}})
	m_dup.entries.append(m_dup.entries[0])
	if bool(m_dup.validate().get("valid", true)):
		return false
	m_dup.release_identities()

	# 4. Boss pada non-boss wave harus ditolak
	var m_boss_illegal: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(3, 103, reg, {"wave_family_overrides": {3: "skeleton"}})
	var boss_ent: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_BOSS_DULLAHAN, MonsterEntityScript.LANE_CENTER)
	m_boss_illegal.entries.append(IndividualSpawnEntryScript.new(999, boss_ent, 0.50))
	m_boss_illegal.boss_count = 1
	if bool(m_boss_illegal.validate().get("valid", true)):
		return false
	m_boss_illegal.release_identities()
	boss_ent.release_identity()

	# 5. Spawn di dalam tactical_zone 1..6 (bukan North Approach 0) harus ditolak
	var m_zone: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 104, reg, {"wave_family_overrides": {1: "golem"}})
	var first_entry: IndividualSpawnEntryScript = m_zone.entries[0] as IndividualSpawnEntryScript
	first_entry.tactical_zone = 2
	first_entry.entity.tactical_zone = 2
	if bool(m_zone.validate().get("valid", true)):
		return false
	m_zone.release_identities()

	# 6. Used threat melebihi budget harus ditolak
	var m_over: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 105, reg, {"wave_family_overrides": {1: "golem"}})
	m_over.used_threat_budget = m_over.total_threat_budget + 50.0
	if bool(m_over.validate().get("valid", true)):
		return false
	m_over.release_identities()
	return true


# ==============================================================================
# GROUP D: BOSS RULES
# ==============================================================================

func _test_d1_wave_10_and_20_boss_outside_budget_and_preserves_90_10() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()

	# Non-boss waves 9 & 19 harus tidak punya Boss
	for nw in [9, 19]:
		var mn: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(nw, 555, reg)
		if not mn.is_valid() or mn.boss_count != 0 or not mn.get_boss_entries().is_empty():
			return false
		mn.release_identities()

	# Wave 10 (TB 400, Skeleton): 240 Basic + 6 Elite + 1 Dullahan = 247, used = 396.0, rem = 4.0
	var m10: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(10, 555, reg)
	if not m10.is_valid():
		return false
	if m10.monster_family_id != MonsterTaxonomyScript.FAMILY_SKELETON:
		return false
	if not is_equal_approx(m10.total_threat_budget, 400.0):
		return false
	if m10.total_basic_count != 240 or m10.total_elite_count != 6 or m10.boss_count != 1:
		return false
	if m10.get_total_monster_count() != 247:
		return false
	if not is_equal_approx(m10.used_threat_budget, 396.0) or not is_equal_approx(m10.remainder_threat_budget, 4.0):
		return false
	var boss10_list: Array = m10.get_boss_entries()
	if boss10_list.size() != 1:
		return false
	var boss10: IndividualSpawnEntryScript = boss10_list[0] as IndividualSpawnEntryScript
	if boss10.monster_id != Phase8BMonsterCatalogScript.ID_BOSS_DULLAHAN or not boss10.is_boss or not boss10.outside_threat_budget:
		return false
	if not is_equal_approx(boss10.threat_cost, 0.0) or not is_equal_approx(boss10.boss_spawn_threshold_ratio, 0.50):
		return false
	if boss10.entity.mechanics_config.is_empty() or not boss10.entity.mechanics_config.has("resurrection"):
		return false
	m10.release_identities()

	# Wave 20 (TB 800, Skeleton): 480 Basic + 13 Elite + 1 Dullahan = 494, used = 798.0, rem = 2.0
	var m20: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(20, 555, reg)
	if not m20.is_valid():
		return false
	if not is_equal_approx(m20.total_threat_budget, 800.0):
		return false
	if m20.total_basic_count != 480 or m20.total_elite_count != 13 or m20.boss_count != 1:
		return false
	if m20.get_total_monster_count() != 494:
		return false
	if not is_equal_approx(m20.used_threat_budget, 798.0) or not is_equal_approx(m20.remainder_threat_budget, 2.0):
		return false
	m20.release_identities()
	return true


# ==============================================================================
# GROUP E: DETERMINISM
# ==============================================================================

func _test_e1_same_seed_produces_identical_manifest_and_guard_active_conflict() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()

	# Acak global RNG sebelum run pertama untuk memastikan tidak bergantung global random state
	seed(11111)
	var _junk1: int = randi()
	var m1: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(10, 4242, reg)
	if not m1.is_valid():
		return false
	var snap1: Dictionary = m1.to_dictionary(true)

	# Mencoba generate manifest kedua untuk (wave=10, seed=4242) SAAT m1 masih aktif harus gagal aman (proteksi ownership M1)
	var conflict_m: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(10, 4242, reg)
	if conflict_m.is_valid() or conflict_m.get_total_monster_count() != 0:
		return false

	# Lepaskan identitas m1, acak global RNG dengan nilai berbeda, lalu generate ulang (wave=10, seed=4242)
	m1.release_identities()
	seed(999999)
	var _junk2: int = randi()
	var m2: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(10, 4242, reg)
	if not m2.is_valid():
		return false
	var snap2: Dictionary = m2.to_dictionary(true)
	m2.release_identities()

	# Seluruh atribut, urutan, ID, lane, posisi, boss placement, dan threat usage wajib identik 100%
	return snap1 == snap2


func _test_e2_different_seeds_produce_valid_variations_without_collisions() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var manifests: Array = []
	var seen_ids: Dictionary = {}
	var families_seen: Dictionary = {}
	var lane_signatures: Dictionary = {}
	var boss_lanes_seen: Dictionary = {}

	# Buat beberapa manifest secara bersamaan dengan seed berbeda pada Wave 6 (regular) & Wave 10 (boss)
	for s in [101, 202, 303, 404, 505, 606, 707, 808]:
		var m6: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(6, s, reg)
		if not m6.is_valid():
			return false
		families_seen[m6.monster_family_id] = true
		var sig: String = "%d|%d|%d" % [
			int(m6.lane_distribution["LEFT"]),
			int(m6.lane_distribution["CENTER"]),
			int(m6.lane_distribution["RIGHT"])
		]
		lane_signatures[sig] = true
		for raw_e in m6.entries:
			var eid: String = (raw_e as IndividualSpawnEntryScript).entity_id
			if seen_ids.has(eid):
				return false
			seen_ids[eid] = true
		manifests.append(m6)

		var m10: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(10, s, reg)
		if not m10.is_valid():
			return false
		boss_lanes_seen[m10.boss_lane] = true
		for raw_e in m10.entries:
			var eid: String = (raw_e as IndividualSpawnEntryScript).entity_id
			if seen_ids.has(eid):
				return false
			seen_ids[eid] = true
		manifests.append(m10)

	# Lepaskan semua setelah verifikasi simultan selesai
	for m in manifests:
		(m as IndividualSpawnManifestScript).release_identities()

	# Variasi nyata antar seed (family, distribusi lane, dan/atau boss lane)
	if families_seen.size() < 2:
		return false
	if lane_signatures.size() < 2:
		return false
	if boss_lanes_seen.size() < 2:
		return false
	return true


# ==============================================================================
# GROUP F: INDIVIDUAL ENTITY ISOLATION
# ==============================================================================

func _test_f1_each_entry_has_isolated_hp_death_and_traits() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var m: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(10, 9001, reg)
	if not m.is_valid():
		return false

	var entities: Array = m.get_entities()
	if entities.size() < 10:
		return false

	var e0: MonsterEntityScript = entities[0] as MonsterEntityScript
	var e1: MonsterEntityScript = entities[1] as MonsterEntityScript
	if e0 == e1 or e0.entity_id == e1.entity_id:
		return false

	# Damage pada e0 tidak mengubah HP e1
	var e1_hp_before: int = e1.get_remaining_hp()
	var dealt: int = e0.apply_damage(15)
	if dealt != 15 or e1.get_remaining_hp() != e1_hp_before:
		return false

	# Kematian e0 tidak memengaruhi e1 maupun entitas lain
	e0.apply_damage(999, 5)
	if not e0.is_dead() or not e1.is_entity_alive() or e1.get_remaining_hp() != e1_hp_before:
		return false

	# Isolasi trait & mechanics antar Elite dan Boss di manifest yang sama
	var elites: Array = []
	for raw_e in m.entries:
		var se: IndividualSpawnEntryScript = raw_e as IndividualSpawnEntryScript
		if se.monster_class == MonsterTaxonomyScript.CLASS_ELITE:
			elites.append(se.entity)
	if elites.size() < 2:
		return false
	var sk0: MonsterEntityScript = elites[0] as MonsterEntityScript
	var sk1: MonsterEntityScript = elites[1] as MonsterEntityScript
	var t0: Array[String] = sk0.traits
	var orig_t1_size: int = sk1.traits.size()
	t0.append("CORRUPTED_LOCAL")
	var td0: Array[Dictionary] = sk0.trait_definitions
	td0[0]["max_resurrections"] = 999
	if sk1.traits.size() != orig_t1_size:
		return false
	if int(sk1.trait_definitions[0].get("max_resurrections", -1)) == 999:
		return false

	m.release_identities()
	return true


# ==============================================================================
# GROUP G: BOUNDARY & PERFORMANCE (WAVE 1, WAVE 99 GOBLIN, WAVE 100 BOSS)
# ==============================================================================

func _test_g1_wave_1_boundary_entry_by_entry_validation() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var m: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 1, reg)
	if not m.is_valid():
		return false
	if not is_equal_approx(m.total_threat_budget, 200.0) or m.boss_count != 0:
		return false
	for raw_e in m.entries:
		var se: IndividualSpawnEntryScript = raw_e as IndividualSpawnEntryScript
		if not bool(se.validate().get("valid", false)):
			return false
	m.release_identities()
	return true


func _test_g2_wave_99_goblin_3700_entities_and_perf() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var t0_us: int = Time.get_ticks_usec()
	var m: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(
		99,
		9901,
		reg,
		{"wave_family_overrides": {99: MonsterTaxonomyScript.FAMILY_GOBLIN}}
	)
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0_us) / 1000.0
	print("[PERF] Wave 99 Goblin (3.700 individual MonsterEntity + full validation): %.2f ms" % elapsed_ms)

	if not m.is_valid():
		printerr("Wave 99 validation errors: ", m.validation_result)
		return false
	if m.monster_family_id != MonsterTaxonomyScript.FAMILY_GOBLIN:
		return false
	if not is_equal_approx(m.total_threat_budget, 4000.0):
		return false
	if m.total_basic_count != 3600 or m.total_elite_count != 100 or m.boss_count != 0:
		return false
	if m.get_total_monster_count() != 3700:
		return false
	if not is_equal_approx(m.used_threat_budget, 4000.0) or not is_equal_approx(m.remainder_threat_budget, 0.0):
		return false

	var unique_check: Dictionary = {}
	for raw_e in m.entries:
		var se: IndividualSpawnEntryScript = raw_e as IndividualSpawnEntryScript
		var ent_obj: Object = se.entity
		if se.entity == null or (ent_obj is Node):
			return false
		unique_check[se.entity_id] = true
	if unique_check.size() != 3700:
		return false

	var released: int = m.release_identities()
	return released == 3700


func _test_g3_wave_100_skeleton_boss_2467_entities_and_perf() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	var t0_us: int = Time.get_ticks_usec()
	var m: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(100, 10001, reg)
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0_us) / 1000.0
	print("[PERF] Wave 100 Skeleton Boss (2.467 individual MonsterEntity + full validation): %.2f ms" % elapsed_ms)

	if not m.is_valid():
		printerr("Wave 100 validation errors: ", m.validation_result)
		return false
	if m.monster_family_id != MonsterTaxonomyScript.FAMILY_SKELETON:
		return false
	if not is_equal_approx(m.total_threat_budget, 4000.0):
		return false
	if m.total_basic_count != 2400 or m.total_elite_count != 66 or m.boss_count != 1:
		return false
	if m.get_total_monster_count() != 2467:
		return false
	if not is_equal_approx(m.used_threat_budget, 3996.0) or not is_equal_approx(m.remainder_threat_budget, 4.0):
		return false

	var boss_list: Array = m.get_boss_entries()
	if boss_list.size() != 1:
		return false
	var boss_e: IndividualSpawnEntryScript = boss_list[0] as IndividualSpawnEntryScript
	if boss_e.monster_id != Phase8BMonsterCatalogScript.ID_BOSS_DULLAHAN or not boss_e.outside_threat_budget:
		return false

	var unique_check: Dictionary = {}
	for raw_e in m.entries:
		var se: IndividualSpawnEntryScript = raw_e as IndividualSpawnEntryScript
		var ent_obj: Object = se.entity
		if se.entity == null or (ent_obj is Node):
			return false
		unique_check[se.entity_id] = true
	if unique_check.size() != 2467:
		return false

	var released: int = m.release_identities()
	return released == 2467


# ==============================================================================
# GROUP H: GATE 1 HARDENING (16-POINT VALIDATOR & OWNERSHIP LIFECYCLE)
# ==============================================================================

func _test_h1_validator_checks_spawn_index_threat_breakdown_lane_dist_and_corridor() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()

	# 1. Spawn index tidak konsisten / duplikat
	var m1: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 3001, reg, {"wave_family_overrides": {1: "golem"}})
	(m1.entries[1] as IndividualSpawnEntryScript).spawn_index = 0
	if bool(m1.validate().get("valid", true)):
		return false
	m1.release_identities()

	# 2. Basic threat used tidak sesuai penjumlahan aktual
	var m2: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 3002, reg, {"wave_family_overrides": {1: "golem"}})
	m2.basic_threat_used += 6.0
	if bool(m2.validate().get("valid", true)):
		return false
	m2.release_identities()

	# 3. Elite threat used tidak sesuai penjumlahan aktual
	var m3: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 3003, reg, {"wave_family_overrides": {1: "golem"}})
	m3.elite_threat_used = 0.0
	if bool(m3.validate().get("valid", true)):
		return false
	m3.release_identities()

	# 4. Lane distribution tidak sesuai entitas aktual
	var m4: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 3004, reg, {"wave_family_overrides": {1: "golem"}})
	m4.lane_distribution[MonsterEntityScript.LANE_LEFT] = int(m4.lane_distribution[MonsterEntityScript.LANE_LEFT]) + 1
	if bool(m4.validate().get("valid", true)):
		return false
	m4.release_identities()

	# 5. Lateral offset di luar koridor [-44, +44]
	var m5: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 3005, reg, {"wave_family_overrides": {1: "golem"}})
	var e5: IndividualSpawnEntryScript = m5.entries[0] as IndividualSpawnEntryScript
	e5.spawn_lateral_offset = 120.0
	e5.entity.lateral_offset = 120.0
	if bool(m5.validate().get("valid", true)):
		return false
	m5.release_identities()

	# 6. Spawn position in lane di luar rentang approach [0.0, 0.90]
	var m6: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 3006, reg, {"wave_family_overrides": {1: "golem"}})
	var e6: IndividualSpawnEntryScript = m6.entries[0] as IndividualSpawnEntryScript
	e6.spawn_position_in_lane = 5.0
	e6.entity.position_in_lane = 5.0
	if bool(m6.validate().get("valid", true)):
		return false
	m6.release_identities()

	# 7. Boss spawn threshold mismatch
	var m7: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(10, 3007, reg)
	m7.boss_spawn_threshold_ratio = 0.25
	if bool(m7.validate().get("valid", true)):
		return false
	m7.release_identities()
	return true


func _test_h2_mid_generation_failure_rolls_back_all_partial_ids() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()
	# Cari ID pasti entitas ke-5 pada Wave 1 Golem seed 4040
	var probe: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 4040, reg, {"wave_family_overrides": {1: "golem"}})
	if not probe.is_valid() or probe.entries.size() < 5:
		return false
	var target_collision_id: String = (probe.entries[4] as IndividualSpawnEntryScript).entity_id
	probe.release_identities()

	# Pre-claim ID entitas ke-5 sehingga pembuatan manifest berikutnya gagal di tengah jalan
	var blocker: MonsterEntityScript = MonsterEntityScript.from_registry(reg, Phase8BMonsterCatalogScript.ID_GOLEM, MonsterEntityScript.LANE_LEFT, 2, target_collision_id)
	if blocker == null or MonsterEntityScript.get_registered_id_count() != 1:
		return false

	var failed_m: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 4040, reg, {"wave_family_overrides": {1: "golem"}})
	if failed_m.is_valid() or failed_m.get_total_monster_count() != 0:
		return false
	# Seluruh 4 entitas parsial sebelumnya wajib di-rollback; hanya blocker yang boleh tetap terdaftar
	if MonsterEntityScript.get_registered_id_count() != 1:
		return false
	if not blocker.is_active_owner():
		return false
	blocker.release_identity()
	return MonsterEntityScript.get_registered_id_count() == 0


func _create_and_discard_manifest(reg: ContentRegistryScript) -> int:
	var temp_m: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 5050, reg, {"wave_family_overrides": {1: "golem"}})
	return temp_m.get_total_monster_count() if temp_m.is_valid() else -1


func _test_h3_double_release_and_discarded_manifest_leave_zero_id_leaks() -> bool:
	var reg: ContentRegistryScript = Phase8BMonsterCatalogScript.create_populated_registry()

	# 1. Double release tidak menyebabkan error atau angka negatif
	var m: IndividualSpawnManifestScript = IndividualSpawnManifestScript.generate_for_wave(1, 5051, reg, {"wave_family_overrides": {1: "golem"}})
	var total: int = m.get_total_monster_count()
	if not m.is_valid() or total != 31:
		return false
	if m.release_identities() != 31:
		return false
	if m.release_identities() != 0: # Double release aman = 0
		return false
	if MonsterEntityScript.get_registered_id_count() != 0:
		return false

	# 2. Manifest yang dibuang keluar scope (RefCounted freed tanpa explicit release) tidak membocorkan active owner ID
	if _create_and_discard_manifest(reg) != 31:
		return false
	return MonsterEntityScript.get_registered_id_count() == 0
