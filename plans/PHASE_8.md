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
| **8A** | **Content Data Foundation** | `COMPLETED / VERIFIED` | Fondasi data-driven murni (`ContentId`, Enemy/Boss/Hero/Wave/Hidden Stage schemas, `ContentRegistry`, validasi ketat, kompatibilitas serialisasi/snapshot, dan suite test 8A — 21/21 PASS; Full Regression 35/35 suites / 1.457 tests PASS; Smoke Playtest ALL PASS). |
| **8B** | **Enemy & Boss Design Gate** | `DESIGN GATE (LOCKED)` | Diskusi desain & persetujuan roster enemy final (jumlah, nama, role, stat, behavior, movement, attack pattern, traits, threat, reward, lane behavior, counter/weakness, elite/variant) serta boss kelipatan 10 (jumlah, roster, behavior, special mechanics, stats, threat, reward, interaksi enemy biasa, wave preview). Baseline 6 enemy eksisting hanya sebagai referensi, bukan roster final. |
| **8C** | **Hero Content** | `LOCKED` | Mengisi roster awal **6 Hero** menggunakan existing Hero System Phase 4 (Hero Domain, progression, skills/talent foundation, equipment compatibility, recruitment/roster) tanpa membuat Hero System kedua. |
| **8D** | **Wave & Hidden Stage Design Gate** | `DESIGN GATE (LOCKED)` | Diskusi desain & persetujuan enemy pool progression, threat budget progression, difficulty curve, enemy composition, lane distribution, arrival timing, special traits, boss composition, randomization rules, reward progression, wave preview info, dan interaksi Day system. Stage tetap internal/tersembunyi dari player. |
| **8E** | **Content Integration** | `LOCKED` | Integrasi konten 8B–8D ke existing systems: `WaveGenerator`, `CombatEngine`, enemy spawning, hero roster & recruitment, Wave Preview, Day progression, Economy rewards, Monster Core, Threat Budget, dan Battle Result tanpa rewrite engine. |
| **8F** | **Content Balance & Verification** | `LOCKED` | Validasi konten menyeluruh, duplicate ID check, invalid reference check, simulasi 100-wave, verifikasi boss-wave kelipatan 10, verifikasi reward, difficulty sanity check, full regression, prototype smoke test, manual playtest, dan Phase 8 Exit Gate. |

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

## 7. Next Sub-Phase Gate

Setelah **Phase 8A** dinyatakan selesai: **HARD STOP**.
Tahap berikutnya adalah:
> **PHASE 8B — ENEMY & BOSS DESIGN GATE**
yang wajib dimulai dengan diskusi desain bersama developer sebelum perintah implementasi dibuat.
