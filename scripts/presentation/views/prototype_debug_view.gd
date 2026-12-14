class_name PrototypeDebugView
extends Control

## PrototypeDebugView
## Tampilan telemetri dan kontrol prototipe interaktif (Phase 3D UX & Interaction Polish).
## Mengamati sinyal GameCoordinator.state_changed secara reaktif tanpa polling di _process().
## Menyediakan:
## - State / Phase guidance contextual header
## - Kontrol alokasi pekerja & rekrutmen serdadu berumpan balik transparan
## - Soldier Deployment Builder dengan preview peran dinamis & verifikasi stok
## - Active Deployment List dengan Edit/Reconfigure atomik dan Cancel/Remove
## - Hero Roster dengan kontrol Equip/Unequip/Swap dan proteksi Battle Lock
## - Shared Warehouse Transparency dengan tabel breakdown Total = Warehouse + Hero + Soldier
## - Penanganan dead-end dan umpan balik aksi gagal/sukses

const GameCoordinator = preload("res://scripts/application/coordinators/game_coordinator.gd")
const GameController = preload("res://scripts/presentation/controllers/game_controller.gd")
const CommanderCommand = preload("res://scripts/domain/command/commander_command.gd")
const DeploymentComposition = preload("res://scripts/domain/model/deployment_composition.gd")
const HeroModel = preload("res://scripts/domain/model/hero_model.gd")
const HeroRole = preload("res://scripts/domain/model/hero_role.gd")
const HeroLifecycleState = preload("res://scripts/domain/model/hero_lifecycle_state.gd")
const HeroSkill = preload("res://scripts/domain/model/hero_skill.gd")
const PartyModel = preload("res://scripts/domain/model/party_model.gd")
const BattlefieldZone = preload("res://scripts/domain/model/battlefield_zone.gd")
const EnemyArchetype = preload("res://scripts/domain/model/enemy_archetype.gd")

var coordinator: GameCoordinator
var controller: GameController

# UI References
var _lbl_state_badge: Label
var _lbl_wave_indicator: Label
var _lbl_speed_pause: Label
var _lbl_phase_guidance: Label

var _lbl_treasury: Label
var _lbl_civilians: Label
var _lbl_workers: Label
var _lbl_soldiers: Label

var _lbl_feedback_banner: Label
var _panel_stage_actions: VBoxContainer
var _txt_telemetry_log: RichTextLabel

# Phase 4G Hero Management UI References
var _lbl_recruitment: Label
var _recruitment_container: VBoxContainer
var _lbl_parties: Label
var _party_container: VBoxContainer
var _lbl_heroes: Label
var _hero_container: VBoxContainer
var _lbl_hero_detail: Label
var _hero_detail_container: VBoxContainer
var _lbl_hero_daily_action: Label

# Phase 5 Fortress & Management UI References
var _lbl_wall_hp: Label
var _lbl_debug_day_wave: Label
var _lbl_debug_wave_telemetry: Label
var _lbl_population_summary: Label
var _lbl_worker_morale_prod: Label
var _btn_start_battle: Button
var _btn_action: Button

var _lbl_warehouse: Label
var _blacksmith_container: VBoxContainer
var _merchant_container: VBoxContainer

# Phase 7F Economy & Merchant UX References
const MIN_TOUCH_TARGET: Vector2 = Vector2(44, 44)
var _lbl_treasury_card: Label
var _lbl_deficit_banner: Label
var _lbl_economy_summary: Label
var _lbl_upkeep_telemetry: Label
var _lbl_blacksmith_summary: Label

# Wireframe UI Refactor — 9 Approved Sidebar Pages & Northern 6-Zone Battlefield
const PAGE_BENTENG: String = "BENTENG"
const PAGE_RAKYAT: String = "RAKYAT"
const PAGE_PASUKAN: String = "PASUKAN"
const PAGE_HERO: String = "HERO"
const PAGE_BLACKSMITH: String = "BLACKSMITH"
const PAGE_MARKET: String = "MARKET"
const PAGE_PERBAIKAN_BENTENG: String = "PERBAIKAN_BENTENG"
const PAGE_BATTLE: String = "BATTLE"
const PAGE_DEBUG: String = "DEBUG"

const APPROVED_SIDEBAR_PAGES: Array[String] = [
	PAGE_BENTENG,
	PAGE_RAKYAT,
	PAGE_PASUKAN,
	PAGE_HERO,
	PAGE_BLACKSMITH,
	PAGE_MARKET,
	PAGE_PERBAIKAN_BENTENG,
	PAGE_BATTLE,
	PAGE_DEBUG
]

const SIDEBAR_LABELS: Dictionary = {
	PAGE_BENTENG: "🏰 BENTENG",
	PAGE_RAKYAT: "👥 RAKYAT",
	PAGE_PASUKAN: "⚔ PASUKAN",
	PAGE_HERO: "🦸 HERO",
	PAGE_BLACKSMITH: "🔨 BLACKSMITH",
	PAGE_MARKET: "🛒 MARKET",
	PAGE_PERBAIKAN_BENTENG: "🛡 PERBAIKAN BENTENG",
	PAGE_BATTLE: "⚔ BATTLE",
	PAGE_DEBUG: "⚙ DEBUG"
}

var _current_page_id: String = PAGE_BENTENG
var _last_rendered_phase: String = ""
var _sidebar_buttons: Dictionary = {} # page_id -> Button
var _page_containers: Dictionary = {} # page_id -> Control
var _page_host: Control

# Compact Global Header References
var _lbl_header_resources: Label
var _lbl_header_pop_wave: Label
var _lbl_header_deficit_tag: Label
var _btn_next_day: Button

# Page 1: Benteng Overview References
var _bar_benteng_defense_line: ProgressBar
var _lbl_benteng_defense_line: Label
var _lbl_benteng_next_wave: Label
var _lbl_benteng_pop_soldier_hero: Label
var _btn_benteng_primary_action: Button

# Page 2: Rakyat Role-Free Soldier Recruitment & One-Way Population Controls
var _selected_recruit_qty: int = 1
var _btn_recruit_qty_minus: Button
var _lbl_recruit_qty: Label
var _btn_recruit_qty_plus: Button
var _btn_recruit_soldier: Button
var _btn_civ_to_worker: Button
var _lbl_rakyat_mercenary_info: Label

# Page 3: Pasukan Deployment Container
var _pasukan_deployment_container: VBoxContainer
var _lbl_pasukan_role_summary: Label

# Page 5: Blacksmith Materials & Existing Recipes References
var _lbl_blacksmith_materials: Label
var _lbl_blacksmith_recipes: Label

# Page 7: Perbaikan Benteng (ONE Unified Wall HP) References
var _bar_repair_defense_line: ProgressBar
var _lbl_repair_defense_line: Label
var _lbl_repair_requirements: Label
var _btn_repair_defense_line: Button

# Page 8: Battle — 3-Layer Layout (Enemy Approach Area + 6 Player Defensive Zones + Wall) & Pre-Battle Deployment
var _prebattle_deployment_container: VBoxContainer
var _enemy_approach_panel: PanelContainer
var _enemy_approach_flows: Dictionary = {} # "LEFT"|"CENTER"|"RIGHT" -> HFlowContainer
var _enemy_approach_tags: Dictionary = {} # "LEFT"|"CENTER"|"RIGHT" -> Array[String]
var _northern_zone_panels: Dictionary = {} # 1..6 -> PanelContainer
var _northern_zone_headers: Dictionary = {} # 1..6 -> Label
var _northern_zone_unit_flows: Dictionary = {} # 1..6 -> HFlowContainer
var _northern_zone_unit_tags: Dictionary = {} # 1..6 -> Array[String]
var _bar_battle_defense_line: ProgressBar
var _lbl_battle_defense_line: Label
var _btn_view_battle_log: Button
var _battle_log_modal: PanelContainer
var _txt_battle_log_modal: RichTextLabel
var _btn_close_battle_log: Button

# Page 9: Debug Technical Container (houses raw 7-zone battle telemetry cards)
var _debug_raw_zones_container: VBoxContainer

# Phase 6F Tactical Battle UI References & State
var _battlefield_panel: PanelContainer
var _zone_panels: Dictionary = {}
var _zone_labels: Dictionary = {}
var _zone_status_labels: Dictionary = {}
var _zone_detail_labels: Dictionary = {}

var _lbl_battle_telemetry_header: Label
var _btn_battle_pause_resume: Button
var _btn_battle_speed_1x: Button
var _btn_battle_speed_2x: Button
var _btn_battle_speed_4x: Button
var _btn_battle_step_tick: Button
var _btn_battle_resolve_instantly: Button

var _opt_cmd_source: OptionButton
var _opt_cmd_target_zone: OptionButton
var _opt_cmd_target_entity: OptionButton
var _btn_cmd_advance: Button
var _btn_cmd_move: Button
var _btn_cmd_hold: Button
var _btn_cmd_retreat: Button
var _btn_cmd_protect: Button
var _btn_cmd_focus: Button
var _btn_cmd_follow: Button
var _lbl_cmd_feedback: Label

var _lbl_party1_summary: Label
var _lbl_casualties_summary: Label
var _lbl_fortress_battle_status: Label
var _bar_debug_wall_hp: ProgressBar

# M4A Six-Zone Debug Battlefield Constants (3 lanes x 2 rows + OUTER_FIELD approach; Wall is separate HP bar)
const DEBUG_TACTICAL_ZONE_IDS: Array[String] = [
	"FRONT-L", "FRONT-C", "FRONT-R",
	"REAR-L", "REAR-C", "REAR-R"
]
const DEBUG_MAP_ZONE_IDS: Array[String] = [
	"OUTER_FIELD",
	"FRONT-L", "FRONT-C", "FRONT-R",
	"REAR-L", "REAR-C", "REAR-R"
]
const DEBUG_TACTICAL_ZONE_INDEX_MAP: Dictionary = {
	"OUTER_FIELD": 0,
	"FRONT-L": 1,
	"FRONT-C": 2,
	"FRONT-R": 3,
	"REAR-L": 4,
	"REAR-C": 5,
	"REAR-R": 6
}

# M4A Individual Monster Presentation & Full-Population Exact-ID Search Controls
var _lbl_monster_entities_summary: Label
var _lbl_monster_truncation_notice: Label
var _input_focus_entity_id: LineEdit
var _btn_search_entity_id: Button
var _btn_focus_exact_entity_id: Button
var _lbl_entity_search_result: Label
var _last_entity_lookup_result: Dictionary = {}

# M4A Hidden-Tab Refresh Gating State (Presentation Only)
var _dirty_pages: Dictionary = {}
var _page_render_counts: Dictionary = {}
const MAX_DROPDOWN_INDIVIDUAL_ENTITIES: int = 24
const MAX_ZONE_INDIVIDUAL_CHIPS: int = 12
const MAX_ZONE_DETAIL_ENTITIES: int = 8

var _result_overlay: PanelContainer
var _lbl_result_headline: Label
var _lbl_result_body: Label
var _btn_result_proceed: Button

var _game_over_overlay: PanelContainer
var _lbl_game_over_headline: Label
var _lbl_game_over_body: Label
var _btn_game_over_restart: Button

var _last_snapshot: GameStateSnapshot

# Local Hero Selection & Candidate State
var _selected_hero_id: String = ""
var _selected_recruit_role: String = "KNIGHT"

# Local Deployment Builder Selection State
var _selected_deploy_count: int = 2
var _selected_primary: String = "SWORD"
var _selected_secondary: String = "NONE"
var _selected_armor: String = "NONE"

# Local Reconfiguration Selection State
var _editing_composition_id: String = ""
var _edit_count: int = 2
var _edit_primary: String = "SWORD"
var _edit_secondary: String = "NONE"
var _edit_armor: String = "NONE"


func setup(p_coordinator: GameCoordinator, p_controller: GameController) -> void:
	coordinator = p_coordinator
	controller = p_controller
	
	if _lbl_state_badge == null:
		_build_ui()
	
	if coordinator != null:
		coordinator.state_changed.connect(_on_state_changed)
		_on_state_changed(coordinator.get_current_state())


func _ready() -> void:
	if _lbl_state_badge == null:
		_build_ui()


func _build_ui() -> void:
	# Root container — Landscape Mobile Wireframe Layout
	anchor_right = 1.0
	anchor_bottom = 1.0

	var main_vbox := VBoxContainer.new()
	main_vbox.name = "RootMainVBox"
	main_vbox.anchor_right = 1.0
	main_vbox.anchor_bottom = 1.0
	main_vbox.offset_left = 8
	main_vbox.offset_top = 6
	main_vbox.offset_right = -8
	main_vbox.offset_bottom = -6
	add_child(main_vbox)

	# ==========================================================================
	# 1. COMPACT GLOBAL HEADER
	# ==========================================================================
	var header_panel := PanelContainer.new()
	header_panel.name = "GlobalHeaderPanel"
	var header_vbox := VBoxContainer.new()
	header_panel.add_child(header_vbox)
	main_vbox.add_child(header_panel)

	var header_hbox := HBoxContainer.new()
	header_hbox.name = "GlobalHeaderBar"
	header_vbox.add_child(header_hbox)

	_lbl_header_resources = Label.new()
	_lbl_header_resources.name = "LblHeaderResources"
	_lbl_header_resources.text = "Gold: 150 | Core: 0 | M.Mat: 0 | Basic: 0 | Rare: 0"
	_lbl_header_resources.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(_lbl_header_resources)

	_lbl_header_deficit_tag = Label.new()
	_lbl_header_deficit_tag.name = "LblHeaderDeficitTag"
	_lbl_header_deficit_tag.text = ""
	_lbl_header_deficit_tag.visible = false
	header_hbox.add_child(_lbl_header_deficit_tag)

	header_hbox.add_child(VSeparator.new())

	_lbl_header_pop_wave = Label.new()
	_lbl_header_pop_wave.name = "LblHeaderPopWave"
	_lbl_header_pop_wave.text = "Pop: 18/30 | Day 1 | Wave 1 (in 3d)"
	header_hbox.add_child(_lbl_header_pop_wave)

	header_hbox.add_child(VSeparator.new())

	_lbl_state_badge = Label.new()
	_lbl_state_badge.name = "LblStateBadge"
	_lbl_state_badge.text = "[STATE: BOOT]"
	header_hbox.add_child(_lbl_state_badge)

	_btn_next_day = Button.new()
	_btn_next_day.name = "BtnNextDay"
	_btn_next_day.text = "NEXT DAY"
	_btn_next_day.custom_minimum_size = Vector2(110, 44)
	_btn_next_day.pressed.connect(func(): _action_next_day())
	header_hbox.add_child(_btn_next_day)

	_lbl_feedback_banner = Label.new()
	_lbl_feedback_banner.name = "LblFeedbackBanner"
	_lbl_feedback_banner.text = "[INFO] Sistem siap. Lakukan persiapan untuk Wave 1."
	header_vbox.add_child(_lbl_feedback_banner)

	# ==========================================================================
	# 2. MAIN BODY: LEFT SIDEBAR (9 APPROVED PAGES) + RIGHT CURRENT PAGE HOST
	# ==========================================================================
	var body_hbox := HBoxContainer.new()
	body_hbox.name = "MainBodyHBox"
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(body_hbox)

	# --- LEFT SIDEBAR ---
	var sidebar_panel := PanelContainer.new()
	sidebar_panel.name = "SidebarPanel"
	sidebar_panel.custom_minimum_size = Vector2(182, 0)
	var sidebar_scroll := ScrollContainer.new()
	sidebar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sidebar_panel.add_child(sidebar_scroll)
	var sidebar_vbox := VBoxContainer.new()
	sidebar_vbox.name = "SidebarNavVBox"
	sidebar_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar_scroll.add_child(sidebar_vbox)
	body_hbox.add_child(sidebar_panel)

	_sidebar_buttons.clear()
	for pid in APPROVED_SIDEBAR_PAGES:
		var nav_btn := Button.new()
		nav_btn.name = "BtnNav_" + pid
		nav_btn.text = str(SIDEBAR_LABELS.get(pid, pid))
		nav_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nav_btn.custom_minimum_size = Vector2(164, 44)
		nav_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nav_btn.pressed.connect(func(target_page=pid): navigate_to_page(target_page))
		sidebar_vbox.add_child(nav_btn)
		_sidebar_buttons[pid] = nav_btn

	body_hbox.add_child(VSeparator.new())

	# --- RIGHT PERSISTENT PAGE HOST (ONLY ONE PAGE VISIBLE AT A TIME) ---
	_page_host = Control.new()
	_page_host.name = "CurrentPageHost"
	_page_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_child(_page_host)

	_page_containers.clear()
	_build_page_benteng()
	_build_page_rakyat()
	_build_page_pasukan()
	_build_page_hero()
	_build_page_blacksmith()
	_build_page_market()
	_build_page_perbaikan_benteng()
	_build_page_battle()
	_build_page_debug()

	# ==========================================================================
	# 3. BATTLE LOG MODAL OVERLAY (HIDDEN BY DEFAULT)
	# ==========================================================================
	_build_battle_log_modal()

	# Default startup page = BENTENG
	navigate_to_page(PAGE_BENTENG)
	_log("Prototype initialized. Wireframe 9-page UI ready.")


func _create_page_scroll_root(page_id: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "Page_" + page_id
	scroll.anchor_right = 1.0
	scroll.anchor_bottom = 1.0
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.visible = false
	_page_host.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.name = "PageVBox_" + page_id
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vbox)

	_page_containers[page_id] = scroll
	return vbox


func _build_page_benteng() -> void:
	var vbox := _create_page_scroll_root(PAGE_BENTENG)

	var title := Label.new()
	title.text = "🏰 BENTENG — RINGKASAN PERTAHANAN"
	vbox.add_child(title)

	# 1. Wall Card (ONE Unified Gameplay Defense HP Bar)
	var def_panel := PanelContainer.new()
	def_panel.name = "BentengWallPanel"
	var def_vbox := VBoxContainer.new()
	def_panel.add_child(def_vbox)
	vbox.add_child(def_panel)

	var def_title := Label.new()
	def_title.text = "WALL"
	def_vbox.add_child(def_title)

	_bar_benteng_defense_line = ProgressBar.new()
	_bar_benteng_defense_line.name = "BarBentengWall"
	_bar_benteng_defense_line.min_value = 0
	_bar_benteng_defense_line.max_value = 1000
	_bar_benteng_defense_line.value = 1000
	_bar_benteng_defense_line.custom_minimum_size = Vector2(0, 26)
	def_vbox.add_child(_bar_benteng_defense_line)

	_lbl_benteng_defense_line = Label.new()
	_lbl_benteng_defense_line.name = "LblBentengWall"
	_lbl_benteng_defense_line.text = "Wall HP: 1000 / 1000 [INTACT]"
	def_vbox.add_child(_lbl_benteng_defense_line)

	# 2. Next Wave Intelligence Card
	var wave_panel := PanelContainer.new()
	wave_panel.name = "BentengNextWavePanel"
	var wave_vbox := VBoxContainer.new()
	wave_panel.add_child(wave_vbox)
	vbox.add_child(wave_panel)

	var wave_hdr := Label.new()
	wave_hdr.text = "INTELIJEN GELOMBANG BERIKUTNYA"
	wave_vbox.add_child(wave_hdr)

	_lbl_benteng_next_wave = Label.new()
	_lbl_benteng_next_wave.name = "LblBentengNextWave"
	_lbl_benteng_next_wave.text = "Wave 1 | Threat: 25 | Arrival: NORTH -> SOUTH"
	wave_vbox.add_child(_lbl_benteng_next_wave)

	# 3. Compact Summaries Row (Forces + Compact Treasury)
	var sum_hbox := HBoxContainer.new()
	vbox.add_child(sum_hbox)

	var force_panel := PanelContainer.new()
	force_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var force_vbox := VBoxContainer.new()
	force_panel.add_child(force_vbox)
	sum_hbox.add_child(force_panel)

	_lbl_benteng_pop_soldier_hero = Label.new()
	_lbl_benteng_pop_soldier_hero.name = "LblBentengSummary"
	_lbl_benteng_pop_soldier_hero.text = "RINGKASAN KEKUATAN\nPopulasi: 18/30\nPasukan: 6 (0 ditempatkan)\nHero: 2/6"
	force_vbox.add_child(_lbl_benteng_pop_soldier_hero)

	var treasury_panel := PanelContainer.new()
	treasury_panel.name = "TreasuryCardPanel"
	treasury_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var treasury_vbox := VBoxContainer.new()
	treasury_panel.add_child(treasury_vbox)
	sum_hbox.add_child(treasury_panel)

	_lbl_treasury_card = Label.new()
	_lbl_treasury_card.name = "LblTreasuryCard"
	_lbl_treasury_card.text = "TREASURY\nGold             150\nMonster Core     0\nMonster Material 0\nBasic Material   0\nRare Material    0"
	treasury_vbox.add_child(_lbl_treasury_card)

	_lbl_deficit_banner = Label.new()
	_lbl_deficit_banner.name = "LblDeficitBanner"
	_lbl_deficit_banner.text = ""
	_lbl_deficit_banner.visible = false
	treasury_vbox.add_child(_lbl_deficit_banner)

	# 4. Primary Contextual Action Bar
	var act_hbox := HBoxContainer.new()
	vbox.add_child(act_hbox)

	_btn_benteng_primary_action = Button.new()
	_btn_benteng_primary_action.name = "BtnBentengPrimaryAction"
	_btn_benteng_primary_action.text = "🔍 TINJAU GELOMBANG (WAVE PREVIEW)"
	_btn_benteng_primary_action.custom_minimum_size = Vector2(240, 48)
	_btn_benteng_primary_action.pressed.connect(func(): _action_benteng_primary())
	act_hbox.add_child(_btn_benteng_primary_action)

	var btn_quick_pasukan := Button.new()
	btn_quick_pasukan.name = "BtnQuickPasukan"
	btn_quick_pasukan.text = "⚔ Atur Pasukan"
	btn_quick_pasukan.custom_minimum_size = Vector2(130, 48)
	btn_quick_pasukan.pressed.connect(func(): navigate_to_page(PAGE_PASUKAN))
	act_hbox.add_child(btn_quick_pasukan)

	var btn_quick_repair := Button.new()
	btn_quick_repair.name = "BtnQuickRepair"
	btn_quick_repair.text = "🛡 Perbaikan"
	btn_quick_repair.custom_minimum_size = Vector2(120, 48)
	btn_quick_repair.pressed.connect(func(): navigate_to_page(PAGE_PERBAIKAN_BENTENG))
	act_hbox.add_child(btn_quick_repair)


func _build_page_rakyat() -> void:
	var vbox := _create_page_scroll_root(PAGE_RAKYAT)

	var title := Label.new()
	title.text = "👥 RAKYAT — POPULASI, PEKERJA & REKRUTMEN"
	vbox.add_child(title)

	# 1. Population & Capacity Row
	var top_hbox := HBoxContainer.new()
	vbox.add_child(top_hbox)

	var pop_panel := PanelContainer.new()
	pop_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pop_vbox := VBoxContainer.new()
	pop_panel.add_child(pop_vbox)
	top_hbox.add_child(pop_panel)

	_lbl_population_summary = Label.new()
	_lbl_population_summary.name = "LblPopulationSummary"
	_lbl_population_summary.text = "Populasi: Sipil 12 | Pekerja 0 | Serdadu 6 | Total: 18 / 30"
	pop_vbox.add_child(_lbl_population_summary)

	_lbl_civilians = Label.new()
	_lbl_civilians.name = "LblCivilians"
	_lbl_civilians.text = "Civilians: 12 / 30 | Morale: 100"
	pop_vbox.add_child(_lbl_civilians)

	_lbl_rakyat_mercenary_info = Label.new()
	_lbl_rakyat_mercenary_info.name = "LblRakyatMercenaryInfo"
	_lbl_rakyat_mercenary_info.text = "Mercenaries: 0 (Upah: 18 Gold/unit | Rekrutmen Hero tersedia di halaman Hero)"
	pop_vbox.add_child(_lbl_rakyat_mercenary_info)

	var econ_summary_panel := PanelContainer.new()
	econ_summary_panel.name = "EconomySummaryPanel"
	econ_summary_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var econ_summary_vbox := VBoxContainer.new()
	econ_summary_panel.add_child(econ_summary_vbox)
	top_hbox.add_child(econ_summary_panel)

	_lbl_economy_summary = Label.new()
	_lbl_economy_summary.name = "LblEconomySummary"
	_lbl_economy_summary.text = "ECONOMY SUMMARY\nPOPULATION: 18 / 30\nSOLDIERS: 6 / 18\nWORKERS: 0 / 18\nHEROES: 2 / 6\nWAREHOUSE: 50 / 100"
	econ_summary_vbox.add_child(_lbl_economy_summary)

	# 2. Worker Management
	var wrk_panel := PanelContainer.new()
	var wrk_vbox := VBoxContainer.new()
	wrk_panel.add_child(wrk_vbox)
	vbox.add_child(wrk_panel)

	var wrk_hdr := Label.new()
	wrk_hdr.text = "-- MANAJEMEN TENAGA KERJA --"
	wrk_vbox.add_child(wrk_hdr)

	_lbl_workers = Label.new()
	_lbl_workers.text = "Workers (Total: 0):\n- Repair: 0\n- Blacksmith: 0\n- Construction: 0\n- Idle: 0"
	wrk_vbox.add_child(_lbl_workers)

	_lbl_worker_morale_prod = Label.new()
	_lbl_worker_morale_prod.text = "Moral Pekerja: 100/100 | Produktivitas: 100%"
	wrk_vbox.add_child(_lbl_worker_morale_prod)

	var pop_rule_lbl := Label.new()
	pop_rule_lbl.name = "LblPopulationOneWayRule"
	pop_rule_lbl.text = "Transisi Satu Arah: Sipil → Pekerja / Serdadu (Pekerja & Serdadu tidak dapat dikembalikan menjadi Sipil)"
	wrk_vbox.add_child(pop_rule_lbl)

	var pop_conv_hbox := HBoxContainer.new()
	wrk_vbox.add_child(pop_conv_hbox)

	_btn_civ_to_worker = Button.new()
	_btn_civ_to_worker.name = "BtnCivToWorker"
	_btn_civ_to_worker.text = "+1 Pekerja (Sipil → Pekerja)"
	_btn_civ_to_worker.custom_minimum_size = Vector2(210, 44)
	_btn_civ_to_worker.pressed.connect(func(): _action_convert_civilian_to_worker(1))
	pop_conv_hbox.add_child(_btn_civ_to_worker)

	var worker_grid := GridContainer.new()
	worker_grid.columns = 3
	wrk_vbox.add_child(worker_grid)

	var w_defs := [
		["+ Repair", Vector3i(1, 0, 0)],
		["+ Blacksmith", Vector3i(0, 1, 0)],
		["+ Construction", Vector3i(0, 0, 1)],
		["- Repair", Vector3i(-1, 0, 0)],
		["- Blacksmith", Vector3i(0, -1, 0)],
		["- Construction", Vector3i(0, 0, -1)]
	]
	for wd in w_defs:
		var wb := Button.new()
		wb.text = str(wd[0])
		wb.custom_minimum_size = Vector2(120, 44)
		var d: Vector3i = wd[1]
		wb.pressed.connect(func(): _adjust_workers(d.x, d.y, d.z))
		worker_grid.add_child(wb)

	# 3. Role-Free Soldier Recruitment (Civilian -> Prajurit, tanpa role)
	var rec_panel := PanelContainer.new()
	rec_panel.name = "RakyatSoldierRecruitPanel"
	var rec_vbox := VBoxContainer.new()
	rec_panel.add_child(rec_vbox)
	vbox.add_child(rec_panel)

	var rec_hdr := Label.new()
	rec_hdr.text = "-- REKRUTMEN PRAJURIT (SIPIL → PRAJURIT, TANPA ROLE) --"
	rec_vbox.add_child(rec_hdr)

	var rec_note := Label.new()
	rec_note.name = "LblRecruitRoleNote"
	rec_note.text = "Rekrutmen mengubah Sipil menjadi Prajurit tanpa role. Role tempur ditentukan oleh equipment saat deployment di halaman ⚔ PASUKAN."
	rec_vbox.add_child(rec_note)

	var recruit_hbox := HBoxContainer.new()
	recruit_hbox.name = "RecruitSoldierHBox"
	rec_vbox.add_child(recruit_hbox)

	var lbl_prajurit := Label.new()
	lbl_prajurit.text = "Prajurit:"
	recruit_hbox.add_child(lbl_prajurit)

	_btn_recruit_qty_minus = Button.new()
	_btn_recruit_qty_minus.name = "BtnRecruitQtyMinus"
	_btn_recruit_qty_minus.text = "-"
	_btn_recruit_qty_minus.custom_minimum_size = Vector2(44, 44)
	_btn_recruit_qty_minus.pressed.connect(func(): _change_recruit_qty(-1))
	recruit_hbox.add_child(_btn_recruit_qty_minus)

	_lbl_recruit_qty = Label.new()
	_lbl_recruit_qty.name = "LblRecruitQty"
	_lbl_recruit_qty.text = "1"
	_lbl_recruit_qty.custom_minimum_size = Vector2(48, 44)
	_lbl_recruit_qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_recruit_qty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	recruit_hbox.add_child(_lbl_recruit_qty)

	_btn_recruit_qty_plus = Button.new()
	_btn_recruit_qty_plus.name = "BtnRecruitQtyPlus"
	_btn_recruit_qty_plus.text = "+"
	_btn_recruit_qty_plus.custom_minimum_size = Vector2(44, 44)
	_btn_recruit_qty_plus.pressed.connect(func(): _change_recruit_qty(1))
	recruit_hbox.add_child(_btn_recruit_qty_plus)

	_btn_recruit_soldier = Button.new()
	_btn_recruit_soldier.name = "BtnRecruitSoldier"
	_btn_recruit_soldier.text = "Rekrut Prajurit (+1)"
	_btn_recruit_soldier.custom_minimum_size = Vector2(190, 44)
	_btn_recruit_soldier.pressed.connect(func(): _action_recruit_soldiers(_selected_recruit_qty))
	recruit_hbox.add_child(_btn_recruit_soldier)

	# 4. Salary & Upkeep Telemetry (Read-Only from EconomyManager)
	var upkeep_panel := PanelContainer.new()
	upkeep_panel.name = "UpkeepTelemetryPanel"
	var upkeep_vbox := VBoxContainer.new()
	upkeep_panel.add_child(upkeep_vbox)
	vbox.add_child(upkeep_panel)

	_lbl_upkeep_telemetry = Label.new()
	_lbl_upkeep_telemetry.name = "LblUpkeepTelemetry"
	_lbl_upkeep_telemetry.text = "UPKEEP\nCivilian     -36 G\nSoldiers     -34 G\nMercenaries  -0 G\n------------------\nTotal        -70 G\nPaid: 0 G | Unpaid: 0 G\nStatus: PAID"
	upkeep_vbox.add_child(_lbl_upkeep_telemetry)


func _build_page_pasukan() -> void:
	var vbox := _create_page_scroll_root(PAGE_PASUKAN)

	var title := Label.new()
	title.text = "⚔ PASUKAN — PERSIAPAN & PENEMPATAN SERDADU"
	vbox.add_child(title)

	var status_panel := PanelContainer.new()
	var status_vbox := VBoxContainer.new()
	status_panel.add_child(status_vbox)
	vbox.add_child(status_panel)

	_lbl_soldiers = Label.new()
	_lbl_soldiers.name = "LblDeployedSoldiers"
	_lbl_soldiers.text = "Deployed Soldiers: -"
	status_vbox.add_child(_lbl_soldiers)

	_lbl_pasukan_role_summary = Label.new()
	_lbl_pasukan_role_summary.name = "LblPasukanRoleSummary"
	_lbl_pasukan_role_summary.text = "Komposisi Peran Serdadu: -"
	status_vbox.add_child(_lbl_pasukan_role_summary)

	_pasukan_deployment_container = VBoxContainer.new()
	_pasukan_deployment_container.name = "PasukanDeploymentContainer"
	vbox.add_child(_pasukan_deployment_container)

	vbox.add_child(HSeparator.new())

	var wh_panel := PanelContainer.new()
	var wh_vbox := VBoxContainer.new()
	wh_panel.add_child(wh_vbox)
	vbox.add_child(wh_panel)

	var lbl_wh := Label.new()
	lbl_wh.text = "-- ALOKASI GUDANG & KETERSEDIAAN PERLENGKAPAN --"
	wh_vbox.add_child(lbl_wh)

	_lbl_warehouse = Label.new()
	_lbl_warehouse.name = "LblWarehouseConservation"
	_lbl_warehouse.text = "Loading Equipment..."
	wh_vbox.add_child(_lbl_warehouse)


func _build_page_hero() -> void:
	var vbox := _create_page_scroll_root(PAGE_HERO)

	var title := Label.new()
	title.text = "🦸 HERO — ROSTER, PARTY, LATIHAN & ASCENSION"
	vbox.add_child(title)

	_lbl_recruitment = Label.new()
	_lbl_recruitment.text = "-- REKRUTMEN HERO (MERCENARY GUILD) --"
	vbox.add_child(_lbl_recruitment)

	_recruitment_container = VBoxContainer.new()
	_recruitment_container.name = "HeroRecruitmentContainer"
	vbox.add_child(_recruitment_container)

	vbox.add_child(HSeparator.new())

	_lbl_parties = Label.new()
	_lbl_parties.text = "-- MANAJEMEN PARTY (PARTY 1 AKTIF TEMPUR) --"
	vbox.add_child(_lbl_parties)

	_party_container = VBoxContainer.new()
	_party_container.name = "HeroPartyContainer"
	vbox.add_child(_party_container)

	vbox.add_child(HSeparator.new())

	var split_hbox := HBoxContainer.new()
	vbox.add_child(split_hbox)

	var roster_col := VBoxContainer.new()
	roster_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split_hbox.add_child(roster_col)

	var lbl_sec3 := Label.new()
	lbl_sec3.text = "-- HERO ROSTER --"
	roster_col.add_child(lbl_sec3)

	_lbl_heroes = Label.new()
	_lbl_heroes.text = "Loading Heroes..."
	roster_col.add_child(_lbl_heroes)

	_hero_container = VBoxContainer.new()
	_hero_container.name = "HeroRosterContainer"
	roster_col.add_child(_hero_container)

	split_hbox.add_child(VSeparator.new())

	var detail_col := VBoxContainer.new()
	detail_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split_hbox.add_child(detail_col)

	_lbl_hero_detail = Label.new()
	_lbl_hero_detail.text = "-- DETAIL HERO --"
	detail_col.add_child(_lbl_hero_detail)

	_hero_detail_container = VBoxContainer.new()
	_hero_detail_container.name = "HeroDetailContainer"
	detail_col.add_child(_hero_detail_container)


func _build_page_blacksmith() -> void:
	var vbox := _create_page_scroll_root(PAGE_BLACKSMITH)

	var title := Label.new()
	title.text = "🔨 BLACKSMITH — MATERIAL, RESEP & REPARASI"
	vbox.add_child(title)

	# 1. Material Stock Card
	var mat_panel := PanelContainer.new()
	var mat_vbox := VBoxContainer.new()
	mat_panel.add_child(mat_vbox)
	vbox.add_child(mat_panel)

	var mat_hdr := Label.new()
	mat_hdr.text = "-- STOK MATERIAL --"
	mat_vbox.add_child(mat_hdr)

	_lbl_blacksmith_materials = Label.new()
	_lbl_blacksmith_materials.name = "LblBlacksmithMaterials"
	_lbl_blacksmith_materials.text = "Basic Material: 0 | Rare Material: 0 | Monster Material: 0 | Monster Core: 0"
	mat_vbox.add_child(_lbl_blacksmith_materials)

	# 2. Recipes Section (Strictly existing domain recipes only — zero invented crafting)
	var rec_panel := PanelContainer.new()
	var rec_vbox := VBoxContainer.new()
	rec_panel.add_child(rec_vbox)
	vbox.add_child(rec_panel)

	var rec_hdr := Label.new()
	rec_hdr.text = "-- RESEP TEMPA (DOMAIN RECIPES) --"
	rec_vbox.add_child(rec_hdr)

	_lbl_blacksmith_recipes = Label.new()
	_lbl_blacksmith_recipes.name = "LblBlacksmithRecipes"
	_lbl_blacksmith_recipes.text = "(Belum ada resep crafting equipment pada domain Phase 1–7 saat ini. Hanya fitur reparasi perlengkapan aktif.)"
	rec_vbox.add_child(_lbl_blacksmith_recipes)

	# 3. Repair Workshop (Existing Blacksmith Repair API, Max 60% Discount)
	var rep_panel := PanelContainer.new()
	var rep_vbox := VBoxContainer.new()
	rep_panel.add_child(rep_vbox)
	vbox.add_child(rep_panel)

	var rep_hdr := Label.new()
	rep_hdr.text = "-- BENGKEL REPARASI PERLENGKAPAN --"
	rep_vbox.add_child(rep_hdr)

	_blacksmith_container = VBoxContainer.new()
	_blacksmith_container.name = "BlacksmithWorkshopContainer"
	rep_vbox.add_child(_blacksmith_container)


func _build_page_market() -> void:
	var vbox := _create_page_scroll_root(PAGE_MARKET)

	var title := Label.new()
	title.name = "LblMarketTitle"
	title.text = "🛒 MARKET — PERDAGANGAN MATERIAL"
	vbox.add_child(title)

	var market_panel := PanelContainer.new()
	var market_vbox := VBoxContainer.new()
	market_panel.add_child(market_vbox)
	vbox.add_child(market_panel)

	_merchant_container = VBoxContainer.new()
	_merchant_container.name = "MarketInventoryContainer"
	market_vbox.add_child(_merchant_container)


func _build_page_perbaikan_benteng() -> void:
	var vbox := _create_page_scroll_root(PAGE_PERBAIKAN_BENTENG)

	var title := Label.new()
	title.text = "🛡 PERBAIKAN BENTENG — WALL"
	vbox.add_child(title)

	var panel := PanelContainer.new()
	panel.name = "WallRepairPanel"
	var p_vbox := VBoxContainer.new()
	panel.add_child(p_vbox)
	vbox.add_child(panel)

	var sub_hdr := Label.new()
	sub_hdr.text = "WALL (SATU HP PERTAHANAN)"
	p_vbox.add_child(sub_hdr)

	_bar_repair_defense_line = ProgressBar.new()
	_bar_repair_defense_line.name = "BarRepairWall"
	_bar_repair_defense_line.min_value = 0
	_bar_repair_defense_line.max_value = 1000
	_bar_repair_defense_line.value = 1000
	_bar_repair_defense_line.custom_minimum_size = Vector2(0, 28)
	p_vbox.add_child(_bar_repair_defense_line)

	_lbl_repair_defense_line = Label.new()
	_lbl_repair_defense_line.name = "LblRepairWall"
	_lbl_repair_defense_line.text = "Wall HP: 1000 / 1000 [INTACT]"
	p_vbox.add_child(_lbl_repair_defense_line)

	_lbl_repair_requirements = Label.new()
	_lbl_repair_requirements.name = "LblRepairRequirements"
	_lbl_repair_requirements.text = "Repair Workers: 0 (Butuh >= 1) | Biaya: 0 Gold | Material: 0 | Estimasi Pemulihan: +50 HP"
	p_vbox.add_child(_lbl_repair_requirements)

	_btn_repair_defense_line = Button.new()
	_btn_repair_defense_line.name = "BtnRepairDefenseLine"
	_btn_repair_defense_line.text = "🛡 REPAIR WALL (+50 HP)"
	_btn_repair_defense_line.custom_minimum_size = Vector2(260, 48)
	_btn_repair_defense_line.pressed.connect(func(): _action_repair_defense_line(50))
	p_vbox.add_child(_btn_repair_defense_line)


func _build_page_battle() -> void:
	var vbox := _create_page_scroll_root(PAGE_BATTLE)

	_panel_stage_actions = VBoxContainer.new()
	_panel_stage_actions.name = "BattleStageContainer"
	_panel_stage_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_stage_actions.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_panel_stage_actions)

	# Persistent Start Battle reference (used by Phase 5 tests & Battle staging)
	var pre_bar := HBoxContainer.new()
	pre_bar.name = "BattleStagingFooter"
	vbox.add_child(pre_bar)

	_btn_start_battle = Button.new()
	_btn_start_battle.name = "BtnStartBattle"
	_btn_start_battle.text = "Start Battle (Hanya pada Wave Preview)"
	_btn_start_battle.disabled = true
	_btn_start_battle.custom_minimum_size = Vector2(220, 44)
	_btn_start_battle.pressed.connect(func(): _action_start_battle())
	pre_bar.add_child(_btn_start_battle)


func _build_page_debug() -> void:
	var vbox := _create_page_scroll_root(PAGE_DEBUG)

	var title := Label.new()
	title.text = "⚙ DEBUG — TELEMETRI TEKNIS, SNAPSHOT & KONTROL PENGEMBANG"
	vbox.add_child(title)

	# 1. State / Guidance / Wave / Speed Telemetry
	var meta_panel := PanelContainer.new()
	var meta_vbox := VBoxContainer.new()
	meta_panel.add_child(meta_vbox)
	vbox.add_child(meta_panel)

	var meta_row := HBoxContainer.new()
	meta_vbox.add_child(meta_row)

	_lbl_wave_indicator = Label.new()
	_lbl_wave_indicator.text = "Wave: 1 / 100"
	meta_row.add_child(_lbl_wave_indicator)

	meta_row.add_child(VSeparator.new())

	_lbl_speed_pause = Label.new()
	_lbl_speed_pause.text = "Speed: 1.0x (Active) | Tick: 0"
	meta_row.add_child(_lbl_speed_pause)

	meta_row.add_child(VSeparator.new())

	_lbl_treasury = Label.new()
	_lbl_treasury.text = "Treasury: 150 Gold"
	meta_row.add_child(_lbl_treasury)

	_lbl_phase_guidance = Label.new()
	_lbl_phase_guidance.text = "Session in boot state. Click start to begin."
	meta_vbox.add_child(_lbl_phase_guidance)

	# Simulation Controls
	var sim_hbox := HBoxContainer.new()
	meta_vbox.add_child(sim_hbox)

	var btn_pause := Button.new()
	btn_pause.text = "Pause/Resume"
	btn_pause.custom_minimum_size = Vector2(110, 44)
	btn_pause.pressed.connect(func(): if controller: controller.toggle_pause())
	sim_hbox.add_child(btn_pause)

	var btn_1x := Button.new()
	btn_1x.text = "1x"
	btn_1x.custom_minimum_size = Vector2(44, 44)
	btn_1x.pressed.connect(func(): if controller: controller.set_speed(1.0))
	sim_hbox.add_child(btn_1x)

	var btn_2x := Button.new()
	btn_2x.text = "2x"
	btn_2x.custom_minimum_size = Vector2(44, 44)
	btn_2x.pressed.connect(func(): if controller: controller.set_speed(2.0))
	sim_hbox.add_child(btn_2x)

	var btn_4x := Button.new()
	btn_4x.text = "4x"
	btn_4x.custom_minimum_size = Vector2(44, 44)
	btn_4x.pressed.connect(func(): if controller: controller.set_speed(4.0))
	sim_hbox.add_child(btn_4x)

	var btn_restart := Button.new()
	btn_restart.name = "BtnDebugRestart"
	btn_restart.text = "↺ Restart Session"
	btn_restart.custom_minimum_size = Vector2(140, 44)
	btn_restart.pressed.connect(func(): if controller: controller.restart_session())
	sim_hbox.add_child(btn_restart)

	_btn_action = Button.new()
	_btn_action.text = "Aksi / Bantuan Manajemen"
	_btn_action.custom_minimum_size = Vector2(180, 44)
	_btn_action.pressed.connect(func(): _set_feedback("[BANTUAN] Gunakan sidebar kiri untuk berpindah antar halaman manajemen benteng."))
	sim_hbox.add_child(_btn_action)

	# 2. Day / Wave Progression Telemetry
	var dw_panel := PanelContainer.new()
	dw_panel.name = "DebugDayWavePanel"
	var dw_vbox := VBoxContainer.new()
	dw_panel.add_child(dw_vbox)
	vbox.add_child(dw_panel)

	var dw_hdr := Label.new()
	dw_hdr.text = "-- DAY / WAVE TELEMETRY --"
	dw_vbox.add_child(dw_hdr)

	_lbl_debug_day_wave = Label.new()
	_lbl_debug_day_wave.name = "LblDebugDayWaveTelemetry"
	_lbl_debug_day_wave.text = "Current Day: 1 | Current Wave: 1 | Next Wave: 1 | Days Until Arrival: 3 | Wave Status: COUNTDOWN"
	dw_vbox.add_child(_lbl_debug_day_wave)

	_lbl_debug_wave_telemetry = Label.new()
	_lbl_debug_wave_telemetry.name = "LblDebugWaveThreatTelemetry"
	_lbl_debug_wave_telemetry.text = "Wave: 1 | Threat Budget: 200 | Used Threat: 0 | Remaining Threat: 0\nFamily: - | Basic: 0 | Elite: 0 | Boss Status: NONE | Seed: 0 | Lanes: L:0 / C:0 / R:0"
	dw_vbox.add_child(_lbl_debug_wave_telemetry)

	# 3. Unified Wall Telemetry (Single Defense HP — No Gate / Fortress HP split)
	var struct_panel := PanelContainer.new()
	struct_panel.name = "DebugWallTelemetryPanel"
	var struct_vbox := VBoxContainer.new()
	struct_panel.add_child(struct_vbox)
	vbox.add_child(struct_panel)

	var struct_hdr := Label.new()
	struct_hdr.text = "-- WALL TELEMETRY --"
	struct_vbox.add_child(struct_hdr)

	_lbl_wall_hp = Label.new()
	_lbl_wall_hp.name = "LblDebugWallStatus"
	_lbl_wall_hp.text = "WALL | HP: 1000 / 1000 | Armor: 40 | Status: INTACT"
	struct_vbox.add_child(_lbl_wall_hp)

	var rep_hbox := HBoxContainer.new()
	struct_vbox.add_child(rep_hbox)

	var btn_rep_wall := Button.new()
	btn_rep_wall.name = "BtnRepWall"
	btn_rep_wall.text = "+Rep Wall (50)"
	btn_rep_wall.custom_minimum_size = Vector2(150, 44)
	btn_rep_wall.pressed.connect(func(): _action_repair_defense_line(50))
	rep_hbox.add_child(btn_rep_wall)

	# 4. Raw Battle Domain Telemetry (populated during BATTLE)
	var raw_z_panel := PanelContainer.new()
	var raw_z_vbox := VBoxContainer.new()
	raw_z_panel.add_child(raw_z_vbox)
	vbox.add_child(raw_z_panel)

	var raw_z_hdr := Label.new()
	raw_z_hdr.text = "-- RAW BATTLE DOMAIN TELEMETRY (ZONES & PARTY 1) --"
	raw_z_vbox.add_child(raw_z_hdr)

	_debug_raw_zones_container = VBoxContainer.new()
	_debug_raw_zones_container.name = "DebugRawBattleZonesContainer"
	raw_z_vbox.add_child(_debug_raw_zones_container)

	# 5. Full Battle & Event Telemetry Log
	var log_panel := PanelContainer.new()
	var log_vbox := VBoxContainer.new()
	log_panel.add_child(log_vbox)
	vbox.add_child(log_panel)

	var lbl_log_title := Label.new()
	lbl_log_title.text = "-- BATTLE & EVENT TELEMETRY LOG --"
	log_vbox.add_child(lbl_log_title)

	_txt_telemetry_log = RichTextLabel.new()
	_txt_telemetry_log.name = "TxtDebugTelemetryLog"
	_txt_telemetry_log.bbcode_enabled = true
	_txt_telemetry_log.custom_minimum_size = Vector2(0, 180)
	_txt_telemetry_log.scroll_following = true
	log_vbox.add_child(_txt_telemetry_log)


func _build_battle_log_modal() -> void:
	_battle_log_modal = PanelContainer.new()
	_battle_log_modal.name = "BattleLogModal"
	_battle_log_modal.visible = false
	_battle_log_modal.anchor_left = 0.22
	_battle_log_modal.anchor_top = 0.14
	_battle_log_modal.anchor_right = 0.88
	_battle_log_modal.anchor_bottom = 0.86
	add_child(_battle_log_modal)

	var m_vbox := VBoxContainer.new()
	_battle_log_modal.add_child(m_vbox)

	var hdr_row := HBoxContainer.new()
	m_vbox.add_child(hdr_row)

	var m_title := Label.new()
	m_title.text = "📜 BATTLE LOG"
	m_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_child(m_title)

	_btn_close_battle_log = Button.new()
	_btn_close_battle_log.name = "BtnCloseBattleLog"
	_btn_close_battle_log.text = "[X]"
	_btn_close_battle_log.custom_minimum_size = Vector2(48, 44)
	_btn_close_battle_log.pressed.connect(func(): close_battle_log_modal())
	hdr_row.add_child(_btn_close_battle_log)

	m_vbox.add_child(HSeparator.new())

	_txt_battle_log_modal = RichTextLabel.new()
	_txt_battle_log_modal.name = "TxtBattleLogModal"
	_txt_battle_log_modal.bbcode_enabled = true
	_txt_battle_log_modal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_txt_battle_log_modal.scroll_following = true
	m_vbox.add_child(_txt_battle_log_modal)


func navigate_to_page(page_id: String) -> bool:
	var target: String = page_id.strip_edges().to_upper()
	if not _page_containers.has(target):
		return false
	_current_page_id = target
	for pid in _page_containers:
		var ctrl: Control = _page_containers[pid] as Control
		if ctrl != null:
			ctrl.visible = (pid == target)
	for pid in _sidebar_buttons:
		var btn: Button = _sidebar_buttons[pid] as Button
		if btn != null:
			var base_lbl: String = str(SIDEBAR_LABELS.get(pid, pid))
			if pid == target:
				btn.text = "▶ " + base_lbl
				btn.modulate = Color(1.0, 0.94, 0.70, 1.0)
			else:
				btn.text = base_lbl
				btn.modulate = Color(0.88, 0.88, 0.92, 1.0)
	if target != PAGE_BATTLE and _battle_log_modal != null:
		_battle_log_modal.visible = false
	if bool(_dirty_pages.get(target, false)) and _last_snapshot != null:
		_dirty_pages[target] = false
		_refresh_page_for_snapshot(target, _last_snapshot)
	return true


func open_battle_log_modal() -> void:
	if _battle_log_modal != null:
		if _txt_battle_log_modal != null and _txt_telemetry_log != null:
			_txt_battle_log_modal.text = _txt_telemetry_log.get_parsed_text()
		_battle_log_modal.visible = true


func close_battle_log_modal() -> void:
	if _battle_log_modal != null:
		_battle_log_modal.visible = false


func is_battle_log_modal_visible() -> bool:
	return _battle_log_modal != null and _battle_log_modal.visible


func _action_benteng_primary() -> void:
	if _last_snapshot == null or controller == null:
		return
	match _last_snapshot.game_phase:
		"PREPARATION":
			_action_inspect_wave()
		"WAVE_PREVIEW":
			_action_start_battle()
			if _last_snapshot != null and _last_snapshot.game_phase == "BATTLE":
				navigate_to_page(PAGE_BATTLE)
		"BATTLE", "RESULT":
			navigate_to_page(PAGE_BATTLE)
		"GAME_OVER":
			controller.restart_session()
			navigate_to_page(PAGE_BENTENG)
		_:
			controller.restart_session()


func _action_repair_defense_line(hp_amount: int = 50) -> void:
	if controller == null:
		return
	var ok: bool = controller.repair_wall(hp_amount)
	if ok:
		_set_feedback("[REPARASI] Wall berhasil diperbaiki (+%d HP)." % hp_amount)
	else:
		_set_feedback("[DITOLAK] Gagal memperbaiki Wall. Pastikan Repair Worker >= 1, Gold cukup, dan tidak dalam Battle/Game Over.")


# ==============================================================================
# STATE CHANGED & REACTIVE UI RENDERING
# ==============================================================================

func _on_state_changed(snapshot: GameStateSnapshot) -> void:
	if snapshot == null:
		return
	var prev_phase: String = _last_rendered_phase
	_last_snapshot = snapshot
	_last_rendered_phase = snapshot.game_phase

	# Auto-switch ke halaman BATTLE hanya saat transisi baru memasuki BATTLE
	if snapshot.game_phase == "BATTLE" and prev_phase != "BATTLE" and prev_phase != "":
		navigate_to_page(PAGE_BATTLE)

	var e_data: Dictionary = snapshot.economy_data
	var p_data: Dictionary = snapshot.population_data
	var r_data: Dictionary = snapshot.resources_data
	var prog_d: Dictionary = snapshot.progression_data

	var gold_val: int = int(r_data.get("GOLD", e_data.get("treasury_gold", 0)))
	var core_val: int = int(r_data.get("MONSTER_CORE", 0))
	var mon_mat_val: int = int(r_data.get("MONSTER_MATERIAL", 0))
	var basic_val: int = int(r_data.get("BASIC_MATERIAL", 0))
	var rare_val: int = int(r_data.get("RARE_MATERIAL", 0))
	var tot_pop: int = int(p_data.get("total_population", 0))
	var house_cap: int = int(prog_d.get("housing_capacity", p_data.get("housing_capacity", 30)))

	# Compact Global Header updates (selalu sinkron di semua tab)
	_lbl_state_badge.text = "[STATE: %s]" % snapshot.game_phase
	if _lbl_header_resources != null:
		_lbl_header_resources.text = "Gold: %d | Core: %d | M.Mat: %d | Basic: %d | Rare: %d" % [
			gold_val, core_val, mon_mat_val, basic_val, rare_val
		]
	if _lbl_header_pop_wave != null:
		var arrival_short: String = "ARRIVING" if snapshot.days_until_wave <= 0 else ("in %dd" % snapshot.days_until_wave)
		_lbl_header_pop_wave.text = "Pop: %d/%d | Day %d | Wave %d (%s)" % [
			tot_pop, house_cap, snapshot.current_day, snapshot.current_wave, arrival_short
		]
	if _btn_next_day != null:
		var can_next: bool = controller.can_advance_day() if controller != null else (snapshot.game_phase == "PREPARATION" and snapshot.days_until_wave > 0)
		_btn_next_day.disabled = not can_next
		if snapshot.game_phase == "BATTLE":
			_btn_next_day.tooltip_text = "Terkunci selama pertempuran berlangsung."
		elif snapshot.game_phase == "GAME_OVER":
			_btn_next_day.tooltip_text = "Sesi berakhir (Game Over)."
		elif snapshot.days_until_wave <= 0 or snapshot.game_phase == "WAVE_PREVIEW":
			_btn_next_day.tooltip_text = "Wave %d telah tiba! Mulai pertempuran terlebih dahulu." % snapshot.current_wave
		else:
			_btn_next_day.tooltip_text = "Lanjut ke Hari %d (reset aksi harian Hero & kurangi countdown Wave)." % (snapshot.current_day + 1)
	if _lbl_header_deficit_tag != null:
		_lbl_header_deficit_tag.visible = snapshot.has_economic_deficit
		_lbl_header_deficit_tag.text = "[DEFICIT -%d G]" % snapshot.unpaid_upkeep_amount if snapshot.has_economic_deficit else ""

	# M4A Presentation Refresh Gating:
	# Selama tick simulasi BATTLE berlangsung (phase tetap BATTLE), hanya refresh tab yang aktif terlihat
	# dan tandai tab tersembunyi sebagai dirty agar tidak di-rebuild setiap tick.
	# Saat tab dibuka melalui navigate_to_page(), tab dirty langsung diperbarui dari snapshot terkini.
	var is_battle_tick_update: bool = (prev_phase == "BATTLE" and snapshot.game_phase == "BATTLE")
	if is_battle_tick_update:
		for pid in APPROVED_SIDEBAR_PAGES:
			if pid == _current_page_id:
				_dirty_pages[pid] = false
				_refresh_page_for_snapshot(pid, snapshot)
			else:
				_dirty_pages[pid] = true
	else:
		for pid in APPROVED_SIDEBAR_PAGES:
			_dirty_pages[pid] = false
			_refresh_page_for_snapshot(pid, snapshot)


func _refresh_page_for_snapshot(page_id: String, snapshot: GameStateSnapshot) -> void:
	if snapshot == null:
		return
	_page_render_counts[page_id] = int(_page_render_counts.get(page_id, 0)) + 1

	var f_data: Dictionary = snapshot.fortress_data
	var e_data: Dictionary = snapshot.economy_data
	var p_data: Dictionary = snapshot.population_data
	var r_data: Dictionary = snapshot.resources_data
	var prog_d: Dictionary = snapshot.progression_data

	var gold_val: int = int(r_data.get("GOLD", e_data.get("treasury_gold", 0)))
	var core_val: int = int(r_data.get("MONSTER_CORE", 0))
	var mon_mat_val: int = int(r_data.get("MONSTER_MATERIAL", 0))
	var basic_val: int = int(r_data.get("BASIC_MATERIAL", 0))
	var rare_val: int = int(r_data.get("RARE_MATERIAL", 0))
	var tot_pop: int = int(p_data.get("total_population", 0))
	var house_cap: int = int(prog_d.get("housing_capacity", p_data.get("housing_capacity", 30)))
	var sol_cur: int = int(p_data.get("total_soldiers", 0))
	var sol_cap: int = int(prog_d.get("soldier_capacity", 18))
	var wrk_cur: int = int(p_data.get("workers", 0))
	var wrk_cap: int = int(prog_d.get("worker_capacity", 18))
	var hero_cur: int = int(prog_d.get("living_heroes", snapshot.heroes_data.size()))
	var hero_cap: int = int(prog_d.get("hero_roster_capacity", 6))
	var wh_used: int = int(prog_d.get("warehouse_used", 0))
	var wh_cap: int = int(prog_d.get("warehouse_capacity", 100))

	match page_id:
		PAGE_BENTENG:
			_render_benteng_overview(snapshot)

		PAGE_RAKYAT:
			if _lbl_economy_summary != null:
				_lbl_economy_summary.text = "ECONOMY SUMMARY\nPOPULATION: %d / %d\nSOLDIERS:   %d / %d\nWORKERS:    %d / %d\nHEROES:     %d / %d\nWAREHOUSE:  %d / %d" % [
					tot_pop, house_cap, sol_cur, sol_cap, wrk_cur, wrk_cap, hero_cur, hero_cap, wh_used, wh_cap
				]

			if _lbl_upkeep_telemetry != null:
				var upk: Dictionary = e_data.get("upkeep_telemetry", {})
				var civ_u: int = int(upk.get("civilian_upkeep", 0))
				var sol_u: int = int(upk.get("soldier_upkeep", 0))
				var merc_u: int = int(upk.get("mercenary_upkeep", 0))
				var tot_u: int = int(upk.get("total_upkeep", civ_u + sol_u + merc_u))
				var paid_u: int = int(upk.get("paid_amount", 0))
				var unpaid_u: int = int(upk.get("unpaid_amount", snapshot.unpaid_upkeep_amount))
				var is_def: bool = bool(upk.get("has_deficit", snapshot.has_economic_deficit))
				var status_line: String = ("DEFICIT -%d G" % unpaid_u) if is_def else "PAID"
				_lbl_upkeep_telemetry.text = "UPKEEP\nCivilian     -%d G\nSoldiers     -%d G\nMercenaries  -%d G\n------------------\nTotal        -%d G\nPaid: %d G | Unpaid: %d G\nStatus: %s" % [
					civ_u, sol_u, merc_u, tot_u, paid_u, unpaid_u, status_line
				]

			_lbl_civilians.text = "Civilians: %d / %d | Morale: %d" % [
				int(p_data.get("civilians", 0)),
				int(p_data.get("housing_capacity", 30)),
				int(p_data.get("morale", 100))
			]

			if _lbl_population_summary != null:
				var civ_c: int = int(p_data.get("civilians", 0))
				var wrk_c: int = int(p_data.get("workers", 0))
				var sld_c: int = int(p_data.get("total_soldiers", 0))
				var tot_c: int = int(p_data.get("total_population", civ_c + wrk_c + sld_c))
				_lbl_population_summary.text = "Populasi: Sipil %d | Pekerja %d | Serdadu %d | Total: %d / %d" % [
					civ_c, wrk_c, sld_c, tot_c, int(p_data.get("housing_capacity", 30))
				]

			if _lbl_rakyat_mercenary_info != null:
				var merc_c: int = int(p_data.get("mercenaries", 0))
				_lbl_rakyat_mercenary_info.text = "Mercenaries: %d (Upah: 18 Gold/unit) | Rekrutmen Hero tersedia di halaman 🦸 HERO" % merc_c

			_refresh_recruit_controls(snapshot)

			if _btn_civ_to_worker != null:
				var can_civ_to_w: bool = (snapshot.game_phase != "BATTLE" and snapshot.game_phase != "GAME_OVER") and (int(p_data.get("civilians", 0)) >= 1) and (wrk_cur < wrk_cap)
				_btn_civ_to_worker.disabled = not can_civ_to_w

			var w_dict: Dictionary = snapshot.worker_data
			var w_total: int = int(w_dict.get("total_workers", wrk_cur)) if not w_dict.is_empty() else wrk_cur
			var w_rep: int = int(w_dict.get("repair_workers", e_data.get("repair_workers", 0))) if not w_dict.is_empty() else int(e_data.get("repair_workers", 0))
			var w_smith: int = int(w_dict.get("blacksmith_workers", e_data.get("blacksmith_workers", 0))) if not w_dict.is_empty() else int(e_data.get("blacksmith_workers", 0))
			var w_constr: int = int(w_dict.get("construction_workers", e_data.get("construction_workers", 0))) if not w_dict.is_empty() else int(e_data.get("construction_workers", 0))
			var w_idle: int = int(w_dict.get("idle_workers", e_data.get("idle_workers", 0))) if not w_dict.is_empty() else int(e_data.get("idle_workers", 0))
			_lbl_workers.text = "Workers (Total: %d):\n- Repair: %d\n- Blacksmith: %d\n- Construction: %d\n- Idle: %d" % [
				w_total,
				w_rep,
				w_smith,
				w_constr,
				w_idle
			]

			if _lbl_worker_morale_prod != null:
				var w_mor: int = int(w_dict.get("morale", 100))
				var w_prod: float = float(w_dict.get("productivity", 1.0))
				_lbl_worker_morale_prod.text = "Moral Pekerja: %d/100 | Produktivitas: %.0f%%" % [w_mor, w_prod * 100.0]

		PAGE_PASUKAN:
			var total_deployed: int = 0
			if controller != null:
				total_deployed = controller.get_total_deployed_soldiers()
			elif coordinator != null:
				total_deployed = coordinator.get_total_deployed_soldiers()
			else:
				for dep in snapshot.active_deployments_data:
					total_deployed += int(dep.get("count", 0))

			if total_deployed <= 0:
				_lbl_soldiers.text = "Deployed Soldiers: -"
			else:
				_lbl_soldiers.text = "Deployed Soldiers: %d" % total_deployed

			if _lbl_pasukan_role_summary != null:
				_lbl_pasukan_role_summary.text = "Prajurit Tersedia: %d | Ditempatkan: %d | Total: %d (Role tempur ditentukan oleh equipment saat deployment)" % [
					int(snapshot.available_soldiers_count),
					total_deployed,
					sol_cur
				]

			_render_pasukan_deployment_controls(snapshot)
			_render_warehouse_conservation(snapshot)

		PAGE_HERO:
			_render_recruitment_panel(snapshot)
			_render_party_management(snapshot)
			_render_hero_roster(snapshot)
			_render_hero_detail_panel(snapshot)

		PAGE_BLACKSMITH:
			if _lbl_blacksmith_materials != null:
				_lbl_blacksmith_materials.text = "Basic Material: %d | Rare Material: %d | Monster Material: %d | Monster Core: %d" % [
					basic_val, rare_val, mon_mat_val, core_val
				]
			_render_blacksmith_workshop(snapshot)

		PAGE_MARKET:
			_render_merchant_panel(snapshot)

		PAGE_PERBAIKAN_BENTENG:
			_render_perbaikan_benteng_page(snapshot)

		PAGE_BATTLE:
			if _btn_start_battle != null:
				if snapshot.game_phase == "WAVE_PREVIEW":
					_btn_start_battle.text = "⚔ START BATTLE ⚔"
					_btn_start_battle.disabled = false
				elif snapshot.game_phase == "BATTLE":
					_btn_start_battle.text = "⚔ Pertempuran Berlangsung ⚔"
					_btn_start_battle.disabled = true
				else:
					_btn_start_battle.text = "Start Battle (Hanya pada Wave Preview)"
					_btn_start_battle.disabled = true
			_render_stage_actions(snapshot)

		PAGE_DEBUG:
			_lbl_wave_indicator.text = "Day: %d | Wave: %d / 100" % [snapshot.current_day, snapshot.current_wave]
			var pause_str: String = "PAUSED" if snapshot.battle_paused else "Active"
			_lbl_speed_pause.text = "Speed: %.1fx (%s) | Tick: %d" % [snapshot.battle_speed, pause_str, snapshot.battle_tick]
			_lbl_phase_guidance.text = _get_phase_guidance_text(snapshot.game_phase)

			if _lbl_debug_day_wave != null:
				var next_w_num: int = snapshot.current_wave + 1 if snapshot.game_phase == "RESULT" else snapshot.current_wave
				_lbl_debug_day_wave.text = "Current Day: %d | Current Wave: %d | Next Wave: %d | Days Until Arrival: %d | Wave Status: %s" % [
					snapshot.current_day,
					snapshot.current_wave,
					next_w_num,
					snapshot.days_until_wave,
					snapshot.wave_arrival_status
				]

			if _lbl_debug_wave_telemetry != null and controller != null and controller.has_method("get_wave_debug_telemetry"):
				var wt: Dictionary = controller.get_wave_debug_telemetry()
				var lanes: Dictionary = wt.get("lane_distribution", {})
				var m_sum: Dictionary = snapshot.monster_entities_summary
				var m_tot: int = int(m_sum.get("total_count", wt.get("total_entities", 0)))
				var m_disp: int = int(m_sum.get("displayed_count", snapshot.monster_entities_data.size()))
				var m_trunc: String = (" [Showing %d of %d monsters]" % [m_disp, m_tot]) if bool(m_sum.get("is_truncated", false)) else ""
				_lbl_debug_wave_telemetry.text = "Wave: %d | Threat Budget: %.0f | Used Threat: %.1f | Remaining Threat: %.1f\nFamily: %s | Basic: %d | Elite: %d | Boss Status: %s | Seed: %d | Lanes: L:%d / C:%d / R:%d%s" % [
					int(wt.get("wave", snapshot.current_wave)),
					float(wt.get("threat_budget", 0.0)),
					float(wt.get("used_threat", 0.0)),
					float(wt.get("remaining_threat", 0.0)),
					str(wt.get("family", "-")),
					int(wt.get("basic_count", 0)),
					int(wt.get("elite_count", 0)),
					str(m_sum.get("boss_status", wt.get("boss_status", "NONE"))),
					int(wt.get("seed", 0)),
					int(lanes.get("LEFT", 0)),
					int(lanes.get("CENTER", 0)),
					int(lanes.get("RIGHT", 0)),
					m_trunc
				]

			# Unified Wall-only telemetry (canonical snapshot.wall_hp / snapshot.wall_max_hp)
			var cur_hp: int = snapshot.wall_hp
			var max_hp: int = snapshot.wall_max_hp
			var armor: int = int(f_data.get("armor", 40))
			var is_dest: bool = (cur_hp <= 0)
			if _lbl_wall_hp != null:
				_lbl_wall_hp.text = "WALL | HP: %d / %d | Armor: %d | Status: %s" % [
					cur_hp, max_hp, armor, "DESTROYED" if is_dest else "INTACT"
				]

			var deficit_notice: String = " [DEFICIT: -%d G]" % snapshot.unpaid_upkeep_amount if snapshot.has_economic_deficit else ""
			_lbl_treasury.text = "Treasury: %d Gold%s | %d Cores | %d Materials | %d Basic | %d Rare" % [
				gold_val, deficit_notice, core_val, mon_mat_val, basic_val, rare_val
			]

			if _lbl_treasury_card != null:
				_lbl_treasury_card.text = "TREASURY\nGold             %d\nMonster Core     %d\nMonster Material %d\nBasic Material   %d\nRare Material    %d" % [
					gold_val, core_val, mon_mat_val, basic_val, rare_val
				]

			if _lbl_deficit_banner != null:
				if snapshot.has_economic_deficit:
					_lbl_deficit_banner.visible = true
					_lbl_deficit_banner.text = "[ECONOMIC DEFICIT]\nUnpaid Upkeep: %d Gold" % snapshot.unpaid_upkeep_amount
				else:
					_lbl_deficit_banner.visible = false
					_lbl_deficit_banner.text = ""

			if snapshot.game_phase == "BATTLE":
				_update_debug_battle_cards(snapshot)


func _render_benteng_overview(snapshot: GameStateSnapshot) -> void:
	var def_sum: Dictionary = controller.get_wall_summary() if controller != null else {}
	var cur_hp: int = int(def_sum.get("current_hp", snapshot.wall_hp))
	var max_hp: int = int(def_sum.get("max_hp", snapshot.wall_max_hp))
	var status_str: String = str(def_sum.get("status", "DESTROYED" if cur_hp <= 0 else "INTACT"))

	if _bar_benteng_defense_line != null:
		_bar_benteng_defense_line.max_value = maxi(1, max_hp)
		_bar_benteng_defense_line.value = clampi(cur_hp, 0, max_hp)
	if _lbl_benteng_defense_line != null:
		_lbl_benteng_defense_line.text = "Wall HP: %d / %d [%s]" % [cur_hp, max_hp, status_str]

	if _lbl_benteng_next_wave != null:
		var intel: Dictionary = controller.get_next_wave_intel() if controller != null else {}
		var w_num: int = int(intel.get("wave", snapshot.current_wave))
		var days_left: int = int(intel.get("days_until_wave", snapshot.days_until_wave))
		var is_arriving: bool = bool(intel.get("is_wave_arriving", days_left <= 0))
		var countdown_txt: String = str(intel.get("arrival_countdown_text", ""))
		if countdown_txt.is_empty():
			if is_arriving or days_left <= 0:
				countdown_txt = "WAVE %d ARRIVING" % w_num
			elif days_left == 1:
				countdown_txt = "Arrival in 1 Day"
			else:
				countdown_txt = "Arrival in %d Days" % days_left
		var threat: int = int(intel.get("threat_budget", 0))
		var diff: String = str(intel.get("difficulty", "STANDARD"))
		var total_e: int = int(intel.get("total_enemies", 0))
		var traits: Array = intel.get("special_traits", [])
		var arrival: String = str(intel.get("arrival", "NORTH -> SOUTH (Lanes: LEFT / CENTER / RIGHT)"))
		var e_parts: Array[String] = []
		if str(intel.get("phase", "")) == "8D":
			var b_cnt: int = int(intel.get("basic_count", 0))
			var e_cnt: int = int(intel.get("elite_count", 0))
			var b_name: String = str(intel.get("basic_name", "Basic"))
			var e_name: String = str(intel.get("elite_name", "Elite"))
			if b_cnt > 0:
				e_parts.append("%s x%d" % [b_name, b_cnt])
			if e_cnt > 0:
				e_parts.append("%s x%d" % [e_name, e_cnt])
			if bool(intel.get("is_boss_wave", false)):
				var boss_lbl: String = str(intel.get("boss_name", "Dullahan"))
				e_parts.append("Boss: %s (%s)" % [boss_lbl, str(intel.get("boss_status", "PENDING"))])
		else:
			var enemies: Dictionary = intel.get("enemies", {})
			var name_map := {
				"MINION": "Goblin", "RAIDER": "Orc", "BRUTE": "Troll",
				"FLYER": "Flying Enemy", "SIEGE": "Siege Monster", "BOSS": "Boss"
			}
			for k in ["MINION", "RAIDER", "BRUTE", "FLYER", "SIEGE", "BOSS"]:
				var q: int = int(enemies.get(k, 0))
				if q > 0:
					e_parts.append("%s x%d" % [str(name_map.get(k, k)), q])
		var enemy_str: String = ", ".join(e_parts) if not e_parts.is_empty() else "Scout Party"
		var trait_str: String = ", ".join(traits) if not traits.is_empty() else "Standard"
		var fam_str: String = str(intel.get("family", "")).capitalize()
		var fam_suffix: String = (" | Family: %s" % fam_str) if not fam_str.is_empty() else ""
		_lbl_benteng_next_wave.text = "NEXT WAVE: Wave %d (%s) | Day %d\nThreat: %d (%s)%s\nEstimasi Musuh (%d total): %s\nSpecial Traits: %s\nKedatangan: %s" % [
			w_num, countdown_txt, snapshot.current_day, threat, diff, fam_suffix, total_e, enemy_str, trait_str, arrival
		]

	if _lbl_benteng_pop_soldier_hero != null:
		var p_data: Dictionary = snapshot.population_data
		var prog: Dictionary = snapshot.progression_data
		var tot_pop: int = int(p_data.get("total_population", 0))
		var house_cap: int = int(prog.get("housing_capacity", p_data.get("housing_capacity", 30)))
		var sol_cur: int = int(p_data.get("total_soldiers", 0))
		var sol_cap: int = int(prog.get("soldier_capacity", 18))
		var dep_cnt: int = controller.get_total_deployed_soldiers() if controller != null else 0
		var hero_cur: int = int(prog.get("living_heroes", snapshot.heroes_data.size()))
		var hero_cap: int = int(prog.get("hero_roster_capacity", 6))
		_lbl_benteng_pop_soldier_hero.text = "RINGKASAN KEKUATAN\nPopulasi: %d / %d (Sipil: %d, Pekerja: %d)\nPasukan: %d / %d (Ditempatkan: %d)\nHero Aktif: %d / %d" % [
			tot_pop, house_cap, int(p_data.get("civilians", 0)), int(p_data.get("workers", 0)),
			sol_cur, sol_cap, dep_cnt, hero_cur, hero_cap
		]

	if _btn_benteng_primary_action != null:
		match snapshot.game_phase:
			"PREPARATION":
				_btn_benteng_primary_action.text = "🔍 TINJAU GELOMBANG (WAVE %d)" % snapshot.current_wave
				_btn_benteng_primary_action.disabled = false
			"WAVE_PREVIEW":
				_btn_benteng_primary_action.text = "⚔ MULAI PERTEMPURAN (WAVE %d)" % snapshot.current_wave
				_btn_benteng_primary_action.disabled = false
			"BATTLE":
				_btn_benteng_primary_action.text = "⚔ KEMBALI KE MEDAN TEMPUR"
				_btn_benteng_primary_action.disabled = false
			"RESULT":
				_btn_benteng_primary_action.text = "📊 LIHAT HASIL PERTEMPURAN"
				_btn_benteng_primary_action.disabled = false
			"GAME_OVER":
				_btn_benteng_primary_action.text = "↺ MULAI ULANG SESI (GAME OVER)"
				_btn_benteng_primary_action.disabled = false
			_:
				_btn_benteng_primary_action.text = "Mulai Sesi"
				_btn_benteng_primary_action.disabled = false


func _render_perbaikan_benteng_page(snapshot: GameStateSnapshot) -> void:
	var def_sum: Dictionary = controller.get_wall_summary() if controller != null else {}
	var cur_hp: int = int(def_sum.get("current_hp", snapshot.wall_hp))
	var max_hp: int = int(def_sum.get("max_hp", snapshot.wall_max_hp))
	var status_str: String = str(def_sum.get("status", "DESTROYED" if cur_hp <= 0 else "INTACT"))
	var rep_workers: int = int(def_sum.get("repair_workers", int(snapshot.economy_data.get("repair_workers", 0))))
	var est_hp: int = int(def_sum.get("next_repair_hp", 0))
	var est_gold: int = int(def_sum.get("next_repair_gold_cost", 0))
	var can_rep: bool = bool(def_sum.get("can_repair", false))
	var phase: String = snapshot.game_phase
	var locked: bool = (phase == "BATTLE" or phase == "GAME_OVER")

	if _bar_repair_defense_line != null:
		_bar_repair_defense_line.max_value = maxi(1, max_hp)
		_bar_repair_defense_line.value = clampi(cur_hp, 0, max_hp)
	if _lbl_repair_defense_line != null:
		_lbl_repair_defense_line.text = "Wall HP: %d / %d [%s]" % [cur_hp, max_hp, status_str]
	if _lbl_repair_requirements != null:
		var lock_note: String = ""
		if phase == "GAME_OVER":
			lock_note = " | [TERKUNCI: GAME OVER]"
		elif phase == "BATTLE":
			lock_note = " | [TERKUNCI: BATTLE LOCK]"
		elif rep_workers <= 0:
			lock_note = " | [Butuh >= 1 Repair Worker di halaman Rakyat]"
		elif est_hp <= 0:
			lock_note = " | [Wall sudah 100% utuh]"
		_lbl_repair_requirements.text = "Repair Workers: %d | Biaya Emas: %d Gold (0.15 G/HP) | Material: 0 | Estimasi Pemulihan: +%d HP%s" % [
			rep_workers, est_gold, est_hp, lock_note
		]
	if _btn_repair_defense_line != null:
		_btn_repair_defense_line.disabled = locked or (not can_rep)
		if phase == "GAME_OVER":
			_btn_repair_defense_line.text = "🛡 REPAIR TERKUNCI [GAME OVER]"
		elif phase == "BATTLE":
			_btn_repair_defense_line.text = "🛡 REPAIR TERKUNCI [BATTLE LOCK]"
		elif est_hp <= 0:
			_btn_repair_defense_line.text = "🛡 WALL UTUH (100%)"
		else:
			_btn_repair_defense_line.text = "🛡 REPAIR WALL (+%d HP | %d Gold)" % [est_hp, est_gold]


func _get_phase_guidance_text(phase: String) -> String:
	match phase:
		"BOOT":
			return "Session in boot state. Click start to begin."
		"PREPARATION":
			return "Fase Persiapan — Konfigurasi pekerja, rekrutmen serdadu, penempatan regu, dan perlengkapan pahlawan."
		"WAVE_PREVIEW":
			return "Pratinjau Gelombang — Tinjau intelijen musuh dan finalisasi penempatan sebelum tempur."
		"BATTLE":
			return "Pertempuran Aktif — Seluruh konfigurasi regu, perlengkapan hero, dan alokasi gudang TERKUNCI (Battle Lock)."
		"RESULT":
			return "Hasil Pertempuran — Evaluasi kerusakan benteng, korban serdadu, status pahlawan, dan keausan perlengkapan."
		"RECOVERY":
			return "Pemulihan — Loot kas, reparasi, pemulihan fatigue hero, pertumbuhan populasi, dan pengembalian perlengkapan."
		"GAME_OVER":
			return "Benteng Runtuh — Pertahanan benteng gagal (HP 0). Sesi berakhir."
		_:
			return "Status fase tidak diketahui."


# ==============================================================================
# PHASE 4G HERO RECRUITMENT PANEL (RIGHT COLUMN)
# ==============================================================================

func _render_recruitment_panel(snapshot: GameStateSnapshot) -> void:
	if _recruitment_container == null:
		return
	for child in _recruitment_container.get_children():
		_recruitment_container.remove_child(child)
		child.queue_free()

	var gold: int = int(snapshot.economy_data.get("treasury_gold", 0))
	var cost: int = 500
	var is_battle: bool = (snapshot.game_phase == "BATTLE")
	var can_afford: bool = (gold >= cost)
	var can_rec: bool = (not is_battle and can_afford)

	var card := PanelContainer.new()
	var card_vbox := VBoxContainer.new()
	card.add_child(card_vbox)
	_recruitment_container.add_child(card)

	var lbl_cost := Label.new()
	lbl_cost.text = "Mercenary Guild | Biaya: %d Gold (Kas: %d Gold)" % [cost, gold]
	card_vbox.add_child(lbl_cost)

	# Role Picker
	var role_hbox := HBoxContainer.new()
	card_vbox.add_child(role_hbox)
	var lbl_pick := Label.new()
	lbl_pick.text = "Peran:"
	role_hbox.add_child(lbl_pick)

	var roles := ["KNIGHT", "ARCHER", "MAGE", "PRIEST"]
	for r in roles:
		var btn_r := Button.new()
		btn_r.name = "BtnPickRole_" + r
		btn_r.text = ("[%s]" if r == _selected_recruit_role else "%s") % r
		btn_r.disabled = is_battle
		btn_r.pressed.connect(func(role_choice=r):
			_selected_recruit_role = role_choice
			if _last_snapshot != null:
				_render_recruitment_panel(_last_snapshot)
		)
		role_hbox.add_child(btn_r)

	# Candidate Preview & Confirm Action (Phase 8C ContentRegistry driven)
	var act_hbox := HBoxContainer.new()
	card_vbox.add_child(act_hbox)

	var next_candidate = null
	if controller != null:
		next_candidate = controller.get_next_recruitable_hero_content(_selected_recruit_role)
	elif coordinator != null:
		next_candidate = coordinator.get_next_recruitable_hero_content(_selected_recruit_role)

	var lbl_cand := Label.new()
	if next_candidate != null:
		lbl_cand.text = "Kandidat: %s (%s | %d★ / Potensi %d★) [%s]" % [
			next_candidate.get_display_title(),
			next_candidate.role,
			next_candidate.starting_star,
			next_candidate.potential_star,
			next_candidate.id
		]
	else:
		lbl_cand.text = "Kandidat: Tidak ada pahlawan %s tersisa di Mercenary Guild" % _selected_recruit_role
	lbl_cand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_hbox.add_child(lbl_cand)

	var btn_rec := Button.new()
	btn_rec.name = "BtnRecruitHero"
	btn_rec.custom_minimum_size = Vector2(140, 44)
	var is_go: bool = (snapshot.game_phase == "GAME_OVER")
	if is_go:
		btn_rec.text = "Terkunci (Game Over)"
		btn_rec.disabled = true
	elif is_battle:
		btn_rec.text = "Terkunci (Battle Lock)"
		btn_rec.disabled = true
	elif next_candidate == null:
		btn_rec.text = "Semua %s Direkrut" % _selected_recruit_role
		btn_rec.disabled = true
	elif not can_afford:
		btn_rec.text = "Kas Tidak Cukup (%d/500 G)" % gold
		btn_rec.disabled = true
	else:
		btn_rec.text = "Konfirmasi Rekrut (500 G)"
		btn_rec.disabled = false

	btn_rec.pressed.connect(func(): _action_recruit_hero())
	act_hbox.add_child(btn_rec)


# ==============================================================================
# PHASE 4G PARTY MANAGEMENT (RIGHT COLUMN)
# ==============================================================================

func _render_party_management(snapshot: GameStateSnapshot) -> void:
	if _party_container == null:
		return
	for child in _party_container.get_children():
		_party_container.remove_child(child)
		child.queue_free()

	var is_battle: bool = (snapshot.game_phase == "BATTLE")

	# Render PARTY 1
	var p1_panel := PanelContainer.new()
	var p1_vbox := VBoxContainer.new()
	p1_panel.add_child(p1_vbox)
	_party_container.add_child(p1_panel)

	var p1_data: Dictionary = {}
	var p2_data: Dictionary = {}
	for p in snapshot.parties_data:
		if p.get("party_id", "") == "party_1":
			p1_data = p
		elif p.get("party_id", "") == "party_2":
			p2_data = p

	var p1_leader: String = str(p1_data.get("leader_hero_id", ""))
	var p1_members: Array = p1_data.get("member_hero_ids", [])

	var lbl_p1 := Label.new()
	lbl_p1.text = "PARTY 1 (Active Battle Party) — Anggota: %d/3 | Pemimpin: %s" % [
		p1_members.size(),
		p1_leader if not p1_leader.is_empty() else "(Belum Ada)"
	]
	p1_vbox.add_child(lbl_p1)

	if p1_members.is_empty():
		var lbl_empty := Label.new()
		lbl_empty.text = "  (Party 1 kosong — Tugaskan pahlawan dari cadangan)"
		p1_vbox.add_child(lbl_empty)
	else:
		for m_id in p1_members:
			var m_box := HBoxContainer.new()
			p1_vbox.add_child(m_box)
			var h_info: String = str(m_id)
			for hd in snapshot.heroes_data:
				if hd.get("hero_id", "") == m_id:
					h_info = "%s (Lv.%d %s)" % [hd.get("hero_name", m_id), hd.get("level", 1), hd.get("role", "")]
					break
			if m_id == p1_leader:
				h_info += " [LEADER]"

			var lbl_m := Label.new()
			lbl_m.text = h_info
			lbl_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			m_box.add_child(lbl_m)

			if m_id != p1_leader:
				var btn_lead := Button.new()
				btn_lead.name = "BtnSetLeader_party_1_" + str(m_id)
				btn_lead.text = "Jadikan Leader"
				btn_lead.disabled = is_battle
				btn_lead.pressed.connect(func(hid=m_id): _action_set_party_leader(hid, "party_1"))
				m_box.add_child(btn_lead)

			var btn_rem := Button.new()
			btn_rem.name = "BtnRemoveParty_party_1_" + str(m_id)
			btn_rem.text = "Lepas"
			btn_rem.disabled = is_battle
			btn_rem.pressed.connect(func(hid=m_id): _action_remove_hero_from_party(hid))
			m_box.add_child(btn_rem)

	# Render PARTY 2
	var p2_panel := PanelContainer.new()
	var p2_vbox := VBoxContainer.new()
	p2_panel.add_child(p2_vbox)
	_party_container.add_child(p2_panel)

	var p2_leader: String = str(p2_data.get("leader_hero_id", ""))
	var p2_members: Array = p2_data.get("member_hero_ids", [])

	var lbl_p2 := Label.new()
	lbl_p2.text = "PARTY 2 (Management Reserve) — Anggota: %d/3 | Pemimpin: %s" % [
		p2_members.size(),
		p2_leader if not p2_leader.is_empty() else "(Belum Ada)"
	]
	p2_vbox.add_child(lbl_p2)

	if p2_members.is_empty():
		var lbl_empty2 := Label.new()
		lbl_empty2.text = "  (Party 2 kosong)"
		p2_vbox.add_child(lbl_empty2)
	else:
		for m_id in p2_members:
			var m_box2 := HBoxContainer.new()
			p2_vbox.add_child(m_box2)
			var h_info2: String = str(m_id)
			for hd in snapshot.heroes_data:
				if hd.get("hero_id", "") == m_id:
					h_info2 = "%s (Lv.%d %s)" % [hd.get("hero_name", m_id), hd.get("level", 1), hd.get("role", "")]
					break
			if m_id == p2_leader:
				h_info2 += " [LEADER]"

			var lbl_m2 := Label.new()
			lbl_m2.text = h_info2
			lbl_m2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			m_box2.add_child(lbl_m2)

			if m_id != p2_leader:
				var btn_lead2 := Button.new()
				btn_lead2.name = "BtnSetLeader_party_2_" + str(m_id)
				btn_lead2.text = "Jadikan Leader"
				btn_lead2.disabled = is_battle
				btn_lead2.pressed.connect(func(hid=m_id): _action_set_party_leader(hid, "party_2"))
				m_box2.add_child(btn_lead2)

			var btn_rem2 := Button.new()
			btn_rem2.name = "BtnRemoveParty_party_2_" + str(m_id)
			btn_rem2.text = "Lepas"
			btn_rem2.disabled = is_battle
			btn_rem2.pressed.connect(func(hid=m_id): _action_remove_hero_from_party(hid))
			m_box2.add_child(btn_rem2)

	# Render RESERVE
	var res_panel := PanelContainer.new()
	var res_vbox := VBoxContainer.new()
	res_panel.add_child(res_vbox)
	_party_container.add_child(res_panel)

	var lbl_res := Label.new()
	lbl_res.text = "RESERVE (Pahlawan Cadangan):"
	res_vbox.add_child(lbl_res)

	var reserve_heroes: Array = []
	for hd in snapshot.heroes_data:
		var pid: String = str(hd.get("party_id", ""))
		var alive: bool = bool(hd.get("is_alive", true))
		if pid.is_empty() and alive:
			reserve_heroes.append(hd)

	if reserve_heroes.is_empty():
		var lbl_no_res := Label.new()
		lbl_no_res.text = "  (Tidak ada pahlawan di cadangan)"
		res_vbox.add_child(lbl_no_res)
	else:
		for rh in reserve_heroes:
			var rh_id: String = str(rh.get("hero_id", ""))
			var rh_name: String = str(rh.get("hero_name", rh_id))
			var rh_lvl: int = int(rh.get("level", 1))
			var rh_role: String = str(rh.get("role", ""))

			var r_box := HBoxContainer.new()
			res_vbox.add_child(r_box)

			var lbl_rh := Label.new()
			lbl_rh.text = "%s (Lv.%d %s)" % [rh_name, rh_lvl, rh_role]
			lbl_rh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r_box.add_child(lbl_rh)

			var btn_p1 := Button.new()
			btn_p1.name = "BtnAssign_party_1_" + rh_id
			btn_p1.text = "+ Party 1"
			btn_p1.disabled = (is_battle or p1_members.size() >= 3)
			btn_p1.pressed.connect(func(hid=rh_id): _action_assign_hero_to_party(hid, "party_1"))
			r_box.add_child(btn_p1)

			var btn_p2 := Button.new()
			btn_p2.name = "BtnAssign_party_2_" + rh_id
			btn_p2.text = "+ Party 2"
			btn_p2.disabled = (is_battle or p2_members.size() >= 3)
			btn_p2.pressed.connect(func(hid=rh_id): _action_assign_hero_to_party(hid, "party_2"))
			r_box.add_child(btn_p2)


# ==============================================================================
# PHASE 4G HERO ROSTER (RIGHT COLUMN)
# ==============================================================================

func _render_hero_roster(snapshot: GameStateSnapshot) -> void:
	if _hero_container == null:
		return
	for child in _hero_container.get_children():
		_hero_container.remove_child(child)
		child.queue_free()

	if snapshot.heroes_data.is_empty():
		if _lbl_heroes != null:
			_lbl_heroes.text = "No heroes registered."
		return

	# Pastikan ada hero terpilih default
	if _selected_hero_id.is_empty():
		_selected_hero_id = str(snapshot.heroes_data[0].get("hero_id", ""))
	else:
		var found_selected: bool = false
		for h in snapshot.heroes_data:
			if str(h.get("hero_id", "")) == _selected_hero_id:
				found_selected = true
				break
		if not found_selected and not snapshot.heroes_data.is_empty():
			_selected_hero_id = str(snapshot.heroes_data[0].get("hero_id", ""))

	if _lbl_heroes != null:
		_lbl_heroes.text = "Active Heroes: %d | Terpilih: %s" % [snapshot.heroes_data.size(), _selected_hero_id]

	for h in snapshot.heroes_data:
		var hero_id: String = str(h.get("hero_id", ""))
		var name_str: String = str(h.get("hero_name", "Hero"))
		var role_str: String = str(h.get("role", "KNIGHT"))
		var lvl: int = int(h.get("level", 1))
		var cur_star: int = int(h.get("current_star", 1))
		var pot_star: int = int(h.get("potential_star", 3))
		var cur_exp: int = int(h.get("current_exp", 0))
		var req_exp: int = int(h.get("required_exp", 120))
		if req_exp <= 0:
			req_exp = int(floor(120.0 * pow(float(lvl), 1.55)))
		var fat: int = int(h.get("fatigue", 0))
		var mor: int = int(h.get("morale", 100))
		var lifecycle: String = str(h.get("lifecycle_state", "ROSTER_ACTIVE"))
		var pid: String = str(h.get("party_id", ""))
		var party_label: String = "RESERVE" if pid.is_empty() else pid.to_upper()
		var alive: bool = bool(h.get("is_alive", true))
		var is_selected: bool = (hero_id == _selected_hero_id)

		var hero_card := PanelContainer.new()
		var card_vbox := VBoxContainer.new()
		hero_card.add_child(card_vbox)
		_hero_container.add_child(hero_card)

		var status_str: String = "ALIVE" if alive else "DEAD (Permadeath)"
		var lbl_info := Label.new()
		lbl_info.text = "%s (Lv.%d) [%s] [%d★ / %d★] [%s]" % [
			name_str, lvl, role_str, cur_star, pot_star, status_str
		]
		card_vbox.add_child(lbl_info)

		var lbl_stats := Label.new()
		lbl_stats.text = "EXP: %d/%d | Fatigue: %d/100 | Morale: %d/150" % [
			cur_exp, req_exp, fat, mor
		]
		card_vbox.add_child(lbl_stats)

		var daily_act_card: String = str(h.get("daily_action", "NONE"))
		var daily_tag_card: String = "Ready" if daily_act_card == "NONE" else ("TRAINED" if daily_act_card == "TRAIN" else "RESTED")
		var lbl_party := Label.new()
		lbl_party.text = "Status: [%s] | Regu: [%s] | Day %d Action: [%s]" % [lifecycle, party_label, snapshot.current_day, daily_tag_card]
		card_vbox.add_child(lbl_party)

		var sel_hbox := HBoxContainer.new()
		card_vbox.add_child(sel_hbox)

		var btn_select := Button.new()
		btn_select.name = "BtnSelect_" + hero_id
		btn_select.text = "[TERPILIH]" if is_selected else "Pilih / Lihat Detail"
		btn_select.disabled = is_selected
		btn_select.pressed.connect(func(hid=hero_id):
			_selected_hero_id = hid
			if _last_snapshot != null:
				_render_hero_roster(_last_snapshot)
				_render_hero_detail_panel(_last_snapshot)
		)
		sel_hbox.add_child(btn_select)


# ==============================================================================
# PHASE 4G HERO DETAIL PANEL (RIGHT COLUMN)
# ==============================================================================

func _render_hero_detail_panel(snapshot: GameStateSnapshot) -> void:
	if _hero_detail_container == null:
		return
	for child in _hero_detail_container.get_children():
		_hero_detail_container.remove_child(child)
		child.queue_free()

	if _selected_hero_id.is_empty():
		var lbl_empty := Label.new()
		lbl_empty.text = "(Pilih pahlawan dari roster untuk melihat detail)"
		_hero_detail_container.add_child(lbl_empty)
		return

	var hero_data: Dictionary = {}
	for h in snapshot.heroes_data:
		if str(h.get("hero_id", "")) == _selected_hero_id:
			hero_data = h
			break

	if hero_data.is_empty():
		var lbl_none := Label.new()
		lbl_none.text = "(Pahlawan terpilih tidak ditemukan)"
		_hero_detail_container.add_child(lbl_none)
		return

	var hid: String = str(hero_data.get("hero_id", ""))
	var name_str: String = str(hero_data.get("hero_name", "Hero"))
	var role_str: String = str(hero_data.get("role", "KNIGHT"))
	var lvl: int = int(hero_data.get("level", 1))
	var cur_star: int = int(hero_data.get("current_star", 1))
	var pot_star: int = int(hero_data.get("potential_star", 3))
	var cur_exp: int = int(hero_data.get("current_exp", 0))
	var req_exp: int = int(hero_data.get("required_exp", 120))
	if req_exp <= 0:
		req_exp = int(floor(120.0 * pow(float(lvl), 1.55)))
	var cap: int = int(hero_data.get("level_cap", 10))
	var asc_cost: int = int(hero_data.get("ascension_cost", 150))
	var hp: int = int(hero_data.get("base_hp", 250))
	var b_atk: int = int(hero_data.get("base_atk", 35))
	var b_def: int = int(hero_data.get("base_def", 20))
	var eff_atk: int = int(hero_data.get("effective_atk", 35))
	var eff_def: int = int(hero_data.get("effective_def", 20))
	var fat: int = int(hero_data.get("fatigue", 0))
	var mor: int = int(hero_data.get("morale", 100))
	var lifecycle: String = str(hero_data.get("lifecycle_state", "ROSTER_ACTIVE"))
	var pid: String = str(hero_data.get("party_id", ""))
	var party_str: String = "RESERVE" if pid.is_empty() else pid.to_upper()
	var alive: bool = bool(hero_data.get("is_alive", true))
	var unlocked_skills: Array = hero_data.get("unlocked_skills", [])
	var t_points: int = int(hero_data.get("talent_points", 0))
	var alloc_talents: Dictionary = hero_data.get("allocated_talents", {})
	var t_atk_mult: float = float(hero_data.get("talent_atk_multiplier", 1.0))
	var t_def_mult: float = float(hero_data.get("talent_def_multiplier", 1.0))
	var chem_map: Dictionary = hero_data.get("chemistry_map", {})
	var prim: String = str(hero_data.get("primary_equipment", "NONE"))
	var sec: String = str(hero_data.get("secondary_equipment", "NONE"))
	var arm: String = str(hero_data.get("armor_equipment", "NONE"))
	var is_battle: bool = (snapshot.game_phase == "BATTLE")

	var card := PanelContainer.new()
	var card_vbox := VBoxContainer.new()
	card.add_child(card_vbox)
	_hero_detail_container.add_child(card)

	# --- 1. Identity & Combat Stats ---
	var lbl_title := Label.new()
	lbl_title.text = ">>> DETAIL: %s [%s] <<<" % [name_str, role_str]
	card_vbox.add_child(lbl_title)

	var lbl_ident := Label.new()
	lbl_ident.text = "Identitas: Bintang %d★ / %d★ | Status: %s | Regu: %s" % [
		cur_star, pot_star, "ALIVE" if alive else "DEAD (Permadeath)", party_str
	]
	card_vbox.add_child(lbl_ident)

	var lbl_prog := Label.new()
	lbl_prog.text = "Level: %d (Level Cap: %d) | EXP: %d / %d | Lifecycle: %s" % [
		lvl, cap, cur_exp, req_exp, lifecycle
	]
	card_vbox.add_child(lbl_prog)

	var lbl_stats := Label.new()
	lbl_stats.text = "Combat Stats: HP: %d | ATK: %d (Base: %d) | DEF: %d (Base: %d)" % [
		hp, eff_atk, b_atk, eff_def, b_def
	]
	card_vbox.add_child(lbl_stats)

	var content_id_str: String = str(hero_data.get("content_id", ""))
	if not content_id_str.is_empty():
		var h_mdef: int = int(hero_data.get("base_mdef", 0))
		var h_aspd: float = float(hero_data.get("base_aspd", 1.0))
		var h_range: int = int(hero_data.get("attack_range", 1))
		var h_arch: String = str(hero_data.get("archetype", ""))
		var h_pskill: String = str(hero_data.get("primary_content_skill_id", ""))
		var lbl_c_stats := Label.new()
		lbl_c_stats.name = "LblHeroContentStats"
		lbl_c_stats.text = "Content Stats [%s]: MDEF: %d | ASPD: %.2f | Range: %d | Archetype: %s | Skill: %s" % [
			content_id_str, h_mdef, h_aspd, h_range, h_arch if not h_arch.is_empty() else "-", h_pskill if not h_pskill.is_empty() else "-"
		]
		card_vbox.add_child(lbl_c_stats)

	var lbl_cond := Label.new()
	lbl_cond.text = "Kondisi: Fatigue: %d/100 | Morale: %d/150" % [fat, mor]
	card_vbox.add_child(lbl_cond)

	if not alive:
		var dead_lbl := Label.new()
		dead_lbl.text = "[PERMADEATH: Pahlawan gugur permanen. Seluruh aksi terkunci.]"
		card_vbox.add_child(dead_lbl)
		return

	if is_battle:
		var battle_lbl := Label.new()
		battle_lbl.text = "[BATTLE LOCK: Seluruh mutasi pahlawan terkunci selama pertempuran.]"
		card_vbox.add_child(battle_lbl)

	card_vbox.add_child(HSeparator.new())

	# --- 2. Progression Actions: Ascension, Training, Rest (Max 1 Daily Action per Day) ---
	var act_header := Label.new()
	act_header.text = "-- Aksi Progresi & Pemulihan (Maks 1 Aksi Harian: TRAIN atau REST) --"
	card_vbox.add_child(act_header)

	var daily_action: String = str(hero_data.get("daily_action", controller.get_hero_daily_action(hid) if controller != null else "NONE"))
	var acted_today: bool = bool(hero_data.get("acted_today", daily_action != "NONE"))
	var daily_status_text: String = "Ready (Belum beraksi hari ini)"
	if daily_action == "TRAIN":
		daily_status_text = "TRAINED (Terkunci hingga Next Day)"
	elif daily_action == "REST":
		daily_status_text = "RESTED (Terkunci hingga Next Day)"

	_lbl_hero_daily_action = Label.new()
	_lbl_hero_daily_action.name = "LblHeroDailyAction"
	_lbl_hero_daily_action.text = "Day %d | Daily Action: %s" % [snapshot.current_day, daily_status_text]
	card_vbox.add_child(_lbl_hero_daily_action)

	var prog_hbox := HBoxContainer.new()
	card_vbox.add_child(prog_hbox)

	# Ascension Button (Phase 7F: full Gold + Material preview from snapshot)
	var asc_prev: Dictionary = hero_data.get("ascension_preview", {})
	if asc_prev.is_empty() and controller != null:
		asc_prev = controller.get_hero_ascension_preview(hid)
	var asc_costs: Dictionary = asc_prev.get("costs", hero_data.get("ascension_resource_cost", {"GOLD": asc_cost}))
	var asc_reason: String = str(asc_prev.get("reason", "OK"))
	var can_asc_coord: bool = bool(asc_prev.get("can_ascend", controller.can_ascend_hero(hid) if controller else false))
	var asc_cost_parts: Array[String] = []
	if int(asc_costs.get("GOLD", 0)) > 0:
		asc_cost_parts.append("%d Gold" % int(asc_costs.get("GOLD", 0)))
	if int(asc_costs.get("RARE_MATERIAL", 0)) > 0:
		asc_cost_parts.append("%d Rare Material" % int(asc_costs.get("RARE_MATERIAL", 0)))
	if int(asc_costs.get("MONSTER_CORE", 0)) > 0:
		asc_cost_parts.append("%d Monster Core" % int(asc_costs.get("MONSTER_CORE", 0)))
	if int(asc_costs.get("BASIC_MATERIAL", 0)) > 0:
		asc_cost_parts.append("%d Basic Material" % int(asc_costs.get("BASIC_MATERIAL", 0)))
	var asc_cost_label: String = " + ".join(asc_cost_parts) if not asc_cost_parts.is_empty() else ("%d Gold" % asc_cost)

	var lbl_asc_preview := Label.new()
	lbl_asc_preview.name = "LblHeroAscensionPreview"
	if cur_star >= pot_star or cur_star >= 5:
		lbl_asc_preview.text = "Ascension: %d★ / %d★ [MAX POTENTIAL]" % [cur_star, pot_star]
	else:
		var target_s: int = mini(cur_star + 1, pot_star)
		var lock_note: String = "" if can_asc_coord else (" | [LOCKED: %s]" % _format_progression_reason(asc_reason, asc_costs, 0))
		lbl_asc_preview.text = "Ascension: %s -> %s | Cost: %s%s" % [
			"★".repeat(cur_star), "★".repeat(target_s), asc_cost_label, lock_note
		]
	card_vbox.add_child(lbl_asc_preview)

	var btn_asc := Button.new()
	btn_asc.name = "BtnAscendHero"
	btn_asc.custom_minimum_size = Vector2(140, 44)
	if can_asc_coord:
		btn_asc.text = "ASCEND (%s)" % asc_cost_label
	elif cur_star >= pot_star or cur_star >= 5:
		btn_asc.text = "[MAX ★]"
	else:
		btn_asc.text = "[LOCKED] Ascend (%s)" % asc_cost_label
	btn_asc.tooltip_text = _format_progression_reason(asc_reason, asc_costs, 0) if not can_asc_coord else ("Ascend: %s" % asc_cost_label)
	btn_asc.disabled = not can_asc_coord
	btn_asc.pressed.connect(func(): _action_ascend_hero(hid))
	prog_hbox.add_child(btn_asc)

	# Training Button (Daily Action: TRAIN XOR REST, reset ONLY on Next Day)
	var train_exp: int = int(snapshot.progression_data.get("training_exp_yield", 40))
	var btn_train := Button.new()
	btn_train.name = "BtnTrainHero"
	btn_train.custom_minimum_size = Vector2(150, 44)
	var can_train: bool = controller.can_train_hero(hid) if controller else false
	if acted_today:
		btn_train.text = "[LOCKED] Latihan (+%d EXP)" % train_exp
		btn_train.tooltip_text = "Hero already performed a daily action today."
	else:
		btn_train.text = "Latihan (+%d EXP, +15 Fat)" % train_exp
		btn_train.tooltip_text = "Latihan harian (+%d EXP, +15 Fatigue). Mengunci aksi harian Hero hingga Next Day." % train_exp
	btn_train.disabled = not can_train
	btn_train.pressed.connect(func(): _action_train_hero(hid))
	prog_hbox.add_child(btn_train)

	# Rest Button (Daily Action: TRAIN XOR REST, reset ONLY on Next Day)
	var btn_rest := Button.new()
	btn_rest.name = "BtnRestHero"
	btn_rest.custom_minimum_size = Vector2(150, 44)
	var can_rest: bool = controller.can_rest_hero(hid) if controller else false
	if acted_today:
		btn_rest.text = "[LOCKED] Istirahat (-25 Fat)"
		btn_rest.tooltip_text = "Hero already performed a daily action today."
	else:
		btn_rest.text = "Istirahat (-25 Fat, +5 Mor)"
		btn_rest.tooltip_text = "Istirahat harian (-25 Fatigue, +5 Morale). Mengunci aksi harian Hero hingga Next Day."
	btn_rest.disabled = not can_rest
	btn_rest.pressed.connect(func(): _action_rest_hero(hid))
	prog_hbox.add_child(btn_rest)

	card_vbox.add_child(HSeparator.new())

	# --- 3. Canonical Skills Catalog ---
	var skill_header := Label.new()
	skill_header.text = "-- Keahlian Kanonikal (%s) --" % role_str
	card_vbox.add_child(skill_header)

	var canon_skills: Array = HeroSkill.get_skills_for_role(role_str)
	for sk in canon_skills:
		if sk is HeroSkill:
			var s_obj := sk as HeroSkill
			var s_box := HBoxContainer.new()
			card_vbox.add_child(s_box)

			var is_unlocked: bool = (s_obj.skill_id in unlocked_skills)
			var can_unlock: bool = controller.can_unlock_hero_skill(hid, s_obj.skill_id) if controller else false

			var status_tag: String = "[TERBUKA]" if is_unlocked else "[TERKUNCI]"
			var lbl_sk := Label.new()
			lbl_sk.text = "%s %s (Lv.%d req) - %s (+%.0f%%)" % [
				status_tag, s_obj.skill_name, s_obj.required_level, s_obj.skill_type, (s_obj.power_multiplier - 1.0) * 100.0
			]
			lbl_sk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			s_box.add_child(lbl_sk)

			var btn_unl := Button.new()
			btn_unl.name = "BtnUnlockSkill_" + s_obj.skill_id
			btn_unl.text = "Terbuka" if is_unlocked else "Buka Skill"
			btn_unl.disabled = (is_unlocked or not can_unlock)
			btn_unl.pressed.connect(func(sid=s_obj.skill_id): _action_unlock_skill(hid, sid))
			s_box.add_child(btn_unl)

	card_vbox.add_child(HSeparator.new())

	# --- 4. Talent Tree ---
	var talent_header := Label.new()
	talent_header.text = "-- Pohon Bakat (Poin Tersedia: %d) --" % t_points
	card_vbox.add_child(talent_header)

	var mult_lbl := Label.new()
	mult_lbl.text = "Pengali Bakat: ATK x%.2f | DEF x%.2f" % [t_atk_mult, t_def_mult]
	card_vbox.add_child(mult_lbl)

	var branches := ["OFFENSE", "DEFENSE", "LEADERSHIP"]
	for br in branches:
		var br_box := HBoxContainer.new()
		card_vbox.add_child(br_box)

		var cur_lvl: int = int(alloc_talents.get(br, 0))
		var desc: String = ""
		match br:
			"OFFENSE": desc = "+2% ATK per tingkat"
			"DEFENSE": desc = "+2% DEF per tingkat"
			"LEADERSHIP": desc = "+1% ATK & +1% DEF per tingkat"

		var lbl_br := Label.new()
		lbl_br.text = "%-11s: Lv.%d/3 (%s)" % [br, cur_lvl, desc]
		lbl_br.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		br_box.add_child(lbl_br)

		var can_alloc: bool = controller.can_allocate_hero_talent(hid, br) if controller else false
		var btn_alloc := Button.new()
		btn_alloc.name = "BtnAllocateTalent_" + br
		btn_alloc.text = "Maks" if cur_lvl >= 3 else "Alokasikan (+1)"
		btn_alloc.disabled = (cur_lvl >= 3 or not can_alloc)
		btn_alloc.pressed.connect(func(branch=br): _action_allocate_talent(hid, branch))
		br_box.add_child(btn_alloc)

	card_vbox.add_child(HSeparator.new())

	# --- 5. Chemistry Information (Display Only) ---
	var chem_header := Label.new()
	chem_header.text = "-- Kemitraan Tempur (Chemistry - Display Only) --"
	card_vbox.add_child(chem_header)

	if chem_map.is_empty():
		var no_chem := Label.new()
		no_chem.text = "  (Belum ada chemistry — terbentuk dari pertempuran bersama di Party 1)"
		card_vbox.add_child(no_chem)
	else:
		for partner_id in chem_map:
			var pts: int = int(chem_map[partner_id])
			var bonus_pct: float = float(pts) * 0.5
			var partner_name: String = str(partner_id)
			for hd in snapshot.heroes_data:
				if hd.get("hero_id", "") == partner_id:
					partner_name = str(hd.get("hero_name", partner_id))
					break
			var chem_lbl := Label.new()
			chem_lbl.text = "  - Kemitraan dengan %s: %d / 50 poin (+%.1f%% efektivitas bersama)" % [
				partner_name, pts, bonus_pct
			]
			card_vbox.add_child(chem_lbl)

	card_vbox.add_child(HSeparator.new())

	# --- 6. Equipment Controls (Existing Shared Warehouse APIs) ---
	var eq_header := Label.new()
	eq_header.text = "-- Perlengkapan Terpasang --"
	card_vbox.add_child(eq_header)

	var cur_gear_lbl := Label.new()
	cur_gear_lbl.text = "Saat Ini: [Primary: %s | Secondary: %s | Armor: %s]" % [prim, sec, arm]
	card_vbox.add_child(cur_gear_lbl)

	if not is_battle:
		var allowed_primary: Array[String] = []
		var allowed_secondary: Array[String] = []
		var allowed_armor: Array[String] = []
		if controller != null:
			allowed_primary = controller.get_hero_allowed_equipment_for_slot(hid, "PRIMARY")
			allowed_secondary = controller.get_hero_allowed_equipment_for_slot(hid, "SECONDARY")
			allowed_armor = controller.get_hero_allowed_equipment_for_slot(hid, "ARMOR")
		elif coordinator != null:
			allowed_primary = coordinator.get_hero_allowed_equipment_for_slot(hid, "PRIMARY")
			allowed_secondary = coordinator.get_hero_allowed_equipment_for_slot(hid, "SECONDARY")
			allowed_armor = coordinator.get_hero_allowed_equipment_for_slot(hid, "ARMOR")

		# Primary Slot
		var p_hbox := HBoxContainer.new()
		card_vbox.add_child(p_hbox)
		var p_label := Label.new()
		p_label.text = "Primary:"
		p_hbox.add_child(p_label)

		if prim != "NONE":
			var btn_unequip_p := Button.new()
			btn_unequip_p.text = "Lepas (%s)" % prim
			btn_unequip_p.pressed.connect(func(): _action_unequip_hero(hid, "PRIMARY"))
			p_hbox.add_child(btn_unequip_p)
		elif allowed_primary.is_empty():
			var lbl_no_p := Label.new()
			lbl_no_p.text = "(Tidak tersedia)"
			p_hbox.add_child(lbl_no_p)
		else:
			for w_type in allowed_primary:
				var stock_val: int = _get_warehouse_stock(w_type)
				var btn_equip := Button.new()
				btn_equip.text = "+%s (%d)" % [w_type, stock_val]
				btn_equip.disabled = (stock_val < 1)
				btn_equip.pressed.connect(func(eq=w_type): _action_equip_hero(hid, "PRIMARY", eq))
				p_hbox.add_child(btn_equip)

		# Secondary Slot
		var s_hbox := HBoxContainer.new()
		card_vbox.add_child(s_hbox)
		var s_label := Label.new()
		s_label.text = "Secondary:"
		s_hbox.add_child(s_label)

		if sec != "NONE":
			var btn_unequip_s := Button.new()
			btn_unequip_s.text = "Lepas (%s)" % sec
			btn_unequip_s.pressed.connect(func(): _action_unequip_hero(hid, "SECONDARY"))
			s_hbox.add_child(btn_unequip_s)
		elif allowed_secondary.is_empty():
			var lbl_no_s := Label.new()
			lbl_no_s.text = "(Tidak ada slot Secondary untuk %s)" % role_str
			s_hbox.add_child(lbl_no_s)
		else:
			for s_type in allowed_secondary:
				var s_stock: int = _get_warehouse_stock(s_type)
				var btn_sec := Button.new()
				btn_sec.text = "+%s (%d)" % [s_type, s_stock]
				btn_sec.disabled = (s_stock < 1 or prim == s_type)
				btn_sec.pressed.connect(func(eq=s_type): _action_equip_hero(hid, "SECONDARY", eq))
				s_hbox.add_child(btn_sec)

		# Armor Slot
		var a_hbox := HBoxContainer.new()
		card_vbox.add_child(a_hbox)
		var a_label := Label.new()
		a_label.text = "Armor:"
		a_hbox.add_child(a_label)

		if arm != "NONE":
			var btn_unequip_a := Button.new()
			btn_unequip_a.text = "Lepas (%s)" % arm
			btn_unequip_a.pressed.connect(func(): _action_unequip_hero(hid, "ARMOR"))
			a_hbox.add_child(btn_unequip_a)
		elif allowed_armor.is_empty():
			var lbl_no_a := Label.new()
			lbl_no_a.text = "(Tidak tersedia)"
			a_hbox.add_child(lbl_no_a)
		else:
			for a_type in allowed_armor:
				var armor_stock: int = _get_warehouse_stock(a_type)
				var btn_armor := Button.new()
				btn_armor.text = "+%s (%d)" % [a_type, armor_stock]
				btn_armor.disabled = (armor_stock < 1)
				btn_armor.pressed.connect(func(eq=a_type): _action_equip_hero(hid, "ARMOR", eq))
				a_hbox.add_child(btn_armor)


# ==============================================================================
# PHASE 4G ACTION HANDLERS
# ==============================================================================

func _action_recruit_hero() -> void:
	if controller == null:
		return
	if not controller.can_recruit_hero():
		_set_feedback("[DITOLAK] Gagal merekrut: Kas tidak mencukupi (500 Gold) atau Battle Lock aktif.")
		return
	var new_hero = controller.recruit_hero(_selected_recruit_role)
	if new_hero != null:
		_selected_hero_id = new_hero.hero_id
		_set_feedback("[REKRUTMEN] Berhasil merekrut pahlawan baru: %s (%s, %d★/%d★) seharga 500 Gold." % [
			new_hero.hero_name, new_hero.role, new_hero.current_star, new_hero.potential_star
		])
	else:
		_set_feedback("[DITOLAK] Gagal merekrut pahlawan baru.")


func _action_ascend_hero(hero_id: String) -> void:
	if controller == null:
		return
	var res: Dictionary = controller.ascend_hero_with_result(hero_id)
	if bool(res.get("success", false)):
		var s_before: int = int(res.get("star_before", 1))
		var s_after: int = int(res.get("star_after", s_before + 1))
		_set_feedback("[ASCENSION] [ASCENSION SUCCESS] %s %s -> %s!" % [hero_id, "★".repeat(s_before), "★".repeat(s_after)])
	else:
		var reason_str: String = _format_progression_reason(str(res.get("reason", "INVALID")), res.get("costs", {}), 0)
		_set_feedback("[DITOLAK] [ASCENSION FAILED] %s: %s" % [hero_id, reason_str])


func _action_train_hero(hero_id: String) -> void:
	if controller == null:
		return
	var already_acted: bool = controller.has_hero_acted_today(hero_id)
	var exp_yield: int = controller.get_training_exp_yield()
	var ok: bool = controller.train_hero(hero_id)
	if ok:
		_set_feedback("[LATIHAN] Sesi latihan %s berhasil (+%d EXP, +15 Fatigue). Aksi harian terkunci hingga Next Day." % [hero_id, exp_yield])
	elif already_acted:
		_set_feedback("[DITOLAK] Hero already performed a daily action today. (%s)" % hero_id)
	else:
		_set_feedback("[DITOLAK] Latihan %s ditolak: Kelelahan melampaui batas atau Battle Lock aktif." % hero_id)


func _action_rest_hero(hero_id: String) -> void:
	if controller == null:
		return
	var already_acted: bool = controller.has_hero_acted_today(hero_id)
	var ok: bool = controller.rest_hero(hero_id)
	if ok:
		_set_feedback("[ISTIRAHAT] Pahlawan %s beristirahat (-25 Fatigue, +5 Morale). Aksi harian terkunci hingga Next Day." % hero_id)
	elif already_acted:
		_set_feedback("[DITOLAK] Hero already performed a daily action today. (%s)" % hero_id)
	else:
		_set_feedback("[DITOLAK] Istirahat %s ditolak: Battle Lock aktif atau status tidak valid." % hero_id)


func _action_unlock_skill(hero_id: String, skill_id: String) -> void:
	if controller == null:
		return
	var ok: bool = controller.unlock_hero_skill(hero_id, skill_id)
	if ok:
		_set_feedback("[SKILL] Berhasil membuka keahlian [%s] untuk pahlawan %s!" % [skill_id, hero_id])
	else:
		_set_feedback("[DITOLAK] Gagal membuka skill %s: Level belum memenuhi atau Battle Lock aktif." % skill_id)


func _action_allocate_talent(hero_id: String, branch_id: String) -> void:
	if controller == null:
		return
	var ok: bool = controller.allocate_hero_talent(hero_id, branch_id)
	if ok:
		_set_feedback("[BAKAT] Berhasil mengalokasikan 1 poin bakat ke cabang [%s] untuk %s!" % [branch_id, hero_id])
	else:
		_set_feedback("[DITOLAK] Gagal alokasi bakat %s: Poin tidak cukup, cabang sudah maksimal, atau Battle Lock aktif." % branch_id)


func _action_assign_hero_to_party(hero_id: String, party_id: String) -> void:
	if controller == null:
		return
	var ok: bool = controller.assign_hero_to_party(hero_id, party_id)
	if ok:
		_set_feedback("[REGU] Pahlawan %s berhasil ditugaskan ke [%s]." % [hero_id, party_id])
	else:
		_set_feedback("[DITOLAK] Penugasan %s ke %s ditolak: Regu penuh, pahlawan sudah berada di regu lain, atau Battle Lock aktif." % [hero_id, party_id])


func _action_remove_hero_from_party(hero_id: String) -> void:
	if controller == null:
		return
	var ok: bool = controller.remove_hero_from_party(hero_id)
	if ok:
		_set_feedback("[REGU] Pahlawan %s dikeluarkan dari regu (kembali ke RESERVE)." % hero_id)
	else:
		_set_feedback("[DITOLAK] Gagal mengeluarkan %s dari regu: Battle Lock aktif." % hero_id)


func _action_set_party_leader(hero_id: String, party_id: String) -> void:
	if controller == null:
		return
	var ok: bool = controller.set_party_leader(hero_id, party_id)
	if ok:
		_set_feedback("[LEADER] Pahlawan %s ditetapkan sebagai pemimpin [%s]." % [hero_id, party_id])
	else:
		_set_feedback("[DITOLAK] Gagal menetapkan pemimpin %s untuk %s: Bukan anggota regu atau Battle Lock aktif." % [hero_id, party_id])


# ==============================================================================
# SHARED WAREHOUSE CONSERVATION RENDERING (RIGHT COLUMN)
# ==============================================================================

func _render_warehouse_conservation(snapshot: GameStateSnapshot) -> void:
	var prog: Dictionary = snapshot.progression_data
	var wh_used: int = int(prog.get("warehouse_used", 0))
	var wh_cap: int = int(prog.get("warehouse_capacity", 100))
	var lines: Array[String] = []
	lines.append("Warehouse Capacity: %d / %d" % [wh_used, wh_cap])
	lines.append("[Invariant: Total Owned = Usable + Damaged + Hero + Soldier]")
	lines.append("ITEM         | USBL | DMGD | HERO | REGD | TOTAL")
	lines.append("-------------------------------------------------")

	var item_types := ["SWORD", "SHIELD", "SPEAR", "BOW", "HEAVY_ARMOR"]
	for t in item_types:
		var usable_stock: int = _get_warehouse_usable_stock(t)
		var damaged_stock: int = _get_warehouse_damaged_stock(t)
		var res_stock: int = _get_reserved_equipment_stock(t)
		var tot_stock: int = _get_total_owned_stock(t)
		var hero_stock: int = maxi(0, tot_stock - (usable_stock + damaged_stock) - res_stock)
		lines.append("%-12s |  %2d  |  %2d  |  %2d  |  %2d  |  %2d" % [
			t, usable_stock, damaged_stock, hero_stock, res_stock, tot_stock
		])

	lines.append("-------------------------------------------------")
	lines.append("Kondisi Fisik di Gudang:")
	var wh_list: Array = snapshot.warehouse_data
	if wh_list.is_empty():
		lines.append("  (Gudang kosong)")
	else:
		for eq in wh_list:
			var r: String = str(eq.get("role_type", ""))
			var dur: int = int(eq.get("durability", 100))
			var qty: int = int(eq.get("quantity", 0))
			var broken: bool = bool(eq.get("is_broken", false))
			var status_tag: String = ""
			if broken:
				status_tag = " [BROKEN]"
			elif dur < 100:
				status_tag = " [DAMAGED]"
			lines.append("  - %s: %d unit (Dur: %d%%%s)" % [
				r, qty, dur, status_tag
			])

	_lbl_warehouse.text = "\n".join(lines)


func _render_blacksmith_workshop(snapshot: GameStateSnapshot) -> void:
	if _blacksmith_container == null:
		return
	for child in _blacksmith_container.get_children():
		_blacksmith_container.remove_child(child)
		child.queue_free()

	var prog: Dictionary = snapshot.progression_data
	var smith_workers: int = int(snapshot.economy_data.get("blacksmith_workers", 0))
	var smith_lvl: int = int(prog.get("blacksmith_level", 1))
	var worker_disc: float = float(prog.get("blacksmith_worker_discount", 0.0))
	var level_bonus: float = float(prog.get("blacksmith_level_bonus_discount", 0.0))
	var eff_disc: float = float(prog.get("blacksmith_total_discount", 0.0))
	var max_disc: float = float(prog.get("blacksmith_max_discount", 0.60))

	_lbl_blacksmith_summary = Label.new()
	_lbl_blacksmith_summary.name = "LblBlacksmithSummary"
	_lbl_blacksmith_summary.text = "BLACKSMITH Lv %d (Workers: %d)\nWorker Discount: %.0f%%\nBuilding Bonus: +%.0f%%\nEffective Discount: %.0f%%\nMaximum: %.0f%%" % [
		smith_lvl, smith_workers, worker_disc * 100.0, level_bonus * 100.0, eff_disc * 100.0, max_disc * 100.0
	]
	_blacksmith_container.add_child(_lbl_blacksmith_summary)

	var has_damaged: bool = false
	var is_battle: bool = (snapshot.game_phase == "BATTLE")
	var is_game_over: bool = (snapshot.game_phase == "GAME_OVER")
	var treasury: int = int(snapshot.resources_data.get("GOLD", snapshot.economy_data.get("treasury_gold", 0)))

	var item_types := ["SWORD", "SHIELD", "SPEAR", "BOW", "HEAVY_ARMOR"]
	for t in item_types:
		var dmg_qty: int = _get_warehouse_damaged_stock(t)
		if dmg_qty > 0:
			has_damaged = true
			var cost: int = 0
			if controller != null:
				cost = controller.get_equipment_repair_cost(t, 1)
			elif coordinator != null:
				cost = coordinator.get_equipment_repair_cost(t, 1)

			var row := HBoxContainer.new()
			_blacksmith_container.add_child(row)

			var row_lbl := Label.new()
			row_lbl.text = "• %s: %d rusak | Biaya: %d Gold/unit" % [t, dmg_qty, cost]
			row_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(row_lbl)

			var btn_rep := Button.new()
			btn_rep.name = "BtnRepairEq_" + t
			btn_rep.custom_minimum_size = Vector2(120, 44)
			btn_rep.text = "Repair 1x (%d Gold)" % cost
			var can_afford: bool = (treasury >= cost)
			btn_rep.disabled = (not can_afford) or is_battle or is_game_over or (controller == null)
			if is_game_over:
				btn_rep.text += " [GAME OVER]"
			elif is_battle:
				btn_rep.text += " [BATTLE LOCK]"
			elif not can_afford:
				btn_rep.text += " [Not enough Gold]"
			btn_rep.pressed.connect(func(eq_t=t): _action_repair_equipment(eq_t, 1))
			row.add_child(btn_rep)

	if not has_damaged:
		var empty_lbl := Label.new()
		empty_lbl.text = "(Tidak ada perlengkapan rusak di gudang. Semua perlengkapan 100% usable.)"
		_blacksmith_container.add_child(empty_lbl)


func _render_merchant_panel(snapshot: GameStateSnapshot) -> void:
	if _merchant_container == null:
		return
	for child in _merchant_container.get_children():
		_merchant_container.remove_child(child)
		child.queue_free()

	var m_data: Dictionary = snapshot.merchant_data
	var slots: Array = m_data.get("slots", [])
	var phase: String = snapshot.game_phase
	var is_battle: bool = (phase == "BATTLE")
	var is_game_over: bool = (phase == "GAME_OVER")
	var is_valid_phase: bool = (phase in ["PREPARATION", "WAVE_PREVIEW"])
	var is_locked: bool = is_battle or is_game_over or (not is_valid_phase)
	var treasury: int = int(snapshot.resources_data.get("GOLD", snapshot.economy_data.get("treasury_gold", 0)))

	var header_row := HBoxContainer.new()
	_merchant_container.add_child(header_row)

	var lock_state_tag: String = "OPEN"
	if is_game_over:
		lock_state_tag = "GAME OVER"
	elif is_battle:
		lock_state_tag = "BATTLE LOCK"
	elif not is_valid_phase:
		lock_state_tag = "INVALID STATE"

	var lbl_meta := Label.new()
	lbl_meta.name = "LblMerchantHeader"
	lbl_meta.text = "Wave %d | Refresh #%d | Slots: %d | Status: %s" % [
		int(m_data.get("current_wave", snapshot.current_wave)),
		int(m_data.get("refresh_count", 0)),
		slots.size(),
		lock_state_tag
	]
	lbl_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(lbl_meta)

	var btn_refresh := Button.new()
	btn_refresh.name = "BtnMerchantRefreshDebug"
	btn_refresh.text = "[DEBUG] Refresh Stock"
	btn_refresh.custom_minimum_size = Vector2(150, 44)
	btn_refresh.disabled = is_locked or (controller == null)
	btn_refresh.tooltip_text = "Merchant terkunci (%s)." % lock_state_tag if is_locked else "Segarkan stok Supply Depot secara deterministik (debug)."
	btn_refresh.pressed.connect(func(): _action_refresh_merchant())
	header_row.add_child(btn_refresh)

	if slots.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "(Supply Depot belum memiliki stok.)"
		_merchant_container.add_child(empty_lbl)
	else:
		var buy_hdr := Label.new()
		buy_hdr.name = "LblMarketBuyHeader"
		buy_hdr.text = "-- BUY MATERIALS (BELI MATERIAL DENGAN GOLD) --"
		_merchant_container.add_child(buy_hdr)

		for item in slots:
			if not (item is Dictionary):
				continue
			var slot: Dictionary = item as Dictionary
			var sid: String = str(slot.get("slot_id", ""))
			var r_type: String = str(slot.get("resource_type", ""))
			var r_label: String = _format_resource_label(r_type)
			var stock_qty: int = int(slot.get("stock_quantity", 0))
			var max_stock: int = int(slot.get("max_stock", stock_qty))
			var price_val: int = int(slot.get("unit_price", 0))
			var avail: bool = bool(slot.get("availability", false)) and stock_qty > 0

			var slot_state: String = "AVAILABLE"
			var slot_reason: String = ""
			if is_game_over:
				slot_state = "GAME OVER"
				slot_reason = "Merchant terkunci karena Game Over."
			elif is_battle:
				slot_state = "BATTLE LOCK"
				slot_reason = "Merchant terkunci selama Battle."
			elif not is_valid_phase:
				slot_state = "INVALID STATE"
				slot_reason = "Merchant tidak tersedia pada fase %s." % phase
			elif not avail or stock_qty <= 0:
				slot_state = "OUT OF STOCK"
				slot_reason = "Stok tidak cukup."
			elif treasury < price_val:
				slot_state = "INSUFFICIENT GOLD"
				slot_reason = "Gold tidak cukup."

			var row := HBoxContainer.new()
			_merchant_container.add_child(row)

			var lbl_slot := Label.new()
			lbl_slot.name = "LblMerchantSlot_" + sid
			lbl_slot.text = "• %s | Stock: %d / %d | Price: %d Gold [%s]" % [r_label, stock_qty, max_stock, price_val, slot_state]
			lbl_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(lbl_slot)

			var can_buy_1: bool = (controller.can_purchase_merchant_item(sid, 1) if controller != null else (not is_locked and avail and treasury >= price_val))
			var btn_buy1 := Button.new()
			btn_buy1.name = "BtnMerchantBuy1_" + sid
			btn_buy1.text = "BUY 1 (%d G)" % price_val
			btn_buy1.custom_minimum_size = Vector2(96, 44)
			btn_buy1.disabled = not can_buy_1
			btn_buy1.tooltip_text = slot_reason if not can_buy_1 else ("Beli 1x %s seharga %d Gold" % [r_label, price_val])
			btn_buy1.pressed.connect(func(s_id=sid): _action_purchase_merchant(s_id, 1))
			row.add_child(btn_buy1)

			var bulk_qty: int = 3
			var bulk_cost: int = price_val * bulk_qty
			var can_buy_3: bool = (controller.can_purchase_merchant_item(sid, bulk_qty) if controller != null else (not is_locked and stock_qty >= bulk_qty and treasury >= bulk_cost))
			var btn_buy3 := Button.new()
			btn_buy3.name = "BtnMerchantBuy3_" + sid
			btn_buy3.text = "BUY 3 (%d G)" % bulk_cost
			btn_buy3.custom_minimum_size = Vector2(96, 44)
			btn_buy3.disabled = not can_buy_3
			if not can_buy_3:
				if is_locked:
					btn_buy3.tooltip_text = slot_reason
				elif stock_qty < bulk_qty:
					btn_buy3.tooltip_text = "Stok tidak cukup."
				else:
					btn_buy3.tooltip_text = "Gold tidak cukup."
			else:
				btn_buy3.tooltip_text = "Beli 3x %s seharga %d Gold" % [r_label, bulk_cost]
			btn_buy3.pressed.connect(func(s_id=sid): _action_purchase_merchant(s_id, 3))
			row.add_child(btn_buy3)

	# --- SELL MATERIALS SECTION (Atomic ResourceLedger Material -> Gold) ---
	_merchant_container.add_child(HSeparator.new())
	var sell_hdr := Label.new()
	sell_hdr.name = "LblMarketSellHeader"
	sell_hdr.text = "-- SELL MATERIALS (JUAL MATERIAL KE GOLD) --"
	_merchant_container.add_child(sell_hdr)

	var sell_types: Array[String] = ["BASIC_MATERIAL", "RARE_MATERIAL", "MONSTER_MATERIAL", "MONSTER_CORE"]
	for res_type in sell_types:
		var r_label: String = _format_resource_label(res_type)
		var owned_qty: int = int(snapshot.resources_data.get(res_type, 0))
		var unit_sell_price: int = controller.get_material_sell_price(res_type) if controller != null else 0

		var sell_state: String = "AVAILABLE"
		var sell_reason: String = ""
		if is_game_over:
			sell_state = "GAME OVER"
			sell_reason = "Market terkunci karena Game Over."
		elif is_battle:
			sell_state = "BATTLE LOCK"
			sell_reason = "Market terkunci selama Battle."
		elif not is_valid_phase:
			sell_state = "INVALID STATE"
			sell_reason = "Market tidak tersedia pada fase %s." % phase
		elif owned_qty <= 0:
			sell_state = "NO STOCK"
			sell_reason = "Material tidak dimiliki."

		var s_row := HBoxContainer.new()
		s_row.name = "MarketSellRow_" + res_type
		_merchant_container.add_child(s_row)

		var lbl_sell := Label.new()
		lbl_sell.name = "LblMarketSell_" + res_type
		lbl_sell.text = "• %s | Owned: %d | Sell: %d Gold [%s]" % [r_label, owned_qty, unit_sell_price, sell_state]
		lbl_sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_row.add_child(lbl_sell)

		var can_sell_1: bool = (controller.can_sell_material(res_type, 1) if controller != null else (not is_locked and owned_qty >= 1))
		var btn_sell1 := Button.new()
		btn_sell1.name = "BtnMarketSell1_" + res_type
		btn_sell1.text = "SELL 1 (+%d G)" % unit_sell_price
		btn_sell1.custom_minimum_size = Vector2(115, 44)
		btn_sell1.disabled = not can_sell_1
		btn_sell1.tooltip_text = sell_reason if not can_sell_1 else ("Jual 1x %s untuk +%d Gold" % [r_label, unit_sell_price])
		btn_sell1.pressed.connect(func(rt=res_type): _action_sell_material(rt, 1))
		s_row.add_child(btn_sell1)

		var total_all_gold: int = owned_qty * unit_sell_price
		var can_sell_all: bool = (controller.can_sell_material(res_type, owned_qty) if (controller != null and owned_qty > 0) else false)
		var btn_sell_all := Button.new()
		btn_sell_all.name = "BtnMarketSellAll_" + res_type
		btn_sell_all.text = "SELL ALL (+%d G)" % total_all_gold
		btn_sell_all.custom_minimum_size = Vector2(135, 44)
		btn_sell_all.disabled = not can_sell_all
		btn_sell_all.tooltip_text = sell_reason if not can_sell_all else ("Jual semua (%dx) %s untuk +%d Gold" % [owned_qty, r_label, total_all_gold])
		btn_sell_all.pressed.connect(func(rt=res_type): _action_sell_all_material(rt))
		s_row.add_child(btn_sell_all)


func _format_resource_label(resource_type: String) -> String:
	match resource_type:
		"BASIC_MATERIAL": return "Basic Material"
		"RARE_MATERIAL": return "Rare Material"
		"MONSTER_MATERIAL": return "Monster Material"
		"MONSTER_CORE": return "Monster Core"
		_: return resource_type


func _action_purchase_merchant(slot_id: String, qty: int) -> void:
	if controller == null:
		return
	var res: Dictionary = controller.purchase_merchant_item(slot_id, qty)
	if bool(res.get("success", false)):
		var r_type: String = str(res.get("resource_type", ""))
		var r_label: String = _format_resource_label(r_type)
		_set_feedback("[PURCHASE SUCCESS] +%d %s | -%d Gold (Sisa stok: %d)." % [
			int(res.get("quantity", qty)),
			r_label,
			int(res.get("total_cost", 0)),
			int(res.get("stock_after", 0))
		])
	else:
		var reason_code: String = str(res.get("reason", "UNKNOWN"))
		_set_feedback("[PURCHASE FAILED] %s" % _format_merchant_reason(reason_code))


func _action_sell_material(resource_type: String, qty: int) -> void:
	if controller == null:
		return
	var res: Dictionary = controller.sell_material(resource_type, qty)
	if bool(res.get("success", false)):
		var r_label: String = _format_resource_label(resource_type)
		_set_feedback("[SELL SUCCESS] -%d %s | +%d Gold (Sisa: %d)." % [
			int(res.get("quantity", qty)),
			r_label,
			int(res.get("total_gold", 0)),
			int(res.get("material_after", 0))
		])
	else:
		var reason_code: String = str(res.get("reason", "UNKNOWN"))
		_set_feedback("[SELL FAILED] %s" % _format_merchant_reason(reason_code))


func _action_sell_all_material(resource_type: String) -> void:
	if controller == null:
		return
	var res: Dictionary = controller.sell_all_material(resource_type)
	if bool(res.get("success", false)):
		var r_label: String = _format_resource_label(resource_type)
		_set_feedback("[SELL SUCCESS] -%d %s | +%d Gold (Sisa: %d)." % [
			int(res.get("quantity", 0)),
			r_label,
			int(res.get("total_gold", 0)),
			int(res.get("material_after", 0))
		])
	else:
		var reason_code: String = str(res.get("reason", "UNKNOWN"))
		_set_feedback("[SELL FAILED] %s" % _format_merchant_reason(reason_code))


func _action_refresh_merchant() -> void:
	if controller == null:
		return
	var ok: bool = controller.refresh_merchant_stock()
	if ok:
		_set_feedback("[MERCHANT] Stok Supply Depot diperbarui secara deterministik.")
	else:
		_set_feedback("[MERCHANT] Penyegaran stok ditolak (terkunci pada state saat ini).")


func _format_merchant_reason(reason_code: String) -> String:
	match reason_code:
		"INSUFFICIENT_GOLD": return "Gold tidak cukup."
		"INSUFFICIENT_STOCK": return "Stok tidak cukup."
		"INSUFFICIENT_MATERIAL": return "Material tidak mencukupi untuk dijual."
		"INVALID_RESOURCE_TYPE": return "Jenis material tidak dapat dijual."
		"INVALID_QUANTITY": return "Jumlah transaksi tidak valid."
		"BATTLE_LOCKED": return "Merchant terkunci selama Battle."
		"GAME_OVER_LOCKED": return "Merchant terkunci karena Game Over."
		"INVALID_STATE": return "Merchant tidak tersedia pada fase ini."
		_: return reason_code


func _format_progression_reason(reason_code: String, costs: Dictionary, req_fortress: int) -> String:
	match reason_code:
		"FORTRESS_LEVEL_REQUIRED":
			return "Need Fortress Level %d" % maxi(2, req_fortress)
		"INSUFFICIENT_GOLD":
			return "Insufficient Gold (Need %d Gold)" % int(costs.get("GOLD", 0))
		"INSUFFICIENT_BASIC_MATERIAL":
			return "Insufficient Basic Material (Need %d Basic Material)" % int(costs.get("BASIC_MATERIAL", 0))
		"INSUFFICIENT_RARE_MATERIAL":
			return "Insufficient Rare Material (Need %d Rare Material)" % int(costs.get("RARE_MATERIAL", 0))
		"INSUFFICIENT_MATERIAL":
			var parts: Array[String] = []
			if int(costs.get("RARE_MATERIAL", 0)) > 0:
				parts.append("%d Rare Material" % int(costs.get("RARE_MATERIAL", 0)))
			if int(costs.get("MONSTER_CORE", 0)) > 0:
				parts.append("%d Monster Core" % int(costs.get("MONSTER_CORE", 0)))
			return "Need %s" % (" + ".join(parts) if not parts.is_empty() else "Required Material")
		"LEVEL_CAP_NOT_REACHED":
			return "Hero level cap not reached"
		"MAX_POTENTIAL_STAR":
			return "Already at max potential star"
		"MAX_LEVEL_REACHED":
			return "Already at max level"
		"BATTLE_LOCKED":
			return "Locked during Battle"
		"GAME_OVER_LOCKED":
			return "Locked on Game Over"
		"INVALID_STATE":
			return "Unavailable in current phase"
		_:
			return reason_code


func get_merchant_container() -> VBoxContainer:
	return _merchant_container


func get_buildings_container() -> VBoxContainer:
	return null


func get_hero_detail_container() -> VBoxContainer:
	return _hero_detail_container


func get_blacksmith_container() -> VBoxContainer:
	return _blacksmith_container


func get_treasury_summary_text() -> String:
	return _lbl_treasury_card.text if _lbl_treasury_card != null else ""


func get_deficit_banner_text() -> String:
	return _lbl_deficit_banner.text if (_lbl_deficit_banner != null and _lbl_deficit_banner.visible) else ""


func get_economy_summary_text() -> String:
	return _lbl_economy_summary.text if _lbl_economy_summary != null else ""


func get_upkeep_telemetry_text() -> String:
	return _lbl_upkeep_telemetry.text if _lbl_upkeep_telemetry != null else ""


func get_blacksmith_summary_text() -> String:
	return _lbl_blacksmith_summary.text if _lbl_blacksmith_summary != null else ""


func get_warehouse_summary_text() -> String:
	return _lbl_warehouse.text if _lbl_warehouse != null else ""


func get_feedback_text() -> String:
	return _lbl_feedback_banner.text if _lbl_feedback_banner != null else ""


# ==============================================================================
# BATTLE PAGE STAGE RENDERING & PASUKAN DEPLOYMENT BUILDER
# ==============================================================================

func _render_stage_actions(snapshot: GameStateSnapshot) -> void:
	if snapshot.game_phase == "BATTLE":
		_render_tactical_battle_ui(snapshot)
		return

	_battlefield_panel = null
	_enemy_approach_panel = null
	_enemy_approach_flows.clear()
	_enemy_approach_tags.clear()
	_prebattle_deployment_container = null
	_zone_panels.clear()
	_zone_labels.clear()
	_zone_status_labels.clear()
	_zone_detail_labels.clear()
	_northern_zone_panels.clear()
	_northern_zone_headers.clear()
	_northern_zone_unit_flows.clear()
	_northern_zone_unit_tags.clear()
	_result_overlay = null
	_game_over_overlay = null

	if _debug_raw_zones_container != null:
		for child in _debug_raw_zones_container.get_children():
			_debug_raw_zones_container.remove_child(child)
			child.queue_free()

	for child in _panel_stage_actions.get_children():
		_panel_stage_actions.remove_child(child)
		child.queue_free()

	match snapshot.game_phase:
		"BOOT":
			var lbl := Label.new()
			lbl.text = "Session in BOOT state. Click to start preparation."
			_panel_stage_actions.add_child(lbl)
			var btn_start := Button.new()
			btn_start.text = "START SESSION"
			btn_start.custom_minimum_size = Vector2(160, 44)
			btn_start.pressed.connect(func(): if controller: controller.restart_session())
			_panel_stage_actions.add_child(btn_start)

		"PREPARATION":
			var stage_card := PanelContainer.new()
			var stage_vbox := VBoxContainer.new()
			stage_card.add_child(stage_vbox)
			_panel_stage_actions.add_child(stage_card)

			var lbl := Label.new()
			lbl.text = "⚔ MEDAN PERTEMPURAN UTARA — SIAGA GELOMBANG %d" % snapshot.current_wave
			stage_vbox.add_child(lbl)

			var info := Label.new()
			var dep_cnt: int = controller.get_total_deployed_soldiers() if controller != null else 0
			info.text = "Tempatkan Party & Regu Serdadu ke Zone 1–6 sebelum memulai pertempuran. Musuh datang dari utara (Approach Area) menuju Wall.\nPasukan Ditempatkan: %d | Fase: PREPARATION" % dep_cnt
			stage_vbox.add_child(info)

			var act_row := HBoxContainer.new()
			stage_vbox.add_child(act_row)

			var btn_inspect := Button.new()
			btn_inspect.name = "BtnBattleInspectWave"
			btn_inspect.text = "🔍 INSPECT NEXT WAVE (WAVE PREVIEW)"
			btn_inspect.custom_minimum_size = Vector2(240, 48)
			btn_inspect.pressed.connect(func(): _action_inspect_wave())
			act_row.add_child(btn_inspect)

			var btn_to_pasukan := Button.new()
			btn_to_pasukan.text = "⚔ Buka Halaman Pasukan"
			btn_to_pasukan.custom_minimum_size = Vector2(180, 48)
			btn_to_pasukan.pressed.connect(func(): navigate_to_page(PAGE_PASUKAN))
			act_row.add_child(btn_to_pasukan)

			_render_prebattle_deployment_panel(snapshot, _panel_stage_actions)

		"WAVE_PREVIEW":
			var prev_card := PanelContainer.new()
			var prev_vbox := VBoxContainer.new()
			prev_card.add_child(prev_vbox)
			_panel_stage_actions.add_child(prev_card)

			var lbl := Label.new()
			lbl.text = "=== WAVE %d PREVIEW — PENDEKATAN DARI UTARA (NORTH → SOUTH) ===" % snapshot.current_wave
			prev_vbox.add_child(lbl)

			var w_data: Dictionary = snapshot.current_wave_data
			var threat: int = int(w_data.get("threat_budget", 0))
			var info_lbl := Label.new()
			if str(w_data.get("phase", "")) == "8D":
				var fam_s: String = str(w_data.get("family_id", "-")).capitalize()
				var b_cnt: int = int(w_data.get("basic_count", 0))
				var e_cnt: int = int(w_data.get("elite_count", 0))
				var b_name: String = str(w_data.get("basic_name", "Basic"))
				var e_name: String = str(w_data.get("elite_name", "Elite"))
				var boss_name: String = str(w_data.get("boss_name", "Dullahan"))
				var boss_st: String = str(w_data.get("boss_status", "NONE"))
				var comp_parts: Array[String] = []
				if b_cnt > 0:
					comp_parts.append("%s x%d" % [b_name, b_cnt])
				if e_cnt > 0:
					comp_parts.append("%s x%d" % [e_name, e_cnt])
				if bool(w_data.get("is_boss_wave", false)):
					comp_parts.append("Boss: %s (%s)" % [boss_name, boss_st])
				var comp_line: String = " | ".join(comp_parts) if not comp_parts.is_empty() else "Basic %d | Elite %d" % [b_cnt, e_cnt]
				var lanes_d: Dictionary = w_data.get("lane_distribution", {})
				var lane_line: String = "LEFT %d | CENTER %d | RIGHT %d" % [
					int(lanes_d.get("LEFT", 0)),
					int(lanes_d.get("CENTER", 0)),
					int(lanes_d.get("RIGHT", 0))
				]
				info_lbl.text = "Threat Budget: %d | Family: %s\nKomposisi Musuh: %s\nJalur Pendekatan (%s — dari North Approach Area menuju Wall)" % [
					threat, fam_s, comp_line, lane_line
				]
			else:
				var enemies: Dictionary = w_data.get("enemies", {})
				info_lbl.text = "Threat Budget: %d\nKomposisi Musuh: Goblin %d | Orc %d | Troll %d | Flying %d | Siege %d | Boss %d\nJalur Pendekatan: LEFT / CENTER / RIGHT (dari North Approach Area menuju Wall)" % [
					threat,
					int(enemies.get("MINION", 0)),
					int(enemies.get("RAIDER", 0)),
					int(enemies.get("BRUTE", 0)),
					int(enemies.get("FLYER", 0)),
					int(enemies.get("SIEGE", 0)),
					int(enemies.get("BOSS", 0))
				]
			prev_vbox.add_child(info_lbl)

			var avail_cnt: int = int(snapshot.available_soldiers_count)
			if snapshot.active_deployments_data.is_empty() and avail_cnt > 0:
				var warn_lbl := Label.new()
				warn_lbl.text = "[PERHATIAN: Ada %d serdadu tersedia yang belum ditempatkan di halaman ⚔ PASUKAN!]" % avail_cnt
				prev_vbox.add_child(warn_lbl)

			var btn_hbox := HBoxContainer.new()
			prev_vbox.add_child(btn_hbox)

			var btn_start_battle := Button.new()
			btn_start_battle.name = "BtnWavePreviewStartBattle"
			btn_start_battle.text = "⚔ START BATTLE ⚔"
			btn_start_battle.custom_minimum_size = Vector2(190, 48)
			btn_start_battle.pressed.connect(func(): _action_start_battle())
			btn_hbox.add_child(btn_start_battle)

			var btn_cancel := Button.new()
			btn_cancel.text = "← Kembali ke Preparation"
			btn_cancel.custom_minimum_size = Vector2(180, 48)
			btn_cancel.pressed.connect(func(): if controller: controller.cancel_wave_preview())
			btn_hbox.add_child(btn_cancel)

			_render_prebattle_deployment_panel(snapshot, _panel_stage_actions)

		"BATTLE":
			_render_tactical_battle_ui(snapshot)

		"RESULT":
			_render_battle_result_ui(snapshot)

		"GAME_OVER":
			_render_game_over_ui(snapshot)


func _render_prebattle_deployment_panel(snapshot: GameStateSnapshot, parent_box: VBoxContainer) -> void:
	var dep_panel := PanelContainer.new()
	dep_panel.name = "PreBattleDeploymentPanel"
	parent_box.add_child(dep_panel)

	_prebattle_deployment_container = VBoxContainer.new()
	_prebattle_deployment_container.name = "PreBattleDeploymentVBox"
	dep_panel.add_child(_prebattle_deployment_container)

	var hdr := Label.new()
	hdr.text = "🛡 PARTY / FORCE DEPLOYMENT (6 PLAYER DEFENSIVE ZONES)"
	_prebattle_deployment_container.add_child(hdr)

	var sub := Label.new()
	sub.text = "Pilih posisi awal Party 1 & Regu Serdadu di Zone 1–6 sebelum Start Battle (Zone 1–3: FRONT L/C/R | Zone 4–6: REAR L/C/R)."
	_prebattle_deployment_container.add_child(sub)

	var can_assign: bool = (snapshot.game_phase == "PREPARATION" or snapshot.game_phase == "WAVE_PREVIEW")

	# 1. Party 1 Deployment Card
	var p1_card := PanelContainer.new()
	p1_card.name = "DeployCard_Party1"
	var p1_vbox := VBoxContainer.new()
	p1_card.add_child(p1_vbox)
	_prebattle_deployment_container.add_child(p1_card)

	var p1_data: Dictionary = snapshot.battle_party_data
	var p1_tz: int = int(p1_data.get("tactical_zone", PartyModel.canonical_to_tactical_zone(str(p1_data.get("current_zone", "GATE")))))
	var p1_members: Array = p1_data.get("member_hero_ids", [])
	var p1_hero_lines: Array[String] = []
	for hid in p1_members:
		for hd in snapshot.heroes_data:
			if str(hd.get("hero_id", "")) == str(hid):
				p1_hero_lines.append("%s (%s)" % [str(hd.get("hero_name", hid)), str(hd.get("role", "HERO"))])
				break
	var p1_roster_str: String = ", ".join(p1_hero_lines) if not p1_hero_lines.is_empty() else "(Party 1 kosong — tugaskan hero di halaman 🦸 HERO)"

	var lbl_p1 := Label.new()
	lbl_p1.name = "LblDeployParty1"
	lbl_p1.text = "Party 1 [Zone %d] — Heroes: %s" % [p1_tz, p1_roster_str]
	p1_vbox.add_child(lbl_p1)

	var p1_grid := GridContainer.new()
	p1_grid.columns = 3
	p1_vbox.add_child(p1_grid)
	for zi in range(1, 7):
		var btn_z := Button.new()
		btn_z.name = "BtnDeployParty1_Z%d" % zi
		btn_z.text = "[★ Zone %d]" % zi if p1_tz == zi else "Zone %d" % zi
		btn_z.custom_minimum_size = Vector2(96, 44)
		btn_z.disabled = not can_assign
		btn_z.pressed.connect(func(target_zi=zi): _action_deploy_party_to_zone("party_1", target_zi))
		p1_grid.add_child(btn_z)

	# 2. Soldier Groups Deployment Cards
	if snapshot.active_deployments_data.is_empty():
		var no_sol := Label.new()
		no_sol.name = "LblDeployNoSoldiers"
		no_sol.text = "Soldier Groups: (Belum ada regu serdadu aktif — susun regu di halaman ⚔ PASUKAN)"
		_prebattle_deployment_container.add_child(no_sol)
	else:
		var g_idx: int = 1
		for dep in snapshot.active_deployments_data:
			var comp_id: String = str(dep.get("composition_id", ""))
			var cnt: int = int(dep.get("count", 0))
			var role_s: String = str(dep.get("resolved_role", "SOLDIER"))
			var prim_s: String = str(dep.get("primary_weapon", "SWORD"))
			var sec_s: String = str(dep.get("secondary_weapon", "NONE"))
			var arm_s: String = str(dep.get("armor", "NONE"))
			var dep_tz: int = int(dep.get("tactical_zone", DeploymentComposition.canonical_to_tactical_zone(str(dep.get("current_zone", "GATE")))))

			var g_card := PanelContainer.new()
			g_card.name = "DeployCard_Group_%d" % g_idx
			var g_vbox := VBoxContainer.new()
			g_card.add_child(g_vbox)
			_prebattle_deployment_container.add_child(g_card)

			var g_lbl := Label.new()
			g_lbl.name = "LblDeployGroup_%d" % g_idx
			g_lbl.text = "Soldier Group %d [Zone %d] — %d %s (%s / %s / %s)" % [
				g_idx, dep_tz, cnt, role_s, prim_s, sec_s, arm_s
			]
			g_vbox.add_child(g_lbl)

			var g_grid := GridContainer.new()
			g_grid.columns = 3
			g_vbox.add_child(g_grid)
			for zi in range(1, 7):
				var btn_gz := Button.new()
				btn_gz.name = "BtnDeployGroup_%d_Z%d" % [g_idx, zi]
				btn_gz.text = "[★ Zone %d]" % zi if dep_tz == zi else "Zone %d" % zi
				btn_gz.custom_minimum_size = Vector2(96, 44)
				btn_gz.disabled = not can_assign
				btn_gz.pressed.connect(func(cid=comp_id, target_zi=zi): _action_deploy_group_to_zone(cid, target_zi))
				g_grid.add_child(btn_gz)
			g_idx += 1

	# 3. Compact 6-Zone Preview + Wall Bar (shows player forces before battle)
	var prev_hdr := Label.new()
	prev_hdr.text = "▲ ENEMY APPROACH AREA (NORTH — Musuh spawn di luar Zone 1–6) ▼"
	prev_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prebattle_deployment_container.add_child(prev_hdr)

	var prev_grid := GridContainer.new()
	prev_grid.name = "PreBattleSixZonePreview"
	prev_grid.columns = 3
	prev_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prebattle_deployment_container.add_child(prev_grid)

	var z_names := {
		1: "ZONE 1 · FRONT-L", 2: "ZONE 2 · FRONT-C", 3: "ZONE 3 · FRONT-R",
		4: "ZONE 4 · REAR-L", 5: "ZONE 5 · REAR-C", 6: "ZONE 6 · REAR-R"
	}
	for zi in range(1, 7):
		var zc := PanelContainer.new()
		zc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var zv := VBoxContainer.new()
		zc.add_child(zv)
		var units_here: Array[String] = []
		if p1_tz == zi and not p1_members.is_empty():
			units_here.append("⭐ Party 1 (%d Hero)" % p1_members.size())
		for dep in snapshot.active_deployments_data:
			var dtz: int = int(dep.get("tactical_zone", DeploymentComposition.canonical_to_tactical_zone(str(dep.get("current_zone", "GATE")))))
			if dtz == zi and int(dep.get("count", 0)) > 0:
				units_here.append("⚔ %s x%d" % [str(dep.get("resolved_role", "SOLDIER")), int(dep.get("count", 0))])
		var zl := Label.new()
		zl.text = "%s\n%s" % [str(z_names[zi]), "\n".join(units_here) if not units_here.is_empty() else "(kosong)"]
		zv.add_child(zl)
		prev_grid.add_child(zc)

	var cur_w_hp: int = snapshot.wall_hp
	var max_w_hp: int = snapshot.wall_max_hp
	var wall_prev := Label.new()
	wall_prev.text = "════════ WALL · HP: %d / %d ════════" % [cur_w_hp, max_w_hp]
	wall_prev.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prebattle_deployment_container.add_child(wall_prev)


func _action_deploy_party_to_zone(party_id: String, zone_index: int) -> void:
	if controller == null:
		return
	var ok: bool = controller.set_party_tactical_zone(party_id, zone_index)
	if ok:
		_set_feedback("[DEPLOY] Party 1 ditempatkan di Zone %d." % zone_index)
	else:
		_set_feedback("[DITOLAK] Gagal menempatkan Party 1 di Zone %d." % zone_index)


func _action_deploy_group_to_zone(composition_id: String, zone_index: int) -> void:
	if controller == null:
		return
	var ok: bool = controller.set_deployment_tactical_zone(composition_id, zone_index)
	if ok:
		_set_feedback("[DEPLOY] Regu %s ditempatkan di Zone %d." % [composition_id, zone_index])
	else:
		_set_feedback("[DITOLAK] Gagal menempatkan regu %s di Zone %d." % [composition_id, zone_index])


# ==============================================================================
# SOLDIER DEPLOYMENT CONTROLS & RECONFIGURATION (PAGE: PASUKAN)
# ==============================================================================

func _render_pasukan_deployment_controls(snapshot: GameStateSnapshot) -> void:
	if _pasukan_deployment_container == null:
		return
	for child in _pasukan_deployment_container.get_children():
		_pasukan_deployment_container.remove_child(child)
		child.queue_free()

	var can_edit_deploy: bool = (snapshot.game_phase == "PREPARATION" or snapshot.game_phase == "WAVE_PREVIEW")

	var dep_title := Label.new()
	dep_title.text = "-- PENYUSUNAN REGU SERDADU (Wave %d) %s --" % [
		snapshot.current_wave,
		"" if can_edit_deploy else "[TERKUNCI: %s]" % snapshot.game_phase
	]
	_pasukan_deployment_container.add_child(dep_title)

	var avail_cnt: int = int(snapshot.available_soldiers_count)
	var tot_cnt: int = int(snapshot.total_living_soldiers_count)
	var dep_cnt: int = tot_cnt - avail_cnt

	var dep_info := Label.new()
	dep_info.text = "Available Soldiers: %d | Deployed: %d / %d" % [avail_cnt, dep_cnt, tot_cnt]
	_pasukan_deployment_container.add_child(dep_info)

	# --- Custom Deployment Builder Box ---
	var builder_panel := PanelContainer.new()
	var builder_vbox := VBoxContainer.new()
	builder_panel.add_child(builder_vbox)
	_pasukan_deployment_container.add_child(builder_panel)

	# Row 1: Jumlah prajurit
	var count_row := HBoxContainer.new()
	builder_vbox.add_child(count_row)
	var lbl_c := Label.new()
	lbl_c.text = "Count:"
	count_row.add_child(lbl_c)

	for c in [1, 2, 3, 4, 5]:
		var btn_c := Button.new()
		btn_c.text = "[%d]" % c if _selected_deploy_count == c else "%d" % c
		btn_c.custom_minimum_size = Vector2(48, 44)
		btn_c.disabled = (not can_edit_deploy) or (avail_cnt < c)
		btn_c.pressed.connect(func(val=c):
			_selected_deploy_count = val
			_render_pasukan_deployment_controls(snapshot)
		)
		count_row.add_child(btn_c)

	# Row 2: Senjata Primer (Wajib)
	var prim_row := HBoxContainer.new()
	builder_vbox.add_child(prim_row)
	var lbl_p := Label.new()
	lbl_p.text = "Primary (Req):"
	prim_row.add_child(lbl_p)

	for w in ["SWORD", "SPEAR", "BOW"]:
		var stock: int = _get_warehouse_stock(w)
		var btn_p := Button.new()
		var is_sel: bool = (_selected_primary == w)
		btn_p.text = "[*%s* (%d)]" % [w, stock] if is_sel else "%s (%d)" % [w, stock]
		btn_p.custom_minimum_size = Vector2(105, 44)
		btn_p.disabled = not can_edit_deploy
		btn_p.pressed.connect(func(sel=w):
			_selected_primary = sel
			_render_pasukan_deployment_controls(snapshot)
		)
		prim_row.add_child(btn_p)

	# Row 3: Senjata Sekunder (Opsional)
	var sec_row := HBoxContainer.new()
	builder_vbox.add_child(sec_row)
	var lbl_s := Label.new()
	lbl_s.text = "Secondary (Opt):"
	sec_row.add_child(lbl_s)

	var btn_s_none := Button.new()
	btn_s_none.text = "[*NONE*]" if _selected_secondary == "NONE" else "NONE"
	btn_s_none.custom_minimum_size = Vector2(90, 44)
	btn_s_none.disabled = not can_edit_deploy
	btn_s_none.pressed.connect(func():
		_selected_secondary = "NONE"
		_render_pasukan_deployment_controls(snapshot)
	)
	sec_row.add_child(btn_s_none)

	var shield_stock: int = _get_warehouse_stock("SHIELD")
	var btn_s_shield := Button.new()
	var shield_sel: bool = (_selected_secondary == "SHIELD")
	btn_s_shield.text = "[*SHIELD* (%d)]" % shield_stock if shield_sel else "SHIELD (%d)" % shield_stock
	btn_s_shield.custom_minimum_size = Vector2(115, 44)
	btn_s_shield.disabled = not can_edit_deploy
	btn_s_shield.pressed.connect(func():
		_selected_secondary = "SHIELD"
		_render_pasukan_deployment_controls(snapshot)
	)
	sec_row.add_child(btn_s_shield)

	# Row 4: Zirah (Opsional)
	var arm_row := HBoxContainer.new()
	builder_vbox.add_child(arm_row)
	var lbl_a := Label.new()
	lbl_a.text = "Armor (Opt):"
	arm_row.add_child(lbl_a)

	var btn_a_none := Button.new()
	btn_a_none.text = "[*NONE*]" if _selected_armor == "NONE" else "NONE"
	btn_a_none.custom_minimum_size = Vector2(90, 44)
	btn_a_none.disabled = not can_edit_deploy
	btn_a_none.pressed.connect(func():
		_selected_armor = "NONE"
		_render_pasukan_deployment_controls(snapshot)
	)
	arm_row.add_child(btn_a_none)

	var armor_stock: int = _get_warehouse_stock("HEAVY_ARMOR")
	var btn_a_armor := Button.new()
	var armor_sel: bool = (_selected_armor == "HEAVY_ARMOR")
	btn_a_armor.text = "[*HEAVY_ARMOR* (%d)]" % armor_stock if armor_sel else "HEAVY_ARMOR (%d)" % armor_stock
	btn_a_armor.custom_minimum_size = Vector2(140, 44)
	btn_a_armor.disabled = not can_edit_deploy
	btn_a_armor.pressed.connect(func():
		_selected_armor = "HEAVY_ARMOR"
		_render_pasukan_deployment_controls(snapshot)
	)
	arm_row.add_child(btn_a_armor)

	# Preview Derivasi Peran Dinamis & Validasi Stok
	var derived_role: String = DeploymentComposition.resolve_role(_selected_primary, _selected_secondary, _selected_armor)
	var preview_row := HBoxContainer.new()
	builder_vbox.add_child(preview_row)

	var p_stock: int = _get_warehouse_stock(_selected_primary)
	var s_stock: int = _get_warehouse_stock(_selected_secondary) if _selected_secondary != "NONE" else 999
	var a_stock: int = _get_warehouse_stock(_selected_armor) if _selected_armor != "NONE" else 999

	var is_valid: bool = can_edit_deploy
	var error_msg: String = ""

	if not can_edit_deploy:
		is_valid = false
		error_msg = "Terkunci pada fase %s" % snapshot.game_phase
	elif avail_cnt < _selected_deploy_count:
		is_valid = false
		error_msg = "Serdadu tersedia kurang (%d dibutuhkan, %d ada)" % [_selected_deploy_count, avail_cnt]
	elif p_stock < _selected_deploy_count:
		is_valid = false
		error_msg = "Stok gudang %s tidak cukup (%d dibutuhkan, %d ada)" % [_selected_primary, _selected_deploy_count, p_stock]
	elif _selected_secondary != "NONE" and s_stock < _selected_deploy_count:
		is_valid = false
		error_msg = "Stok gudang %s tidak cukup (%d dibutuhkan, %d ada)" % [_selected_secondary, _selected_deploy_count, s_stock]
	elif _selected_armor != "NONE" and a_stock < _selected_deploy_count:
		is_valid = false
		error_msg = "Stok gudang %s tidak cukup (%d dibutuhkan, %d ada)" % [_selected_armor, _selected_deploy_count, a_stock]

	var lbl_prev := Label.new()
	lbl_prev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if is_valid:
		lbl_prev.text = "Role Preview: %dx %s [SIAP]" % [_selected_deploy_count, derived_role]
	else:
		lbl_prev.text = "Role Preview: %dx %s [DITOLAK: %s]" % [_selected_deploy_count, derived_role, error_msg]
	preview_row.add_child(lbl_prev)

	var btn_deploy_custom := Button.new()
	btn_deploy_custom.name = "BtnDeployGroup"
	btn_deploy_custom.text = "+ Deploy Group (%dx %s)" % [_selected_deploy_count, derived_role]
	btn_deploy_custom.custom_minimum_size = Vector2(190, 44)
	btn_deploy_custom.disabled = (not is_valid) or (controller == null)
	btn_deploy_custom.pressed.connect(func():
		_action_create_deployment(_selected_deploy_count, _selected_primary, _selected_secondary, _selected_armor)
	)
	preview_row.add_child(btn_deploy_custom)

	# --- Quick Preset Buttons ---
	var preset_row := HFlowContainer.new()
	_pasukan_deployment_container.add_child(preset_row)

	var presets: Array = [
		{"label": "+2 Swordsman", "p": "SWORD", "s": "NONE", "a": "NONE", "need": {"SWORD": 2}},
		{"label": "+2 Shield Inf", "p": "SWORD", "s": "SHIELD", "a": "NONE", "need": {"SWORD": 2, "SHIELD": 2}},
		{"label": "+2 Archer", "p": "BOW", "s": "NONE", "a": "NONE", "need": {"BOW": 2}},
		{"label": "+2 Spearman", "p": "SPEAR", "s": "NONE", "a": "NONE", "need": {"SPEAR": 2}},
		{"label": "+2 Heavy Inf", "p": "SWORD", "s": "SHIELD", "a": "HEAVY_ARMOR", "need": {"SWORD": 2, "SHIELD": 2, "HEAVY_ARMOR": 2}}
	]

	for pr in presets:
		var btn_pr := Button.new()
		btn_pr.text = str(pr["label"])
		btn_pr.custom_minimum_size = Vector2(115, 44)
		var pr_ok: bool = can_edit_deploy and (avail_cnt >= 2)
		var need_dict: Dictionary = pr["need"]
		for k in need_dict:
			if _get_warehouse_stock(str(k)) < int(need_dict[k]):
				pr_ok = false
				break
		btn_pr.disabled = not pr_ok or (controller == null)
		btn_pr.pressed.connect(func(p_def=pr):
			_action_create_deployment(2, str(p_def["p"]), str(p_def["s"]), str(p_def["a"]))
		)
		preset_row.add_child(btn_pr)

	# --- Active Deployment Groups List ---
	var active_title := Label.new()
	active_title.text = "-- Regu Tempur Aktif (%d regu) --" % snapshot.active_deployments_data.size()
	_pasukan_deployment_container.add_child(active_title)

	if snapshot.active_deployments_data.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "(Belum ada regu serdadu yang ditempatkan. Seluruh serdadu berada di cadangan benteng.)"
		_pasukan_deployment_container.add_child(empty_lbl)
	else:
		for dep in snapshot.active_deployments_data:
			var comp_id: String = str(dep.get("composition_id", ""))
			var count_val: int = int(dep.get("count", 0))
			var role_val: String = str(dep.get("resolved_role", ""))
			var prim_val: String = str(dep.get("primary_weapon", ""))
			var sec_val: String = str(dep.get("secondary_weapon", "NONE"))
			var arm_val: String = str(dep.get("armor", "NONE"))

			if _editing_composition_id == comp_id and can_edit_deploy:
				_render_inline_reconfigure_box(snapshot, comp_id, count_val, role_val)
			else:
				var row := HBoxContainer.new()
				_pasukan_deployment_container.add_child(row)

				var row_lbl := Label.new()
				row_lbl.text = "• [%dx] %s (%s) | Gear: [P: %s, S: %s, A: %s]" % [
					count_val, role_val, comp_id, prim_val, sec_val, arm_val
				]
				row_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(row_lbl)

				var btn_edit := Button.new()
				btn_edit.text = "Edit"
				btn_edit.custom_minimum_size = Vector2(72, 44)
				btn_edit.disabled = not can_edit_deploy
				btn_edit.pressed.connect(func(cid=comp_id, c=count_val, p=prim_val, s=sec_val, a=arm_val):
					_editing_composition_id = cid
					_edit_count = c
					_edit_primary = p
					_edit_secondary = s
					_edit_armor = a
					_render_pasukan_deployment_controls(snapshot)
				)
				row.add_child(btn_edit)

				var btn_cancel_dep := Button.new()
				btn_cancel_dep.text = "Hapus"
				btn_cancel_dep.custom_minimum_size = Vector2(72, 44)
				btn_cancel_dep.disabled = not can_edit_deploy
				btn_cancel_dep.pressed.connect(func(cid=comp_id):
					_action_remove_deployment(cid)
				)
				row.add_child(btn_cancel_dep)


func _render_deployment_controls(snapshot: GameStateSnapshot) -> void:
	_render_pasukan_deployment_controls(snapshot)


func _render_inline_reconfigure_box(snapshot: GameStateSnapshot, comp_id: String, cur_count: int, cur_role: String) -> void:
	var edit_box := PanelContainer.new()
	var edit_vbox := VBoxContainer.new()
	edit_box.add_child(edit_vbox)
	_pasukan_deployment_container.add_child(edit_box)

	var title_lbl := Label.new()
	title_lbl.text = ">> RECONFIGURING REGIMENT: %s (Current: %dx %s) <<" % [comp_id, cur_count, cur_role]
	edit_vbox.add_child(title_lbl)

	var avail_cnt: int = int(snapshot.available_soldiers_count)
	var max_allowed: int = avail_cnt + cur_count

	var ec_row := HBoxContainer.new()
	edit_vbox.add_child(ec_row)
	var ec_lbl := Label.new()
	ec_lbl.text = "New Count:"
	ec_row.add_child(ec_lbl)

	for c in [1, 2, 3, 4, 5]:
		var btn := Button.new()
		btn.text = "[%d]" % c if _edit_count == c else "%d" % c
		btn.custom_minimum_size = Vector2(44, 44)
		btn.disabled = (max_allowed < c)
		btn.pressed.connect(func(val=c):
			_edit_count = val
			_render_pasukan_deployment_controls(snapshot)
		)
		ec_row.add_child(btn)

	var ep_row := HBoxContainer.new()
	edit_vbox.add_child(ep_row)
	var ep_lbl := Label.new()
	ep_lbl.text = "New Primary:"
	ep_row.add_child(ep_lbl)

	for w in ["SWORD", "SPEAR", "BOW"]:
		var btn := Button.new()
		btn.text = "[*%s*]" % w if _edit_primary == w else w
		btn.custom_minimum_size = Vector2(84, 44)
		btn.pressed.connect(func(sel=w):
			_edit_primary = sel
			_render_pasukan_deployment_controls(snapshot)
		)
		ep_row.add_child(btn)

	var es_row := HBoxContainer.new()
	edit_vbox.add_child(es_row)
	var es_lbl := Label.new()
	es_lbl.text = "New Secondary:"
	es_row.add_child(es_lbl)

	var btn_s_none := Button.new()
	btn_s_none.text = "[*NONE*]" if _edit_secondary == "NONE" else "NONE"
	btn_s_none.custom_minimum_size = Vector2(84, 44)
	btn_s_none.pressed.connect(func():
		_edit_secondary = "NONE"
		_render_pasukan_deployment_controls(snapshot)
	)
	es_row.add_child(btn_s_none)

	var btn_s_shield := Button.new()
	btn_s_shield.text = "[*SHIELD*]" if _edit_secondary == "SHIELD" else "SHIELD"
	btn_s_shield.custom_minimum_size = Vector2(84, 44)
	btn_s_shield.pressed.connect(func():
		_edit_secondary = "SHIELD"
		_render_pasukan_deployment_controls(snapshot)
	)
	es_row.add_child(btn_s_shield)

	var ea_row := HBoxContainer.new()
	edit_vbox.add_child(ea_row)
	var ea_lbl := Label.new()
	ea_lbl.text = "New Armor:"
	ea_row.add_child(ea_lbl)

	var btn_a_none := Button.new()
	btn_a_none.text = "[*NONE*]" if _edit_armor == "NONE" else "NONE"
	btn_a_none.custom_minimum_size = Vector2(84, 44)
	btn_a_none.pressed.connect(func():
		_edit_armor = "NONE"
		_render_pasukan_deployment_controls(snapshot)
	)
	ea_row.add_child(btn_a_none)

	var btn_a_armor := Button.new()
	btn_a_armor.text = "[*HEAVY_ARMOR*]" if _edit_armor == "HEAVY_ARMOR" else "HEAVY_ARMOR"
	btn_a_armor.custom_minimum_size = Vector2(120, 44)
	btn_a_armor.pressed.connect(func():
		_edit_armor = "HEAVY_ARMOR"
		_render_pasukan_deployment_controls(snapshot)
	)
	ea_row.add_child(btn_a_armor)

	var new_role: String = DeploymentComposition.resolve_role(_edit_primary, _edit_secondary, _edit_armor)
	var act_row := HBoxContainer.new()
	edit_vbox.add_child(act_row)

	var lbl_edit_prev := Label.new()
	lbl_edit_prev.text = "Preview: %dx %s" % [_edit_count, new_role]
	lbl_edit_prev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_row.add_child(lbl_edit_prev)

	var btn_apply := Button.new()
	btn_apply.text = "✔ Apply"
	btn_apply.custom_minimum_size = Vector2(96, 44)
	btn_apply.pressed.connect(func(old_cid=comp_id):
		_action_reconfigure_deployment(old_cid, _edit_count, _edit_primary, _edit_secondary, _edit_armor)
	)
	act_row.add_child(btn_apply)

	var btn_cancel_edit := Button.new()
	btn_cancel_edit.text = "✖ Cancel"
	btn_cancel_edit.custom_minimum_size = Vector2(96, 44)
	btn_cancel_edit.pressed.connect(func():
		_editing_composition_id = ""
		_render_pasukan_deployment_controls(snapshot)
	)
	act_row.add_child(btn_cancel_edit)


# ==============================================================================
# ACTION DISPATCHERS & FEEDBACK HELPERS
# ==============================================================================

func _adjust_workers(d_rep: int, d_smith: int, d_constr: int) -> void:
	if _last_snapshot == null or controller == null:
		return
	var w_data: Dictionary = _last_snapshot.worker_data
	var e_data: Dictionary = _last_snapshot.economy_data
	var cur_rep: int = int(w_data.get("repair_workers", e_data.get("repair_workers", 0))) if not w_data.is_empty() else int(e_data.get("repair_workers", 0))
	var cur_smith: int = int(w_data.get("blacksmith_workers", e_data.get("blacksmith_workers", 0))) if not w_data.is_empty() else int(e_data.get("blacksmith_workers", 0))
	var cur_constr: int = int(w_data.get("construction_workers", e_data.get("construction_workers", 0))) if not w_data.is_empty() else int(e_data.get("construction_workers", 0))

	var new_rep: int = maxi(0, cur_rep + d_rep)
	var new_smith: int = maxi(0, cur_smith + d_smith)
	var new_constr: int = maxi(0, cur_constr + d_constr)

	var ok: bool = controller.allocate_workers(new_rep, new_smith, new_constr)
	if ok:
		_set_feedback("[SUKSES] Alokasi pekerja diubah: Repair=%d, Smith=%d, Constr=%d" % [new_rep, new_smith, new_constr])
	else:
		_set_feedback("[DITOLAK] Alokasi pekerja gagal. Total pekerja melebihi warga sipil yang tersedia.")


func _refresh_recruit_controls(snapshot: GameStateSnapshot) -> void:
	if snapshot == null:
		return
	var p_data: Dictionary = snapshot.population_data
	var prog_d: Dictionary = snapshot.progression_data
	var avail_civ: int = int(p_data.get("civilians", 0))
	var sol_cur: int = int(p_data.get("total_soldiers", 0))
	var sol_cap: int = int(prog_d.get("soldier_capacity", 18))
	var max_rec: int = mini(avail_civ, maxi(0, sol_cap - sol_cur))
	if max_rec >= 1 and _selected_recruit_qty > max_rec:
		_selected_recruit_qty = max_rec
	if _selected_recruit_qty < 1:
		_selected_recruit_qty = 1

	var in_prep: bool = (snapshot.game_phase == "PREPARATION")
	if _lbl_recruit_qty != null:
		_lbl_recruit_qty.text = "%d" % _selected_recruit_qty
	if _btn_recruit_qty_minus != null:
		_btn_recruit_qty_minus.disabled = (not in_prep) or (_selected_recruit_qty <= 1)
	if _btn_recruit_qty_plus != null:
		_btn_recruit_qty_plus.disabled = (not in_prep) or (_selected_recruit_qty >= maxi(1, max_rec))
	if _btn_recruit_soldier != null:
		_btn_recruit_soldier.text = "Rekrut Prajurit (+%d)" % _selected_recruit_qty
		_btn_recruit_soldier.disabled = (not in_prep) or (max_rec < _selected_recruit_qty) or (_selected_recruit_qty <= 0)


func _change_recruit_qty(delta: int) -> void:
	var max_limit: int = 99
	if _last_snapshot != null:
		var p_data: Dictionary = _last_snapshot.population_data
		var prog_d: Dictionary = _last_snapshot.progression_data
		var avail_civ: int = int(p_data.get("civilians", 0))
		var sol_cur: int = int(p_data.get("total_soldiers", 0))
		var sol_cap: int = int(prog_d.get("soldier_capacity", 18))
		max_limit = maxi(1, mini(avail_civ, maxi(0, sol_cap - sol_cur)))
	_selected_recruit_qty = clampi(_selected_recruit_qty + delta, 1, max_limit)
	if _last_snapshot != null:
		_refresh_recruit_controls(_last_snapshot)


func _action_recruit_soldiers(qty: int) -> void:
	if controller == null:
		return
	var ok: bool = controller.recruit_soldiers(qty)
	if ok:
		_set_feedback("[SUKSES] Rekrut %d Prajurit berhasil (Sipil -%d, Prajurit +%d). Role ditentukan oleh equipment di halaman PASUKAN." % [qty, qty, qty])
	else:
		_set_feedback("[DITOLAK] Gagal merekrut %d Prajurit. Periksa warga sipil tersedia, kapasitas pasukan, atau fase saat ini." % qty)


func _action_next_day() -> void:
	if controller == null:
		return
	var res: Dictionary = controller.next_day()
	if bool(res.get("success", false)):
		var day_now: int = int(res.get("current_day", controller.get_current_day()))
		var days_left: int = int(res.get("days_until_wave", controller.get_days_until_wave()))
		var wave_num: int = _last_snapshot.current_wave if _last_snapshot != null else 1
		if days_left <= 0:
			_set_feedback("[NEXT DAY] Hari %d — Wave %d ARRIVING! Aksi harian Hero direset." % [day_now, wave_num])
		else:
			_set_feedback("[NEXT DAY] Hari %d dimulai. Wave %d tiba dalam %d hari. Aksi harian Hero direset." % [day_now, wave_num, days_left])
	else:
		_set_feedback("[DITOLAK] Tidak dapat lanjut ke hari berikutnya pada fase saat ini.")


func _recruit(_role: String = "") -> void:
	_action_recruit_soldiers(1)


func _action_create_deployment(count: int, primary: String, secondary: String, armor: String) -> void:
	if controller == null:
		return
	var ok: bool = controller.create_deployment(count, primary, secondary, armor)
	var role: String = DeploymentComposition.resolve_role(primary, secondary, armor)
	if ok:
		_set_feedback("[SUKSES] Regu tempur %dx %s berhasil ditempatkan. Perlengkapan direservasi dari gudang." % [count, role])
	else:
		_set_feedback("[DITOLAK] Gagal menempatkan regu %dx %s. Periksa ketersediaan serdadu dan stok gudang." % [count, role])


func _action_remove_deployment(composition_id: String) -> void:
	if controller == null:
		return
	var ok: bool = controller.remove_deployment(composition_id)
	if ok:
		_set_feedback("[SUKSES] Regu %s dibatalkan. Serdadu kembali ke pool dan gear kembali ke gudang." % composition_id)
	else:
		_set_feedback("[DITOLAK] Gagal membatalkan regu %s." % composition_id)


func _action_reconfigure_deployment(old_cid: String, new_count: int, new_p: String, new_s: String, new_a: String) -> void:
	if controller == null:
		return
	var ok: bool = controller.reconfigure_deployment(old_cid, new_count, new_p, new_s, new_a)
	var role: String = DeploymentComposition.resolve_role(new_p, new_s, new_a)
	if ok:
		_editing_composition_id = ""
		_set_feedback("[SUKSES] Rekonfigurasi regu berhasil menjadi %dx %s." % [new_count, role])
	else:
		_set_feedback("[DITOLAK] Rekonfigurasi regu gagal (stok/serdadu tidak cukup). Konfigurasi awal dipertahankan tanpa perubahan.")


func _action_equip_hero(hero_id: String, slot: String, eq_type: String) -> void:
	if controller == null:
		return
	var ok: bool = controller.equip_hero(hero_id, slot, eq_type)
	if ok:
		_set_feedback("[SUKSES] Hero %s memasang %s di slot %s (stok gudang -1)." % [hero_id, eq_type, slot])
	else:
		_set_feedback("[DITOLAK] Gagal memasang %s ke hero %s. Periksa stok gudang atau validitas slot." % [eq_type, hero_id])


func _action_unequip_hero(hero_id: String, slot: String) -> void:
	if controller == null:
		return
	var ok: bool = controller.unequip_hero(hero_id, slot)
	if ok:
		_set_feedback("[SUKSES] Hero %s melepas perlengkapan di slot %s (dikembalikan ke gudang)." % [hero_id, slot])
	else:
		_set_feedback("[DITOLAK] Gagal melepas perlengkapan slot %s dari hero %s." % [slot, hero_id])


func _action_inspect_wave() -> void:
	if controller == null:
		return
	var ok: bool = controller.inspect_wave()
	if ok:
		_set_feedback("[INFO] Masuk ke Wave Preview. Tinjau intel musuh sebelum menekan Start Battle.")
	else:
		_set_feedback("[DITOLAK] Tidak dapat melakukan inspect wave dari fase saat ini.")


func _action_start_battle() -> void:
	if controller == null:
		return
	var ok: bool = controller.start_battle()
	if ok:
		_set_feedback("[INFO] Pertempuran dimulai! Seluruh alokasi gudang dan konfigurasi regu TERKUNCI.")
	else:
		_set_feedback("[DITOLAK] Pertempuran tidak dapat dimulai.")


func _send_command(cmd_type: String) -> void:
	_execute_selected_command(cmd_type)


func _set_feedback(msg: String) -> void:
	if _lbl_feedback_banner != null:
		_lbl_feedback_banner.text = msg
	_log(msg)


func _log(message: String) -> void:
	if _txt_telemetry_log != null:
		_txt_telemetry_log.append_text(message + "\n")
	if _txt_battle_log_modal != null:
		_txt_battle_log_modal.append_text(message + "\n")


func _action_repair_equipment(eq_type: String, count: int = 1) -> void:
	if controller == null:
		return
	var cost: int = controller.get_equipment_repair_cost(eq_type, count)
	var ok: bool = controller.repair_equipment(eq_type, count)
	if ok:
		_set_feedback("[BLACKSMITH] Berhasil memperbaiki %dx %s (%d Gold). Durabilitas pulih 100%% (usable)." % [count, eq_type, cost])
	else:
		_set_feedback("[DITOLAK] Gagal memperbaiki %s. Pastikan emas kas mencukupi dan tidak sedang dalam pertempuran." % eq_type)


func _get_warehouse_usable_stock(eq_type: String) -> int:
	if controller != null:
		return controller.get_warehouse_usable_stock(eq_type)
	if coordinator != null:
		return coordinator.get_warehouse_usable_stock(eq_type)
	return 0


func _get_warehouse_damaged_stock(eq_type: String) -> int:
	if controller != null:
		return controller.get_warehouse_damaged_stock(eq_type)
	if coordinator != null:
		return coordinator.get_warehouse_damaged_stock(eq_type)
	return 0


func _get_warehouse_stock(eq_type: String) -> int:
	if controller != null:
		return controller.get_warehouse_stock(eq_type)
	if coordinator != null:
		return coordinator.get_warehouse_stock(eq_type)
	return 0


func _get_reserved_equipment_stock(eq_type: String) -> int:
	if controller != null:
		return controller.get_reserved_equipment_stock(eq_type)
	if coordinator != null:
		return coordinator.get_reserved_equipment_stock(eq_type)
	return 0


func _get_total_owned_stock(eq_type: String) -> int:
	if controller != null:
		return controller.get_total_owned_stock(eq_type)
	if coordinator != null:
		return coordinator.get_total_owned_stock(eq_type)
	return 0


# ==============================================================================
# PHASE 5: WALL REPAIR & WORKER MANAGEMENT UI HELPERS
# ==============================================================================

func _action_convert_civilian_to_worker(count: int = 1) -> void:
	if controller == null:
		return
	var ok: bool = controller.convert_civilian_to_worker(count)
	if ok:
		_set_feedback("[POPULASI] Berhasil mengonversi %d warga sipil menjadi pekerja." % count)
	else:
		_set_feedback("[DITOLAK] Gagal mengonversi sipil ke pekerja. Warga sipil tidak mencukupi atau sedang bertempur.")


func _action_upgrade_building(b_id: String) -> void:
	if controller == null:
		return
	var res: Dictionary = controller.upgrade_building_with_result(b_id)
	if bool(res.get("success", false)):
		var lvl_before: int = int(res.get("level_before", 1))
		var lvl_after: int = int(res.get("level_after", lvl_before + 1))
		var costs: Dictionary = res.get("costs", {})
		var c_parts: Array[String] = []
		if int(costs.get("GOLD", 0)) > 0:
			c_parts.append("-%d Gold" % int(costs.get("GOLD", 0)))
		if int(costs.get("BASIC_MATERIAL", 0)) > 0:
			c_parts.append("-%d Basic Material" % int(costs.get("BASIC_MATERIAL", 0)))
		if int(costs.get("RARE_MATERIAL", 0)) > 0:
			c_parts.append("-%d Rare Material" % int(costs.get("RARE_MATERIAL", 0)))
		_set_feedback("[UPGRADE SUCCESS] %s Lv %d -> Lv %d (%s)" % [b_id, lvl_before, lvl_after, ", ".join(c_parts)])
	else:
		var prev: Dictionary = controller.get_building_upgrade_preview(b_id)
		var reason_str: String = _format_progression_reason(str(res.get("reason", "INVALID")), res.get("costs", {}), int(prev.get("required_fortress_level", 1)))
		_set_feedback("[UPGRADE FAILED] %s: %s" % [b_id, reason_str])


func _action_start_construction(b_id: String, gold_cost: int = 50, target_progress: int = 100) -> void:
	if controller == null:
		return
	var ok: bool = controller.start_construction(b_id, gold_cost, target_progress)
	if ok:
		_set_feedback("[KONSTRUKSI] Proyek konstruksi %s berhasil dimulai (%d Gold)." % [b_id, gold_cost])
	else:
		_set_feedback("[DITOLAK] Gagal memulai konstruksi %s. Pastikan pekerja konstruksi tersedia, kas cukup, dan tidak sedang bertempur." % b_id)


func _action_advance_construction(progress_delta: int = 25) -> void:
	if controller == null:
		return
	var ok: bool = controller.advance_construction(progress_delta)
	if ok:
		_set_feedback("[KONSTRUKSI] Progres konstruksi bertambah +%d poin." % progress_delta)
	else:
		_set_feedback("[DITOLAK] Gagal menambah progres konstruksi. Tidak ada proyek aktif atau proyek sudah selesai.")


func _action_cancel_construction() -> void:
	if controller == null:
		return
	var ok: bool = controller.cancel_construction()
	if ok:
		_set_feedback("[KONSTRUKSI] Proyek konstruksi dibatalkan. Biaya telah dikembalikan ke kas.")
	else:
		_set_feedback("[DITOLAK] Gagal membatalkan konstruksi.")


func _action_reassign_worker(from_job: String, to_job: String, count: int = 1) -> void:
	if controller == null:
		return
	var ok: bool = controller.reassign_worker(from_job, to_job, count)
	if ok:
		_set_feedback("[PEKERJA] Berhasil memindahkan %d pekerja dari %s ke %s." % [count, from_job, to_job])
	else:
		_set_feedback("[DITOLAK] Gagal memindahkan pekerja. Jumlah pekerja tidak mencukupi atau sedang bertempur.")


# ==============================================================================
# PHASE 6F: TACTICAL BATTLE UI RENDERING & IN-PLACE TICK UPDATES
# ==============================================================================

func _render_tactical_battle_ui(snapshot: GameStateSnapshot) -> void:
	if _battlefield_panel == null or not is_instance_valid(_battlefield_panel) or _battlefield_panel.get_parent() != _panel_stage_actions:
		for child in _panel_stage_actions.get_children():
			_panel_stage_actions.remove_child(child)
			child.queue_free()
		_build_tactical_battle_ui()
	_update_tactical_battle_ui(snapshot)


func _build_tactical_battle_ui() -> void:
	_battlefield_panel = PanelContainer.new()
	_panel_stage_actions.add_child(_battlefield_panel, true)
	_battlefield_panel.name = "BattlefieldPanel"

	var main_vbox := VBoxContainer.new()
	main_vbox.name = "BattlefieldMainVBox"
	_battlefield_panel.add_child(main_vbox)

	# --- 1. Header Telemetry & Pacing Controls ---
	var telemetry_box := VBoxContainer.new()
	main_vbox.add_child(telemetry_box)

	_lbl_battle_telemetry_header = Label.new()
	_lbl_battle_telemetry_header.name = "LblBattleTelemetryHeader"
	_lbl_battle_telemetry_header.text = "⏱ TICK: 0 | TEMPO: 1.0x | STATUS: RUNNING | GELOMBANG: 1"
	telemetry_box.add_child(_lbl_battle_telemetry_header)

	var pacing_hbox := HBoxContainer.new()
	pacing_hbox.name = "BattlePacingHBox"
	telemetry_box.add_child(pacing_hbox)

	_btn_battle_pause_resume = Button.new()
	_btn_battle_pause_resume.name = "BtnPauseResume"
	_btn_battle_pause_resume.text = "⏸ PAUSE"
	_btn_battle_pause_resume.custom_minimum_size = Vector2(80, 44)
	_btn_battle_pause_resume.pressed.connect(func():
		if controller:
			controller.toggle_battle_pause()
	)
	pacing_hbox.add_child(_btn_battle_pause_resume)

	_btn_battle_speed_1x = Button.new()
	_btn_battle_speed_1x.name = "BtnSpeed1x"
	_btn_battle_speed_1x.text = "[1x]"
	_btn_battle_speed_1x.custom_minimum_size = Vector2(44, 44)
	_btn_battle_speed_1x.pressed.connect(func():
		if controller:
			controller.set_speed(1.0)
	)
	pacing_hbox.add_child(_btn_battle_speed_1x)

	_btn_battle_speed_2x = Button.new()
	_btn_battle_speed_2x.name = "BtnSpeed2x"
	_btn_battle_speed_2x.text = "2x"
	_btn_battle_speed_2x.custom_minimum_size = Vector2(44, 44)
	_btn_battle_speed_2x.pressed.connect(func():
		if controller:
			controller.set_speed(2.0)
	)
	pacing_hbox.add_child(_btn_battle_speed_2x)

	_btn_battle_speed_4x = Button.new()
	_btn_battle_speed_4x.name = "BtnSpeed4x"
	_btn_battle_speed_4x.text = "4x"
	_btn_battle_speed_4x.custom_minimum_size = Vector2(44, 44)
	_btn_battle_speed_4x.pressed.connect(func():
		if controller:
			controller.set_speed(4.0)
	)
	pacing_hbox.add_child(_btn_battle_speed_4x)

	_btn_battle_step_tick = Button.new()
	_btn_battle_step_tick.name = "BtnStepTick"
	_btn_battle_step_tick.text = "⏭ Step Tick"
	_btn_battle_step_tick.custom_minimum_size = Vector2(80, 44)
	_btn_battle_step_tick.pressed.connect(func():
		if controller:
			controller.step_simulation()
	)
	pacing_hbox.add_child(_btn_battle_step_tick)

	_btn_battle_resolve_instantly = Button.new()
	_btn_battle_resolve_instantly.name = "BtnResolveInstantly"
	_btn_battle_resolve_instantly.text = "⚡ Selesaikan Instan"
	_btn_battle_resolve_instantly.custom_minimum_size = Vector2(160, 44)
	_btn_battle_resolve_instantly.pressed.connect(func():
		if controller:
			controller.resolve_battle_immediately()
	)
	pacing_hbox.add_child(_btn_battle_resolve_instantly)

	main_vbox.add_child(HSeparator.new())

	# --- 2A. LAYER A: ENEMY APPROACH AREA (NORTH — OUTSIDE 6 PLAYER DEFENSIVE ZONES) ---
	_enemy_approach_panel = PanelContainer.new()
	_enemy_approach_panel.name = "EnemyApproachArea"
	var app_vbox := VBoxContainer.new()
	_enemy_approach_panel.add_child(app_vbox)
	main_vbox.add_child(_enemy_approach_panel)

	var north_banner := Label.new()
	north_banner.name = "LblNorthernApproachBanner"
	north_banner.text = "▲  NORTH — ENEMY APPROACH AREA (DI LUAR 6 DEFENSIVE ZONES)  ▼"
	north_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	app_vbox.add_child(north_banner)

	var app_grid := GridContainer.new()
	app_grid.name = "EnemyApproachGrid"
	app_grid.columns = 3
	app_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	app_vbox.add_child(app_grid)

	_enemy_approach_flows.clear()
	_enemy_approach_tags.clear()
	for lane_id in ["LEFT", "CENTER", "RIGHT"]:
		var lane_card := PanelContainer.new()
		lane_card.name = "ApproachLanePanel_" + lane_id
		lane_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lane_card.custom_minimum_size = Vector2(180, 62)

		var l_vbox := VBoxContainer.new()
		lane_card.add_child(l_vbox)

		var l_hdr := Label.new()
		l_hdr.name = "LblApproachLane_" + lane_id
		l_hdr.text = "APPROACH %s ↓" % lane_id
		l_vbox.add_child(l_hdr)

		var l_flow := HFlowContainer.new()
		l_flow.name = "FlowApproachLane_" + lane_id
		l_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l_vbox.add_child(l_flow)

		app_grid.add_child(lane_card)
		_enemy_approach_flows[lane_id] = l_flow
		_enemy_approach_tags[lane_id] = []

	# --- 2B. LAYER B: SIX PLAYER DEFENSIVE ZONES (ZONE 1..6, 3 LANES x 2 DEPTH ROWS) ---
	var north_grid := GridContainer.new()
	north_grid.name = "NorthernBattlefieldGrid"
	north_grid.columns = 3
	north_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(north_grid)

	_northern_zone_panels.clear()
	_northern_zone_headers.clear()
	_northern_zone_unit_flows.clear()
	_northern_zone_unit_tags.clear()

	var zone_titles := {
		1: "ZONE 1 · FRONT-L",
		2: "ZONE 2 · FRONT-C",
		3: "ZONE 3 · FRONT-R",
		4: "ZONE 4 · REAR-L",
		5: "ZONE 5 · REAR-C",
		6: "ZONE 6 · REAR-R"
	}
	for zi in range(1, 7):
		var z_card := PanelContainer.new()
		z_card.name = "NorthZone_%d" % zi
		z_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		z_card.custom_minimum_size = Vector2(180, 96)

		var z_vbox := VBoxContainer.new()
		z_card.add_child(z_vbox)

		var z_hdr := Label.new()
		z_hdr.name = "LblNorthZoneHeader_%d" % zi
		z_hdr.text = str(zone_titles[zi])
		z_vbox.add_child(z_hdr)

		var z_flow := HFlowContainer.new()
		z_flow.name = "FlowNorthZoneUnits_%d" % zi
		z_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		z_flow.size_flags_vertical = Control.SIZE_EXPAND_FILL
		z_vbox.add_child(z_flow)

		north_grid.add_child(z_card)
		_northern_zone_panels[zi] = z_card
		_northern_zone_headers[zi] = z_hdr
		_northern_zone_unit_flows[zi] = z_flow
		_northern_zone_unit_tags[zi] = []

	# --- 3. LAYER C: WALL (ONE UNIFIED HP BAR — NO SEPARATE GATE / FORTRESS / DEFENSE LINE BARS) ---
	var def_line_panel := PanelContainer.new()
	def_line_panel.name = "BattleWallPanel"
	var def_line_vbox := VBoxContainer.new()
	def_line_panel.add_child(def_line_vbox)
	main_vbox.add_child(def_line_panel)

	_lbl_battle_defense_line = Label.new()
	_lbl_battle_defense_line.name = "LblBattleWall"
	_lbl_battle_defense_line.text = "════════ WALL · HP: 1000 / 1000 ════════"
	_lbl_battle_defense_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	def_line_vbox.add_child(_lbl_battle_defense_line)

	_bar_battle_defense_line = ProgressBar.new()
	_bar_battle_defense_line.name = "BarBattleWall"
	_bar_battle_defense_line.min_value = 0
	_bar_battle_defense_line.max_value = 1000
	_bar_battle_defense_line.value = 1000
	_bar_battle_defense_line.custom_minimum_size = Vector2(0, 24)
	def_line_vbox.add_child(_bar_battle_defense_line)

	main_vbox.add_child(HSeparator.new())

	# --- 4. SIX-ZONE DEBUG BATTLEFIELD & TECHNICAL TELEMETRY (ISOLATED INSIDE DEBUG PAGE) ---
	_zone_panels.clear()
	_zone_labels.clear()
	_zone_status_labels.clear()
	_zone_detail_labels.clear()

	if _debug_raw_zones_container != null:
		for child in _debug_raw_zones_container.get_children():
			_debug_raw_zones_container.remove_child(child)
			child.queue_free()

		var struct_hbox := HBoxContainer.new()
		_debug_raw_zones_container.add_child(struct_hbox)

		_lbl_fortress_battle_status = Label.new()
		_lbl_fortress_battle_status.name = "LblFortressBattleStatus"
		_lbl_fortress_battle_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_lbl_fortress_battle_status.text = "WALL | HP: 1000 / 1000 | Armor: 40 | Status: INTACT"
		struct_hbox.add_child(_lbl_fortress_battle_status)

		_lbl_casualties_summary = Label.new()
		_lbl_casualties_summary.name = "LblCasualtiesSummary"
		_lbl_casualties_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_lbl_casualties_summary.text = "Korban: Prajurit Gugur: 0 | Hero Gugur: 0 | Kerusakan Benteng: 0"
		struct_hbox.add_child(_lbl_casualties_summary)

		var battlefield_map := VBoxContainer.new()
		battlefield_map.name = "BattlefieldMapContainer"
		_debug_raw_zones_container.add_child(battlefield_map)

		# Enemy Approach Area (North, outside the 6 tactical zones)
		battlefield_map.add_child(_create_zone_card("OUTER_FIELD"))

		# Front Row: Zones 1-3 (FRONT-L, FRONT-C, FRONT-R)
		var front_row := HBoxContainer.new()
		front_row.name = "DebugFrontRowHBox"
		battlefield_map.add_child(front_row)
		front_row.add_child(_create_zone_card("FRONT-L"))
		front_row.add_child(_create_zone_card("FRONT-C"))
		front_row.add_child(_create_zone_card("FRONT-R"))

		# Rear Row: Zones 4-6 (REAR-L, REAR-C, REAR-R)
		var rear_row := HBoxContainer.new()
		rear_row.name = "DebugRearRowHBox"
		battlefield_map.add_child(rear_row)
		rear_row.add_child(_create_zone_card("REAR-L"))
		rear_row.add_child(_create_zone_card("REAR-C"))
		rear_row.add_child(_create_zone_card("REAR-R"))

		# Separate Wall Defense HP Bar (single HP-bearing defense object; NOT a tactical zone card)
		var debug_wall_panel := PanelContainer.new()
		debug_wall_panel.name = "DebugWallDefenseBarPanel"
		battlefield_map.add_child(debug_wall_panel)
		var debug_wall_vbox := VBoxContainer.new()
		debug_wall_panel.add_child(debug_wall_vbox)
		_bar_debug_wall_hp = ProgressBar.new()
		_bar_debug_wall_hp.name = "DebugWallHpBar"
		_bar_debug_wall_hp.min_value = 0
		_bar_debug_wall_hp.max_value = 1000
		_bar_debug_wall_hp.value = 1000
		_bar_debug_wall_hp.custom_minimum_size = Vector2(0, 22)
		debug_wall_vbox.add_child(_bar_debug_wall_hp)

		_lbl_party1_summary = Label.new()
		_lbl_party1_summary.name = "LblParty1Summary"
		_lbl_party1_summary.text = "Party 1 Tempur: (Memuat status pasukan...)"
		_debug_raw_zones_container.add_child(_lbl_party1_summary)

	# --- 5. Commander Command Controls ---
	var cmd_panel := PanelContainer.new()
	cmd_panel.name = "CommanderCommandPanel"
	main_vbox.add_child(cmd_panel)

	var cmd_vbox := VBoxContainer.new()
	cmd_panel.add_child(cmd_vbox)

	var cmd_title := Label.new()
	cmd_title.text = "⚔ KONTROL TAKTIS KOMANDAN (INTENTS) ⚔"
	cmd_vbox.add_child(cmd_title)

	var sel_row := HBoxContainer.new()
	cmd_vbox.add_child(sel_row)

	var lbl_src := Label.new()
	lbl_src.text = "Sumber:"
	sel_row.add_child(lbl_src)

	_opt_cmd_source = OptionButton.new()
	_opt_cmd_source.name = "OptCmdSource"
	_opt_cmd_source.custom_minimum_size = Vector2(130, 44)
	_opt_cmd_source.add_item("party_1")
	_opt_cmd_source.set_item_metadata(0, "party_1")
	sel_row.add_child(_opt_cmd_source)

	var lbl_tz := Label.new()
	lbl_tz.text = "Zona Target:"
	sel_row.add_child(lbl_tz)

	_opt_cmd_target_zone = OptionButton.new()
	_opt_cmd_target_zone.name = "OptCmdTargetZone"
	_opt_cmd_target_zone.custom_minimum_size = Vector2(140, 44)
	for i in range(BattlefieldZone.CANONICAL_ZONES.size()):
		var z: String = BattlefieldZone.CANONICAL_ZONES[i]
		_opt_cmd_target_zone.add_item(z)
		_opt_cmd_target_zone.set_item_metadata(i, z)
	var base_tz_idx: int = BattlefieldZone.CANONICAL_ZONES.size()
	for zi in range(1, 7):
		var z_code: String = "ZONE_%d" % zi
		_opt_cmd_target_zone.add_item("Zone %d" % zi)
		_opt_cmd_target_zone.set_item_metadata(base_tz_idx + zi - 1, z_code)
	for idx in range(_opt_cmd_target_zone.item_count):
		if _opt_cmd_target_zone.get_item_text(idx) == "CENTER_APPROACH":
			_opt_cmd_target_zone.selected = idx
			break
	sel_row.add_child(_opt_cmd_target_zone)

	var lbl_te := Label.new()
	lbl_te.text = "Entitas/Arketipe:"
	sel_row.add_child(lbl_te)

	_opt_cmd_target_entity = OptionButton.new()
	_opt_cmd_target_entity.name = "OptCmdTargetEntity"
	_opt_cmd_target_entity.custom_minimum_size = Vector2(180, 44)
	_opt_cmd_target_entity.add_item("WALL")
	_opt_cmd_target_entity.set_item_metadata(0, "WALL")
	sel_row.add_child(_opt_cmd_target_entity)

	# M4A: Individual Monster Full-Population Summary & Exact-ID Search / Focus Controls
	_lbl_monster_entities_summary = Label.new()
	_lbl_monster_entities_summary.name = "LblMonsterEntitiesSummary"
	_lbl_monster_entities_summary.text = "Monsters: Total 0 (Active: 0 | Queued: 0 | Pending Boss: 0 | Dead: 0) | Boss: NONE"
	_lbl_monster_entities_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cmd_vbox.add_child(_lbl_monster_entities_summary)

	_lbl_monster_truncation_notice = Label.new()
	_lbl_monster_truncation_notice.name = "LblMonsterTruncationNotice"
	_lbl_monster_truncation_notice.text = ""
	_lbl_monster_truncation_notice.visible = false
	_lbl_monster_truncation_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cmd_vbox.add_child(_lbl_monster_truncation_notice)

	var search_row := HBoxContainer.new()
	search_row.name = "ExactEntityIdSearchHBox"
	cmd_vbox.add_child(search_row)

	var lbl_sid := Label.new()
	lbl_sid.text = "Exact Entity ID:"
	search_row.add_child(lbl_sid)

	_input_focus_entity_id = LineEdit.new()
	_input_focus_entity_id.name = "InputFocusEntityId"
	_input_focus_entity_id.placeholder_text = "Cari / FOCUS exact entity_id (populasi penuh, termasuk >512)..."
	_input_focus_entity_id.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_focus_entity_id.custom_minimum_size = Vector2(220, 44)
	search_row.add_child(_input_focus_entity_id)

	_btn_search_entity_id = Button.new()
	_btn_search_entity_id.name = "BtnSearchEntityId"
	_btn_search_entity_id.text = "🔍 SEARCH ID"
	_btn_search_entity_id.custom_minimum_size = Vector2(120, 44)
	_btn_search_entity_id.pressed.connect(func(): _on_search_entity_id_pressed())
	search_row.add_child(_btn_search_entity_id)

	_btn_focus_exact_entity_id = Button.new()
	_btn_focus_exact_entity_id.name = "BtnFocusExactEntityId"
	_btn_focus_exact_entity_id.text = "🎯 FOCUS EXACT ID"
	_btn_focus_exact_entity_id.custom_minimum_size = Vector2(150, 44)
	_btn_focus_exact_entity_id.pressed.connect(func(): _on_focus_exact_entity_id_pressed())
	search_row.add_child(_btn_focus_exact_entity_id)

	_lbl_entity_search_result = Label.new()
	_lbl_entity_search_result.name = "LblEntitySearchResult"
	_lbl_entity_search_result.text = "Exact-ID Lookup: masukkan exact entity_id untuk mencari di populasi penuh."
	_lbl_entity_search_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cmd_vbox.add_child(_lbl_entity_search_result)

	var btn_row := HBoxContainer.new()
	cmd_vbox.add_child(btn_row)

	_btn_cmd_advance = Button.new()
	_btn_cmd_advance.name = "BtnCmd_ADVANCE"
	_btn_cmd_advance.text = "ADVANCE"
	_btn_cmd_advance.custom_minimum_size = Vector2(80, 44)
	_btn_cmd_advance.pressed.connect(func(): _execute_selected_command("ADVANCE"))
	btn_row.add_child(_btn_cmd_advance)

	_btn_cmd_move = Button.new()
	_btn_cmd_move.name = "BtnCmd_MOVE"
	_btn_cmd_move.text = "MOVE"
	_btn_cmd_move.custom_minimum_size = Vector2(70, 44)
	_btn_cmd_move.pressed.connect(func(): _execute_selected_command("MOVE"))
	btn_row.add_child(_btn_cmd_move)

	_btn_cmd_hold = Button.new()
	_btn_cmd_hold.name = "BtnCmd_HOLD_POSITION"
	_btn_cmd_hold.text = "HOLD POSITION"
	_btn_cmd_hold.custom_minimum_size = Vector2(110, 44)
	_btn_cmd_hold.pressed.connect(func(): _execute_selected_command("HOLD_POSITION"))
	btn_row.add_child(_btn_cmd_hold)

	_btn_cmd_retreat = Button.new()
	_btn_cmd_retreat.name = "BtnCmd_RETREAT"
	_btn_cmd_retreat.text = "RETREAT"
	_btn_cmd_retreat.custom_minimum_size = Vector2(80, 44)
	_btn_cmd_retreat.pressed.connect(func(): _execute_selected_command("RETREAT"))
	btn_row.add_child(_btn_cmd_retreat)

	_btn_cmd_protect = Button.new()
	_btn_cmd_protect.name = "BtnCmd_PROTECT"
	_btn_cmd_protect.text = "PROTECT"
	_btn_cmd_protect.custom_minimum_size = Vector2(80, 44)
	_btn_cmd_protect.pressed.connect(func(): _execute_selected_command("PROTECT"))
	btn_row.add_child(_btn_cmd_protect)

	_btn_cmd_focus = Button.new()
	_btn_cmd_focus.name = "BtnCmd_FOCUS_TARGET"
	_btn_cmd_focus.text = "FOCUS TARGET"
	_btn_cmd_focus.custom_minimum_size = Vector2(110, 44)
	_btn_cmd_focus.pressed.connect(func(): _execute_selected_command("FOCUS_TARGET"))
	btn_row.add_child(_btn_cmd_focus)

	_btn_cmd_follow = Button.new()
	_btn_cmd_follow.name = "BtnCmd_FOLLOW"
	_btn_cmd_follow.text = "FOLLOW"
	_btn_cmd_follow.custom_minimum_size = Vector2(80, 44)
	_btn_cmd_follow.pressed.connect(func(): _execute_selected_command("FOLLOW"))
	btn_row.add_child(_btn_cmd_follow)

	var quick_move_row := HBoxContainer.new()
	quick_move_row.name = "QuickMoveZonesHBox"
	cmd_vbox.add_child(quick_move_row)

	var lbl_qm := Label.new()
	lbl_qm.text = "MOVE Cepat:"
	quick_move_row.add_child(lbl_qm)

	for zi in range(1, 7):
		var btn_qm := Button.new()
		btn_qm.name = "BtnQuickMove_Z%d" % zi
		btn_qm.text = "→ Z%d" % zi
		btn_qm.custom_minimum_size = Vector2(62, 44)
		btn_qm.pressed.connect(func(target_zi=zi): _execute_quick_move_zone(target_zi))
		quick_move_row.add_child(btn_qm)

	_lbl_cmd_feedback = Label.new()
	_lbl_cmd_feedback.name = "LblCommandFeedback"
	_lbl_cmd_feedback.text = "Siap menerima perintah komandan."
	cmd_vbox.add_child(_lbl_cmd_feedback)

	# --- 6. On-Demand Battle Log Button (Raw log hidden from main Battle view) ---
	var log_btn_row := HBoxContainer.new()
	main_vbox.add_child(log_btn_row)

	_btn_view_battle_log = Button.new()
	_btn_view_battle_log.name = "BtnViewBattleLog"
	_btn_view_battle_log.text = "📜 VIEW BATTLE LOG"
	_btn_view_battle_log.custom_minimum_size = Vector2(180, 44)
	_btn_view_battle_log.pressed.connect(func(): open_battle_log_modal())
	log_btn_row.add_child(_btn_view_battle_log)


func _create_zone_card(zone_id: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "ZonePanel_" + zone_id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var vbox := VBoxContainer.new()
	card.add_child(vbox)

	var lbl_status := Label.new()
	lbl_status.name = "LblZoneStatus_" + zone_id
	lbl_status.text = "%s [EMPTY]" % zone_id
	vbox.add_child(lbl_status)

	var lbl_detail := Label.new()
	lbl_detail.name = "LblZoneDetail_" + zone_id
	lbl_detail.text = "Musuh: -\nKawan: -"
	vbox.add_child(lbl_detail)

	_zone_panels[zone_id] = card
	_zone_status_labels[zone_id] = lbl_status
	_zone_detail_labels[zone_id] = lbl_detail
	return card


func _tactical_zone_to_debug_zone_id(tz: int) -> String:
	match tz:
		1:
			return "FRONT-L"
		2:
			return "FRONT-C"
		3:
			return "FRONT-R"
		4:
			return "REAR-L"
		5:
			return "REAR-C"
		6:
			return "REAR-R"
		_:
			return "OUTER_FIELD"


func _debug_zone_id_to_tactical_zone(zone_id: String) -> int:
	return int(DEBUG_TACTICAL_ZONE_INDEX_MAP.get(zone_id.strip_edges().to_upper(), -1))


func _resolve_friendly_debug_zone_id(unit_dict: Dictionary, fallback_lane: String = "CENTER") -> String:
	var dom_z: String = str(unit_dict.get("current_zone", unit_dict.get("zone", ""))).strip_edges().to_upper()
	if dom_z == "OUTER_FIELD":
		return "OUTER_FIELD"
	var mapped_tz: int = _map_domain_zone_to_northern_zone(dom_z, fallback_lane)
	if unit_dict.has("tactical_zone"):
		var raw_tz: int = int(unit_dict.get("tactical_zone", mapped_tz))
		if raw_tz >= 1 and raw_tz <= 6:
			if dom_z.is_empty():
				return _tactical_zone_to_debug_zone_id(raw_tz)
			if dom_z == "WALL" and raw_tz in [4, 6]:
				return _tactical_zone_to_debug_zone_id(raw_tz)
			if mapped_tz == raw_tz:
				return _tactical_zone_to_debug_zone_id(raw_tz)
	if mapped_tz >= 1 and mapped_tz <= 6:
		return _tactical_zone_to_debug_zone_id(mapped_tz)
	return "OUTER_FIELD"


func _is_individual_snapshot_active(snapshot: GameStateSnapshot) -> bool:
	if snapshot == null:
		return false
	return bool(snapshot.monster_entities_summary.get("using_individual_combat", false)) or (not snapshot.monster_entities_data.is_empty())


func _get_zone_status(zone_id: String, snapshot: GameStateSnapshot) -> String:
	var target_tz: int = _debug_zone_id_to_tactical_zone(zone_id)
	if target_tz < 0:
		return "[EMPTY]"

	var enemy_count: int = 0
	if _is_individual_snapshot_active(snapshot):
		var counts_z: Dictionary = snapshot.monster_entities_summary.get("counts_by_zone", {})
		if not counts_z.is_empty():
			enemy_count = int(counts_z.get(target_tz, counts_z.get(str(target_tz), 0)))
		else:
			for rec in snapshot.monster_entities_data:
				if not (rec is Dictionary):
					continue
				if str(rec.get("lifecycle_status", "DEAD")) == "DEAD" or not bool(rec.get("is_alive", false)):
					continue
				if int(rec.get("tactical_zone", 0)) == target_tz:
					enemy_count += 1
	else:
		# Fallback hanya untuk fixture legacy non-individual (ketika monster_entities_data kosong)
		for eg in snapshot.enemy_groups_data:
			var q_eg: int = int(eg.get("quantity", eg.get("count", 0)))
			var hp_eg: int = int(eg.get("current_hp_pool", 0))
			if q_eg <= 0 or hp_eg <= 0:
				continue
			var eg_dom_z: String = str(eg.get("current_zone", "OUTER_FIELD"))
			var eg_lane: String = str(eg.get("lane", "CENTER")).strip_edges().to_upper()
			var eg_tz: int = int(eg.get("tactical_zone", _map_domain_zone_to_northern_zone(eg_dom_z, eg_lane)))
			if eg_dom_z == "OUTER_FIELD":
				eg_tz = 0
			if eg_tz == target_tz:
				enemy_count += q_eg

	var friendly_count: int = 0
	if not snapshot.battle_party_data.is_empty() and _resolve_friendly_debug_zone_id(snapshot.battle_party_data, "CENTER") == zone_id:
		friendly_count += int(snapshot.battle_party_data.get("soldiers_count", 0)) + snapshot.battle_party_data.get("member_hero_ids", []).size()

	for dep in snapshot.battle_deployments_data:
		if int(dep.get("count", 0)) > 0 and _resolve_friendly_debug_zone_id(dep, "LEFT") == zone_id:
			friendly_count += int(dep.get("count", 0))

	if enemy_count > 0 and friendly_count > 0:
		return "[CONTESTED]"
	if enemy_count > 0 and friendly_count == 0:
		return "[ENEMY OCCUPIED]"
	if enemy_count == 0 and friendly_count > 0:
		return "[FRIENDLY]"

	return "[EMPTY]"


func _get_zone_details_string(zone_id: String, snapshot: GameStateSnapshot) -> String:
	var target_tz: int = _debug_zone_id_to_tactical_zone(zone_id)
	var enemy_strs: Array[String] = []
	if _is_individual_snapshot_active(snapshot):
		var zone_matches: Array[Dictionary] = []
		for rec in snapshot.monster_entities_data:
			if not (rec is Dictionary):
				continue
			var l_status: String = str(rec.get("lifecycle_status", "DEAD"))
			if l_status == "DEAD" or not bool(rec.get("is_alive", false)):
				continue
			var tz_r: int = int(rec.get("tactical_zone", 0))
			if tz_r == target_tz:
				zone_matches.append(rec as Dictionary)

		var shown_here: int = mini(zone_matches.size(), MAX_ZONE_DETAIL_ENTITIES)
		for i in range(shown_here):
			var r: Dictionary = zone_matches[i]
			var d_name: String = str(r.get("display_name", r.get("monster_id", "Monster")))
			var m_id: String = str(r.get("monster_id", "")).to_upper()
			var e_id: String = str(r.get("entity_id", ""))
			var cur_hp: int = int(r.get("current_hp", 0))
			var max_hp: int = int(r.get("max_hp", cur_hp))
			var l_stat: String = str(r.get("lifecycle_status", "ACTIVE"))
			var lane_s: String = str(r.get("lane", "CENTER"))
			var is_boss: bool = bool(r.get("is_boss", false))
			var traits: Array = r.get("traits", [])
			var boss_tag: String = "[BOSS] " if is_boss else ""
			var trait_tag: String = ("[%s] " % ",".join(traits)) if not traits.is_empty() else ""
			enemy_strs.append("%s%s%s [%s #%s] HP %d/%d [%s | %s]" % [boss_tag, trait_tag, d_name, m_id, e_id, cur_hp, max_hp, l_stat, lane_s])

		var counts_z: Dictionary = snapshot.monster_entities_summary.get("counts_by_zone", {})
		var auth_zone_total: int = zone_matches.size()
		if not counts_z.is_empty() and target_tz >= 0:
			auth_zone_total = maxi(zone_matches.size(), int(counts_z.get(target_tz, counts_z.get(str(target_tz), zone_matches.size()))))
		if auth_zone_total > shown_here:
			enemy_strs.append("+%d monster lainnya (total %d di zona ini)" % [auth_zone_total - shown_here, auth_zone_total])
	else:
		# Fallback hanya untuk fixture legacy non-individual
		for eg in snapshot.enemy_groups_data:
			var q_eg: int = int(eg.get("quantity", eg.get("count", 0)))
			var hp_eg: int = int(eg.get("current_hp_pool", 0))
			if q_eg <= 0 or hp_eg <= 0:
				continue
			var eg_dom_z: String = str(eg.get("current_zone", "OUTER_FIELD"))
			var eg_lane: String = str(eg.get("lane", "CENTER")).strip_edges().to_upper()
			var eg_tz: int = int(eg.get("tactical_zone", _map_domain_zone_to_northern_zone(eg_dom_z, eg_lane)))
			if eg_dom_z == "OUTER_FIELD":
				eg_tz = 0
			if eg_tz == target_tz:
				var arch: String = str(eg.get("enemy_type", eg.get("archetype", "ENEMY")))
				var cur_hp: int = hp_eg
				var max_hp: int = int(eg.get("max_hp_pool", cur_hp))
				var is_boss: bool = bool(eg.get("is_boss", false))
				var trait_str: String = str(eg.get("special_trait", ""))
				var traits: Array = eg.get("traits", [])
				var tag_str: String = ""
				if is_boss:
					tag_str += "[BOSS] "
				if not trait_str.is_empty():
					tag_str += "[%s] " % trait_str
				elif not traits.is_empty():
					tag_str += "[%s] " % ",".join(traits)
				enemy_strs.append("%s (x%d, HP %d/%d %s)" % [arch, q_eg, cur_hp, max_hp, tag_str.strip_edges()])

	var friendly_strs: Array[String] = []
	if not snapshot.battle_party_data.is_empty() and _resolve_friendly_debug_zone_id(snapshot.battle_party_data, "CENTER") == zone_id:
		var hero_names: Array[String] = []
		for hid in snapshot.battle_party_data.get("member_hero_ids", []):
			for hd in snapshot.heroes_data:
				if hd.get("hero_id", "") == hid:
					var alive_tag: String = "" if bool(hd.get("is_alive", true)) else "†"
					hero_names.append(hd.get("hero_name", hid) + alive_tag)
					break
		var s_cnt: int = int(snapshot.battle_party_data.get("soldiers_count", 0))
		var form: String = str(snapshot.battle_party_data.get("formation", "NONE"))
		if not hero_names.is_empty() or s_cnt > 0:
			var h_label: String = ", ".join(hero_names) if not hero_names.is_empty() else "(Tanpa Hero)"
			friendly_strs.append("Party 1 (%s | %d prajurit [%s])" % [h_label, s_cnt, form])

	for dep in snapshot.battle_deployments_data:
		if int(dep.get("count", 0)) > 0 and _resolve_friendly_debug_zone_id(dep, "LEFT") == zone_id:
			var r_name: String = str(dep.get("resolved_role", dep.get("role", "SOLDIER")))
			var c_cnt: int = int(dep.get("count", 0))
			var f_name: String = str(dep.get("formation", "NONE"))
			friendly_strs.append("%s x%d [%s]" % [r_name, c_cnt, f_name])

	var lines: Array[String] = []
	if enemy_strs.is_empty():
		lines.append("Musuh: -")
	else:
		lines.append("Musuh: " + "; ".join(enemy_strs))

	if friendly_strs.is_empty():
		lines.append("Kawan: -")
	else:
		lines.append("Kawan: " + "; ".join(friendly_strs))

	return "\n".join(lines)


func _refresh_command_target_entity_options(snapshot: GameStateSnapshot) -> void:
	if _opt_cmd_target_entity == null or not is_instance_valid(_opt_cmd_target_entity):
		return
	var prev_meta: String = ""
	if _opt_cmd_target_entity.selected >= 0 and _opt_cmd_target_entity.selected < _opt_cmd_target_entity.item_count:
		prev_meta = str(_opt_cmd_target_entity.get_item_metadata(_opt_cmd_target_entity.selected))

	# Wall-only defense target: HANYA WALL (tanpa opsi FORTRESS atau GATE terpisah)
	var entries: Array[Dictionary] = [
		{"label": "WALL", "meta": "WALL"}
	]
	var seen_meta: Dictionary = {"WALL": true}

	if _is_individual_snapshot_active(snapshot):
		# 1. Content/Class targets dari entitas individual (mempertahankan kompatibilitas FOCUS kelas seperti enemy.skeleton / boss.dullahan)
		for rec in snapshot.monster_entities_data:
			if not (rec is Dictionary):
				continue
			if str(rec.get("lifecycle_status", "DEAD")) == "DEAD" or not bool(rec.get("is_alive", false)):
				continue
			var mid: String = str(rec.get("monster_id", "")).strip_edges()
			if not mid.is_empty() and not seen_meta.has(mid):
				seen_meta[mid] = true
				entries.append({"label": mid, "meta": mid})

		# Tambahkan Boss Wave target (mis. boss.dullahan) jika gelombang boss aktif
		var w_data: Dictionary = snapshot.current_wave_data
		if bool(w_data.get("is_boss_wave", false)):
			var b_ref: String = str(w_data.get("boss_ref", "")).strip_edges()
			if not b_ref.is_empty() and not seen_meta.has(b_ref):
				seen_meta[b_ref] = true
				entries.append({"label": b_ref, "meta": b_ref})

		# 2. Sampel deterministik entitas individual ACTIVE (dibatasi MAX_DROPDOWN_INDIVIDUAL_ENTITIES agar dropdown tidak merender ribuan kontrol;
		#    untuk entitas di luar sampel/512, gunakan Exact Entity ID Search di bawah)
		var added_ind: int = 0
		for rec in snapshot.monster_entities_data:
			if added_ind >= MAX_DROPDOWN_INDIVIDUAL_ENTITIES:
				break
			if not (rec is Dictionary):
				continue
			if str(rec.get("lifecycle_status", "")) != "ACTIVE":
				continue
			var eid: String = str(rec.get("entity_id", "")).strip_edges()
			if eid.is_empty() or seen_meta.has(eid):
				continue
			seen_meta[eid] = true
			var d_name: String = str(rec.get("display_name", rec.get("monster_id", eid)))
			var lane_s: String = str(rec.get("lane", "CENTER"))
			var tz_i: int = int(rec.get("tactical_zone", 0))
			var z_lbl: String = "NORTH" if tz_i <= 0 else ("Z%d" % tz_i)
			var c_hp: int = int(rec.get("current_hp", 0))
			var m_hp: int = int(rec.get("max_hp", c_hp))
			entries.append({
				"label": "%s [%s · %s %s · HP %d/%d]" % [d_name, eid, lane_s, z_lbl, c_hp, m_hp],
				"meta": eid
			})
			added_ind += 1
	else:
		# Fallback hanya untuk fixture legacy non-individual
		for eg in snapshot.enemy_groups_data:
			if not (eg is Dictionary):
				continue
			var q_eg: int = int(eg.get("quantity", eg.get("count", 0)))
			var hp_eg: int = int(eg.get("current_hp_pool", 0))
			if q_eg <= 0 or hp_eg <= 0:
				continue
			var cid: String = str(eg.get("content_id", "")).strip_edges()
			if not cid.is_empty():
				if not seen_meta.has(cid):
					seen_meta[cid] = true
					entries.append({"label": cid, "meta": cid})
			else:
				var legacy_t: String = str(eg.get("enemy_type", eg.get("archetype", ""))).strip_edges()
				if not legacy_t.is_empty() and not seen_meta.has(legacy_t):
					seen_meta[legacy_t] = true
					entries.append({"label": legacy_t, "meta": legacy_t})

		var w_data_l: Dictionary = snapshot.current_wave_data
		if bool(w_data_l.get("is_boss_wave", false)):
			var b_ref_l: String = str(w_data_l.get("boss_ref", "")).strip_edges()
			if not b_ref_l.is_empty() and not seen_meta.has(b_ref_l):
				seen_meta[b_ref_l] = true
				entries.append({"label": b_ref_l, "meta": b_ref_l})

	_opt_cmd_target_entity.clear()
	var restore_idx: int = 0
	for i in range(entries.size()):
		var e: Dictionary = entries[i]
		_opt_cmd_target_entity.add_item(str(e["label"]))
		_opt_cmd_target_entity.set_item_metadata(i, str(e["meta"]))
		if not prev_meta.is_empty() and str(e["meta"]) == prev_meta:
			restore_idx = i
	if _opt_cmd_target_entity.item_count > 0:
		_opt_cmd_target_entity.selected = restore_idx


func _update_debug_battle_cards(snapshot: GameStateSnapshot) -> void:
	# Unified Wall-only Status, Single Wall HP Bar & Casualties (canonical snapshot.wall_hp / snapshot.wall_max_hp)
	var wall_max_hp: int = maxi(1, snapshot.wall_max_hp)
	var wall_cur_hp: int = clampi(snapshot.wall_hp, 0, wall_max_hp)
	if _lbl_fortress_battle_status != null:
		var armor_val: int = int(snapshot.fortress_data.get("armor", 40))
		var wall_stat: String = "DESTROYED" if wall_cur_hp <= 0 else "INTACT"
		_lbl_fortress_battle_status.text = "WALL | HP: %d / %d | Armor: %d | Status: %s" % [
			wall_cur_hp,
			snapshot.wall_max_hp,
			armor_val,
			wall_stat
		]
	if _bar_debug_wall_hp != null:
		_bar_debug_wall_hp.max_value = wall_max_hp
		_bar_debug_wall_hp.value = wall_cur_hp

	if _lbl_casualties_summary != null:
		var dead_s: int = int(snapshot.battle_casualties.get("dead_soldiers", 0))
		var dead_h_count: int = snapshot.battle_heroes_killed.size()
		var dmg_fort: int = int(snapshot.battle_casualties.get("fortress_damage", 0))
		_lbl_casualties_summary.text = "Korban: Prajurit Gugur: %d | Hero Gugur: %d | Kerusakan Benteng: %d" % [
			dead_s, dead_h_count, dmg_fort
		]

	for zone_id in DEBUG_MAP_ZONE_IDS:
		var status_str: String = _get_zone_status(zone_id, snapshot)
		if _zone_status_labels.has(zone_id):
			(_zone_status_labels[zone_id] as Label).text = "%s %s" % [zone_id, status_str]
		if _zone_detail_labels.has(zone_id):
			(_zone_detail_labels[zone_id] as Label).text = _get_zone_details_string(zone_id, snapshot)


func _update_tactical_battle_ui(snapshot: GameStateSnapshot) -> void:
	if _battlefield_panel == null or not is_instance_valid(_battlefield_panel):
		return

	# 1. Telemetry Header & Controls (Phase 6F + Phase 8E + M4A Individual Monster Summary)
	var m_sum: Dictionary = snapshot.monster_entities_summary
	if _lbl_battle_telemetry_header != null:
		var status_str: String = "PAUSED" if snapshot.battle_paused else "RUNNING"
		var base_header: String = "⏱ TICK: %d | TEMPO: %.1fx | STATUS: %s | GELOMBANG: %d" % [
			snapshot.battle_tick,
			snapshot.battle_speed,
			status_str,
			snapshot.current_wave
		]
		var wt: Dictionary = {}
		if controller != null and controller.has_method("get_wave_debug_telemetry"):
			wt = controller.get_wave_debug_telemetry()
		elif coordinator != null and coordinator.has_method("get_wave_debug_telemetry"):
			wt = coordinator.get_wave_debug_telemetry()
		if not wt.is_empty():
			var fam_hdr: String = str(wt.get("family", "-")).capitalize()
			var tb_hdr: int = int(wt.get("threat_budget", 0))
			var rem_hdr: float = float(m_sum.get("remaining_threat", wt.get("remaining_threat", 0.0)))
			var boss_hdr: String = str(m_sum.get("boss_status", wt.get("boss_status", "NONE")))
			_lbl_battle_telemetry_header.text = "%s\nFamily: %s | Threat: %d (Remaining: %.1f) | Boss Status: %s" % [
				base_header, fam_hdr, tb_hdr, rem_hdr, boss_hdr
			]
		else:
			_lbl_battle_telemetry_header.text = base_header

	# M4A Full-Population Summary & Truncation Notice
	if _lbl_monster_entities_summary != null:
		var tot_m: int = int(m_sum.get("total_count", 0))
		var act_m: int = int(m_sum.get("active_count", 0))
		var que_m: int = int(m_sum.get("queued_count", 0))
		var pb_m: int = int(m_sum.get("pending_boss_count", 0))
		var dead_m: int = int(m_sum.get("dead_count", 0))
		var b_st: String = str(m_sum.get("boss_status", "NONE"))
		var b_id: String = str(m_sum.get("boss_entity_id", ""))
		var b_lbl: String = ("%s (%s)" % [b_st, b_id]) if not b_id.is_empty() else b_st
		_lbl_monster_entities_summary.text = "Monsters: Total %d (Active: %d | Queued: %d | Pending Boss: %d | Dead: %d) | Boss: %s" % [
			tot_m, act_m, que_m, pb_m, dead_m, b_lbl
		]

	if _lbl_monster_truncation_notice != null:
		var is_trunc: bool = bool(m_sum.get("is_truncated", false))
		var disp_m: int = int(m_sum.get("displayed_count", snapshot.monster_entities_data.size()))
		var tot_m2: int = int(m_sum.get("total_count", disp_m))
		var lim_m: int = int(m_sum.get("truncation_limit", GameStateSnapshot.MONSTER_DISPLAY_LIMIT))
		_lbl_monster_truncation_notice.visible = is_trunc
		if is_trunc:
			_lbl_monster_truncation_notice.text = "Showing %d of %d monsters (display capped at %d; all %d remain simulated & targetable via Exact Entity ID Search)" % [
				disp_m, tot_m2, lim_m, tot_m2
			]
		else:
			_lbl_monster_truncation_notice.text = ""

	_refresh_command_target_entity_options(snapshot)

	if _btn_battle_pause_resume != null:
		_btn_battle_pause_resume.text = "▶ RESUME" if snapshot.battle_paused else "⏸ PAUSE"

	if _btn_battle_speed_1x != null:
		_btn_battle_speed_1x.text = "[1x]" if is_equal_approx(snapshot.battle_speed, 1.0) else "1x"
	if _btn_battle_speed_2x != null:
		_btn_battle_speed_2x.text = "[2x]" if is_equal_approx(snapshot.battle_speed, 2.0) else "2x"
	if _btn_battle_speed_4x != null:
		_btn_battle_speed_4x.text = "[4x]" if is_equal_approx(snapshot.battle_speed, 4.0) else "4x"

	# 2 & 3. Debug raw zone cards + unified Wall status (tetap sinkron untuk Debug & test_phase6f)
	_update_debug_battle_cards(snapshot)

	_update_northern_six_zone_battlefield(snapshot)

	# 4. Party 1 Tactical Forces Summary
	if _lbl_party1_summary != null:
		var p1_lines: Array[String] = []
		var p1_zone: String = str(snapshot.battle_party_data.get("current_zone", "GATE"))
		var p1_intent: String = str(snapshot.battle_party_data.get("tactical_intent", "HOLD_POSITION"))
		var p1_form: String = str(snapshot.battle_party_data.get("formation", "BALANCED"))
		var p1_members: Array = snapshot.battle_party_data.get("member_hero_ids", [])
		var p1_leader: String = str(snapshot.battle_party_data.get("leader_hero_id", ""))

		p1_lines.append("=== PARTY 1 TEMPUR (Zona: %s | Formasi: %s | Intensi: %s) ===" % [p1_zone, p1_form, p1_intent])
		if p1_members.is_empty():
			p1_lines.append("  (Tidak ada hero yang ditugaskan ke Party 1)")
		else:
			for hid in p1_members:
				var h_data: Dictionary = {}
				for hd in snapshot.heroes_data:
					if hd.get("hero_id", "") == hid:
						h_data = hd
						break
				if h_data.is_empty():
					continue
				var h_name: String = str(h_data.get("hero_name", hid))
				var h_role: String = str(h_data.get("role", "HERO"))
				var h_alive: bool = bool(h_data.get("is_alive", true))
				var h_hp: int = int(h_data.get("base_hp", 100))
				var h_fat: int = int(h_data.get("fatigue", 0))
				var h_mor: int = int(h_data.get("morale", 100))
				var leader_tag: String = " [LEADER]" if hid == p1_leader else ""
				if h_alive:
					p1_lines.append("  • %s (%s)%s: HP %d | Fatigue: %d/100 | Morale: %d/150 [ALIVE]" % [
						h_name, h_role, leader_tag, h_hp, h_fat, h_mor
					])
				else:
					p1_lines.append("  • %s (%s)%s: [GUGUR (Permadeath)]" % [h_name, h_role, leader_tag])

		# Aura
		var aura_strs: Array[String] = []
		if snapshot.battle_aura_data.has("attack_bonus") and float(snapshot.battle_aura_data["attack_bonus"]) > 0.0:
			aura_strs.append("+%.0f%% ATK" % (float(snapshot.battle_aura_data["attack_bonus"]) * 100.0))
		if snapshot.battle_aura_data.has("defense_bonus") and float(snapshot.battle_aura_data["defense_bonus"]) > 0.0:
			aura_strs.append("+%.0f%% DEF" % (float(snapshot.battle_aura_data["defense_bonus"]) * 100.0))
		if snapshot.battle_aura_data.has("morale_bonus") and float(snapshot.battle_aura_data["morale_bonus"]) > 0.0:
			aura_strs.append("+%.0f Morale" % float(snapshot.battle_aura_data["morale_bonus"]))
		if not aura_strs.is_empty():
			p1_lines.append("  Aura Aktif: " + ", ".join(aura_strs))

		# Soldier deployments
		if not snapshot.battle_deployments_data.is_empty():
			p1_lines.append("Regu Serdadu Tempur:")
			for dep in snapshot.battle_deployments_data:
				var r: String = str(dep.get("resolved_role", dep.get("role", "SOLDIER")))
				var cnt: int = int(dep.get("count", 0))
				var z: String = str(dep.get("current_zone", dep.get("zone", "GATE")))
				var f: String = str(dep.get("formation", "NONE"))
				p1_lines.append("  - %d %s di %s [%s]" % [cnt, r, z, f])

		_lbl_party1_summary.text = "\n".join(p1_lines)

	# 5. Populate OptionButton sources if new active deployments exist
	if _opt_cmd_source != null:
		var cur_sel: int = _opt_cmd_source.selected
		var cur_id: String = ""
		if cur_sel >= 0 and cur_sel < _opt_cmd_source.item_count:
			cur_id = str(_opt_cmd_source.get_item_metadata(cur_sel))
		
		var expected_sources: Array[String] = ["party_1"]
		for dep in snapshot.battle_deployments_data:
			var cid: String = str(dep.get("composition_id", ""))
			if not cid.is_empty() and not expected_sources.has(cid):
				expected_sources.append(cid)
		
		if _opt_cmd_source.item_count != expected_sources.size():
			_opt_cmd_source.clear()
			for idx in range(expected_sources.size()):
				var sid: String = expected_sources[idx]
				var sname: String = "Party 1 (Heroes)" if sid == "party_1" else sid
				_opt_cmd_source.add_item(sname)
				_opt_cmd_source.set_item_metadata(idx, sid)
				if sid == cur_id:
					_opt_cmd_source.selected = idx


func _execute_selected_command(cmd_type: String) -> void:
	if controller == null:
		return

	var source_id: String = "party_1"
	if _opt_cmd_source != null and _opt_cmd_source.selected >= 0:
		var meta = _opt_cmd_source.get_item_metadata(_opt_cmd_source.selected)
		if meta != null and not str(meta).is_empty():
			source_id = str(meta)

	var target_zone: String = "CENTER_APPROACH"
	if _opt_cmd_target_zone != null and _opt_cmd_target_zone.selected >= 0:
		var meta = _opt_cmd_target_zone.get_item_metadata(_opt_cmd_target_zone.selected)
		if meta != null and not str(meta).is_empty():
			target_zone = str(meta)

	var target_entity: String = "WALL"
	if _opt_cmd_target_entity != null and _opt_cmd_target_entity.selected >= 0:
		var meta = _opt_cmd_target_entity.get_item_metadata(_opt_cmd_target_entity.selected)
		if meta != null and not str(meta).is_empty():
			target_entity = str(meta)

	var ok: bool = false
	match cmd_type:
		"ADVANCE":
			ok = controller.command_advance(source_id, target_zone)
		"MOVE":
			ok = controller.command_move(source_id, target_zone)
		"HOLD", "HOLD_POSITION":
			ok = controller.command_hold_position(source_id)
		"RETREAT":
			ok = controller.command_retreat(source_id)
		"PROTECT":
			ok = controller.command_protect(source_id, target_entity)
		"FOCUS", "FOCUS_TARGET":
			var exact_input: String = _input_focus_entity_id.text.strip_edges() if _input_focus_entity_id != null else ""
			if not exact_input.is_empty():
				var focus_res: Dictionary = focus_monster_entity_by_id(exact_input, source_id)
				return
			ok = controller.command_focus_target(source_id, target_entity)
		"FOLLOW":
			ok = controller.command_follow(source_id, target_entity)
		_:
			ok = controller.send_commander_command(cmd_type, source_id, target_zone, target_zone, target_entity, target_entity)

	if ok:
		var msg: String = "[COMMAND] Perintah [%s] berhasil dikirim ke unit %s." % [cmd_type, source_id]
		if _lbl_cmd_feedback != null:
			_lbl_cmd_feedback.text = msg
		_set_feedback(msg)
	else:
		var rej: String = "[DITOLAK] Perintah [%s] ditolak! Target tidak valid untuk unit %s." % [cmd_type, source_id]
		if _lbl_cmd_feedback != null:
			_lbl_cmd_feedback.text = rej
		_set_feedback(rej)


func _on_search_entity_id_pressed() -> void:
	if _input_focus_entity_id == null:
		return
	search_monster_entity_by_id(_input_focus_entity_id.text)


func _on_focus_exact_entity_id_pressed() -> void:
	if _input_focus_entity_id == null:
		return
	focus_monster_entity_by_id(_input_focus_entity_id.text)


func search_monster_entity_by_id(entity_id: String) -> Dictionary:
	var req_id: String = entity_id.strip_edges()
	var res: Dictionary = {}
	if controller != null and controller.has_method("lookup_battle_monster_entity"):
		res = controller.lookup_battle_monster_entity(req_id)
	elif coordinator != null and coordinator.has_method("lookup_battle_monster_entity"):
		res = coordinator.lookup_battle_monster_entity(req_id)
	else:
		res = {
			"found": false,
			"entity_id": req_id,
			"eligible_for_focus_target": false,
			"ineligible_reason": "NO_CONTROLLER",
			"lifecycle_status": "",
			"record": {}
		}
	_last_entity_lookup_result = res.duplicate(true)
	if _lbl_entity_search_result != null:
		if bool(res.get("found", false)):
			var rec: Dictionary = res.get("record", {}) as Dictionary
			var tz_v: int = int(rec.get("tactical_zone", 0))
			var z_str: String = "NORTH" if tz_v <= 0 else ("Z%d" % tz_v)
			var elig_str: String = "ELIGIBLE" if bool(res.get("eligible_for_focus_target", false)) else ("INELIGIBLE: %s" % str(res.get("ineligible_reason", "")))
			_lbl_entity_search_result.text = "Found: %s [%s] | Lane: %s | Zone: %s | HP: %d/%d | Status: %s (%s)" % [
				str(rec.get("display_name", rec.get("monster_id", req_id))),
				str(rec.get("entity_id", req_id)),
				str(rec.get("lane", "CENTER")),
				z_str,
				int(rec.get("current_hp", 0)),
				int(rec.get("max_hp", 0)),
				str(res.get("lifecycle_status", "")),
				elig_str
			]
		else:
			_lbl_entity_search_result.text = "[INVALID TARGET] Exact entity_id '%s' tidak ditemukan (%s)." % [
				req_id, str(res.get("ineligible_reason", "NOT_FOUND"))
			]
	return res


func focus_monster_entity_by_id(entity_id: String, source_id: String = "") -> Dictionary:
	var src: String = source_id.strip_edges()
	if src.is_empty():
		src = "party_1"
		if _opt_cmd_source != null and _opt_cmd_source.selected >= 0:
			var meta = _opt_cmd_source.get_item_metadata(_opt_cmd_source.selected)
			if meta != null and not str(meta).is_empty():
				src = str(meta)

	var req_id: String = entity_id.strip_edges()
	var res: Dictionary = {}
	if controller != null and controller.has_method("command_focus_target_entity_id"):
		res = controller.command_focus_target_entity_id(src, req_id)
	elif coordinator != null and coordinator.has_method("command_focus_target_entity_id"):
		res = coordinator.command_focus_target_entity_id(src, req_id)
	else:
		res = {"ok": false, "entity_id": req_id, "reason": "NO_CONTROLLER", "lifecycle_status": "", "record": {}}

	if bool(res.get("ok", false)):
		var rec: Dictionary = res.get("record", {}) as Dictionary
		var tz_v: int = int(rec.get("tactical_zone", 0))
		var z_str: String = "NORTH" if tz_v <= 0 else ("Z%d" % tz_v)
		var ok_msg: String = "[COMMAND] FOCUS_TARGET exact entity_id '%s' (%s | %s %s | HP %d/%d) dikirim ke %s." % [
			str(res.get("entity_id", req_id)),
			str(rec.get("display_name", rec.get("monster_id", req_id))),
			str(rec.get("lane", "CENTER")),
			z_str,
			int(rec.get("current_hp", 0)),
			int(rec.get("max_hp", 0)),
			src
		]
		if _lbl_entity_search_result != null:
			_lbl_entity_search_result.text = ok_msg
		if _lbl_cmd_feedback != null:
			_lbl_cmd_feedback.text = ok_msg
		_set_feedback(ok_msg)
	else:
		var rej_msg: String = "[DITOLAK] FOCUS_TARGET exact entity_id '%s' ditolak (%s). Tidak ada fallback diam-diam ke monster lain." % [
			req_id, str(res.get("reason", "INVALID_TARGET"))
		]
		if _lbl_entity_search_result != null:
			_lbl_entity_search_result.text = rej_msg
		if _lbl_cmd_feedback != null:
			_lbl_cmd_feedback.text = rej_msg
		_set_feedback(rej_msg)
	return res


func _execute_quick_move_zone(zone_index: int) -> void:
	if controller == null:
		return
	var source_id: String = "party_1"
	if _opt_cmd_source != null and _opt_cmd_source.selected >= 0:
		var meta = _opt_cmd_source.get_item_metadata(_opt_cmd_source.selected)
		if meta != null and not str(meta).is_empty():
			source_id = str(meta)
	var target_z: String = "ZONE_%d" % zone_index
	var ok: bool = controller.command_move(source_id, target_z)
	if ok:
		var msg: String = "[COMMAND] Unit %s berpindah (MOVE) ke Zone %d." % [source_id, zone_index]
		if _lbl_cmd_feedback != null:
			_lbl_cmd_feedback.text = msg
		_set_feedback(msg)
	else:
		var rej: String = "[DITOLAK] Perintah MOVE unit %s ke Zone %d ditolak (sudah berada di Zone %d atau tidak valid)." % [source_id, zone_index, zone_index]
		if _lbl_cmd_feedback != null:
			_lbl_cmd_feedback.text = rej
		_set_feedback(rej)


func _render_battle_result_ui(snapshot: GameStateSnapshot) -> void:
	for child in _panel_stage_actions.get_children():
		_panel_stage_actions.remove_child(child)
		child.queue_free()
	_result_overlay = PanelContainer.new()
	_panel_stage_actions.add_child(_result_overlay, true)
	_result_overlay.name = "BattleResultPanel"

	var vbox := VBoxContainer.new()
	_result_overlay.add_child(vbox)

	var res: Dictionary = snapshot.last_battle_result
	var vic: bool = bool(res.get("victory", false))

	_lbl_result_headline = Label.new()
	_lbl_result_headline.name = "LblResultHeadline"
	_lbl_result_headline.text = "=== BATTLE RESULT: %s ===" % ("VICTORY!" if vic else "DEFEAT / BREACH!")
	vbox.add_child(_lbl_result_headline)

	var cur_hp: int = snapshot.wall_hp
	var max_hp: int = snapshot.wall_max_hp
	var dmg_taken: int = int(res.get("fortress_damage_taken", 0))

	var dead_s: int = int(res.get("total_dead_soldiers", 0))
	var eq_lost: int = int(res.get("equipment_lost", 0))
	var eq_dmg: int = int(res.get("equipment_damaged", 0))
	var loot_gold: int = int(res.get("loot_gold", 0))
	var loot_core: int = int(res.get("loot_monster_core", 0))
	var loot_mat: int = int(res.get("loot_monster_material", 0))
	var exp_val: int = int(res.get("exp_per_hero", 0))

	_lbl_result_body = Label.new()
	_lbl_result_body.name = "LblResultBody"
	var body_lines: Array[String] = [
		"• Kerusakan Wall: %d (Sisa Wall HP: %d / %d)" % [dmg_taken, cur_hp, max_hp],
		"• Korban Serdadu: %d prajurit gugur permanen" % dead_s,
		"• Perlengkapan: %d hancur permanen | %d rusak berat (-40 dur)" % [eq_lost, eq_dmg],
		"• Hadiah: +%d Gold | +%d Core | +%d Material | +%d EXP per Hero" % [loot_gold, loot_core, loot_mat, exp_val]
	]

	var cores_cls: Dictionary = res.get("monster_cores_by_class", {}) if res.get("monster_cores_by_class", null) is Dictionary else {}
	var core_parts: Array[String] = []
	var b_core: int = int(cores_cls.get("BASIC_MONSTER_CORE", 0))
	var e_core: int = int(cores_cls.get("ELITE_MONSTER_CORE", 0))
	var boss_core: int = int(cores_cls.get("BOSS_MONSTER_CORE", 0))
	if b_core > 0:
		core_parts.append("Basic Monster Core +%d" % b_core)
	if e_core > 0:
		core_parts.append("Elite Monster Core +%d" % e_core)
	if boss_core > 0:
		core_parts.append("Boss Monster Core +%d" % boss_core)
	if not core_parts.is_empty():
		body_lines.append("• Monster Core Breakdown: %s" % " | ".join(core_parts))

	var mats_by_id: Dictionary = res.get("monster_materials_by_id", {}) if res.get("monster_materials_by_id", null) is Dictionary else {}
	if not mats_by_id.is_empty():
		var mat_keys: Array = mats_by_id.keys()
		mat_keys.sort()
		var mat_parts: Array[String] = []
		for mk in mat_keys:
			var m_qty: int = int(mats_by_id[mk])
			if m_qty > 0:
				mat_parts.append("%s +%d" % [str(mk), m_qty])
		if not mat_parts.is_empty():
			body_lines.append("• Monster Materials: %s" % " | ".join(mat_parts))

	_lbl_result_body.text = "\n".join(body_lines)
	vbox.add_child(_lbl_result_body)

	var hero_loss: bool = false
	for h in snapshot.heroes_data:
		if not bool(h.get("is_alive", true)):
			hero_loss = true
			break
	if hero_loss:
		var h_notice := Label.new()
		h_notice.name = "LblHeroPermadeathNotice"
		h_notice.text = "[HERO PERMADEATH: Hero yang gugur telah melepaskan seluruh perlengkapannya kembali ke gudang bersama.]"
		vbox.add_child(h_notice)

	var recovery_note := Label.new()
	recovery_note.text = "[INFO RECOVERY: Seluruh perlengkapan prajurit yang selamat telah dikembalikan ke gudang benteng. Penempatan serdadu bersifat sementara per gelombang.]"
	vbox.add_child(recovery_note)

	_btn_result_proceed = Button.new()
	_btn_result_proceed.name = "BtnProceedResult"
	_btn_result_proceed.text = ">> PROCEED (RECOVERY / NEXT WAVE) >>"
	_btn_result_proceed.custom_minimum_size = Vector2(200, 44)
	_btn_result_proceed.pressed.connect(func(): if controller: controller.proceed_from_result())
	vbox.add_child(_btn_result_proceed)


func _render_game_over_ui(snapshot: GameStateSnapshot) -> void:
	for child in _panel_stage_actions.get_children():
		_panel_stage_actions.remove_child(child)
		child.queue_free()
	_game_over_overlay = PanelContainer.new()
	_panel_stage_actions.add_child(_game_over_overlay, true)
	_game_over_overlay.name = "GameOverPanel"

	var vbox := VBoxContainer.new()
	_game_over_overlay.add_child(vbox)

	_lbl_game_over_headline = Label.new()
	_lbl_game_over_headline.name = "LblGameOverHeadline"
	_lbl_game_over_headline.text = "☠ GAME OVER — WALL BREACHED ☠"
	vbox.add_child(_lbl_game_over_headline)

	_lbl_game_over_body = Label.new()
	_lbl_game_over_body.name = "LblGameOverBody"
	_lbl_game_over_body.text = "Wall hancur total (HP 0). Pertahanan berakhir pada Wave %d." % snapshot.current_wave
	vbox.add_child(_lbl_game_over_body)

	_btn_game_over_restart = Button.new()
	_btn_game_over_restart.name = "BtnRestartSession"
	_btn_game_over_restart.text = "↺ RESTART SESSION"
	_btn_game_over_restart.custom_minimum_size = Vector2(180, 44)
	_btn_game_over_restart.pressed.connect(func(): if controller: controller.restart_session())
	vbox.add_child(_btn_game_over_restart)


# ==============================================================================
# PHASE 6F: TACTICAL BATTLE UI PUBLIC INSPECTION METHODS
# ==============================================================================

func get_zone_panel(zone_name: String) -> PanelContainer:
	return _zone_panels.get(zone_name, null)


func get_zone_status_text(zone_name: String) -> String:
	if _zone_status_labels.has(zone_name) and _zone_status_labels[zone_name] != null:
		return (_zone_status_labels[zone_name] as Label).text
	return ""


func get_zone_detail_text(zone_name: String) -> String:
	if _zone_detail_labels.has(zone_name) and _zone_detail_labels[zone_name] != null:
		return (_zone_detail_labels[zone_name] as Label).text
	return ""


func get_debug_tactical_zone_ids() -> Array[String]:
	return DEBUG_TACTICAL_ZONE_IDS.duplicate()


func get_debug_tactical_zone_panels() -> Dictionary:
	var result: Dictionary = {}
	for zid in DEBUG_TACTICAL_ZONE_IDS:
		if _zone_panels.has(zid):
			result[zid] = _zone_panels[zid]
	return result


func get_tactical_zone_debug_label(tz: int) -> String:
	return _tactical_zone_to_debug_zone_id(tz)


func get_debug_wall_hp_bar() -> ProgressBar:
	return _bar_debug_wall_hp


func get_battle_wall_hp_bar() -> ProgressBar:
	return _bar_battle_defense_line


func get_battlefield_container() -> Control:
	return _battlefield_panel


func get_command_button(cmd_name: String) -> Button:
	match cmd_name.strip_edges().to_upper():
		"ADVANCE":
			return _btn_cmd_advance
		"MOVE":
			return _btn_cmd_move
		"HOLD", "HOLD_POSITION", "HOLD POSITION":
			return _btn_cmd_hold
		"RETREAT":
			return _btn_cmd_retreat
		"PROTECT":
			return _btn_cmd_protect
		"FOCUS", "FOCUS_TARGET", "FOCUS TARGET":
			return _btn_cmd_focus
		"FOLLOW":
			return _btn_cmd_follow
		_:
			return null


func get_speed_button(speed_val: int) -> Button:
	match speed_val:
		1:
			return _btn_battle_speed_1x
		2:
			return _btn_battle_speed_2x
		4:
			return _btn_battle_speed_4x
		_:
			return null


func get_pause_button() -> Button:
	return _btn_battle_pause_resume


func get_command_feedback_text() -> String:
	if _lbl_cmd_feedback != null:
		return _lbl_cmd_feedback.text
	return ""


func get_battle_tick_display_text() -> String:
	if _lbl_battle_telemetry_header != null:
		return _lbl_battle_telemetry_header.text
	return ""


func get_fortress_status_text() -> String:
	if _lbl_fortress_battle_status != null:
		return _lbl_fortress_battle_status.text
	return ""


func get_casualties_display_text() -> String:
	if _lbl_casualties_summary != null:
		return _lbl_casualties_summary.text
	return ""


func get_party1_summary_text() -> String:
	if _lbl_party1_summary != null:
		return _lbl_party1_summary.text
	return ""


func get_result_title_text() -> String:
	if _lbl_result_headline != null:
		return _lbl_result_headline.text
	return ""


func get_game_over_title_text() -> String:
	if _lbl_game_over_headline != null:
		return _lbl_game_over_headline.text
	return ""


func is_battlefield_visible() -> bool:
	return _battlefield_panel != null and is_instance_valid(_battlefield_panel) and _battlefield_panel.get_parent() == _panel_stage_actions and _battlefield_panel.visible


func is_result_overlay_visible() -> bool:
	return _result_overlay != null and is_instance_valid(_result_overlay) and _result_overlay.get_parent() == _panel_stage_actions and _result_overlay.visible


func is_game_over_overlay_visible() -> bool:
	return _game_over_overlay != null and is_instance_valid(_game_over_overlay) and _game_over_overlay.get_parent() == _panel_stage_actions and _game_over_overlay.visible


# ==============================================================================
# WIREFRAME 6-ZONE NORTHERN BATTLEFIELD & DUMMY UNIT VISUALIZATION
# ==============================================================================

func _map_domain_zone_to_northern_zone(domain_zone: String, lane_hint: String = "CENTER") -> int:
	var z: String = domain_zone.strip_edges().to_upper()
	var l: String = lane_hint.strip_edges().to_upper()
	match z:
		"OUTER_FIELD":
			return 0 # North Enemy Approach Area (outside Zones 1..6)
		"ZONE_1", "LEFT_FLANK":
			return 1 # FRONT-L
		"ZONE_2", "CENTER_APPROACH":
			return 2 # FRONT-C
		"ZONE_3", "RIGHT_FLANK":
			return 3 # FRONT-R
		"ZONE_4":
			return 4 # REAR-L
		"ZONE_5", "GATE", "FORTRESS":
			return 5 # REAR-C
		"ZONE_6":
			return 6 # REAR-R
		"WALL":
			return 6 if l == "RIGHT" else 4
		_:
			return 5


func _format_enemy_dummy_badge(archetype: String, qty: int, is_boss: bool, lane: String, stage_tag: String) -> String:
	var arch: String = archetype.strip_edges().to_upper()
	var icon_name: String = ""
	match arch:
		"ENEMY.GOBLIN", "MINION", "GOBLIN", "GOBLIN_SWARM":
			icon_name = "👹 Goblin"
		"ENEMY.GOBLIN_WARLORD":
			icon_name = "👹 Gob.Warlord"
		"ENEMY.SKELETON":
			icon_name = "💀 Skeleton"
		"ENEMY.SKELETON_KNIGHT":
			icon_name = "💀 Skel.Knight"
		"ENEMY.ORC", "RAIDER", "ORC", "ORC_FRONTLINE":
			icon_name = "🪓 Orc"
		"ENEMY.ORC_BERSERKER":
			icon_name = "🪓 Orc Berserker"
		"ENEMY.GOLEM":
			icon_name = "🗿 Golem"
		"ENEMY.CRYSTAL_GOLEM":
			icon_name = "💎 Crystal Golem"
		"ENEMY.BAT":
			icon_name = "🦇 Bat"
		"ENEMY.BLOODWING_BAT":
			icon_name = "🦇 Bloodwing Bat"
		"BOSS.DULLAHAN":
			icon_name = "👑 Dullahan"
		"GOBLIN_ARCHER", "ARCHER_GOBLIN", "ARCHER_FOE":
			icon_name = "🏹 Gob.Archer"
		"BRUTE", "TROLL", "TROLL_TANK":
			icon_name = "🗿 Troll"
		"SIEGE", "SIEGE_MONSTER":
			icon_name = "🪵 Siege"
		"FLYER", "FLYING_ENEMY", "FLYING_BYPASS":
			icon_name = "🦇 Flyer"
		"BOSS":
			icon_name = "👑 Boss"
		_:
			icon_name = "👹 " + arch.capitalize()
	if is_boss and not ("👑" in icon_name):
		icon_name = "👑 " + icon_name
	return "%s x%d [%s·%s]" % [icon_name, qty, lane, stage_tag]


func _format_soldier_dummy_badge(role_name: String, qty: int, primary_eq: String = "", zone_idx: int = 0) -> String:
	var r: String = role_name.strip_edges().to_upper()
	var icon_name: String = ""
	match r:
		"SWORDSMAN":
			icon_name = "⚔ Swordsman"
		"SHIELD_INFANTRY":
			icon_name = "🛡 Shield"
		"SPEARMAN":
			icon_name = "🔱 Spearman"
		"ARCHER":
			icon_name = "🏹 Archer"
		"HEAVY_INFANTRY":
			icon_name = "🪖 Heavy"
		_:
			icon_name = "⚔ " + r.capitalize()
	var meta: String = ""
	if not primary_eq.is_empty() and zone_idx > 0:
		meta = " [%s·Z%d]" % [primary_eq, zone_idx]
	elif zone_idx > 0:
		meta = " [Z%d]" % zone_idx
	return "%s x%d%s" % [icon_name, qty, meta]


func _format_hero_dummy_badge(hero_name: String, role_name: String, is_alive: bool, zone_idx: int = 0) -> String:
	var r: String = role_name.strip_edges().to_upper()
	var icon_name: String = ""
	match r:
		"KNIGHT":
			icon_name = "⭐ Knight"
		"MAGE":
			icon_name = "🔮 Mage"
		"ARCHER":
			icon_name = "🎯 H.Archer"
		"PRIEST":
			icon_name = "✨ Priest"
		_:
			icon_name = "⭐ " + r.capitalize()
	var status_mark: String = "" if is_alive else " †"
	var z_mark: String = (" [P1·Z%d]" % zone_idx) if zone_idx > 0 else " [P1]"
	return "%s (%s)%s%s" % [icon_name, hero_name, z_mark, status_mark]


func _create_dummy_unit_chip(label_text: String, unit_category: String) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.name = "DummyUnit_" + unit_category
	match unit_category:
		"ENEMY":
			chip.self_modulate = Color(1.0, 0.55, 0.55, 1.0)
		"SOLDIER":
			chip.self_modulate = Color(0.60, 0.82, 1.0, 1.0)
		"HERO":
			chip.self_modulate = Color(1.0, 0.88, 0.45, 1.0)
	var lbl := Label.new()
	lbl.text = label_text
	chip.add_child(lbl)
	return chip


func _format_individual_monster_chip(rec: Dictionary) -> String:
	var d_name: String = str(rec.get("display_name", rec.get("monster_id", "Monster")))
	var e_id: String = str(rec.get("entity_id", ""))
	var short_id: String = e_id if e_id.length() <= 18 else ("..." + e_id.right(15))
	var cur_hp: int = int(rec.get("current_hp", 0))
	var max_hp: int = int(rec.get("max_hp", cur_hp))
	var lane_s: String = str(rec.get("lane", "CENTER"))
	var status_s: String = str(rec.get("lifecycle_status", "ACTIVE"))
	var is_boss: bool = bool(rec.get("is_boss", false))
	var prefix: String = "☠ BOSS " if is_boss else "👾 "
	return "%s%s [%s] HP %d/%d (%s · %s)" % [prefix, d_name, short_id, cur_hp, max_hp, lane_s, status_s]


func _update_northern_six_zone_battlefield(snapshot: GameStateSnapshot) -> void:
	# 1. Layer C: Update unified Wall HP bar on Battle page (canonical snapshot.wall_hp / snapshot.wall_max_hp)
	var max_hp: int = maxi(1, snapshot.wall_max_hp)
	var cur_hp: int = clampi(snapshot.wall_hp, 0, max_hp)
	if _bar_battle_defense_line != null:
		_bar_battle_defense_line.max_value = max_hp
		_bar_battle_defense_line.value = cur_hp
	if _lbl_battle_defense_line != null:
		_lbl_battle_defense_line.text = "════════ WALL · HP: %d / %d ════════" % [cur_hp, max_hp]

	if _northern_zone_unit_flows.is_empty():
		return

	# 2. Clear Layer A (Enemy Approach Area) & Layer B (6 Player Defensive Zones)
	for lane_id in ["LEFT", "CENTER", "RIGHT"]:
		var af: HFlowContainer = _enemy_approach_flows.get(lane_id, null)
		if af != null:
			for child in af.get_children():
				af.remove_child(child)
				child.queue_free()
		_enemy_approach_tags[lane_id] = []

	var zone_enemy_counts: Dictionary = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0}
	var zone_ally_counts: Dictionary = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0}
	for zi in range(1, 7):
		var flow: HFlowContainer = _northern_zone_unit_flows.get(zi, null)
		if flow != null:
			for child in flow.get_children():
				flow.remove_child(child)
				child.queue_free()
		_northern_zone_unit_tags[zi] = []

	# 3. Render Authoritative Individual Monster Entities (capped display list <= 512 + full-population summary counts):
	#    - tactical_zone == 0 (North Approach / PENDING_BOSS / QUEUED) -> Layer A
	#    - tactical_zone in 1..6 -> Layer B (strictly on entity's lane)
	if _is_individual_snapshot_active(snapshot):
		var approach_rendered_per_lane: Dictionary = {"LEFT": 0, "CENTER": 0, "RIGHT": 0}
		var approach_total_in_list_per_lane: Dictionary = {"LEFT": 0, "CENTER": 0, "RIGHT": 0}
		var zone_rendered: Dictionary = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0}

		for rec in snapshot.monster_entities_data:
			if not (rec is Dictionary):
				continue
			var l_status: String = str(rec.get("lifecycle_status", "DEAD"))
			if l_status == "DEAD" or not bool(rec.get("is_alive", false)):
				continue
			var lane_s: String = str(rec.get("lane", "CENTER")).strip_edges().to_upper()
			if not (lane_s in ["LEFT", "CENTER", "RIGHT"]):
				lane_s = "CENTER"
			var tz: int = int(rec.get("tactical_zone", 0))
			if tz < 0 or tz > 6:
				tz = 0
			var badge: String = _format_individual_monster_chip(rec as Dictionary)

			if tz == 0:
				approach_total_in_list_per_lane[lane_s] = int(approach_total_in_list_per_lane[lane_s]) + 1
				if int(approach_rendered_per_lane[lane_s]) < MAX_ZONE_INDIVIDUAL_CHIPS:
					var app_flow: HFlowContainer = _enemy_approach_flows.get(lane_s, null)
					if app_flow != null:
						app_flow.add_child(_create_dummy_unit_chip(badge, "ENEMY"))
					(_enemy_approach_tags[lane_s] as Array).append(badge)
					approach_rendered_per_lane[lane_s] = int(approach_rendered_per_lane[lane_s]) + 1
			else:
				zone_enemy_counts[tz] = int(zone_enemy_counts[tz]) + 1
				if int(zone_rendered[tz]) < MAX_ZONE_INDIVIDUAL_CHIPS:
					var flow: HFlowContainer = _northern_zone_unit_flows.get(tz, null)
					if flow != null:
						flow.add_child(_create_dummy_unit_chip(badge, "ENEMY"))
					(_northern_zone_unit_tags[tz] as Array).append(badge)
					zone_rendered[tz] = int(zone_rendered[tz]) + 1

		# Sinkronkan counter zona dengan populasi otoritatif penuh (tidak terpotong 512)
		var counts_z: Dictionary = snapshot.monster_entities_summary.get("counts_by_zone", {})
		for zi in range(1, 7):
			var auth_z_cnt: int = int(counts_z.get(zi, counts_z.get(str(zi), zone_enemy_counts[zi])))
			zone_enemy_counts[zi] = maxi(int(zone_enemy_counts[zi]), auth_z_cnt)
			var rem_z: int = int(zone_enemy_counts[zi]) - int(zone_rendered[zi])
			if rem_z > 0:
				var flow: HFlowContainer = _northern_zone_unit_flows.get(zi, null)
				var more_badge: String = "+%d more (%d total in Z%d)" % [rem_z, int(zone_enemy_counts[zi]), zi]
				if flow != null:
					flow.add_child(_create_dummy_unit_chip(more_badge, "ENEMY"))
				(_northern_zone_unit_tags[zi] as Array).append(more_badge)

		var counts_lane: Dictionary = snapshot.monster_entities_summary.get("counts_by_lane", {})
		for lane_id in ["LEFT", "CENTER", "RIGHT"]:
			var lane_in_zones: int = 0
			match lane_id:
				"LEFT":
					lane_in_zones = int(zone_enemy_counts[1]) + int(zone_enemy_counts[4])
				"CENTER":
					lane_in_zones = int(zone_enemy_counts[2]) + int(zone_enemy_counts[5])
				"RIGHT":
					lane_in_zones = int(zone_enemy_counts[3]) + int(zone_enemy_counts[6])
			var auth_lane_total: int = int(counts_lane.get(lane_id, approach_total_in_list_per_lane[lane_id]))
			var auth_approach_cnt: int = maxi(int(approach_total_in_list_per_lane[lane_id]), auth_lane_total - lane_in_zones)
			var rem_app: int = auth_approach_cnt - int(approach_rendered_per_lane[lane_id])
			if rem_app > 0:
				var af: HFlowContainer = _enemy_approach_flows.get(lane_id, null)
				var more_app: String = "+%d more (%d total in %s approach)" % [rem_app, auth_approach_cnt, lane_id]
				if af != null:
					af.add_child(_create_dummy_unit_chip(more_app, "ENEMY"))
				(_enemy_approach_tags[lane_id] as Array).append(more_app)
	else:
		# Fallback hanya untuk fixture legacy non-individual
		for eg in snapshot.enemy_groups_data:
			var q_eg: int = int(eg.get("quantity", eg.get("count", 0)))
			var hp_eg: int = int(eg.get("current_hp_pool", 0))
			if q_eg <= 0 or hp_eg <= 0:
				continue
			var dom_z: String = str(eg.get("current_zone", "OUTER_FIELD"))
			var lane_s: String = str(eg.get("lane", "CENTER")).strip_edges().to_upper()
			if not (lane_s in ["LEFT", "CENTER", "RIGHT"]):
				lane_s = "CENTER"
			var tz: int = _map_domain_zone_to_northern_zone(dom_z, lane_s)
			if eg.has("tactical_zone") and dom_z != "OUTER_FIELD":
				var raw_tz: int = int(eg.get("tactical_zone", tz))
				if raw_tz >= 1 and raw_tz <= 6 and _map_domain_zone_to_northern_zone(dom_z, lane_s) == raw_tz:
					tz = raw_tz
				elif dom_z == "WALL" and raw_tz in [4, 6]:
					tz = raw_tz
			var arch: String = str(eg.get("enemy_type", eg.get("archetype", "MINION")))
			var is_boss: bool = bool(eg.get("is_boss", false))
			var stage_tag: String = str(eg.get("approach_stage", "APPROACH" if tz == 0 else ("AT_WALL" if bool(eg.get("at_wall", false)) else "Z%d" % tz)))
			var badge: String = _format_enemy_dummy_badge(arch, q_eg, is_boss, lane_s, stage_tag)

			if tz == 0:
				var app_flow: HFlowContainer = _enemy_approach_flows.get(lane_s, null)
				if app_flow != null:
					app_flow.add_child(_create_dummy_unit_chip(badge, "ENEMY"))
				(_enemy_approach_tags[lane_s] as Array).append(badge)
			else:
				var flow: HFlowContainer = _northern_zone_unit_flows.get(tz, null)
				if flow != null:
					flow.add_child(_create_dummy_unit_chip(badge, "ENEMY"))
				(_northern_zone_unit_tags[tz] as Array).append(badge)
				zone_enemy_counts[tz] = int(zone_enemy_counts[tz]) + q_eg

	# Empty placeholder for Approach Lanes
	for lane_id in ["LEFT", "CENTER", "RIGHT"]:
		var af: HFlowContainer = _enemy_approach_flows.get(lane_id, null)
		if af != null and af.get_child_count() == 0:
			var emp := Label.new()
			emp.text = "(clear)"
			af.add_child(emp)

	# 4. Render Authoritative Party 1 Heroes as Dummy Units in their Defensive Zone (1..6)
	var p1_dom_zone: String = str(snapshot.battle_party_data.get("current_zone", "GATE"))
	var p1_zi: int = _map_domain_zone_to_northern_zone(p1_dom_zone, "CENTER")
	if snapshot.battle_party_data.has("tactical_zone"):
		var raw_p1_tz: int = int(snapshot.battle_party_data.get("tactical_zone", p1_zi))
		if raw_p1_tz >= 1 and raw_p1_tz <= 6:
			if p1_dom_zone == "WALL" and raw_p1_tz in [4, 6]:
				p1_zi = raw_p1_tz
			elif _map_domain_zone_to_northern_zone(p1_dom_zone, "CENTER") == raw_p1_tz:
				p1_zi = raw_p1_tz
	if p1_zi < 1 or p1_zi > 6:
		p1_zi = 5
	var p1_members: Array = snapshot.battle_party_data.get("member_hero_ids", [])
	for hid in p1_members:
		for hd in snapshot.heroes_data:
			if str(hd.get("hero_id", "")) == str(hid):
				var h_badge: String = _format_hero_dummy_badge(
					str(hd.get("hero_name", hid)),
					str(hd.get("role", "KNIGHT")),
					bool(hd.get("is_alive", true)),
					p1_zi
				)
				var flow: HFlowContainer = _northern_zone_unit_flows.get(p1_zi, null)
				if flow != null:
					flow.add_child(_create_dummy_unit_chip(h_badge, "HERO"))
				(_northern_zone_unit_tags[p1_zi] as Array).append(h_badge)
				zone_ally_counts[p1_zi] = int(zone_ally_counts[p1_zi]) + 1
				break

	# 5. Render Authoritative Soldier Deployments as Dummy Units in their Defensive Zones (1..6)
	for dep in snapshot.battle_deployments_data:
		var cnt: int = int(dep.get("count", 0))
		if cnt <= 0:
			continue
		var dep_dom_z: String = str(dep.get("current_zone", dep.get("zone", "GATE")))
		var d_zi: int = _map_domain_zone_to_northern_zone(dep_dom_z, "LEFT")
		if dep.has("tactical_zone"):
			var raw_d_tz: int = int(dep.get("tactical_zone", d_zi))
			if raw_d_tz >= 1 and raw_d_tz <= 6:
				if dep_dom_z == "WALL" and raw_d_tz in [4, 6]:
					d_zi = raw_d_tz
				elif _map_domain_zone_to_northern_zone(dep_dom_z, "LEFT") == raw_d_tz:
					d_zi = raw_d_tz
		if d_zi < 1 or d_zi > 6:
			d_zi = 5
		var role_str: String = str(dep.get("resolved_role", dep.get("role", "SWORDSMAN")))
		var prim_eq: String = str(dep.get("primary_weapon", ""))
		var s_badge: String = _format_soldier_dummy_badge(role_str, cnt, prim_eq, d_zi)
		var flow: HFlowContainer = _northern_zone_unit_flows.get(d_zi, null)
		if flow != null:
			flow.add_child(_create_dummy_unit_chip(s_badge, "SOLDIER"))
		(_northern_zone_unit_tags[d_zi] as Array).append(s_badge)
		zone_ally_counts[d_zi] = int(zone_ally_counts[d_zi]) + cnt

	# 6. Update Zone Headers & Empty Placeholder
	var zone_titles := {
		1: "ZONE 1 · FRONT-L",
		2: "ZONE 2 · FRONT-C",
		3: "ZONE 3 · FRONT-R",
		4: "ZONE 4 · REAR-L",
		5: "ZONE 5 · REAR-C",
		6: "ZONE 6 · REAR-R"
	}
	for zi in range(1, 7):
		var ec: int = int(zone_enemy_counts[zi])
		var ac: int = int(zone_ally_counts[zi])
		var st_tag: String = "[EMPTY]"
		if ec > 0 and ac > 0:
			st_tag = "[CONTESTED]"
		elif ec > 0:
			st_tag = "[ENEMY]"
		elif ac > 0:
			st_tag = "[FRIENDLY]"
		var hdr: Label = _northern_zone_headers.get(zi, null)
		if hdr != null:
			hdr.text = "%s %s" % [str(zone_titles[zi]), st_tag]
		var flow: HFlowContainer = _northern_zone_unit_flows.get(zi, null)
		if flow != null and flow.get_child_count() == 0:
			var empty_lbl := Label.new()
			empty_lbl.text = "(kosong)"
			flow.add_child(empty_lbl)


# ==============================================================================
# WIREFRAME UI PUBLIC INSPECTION HELPERS
# ==============================================================================

func get_sidebar_pages() -> Array[String]:
	return APPROVED_SIDEBAR_PAGES.duplicate()


func get_current_page() -> String:
	return _current_page_id


func get_page_container(page_id: String) -> Control:
	return _page_containers.get(page_id.strip_edges().to_upper(), null)


func get_sidebar_button(page_id: String) -> Button:
	return _sidebar_buttons.get(page_id.strip_edges().to_upper(), null)


func get_header_summary_text() -> String:
	var r: String = _lbl_header_resources.text if _lbl_header_resources != null else ""
	var p: String = _lbl_header_pop_wave.text if _lbl_header_pop_wave != null else ""
	var s: String = _lbl_state_badge.text if _lbl_state_badge != null else ""
	return "%s | %s | %s" % [r, p, s]


func get_page_render_count(page_id: String) -> int:
	return int(_page_render_counts.get(page_id.strip_edges().to_upper(), 0))


func is_page_dirty(page_id: String) -> bool:
	return bool(_dirty_pages.get(page_id.strip_edges().to_upper(), false))


func get_monster_entities_summary_text() -> String:
	return _lbl_monster_entities_summary.text if _lbl_monster_entities_summary != null else ""


func get_monster_truncation_notice_text() -> String:
	return _lbl_monster_truncation_notice.text if _lbl_monster_truncation_notice != null else ""


func get_entity_search_result_text() -> String:
	return _lbl_entity_search_result.text if _lbl_entity_search_result != null else ""


func get_benteng_wall_text() -> String:
	return _lbl_benteng_defense_line.text if _lbl_benteng_defense_line != null else ""


func get_benteng_defense_line_text() -> String:
	return get_benteng_wall_text()


func get_benteng_next_wave_text() -> String:
	return _lbl_benteng_next_wave.text if _lbl_benteng_next_wave != null else ""


func get_repair_wall_text() -> String:
	return _lbl_repair_defense_line.text if _lbl_repair_defense_line != null else ""


func get_repair_defense_line_text() -> String:
	return get_repair_wall_text()


func get_battle_wall_text() -> String:
	return _lbl_battle_defense_line.text if _lbl_battle_defense_line != null else ""


func get_battle_defense_line_text() -> String:
	return get_battle_wall_text()


func get_enemy_approach_container() -> Control:
	return _enemy_approach_panel


func get_prebattle_deployment_container() -> Control:
	return _prebattle_deployment_container


func get_approach_lane_units(lane_id: String) -> Array:
	var raw = _enemy_approach_tags.get(lane_id.strip_edges().to_upper(), [])
	return (raw as Array).duplicate() if raw is Array else []


func get_all_approach_units() -> Array:
	var out: Array = []
	for lane_id in ["LEFT", "CENTER", "RIGHT"]:
		out.append_array(get_approach_lane_units(lane_id))
	return out


func get_northern_zone_count() -> int:
	return _northern_zone_panels.size()


func get_northern_zone_panel(zone_index: int) -> PanelContainer:
	return _northern_zone_panels.get(zone_index, null)


func get_northern_zone_units(zone_index: int) -> Array:
	var raw = _northern_zone_unit_tags.get(zone_index, [])
	return (raw as Array).duplicate() if raw is Array else []


func get_next_day_button() -> Button:
	return _btn_next_day


func get_debug_day_wave_text() -> String:
	return _lbl_debug_day_wave.text if _lbl_debug_day_wave != null else ""


func get_debug_wave_telemetry_text() -> String:
	return _lbl_debug_wave_telemetry.text if _lbl_debug_wave_telemetry != null else ""


func get_debug_wall_text() -> String:
	return _lbl_wall_hp.text if _lbl_wall_hp != null else ""


func get_hero_daily_action_text() -> String:
	return _lbl_hero_daily_action.text if _lbl_hero_daily_action != null else ""


func get_recruit_soldier_button() -> Button:
	return _btn_recruit_soldier


func get_selected_recruit_qty() -> int:
	return _selected_recruit_qty



