# Phase 8 — Content Implementation Plan & Data Foundation

Dokumen ini menjadi acuan resmi arsitektur, struktur sub-fase, aturan *Design Gate*, skema data, serta kriteria penerimaan untuk **Phase 8 — Content Implementation** pada proyek `fortress_game`.

---

## 1. Status Baseline & Prinsip Fondasi

- **Phase 1–7**: `COMPLETED / CLOSED`
- **Prototype UI & Refinement V2**: `ACCEPTED / FROZEN` (Baseline commit `ed34d2a`)
- **Phase 9 (Visual / Pixel Art)** & **Phase 10 (Save/Load & Optimization)**: `LOCKED`

### Prinsip Wajib
1. **EXTEND, DON'T BREAK** — Gunakan domain, controller, coordinator, dan simulation engine Phase 1–7 sebagai fondasi tanpa rewrite dan tanpa duplicate manager.
2. **Data Foundation → Design Gate → Content Implementation → Integration → Balance & Verification** — Konten tidak boleh dikunci terlalu dini sebelum melewati *Design Gate*.
3. **Locked Gameplay Constraints**:
   - `Day != Wave` (kemajuan hari terpisah dari nomor wave).
   - **Boss Wave**: Boss muncul setiap wave kelipatan 10 (`Wave 10, 20, 30, ..., 100`).
   - **Hidden Stage / Level**: Konsep Stage/Level bersifat **internal/tersembunyi** (*hidden progression metadata*) dan **tidak ditampilkan kepada player**; player melihat Wave.
   - **Monster Core Reward**: `1 defeated monster = 1 Monster Core` (diselesaikan secara atomik via `ResourceLedger`).
4. **Explicit Out of Scope untuk Phase 8 saat ini**:
   - **Tower** (tidak masuk scope Phase 8)
   - Building Upgrade UI / Construction UI
   - Mission, Story, Research, World Map
   - Final pixel art, VFX/SFX, shader, dan UI polish final (Phase 9)
   - Save/Load system baru (Phase 10)

---

## 2. Phase 8 Workflow Rule

Seluruh sub-fase Phase 8 wajib mematuhi alur kerja berikut:

```text
DESIGN GATE
    ↓
DESIGN DISCUSSION
    ↓
USER APPROVAL
    ↓
IMPLEMENTATION COMMAND
    ↓
IMPLEMENTATION
    ↓
GITHUB AUDIT
    ↓
MANUAL PLAYTEST
    ↓
PASS
    ↓
NEXT SUB-PHASE
```

> [!IMPORTANT]
> **`8B` (Enemy & Boss) dan `8D` (Wave & Hidden Stage) adalah DESIGN GATE.**
> Antigravity **DILARANG** melewati *Design Gate* atau mengimplementasikan konten final sebelum desain dibahas dan disetujui secara eksplisit oleh developer.

---

## 3. Struktur Roadmap Phase 8 (8A–8F)

| Sub-Phase | Nama | Status | Ringkasan Scope |
| :---: | :--- | :---: | :--- |
| **8A** | **Content Data Foundation** | `PASS` (`COMPLETED / VERIFIED`) | Fondasi data-driven murni (`ContentId`, Enemy/Boss/Hero/Wave/Hidden Stage schemas, `ContentRegistry`, validasi ketat, kompatibilitas serialisasi/snapshot, dan suite test 8A — 21/21 PASS; Full Regression 35/35 suites / 1.457 tests PASS; Smoke Playtest ALL PASS). |
| **8B** | **Enemy & Boss Content** | `PASS` (`COMPLETED / VERIFIED`) | 5 Basic (`Goblin`, `Skeleton`, `Orc`, `Golem`, `Bat`), 5 Elite (`Goblin Warlord`, `Skeleton Knight`, `Orc Berserker`, `Crystal Golem`, `Bloodwing Bat`), 1 Boss (`Dullahan — The Headless Knight`), Monster Family/Type/Class taxonomy, Threat Cost & 90/10 composition, Boss outside Threat Budget + 50% remaining-threat trigger, Resurrection, Phase 2, Skeleton Aura, Monster Core vs separate Monster Material, 24/24 Phase 8B tests PASS + Manual Playtest PASS (Commit `aebc560`). |
| **8C** | **Hero Content** | `PASS` (`COMPLETED / VERIFIED`) | 6 Hero final (`Aldric — Iron Warden`, `Kael — Crimson Vanguard`, `Lyra — Windrunner`, `Elyndra — Arcane Sage`, `Seraphine — Dawn Priest`, `Riven — Shadow Hunter`), base stats baseline, star/potential (`3/5` & `3/4`), level 1 / EXP 0, content-level skill mapping ke katalog kanonikal `HeroSkill` Phase 4E, authoritative equipment restrictions selaras `HeroRole` & shared warehouse (termasuk Lyra/Riven Archer), default runtime recruitment Phase 8C tanpa `recruit_knight`, 28/28 Phase 8C tests PASS + Manual Playtest PASS (Commit `c6ea339`). |
| **8D** | **Wave & Hidden Stage System** | `PASS` (`COMPLETED / VERIFIED`) | Threat Budget formula final `ceil(wave / 5) * 200` (Wave 1–5 = 200 ... Wave 96–100 = 4000), TC-based 90% Basic : 10% Elite allocation, one-family-per-wave, Boss Wave setiap kelipatan 10 (`Dullahan` di luar Threat Budget, delayed spawn `<= 50%` remaining live regular threat, 1x per battle), Hidden Stage internal `Stage 1..10` (`ProgressionStageData`, tidak player-facing), Wave 1–100 MVP support, deterministic seed, lane distribution (`LEFT/CENTER/RIGHT`, no defense-zone spawn), arrival timing terpisah, full default gameplay wiring (`next_day`, `inspect_wave`, `get_next_wave_intel`, `start_battle(true)`, `init_battlefield`, `execute_battle`, Benteng Preview, Battle & Debug Telemetry 100% sinkron tanpa legacy wave path), 29/29 Phase 8D tests PASS + Manual Playtest PASS (Commit `161f3dc`). |
| **8E** | **Content Integration** | `PASS` (`COMPLETED / VERIFIED`) | Integrasi konten 8B–8D ke existing runtime tanpa duplicate manager/engine: `CombatEngine` DEF/MDEF mitigation untuk musuh Phase 8 (termasuk Orc Berserker/Crystal Golem/Dullahan Aura), Bloodwing Bat proportional & Wall Blood Drain, `ResourceLedger` classified Monster Cores (`BASIC/ELITE/BOSS`) + per-ID Monster Materials settlement, auto-resolve reward parity, dynamic Phase 8 Focus Target tanpa legacy tokens, Battle Header / Wave Preview / Battle Result metadata + precomputed tactical gear loss, Hero content stats flow (`MDEF`/`ASPD`/`Range`/`Skill`), dan single `_ensure_content_registry()` lazy init; 24/24 Phase 8E tests PASS + Manual Playtest PASS (Commit `33a3d92`). |
| **8F** | **Content Balance & Verification** | `PASS` (`COMPLETED / VERIFIED`) | Audit akhir menyeluruh lintas 8A–8E, verifikasi 100-wave deterministik (Threat Budget `ceil(wave/5)*200`, Boss setiap kelipatan 10, Hidden Stage 1..10 tidak terekspos, 1-family-per-wave, rasio 90/10 Basic/Elite), validasi `ContentRegistry` & duplicate/invalid reference, verifikasi seluruh 11 musuh/boss & 6 hero, equipment restriction, reward/settlement parity, legacy containment, `BALANCE CANDIDATES — FUTURE` tanpa redesign spekulatif, 24/24 Phase 8F tests PASS; Full Regression 40/40 suites / 1.592 tests PASS; Smoke Playtest ALL PASS; **Phase 8 CLOSED**. |

---

## 4. Phase 8A — Content Data Foundation Architecture

Seluruh komponen Phase 8A berada pada **Domain Layer** di direktori `scripts/domain/content/`, bersifat pure `RefCounted`, bebas dari `Node` / `SceneTree` / UI / file I/O, sepenuhnya deterministik, dan mendukung `validate()`, `validate_invariants()`, `clone()`, `to_dictionary()`, serta `from_dictionary()`.

```text
scripts/domain/content/
├── content_id.gd                # ContentId — Stable ID format & namespace validator
├── enemy_content_data.gd        # EnemyContentData — Enemy schema
├── boss_content_data.gd         # BossContentData — Boss schema
├── hero_content_data.gd         # HeroContentData — Hero schema (Phase 4 aligned)
├── wave_content_data.gd         # WaveContentData — Wave schema
├── progression_stage_data.gd    # ProgressionStageData — Hidden internal stage metadata schema
└── content_registry.gd          # ContentRegistry — Single authoritative content catalog & cross-ref validator
```

### 4.1 Content ID Foundation (`ContentId`)
Semua konten Phase 8 memiliki ID unik stabil yang independen dari `display_name`:
- Format: `<namespace>.<slug>`
  - `<namespace>`: salah satu dari `enemy`, `boss`, `hero`, `wave`, `progression`
  - `<slug>`: huruf kecil `a-z` di karakter pertama, diikuti hanya `a-z`, `0-9`, `_` (tanpa spasi, huruf besar, tanda baca, atau double underscore/dot)
- Contoh konseptual:
  - `enemy.goblin`, `enemy.orc`
  - `boss.boss_01`
  - `hero.hero_01`
  - `wave.wave_001`
  - `progression.stage_01`
- Perubahan `display_name` tidak pernah merusak referensi lintas-konten.

### 4.2 Data Schemas

#### A. `EnemyContentData`
Menampung definisi enemy secara fleksibel tanpa mengunci roster atau balancing final:
- `id` (`enemy.<slug>`), `display_name`, `category`, `legacy_archetype_ref` (opsional untuk jembatan kompatibilitas 8E)
- `base_stats`: `{hp (> 0), atk (>= 0), def (>= 0)}`
- `movement_profile`: `{move_speed_ticks (>= 1), lane_behavior, approach_distance (>= 0), can_bypass_frontline}`
- `attack_profile`: `{target_priority, attack_pattern, range_type, structure_damage_multiplier (>= 0.0)}`
- `traits`: `Array[String]` (unik, non-kosong)
- `threat_cost`: `int >= 1`
- `reward_profile`: `{monster_core_per_unit (>= 0, default 1), monster_material_weight (>= 0.0), gold_bonus (>= 0)}`
- `metadata`: `Dictionary` ekstensibel (untuk counter/weakness/variant pada 8B)

#### B. `BossContentData`
Menampung struktur boss tanpa menentukan roster, nama, skill, atau behavior final:
- `id` (`boss.<slug>`), `display_name`
- `base_stats`: `{hp (> 0), atk (>= 0), def (>= 0)}`
- `movement_profile`: `{move_speed_ticks (>= 1), lane_behavior, approach_distance (>= 0)}`
- `attack_profile`: `{target_priority, attack_pattern, range_type, structure_damage_multiplier (>= 0.0)}`
- `traits`: `Array[String]`
- `threat_cost`: `int >= 1`
- `reward_profile`: `{monster_core_per_unit (>= 0, default 1), monster_material_weight (>= 0.0), gold_bonus (>= 0)}`
- `special_mechanics_reference`: `Array[String]` (referensi mekanik khusus hasil 8B)
- `metadata`: `Dictionary` ekstensibel

#### C. `HeroContentData`
Selaras penuh dengan Hero Domain Phase 4 (`HeroModel`, `HeroRole`, `HeroSkill`, `HeroLifecycleState`) tanpa menduplikasi Hero System:
- `id` (`hero.<slug>`), `display_name`, `role` (`HeroRole.ALL_ROLES`: `KNIGHT`, `MAGE`, `ARCHER`, `PRIEST`)
- `base_stats`: `{hp (> 0), atk (>= 0), def (>= 0)}`
- `starting_star` (`1..5`, `<= potential_star`), `potential_star` (`1..5`, `>= starting_star`)
- `skill_ids`: `Array[String]` (tervalidasi terhadap katalog kanonikal `HeroSkill.is_canonical_skill()` & kecocokan peran)
- `equipment_compatibility`: `{primary, secondary, armor}` (default dari `HeroRole`)
- `recruitment_metadata`: `{cost_gold (>= 0), initial_lifecycle_state, is_starter, pool_tags}`
- `metadata`: `Dictionary`
- `to_hero_model() -> HeroModel`: helper konversi bersih ke model domain Phase 4 saat 8C/8E diintegrasikan.

#### D. `WaveContentData`
Menampung definisi wave secara data-driven tanpa menentukan progresi/randomization final:
- `wave_id` (`wave.<slug>`), `wave_number` (`>= 1`)
- `arrival_timing`: `{days_until_arrival (>= 0), arrival_day (>= 0), approach_distance (>= 0)}`
- `enemy_composition`: `Array[Dictionary]` dengan `{enemy_id, count (>= 1), lane_hint ("" | "LEFT" | "CENTER" | "RIGHT")}`
- `boss_ref` (`""` atau `boss.<slug>`), `boss_count` (`0` bila tanpa boss, `>= 1` bila memiliki boss)
- `threat_budget`: `int >= 0`
- `special_traits`: `Array[String]`
- `reward_metadata`: `{gold_multiplier (>= 0.0), bonus_gold (>= 0), bonus_basic_material (>= 0), bonus_rare_material (>= 0)}`
- `preview_metadata`: `{difficulty_label, notes}`
- `metadata`: `Dictionary`
- Helper constraint: `WaveContentData.is_boss_wave_number(wave_number)` bernilai `true` pada kelipatan 10 (`10, 20, 30, ..., 100`).

#### E. `ProgressionStageData` (Hidden Stage / Internal Progression Metadata)
Struktur internal yang **tidak pernah ditampilkan ke player**:
- `stage_id` (`progression.<slug>`)
- `wave_start` (`>= 1`), `wave_end` (`>= wave_start`)
- `is_hidden_from_player: bool = true` (invarian wajib `true`; ditolak oleh validator bila `false`)
- `content_pool_ref`: `{enemy_ids, boss_ids, wave_ids}`
- `progression_metadata`: `Dictionary`

### 4.3 Authoritative Content Registry (`ContentRegistry`)
Satu registry deterministik untuk seluruh konten Phase 8:
- **Registration & Immutability**: Menyimpan hasil `clone()` saat registrasi dan mengembalikan `clone()` saat lookup sehingga tidak ada kebocoran referensi mutable.
- **Duplicate Prevention**: Menolak duplicate ID (baik dalam kategori maupun lintas global ID table) dan duplicate `wave_number`.
- **Cross-Reference Validation (`validate_all()`)**:
  - Memvalidasi setiap entitas terhadap skema & batas numeriknya.
  - Memastikan setiap `Wave -> enemy_id` terdaftar pada `_enemies`.
  - Memastikan setiap `Wave -> boss_ref` terdaftar pada `_bosses`.
  - Memastikan setiap `Hero -> skill_id` valid pada `HeroSkill` & cocok dengan `role` hero.
  - Memastikan setiap `ProgressionStage -> enemy_ids / boss_ids / wave_ids` valid, wave yang direferensikan berada di rentang `[wave_start, wave_end]`, tidak ada overlap rentang wave antar stage, dan `is_hidden_from_player == true`.
  - Opsional `enforce_boss_wave_multiple_of_10`: memverifikasi wave kelipatan 10 memiliki `boss_ref` yang sah.
- **Serialization & Snapshot Safety**: `to_dictionary()` / `from_dictionary()` / `clone()` menghasilkan plain data deterministik yang aman diserialisasi melalui `GameStateSnapshot` dan `SaveSnapshotDto` tanpa dependensi Node/Object dan tanpa membuat Save/Load system baru.

---

## 5. Explicit Out-of-Scope untuk 8A

Selama 8A **TIDAK** diimplementasikan:
- Roster enemy baru, enemy redesign, maupun balancing enemy final (Design Gate 8B)
- Boss baru, boss mechanics, maupun balancing boss final (Design Gate 8B)
- Roster final 6 Hero (Scope 8C)
- Wave progression final, randomization rules final, maupun stage progression rules final (Design Gate 8D)
- Migrasi paksa `CombatEngine` / `WaveGenerator` / `GameCoordinator` / `PrototypeDebugView` ke `ContentRegistry` (Scope 8E)
- Tower, Building Upgrade UI, Construction UI, Mission, Story, Research, World Map, maupun aset pixel art Phase 9.

---

## 6. Acceptance Criteria Phase 8A

- [x] Roadmap Phase 8 diperbarui (`8A–8F`, `8B` & `8D` sebagai Design Gate, Phase 8 Workflow Rule).
- [x] Tower dikeluarkan dari scope Phase 8 saat ini; Stage tercatat internal/hidden; Boss kelipatan 10 dan `Day != Wave` tercatat sebagai constraint terkunci.
- [x] `ContentId`, `EnemyContentData`, `BossContentData`, `HeroContentData`, `WaveContentData`, `ProgressionStageData`, dan `ContentRegistry` tersedia pada pure domain layer.
- [x] Validasi ID (non-empty, format stabil, anti-duplikat), referensi lintas-konten, dan batas numerik tersedia di domain layer.
- [x] Serialisasi `to_dictionary()` / `from_dictionary()` / `clone()` dan isolasi `GameStateSnapshot` / `SaveSnapshotDto` terverifikasi aman.
- [x] Existing systems Phase 1–7 & Prototype UI Refinement tidak rusak (zero regression).
- [x] Dedicated test suite `tests/test_phase8a_content_data_foundation.gd` PASS 100%, full regression PASS 100%, dan prototype smoke playtest PASS 100%.

---

## 7. Phase 8B — Enemy & Boss Content Implementation (`PASS`)

> [!NOTE]
> Phase 8B telah dinyatakan **PASS** (termasuk GitHub Audit Commit `aebc560` dan Manual Playtest).

### 7.1 Arsitektur & File Phase 8B
- `scripts/domain/content/monster_taxonomy.gd` (`MonsterTaxonomy`): otoritas taksonomi murni untuk `ACTIVE_FAMILIES`, `ACTIVE_TYPES` (extensible untuk `DRAGON`), `VALID_CLASSES`, `VALID_MONSTER_CORES`, `TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL`, dan `speed_label_to_ticks()`.
- `scripts/domain/content/phase8b_monster_catalog.gd` (`Phase8BMonsterCatalog`): katalog data-driven untuk 5 Basic + 5 Elite + 1 Boss (`boss.dullahan`), alokator komposisi `90% Basic : 10% Elite` per family, dan builder sementara Skeleton Boss Wave.
- Perluasan skema & validasi: `EnemyContentData`, `BossContentData`, `WaveContentData`, dan `ContentRegistry` (penegakan **1 wave = 1 monster family** serta kecocokan family Boss).
- Perluasan runtime combat: `EnemyGroup` (factory `from_enemy_content` / `from_boss_content`, `get_remaining_threat`, `apply_damage_with_mechanics`, `apply_blood_drain`, `get_effective_combat_stats`) & `CombatEngine` (`select_monster_target`, `calculate_remaining_threat`, `should_trigger_boss_spawn`, delayed boss spawn di `step_simulation_tick`, dan `calculate_classified_battle_rewards`).

### 7.2 Monster Family, Monster Type & Classification
- **Monster Family aktif** (`1 wave = 1 family`): `goblin`, `skeleton`, `orc`, `golem`, `bat`.
- **Monster Type aktif** (`family != type`): `HUMANOID`, `UNDEAD`, `CONSTRUCT`, `BEAST`. Tipe `DRAGON` dicadangkan pada `MonsterTaxonomy.EXTENSIBLE_TYPES` (**belum diimplementasikan sebagai konten aktif**).
- **Monster Class**: `BASIC` (`Trait = NONE`), `ELITE`, `BOSS`.
- **Unified Targeting**: seluruh 11 monster menggunakan `NEAREST_UNIT_IN_LANE_THEN_WALL` (unit player terdekat yang hidup pada lane yang sama; jika lane kosong → **Wall**). Tidak ada role targeting khusus tersisa.

### 7.3 Roster, Stat Terkunci, Threat Cost & Traits

#### 5 Basic Monsters (`BASIC_MONSTER_CORE`, `Trait = NONE`)
| Content ID | Family | Type | Movement | HP | ATK | DEF | MDEF | ASPD | Range | Speed | TC | Material ID |
| :--- | :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- | :---: | :--- |
| `enemy.goblin` | `goblin` | `HUMANOID` | `GROUND` | 25 | 5 | 0 | 0 | 1.15 | 1 | Cepat (`1`) | `1.0` | `material.goblin_ear` |
| `enemy.skeleton` | `skeleton` | `UNDEAD` | `GROUND` | 40 | 7 | 4 | 3 | 0.85 | 2 | Sedang (`2`) | `1.5` | `material.skeleton_bone` |
| `enemy.orc` | `orc` | `HUMANOID` | `GROUND` | 90 | 15 | 7 | 2 | 0.75 | 2 | Sedang-Lambat (`3`) | `3.0` | `material.orc_fang` |
| `enemy.golem` | `golem` | `CONSTRUCT` | `GROUND` | 200 | 18 | 15 | 3 | 0.40 | 1 | Sangat Lambat (`4`) | `6.0` | `material.golem_stone` |
| `enemy.bat` | `bat` | `BEAST` | `AIR` | 20 | 5 | 0 | 0 | 1.25 | 1 | Sangat Cepat (`1`) | `1.5` | `material.bat_wing` |

#### 5 Elite Monsters (`ELITE_MONSTER_CORE`)
| Content ID | Family | Type | Movement | HP | ATK | DEF | MDEF | ASPD | Range | Speed | TC | Trait Terkunci | Material ID |
| :--- | :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- | :---: | :--- | :--- |
| `enemy.goblin_warlord` | `goblin` | `HUMANOID` | `GROUND` | 75 | 12 | 3 | 3 | 1.05 | 1 | Cepat (`1`) | `4.0` | **Berserker Aura**: selama hidup, Goblin Basic sekitar mendapat `ATK +10%`, `ASPD +10%` (hilang saat mati, tidak lintas family). | `material.goblin_warlord_crest` |
| `enemy.skeleton_knight` | `skeleton` | `UNDEAD` | `GROUND` | 110 | 14 | 9 | 7 | 0.75 | 2 | Sedang (`2`) | `6.0` | **Undead**: saat mati bangkit kembali hingga 2x (chance ke-1 `100%`, ke-2 `70%` deterministik; maksimal 3x bunuh). | `material.skeleton_knight_plate` |
| `enemy.orc_berserker` | `orc` | `HUMANOID` | `GROUND` | 130 | 24 | 5 | 4 | 0.90 | 2 | Sedang (`2`) | `7.5` | **Berserk**: saat `HP <= 50%`, `ATK +50%`, `DEF +50%`, `ASPD +50%` (non-stacking dari base stat). | `material.orc_berserker_tusk` |
| `enemy.crystal_golem` | `golem` | `CONSTRUCT` | `GROUND` | 350 | 28 | 28 | 5 | 0.30 | 1 | Sangat Lambat (`4`) | `12.0` | **Crystal Armor**: saat `HP >= 75%`, `DEF +50%`, `MDEF +50%` (non-stacking dari base stat). | `material.crystal_golem_shard` |
| `enemy.bloodwing_bat` | `bat` | `BEAST` | `AIR` | 65 | 14 | 2 | 2 | 1.50 | 1 | Sangat Cepat (`1`) | `5.0` | **Blood Drain**: heal `100%` dari damage aktual setelah mitigasi (bukan raw ATK, capped Max HP). | `material.bloodwing_fang` |

#### 1 Boss: `boss.dullahan` — Dullahan — The Headless Knight (`BOSS_MONSTER_CORE`)
- **Identitas**: `family_id = "skeleton"`, `monster_type = "UNDEAD"`, `monster_class = "BOSS"`, `outside_threat_budget = true`, `monster_material_id = "material.dullahan_reins"`.
- **Stat Dasar** *(PROVISIONAL / CONFIG CANDIDATE terpusat di `Phase8BMonsterCatalog`)*: `HP 800`, `ATK 32`, `DEF 18`, `MDEF 14`, `ASPD 0.85`, `Range 2`, `Speed Sedang (2)`.
- **Mekanik Terkunci**:
  1. **Outside Threat Budget**: Dullahan tidak mengurangi alokasi `90% Basic : 10% Elite`.
  2. **Delayed Boss Spawn**: Tidak spawn pada awal battle; spawn tepat **1 kali per battle** saat `remaining_threat <= initial_threat_budget * 0.50` berdasarkan threat aktual monster hidup (termasuk overshoot kill).
  3. **Boss Resurrection**: 1 kali saja — kematian pertama memulihkan tepat `50% Max HP`; tidak dihitung defeated dan tidak memberikan Boss Core sampai kematian permanen ke-2.
  4. **Dullahan Phase 2**: aktif tepat 1 kali saat `HP < 50% Max HP` (`ATK +25%`, `ASPD +15%`, flag non-stacking).
  5. **Skeleton Aura**: selama Dullahan hidup, `Skeleton` Basic & `Skeleton Knight` mendapat `DEF +10%` (tidak mempengaruhi family lain maupun Dullahan sendiri; hilang saat Dullahan mati).

### 7.4 Threat Allocation, Monster Core vs Monster Material & Batasan Saat Ini
- **Komposisi 90/10**: `90% Threat Budget → Basic`, `10% Threat Budget → Elite` dalam satu family; sisa budget ditangani deterministik dan tidak pernah menghasilkan threat negatif.
- **Monster Core vs Monster Material**:
  - Core terklasifikasi menjadi `BASIC_MONSTER_CORE`, `ELITE_MONSTER_CORE`, `BOSS_MONSTER_CORE` berdasarkan **jumlah monster yang benar-benar defeated** (Boss Core hanya pada final defeat).
  - Monster Material (`monster_material_id`) terpisah sepenuhnya dari Monster Core dan berbeda berdasarkan monster/family.
- **Batasan Phase 8B saat ini**:
  - Hanya **Skeleton Boss (`Dullahan`)** yang diimplementasikan; Boss family lain belum diimplementasikan.
  - Tipe **`DRAGON`** tetap belum diimplementasikan (extensible placeholder saja).
  - **Wave 1–100 progression**, boss rotation, dan randomization final tetap menjadi scope **Phase 8D**.

### 7.5 Verifikasi Phase 8B
- **Phase 8B Dedicated Suite** (`tests/test_phase8b_enemy_boss_content.gd`): **24 / 24 PASS**.
- **Full Regression Suite**: **36 / 36 suites PASS**, **1.481 unit & integration tests PASS, 0 FAILED**.
- **Prototype Scene Smoke Playtest** (`tests/test_playtest_smoke.gd`): **ALL PASS, 0 ERRORS**.
- **Status**: **PASS** (termasuk Manual Playtest, Commit `aebc560`).

---

## 8. Phase 8D — Wave & Hidden Stage System (`PASS`)

> [!NOTE]
> Phase 8D berstatus **`PASS` (`COMPLETED / VERIFIED`)** setelah 29/29 automated tests PASS dan Manual Playtest PASS (Commit `161f3dc`). Default gameplay flow (`next_day`, `inspect_wave`, `get_next_wave_intel`, `start_battle(true)`, `init_battlefield`, `execute_battle`, Benteng Preview, dan Debug Telemetry) seluruhnya terhubung ke **Phase 8D Wave Runtime** sebagai single source of truth.

### 8.1 Threat Budget Formula Final (Single Source of Truth)
Formula terkunci pada `WaveGenerator.calculate_phase8_threat_budget(wave)`:

```text
ThreatBudget = ceil(wave / 5) * 200
```

- `Wave 1–5` = `200`, `Wave 6–10` = `400`, `Wave 11–15` = `600`, ..., `Wave 50` = `2000`, `Wave 96–100` = `4000`.
- Mendukung rentang MVP **Wave 1–100** (Wave `0` dan Wave `101` ditolak).
- Threat Budget berlaku untuk **regular monsters**; Boss berada **DI LUAR Threat Budget**.

### 8.2 Komposisi, TC Runtime, One-Family-Per-Wave & Boss Wave
- **Threat Cost (TC) Otoritatif**: Menggunakan TC terkunci Phase 8B dari `ContentRegistry` / `Phase8BMonsterCatalog` (`Goblin=1.0`, `Skeleton=1.5`, `Orc=3.0`, `Golem=6.0`, `Bat=1.5`, `Goblin Warlord=4.0`, `Skeleton Knight=6.0`, `Orc Berserker=7.5`, `Crystal Golem=12.0`, `Bloodwing Bat=5.0`).
- **One Family Per Wave**: 1 wave hanya berisi 1 family aktif Phase 8B (`goblin`, `skeleton`, `orc`, `golem`, `bat`); `DRAGON` tetap disabled.
- **Basic / Elite 90% : 10%**: Menggunakan ulang allocator `Phase8BMonsterCatalog.allocate_family_wave_composition()` berbasis TC (tanpa allocator kedua); sisa pembulatan (`remainder_threat`) ditangani secara deterministik tanpa unit fraksional, dan `used_threat` / `remaining_threat` dihitung dari actual live regular monster TC.
- **Boss Wave (Kelipatan 10)**: `Wave 10, 20, ..., 100` memakai `skeleton` family + Boss `Dullahan` di luar Threat Budget, tidak spawn saat battle mulai, dipicu tepat 1x ketika `remaining regular threat <= 50%` dari initial Threat Budget wave, dan mempertahankan seluruh mekanik Dullahan Phase 8B.

### 8.3 Hidden Stage, Deterministic Seed, Lane Distribution & Arrival Timing
- **Hidden Stage (`ProgressionStageData`)**: `Stage 1 = Wave 1–10`, `Stage 2 = Wave 11–20`, ..., `Stage 10 = Wave 91–100`. Bersifat **internal metadata only** (`is_hidden_from_player == true`) dan tidak pernah ditampilkan pada player-facing UI/preview.
- **Deterministic Seed**: `same wave + same seed = same family, composition, lane distribution, and arrival schedule`.
- **Lane Distribution & Arrival Timing**: Distribusi berbobot deterministik ke `LEFT / CENTER / RIGHT`; seluruh musuh (termasuk delayed Boss) masuk dari North Approach (`OUTER_FIELD`, `tactical_zone = 0`, `approach_distance >= 1`, `arrival_delay_ticks >= 0`) dan tidak pernah spawn langsung di player defense zones (`1..6`).
- **Day != Wave & Rewards**: `GameCoordinator.next_day()` tetap terpisah dari nomor Wave; reward tetap `1 defeated monster = 1 Monster Core` dengan pemisahan `BASIC / ELITE / BOSS` Core vs `monster_material_id`.
- **Debug Telemetry**: Halaman `DEBUG` menampilkan `Wave`, `Threat Budget`, `Used Threat`, `Remaining Threat`, `Family`, `Basic`, `Elite`, `Boss Status`, `Seed`, dan `Lanes` tanpa mengekspos Stage.

### 8.4 Design Decisions Requiring Future Approval (Provisional Configurable Defaults)
- **Non-Boss Wave Family Curve (Wave 1–100)**: menggunakan konfigurasi data-driven seeded pool atas 5 family aktif (dengan `wave_family_overrides` / `stage_family_pools` opsional); kurva unlock family final menunggu balancing/approval.
- **Lane Weight & Arrival Stagger Tuning**: bobot lane default simetris (`1.0 / 1.0 / 1.0`) dengan jitter deterministik (`0.35`) dan elite arrival delay (`1` tick).
- **Boss Rotation Wave 10–100**: seluruh Boss Wave saat ini memakai `boss.dullahan` (`skeleton`) sampai Boss family lain dirancang.
- **Post-Wave-100 Completion Behavior**: MVP berhenti pada batas Wave 100 (tanpa Wave 101); UX kemenangan kampanye final / endless mode menunggu keputusan desain.

### 8.5 Verifikasi Phase 8D
- **Phase 8D Dedicated Suite** (`tests/test_phase8d_wave_hidden_stage.gd`): **29 / 29 PASS** (`0 FAILED`, `0 LEAKS`, mencakup Group A–H termasuk 7 integration test default gameplay flow).
- **Phase 8A & 8B Zero Regression**: Phase 8A **21 / 21 PASS**, Phase 8B **24 / 24 PASS**.
- **Worker Bugfix Suite**: **6 / 6 PASS**.
- **Full Regression Suite**: **38 / 38 suites PASS**, **1.516 unit & integration tests PASS, 0 FAILED**.
- **Prototype Scene Smoke Playtest** (`tests/test_playtest_smoke.gd`): **ALL PASS, 0 ERRORS**.

---

## 9. Phase 8C — Hero Content Implementation (`PASS`)

> [!NOTE]
> Status: **`PASS` (`COMPLETED / VERIFIED`)** setelah 28/28 automated tests PASS dan Manual Playtest PASS (Commit `c6ea339`).
> Seluruh konten 6 Hero menggunakan existing Hero System Phase 4 (`HeroModel`, `HeroRole`, `HeroSkill`, `HeroLifecycleState`, `GameCoordinator`, `GameController`) serta `ContentRegistry` tunggal tanpa membuat Hero System baru dan tanpa mengubah behavior Phase 8D.

### 9.1 Arsitektur & File Phase 8C
- `scripts/domain/content/hero_content_data.gd` (`HeroContentData`): diperluas secara backward-compatible dengan `title`, `archetype`, `base_stats` lengkap (`hp`, `atk`, `def`, `mdef`, `aspd`, `range`), `starting_level`, `starting_exp`, `primary_skill` (content-level skill mapping), `content_tags`, serta validasi ketat terhadap `ContentId`, `HeroRole`, `HeroSkill`, dan `HeroModel` tanpa menyimpan UI/runtime state.
- `scripts/domain/content/phase8c_hero_catalog.gd` (`Phase8CHeroCatalog`): katalog pure domain menyediakan `build_aldric()`, `build_kael()`, `build_lyra()`, `build_elyndra()`, `build_seraphine()`, `build_riven()`, `build_all_heroes()`, `register_all(registry)`, `create_populated_registry()`, dan `validate_hero_registry(registry)`.
- `scripts/domain/content/content_registry.gd` (`ContentRegistry`): menambahkan helper `has_hero()`, `get_heroes_by_role()`, dan `validate_required_heroes()` pada satu registry tunggal.
- `scripts/application/coordinators/game_coordinator.gd`, `scripts/presentation/controllers/game_controller.gd`, & `scripts/presentation/views/prototype_debug_view.gd`: mendaftarkan 6 Hero 8C ke `_content_registry` bersama konten 8B/8D, menghubungkan **default runtime recruitment** (`recruit_hero()`, `recruit_hero(role)`, UI Mercenary Guild `BtnRecruitHero`) langsung ke 6 hero konten Phase 8C dari `ContentRegistry`/`Phase8CHeroCatalog` sehingga legacy dummy `recruit_knight` / `Recruit Knight` **tidak lagi** menjadi hasil rekrutmen normal pemain (jalur legacy/test custom override hanya tersisa untuk explicit compatibility).
- `scripts/domain/model/hero_model.gd` & `scripts/application/coordinators/game_coordinator.gd`: menegakkan **authoritative domain/API hero equipment restrictions** melalui `HeroModel.can_equip_item()`, `HeroModel.equip()`, `GameCoordinator.can_hero_equip()`, `GameCoordinator.equip_hero()`, dan `GameCoordinator.swap_hero_equipment()` berbasis `HeroRole.is_equipment_compatible()` + `HeroContentData.equipment_compatibility`. Upaya equip/swap ilegal ditolak secara atomik sebelum menyentuh gudang bersama atau slot hero (stok gudang dan equipment hero tidak berubah). Kontrol UI detail hero pada `PrototypeDebugView` turut membaca `get_hero_allowed_equipment_for_slot()` di atas validasi otoritatif domain/API.

### 9.2 Roster 6 Hero Final, Stable IDs, Base Stats & Stars (Content Baseline)

Semua hero memulai pada **Level = 1**, **EXP = 0**, `current_star <= potential_star`, dan tanpa mekanik ascension/resurrection baru.

| Stable ID | Name | Display Title | Role (`HeroRole`) | Archetype | HP | ATK | DEF | MDEF | ASPD | Range | Initial ★ | Potential ★ |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `hero.aldric` | Aldric | Aldric — Iron Warden | `KNIGHT` | `TANK` | 220 | 18 | 24 | 12 | 0.80 | 1 | 3 | 5 |
| `hero.kael` | Kael | Kael — Crimson Vanguard | `KNIGHT` | `BRUISER` | 180 | 28 | 17 | 9 | 0.95 | 1 | 3 | 5 |
| `hero.lyra` | Lyra | Lyra — Windrunner | `ARCHER` | `DPS` | 110 | 30 | 7 | 8 | 1.10 | 4 | 3 | 4 |
| `hero.elyndra` | Elyndra | Elyndra — Arcane Sage | `MAGE` | `AOE_DPS` | 85 | 38 | 4 | 20 | 0.75 | 4 | 3 | 5 |
| `hero.seraphine` | Seraphine | Seraphine — Dawn Priest | `PRIEST` | `SUPPORT` | 100 | 12 | 6 | 22 | 0.85 | 4 | 3 | 5 |
| `hero.riven` | Riven | Riven — Shadow Hunter | `ARCHER` | `BURST` | 100 | 40 | 6 | 7 | 0.90 | 4 | 3 | 4 |

> **Stat Mapping ke `HeroModel` existing**: `base_stats.hp -> HeroModel.base_hp`, `base_stats.atk -> HeroModel.base_atk`, `base_stats.def -> HeroModel.base_def` (tanpa menambahkan field stat duplikat pada `HeroModel`). `mdef`, `aspd`, dan `range` tersimpan di `HeroContentData.base_stats`.

### 9.3 Hero Skill Mapping (Content-Level -> Phase 4E Canonical `HeroSkill`)

Katalog kanonikal `HeroSkill` Phase 4E (3 skill per role) **tidak diubah** dan **tidak membuat skill combat framework baru**. Setiap primary skill 8C dipetakan pada level konten ke canonical `HeroSkill` terdekat sesuai role:

| Hero | Role | Primary Content Skill | Canonical `HeroSkill` Mapping | Kategori / Sinergi Desain |
| :--- | :---: | :--- | :--- | :--- |
| Aldric | `KNIGHT` | `IRON_WALL` | `knight_defense` (*Iron Guard*) | Defensive/protect; meningkatkan survivability diri/party; sinergi `PROTECT` & `HOLD_POSITION`. |
| Kael | `KNIGHT` | `VANGUARD_STRIKE` | `knight_offense` (*Iron Edge*) | Melee offensive; meningkatkan burst/damage frontline. |
| Lyra | `ARCHER` | `PRECISE_SHOT` | `archer_offense` (*Keen Shot*) | Single-target ranged damage; sustained DPS. |
| Elyndra | `MAGE` | `ARCANE_BURST` | `mage_offense` (*Arcane Power*) | Area magic damage; efektif melawan banyak musuh. |
| Seraphine | `PRIEST` | `DAWN_HEAL` | `priest_leadership` (*Divine Guidance*, Aura) | Healing/support; menjaga hero & party tetap hidup. |
| Riven | `ARCHER` | `SHADOW_MARK` | `archer_leadership` (*Hunter's Focus*, Aura) | Target priority & bonus burst melawan Elite/Boss; sinergi `FOCUS_TARGET`. |

### 9.4 Equipment Restrictions & Shared Warehouse Compatibility

Seluruh restriction ditegakkan secara otoritatif pada **domain/API layer** (`HeroModel.can_equip_item()` / `HeroModel.equip()` dan `GameCoordinator.equip_hero()` / `swap_hero_equipment()`) terhadap `HeroRole.is_equipment_compatible()` + `HeroContentData.equipment_compatibility`, serta tetap menggunakan **shared warehouse** existing tanpa menambah item equipment baru dan tanpa mengubah aturan soldier equipment/deployment:

| Hero | Role | Primary | Secondary | Armor | Catatan Taksonomi Existing |
| :--- | :---: | :--- | :--- | :--- | :--- |
| Aldric | `KNIGHT` | `["SWORD"]` | `["SHIELD"]` | `["HEAVY_ARMOR"]` | Selaras `HeroRole.KNIGHT` |
| Kael | `KNIGHT` | `["SWORD"]` | `["SHIELD", "NONE"]` | `["HEAVY_ARMOR"]` | Secondary opsional `SHIELD` / `NONE` |
| Lyra | `ARCHER` | `["BOW"]` | `["NONE"]` | `["LIGHT_ARMOR"]` | `BOW` & `LIGHT_ARMOR` diizinkan; `SWORD`, `SPEAR`, `SHIELD`, `HEAVY_ARMOR` ditolak otoritatif |
| Elyndra | `MAGE` | `["STAFF", "WAND"]` | `["NONE"]` | `["ROBE"]` | Selaras `HeroRole.MAGE` |
| Seraphine | `PRIEST` | `["STAFF"]` | `["HOLY_EQUIPMENT", "NONE"]` | `["ROBE"]` | `STAFF` pada Primary & `HOLY_EQUIPMENT` opsional pada Secondary sesuai `HeroRole.PRIEST` |
| Riven | `ARCHER` | `["BOW"]` | `["NONE"]` | `["LIGHT_ARMOR"]` | `BOW` & `LIGHT_ARMOR` diizinkan; `SWORD`, `SPEAR`, `SHIELD`, `HEAVY_ARMOR` ditolak otoritatif |

### 9.5 Verifikasi Phase 8C (Post-Fix Integration)
- **Phase 8C Dedicated Suite** (`tests/test_phase8c_hero_content.gd`): **28 / 28 PASS** (`0 FAILED`, `0 LEAKS`, mencakup C1–C28 termasuk default recruitment Phase 8C tanpa `recruit_knight`, authoritative Archer restriction Lyra & Riven, validasi Knight/Mage/Priest, warehouse/hero immutability saat equip ditolak, Daily Action TRAIN/REST 1x per day, Chemistry battle-only, Shared Warehouse conservation, Soldier deployment, Permadeath single gear return, dan Phase 8D Wave 1 & Wave 10 zero-regression).
- **Phase 8A, 8B & 8D Zero Regression**: Phase 8A **21 / 21 PASS**, Phase 8B **24 / 24 PASS**, Phase 8D **29 / 29 PASS** (behavior Phase 8D tidak berubah).
- **Existing Hero System Regression (Phase 4A–4H)**: **8 / 8 suites PASS** (**461 / 461 tests PASS**).
- **Full Regression Suite**: **38 / 38 unit & integration suites PASS** (**1.544 / 1.544 tests PASS, 0 FAILED**).
- **Prototype Scene Smoke Playtest** (`tests/test_playtest_smoke.gd`): **ALL PASS, 0 ERRORS**.
- **Status**: **`PASS` (`COMPLETED / VERIFIED`)** — 28/28 Phase 8C tests PASS + Manual Playtest PASS (Commit `c6ea339`).

---

## 10. Phase 8E — Content Integration (`PASS`)

> [!NOTE]
> Status: **`PASS` (`COMPLETED / VERIFIED`)** — Commit `33a3d92`, 24/24 Phase 8E tests PASS + Manual Playtest PASS.
> Seluruh integrasi memperluas sistem existing (`CombatEngine`, `CommanderCommand`, `ResourceLedger`, `GameStateSnapshot`, `HeroModel`, `GameCoordinator`, `GameController`, `PrototypeDebugView`) tanpa membuat manager/engine/model paralel.

### 10.1 Ringkasan Integrasi yang Diterapkan
- **Enemy `DEF` / `MDEF` Mitigation (`scripts/simulation/combat_engine.gd`)**:
  - Menambahkan `CombatEngine.calculate_mitigated_damage(raw_damage, defense_value)` berbasis konvensi hiperbolik existing (`100 / (100 + def)`).
  - Memisahkan kontribusi serangan fisik (`Soldiers`, `KNIGHT`, `ARCHER`) vs sihir (`MAGE`, `PRIEST`) di `_calculate_tactical_zone_defender_power()` tanpa mengubah `total_atk`.
  - Menerapkan mitigasi `DEF` dan `MDEF` dari `EnemyGroup.get_effective_combat_stats(enemy_groups)` khusus untuk musuh konten Phase 8 (`content_id != ""`), sehingga `Orc Berserker` (`DEF +50%`), `Crystal Golem` (`DEF/MDEF +50%`), dan `Dullahan` Skeleton Aura (`DEF +10%`) berdampak nyata di medan tempur sambil mempertahankan perilaku legacy Phase 6E (`content_id == ""`).
- **Bloodwing Bat Blood Drain (`scripts/simulation/combat_engine.gd`)**:
  - Mengatribusikan damage aktual pasca-mitigasi per grup secara proporsional sehingga `Bloodwing Bat` hanya memulihkan `100%` dari damage yang benar-benar dihasilkannya sendiri (tidak pernah dari Basic Bat di zona yang sama), baik saat menyerang defender maupun saat menyerang Wall (`actual_wall_dmg`).
- **Classified Monster Core & Per-ID Monster Material Persistence (`scripts/domain/model/resource_ledger.gd`, `scripts/domain/state/game_state_snapshot.gd`, `scripts/application/coordinators/game_coordinator.gd`, `scripts/presentation/controllers/game_controller.gd`)**:
  - Memperluas `ResourceLedger` secara atomik (`settle_classified_battle_loot`) untuk menyimpan `BASIC_MONSTER_CORE`, `ELITE_MONSTER_CORE`, `BOSS_MONSTER_CORE` (dengan invarian `MONSTER_CORE == BASIC + ELITE + BOSS`) serta `monster_materials_by_id` (`material.goblin_ear` .. `material.dullahan_reins`) terpisah ketat dari Monster Core dan tetap mempertahankan `get_all_resources().size() == 5` untuk kompatibilitas Phase 7.
  - Duplicate settlement protection berlaku penuh untuk Gold, Classified Cores, Aggregate Core, dan Per-ID Materials; Dullahan resurrection tidak pernah menggandakan Boss Core.
- **Auto-Resolve Reward Parity (`scripts/simulation/combat_engine.gd`)**:
  - `CombatEngine.simulate_battle()` kini menggunakan kembali `CombatEngine.calculate_classified_battle_rewards()` berbasis katalog Phase 8B sehingga auto-resolve menghasilkan `monster_cores_by_class`, `loot_monster_core`, dan `monster_materials_by_id` yang konsisten dengan pertempuran taktis.
- **Phase 8 Focus Target & Legacy Containment (`scripts/domain/command/commander_command.gd`, `scripts/simulation/combat_engine.gd`, `scripts/presentation/views/prototype_debug_view.gd`)**:
  - `CommanderCommand` menerima `enemy.*` dan `boss.*` sambil mempertahankan kompatibilitas target legacy (`ORC_FRONTLINE`, `enemy_group_*`).
  - `CombatEngine` memprioritaskan pencocokan `eg.content_id` sebelum fallback `enemy_type` / `group_id`.
  - Dropdown Battle `OptCmdTargetEntity` diisi secara dinamis dari grup musuh aktif (`FORTRESS`, `GATE`, `WALL`, lalu active `enemy.*`/`boss.*`) tanpa hardcoded `MINION/RAIDER/BRUTE/FLYER/SIEGE`.
- **Battle Header, Wave Preview, Battle Result & Tactical Equipment Loss (`scripts/presentation/views/prototype_debug_view.gd`, `scripts/application/coordinators/game_coordinator.gd`)**:
  - Battle header menampilkan `GELOMBANG`, `Family`, `Threat / Remaining`, dan `Boss Status` tanpa membocorkan Hidden Stage.
  - Wave Preview menampilkan nama musuh aktual (`Goblin x...`, `Skeleton x...`, `Dullahan`) dan distribusi lane (`LEFT/CENTER/RIGHT`) tanpa membocorkan Hidden Stage.
  - Battle Result menampilkan rincian non-zero `Basic/Elite/Boss Monster Core`, `material.*` per ID, serta precomputed tactical `equipment_lost`/`equipment_damaged` yang diterapkan tepat 1x pada `proceed_from_result()` tanpa double-roll.
- **Hero Content Stats & Lazy Registry Init (`scripts/domain/model/hero_model.gd`, `scripts/domain/content/hero_content_data.gd`, `scripts/application/coordinators/game_coordinator.gd`)**:
  - `HeroModel` & Hero Detail UI mengalirkan `MDEF`, `ASPD`, `Range`, `Archetype`, dan `Primary Skill` dari `HeroContentData` tanpa membuat combat framework baru.
  - `get_phase8d_wave_content()` dan `get_hidden_stage_for_wave()` kini menggunakan `_ensure_content_registry()` tunggal sehingga seluruh konten 8B + 8C + 8D selalu terdaftar.

### 10.2 Batasan Kompatibilitas & Catatan Lanjutan
- **Legacy Starter Heroes (`hero_alder`, `hero_lyra`)**: Sengaja dipertahankan pada `_init_default_domain_models()` demi menjaga kontrak 15+ test Phase 3–7; seluruh rekrutmen normal Mercenary Guild menggunakan 6 Hero konten Phase 8C (`hero.aldric` .. `hero.riven`).
- **Hero-Only Equipment Supply (`LIGHT_ARMOR`, `STAFF`, `WAND`, `ROBE`, `HOLY_EQUIPMENT`)**: Belum memiliki sumber supply starter/merchant (tidak menambahkan sistem merchant/crafting baru pada 8E; dicatat sebagai tugas balance/content lanjutan).

### 10.3 Verifikasi Phase 8E
- **Phase 8E Dedicated Suite** (`tests/test_phase8e_content_integration.gd`): **24 / 24 PASS** (`0 FAILED`, `0 LEAKS`, mencakup E1–E24).
- **Phase 8A–8D Zero Regression**: Phase 8A **21 / 21 PASS**, Phase 8B **24 / 24 PASS**, Phase 8C **28 / 28 PASS**, Phase 8D **29 / 29 PASS**.
- **Full Regression Suite**: **39 / 39 unit & integration suites PASS** (**1.568 / 1.568 tests PASS, 0 FAILED**).
- **Prototype Scene Smoke Playtest** (`tests/test_playtest_smoke.gd`): **ALL PASS, 0 ERRORS**.
- **Status**: **`PASS` (`COMPLETED / VERIFIED`)** — Commit `33a3d92` + Manual Playtest PASS.

---

## 11. Phase 8F — Content Balance & Verification (`PASS`) & Phase 8 Closure (`COMPLETED / CLOSED`)

> [!IMPORTANT]
> Status: **PHASE 8 — CONTENT IMPLEMENTATION: `COMPLETED / CLOSED`**.
> Seluruh sub-fase **8A, 8B, 8C, 8D, 8E, 8F** berstatus **`PASS` (`COMPLETED / VERIFIED`)**.
> **Phase 9 — Visual / UI / Pixel Art Integration** berstatus **`LOCKED / NOT STARTED`** (menunggu persetujuan eksplisit developer).

### 11.1 Audit Akhir & Keputusan Balance (`KEEP CURRENT BALANCE`)
Audit menyeluruh lintas **8A–8E** terhadap kontrak Wave 1–100, Hidden Stage internal, Monster & Boss mechanics, Hero roster/recruitment/restrictions, Soldier equipment & durability, Focus Target, Reward & Settlement parity, Legacy Containment, dan `ContentRegistry` single-source-of-truth menemukan **0 bug kontrak nyata**.

Sesuai prinsip **Phase 8F = Final Verification + Content Balance Safety Check (bukan redesign)**:
- Seluruh angka stat dan formula yang telah disetujui pada Phase 8A–8E **dipertahankan tanpa perubahan spekulatif**.
- `Legacy Starter Heroes` (`hero_alder`, `hero_lyra`) dan legacy compatibility APIs tetap dipertahankan demi zero-regression Phase 1–7, namun tidak lagi menjadi authority pada alur gameplay default Phase 8.

### 11.2 Balance Candidates — Future (Didokumentasikan, Belum Diimplementasikan)
Daftar berikut dicatat sebagai kandidat evaluasi balance/konten untuk iterasi lanjutan pasca-Phase 8 (bukan scope perubahan Phase 8F):
1. **Tuning `boss.dullahan` (`PROVISIONAL_CONFIG_CANDIDATE`)**: Evaluasi ulang base stats (`HP=800, ATK=32, DEF=18, MDEF=14, ASPD=0.85`) di lintas Wave 10–100 setelah sesi playtest panjang.
2. **Kurva Mitigasi `CombatEngine.ENEMY_DEFENSE_MITIGATION_K = 100.0`**: Kalibrasi konstanta mitigasi fisik/sihir terhadap pertumbuhan ATK hero & soldier pada wave lanjut.
3. **Supply Hero-Only Equipment (`LIGHT_ARMOR`, `STAFF`, `WAND`, `ROBE`, `HOLY_EQUIPMENT`)**: Sumber perolehan starter/merchant/crafting untuk hero Archer, Mage, dan Priest Phase 8C (belum tersedia di sistem merchant/blacksmith Phase 7; tidak ditambahkan pada Phase 8).
4. **Kurva Family Unlock, Lane Weight & Arrival Stagger Wave 1–100**: Evaluasi variasi ritme kemunculan 5 family dan jeda kedatangan antar-lane pada wave menengah–tinggi.
5. **Rotasi Boss Wave 20–100**: Penambahan Boss family lain di luar `boss.dullahan` ketika desain Boss lanjutan disetujui.
6. **UX Pasca-Wave 100**: Desain layar kemenangan kampanye atau mode *endless* setelah menyelesaikan batas MVP Wave 100.

### 11.3 Verifikasi Akhir Phase 8F & Exit Gate Phase 8
- **Phase 8F Dedicated Suite** (`tests/test_phase8f_balance_verification.gd`): **24 / 24 PASS** (`0 FAILED`, `0 LEAKS`, mencakup F1–F24: formula Threat Budget Wave 1–100, Boss Wave kelipatan 10, Hidden Stage 1..10 internal-only & zero UI leak, 1-family-per-wave lintas 100 wave tanpa Dragon, rasio 90/10 Basic/Elite lintas 100 wave, Dullahan delayed spawn 50% / Resurrection / Phase 2 / Skeleton Aura / Boss Core 1x, klasifikasi Monster Core & paritas agregat, seluruh 11 pemetaan `material.*` & pemisahan Core, mitigasi `DEF`/`MDEF`, seluruh 5 Elite traits aktif, Bloodwing self-heal + Wall Blood Drain, 6 Hero Phase 8C pada registry, equipment restrictions seluruh 4 role + permadeath gear return, soldier durability/Blacksmith repair/single-roll tactical loss, recruitment normal tanpa `recruit_knight` + TRAIN/REST + battle-only chemistry, Phase 8 Focus Target + Battle UI dropdown, tactical & auto-resolve reward parity + anti-duplicate settlement, legacy compatibility & containment, `Day != Wave`, seed deterministik lintas 100 wave, serta full `ContentRegistry.validate_all(true)` + round-trip serialisasi + 100-wave stress).
- **Ringkasan Dedicated Test Phase 8 (8A–8F)**:
  - Phase 8A (`test_phase8a_content_data_foundation.gd`): **21 / 21 PASS**
  - Phase 8B (`test_phase8b_enemy_boss_content.gd`): **24 / 24 PASS**
  - Phase 8C (`test_phase8c_hero_content.gd`): **28 / 28 PASS**
  - Phase 8D (`test_phase8d_wave_hidden_stage.gd`): **29 / 29 PASS**
  - Phase 8E (`test_phase8e_content_integration.gd`): **24 / 24 PASS**
  - Phase 8F (`test_phase8f_balance_verification.gd`): **24 / 24 PASS**
  - **Total Phase 8 Dedicated Tests**: **150 / 150 PASS (`0 FAILED`, `0 LEAKS`)**
- **Full Automated Regression Suite**: **40 / 40 unit & integration suites PASS** (**1.592 / 1.592 tests PASS, 0 FAILED, 0 LEAKS**).
- **Prototype Scene Smoke Playtest** (`tests/test_playtest_smoke.gd`): **ALL PASS, 0 ERRORS**.
- **Phase 8 Closure Status**: **`COMPLETED / CLOSED`** (8A–8F ALL `PASS`; Phase 9 `LOCKED / NOT STARTED`).

