class_name WaveGenerator
extends RefCounted

## WaveGenerator
## Generator komposisi ancaman gelombang musuh (Wave 1 - 100).
## - Phase 2/6A legacy methods (`calculate_threat_budget`, `generate_wave`) dipertahankan untuk
##   backward compatibility penuh pada suite regresi terdahulu.
## - Phase 8D authoritative methods (`calculate_phase8_threat_budget`, `generate_phase8_wave`,
##   `build_battle_runtime_context`, `populate_phase8d_registry`) menjadi single source of truth
##   untuk Threat Budget `ceil(wave / 5) * 200`, alokasi TC 90/10, 1 family per wave,
##   Boss Wave kelipatan 10 di luar Threat Budget, Hidden Stage 1..10, lane distribution,
##   dan arrival timing deterministik.

const MonsterTaxonomyScript = preload("res://scripts/domain/content/monster_taxonomy.gd")
const EnemyContentDataScript = preload("res://scripts/domain/content/enemy_content_data.gd")
const BossContentDataScript = preload("res://scripts/domain/content/boss_content_data.gd")
const WaveContentDataScript = preload("res://scripts/domain/content/wave_content_data.gd")
const ProgressionStageDataScript = preload("res://scripts/domain/content/progression_stage_data.gd")
const ContentRegistryScript = preload("res://scripts/domain/content/content_registry.gd")
const Phase8BMonsterCatalogScript = preload("res://scripts/domain/content/phase8b_monster_catalog.gd")
const BattlefieldZoneScript = preload("res://scripts/domain/model/battlefield_zone.gd")
const EnemyGroupScript = preload("res://scripts/domain/model/enemy_group.gd")

# Phase 8D Locked Wave & Threat Budget Constants (Single Source of Truth)
const MIN_WAVE_NUMBER: int = 1
const MAX_WAVE_NUMBER: int = 100
const THREAT_TIER_WAVE_SPAN: int = 5
const THREAT_TIER_STEP: float = 200.0
const BOSS_WAVE_INTERVAL: int = 10
const DEFAULT_BOSS_SPAWN_THRESHOLD_RATIO: float = 0.50
const DEFAULT_DAYS_UNTIL_ARRIVAL: int = 3
const DEFAULT_APPROACH_DISTANCE: int = 2
const VALID_LANES: Array[String] = [
	EnemyGroupScript.LANE_LEFT,
	EnemyGroupScript.LANE_CENTER,
	EnemyGroupScript.LANE_RIGHT
]


func calculate_threat_budget(wave: int, seed_val: int = 0) -> int:
	assert(wave >= 1, "wave harus >= 1")
	if wave <= 5:
		# Wave 1 - 5: Ramp tutorial linier terkendali
		return 25 + (wave - 1) * 15 # 25, 40, 55, 70, 85
		
	# Wave 6+: Power scaling halus (1.30)
	var base_tb: float = 85.0 * pow(float(wave) / 5.0, 1.30)
	
	# Variasi terkontrol deterministik (+- 6%) berbasis hash
	var pseudo_rand: float = _pseudo_random_range(wave, seed_val, -0.06, 0.06)
	return int(floor(base_tb * (1.0 + pseudo_rand)))


func generate_wave(wave: int, seed_val: int = 12345) -> Dictionary:
	var budget: int = calculate_threat_budget(wave, seed_val)
	var enemies: Dictionary = {
		"MINION": 0,
		"RAIDER": 0,
		"BRUTE": 0,
		"FLYER": 0,
		"SIEGE": 0,
		"BOSS": 0
	}
	
	var remaining: int = budget
	
	# Boss wave (tiap kelipatan 10 wave)
	if wave % 10 == 0:
		var boss_count: int = wave / 10
		var boss_cost: int = 100 + (wave - 10) * 8
		enemies["BOSS"] = boss_count
		remaining = maxi(0, remaining - (boss_count * boss_cost))
		
	# Siege engine (mulai wave 12+)
	if wave >= 12 and remaining >= 40:
		var siege_share: int = int(floor(float(remaining) * 0.20))
		var num_siege: int = siege_share / 40
		enemies["SIEGE"] = num_siege
		remaining -= num_siege * 40
		
	# Flyer (mulai wave 6+)
	if wave >= 6 and remaining >= 24:
		var flyer_share: int = int(floor(float(remaining) * 0.25))
		var num_flyers: int = flyer_share / 12
		enemies["FLYER"] = num_flyers
		remaining -= num_flyers * 12
		
	# Brute (mulai wave 6+)
	if wave >= 6 and remaining >= 32:
		var brute_share: int = int(floor(float(remaining) * 0.30))
		var num_brutes: int = brute_share / 16
		enemies["BRUTE"] = num_brutes
		remaining -= num_brutes * 16
		
	# Raider (mulai wave 3+)
	if wave >= 3 and remaining >= 12:
		var raider_share: int = int(floor(float(remaining) * 0.50))
		var num_raiders: int = raider_share / 6
		enemies["RAIDER"] = num_raiders
		remaining -= num_raiders * 6
		
	# Minion (sisa budget)
	var minions: int = remaining / 2
	enemies["MINION"] = minions
	
	return {
		"wave": wave,
		"threat_budget": budget,
		"enemies": enemies
	}


func _pseudo_random_range(wave: int, seed_val: int, min_val: float, max_val: float) -> float:
	# Hash deterministik murni tanpa memanggil modul global Random
	var hash_val: int = (wave * 374761393 + seed_val * 668265263) ^ 0x5bf03635
	hash_val = (hash_val ^ (hash_val >> 13)) * 1274126177
	var normalized: float = float(abs(hash_val % 10000)) / 10000.0
	return min_val + normalized * (max_val - min_val)


# ==============================================================================
# PHASE 8D — AUTHORITATIVE WAVE, THREAT BUDGET, HIDDEN STAGE, LANE & ARRIVAL API
# ==============================================================================

## Memeriksa apakah nomor wave berada dalam rentang progresi MVP 1..100 (Wave 101 ditolak).
static func is_valid_mvp_wave(wave: int) -> bool:
	return wave >= MIN_WAVE_NUMBER and wave <= MAX_WAVE_NUMBER


## Boss Wave terkunci setiap kelipatan 10 dalam rentang MVP (10, 20, ..., 100).
static func is_boss_wave(wave: int) -> bool:
	return is_valid_mvp_wave(wave) and (wave % BOSS_WAVE_INTERVAL == 0)


## SINGLE SOURCE OF TRUTH Threat Budget Phase 8D:
## ThreatBudget = ceil(WaveNumber / 5) * 200
## Wave 1-5 = 200, Wave 6-10 = 400, ..., Wave 50 = 2000, Wave 96-100 = 4000.
## Mengembalikan 0.0 untuk nomor wave di luar rentang MVP 1..100.
static func calculate_phase8_threat_budget(wave: int) -> float:
	if not is_valid_mvp_wave(wave):
		return 0.0
	var tier: int = int(ceil(float(wave) / float(THREAT_TIER_WAVE_SPAN)))
	return float(tier) * THREAT_TIER_STEP


## Lookup Hidden Stage internal (1..10) untuk wave 1..100.
## Stage bersifat internal dan TIDAK boleh ditampilkan ke player.
static func get_hidden_stage_number(wave: int) -> int:
	return ProgressionStageDataScript.calculate_stage_number_for_wave(wave)


static func get_hidden_stage_id(wave: int) -> String:
	var s_num: int = get_hidden_stage_number(wave)
	if s_num < ProgressionStageDataScript.MIN_STAGE_NUMBER:
		return ""
	return ProgressionStageDataScript.make_internal_stage_id(s_num)


## Konfigurasi data-driven default Phase 8D (mudah diubah pada tahap balancing tanpa ubah CombatEngine).
static func get_default_phase8d_config() -> Dictionary:
	var families_copy: Array = []
	for fam in MonsterTaxonomyScript.ACTIVE_FAMILIES:
		families_copy.append(fam)
	return {
		"active_families": families_copy,
		"boss_wave_family": MonsterTaxonomyScript.FAMILY_SKELETON,
		"boss_wave_boss_id": Phase8BMonsterCatalogScript.ID_BOSS_DULLAHAN,
		"boss_spawn_threshold_ratio": DEFAULT_BOSS_SPAWN_THRESHOLD_RATIO,
		"wave_family_overrides": {}, # Optional data-driven map {wave_number -> family_id}
		"stage_family_pools": {},    # Optional data-driven map {stage_number -> Array[String]}
		"lane_weights": {
			EnemyGroupScript.LANE_LEFT: 1.0,
			EnemyGroupScript.LANE_CENTER: 1.0,
			EnemyGroupScript.LANE_RIGHT: 1.0
		},
		"lane_weight_jitter": 0.35,  # Variasi deterministik berbobot antar-seed (0.0 = bobot statis)
		"days_until_arrival": DEFAULT_DAYS_UNTIL_ARRIVAL,
		"base_approach_distance": DEFAULT_APPROACH_DISTANCE,
		"elite_arrival_delay_ticks": 1,
		"lane_stagger_max_ticks": 1,
		"boss_lane_mode": "SEEDED",  # "SEEDED" | "LEFT" | "CENTER" | "RIGHT"
		"boss_approach_distance": DEFAULT_APPROACH_DISTANCE
	}


static func _merge_config(custom_config: Dictionary) -> Dictionary:
	var cfg: Dictionary = get_default_phase8d_config()
	for k in custom_config:
		if k == "lane_weights" and custom_config[k] is Dictionary:
			var merged_w: Dictionary = (cfg["lane_weights"] as Dictionary).duplicate(true)
			for lk in custom_config[k]:
				merged_w[str(lk).strip_edges().to_upper()] = float(custom_config[k][lk])
			cfg["lane_weights"] = merged_w
		elif custom_config[k] is Dictionary:
			cfg[k] = (custom_config[k] as Dictionary).duplicate(true)
		elif custom_config[k] is Array:
			cfg[k] = (custom_config[k] as Array).duplicate(true)
		else:
			cfg[k] = custom_config[k]
	return cfg


static func _make_deterministic_rng(wave: int, seed_val: int, salt: String = "") -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	var seed_str: String = "phase8d|%d|%d|%s" % [wave, seed_val, salt]
	rng.seed = abs(seed_str.hash()) + 31
	return rng


## Memilih SATU monster family aktif untuk wave tertentu secara deterministik dan data-driven.
## - Boss Wave (kelipatan 10): selalu menggunakan family Boss (`skeleton` untuk Dullahan).
## - Regular Wave: hanya memilih dari family aktif Phase 8B (Dragon tetap disabled).
func select_wave_family(wave: int, seed_val: int = 12345, config: Dictionary = {}) -> String:
	if not is_valid_mvp_wave(wave):
		return ""
	var cfg: Dictionary = _merge_config(config)

	if is_boss_wave(wave):
		var boss_fam: String = str(cfg.get("boss_wave_family", MonsterTaxonomyScript.FAMILY_SKELETON)).strip_edges().to_lower()
		return boss_fam if MonsterTaxonomyScript.is_active_family(boss_fam) else MonsterTaxonomyScript.FAMILY_SKELETON

	# 1. Explicit per-wave override (jika dikonfigurasi)
	var overrides: Dictionary = cfg.get("wave_family_overrides", {})
	if overrides.has(wave):
		var ov_fam: String = str(overrides[wave]).strip_edges().to_lower()
		if MonsterTaxonomyScript.is_active_family(ov_fam):
			return ov_fam
	var wave_key: String = str(wave)
	if overrides.has(wave_key):
		var ov_fam_s: String = str(overrides[wave_key]).strip_edges().to_lower()
		if MonsterTaxonomyScript.is_active_family(ov_fam_s):
			return ov_fam_s

	# 2. Optional per-stage family pool (internal metadata) atau default active_families
	var stage_num: int = get_hidden_stage_number(wave)
	var stage_pools: Dictionary = cfg.get("stage_family_pools", {})
	var raw_pool: Array = []
	if stage_pools.has(stage_num) and stage_pools[stage_num] is Array:
		raw_pool = stage_pools[stage_num] as Array
	elif stage_pools.has(str(stage_num)) and stage_pools[str(stage_num)] is Array:
		raw_pool = stage_pools[str(stage_num)] as Array
	elif cfg.get("active_families", null) is Array:
		raw_pool = cfg["active_families"] as Array

	var valid_pool: Array[String] = []
	var seen: Dictionary = {}
	for raw_f in raw_pool:
		var fam: String = str(raw_f).strip_edges().to_lower()
		if MonsterTaxonomyScript.is_active_family(fam) and not seen.has(fam):
			seen[fam] = true
			valid_pool.append(fam)

	if valid_pool.is_empty():
		for fam in MonsterTaxonomyScript.ACTIVE_FAMILIES:
			valid_pool.append(fam)

	var rng: RandomNumberGenerator = _make_deterministic_rng(wave, seed_val, "family")
	var idx: int = rng.randi_range(0, valid_pool.size() - 1)
	return valid_pool[idx]


## Mendistribusikan jumlah integer unit ke 3 lane sah (LEFT / CENTER / RIGHT) secara deterministik.
## Menjamin konservasi jumlah tepat (`LEFT + CENTER + RIGHT == total_count`) dan nol unit fraksional.
func distribute_count_across_lanes_deterministic(
	total_count: int,
	wave: int,
	seed_val: int = 12345,
	salt: String = "",
	config: Dictionary = {}
) -> Dictionary:
	var dist: Dictionary = {
		EnemyGroupScript.LANE_LEFT: 0,
		EnemyGroupScript.LANE_CENTER: 0,
		EnemyGroupScript.LANE_RIGHT: 0
	}
	if total_count <= 0:
		return dist

	var cfg: Dictionary = _merge_config(config)
	var base_w: Dictionary = cfg.get("lane_weights", {})
	var jitter: float = clampf(float(cfg.get("lane_weight_jitter", 0.35)), 0.0, 0.90)
	var rng: RandomNumberGenerator = _make_deterministic_rng(wave, seed_val, "lane_%s_%d" % [salt, total_count])

	var weights: Array[float] = []
	var w_sum: float = 0.0
	for lane_id in VALID_LANES:
		var bw: float = maxf(0.05, float(base_w.get(lane_id, 1.0)))
		var factor: float = 1.0 + (rng.randf_range(-jitter, jitter) if jitter > 0.0 else 0.0)
		var eff_w: float = maxf(0.05, bw * factor)
		weights.append(eff_w)
		w_sum += eff_w

	if total_count == 1:
		var r1: float = rng.randf() * w_sum
		if r1 < weights[0]:
			dist[EnemyGroupScript.LANE_LEFT] = 1
		elif r1 < weights[0] + weights[1]:
			dist[EnemyGroupScript.LANE_CENTER] = 1
		else:
			dist[EnemyGroupScript.LANE_RIGHT] = 1
		return dist

	var p_left: float = weights[0] / w_sum
	var p_center_cum: float = (weights[0] + weights[1]) / w_sum
	for _i in range(total_count):
		var r: float = rng.randf()
		if r < p_left:
			dist[EnemyGroupScript.LANE_LEFT] = int(dist[EnemyGroupScript.LANE_LEFT]) + 1
		elif r < p_center_cum:
			dist[EnemyGroupScript.LANE_CENTER] = int(dist[EnemyGroupScript.LANE_CENTER]) + 1
		else:
			dist[EnemyGroupScript.LANE_RIGHT] = int(dist[EnemyGroupScript.LANE_RIGHT]) + 1
	return dist


## Menghasilkan WaveContentData otoritatif Phase 8D untuk Wave 1..100:
## - Threat Budget: `ceil(wave / 5) * 200` (regular monsters)
## - 1 wave = 1 monster family aktif (tanpa Dragon)
## - 90% Basic : 10% Elite menggunakan allocator Phase 8B berbasis TC (tanpa allocator kedua)
## - Boss Wave setiap kelipatan 10 dengan Dullahan DI LUAR Threat Budget & delayed trigger <= 50%
## - Hidden Stage internal (Stage 1..10) tersimpan sebagai internal metadata (tidak player-facing)
## - Lane distribution (LEFT/CENTER/RIGHT) & arrival timing terpisah dari wave creation
func generate_phase8_wave(
	wave: int,
	seed_val: int = 12345,
	registry = null,
	config: Dictionary = {}
) -> WaveContentDataScript:
	if not is_valid_mvp_wave(wave):
		return null

	var cfg: Dictionary = _merge_config(config)
	var reg: ContentRegistryScript = registry as ContentRegistryScript if registry is ContentRegistryScript else Phase8BMonsterCatalogScript.create_populated_registry()

	var threat_budget: float = calculate_phase8_threat_budget(wave)
	var family_id: String = select_wave_family(wave, seed_val, cfg)
	var boss_wave: bool = is_boss_wave(wave)
	var stage_num: int = get_hidden_stage_number(wave)
	var stage_id: String = get_hidden_stage_id(wave)

	# Reuse Phase 8B single authoritative 90/10 TC allocator (NO duplicate allocator)
	var alloc: Dictionary = Phase8BMonsterCatalogScript.allocate_family_wave_composition(reg, family_id, threat_budget)
	if not bool(alloc.get("success", false)):
		return null

	var basic_id: String = str(alloc.get("basic_enemy_id", ""))
	var basic_count: int = int(alloc.get("basic_count", 0))
	var elite_id: String = str(alloc.get("elite_enemy_id", ""))
	var elite_count: int = int(alloc.get("elite_count", 0))
	var basic_enemy: EnemyContentDataScript = reg.get_enemy(basic_id)
	var elite_enemy: EnemyContentDataScript = reg.get_enemy(elite_id) if not elite_id.is_empty() else null

	var base_approach: int = maxi(1, int(cfg.get("base_approach_distance", DEFAULT_APPROACH_DISTANCE)))
	var elite_delay: int = maxi(0, int(cfg.get("elite_arrival_delay_ticks", 1)))
	var stagger_max: int = maxi(0, int(cfg.get("lane_stagger_max_ticks", 1)))
	var days_until: int = maxi(0, int(cfg.get("days_until_arrival", DEFAULT_DAYS_UNTIL_ARRIVAL)))

	# Deterministic lane stagger schedule (dipisahkan dari wave creation untuk runtime arrival)
	var arrival_rng: RandomNumberGenerator = _make_deterministic_rng(wave, seed_val, "arrival_schedule")
	var lane_schedule: Dictionary = {}
	for lane_id in VALID_LANES:
		var lane_stagger: int = arrival_rng.randi_range(0, stagger_max) if stagger_max > 0 else 0
		lane_schedule[lane_id] = {
			"approach_distance": base_approach,
			"basic_arrival_delay_ticks": lane_stagger,
			"elite_arrival_delay_ticks": lane_stagger + elite_delay
		}

	var basic_lanes: Dictionary = distribute_count_across_lanes_deterministic(basic_count, wave, seed_val, "basic_%s" % family_id, cfg)
	var elite_lanes: Dictionary = distribute_count_across_lanes_deterministic(elite_count, wave, seed_val, "elite_%s" % family_id, cfg)

	var composition: Array[Dictionary] = []
	var lane_unit_totals: Dictionary = {
		EnemyGroupScript.LANE_LEFT: 0,
		EnemyGroupScript.LANE_CENTER: 0,
		EnemyGroupScript.LANE_RIGHT: 0
	}
	var lane_threat_totals: Dictionary = {
		EnemyGroupScript.LANE_LEFT: 0.0,
		EnemyGroupScript.LANE_CENTER: 0.0,
		EnemyGroupScript.LANE_RIGHT: 0.0
	}

	var basic_tc: float = basic_enemy.threat_cost if basic_enemy != null else 0.0
	var elite_tc: float = elite_enemy.threat_cost if elite_enemy != null else 0.0

	for lane_id in VALID_LANES:
		var b_qty: int = int(basic_lanes.get(lane_id, 0))
		if b_qty > 0 and not basic_id.is_empty():
			var b_delay: int = int((lane_schedule[lane_id] as Dictionary).get("basic_arrival_delay_ticks", 0))
			composition.append({
				"enemy_id": basic_id,
				"count": b_qty,
				"lane_hint": lane_id,
				"approach_distance": base_approach,
				"arrival_delay_ticks": b_delay
			})
			lane_unit_totals[lane_id] = int(lane_unit_totals[lane_id]) + b_qty
			lane_threat_totals[lane_id] = float(lane_threat_totals[lane_id]) + float(b_qty) * basic_tc

	for lane_id in VALID_LANES:
		var e_qty: int = int(elite_lanes.get(lane_id, 0))
		if e_qty > 0 and not elite_id.is_empty():
			var e_delay: int = int((lane_schedule[lane_id] as Dictionary).get("elite_arrival_delay_ticks", elite_delay))
			composition.append({
				"enemy_id": elite_id,
				"count": e_qty,
				"lane_hint": lane_id,
				"approach_distance": base_approach,
				"arrival_delay_ticks": e_delay
			})
			lane_unit_totals[lane_id] = int(lane_unit_totals[lane_id]) + e_qty
			lane_threat_totals[lane_id] = float(lane_threat_totals[lane_id]) + float(e_qty) * elite_tc

	var boss_ref: String = ""
	var boss_count: int = 0
	var boss_lane: String = EnemyGroupScript.LANE_CENTER
	var boss_threshold_ratio: float = clampf(float(cfg.get("boss_spawn_threshold_ratio", DEFAULT_BOSS_SPAWN_THRESHOLD_RATIO)), 0.05, 1.0)
	if boss_wave:
		boss_ref = str(cfg.get("boss_wave_boss_id", Phase8BMonsterCatalogScript.ID_BOSS_DULLAHAN))
		boss_count = 1
		var b_mode: String = str(cfg.get("boss_lane_mode", "SEEDED")).strip_edges().to_upper()
		if EnemyGroupScript.is_valid_lane(b_mode):
			boss_lane = b_mode
		else:
			var b_rng: RandomNumberGenerator = _make_deterministic_rng(wave, seed_val, "boss_lane")
			boss_lane = VALID_LANES[b_rng.randi_range(0, VALID_LANES.size() - 1)]

	var traits: Array[String] = ["%s_FAMILY" % family_id.to_upper()]
	if boss_wave:
		traits.append("BOSS_WAVE")
		traits.append("DELAYED_BOSS_SPAWN")

	var diff_label: String = "STANDARD"
	if boss_wave:
		diff_label = "BOSS"
	elif threat_budget >= 2000.0:
		diff_label = "EXTREME"
	elif threat_budget >= 800.0:
		diff_label = "HIGH"
	elif threat_budget >= 400.0:
		diff_label = "MODERATE"

	# Player-facing preview_metadata TIDAK PERNAH berisi nama/nomor Stage!
	var preview_meta: Dictionary = {
		"difficulty_label": diff_label,
		"notes": "Wave %d (%s family)" % [wave, family_id.capitalize()]
	}

	var total_used_threat: float = float(alloc.get("total_threat_used", 0.0))
	var remainder_threat: float = float(alloc.get("remainder_threat", 0.0))

	var meta: Dictionary = {
		"phase": "8D",
		"seed": seed_val,
		"is_boss_wave": boss_wave,
		"boss_outside_threat_budget": boss_wave,
		"boss_spawn_threshold_ratio": boss_threshold_ratio,
		"boss_spawn_threshold_threat": threat_budget * boss_threshold_ratio,
		"boss_lane": boss_lane if boss_wave else "",
		"boss_approach_distance": maxi(1, int(cfg.get("boss_approach_distance", base_approach))),
		"basic_enemy_id": basic_id,
		"basic_count": basic_count,
		"basic_allocation": float(alloc.get("basic_allocation", threat_budget * 0.90)),
		"basic_threat_used": float(alloc.get("basic_threat_used", 0.0)),
		"elite_enemy_id": elite_id,
		"elite_count": elite_count,
		"elite_allocation": float(alloc.get("elite_allocation", threat_budget * 0.10)),
		"elite_threat_used": float(alloc.get("elite_threat_used", 0.0)),
		"used_threat": total_used_threat,
		"remainder_threat": remainder_threat,
		"lane_distribution": lane_unit_totals,
		"lane_threat_distribution": lane_threat_totals,
		# Internal hidden stage metadata ONLY — tidak diekspos ke player UI
		"internal_stage_id": stage_id,
		"internal_stage_number": stage_num,
		"is_stage_hidden_from_player": true
	}

	return WaveContentDataScript.new(
		"wave.wave_%03d" % wave,
		wave,
		{
			"days_until_arrival": days_until,
			"arrival_day": 0,
			"approach_distance": base_approach,
			"lane_schedule": lane_schedule
		},
		composition,
		boss_ref,
		boss_count,
		threat_budget,
		traits,
		{
			"gold_multiplier": 1.0,
			"bonus_gold": 0,
			"bonus_basic_material": 0,
			"bonus_rare_material": 0
		},
		preview_meta,
		meta,
		family_id
	)


## Membangun payload runtime pertempuran nyata dari WaveContentData + ContentRegistry.
## - Seluruh EnemyGroup regular dibuat di North Approach (OUTER_FIELD, tactical_zone = 0),
##   TIDAK pernah spawn langsung di player defense zone (1..6).
## - Boss (jika Boss Wave) diletakkan sebagai `pending_boss` (TIDAK ada di `enemy_groups` awal),
##   dan akan dipicu oleh CombatEngine saat remaining regular threat <= 50% initial Threat Budget.
## - `used_threat` dan `remaining_threat` dihitung langsung dari actual live regular monster TC.
func build_battle_runtime_context(
	wave_content: WaveContentDataScript,
	registry = null,
	seed_val: int = 12345,
	config: Dictionary = {}
) -> Dictionary:
	if wave_content == null:
		return {"success": false, "reason": "NULL_WAVE_CONTENT", "enemy_groups": []}

	var reg: ContentRegistryScript = registry as ContentRegistryScript if registry is ContentRegistryScript else Phase8BMonsterCatalogScript.create_populated_registry()
	var cfg: Dictionary = _merge_config(config)

	var groups: Array = []
	var lane_totals: Dictionary = {
		EnemyGroupScript.LANE_LEFT: 0,
		EnemyGroupScript.LANE_CENTER: 0,
		EnemyGroupScript.LANE_RIGHT: 0
	}
	var basic_total: int = 0
	var elite_total: int = 0
	var default_approach: int = maxi(1, int(wave_content.arrival_timing.get("approach_distance", cfg.get("base_approach_distance", DEFAULT_APPROACH_DISTANCE))))

	for i in range(wave_content.enemy_composition.size()):
		var entry: Dictionary = wave_content.enemy_composition[i]
		var eid: String = str(entry.get("enemy_id", ""))
		var qty: int = int(entry.get("count", 0))
		if qty <= 0 or eid.is_empty():
			continue
		var enemy_data: EnemyContentDataScript = reg.get_enemy(eid)
		if enemy_data == null:
			continue

		var lane_id: String = str(entry.get("lane_hint", "")).strip_edges().to_upper()
		if not EnemyGroupScript.is_valid_lane(lane_id):
			lane_id = EnemyGroupScript.LANE_CENTER

		var app_dist: int = maxi(1, int(entry.get("approach_distance", default_approach)))
		var delay_ticks: int = maxi(0, int(entry.get("arrival_delay_ticks", 0)))
		var slug: String = eid.replace(".", "_")
		var gid: String = "p8d_w%03d_%s_%s_%d" % [wave_content.wave_number, slug, lane_id.to_lower(), i]
		var eg: EnemyGroupScript = EnemyGroupScript.from_enemy_content(
			gid,
			enemy_data,
			qty,
			BattlefieldZoneScript.ZONE_OUTER_FIELD,
			lane_id,
			app_dist,
			delay_ticks
		)
		if eg != null:
			groups.append(eg)
			lane_totals[lane_id] = int(lane_totals[lane_id]) + qty
			if eg.monster_class == MonsterTaxonomyScript.CLASS_ELITE:
				elite_total += qty
			else:
				basic_total += qty

	var used_threat: float = 0.0
	for g in groups:
		if g is EnemyGroupScript:
			used_threat += (g as EnemyGroupScript).get_remaining_threat()

	var pending_boss: BossContentDataScript = null
	var boss_lane: String = str(wave_content.metadata.get("boss_lane", EnemyGroupScript.LANE_CENTER)).strip_edges().to_upper()
	if not EnemyGroupScript.is_valid_lane(boss_lane):
		boss_lane = EnemyGroupScript.LANE_CENTER
	var boss_approach: int = maxi(1, int(wave_content.metadata.get("boss_approach_distance", default_approach)))
	var threshold_ratio: float = clampf(float(wave_content.metadata.get("boss_spawn_threshold_ratio", DEFAULT_BOSS_SPAWN_THRESHOLD_RATIO)), 0.05, 1.0)

	if wave_content.has_boss():
		pending_boss = reg.get_boss(wave_content.boss_ref)

	var remainder_threat: float = maxf(0.0, wave_content.threat_budget - used_threat)

	return {
		"success": true,
		"wave_number": wave_content.wave_number,
		"wave_id": wave_content.wave_id,
		"family_id": wave_content.family_id,
		"seed": int(wave_content.metadata.get("seed", seed_val)),
		"enemy_groups": groups,
		"pending_boss": pending_boss,
		"boss_spawned": false,
		"boss_status": "PENDING" if pending_boss != null else "NONE",
		"boss_lane": boss_lane,
		"boss_approach_distance": boss_approach,
		"initial_threat_budget": wave_content.threat_budget,
		"used_threat": used_threat,
		"remaining_threat": used_threat,
		"remainder_threat": remainder_threat,
		"boss_spawn_threshold_ratio": threshold_ratio,
		"boss_spawn_threshold_threat": wave_content.threat_budget * threshold_ratio,
		"basic_count": basic_total,
		"elite_count": elite_total,
		"lane_distribution": lane_totals,
		"arrival_timing": wave_content.arrival_timing.duplicate(true),
		"internal_stage_id": str(wave_content.metadata.get("internal_stage_id", get_hidden_stage_id(wave_content.wave_number))),
		"internal_stage_number": int(wave_content.metadata.get("internal_stage_number", get_hidden_stage_number(wave_content.wave_number)))
	}


## Mendaftarkan katalog monster Phase 8B (jika belum), Wave 1..100 (opsional),
## dan 10 Hidden Stage internal (Stage 1..10) ke ContentRegistry secara deterministik.
func populate_phase8d_registry(
	registry: ContentRegistryScript,
	seed_val: int = 12345,
	config: Dictionary = {},
	include_all_100_waves: bool = true
) -> Dictionary:
	if registry == null:
		return {"success": false, "errors": ["NULL_REGISTRY"]}

	var errors: Array[String] = []
	if registry.get_all_enemy_ids().is_empty() and registry.get_all_boss_ids().is_empty():
		var cat_res: Dictionary = Phase8BMonsterCatalogScript.register_all(registry)
		if not bool(cat_res.get("success", false)):
			for err in cat_res.get("errors", []):
				errors.append("CATALOG:%s" % str(err))

	var waves_registered: int = 0
	if include_all_100_waves:
		for w in range(MIN_WAVE_NUMBER, MAX_WAVE_NUMBER + 1):
			if registry.get_wave_by_number(w) != null:
				continue
			var w_data: WaveContentDataScript = generate_phase8_wave(w, seed_val, registry, config)
			if w_data == null:
				errors.append("GENERATE_WAVE_FAILED:%d" % w)
				continue
			var w_res: Dictionary = registry.register_wave(w_data, true)
			if bool(w_res.get("success", false)):
				waves_registered += 1
			else:
				errors.append("REGISTER_WAVE_%d:%s" % [w, str(w_res.get("reason", "UNKNOWN"))])

	var stages_res: Dictionary = ProgressionStageDataScript.register_default_hidden_stages(registry, true)
	if not bool(stages_res.get("success", false)):
		for err in stages_res.get("errors", []):
			errors.append("STAGE:%s" % str(err))

	var validation: Dictionary = registry.validate_all(include_all_100_waves)
	if not bool(validation.get("valid", false)):
		for err in validation.get("errors", []):
			errors.append("VALIDATE:%s" % str(err))

	return {
		"success": errors.is_empty(),
		"errors": errors,
		"waves_registered": waves_registered,
		"stages_registered": int(stages_res.get("registered_count", 0)),
		"validation": validation
	}
