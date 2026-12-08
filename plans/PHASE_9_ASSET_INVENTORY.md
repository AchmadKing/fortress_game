# Phase 9 — Prioritized Asset Inventory

> **Status**: `DRAFT / PENDING DEVELOPER REVIEW & APPROVAL`
> **Phase 9 Gate**: **Phase 9 — Visual / UI / Pixel Art Integration tetap `LOCKED / NOT STARTED`**. Dokumen ini adalah daftar inventaris aset untuk produksi manual oleh developer; **tidak ada file gambar/sprite yang dibuat pada Phase 9A**.
> **Acuan Teknis**: `plans/PHASE_9A_VISUAL_FOUNDATION.md` (Modern Pixel Art, **Camera B — Vertical-Centered Isometric** `64 × 32` tiles [FINAL]; rekomendasi awal base UI `1280 × 720` + world `Camera2D zoom 2×` = `640 × 360` efektif [**BELUM DIVALIDASI DI GODOT**]).

---

## Definisi Prioritas

- **`P0` (Visual Vertical Slice — Wajib Pertama)**: Aset minimum yang dibutuhkan untuk memvalidasi prototipe visual **Camera B — Vertical-Centered Isometric** pertama (1 Wall intact + gatehouse motif yang merupakan bagian dari Wall yang sama, 1 isometric battlefield, 6 zona pertahanan terlihat menggunakan ulang 2 aset overlay bersama, 1 Soldier, 1 Hero `Aldric`, 1 Basic Enemy `Goblin`, animasi `idle` & `walk`, serta dasar UI/shadow — total tepat **16 item P0**).
- **`P1` (Full Visual Integration)**: Seluruh aset gameplay inti yang dibutuhkan agar semua konten Phase 8 (6 Hero, 5 Basic, 5 Elite, 1 Boss `Dullahan`, seluruh UI 9 halaman, 5 Resource + 3 Core + 11 Material, Equipment aktif, serta VFX tempur utama) tampil lengkap tanpa placeholder teks.
- **`P2` (Polish & Optional Decoration)**: Variasi dekorasi lingkungan, varian sprite serdadu per equipment, equipment hero-only masa depan, efek sekunder, dan pemolesan visual tambahan.

---

## Ringkasan Jumlah Aset per Kategori & Prioritas

| Kategori | `P0` (Vertical Slice) | `P1` (Full Integration) | `P2` (Polish / Optional) | Total Item |
| :--- | :---: | :---: | :---: | :---: |
| **A. Environment** | 6 | 6 | 7 | **19** |
| **B. UI** | 6 | 42 | 5 | **53** |
| **C. Characters** | 3 | 22 | 5 | **30** |
| **D. Equipment** | 0 | 7 | 6 | **13** |
| **E. Effects** | 1 | 18 | 6 | **25** |
| **TOTAL** | **16** | **95** | **29** | **140** |

*Catatan: Entitas karakter `P0` (`soldier_swordsman`, `hero.aldric`, `enemy.goblin`) masuk `P0` dengan set animasi awal (`idle`, `walk`), lalu animasi tempur lengkapnya (`attack`, `hit`, `death`, `skill`) dilengkapi pada tahap `P1`.*

---

## A. Environment

| Asset Name | Category | Priority | Recommended Dimensions | Required Animations | Export Format | Intended Godot Usage | Dependencies on Other Assets |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- | :--- |
| `tileset_fortress_ground_iso64x32` | Environment / Ground Tiles | **P0** | `64 × 32` px per tile (sheet 4–6 variasi tanah/rumput/batu) | Static | PNG-32 RGBA (lossless) | `TileMapLayer` (`TerrainLayer`) untuk papan 6 zona pertahanan (`Zone 1..6`, 3 lanes × 2 depth rows, Camera B) | None (dasar grid isometrik) |
| `tileset_approach_north_iso64x32` | Environment / Battlefield Terrain | **P0** | `64 × 32` px per tile (sheet 3–4 variasi jalur utara) | Static | PNG-32 RGBA (lossless) | `TileMapLayer` untuk Northern Enemy Approach Area di atas-tengah (`OUTER_FIELD`, `LEFT / CENTER / RIGHT`) | `tileset_fortress_ground_iso64x32` (keselarasan tepi & palet) |
| `overlay_zone_border_iso` | Environment / Zone Markers | **P0** | `128 × 64` px (kandidat `2 × 2` tile diamond) | Static (modulate warna) | PNG-32 RGBA (lossless) | **1 aset bersama** yang di-instance di `ZoneOverlayLayer` untuk menampilkan batas halus ke-6 zona logis (`Zone 1..6`, bukan 6 file terpisah) | `tileset_fortress_ground_iso64x32` |
| `overlay_zone_selected_iso` | Environment / Zone Markers | **P0** | `128 × 64` px (kandidat `2 × 2` tile diamond) | Static atau 2-frame pulse (4 FPS) | PNG-32 RGBA (lossless) | **1 aset bersama** untuk highlight zona aktif mana pun saat deploy Party 1 / Soldier atau target perintah `MOVE` | `overlay_zone_border_iso` |
| `wall_segment_intact` | Environment / Wall | **P0** | `64 × 64` px (footprint `64 × 32`, parapet +32 px) | Static | PNG-32 RGBA (lossless) | `Sprite2D` / `TileMapLayer` di `EntitiesLayer` (garis Wall bawah-tengah utuh `>60%` HP; `Damaged`/`Critical` di P1) | `tileset_fortress_ground_iso64x32` |
| `wall_gatehouse_intact` | Environment / Wall | **P0** | `128 × 96` px (footprint 2 tile) | Static | PNG-32 RGBA (lossless) | Motif gerbang tengah (`CENTER` lane, bawah-tengah) bagian dari ONE Unified Wall (`Intact` di P0; `Damaged`/`Critical` di P1) | `wall_segment_intact` |
| `wall_segment_damaged` | Environment / Wall | **P1** | `64 × 64` px | Static | PNG-32 RGBA (lossless) | Swap visual Wall saat HP `25%–60%` | `wall_segment_intact` |
| `wall_segment_critical` | Environment / Wall | **P1** | `64 × 64` px | Static | PNG-32 RGBA (lossless) | Swap visual Wall saat HP `<25%` (retak berat & batu runtuh) | `wall_segment_damaged` |
| `wall_gatehouse_damaged` | Environment / Wall | **P1** | `128 × 96` px | Static | PNG-32 RGBA (lossless) | Swap visual gerbang tengah Wall saat HP `25%–60%` | `wall_gatehouse_intact` |
| `wall_gatehouse_critical` | Environment / Wall | **P1** | `128 × 96` px | Static | PNG-32 RGBA (lossless) | Swap visual gerbang tengah Wall saat HP `<25%` | `wall_gatehouse_damaged` |
| `overlay_approach_arrow_iso` | Environment / Lane Indicator | **P1** | `32 × 16` px | 2–4 frame pulse (6 FPS) | PNG-32 RGBA (lossless) | Penanda arah kedatangan musuh `NORTH → SOUTH` pada 3 lane (`LEFT / CENTER / RIGHT`) | `tileset_approach_north_iso64x32` |
| `bg_battlefield_perimeter` | Environment / Background | **P1** | `640 × 360` px (atau tileable border backdrop) | Static | PNG-32 RGBA (lossless) | Latar luar perimeter untuk layar mobile `16:9` (`1280×720`), `19.5:9` (`1560×720`), dan `20:9` (`1600×720`) tanpa ruang kosong | `tileset_fortress_ground_iso64x32` |
| `wall_corner_buttress` | Environment / Wall | **P2** | `64 × 64` px | Static | PNG-32 RGBA (lossless) | Penutup ujung kiri/kanan tembok selatan (di luar lane `LEFT` & `RIGHT`) | `wall_segment_intact` |
| `overlay_zone_combat_alert` | Environment / Zone Markers | **P2** | `128 × 64` px | 2-frame pulse (6 FPS) | PNG-32 RGBA (lossless) | Indikator halus saat zona sedang terlibat pertempuran aktif | `overlay_zone_border_iso` |
| `prop_wall_brazier` | Environment / Decoration | **P2** | `32 × 32` px | `idle` 4 frame (8 FPS, nyala api) | PNG-32 RGBA horizontal strip | Dekorasi obor menyala di sisi Wall / Gatehouse | `wall_segment_intact` |
| `prop_fortress_banner` | Environment / Decoration | **P2** | `32 × 48` px | `idle` 4 frame (6 FPS, berkibar) | PNG-32 RGBA horizontal strip | Panji benteng di parapet Wall | `wall_segment_intact` |
| `prop_rocks_debris_sheet` | Environment / Decoration | **P2** | `32 × 32` px per prop (4 variasi) | Static | PNG-32 RGBA (lossless) | Batu & reruntuhan kecil di pinggir North Approach (di luar jalur unit) | `tileset_approach_north_iso64x32` |
| `prop_perimeter_trees_sheet` | Environment / Decoration | **P2** | `48 × 64` px per pohon (2–3 variasi) | Static | PNG-32 RGBA (lossless) | Hutan pinggiran kiri/kanan/utara papan medan tempur | `bg_battlefield_perimeter` |
| `prop_fortress_courtyard_hint` | Environment / Background | **P2** | `128 × 64` px | Static | PNG-32 RGBA (lossless) | Siluet atap/halaman belakang Wall di sisi selatan terjauh (murni dekoratif) | `wall_segment_intact` |

---

## B. UI

### B.1 Panels, Buttons, Sidebar, Tabs & Tooltips

| Asset Name | Category | Priority | Recommended Dimensions | Required Animations | Export Format | Intended Godot Usage | Dependencies on Other Assets |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- | :--- |
| `ui_panel_primary_9slice` | UI / Panels | **P0** | `48 × 48` px (margin 9-slice `12 px`) | Static | PNG-32 RGBA (lossless) | `StyleBoxTexture` panel utama manajemen & battle HUD | None |
| `ui_btn_primary_states` | UI / Buttons | **P0** | `48 × 24` px × 4 state (`normal`, `hover`, `pressed`, `disabled`) | Static (4 file/region) | PNG-32 RGBA (lossless) | `StyleBoxTexture` tombol aksi utama (`≥ 44×44` px di layar `1280×720`) | `ui_panel_primary_9slice` |
| `ui_bar_wall_hp` | UI / Progress Bars | **P0** | Frame `64 × 16` px + Fill `60 × 10` px (9-slice horizontal) | Static | PNG-32 RGBA (lossless) | ONE Unified Wall HP bar pada `Benteng`, `Perbaikan Benteng`, dan `Battle` | `ui_panel_primary_9slice` |
| `ui_panel_card_9slice` | UI / Panels | **P1** | `32 × 32` px (margin `8 px`) | Static | PNG-32 RGBA (lossless) | Kartu sub-konten (Hero card, Market slot, Next Wave card, Blacksmith slot) | `ui_panel_primary_9slice` |
| `ui_panel_modal_9slice` | UI / Panels | **P1** | `48 × 48` px (margin `12 px`) | Static | PNG-32 RGBA (lossless) | Modal `[VIEW BATTLE LOG]`, overlay `RESULT`, dan overlay `GAME_OVER` | `ui_panel_primary_9slice` |
| `ui_header_bar_9slice` | UI / Panels | **P1** | `48 × 24` px (margin `8 px`) | Static | PNG-32 RGBA (lossless) | Latar Global Header (Resources, Pop, Day/Wave, `[NEXT DAY]`) | `ui_panel_primary_9slice` |
| `ui_sidebar_frame_9slice` | UI / Sidebar | **P1** | `48 × 48` px (margin `10 px`) | Static | PNG-32 RGBA (lossless) | Latar Left Sidebar (9 halaman disetujui) | `ui_panel_primary_9slice` |
| `ui_btn_sidebar_states` | UI / Sidebar | **P1** | `48 × 24` px × 3 state (`normal`, `active`, `disabled`) | Static | PNG-32 RGBA (lossless) | Tombol navigasi 9 halaman di sidebar (`custom_minimum_size ≥ 164×44`) | `ui_sidebar_frame_9slice` |
| `ui_btn_danger_states` | UI / Buttons | **P1** | `48 × 24` px × 3 state (`normal`, `pressed`, `disabled`) | Static | PNG-32 RGBA (lossless) | Tombol kritis (`Cancel`, `Retreat`, `Reset`, `Start Battle`) | `ui_btn_primary_states` |
| `ui_tab_states` | UI / Tabs | **P1** | `32 × 16` px × 2 state (`active`, `inactive`) | Static | PNG-32 RGBA (lossless) | Sub-tab di dalam halaman (`Hero`, `Market Buy/Sell`, `Pasukan`) | `ui_panel_card_9slice` |
| `ui_tooltip_9slice` | UI / Tooltips | **P1** | `32 × 32` px (margin `8 px`) | Static | PNG-32 RGBA (lossless) | Tooltip stat hero, equipment restriction, dan elite trait info | `ui_panel_card_9slice` |
| `ui_bar_unit_hp_micro` | UI / Progress Bars | **P1** | `24 × 4` px (frame + fill) | Static | PNG-32 RGBA (lossless) | Bar HP mikro di atas grup unit & Boss pada `BattlefieldIsoView` | None |
| `ui_bar_stat_generic` | UI / Progress Bars | **P1** | Frame `48 × 12` px + Fill (EXP/Morale/Fatigue) | Static | PNG-32 RGBA (lossless) | Progress bar Hero EXP, Worker Morale, Hero Fatigue di panel UI | `ui_bar_wall_hp` |
| `ui_banner_victory` | UI / Battle Result | **P2** | `160 × 40` px | Static | PNG-32 RGBA (lossless) | Header artistik overlay `RESULT` (Victory) | `ui_panel_modal_9slice` |
| `ui_banner_defeat` | UI / Battle Result | **P2** | `160 × 40` px | Static | PNG-32 RGBA (lossless) | Header artistik overlay `RESULT` (Defeat) & `GAME_OVER` | `ui_panel_modal_9slice` |
| `ui_scroll_grabber_9slice` | UI / Controls | **P2** | `12 × 24` px | Static | PNG-32 RGBA (lossless) | Scrollbar styling untuk daftar panjang (`Hero`, `Battle Log`, `Market`) | `ui_panel_primary_9slice` |

### B.2 Sidebar Page Icons (9 Approved Pages)

| Asset Name | Category | Priority | Recommended Dimensions | Required Animations | Export Format | Intended Godot Usage | Dependencies on Other Assets |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- | :--- |
| `ico_nav_benteng` | UI / Sidebar Icon | **P1** | `16 × 16` px *(render `32×32`)* | Static | PNG-32 RGBA (lossless) | Ikon sidebar `BENTENG` (menggantikan emoji) | `ui_btn_sidebar_states` |
| `ico_nav_rakyat` | UI / Sidebar Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | Ikon sidebar `RAKYAT` | `ui_btn_sidebar_states` |
| `ico_nav_pasukan` | UI / Sidebar Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | Ikon sidebar `PASUKAN` | `ui_btn_sidebar_states` |
| `ico_nav_hero` | UI / Sidebar Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | Ikon sidebar `HERO` | `ui_btn_sidebar_states` |
| `ico_nav_blacksmith` | UI / Sidebar Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | Ikon sidebar `BLACKSMITH` | `ui_btn_sidebar_states` |
| `ico_nav_market` | UI / Sidebar Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | Ikon sidebar `MARKET` | `ui_btn_sidebar_states` |
| `ico_nav_perbaikan` | UI / Sidebar Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | Ikon sidebar `PERBAIKAN BENTENG` | `ui_btn_sidebar_states` |
| `ico_nav_battle` | UI / Sidebar Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | Ikon sidebar `BATTLE` | `ui_btn_sidebar_states` |
| `ico_nav_debug` | UI / Sidebar Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | Ikon sidebar `DEBUG` | `ui_btn_sidebar_states` |

### B.3 Resource, Monster Core & Monster Material Icons

| Asset Name | Category | Priority | Recommended Dimensions | Required Animations | Export Format | Intended Godot Usage | Dependencies on Other Assets |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- | :--- |
| `ico_res_gold` | UI / Resource Icon | **P0** | `16 × 16` px *(render `32×32`)* | Static | PNG-32 RGBA (lossless) | Header Gold, Market, Blacksmith, Repair, Recruitment | None |
| `ico_res_basic_material` | UI / Resource Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | Header & Market `BASIC_MATERIAL` | `ico_res_gold` (keselarasan gaya) |
| `ico_res_rare_material` | UI / Resource Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | Header, Market & Ascension `RARE_MATERIAL` | `ico_res_basic_material` |
| `ico_core_basic` | UI / Resource Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `BASIC_MONSTER_CORE` (Battle Result, Ledger, Market) | `ico_res_gold` |
| `ico_core_elite` | UI / Resource Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `ELITE_MONSTER_CORE` (Battle Result, Ledger) | `ico_core_basic` |
| `ico_core_boss` | UI / Resource Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `BOSS_MONSTER_CORE` (`Dullahan` drop, Battle Result) | `ico_core_elite` |
| `ico_mat_generic` | UI / Resource Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | Ikon agregat `MONSTER_MATERIAL` di Global Header | `ico_res_basic_material` |
| `ico_mat_goblin_ear` | UI / Material Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `material.goblin_ear` di Battle Result & Blacksmith | `ico_mat_generic` |
| `ico_mat_skeleton_bone` | UI / Material Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `material.skeleton_bone` di Battle Result & Blacksmith | `ico_mat_generic` |
| `ico_mat_orc_fang` | UI / Material Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `material.orc_fang` di Battle Result & Blacksmith | `ico_mat_generic` |
| `ico_mat_golem_stone` | UI / Material Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `material.golem_stone` di Battle Result & Blacksmith | `ico_mat_generic` |
| `ico_mat_bat_wing` | UI / Material Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `material.bat_wing` di Battle Result & Blacksmith | `ico_mat_generic` |
| `ico_mat_goblin_warlord_crest` | UI / Material Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `material.goblin_warlord_crest` | `ico_mat_goblin_ear` |
| `ico_mat_skeleton_knight_plate` | UI / Material Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `material.skeleton_knight_plate` | `ico_mat_skeleton_bone` |
| `ico_mat_orc_berserker_tusk` | UI / Material Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `material.orc_berserker_tusk` | `ico_mat_orc_fang` |
| `ico_mat_crystal_golem_shard` | UI / Material Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `material.crystal_golem_shard` | `ico_mat_golem_stone` |
| `ico_mat_bloodwing_fang` | UI / Material Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `material.bloodwing_fang` | `ico_mat_bat_wing` |
| `ico_mat_dullahan_reins` | UI / Material Icon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `material.dullahan_reins` (Boss drop) | `ico_mat_skeleton_knight_plate` |

### B.4 Status Indicators & Battle Interface Elements

| Asset Name | Category | Priority | Recommended Dimensions | Required Animations | Export Format | Intended Godot Usage | Dependencies on Other Assets |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- | :--- |
| `ico_battle_tempo_sheet` | UI / Battle Controls | **P0** | `16 × 16` px × 6 (`pause`, `play_1x`, `2x`, `4x`, `step`, `resolve`) | Static | PNG-32 RGBA (lossless) | Top bar kontrol tempo di layar `BATTLE` | `ui_btn_primary_states` |
| `ico_cmd_sheet` | UI / Battle Controls | **P0** | `16 × 16` px × 7 (`advance`, `move`, `hold`, `retreat`, `protect`, `focus`, `follow`) | Static | PNG-32 RGBA (lossless) | Panel 7 perintah komandan di layar `BATTLE` | `ui_btn_primary_states` |
| `ico_status_pop_roles_sheet` | UI / Status Indicators | **P1** | `16 × 16` px × 4 (`civilian`, `worker`, `soldier`, `mercenary`) | Static | PNG-32 RGBA (lossless) | Global Header & halaman `RAKYAT` / `BENTENG` | None |
| `ico_status_hero_roles_sheet` | UI / Status Indicators | **P1** | `16 × 16` px × 4 (`knight`, `archer`, `mage`, `priest`) | Static | PNG-32 RGBA (lossless) | Badge peran di Hero Roster, Recruitment & Party 1 | None |
| `ico_status_stars_sheet` | UI / Status Indicators | **P1** | `12 × 12` px × 2 (`star_filled`, `star_potential_empty`) | Static | PNG-32 RGBA (lossless) | Tampilan `current_star / potential_star` (`3/5`, `3/4`) | None |
| `ico_status_alerts_sheet` | UI / Status Indicators | **P1** | `16 × 16` px × 4 (`deficit`, `battle_lock`, `wave_arriving`, `boss_warning`) | Static | PNG-32 RGBA (lossless) | Tag `[DEFICIT]`, indikator Battle Lock, warning Boss Wave kelipatan 10 | None |
| `ico_status_daily_action_sheet` | UI / Status Indicators | **P1** | `16 × 16` px × 3 (`ready`, `trained`, `rested`) | Static | PNG-32 RGBA (lossless) | Indikator aksi harian 1×/hari pada halaman `HERO` | None |
| `ico_status_enemy_class_sheet` | UI / Battle Indicators | **P1** | `16 × 16` px × 3 (`basic`, `elite_crown`, `boss_skull`) | Static | PNG-32 RGBA (lossless) | Badge kelas monster di Wave Preview, Battle Header & Focus Target | None |
| `ico_status_traits_sheet` | UI / Battle Indicators | **P2** | `16 × 16` px × 6 (`berserker_aura`, `undead_revive`, `berserk`, `crystal_armor`, `blood_drain`, `skeleton_aura`) | Static | PNG-32 RGBA (lossless) | Badge status trait Elite/Boss pada inspeksi/battle HUD | `ico_status_enemy_class_sheet` |
| `ui_zone_pill_buttons` | UI / Battle Controls | **P2** | `32 × 20` px × 2 state (`normal`, `active`) | Static | PNG-32 RGBA (lossless) | Styling tombol cepat `→ Z1` s/d `→ Z6` pada layar `BATTLE` | `ui_btn_primary_states` |

---

## C. Characters

### C.1 Soldier (Aggregate Unit Representation)

| Asset Name | Category | Priority | Recommended Dimensions | Required Animations | Export Format | Intended Godot Usage | Dependencies on Other Assets |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- | :--- |
| `spr_soldier_swordsman` | Characters / Soldier | **P0** *(idle/walk)* → **P1** *(combat)* | `32 × 32` px per frame | P0: `idle` (4f), `walk` (4f)<br>P1: `attack` (4f), `hit` (2f), `death` (4f) | PNG-32 RGBA horizontal strip per animasi | `AnimatedSprite2D` (`anim_soldier_swordsman.tres`) representasi utama regu prajurit | `vfx_unit_shadow` |
| `spr_soldier_shield_infantry` | Characters / Soldier Variant | **P2** | `32 × 32` px per frame | `idle` (4f), `walk` (4f), `attack` (4f), `hit` (2f), `death` (4f) | PNG-32 RGBA horizontal strip | Varian visual regu `SHIELD_INFANTRY` (Sword+Shield) | `spr_soldier_swordsman` |
| `spr_soldier_spearman` | Characters / Soldier Variant | **P2** | `32 × 32` px per frame | `idle` (4f), `walk` (4f), `attack` (4f), `hit` (2f), `death` (4f) | PNG-32 RGBA horizontal strip | Varian visual regu `SPEARMAN` | `spr_soldier_swordsman` |
| `spr_soldier_archer` | Characters / Soldier Variant | **P2** | `32 × 32` px per frame | `idle` (4f), `walk` (4f), `attack` (4f), `hit` (2f), `death` (4f) | PNG-32 RGBA horizontal strip | Varian visual regu `ARCHER` | `spr_soldier_swordsman`, `vfx_proj_arrow` |
| `spr_soldier_heavy_infantry` | Characters / Soldier Variant | **P2** | `32 × 32` px per frame | `idle` (4f), `walk` (4f), `attack` (4f), `hit` (2f), `death` (4f) | PNG-32 RGBA horizontal strip | Varian visual regu `HEAVY_INFANTRY` (Heavy Armor) | `spr_soldier_swordsman` |

### C.2 Six Final Heroes (`Phase8CHeroCatalog`)

| Asset Name | Category | Priority | Recommended Dimensions | Required Animations | Export Format | Intended Godot Usage | Dependencies on Other Assets |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- | :--- |
| `spr_hero_aldric` (`hero.aldric` — Iron Warden, Knight/Tank) | Characters / Hero | **P0** *(idle/walk)* → **P1** *(combat)* | `32 × 32` px *(atau `48 × 48`)* | P0: `idle` (4f), `walk` (6f)<br>P1: `attack` (5f), `skill` (`Iron Wall`, 5f), `hit` (2f), `death` (5f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` (`anim_hero_aldric.tres`) di Party 1 `BattlefieldIsoView` | `vfx_unit_shadow`, `vfx_skill_iron_wall` |
| `spr_hero_kael` (`hero.kael` — Crimson Vanguard, Knight/Bruiser) | Characters / Hero | **P1** | `32 × 32` px *(atau `48 × 48`)* | `idle` (4f), `walk` (6f), `attack` (5f), `skill` (`Vanguard Strike`, 5f), `hit` (2f), `death` (5f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` (`anim_hero_kael.tres`) | `vfx_unit_shadow`, `vfx_atk_heavy_slash` |
| `spr_hero_lyra` (`hero.lyra` — Windrunner, Archer/DPS) | Characters / Hero | **P1** | `32 × 32` px | `idle` (4f), `walk` (6f), `attack` (5f), `skill` (`Precise Shot`, 5f), `hit` (2f), `death` (5f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` (`anim_hero_lyra.tres`) | `vfx_unit_shadow`, `vfx_proj_arrow` |
| `spr_hero_elyndra` (`hero.elyndra` — Arcane Sage, Mage/AoE) | Characters / Hero | **P1** | `32 × 32` px | `idle` (4f), `walk` (6f), `attack` (5f), `skill` (`Arcane Burst`, 5f), `hit` (2f), `death` (5f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` (`anim_hero_elyndra.tres`) | `vfx_unit_shadow`, `vfx_proj_arcane_bolt`, `vfx_skill_arcane_burst` |
| `spr_hero_seraphine` (`hero.seraphine` — Dawn Priest, Priest/Support) | Characters / Hero | **P1** | `32 × 32` px | `idle` (4f), `walk` (6f), `attack` (4f), `skill` (`Dawn Heal`, 5f), `hit` (2f), `death` (5f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` (`anim_hero_seraphine.tres`) | `vfx_unit_shadow`, `vfx_proj_holy_bolt`, `vfx_heal_dawn` |
| `spr_hero_riven` (`hero.riven` — Shadow Hunter, Archer/Burst) | Characters / Hero | **P1** | `32 × 32` px | `idle` (4f), `walk` (6f), `attack` (5f), `skill` (`Shadow Mark`, 5f), `hit` (2f), `death` (5f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` (`anim_hero_riven.tres`) | `vfx_unit_shadow`, `vfx_proj_shadow_arrow`, `vfx_skill_shadow_mark` |
| `por_hero_aldric` | Characters / Hero Portrait | **P1** | `48 × 48` px | Static | PNG-32 RGBA (lossless) | `TextureRect` di Hero Roster, Hero Detail, Recruitment, Party 1 bar | `spr_hero_aldric` (konsistensi desain) |
| `por_hero_kael` | Characters / Hero Portrait | **P1** | `48 × 48` px | Static | PNG-32 RGBA (lossless) | `TextureRect` UI Hero | `spr_hero_kael` |
| `por_hero_lyra` | Characters / Hero Portrait | **P1** | `48 × 48` px | Static | PNG-32 RGBA (lossless) | `TextureRect` UI Hero | `spr_hero_lyra` |
| `por_hero_elyndra` | Characters / Hero Portrait | **P1** | `48 × 48` px | Static | PNG-32 RGBA (lossless) | `TextureRect` UI Hero | `spr_hero_elyndra` |
| `por_hero_seraphine` | Characters / Hero Portrait | **P1** | `48 × 48` px | Static | PNG-32 RGBA (lossless) | `TextureRect` UI Hero | `spr_hero_seraphine` |
| `por_hero_riven` | Characters / Hero Portrait | **P1** | `48 × 48` px | Static | PNG-32 RGBA (lossless) | `TextureRect` UI Hero | `spr_hero_riven` |

### C.3 Five Basic Enemies (`Phase8BMonsterCatalog`)

| Asset Name | Category | Priority | Recommended Dimensions | Required Animations | Export Format | Intended Godot Usage | Dependencies on Other Assets |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- | :--- |
| `spr_enemy_goblin` (`enemy.goblin`) | Characters / Basic Enemy | **P0** *(idle/walk)* → **P1** *(combat)* | `32 × 32` px | P0: `idle` (4f), `walk` (4f)<br>P1: `attack` (4f), `hit` (2f), `death` (4f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` (`anim_enemy_goblin.tres`) | `vfx_unit_shadow` |
| `spr_enemy_skeleton` (`enemy.skeleton`) | Characters / Basic Enemy | **P1** | `32 × 32` px | `idle` (4f), `walk` (4f), `attack` (4f), `hit` (2f), `death` (5f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` (`anim_enemy_skeleton.tres`) | `vfx_unit_shadow`, `vfx_death_undead` |
| `spr_enemy_orc` (`enemy.orc`) | Characters / Basic Enemy | **P1** | `32 × 32` px | `idle` (4f), `walk` (4f), `attack` (5f), `hit` (2f), `death` (5f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` (`anim_enemy_orc.tres`) | `vfx_unit_shadow` |
| `spr_enemy_golem` (`enemy.golem`) | Characters / Basic Enemy | **P1** | `48 × 48` px | `idle` (4f), `walk` (4f), `attack` (5f), `hit` (2f), `death` (5f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` (`anim_enemy_golem.tres`) | `vfx_unit_shadow`, `vfx_atk_crush_impact` |
| `spr_enemy_bat` (`enemy.bat`, Air) | Characters / Basic Enemy | **P1** | `32 × 32` px | `idle` (4f, kepak sayap), `walk` (4f, terbang), `attack` (4f), `hit` (2f), `death` (4f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` di `AirEntitiesLayer` (hover offset di atas bayangan tanah) | `vfx_unit_shadow` |

### C.4 Five Elite Enemies (`Phase8BMonsterCatalog`)

| Asset Name | Category | Priority | Recommended Dimensions | Required Animations | Export Format | Intended Godot Usage | Dependencies on Other Assets |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- | :--- |
| `spr_enemy_goblin_warlord` (`enemy.goblin_warlord`) | Characters / Elite Enemy | **P1** | `48 × 48` px | `idle` (4f), `walk` (4f), `attack` (5f), `hit` (2f), `death` (5f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` + overlay `vfx_aura_berserker` | `spr_enemy_goblin`, `vfx_aura_berserker` |
| `spr_enemy_skeleton_knight` (`enemy.skeleton_knight`) | Characters / Elite Enemy | **P1** | `48 × 48` px | `idle` (4f), `walk` (4f), `attack` (5f), `hit` (2f), `death` (5f), `revive` (5f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` (mendukung `UNDEAD_REVIVE` 2×) | `spr_enemy_skeleton`, `vfx_revive_undead` |
| `spr_enemy_orc_berserker` (`enemy.orc_berserker`) | Characters / Elite Enemy | **P1** | `48 × 48` px | `idle` (4f), `walk` (4f), `attack` (5f), `hit` (2f), `death` (5f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` + overlay `vfx_status_berserk` saat HP `≤50%` | `spr_enemy_orc`, `vfx_status_berserk` |
| `spr_enemy_crystal_golem` (`enemy.crystal_golem`) | Characters / Elite Enemy | **P1** | `48 × 48` px *(atau `64 × 64`)* | `idle` (4f), `walk` (4f), `attack` (5f), `hit` (2f), `death` (5f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` + overlay `vfx_status_crystal_armor` saat HP `≥75%` | `spr_enemy_golem`, `vfx_status_crystal_armor` |
| `spr_enemy_bloodwing_bat` (`enemy.bloodwing_bat`, Air) | Characters / Elite Enemy | **P1** | `48 × 48` px | `idle` (4f), `walk` (4f), `attack` (4f), `hit` (2f), `death` (4f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` di `AirEntitiesLayer` + trigger `vfx_heal_blood_drain` | `spr_enemy_bat`, `vfx_heal_blood_drain` |

### C.5 Boss (`Phase8BMonsterCatalog`)

| Asset Name | Category | Priority | Recommended Dimensions | Required Animations | Export Format | Intended Godot Usage | Dependencies on Other Assets |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- | :--- |
| `spr_boss_dullahan` (`boss.dullahan` — The Headless Knight) | Characters / Boss | **P1** | `64 × 64` px *(atau `96 × 96` jika berkuda)* | `idle` (4f), `walk` (6f), `attack` (6f), `skill` (`Headless Charge`, 6f), `hit` (2f), `death` (6f), `revive` (6f) | PNG-32 RGBA horizontal strip | `AnimatedSprite2D` (`anim_boss_dullahan.tres`) + Boss VFX Phase 2 & Skeleton Aura | `vfx_unit_shadow`, `vfx_boss_dullahan_arrival`, `vfx_boss_dullahan_phase2`, `vfx_boss_skeleton_aura` |
| `por_boss_dullahan` | Characters / Boss Portrait | **P1** | `48 × 48` px | Static | PNG-32 RGBA (lossless) | Boss HP header & warning banner pada Wave kelipatan 10 (`Wave 10..100`) | `spr_boss_dullahan` |
| `por_soldier_generic` | Characters / Soldier Portrait | **P2** | `32 × 32` px | Static | PNG-32 RGBA (lossless) | Ikon kartu regu pada halaman `PASUKAN` & Pre-Battle Deployment | `spr_soldier_swordsman` |

---

## D. Equipment

| Asset Name | Category | Priority | Recommended Dimensions | Required Animations | Export Format | Intended Godot Usage | Dependencies on Other Assets |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- | :--- |
| `ico_eq_sword` | Equipment / Weapon | **P1** | `16 × 16` px *(render `32×32`)* | Static | PNG-32 RGBA (lossless) | `SWORD` di Shared Warehouse, Pasukan Builder, Hero Equip (Knight), Blacksmith | `ui_panel_card_9slice` |
| `ico_eq_spear` | Equipment / Weapon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `SPEAR` di Shared Warehouse, Pasukan Builder, Blacksmith | `ico_eq_sword` |
| `ico_eq_bow` | Equipment / Weapon | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `BOW` di Shared Warehouse, Pasukan Builder, Hero Equip (Archer: Lyra, Riven) | `ico_eq_sword` |
| `ico_eq_shield` | Equipment / Shield | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `SHIELD` di Shared Warehouse, Pasukan Builder, Hero Equip (Knight: Aldric, Kael) | `ico_eq_sword` |
| `ico_eq_heavy_armor` | Equipment / Armor | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `HEAVY_ARMOR` di Shared Warehouse, Pasukan Builder, Hero Equip (Knight) | `ico_eq_sword` |
| `ico_eq_damaged_overlay` | Equipment / Status | **P1** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | Overlay retak/rusak pada item `durability < 100` di Warehouse & Blacksmith Repair | `ico_eq_sword` |
| `ico_eq_tier_frame_sheet` | Equipment / Tier UI | **P1** | `20 × 20` px × 5 (`Tier 1..5`) | Static | PNG-32 RGBA (lossless) | Bingkai warna pembeda Tier 1–5 pada ikon equipment | `ui_panel_card_9slice` |
| `ico_eq_light_armor` | Equipment / Armor (Hero Taxonomy) | **P2** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `LIGHT_ARMOR` (slot kompatibel `HeroRole.ARCHER` untuk supply masa depan) | `ico_eq_heavy_armor` |
| `ico_eq_staff` | Equipment / Weapon (Hero Taxonomy) | **P2** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `STAFF` (slot kompatibel `MAGE` & `PRIEST` untuk supply masa depan) | `ico_eq_sword` |
| `ico_eq_wand` | Equipment / Weapon (Hero Taxonomy) | **P2** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `WAND` (slot kompatibel `MAGE` untuk supply masa depan) | `ico_eq_staff` |
| `ico_eq_robe` | Equipment / Armor (Hero Taxonomy) | **P2** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `ROBE` (slot kompatibel `MAGE` & `PRIEST` untuk supply masa depan) | `ico_eq_heavy_armor` |
| `ico_eq_holy_equipment` | Equipment / Secondary (Hero Taxonomy) | **P2** | `16 × 16` px | Static | PNG-32 RGBA (lossless) | `HOLY_EQUIPMENT` (slot kompatibel `PRIEST` Seraphine untuk supply masa depan) | `ico_eq_shield` |
| `ico_eq_empty_slot_sheet` | Equipment / Slot Placeholder | **P2** | `16 × 16` px × 3 (`primary`, `secondary`, `armor`) | Static | PNG-32 RGBA (lossless) | Siluet slot kosong pada layar Hero Equipment & Deployment Builder | `ui_panel_card_9slice` |

---

## E. Effects (VFX)

| Asset Name | Category | Priority | Recommended Dimensions | Required Animations | Export Format | Intended Godot Usage | Dependencies on Other Assets |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- | :--- |
| `vfx_unit_shadow` | Effects / Ground Shadow | **P0** | `24 × 12` px (dan varian besar `40 × 20` px) | Static (semi-transparan) | PNG-32 RGBA (lossless) | `Sprite2D` di `ShadowLayer` bawah kaki setiap unit ground & bawah hover unit udara | `tileset_fortress_ground_iso64x32` |
| `vfx_atk_melee_slash` | Effects / Attacks | **P1** | `32 × 32` px | 4 frame (12 FPS, one-shot) | PNG-32 RGBA horizontal strip | Tebasan melee standar (Soldier, Aldric, Goblin, Skeleton, Orc) | None |
| `vfx_atk_heavy_slash` | Effects / Attacks | **P1** | `48 × 48` px | 4–5 frame (12 FPS, one-shot) | PNG-32 RGBA horizontal strip | Tebasan kuat (Kael `Vanguard Strike`, Orc Berserker, Dullahan) | `vfx_atk_melee_slash` |
| `vfx_atk_crush_impact` | Effects / Attacks | **P1** | `48 × 32` px | 4 frame (10 FPS, one-shot) | PNG-32 RGBA horizontal strip | Hantaman tanah (Golem, Crystal Golem) & hantaman ke Wall | `tileset_fortress_ground_iso64x32` |
| `vfx_proj_arrow` | Effects / Projectiles | **P1** | `16 × 16` px | `fly` 2 frame (10 FPS) + `impact` 3 frame | PNG-32 RGBA horizontal strip | Proyektil panah (Lyra `Precise Shot` & regu Soldier Archer) | None |
| `vfx_proj_shadow_arrow` | Effects / Projectiles | **P1** | `16 × 16` px | `fly` 2 frame (10 FPS) + `impact` 3 frame | PNG-32 RGBA horizontal strip | Proyektil gelap Riven (`Shadow Hunter`) | `vfx_proj_arrow` |
| `vfx_proj_arcane_bolt` | Effects / Projectiles | **P1** | `16 × 16` px | `fly` 3 frame (12 FPS) | PNG-32 RGBA horizontal strip | Proyektil sihir Elyndra (`Arcane Sage`) | None |
| `vfx_skill_arcane_burst` | Effects / Skill AoE | **P1** | `48 × 48` px | 5–6 frame (12 FPS, one-shot) | PNG-32 RGBA horizontal strip | Ledakan sihir area Elyndra (`Arcane Burst`) di zona target | `vfx_proj_arcane_bolt` |
| `vfx_proj_holy_bolt` | Effects / Projectiles | **P1** | `16 × 16` px | `fly` 3 frame (10 FPS) | PNG-32 RGBA horizontal strip | Serangan cahaya dasar Seraphine (`Dawn Priest`) | None |
| `vfx_hit_spark` | Effects / Damage | **P1** | `16 × 16` px | 3 frame (12 FPS, one-shot) | PNG-32 RGBA horizontal strip | Percikan hit saat damage fisik/sihir masuk | None |
| `vfx_wall_hit_debris` | Effects / Damage | **P1** | `32 × 32` px | 4 frame (10 FPS, one-shot) | PNG-32 RGBA horizontal strip | Serpihan batu/debu saat musuh menyerang Wall | `wall_segment_intact` |
| `vfx_heal_dawn` | Effects / Healing | **P1** | `32 × 32` px | 5–6 frame (10 FPS, one-shot) | PNG-32 RGBA horizontal strip | Efek pemulihan emas Seraphine (`Dawn Heal`) pada Party 1 | None |
| `vfx_heal_blood_drain` | Effects / Healing | **P1** | `32 × 32` px | 4–5 frame (10 FPS, one-shot) | PNG-32 RGBA horizontal strip | Siphon merah `Bloodwing Bat` (`Blood Drain` dari unit maupun Wall) | None |
| `vfx_death_puff` | Effects / Death | **P1** | `32 × 32` px | 4–5 frame (10 FPS, one-shot) | PNG-32 RGBA horizontal strip | Efek asap/hilang saat unit gugur selesai animasi `death` | None |
| `vfx_revive_undead` | Effects / Revive | **P1** | `48 × 48` px | 5–6 frame (10 FPS, one-shot) | PNG-32 RGBA horizontal strip | Kilatan energi necromantic saat `Skeleton Knight` & `Dullahan` bangkit kembali | `vfx_death_puff` |
| `vfx_boss_dullahan_arrival` | Effects / Boss Skill | **P1** | `64 × 64` px | 6 frame (10 FPS, one-shot) | PNG-32 RGBA horizontal strip | Efek kedatangan tertunda `Dullahan` (trigger `≤50%` remaining threat di Approach Center) | `spr_boss_dullahan` |
| `vfx_boss_dullahan_phase2` | Effects / Boss Skill | **P1** | `64 × 64` px | `burst` 5 frame + `loop` 4 frame (10 FPS) | PNG-32 RGBA horizontal strip | Transformasi & aura api spektral `Dullahan` Phase 2 (`<50%` HP: `ATK +25% / ASPD +15%`) | `spr_boss_dullahan` |
| `vfx_boss_skeleton_aura` | Effects / Boss Skill | **P1** | `64 × 32` px (cincin isometrik) | 4 frame (8 FPS, loop) | PNG-32 RGBA horizontal strip | Cincin tanah aura `Dullahan` (`Skeleton Aura` +10% DEF untuk Skeleton/Skeleton Knight) | `overlay_zone_border_iso` |
| `vfx_cmd_focus_reticle` | Effects / Tactical | **P1** | `24 × 24` px | 2–4 frame pulse (8 FPS, loop) | PNG-32 RGBA horizontal strip | Penanda musuh yang ditarget perintah `FOCUS_TARGET` | None |
| `vfx_skill_iron_wall` | Effects / Skill | **P2** | `32 × 32` px | 4–5 frame (10 FPS, one-shot) | PNG-32 RGBA horizontal strip | Efek perisai bercahaya Aldric (`Iron Wall` / `PROTECT`) | `spr_hero_aldric` |
| `vfx_skill_shadow_mark` | Effects / Skill | **P2** | `24 × 24` px | 4 frame (8 FPS, loop) | PNG-32 RGBA horizontal strip | Tanda target gelap Riven (`Shadow Mark`) di atas Elite/Boss | `vfx_cmd_focus_reticle` |
| `vfx_aura_berserker` | Effects / Elite Trait | **P2** | `64 × 32` px (cincin isometrik) | 4 frame (8 FPS, loop) | PNG-32 RGBA horizontal strip | Cincin aura `Goblin Warlord` (`Berserker Aura` +10% ATK/ASPD Basic Goblin) | `overlay_zone_border_iso` |
| `vfx_status_berserk` | Effects / Elite Trait | **P2** | `32 × 32` px | 4 frame (10 FPS, loop) | PNG-32 RGBA horizontal strip | Api amarah merah di sekitar `Orc Berserker` saat HP `≤50%` | `spr_enemy_orc_berserker` |
| `vfx_status_crystal_armor` | Effects / Elite Trait | **P2** | `48 × 48` px | 4 frame (8 FPS, loop) | PNG-32 RGBA horizontal strip | Kilau kristal pelindung `Crystal Golem` saat HP `≥75%` | `spr_enemy_crystal_golem` |
| `vfx_death_undead` | Effects / Death | **P2** | `32 × 32` px | 4–5 frame (10 FPS, one-shot) | PNG-32 RGBA horizontal strip | Varian pecahan tulang untuk `Skeleton`, `Skeleton Knight`, dan `Dullahan` | `vfx_death_puff` |
