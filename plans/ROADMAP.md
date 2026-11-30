# Project Roadmap — Fortress Game

High-level roadmap pengembangan proyek `fortress_game`.

> **IMPORTANT**:
> Dokumen ini adalah peta jalan tingkat tinggi (HIGH-LEVEL ONLY).
> Fase berikutnya hanya boleh dimulai setelah ada **explicit approval** dari developer.
> Jangan mengembangkan detail implementasi atau memulai coding untuk fase berikutnya tanpa persetujuan.

---

## Phase 0 — Workspace & Development Environment
- **Status**: COMPLETED
- **Tujuan**:
  - Project directory structure
  - Git / GitHub repository setup & safety
  - Godot project configuration baseline
  - Antigravity ↔ Godot development workflow
  - Development rules (`AGENTS.md`)
  - Planning & documentation structure (`plans/`, `docs/`)

## Phase 1 — Core Game Architecture
- **Status**: COMPLETED
- **Tujuan**:
  - Mendefinisikan arsitektur inti game berdasarkan konsep desain yang disetujui;
  - Menentukan pembagian tanggung jawab (*responsibility boundaries*) antar sistem;
  - Menentukan aliran data (*data flow*) dan hierarki dependensi antar sistem;
  - Menentukan struktur data domain inti yang minimal dan esensial;
  - Menentukan batas tegas antara presentation/UI, game logic, simulasi, data, dan persistence;
  - Menentukan pendekatan komunikasi antar sistem setelah analisis kebutuhan teknis;
  - Membangun baseline arsitektur yang ringan (*lightweight*), hemat memori, dan optimal untuk platform target mobile Android serta hardware development yang terbatas.

## Phase 2 — Mathematical / Systems Prototype
- **Status**: COMPLETED
- **Tujuan**: Memvalidasi formula angka dasar, stat scaling, dan simulasi logic tanpa visual berat.
  - Empat corrective items review selesai (sinkronisasi roadmap, penghapusan passive income & production worker, perbaikan model kuantitas equipment, implementasi equipment loss & survival hero deterministik).
  - Seluruh pengujian headless (21/21 Phase 2 tests, 5/5 Phase 1 regression tests) tervalidasi lulus.
  - Simulasi 100-wave stabil tanpa eksploit ekonomi maupun death spiral.

## Phase 3 — Gameplay Prototype
- **Status**: COMPLETED
- **Tujuan**: Prototipe interaksi gameplay minimum yang dapat dimainkan (*playable prototype*) di Godot Editor berbasis arsitektur Phase 1 dan sistem matematika Phase 2.
  - **Phase 3A — Baseline & Stabilization**: **COMPLETED** (Commit `2452397`)
    - Gameplay State Machine terintegrasi (`BOOT` s/d `GAME_OVER`).
    - Kontrol persiapan (alokasi pekerja 4 tugas sah, rekrutmen serdadu zero-sum).
    - Kontrol tempo battle (pause, resume, speed 1x/2x/4x) dan pengiriman 6 commander commands intent.
    - Scene prototype playable (`scenes/prototype/main_prototype.tscn`) & debug HUD.
    - Seluruh pengujian regression Phase 1 (5/5), Phase 2 (21/21), Phase 3 (11/11), dan Playtest Smoke 100% PASS.
  - **Phase 3B — Soldier Deployment & Temporary Equipment Management**: **COMPLETED** (Commit `4f01bfe`)
    - Alokasi perlengkapan sementara berbasis gelombang (*temporary wave deployment*), bukan kepemilikan permanen.
    - Konfigurasi regu agregat: Soldier Count, Primary Weapon (Wajib), Secondary Weapon (Opsional), Armor (Opsional).
    - Seleksi perlengkapan sadar stok (*stock-aware selection*) dan reservasi seketika (*immediate reservation*).
    - Derivasi peran prajurit dinamis per gelombang (Sword $\rightarrow$ Swordsman, Sword+Shield $\rightarrow$ Shield Infantry, dll.).
    - Kembalinya gear selamat ke gudang pasca-wave (aus normal & 65% gear korban rusak kembali; 35% gear korban hancur permanen per Phase 2).
    - Prajurit selamat kembali ke kolam prajurit benteng; prajurit gugur terpotong permanen.
    - Penegakan ketat invariant konservasi: $\text{Total Owned} = \text{Warehouse} + \text{Reserved Deployment}$.
    - Test Suite Phase 3B: 27/27 PASSED, 0 FAILED. Zero regression pada Phase 1, Phase 2, dan Phase 3A.
  - **Phase 3C — Hero Equipment Foundation**: **COMPLETED** (Commit `1d3d51d`)
    - Slot perlengkapan minimal Hero (Primary Weapon, Secondary, Armor) terintegrasi dengan gudang senjata benteng bersama.
    - Kepemilikan perlengkapan persisten lintas gelombang bagi hero yang bertahan hidup.
    - Pengembalian perlengkapan hero ke gudang benteng secara otomatis saat permadeath (tepat 1 kali).
    - Proteksi Battle Lock selama simulasi pertempuran aktif.
    - Test Suite Phase 3C: 22/22 PASSED, 0 FAILED. Zero regression pada seluruh fase sebelumnya.
  - **Phase 3D — Prototype UX & Interaction Polish**: **COMPLETED (INCL. FOLLOW-UP CORRECTIONS)** (Commits `463f91c`, `ba3c0c5`)
    - State & Phase guidance banner kontekstual pada header (`BOOT`, `PREPARATION`, `WAVE_PREVIEW`, `BATTLE`, `RESULT`, `RECOVERY`, `GAME_OVER`).
    - Soldier Deployment Builder: custom count, primary weapon, secondary weapon, armor, preview derivasi peran dinamis, dan verifikasi ketersediaan stok & prajurit seketika.
    - Active Deployment Groups List: tampilan transparan rincian regu, tombol Edit/Reconfigure atomik dengan rollback otomatis jika gagal, dan tombol Cancel/Remove untuk pengembalian instan.
    - Hero Equipment UX: Hero roster interaktif dengan tombol Equip, Unequip, dan Swap sadar stok gudang bersama serta proteksi Battle Lock.
    - Shared Warehouse Transparency: tabel telemetri konservasi gudang bersama membuktikan $\text{Warehouse} + \text{Hero-held} + \text{Soldier-reserved} == \text{Total Owned}$.
    - Eliminasi dead-end interaction & feedback banner aksi sukses/gagal yang informatif.
    - Hasil dan pemulihan (Result & Recovery) komprehensif: evaluasi kerusakan benteng, korban serdadu, status pahlawan, return gear hero permadeath, dan kepastian gear serdadu bersifat sementara.
    - Follow-up corrections: tampilan `Deployed Soldiers: <sum>` terpisah dari kolam cadangan prajurit; aturan durabilitas serdadu selamat (kembali 100% usable); resolusi korban (35% musnah, 65% rusak berat); reparasi Pandai Besi berbasis Gold dengan diskon alokasi pekerja; penegakan invariant konservasi stok usable vs damaged.
    - Test Suites: Phase 3D interaction (10/10 PASS) + Follow-up corrections (23/23 PASS).
  - **Phase 3E — Final Prototype Verification & Phase 3 Exit Gate**: **COMPLETED**
    - Verifikasi ketat 15 kriteria integritas fungsional melalui `tests/test_phase3e_final_verification.gd` (15/15 PASS, 0 FAIL).
    - Simulasi stres 20 wave berturut-turut lulus 100% tanpa crash, kebocoran memori, pertumbuhan array tak terbatas, atau pelanggaran invariant gudang bersama.
    - Scene Smoke Playtest terintegrasi di Godot SceneTree: ALL PASS, 0 ERRORS.
    - Full regression across all 9 suites: 134 unit/integration tests PASSED + 1 Scene Smoke Playtest suite (100% PASS).
    - Seluruh 16 kriteria gerbang keluar (*Phase 3 Exit Gate*) terpenuhi.
    - Phase 3 resmi DITUTUP (*CLOSED*).

## Phase 4 — Hero System
- **Status**: COMPLETED / CLOSED
- **Tujuan**: Struktur dan sistem hero/karakter mendalam (talent tree, active/passive skills, recruitment/tavern, ascension). Spesifikasi teknis: [docs/design/PHASE_4_HERO_SYSTEM_PLAN.md](file:///d:/fortress_game/docs/design/PHASE_4_HERO_SYSTEM_PLAN.md).
  - **Phase 4A — Hero Domain & Lifecycle Foundation**: COMPLETED / VERIFIED
  - **Phase 4B — Hero Progression & EXP**: COMPLETED / VERIFIED
  - **Phase 4C — Hero Recruitment & Roster Management**: COMPLETED / VERIFIED / CLOSED
  - **Phase 4D — Hero Training / Fatigue / Morale**: COMPLETED / VERIFIED
  - **Phase 4E — Hero Skills & Talent Foundation**: COMPLETED / VERIFIED
  - **Phase 4F — Hero Chemistry & Party Management**: COMPLETED / VERIFIED / CLOSED
  - **Phase 4G — Hero Management UX**: COMPLETED / VERIFIED
  - **Phase 4H — Hero System Integration & Verification**: COMPLETED / VERIFIED / CLOSED

## Phase 5 — Fortress & Management Systems
- **Status**: COMPLETED / CLOSED
- **Tujuan**: Membangun fondasi sistem manajemen benteng inti sebelum pertempuran Phase 6. Spesifikasi teknis: [docs/design/PHASE_5_FORTRESS_MANAGEMENT_PLAN.md](file:///d:/fortress_game/docs/design/PHASE_5_FORTRESS_MANAGEMENT_PLAN.md).
  - Pengarsipan dan indeks wireframe low-fi layar utama benteng (`docs/design/wireframes/fortress-main-screen/`).
  - Pertahanan benteng: integritas struktural, Tembok Pertahanan (Wall HP), dan Gerbang Utama (Gate HP).
  - Manajemen populasi zero-sum: konservasi mutlak $\text{Total} = \text{Civilians} + \text{Workers} + \text{Soldiers}$.
  - Model tenaga kerja `WorkerModel`: alokasi 4 tugas kanonikal (`IDLE`, `BLACKSMITH`, `REPAIR`, `CONSTRUCTION`), pelestarian invarian, moral, dan derivasi produktivitas ($0.50$ s/d $1.25$).
  - Fasilitas & gedung `BuildingModel`: 9 fasilitas kanonikal (`FORTRESS`, `WALL`, `GATE`, `BARRACKS`, `BLACKSMITH`, `WAREHOUSE`, `TRAINING_FACILITY`, `MERCENARY_GUILD`, `CONSTRUCTION_AREA`), level $1–5$.
  - Sistem reparasi struktur atomik: pemotongan emas kas ($0.15 \text{ Gold/HP}$) dan pemulihan HP struktur seketika dengan rollback.
  - Sistem konstruksi gedung: proyek pembangunan bertahap dengan pekerja konstruksi, auto-upgrade saat rampung, dan refund 100% saat dibatalkan.
  - Prototipe antarmuka manajemen berbasis tata letak wireframe pada `PrototypeDebugView` dengan tombol `Start Battle` dinonaktifkan (milik Phase 6).
  - Integrasi serialisasi telemetri `GameStateSnapshot` dan isolasi memori kloning mendalam.
  - Verifikasi: 82/82 tests PASS (inklusif 100-cycle management stress test), 677/677 Full Regression PASS across 17 suites, Scene Smoke Playtest ALL PASS.

## Phase 6 — Tactical Battle & Battlefield Systems
- **Status**: COMPLETED / CLOSED
- **Tujuan**: Membangun sistem simulasi pertempuran taktis real-time yang dapat diamati dan diarahkan (Football Manager style) berbasis 7 zona medan perang, 6 perintah taktis komandan, dan integrasi penuh integritas benteng, pahlawan Party 1, serdadu agregat, perlengkapan gudang bersama, dan 6 arketipe musuh deterministik. Spesifikasi teknis: [plans/PHASE_6_TACTICAL_BATTLE_PLAN.md](file:///d:/fortress_game/plans/PHASE_6_TACTICAL_BATTLE_PLAN.md).
  - **Phase 6A — Battlefield Zones & Enemy Foundation**: COMPLETED / VERIFIED (Commit `bd75c12`, 30 tests PASS).
  - **Phase 6B — Simulation Tick Loop & Pacing Controls**: COMPLETED / VERIFIED (33 tests PASS, 10.000-tick stress PASS).
  - **Phase 6C — Unit Formations, Party 1 & Aura Mechanics**: COMPLETED / VERIFIED (37 tests PASS, 50-wave participation stress PASS).
  - **Phase 6D — Commander Commands Execution**: COMPLETED / VERIFIED (50 tests PASS, 1.000-command stress test PASS).
  - **Phase 6E — Fortress Damage Routing & Casualty Resolution**: COMPLETED / VERIFIED (75 tests PASS, 1.000-tick tactical stress PASS).
  - **Phase 6F — Tactical Battle UI & Verification Gate**: COMPLETED / VERIFIED (75 tests PASS, in-place update preservation, 977/977 Full Regression across 24 suites, Scene Smoke Playtest PASS).
  - Topologi medan perang 7 zona kanonikal (`OUTER_FIELD`, `LEFT_FLANK`, `CENTER_APPROACH`, `RIGHT_FLANK`, `WALL`, `GATE`, `FORTRESS`).
  - Loop simulasi real-time berbasis tick deterministik dengan kontrol tempo (Pause, 1x, 2x, 4x) ringan tanpa physics engine.
  - Penempatan serdadu agregat (bukan unit individual) dan integrasi Party 1 pahlawan aktif.
  - Implementasi operasional 7 perintah komandan (`ADVANCE`, `MOVE`, `HOLD_POSITION`, `RETREAT`, `PROTECT`, `FOCUS_TARGET`, `FOLLOW`) pada tingkat regu/zona.
  - Perutean kerusakan bertingkat ke Gate HP, Wall HP, dan Fortress HP dengan kondisi kekalahan saat Fortress HP $\le 0$.
  - Penegakan aturan korban serdadu & perlengkapan Phase 3D ($35\%$ hancur, $65\%$ rusak) dan kembalinya gear pahlawan permadeath tepat 1x ke gudang bersama.
  - UI taktis fungsional pada `PrototypeDebugView` dengan overlay hasil pertempuran dan game over serta touch target $\ge 44 \times 44$ px.
  - Verifikasi komprehensif: 300 tests total Phase 6 (30 + 33 + 37 + 50 + 75 + 75), 977 tests Full Regression suite, Scene Smoke Playtest PASS.

## Phase 7 — Economy & Progression
- **Status**: COMPLETED / CLOSED
- **Tujuan**: Membangun sistem perbendaharaan benteng terpadu (*single source of truth*), 5 sumber daya kanonikal (Gold, Monster Core, Monster Material, Basic Material, Rare Material), reward settlement loop deterministik, beban operasional & upah, sistem pedagang (*Supply Depot*), serta integrasi progresi fasilitas dan pahlawan. Spesifikasi & penutupan: [plans/PHASE_7_ECONOMY_PROGRESSION_PLAN.md](file:///d:/fortress_game/plans/PHASE_7_ECONOMY_PROGRESSION_PLAN.md) dan [plans/PHASE_7G_FULL_VERIFICATION.md](file:///d:/fortress_game/plans/PHASE_7G_FULL_VERIFICATION.md).
  - **Phase 7A — Resource Authority & Economy Domain Model**: COMPLETED / VERIFIED (27/27 tests PASS; model domain murni `ResourceLedger`, 5 sumber daya kanonikal, transaksi atomik rollback ketat, integrasi `GameCoordinator`, `GameController`, delegasi zero-desync `EconomyManager`, dan serialisasi `GameStateSnapshot`).
  - **Phase 7B — Battle Reward Settlement & Loot Engine**: COMPLETED / VERIFIED (35/35 tests PASS; kontrak BattleResult, kalkulasi hadiah deterministik Gold/Core/Material, settlement atomik ke `ResourceLedger`, isolasi kekalahan, penolakan saat GAME_OVER, proteksi duplikasi ID pertempuran, telemetri HUD).
  - **Phase 7C — Expense Normalization & Dynamic Sinks**: COMPLETED / VERIFIED (38/38 tests PASS; normalisasi seluruh sink pengeluaran via `ResourceLedger`, upah prajurit & sipil, reparasi struktur dan perlengkapan pandai besi, rekrutmen & ascension hero, proyek konstruksi, penanganan kas defisit tanpa utang negatif, penalti moral deterministik dengan batas bawah aman $\ge 30$, dan telemetri HUD).
  - **Phase 7D — Merchant & Supply Depot System**: COMPLETED / VERIFIED (50/50 tests PASS; model domain murni `MerchantModel` dengan 4–6 slot terbatas untuk `BASIC_MATERIAL` & `RARE_MATERIAL`, konfigurasi harga terpusat provisional, transaksi pembelian tunggal & bulk atomik via `ResourceLedger`, penyegaran stok deterministik berbasis wave & seed tanpa real-time timer, isolasi snapshot/clone, kunci `BATTLE` & `GAME_OVER`, dan integrasi debug UI).
  - **Phase 7E — Fortress & Hero Progression Economy**: COMPLETED / VERIFIED (55/55 tests PASS termasuk koreksi kompatibilitas cap diskon Blacksmith kanonikal 60%; otoritas domain murni `ProgressionRules`, upgrade atomik multi-resource 9 bangunan Lv 1–5 via `ResourceLedger`, prasyarat level `fortress_main`, efek stat Fortress/Wall/Gate/Blacksmith/Training, kurva kapasitas deterministik Soldier/Worker/Warehouse/Hero Roster/Housing, integrasi material ascension bintang tinggi 3★→5★ dengan pelestarian Gold kanonikal `current_star * 150`, isolasi snapshot/DTO, dan dokumentasi `plans/PHASE_7E_PROGRESSION_IMPLEMENTATION.md`).
  - **Phase 7F — Economy & Merchant UX Integration**: COMPLETED / VERIFIED (50/50 tests PASS; Treasury Card 5 resource & deficit banner, Economy Summary kapasitas, Upkeep/Wage Telemetry read-only dari `EconomyManager`, Merchant/Supply Depot UX dengan status slot eksplisit & `[DEBUG] Refresh Stock`, Building Progression & Hero Ascension preview lengkap dengan alasan kunci, koreksi dinamis Training EXP yield, Blacksmith UX cap 60%, Warehouse capacity header, state locks, dan target sentuh mobile $\ge 44 \times 44$ px pada `PrototypeDebugView`; dokumentasi `plans/PHASE_7F_ECONOMY_MERCHANT_UX.md`).
  - **Phase 7G — Full Economy Verification & Exit Gate**: COMPLETED / VERIFIED (115/115 tests PASS lintas Group A–O, simulasi stres ekonomi deterministik 50 gelombang PASS, audit hardening 4 celah lock `GAME_OVER`, Full Regression **31/31 suites / 1.347 unit & integration tests PASS**, Prototype Scene Smoke Playtest ALL PASS / 0 errors, rekonsiliasi dokumentasi lengkap, dan penutupan resmi Phase 7).

## Phase 8 — Content Implementation
- **Status**: IN PROGRESS (Sub-Phase **8A** PASS; **8B** PASS; **8D** IMPLEMENTED / PENDING AUDIT; **8C**, **8E**, **8F** LOCKED)
- **Pendekatan**: **Data Foundation → Design Gate → Content Implementation → Integration → Balance & Verification**
- **Spesifikasi & Desain**: [plans/PHASE_8.md](file:///d:/fortress_game/plans/PHASE_8.md)
- **Batasan Terkunci (*Locked Constraints*)**:
  - Phase 1–7 (`COMPLETED / CLOSED`) dan Prototype UI/Refinement (`ACCEPTED / FROZEN`) digunakan sebagai fondasi tanpa rewrite.
  - `Day != Wave` tetap terkunci.
  - Boss muncul setiap wave kelipatan 10 (`Wave 10, 20, 30, ..., 100`).
  - Konsep **Stage / Level** bersifat internal/tersembunyi (*hidden progression metadata*) dan **tidak ditampilkan kepada player** (player melihat Wave).
  - **Out of Scope Phase 8 saat ini**: Tower, Building Upgrade UI, Construction UI, Mission, Story, Research, World Map, final pixel art (Phase 9).
- **Phase 8 Workflow Rule (Wajib)**:
  ```text
  DESIGN GATE -> DESIGN DISCUSSION -> USER APPROVAL -> IMPLEMENTATION COMMAND -> IMPLEMENTATION -> GITHUB AUDIT -> MANUAL PLAYTEST -> PASS -> NEXT SUB-PHASE
  ```
  *Khusus `8B` dan `8D` adalah **DESIGN GATE**: dilarang dilewati atau diimplementasikan sebelum desain dibahas dan disetujui eksplisit oleh developer.*
- **Sub-Fase Phase 8**:
  - **Phase 8A — Content Data Foundation**: **PASS** (`COMPLETED / VERIFIED`, 21/21 tests PASS; pure-domain `ContentId`, Enemy/Boss/Hero/Wave/Hidden Stage schemas, `ContentRegistry`, duplicate/reference/numeric validation, dan kompatibilitas serialisasi/snapshot).
  - **Phase 8B — Enemy & Boss Content**: **PASS** (`COMPLETED / VERIFIED`, Commit `aebc560`, 24/24 Phase 8B tests PASS + Manual Playtest PASS; 5 Basic + 5 Elite + 1 Boss `Dullahan — The Headless Knight`, Monster Family/Type/Class taxonomy dengan `DRAGON` extensible/belum aktif, unified lane targeting, Threat Cost & 90/10 allocation, Boss di luar Threat Budget + 50% remaining-threat delayed spawn, Dullahan Resurrection 1x / Phase 2 / Skeleton Aura, 5 Elite Traits, dan Monster Core `BASIC/ELITE/BOSS` terpisah dari Monster Material per monster/family).
  - **Phase 8C — Hero Content**: **LOCKED** — Pengisian target awal **6 Hero** berbasis existing Hero System Phase 4 (tanpa membuat Hero System baru).
  - **Phase 8D — Wave & Hidden Stage System**: **IMPLEMENTED / PENDING AUDIT** — Threat Budget formula final `ceil(wave / 5) * 200` (Wave 1–100), TC-based 90/10 Basic/Elite allocation, one-family-per-wave, Boss Wave kelipatan 10 (`Dullahan` outside budget + delayed spawn `<= 50%` remaining regular threat), Hidden Stage `Stage 1..10` internal (`ProgressionStageData`, tidak player-facing), deterministic seed, lane distribution (`LEFT/CENTER/RIGHT`), arrival timing terpisah, runtime integration & Debug telemetry (22/22 Phase 8D tests PASS; Full Regression 37/37 suites / 1.503 tests PASS; Smoke Playtest ALL PASS; menunggu audit & manual playtest).
  - **Phase 8E — Content Integration**: **LOCKED** — Integrasi konten 8B–8D ke existing systems (Wave Generator, Battle, Enemy spawning, Hero roster/recruitment, Wave Preview, Day progression, Economy rewards, Monster Core, Threat Budget, Battle Result).
  - **Phase 8F — Content Balance & Verification**: **LOCKED** — Validasi konten, duplicate ID & invalid reference check, simulasi 100-wave, verifikasi boss-wave, verifikasi reward, difficulty sanity check, full regression, smoke test, manual playtest, dan Phase 8 Exit Gate.

## Phase 9 — Visual / UI / Pixel Art Integration
- **Status**: LOCKED
- **Tujuan**: Integrasi aset visual final, UI polish, animasi tempur/serangan, vfx, sfx, dan shader.

## Phase 10 — Save/Load, Mobile Optimization & Polish
- **Status**: LOCKED
- **Tujuan**: Sistem penyimpanan data, optimasi performa mobile Android, pengujian build, dan final polishing.
