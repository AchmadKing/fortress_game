extends SceneTree

## Test Suite M4A — Snapshot Contract & Individual Monster Debug UI Migration
## Memverifikasi seluruh kontrak terkunci Phase 9B M4A:
## - Detached/immutable snapshot contract (monster_entities_summary & monster_entities_data)
## - Hard 512 display limit (presentation-only) + full-population summary counts
## - Full-population exact entity_id lookup & FOCUS_TARGET melampaui batas 512
## - Validasi kelayakan target (reject missing, fuzzy, DEAD, QUEUED, PENDING_BOSS)
## - Siklus hidup Pending Boss tepat 1x (PENDING_BOSS -> ACTIVE -> DEAD) tanpa duplikasi
## - Wall-only Defense UI (tanpa Gate/Fortress HP atau opsi target terpisah)
## - Hidden-tab refresh gating saat battle tick & refresh instan saat tab dibuka
## - Determinisme urutan tampilan & kompatibilitas kontrol pertempuran

const MonsterEntity = preload("res://scripts/domain/model/monster_entity.gd")
const MonsterTaxonomy = preload("res://scripts/domain/content/monster_taxonomy.gd")
const ContentRegistry = preload("res://scripts/domain/content/content_registry.gd")
const Phase8BMonsterCatalog = preload("res://scripts/domain/content/phase8b_monster_catalog.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run_all_tests")


func _run_all_tests() -> void:
	print("=== RUNNING PHASE 9B M4A SNAPSHOT & DEBUG UI MIGRATION TESTS ===")

	var tests: Array[Dictionary] = [
		{"name": "test_01_snapshot_detachment_and_immutability", "fn": Callable(self, "_test_01_snapshot_detachment_and_immutability")},
		{"name": "test_02_empty_entity_population_summary", "fn": Callable(self, "_test_02_empty_entity_population_summary")},
		{"name": "test_03_exact_512_entities_not_truncated", "fn": Callable(self, "_test_03_exact_512_entities_not_truncated")},
		{"name": "test_04_more_than_512_entities_capped_and_full_summary", "fn": Callable(self, "_test_04_more_than_512_entities_capped_and_full_summary")},
		{"name": "test_05_all_required_record_fields_present", "fn": Callable(self, "_test_05_all_required_record_fields_present")},
		{"name": "test_06_deterministic_display_ordering_across_repeated_snapshots", "fn": Callable(self, "_test_06_deterministic_display_ordering_across_repeated_snapshots")},
		{"name": "test_07_search_entity_outside_first_512_full_population", "fn": Callable(self, "_test_07_search_entity_outside_first_512_full_population")},
		{"name": "test_08_exact_id_focus_target_outside_first_512_and_simulated", "fn": Callable(self, "_test_08_exact_id_focus_target_outside_first_512_and_simulated")},
		{"name": "test_09_invalid_dead_queued_pending_boss_target_validation", "fn": Callable(self, "_test_09_invalid_dead_queued_pending_boss_target_validation")},
		{"name": "test_10_pending_boss_appears_once_and_transitions_pending_active_dead", "fn": Callable(self, "_test_10_pending_boss_appears_once_and_transitions_pending_active_dead")},
		{"name": "test_11_wall_only_hp_presentation_and_no_gate_fortress_target_options", "fn": Callable(self, "_test_11_wall_only_hp_presentation_and_no_gate_fortress_target_options")},
		{"name": "test_12_hidden_tabs_not_refreshed_every_battle_tick_and_refresh_on_open", "fn": Callable(self, "_test_12_hidden_tabs_not_refreshed_every_battle_tick_and_refresh_on_open")},
		{"name": "test_13_debug_ui_individual_entity_display_and_existing_battle_controls", "fn": Callable(self, "_test_13_debug_ui_individual_entity_display_and_existing_battle_controls")},
		{"name": "test_14_combat_outcome_parity_unaffected_by_512_display_cap", "fn": Callable(self, "_test_14_combat_outcome_parity_unaffected_by_512_display_cap")},
		{"name": "test_15_debug_battlefield_has_exact_six_tactical_zones_and_labels", "fn": Callable(self, "_test_15_debug_battlefield_has_exact_six_tactical_zones_and_labels")},
		{"name": "test_16_no_separate_gate_fortress_or_wall_zone_cards_exist", "fn": Callable(self, "_test_16_no_separate_gate_fortress_or_wall_zone_cards_exist")},
		{"name": "test_17_wall_has_exactly_one_separate_hp_bar_in_debug_and_battle", "fn": Callable(self, "_test_17_wall_has_exactly_one_separate_hp_bar_in_debug_and_battle")},
		{"name": "test_18_zones_4_5_6_map_strictly_to_rear_l_c_r_never_wall_gate_fortress", "fn": Callable(self, "_test_18_zones_4_5_6_map_strictly_to_rear_l_c_r_never_wall_gate_fortress")},
		{"name": "test_19_monsters_and_friendlies_in_all_six_zones_render_in_correct_zone", "fn": Callable(self, "_test_19_monsters_and_friendlies_in_all_six_zones_render_in_correct_zone")},
		{"name": "test_20_wall_only_game_over_headline_contains_no_fortress_collapse", "fn": Callable(self, "_test_20_wall_only_game_over_headline_contains_no_fortress_collapse")}
	]

	for t in tests:
		MonsterEntity.reset_id_registry_for_testing()
		var ok: bool = bool((t["fn"] as Callable).call())
		if ok:
			_passed += 1
			print("[PASS] %s" % str(t["name"]))
		else:
			_failed += 1
			printerr("[FAIL] %s" % str(t["name"]))

	print("M4A SNAPSHOT & DEBUG UI SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [_passed, _failed, _passed + _failed])
	quit(0 if _failed == 0 else 1)


func _create_session(session_name: String, seed_val: int) -> Dictionary:
	var coord := GameCoordinator.new()
	var ctrl := GameController.new()
	var view := PrototypeDebugView.new()
	root.add_child(ctrl)
	root.add_child(view)
	coord.start_new_session(session_name, seed_val)
	ctrl.setup(coord)
	view.setup(coord, ctrl)
	return {"coord": coord, "ctrl": ctrl, "view": view}


func _cleanup_session(s: Dictionary) -> void:
	if s.has("view") and is_instance_valid(s["view"]):
		(s["view"] as Node).free()
	if s.has("ctrl") and is_instance_valid(s["ctrl"]):
		(s["ctrl"] as Node).free()
	if s.has("coord") and s["coord"] != null:
		(s["coord"] as GameCoordinator)._release_battle_monster_identities()


func _start_goblin_wave_battle(s: Dictionary, wave_num: int, seed_val: int) -> void:
	var coord: GameCoordinator = s["coord"]
	coord.inspect_wave(wave_num)
	coord.start_battle(true)
	coord.init_phase8d_battlefield(wave_num, seed_val, {"wave_family_overrides": {wave_num: MonsterTaxonomy.FAMILY_GOBLIN}})


# ==============================================================================
# TEST 01: Snapshot detachment & immutability
# ==============================================================================
func _test_01_snapshot_detachment_and_immutability() -> bool:
	var s := _create_session("m4a_t01", 101)
	var coord: GameCoordinator = s["coord"]
	coord.inspect_wave()
	coord.start_battle(true)

	var snap: GameStateSnapshot = coord.get_current_state()
	if snap.monster_entities_data.is_empty():
		_cleanup_session(s)
		return false

	# Verify no MonsterEntity references are exposed inside snapshot records
	for rec in snap.monster_entities_data:
		if not (rec is Dictionary):
			_cleanup_session(s)
			return false
		for k in (rec as Dictionary).keys():
			if (rec as Dictionary)[k] is MonsterEntity or (rec as Dictionary)[k] is Object:
				_cleanup_session(s)
				return false

	var first_rec: Dictionary = snap.monster_entities_data[0]
	var target_id: String = str(first_rec["entity_id"])
	var orig_hp: int = int(first_rec["current_hp"])
	var orig_lane: String = str(first_rec["lane"])

	# Mutate snapshot dictionary & summary aggressively
	first_rec["current_hp"] = 1
	first_rec["is_alive"] = false
	first_rec["lane"] = "MUTATED"
	if first_rec.has("traits") and first_rec["traits"] is Array:
		(first_rec["traits"] as Array).append("HACKED_TRAIT")
	snap.monster_entities_summary["total_count"] = 999999

	# Verify authoritative domain entity and fresh snapshot are untouched
	var lookup: Dictionary = coord.lookup_battle_monster_entity(target_id)
	var fresh_snap: GameStateSnapshot = coord.get_current_state()
	var ok: bool = bool(lookup.get("found", false)) \
		and int((lookup["record"] as Dictionary)["current_hp"]) == orig_hp \
		and str((lookup["record"] as Dictionary)["lane"]) == orig_lane \
		and bool((lookup["record"] as Dictionary)["is_alive"]) \
		and not ("HACKED_TRAIT" in (lookup["record"] as Dictionary)["traits"]) \
		and int(fresh_snap.monster_entities_summary["total_count"]) != 999999

	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 02: Empty entity population summary
# ==============================================================================
func _test_02_empty_entity_population_summary() -> bool:
	var s := _create_session("m4a_t02", 102)
	var coord: GameCoordinator = s["coord"]
	var snap: GameStateSnapshot = coord.get_current_state()
	var sum: Dictionary = snap.monster_entities_summary
	var ok: bool = int(sum.get("total_count", -1)) == 0 \
		and int(sum.get("alive_count", -1)) == 0 \
		and int(sum.get("active_count", -1)) == 0 \
		and int(sum.get("queued_count", -1)) == 0 \
		and int(sum.get("pending_boss_count", -1)) == 0 \
		and int(sum.get("dead_count", -1)) == 0 \
		and int(sum.get("displayed_count", -1)) == 0 \
		and (not bool(sum.get("is_truncated", true))) \
		and int(sum.get("truncation_limit", -1)) == 512 \
		and absf(float(sum.get("remaining_threat", -1.0))) < 0.001 \
		and str(sum.get("boss_status", "")) == "NONE" \
		and str(sum.get("boss_entity_id", "x")) == "" \
		and (sum.get("counts_by_lane", {}) as Dictionary).size() == 3 \
		and (sum.get("counts_by_zone", {}) as Dictionary).size() == 7 \
		and snap.monster_entities_data.is_empty()
	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 03: Exactly 512 entities -> not truncated
# ==============================================================================
func _test_03_exact_512_entities_not_truncated() -> bool:
	var s := _create_session("m4a_t03", 103)
	var coord: GameCoordinator = s["coord"]
	coord.inspect_wave()
	coord.start_battle(true)

	# Replace battle entity list with exactly 512 authoritative MonsterEntity instances
	coord._release_battle_monster_identities()
	var reg := coord._ensure_content_registry()
	var gob_data = reg.get_enemy("enemy.goblin")
	var lanes: Array[String] = ["LEFT", "CENTER", "RIGHT"]
	var exact_list: Array = []
	for i in range(512):
		var ent: MonsterEntity = MonsterEntity.from_enemy_content(
			gob_data, lanes[i % 3], 2, "exact512_goblin_%04d" % (i + 1), 0
		)
		exact_list.append(ent)
	coord._battle_monster_entities = exact_list
	coord._battle_pending_boss_entity = null
	coord._battle_boss_spawned = false
	coord._battle_use_individual_combat = true
	coord._rebuild_enemy_group_adapters()
	coord._update_snapshot()

	var snap: GameStateSnapshot = coord.get_current_state()
	var sum: Dictionary = snap.monster_entities_summary
	var seen: Dictionary = {}
	var dup_found: bool = false
	for rec in snap.monster_entities_data:
		var eid: String = str((rec as Dictionary)["entity_id"])
		if seen.has(eid):
			dup_found = true
			break
		seen[eid] = true

	var ok: bool = int(sum["total_count"]) == 512 \
		and int(sum["alive_count"]) == 512 \
		and int(sum["active_count"]) == 512 \
		and int(sum["displayed_count"]) == 512 \
		and (not bool(sum["is_truncated"])) \
		and int(sum["truncation_limit"]) == 512 \
		and snap.monster_entities_data.size() == 512 \
		and (not dup_found)

	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 04: >512 entities -> capped at 512 display, full-population summary
# ==============================================================================
func _test_04_more_than_512_entities_capped_and_full_summary() -> bool:
	var s := _create_session("m4a_t04", 104)
	var coord: GameCoordinator = s["coord"]
	var view: PrototypeDebugView = s["view"]
	_start_goblin_wave_battle(s, 26, 2026) # Wave 26 TB=1200 -> 1,080 Goblin + 30 Warlord = 1,110

	var snap: GameStateSnapshot = coord.get_current_state()
	var sum: Dictionary = snap.monster_entities_summary
	var auth_total: int = coord.get_battle_monster_entities().size()
	if auth_total <= 512:
		_cleanup_session(s)
		return false

	var lane_sum: int = 0
	for k in (sum["counts_by_lane"] as Dictionary).keys():
		lane_sum += int((sum["counts_by_lane"] as Dictionary)[k])
	var zone_sum: int = 0
	for k in (sum["counts_by_zone"] as Dictionary).keys():
		zone_sum += int((sum["counts_by_zone"] as Dictionary)[k])

	var seen: Dictionary = {}
	var dup_found: bool = false
	for rec in snap.monster_entities_data:
		var eid: String = str((rec as Dictionary)["entity_id"])
		if seen.has(eid):
			dup_found = true
			break
		seen[eid] = true

	var trunc_txt: String = view.get_monster_truncation_notice_text()
	var ok: bool = int(sum["total_count"]) == auth_total \
		and int(sum["displayed_count"]) == 512 \
		and snap.monster_entities_data.size() == 512 \
		and bool(sum["is_truncated"]) \
		and int(sum["truncation_limit"]) == 512 \
		and int(sum["alive_count"]) + int(sum["dead_count"]) == auth_total \
		and lane_sum == int(sum["alive_count"]) \
		and zone_sum == int(sum["alive_count"]) \
		and (not dup_found) \
		and ("Showing 512 of %d monsters" % auth_total) in trunc_txt

	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 05: All 26 required documented fields present on presentation records
# ==============================================================================
func _test_05_all_required_record_fields_present() -> bool:
	var s := _create_session("m4a_t05", 105)
	var coord: GameCoordinator = s["coord"]
	coord.inspect_wave()
	coord.start_battle(true)

	var snap: GameStateSnapshot = coord.get_current_state()
	if snap.monster_entities_data.is_empty():
		_cleanup_session(s)
		return false

	var required_keys: Array[String] = [
		"entity_id", "monster_id", "display_name", "family_id",
		"monster_type", "monster_class", "movement_domain", "is_boss",
		"lifecycle_status", "is_alive", "current_hp", "max_hp",
		"lane", "tactical_zone", "approach_distance", "position_in_lane",
		"lateral_offset", "arrival_delay_ticks", "at_wall",
		"movement_state", "combat_state", "target_kind", "target_id",
		"threat_cost", "revive_count", "phase_2_active"
	]
	var rec: Dictionary = snap.monster_entities_data[0]
	for k in required_keys:
		if not rec.has(k):
			printerr("Missing required M4A snapshot key: %s" % k)
			_cleanup_session(s)
			return false

	var ok: bool = not str(rec["entity_id"]).is_empty() \
		and not str(rec["display_name"]).is_empty() \
		and str(rec["lifecycle_status"]) in ["ACTIVE", "QUEUED", "PENDING_BOSS", "DEAD"] \
		and float(rec["threat_cost"]) > 0.0
	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 06: Deterministic display ordering across repeated snapshots
# ==============================================================================
func _test_06_deterministic_display_ordering_across_repeated_snapshots() -> bool:
	var s := _create_session("m4a_t06", 106)
	var coord: GameCoordinator = s["coord"]
	_start_goblin_wave_battle(s, 26, 3026)

	# Mix states: advance one entity into zone 4, kill one, queue one
	var ents: Array = coord.get_battle_monster_entities()
	(ents[5] as MonsterEntity).tactical_zone = 4
	(ents[5] as MonsterEntity).lane = "CENTER"
	(ents[10] as MonsterEntity).apply_damage((ents[10] as MonsterEntity).max_hp, 1)
	(ents[15] as MonsterEntity).arrival_delay_ticks = 3
	(ents[15] as MonsterEntity).movement_state = MonsterEntity.MOVE_QUEUED
	coord._update_snapshot()

	var snap1: GameStateSnapshot = coord.get_current_state().clone()
	coord._update_snapshot()
	var snap2: GameStateSnapshot = coord.get_current_state().clone()

	if snap1.monster_entities_data.size() != 512 or snap2.monster_entities_data.size() != 512:
		_cleanup_session(s)
		return false

	# Repeated snapshots must have identical deterministic order
	for i in range(512):
		if str(snap1.monster_entities_data[i]["entity_id"]) != str(snap2.monster_entities_data[i]["entity_id"]):
			_cleanup_session(s)
			return false

	# Verify sort invariants across consecutive items
	var rank_map := {"ACTIVE": 0, "PENDING_BOSS": 1, "QUEUED": 2, "DEAD": 3}
	var lane_map := {"LEFT": 0, "CENTER": 1, "RIGHT": 2}
	for i in range(511):
		var a: Dictionary = snap1.monster_entities_data[i]
		var b: Dictionary = snap1.monster_entities_data[i + 1]
		var ra: int = int(rank_map.get(str(a["lifecycle_status"]), 3))
		var rb: int = int(rank_map.get(str(b["lifecycle_status"]), 3))
		if ra > rb:
			_cleanup_session(s)
			return false
		if ra == rb:
			var la: int = int(lane_map.get(str(a["lane"]), 3))
			var lb: int = int(lane_map.get(str(b["lane"]), 3))
			if la > lb:
				_cleanup_session(s)
				return false
			if la == lb and int(a["tactical_zone"]) < int(b["tactical_zone"]):
				_cleanup_session(s)
				return false

	_cleanup_session(s)
	return true


# ==============================================================================
# TEST 07: Search entity outside first 512 via full authoritative population
# ==============================================================================
func _test_07_search_entity_outside_first_512_full_population() -> bool:
	var s := _create_session("m4a_t07", 107)
	var coord: GameCoordinator = s["coord"]
	var view: PrototypeDebugView = s["view"]
	_start_goblin_wave_battle(s, 26, 4026)

	var snap: GameStateSnapshot = coord.get_current_state()
	if not bool(snap.monster_entities_summary["is_truncated"]):
		_cleanup_session(s)
		return false

	var displayed_ids: Dictionary = {}
	for rec in snap.monster_entities_data:
		displayed_ids[str((rec as Dictionary)["entity_id"])] = true

	# Find an ACTIVE eligible entity explicitly omitted from the first 512 displayed records
	var beyond_ent: MonsterEntity = null
	for item in coord.get_battle_monster_entities():
		var e: MonsterEntity = item as MonsterEntity
		if e.is_entity_alive() and e.arrival_delay_ticks == 0 and not displayed_ids.has(e.entity_id):
			beyond_ent = e
			break

	if beyond_ent == null:
		_cleanup_session(s)
		return false

	var lookup: Dictionary = view.search_monster_entity_by_id(beyond_ent.entity_id)
	var ui_txt: String = view.get_entity_search_result_text()
	var ok: bool = bool(lookup.get("found", false)) \
		and bool(lookup.get("eligible_for_focus_target", false)) \
		and str(lookup.get("entity_id", "")) == beyond_ent.entity_id \
		and str((lookup["record"] as Dictionary)["lane"]) == beyond_ent.lane \
		and int((lookup["record"] as Dictionary)["current_hp"]) == beyond_ent.current_hp \
		and (beyond_ent.entity_id in ui_txt) \
		and (beyond_ent.display_name in ui_txt)

	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 08: Exact-ID FOCUS_TARGET for entity beyond 512 + still simulated
# ==============================================================================
func _test_08_exact_id_focus_target_outside_first_512_and_simulated() -> bool:
	var s := _create_session("m4a_t08", 108)
	var coord: GameCoordinator = s["coord"]
	var view: PrototypeDebugView = s["view"]
	_start_goblin_wave_battle(s, 26, 5026)

	var snap: GameStateSnapshot = coord.get_current_state()
	var displayed_ids: Dictionary = {}
	for rec in snap.monster_entities_data:
		displayed_ids[str((rec as Dictionary)["entity_id"])] = true

	var beyond_ent: MonsterEntity = null
	for item in coord.get_battle_monster_entities():
		var e: MonsterEntity = item as MonsterEntity
		if e.is_entity_alive() and e.arrival_delay_ticks == 0 and not displayed_ids.has(e.entity_id):
			beyond_ent = e
			break

	if beyond_ent == null:
		_cleanup_session(s)
		return false

	var init_app: int = beyond_ent.approach_distance
	var init_tz: int = beyond_ent.tactical_zone
	var focus_res: Dictionary = view.focus_monster_entity_by_id(beyond_ent.entity_id, "party_1")
	var p1: PartyModel = coord.get_party("party_1")

	# Step simulation ticks to prove the undisplayed entity is NOT omitted from simulation
	for _i in range(4):
		if not coord.is_battle_finished():
			coord.step_simulation()

	var simulated_progressed: bool = (beyond_ent.tactical_zone != init_tz) or (beyond_ent.approach_distance != init_app) or beyond_ent.is_dead()
	var ok: bool = bool(focus_res.get("ok", false)) \
		and str(focus_res.get("entity_id", "")) == beyond_ent.entity_id \
		and p1 != null \
		and p1.tactical_intent == CommanderCommand.TYPE_FOCUS_TARGET \
		and p1.focus_target == beyond_ent.entity_id \
		and simulated_progressed

	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 09: Invalid, fuzzy, dead, queued, and pending-boss target validation
# ==============================================================================
func _test_09_invalid_dead_queued_pending_boss_target_validation() -> bool:
	var s := _create_session("m4a_t09", 109)
	var coord: GameCoordinator = s["coord"]
	var view: PrototypeDebugView = s["view"]

	# Wave 10 has regular Skeletons + Pending Boss Dullahan
	coord._current_wave_num = 10
	coord.inspect_wave()
	coord.start_battle(true)

	var ents: Array = coord.get_battle_monster_entities()
	var pending_boss: MonsterEntity = coord.get_battle_pending_boss_entity()
	if ents.size() < 3 or pending_boss == null:
		_cleanup_session(s)
		return false

	# Set a known valid active focus target first to prove rejected commands NEVER silently fall back
	var active_e: MonsterEntity = ents[0] as MonsterEntity
	active_e.arrival_delay_ticks = 0
	active_e.movement_state = MonsterEntity.MOVE_ADVANCING
	var valid_res: Dictionary = view.focus_monster_entity_by_id(active_e.entity_id, "party_1")
	if not bool(valid_res.get("ok", false)):
		_cleanup_session(s)
		return false

	# 1. Missing exact ID
	var miss_res: Dictionary = view.focus_monster_entity_by_id("w10_nonexistent_id_9999", "party_1")
	# 2. Fuzzy/partial prefix of valid ID
	var fuzzy_id: String = active_e.entity_id.left(maxi(1, active_e.entity_id.length() - 3))
	var fuzzy_res: Dictionary = view.focus_monster_entity_by_id(fuzzy_id, "party_1")
	# 3. Dead entity ID
	var dead_e: MonsterEntity = ents[1] as MonsterEntity
	dead_e.apply_damage(dead_e.max_hp, 1)
	var dead_res: Dictionary = view.focus_monster_entity_by_id(dead_e.entity_id, "party_1")
	# 4. Queued entity ID
	var queued_e: MonsterEntity = ents[2] as MonsterEntity
	queued_e.tactical_zone = 0
	queued_e.arrival_delay_ticks = 5
	queued_e.movement_state = MonsterEntity.MOVE_QUEUED
	var queued_res: Dictionary = view.focus_monster_entity_by_id(queued_e.entity_id, "party_1")
	# 5. Pending Boss entity ID
	var pb_res: Dictionary = view.focus_monster_entity_by_id(pending_boss.entity_id, "party_1")

	# Direct send_commander_command with dead/queued/pending/missing exact IDs must also be rejected
	var cmd_dead_ok: bool = coord.send_commander_command(CommanderCommand.new("FOCUS_TARGET", "party_1", dead_e.entity_id))
	var cmd_queued_ok: bool = coord.send_commander_command(CommanderCommand.new("FOCUS_TARGET", "party_1", queued_e.entity_id))
	var cmd_pb_ok: bool = coord.send_commander_command(CommanderCommand.new("FOCUS_TARGET", "party_1", pending_boss.entity_id))
	var cmd_miss_ok: bool = coord.send_commander_command(CommanderCommand.new("FOCUS_TARGET", "party_1", "totally_missing_entity_777"))

	var p1: PartyModel = coord.get_party("party_1")
	var ok: bool = (not bool(miss_res["ok"])) and str(miss_res["reason"]) == "NOT_FOUND" \
		and (not bool(fuzzy_res["ok"])) and str(fuzzy_res["reason"]) == "NOT_FOUND" \
		and (not bool(dead_res["ok"])) and str(dead_res["reason"]) == "ENTITY_DEAD" \
		and (not bool(queued_res["ok"])) and str(queued_res["reason"]) == "ENTITY_QUEUED" \
		and (not bool(pb_res["ok"])) and str(pb_res["reason"]) == "ENTITY_PENDING_BOSS" \
		and (not cmd_dead_ok) and (not cmd_queued_ok) and (not cmd_pb_ok) and (not cmd_miss_ok) \
		and p1.focus_target == active_e.entity_id

	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 10: Pending Boss appears exactly once & transitions PENDING -> ACTIVE -> DEAD
# ==============================================================================
func _test_10_pending_boss_appears_once_and_transitions_pending_active_dead() -> bool:
	var s := _create_session("m4a_t10", 110)
	var coord: GameCoordinator = s["coord"]
	coord._current_wave_num = 10
	coord.inspect_wave()
	coord.start_battle(true)

	var pb: MonsterEntity = coord.get_battle_pending_boss_entity()
	if pb == null:
		_cleanup_session(s)
		return false
	var boss_id: String = pb.entity_id

	# Phase 1: PENDING_BOSS (before <=50% regular threat threshold)
	var snap_pending: GameStateSnapshot = coord.get_current_state()
	var sum_p: Dictionary = snap_pending.monster_entities_summary
	var boss_recs_p: Array = []
	for rec in snap_pending.monster_entities_data:
		if str((rec as Dictionary)["entity_id"]) == boss_id:
			boss_recs_p.append(rec)
	if str(sum_p["boss_status"]) != "PENDING" \
		or str(sum_p["boss_entity_id"]) != boss_id \
		or int(sum_p["pending_boss_count"]) != 1 \
		or boss_recs_p.size() != 1 \
		or str((boss_recs_p[0] as Dictionary)["lifecycle_status"]) != "PENDING_BOSS":
		_cleanup_session(s)
		return false

	# Phase 2: Kill >50% of regular Skeleton threat, step 1 tick -> Boss spawns (ACTIVE, exactly once!)
	var ents: Array = coord.get_battle_monster_entities()
	var killed_cnt: int = 0
	for item in ents:
		var e: MonsterEntity = item as MonsterEntity
		if not e.is_boss and e.monster_class != MonsterTaxonomy.CLASS_ELITE and killed_cnt < 160:
			e.apply_damage(e.max_hp, 1)
			killed_cnt += 1
	coord.step_simulation()

	var snap_active: GameStateSnapshot = coord.get_current_state()
	var sum_a: Dictionary = snap_active.monster_entities_summary
	var boss_recs_a: Array = []
	for rec in snap_active.monster_entities_data:
		if str((rec as Dictionary)["entity_id"]) == boss_id:
			boss_recs_a.append(rec)
	if str(sum_a["boss_status"]) != "ACTIVE" \
		or str(sum_a["boss_entity_id"]) != boss_id \
		or int(sum_a["pending_boss_count"]) != 0 \
		or boss_recs_a.size() != 1 \
		or str((boss_recs_a[0] as Dictionary)["lifecycle_status"]) != "ACTIVE":
		_cleanup_session(s)
		return false

	# Phase 3: Kill Boss past its 1x resurrection -> DEAD (appears once as DEAD)
	pb.apply_damage_with_mechanics(pb.max_hp * 2, 110, 1, 2) # triggers 1x resurrect
	pb.apply_damage_with_mechanics(pb.max_hp * 2, 110, 2, 3) # final death
	coord._update_snapshot()

	var snap_dead: GameStateSnapshot = coord.get_current_state()
	var sum_d: Dictionary = snap_dead.monster_entities_summary
	var boss_recs_d: Array = []
	for rec in snap_dead.monster_entities_data:
		if str((rec as Dictionary)["entity_id"]) == boss_id:
			boss_recs_d.append(rec)
	var ok: bool = str(sum_d["boss_status"]) == "DEAD" \
		and str(sum_d["boss_entity_id"]) == boss_id \
		and int(sum_d["pending_boss_count"]) == 0 \
		and boss_recs_d.size() == 1 \
		and str((boss_recs_d[0] as Dictionary)["lifecycle_status"]) == "DEAD"

	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 11: Wall-only HP presentation & no separate Gate/Fortress target options
# ==============================================================================
func _test_11_wall_only_hp_presentation_and_no_gate_fortress_target_options() -> bool:
	var s := _create_session("m4a_t11", 111)
	var coord: GameCoordinator = s["coord"]
	var view: PrototypeDebugView = s["view"]
	coord.inspect_wave()
	coord.start_battle(true)

	# 1. OptionButton must have WALL and NO separate FORTRESS or GATE targets
	var opt: OptionButton = view._opt_cmd_target_entity
	var has_wall: bool = false
	var has_forbidden_struct: bool = false
	for i in range(opt.item_count):
		var meta: String = str(opt.get_item_metadata(i)).to_upper()
		if meta == "WALL":
			has_wall = true
		if meta == "FORTRESS" or meta == "GATE":
			has_forbidden_struct = true

	# 2. Mutate canonical wall_hp -> single source across snapshot, debug Wall bar, & Battle Wall bar
	var snap := coord.get_current_state().clone()
	snap.wall_hp = 750
	snap.wall_max_hp = 1000
	view._update_tactical_battle_ui(snap)
	var battle_wall_txt: String = view.get_fortress_status_text()
	var debug_wall_bar: ProgressBar = view.get_debug_wall_hp_bar()
	var battle_wall_bar: ProgressBar = view.get_battle_wall_hp_bar()
	var snap_alias_synced: bool = (snap.wall_hp == 750 and snap.gate_hp == 750 and snap.fortress_hp == 750)

	# 3. Wall HP = 0 triggers Game Over
	coord._fortress.take_wall_damage(100000)
	coord.step_simulation()
	var game_over_ok: bool = coord.get_current_state().game_phase == "GAME_OVER" and coord.get_current_state().wall_hp == 0

	var ok: bool = has_wall \
		and (not has_forbidden_struct) \
		and ("WALL | HP: 750 / 1000" in battle_wall_txt) \
		and debug_wall_bar != null and is_equal_approx(debug_wall_bar.value, 750.0) \
		and battle_wall_bar != null and is_equal_approx(battle_wall_bar.value, 750.0) \
		and view.get_zone_panel("WALL") == null \
		and snap_alias_synced \
		and game_over_ok

	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 12: Hidden tabs not refreshed every battle tick & refresh immediately on open
# ==============================================================================
func _test_12_hidden_tabs_not_refreshed_every_battle_tick_and_refresh_on_open() -> bool:
	var s := _create_session("m4a_t12", 112)
	var coord: GameCoordinator = s["coord"]
	var view: PrototypeDebugView = s["view"]
	coord.inspect_wave()
	coord.start_battle(true)

	# Should currently be on PAGE_BATTLE
	if view.get_current_page() != PrototypeDebugView.PAGE_BATTLE:
		_cleanup_session(s)
		return false

	var hidden_pages: Array[String] = [
		PrototypeDebugView.PAGE_BENTENG,
		PrototypeDebugView.PAGE_RAKYAT,
		PrototypeDebugView.PAGE_PASUKAN,
		PrototypeDebugView.PAGE_HERO,
		PrototypeDebugView.PAGE_BLACKSMITH,
		PrototypeDebugView.PAGE_MARKET,
		PrototypeDebugView.PAGE_PERBAIKAN_BENTENG,
		PrototypeDebugView.PAGE_DEBUG
	]
	var before_counts: Dictionary = {}
	for pid in hidden_pages:
		before_counts[pid] = view.get_page_render_count(pid)
	var battle_before: int = view.get_page_render_count(PrototypeDebugView.PAGE_BATTLE)

	# Step 5 battle ticks while staying on PAGE_BATTLE
	for _i in range(5):
		if not coord.is_battle_finished():
			coord.step_simulation()

	var battle_after: int = view.get_page_render_count(PrototypeDebugView.PAGE_BATTLE)
	if battle_after <= battle_before:
		_cleanup_session(s)
		return false

	# Hidden tabs must NOT have refreshed during battle ticks and must be marked dirty
	for pid in hidden_pages:
		if view.get_page_render_count(pid) != int(before_counts[pid]):
			printerr("Hidden page %s refreshed unnecessarily during battle ticks!" % pid)
			_cleanup_session(s)
			return false
		if not view.is_page_dirty(pid):
			printerr("Hidden page %s was not marked dirty!" % pid)
			_cleanup_session(s)
			return false

	# Opening a dirty hidden tab must immediately refresh it with current snapshot (no stale data)
	view.navigate_to_page(PrototypeDebugView.PAGE_DEBUG)
	var debug_refreshed: bool = view.get_page_render_count(PrototypeDebugView.PAGE_DEBUG) == int(before_counts[PrototypeDebugView.PAGE_DEBUG]) + 1 \
		and (not view.is_page_dirty(PrototypeDebugView.PAGE_DEBUG)) \
		and ("Tick: %d" % coord.get_current_state().battle_tick) in view._lbl_speed_pause.text

	view.navigate_to_page(PrototypeDebugView.PAGE_BENTENG)
	var benteng_refreshed: bool = view.get_page_render_count(PrototypeDebugView.PAGE_BENTENG) == int(before_counts[PrototypeDebugView.PAGE_BENTENG]) + 1 \
		and (not view.is_page_dirty(PrototypeDebugView.PAGE_BENTENG))

	_cleanup_session(s)
	return debug_refreshed and benteng_refreshed


# ==============================================================================
# TEST 13: Debug UI individual entity display & existing battle controls functional
# ==============================================================================
func _test_13_debug_ui_individual_entity_display_and_existing_battle_controls() -> bool:
	var s := _create_session("m4a_t13", 113)
	var coord: GameCoordinator = s["coord"]
	var view: PrototypeDebugView = s["view"]
	_start_goblin_wave_battle(s, 26, 6026) # 1,110 entities

	var summary_txt: String = view.get_monster_entities_summary_text()
	var outer_detail: String = view.get_zone_detail_text("OUTER_FIELD")
	var opt: OptionButton = view._opt_cmd_target_entity

	# Dropdown must stay bounded (never render thousands of controls)
	var dropdown_bounded: bool = opt != null and opt.item_count <= 32

	# Existing pause, speed, and commander commands remain functional
	view.get_pause_button().pressed.emit()
	var paused_ok: bool = coord.get_current_state().battle_paused
	view.get_pause_button().pressed.emit()
	var resumed_ok: bool = not coord.get_current_state().battle_paused
	view.get_speed_button(4).pressed.emit()
	var speed_ok: bool = is_equal_approx(coord.get_current_state().battle_speed, 4.0)
	view.get_command_button("HOLD_POSITION").pressed.emit()
	var hold_ok: bool = coord.get_party("party_1").tactical_intent == CommanderCommand.TYPE_HOLD_POSITION

	var ok: bool = ("Total 1110" in summary_txt) \
		and ("#" in outer_detail and "HP " in outer_detail) \
		and dropdown_bounded \
		and paused_ok and resumed_ok and speed_ok and hold_ok

	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 14: Presentation 512 cap never alters simulation entity count or threat
# ==============================================================================
func _test_14_combat_outcome_parity_unaffected_by_512_display_cap() -> bool:
	var s := _create_session("m4a_t14", 114)
	var coord: GameCoordinator = s["coord"]
	_start_goblin_wave_battle(s, 26, 7026)

	var initial_count: int = coord.get_battle_monster_entities().size()
	var initial_threat: float = CombatEngine.calculate_individual_remaining_threat(coord.get_battle_monster_entities())

	for _i in range(3):
		if not coord.is_battle_finished():
			coord.step_simulation()

	var snap: GameStateSnapshot = coord.get_current_state()
	var post_count: int = coord.get_battle_monster_entities().size()
	var post_threat: float = CombatEngine.calculate_individual_remaining_threat(coord.get_battle_monster_entities())

	var ok: bool = initial_count == 1110 \
		and post_count == 1110 \
		and int(snap.monster_entities_summary["total_count"]) == 1110 \
		and snap.monster_entities_data.size() == 512 \
		and absf(float(snap.monster_entities_summary["remaining_threat"]) - post_threat) < 0.001 \
		and initial_threat > 512.0

	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 15: Exactly six tactical zone cards exist with exact labels FRONT/REAR L/C/R
# ==============================================================================
func _test_15_debug_battlefield_has_exact_six_tactical_zones_and_labels() -> bool:
	var s := _create_session("m4a_t15", 115)
	var coord: GameCoordinator = s["coord"]
	var view: PrototypeDebugView = s["view"]
	coord.inspect_wave()
	coord.start_battle(true)

	var expected_ids: Array[String] = ["FRONT-L", "FRONT-C", "FRONT-R", "REAR-L", "REAR-C", "REAR-R"]
	var actual_ids: Array[String] = view.get_debug_tactical_zone_ids()
	var tac_panels: Dictionary = view.get_debug_tactical_zone_panels()

	var ok: bool = actual_ids == expected_ids \
		and tac_panels.size() == 6 \
		and view.get_zone_panel("OUTER_FIELD") != null \
		and view._zone_panels.size() == 7 # OUTER_FIELD + exactly 6 tactical zones
	for zid in expected_ids:
		if not tac_panels.has(zid) or tac_panels[zid] == null or not (zid in view.get_zone_status_text(zid)):
			ok = false
			break

	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 16: No separate GATE, FORTRESS, or WALL tactical zone cards exist
# ==============================================================================
func _test_16_no_separate_gate_fortress_or_wall_zone_cards_exist() -> bool:
	var s := _create_session("m4a_t16", 116)
	var coord: GameCoordinator = s["coord"]
	var view: PrototypeDebugView = s["view"]
	coord.inspect_wave()
	coord.start_battle(true)

	var forbidden_cards: Array[String] = ["WALL", "GATE", "FORTRESS", "LEFT_FLANK", "CENTER_APPROACH", "RIGHT_FLANK"]
	var ok: bool = true
	for fz in forbidden_cards:
		if view.get_zone_panel(fz) != null or not view.get_zone_status_text(fz).is_empty():
			ok = false
			break

	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 17: Wall has exactly one separate HP bar in Debug & Battle battlefield views
# ==============================================================================
func _count_progress_bars(node: Node) -> int:
	if node == null:
		return 0
	var count: int = 1 if (node is ProgressBar) else 0
	for child in node.get_children():
		count += _count_progress_bars(child)
	return count


func _test_17_wall_has_exactly_one_separate_hp_bar_in_debug_and_battle() -> bool:
	var s := _create_session("m4a_t17", 117)
	var coord: GameCoordinator = s["coord"]
	var view: PrototypeDebugView = s["view"]
	coord.inspect_wave()
	coord.start_battle(true)

	var debug_wall_bar: ProgressBar = view.get_debug_wall_hp_bar()
	var battle_wall_bar: ProgressBar = view.get_battle_wall_hp_bar()
	var debug_bars_count: int = _count_progress_bars(view._debug_raw_zones_container)
	var battle_bars_count: int = _count_progress_bars(view._battlefield_panel)

	var snap := coord.get_current_state().clone()
	snap.wall_hp = 625
	snap.wall_max_hp = 1000
	view._update_tactical_battle_ui(snap)

	var ok: bool = debug_wall_bar != null \
		and battle_wall_bar != null \
		and debug_bars_count == 1 \
		and battle_bars_count == 1 \
		and is_equal_approx(debug_wall_bar.value, 625.0) \
		and is_equal_approx(debug_wall_bar.max_value, 1000.0) \
		and is_equal_approx(battle_wall_bar.value, 625.0) \
		and is_equal_approx(battle_wall_bar.max_value, 1000.0)

	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 18: Zones 1-6 strictly map to FRONT-L/C/R and REAR-L/C/R (never WALL/GATE/FORTRESS)
# ==============================================================================
func _test_18_zones_4_5_6_map_strictly_to_rear_l_c_r_never_wall_gate_fortress() -> bool:
	var s := _create_session("m4a_t18", 118)
	var view: PrototypeDebugView = s["view"]

	var ok: bool = view.get_tactical_zone_debug_label(0) == "OUTER_FIELD" \
		and view.get_tactical_zone_debug_label(1) == "FRONT-L" \
		and view.get_tactical_zone_debug_label(2) == "FRONT-C" \
		and view.get_tactical_zone_debug_label(3) == "FRONT-R" \
		and view.get_tactical_zone_debug_label(4) == "REAR-L" \
		and view.get_tactical_zone_debug_label(5) == "REAR-C" \
		and view.get_tactical_zone_debug_label(6) == "REAR-R"

	for tz in range(1, 7):
		var lbl: String = view.get_tactical_zone_debug_label(tz)
		if lbl in ["WALL", "GATE", "FORTRESS"]:
			ok = false
			break

	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 19: Monsters & friendlies across all 6 tactical zones render in the correct zone
# ==============================================================================
func _test_19_monsters_and_friendlies_in_all_six_zones_render_in_correct_zone() -> bool:
	var s := _create_session("m4a_t19", 119)
	var coord: GameCoordinator = s["coord"]
	var view: PrototypeDebugView = s["view"]
	coord.assign_hero_to_party("hero_alder", "party_1")
	coord.recruit_soldier("SWORDSMAN")
	coord.create_soldier_deployment(1, "SWORD", "NONE", "NONE")
	var deps: Array = coord.get_active_deployments()
	if not deps.is_empty():
		coord.set_deployment_tactical_zone((deps[0] as DeploymentComposition).composition_id, 1) # FRONT-L
	coord.set_party_tactical_zone("party_1", 5) # REAR-C
	coord.inspect_wave()
	coord.start_battle(true)

	# Place 6 distinct individual monsters directly in tactical zones 1..6 (matching lanes)
	var ents: Array = coord.get_battle_monster_entities()
	if ents.size() < 6:
		_cleanup_session(s)
		return false

	var zone_lanes: Dictionary = {1: "LEFT", 2: "CENTER", 3: "RIGHT", 4: "LEFT", 5: "CENTER", 6: "RIGHT"}
	var placed_ids: Dictionary = {}
	for tz in range(1, 7):
		var ent: MonsterEntity = ents[tz - 1] as MonsterEntity
		ent.lane = str(zone_lanes[tz])
		ent.tactical_zone = tz
		ent.arrival_delay_ticks = 0
		ent.movement_state = MonsterEntity.MOVE_ADVANCING
		placed_ids[tz] = ent.entity_id
	coord._update_snapshot()
	var snap: GameStateSnapshot = coord.get_current_state()
	view._update_tactical_battle_ui(snap)

	var expected_labels: Dictionary = {
		1: "FRONT-L", 2: "FRONT-C", 3: "FRONT-R",
		4: "REAR-L", 5: "REAR-C", 6: "REAR-R"
	}
	var ok: bool = true
	for tz in range(1, 7):
		var zid: String = str(expected_labels[tz])
		var eid: String = str(placed_ids[tz])
		var det: String = view.get_zone_detail_text(zid)
		var st: String = view.get_zone_status_text(zid)
		var c_z: int = int(snap.monster_entities_summary["counts_by_zone"].get(tz, 0))
		if c_z < 1 or not (eid in det):
			printerr("Zone %d (%s) missing expected entity %s! detail=%s" % [tz, zid, eid, det])
			ok = false
			break
		if tz == 1 or tz == 5:
			if not ("[CONTESTED]" in st):
				printerr("Zone %d (%s) should be [CONTESTED], got %s" % [tz, zid, st])
				ok = false
				break
		else:
			if not ("[ENEMY OCCUPIED]" in st):
				printerr("Zone %d (%s) should be [ENEMY OCCUPIED], got %s" % [tz, zid, st])
				ok = false
				break

	_cleanup_session(s)
	return ok


# ==============================================================================
# TEST 20: Wall-only Game Over headline contains no separate Fortress collapse state
# ==============================================================================
func _test_20_wall_only_game_over_headline_contains_no_fortress_collapse() -> bool:
	var s := _create_session("m4a_t20", 120)
	var view: PrototypeDebugView = s["view"]
	var snap := view._last_snapshot.clone()
	snap.game_phase = "GAME_OVER"
	snap.wall_hp = 0
	view._on_state_changed(snap)

	var headline: String = view.get_game_over_title_text()
	var body: String = view._lbl_game_over_body.text if view._lbl_game_over_body != null else ""
	var ok: bool = view.is_game_over_overlay_visible() \
		and ("GAME OVER" in headline) \
		and ("WALL BREACHED" in headline) \
		and (not ("FORTRESS COLLAPSED" in headline)) \
		and (not ("FORTRESS" in headline)) \
		and ("Wall" in body)

	_cleanup_session(s)
	return ok
