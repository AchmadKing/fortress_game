class_name IndividualSpawnManifest
extends RefCounted

## IndividualSpawnManifest
## Pure-domain manifest untuk daftar spawn MonsterEntity individual deterministik (M2).
##
## Arsitektur:
## - Mengonsumsi langsung hasil perhitungan wave Phase 8D (`WaveGenerator.generate_phase8_wave`
##   & `Phase8BMonsterCatalog.allocate_family_wave_composition`) tanpa menduplikasi atau
##   mengubah formula Threat Budget, 90/10 Basic/Elite, 1 family/wave, maupun Boss kelipatan 10.
## - Mengubah komposisi wave menjadi daftar `IndividualSpawnEntry` di mana setiap entry
##   memegang TEPAT SATU `MonsterEntity` individual dengan `entity_id` deterministik & unik.
## - Tidak membuat Node atau SceneTree node; 100% pure-domain `RefCounted`.
## - Standalone M2: tidak memodifikasi `WaveGenerator`, `CombatEngine`, `GameCoordinator`,
##   maupun `EnemyGroup`.

const MonsterEntityScript = preload("res://scripts/domain/model/monster_entity.gd")
const IndividualSpawnEntryScript = preload("res://scripts/domain/model/individual_spawn_entry.gd")
const MonsterTaxonomyScript = preload("res://scripts/domain/content/monster_taxonomy.gd")
const EnemyContentDataScript = preload("res://scripts/domain/content/enemy_content_data.gd")
const BossContentDataScript = preload("res://scripts/domain/content/boss_content_data.gd")
const WaveContentDataScript = preload("res://scripts/domain/content/wave_content_data.gd")
const ContentRegistryScript = preload("res://scripts/domain/content/content_registry.gd")
const Phase8BMonsterCatalogScript = preload("res://scripts/domain/content/phase8b_monster_catalog.gd")
const WaveGeneratorScript = preload("res://scripts/simulation/wave_generator.gd")

const LANE_CORRIDOR_HALF_WIDTH: float = 44.0
const APPROACH_POSITION_SPAN: float = 0.90
const THREAT_EPSILON: float = 0.0001

# Identitas & metadata wave
var wave_number: int = 0
var wave_id: String = ""
var monster_family_id: String = ""
var deterministic_seed: int = 0

# Threat Budget & komposisi (otoritatif Phase 8D)
var total_threat_budget: float = 0.0
var used_threat_budget: float = 0.0
var remainder_threat_budget: float = 0.0
var basic_threat_used: float = 0.0
var elite_threat_used: float = 0.0

# Daftar entry monster individual (1 entry = 1 MonsterEntity)
var entries: Array = []

# Hitungan ringkasan terverifikasi dari entitas individual
var total_basic_count: int = 0
var total_elite_count: int = 0
var boss_count: int = 0
var boss_lane: String = ""
var boss_spawn_threshold_ratio: float = 0.0
var lane_distribution: Dictionary = {
	MonsterEntityScript.LANE_LEFT: 0,
	MonsterEntityScript.LANE_CENTER: 0,
	MonsterEntityScript.LANE_RIGHT: 0
}

# Internal hidden stage metadata (read-only dari Phase 8D, tetap tersembunyi dari player UI)
var internal_stage_number: int = 0
var internal_stage_id: String = ""

# Hasil validasi manifest menyeluruh (entry-by-entry)
var validation_result: Dictionary = {"valid": false, "errors": ["UNINITIALIZED"]}

# Referensi katalog internal untuk validasi paritas alokasi (tidak memutasi registry luar)
var _validation_registry: ContentRegistryScript = null


# ==============================================================================
# FACTORY UTAMA (REUSE PHASE 8D WAVEGENERATOR TANPA MODIFIKASI)
# ==============================================================================

## Menghasilkan IndividualSpawnManifest deterministik langsung dari (wave_number, seed)
## menggunakan WaveGenerator Phase 8D sebagai single source of truth.
static func generate_for_wave(
	p_wave_number: int,
	p_seed: int = 12345,
	p_registry: ContentRegistryScript = null,
	p_config: Dictionary = {}
) -> IndividualSpawnManifest:
	var manifest: IndividualSpawnManifest = new()
	manifest.wave_number = p_wave_number
	manifest.deterministic_seed = p_seed

	if not WaveGeneratorScript.is_valid_mvp_wave(p_wave_number):
		manifest.validation_result = {
			"valid": false,
			"errors": ["INVALID_WAVE_NUMBER:%d" % p_wave_number]
		}
		return manifest

	var reg: ContentRegistryScript = p_registry if p_registry != null else Phase8BMonsterCatalogScript.create_populated_registry()
	var wave_gen := WaveGeneratorScript.new()
	var wave_content: WaveContentDataScript = wave_gen.generate_phase8_wave(p_wave_number, p_seed, reg, p_config)
	if wave_content == null:
		manifest.validation_result = {
			"valid": false,
			"errors": ["WAVE_GENERATION_FAILED:%d" % p_wave_number]
		}
		return manifest

	return from_wave_content(wave_content, reg, p_seed)


## Mengubah WaveContentData otoritatif Phase 8D menjadi IndividualSpawnManifest penuh
## berisi MonsterEntity individual dengan entity_id & posisi spawn deterministik.
static func from_wave_content(
	p_wave_content: WaveContentDataScript,
	p_registry: ContentRegistryScript = null,
	p_seed: int = 12345,
	p_id_namespace: String = ""
) -> IndividualSpawnManifest:
	var manifest: IndividualSpawnManifest = new()
	if p_wave_content == null:
		manifest.validation_result = {
			"valid": false,
			"errors": ["NULL_WAVE_CONTENT"]
		}
		return manifest

	var reg: ContentRegistryScript = p_registry if p_registry != null else Phase8BMonsterCatalogScript.create_populated_registry()
	manifest._validation_registry = reg

	var resolved_seed: int = int(p_wave_content.metadata.get("seed", p_seed))
	manifest.wave_number = p_wave_content.wave_number
	manifest.wave_id = p_wave_content.wave_id
	manifest.monster_family_id = p_wave_content.family_id.strip_edges().to_lower()
	manifest.deterministic_seed = resolved_seed
	manifest.total_threat_budget = p_wave_content.threat_budget
	manifest.internal_stage_number = int(p_wave_content.metadata.get("internal_stage_number", WaveGeneratorScript.get_hidden_stage_number(p_wave_content.wave_number)))
	manifest.internal_stage_id = str(p_wave_content.metadata.get("internal_stage_id", WaveGeneratorScript.get_hidden_stage_id(p_wave_content.wave_number)))
	manifest.lane_distribution = {
		MonsterEntityScript.LANE_LEFT: 0,
		MonsterEntityScript.LANE_CENTER: 0,
		MonsterEntityScript.LANE_RIGHT: 0
	}

	var default_approach: int = maxi(1, int(p_wave_content.arrival_timing.get("approach_distance", WaveGeneratorScript.DEFAULT_APPROACH_DISTANCE)))
	var enemy_cache: Dictionary = {} # content_id -> EnemyContentData (1x lookup per tipe untuk performa Wave 99/100)
	var per_type_lane_seq: Dictionary = {} # "<content_id>|<lane>" -> int
	var build_errors: Array[String] = []
	var next_spawn_index: int = 0

	# 1. Ekspansi seluruh regular monsters (Basic & Elite) sesuai urutan deterministik Phase 8D
	for comp_idx in range(p_wave_content.enemy_composition.size()):
		var comp_entry: Dictionary = p_wave_content.enemy_composition[comp_idx]
		var content_id: String = str(comp_entry.get("enemy_id", "")).strip_edges()
		var unit_count: int = int(comp_entry.get("count", 0))
		if unit_count <= 0:
			continue

		if not enemy_cache.has(content_id):
			enemy_cache[content_id] = reg.get_enemy(content_id)
		var enemy_data: EnemyContentDataScript = enemy_cache[content_id] as EnemyContentDataScript
		if enemy_data == null:
			build_errors.append("MISSING_ENEMY_CATALOG_ENTRY:%s" % content_id)
			continue

		var lane_id: String = str(comp_entry.get("lane_hint", "")).strip_edges().to_upper()
		if not (lane_id in MonsterEntityScript.VALID_LANES):
			lane_id = MonsterEntityScript.LANE_CENTER
		var app_dist: int = maxi(1, int(comp_entry.get("approach_distance", default_approach)))
		var delay_ticks: int = maxi(0, int(comp_entry.get("arrival_delay_ticks", 0)))

		var seq_key: String = "%s|%s" % [content_id, lane_id]
		var seq_counter: int = int(per_type_lane_seq.get(seq_key, 0))

		# RNG lokal deterministik khusus posisi spawn (TIDAK pernah menyentuh global RNG)
		var pos_rng: RandomNumberGenerator = _make_local_rng(manifest.wave_number, resolved_seed, "pos_%s_%s" % [content_id, lane_id])

		for _u in range(unit_count):
			seq_counter += 1
			var det_entity_id: String = build_deterministic_entity_id(
				manifest.wave_number,
				resolved_seed,
				content_id,
				lane_id,
				seq_counter,
				false,
				p_id_namespace
			)
			var ent: MonsterEntityScript = MonsterEntityScript.from_enemy_content(
				enemy_data,
				lane_id,
				app_dist,
				det_entity_id,
				delay_ticks
			)
			if ent == null:
				build_errors.append("ENTITY_CREATION_FAILED:%s" % det_entity_id)
				manifest.release_identities()
				manifest.entries.clear()
				manifest.validation_result = {"valid": false, "errors": build_errors}
				return manifest

			# Posisi spawn individual deterministik di dalam koridor Northern Approach (tactical_zone == 0)
			ent.position_in_lane = snappedf(pos_rng.randf_range(0.0, APPROACH_POSITION_SPAN), 0.001)
			ent.lateral_offset = snappedf(pos_rng.randf_range(-LANE_CORRIDOR_HALF_WIDTH, LANE_CORRIDOR_HALF_WIDTH), 0.1)

			var spawn_entry := IndividualSpawnEntryScript.new(next_spawn_index, ent, 0.0)
			next_spawn_index += 1
			manifest.entries.append(spawn_entry)

			manifest.lane_distribution[lane_id] = int(manifest.lane_distribution[lane_id]) + 1
			manifest.used_threat_budget += ent.threat_cost
			if ent.monster_class == MonsterTaxonomyScript.CLASS_ELITE:
				manifest.total_elite_count += 1
				manifest.elite_threat_used += ent.threat_cost
			else:
				manifest.total_basic_count += 1
				manifest.basic_threat_used += ent.threat_cost

		per_type_lane_seq[seq_key] = seq_counter

	# 2. Ekspansi Boss (DI LUAR Threat Budget — tidak masuk total_basic_count, total_elite_count, maupun used_threat_budget)
	if p_wave_content.has_boss():
		var boss_data: BossContentDataScript = reg.get_boss(p_wave_content.boss_ref)
		if boss_data == null:
			build_errors.append("MISSING_BOSS_CATALOG_ENTRY:%s" % p_wave_content.boss_ref)
		else:
			var b_lane: String = str(p_wave_content.metadata.get("boss_lane", MonsterEntityScript.LANE_CENTER)).strip_edges().to_upper()
			if not (b_lane in MonsterEntityScript.VALID_LANES):
				b_lane = MonsterEntityScript.LANE_CENTER
			var b_approach: int = maxi(1, int(p_wave_content.metadata.get("boss_approach_distance", default_approach)))
			var b_threshold: float = clampf(float(p_wave_content.metadata.get("boss_spawn_threshold_ratio", WaveGeneratorScript.DEFAULT_BOSS_SPAWN_THRESHOLD_RATIO)), 0.05, 1.0)

			manifest.boss_lane = b_lane
			manifest.boss_spawn_threshold_ratio = b_threshold

			for b_idx in range(1, p_wave_content.boss_count + 1):
				var boss_eid: String = build_deterministic_entity_id(
					manifest.wave_number,
					resolved_seed,
					boss_data.id,
					b_lane,
					b_idx,
					true,
					p_id_namespace
				)
				var boss_ent: MonsterEntityScript = MonsterEntityScript.from_boss_content(
					boss_data,
					b_lane,
					b_approach,
					boss_eid,
					0
				)
				if boss_ent == null:
					build_errors.append("BOSS_ENTITY_CREATION_FAILED:%s" % boss_eid)
					manifest.release_identities()
					manifest.entries.clear()
					manifest.validation_result = {"valid": false, "errors": build_errors}
					return manifest

				# Boss Center Reservation pada lane otoritatifnya (lateral_offset = 0.0)
				boss_ent.position_in_lane = 0.0
				boss_ent.lateral_offset = 0.0

				var boss_entry := IndividualSpawnEntryScript.new(next_spawn_index, boss_ent, b_threshold)
				next_spawn_index += 1
				manifest.entries.append(boss_entry)
				manifest.boss_count += 1

	manifest.remainder_threat_budget = maxf(0.0, manifest.total_threat_budget - manifest.used_threat_budget)

	if not build_errors.is_empty():
		manifest.release_identities()
		manifest.entries.clear()
		manifest.validation_result = {"valid": false, "errors": build_errors}
		return manifest

	manifest.validation_result = manifest.validate()
	return manifest


# ==============================================================================
# DETERMINISTIC ID & LOCAL RNG HELPERS (ZERO GLOBAL RANDOM STATE)
# ==============================================================================

static func build_deterministic_entity_id(
	p_wave_number: int,
	p_seed: int,
	p_content_id: String,
	p_lane: String,
	p_seq: int,
	p_is_boss: bool = false,
	p_id_namespace: String = ""
) -> String:
	var slug: String = _extract_slug(p_content_id)
	var lane_code: String = _lane_to_code(p_lane)
	var seed_tag: String = ("n%d" % abs(p_seed)) if p_seed < 0 else ("%d" % p_seed)
	var ns_prefix: String = ""
	var clean_ns: String = _extract_slug(p_id_namespace) if not p_id_namespace.strip_edges().is_empty() else ""
	if not clean_ns.is_empty():
		ns_prefix = "%s_" % clean_ns
	if p_is_boss:
		return "%sw%03d_s%s_boss_%s_%s_%04d" % [ns_prefix, p_wave_number, seed_tag, slug, lane_code, p_seq]
	return "%sw%03d_s%s_%s_%s_%04d" % [ns_prefix, p_wave_number, seed_tag, slug, lane_code, p_seq]


static func _make_local_rng(p_wave: int, p_seed: int, p_salt: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	var seed_str: String = "m2_manifest|%d|%d|%s" % [p_wave, p_seed, p_salt]
	rng.seed = abs(seed_str.hash()) + 97
	return rng


static func _extract_slug(p_raw: String) -> String:
	var cleaned: String = p_raw.strip_edges().to_lower()
	var dot_idx: int = cleaned.rfind(".")
	if dot_idx >= 0 and dot_idx + 1 < cleaned.length():
		cleaned = cleaned.substr(dot_idx + 1)
	var out: String = ""
	for i in range(cleaned.length()):
		var ch: String = cleaned.substr(i, 1)
		var code: int = ch.unicode_at(0)
		if (code >= 97 and code <= 122) or (code >= 48 and code <= 57) or ch == "_":
			out += ch
	return out if not out.is_empty() else "monster"


static func _lane_to_code(p_lane: String) -> String:
	match p_lane.strip_edges().to_upper():
		MonsterEntityScript.LANE_LEFT:
			return "l"
		MonsterEntityScript.LANE_RIGHT:
			return "r"
		_:
			return "c"


# ==============================================================================
# VALIDASI MENYELURUH (ENTRY-BY-ENTRY — BUKAN SEKADAR TOTAL)
# ==============================================================================

func validate() -> Dictionary:
	var errors: Array[String] = []

	# 1. Validasi wave_number & Threat Budget formula Phase 8D
	if not WaveGeneratorScript.is_valid_mvp_wave(wave_number):
		errors.append("INVALID_WAVE_NUMBER:%d" % wave_number)
	var expected_tb: float = WaveGeneratorScript.calculate_phase8_threat_budget(wave_number)
	if is_nan(total_threat_budget) or is_inf(total_threat_budget) or not is_equal_approx(total_threat_budget, expected_tb):
		errors.append("THREAT_BUDGET_FORMULA_MISMATCH:%.2f!=%.2f" % [total_threat_budget, expected_tb])

	# 2. Validasi family aktif (tanpa Dragon)
	if not MonsterTaxonomyScript.is_active_family(monster_family_id):
		errors.append("INVALID_MONSTER_FAMILY:%s" % monster_family_id)

	# 3. Validasi setiap entry SATU PER SATU (spawn_index unik & konsisten, ID unik, family, lane, posisi, kelas, TC)
	var seen_entity_ids: Dictionary = {}
	var seen_spawn_indices: Dictionary = {}
	var actual_basic_count: int = 0
	var actual_elite_count: int = 0
	var actual_boss_count: int = 0
	var actual_basic_threat: float = 0.0
	var actual_elite_threat: float = 0.0
	var actual_regular_threat: float = 0.0
	var actual_lane_dist: Dictionary = {
		MonsterEntityScript.LANE_LEFT: 0,
		MonsterEntityScript.LANE_CENTER: 0,
		MonsterEntityScript.LANE_RIGHT: 0
	}
	var boss_entry_ref: IndividualSpawnEntryScript = null

	for i in range(entries.size()):
		var raw_entry = entries[i]
		if raw_entry == null or not (raw_entry is IndividualSpawnEntryScript):
			errors.append("NULL_OR_INVALID_ENTRY_AT_INDEX:%d" % i)
			continue
		var entry: IndividualSpawnEntryScript = raw_entry as IndividualSpawnEntryScript
		var entry_check: Dictionary = entry.validate()
		if not bool(entry_check.get("valid", false)):
			var e_errs: Array = entry_check.get("errors", [])
			errors.append("ENTRY_%d_INVALID:%s" % [i, ",".join(e_errs)])
			continue

		if seen_spawn_indices.has(entry.spawn_index):
			errors.append("DUPLICATE_SPAWN_INDEX:%d" % entry.spawn_index)
		else:
			seen_spawn_indices[entry.spawn_index] = true
		if entry.spawn_index != i:
			errors.append("INCONSISTENT_SPAWN_INDEX:%d!=%d" % [entry.spawn_index, i])

		var eid: String = entry.entity_id
		if seen_entity_ids.has(eid):
			errors.append("DUPLICATE_MANIFEST_ENTITY_ID:%s" % eid)
		else:
			seen_entity_ids[eid] = true

		# Validasi 1 family per wave (Boss Dullahan wajib family skeleton yang selaras Boss Wave)
		if entry.is_boss:
			actual_boss_count += 1
			boss_entry_ref = entry
			if entry.family_id != monster_family_id:
				errors.append("BOSS_FAMILY_MISMATCH:%s!=%s" % [entry.family_id, monster_family_id])
			if not entry.outside_threat_budget:
				errors.append("BOSS_COUNTED_IN_THREAT_BUDGET:%s" % eid)
			if not is_equal_approx(entry.spawn_lateral_offset, 0.0):
				errors.append("BOSS_LATERAL_OFFSET_MUST_BE_CENTERED:%.3f" % entry.spawn_lateral_offset)
		else:
			if entry.family_id != monster_family_id:
				errors.append("CROSS_FAMILY_MONSTER_FORBIDDEN:%s(%s!=%s)" % [eid, entry.family_id, monster_family_id])
			if entry.monster_class == MonsterTaxonomyScript.CLASS_ELITE:
				actual_elite_count += 1
				actual_elite_threat += entry.threat_cost
			elif entry.monster_class == MonsterTaxonomyScript.CLASS_BASIC:
				actual_basic_count += 1
				actual_basic_threat += entry.threat_cost
			else:
				errors.append("UNEXPECTED_NON_BOSS_CLASS:%s(%s)" % [eid, entry.monster_class])
			actual_regular_threat += entry.threat_cost
			actual_lane_dist[entry.lane] = int(actual_lane_dist.get(entry.lane, 0)) + 1

	# 4. Validasi kesesuaian hitungan ringkasan terhadap jumlah entitas aktual
	if actual_basic_count != total_basic_count:
		errors.append("BASIC_COUNT_MISMATCH:%d!=%d" % [actual_basic_count, total_basic_count])
	if actual_elite_count != total_elite_count:
		errors.append("ELITE_COUNT_MISMATCH:%d!=%d" % [actual_elite_count, total_elite_count])
	if actual_boss_count != boss_count:
		errors.append("BOSS_COUNT_MISMATCH:%d!=%d" % [actual_boss_count, boss_count])

	# 4B. Validasi lane_distribution terhadap jumlah monster reguler aktual per lane
	for lane_key in MonsterEntityScript.VALID_LANES:
		if not lane_distribution.has(lane_key):
			errors.append("MISSING_LANE_DISTRIBUTION_KEY:%s" % lane_key)
		else:
			var stored_cnt: int = int(lane_distribution.get(lane_key, -1))
			var actual_cnt: int = int(actual_lane_dist.get(lane_key, 0))
			if stored_cnt != actual_cnt:
				errors.append("LANE_DISTRIBUTION_MISMATCH:%s(%d!=%d)" % [lane_key, stored_cnt, actual_cnt])

	# 5. Validasi paritas 90/10 Basic/Elite & rounding terhadap allocator Phase 8B/8D otoritatif
	if WaveGeneratorScript.is_valid_mvp_wave(wave_number) and MonsterTaxonomyScript.is_active_family(monster_family_id):
		var reg: ContentRegistryScript = _validation_registry if _validation_registry != null else Phase8BMonsterCatalogScript.create_populated_registry()
		var expected_alloc: Dictionary = Phase8BMonsterCatalogScript.allocate_family_wave_composition(reg, monster_family_id, expected_tb)
		if bool(expected_alloc.get("success", false)):
			var exp_basic: int = int(expected_alloc.get("basic_count", -1))
			var exp_elite: int = int(expected_alloc.get("elite_count", -1))
			if actual_basic_count != exp_basic:
				errors.append("ALLOCATOR_BASIC_COUNT_MISMATCH:%d!=%d" % [actual_basic_count, exp_basic])
			if actual_elite_count != exp_elite:
				errors.append("ALLOCATOR_ELITE_COUNT_MISMATCH:%d!=%d" % [actual_elite_count, exp_elite])

	# 6. Validasi aturan Boss Wave kelipatan 10, threshold & mekanik katalog
	var should_have_boss: bool = WaveGeneratorScript.is_boss_wave(wave_number)
	if should_have_boss:
		if actual_boss_count != 1:
			errors.append("BOSS_WAVE_MUST_HAVE_EXACTLY_ONE_BOSS:%d" % actual_boss_count)
		if not (boss_lane in MonsterEntityScript.VALID_LANES):
			errors.append("INVALID_BOSS_LANE:%s" % boss_lane)
		if is_nan(boss_spawn_threshold_ratio) or is_inf(boss_spawn_threshold_ratio) or boss_spawn_threshold_ratio <= 0.0 or boss_spawn_threshold_ratio > 1.0:
			errors.append("INVALID_MANIFEST_BOSS_THRESHOLD_RATIO")
		if boss_entry_ref != null:
			if boss_entry_ref.lane != boss_lane:
				errors.append("BOSS_LANE_MISMATCH:%s!=%s" % [boss_entry_ref.lane, boss_lane])
			if not is_equal_approx(boss_entry_ref.boss_spawn_threshold_ratio, boss_spawn_threshold_ratio):
				errors.append("BOSS_THRESHOLD_RATIO_MISMATCH")
			var mc: Dictionary = boss_entry_ref.entity.mechanics_config
			if boss_entry_ref.monster_id == Phase8BMonsterCatalogScript.ID_BOSS_DULLAHAN:
				if not mc.has("resurrection") or not mc.has("phase_2") or not mc.has("aura"):
					errors.append("MISSING_DULLAHAN_MECHANICS_CONFIG")
	else:
		if actual_boss_count != 0:
			errors.append("NON_BOSS_WAVE_CANNOT_HAVE_BOSS:%d" % actual_boss_count)

	# 7. Validasi Threat Budget usage (Basic, Elite, Total & Remainder — Boss di luar Threat Budget)
	if is_nan(basic_threat_used) or is_inf(basic_threat_used) or absf(basic_threat_used - actual_basic_threat) > THREAT_EPSILON:
		errors.append("BASIC_THREAT_USED_MISMATCH:%.3f!=%.3f" % [basic_threat_used, actual_basic_threat])
	if is_nan(elite_threat_used) or is_inf(elite_threat_used) or absf(elite_threat_used - actual_elite_threat) > THREAT_EPSILON:
		errors.append("ELITE_THREAT_USED_MISMATCH:%.3f!=%.3f" % [elite_threat_used, actual_elite_threat])
	if is_nan(used_threat_budget) or is_inf(used_threat_budget):
		errors.append("INVALID_USED_THREAT_BUDGET")
	else:
		if absf(used_threat_budget - actual_regular_threat) > THREAT_EPSILON:
			errors.append("USED_THREAT_SUM_MISMATCH:%.3f!=%.3f" % [used_threat_budget, actual_regular_threat])
		if used_threat_budget > total_threat_budget + THREAT_EPSILON:
			errors.append("USED_THREAT_EXCEEDS_BUDGET:%.3f>%.3f" % [used_threat_budget, total_threat_budget])
		var expected_rem: float = maxf(0.0, total_threat_budget - actual_regular_threat)
		if is_nan(remainder_threat_budget) or is_inf(remainder_threat_budget) or absf(remainder_threat_budget - expected_rem) > THREAT_EPSILON:
			errors.append("REMAINDER_THREAT_MISMATCH:%.3f!=%.3f" % [remainder_threat_budget, expected_rem])

	# 8. Pastikan manifest tidak menggunakan model aggregate pool
	if get("quantity") != null or get("current_hp_pool") != null or get("max_hp_pool") != null:
		errors.append("AGGREGATE_POOL_FIELD_ON_MANIFEST")

	validation_result = {
		"valid": errors.is_empty(),
		"errors": errors
	}
	return validation_result


# ==============================================================================
# QUERY, LIFECYCLE & SERIALIZATION HELPERS
# ==============================================================================

func is_valid() -> bool:
	return bool(validation_result.get("valid", false))


func get_total_monster_count() -> int:
	return entries.size()


func get_entities() -> Array:
	var result: Array = []
	for raw_entry in entries:
		if raw_entry is IndividualSpawnEntryScript and (raw_entry as IndividualSpawnEntryScript).entity != null:
			result.append((raw_entry as IndividualSpawnEntryScript).entity)
	return result


func get_validation_errors() -> Array:
	return (validation_result.get("errors", []) as Array).duplicate()


func get_regular_entries() -> Array:
	var result: Array = []
	for raw_entry in entries:
		if raw_entry is IndividualSpawnEntryScript and not (raw_entry as IndividualSpawnEntryScript).is_boss:
			result.append(raw_entry)
	return result


func get_boss_entries() -> Array:
	var result: Array = []
	for raw_entry in entries:
		if raw_entry is IndividualSpawnEntryScript and (raw_entry as IndividualSpawnEntryScript).is_boss:
			result.append(raw_entry)
	return result


func get_entries_by_lane(p_lane: String) -> Array:
	var target_lane: String = p_lane.strip_edges().to_upper()
	var result: Array = []
	for raw_entry in entries:
		if raw_entry is IndividualSpawnEntryScript and (raw_entry as IndividualSpawnEntryScript).lane == target_lane:
			result.append(raw_entry)
	return result


## Melepaskan kepemilikan ID seluruh MonsterEntity di manifest ini secara aman (retirement).
## Berguna saat manifest tidak lagi digunakan atau untuk perbandingan determinisme lintas run.
func release_identities() -> int:
	var released: int = 0
	for raw_entry in entries:
		if raw_entry is IndividualSpawnEntryScript:
			var ent: MonsterEntityScript = (raw_entry as IndividualSpawnEntryScript).entity
			if ent != null and ent.release_identity():
				released += 1
	return released


func to_dictionary(p_include_entries: bool = true) -> Dictionary:
	var serialized_entries: Array = []
	if p_include_entries:
		for raw_entry in entries:
			if raw_entry is IndividualSpawnEntryScript:
				serialized_entries.append((raw_entry as IndividualSpawnEntryScript).to_dictionary())
	return {
		"wave_number": wave_number,
		"wave_id": wave_id,
		"monster_family_id": monster_family_id,
		"deterministic_seed": deterministic_seed,
		"total_threat_budget": total_threat_budget,
		"used_threat_budget": used_threat_budget,
		"remainder_threat_budget": remainder_threat_budget,
		"basic_threat_used": basic_threat_used,
		"elite_threat_used": elite_threat_used,
		"total_basic_count": total_basic_count,
		"total_elite_count": total_elite_count,
		"boss_count": boss_count,
		"total_monster_count": entries.size(),
		"boss_lane": boss_lane,
		"boss_spawn_threshold_ratio": boss_spawn_threshold_ratio,
		"lane_distribution": lane_distribution.duplicate(true),
		"internal_stage_number": internal_stage_number,
		"internal_stage_id": internal_stage_id,
		"validation_result": validation_result.duplicate(true),
		"entries": serialized_entries
	}
