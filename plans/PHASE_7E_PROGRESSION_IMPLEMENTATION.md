# Phase 7E — Fortress & Hero Progression Economy (Technical Implementation Reference)

**Status**: **COMPLETED / VERIFIED**  
**Test Suite**: `tests/test_phase7e_progression_economy.gd` (**54 / 54 PASS**)  
**Full Regression**: **29 / 29 Suites PASS (1.181 unit/integration tests + Prototype Scene Smoke Playtest PASS)**

---

## 1. Progression Architecture

Phase 7E menghubungkan progresi Benteng (`FortressModel`), 9 Fasilitas (`BuildingModel`), kapasitas benteng, dan ascension pahlawan (`HeroModel`) dengan otoritas ekonomi Phase 7A–7D tanpa menduplikasi economy manager, warehouse, atau domain model:

```
UI / Test Caller (PrototypeDebugView)
        │
        ▼
GameController (thin delegation boundary)
        │
        ▼
GameCoordinator (Central Orchestration, State Locks, Atomic Rollback)
        ├──► ProgressionRules (Pure Stateless Domain Rules & Centralized Provisional Config)
        ├──► ResourceLedger (SINGLE SOURCE OF TRUTH untuk seluruh 5 resource kanonikal)
        └──► Existing Domain Models (Extended in-place)
               • BuildingModel (9 fasilitas Lv 1–5)
               • FortressModel (max_hp, armor, upgrade_tier, wall_max_hp, gate_max_hp)
               • PopulationModel (housing_capacity, soldier/worker conservation)
               • HeroModel (current_star, potential_star, ascend, train)
               • EconomyManager (blacksmith repair discount integration)
```

---

## 2. Building Upgrade Rules & Fortress Progression

- **9 Bangunan Kanonikal (Level 1 → Level 5)**:
  `fortress_main`, `wall_outer`, `gate_main`, `barracks`, `blacksmith`, `warehouse`, `training_facility`, `mercenary_guild`, `construction_area`.
- **Fortress Level Gate (Dependency Sederhana)**:
  - `fortress_main` dapat ditingkatkan secara independen dari Lv 1 → Lv 5.
  - Seluruh 8 gedung lain mewajibkan `target_level <= fortress_main.level`.
- **Fortress, Wall & Gate Structural Progression**:
  - `fortress_main`: `+250 max_hp` (dan `+250 current_hp`), `+10 armor`, `upgrade_tier = level`, `+10 housing_capacity` per level.
  - `wall_outer`: `+150 wall_max_hp` (dan `+150 wall_hp`) per level via `FortressModel.upgrade_wall()`.
  - `gate_main`: `+100 gate_max_hp` (dan `+100 gate_hp`) per level via `FortressModel.upgrade_gate()`.
- **Construction Compatibility**:
  - Jalur `start_construction()` / `advance_construction()` / `cancel_construction()` Phase 5/7C tetap dipertahankan 100% backward-compatible.
  - Saat `advance_construction()` mencapai target dan memanggil `b.upgrade()`, `_apply_building_level_effect(b)` yang sama dipanggil sehingga efek stat & kapasitas identik dengan `upgrade_building()`.

---

## 3. Capacity Progression (Deterministik)

| Kapasitas | Bangunan Pengendali | Lv 1 | Lv 2 | Lv 3 | Lv 4 | Lv 5 | Penegakan |
|---|---|:---:|:---:|:---:|:---:|:---:|---|
| **Soldier Capacity** | `barracks` | 18 | 28 | 40 | 55 | 75 | `GameCoordinator.recruit_soldier()` |
| **Worker Capacity** | `construction_area` | 18 | 24 | 32 | 42 | 55 | `GameCoordinator.convert_civilian_to_worker()` |
| **Warehouse Capacity** | `warehouse` | 100 | 150 | 220 | 300 | 400 | Query & read-model (tanpa merusak konservasi gear) |
| **Hero Roster Capacity** | `mercenary_guild` | 6 | 8 | 10 | 12 | 15 | `GameCoordinator.can_recruit_hero()` / `recruit_hero()` |
| **Housing Capacity** | `fortress_main` | 30 | 40 | 50 | 60 | 70 | `PopulationModel.housing_capacity` |
| **Training EXP Yield** | `training_facility` | 40 | 50 | 60 | 70 | 80 | `GameCoordinator.train_hero()` |
| **Blacksmith Bonus Discount** | `blacksmith` | +0% | +5% | +10% | +15% | +20% | `GameCoordinator.get_blacksmith_discount()` (total cap kanonikal 60% — *7E corrective compatibility fix*) |

Invarian populasi kanonikal tetap terjaga 100%: $\text{Total Population} = \text{Civilians} + \text{Workers} + \text{Soldiers}$.

---

## 4. Hero Ascension Integration

- `current_star` dan `potential_star` tetap terpisah tegas (`current_star <= potential_star <= 5`).
- Biaya Gold kanonikal **tidak diubah**: `current_star * 150 Gold` (`150`, `300`, `450`, `600`).
- Syarat material tambahan bintang tinggi (terpusat di `ProgressionRules`):
  - `1★ → 2★`: `150 Gold` (0 material — 100% kompatibel Phase 4B–7C).
  - `2★ → 3★`: `300 Gold` (0 material — 100% kompatibel Phase 4H).
  - `3★ → 4★`: `450 Gold` + `1 RARE_MATERIAL` (**PROVISIONAL / CONFIG CANDIDATE**).
  - `4★ → 5★`: `600 Gold` + `2 RARE_MATERIAL` + `1 MONSTER_CORE` (**PROVISIONAL / CONFIG CANDIDATE**).
- Seluruh perilaku hero eksisting (EXP, level cap `current_star * 10`, fatigue, morale, chemistry, death/permadeath, equipment persistence) tidak diubah.

---

## 5. Economy Costs & Klasifikasi Balancing

### Building Upgrade Costs (`ProgressionRules.PROVISIONAL_BUILDING_UPGRADE_COSTS`)

| Transisi Level | Gold | `BASIC_MATERIAL` | `RARE_MATERIAL` | Klasifikasi |
|:---:|:---:|:---:|:---:|:---|
| **Lv 1 → Lv 2** | 75 | 5 | 0 | **PROVISIONAL / CONFIG CANDIDATE** |
| **Lv 2 → Lv 3** | 160 | 12 | 0 | **PROVISIONAL / CONFIG CANDIDATE** |
| **Lv 3 → Lv 4** | 320 | 20 | 1 | **PROVISIONAL / CONFIG CANDIDATE** |
| **Lv 4 → Lv 5** | 600 | 35 | 2 | **PROVISIONAL / CONFIG CANDIDATE** |

### Ringkasan Klasifikasi Nilai
- **CANONICAL (Untouched)**: Hero recruitment `500 Gold`, Hero ascension Gold `current_star * 150 Gold`, Structure repair `ceil(HP * 0.15)`, Equipment repair tier costs, Upkeep salaries, Housing base `30`, Training Lv 1 `40 EXP`.
- **PROVISIONAL / CONFIG CANDIDATE**: Seluruh tabel biaya upgrade bangunan Lv 1–5, syarat material ascension `3★→4★` dan `4★→5★`, kurva kapasitas bangunan, bonus stat HP/Armor benteng/wall/gate, bonus EXP training Lv 2–5, dan bonus diskon blacksmith Lv 2–5.
- **COMPATIBILITY**: Jalur `start_construction(id, 50, 100)` dan level 1 defaults (`0%` bonus diskon blacksmith, `40 EXP` training, `18` soldier cap, `6` roster cap).

---

## 6. State Locks, Atomicity & Snapshot Behavior

- **State Locks**:
  - **Diizinkan**: `PREPARATION`, `RECOVERY`, `WAVE_PREVIEW`.
  - **Ditolak Mutlak**: `BATTLE` (Battle Lock), `GAME_OVER` (Game Over Freeze), `RESULT`, `BOOT`.
- **Atomicity & Conservation**:
  - `upgrade_building_with_result()` dan `ascend_hero_with_result()` menggunakan `ResourceLedger.spend_resources(costs)` secara atomik.
  - Jika mutasi level/bintang atau post-condition invariant gagal, dilakukan rollback total (`add_resources(costs)` + pemulihan level/star).
  - Konservasi mutlak: $\text{Resource}_{\text{before}} = \text{Resource}_{\text{after}} + \text{cost}$ saat sukses; $\text{before} == \text{after}$ pada seluruh resource dan state saat gagal.
- **Snapshot & Clone**:
  - `GameStateSnapshot.progression_data` menyimpan read-model kapasitas & progresi dengan `.duplicate(true)` penuh.
  - `buildings_data` diperkaya dengan `next_upgrade_cost`, `meets_fortress_requirement`, dan `can_upgrade_now`.
  - `GameCoordinator._init()` memulihkan level bangunan, stat benteng, kapasitas housing, dan progresi hero dari snapshot secara deterministik, kompatibel 100% dengan `SaveSnapshotDto` v1.

---

## 7. Test Coverage Summary

Dedicated suite [tests/test_phase7e_progression_economy.gd](file:///d:/fortress_game/tests/test_phase7e_progression_economy.gd) mencakup **54 pengujian otomatis** dalam 17 kelompok (Group A–Q):
- Building Level Model (3), Upgrade Cost (4), Resource Requirements (4), Atomicity & Conservation (3), Fortress/Wall/Gate (4), Barracks & Soldier Cap (3), Blacksmith (3), Warehouse (2), Training Facility (3), Mercenary Guild & Construction Area (3), Hero Progression Preservation (4), Ascension Economy (4), State Locks (3), Snapshot/Clone/DTO (3), Integration Merchant/Construction/UI (3), Determinism (2), Stress & 50-Wave Lifecycle (3).
