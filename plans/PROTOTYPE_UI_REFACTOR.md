# Prototype UI Refactor — Wireframe-Aligned Gameplay UI (Pre-Phase 8 Stabilization)

## 1. Alasan Refactor

Sebelum refactor ini, `PrototypeDebugView` bertindak sebagai dashboard pengembang 3-kolom yang menumpuk seluruh subsistem secara bersamaan di satu layar (fortress telemetry, populasi, pekerja, serdadu, deployment, hero, ekonomi, merchant, battle telemetry, event log, dan progresi bangunan). Pola tersebut mempersulit playtest manual gameplay.

Refactor ini menyelaraskan **lapisan presentasi prototipe** (*Pre-Phase 8 UI Stabilization*) dengan wireframe low-fidelity yang disetujui:
- **Navigasi sidebar berbasis halaman** (hanya satu halaman aktif yang terlihat pada satu waktu).
- **Header global ringkas** yang tidak memakan ruang gameplay utama.
- **Satu Wall HP bar terpadu** pada layar gameplay utama (menggantikan pemisahan Fortress / Gate / Defense Line).
- **Layar Battle terdedikasi 3 lapis**: **Enemy Approach Area (North)** di luar zona, **6 Player Defensive Zones (`Zone 1–6`)**, dan **Wall** dengan representasi visual **dummy unit**.
- **Battle Log tersembunyi secara default** di balik modal `[VIEW BATTLE LOG]`.
- **Informasi teknis / debug dipindahkan ke halaman `⚙ DEBUG`**.

> [!IMPORTANT]
> **Status Fase Tidak Berubah**:
> - **Phase 7 — Economy & Progression**: tetap **COMPLETED / CLOSED**.
> - **Phase 8 — Content Implementation**: tetap **LOCKED / PENDING EXPLICIT APPROVAL**.
> - Tidak ada rewrite sistem domain Phase 1–7, tidak ada duplikasi economy/merchant/warehouse/battle manager, dan tidak ada aset pixel art final (tetap milik Phase 9).

---

## 2. Arsitektur Data & Presentasi

```
Existing Domain (Phase 1–7 — Single Source of Truth)
        ↓
GameCoordinator (+ read-only get_next_wave_intel, get_wall_summary, repair_wall)
        ↓
GameController (API delegation)
        ↓
GameStateSnapshot (reaktif via signal state_changed — 0 _process() polling)
        ↓
PrototypeDebugView (9 Persistent Page Containers + Global Header + Battle Log Modal)
```

- UI **tidak pernah** menjadi otoritas state gameplay maupun kalkulasi ekonomi.
- Seluruh 9 halaman dibangun sekali sebagai container persisten (`_page_containers`); perpindahan halaman (`navigate_to_page(page_id)`) hanya mengubah properti `.visible` sehingga tidak me-reset domain state, tidak menduplikasi node, dan bertahan melewati rerender `state_changed`.

---

## 3. Sidebar yang Disetujui (Tepat 9 Halaman)

| # | Page ID | Label Sidebar | Fokus Halaman |
| :---: | :--- | :--- | :--- |
| 1 | `BENTENG` | `🏰 BENTENG` | Halaman awal (Home / Overview) |
| 2 | `RAKYAT` | `👥 RAKYAT` | Manajemen populasi, pekerja, rekrutmen serdadu, moral & upkeep |
| 3 | `PASUKAN` | `⚔ PASUKAN` | Persiapan regu serdadu, deployment builder & alokasi gudang |
| 4 | `HERO` | `🦸 HERO` | Rekrutmen hero, manajemen party, roster, detail, equipment, latihan & ascension |
| 5 | `BLACKSMITH` | `🔨 BLACKSMITH` | Stok material, daftar resep eksisting domain, dan bengkel reparasi (cap 60%) |
| 6 | `MARKET` | `🛒 MARKET` | Pembelian & penjualan material (`BUY` / `SELL`) dengan Gold menggunakan `MerchantModel` + `ResourceLedger` |
| 7 | `PERBAIKAN_BENTENG` | `🛡 PERBAIKAN BENTENG` | Reparasi terpadu ONE Wall HP |
| 8 | `BATTLE` | `⚔ BATTLE` | Layar pertempuran terdedikasi: Enemy Approach (North), 6 defensive zones, Wall, deployment, MOVE & modal log |
| 9 | `DEBUG` | `⚙ DEBUG` | Telemetri teknis: Day/Wave telemetry, unified Wall telemetry, raw battle telemetry & event/battle log |

**Menu yang Sengaja TIDAK Ditambahkan**: Mission, Story, Research, World Map, Building Upgrade menu, Construction menu, dan Supply Depot menu (istilah Supply Depot diganti menjadi **Market** pada gameplay UI). Blok legacy `FASILITAS & KONSTRUKSI` serta pemisahan `Gate / Fortress HP` juga telah dihapus sepenuhnya dari halaman `⚙ DEBUG`.

---

## 4. Tanggung Jawab Tiap Halaman

- **Global Header**: Menampilkan `Gold`, `Monster Core`, `Monster Material`, `Basic Material`, `Rare Material`, `Population`, `Day X | Wave Y (countdown / ARRIVING)`, `[STATE]`, tombol `[ NEXT DAY ]` (di kanan atas, `>= 44x44` px), dan tag `[DEFICIT]` bila terjadi defisit upah.
- **🏰 BENTENG**: Menampilkan `Wall` (1 HP bar), kartu `NEXT WAVE` yang selalu menampilkan nomor wave, countdown kedatangan (`Arrival in X Days` / `WAVE X ARRIVING`), jenis musuh, estimasi kuantitas, threat/difficulty, special traits, dan arah pendekatan `NORTH → SOUTH`, ringkasan populasi/pasukan/hero/resource, serta aksi kontekstual utama. Tidak menampilkan raw event log, deployment editor, merchant, maupun daftar upgrade bangunan.
- **👥 RAKYAT**: Menampilkan Total/Civilians/Workers/Soldiers/Mercenaries, kapasitas operasional, konversi satu arah (`Civilian → Worker`, `Civilian → Prajurit` **tanpa pilihan role** dengan pemilih jumlah `[-] N [+] [Rekrut Prajurit]`, tanpa tombol demote kembali ke Civilian), alokasi pekerja (`Idle`, `Blacksmith`, `Repair`, `Construction`), moral, serta telemetri upkeep read-only dari `EconomyManager`.
- **⚔ PASUKAN**: Menampilkan jumlah prajurit tersedia vs ditempatkan (role tempur ditentukan oleh equipment saat deployment), Deployment Builder (Count, Primary, Secondary, Armor, role preview, quick presets, Edit/Cancel), serta tabel alokasi & konservasi Shared Warehouse. Terkunci otomatis selama `BATTLE` / `RESULT` / `GAME_OVER`.
- **🦸 HERO**: Mengelompokkan rekrutmen hero (Mercenary Guild), Party Management (Party 1 & 2), Hero Roster (beserta status aksi harian `Ready` / `TRAINED` / `RESTED`), dan Hero Detail Panel (`Day X | Daily Action`, stats, equip/unequip/swap, skills/talents, chemistry, dynamic Training EXP, Rest, dan Ascension preview lengkap).
- **🔨 BLACKSMITH**: Menampilkan stok material (`Basic`, `Rare`, `Monster Material`, `Monster Core`), bagian Resep Tempa yang secara jujur menampilkan hanya resep domain eksisting (saat ini belum ada resep crafting di domain Phase 1–7 — tidak mengarang resep baru), dan Bengkel Reparasi perlengkapan (diskon maksimum kanonikal **60%**).
- **🛒 MARKET**: Menggunakan `MerchantModel` Phase 7D + `ResourceLedger` untuk **BUY** (`Basic Material`, `Rare Material` via `BUY 1` / `BUY 3`) dan **SELL** (`Basic Material`, `Rare Material`, `Monster Material`, `Monster Core` via `SELL 1` / `SELL ALL`) dengan status eksplisit (`AVAILABLE`, `OUT OF STOCK`, `NO STOCK`, `INSUFFICIENT GOLD`, `BATTLE LOCK`, `GAME OVER`, `INVALID STATE`) serta tombol `[DEBUG] Refresh Stock`.
- **🛡 PERBAIKAN BENTENG**: Menampilkan **ONE Wall** HP bar, kebutuhan Repair Worker, estimasi biaya Gold (`0.15 Gold/HP`), Material (`0`), estimasi pemulihan HP, dan tombol `[REPAIR WALL]` yang mendelegasikan ke `repair_wall()` / `repair_structure()` eksisting.
- **⚔ BATTLE**: Layar tempur terdedikasi dengan panel `PARTY / FORCE DEPLOYMENT` pre-battle (penempatan Party 1 & Soldier Groups ke `Zone 1–6`), top bar tempo (`PAUSE`, `1x`, `2x`, `4x`, `Step Tick`, `Instant Resolve`), 3 lapis visual (**Enemy Approach Area North**, **6 Player Defensive Zones**, **ONE Wall HP bar**), kontrol perintah komandan eksisting (`ADVANCE`, `MOVE` + tombol cepat `→ Z1`..`→ Z6`, `HOLD POSITION`, `RETREAT`, `PROTECT`, `FOCUS TARGET`, `FOLLOW`), tombol `[VIEW BATTLE LOG]`, serta overlay `RESULT` dan `GAME OVER`.
- **⚙ DEBUG**: Hanya menampilkan telemetri teknis yang relevan bagi developer: Day/Wave telemetry (`Current Day`, `Current Wave`, `Next Wave`, `Days Until Arrival`, `Wave Status`), unified **WALL** telemetry (`HP`, `Armor`, `Status`, tombol `+Rep Wall`), raw battle domain telemetry (zona & Party 1), kontrol sesi/simulasi, dan full event/battle log (`TxtDebugTelemetryLog`). Seluruh elemen legacy `Gate HP`, `Fortress HP`, `BtnRepFort`, `BtnRepGate`, serta blok `FASILITAS & KONSTRUKSI` (`DebugBuildingsContainer`, `Mulai Proyek`, `+Progres`, `Batal Proyek`, `BtnUp_*`) telah dihapus sepenuhnya.

---

## 5. Battle Prototype Rules

Bagian ini mendokumentasikan aturan gameplay prototipe pertempuran dan manajemen dasar yang berlaku pada implementasi saat ini (*Pre-Phase 8 Stabilization*):

### 5.1 Wall sebagai Unified HP
- **Wall** adalah satu-satunya HP pertahanan pada gameplay dan UI (`Benteng`, `Perbaikan Benteng`, `Battle`, `Result`, `Game Over`), dan secara konsep sudah mencakup gerbang utara benteng.
- Tidak ada pemisahan gameplay UI antara `Fortress HP`, `Gate HP`, `Wall HP`, maupun `Defense Line HP` terpisah.
- Seluruh kerusakan pertempuran musuh yang mencapai garis pertahanan dirutekan ke **Wall HP** otoritatif (`FortressModel.current_hp / max_hp`).
- Telemetri struktural internal lama (`Fortress / Wall / Gate`) dipertahankan **hanya di halaman `⚙ DEBUG`** untuk kompatibilitas regresi dan kebutuhan development.

### 5.2 Civilian → Worker / Soldier (One-Way Population Flow)
- Warga sipil (`Civilian`) dapat direkrut/dialokasikan menjadi:
  - `Civilian → Worker` (memeriksa ketersediaan sipil & kapasitas pekerja, mengurangi `Civilian`, menambah `Worker`).
  - `Civilian → Soldier` (memeriksa ketersediaan sipil & kapasitas barak, mengurangi `Civilian`, menambah `Soldier`).
- Transisi bersifat **satu arah (one-way)**: `Worker` dan `Soldier` **tidak dapat dikembalikan menjadi `Civilian`** pada UI maupun alur prototipe.
- Permintaan rekrutmen ditolak otomatis apabila jumlah `Civilian` tidak mencukupi. Sistem mercenary eksisting tetap dihormati secara terpisah dari populasi warga reguler.

### 5.3 6 Player Defensive Zones & Enemy Approach Area (North)
Medan pertempuran memiliki **3 lapisan visual & logis yang tegas** dari Utara ke Selatan:

```
         LAYER A: ENEMY APPROACH AREA (NORTH — Di luar Zone 1–6)
         [APPROACH LEFT ↓]  [APPROACH CENTER ↓]  [APPROACH RIGHT ↓]

         LAYER B: SIX PLAYER DEFENSIVE ZONES (ZONE 1..6)
        ┌──────────────────┬──────────────────┬──────────────────┐
        │ ZONE 1 · FRONT-L │ ZONE 2 · FRONT-C │ ZONE 3 · FRONT-R │
        ├──────────────────┼──────────────────┼──────────────────┤
        │ ZONE 4 · REAR-L  │ ZONE 5 · REAR-C  │ ZONE 6 · REAR-R  │
        └──────────────────┴──────────────────┴──────────────────┘

         LAYER C: WALL (Satu HP Bar Terpadu)
        ══════════════════ WALL · HP: XXX / XXX ══════════════════
```

- **6 Defensive Zones (`Zone 1–6`)** adalah zona pertahanan milik player (`Zone 1–3`: Front Left/Center/Right; `Zone 4–6`: Rear Left/Center/Right).
- **Enemy Approach Area** berada di sisi utara **di luar** `Zone 1–6` (`OUTER_FIELD`, `tactical_zone = 0`). Musuh **tidak pernah** spawn langsung di dalam `Zone 1–6`; musuh spawn dari jauh di North Approach (`FAR → MID → NEAR`) sebelum memasuki Front Zone sesuai jalurnya.

### 5.4 Enemy Lanes (`LEFT / CENTER / RIGHT`), Distribusi & Lane Persistence
- Setiap grup musuh memiliki jalur kedatangan otoritatif pada himpunan `{LEFT, CENTER, RIGHT}` yang didistribusikan secara randomized deterministik berbasis seed wave dengan invarian konservasi ketat:
  - `LEFT + CENTER + RIGHT == TOTAL ENEMY` (tidak ada musuh yang hilang atau bertambah, threat budget eksisting tetap terjaga).
  - Seed berbeda menghasilkan variasi distribusi; seed identik menghasilkan distribusi yang deterministik.
- **Lane Persistence (Tanpa Cross-Lane Teleport)**:
  - `LEFT` lane: `Approach LEFT → Zone 1 (FRONT-L) → Zone 4 (REAR-L) → Wall`
  - `CENTER` lane: `Approach CENTER → Zone 2 (FRONT-C) → Zone 5 (REAR-C) → Wall`
  - `RIGHT` lane: `Approach RIGHT → Zone 3 (FRONT-R) → Zone 6 (REAR-R) → Wall`
- Setelah spawn pada lane tertentu, musuh mempertahankan lane tersebut secara kontinu dan tidak pernah melakukan teleport antar-lane.

### 5.5 Enemy Objective & Player Unit Interception
- **Primary Objective musuh = mencapai dan menghancurkan Wall**.
- **Aturan Prioritas (`Player Unit → Wall`)**:
  - Jika **tidak ada** unit player (`Party 1` hero hidup atau `Soldier Group` aktif) di defensive zone tempat musuh berada, musuh terus maju sepanjang lane-nya menuju Wall (zona kosong bukan obstacle).
  - Jika **terdapat** unit player di defensive zone tersebut, musuh berhenti maju dan melakukan **engage** melawan unit player.
  - Jika unit player meninggalkan zona tersebut (berpindah via `MOVE` atau gugur), musuh kembali melanjutkan pergerakan menuju Wall.
  - Begitu musuh tak terhalang mencapai Rear Zone (`Zone 4 / 5 / 6`) tepat di depan Wall, musuh menyerang **Wall HP** secara langsung.

### 5.6 Pre-Battle Deployment & In-Battle Movement
- **Party / Force Deployment (Pre-Battle)**: Halaman `⚔ BATTLE` (pada fase `PREPARATION` & `WAVE_PREVIEW`) menampilkan panel `PARTY / FORCE DEPLOYMENT` berisi daftar `Party 1` (daftar hero) dan seluruh `Soldier Group` aktif beserta tombol `[Zone 1]`–`[Zone 6]` untuk menentukan posisi awal sebelum `START BATTLE` menggunakan `PartyModel` dan `DeploymentComposition` eksisting (tanpa duplikasi roster/inventory).
- **In-Battle Movement (`MOVE`)**: Selama fase `BATTLE`, player dapat memindahkan baik `Party 1` maupun setiap `Soldier Group` antar-`Zone 1–6` melalui sistem Commander Command `MOVE` eksisting (dropdown target maupun tombol cepat `→ Z1`..`→ Z6`). Posisi baru segera tercermin pada dummy unit UI dan langsung mengubah interaksi intersepsi musuh pada tick simulasi.

### 5.7 Kondisi Penyelesaian Pertempuran (Victory & Game Over)
- **Victory Condition**: Apabila seluruh grup musuh di medan tempur telah tereliminasi (`quantity == 0 / current_hp_pool == 0`) dan `Wall HP > 0`, simulasi taktis secara deterministik dan otomatis menyelesaikan pertempuran (`BATTLE → RESULT`) sebagai **VICTORY** tanpa bergantung pada tombol manual dan tanpa infinite battle loop. Selanjutnya alur `RESULT → RECOVERY → PREPARATION` menyelesaikan korban, perlengkapan, EXP, chemistry, dan reward (settled tepat satu kali via `ResourceLedger`).
- **Game Over Condition**: Apabila `Wall HP <= 0`, pertempuran langsung berakhir sebagai **GAME OVER** (`BATTLE → RESULT → GAME_OVER`) tanpa recovery loop.
- **Deterministic Same-Tick Tie-Breaker**: Jika seluruh musuh habis **dan** `Wall HP <= 0` terjadi pada tick yang sama, **GAME OVER didahulukan** (`victory = false, game_over = true`) karena kondisi kemenangan mensyaratkan Wall masih bertahan hidup (selaras dengan kontrak Phase 6E).

### 5.8 Dummy Units (Representasi Ringan Non-Final)
Setiap entitas otoritatif pada snapshot dirender sebagai chip berwarna ringan mengikuti posisi domain otoritatif:
- **Enemies (Merah)**: tipe, jumlah, lane, dan status posisi/approach (`👹 Goblin x4 [LEFT·FAR]`, `[CENTER·Z2]`, `[RIGHT·AT_WALL]`).
- **Soldiers (Biru)**: peran/group, jumlah, perlengkapan ringkas, dan zone (`⚔ Swordsman x4 [SWORD·Z1]`).
- **Heroes (Emas)**: peran, nama/ID, party, dan zone (`⭐ Knight (Alder) [P1·Z2]`).

---

## 6. Refined Prototype Gameplay Rules (Pre-Phase 8 Stabilization V2)

### 6.1 Population Recruitment Rule
- Rekrutmen pasukan dari warga sipil bersifat **bebas role (role-free)**: `Civilian → Soldier / Prajurit` menggunakan kontrol jumlah `[-] N [+] [Rekrut Prajurit]`.
- Tidak ada pilihan role (`Swordsman`, `Spearman`, `Archer`, `Shield`, `Heavy`) pada halaman `👥 RAKYAT`.
- **Role tempur prajurit ditentukan sepenuhnya oleh equipment saat deployment** pada halaman `⚔ PASUKAN` (`DeploymentComposition.resolve_role()`).
- Transisi tetap **satu arah (one-way)**: prajurit dan pekerja tidak dapat dikembalikan menjadi `Civilian`, dan rekrutmen tunduk pada ketersediaan `Civilian`, kapasitas pasukan, serta Battle / Game Over lock.

### 6.2 Market Buy/Sell Rule
- `🛒 MARKET` memperluas `MerchantModel` + `ResourceLedger` eksisting (tanpa duplikasi economy/inventory manager) agar mendukung transaksi dua arah:
  - **BUY**: Membeli `Basic Material` & `Rare Material` dari slot Merchant dengan Gold (`BUY 1`, `BUY 3`).
  - **SELL**: Menjual material milik player (`Basic Material`, `Rare Material`, `Monster Material`, `Monster Core`) untuk mendapatkan Gold (`SELL 1`, `SELL ALL`) menggunakan tabel harga jual terpusat di `MerchantModel`.
- Seluruh transaksi bersifat **atomik** melalui `ResourceLedger`, menolak kuantitas tidak valid (`<= 0` atau `> owned`), menolak material non-sellable, dan mematuhi `BATTLE LOCK`, `GAME OVER LOCK`, serta validasi fase.

### 6.3 Monster Core Reward Rule
- Formula reward Monster Core pada kemenangan pertempuran adalah rasio langsung **1:1 terhadap jumlah monster yang benar-benar dikalahkan**:
  - `Monster Core Reward = actual_defeated_monsters × 1` (misal: 12 monster kalah = 12 Monster Core; 0 kalah = 0 Core).
- Pada kondisi **Defeat** atau **Game Over**, Monster Core reward = **0** (mengikuti kontrak Phase 7B).
- Settlement tetap disalurkan tepat satu kali secara atomik ke `ResourceLedger` pada fase `RECOVERY` dengan proteksi duplicate settlement.

### 6.4 Day vs Wave Rule
- **Day** dan **Wave** dipisahkan sebagai dua counter independen pada `GameCoordinator` & `GameStateSnapshot`:
  - `Day` bertambah hanya ketika player menekan `[ NEXT DAY ]` (`next_day()`).
  - `Wave` **tidak** bertambah setiap hari; `Wave` hanya bertambah setelah pertempuran wave tersebut diselesaikan (`proceed_from_result()`).
- Setiap wave memiliki countdown kedatangan default `3 Days` (`Day 1: Arrival in 3 Days → Day 2: Arrival in 2 Days → Day 3: Arrival in 1 Day → Day 4: WAVE X ARRIVING`).
- Saat `days_until_wave == 0`, game otomatis masuk ke fase `WAVE_PREVIEW` dan tombol `[ NEXT DAY ]` dikunci sampai pertempuran wave diselesaikan. Setelah pertempuran selesai (`proceed_from_result()`), `Wave` maju ke `Wave + 1`, countdown kembali ke `3 Days`, dan `Day` tetap terjaga.

### 6.5 Wave Preview Rule
- Informasi **NEXT WAVE** selalu terlihat di halaman `🏰 BENTENG` (beserta ringkasan singkat di Global Header dan telemetri lengkap di `⚙ DEBUG`):
  - Nomor Wave berikutnya (`NEXT WAVE: Wave X`), status countdown (`Arrival in X Days` / `WAVE X ARRIVING`), threat/difficulty, estimasi jumlah & jenis musuh, special traits, dan jalur kedatangan (`NORTH → SOUTH`).

### 6.6 Hero Daily Action Rule
- Setiap Hero hanya dapat melakukan **maksimal 1 aksi harian** (`TRAIN` **ATAU** `REST`) per hari (`current_day`):
  - Melakukan `TRAIN` mengunci **baik `TRAIN` maupun `REST`** untuk Hero tersebut hingga `NEXT DAY`.
  - Melakukan `REST` mengunci **baik `REST` maupun `TRAIN`** untuk Hero tersebut hingga `NEXT DAY`.
- Status harian bersifat terisolasi per Hero (Hero A beraksi tidak mengunci Hero B), ditegakkan di domain (`can_train_hero`, `train_hero`, `can_rest_hero`, `rest_hero`), dan menampilkan umpan balik eksplisit `"Hero already performed a daily action today."` bila ditolak.
- **Reset Rule**: Berpindah/membuka-tutup halaman `🦸 HERO` maupun menyelesaikan pertempuran **TIDAK** me-reset aksi harian Hero; aksi harian seluruh Hero hidup di-reset **HANYA** ketika `next_day()` dipanggil.

---

## 7. Perilaku Battle Log & Responsive Mobile
- **Battle Log**: Dihapus dari tampilan permanen layar utama; diakses sesuai permintaan lewat tombol `[📜 VIEW BATTLE LOG]` di halaman Battle yang membuka `BattleLogModal` (tertutup secara default, ditutup via `[X]`). Log lengkap tetap tersedia di `⚙ DEBUG`.
- **Mobile Landscape Prototype**: Seluruh tombol sidebar, `[ NEXT DAY ]`, rekrutmen prajurit, Market `BUY`/`SELL`, kontrol Hero, aksi utama, kontrol battle, dan modal memiliki ukuran sentuh minimum `>= 44x44` px.

---

## 8. Apa yang Sengaja TIDAK Diimplementasikan
- Tidak ada fitur konten baru Phase 8 (enemy baru, hero baru, resep crafting baru, story/mission/research/world map).
- Tidak ada aset pixel art final, shader, animasi tempur final, VFX/SFX, atau tema UI final (tetap Phase 9).
- Tidak ada sistem Save/Load baru (tetap Phase 10).
- Tidak ada rewrite `CombatEngine`, `ResourceLedger`, `EconomyManager`, `MerchantModel`, atau `ProgressionRules`.

---

## 9. Verifikasi Pengujian & Checklist Playtest

- **Prototype Refinement V2 Suite** (`tests/test_prototype_refinement_v2.gd`): **23 / 23 PASS** (Role-free recruitment, Clean Debug UI tanpa Gate/Fortress HP/Facilities/Construction, Market Buy/Sell & Sell All, Monster Core 1:1, Day vs Wave + `[NEXT DAY]` + Countdown/Preview, Hero Daily Action `TRAIN XOR REST` + reset eksklusif pada `NEXT DAY`, serta verifikasi end-to-end 46 langkah).
- **Battle Flow Correction Suite** (`tests/test_battle_flow_correction.gd`): **26 / 26 PASS**.
- **Wireframe UI Suite** (`tests/test_prototype_wireframe_ui.gd`): **40 / 40 PASS** (Group A–L).
- **Full Regression Suite**: **34 / 34 suites PASS**, **1.436 unit & integration tests PASS, 0 FAILED, 0 SKIPPED**.
- **Prototype Scene Smoke Playtest** (`tests/test_playtest_smoke.gd`): **ALL PASS, 0 ERRORS**.
- **Manual Developer Visual Playtest**: Menunggu inspeksi visual langsung di Godot Editor oleh developer sebagai gerbang penerimaan visual akhir.
