# Fortress Game

Sebuah game bergenre **Pixel-Art Fantasy Fortress Management / Strategy Simulation** yang dirancang untuk platform mobile Android dengan prinsip arsitektur yang bersih, modular, dan performan.

---

## 📌 Ringkasan Proyek

- **Nama Proyek**: Fortress Game (`fortress_game`)
- **Genre**: Pixel-Art Fantasy Fortress Management / Strategy Simulation
- **Engine**: Godot Engine (Godot 4)
- **Target Platform**: Mobile Android (*PC digunakan sebagai development/testing environment*)
- **Development Environment**: VS Code, Antigravity AI, Godot Editor, Git + GitHub
- **Repository**: [https://github.com/AchmadKing/fortress_game.git](https://github.com/AchmadKing/fortress_game.git)

---

## ⚙️ Development Principle

> **"Setup first. Development later."**

Tujuan tahap ini adalah membuat proyek mudah dikembangkan, mudah dipahami AI, mudah dipelihara, dan memiliki urutan pekerjaan yang terstruktur secara jelas.

---

## 🚦 Status Pengembangan

- **Fase Selesai**:
  - `Phase 0 — Workspace & Development Environment Setup`: **COMPLETED**
  - `Phase 1 — Core Game Architecture`: **COMPLETED / APPROVED**
  - `Phase 2 — Mathematical / Systems Prototype`: **COMPLETED**
  - `Phase 3 — Gameplay Prototype`: **COMPLETED**
  - `Phase 4 — Hero System`: **COMPLETED / CLOSED**
  - `Phase 5 — Fortress & Management Systems`: **COMPLETED / CLOSED**
  - `Phase 6 — Tactical Battle & Battlefield Systems`: **COMPLETED / CLOSED**
    - 7 zona kanonikal medan laga (`OUTER_FIELD` s/d `FORTRESS`).
    - Simulasi battle deterministik berbasis tick clock & kontrol tempo (Pause, Speed 1x/2x/4x, Step Tick, Instant Resolve).
    - Formasi taktis (`BALANCED`, `DEFENSIVE`, `AGGRESSIVE`), partisipasi eksklusif Party 1, dan mekanika aura kepemimpinan & chemistry.
    - Eksekusi 7 perintah komandan (`ADVANCE`, `MOVE`, `HOLD_POSITION`, `RETREAT`, `PROTECT`, `FOCUS_TARGET`, `FOLLOW`).
    - *Damage routing* struktural (Tembok $\rightarrow$ Gerbang $\rightarrow$ Benteng Utama) dan resolusi korban serdadu & pahlawan (*permadeath*).
    - Tactical Battle UI terintegrasi (`PrototypeDebugView`) dengan validasi interaktif dan telemetri real-time.
  - `Phase 7 — Economy & Progression`: **COMPLETED / CLOSED** (370 dedicated Phase 7 tests PASS; 31/31 Full Regression suites / 1.347 tests + Smoke Playtest ALL PASS)
    - `Sub-Phase 7A — Resource Authority & Economy Domain Model`: **COMPLETED / VERIFIED** (27/27 tests PASS; `ResourceLedger` Single Source of Truth untuk 5 sumber daya kanonikal: Gold, Monster Core, Monster Material, Basic Material, Rare Material).
    - `Sub-Phase 7B — Battle Reward Settlement & Loot Engine`: **COMPLETED / VERIFIED** (35/35 tests PASS; settlement Victory atomik, Defeat 0 reward, proteksi `GAME_OVER` & duplikasi `settlement_id`).
    - `Sub-Phase 7C — Expense Normalization & Dynamic Sinks`: **COMPLETED / VERIFIED** (38/38 tests PASS; normalisasi upah, reparasi struktur/equipment, rekrutmen/ascension, konstruksi, dan penalti moral defisit berlantai $\ge 30$).
    - `Sub-Phase 7D — Merchant & Supply Depot System`: **COMPLETED / VERIFIED** (50/50 tests PASS; `MerchantModel` 4–6 slot deterministik `BASIC_MATERIAL`/`RARE_MATERIAL`, pembelian atomik, tanpa timer real-time/arbitrase).
    - `Sub-Phase 7E — Fortress & Hero Progression Economy`: **COMPLETED / VERIFIED** (55/55 tests PASS; `ProgressionRules`, upgrade atomik 9 fasilitas Lv 1–5, kapasitas deterministik, ascension bintang tinggi `3★→5★`, dan cap diskon Blacksmith kanonikal **60%**).
    - `Sub-Phase 7F — Economy & Merchant UX Integration`: **COMPLETED / VERIFIED** (50/50 tests PASS; Treasury Card, Economy Summary, Upkeep Telemetry read-only, Merchant UX, Progression/Ascension preview, Training EXP dinamis, Blacksmith 60%, state locks, touch target $\ge 44 \times 44$ px).
    - `Sub-Phase 7G — Full Economy Verification & Phase 7 Exit Gate`: **COMPLETED / VERIFIED** (115/115 tests PASS; audit hardening `GAME_OVER`, simulasi stres 50 gelombang deterministik, Full Regression 31/31 suites / 1.347 tests PASS, Smoke Playtest ALL PASS; dokumentasi `plans/PHASE_7G_FULL_VERIFICATION.md`).
  - `Phase 8 — Content Implementation`: **COMPLETED / CLOSED** (150/150 Phase 8 tests PASS; 40/40 regression suites PASS / 1.592/1.592 tests PASS; 0 FAILED; 0 LEAKS; Smoke Playtest PASS; dokumentasi `plans/PHASE_8.md`)
    - `Sub-Phase 8A — Content Data Foundation`: **PASS** (21/21 tests PASS; `ContentId`, Enemy/Boss/Hero/Wave/Hidden Stage schemas, dan `ContentRegistry`).
    - `Sub-Phase 8B — Enemy & Boss Content`: **PASS** (24/24 tests PASS + Manual Playtest PASS; 5 Basic, 5 Elite, 1 Boss `Dullahan`, Monster Family/Type/Class taxonomy, Threat Cost, 5 Elite traits, Monster Core vs separate Monster Material).
    - `Sub-Phase 8C — Hero Content`: **PASS** (28/28 tests PASS + Manual Playtest PASS; 6 Hero final `Aldric`, `Kael`, `Lyra`, `Elyndra`, `Seraphine`, `Riven`, authoritative equipment restrictions lintas 4 role, dan default runtime recruitment Phase 8C tanpa `recruit_knight`).
    - `Sub-Phase 8D — Wave & Hidden Stage System`: **PASS** (29/29 tests PASS + Manual Playtest PASS; Threat Budget `ceil(wave / 5) * 200`, 1-family-per-wave, 90/10 Basic/Elite, Boss setiap kelipatan 10, Hidden Stage internal `Stage 1..10`, Wave 1–100 MVP, dan full default gameplay wiring).
    - `Sub-Phase 8E — Content Integration`: **PASS** (24/24 tests PASS + Manual Playtest PASS; Enemy `DEF`/`MDEF` mitigation, Bloodwing Bat proportional & Wall Blood Drain, `ResourceLedger` classified Monster Cores + per-ID Monster Materials settlement, auto-resolve reward parity, dynamic Phase 8 Focus Target, Battle/Preview/Result UI metadata, dan single `_ensure_content_registry()`).
    - `Sub-Phase 8F — Content Balance & Verification`: **PASS** (24/24 tests PASS; audit akhir lintas 8A–8E, simulasi 100-wave deterministik, validasi penuh `ContentRegistry`, `KEEP CURRENT BALANCE` + catatan `BALANCE CANDIDATES — FUTURE`, 40/40 regression suites / 1.592/1.592 tests PASS, 0 FAILED, 0 LEAKS, Smoke Playtest PASS).
- **Fase Aktif & Berikutnya**:
  - `Phase 9 — Visual / UI / Pixel Art Integration`: **IN PROGRESS (Planning & Validation Only)**
    - `Phase 9A — Visual Foundation & Asset Audit`: **APPROVED** (`plans/PHASE_9A_VISUAL_FOUNDATION.md`, `plans/PHASE_9_ASSET_INVENTORY.md`)
    - `Phase 9B — Visual Layout & Technical Validation`: **IN PROGRESS** (`plans/PHASE_9B_VISUAL_LAYOUT.md` — validasi tata letak Camera B, framing viewport, kepadatan unit, spesifikasi koordinat, serta migrasi arsitektur **Setiap Monster = Entitas Individual**: **M1–M3** `Developer Approved` [`dfce87e`], **M4A** `Developer Approved / CLOSED` [`9627e4f`, Manual Godot Verification PASS — detached snapshot `≤ 512`, full-population exact `entity_id` targeting, 6 tactical zones + separate `OUTER_FIELD`, Wall-only defense HP tanpa kartu `GATE`/`FORTRESS`]; **Free 2D Movement & Pathfinding Architecture** [`plans/PHASE_9B_MOVEMENT_ARCHITECTURE.md`] **DECISIONS APPROVED (15 Dec 2026)**: `36 × 28 WU`, `10 Hz`, Spawn `0.5–4.0 WU` (`APPROVED`), Whole-Wall Multi-Cell Goal (`APPROVED`, MV2), Physical Monster Collision (`APPROVED` requirement; collision algorithm/CCD, radius, extreme-density policy, domain, MV1/MV2 stage & Wall engagement depth `C1–C6` `PENDING DEVELOPER APPROVAL`), Retreat `R4`, Tie-Break Player > Wall `0.05 WU`, urutan resmi **S1** `MV1 → MV2 → MV3 → MV4 → M4B/MV5 → M4C → M5 → MV6`; **MV1** `SPECIFICATION ONLY / PENDING DEVELOPER APPROVAL` *(audited: dual-clock `10 Hz` / `1 Hz` parity, `10:1` combat bridge, 11 test groups)*, **MV2–MV6 / M4B–M5** `NOT STARTED`)
    - `Phase 9C dan seterusnya`: **LOCKED / NOT STARTED**
  - `Phase 10 — Save/Load, Mobile Optimization & Polish`: **LOCKED**

> [!NOTE]
> **Catatan Visual Pertempuran & Arah Desain Phase 9:**
> Implementasi Phase 6–8 fokus pada simulasi logika taktis, ekonomi, konten, serta prototipe UI wireframe (`PrototypeDebugView`) dengan aturan gameplay aktif: **Wall-only HP**, **6 zona pertahanan logis** (3 jalur × 2 baris kedalaman), dan **pendekatan musuh dari Utara ke Selatan**. Lapisan visual **Phase 9** (*9A `APPROVED`, 9B `IN PROGRESS`, 9C+ `LOCKED / NOT STARTED`*) dirancang menggunakan gaya **Modern Pixel Art** dengan kamera medan laga **Camera B — Vertical-Centered Isometric** (*FINAL*: Northern Approach di atas-tengah, Wall di bawah-tengah; murni lapisan presentasi tanpa mengubah logika gameplay), di mana seluruh aset pixel art diproduksi secara **manual oleh developer**.

Rincian perencanaan dan aturan proyek dapat dilihat pada:
- [Roadmap Pengembangan](plans/ROADMAP.md)
- [Status Fase Aktif](plans/CURRENT_PHASE.md)
- [Fondasi Visual Phase 9A (APPROVED)](plans/PHASE_9A_VISUAL_FOUNDATION.md)
- [Inventaris Aset Phase 9 (APPROVED)](plans/PHASE_9_ASSET_INVENTORY.md)
- [Validasi Layout & Teknis Phase 9B (IN PROGRESS)](plans/PHASE_9B_VISUAL_LAYOUT.md)
- [Arsitektur Free Movement & Pathfinding Phase 9B (DECISIONS APPROVED / MV1 SPECIFICATION ONLY)](plans/PHASE_9B_MOVEMENT_ARCHITECTURE.md)
- [Rencana Arsitektur Phase 8 (Content Implementation)](plans/PHASE_8.md)
- [Rencana Arsitektur Phase 7 (Ekonomi & Progresi)](plans/PHASE_7_ECONOMY_PROGRESSION_PLAN.md)
- [Rencana Arsitektur Phase 6 (Tactical Battle)](plans/PHASE_6_TACTICAL_BATTLE_PLAN.md)
- [Aturan Kerja Pengembangan (AGENTS.md)](AGENTS.md)
- [Changelog Proyek](plans/CHANGELOG.md)

---

## 🚀 Rencana Fitur Utama (High-Level Future Concept)
- Sistem pertahanan benteng
- Manajemen sumber daya & fasilitas
- Mekanik strategi pertahanan gelombang musuh (*wave strategy*)

---

## 🛠️ Instalasi & Menjalankan
1. Clone repository:
   ```bash
   git clone https://github.com/AchmadKing/fortress_game.git
   ```
2. Buka folder proyek di **Godot Engine 4.x**.
3. Buka proyek di editor atau VS Code untuk development.
