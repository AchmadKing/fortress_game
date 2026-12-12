class_name CombatEngine
extends RefCounted

## CombatEngine
## Engine kalkulasi pertempuran headless deterministik multi-fase (Phase 1 - 5).
## Mematuhi 4 perbaikan wajib:
## 1. Aggregate equipment quantity & ownership (jumlah equipment membatasi benefit tier).
## 2. Equipment loss & damage deterministik pasca-korban (casualties).
## 3. Hero survival/death deterministik (bukan otomatis semua mati saat benteng runtuh).
## 4. Full determinism berbasis seed.

const PopulationModelScript = preload("res://scripts/domain/model/population_model.gd")
const FortressModelScript = preload("res://scripts/domain/model/fortress_model.gd")
const HeroModelScript = preload("res://scripts/domain/model/hero_model.gd")
const EquipmentModelScript = preload("res://scripts/domain/model/equipment_model.gd")
const BattlefieldZoneScript = preload("res://scripts/domain/model/battlefield_zone.gd")
const EnemyGroupScript = preload("res://scripts/domain/model/enemy_group.gd")
const MonsterEntityScript = preload("res://scripts/domain/model/monster_entity.gd")
const EnemyArchetypeScript = preload("res://scripts/domain/model/enemy_archetype.gd")
const DeploymentCompositionScript = preload("res://scripts/domain/model/deployment_composition.gd")
const CommanderCommandScript = preload("res://scripts/domain/command/commander_command.gd")
const MonsterTaxonomyScript = preload("res://scripts/domain/content/monster_taxonomy.gd")
const BossContentDataScript = preload("res://scripts/domain/content/boss_content_data.gd")
const Phase8BMonsterCatalogScript = preload("res://scripts/domain/content/phase8b_monster_catalog.gd")

# Phase 8E: Defensive Mitigation Scaling Constant (selaras konvensi hiperbolik armor benteng / hero def_factor)
const ENEMY_DEFENSE_MITIGATION_K: float = 100.0

# Phase 6B: Canonical Simulation Speed Constants
const SPEED_1X: float = 1.0
const SPEED_2X: float = 2.0
const SPEED_4X: float = 4.0
const VALID_SPEEDS: Array[float] = [SPEED_1X, SPEED_2X, SPEED_4X]

# Phase 6E: Canonical Casualty Pressure Threshold
const CASUALTY_PRESSURE_THRESHOLD: int = 50

# Phase 7B: Canonical Gold Loot Multiplier & Provisional Reward Parameters
const GOLD_LOOT_MULTIPLIER: float = 1.30
const PROVISIONAL_CORE_PER_BOSS: int = 2
const PROVISIONAL_CORE_PER_SIEGE: int = 1
const PROVISIONAL_CORE_PER_TANK: int = 1
const PROVISIONAL_MATERIAL_DROP_RATE: float = 0.50


static func is_valid_speed(speed: float) -> bool:
	return is_equal_approx(speed, SPEED_1X) or is_equal_approx(speed, SPEED_2X) or is_equal_approx(speed, SPEED_4X)


## Menjalankan 1 tick simulasi taktis headless deterministik (Phase 6B & 6E).
## Jika battle_context kosong, berlaku sebagai clock-only advance murni.
## Jika battle_context diberikan, menjalankan kalkulasi tekanan, pergerakan, kerusakan benteng, dan korban.
func step_simulation_tick(current_tick: int, battle_context: Dictionary = {}) -> Dictionary:
	assert(current_tick >= 0, "current_tick tidak boleh negatif")
	var next_tick: int = current_tick + 1

	if battle_context.is_empty():
		return {
			"tick": next_tick,
			"events": []
		}

	# M3: Individual MonsterEntity sebagai Single Source of Truth combat
	if battle_context.has("monster_entities"):
		return step_individual_simulation_tick(current_tick, battle_context)

	var enemy_groups: Array = battle_context.get("enemy_groups", [])
	var deployments: Array = battle_context.get("deployments", [])
	var party_heroes: Array = battle_context.get("party_heroes", [])
	var fortress: FortressModel = battle_context.get("fortress", null)
	var commander_intents: Dictionary = battle_context.get("commander_intents", {})
	var accumulated_pressure: Dictionary = battle_context.get("accumulated_pressure", {}).duplicate(true)
	var battle_seed: int = int(battle_context.get("battle_seed", 42))
	var party_zone: String = str(battle_context.get("party_zone", BattlefieldZoneScript.ZONE_GATE)).to_upper().strip_edges()
	var party_tactical_zone: int = int(battle_context.get("party_tactical_zone", 0))
	if party_tactical_zone < 1 or party_tactical_zone > 6:
		party_tactical_zone = _canonical_zone_to_tactical_zone(party_zone)

	var events: Array[Dictionary] = []
	var zone_pressure: Dictionary = {}
	var casualties: Dictionary = {}
	var wall_damage_this_tick: int = 0

	# 1. Pergerakan Musuh Berdasarkan Lane Persisten & Prioritas (Player Unit -> Wall)
	# Aturan:
	# - Musuh di North Approach (tactical_zone == 0 / OUTER_FIELD) mendekat dulu sebelum masuk Zone 1..3 sesuai lane.
	# - Jika ada player unit hidup di defensive zone (1..6) tempat musuh berada -> ENGAGE (berhenti maju).
	# - Jika TIDAK ada player unit hidup di zone tersebut -> terus maju pada lane yang sama menuju Wall.
	# - Tidak ada teleport antar-lane (LEFT -> 1 -> 4 -> Wall, CENTER -> 2 -> 5 -> Wall, RIGHT -> 3 -> 6 -> Wall).
	for g in enemy_groups:
		if g is EnemyGroup:
			var eg: EnemyGroup = g as EnemyGroup
			if not eg.is_defeated():
				# Phase 8D Arrival Timing: grup di North Approach menunggu arrival_delay_ticks sebelum mulai maju
				if (eg.current_zone == BattlefieldZoneScript.ZONE_OUTER_FIELD or eg.tactical_zone == 0) and eg.arrival_delay_ticks > 0:
					eg.arrival_delay_ticks -= 1
					events.append({
						"type": "ENEMY_ARRIVAL_PENDING",
						"group_id": eg.group_id,
						"lane": eg.lane,
						"arrival_delay_ticks": eg.arrival_delay_ticks,
						"tick": next_tick
					})
					continue

				var engaged_in_zone: bool = eg.tactical_zone >= 1 and _has_living_defender_in_tactical_zone(
					eg.tactical_zone, deployments, party_heroes, party_tactical_zone
				)
				if engaged_in_zone:
					continue

				eg.ticks_until_advance -= 1
				if eg.ticks_until_advance <= 0:
					eg.ticks_until_advance = maxi(1, eg.move_speed_ticks)
					var curr_z: String = eg.current_zone
					var curr_tz: int = eg.tactical_zone

					if curr_z == BattlefieldZoneScript.ZONE_OUTER_FIELD or curr_tz == 0:
						if eg.approach_distance > 0:
							eg.approach_distance -= 1
							events.append({
								"type": "ENEMY_APPROACH",
								"group_id": eg.group_id,
								"lane": eg.lane,
								"approach_distance": eg.approach_distance,
								"tick": next_tick
							})
						else:
							var front_z: String = eg.get_front_zone_for_lane()
							var front_tz: int = eg.get_front_tactical_zone_for_lane()
							eg.current_zone = front_z
							eg.tactical_zone = front_tz
							eg.at_wall = false
							events.append({
								"type": "ENEMY_ADVANCE",
								"group_id": eg.group_id,
								"lane": eg.lane,
								"from": curr_z,
								"to": front_z,
								"tactical_zone": front_tz,
								"tick": next_tick
							})
					elif curr_tz in [1, 2, 3]:
						var rear_z: String = eg.get_rear_zone_for_lane()
						var rear_tz: int = eg.get_rear_tactical_zone_for_lane()
						eg.current_zone = rear_z
						eg.tactical_zone = rear_tz
						eg.at_wall = true
						events.append({
							"type": "ENEMY_ADVANCE",
							"group_id": eg.group_id,
							"lane": eg.lane,
							"from": curr_z,
							"to": rear_z,
							"tactical_zone": rear_tz,
							"tick": next_tick
						})
					elif curr_tz in [4, 5, 6]:
						# Sudah mencapai zona belakang tepat di depan Wall pada lane masing-masing
						eg.at_wall = true

	# 2. Evaluasi Pertempuran, Intersepsi Player Unit, Korban & Kerusakan Wall per Defensive Zone (1..6)
	for tz in range(1, 7):
		var canonical_z: String = _tactical_zone_to_canonical_zone(tz)
		var living_in_tz: Array[EnemyGroup] = []
		var raw_enemy_press: int = 0
		for g in enemy_groups:
			if g is EnemyGroup:
				var eg: EnemyGroup = g as EnemyGroup
				if eg.tactical_zone == tz and not eg.is_defeated():
					living_in_tz.append(eg)
					raw_enemy_press += _calculate_single_group_pressure(eg)

		var heroes_in_this_tz: Array = []
		if party_tactical_zone == tz:
			for h in party_heroes:
				if h is HeroModel and (h as HeroModel).is_alive:
					heroes_in_this_tz.append(h)

		var deps_in_this_tz: Array = []
		for comp in deployments:
			if comp is DeploymentComposition:
				var dc: DeploymentComposition = comp as DeploymentComposition
				if dc.count > 0 and dc.tactical_zone == tz:
					deps_in_this_tz.append(dc)

		var def_power: Dictionary = _calculate_tactical_zone_defender_power(deps_in_this_tz, heroes_in_this_tz, canonical_z, commander_intents)
		var total_atk: float = float(def_power.get("total_atk", 0.0))
		var physical_atk: float = float(def_power.get("physical_atk", total_atk))
		var magic_atk: float = float(def_power.get("magic_atk", 0.0))
		var total_def: float = float(def_power.get("total_def", 0.0))
		var total_soldiers: int = int(def_power.get("total_soldiers", 0))
		var has_living_defenders: bool = (total_soldiers > 0) or (not heroes_in_this_tz.is_empty())

		# A. Defender menyerang musuh di defensive zone ini
		if total_atk > 0.0 and not living_in_tz.is_empty():
			var focus_target: String = ""
			for c_id in commander_intents:
				var intent_data: Dictionary = commander_intents[c_id]
				if intent_data.get("intent") in [CommanderCommandScript.TYPE_FOCUS_TARGET, "FOCUS"]:
					focus_target = str(intent_data.get("focus_target", "")).to_upper().strip_edges()
					break

			var primary_target: EnemyGroup = null
			if not focus_target.is_empty():
				# Phase 8E: Cocokkan content_id Phase 8 terlebih dahulu (case-insensitive) sebelum fallback legacy
				for eg in living_in_tz:
					if not eg.content_id.is_empty() and eg.content_id.to_upper().strip_edges() == focus_target:
						primary_target = eg
						break
				if primary_target == null:
					for eg in living_in_tz:
						if eg.enemy_type.to_upper().strip_edges() == focus_target \
							or eg.group_id.to_upper().strip_edges() == focus_target \
							or (focus_target == "BOSS" and (eg.is_boss or eg.monster_class == MonsterTaxonomyScript.CLASS_BOSS)):
							primary_target = eg
							break

			var phys_ratio: float = clampf(physical_atk / total_atk, 0.0, 1.0)
			var magic_ratio: float = clampf(magic_atk / total_atk, 0.0, 1.0)
			var dmg_pool: int = maxi(1, int(ceil(total_atk * 0.25)))
			if primary_target != null:
				_apply_tick_damage_to_group(primary_target, dmg_pool, battle_seed, next_tick, canonical_z, tz, events, enemy_groups, phys_ratio, magic_ratio)
			else:
				var share: int = maxi(1, dmg_pool / living_in_tz.size())
				for eg in living_in_tz:
					_apply_tick_damage_to_group(eg, share, battle_seed, next_tick, canonical_z, tz, events, enemy_groups, phys_ratio, magic_ratio)

		# Recalculate living enemy pressure after defender volley (memperhitungkan aura & Phase 2/Berserk)
		var surviving_press: int = 0
		var group_press_map: Dictionary = {}
		for eg in living_in_tz:
			if not eg.is_defeated():
				var g_press: int = _calculate_single_group_pressure_with_context(eg, enemy_groups)
				group_press_map[eg.group_id] = g_press
				surviving_press += g_press

		# B. Tekanan musuh terhadap player unit (jika ada) atau langsung ke WALL (jika rear zone 4..6 kosong)
		if surviving_press > 0:
			var absorbed: int = mini(surviving_press, int(floor(total_def * 0.40)))
			var net_press: int = maxi(0, surviving_press - absorbed)

			if has_living_defenders:
				# Blood Drain (Bloodwing Bat): heal HANYA dari damage aktual pasca-mitigasi yang dihasilkan grup ini sendiri
				if net_press > 0:
					for eg in living_in_tz:
						if not eg.is_defeated() and eg.blood_drain_ratio > 0.0:
							var my_press: int = int(group_press_map.get(eg.group_id, 0))
							if my_press > 0:
								var my_actual_dmg: int = net_press if my_press == surviving_press else int(floor(float(net_press) * (float(my_press) / float(maxi(1, surviving_press)))))
								var healed: int = eg.apply_blood_drain(my_actual_dmg)
								if healed > 0:
									events.append({
										"type": "BLOOD_DRAIN_HEAL",
										"group_id": eg.group_id,
										"target": "DEFENDER",
										"healed": healed,
										"actual_damage": my_actual_dmg,
										"tick": next_tick
									})
				# Enemy engages player unit in this zone (tidak memotong Wall selama di-intercept defender)
				if total_soldiers > 0 and net_press > 0:
					var acc_key: String = "ZONE_%d" % tz
					var curr_acc: int = int(accumulated_pressure.get(acc_key, accumulated_pressure.get(canonical_z, 0))) + net_press
					accumulated_pressure[acc_key] = curr_acc
					accumulated_pressure[canonical_z] = curr_acc

					for dep in deps_in_this_tz:
						if dep.count > 0:
							var cas_res: Dictionary = resolve_soldier_casualties(dep, int(accumulated_pressure.get(acc_key, 0)))
							if cas_res["casualties"] > 0:
								var r_type: String = str(cas_res["role"])
								var deaths_count: int = int(cas_res["casualties"])
								casualties[r_type] = int(casualties.get(r_type, 0)) + deaths_count
								accumulated_pressure[acc_key] = int(cas_res["remaining_pressure"])
								accumulated_pressure[canonical_z] = int(cas_res["remaining_pressure"])
								dep.count = maxi(0, dep.count - deaths_count)
								events.append({
									"type": "SOLDIER_CASUALTY",
									"role": r_type,
									"count": deaths_count,
									"zone": canonical_z,
									"tactical_zone": tz,
									"tick": next_tick
								})

				if not heroes_in_this_tz.is_empty() and net_press > 0:
					for h in heroes_in_this_tz:
						if h is HeroModel and (h as HeroModel).is_alive:
							var hero_obj: HeroModel = h as HeroModel
							hero_obj.add_fatigue(1)
							var died: bool = resolve_hero_danger(
								hero_obj,
								net_press,
								100,
								fortress != null and fortress.is_destroyed(),
								next_tick,
								battle_seed
							)
							if died:
								events.append({
									"type": "HERO_DEATH",
									"hero_id": hero_obj.hero_id,
									"zone": canonical_z,
									"tactical_zone": tz,
									"tick": next_tick
								})
			elif tz in [4, 5, 6] and fortress != null:
				# Tidak ada player unit di Rear Zone (4/5/6): musuh langsung menghantam WALL!
				var wall_raw: int = maxi(1, int(ceil(float(surviving_press) * 0.45)))
				var actual_wall_dmg: int = fortress.take_damage(wall_raw)
				# Sinkronkan telemetri struktural internal (hanya untuk Debug / backward compatibility)
				if canonical_z == BattlefieldZoneScript.ZONE_WALL and fortress.wall_hp > 0:
					fortress.damage_wall(mini(fortress.wall_hp, actual_wall_dmg))
				elif canonical_z == BattlefieldZoneScript.ZONE_GATE and fortress.gate_hp > 0:
					fortress.damage_gate(mini(fortress.gate_hp, actual_wall_dmg))

				if actual_wall_dmg > 0:
					wall_damage_this_tick += actual_wall_dmg
					events.append({
						"type": "WALL_DAMAGE",
						"target": "WALL",
						"damage": actual_wall_dmg,
						"tactical_zone": tz,
						"destroyed": fortress.is_destroyed(),
						"tick": next_tick
					})
					# Blood Drain saat mengenai Wall: heal HANYA dari porsi actual_wall_dmg yang dihasilkan grup ini sendiri
					for eg in living_in_tz:
						if not eg.is_defeated() and eg.blood_drain_ratio > 0.0:
							var my_press_w: int = int(group_press_map.get(eg.group_id, 0))
							if my_press_w > 0:
								var my_wall_dmg: int = actual_wall_dmg if my_press_w == surviving_press else int(floor(float(actual_wall_dmg) * (float(my_press_w) / float(maxi(1, surviving_press)))))
								var healed_w: int = eg.apply_blood_drain(my_wall_dmg)
								if healed_w > 0:
									events.append({
										"type": "BLOOD_DRAIN_HEAL",
										"group_id": eg.group_id,
										"target": "WALL",
										"healed": healed_w,
										"actual_damage": my_wall_dmg,
										"tick": next_tick
									})

	# 2B. Phase 8B Delayed Boss Spawn (remaining_threat <= initial_threat_budget * threshold, tepat 1x per battle)
	var boss_spawned_now: bool = false
	var boss_already_spawned: bool = bool(battle_context.get("boss_spawned", false))
	var pending_boss = battle_context.get("pending_boss", null)
	var initial_tb: float = float(battle_context.get("initial_threat_budget", 0.0))
	var spawn_threshold: float = float(battle_context.get("boss_spawn_threshold_ratio", 0.50))
	var remaining_threat: float = calculate_remaining_threat(enemy_groups)

	if pending_boss != null and should_trigger_boss_spawn(remaining_threat, initial_tb, spawn_threshold, boss_already_spawned):
		var boss_lane: String = str(battle_context.get("boss_lane", EnemyGroupScript.LANE_CENTER)).strip_edges().to_upper()
		if not EnemyGroupScript.is_valid_lane(boss_lane):
			boss_lane = EnemyGroupScript.LANE_CENTER
		var boss_approach: int = maxi(1, int(battle_context.get("boss_approach_distance", 2)))
		var boss_group: EnemyGroup = null
		if pending_boss is EnemyGroup:
			boss_group = (pending_boss as EnemyGroup).clone()
			boss_group.current_zone = BattlefieldZoneScript.ZONE_OUTER_FIELD
			boss_group.tactical_zone = 0
			boss_group.lane = boss_lane
			boss_group.approach_distance = maxi(1, boss_group.approach_distance)
		elif pending_boss is BossContentDataScript:
			boss_group = EnemyGroupScript.from_boss_content(
				"boss_%s_tick_%d" % [(pending_boss as BossContentDataScript).id, next_tick],
				pending_boss as BossContentDataScript,
				BattlefieldZoneScript.ZONE_OUTER_FIELD,
				boss_lane,
				boss_approach
			)
		if boss_group != null:
			enemy_groups.append(boss_group)
			boss_spawned_now = true
			boss_already_spawned = true
			battle_context["boss_spawned"] = true
			events.append({
				"type": "BOSS_SPAWNED",
				"group_id": boss_group.group_id,
				"content_id": boss_group.content_id,
				"lane": boss_group.lane,
				"tactical_zone": boss_group.tactical_zone,
				"approach_distance": boss_group.approach_distance,
				"remaining_threat": remaining_threat,
				"threshold": initial_tb * spawn_threshold,
				"tick": next_tick
			})

	# Populasi canonical 7-zone pressure map untuk kompatibilitas telemetri Phase 6E/6F/Debug
	for zone_id in BattlefieldZoneScript.VALID_ZONES:
		zone_pressure[zone_id] = calculate_zone_enemy_pressure(enemy_groups, zone_id)

	# 3. Status Penyelesaian Pertempuran (Victory / Defeat / Game Over)
	# Priority / Tie-breaker deterministik:
	# - Wall HP <= 0 -> GAME OVER (mengalahkan Victory jika terjadi pada tick yang sama, kompatibel Phase 6E _test_o2)
	# - Semua musuh defeated (dan tidak ada pending boss yang belum spawn) & Wall HP > 0 -> VICTORY
	var all_enemies_defeated: bool = true
	for g in enemy_groups:
		if g is EnemyGroup and not (g as EnemyGroup).is_defeated():
			all_enemies_defeated = false
			break
	if pending_boss != null and not boss_already_spawned:
		all_enemies_defeated = false

	var wall_destroyed: bool = fortress != null and fortress.is_destroyed()
	var is_finished: bool = all_enemies_defeated or wall_destroyed
	var is_victory: bool = all_enemies_defeated and not wall_destroyed
	var is_game_over: bool = wall_destroyed

	var boss_status: String = "NONE"
	var found_boss_group: EnemyGroup = null
	for g in enemy_groups:
		if g is EnemyGroup and ((g as EnemyGroup).is_boss or (g as EnemyGroup).monster_class == MonsterTaxonomyScript.CLASS_BOSS):
			found_boss_group = g as EnemyGroup
			break
	if found_boss_group != null:
		boss_status = "DEFEATED" if found_boss_group.is_defeated() else "ACTIVE"
	elif pending_boss != null:
		boss_status = "DEFEATED" if boss_already_spawned else "PENDING"

	return {
		"tick": next_tick,
		"events": events,
		"zone_pressure": zone_pressure,
		"accumulated_pressure": accumulated_pressure,
		"casualties": casualties,
		"wall_damage": wall_damage_this_tick,
		"initial_threat_budget": initial_tb,
		"remaining_threat": remaining_threat,
		"boss_spawned_now": boss_spawned_now,
		"boss_spawned": boss_already_spawned,
		"boss_status": boss_status,
		"all_enemies_defeated": all_enemies_defeated,
		"is_finished": is_finished,
		"victory": is_victory,
		"game_over": is_game_over
	}


## Mitigasi pertahanan deterministik (Phase 8E) menggunakan konvensi hiperbolik existing:
## mitigated = max(1, floor(raw_damage * (K / (K + defense_value)))), K = 100.0
static func calculate_mitigated_damage(raw_damage: int, defense_value: float) -> int:
	if raw_damage <= 0:
		return 0
	var def_clamped: float = maxf(0.0, defense_value)
	var factor: float = ENEMY_DEFENSE_MITIGATION_K / (ENEMY_DEFENSE_MITIGATION_K + def_clamped)
	return maxi(1, int(floor(float(raw_damage) * factor)))


func _apply_tick_damage_to_group(
	eg: EnemyGroup,
	dmg_amount: int,
	battle_seed: int,
	next_tick: int,
	canonical_z: String,
	tz: int,
	events: Array[Dictionary],
	all_groups: Array = [],
	physical_ratio: float = 1.0,
	magic_ratio: float = 0.0
) -> void:
	var final_dmg: int = dmg_amount
	# Phase 8E: Terapkan mitigasi DEF (fisik) dan MDEF (sihir) untuk musuh konten Phase 8 (content_id != "").
	# Grup legacy (content_id == "") tetap mempertahankan perilaku Phase 6E tanpa perubahan.
	if final_dmg > 0 and not eg.content_id.is_empty():
		var eff: Dictionary = eg.get_effective_combat_stats(all_groups)
		var eff_def_f: float = float(eg.base_def_per_unit) * float(eff.get("def_multiplier", 1.0))
		var eff_mdef_f: float = float(eg.base_mdef_per_unit) * float(eff.get("mdef_multiplier", 1.0))
		var p_ratio: float = clampf(physical_ratio, 0.0, 1.0)
		var m_ratio: float = clampf(magic_ratio, 0.0, 1.0)
		if p_ratio + m_ratio <= 0.0001:
			p_ratio = 1.0
			m_ratio = 0.0
		var raw_magic: int = int(round(float(final_dmg) * m_ratio))
		var raw_phys: int = maxi(0, final_dmg - raw_magic)
		var mitigated_total: int = 0
		if raw_phys > 0:
			mitigated_total += calculate_mitigated_damage(raw_phys, eff_def_f)
		if raw_magic > 0:
			mitigated_total += calculate_mitigated_damage(raw_magic, eff_mdef_f)
		final_dmg = maxi(1, mitigated_total)

	if eg.max_resurrections > 0 or eg.phase_2_atk_bonus > 0.0 or eg.phase_2_aspd_bonus > 0.0:
		var m_res: Dictionary = eg.apply_damage_with_mechanics(final_dmg, battle_seed, next_tick)
		if bool(m_res.get("resurrected", false)):
			events.append({
				"type": "ENEMY_RESURRECTED",
				"group_id": eg.group_id,
				"content_id": eg.content_id,
				"resurrection_count": int(m_res.get("resurrection_count", eg.resurrection_count)),
				"restored_hp": eg.current_hp_pool,
				"tick": next_tick
			})
		if bool(m_res.get("phase_2_triggered_now", false)):
			events.append({
				"type": "BOSS_PHASE_2",
				"group_id": eg.group_id,
				"content_id": eg.content_id,
				"tick": next_tick
			})
		if bool(m_res.get("defeated", false)):
			events.append({
				"type": "ENEMY_DEFEATED",
				"group_id": eg.group_id,
				"zone": canonical_z,
				"tactical_zone": tz,
				"lane": eg.lane,
				"tick": next_tick
			})
	else:
		eg.apply_damage(final_dmg)
		if eg.is_defeated():
			events.append({
				"type": "ENEMY_DEFEATED",
				"group_id": eg.group_id,
				"zone": canonical_z,
				"tactical_zone": tz,
				"lane": eg.lane,
				"tick": next_tick
			})


func _calculate_single_group_pressure_with_context(eg: EnemyGroup, all_groups: Array) -> int:
	if eg == null or eg.is_defeated():
		return 0
	if eg.content_id.is_empty():
		return _calculate_single_group_pressure(eg)
	var eff: Dictionary = eg.get_effective_combat_stats(all_groups)
	var eff_atk: int = int(eff.get("atk", eg.base_atk_per_unit))
	var eff_aspd: float = float(eff.get("aspd", eg.base_aspd))
	return maxi(1, int(ceil(float(eg.quantity) * float(eff_atk) * eff_aspd)))


func _canonical_zone_to_tactical_zone(zone_id: String) -> int:
	match zone_id.strip_edges().to_upper():
		BattlefieldZoneScript.ZONE_LEFT_FLANK, "ZONE_1": return 1
		BattlefieldZoneScript.ZONE_CENTER_APPROACH, "ZONE_2": return 2
		BattlefieldZoneScript.ZONE_RIGHT_FLANK, "ZONE_3": return 3
		BattlefieldZoneScript.ZONE_WALL, "ZONE_4": return 4
		BattlefieldZoneScript.ZONE_GATE, BattlefieldZoneScript.ZONE_FORTRESS, "ZONE_5": return 5
		"ZONE_6": return 6
		_: return 5


func _tactical_zone_to_canonical_zone(tz: int) -> String:
	match tz:
		1: return BattlefieldZoneScript.ZONE_LEFT_FLANK
		2: return BattlefieldZoneScript.ZONE_CENTER_APPROACH
		3: return BattlefieldZoneScript.ZONE_RIGHT_FLANK
		4: return BattlefieldZoneScript.ZONE_WALL
		5: return BattlefieldZoneScript.ZONE_GATE
		6: return BattlefieldZoneScript.ZONE_WALL
		_: return BattlefieldZoneScript.ZONE_GATE


func _has_living_defender_in_tactical_zone(tz: int, deployments: Array, party_heroes: Array, party_tz: int) -> bool:
	if tz < 1 or tz > 6:
		return false
	if party_tz == tz:
		for h in party_heroes:
			if h is HeroModel and (h as HeroModel).is_alive:
				return true
	for comp in deployments:
		if comp is DeploymentComposition:
			var dc: DeploymentComposition = comp as DeploymentComposition
			if dc.count > 0 and dc.tactical_zone == tz:
				return true
	return false


func _calculate_single_group_pressure(eg: EnemyGroup) -> int:
	if eg == null or eg.is_defeated():
		return 0
	var unit_atk: int = eg.base_atk_per_unit
	var trait_mult: float = 1.0
	if eg.special_trait.begins_with("SIEGE") or eg.special_trait.find("STRUCTURE") != -1 or eg.enemy_type == EnemyArchetypeScript.ARCHETYPE_SIEGE_MONSTER:
		trait_mult = 1.5
	elif eg.special_trait.begins_with("BOSS") or eg.is_boss:
		trait_mult = 1.25
	return maxi(0, int(ceil(float(eg.quantity * unit_atk) * trait_mult)))


func _calculate_tactical_zone_defender_power(
	deps_in_zone: Array,
	heroes_in_zone: Array,
	canonical_zone: String,
	commander_intents: Dictionary = {}
) -> Dictionary:
	var total_atk: float = 0.0
	var total_def: float = 0.0
	var total_soldiers: int = 0
	var frontline_present: bool = false

	for comp in deps_in_zone:
		if comp is DeploymentComposition:
			var c: DeploymentComposition = comp as DeploymentComposition
			if c.count > 0:
				total_soldiers += c.count
				var base_atk: float = 12.0
				var base_def: float = 10.0
				match c.resolved_role:
					"SWORDSMAN":
						base_atk = 14.0
						base_def = 8.0
					"SHIELD_INFANTRY":
						base_atk = 8.0
						base_def = 18.0
					"SPEARMAN":
						base_atk = 12.0
						base_def = 10.0
					"ARCHER":
						base_atk = 16.0
						base_def = 6.0
					"HEAVY_INFANTRY":
						base_atk = 16.0
						base_def = 20.0

				var formation_atk_mod: float = 1.0
				var formation_def_mod: float = 1.0
				match c.formation:
					"FRONTLINE":
						frontline_present = true
						formation_def_mod = 1.20
						formation_atk_mod = 1.10
					"BACKLINE":
						formation_atk_mod = 1.20
						formation_def_mod = 0.85
					"SUPPORT":
						formation_def_mod = 1.10

				var intent: String = ""
				if commander_intents.has(c.composition_id):
					intent = str(commander_intents[c.composition_id].get("intent", ""))
				match intent:
					CommanderCommandScript.TYPE_HOLD_POSITION, "HOLD":
						formation_def_mod += 0.15
					CommanderCommandScript.TYPE_PROTECT:
						formation_def_mod += 0.20
					CommanderCommandScript.TYPE_FOCUS_TARGET, "FOCUS":
						formation_atk_mod += 0.25

				total_atk += float(c.count) * base_atk * formation_atk_mod
				total_def += float(c.count) * base_def * formation_def_mod

	var party_hero_physical_atk: float = 0.0
	var party_hero_magic_atk: float = 0.0
	var party_hero_def: float = 0.0
	var party_ids: Array = []
	for h in heroes_in_zone:
		if h is HeroModel and (h as HeroModel).is_alive:
			party_ids.append((h as HeroModel).hero_id)

	for h in heroes_in_zone:
		if h is HeroModel and (h as HeroModel).is_alive:
			var hero: HeroModel = h as HeroModel
			var h_atk: float = float(hero.get_effective_atk(party_ids))
			if hero.role == HeroModel.ROLE_MAGE or hero.role == HeroModel.ROLE_PRIEST:
				party_hero_magic_atk += h_atk
			else:
				party_hero_physical_atk += h_atk
			party_hero_def += float(hero.get_effective_def())

	var auras: Dictionary = calculate_party_auras(heroes_in_zone, canonical_zone)
	var atk_mult: float = float(auras.get("atk_multiplier", 1.0))
	var def_mult: float = float(auras.get("def_multiplier", 1.0))

	var physical_atk_final: float = (total_atk + party_hero_physical_atk) * atk_mult
	var magic_atk_final: float = party_hero_magic_atk * atk_mult
	total_atk = physical_atk_final + magic_atk_final
	total_def = (total_def + party_hero_def) * def_mult

	return {
		"zone": canonical_zone,
		"total_atk": total_atk,
		"physical_atk": physical_atk_final,
		"magic_atk": magic_atk_final,
		"total_def": total_def,
		"total_soldiers": total_soldiers,
		"frontline_present": frontline_present
	}


## Menghitung modifier aura pasif dari pahlawan Party 1 yang hidup di medan tempur (Phase 6C).
## Murni fondasi pasif deterministik: tidak memutasi statistik dasar HeroModel.
func calculate_party_auras(battle_heroes: Array, target_zone: String = "") -> Dictionary:
	var total_atk_bonus: float = 0.0
	var total_def_bonus: float = 0.0
	var total_morale_bonus: float = 0.0
	var aura_breakdown: Array = []

	var living_heroes: Array = []
	for h in battle_heroes:
		if h != null and h.get("is_alive") == true:
			var ls: String = str(h.get("lifecycle_state"))
			if ls != "PERMADEATH":
				living_heroes.append(h)

	for h in living_heroes:
		var role: String = str(h.get("role")).to_upper().strip_edges()
		var hero_atk_mod: float = 0.0
		var hero_def_mod: float = 0.0
		var hero_morale_mod: float = 0.0

		match role:
			"KNIGHT":
				hero_def_mod += 0.10
				hero_morale_mod += 5.0
			"ARCHER":
				hero_atk_mod += 0.10
			"MAGE":
				hero_atk_mod += 0.15
			"PRIEST":
				hero_def_mod += 0.10
				hero_morale_mod += 5.0

		# Bonus Bakat Cabang LEADERSHIP (Phase 4E): +1% ATK & +1% DEF per tingkat bakat
		var talents: Dictionary = h.get("allocated_talents") if h.get("allocated_talents") is Dictionary else {}
		var lead_level: int = int(talents.get("LEADERSHIP", 0))
		if lead_level > 0:
			hero_atk_mod += float(lead_level) * 0.01
			hero_def_mod += float(lead_level) * 0.01

		total_atk_bonus += hero_atk_mod
		total_def_bonus += hero_def_mod
		total_morale_bonus += hero_morale_mod

		aura_breakdown.append({
			"hero_id": str(h.get("hero_id")),
			"role": role,
			"atk_bonus": hero_atk_mod,
			"def_bonus": hero_def_mod,
			"morale_bonus": hero_morale_mod
		})

	# Chemistry Bonus antar pahlawan hidup di Party 1 (Phase 4F): +0.5% kontribusi per poin chemistry
	var chemistry_bonus: float = 0.0
	for i in range(living_heroes.size()):
		for j in range(i + 1, living_heroes.size()):
			var h1 = living_heroes[i]
			var h2 = living_heroes[j]
			var chem: int = 0
			if h1.has_method("get_chemistry_with"):
				chem = h1.get_chemistry_with(str(h2.get("hero_id")))
			if chem > 0:
				chemistry_bonus += float(chem) * 0.005

	total_atk_bonus += chemistry_bonus

	return {
		"target_zone": target_zone,
		"atk_multiplier": 1.0 + total_atk_bonus,
		"def_multiplier": 1.0 + total_def_bonus,
		"total_atk_bonus": total_atk_bonus,
		"total_def_bonus": total_def_bonus,
		"total_morale_bonus": total_morale_bonus,
		"chemistry_bonus": chemistry_bonus,
		"contributing_heroes_count": living_heroes.size(),
		"aura_breakdown": aura_breakdown
	}


# ==============================================================================
# PHASE 6E: ZONE PRESSURE, DEFENSIVE ROUTING & CASUALTY RESOLUTION HELPERS
# ==============================================================================

## Menghitung total tekanan musuh di suatu zona tertentu (Phase 6E).
func calculate_zone_enemy_pressure(enemy_groups: Array, zone: String) -> int:
	var total_pressure: int = 0
	var z_upper: String = zone.to_upper().strip_edges()
	for g in enemy_groups:
		if g is EnemyGroup:
			var eg: EnemyGroup = g as EnemyGroup
			if eg.current_zone == z_upper and not eg.is_defeated():
				var unit_atk: int = eg.base_atk_per_unit
				var trait_mult: float = 1.0
				if eg.special_trait.begins_with("SIEGE") or eg.special_trait.find("STRUCTURE") != -1 or eg.enemy_type == EnemyArchetypeScript.ARCHETYPE_SIEGE_MONSTER:
					trait_mult = 1.5
				elif eg.special_trait.begins_with("BOSS") or eg.is_boss:
					trait_mult = 1.25
				total_pressure += int(ceil(float(eg.quantity * unit_atk) * trait_mult))
	return maxi(0, total_pressure)


## Menghitung kekuatan bertahan dan menyerang pasukan kawan di suatu zona (Phase 6E).
## Mempertimbangkan kuantitas, formasi (Phase 6C), aura pahlawan (Phase 6C), dan perintah komandan (Phase 6D).
func calculate_zone_defender_power(
	deployments: Array,
	party_heroes: Array,
	zone: String,
	commander_intents: Dictionary = {}
) -> Dictionary:
	var z_upper: String = zone.to_upper().strip_edges()
	var total_atk: float = 0.0
	var total_def: float = 0.0
	var total_soldiers: int = 0
	var frontline_present: bool = false

	# 1. Kekuatan Serdadu Agregat
	for comp in deployments:
		if comp is DeploymentComposition:
			var c: DeploymentComposition = comp as DeploymentComposition
			if c.current_zone == z_upper and c.count > 0:
				total_soldiers += c.count
				var base_atk: float = 12.0
				var base_def: float = 10.0
				match c.resolved_role:
					"SWORDSMAN":
						base_atk = 14.0
						base_def = 8.0
					"SHIELD_INFANTRY":
						base_atk = 8.0
						base_def = 18.0
					"SPEARMAN":
						base_atk = 12.0
						base_def = 10.0
					"ARCHER":
						base_atk = 16.0
						base_def = 6.0
					"HEAVY_INFANTRY":
						base_atk = 16.0
						base_def = 20.0

				var formation_atk_mod: float = 1.0
				var formation_def_mod: float = 1.0
				match c.formation:
					"FRONTLINE":
						frontline_present = true
						formation_def_mod = 1.20
						formation_atk_mod = 1.10
					"BACKLINE":
						formation_atk_mod = 1.20
						formation_def_mod = 0.85
					"SUPPORT":
						formation_def_mod = 1.10

				# Perintah Komandan pada unit
				var intent: String = ""
				if commander_intents.has(c.composition_id):
					intent = str(commander_intents[c.composition_id].get("intent", ""))
				match intent:
					CommanderCommandScript.TYPE_HOLD_POSITION, "HOLD":
						formation_def_mod += 0.15
					CommanderCommandScript.TYPE_PROTECT:
						formation_def_mod += 0.20
					CommanderCommandScript.TYPE_FOCUS_TARGET, "FOCUS":
						formation_atk_mod += 0.25

				total_atk += float(c.count) * base_atk * formation_atk_mod
				total_def += float(c.count) * base_def * formation_def_mod

	# 2. Pahlawan Party 1 (jika berada di zona yang sama)
	var party_hero_atk: float = 0.0
	var party_hero_def: float = 0.0
	var party_ids: Array = []
	for h in party_heroes:
		if h is HeroModel and (h as HeroModel).is_alive:
			party_ids.append((h as HeroModel).hero_id)

	for h in party_heroes:
		if h is HeroModel and (h as HeroModel).is_alive:
			var hero: HeroModel = h as HeroModel
			party_hero_atk += float(hero.get_effective_atk(party_ids))
			party_hero_def += float(hero.get_effective_def())

	# 3. Aura Pahlawan Party 1 (Phase 6C)
	var auras: Dictionary = calculate_party_auras(party_heroes, z_upper)
	var atk_mult: float = float(auras.get("atk_multiplier", 1.0))
	var def_mult: float = float(auras.get("def_multiplier", 1.0))

	# Jika hero Party 1 sedang berada di zona ini, tambahkan stat mereka
	total_atk = (total_atk + party_hero_atk) * atk_mult
	total_def = (total_def + party_hero_def) * def_mult

	return {
		"zone": z_upper,
		"total_atk": total_atk,
		"total_def": total_def,
		"total_soldiers": total_soldiers,
		"frontline_present": frontline_present
	}


## Merutekan kerusakan musuh secara bertingkat dan deterministik ke struktur benteng (Phase 6E).
## Zona musuh menentukan target:
## - GATE -> Gate HP (jika hancur -> tembus ke Fortress HP)
## - WALL -> Wall HP (jika hancur -> tembus ke Fortress HP)
## - FORTRESS -> Fortress HP langsung
## - Zona luar (FIELD, APPROACH, FLANK) -> TIDAK menghasilkan damage langsung ke struktur benteng.
func route_damage_to_fortress(fortress: FortressModel, enemy_zone: String, raw_damage: int) -> Dictionary:
	if fortress == null or raw_damage <= 0:
		return {"target": "NONE", "damage": 0, "breached": false, "destroyed": false}

	var z: String = enemy_zone.to_upper().strip_edges()
	match z:
		BattlefieldZoneScript.ZONE_GATE:
			if fortress.gate_hp > 0:
				var dmg: int = fortress.damage_gate(raw_damage)
				var breached: bool = fortress.is_gate_breached()
				return {
					"target": "GATE",
					"damage": dmg,
					"breached": breached,
					"destroyed": fortress.is_destroyed()
				}
			else:
				# Gerbang sudah jebol: damage tembus ke HP benteng utama!
				var dmg: int = fortress.take_damage(raw_damage)
				return {
					"target": "FORTRESS",
					"damage": dmg,
					"breached": true,
					"destroyed": fortress.is_destroyed()
				}

		BattlefieldZoneScript.ZONE_WALL:
			if fortress.wall_hp > 0:
				var dmg: int = fortress.damage_wall(raw_damage)
				var breached: bool = fortress.is_wall_breached()
				return {
					"target": "WALL",
					"damage": dmg,
					"breached": breached,
					"destroyed": fortress.is_destroyed()
				}
			else:
				# Tembok sudah runtuh: damage tembus ke HP benteng utama!
				var dmg: int = fortress.take_damage(raw_damage)
				return {
					"target": "FORTRESS",
					"damage": dmg,
					"breached": true,
					"destroyed": fortress.is_destroyed()
				}

		BattlefieldZoneScript.ZONE_FORTRESS:
			var dmg: int = fortress.take_damage(raw_damage)
			return {
				"target": "FORTRESS",
				"damage": dmg,
				"breached": true,
				"destroyed": fortress.is_destroyed()
			}

		_:
			# Musuh di OUTER_FIELD, APPROACH, atau FLANK belum menyentuh struktur pertahanan
			return {
				"target": "NONE",
				"damage": 0,
				"breached": false,
				"destroyed": fortress.is_destroyed()
			}


## Resolusi korban serdadu agregat berdasarkan akumulasi tekanan (Phase 6E).
func resolve_soldier_casualties(
	deployment: DeploymentComposition,
	accumulated_pressure: int,
	threshold: int = CASUALTY_PRESSURE_THRESHOLD
) -> Dictionary:
	if deployment == null or deployment.count <= 0 or accumulated_pressure < threshold:
		return {
			"casualties": 0,
			"remaining_pressure": accumulated_pressure,
			"role": deployment.resolved_role if deployment != null else ""
		}

	var effective_threshold: int = threshold
	if deployment.formation == "BACKLINE":
		effective_threshold = int(float(threshold) * 1.40) # Lebih aman
	elif deployment.formation == "SUPPORT":
		effective_threshold = int(float(threshold) * 1.25)

	var possible_deaths: int = int(floor(float(accumulated_pressure) / float(effective_threshold)))
	var actual_deaths: int = clampi(possible_deaths, 0, deployment.count)
	var pressure_consumed: int = actual_deaths * effective_threshold

	return {
		"casualties": actual_deaths,
		"remaining_pressure": maxi(0, accumulated_pressure - pressure_consumed),
		"role": deployment.resolved_role
	}


## Evaluasi bahaya dan kelangsungan hidup pahlawan Party 1 pada tick pertempuran (Phase 6E).
func resolve_hero_danger(
	hero: HeroModel,
	incoming_pressure: int,
	threat_budget: int = 100,
	fortress_destroyed: bool = false,
	tick: int = 0,
	seed_val: int = 42
) -> bool:
	if hero == null or not hero.is_alive or hero.lifecycle_state == HeroLifecycleState.PERMADEATH:
		return false

	if incoming_pressure <= 0 and not fortress_destroyed:
		return false

	var base_danger: float = 0.0
	if fortress_destroyed:
		base_danger = 0.40 + 0.30 * clampf(float(incoming_pressure) / float(maxi(1, threat_budget)), 0.0, 1.0)
	else:
		if incoming_pressure > hero.get_effective_def() * 2:
			base_danger = 0.05 + 0.25 * clampf(float(incoming_pressure) / float(maxi(1, threat_budget)), 0.0, 1.0)

	if base_danger <= 0.0:
		return false

	var fatigue_factor: float = 1.0 + (float(hero.fatigue) / 100.0) * 0.50
	var def_factor: float = 80.0 / (80.0 + float(hero.get_effective_def()))
	var death_prob: float = clampf(base_danger * fatigue_factor * def_factor, 0.0, 0.75)

	var roll: float = _seeded_float(seed_val, hero.hero_id, tick * 23 + 7)
	if roll < death_prob:
		hero.mark_dead()
		return true
	return false


## Resolusi aus dan kehancuran perlengkapan serdadu akibat korban jiwa deterministik (Phase 6E).
func resolve_soldier_equipment_loss(role: String, casualty_count: int, seed_val: int, step_num: int = 0) -> Dictionary:
	var destroyed_count: int = 0
	var damaged_count: int = 0
	for i in range(casualty_count):
		var roll: float = _seeded_float(seed_val, role, (step_num + i) * 17)
		if roll < 0.35:
			destroyed_count += 1
		else:
			damaged_count += 1
	return {
		"destroyed": destroyed_count,
		"damaged": damaged_count
	}



func simulate_battle(population: PopulationModel, heroes: Array, warehouse_equipment: Array, fortress: FortressModel, wave: Dictionary, seed_val: int = 42) -> Dictionary:
	assert(population != null, "population tidak boleh null")
	assert(fortress != null, "fortress tidak boleh null")
	assert(wave.has("enemies"), "wave harus memiliki dictionary enemies")
	
	var enemies: Dictionary = (wave["enemies"] as Dictionary).duplicate(true)
	var initial_fortress_hp: int = fortress.current_hp
	var threat_budget: int = int(wave.get("threat_budget", 50))
	var wave_num: int = int(wave.get("wave", 1))
	
	# === FASE 1: RANGED VOLLEY ===
	# Pemanah menembak musuh sebelum mendekati tembok.
	var archers: int = int(population.soldiers.get("ARCHER", 0))
	var archer_calc: Dictionary = calculate_role_power(archers, 16.0, "BOW", warehouse_equipment, population.morale)
	var archer_power: float = float(archer_calc["power"])
	
	# Panah memprioritaskan Flyer (+50% dmg) dan Minion (+30% dmg)
	var flyer_damage_capacity: float = archer_power * 0.60
	var minion_damage_capacity: float = archer_power * 0.40
	
	var flyers_killed: int = mini(int(enemies.get("FLYER", 0)), int(floor(flyer_damage_capacity / 12.0 * 1.50)))
	var minions_killed_ranged: int = mini(int(enemies.get("MINION", 0)), int(floor(minion_damage_capacity / 2.0 * 1.30)))
	
	enemies["FLYER"] = int(enemies.get("FLYER", 0)) - flyers_killed
	enemies["MINION"] = int(enemies.get("MINION", 0)) - minions_killed_ranged
	
	# === FASE 2: FRONTLINE CLASH ===
	# Shield Infantry menahan benturan, Spearman menyerang Brute (+40% bonus)
	var shield_infantry: int = int(population.soldiers.get("SHIELD_INFANTRY", 0))
	var spearman: int = int(population.soldiers.get("SPEARMAN", 0))
	
	var shield_calc: Dictionary = calculate_role_power(shield_infantry, 18.0, "SHIELD", warehouse_equipment, population.morale)
	var spear_calc: Dictionary = calculate_role_power(spearman, 12.0, "SPEAR", warehouse_equipment, population.morale)
	
	var shield_defense: float = float(shield_calc["power"])
	var spear_power: float = float(spear_calc["power"])
	
	var brutes_killed: int = mini(int(enemies.get("BRUTE", 0)), int(floor(spear_power * 1.40 / 16.0)))
	enemies["BRUTE"] = int(enemies.get("BRUTE", 0)) - brutes_killed
	
	# === FASE 3: MELEE & HERO ENGAGEMENT ===
	# Swordsman, Heavy Infantry, dan Hero melawan Raiders & sisa musuh
	var swordsmen: int = int(population.soldiers.get("SWORDSMAN", 0))
	var heavy_infantry: int = int(population.soldiers.get("HEAVY_INFANTRY", 0))
	var mercenaries: int = population.mercenaries
	
	var sword_calc: Dictionary = calculate_role_power(swordsmen, 14.0, "SWORD", warehouse_equipment, population.morale)
	var heavy_calc: Dictionary = calculate_role_power(heavy_infantry, 20.0, "HEAVY_ARMOR", warehouse_equipment, population.morale)
	
	var sword_power: float = float(sword_calc["power"])
	var heavy_power: float = float(heavy_calc["power"])
	var merc_power: float = float(mercenaries * 15)
	
	# Kontribusi Hero Aktif (Hero mati dilarang berkontribusi)
	var hero_total_atk: float = 0.0
	var party_hero_ids: Array = []
	for h in heroes:
		if h is HeroModel and (h as HeroModel).is_alive:
			party_hero_ids.append((h as HeroModel).hero_id)
			
	for h in heroes:
		if h is HeroModel and (h as HeroModel).is_alive:
			var hero_obj: HeroModel = h as HeroModel
			hero_total_atk += float(hero_obj.get_effective_atk(party_hero_ids))
			hero_obj.add_fatigue(15) # Menambah kelelahan per battle
					
	var melee_total_power: float = sword_power + heavy_power + merc_power + hero_total_atk
	
	var raiders_killed: int = mini(int(enemies.get("RAIDER", 0)), int(floor(melee_total_power * 0.60 / 6.0)))
	var minions_killed_melee: int = mini(int(enemies.get("MINION", 0)), int(floor(melee_total_power * 0.40 / 2.0)))
	
	enemies["RAIDER"] = int(enemies.get("RAIDER", 0)) - raiders_killed
	enemies["MINION"] = int(enemies.get("MINION", 0)) - minions_killed_melee
	
	# === FASE 4: WALL BREACH & SIEGE ASSAULT ===
	# Sisa musuh yang belum tereliminasi menyerang benteng secara langsung
	var is_phase8d_wave: bool = (str(wave.get("phase", "")) == "8D")
	var residual_threat: int = 0
	if is_phase8d_wave:
		var total_wave_threat: float = float(wave.get("used_threat", float(threat_budget)))
		var total_defender_power: float = archer_power + shield_defense + spear_power + melee_total_power + float(fortress.armor)
		residual_threat = maxi(0, int(ceil(total_wave_threat - total_defender_power)))
	else:
		residual_threat = (
			int(enemies.get("MINION", 0)) * 2 +
			int(enemies.get("RAIDER", 0)) * 6 +
			int(enemies.get("BRUTE", 0)) * 16 +
			int(enemies.get("FLYER", 0)) * 12 +
			int(enemies.get("SIEGE", 0)) * 40 +
			int(enemies.get("BOSS", 0)) * 120
		)
	
	# Shield infantry menyerap sebagian residual threat sebelum mengenai tembok
	var threat_absorbed_by_shield: int = mini(residual_threat, int(floor(shield_defense * 0.50)))
	var breach_threat: int = residual_threat - threat_absorbed_by_shield
	
	var actual_damage_taken: int = 0
	if breach_threat > 0:
		actual_damage_taken = fortress.take_damage(breach_threat)
		
	# === FASE 5: RESOLUSI KORBAN, EQUIPMENT LOSS, HERO DEATH, EXP, & LOOT ===
	var casualties: Dictionary = {
		"SWORDSMAN": 0,
		"SHIELD_INFANTRY": 0,
		"SPEARMAN": 0,
		"ARCHER": 0,
		"HEAVY_INFANTRY": 0
	}
	
	var casualty_severity: float = float(breach_threat) / float(maxi(1, threat_budget))
	casualty_severity = clampf(casualty_severity, 0.0, 0.60)
	
	if shield_infantry > 0:
		casualties["SHIELD_INFANTRY"] = int(ceil(float(shield_infantry) * casualty_severity * 0.35))
	if swordsmen > 0:
		casualties["SWORDSMAN"] = int(ceil(float(swordsmen) * casualty_severity * 0.25))
	if spearman > 0:
		casualties["SPEARMAN"] = int(ceil(float(spearman) * casualty_severity * 0.20))
	if archers > 0 and breach_threat > 100:
		casualties["ARCHER"] = int(ceil(float(archers) * casualty_severity * 0.10))
		
	var total_dead_soldiers: int = population.apply_casualties(casualties)
	
	# 5.A: Implementasi Ausnya Perlengkapan & Kehilangan Perlengkapan (Equipment Loss)
	var eq_loss_summary: Dictionary = _resolve_equipment_wear_and_loss(warehouse_equipment, casualties, casualty_severity, seed_val)
	
	# 5.B: Evaluasi Kelangsungan Hidup Hero Deterministik (Hero Survival & Death)
	var hero_death_summary: Dictionary = _resolve_hero_survival_and_death(heroes, breach_threat, threat_budget, fortress.is_destroyed(), wave_num, seed_val)
	
	# 5.C: Perolehan EXP Hero yang masih hidup
	var total_battle_exp: int = calculate_battle_exp(wave_num)
	var surviving_heroes: Array = []
	for h in heroes:
		if h is HeroModel and (h as HeroModel).is_alive:
			surviving_heroes.append(h as HeroModel)
	var exp_distribution: Dictionary = distribute_battle_exp(total_battle_exp, surviving_heroes)
	var exp_gained_per_hero: int = total_battle_exp / maxi(1, surviving_heroes.size()) if not surviving_heroes.is_empty() else 0

	# 5.D: Kemitraan (Chemistry) antar pahlawan yang selamat bertarung bersama (tepat 1x per pasangan)
	for i in range(surviving_heroes.size()):
		var h_a: HeroModel = surviving_heroes[i] as HeroModel
		for j in range(i + 1, surviving_heroes.size()):
			var h_b: HeroModel = surviving_heroes[j] as HeroModel
			h_a.add_chemistry(h_b.hero_id, 2)
			h_b.add_chemistry(h_a.hero_id, 2)
			
	# 5.E: Hasil Pertempuran & Perhitungan Hadiah (Phase 7B)
	var is_victory: bool = not fortress.is_destroyed() and (breach_threat <= int(fortress.max_hp * 0.40))
	if is_victory:
		population.morale = clampi(population.morale + 2, 50, 150)
	else:
		population.morale = clampi(population.morale - 12, 30, 150)

	var defeated_enemies: Dictionary = {}
	var cores_by_class: Dictionary = {}
	var materials_by_id: Dictionary = {}
	if is_victory:
		defeated_enemies = (wave["enemies"] as Dictionary).duplicate(true)
		if is_phase8d_wave:
			var b_id: String = str(wave.get("basic_enemy_id", "")).strip_edges()
			var b_cnt: int = maxi(0, int(wave.get("basic_count", 0)))
			var e_id: String = str(wave.get("elite_enemy_id", "")).strip_edges()
			var e_cnt: int = maxi(0, int(wave.get("elite_count", 0)))
			var boss_cnt: int = 1 if bool(wave.get("is_boss_wave", false)) else 0
			var boss_id: String = str(wave.get("boss_ref", Phase8BMonsterCatalogScript.ID_BOSS_DULLAHAN)).strip_edges()
			if boss_cnt > 0 and not boss_id.is_empty():
				defeated_enemies[boss_id] = boss_cnt

			# Gunakan katalog otoritatif Phase 8B + calculate_classified_battle_rewards() (tanpa sistem reward paralel)
			var p8_reg = Phase8BMonsterCatalogScript.create_populated_registry()
			var auto_records: Array = []
			if not b_id.is_empty() and b_cnt > 0:
				var b_data = p8_reg.get_enemy(b_id)
				if b_data != null:
					var b_eg: EnemyGroup = EnemyGroupScript.from_enemy_content("auto_basic", b_data, b_cnt)
					b_eg.quantity = 0
					b_eg.current_hp_pool = 0
					auto_records.append({"group": b_eg, "initial_quantity": b_cnt})
			if not e_id.is_empty() and e_cnt > 0:
				var e_data = p8_reg.get_enemy(e_id)
				if e_data != null:
					var e_eg: EnemyGroup = EnemyGroupScript.from_enemy_content("auto_elite", e_data, e_cnt)
					e_eg.quantity = 0
					e_eg.current_hp_pool = 0
					auto_records.append({"group": e_eg, "initial_quantity": e_cnt})
			if boss_cnt > 0 and not boss_id.is_empty():
				var boss_data = p8_reg.get_boss(boss_id)
				if boss_data != null:
					var boss_eg: EnemyGroup = EnemyGroupScript.from_boss_content("auto_boss", boss_data)
					boss_eg.quantity = 0
					boss_eg.current_hp_pool = 0
					auto_records.append({"group": boss_eg, "initial_quantity": 1})

			var classified_auto: Dictionary = calculate_classified_battle_rewards(auto_records, true, fortress.is_destroyed())
			cores_by_class = (classified_auto.get("monster_cores", {}) as Dictionary).duplicate(true)
			materials_by_id = (classified_auto.get("monster_materials", {}) as Dictionary).duplicate(true)
	else:
		if is_phase8d_wave:
			defeated_enemies = {}
			cores_by_class = {
				MonsterTaxonomyScript.CORE_BASIC: 0,
				MonsterTaxonomyScript.CORE_ELITE: 0,
				MonsterTaxonomyScript.CORE_BOSS: 0
			}
			materials_by_id = {}
		else:
			defeated_enemies = {
				"MINION": minions_killed_ranged + minions_killed_melee,
				"RAIDER": raiders_killed,
				"BRUTE": brutes_killed,
				"FLYER": flyers_killed,
				"SIEGE": 0,
				"BOSS": 0
			}

	var total_defeated_count: int = 0
	for k in defeated_enemies:
		if str(k) != "is_boss":
			total_defeated_count += maxi(0, int(defeated_enemies[k]))

	var rewards: Dictionary = calculate_battle_rewards(
		threat_budget,
		defeated_enemies,
		is_victory,
		fortress.is_destroyed()
	)
	var agg_core_final: int = int(rewards.get("loot_monster_core", 0))
	if is_phase8d_wave and is_victory and not fortress.is_destroyed():
		agg_core_final = int(cores_by_class.get(MonsterTaxonomyScript.CORE_BASIC, 0)) \
			+ int(cores_by_class.get(MonsterTaxonomyScript.CORE_ELITE, 0)) \
			+ int(cores_by_class.get(MonsterTaxonomyScript.CORE_BOSS, 0))

	return {
		"victory": is_victory,
		"defeat": not is_victory and not fortress.is_destroyed(),
		"game_over": fortress.is_destroyed(),
		"wave": wave_num,
		"threat_budget": threat_budget,
		"enemy_casualties": defeated_enemies,
		"enemies_defeated_total": total_defeated_count,
		"reward_eligibility": bool(rewards.get("reward_eligibility", false)),
		"initial_fortress_hp": initial_fortress_hp,
		"final_fortress_hp": fortress.current_hp,
		"fortress_damage_taken": actual_damage_taken,
		"total_dead_soldiers": total_dead_soldiers,
		"casualties_by_role": casualties,
		"casualties": casualties,
		"breach_threat": breach_threat,
		"loot_gold": int(rewards.get("loot_gold", 0)),
		"loot_monster_core": agg_core_final,
		"loot_monster_material": int(rewards.get("loot_monster_material", 0)),
		"monster_cores_by_class": cores_by_class,
		"monster_materials_by_id": materials_by_id,
		"exp_per_hero": exp_gained_per_hero,
		"battle_exp_total": total_battle_exp,
		"exp_distribution": exp_distribution,
		"equipment_lost": eq_loss_summary["lost_items"],
		"equipment_damaged": eq_loss_summary["damaged_items"],
		"heroes_killed": hero_death_summary["killed"],
		"heroes_survived": hero_death_summary["survived"],
		"settlement_id": "wave_%d_seed_%d" % [wave_num, seed_val],
		"is_settled": false
	}


## Menghitung hadiah pertempuran deterministik (Gold, Monster Core, Monster Material) (Phase 7B).
## Seluruh hadiah bernilai 0 jika kalah (Defeat) atau benteng hancur (Game Over).
func calculate_battle_rewards(
	threat_budget: int,
	enemies_defeated: Dictionary,
	is_victory: bool,
	is_game_over: bool = false
) -> Dictionary:
	if not is_victory or is_game_over:
		return {
			"loot_gold": 0,
			"loot_monster_core": 0,
			"loot_monster_material": 0,
			"reward_eligibility": false
		}

	# 1. Gold Reward (Formula Kanonikal: floor(threat_budget * 1.30))
	var loot_gold: int = int(floor(float(maxi(0, threat_budget)) * GOLD_LOOT_MULTIPLIER))

	# 2. Total Defeated Monsters (Authoritative count)
	var total_defeated: int = 0
	for k in enemies_defeated:
		if str(k) != "is_boss":
			total_defeated += maxi(0, int(enemies_defeated[k]))

	# 3. Monster Core Reward (Rule: 1 Defeated Monster = 1 Monster Core)
	var loot_core: int = maxi(0, total_defeated)

	# 4. Monster Material Reward (PROVISIONAL BALANCE VALUE: rate = 0.50 per defeated enemy)
	var loot_material: int = maxi(0, int(floor(float(total_defeated) * PROVISIONAL_MATERIAL_DROP_RATE)))

	return {
		"loot_gold": loot_gold,
		"loot_monster_core": loot_core,
		"loot_monster_material": loot_material,
		"reward_eligibility": true
	}


## Menghitung kekuatan peran berdasarkan distribusi kuantitas equipment secara agregat
## Memastikan 1 item tidak memberikan bonus Tier ke seluruh pasukan!
func calculate_role_power(soldiers_count: int, base_stat: float, role: String, warehouse: Array, morale: int) -> Dictionary:
	if soldiers_count <= 0:
		return {"power": 0.0, "equipped_count": 0, "tier_usage": {}}
		
	# 1. Kumpulkan seluruh equipment yang cocok dan tidak rusak
	var usable_items: Array = []
	for item in warehouse:
		if item is EquipmentModel:
			var eq: EquipmentModel = item as EquipmentModel
			if eq.role_type == role and not eq.is_broken() and eq.quantity > 0:
				usable_items.append(eq)
				
	# 2. Urutkan dari Tier tertinggi ke terendah
	usable_items.sort_custom(func(a: EquipmentModel, b: EquipmentModel) -> bool:
		return a.tier > b.tier
	)
	
	# 3. Alokasikan ke serdadu
	var remaining_soldiers: int = soldiers_count
	var total_power: float = 0.0
	var tier_usage: Dictionary = {}
	var total_equipped: int = 0
	
	for item in usable_items:
		if remaining_soldiers <= 0:
			break
		var eq: EquipmentModel = item as EquipmentModel
		var alloc: int = mini(remaining_soldiers, eq.quantity)
		var mult: float = _get_tier_multiplier(eq.tier)
		total_power += float(alloc) * base_stat * mult
		tier_usage[eq.tier] = int(tier_usage.get(eq.tier, 0)) + alloc
		total_equipped += alloc
		remaining_soldiers -= alloc
		
	# 4. Serdadu yang tidak kebagian equipment menggunakan pengali unequipped (1.0x)
	if remaining_soldiers > 0:
		total_power += float(remaining_soldiers) * base_stat * 1.0
		tier_usage[0] = remaining_soldiers
		
	# 5. Kalikan dengan moral pasukan
	total_power = total_power * (float(morale) / 100.0)
	
	return {
		"power": total_power,
		"equipped_count": total_equipped,
		"tier_usage": tier_usage
	}


func _get_tier_multiplier(tier: int) -> float:
	match tier:
		1: return 1.15
		2: return 1.35
		3: return 1.65
		4: return 2.05
		5: return 2.60
		_: return 1.0


## Resolusi ausnya equipment dan kehilangan equipment deterministik saat ada prajurit gugur
func _resolve_equipment_wear_and_loss(warehouse: Array, casualties: Dictionary, severity: float, seed_val: int) -> Dictionary:
	var lost_count: int = 0
	var damaged_count: int = 0
	var role_map: Dictionary = {
		"SWORDSMAN": "SWORD",
		"SHIELD_INFANTRY": "SHIELD",
		"SPEARMAN": "SPEAR",
		"ARCHER": "BOW",
		"HEAVY_INFANTRY": "HEAVY_ARMOR"
	}
	
	# 1. Sesuai rule baru Phase 3D: Prajurit yang selamat perlengkapannya tetap 100% durability (tidak ada aus normal).
	# Hanya prajurit yang gugur (casualties) yang memicu casualty-equipment resolution (35% destroyed, 65% damaged).
			
	# 2. Kehilangan perlengkapan akibat prajurit yang gugur (Casualty-Equipment Loss)
	for role in casualties:
		var deaths: int = int(casualties[role])
		if deaths <= 0:
			continue
		var eq_role: String = str(role_map.get(role, ""))
		if eq_role.is_empty():
			continue
			
		# Cari equipment yang sesuai
		for i in range(deaths):
			for item in warehouse:
				if item is EquipmentModel:
					var eq: EquipmentModel = item as EquipmentModel
					if eq.role_type == eq_role and eq.quantity > 0:
						# Seeded roll: 35% hilang total, 65% rusak berat diselamatkan
						var roll: float = _seeded_float(seed_val, eq_role, i * 17)
						if roll < 0.35:
							eq.quantity -= 1
							lost_count += 1
						else:
							eq.apply_wear(40)
							damaged_count += 1
						break
						
	return {
		"lost_items": lost_count,
		"damaged_items": damaged_count
	}


## Evaluasi kelangsungan hidup Hero deterministik (Hero Survival & Death)
func _resolve_hero_survival_and_death(heroes: Array, breach_threat: int, threat_budget: int, fortress_destroyed: bool, wave_num: int, seed_val: int) -> Dictionary:
	var killed_heroes: Array = []
	var survived_heroes: Array = []
	
	for h in heroes:
		if not (h is HeroModel):
			continue
		var hero: HeroModel = h as HeroModel
		if not hero.is_alive:
			continue # Hero yang sudah mati tidak diproses lagi
			
		var breach_ratio: float = float(breach_threat) / float(maxi(1, threat_budget))
		var base_danger: float = 0.0
		
		if fortress_destroyed:
			# Benteng runtuh: bahaya tinggi (50% - 90%), TETAPI tidak otomatis 100% mati
			base_danger = 0.50 + 0.40 * clampf(breach_ratio, 0.0, 1.0)
		else:
			if breach_threat <= 0:
				base_danger = 0.0 # Tidak ada bahaya jika musuh tertahan total
			else:
				base_danger = 0.05 + 0.35 * clampf(breach_ratio, 0.0, 1.0)
				
		# Faktor kelelahan hero (fatigue tinggi = risiko kematian bertambah)
		var fatigue_factor: float = 1.0 + (float(hero.fatigue) / 100.0) * 0.60
		# Faktor pertahanan hero (def tinggi memitigasi bahaya)
		var def_factor: float = 80.0 / (80.0 + float(hero.get_effective_def()))
		
		var death_prob: float = clampf(base_danger * fatigue_factor * def_factor, 0.0, 0.85)
		var roll: float = _seeded_float(seed_val, hero.hero_id, wave_num * 31)
		
		if roll < death_prob and base_danger > 0.0:
			hero.mark_dead()
			killed_heroes.append(hero.hero_id)
		else:
			survived_heroes.append(hero.hero_id)
			
	return {
		"killed": killed_heroes,
		"survived": survived_heroes
	}


func _seeded_float(seed_val: int, key: String, step_num: int) -> float:
	var h: int = seed_val ^ (step_num * 1274126177)
	for b in key.to_utf8_buffer():
		h = (h * 31 + int(b)) ^ 0x45d9f3b
	h = (h ^ (h >> 15)) * 0x45d9f3b
	return float(abs(h % 10000)) / 10000.0


# ==============================================================================
# PHASE 4B BATTLE EXP FORMULA & DETERMINISTIC DISTRIBUTION
# ==============================================================================

## Menghitung total EXP pertempuran kanonikal untuk gelombang tertentu:
## floor(60.0 * (1.0 + wave / 15.0))
static func calculate_battle_exp(wave_num: int) -> int:
	return int(floor(60.0 * (1.0 + float(wave_num) / 15.0)))


## Membagikan total battle EXP secara merata dan deterministik kepada hero yang bertahan hidup
static func distribute_battle_exp(total_exp: int, surviving_heroes: Array) -> Dictionary:
	var distribution: Dictionary = {}
	if surviving_heroes.is_empty() or total_exp <= 0:
		return distribution

	var sorted_heroes: Array = surviving_heroes.duplicate()
	sorted_heroes.sort_custom(func(a: HeroModel, b: HeroModel) -> bool:
		return a.hero_id < b.hero_id
	)

	var count: int = sorted_heroes.size()
	var base_share: int = total_exp / count
	var remainder: int = total_exp % count

	var total_distributed: int = 0
	for i in range(count):
		var h: HeroModel = sorted_heroes[i] as HeroModel
		var share: int = base_share + (1 if i < remainder else 0)
		h.add_exp(share)
		distribution[h.hero_id] = share
		total_distributed += share

	assert(total_distributed <= total_exp, "Total distributed EXP melebihi total EXP yang diberikan")
	return distribution


# ==============================================================================
# PHASE 8B: UNIFIED LANE TARGETING, REMAINING THREAT, DELAYED BOSS & CLASSIFIED REWARDS
# ==============================================================================

## Aturan targeting tunggal seluruh monster Phase 8B:
## 1. Unit player terdekat yang masih hidup pada lane yang sama (front zone -> rear zone).
## 2. Jika lane kosong -> Wall.
## Tidak ada role targeting khusus untuk Bat, Orc, Golem, Elite, maupun Boss.
func select_monster_target(
	enemy_group: EnemyGroup,
	deployments: Array,
	party_heroes: Array,
	party_tactical_zone: int
) -> Dictionary:
	if enemy_group == null:
		return {"target_type": "NONE", "tactical_zone": 0}

	var front_tz: int = enemy_group.get_front_tactical_zone_for_lane()
	var rear_tz: int = enemy_group.get_rear_tactical_zone_for_lane()

	# Urutan pencarian terdekat di lane yang sama berdasarkan posisi monster saat ini
	var search_zones: Array[int] = []
	if enemy_group.tactical_zone == rear_tz:
		search_zones = [rear_tz, front_tz]
	else:
		search_zones = [front_tz, rear_tz]

	for tz in search_zones:
		var has_hero: bool = false
		if party_tactical_zone == tz:
			for h in party_heroes:
				if h is HeroModel and (h as HeroModel).is_alive:
					has_hero = true
					break
		var soldier_group_id: String = ""
		for comp in deployments:
			if comp is DeploymentComposition:
				var dc: DeploymentComposition = comp as DeploymentComposition
				if dc.count > 0 and dc.tactical_zone == tz:
					soldier_group_id = dc.composition_id
					break
		if has_hero or not soldier_group_id.is_empty():
			return {
				"target_type": "PLAYER_UNIT",
				"tactical_zone": tz,
				"lane": enemy_group.lane,
				"has_party_hero": has_hero,
				"soldier_group_id": soldier_group_id
			}

	return {
		"target_type": "WALL",
		"tactical_zone": rear_tz,
		"lane": enemy_group.lane
	}


## Menghitung Remaining Threat aktual berdasarkan monster hidup yang termasuk dalam Threat Budget.
## Boss di luar Threat Budget tidak masuk hitungan.
static func calculate_remaining_threat(enemy_groups: Array) -> float:
	var total: float = 0.0
	for g in enemy_groups:
		if g is EnemyGroup:
			total += (g as EnemyGroup).get_remaining_threat()
	return total


## Trigger Delayed Boss Spawn:
## Boss spawn tepat SATU KALI per battle ketika remaining_threat <= initial_threat_budget * threshold_ratio (50%).
static func should_trigger_boss_spawn(
	remaining_threat: float,
	initial_threat_budget: float,
	threshold_ratio: float = 0.50,
	boss_already_spawned: bool = false
) -> bool:
	if boss_already_spawned:
		return false
	if initial_threat_budget <= 0.0:
		return false
	return remaining_threat <= (initial_threat_budget * threshold_ratio) + 0.0001


## Menghitung hadiah Monster Core terklasifikasi (BASIC / ELITE / BOSS) dan Monster Material
## terpisah per monster/family berdasarkan monster yang BENAR-BENAR defeated.
## - Boss Core hanya diberikan jika Boss benar-benar defeated (bukan pada kematian pertama sebelum resurrection).
## - Monster Material selalu terpisah dari Monster Core.
static func calculate_classified_battle_rewards(
	group_records: Array,
	is_victory: bool,
	is_game_over: bool
) -> Dictionary:
	var cores: Dictionary = {
		MonsterTaxonomyScript.CORE_BASIC: 0,
		MonsterTaxonomyScript.CORE_ELITE: 0,
		MonsterTaxonomyScript.CORE_BOSS: 0
	}
	var materials: Dictionary = {}

	if not is_victory or is_game_over:
		return {
			"reward_eligibility": false,
			"monster_cores": cores,
			"total_monster_cores": 0,
			"monster_materials": materials
		}

	var total_cores: int = 0
	for rec in group_records:
		if not (rec is Dictionary):
			continue
		var r: Dictionary = rec as Dictionary
		var eg: EnemyGroup = r.get("group", null) as EnemyGroup
		if eg == null:
			continue
		var initial_qty: int = maxi(0, int(r.get("initial_quantity", 0)))
		var defeated_qty: int = 0
		if eg.monster_class == MonsterTaxonomyScript.CLASS_BOSS or eg.is_boss:
			# Boss Core HANYA diberikan setelah Boss benar-benar defeated (setelah resurrection habis)
			defeated_qty = initial_qty if eg.is_defeated() else 0
		else:
			defeated_qty = maxi(0, initial_qty - eg.quantity)

		if defeated_qty <= 0:
			continue

		var core_key: String = eg.monster_core_type
		if not MonsterTaxonomyScript.is_valid_monster_core_type(core_key):
			core_key = MonsterTaxonomyScript.get_core_type_for_class(eg.monster_class)
		if MonsterTaxonomyScript.is_valid_monster_core_type(core_key):
			cores[core_key] = int(cores.get(core_key, 0)) + defeated_qty
			total_cores += defeated_qty

		var mat_id: String = eg.monster_material_id.strip_edges().to_lower()
		if not mat_id.is_empty() and not MonsterTaxonomyScript.is_reserved_core_identifier(mat_id):
			materials[mat_id] = int(materials.get(mat_id, 0)) + defeated_qty

	return {
		"reward_eligibility": true,
		"monster_cores": cores,
		"total_monster_cores": total_cores,
		"monster_materials": materials
	}


# ==============================================================================
# M3: INDIVIDUAL MONSTER ENTITY COMBAT ENGINE (OPTION A — EXCESS DAMAGE DISCARDED)
# ==============================================================================

## Aturan targeting tunggal untuk entitas MonsterEntity individual:
## 1. Unit player terdekat yang masih hidup pada lane yang sama (front zone -> rear zone).
## 2. Jika lane kosong -> Wall.
## Musuh tidak pernah berpindah lane otomatis.
func select_individual_monster_target(
	entity: MonsterEntityScript,
	deployments: Array,
	party_heroes: Array,
	party_tactical_zone: int
) -> Dictionary:
	if entity == null or entity.is_dead():
		return {"target_type": "NONE", "target_kind": MonsterEntityScript.TARGET_NONE, "target_id": "", "tactical_zone": 0}
	return _resolve_lane_target_info(entity.lane, entity.tactical_zone, deployments, party_heroes, party_tactical_zone)


func _resolve_lane_target_info(
	p_lane: String,
	p_current_tz: int,
	deployments: Array,
	party_heroes: Array,
	party_tactical_zone: int
) -> Dictionary:
	var front_tz: int = 2
	var rear_tz: int = 5
	match p_lane:
		MonsterEntityScript.LANE_LEFT:
			front_tz = 1
			rear_tz = 4
		MonsterEntityScript.LANE_RIGHT:
			front_tz = 3
			rear_tz = 6
		_:
			front_tz = 2
			rear_tz = 5

	var search_zones: Array[int] = []
	if p_current_tz == rear_tz:
		search_zones = [rear_tz, front_tz]
	else:
		search_zones = [front_tz, rear_tz]
	for tz in search_zones:
		var hero_id_found: String = ""
		if party_tactical_zone == tz:
			for h in party_heroes:
				if h is HeroModel and (h as HeroModel).is_alive:
					hero_id_found = (h as HeroModel).hero_id
					break
		var soldier_group_id: String = ""
		for comp in deployments:
			if comp is DeploymentComposition:
				var dc: DeploymentComposition = comp as DeploymentComposition
				if dc.count > 0 and dc.tactical_zone == tz:
					soldier_group_id = dc.composition_id
					break
		if not soldier_group_id.is_empty():
			return {
				"target_type": "PLAYER_UNIT",
				"target_kind": MonsterEntityScript.TARGET_SOLDIER,
				"target_id": soldier_group_id,
				"tactical_zone": tz,
				"lane": p_lane,
				"has_party_hero": not hero_id_found.is_empty(),
				"soldier_group_id": soldier_group_id
			}
		if not hero_id_found.is_empty():
			return {
				"target_type": "PLAYER_UNIT",
				"target_kind": MonsterEntityScript.TARGET_HERO,
				"target_id": hero_id_found,
				"tactical_zone": tz,
				"lane": p_lane,
				"has_party_hero": true,
				"soldier_group_id": ""
			}

	return {
		"target_type": "WALL",
		"target_kind": MonsterEntityScript.TARGET_WALL,
		"target_id": "WALL",
		"tactical_zone": rear_tz,
		"lane": p_lane,
		"has_party_hero": false,
		"soldier_group_id": ""
	}


## Remaining Threat aktual berdasarkan seluruh MonsterEntity reguler yang hidup.
## Boss di luar Threat Budget tidak masuk hitungan (0.0).
static func calculate_individual_remaining_threat(monster_entities: Array) -> float:
	var total: float = 0.0
	for item in monster_entities:
		if item is MonsterEntityScript:
			total += (item as MonsterEntityScript).get_remaining_threat()
	return total


## Menerapkan 1 serangan terhadap 1 target MonsterEntity individual dengan:
## - OPTION A (LOCKED): actual_damage = min(effective_damage, target.current_hp); excess damage DIBUANG.
## - Penolakan aman untuk damage <= 0, NaN, Infinity, atau target sudah mati.
## - Mitigasi DEF/MDEF individual (opsional via apply_mitigation).
## - Mekanik individual (Skeleton Knight resurrection, Dullahan resurrection & Phase 2).
func apply_individual_attack_damage(
	target: MonsterEntityScript,
	raw_damage: Variant,
	battle_seed: int = 42,
	next_tick: int = 0,
	roll_index: int = 0,
	aura_sources: Array = [],
	physical_ratio: float = 1.0,
	magic_ratio: float = 0.0,
	apply_mitigation: bool = true
) -> Dictionary:
	if target == null or target.is_dead():
		return {
			"actual_damage": 0,
			"discarded_excess": 0,
			"mitigated_damage": 0,
			"resurrected": false,
			"resurrection_count": target.resurrection_count if target != null else 0,
			"phase_2_triggered_now": false,
			"phase_2_activated": target.phase_2_activated if target != null else false,
			"defeated": target == null or target.is_dead()
		}

	var t: int = typeof(raw_damage)
	if t != TYPE_INT and t != TYPE_FLOAT:
		return {
			"actual_damage": 0,
			"discarded_excess": 0,
			"mitigated_damage": 0,
			"resurrected": false,
			"resurrection_count": target.resurrection_count,
			"phase_2_triggered_now": false,
			"phase_2_activated": target.phase_2_activated,
			"defeated": false
		}
	var raw_f: float = float(raw_damage)
	if is_nan(raw_f) or is_inf(raw_f) or raw_f <= 0.0:
		return {
			"actual_damage": 0,
			"discarded_excess": 0,
			"mitigated_damage": 0,
			"resurrected": false,
			"resurrection_count": target.resurrection_count,
			"phase_2_triggered_now": false,
			"phase_2_activated": target.phase_2_activated,
			"defeated": false
		}

	var final_dmg: int = int(floor(raw_f))
	if final_dmg <= 0:
		return {
			"actual_damage": 0,
			"discarded_excess": 0,
			"mitigated_damage": 0,
			"resurrected": false,
			"resurrection_count": target.resurrection_count,
			"phase_2_triggered_now": false,
			"phase_2_activated": target.phase_2_activated,
			"defeated": false
		}

	if apply_mitigation:
		var eff: Dictionary = target.get_effective_combat_stats(aura_sources)
		var eff_def_f: float = float(target.def) * float(eff.get("def_multiplier", 1.0))
		var eff_mdef_f: float = float(target.mdef) * float(eff.get("mdef_multiplier", 1.0))
		var p_ratio: float = clampf(physical_ratio, 0.0, 1.0)
		var m_ratio: float = clampf(magic_ratio, 0.0, 1.0)
		if p_ratio + m_ratio <= 0.0001:
			p_ratio = 1.0
			m_ratio = 0.0
		var raw_magic: int = int(round(float(final_dmg) * m_ratio))
		var raw_phys: int = maxi(0, final_dmg - raw_magic)
		var mitigated_total: int = 0
		if raw_phys > 0:
			mitigated_total += calculate_mitigated_damage(raw_phys, eff_def_f)
		if raw_magic > 0:
			mitigated_total += calculate_mitigated_damage(raw_magic, eff_mdef_f)
		final_dmg = maxi(1, mitigated_total)

	if target.has_combat_mechanics():
		var m_res: Dictionary = target.apply_damage_with_mechanics(final_dmg, battle_seed, roll_index, next_tick)
		m_res["mitigated_damage"] = final_dmg
		return m_res

	var a_res: Dictionary = target.apply_damage_option_a(final_dmg, next_tick)
	return {
		"actual_damage": int(a_res.get("actual_damage", 0)),
		"discarded_excess": int(a_res.get("discarded_excess", 0)),
		"mitigated_damage": final_dmg,
		"resurrected": false,
		"resurrection_count": target.resurrection_count,
		"phase_2_triggered_now": false,
		"phase_2_activated": target.phase_2_activated,
		"defeated": bool(a_res.get("killed", false))
	}


## Menjalankan 1 tick simulasi taktis individual berbasis MonsterEntity (M3).
## Menggunakan spatial partitioning 6 zona + cache aura terdeduplikasi agar efisien hingga Wave 99/100.
func step_individual_simulation_tick(current_tick: int, battle_context: Dictionary) -> Dictionary:
	assert(current_tick >= 0, "current_tick tidak boleh negatif")
	var next_tick: int = current_tick + 1

	var monster_entities: Array = battle_context.get("monster_entities", [])
	var deployments: Array = battle_context.get("deployments", [])
	var party_heroes: Array = battle_context.get("party_heroes", [])
	var fortress: FortressModel = battle_context.get("fortress", null)
	var commander_intents: Dictionary = battle_context.get("commander_intents", {})
	var accumulated_pressure: Dictionary = battle_context.get("accumulated_pressure", {}).duplicate(true)
	var battle_seed: int = int(battle_context.get("battle_seed", 42))
	var party_zone: String = str(battle_context.get("party_zone", BattlefieldZoneScript.ZONE_GATE)).to_upper().strip_edges()
	var party_tactical_zone: int = int(battle_context.get("party_tactical_zone", 0))
	if party_tactical_zone < 1 or party_tactical_zone > 6:
		party_tactical_zone = _canonical_zone_to_tactical_zone(party_zone)

	var events: Array[Dictionary] = []
	var zone_pressure: Dictionary = {}
	var casualties: Dictionary = {}
	var wall_damage_this_tick: int = 0
	var total_discarded_excess_this_tick: int = 0

	# Pre-index defender presence & lane targeting (O(1) per monster, bukan O(N * D))
	var zone_has_defender: Array[bool] = [false, false, false, false, false, false, false]
	for tz_i in range(1, 7):
		zone_has_defender[tz_i] = _has_living_defender_in_tactical_zone(tz_i, deployments, party_heroes, party_tactical_zone)

	var lane_target_front: Dictionary = {}
	var lane_target_rear: Dictionary = {}
	for lane_id in MonsterEntityScript.VALID_LANES:
		lane_target_front[lane_id] = _resolve_lane_target_info(lane_id, 0, deployments, party_heroes, party_tactical_zone)
		var r_tz: int = 4 if lane_id == MonsterEntityScript.LANE_LEFT else (6 if lane_id == MonsterEntityScript.LANE_RIGHT else 5)
		lane_target_rear[lane_id] = _resolve_lane_target_info(lane_id, r_tz, deployments, party_heroes, party_tactical_zone)

	# 1. Pergerakan & Penentuan Target Individual (Single O(N) Pass + Spatial Partitioning ke 6 Zona)
	var zone_buckets: Array = [[], [], [], [], [], [], []]
	var dedup_aura_sources: Array = []
	var aura_key_counts: Dictionary = {} # "<trait_id>|<lane>|<tz>" -> int (maks 2 agar exclude_self akurat dlm O(1))

	for item in monster_entities:
		if not (item is MonsterEntityScript):
			continue
		var ent: MonsterEntityScript = item as MonsterEntityScript
		if ent.is_dead():
			continue

		# Arrival timing individual di Northern Approach (tactical_zone == 0)
		if ent.tactical_zone == 0 and ent.arrival_delay_ticks > 0:
			ent.arrival_delay_ticks -= 1
			ent.movement_state = MonsterEntityScript.MOVE_QUEUED
			ent.combat_state = MonsterEntityScript.COMBAT_IDLE
			continue

		# Update target individual berdasarkan lane (unit terdekat di lane -> Wall) tanpa alokasi string ulang
		var is_rear: bool = ent.tactical_zone >= 4 and ent.tactical_zone <= 6
		var tgt_info: Dictionary = (lane_target_rear[ent.lane] if is_rear else lane_target_front[ent.lane]) as Dictionary
		ent.target_kind = str(tgt_info["target_kind"])
		ent.target_id = str(tgt_info["target_id"])

		var engaged_in_zone: bool = ent.tactical_zone >= 1 and zone_has_defender[ent.tactical_zone]
		if engaged_in_zone:
			ent.movement_state = MonsterEntityScript.MOVE_HOLDING
			ent.combat_state = MonsterEntityScript.COMBAT_ENGAGED
		else:
			ent.ticks_until_advance -= 1
			if ent.ticks_until_advance <= 0:
				ent.ticks_until_advance = maxi(1, ent.move_speed_ticks)
				if ent.tactical_zone == 0:
					if ent.approach_distance > 0:
						ent.approach_distance -= 1
						ent.movement_state = MonsterEntityScript.MOVE_ADVANCING
						ent.combat_state = MonsterEntityScript.COMBAT_APPROACHING
					else:
						ent.tactical_zone = ent.get_front_tactical_zone_for_lane()
						ent.at_wall = false
						if zone_has_defender[ent.tactical_zone]:
							ent.movement_state = MonsterEntityScript.MOVE_HOLDING
							ent.combat_state = MonsterEntityScript.COMBAT_ENGAGED
						else:
							ent.movement_state = MonsterEntityScript.MOVE_ADVANCING
							ent.combat_state = MonsterEntityScript.COMBAT_APPROACHING
				elif ent.tactical_zone in [1, 2, 3]:
					ent.tactical_zone = ent.get_rear_tactical_zone_for_lane()
					ent.at_wall = true
					if zone_has_defender[ent.tactical_zone]:
						ent.movement_state = MonsterEntityScript.MOVE_HOLDING
						ent.combat_state = MonsterEntityScript.COMBAT_ENGAGED
					else:
						ent.movement_state = MonsterEntityScript.MOVE_AT_WALL
						ent.combat_state = MonsterEntityScript.COMBAT_ATTACKING_WALL
				elif ent.tactical_zone in [4, 5, 6]:
					ent.at_wall = true
					ent.movement_state = MonsterEntityScript.MOVE_AT_WALL
					ent.combat_state = MonsterEntityScript.COMBAT_ATTACKING_WALL
			else:
				if ent.tactical_zone in [4, 5, 6] and ent.at_wall:
					ent.movement_state = MonsterEntityScript.MOVE_AT_WALL
					ent.combat_state = MonsterEntityScript.COMBAT_ATTACKING_WALL
				else:
					ent.movement_state = MonsterEntityScript.MOVE_ADVANCING
					ent.combat_state = MonsterEntityScript.COMBAT_APPROACHING

		if ent.tactical_zone >= 1 and ent.tactical_zone <= 6:
			(zone_buckets[ent.tactical_zone] as Array).append(ent)
		if ent.has_active_aura():
			var a_tid: String = str(ent.aura_config.get("trait_id", ent.monster_id))
			var a_key: String = "%s|%s|%d" % [a_tid, ent.lane, ent.tactical_zone]
			var a_cnt: int = int(aura_key_counts.get(a_key, 0))
			if a_cnt < 2:
				aura_key_counts[a_key] = a_cnt + 1
				dedup_aura_sources.append(ent)

	# Focus target intent (jika ada)
	var focus_target: String = ""
	for c_id in commander_intents:
		var intent_data: Dictionary = commander_intents[c_id]
		if intent_data.get("intent") in [CommanderCommandScript.TYPE_FOCUS_TARGET, "FOCUS"]:
			focus_target = str(intent_data.get("focus_target", "")).to_upper().strip_edges()
			break

	# 2. Evaluasi Pertempuran, Intersepsi Defender, Option A Damage, Blood Drain & Wall per Zone (1..6)
	var canonical_zone_press_acc: Dictionary = {}
	for zid in BattlefieldZoneScript.VALID_ZONES:
		canonical_zone_press_acc[zid] = 0

	for tz in range(1, 7):
		var canonical_z: String = _tactical_zone_to_canonical_zone(tz)
		var living_in_tz: Array = zone_buckets[tz] as Array

		var heroes_in_this_tz: Array = []
		if party_tactical_zone == tz:
			for h in party_heroes:
				if h is HeroModel and (h as HeroModel).is_alive:
					heroes_in_this_tz.append(h)

		var deps_in_this_tz: Array = []
		for comp in deployments:
			if comp is DeploymentComposition:
				var dc: DeploymentComposition = comp as DeploymentComposition
				if dc.count > 0 and dc.tactical_zone == tz:
					deps_in_this_tz.append(dc)

		var def_power: Dictionary = _calculate_tactical_zone_defender_power(deps_in_this_tz, heroes_in_this_tz, canonical_z, commander_intents)
		var total_atk: float = float(def_power.get("total_atk", 0.0))
		var physical_atk: float = float(def_power.get("physical_atk", total_atk))
		var magic_atk: float = float(def_power.get("magic_atk", 0.0))
		var total_def: float = float(def_power.get("total_def", 0.0))
		var total_soldiers: int = int(def_power.get("total_soldiers", 0))
		var has_living_defenders: bool = (total_soldiers > 0) or (not heroes_in_this_tz.is_empty())

		# A. Serangan Defender -> MonsterEntity Individual (OPTION A: Excess Damage Discarded!)
		if total_atk > 0.0 and not living_in_tz.is_empty():
			var phys_ratio: float = clampf(physical_atk / total_atk, 0.0, 1.0)
			var magic_ratio: float = clampf(magic_atk / total_atk, 0.0, 1.0)
			var dmg_pool: int = maxi(1, int(ceil(total_atk * 0.25)))
			var striker_count: int = maxi(1, heroes_in_this_tz.size() + deps_in_this_tz.size())
			var base_strike: int = dmg_pool / striker_count
			var rem_strike: int = dmg_pool % striker_count

			for s_idx in range(striker_count):
				var strike_raw: int = base_strike + (1 if s_idx < rem_strike else 0)
				if strike_raw <= 0:
					continue
				var target_ent: MonsterEntityScript = _select_defender_target_entity(living_in_tz, focus_target)
				if target_ent == null:
					break
				var atk_res: Dictionary = apply_individual_attack_damage(
					target_ent,
					strike_raw,
					battle_seed,
					next_tick,
					s_idx,
					dedup_aura_sources,
					phys_ratio,
					magic_ratio,
					true
				)
				total_discarded_excess_this_tick += int(atk_res.get("discarded_excess", 0))
				if bool(atk_res.get("resurrected", false)):
					events.append({
						"type": "ENEMY_RESURRECTED",
						"entity_id": target_ent.entity_id,
						"content_id": target_ent.monster_id,
						"resurrection_count": int(atk_res.get("resurrection_count", target_ent.resurrection_count)),
						"restored_hp": target_ent.current_hp,
						"tick": next_tick
					})
				if bool(atk_res.get("phase_2_triggered_now", false)):
					events.append({
						"type": "BOSS_PHASE_2",
						"entity_id": target_ent.entity_id,
						"content_id": target_ent.monster_id,
						"tick": next_tick
					})
				if bool(atk_res.get("defeated", false)):
					events.append({
						"type": "ENEMY_DEFEATED",
						"entity_id": target_ent.entity_id,
						"content_id": target_ent.monster_id,
						"zone": canonical_z,
						"tactical_zone": tz,
						"lane": target_ent.lane,
						"discarded_excess": int(atk_res.get("discarded_excess", 0)),
						"tick": next_tick
					})

		# Hitung tekanan serangan masing-masing MonsterEntity hidup pasca-volley defender (O(1) precomputed aura per zone)
		var zone_lane: String = MonsterEntityScript.LANE_LEFT if (tz == 1 or tz == 4) else (MonsterEntityScript.LANE_RIGHT if (tz == 3 or tz == 6) else MonsterEntityScript.LANE_CENTER)
		var zone_auras: Array = []
		if not dedup_aura_sources.is_empty():
			for a_src in dedup_aura_sources:
				var src_e: MonsterEntityScript = a_src as MonsterEntityScript
				if src_e != null and src_e.is_alive and src_e.current_hp > 0 and (src_e.tactical_zone == tz or (src_e.lane == zone_lane and src_e.tactical_zone > 0)):
					zone_auras.append(src_e)

		var surviving_press: int = 0
		var blood_drain_entries: Array = [] # [{entity, press}] untuk atribusi individual Bloodwing Bat
		var has_zone_auras: bool = not zone_auras.is_empty()
		for raw_e in living_in_tz:
			var ent: MonsterEntityScript = raw_e as MonsterEntityScript
			if not ent.is_alive or ent.current_hp <= 0:
				continue
			var e_press: int = 0
			if not has_zone_auras and not ent.phase_2_activated and ent.hp_threshold_buffs.is_empty():
				e_press = maxi(1, int(ceil(float(ent._atk) * ent._attack_speed)))
			else:
				e_press = ent.compute_effective_pressure_fast(zone_auras)
			surviving_press += e_press
			if ent.blood_drain_ratio > 0.0:
				blood_drain_entries.append({"entity": ent, "press": e_press})

		canonical_zone_press_acc[canonical_z] = int(canonical_zone_press_acc.get(canonical_z, 0)) + surviving_press

		# B. Tekanan musuh terhadap player unit (jika ada) atau langsung ke WALL (jika rear zone 4..6 kosong)
		if surviving_press > 0:
			var absorbed: int = mini(surviving_press, int(floor(total_def * 0.40)))
			var net_press: int = maxi(0, surviving_press - absorbed)

			if has_living_defenders:
				if net_press > 0 and not blood_drain_entries.is_empty():
					for bd in blood_drain_entries:
						var bd_ent: MonsterEntityScript = bd["entity"] as MonsterEntityScript
						var my_p: int = int(bd["press"])
						var my_actual_dmg: int = net_press if my_p == surviving_press else int(floor(float(net_press) * (float(my_p) / float(maxi(1, surviving_press)))))
						var healed: int = bd_ent.apply_blood_drain(my_actual_dmg)
						if healed > 0:
							events.append({
								"type": "BLOOD_DRAIN_HEAL",
								"entity_id": bd_ent.entity_id,
								"target": "DEFENDER",
								"healed": healed,
								"actual_damage": my_actual_dmg,
								"tick": next_tick
							})

				if total_soldiers > 0 and net_press > 0:
					var acc_key: String = "ZONE_%d" % tz
					var curr_acc: int = int(accumulated_pressure.get(acc_key, accumulated_pressure.get(canonical_z, 0))) + net_press
					accumulated_pressure[acc_key] = curr_acc
					accumulated_pressure[canonical_z] = curr_acc

					for dep in deps_in_this_tz:
						if dep.count > 0:
							var cas_res: Dictionary = resolve_soldier_casualties(dep, int(accumulated_pressure.get(acc_key, 0)))
							if cas_res["casualties"] > 0:
								var r_type: String = str(cas_res["role"])
								var deaths_count: int = int(cas_res["casualties"])
								casualties[r_type] = int(casualties.get(r_type, 0)) + deaths_count
								accumulated_pressure[acc_key] = int(cas_res["remaining_pressure"])
								accumulated_pressure[canonical_z] = int(cas_res["remaining_pressure"])
								dep.count = maxi(0, dep.count - deaths_count)
								events.append({
									"type": "SOLDIER_CASUALTY",
									"role": r_type,
									"count": deaths_count,
									"zone": canonical_z,
									"tactical_zone": tz,
									"tick": next_tick
								})

				if not heroes_in_this_tz.is_empty() and net_press > 0:
					for h in heroes_in_this_tz:
						if h is HeroModel and (h as HeroModel).is_alive:
							var hero_obj: HeroModel = h as HeroModel
							hero_obj.add_fatigue(1)
							var died: bool = resolve_hero_danger(
								hero_obj,
								net_press,
								100,
								fortress != null and fortress.is_destroyed(),
								next_tick,
								battle_seed
							)
							if died:
								events.append({
									"type": "HERO_DEATH",
									"hero_id": hero_obj.hero_id,
									"zone": canonical_z,
									"tactical_zone": tz,
									"tick": next_tick
								})
			elif tz in [4, 5, 6] and fortress != null:
				var wall_raw: int = maxi(1, int(ceil(float(surviving_press) * 0.45)))
				var actual_wall_dmg: int = fortress.take_damage(wall_raw)
				if canonical_z == BattlefieldZoneScript.ZONE_WALL and fortress.wall_hp > 0:
					fortress.damage_wall(mini(fortress.wall_hp, actual_wall_dmg))
				elif canonical_z == BattlefieldZoneScript.ZONE_GATE and fortress.gate_hp > 0:
					fortress.damage_gate(mini(fortress.gate_hp, actual_wall_dmg))

				if actual_wall_dmg > 0:
					wall_damage_this_tick += actual_wall_dmg
					events.append({
						"type": "WALL_DAMAGE",
						"target": "WALL",
						"damage": actual_wall_dmg,
						"tactical_zone": tz,
						"destroyed": fortress.is_destroyed(),
						"tick": next_tick
					})
					if not blood_drain_entries.is_empty():
						for bd in blood_drain_entries:
							var bd_ent: MonsterEntityScript = bd["entity"] as MonsterEntityScript
							var my_pw: int = int(bd["press"])
							var my_wall_dmg: int = actual_wall_dmg if my_pw == surviving_press else int(floor(float(actual_wall_dmg) * (float(my_pw) / float(maxi(1, surviving_press)))))
							var healed_w: int = bd_ent.apply_blood_drain(my_wall_dmg)
							if healed_w > 0:
								events.append({
									"type": "BLOOD_DRAIN_HEAL",
									"entity_id": bd_ent.entity_id,
									"target": "WALL",
									"healed": healed_w,
									"actual_damage": my_wall_dmg,
									"tick": next_tick
								})

	# 2B. Delayed Boss Spawn Individual (remaining_threat <= initial_tb * 50%, tepat 1x per battle)
	var boss_spawned_now: bool = false
	var boss_already_spawned: bool = bool(battle_context.get("boss_spawned", false))
	var pending_boss_entity: MonsterEntityScript = battle_context.get("pending_boss_entity", null) as MonsterEntityScript
	var initial_tb: float = float(battle_context.get("initial_threat_budget", 0.0))
	var spawn_threshold: float = float(battle_context.get("boss_spawn_threshold_ratio", 0.50))
	var remaining_threat: float = calculate_individual_remaining_threat(monster_entities)

	if pending_boss_entity != null and should_trigger_boss_spawn(remaining_threat, initial_tb, spawn_threshold, boss_already_spawned):
		var b_lane: String = str(battle_context.get("boss_lane", pending_boss_entity.lane)).strip_edges().to_upper()
		if b_lane in MonsterEntityScript.VALID_LANES:
			pending_boss_entity.lane = b_lane
		pending_boss_entity.tactical_zone = 0
		pending_boss_entity.approach_distance = maxi(1, int(battle_context.get("boss_approach_distance", pending_boss_entity.approach_distance)))
		pending_boss_entity.arrival_delay_ticks = 0
		pending_boss_entity.at_wall = false
		pending_boss_entity.movement_state = MonsterEntityScript.MOVE_ADVANCING
		pending_boss_entity.combat_state = MonsterEntityScript.COMBAT_APPROACHING
		monster_entities.append(pending_boss_entity)
		boss_spawned_now = true
		boss_already_spawned = true
		battle_context["boss_spawned"] = true
		events.append({
			"type": "BOSS_SPAWNED",
			"entity_id": pending_boss_entity.entity_id,
			"content_id": pending_boss_entity.monster_id,
			"lane": pending_boss_entity.lane,
			"tactical_zone": pending_boss_entity.tactical_zone,
			"approach_distance": pending_boss_entity.approach_distance,
			"remaining_threat": remaining_threat,
			"threshold": initial_tb * spawn_threshold,
			"tick": next_tick
		})

	zone_pressure = canonical_zone_press_acc

	# 3. Penyelesaian Pertempuran (Wall HP <= 0 -> GAME OVER mengalahkan Victory)
	var all_enemies_defeated: bool = true
	var found_boss_entity: MonsterEntityScript = null
	for item in monster_entities:
		if item is MonsterEntityScript:
			var e: MonsterEntityScript = item as MonsterEntityScript
			if e.is_boss or e.monster_class == MonsterTaxonomyScript.CLASS_BOSS:
				found_boss_entity = e
			if e.is_entity_alive():
				all_enemies_defeated = false
	if pending_boss_entity != null and not boss_already_spawned:
		all_enemies_defeated = false

	var wall_destroyed: bool = fortress != null and fortress.is_destroyed()
	var is_finished: bool = all_enemies_defeated or wall_destroyed
	var is_victory: bool = all_enemies_defeated and not wall_destroyed
	var is_game_over: bool = wall_destroyed

	var boss_status: String = "NONE"
	if found_boss_entity != null:
		boss_status = "DEFEATED" if found_boss_entity.is_dead() else "ACTIVE"
	elif pending_boss_entity != null:
		boss_status = "DEFEATED" if boss_already_spawned else "PENDING"

	return {
		"tick": next_tick,
		"events": events,
		"zone_pressure": zone_pressure,
		"accumulated_pressure": accumulated_pressure,
		"casualties": casualties,
		"wall_damage": wall_damage_this_tick,
		"discarded_excess_damage": total_discarded_excess_this_tick,
		"initial_threat_budget": initial_tb,
		"remaining_threat": remaining_threat,
		"boss_spawned_now": boss_spawned_now,
		"boss_spawned": boss_already_spawned,
		"boss_status": boss_status,
		"all_enemies_defeated": all_enemies_defeated,
		"is_finished": is_finished,
		"victory": is_victory,
		"game_over": is_game_over
	}


func _select_defender_target_entity(living_in_tz: Array, focus_target: String) -> MonsterEntityScript:
	if not focus_target.is_empty():
		for item in living_in_tz:
			var e: MonsterEntityScript = item as MonsterEntityScript
			if e.is_entity_alive():
				if e.entity_id.to_upper() == focus_target or e.monster_id.to_upper() == focus_target \
					or (focus_target == "BOSS" and (e.is_boss or e.monster_class == MonsterTaxonomyScript.CLASS_BOSS)):
					return e
	for item in living_in_tz:
		var e: MonsterEntityScript = item as MonsterEntityScript
		if e.is_entity_alive():
			return e
	return null


## Menghitung hadiah Monster Core terklasifikasi (BASIC / ELITE / BOSS) dan Monster Material
## dari entitas MonsterEntity individual yang BENAR-BENAR mati final (tepat 1x per kematian).
## - Monster hidup = 0 reward.
## - Monster resurrect (belum mati final) = 0 reward.
## - Guard reward_settled mencegah double reward.
static func calculate_individual_battle_rewards(
	monster_entities: Array,
	is_victory: bool,
	is_game_over: bool
) -> Dictionary:
	var cores: Dictionary = {
		MonsterTaxonomyScript.CORE_BASIC: 0,
		MonsterTaxonomyScript.CORE_ELITE: 0,
		MonsterTaxonomyScript.CORE_BOSS: 0
	}
	var materials: Dictionary = {}

	if not is_victory or is_game_over:
		return {
			"reward_eligibility": false,
			"monster_cores": cores,
			"total_monster_cores": 0,
			"monster_materials": materials
		}

	var total_cores: int = 0
	for item in monster_entities:
		if not (item is MonsterEntityScript):
			continue
		var e: MonsterEntityScript = item as MonsterEntityScript
		var claim: Dictionary = e.claim_death_reward_once()
		if not bool(claim.get("claimed", false)):
			continue

		var core_key: String = str(claim.get("core_type", ""))
		if not MonsterTaxonomyScript.is_valid_monster_core_type(core_key):
			core_key = MonsterTaxonomyScript.get_core_type_for_class(e.monster_class)
		if MonsterTaxonomyScript.is_valid_monster_core_type(core_key):
			cores[core_key] = int(cores.get(core_key, 0)) + 1
			total_cores += 1

		var mat_id: String = str(claim.get("material_id", "")).strip_edges().to_lower()
		if not mat_id.is_empty() and not MonsterTaxonomyScript.is_reserved_core_identifier(mat_id):
			materials[mat_id] = int(materials.get(mat_id, 0)) + 1

	return {
		"reward_eligibility": true,
		"monster_cores": cores,
		"total_monster_cores": total_cores,
		"monster_materials": materials
	}
