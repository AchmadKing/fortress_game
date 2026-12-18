# Phase 9B — Movement, Navigation, Pathfinding & Target Selection Architecture

> **Document Status**: **`DECISIONS APPROVED (15 DECEMBER 2026) — MV1 SPECIFICATION AUDITED & HARDENED (SPECIFICATION ONLY / PENDING DEVELOPER APPROVAL)`** *(Documentation & Technical Design Only; ZERO runtime code modified)*
> **Repository Baseline**: Commit `f084f5d7414f249c68e9b2018375f3b68c95f3cf` (Runtime baseline unchanged since `b6955f4617f9ea897b1ff8fc5132f364231a9c38`; `M1`, `M2`, `M3` `DEVELOPER APPROVED` at `dfce87e`; `M4A` `DEVELOPER APPROVED` & CLOSED at `9627e4f`).
> **Phase Gates**: Phase 9A `APPROVED` | Phase 9B `IN PROGRESS` | M1–M4A `DEVELOPER APPROVED` | Physical Collision Requirement `APPROVED` | Collision Algorithm/CCD, Radius, Extreme-Density Policy, Domain, Stage & Wall Engagement Depth (`C1–C6`) `PENDING DEVELOPER APPROVAL` | MV1 `SPECIFICATION ONLY / PENDING DEVELOPER APPROVAL` | MV2–MV6 `NOT STARTED` | M4B–M5 `NOT STARTED` | Phase 9C+ `LOCKED / NOT STARTED`.

---

## 1. Executive Summary

Dokumen ini merupakan spesifikasi teknis resmi untuk arsitektur **Free 2D Continuous Movement, Pathfinding, Global Path-Distance Target Selection, Seeded Tie-Break, dan Retreat Disengagement (R4)** bagi sistem monster individual (`MonsterEntity`) pada **fortress_game**, sekaligus menyajikan **spesifikasi implementasi rinci MV1** untuk ditinjau sebelum kode runtime mana pun ditulis.

Keputusan desain yang telah disetujui developer pada **15 December 2026** mengunci arah migrasi dari sistem lama (*fixed-lane discrete steps*) menuju pergerakan 2D kontinu berbasis **World Unit (`WU`)** dengan urutan resmi **`MV1 → MV2 → MV3 → MV4 → M4B/MV5 → M4C → M5 → MV6`**, sambil menjaga seluruh kontrak gameplay inti yang telah disetujui:
- Setiap monster tetap menjadi **`MonsterEntity` individual** dengan identitas, HP, stat, posisi, target, combat state, kematian, dan reward settlement sendiri (M1–M4A tetap utuh; zero shared HP pool).
- **Enam zona taktis** (`FRONT-L/C/R`, `REAR-L/C/R`) dan **`OUTER_FIELD`** tetap dipertahankan sebagai klasifikasi spasial/taktis & presentasi (bukan rel pergerakan yang mengunci monster).
- **Wall** tetap satu-satunya objek HP pertahanan benteng (tanpa Gate/Fortress HP terpisah).
- **Option A — Excess Damage Discarded** tetap tidak berubah.
- Formula wave Phase 8D (`ThreatBudget = ceil(wave / 5) * 200`, TC, `90/10` Basic/Elite, 1 family/wave, Boss setiap kelipatan 10 di luar TB dengan trigger `≤ 50%`), reward settlement, batas tampilan Debug UI **512** + full-population exact `entity_id` lookup (M4A), serta arah visual **Camera B — Vertical-Centered Isometric** (Phase 9A) tetap tidak berubah.

Dokumen ini juga menyelesaikan kontradiksi dimensi grid dari draft sebelumnya (`48 × 36` vs `36 × 28`), memisahkan dengan tegas dimensi medan WU, resolusi grid navigasi, ukuran sel, dimensi zona taktis, dan resolusi render piksel, mengunci keputusan **Spawn Position (`0.5–4.0 WU`)**, **Whole-Wall Navigation Goal**, dan **Physical Monster Collision Enabled** *(algoritma eksak `PENDING DEVELOPER APPROVAL`)*, memperbaiki matematika fixed-timestep frame pump serta klaim determinisme lintas platform, dan mencatat seluruh pertanyaan terbuka sebagai `PENDING DEVELOPER APPROVAL`.

---

## 2. Approved Developer Decisions

> [!IMPORTANT]
> Seluruh keputusan pada bagian **§2.1 hingga §2.9** di bawah berstatus:
> **`APPROVED BY DEVELOPER — 15 DECEMBER 2026`**
> Alternatif lama yang bertentangan telah ditandai **`REJECTED / SUPERSEDED`** agar tidak ada dua spesifikasi aktif secara bersamaan.
> *(Khusus **§2.9**: kebutuhan tingkat tinggi **Physical Monster Collision Enabled** berstatus `APPROVED`, sedangkan pemilihan algoritma collision ringan yang eksak tetap berstatus `PENDING DEVELOPER APPROVAL` hingga dievaluasi pada §7.4 & §17.1.A.)*

### 2.1 Movement Model — `APPROVED BY DEVELOPER — 15 DECEMBER 2026`
- **Free 2D Continuous Movement**: monster bergerak bebas secara kontinu di ruang 2D; **tidak ada lane locking**.
- Monster dapat melintasi seluruh medan dan seluruh **enam zona taktis** (`FRONT-L/C/R`, `REAR-L/C/R`) serta `OUTER_FIELD` tanpa teleport saat melewati batas zona.
- `lane` dan `tactical_zone` **hanya berfungsi sebagai klasifikasi posisi turunan** (untuk telemetri, snapshot M4A, Debug UI 6 zona, dan query taktis), bukan jalur atau rel pergerakan.
- Seluruh jarak, posisi, jangkauan serang, dan kecepatan simulasi menggunakan **World Unit (`WU`)** internal.
- Nilai **`WU` tidak boleh ditampilkan** sebagai angka kepada pemain pada UI permainan normal.
- Faktor konversi `WU → screen pixels` **belum dikunci** dan **bukan bagian dari MV1** (ditunda ke gerbang visual MV6 / Phase 9C).

### 2.2 Retreat — R4 Approved — `APPROVED BY DEVELOPER — 15 DECEMBER 2026`
- **Kebijakan Disetujui**: **`R4 — State-Based Retreat Exclusion + retreat_epoch`**.
- *(Alternatif `R1` Timed Exclusion, `R2` Pure State-Based tanpa epoch, dan `R3` Until Other Target/Wall berstatus **`REJECTED / SUPERSEDED BY R4`**.)*
- **Aturan Wajib**:
  1. Ketika unit player menerima perintah `RETREAT`, reset target seluruh monster yang **sedang menargetkan unit tersebut**.
  2. **Hanya** monster yang menargetkan unit terdampak yang boleh di-reset.
  3. Monster yang menargetkan unit lain **tidak boleh** ikut di-reset.
  4. Monster yang di-reset tidak boleh langsung memilih kembali (*immediate reacquisition*) unit yang sedang menjalankan `RETREAT`.
  5. **Tidak menggunakan magic timer** atau durasi pengecualian arbitrer.
  6. Pengecualian mengikuti status `RETREAT` unit secara langsung.
  7. `retreat_epoch` digunakan untuk membedakan siklus `RETREAT` lama dan baru serta mencegah *stale target/exclusion state*.
  8. Setelah `RETREAT` selesai atau unit menerima perintah baru yang mengakhiri status `RETREAT`, unit dapat kembali menjadi kandidat target.
  9. Monster melakukan evaluasi target kembali melalui jadwal retarget normal, bukan reroll setiap frame.
- **Catatan Audit Penting**: Definisi pasti *"kapan Retreat selesai"* belum tersedia pada sistem command saat ini (lihat audit §3 & §10.2) dan dicatat eksplisit sebagai **`PENDING DEVELOPER APPROVAL`** (§17.1.B D1).

### 2.3 M4B Sequencing — S1 Approved — `APPROVED BY DEVELOPER — 15 DECEMBER 2026`
- **Urutan Resmi (S1)**:
  ```text
  MV1 → MV2 → MV3 → MV4 → M4B/MV5 → M4C → M5 → MV6
  ```
- *(Alternatif `S2` M4B-Lite sebelum MV1 berstatus **`REJECTED / SUPERSEDED BY S1`**.)*
- Prototipe movement (`MV1 → MV4`) harus dibangun dan diverifikasi sebelum optimasi M4B yang bergantung pada movement.
- **Dilarang** mengoptimasi fixed-lane spatial buckets atau lane-target cache lama yang akan segera usang.
- Optimasi M4B dilaksanakan pada tahap `M4B/MV5` berdasarkan benchmark nyata di atas engine movement final.
- Optimasi M4B yang bersifat independen boleh dianalisis secara dokumentatif, tetapi **tidak diimplementasikan sekarang**.

### 2.4 Simulation Timestep — 10 Hz Approved — `APPROVED BY DEVELOPER — 15 DECEMBER 2026`
- **Baseline Resmi**:
  - `SIM_HZ = 10`
  - `SIM_DT = 0.1` seconds (`100 ms` waktu simulasi per tick tetap)
- Simulasi gameplay menggunakan fixed timestep; rendering dan visual interpolation **tidak boleh menentukan hasil simulasi**.
- `20 Hz` (`SIM_DT = 0.05 s`) diperbolehkan semata-mata sebagai pembanding performa dalam eksperimen teknis/benchmark, **bukan baseline yang disetujui**.
- Risiko teknis pada `10 Hz` (tunneling, deteksi kontak/jangkauan, cadence update target, dan stabilitas gerak) serta kriteria lulus MV1 didokumentasikan pada **§6.4** dan **§11.2**.

### 2.5 Target Tie-Break — Player Unit Wins Against Wall — `APPROVED BY DEVELOPER — 15 DECEMBER 2026`
- Bandingkan **traversable path distance** ke semua kandidat Soldier/Hero hidup yang terjangkau dengan path distance ke **Wall**.
- Jika jarak unit player dan Wall sama dalam toleransi **`TIE_DISTANCE_EPSILON_WU = 0.05 WU`** (`5 centi-WU`), **prioritaskan unit player** terhadap Wall.
- Jika beberapa unit player sama-sama berada dalam jarak minimum dalam toleransi `0.05 WU`, pilih satu kandidat menggunakan **seeded deterministic random tie-break**.
- Target yang sudah dipilih **dipertahankan** hingga kondisi invalidation/retarget yang sah terjadi (**dilarang** melakukan random reroll setiap tick).
- Seeded RNG wajib 100% reproduksibel untuk automated tests.
- **Option A — Excess Damage Discarded** tetap tidak berubah.

### 2.6 Battlefield Dimension — 36 × 28 WU Approved as MV1 Baseline — `APPROVED BY DEVELOPER — 15 DECEMBER 2026`
- **Lebar medan (`FIELD_WIDTH_WU`)**: **`36.0 WU`** (3 kolom masing-masing **`12.0 WU`**: `LEFT [0, 12)`, `CENTER [12, 24)`, `RIGHT [24, 36]`).
- **Tinggi/kedalaman medan (`FIELD_HEIGHT_WU`)**: **`28.0 WU`**:
  - `OUTER_FIELD` (Northern Approach): **`12.0 WU`** (`y ∈ [0.0, 12.0)`).
  - Tactical Front Row (`Zone 1–3`): **`8.0 WU`** (`y ∈ [12.0, 20.0)`).
  - Tactical Rear Row (`Zone 4–6`): **`8.0 WU`** (`y ∈ [20.0, 28.0]`).
  - Total tinggi: `12.0 + 8.0 + 8.0 = 28.0 WU`.
- Dimensi ini merupakan **baseline pengujian MV1**, bukan keputusan final pixel scale, rasio layar, ataupun ukuran sprite.

### 2.7 Monster Spawn Position — Option A Approved — `APPROVED BY DEVELOPER — 15 DECEMBER 2026`
- **Keputusan Disetujui**: **Option A** — seluruh monster awal di-spawn pada sabuk utara **`OUTER_FIELD` dengan rentang `y ∈ [0.5, 4.0] WU`**.
- *(Option B `y ∈ [0.5, 11.5] WU` berstatus **`REJECTED / SUPERSEDED BY OPTION A`**.)*
- **Koordinat Spawn `x`**: tetap berada di dalam kolom lane awal (`LEFT`, `CENTER`, `RIGHT`) dengan margin tepi **`0.5 WU`** (`LEFT: [0.5, 11.5]`, `CENTER: [12.5, 23.5]`, `RIGHT: [24.5, 35.5]`).
- **Cakupan Wajib**: berlaku untuk **seluruh monster reguler** (Basic & Elite) **dan delayed Boss (`Dullahan`)** ketika threshold `≤ 50%` terpenuhi.
- **Determinisme**: tetap menggunakan generasi posisi seeded deterministik (`IndividualSpawnManifest._make_local_rng()`, `snappedf(..., 0.01)`).

### 2.8 Wall Navigation Goal — Option A Approved — `APPROVED BY DEVELOPER — 15 DECEMBER 2026`
- **Keputusan Disetujui**: **Option A** — **seluruh garis Wall yang valid (`y = 28.0 WU`, `x ∈ [0.0, 36.0]`)** menjadi multi-cell navigation goal, bukan hanya satu titik tengah `(18.0, 28.0)`.
- *(Option B single center target point berstatus **`REJECTED / SUPERSEDED BY OPTION A`**.)*
- **Domain Ground vs Air**: domain `MOVEMENT_GROUND` dan `MOVEMENT_AIR` dievaluasi secara terpisah bila diperlukan (§7.3B) untuk menemukan sel/titik Wall terdekat yang dapat dijangkau.
- **Single Wall HP Authority**: multi-cell Wall goal murni geometri navigasi; **tidak membuat beberapa objek Wall atau beberapa HP Wall** — seluruh damage tetap menuju satu sumber `FortressModel.take_wall_damage()` (`wall_hp` / `wall_max_hp`).
- **Batas Tahap**: implementasi navigasi/pathfinding Wall goal menjadi tanggung jawab **MV2**, bukan MV1.

### 2.9 Monster Collision — Option B Approved (Requirement) — `APPROVED BY DEVELOPER — 15 DECEMBER 2026`
- **Keputusan Disetujui (High-Level Requirement)**: **Option B — Physical Collision / Avoidance WAJIB aktif**. Monster tidak boleh sekadar menembus satu sama lain seolah-olah tidak ada collision.
- *(Option A tanpa collision / pass-through bebas berstatus **`REJECTED / SUPERSEDED BY OPTION B`**.)*
- **Batasan Arsitektur Wajib**:
  - **DILARANG** mengasumsikan full RVO/ORCA atau 1 `NavigationAgent2D` per monster layak untuk `3.700` monster, CPU kelas rendah (Intel Celeron/Pentium 4 GB RAM), dan Android kelas rendah.
  - Solusi collision harus ringan, deterministik pada runtime yang sama, dan bebas alokasi heap per tick.
- **Status Algoritma Eksak**: Kebutuhan tingkat tinggi (*Collision Enabled*) berstatus **`APPROVED`**, sedangkan **algoritma collision eksak beserta parameter radius/kompresi kerumunan (§7.4 & §17.1.A)** tetap berstatus **`PENDING DEVELOPER APPROVAL`** sampai developer meninjau perbandingan & kriteria penerimaan yang terukur.

---

## 3. Current Codebase Audit

Audit dilakukan langsung pada kode runtime terkini (baseline `a6ce85d`, identik secara runtime dengan `b6955f4` — belum ada kode runtime yang diubah):

| # | Aspek Audit | Implementasi Aktual Saat Ini | Lokasi Kode Eksak |
| :-: | :--- | :--- | :--- |
| **1** | **Representasi Posisi Monster** | Sepenuhnya diskret: `lane` (`LEFT`/`CENTER`/`RIGHT`), `tactical_zone` (`0..6`), dan `approach_distance` (`2 → 1 → 0`). `position_in_lane` (`0.0..1.0`) dan `lateral_offset` (`-48.0..+48.0`) hanya diisi 1× saat spawn di `IndividualSpawnManifest` dan tidak pernah diperbarui saat battle. Unit player (`PartyModel`, `DeploymentComposition`) hanya menyimpan `current_zone` & `tactical_zone` diskret. | `scripts/domain/model/monster_entity.gd:219-231`, `scripts/domain/model/individual_spawn_manifest.gd:198-199`, `scripts/domain/model/party_model.gd:24-25`, `scripts/domain/model/deployment_composition.gd:28-29` |
| **2** | **Algoritma Pergerakan & Cadence** | Countdown integer `ticks_until_advance -= 1`; saat `<= 0` di-reset ke `maxi(1, ent.move_speed_ticks)` (Goblin/Bat=`1`, Skeleton=`2`, Orc=`3`, Golem=`4`) lalu melompat instan ke tahap/zona berikutnya bila tidak ada defender di zona saat ini. | `scripts/simulation/combat_engine.gd:1910-1946`, `scripts/domain/content/phase8b_monster_catalog.gd:48,66,84,102,120` |
| **3** | **Kontinu vs Transisi Zona** | **100% transisi diskret** (`approach_distance 2→1→0` → teleport `Zone 1/2/3` → teleport `Zone 4/5/6` + `at_wall = true`). Zero gerak 2D kontinu atau path following. | `scripts/simulation/combat_engine.gd:1913-1939` |
| **4** | **Target Selection** | Terkunci per lane (`TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL`). `_resolve_lane_target_info()` mem-precompute 6 slot `(lane × front/rear)` per tick, memilih `DeploymentComposition` hidup pertama lalu `HeroModel` hidup pertama berdasarkan urutan array di lane monster, atau `WALL`. Ditimpa setiap tick tanpa metrik jarak dan tanpa tie-break RNG. | `scripts/simulation/combat_engine.gd:1650-1730, 1873-1903` |
| **5** | **Audit Implementasi `RETREAT` & Siklus Selesainya** | `send_commander_command(TYPE_RETREAT)` memanggil `get_retreat_target_zone(current_zone)` (`CENTER_APPROACH→GATE`, `LEFT/RIGHT_FLANK→WALL`, `GATE/WALL/FORTRESS→FORTRESS`), langsung memindahkan unit secara instan ke zona mundur, dan menyetel `tactical_intent = "RETREAT"`. **Dua temuan kritis**: (a) **tidak ada reset target monster**, dan (b) **tidak ada mekanisme "Retreat selesai" otomatis** — `tactical_intent` tetap bernilai `"RETREAT"` tanpa batas waktu hingga player mengirim command lain atau battle berakhir! Selain itu `get_retreat_target_zone()` masih menggunakan nama legacy `GATE`/`FORTRESS`. | `scripts/application/coordinators/game_coordinator.gd:2476-2495, 2626-2635`, `scripts/domain/model/party_model.gd:27,44-49`, `scripts/domain/model/deployment_composition.gd:31,48-52` |
| **6** | **Metrik Jarak** | Tidak ada metrik jarak kontinu (bukan Euclidean, Manhattan, ataupun path distance); hanya kesamaan `tactical_zone` dan hop integer `approach_distance`. | `scripts/simulation/combat_engine.gd:1661-1729, 1905-1939` |
| **7** | **Peran `lane` & `tactical_zone`** | Digunakan sekaligus sebagai rel gerak, filter target keras, bucket combat `zone_buckets[1..6]`, kunci deduplikasi aura `trait\|lane\|tz`, serta klasifikasi snapshot M4A & Debug UI 6 zona. | `scripts/simulation/combat_engine.gd:1881, 1948-1956`, `scripts/application/coordinators/game_coordinator.gd:4965-5035`, `scripts/presentation/views/prototype_debug_view.gd:4480-4670` |
| **8** | **Deterministic / Seeded RNG** | Nol penggunaan global RNG (`randf`/`randi`) di domain. Proyek sudah memakai hash stateless `CombatEngine._seeded_float()` dan `RandomNumberGenerator` lokal ber-seed di `IndividualSpawnManifest._make_local_rng()`. | `scripts/simulation/combat_engine.gd:1453`, `scripts/domain/model/individual_spawn_manifest.gd:170` |
| **9** | **Simulation Timestep & Interpolation** | `GameCoordinator.BASE_TICK_DURATION = 1.0` detik (`1 Hz` pada `1x`); `GameController._battle_timer` menjadwalkan one-shot `Timer` (`delay = 1.0 / maxf(0.5, speed)`). Belum ada `SIM_DT = 0.1 s` dan belum ada visual interpolation. | `scripts/application/coordinators/game_coordinator.gd:108, 2774, 3089-3102`, `scripts/presentation/controllers/game_controller.gd:847-878` |
| **10** | **Bottleneck Skala 3.700 Monster** | (a) Deep-copy metadata statis per `MonsterEntity` (`~10,4 KB/entitas` → `37,50 MB` static RAM delta pada Wave 99), (b) iterasi penuh seluruh 3.700 entitas tiap tick termasuk `DEAD`/`QUEUED`, (c) kloning snapshot penuh non-battle tiap tick, dan (d) potensi ledakan CPU jika pathfinding dibuat per-monster (`3.700 × T` query A* per tick). | `scripts/domain/model/monster_entity.gd:709-712`, `scripts/simulation/combat_engine.gd:1885-1956`, [PHASE_9B_VISUAL_LAYOUT.md](PHASE_9B_VISUAL_LAYOUT.md) §12.7.2 |

---

## 4. Coordinate System

### 4.1 World Unit (`WU`) Space
- Seluruh ruang simulasi 2D menggunakan koordinat kartesian kontinu `(x, y)` dalam satuan **World Unit (`WU`)**:
  - **Sumbu `x` (Barat → Timur / Kiri → Kanan)**: `x ∈ [0.0, 36.0] WU`, centerline medan di `x = 18.0 WU`.
  - **Sumbu `y` (Utara → Selatan / Approach → Wall)**: `y ∈ [0.0, 28.0] WU`, di mana `y = 0.0` adalah batas utara `OUTER_FIELD` dan `y = 28.0` adalah garis kontak **Wall**.
- Sifat wajib:
  - 100% independen dari resolusi viewport, zoom kamera, ukuran tile piksel, maupun ukuran kanvas sprite.
  - Tidak ada angka `WU` (koordinat, jarak, kecepatan) yang ditampilkan di UI pemain normal.

### 4.2 Derived Spatial Classification (`lane` & `tactical_zone`)
Fungsi pure-domain memetakan `(x, y)` WU secara deterministik tanpa mengubah pergerakan:

| Fungsi Turunan | Aturan Interval Eksak (Half-Open di Batas Dalam, Tertutup di Tepi Medan) | Output Kanonikal |
| :--- | :--- | :--- |
| `derive_lane(x)` | `x < 12.0` | `"LEFT"` |
| `derive_lane(x)` | `12.0 <= x < 24.0` | `"CENTER"` |
| `derive_lane(x)` | `x >= 24.0` | `"RIGHT"` |
| `derive_tactical_zone(pos)` | `pos.y < 12.0` | `0` (`OUTER_FIELD`) |
| `derive_tactical_zone(pos)` | `12.0 <= pos.y < 20.0` dan `lane == LEFT / CENTER / RIGHT` | `1` (`FRONT-L`) / `2` (`FRONT-C`) / `3` (`FRONT-R`) |
| `derive_tactical_zone(pos)` | `pos.y >= 20.0` dan `lane == LEFT / CENTER / RIGHT` | `4` (`REAR-L`) / `5` (`REAR-C`) / `6` (`REAR-R`) |

- **Zero Teleport Invariant**: saat `world_pos` melintas batas `x = 12.0`, `x = 24.0`, `y = 12.0`, atau `y = 20.0`, posisi `world_pos` berubah mulus secara kontinu (`world_pos += dir * step`); `lane` dan `tactical_zone` hanya ikut diperbarui sebagai klasifikasi turunan.

### 4.3 Anchor Default Zona Taktis untuk Unit Player (`1..6`)
Pusat geometris masing-masing dari 6 zona taktis (digunakan sebagai anchor koordinat WU awal bagi `PartyModel` dan `DeploymentComposition`):

| Tactical Zone | Label Kanonikal | Rentang `x` (WU) | Rentang `y` (WU) | Pusat Zona `(x, y)` WU |
| :---: | :---: | :---: | :---: | :---: |
| `1` | `FRONT-L` | `[0.0, 12.0)` | `[12.0, 20.0)` | `(6.0, 16.0)` |
| `2` | `FRONT-C` | `[12.0, 24.0)` | `[12.0, 20.0)` | `(18.0, 16.0)` |
| `3` | `FRONT-R` | `[24.0, 36.0]` | `[12.0, 20.0)` | `(30.0, 16.0)` |
| `4` | `REAR-L` | `[0.0, 12.0)` | `[20.0, 28.0]` | `(6.0, 24.0)` |
| `5` | `REAR-C` | `[12.0, 24.0)` | `[20.0, 28.0]` | `(18.0, 24.0)` |
| `6` | `REAR-R` | `[24.0, 36.0]` | `[20.0, 28.0]` | `(30.0, 24.0)` |

---

## 5. Battlefield Dimensions and Navigation Grid Resolution

### 5.1 Resolusi Kontradiksi Draft Sebelumnya (`48 × 36` vs `36 × 28`)
Audit terhadap draft awal (`a6ce85d`) menemukan inkonsistensi:
- §10 sebelumnya menyebut contoh grid **`48 × 36 = 1.728` sel**, sedangkan §13 menyebut **`36 × 28 = 1.008` sel**.
- Setelah developer menyetujui **Battlefield World Dimensions = `36.0 × 28.0 WU`** (§2.6), angka `48 × 36` terbukti **tidak konsisten secara matematis** dengan `36 × 28 WU`:
  - Jika `cell_size = 1.0 WU`, maka `36 / 1.0 = 36` dan `28 / 1.0 = 28` (`36 × 28 = 1.008` sel), bukan `48 × 36`.
  - Jika `cell_size = 0.75 WU`, maka `36 / 0.75 = 48` tetapi `28 / 0.75 = 37.333...` (tidak habis dibagi bilangan bulat dan membuat rasio `48 × 36` = `4:3` bertentangan dengan rasio medan `36 × 28` = `9:7`).
- **Keputusan Resolusi**: Angka **`48 × 36 = 1.728` sel RESMI DIHAPUS / SUPERSEDED**. Seluruh kalkulasi grid navigasi kini diturunkan secara ketat dari dimensi medan `36.0 × 28.0 WU` menggunakan rumus konversi eksplisit di bawah.

### 5.2 Pemisahan Tegas 5 Konsep Dimensi

| # | Konsep | Definisi & Satuan | Nilai Resmi / Status |
| :-: | :--- | :--- | :--- |
| **1** | **Battlefield World Dimensions** | Ukuran total ruang simulasi kontinu dalam `WU` | **`36.0 × 28.0 WU`** *(APPROVED MV1 Baseline — 15 Dec 2026)* |
| **2** | **Tactical Zone Dimensions** | Pembagian ruang simulasi menjadi 6 zona + approach dalam `WU` | 3 kolom × `12.0 WU`; `OUTER_FIELD` `12.0 WU` + `FRONT` `8.0 WU` + `REAR` `8.0 WU` *(APPROVED MV1 Baseline)* |
| **3** | **Navigation Cell Size (`CELL_SIZE_WU`)** | Lebar & tinggi 1 sel grid navigasi bujur sangkar dalam `WU/sel` | **Kandidat Utama MV2: `1.0 WU/sel`** *(kandidat uji pembanding: `0.5 WU/sel` — divalidasi di benchmark MV2)* |
| **4** | **Navigation Grid Resolution** | Jumlah kolom × baris sel navigasi (bilangan bulat, tanpa satuan) | Diturunkan dari rumus: `grid_cols = ceil(FIELD_WIDTH_WU / CELL_SIZE_WU)`, `grid_rows = ceil(FIELD_HEIGHT_WU / CELL_SIZE_WU)` |
| **5** | **Rendering Resolution** | Ukuran viewport layar & skala proyeksi kamera dalam `pixels` | `1280×720` / `1560×720` / `1600×720` (`WU → px` **BELUM DIKUNCI**; bukan bagian MV1) |

### 5.3 Analisis Kandidat Resolusi Grid untuk `36 × 28 WU`

Rumus konversi koordinat dunia ↔ sel grid:
```text
grid_cols   = int(ceil(FIELD_WIDTH_WU  / CELL_SIZE_WU))
grid_rows   = int(ceil(FIELD_HEIGHT_WU / CELL_SIZE_WU))
total_cells = grid_cols * grid_rows
cell_x      = clampi(int(floor(world_pos.x / CELL_SIZE_WU)), 0, grid_cols - 1)
cell_y      = clampi(int(floor(world_pos.y / CELL_SIZE_WU)), 0, grid_rows - 1)
cell_center = Vector2((cell_x + 0.5) * CELL_SIZE_WU, (cell_y + 0.5) * CELL_SIZE_WU)
```

| Parameter Evaluasi | **Kandidat Utama MV2: `1.0 WU/sel`** | **Kandidat Pembanding MV2: `0.5 WU/sel`** |
| :--- | :--- | :--- |
| **Grid Resolution** | **`36 × 28`** *(membagi habis `12 WU`, `8 WU`, `12 WU` tanpa sisa)* | **`72 × 56`** *(membagi habis `12 WU`, `8 WU`, `12 WU` tanpa sisa)* |
| **Total Node (`V`)** | **`1.008` sel** | **`4.032` sel** (`4×` lebih banyak node) |
| **Akurasi Pathfinding** | Cukup presisi untuk rintangan ukuran `≥ 1.0 WU` dan navigasi lintas zona `12 × 8 WU`; pada jarak dekat dengan target (`< 1.5 WU`), gerak memakai vektor sub-sel langsung ke `target.world_pos` sehingga tidak ada efek snapping kotak. | Lebih halus untuk celah rintangan sempit (`0.5–1.0 WU`); masih memerlukan vektor sub-sel pada kontak langsung. |
| **Estimasi Memori per Target Field** *(kompleksitas memori teoritis, bukan benchmark)* | `PackedInt32Array(1.008)` jarak (`4,03 KB`) + `PackedByteArray(1.008)` arah (`1,01 KB`) ≈ **`5,04 KB` / target** → `10` target ≈ **`~50,4 KB`** | `PackedInt32Array(4.032)` (`16,13 KB`) + `PackedByteArray(4.032)` (`4,03 KB`) ≈ **`20,16 KB` / target** → `10` target ≈ **`~201,6 KB`** |
| **Estimasi Biaya Rebuild & Query** *(kompleksitas algoritmik, BELUM diukur)* | Rebuild 1 target field: `O(V log V)` dengan `V = 1.008` (~`8×` tepi per sel → `~8.064` relaksasi worst-case); Query jarak/arah per monster: **`O(1)`** (1 akses array). | Rebuild `~4,5×` lebih berat dari `1.0 WU/sel` (`V = 4.032`, `~32.256` relaksasi worst-case); Query tetap **`O(1)`**. |
| **Kecocokan untuk 3.700 Monster** | **Sangat cocok sebagai kandidat awal MV2** karena rebuild field jauh lebih ringan di CPU Celeron/Pentium & Android low-end sementara query 3.700 monster tetap `O(1)` per `(monster, target)`. | Hanya dipakai jika uji visual/gameplay MV2 membuktikan resolusi `1.0 WU/sel` gagal menavigasi celah rintangan penting. |

> [!NOTE]
> Seluruh angka biaya rebuild/query di atas adalah **analisis kompleksitas algoritmik dan ukuran struktur data teoritis**, **bukan hasil benchmark runtime**. Waktu milidetik aktual wajib diukur saat prototipe MV2 dibangun.

---

## 6. Continuous Movement Model

### 6.1 Pemetaan Kecepatan Katalog (`move_speed_ticks` → `move_speed_wu`) & Audit Pacing Legacy
Audit langsung terhadap `scripts/domain/content/phase8b_monster_catalog.gd` (`L48, 66, 84, 102, 120, 144, 173, 199, 227, 254, 283`), `scripts/domain/model/monster_entity.gd:816`, dan `scripts/simulation/combat_engine.gd:1910-1939` menemukan:
- Pada sistem diskret lama (`BASE_TICK_DURATION = 1.0 s`, `approach_distance = 2`), monster membutuhkan tepat **4 lompatan** untuk mencapai Wall (`approach 2→1`, `1→0`, `OUTER_FIELD→FRONT`, `FRONT→REAR + at_wall = true`) = **`4 × move_speed_ticks` detik**!
- **`Orc Berserker` (`phase8b_monster_catalog.gd:198-199`) berada pada tier `SPEED_MEDIUM` (`move_speed_ticks = 2`)**, bukan `SPEED_MEDIUM_SLOW` *(koreksi dari draft sebelumnya)*.
- **Pemisahan Status**: Kecepatan maksimum **`3.6 WU/s`** berstatus **`APPROVED`**, sedangkan nilai kecepatan per tier (`3.0 / 2.2 / 1.8 / 1.2 WU/s`) berstatus **`CANDIDATE TUNING VALUES — PENDING DEVELOPER DECISION`** (dikonfigurasi data-driven, bukan keputusan balance final). **Nilai kandidat ini TIDAK melestarikan tempo lama 1:1** — monster cepat (`Bat`/`Goblin`) menempuh `24.0–27.5 WU` (`y ∈ [0.5, 4.0] → y = 28.0`) sekitar `1,7×–2,3×` lebih lambat daripada `4,0 s` lama:

| Tingkat Kecepatan Phase 8B | Monster Eksak di Katalog (`phase8b_monster_catalog.gd`) | Interval Lama (`move_speed_ticks` @ 1 Hz) | Waktu Tempuh Lama ke Wall (`4 × ticks`) | Kecepatan `move_speed_wu` | Perpindahan / Tick `10 Hz` | Waktu Tempuh Baru (`24.0–27.5 WU`, tanpa halangan) | Status |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| `SPEED_VERY_FAST` | Bat (`L120`), Bloodwing Bat (`L254`) | `1 s/hop` | `4.0 s` | **`3.6 WU/s`** *(max speed)* | `0.36 WU/tick` | `6.7–7.6 s` (`+68%..+90%`) | **`3.6 WU/s` APPROVED (max)** |
| `SPEED_FAST` | Goblin (`L48`), Goblin Warlord (`L144`) | `1 s/hop` | `4.0 s` | `3.0 WU/s` | `0.30 WU/tick` | `8.0–9.2 s` (`+100%..+130%`) | `CANDIDATE TUNING VALUE` |
| `SPEED_MEDIUM` | Skeleton (`L66`), Skeleton Knight (`L173`), **Orc Berserker (`L199`)**, Dullahan (`L283`) | `2 s/hop` | `8.0 s` | `2.2 WU/s` | `0.22 WU/tick` | `10.9–12.5 s` (`+36%..+56%`) | `CANDIDATE TUNING VALUE` |
| `SPEED_MEDIUM_SLOW` | Orc (`L84`) | `3 s/hop` | `12.0 s` | `1.8 WU/s` | `0.18 WU/tick` | `13.3–15.3 s` (`+11%..+27%`) | `CANDIDATE TUNING VALUE` |
| `SPEED_VERY_SLOW` | Golem (`L102`), Crystal Golem (`L227`) | `4 s/hop` | `16.0 s` | `1.2 WU/s` | `0.12 WU/tick` | `20.0–22.9 s` (`+25%..+43%`) | `CANDIDATE TUNING VALUE` |

- **Evaluasi Pacing Tanpa Mengubah Combat Stat**: Seluruh `move_speed_wu` per tier disimpan dalam tabel data-driven tunggal di `BattlefieldCoordinateSpace` tanpa menyentuh `HP/ATK/DEF/MDEF/ASPD/TC`. Developer dapat menguji dan menyetel kecepatan tier langsung setelah MV1 berjalan. *(Catatan kompatibilitas test lama: suite regresi Phase 6/8/M3 yang hanya menjalankan 4–6 detik dan mengharapkan Goblin mencapai Wall wajib diaudit saat MV1 dibuka — lihat §13.7.)*

### 6.2 Integrasi Gerak Kontinu per Tick (`SIM_DT = 0.1 s`)
1. Simpan `prev_world_pos = world_pos` pada awal setiap fixed simulation tick.
2. Entitas dengan status `DEAD`, `PENDING_BOSS`, atau `QUEUED` (`arrival_delay_seconds > 0.0`) tidak bergerak (`velocity = Vector2.ZERO`).
3. Jika target valid berada dalam `attack_range_wu` (atau jarak ke Wall `<= attack_range_wu` saat menarget Wall): `velocity = Vector2.ZERO`, entitas masuk status `MOVE_HOLDING` / `MOVE_AT_WALL`.
4. Jika di luar jangkauan serang:
   - Ambil vektor arah gerak satuan `dir: Vector2` (pada MV1: vektor arah kontinu lurus menuju tujuan di lane/zona baseline; pada MV2–MV3: vektor arah dari `NavigationService` / flow field + sub-cell precision).
   - Hitung langkah terbatas tanpa overshoot: `step_dist = minf(move_speed_wu * SIM_DT, dist_to_stop_point)`.
   - Perbarui `velocity = dir * (step_dist / SIM_DT)` dan `world_pos += dir * step_dist`.
   - Clamp `world_pos` ke dalam batas medan sah `[0.0, 36.0] × [0.0, 28.0]`.
   - Perbarui klasifikasi turunan: `lane = derive_lane(world_pos.x)` dan `tactical_zone = derive_tactical_zone(world_pos)`.

### 6.3 Domain Gerak (`MOVEMENT_GROUND` vs `MOVEMENT_AIR`)
- `MOVEMENT_GROUND` (Goblin, Skeleton, Orc, Golem, Dullahan): mengikuti layer navigasi darat yang menghormati obstacle statis/dinamis.
- `MOVEMENT_AIR` (Bat, Bloodwing Bat): menggunakan layer udara (mengabaikan rintangan darat rendah, tetap dibatasi batas medan luar `36 × 28 WU` dan jangkauan serang). *(Lihat pertanyaan terbuka gameplay §17.1.B D6 terkait jangkauan/interaksi serangan udara — `PENDING DEVELOPER APPROVAL`.)*

### 6.4 Analisis Risiko `10 Hz` (`SIM_DT = 0.1 s`) & Kriteria Pengujian Memadai
Karena `SIM_HZ = 10` (`SIM_DT = 0.1 s`) disetujui sebagai baseline resmi:
1. **Risiko Tunneling**:
   - Monster tercepat (`3.6 WU/s`) hanya berpindah **`0.36 WU` per tick** — lebih kecil dari ukuran sel navigasi `1.0 WU` (`36%` lebar sel) dan jauh lebih kecil dari ketebalan zona (`8.0 WU`) maupun jangkauan melee (`≥ 0.8–1.2 WU`).
   - *Mitigasi*: setiap langkah di-clamp dengan `minf(move_speed_wu * SIM_DT, dist_to_stop_point)` dan `world_pos` selalu di-clamp ke `[0.0, 36.0] × [0.0, 28.0]` sehingga monster **tidak mungkin** melompati Wall (`y = 28.0`) atau menembus target berhenti.
2. **Risiko Collision / Range Detection**:
   - Pemeriksaan kontak berbasis radius/jarak (`dist <= attack_range_wu`) dengan langkah `≤ 0.36 WU/tick` tidak akan melewatkan target jika `attack_range_wu >= 0.5 WU` (atau jika pemeriksaan *swept segment distance* digunakan bila kecepatan ditingkatkan di atas `5.0 WU/s`).
3. **Risiko Target Update Cadence**:
   - Pada `10 Hz`, respons terhadap kematian target atau `RETREAT` terjadi dalam `≤ 0.1 s` waktu simulasi (tidak terasa lag bagi pemain). Staggered periodic re-check (mis. tiap `N = 5` tick = `0.5 s`) menjaga respons *baiting/luring* tetap cepat tanpa memindai 3.700 monster tiap tick.
4. **Risiko Movement Stability (Jitter/Overshoot)**:
   - Overshoot di sekitar target atau sudut sel dicegah dengan *arrival clamping* (`step_dist <= dist_to_target`) serta smoothing arah flow field / retarget hysteresis (`RETARGET_HYSTERESIS_WU`).
5. **Kriteria Pengujian Wajib MV1 untuk Membuktikan `10 Hz` Memadai**:
   - Tidak ada monster (`1.2–3.6 WU/s`) yang melewati `y > 28.0 WU` atau keluar `[0, 36]` pada `1x`, `2x`, `4x`, dan headless stepping.
   - Tidak ada monster yang melompati batas zona tanpa melewati posisi di dalam zona tersebut secara kontinu (`|world_pos(t) - world_pos(t-1)| <= move_speed_wu * SIM_DT + 1e-5`).
   - Total waktu tempuh dan DPS combat pada `10 Hz` (dengan cooldown berbasis detik simulasi) tetap konsisten secara deterministik lintas kecepatan `1x / 2x / 4x`.
   - Jika pengujian MV1/MV2 membuktikan `10 Hz` menimbulkan instabilitas gerak atau ketidakakuratan kontak yang tidak dapat diselesaikan dengan *arrival clamping*, hasil eksperimen `10 Hz` vs `20 Hz` wajib dilaporkan ke developer sebelum mengubah baseline.

---

## 7. Navigation Architecture

### 7.1 Evaluasi Ulang Teknologi Pathfinding (Kriteria: 3.700 Monster, Laptop 4 GB Celeron/Pentium, Low-End Android)

Aturan keras yang wajib dipenuhi:
- **TIDAK** membuat `3.700` `NavigationAgent2D` secara otomatis.
- **TIDAK** menjalankan path query untuk seluruh monster pada setiap frame.
- **TIDAK** mengasumsikan full RVO/ORCA sebagai solusi otomatis; collision fisik antar-monster **WAJIB aktif** (§2.9 `APPROVED`), tetapi harus memakai algoritma ringan yang diuji benchmark untuk `3.700` monster (§7.4).
- **TIDAK** mengasumsikan fixed lane pada navigasi.
- Mendukung obstacle, **seluruh garis Wall sebagai multi-cell goal (§2.8 `APPROVED`)**, dan navigasi `GROUND` vs `AIR` terpisah.

| Pendekatan | Kesesuaian 3.700 Monster & 4 GB Celeron / Android | Biaya Query Target Selection (`M × T`) | Determinisme & Pure-Domain | Keputusan |
| :--- | :--- | :--- | :--- | :--- |
| **`NavigationServer2D` / `NavigationAgent2D`** | **TIDAK COCOK** bila per-monster Node (3.700 SceneTree Nodes + RVO avoidance sangat berat di mobile low-end & 4 GB RAM). | `3.700 × T` panggilan `map_get_path()` + alokasi `PackedVector2Array` (mahal saat mass retarget). | **Lemah**: sinkronisasi navmesh *async* antar physics frame; bergantung pada SceneTree/Server. | **DITOLAK** sebagai mesin navigasi utama |
| **`AStarGrid2D` (Godot Built-in C++)** | Layak untuk query jarang, tetapi **rentan spike** bila 3.700 monster melakukan mass retarget bersamaan (`RETREAT` / unit mati). | `O(M × T × V log V)` bila dipanggil per pasangan `(monster, target)`. | Baik (`RefCounted`, sinkron), tetapi masih per-pair A*. | **Kandidat Fallback / Validator MV2 saja** (bukan query per-monster tiap frame) |
| **`AStar2D` (Manual Graph)** | Tidak fleksibel untuk tujuan arbitrer & dynamic obstacle; tetap mahal untuk mass retarget. | `O(M × T × E log V)`. | Baik (`RefCounted`), tetapi maintenance edge graf tinggi. | **DITOLAK** |
| **Custom Pure-Domain 2D Grid + Shared Target-Centric Reverse Flow/Distance Fields** | **PALING COCOK**: zero per-monster `Node`, `< 200 KB` buffer reusable, biaya rebuild berskala dengan jumlah **target (`T ≤ 10`)** bukan jumlah **monster (`M = 3.700`)**; dipasangkan dengan collision ringan terpisah (§7.4). | **`O(1)` per `(monster, target)`** dari tabel jarak integer `centi-WU` (`PackedInt32Array`) yang dihitung 1× per target dirty! | **100% Pure-Domain `RefCounted`**, sinkron, urutan ekspansi & tie deterministik penuh, mudah diuji headless. | **DIREKOMENDASIKAN (Divalidasi Benchmark MV2)** |

### 7.2 Pemisahan Tanggung Jawab 6 Lapisan Navigasi & Gerak

| Lapisan | Pemilik | Tanggung Jawab Eksak | Tidak Boleh Melakukan |
| :--- | :--- | :--- | :--- |
| **1. Static Navigation Data** | `NavigationMap2D` | Dimensi `36 × 28 WU`, `CELL_SIZE_WU`, grid resolusi `36 × 28`, bitmask rintangan statis (`GROUND` vs `AIR`), daftar sel Wall goal. | Menyimpan HP, target monster, atau referensi `Node`. |
| **2. Dynamic Obstacles** | `NavigationMap2D` (overlay bitmask) | Bitmask terpisah untuk rintangan sementara (jika diaktifkan nanti); menaikkan `map_revision` agar cache field tahu kapan harus rebuild. | Mengubah stat monster atau memicu render langsung. |
| **3. Path Distance & Flow Fields** | `NavigationService` | Menyimpan cache `TargetFlowField` per target aktif + Wall (di-rebuild **hanya saat target pindah `>= 0.5 WU` atau `map_revision` berubah**). Menyediakan `query_path_distance_centi_wu(pos, target_key, domain)` dan `sample_move_direction(pos, target_key, domain)` dalam `O(1)`. | Mengubah `MonsterEntity` secara langsung atau memakai global RNG. |
| **4. Target Selection** | `TargetSelectionService` | Membaca jarak path dari `NavigationService`, menerapkan aturan Player vs Wall (`0.05 WU`), seeded random tie-break, retensi target, dan pengecualian Retreat R4. | Melakukan integrasi posisi atau perhitungan damage. |
| **5. Movement Integration** | `CombatEngine` (+ `ContinuousMovementRules`) | Menjalankan integrasi `world_pos` pada `SIM_DT = 0.1 s`, clamping batas `36 × 28 WU`, dan pembaruan klasifikasi turunan `lane` & `tactical_zone`. | Membaca ukuran layar/piksel atau `_process(delta)`. |
| **6. Presentation Interpolation** | View / Visual Layer (MV6 / Phase 9C) | Menghitung `alpha`, menginterpolasi `prev_world_pos.lerp(world_pos, alpha)`, dan memproyeksikan `WU → Camera B screen pixels`. | Memutasi `MonsterEntity` atau menentukan hasil simulasi. |

### 7.3 Pseudocode Konseptual Shared Navigation / Reverse Flow Field

```gdscript
# KONSEPTUAL SAJA — BUKAN IMPLEMENTASI RUNTIME (Akan dibangun & di-benchmark pada MV2)
# Bobot integer centi-WU untuk meminimalkan divergensi jarak lintas CPU (Windows x64 / Android ARM64):
const COST_ORTHO_CWU: int = 100   # 1.00 WU
const COST_DIAG_CWU: int  = 141   # ~1.41 WU (floor(sqrt(2)*100))
const INF_DIST_CWU: int   = 2147483647

# Dipanggil 1x saat target baru muncul / berpindah >= 0.5 WU / map_revision berubah.
# Untuk WALL: goal_cells = seluruh sel walkable pada baris selatan (y = 27, x = 0..35).
func rebuild_reverse_field(goal_cells: PackedInt32Array, movement_domain: String) -> TargetFlowField:
    var dist_cwu := PackedInt32Array()
    dist_cwu.resize(total_cells)
    dist_cwu.fill(INF_DIST_CWU)

    var next_dir := PackedByteArray()  # 0..7 arah 8-tetangga, 255 = GOAL/UNREACHABLE
    next_dir.resize(total_cells)
    next_dir.fill(255)

    var heap := MinBinaryHeap.new()    # Deterministic tie-order: (dist_cwu, cell_idx)
    for g_cell in goal_cells:
        if is_walkable(g_cell, movement_domain):
            dist_cwu[g_cell] = 0
            heap.push(0, g_cell)

    while not heap.is_empty():
        var curr := heap.pop_min()     # {dist, cell}
        if curr.dist > dist_cwu[curr.cell]:
            continue
        # Urutan 8 tetangga TETAP (N, S, W, E, NW, NE, SW, SE) + cek corner-cutting diagonal
        for dir_idx in range(8):
            var nb_cell: int = get_neighbor_cell(curr.cell, dir_idx)
            if nb_cell < 0 or not is_walkable(nb_cell, movement_domain):
                continue
            if is_diagonal(dir_idx) and blocks_diagonal_corner(curr.cell, dir_idx, movement_domain):
                continue
            var step_cost: int = COST_DIAG_CWU if is_diagonal(dir_idx) else COST_ORTHO_CWU
            var cand_dist: int = curr.dist + step_cost
            if cand_dist < dist_cwu[nb_cell]:
                dist_cwu[nb_cell] = cand_dist
                next_dir[nb_cell] = opposite_dir(dir_idx)  # Menunjuk dari nb_cell ke curr.cell
                heap.push(cand_dist, nb_cell)

    return TargetFlowField.new(dist_cwu, next_dir, map_revision)

# Query O(1) per monster (tanpa alokasi array per monster):
func query_path_distance_cwu(world_pos: Vector2, field: TargetFlowField, goal_exact_pos: Vector2) -> int:
    var cell_idx: int = world_to_cell_index(world_pos)
    var grid_d: int = field.dist_cwu[cell_idx]
    if grid_d >= INF_DIST_CWU:
        return INF_DIST_CWU
    if grid_d == 0:
        # Sudah di sel tujuan: gunakan jarak Euclidean langsung dalam centi-WU
        return int(round(world_pos.distance_to(goal_exact_pos) * 100.0))
    return grid_d + subcell_offset_cwu(world_pos, cell_idx, field.next_dir[cell_idx])
```

### 7.3B Pemilihan Sel Tujuan Wall yang Dapat Dijangkau (`APPROVED Option A — Implementasi di MV2`)
Sesuai keputusan **§2.8 (`APPROVED`)**, seluruh garis Wall valid (`y = 28.0 WU`, `x ∈ [0.0, 36.0]`) menjadi multi-cell navigation goal, dengan penanganan terpisah antara domain darat dan udara:
1. **Domain `MOVEMENT_GROUND`**:
   - `NavigationMap2D` mendaftarkan himpunan sel Wall goal `wall_ground_goal_cells`: seluruh sel baris selatan (`row = grid_rows - 1`, `x = 0..grid_cols - 1`) yang walkable pada bitmask `GROUND`.
   - `NavigationService` membangun 1 reverse Dijkstra field `wall_ground_field` dengan seluruh `wall_ground_goal_cells` di-seed serentak pada `dist_cwu = 0` (dihitung **1× per battle**, hanya rebuild bila `map_revision` berubah).
   - Monster darat di sembarang `(x, y)` langsung membaca jarak terpendek ke **sel Wall terdekat yang dapat dijangkau** via `wall_ground_field.dist_cwu[cell_idx]` dalam `O(1)` dan mengikuti gradien `next_dir` hingga mencapai titik kontak di sepanjang `y = 28.0 WU`.
   - Jika dua sel Wall sama jauhnya, urutan tetangga kanonikal pada reverse Dijkstra (prioritas selatan lurus `S` sebelum diagonal) memilih jalur secara deterministik tanpa osilasi, dan semua sel Wall tetap merujuk satu target tunggal (`target_kind = "WALL", target_id = "WALL"`) serta satu otoritas HP (`FortressModel.take_wall_damage()`).
2. **Domain `MOVEMENT_AIR` (`Bat`, `Bloodwing Bat`)**:
   - Jika tidak ada obstacle udara, titik tujuan Wall terdekat di sepanjang garis Wall langsung adalah `(clampf(monster.world_pos.x, 0.0, 36.0), 28.0)` dengan jarak `int(round(absf(28.0 - monster.world_pos.y) * 100.0))` dalam `O(1)` (nol grid rebuild).
   - Jika obstacle udara ditambahkan di masa depan, `NavigationService` membangun `wall_air_field` terpisah menggunakan `wall_air_goal_cells` pada bitmask `AIR`.
3. **Batas Tahap**: Seluruh pembangunan `NavigationMap2D` dan `NavigationService` untuk Wall goal dieksekusi pada **MV2**, bukan MV1.

### 7.4 Monster-to-Monster Physical Collision Architecture (`Requirement: APPROVED | Exact Algorithm & Stage: PENDING DEVELOPER APPROVAL`)

#### A. Pemisahan Tegas Konsep Collision, Kompresi, & Overlap
Agar tidak terjadi pelemahan diam-diam terhadap kebutuhan collision yang telah disetujui developer maupun klaim matematis yang mustahil dipenuhi, lima konsep berikut dipisahkan secara eksplisit:

| Konsep | Definisi Eksak | Layer & Status |
| :--- | :--- | :--- |
| **1. Hard Non-Overlap** | Invarian matematis `dist(A, B) >= r_A + r_B` untuk **setiap** pasangan monster pada **setiap** tick tanpa pengecualian. *(Terbukti secara geometris **mustahil** pada Wave 99 `3.700` monster serentak dengan `r = 0.35 WU` di ruang `1.008 WU²` — lihat bukti §7.4.D.)* | Domain Simulasi (`WU`) |
| **2. Soft Separation** | Dorongan posisi deterministik proporsional terhadap kedalaman penetrasi `(r_A + r_B - dist)` per tick `10 Hz` (dengan clamp perpindahan per tick agar tidak meledak/berosilasi), memisahkan pasangan tumpang-tindih secara penuh dalam 1–beberapa tick pada kepadatan normal. | Domain Simulasi (`WU`) |
| **3. Bounded Compression** | Mode tekanan kerumunan terkendali yang aktif **hanya** saat total luas lingkaran monster di suatu area lokal melebihi kapasitas ruang geometris (mis. sabuk spawn `115.5 WU²` atau tumpukan Wave 99 di Wall): monster tetap saling mendorong keluar dan tersebar, tetapi penetrasi parsial diizinkan secara terkendali agar tidak terjadi deadlock, NaN, atau ledakan CPU `O(M²)`. | Domain Simulasi (`WU`) — `PENDING DEVELOPER APPROVAL` |
| **4. Visual Overlap** | Tumpang-tindih piksel kotak gambar sprite isometrik Camera B (`32×32`/`48×48`/`64×64` px) akibat proyeksi kedalaman; tetap dapat terjadi walau kaki `WU` tidak bertumpuk — ditangani via Y-sort & LOD di MV6/M5 tanpa mengubah posisi simulasi. | Presentasi (`pixels`, MV6 / Phase 9C) |
| **5. Navigation Obstacle Avoidance** | Perutean jalur memutari rintangan peta statis/dinamis menuju target player atau garis Wall. | Navigasi (`NavigationMap2D` / `NavigationService`, MV2) |

---

#### B. Audit Matematis Cakupan Tetangga Spasial (`3×3` vs `5×5` vs Radius-Dependent vs Broad-Phase Alternatif)

Misalkan grid seragam memiliki ukuran sel `C > 0` WU dan dua lingkaran `A, B` memiliki radius `r_A, r_B` dengan indeks sel `i_A = floor(x_A / C)`, `i_B = floor(x_B / C)`. Keduanya tumpang-tindih jika `dist(A, B) < r_A + r_B`, yang mensyaratkan `|x_A - x_B| < r_A + r_B` dan `|y_A - y_B| < r_A + r_B`.

Ketika `A` berada tepat di tepi kanan sel `k - 1` (`x_A = k·C - ε`) dan `B` berada pada jarak `< r_A + r_B` ke kanan (`x_B = k·C + (r_A + r_B) - 2ε`), **selisih indeks sel maksimum** yang masih dapat bertabrakan adalah:
```text
max_cell_delta(r_A, r_B, C) = ceil((r_A + r_B) / C)
```
Syarat perlu dan cukup agar pencarian **`3×3` (`|Δi| ≤ 1`)** mendeteksi **100%** pasangan bertabrakan adalah **`C >= r_A + r_B`** untuk seluruh pasangan (dengan margin epsilon floating-point: **`C > r_A + r_B`**).

**Verifikasi Eksak untuk Proposal Sebelumnya (`C = 1.0 WU`; Basic `0.35`, Elite `0.45`, Boss `0.65 WU`)**:

| Pasangan `(A, B)` | Jumlah Radius `R = r_A + r_B` | `ceil(R / 1.0)` (`max |Δi|`) | Dapat Berjarak 2 Sel (`|Δi| = 2`)? | Apakah `3×3` pada `C = 1.0 WU` Cukup Secara Matematis? |
| :--- | :---: | :---: | :---: | :--- |
| **Basic + Basic** | `0.35 + 0.35 = 0.70 WU` | `1` | Tidak | **YA** (`100%` terdeteksi) |
| **Basic + Elite** | `0.35 + 0.45 = 0.80 WU` | `1` | Tidak | **YA** (`100%` terdeteksi) |
| **Elite + Elite** | `0.45 + 0.45 = 0.90 WU` | `1` | Tidak | **YA** (`100%` terdeteksi) |
| **Boss + Basic** | `0.65 + 0.35 = 1.00 WU` | `1` *(tumpang-tindih ketat `d < 1.00`)* | Tidak untuk `d < 1.00` | **BATAS EKSAT (`0` margin epsilon float!)** — rentan celah pembulatan |
| **Boss + Elite** | `0.65 + 0.45 = 1.10 WU` | **`2`** | **YA!** Contoh penyangkal: Boss `x = 0.99` (sel `0`), Elite `x = 2.05` (sel `2`) → `d = 1.06 < 1.10` (**OVERLAP!**) | **TIDAK — GAGAL MENDETEKSI PADA `3×3`!** |
| **Boss + Boss** | `0.65 + 0.65 = 1.30 WU` | **`2`** | **YA!** Contoh penyangkal: Boss A `x = 0.95` (sel `0`), Boss B `x = 2.10` (sel `2`) → `d = 1.15 < 1.30` (**OVERLAP!**) | **TIDAK — GAGAL MENDETEKSI PADA `3×3`!** |

**Kesimpulan Audit Broad-Phase**: Pencarian **`3×3` pada `C = 1.0 WU` TIDAK CUKUP secara matematis** untuk kombinasi `Boss + Elite` (`1.10 WU`) dan `Boss + Boss` (`1.30 WU`), serta tidak memiliki margin keamanan float untuk `Boss + Basic` (`1.00 WU`).

**Perbandingan Alternatif Broad-Phase yang Secara Matematis Lengkap (`100%` Deteksi Pasangan)**:

| Pendekatan Broad-Phase | Kelengkapan Deteksi (Matematis) | Jumlah Sel Diperiksa / Entitas | Kelebihan | Kekurangan / Trade-Off |
| :--- | :---: | :---: | :--- | :--- |
| **1. `3×3` pada `C = 1.0 WU`** *(Proposal Lama)* | **TIDAK LENGKAP** (gagal Boss+Elite & Boss+Boss) | `9` sel | Paling sedikit probe sel | **DITOLAK** jika `r_Boss + r_Elite > 1.0 WU` |
| **2. `5×5` seragam pada `C = 1.0 WU`** | **100% LENGKAP** (hingga `R ≤ 2.0 WU`) | `25` sel (`2,78×` lebih banyak) | Sangat sederhana; 1 grid bersama navigasi | Memaksa seluruh `3.600` Basic Goblin memindai `25` sel walau hanya butuh `9` sel (`2,78×` overhead sia-sia) |
| **3. Radius-Dependent / Asymmetric Search pada `C = 1.0 WU`** *(Regular `3×3` + Large/Boss `5×5`)* | **100% LENGKAP** bila setiap entitas memakai `s_i = ceil((r_i + r_max_active) / C)`, ATAU pass regular `3×3` (utk `r ≤ 0.45`) + pass terpisah `5×5` khusus Boss (jumlah Boss `≤ 1`!) | `9` sel untuk `3.700` reguler; `25` sel hanya untuk `1` Boss (`+16` probe total!) | Mempertahankan grid `1.0 WU` bersama navigasi, **100% matematis lengkap**, hampir nol overhead tambahan! | Membutuhkan 2 aturan probe (reguler vs entitas beradius besar `r > 0.50 WU`) |
| **4. Grid Collision Terpisah `C_col = 1.5 WU` (`24 × 19 = 456` sel) + `3×3`** | **100% LENGKAP** (`1.50 > 1.30 WU`, margin `+0.20 WU`) | `9` sel seragam untuk semua kelas | 1 loop `3×3` seragam untuk semua entitas tanpa cabang Boss khusus | Sel `2,25×` lebih luas (`2,25 WU²`) sehingga rata-rata jumlah monster per sel `2,25×` lebih padat pada Wave 99 |
| **5. Multi-Cell AABB Hash** *(insert tiap entitas ke semua sel `1..4` yang disentuh AABB-nya)* | **100% LENGKAP** | `1..4` sel yang ditempati entitas | Mendukung variasi radius ekstrem tanpa memperbesar `C` | Butuh deduplikasi pasangan & linked-list `4×M` (`~14.800` node di Wave 99), lebih kompleks |
| **6. 1D Sweep-and-Prune (Sorted X-Axis)** | **100% LENGKAP** | Bervariasi (tergantung overlap sumbu X) | Sangat cepat jika entitas tersebar merata di sumbu X | Degradasi menuju `O(M²)` saat ratusan Goblin berjejer vertikal di kolom yang sama atau di garis Wall |

*(Catatan tambahan: apabila radius kandidat diperkecil menjadi mis. Basic `0.22`, Elite `0.30`, Boss `0.45 WU` [lihat bukti luas §7.4.D], maka `Boss + Boss = 0.90 WU < 1.00 WU`, sehingga bahkan `3×3` seragam pada `C = 1.0 WU` menjadi `100%` lengkap dengan margin `+0.10 WU`!)*

---

#### C. Audit Pemilihan Tetangga `K_MAX = 8` — Apakah Menjamin Nearest-Neighbor Selection?

**JAWABAN TEGAS: TIDAK.**
Menghentikan traversal linked-list spatial hash setelah `K_MAX = 8` entri **TIDAK menjamin pemilihan 8 tetangga terdekat**, dan **TIDAK menjamin deteksi tabrakan fisik**:
- Linked-list spatial hash menyimpan entitas berdasarkan urutan penyisipan (*LIFO prepend*: indeks entitas terbesar berada di kepala list), **bukan** berdasarkan jarak Euclidean.
- *Contoh penyangkal nyata*: Misalkan sel `(10, 10)` berisi `40` Goblin. Goblin `#0` di `(10.50, 10.50)` tumpang-tindih langsung dengan Goblin `#1` di `(10.51, 10.50)` (`dist = 0.01 WU`). Namun karena `#39..#32` berada di kepala linked-list pada posisi `(10.95, 10.95)` (`dist = 0.64 WU`), traversal `First-K = 8` memeriksa `#39..#32` lalu **BERHENTI tanpa pernah mendeteksi Goblin `#1` yang duduk tepat di atas Goblin `#0`**!

Oleh karena itu, **`First-K` linked-list HANYA merupakan aproksimasi dorongan kerumunan, BUKAN deteksi collision fisik yang terjamin**. Berikut perbandingan 5 strategi pemilihan kandidat:

| Strategi Seleksi Kandidat | Menjamin Deteksi Penuh? | Menjamin Nearest-K? | Kompleksitas pada Sel Padat (`C_cell` entitas) | Catatan Jujur |
| :--- | :---: | :---: | :---: | :--- |
| **1. First-K Deterministic Candidates** *(stop setelah `K` node linked-list)* | **TIDAK** *(aproksimasi saja)* | **TIDAK** | `O(M × K)` *(selalu cepat)* | Dapat melewatkan monster yang berada `0.01 WU` di atas entitas bila sel padat; **dilarang** disebut collision fisik terjamin. |
| **2. Bounded Nearest-K Selection** *(scan tetangga, simpan `K` pasangan tumpang-tindih terdekat di buffer tetap)* | **YA** *(terhadap semua pasangan dalam radius scan; memilih `K` terdalam)* | **YA** | `O(M × C_cell)` *(memburuk bila `C_cell = 500` → `250.000` cek di 1 sel!)* | Akurat untuk kepadatan sedang, tetapi tetap rentan spike CPU jika satu sel menampung ratusan monster tanpa pembatas sel. |
| **3. Distance-Sorted Local Candidates** *(kumpulkan semua kandidat lalu sort)* | **YA** | **YA** | `O(M × C_cell log C_cell)` + buffer sementara | Paling presisi, namun terlalu mahal di GDScript untuk `3.700` monster pada Celeron/Android. |
| **4. Two-Tier Cell-Based Hybrid (Exact Local + Extreme-Density Bounded Compression)** *(Direkomendasikan)* | **YA pada kepadatan normal/sedang (`cell_count ≤ CAP_EXACT`, mis. `≤ 16`/sel)**; **Aproksimasi terkendali (`Bounded Compression`) pada sel ekstrem (`> CAP_EXACT`)** | Exact semua pasangan saat `≤ CAP_EXACT`; gradien densitas + strided nearest-K saat `> CAP_EXACT` | **`O(M × CAP_EXACT)`** saat normal; **`O(M)`** (gradien kepadatan sel `0.5/1.0 WU` + bounded stride) saat ekstrem | Menggabungkan deteksi fisik **100% eksak** pada kepadatan wajar dengan proteksi anti-lag `O(M)` pada Wave 99, sambil jujur membedakan kedua rezim! |
| **5. Pure Continuum Density-Gradient Field** *(hitung densitas sel `O(M)`, dorong menjauhi gradien)* | **TIDAK** *(aproksimasi makro saja)* | **TIDAK** | `O(M)` sangat cepat | Sangat baik untuk kerumunan 3.700, tetapi tidak memberikan pemisahan 1-lawan-1 yang tajam saat 2 monster berpapasan di ruang terbuka. |

---

#### D. Analisis Kerumunan Padat (`100 / 500 / 1.000 / 2.467 / 3.700`) — Bukti Geometri Wave 99

**Bukti Geometris Kapasitas Packing (`A = N · 2√3 · r²`, dengan `2√3 ≈ 3.464102`, kepadatan teoritis maksimum `η_hex = π / (2√3) ≈ 90,69%`)**:
- Luas seluruh medan tempur (`36 × 28 WU`): **`1.008,00 WU²`**.
- Luas sabuk spawn yang disetujui (`y ∈ [0.5, 4.0]`, 3 kolom × `11,0 WU` efektif): **`115,50 WU²`** (`126,00 WU²` penuh termasuk margin tepi kolom).
- **Pemisahan Tegas Luas Hex-Packing Teoritis vs Okupansi Gameplay Aktual**:
  - Rumus `A = N · 2√3 · r²` merupakan **batas bawah geometris absolut** (*ideal static honeycomb lattice* tanpa ruang gerak).
  - Pada gameplay dinamis nyata (kerumunan bergerak dengan jarak tidak seragam, koridor navigasi, dan efek tepi Wall/kolom), okupansi fisik aktual diperkirakan melampaui batas bawah hex-packing statis; **faktor pengali okupansi aktual belum memiliki bukti empiris** dan berstatus **estimasi kualitatif tak terverifikasi** sampai diukur nyata pada MV2/M5.
- **Perhitungan Eksak Seragam `N = 3.700` (`A = 3.700 · 2√3 · r²`) vs Komposisi Campuran Wave 99 (`3.600` Basic + `100` Elite Warlord)**:
  - **Seragam `N = 3.700`, `r = 0.22 WU`** (`A_1 = 0,167663 WU²`): luas minimum teoritis = **`620,35 WU²`** → **`5,37×` (`537,1%`)** dari sabuk spawn `115,5 WU²`, dan **`61,5%` (`0,62×`)** dari medan `1.008 WU²`.
  - **Seragam `N = 3.700`, `r = 0.35 WU`** (`A_1 = 0,424352 WU²`): luas minimum teoritis = **`1.570,10 WU²`** → **`13,59×` (`1.359,4%`)** dari sabuk spawn `115,5 WU²`, dan **`155,8%` (`1,56×`)** dari medan `1.008 WU²`.
  - **Campuran Wave 99 (`3.600` Basic + `100` Elite)**:
    - Kandidat ramping (`0.22 / 0.30 WU`, `A_Elite = 0,311769 WU²`): **`634,76 WU²`** → **`5,50×` (`549,6%`)** sabuk spawn, **`63,0%`** medan `1.008 WU²`.
    - Alternatif lama (`0.35 / 0.45 WU`, `A_Elite = 0,701481 WU²`): **`1.597,82 WU²`** → **`13,83×` (`1.383,4%`)** sabuk spawn, **`158,5%`** medan `1.008 WU²`.

| Populasi Uji | Luas Min Teoritis Hex-Packing (`r = 0.35 / 0.45 / 0.65`) | Luas Min Teoritis Hex-Packing (`r = 0.22 / 0.30 / 0.45`) | Kelengkapan Collision & Rezim | Kompleksitas CPU & Memori *(Estimasi Teoritis)* | Stabilitas `10 Hz`, `1x/2x/4x`, Wall & Deadlock |
| :--- | :---: | :---: | :--- | :--- | :--- |
| **`100` monster** *(Basic)* | `42,44 WU²` (`4,2%` medan; `36,7%` spawn) | `16,77 WU²` (`1,7%` medan; `14,5%` spawn) | **100% Exact Swept CCD** di spawn & seluruh medan | Sangat ringan (`O(M)` kecil; `< 10 KB` buffer) | Stabil penuh di `10 Hz` & `1x/2x/4x`; nol deadlock di Wall. |
| **`500` monster** *(Basic)* | `212,18 WU²` (`21,0%` medan; **`183,7%` spawn!**) | `83,83 WU²` (`8,3%` medan; `72,6%` spawn) | Pada `r = 0.22`: muat di spawn teoritis (okupansi dinamis aktual mendekati jenuh); exact di medan. Pada `r = 0.35`: kompresi sesaat di spawn. | Ringan (`< 20 KB` buffer reusable) | Stabil penuh di `10 Hz`; tersebar rapi di garis Wall `36 WU`. |
| **`1.000` monster** *(Basic)* | `424,35 WU²` (`42,1%` medan; **`367,4%` spawn!**) | `167,66 WU²` (`16,6%` medan; **`145,2%` spawn!**) | Kompresi awal di sabuk spawn (jika serentak tick 0), kembali exact saat menyebar ke `OUTER_FIELD` & zona taktis. | Sedang (`< 30 KB` buffer reusable) | Memerlukan clamp dorongan `<= MAX_PUSH_WU` agar tidak bergetar di `10 Hz` saat keluar sabuk spawn. |
| **`2.467` monster** *(Wave 100: `2.400` Basic + `66` Elite + `1` Boss)* | **`1.066,21 WU²` (`105,8%` SELURUH MEDAN!)** | `423,67 WU²` (`42,0%` medan; `366,8%` spawn) | **Pada `r = 0.35`: hard non-overlap MUSTAHIL secara geometris di seluruh medan!** Pada `r = 0.22`: muat di medan setelah menyebar, tetapi terkompresi di sabuk spawn & di dekat Wall. | Berat bila tanpa cell cap; terkendali `O(M)` dengan Two-Tier Hybrid (`~60 KB` buffer) | `4x` speed dibatasi oleh `MAX_STEPS_PER_FRAME = 4` & CPU nyata; interaksi Wall wajib mencegah barisan belakang mendorong barisan depan keluar batas `y = 28.0`. |
| **`3.700` monster** *(Wave 99: seragam `3.700` Basic / campuran `3.600` Basic + `100` Elite)* | Seragam: **`1.570,10 WU²`** (`155,8%` medan; `13,59×` spawn)<br>Campuran: **`1.597,82 WU²`** (`158,5%` medan; `13,83×` spawn) | Seragam: **`620,35 WU²`** (`61,5%` medan; `5,37×` spawn)<br>Campuran: **`634,76 WU²`** (`63,0%` medan; `5,50×` spawn) | **Pada `r = 0.35`: hard non-overlap MUSTAHIL secara geometris di seluruh medan!** Bahkan pada `r = 0.22`, serentak di tick 0 melebihi luas sabuk spawn **`5,37×–5,50×`** (dan okupansi dinamis aktual di medan mendekati kapasitas penuh) → **Bounded Compression WAJIB didefinisikan secara eksplisit!** | Kritis di 4 GB Celeron & Android: wajib zero per-tick heap allocation (`~82–100 KB` flat arrays) + Two-Tier Hybrid (`O(M)`). | Tanpa bounded compression & clamp dorongan: risiko deadlock/starvation di Wall atau osilasi `10 Hz`. Dengan Two-Tier Hybrid + clamp + same-runtime solver: deterministik berulang, zero NaN, `wall_pos` ter-clamp aman, dan `1x/2x/4x` memakai urutan step `0.1 s` identik. |

> [!IMPORTANT]
> **Implikasi Penting Bukti Geometri Wave 99**:
> 1. Pada radius alternatif lama `r = 0.35 WU`, luas minimum teoritis saja (`1.570,10 WU²` seragam / `1.597,82 WU²` campuran) sudah melampaui seluruh luas medan `1.008,00 WU²` (`155,8%–158,5%`), sehingga hard non-overlap **mustahil secara geometris**.
> 2. Pada radius ramping `r = 0.22 WU`, luas minimum teoritis (`620,35 WU²` seragam / `634,76 WU²` campuran) muat di medan (`61,5%–63,0%`), tetapi tetap melampaui sabuk spawn `115,50 WU²` sebesar **`5,37×–5,50×`**, sementara okupansi dinamis aktual (di luar lattice heksagonal ideal) membutuhkan ruang lebih besar lagi. Oleh karena itu developer perlu meninjau **kalibrasi radius (`C2`)** dan **kebijakan kompresi ekstrem (`C3`)** secara eksplisit (§17.1.A).

---

#### E. Audit Domain Collision (`GROUND` vs `AIR`) — Pemisahan Status Eksplisit

- **Developer-Approved Requirement (`APPROVED`)**: Physical monster-to-monster collision wajib aktif (§2.9).
- **Proposed Technical Behavior (`PROPOSED — NOT YET APPROVED`)**: `MOVEMENT_GROUND` hanya ber-collision dengan `MOVEMENT_GROUND` dan `MOVEMENT_AIR` (`Bat`, `Bloodwing Bat`) hanya ber-collision dengan `MOVEMENT_AIR` (monster terbang tidak terhalang fisik oleh monster darat, selaras dengan elevasi visual udara dan metadata `MOVEMENT_AIR` Phase 8B).
- **Pending Gameplay Decision (`PENDING DEVELOPER APPROVAL` — §17.1.A #4)**: Karena aturan Phase 8 yang ada belum secara eksplisit mengunci apakah monster udara boleh menembus footprint monster darat secara fisik, perilaku pemisahan domain ini **dipertahankan sebagai usulan** hingga disetujui developer (alternatifnya: semua monster ber-collision satu sama lain tanpa membedakan `GROUND`/`AIR`).

---

#### F. Perbandingan Algoritma Praktis untuk GDScript (`3.700` Monster, Laptop 4 GB Celeron/Pentium, Android)

*(Seluruh angka kompleksitas dan memori di bawah adalah **estimasi teoritis/arsitektural — BUKAN hasil benchmark terukur**. Pengukuran nyata dilakukan pada tahap benchmark MV2/M5.)*

| Kriteria | 1. Uniform Spatial Hash + First-K Jacobi Separation *(Aproksimasi)* | 2. Spatial Hash + Bounded Nearest-Neighbor Resolution | 3. **Two-Tier Hybrid Deterministic Spatial Hash (Exact Local + Zero-Alloc Density-Gradient Compression)** *(Direkomendasikan)* | 4. RVO / ORCA *(Benchmark / Referensi Saja)* |
| :--- | :--- | :--- | :--- | :--- |
| **Kelengkapan Broad-Phase** | Tidak lengkap pada `3×3 @ 1.0 WU` jika `r_A + r_B > 1.0`; lengkap jika `C_col ≥ 2·r_max` atau pass Boss `5×5`. | **100% lengkap** dengan broad-phase yang memenuhi `ceil((r_A+r_B)/C)` (mis. `r ≤ 0.45` @ `1.0 WU` atau asymmetric Boss `5×5`). | **100% lengkap** pada broad-phase (`3×3` @ `1.0 WU` untuk `r_max ≤ 0.45 WU` atau asymmetric Boss `5×5` untuk `r_Boss = 0.65 WU`). | Bergantung broad-phase yang sama; tidak menggantikan spatial grid. |
| **Worst-Case Candidate Count** | Terbatas keras `K` (`8`) per monster — **tapi bisa melewatkan tabrakan terdekat**. | `O(C_cell)` scan penuh per monster; pada `C_cell = 500` bisa mencapai `250.000` evaluasi jarak dalam 1 sel! | Terbatas ketat: **exact semua pasangan** saat `cell_count ≤ CAP_EXACT` (`16`); saat `> CAP_EXACT`, beralih ke **gradien densitas sel `O(1)` + bounded strided sample (`K = 8`)** sehingga worst-case tetap **`O(M)`**! | `O(M × k × iter)` dengan `k = 10–30` + solver linear programming per agen. |
| **Biaya Resolusi Collision *(Teoritis)*** | Rendah (`O(M × K)`), tetapi kualitas pemisahan buruk di sel padat. | Sedang pada `≤ 500` monster; **berisiko spike berat** di sel padat Wave 99 (`3.700`). | **Stabil & prediktif**: rendah pada `100–500` (exact) dan tetap terikat `O(M)` pada `2.467–3.700` (bounded compression) tanpa spike kuadratik. | Sangat tinggi di GDScript 4 untuk `3.700` agen pada Celeron/Android. |
| **Kebutuhan Memori *(Teoritis)*** | `~64 KB` reusable flat `PackedInt32Array`/`PackedFloat32Array` (`0` alloc/tick). | `~64 KB` + buffer top-K statis `~16 KB` (`0` alloc/tick). | **`~72 KB` total** (`cell_head[1008]`, `cell_count[1008]`, `entity_next[M]`, `disp_x[M]`, `disp_y[M]`, reusable; **target `0` per-tick heap allocation**). | Ratusan KB–beberapa MB buffer ORCA lines & velocity states; tekanan GC tinggi di GDScript. |
| **Determinisme** | Same-runtime deterministik (Jacobi double-buffer), tetapi sensitif terhadap urutan linked-list saat terpotong `K`. | Same-runtime deterministik penuh (canonical tie-break `entity_id` bila jarak sama). | **Same-runtime deterministik penuh**: exact Jacobi saat `≤ CAP_EXACT`, dan gradien kepadatan sel + deterministik stride saat `> CAP_EXACT`. | Sensitif terhadap urutan half-plane & toleransi LP; sulit distabilkan di GDScript. |
| **Keterbatasan pada Kerumunan Ekstrem (`3.700`)** | Monster bisa saling menembus total (`0.01 WU`) karena First-K melewatkan tetangga terdekat. | Lonjakan CPU `O(C_cell²)` jika ratusan Goblin terkumpul dalam 1 sel. | Pada sel ekstrem (`> 16` monster/sel, mis. sabuk spawn Wave 99), beralih transparan ke **Bounded Compression** (overlap parsial terkendali hingga kerumunan menyebar ke area lebih luas). | Solver LP sering *infeasible* di kerumunan ekstrem + terlalu berat di CPU low-end. |

---

#### G. Kriteria Penerimaan Collision yang Jujur & Terukur (`PENDING DEVELOPER APPROVAL`)

Tanpa melemahkan kebutuhan **Physical Collision Enabled (`APPROVED`)**, kriteria penerimaan dibedakan jujur antara **Rezim Kepadatan Normal** (di mana ruang geometris mencukupi) dan **Rezim Kepadatan Ekstrem** (di mana prinsip sarang merpati membuat *hard non-overlap* mustahil):

1. **Non-Pass-Through (Rezim Normal)**: Dua monster yang bergerak saling berpapasan atau menuju tujuan sama pada kepadatan normal (`cell_count ≤ CAP_EXACT`) **tidak** saling menembus ke koordinat identik; deteksi 100% lengkap (termasuk pasangan Boss + Elite / Boss + Boss).
2. **Minimum Separation Distance**:
   - *Rezim Normal (`≤ 500` monster tersebar / `cell_count ≤ CAP_EXACT`)*: setelah stabilisasi (≤ 5 fixed ticks), jarak antar pusat pasangan `>= 0.90 × (r_A + r_B)` (*soft separation* yang cepat konvergen menuju non-overlap penuh).
   - *Rezim Kompresi Ekstrem (`1.000–3.700` di sabuk spawn/choke)*: `Bounded Compression` aktif — pusat monster tetap menerima dorongan menyebar ke luar dan tidak runtuh menjadi 1 titik tunggal (`dist > 0.0` dengan penyebaran kerumunan terukur seiring meluasnya area), tanpa mengklaim *hard non-overlap* yang mustahil secara geometris.
3. **Zero `NaN` / `INF` & Zero Bounds Violation**: `100%` entitas tetap memiliki koordinat finite di dalam `[0.0, 36.0] × [0.0, 28.0]` pada seluruh skenario `100..3.700`.
4. **Wall Contact Behavior & Zero Deadlock**: Dorongan collision **tidak** boleh melempar monster menembus `y > 28.0` maupun membuat barisan depan terpental keluar-masuk `attack_range_wu` Wall setiap tick; monster di dekat Wall tetap dapat menyerang Wall secara stabil dengan 1 otoritas HP (`FortressModel.take_wall_damage()`).
5. **Same-Runtime Repeatable Determinism**: Dua run berulang dengan seed & input sama pada runtime yang sama menghasilkan posisi akhir collision yang identik (termasuk lintas kecepatan `1x / 2x / 4x` untuk jumlah fixed step sama).
6. **Performance & Zero-Alloc Target (`3.700` Monster)**: Zero per-tick heap allocation untuk buffer grid/displacement; biaya CPU & memori diukur eksplisit pada `100 / 500 / 1.000 / 2.467 / 3.700` di Desktop Headless (MV2) dan diverifikasi nyata pada **Laptop 4 GB Celeron/Pentium & Android** (M5).

---

#### H. Perbandingan Tahap Implementasi Collision: MV1 vs MV2 (`PENDING DEVELOPER APPROVAL — NOT LOCKED`)

| Kriteria Perbandingan | Option A — Implementasi Collision di **MV1** *(bersama continuous movement)* | Option B — Implementasi Collision di **MV2** *(bersama spatial grid & navigation)* — **Rekomendasi Teknis** |
| :--- | :--- | :--- |
| **Ketergantungan Spatial Hash** | Memaksa MV1 membangun flat uniform spatial hash grid sendiri sebelum `NavigationMap2D` / grid navigasi ada. | Berbagi infrastruktur grid `36 × 28` dan harness benchmark `100..3.700` yang memang menjadi deliverable utama MV2. |
| **Cakupan & Kompleksitas MV1** | Meningkatkan kompleksitas MV1 dari **`6/10` → `8–9/10`**; mencampur risiko regresi fixed timestep `10 Hz` + cadence combat `10:1` dengan risiko crowd-compression & collision tuning. | Menjaga MV1 tetap terfokus (**`6/10`**): fokus penuh pada koordinat WU, `36 × 28`, spawn `0.5–4.0 WU`, fixed timestep `10 Hz` dual-clock, dan paritas 44 suite existing. |
| **Kompatibilitas M1–M4A** | Memperbesar permukaan diff MV1 sehingga isolasi penyebab bila ada test M3/Phase 6–8 gagal menjadi lebih sulit. | Isolasi sangat bersih: 1 commit atomik MV1 memverifikasi 100% paritas M1–M4A & Phase 1–8 sebelum interaksi fisik antar-entitas masuk di MV2. |
| **Kemampuan Uji Independen** | Dapat diuji di unit test MV1, tetapi belum memiliki obstacle peta atau whole-Wall multi-cell goal untuk menguji interaksi Wall/obstacle. | Dapat diuji secara unit-test independen **dan** langsung diuji terintegrasi terhadap whole-Wall multi-cell goal, obstacle peta, serta benchmark `100..3.700` di MV2! |
| **Risiko Implementasi Ganda (*Double Work*)** | **Tinggi**: pada MV1 monster masih bergerak di rel lane lama (belum ada obstacle atau whole-Wall goal); clamping collision terhadap obstacle & garis Wall berisiko harus ditulis ulang saat MV2 masuk. | **Minimal**: collision langsung dirancang sekali menyatu dengan `NavigationMap2D`, whole-Wall clamping, dan domain Ground/Air di MV2. |

- **Rekomendasi Teknis (`PENDING DEVELOPER APPROVAL — NOT LOCKED`)**: **Option B — Implementasikan Physical Monster Collision pada MV2** (sehingga MV1 tetap ramping, berisiko rendah, dan tidak memicu kerja ulang saat navigasi & obstacle masuk). Developer tetap bebas memilih Option A apabila ingin pemisahan fisik dasar langsung aktif pada MV1. *(Lihat re-evaluasi ketergantungan Swept CCD pada §7.5.G.)*

---

### 7.5 Continuous Collision Detection (CCD) & Anti-Tunneling Architecture Audit (`PENDING DEVELOPER APPROVAL`)

#### A. Analisis Matematis Masalah Anti-Tunneling pada `10 Hz` (`SIM_DT = 0.1 s`, `v_max = 3.6 WU/s`)

Pada baseline yang telah disetujui (`SIM_DT = 0.1 s`, `v_max = 3.6 WU/s`):
- Perpindahan maksimum 1 monster per tick: **`s_max = 3.6 × 0.1 = 0.36 WU/tick`** *(Goblin `3.0 WU/s` = `0.30 WU/tick`; Dullahan `2.2 WU/s` = `0.22 WU/tick`)*.
- Perpindahan relatif maksimum 2 monster yang bergerak saling berhadapan: **`S_rel,max = 0.36 + 0.36 = 0.72 WU/tick`** *(Goblin vs Goblin = `0.60 WU/tick`)*.

**Pemisahan Endpoint Overlap Detection vs Continuous Collision Detection (CCD)**:
- **Endpoint Overlap Detection (Diskret)**: hanya mengecek `dist(p_A1, p_B1) < R` pada posisi akhir tick (`t = 1`). Metode ini mengalami **TIGA mode kegagalan tunneling**:
  1. **Swap-Inversion Pass-Through (`S_rel > R`, walau `S_rel < 2R`)**: dua monster yang bergerak berhadapan saling melewati pusat satu sama lain sebelum akhir tick (`x_B1 - x_A1 < 0`). Walau posisi akhir masih tumpang-tindih (`|d_1| < R`), vektor pemisahan diskret dari `p_A1 - p_B1` **berbalik arah** sehingga mendorong keduanya **menembus tuntas ke sisi berlawanan**!
  2. **Complete Glancing / Chord Pass-Through (`DETECTED = FALSE`)**: pada lintasan meleset lateral dengan offset `0 < h < R`, panjang tali busur kontak hanyalah `L(h) = 2·sqrt(R² - h²)`. Kapan pun `S_rel > L(h)`, kedua monster tidak tumpang-tindih di `t = 0` maupun di `t = 1` padahal berpenetrasi dalam di tengah tick — **100% terlewat oleh deteksi diskret**!
  3. **Complete Head-On Miss (`S_rel > 2R`)**: kedua monster melompati seluruh diameter gabungan `2R` dalam satu tick (terjadi jika radius `< 0.18 WU` atau jika di masa depan ada buff kecepatan membuat `S_rel > 0.88 WU`).
- **Continuous Collision Detection (CCD / Relative-Motion Segment / TOI)**: menguji segmen gerak relatif `p_rel(t) = (p_B0 - p_A0) + t · (dp_B - dp_A)` untuk `t ∈ [0, 1]` terhadap lingkaran beradius `R = r_A + r_B`, menemukan waktu kontak eksak `t_impact ∈ [0, 1]` dan normal kontak pra-inversi.

**Audit Lengkap 6 Pasangan untuk Kandidat Radius (`Basic = 0.22`, `Elite = 0.30`, `Boss = 0.45 WU`)**:

| Pasangan `(A, B)` | `R = r_A + r_B` | Ambang Swap-Inversion (`S_rel > R`) | Ambang Head-On Miss (`S_rel > 2R`) | Uji Worst-Case `S_rel = 0.72 WU` (`3.6+3.6`) | Verdict Deteksi Diskret (Tanpa CCD) |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **Basic + Basic** | **`0.44 WU`** | `> 0.44 WU` | `> 0.88 WU` | `0.72 > 0.44` (**SWAP!**) | **GAGAL**: Head-on swap-inversion (`0.72` & `0.60 > 0.44`) + glancing 2D **terlewat total** (`h = 0.30` → `L = 0.643 < 0.72`). |
| **Basic + Elite** | **`0.52 WU`** | `> 0.52 WU` | `> 1.04 WU` | `0.72 > 0.52` (**SWAP!**) | **GAGAL**: Head-on swap-inversion (`0.72` & `0.60 > 0.52`) + glancing 2D **terlewat total** (`h = 0.40` → `L = 0.665 < 0.72`). |
| **Elite + Elite** | **`0.60 WU`** | `> 0.60 WU` | `> 1.20 WU` | `0.72 > 0.60` (**SWAP!**) | **GAGAL**: Head-on swap-inversion (`0.72 > 0.60`) + glancing 2D **terlewat total** (`h = 0.50` → `L = 0.663 < 0.72`). |
| **Basic + Boss** | **`0.67 WU`** | `> 0.67 WU` | `> 1.34 WU` | `0.72 > 0.67` (**SWAP!**) | **GAGAL** di `0.72 WU` (swap-inversion) & **glancing 2D terlewat total** bahkan di `0.58 WU` (`h = 0.63` → `L = 0.456 < 0.58`). |
| **Elite + Boss** | **`0.75 WU`** | `> 0.75 WU` | `> 1.50 WU` | `0.72 < 0.75` (head-on OK) | **GAGAL pada glancing 2D**: `h = 0.68` → `L = 0.632 < 0.72` (**terlewat total**). |
| **Boss + Boss** | **`0.90 WU`** | `> 0.90 WU` | `> 1.80 WU` | `0.72 < 0.90` (head-on OK) | **GAGAL pada glancing 2D**: `h = 0.85` → `L = 0.592 < 0.72` (**terlewat total**). |

**Skenario Numerik Konkret (Pembuktian Eksak)**:

1. **Skenario 1 — Head-On Swap-Inversion (`Basic vs Basic`, `R = 0.44 WU`, `3.6 WU/s`)**:
   - Posisi awal: `A0 = (10.00, 10.00)`, `B0 = (10.45, 10.00)` → jarak awal `d0 = 0.45 WU > 0.44 WU` (valid, tidak overlap).
   - Arah & gerak: `A` ke Timur `(+0.36, 0.00)`, `B` ke Barat `(-0.36, 0.00)` → perpindahan relatif `dp_rel = (-0.72, 0.00)` (`S_rel = 0.72 WU`).
   - Posisi akhir: `A1 = (10.36, 10.00)`, `B1 = (10.09, 10.00)` → jarak bertanda `x_B1 - x_A1 = -0.27 WU` (`|d1| = 0.27 < 0.44`).
   - **Hasil Diskret**: mendeteksi `0.27 < 0.44`, tetapi normal akhir menunjuk `A` makin ke Timur & `B` makin ke Barat → **mendorong keduanya menembus tuntas (TUNNELING PASS-THROUGH!)**.
   - **Hasil CCD/TOI**: kontak terdeteksi eksak pada `t_impact = (0.45 - 0.44) / 0.72 ≈ 0.0139` di `x_A ≈ 10.005, x_B ≈ 10.445` → **dicegah 100%**.
2. **Skenario 2 — Complete Glancing Miss (`Basic vs Basic`, `R = 0.44 WU`, `3.6 WU/s`, offset `h = 0.30 WU`)**:
   - Posisi awal: `A0 = (10.00, 10.00)`, `B0 = (10.35, 10.30)` → jarak awal `d0 = sqrt(0.35² + 0.30²) = 0.461 WU > 0.44 WU`.
   - Arah & gerak: `A` ke Timur `(+0.36, 0.00)`, `B` ke Barat `(-0.36, 0.00)` → `dp_rel = (-0.72, 0.00)`.
   - Posisi akhir: `A1 = (10.36, 10.00)`, `B1 = (9.99, 10.30)` → jarak akhir `d1 = sqrt((-0.37)² + 0.30²) = 0.476 WU > 0.44 WU`.
   - Jarak terdekat di tengah tick (`t* = 0.35 / 0.72 ≈ 0.486`): `d_min = 0.300 WU < 0.44 WU` (penetrasi `0.14 WU`!).
   - **Hasil Diskret**: **`MISSED (DETECTED = FALSE)`** — kedua monster menembus mulus tanpa tersentuh!
   - **Hasil CCD/TOI**: kontak terdeteksi eksak pada `t_impact = (0.35 - sqrt(0.44² - 0.30²)) / 0.72 ≈ 0.0391`.
3. **Skenario 3 — Head-On Swap-Inversion pada Kecepatan Goblin (`Basic vs Elite`, `R = 0.52 WU`, `3.0 WU/s`)**:
   - Posisi awal: `A0 = (10.00, 10.00)`, `B0 = (10.53, 10.00)` (`d0 = 0.53 > 0.52`).
   - Gerak: `A` `(+0.30, 0)`, `B` `(-0.30, 0)` → `S_rel = 0.60 WU`.
   - Posisi akhir: `A1 = (10.30, 10.00)`, `B1 = (10.23, 10.00)` → `x_B1 - x_A1 = -0.07 WU < 0` → **SWAP-INVERSION PASS-THROUGH pada deteksi diskret**; **TERDETEKSI pada `t_impact = 0.01 / 0.60 ≈ 0.0167` oleh CCD**.
4. **Skenario 4 — Complete Glancing Miss (`Elite vs Boss`, `R = 0.75 WU`, `S_rel = 0.72 WU`, `h = 0.68 WU`)**:
   - Posisi awal: `A0 = (10.00, 10.00)`, `B0 = (10.35, 10.68)` (`d0 = 0.765 > 0.75`).
   - Gerak: `A` `(+0.36, 0)`, `B` `(-0.36, 0)` → `A1 = (10.36, 10.00)`, `B1 = (9.99, 10.68)` (`d1 = 0.774 > 0.75`).
   - Jarak terdekat di tengah tick: `d_min = 0.68 WU < 0.75 WU` → **`MISSED (DETECTED = FALSE)` pada deteksi diskret**, **TERDETEKSI oleh CCD**.

---

#### B. Perbandingan 5 Metode Collision (`A–E`) *(Estimasi Teoritis — BELUM Di-Benchmark)*

| Metode | Cegah Tunneling? | Jamin Deteksi Pasangan Valid? | Estimasi Biaya CPU @ `3.700` *(Teoritis)* | Kebutuhan Memori *(Teoritis)* | Kompleksitas GDScript | Determinisme Same-Runtime | Kompatibel `10 Hz` & Android Low-End? |
| :--- | :---: | :---: | :--- | :--- | :---: | :---: | :--- |
| **A. Discrete Circle Separation** | **TIDAK** (swap-inversion & glancing miss pada semua 6 pasangan) | **TIDAK** | Terendah per pasangan (`~5` op/pasangan) | `~72 KB` | Rendah | Tinggi | Kompatibel `10 Hz` secara CPU, tetapi **gagal mencegah tunneling**. |
| **B. Full Event-Driven Swept-Circle TOI Queue** *(advance seluruh dunia ke TOI terkecil lalu ulangi)* | **YA** *(teoritis sempurna)* | **YA** | **TIDAK LAYAK** untuk `3.700` monster (ribuan event TOI per tick `0.1 s` memicu *time-of-impact stall* / ratusan ulangan per tick!) | Tinggi (priority queue event dinamis) | Sangat Tinggi | Rentan tie event | **TIDAK COCOK** untuk 4 GB Celeron & Android low-end. |
| **C. Relative-Motion Segment CCD (1-Pass Quadratic TOI)** | **YA** untuk pasangan dalam rezim exact (cegah swap-inversion & glancing miss) | **YA** bila dipasangkan dengan broad-phase swept lengkap | Sedang (`~12–18` op skalar hanya untuk pasangan yang lolos midpoint bounding-circle pre-reject `~5` op) | `~82–100 KB` reusable flat arrays (`prev_world_pos` sudah ada di MV1) | Sedang | Tinggi (urutan pasangan kanonikal) | **Sangat cocok** bila dibatasi oleh Two-Tier cell cap pada sel ekstrem. |
| **D. Adaptive Collision Substeps** *(memecah `0.1 s` menjadi `N` sub-step kecil mis. `2–4×` saat kecepatan tinggi)* | Parsial *(tetap butuh `N ≥ 3` agar `S_rel/N < 0.24 < R`, dan **masih melewatkan** glancing pass tipis tanpa CCD)* | **TIDAK** untuk glancing tipis; menaikkan biaya `N×` untuk seluruh 3.700 monster | **Tinggi (`2×–4×` rebuild spatial grid + iterasi tiap tick!)** — melanggar efisiensi low-end Android | `~72 KB` | Rendah–Sedang | Tinggi jika `N` tetap/deterministik | **Kurang efisien**: mengalikan seluruh biaya broad-phase `2×–4×` untuk semua 3.700 monster. |
| **E. Hybrid Broad-Phase + Swept Narrow-Phase (1-Pass Segment TOI) + Deterministic Resolution** *(Direkomendasikan)* | **YA** pada Rezim Normal (`cell_count ≤ CAP_EXACT`); **Bounded Compression** pada sel ekstrem | **YA** pada Rezim Normal (`100%` swept broad-phase + segment TOI); **Aproksimasi** pada sel ekstrem | **Terbaik di antara metode anti-tunneling**: 1× rebuild midpoint spatial hash per `0.1 s` tick + cheap pre-reject + segment TOI hanya pada near-pair + `O(M)` fallback pada sel ekstrem | **`~82–100 KB`** preallocated flat arrays (target `0` per-tick heap alloc) | Sedang | **Tinggi** (same-runtime deterministik penuh) | **PALING REALISTIS** untuk `10 Hz`, 4 GB Celeron, & Android low-end *(wajib dibuktikan benchmark MV2/M5)*. |

---

#### C. Audit Two-Tier Spatial Hash untuk Gerak Kontinu (8 Pertanyaan Kritis)

1. **Apakah broad-phase tetap lengkap saat entitas berpindah sel dalam 1 tick?**
   - **TIDAK** jika grid diindeks hanya oleh posisi awal `p0` atau posisi akhir `p1` pada `3×3 @ 1.0 WU`! Karena kedua entitas bisa bergerak saling mendekat `0.36 + 0.36 = 0.72 WU`, jarak awal maksimum untuk pasangan yang bertabrakan adalah `R + 2·s_max = 0.44 + 0.72 = 1.16 WU > 1.00 WU` (hingga `1.62 WU` untuk Boss+Boss) → **`ceil(1.16 / 1.0) = 2` (gagal pada `3×3`)**.
   - **SOLUSI MATEMATIS LENGKAP — Swept Midpoint Indexing (`m = (p0 + p1) * 0.5`) & Verifikasi Asumsi Gerak Linear / Waypoint**:
     - **Apakah gerak MV1 linear dalam 1 tick?**: **YA.** Pada MV1 belum ada jalur multi-waypoint; setiap monster bergerak sepanjang tepat **1 segmen lurus `p0 → p1`** (`step <= 0.36 WU`), diikuti clamp batas Wall/medan.
     - **Apa yang terjadi saat navigasi MV2 melintasi waypoint / sudut sel dalam 1 tick?**: Ada dua representasi gerak yang harus dibedakan secara tegas:
       - **Representasi W1 — Single-Direction Linear Tick Step *(Direkomendasikan untuk Flow Field `10 Hz`)***: arah flow field di-sample **1× pada awal tick `0.1 s`** (`dir = sample_move_direction(p0)`), monster bergerak sepanjang tepat **1 segmen lurus `p0 → p1`** (`step <= 0.36 WU`), dan bila memotong sudut obstacle/waypoint tajam, langkah dibatasi (*truncated*) di sudut tersebut untuk tick berjalan lalu berbelok bersih pada tick `0.1 s` berikutnya. Dengan **W1**, setiap tick **dijamin 1 segmen lurus `p0 → p1`** sehingga **baik broad-phase midpoint maupun narrow-phase 1-pass segment TOI 100% lengkap secara matematis** tanpa perlu polyline splitting!
       - **Representasi W2 — Multi-Segment Polyline dalam 1 Tick (`p0 → p_wp → p1`)**: monster berbelok di tengah tick di `p_wp` dan menghabiskan sisa langkah `s_rem` pada segmen kedua (total panjang lintasan `L = |p_wp - p0| + |p1 - p_wp| <= s_max = 0.36 WU`).
         - *Broad-phase*: berdasarkan ketaksamaan segitiga, setiap titik `q` pada polyline panjang `L <= s_max` memenuhi `|q - m_chord| <= (|q - p0| + |q - p1|) / 2 <= L / 2 <= s_max / 2 = 0.18 WU` — sehingga **disk midpoint broad-phase (`radius = r + 0.18 WU`) TETAP 100% lengkap** bahkan untuk polyline 2-segmen (tidak perlu swept AABB tambahan selama `L <= s_max`)!
         - *Narrow-phase*: **PERINGATAN KRITIS — 1-pass segment TOI pada tali busur `p0 → p1` TIDAK lengkap untuk polyline W2** karena tali busur memotong sudut `p_wp` dan dapat melewatkan monster di puncak sudut! Jika W2 dipakai, narrow-phase **WAJIB memecah uji TOI pada batas waktu waypoint `t_wp`** menjadi 2 sub-segmen linear berurutan (`[0, t_wp]` dan `[t_wp, 1]`).
     - Dengan jaminan representasi gerak linear per tick (**W1**, atau split sub-segmen **W2**), syarat perlu broad-phase midpoint adalah:
       ```text
       dist(m_A, m_B) < r_A + r_B + (s_A + s_B) / 2  <=  R + s_max  =  R + 0.36 WU
       ```
       Untuk kandidat radius `0.22 / 0.30 / 0.45 WU` pada **`C = 1.0 WU`**:
       - `Basic + Basic`: `0.44 + 0.36 = 0.80 WU < 1.00 WU` → **`3×3` 100% LENGKAP!**
       - `Basic + Elite`: `0.52 + 0.36 = 0.88 WU < 1.00 WU` → **`3×3` 100% LENGKAP!**
       - `Elite + Elite`: `0.60 + 0.36 = 0.96 WU < 1.00 WU` → **`3×3` 100% LENGKAP!**
       - `Basic/Elite/Boss + Boss`: `1.03 / 1.11 / 1.26 WU > 1.00 WU` → **`100%` LENGKAP** menggunakan **dedicated `5×5` Boss pass** (jumlah Boss `≤ 1`!) ATAU grid collision `C_col = 1.5 WU` (`24×19`) dengan `3×3` seragam (`1.26 < 1.50 WU`)! *(Klaim kelengkapan broad-phase 100% ini HANYA berlaku jika `L <= 0.36 WU/tick` dan representasi W1 dipakai, atau W2 + split sub-segmen.)*
2. **Apakah Swept AABB atau expanded cell query diperlukan?**
   - Multi-cell Swept AABB insertion (`1..4` sel/entitas) **tidak diperlukan** jika menggunakan **Single-Cell Midpoint Indexing** + `3×3` reguler + `5×5` Boss pass (atau `C_col = 1.5 WU`), sehingga menghindari `4×M` linked-list node dan menghindari hash-set deduplikasi pasangan!
3. **Dapatkah pasangan terlewat karena berada di sel berbeda pada awal tick?**
   - **YA** jika mengindeks hanya dengan `p0` pada `3×3 @ 1.0 WU` *(contoh penyangkal: `A0 = (0.98, 10.0)` sel `0` bergerak `+0.36`, `B0 = (2.02, 10.0)` sel `2` bergerak `-0.36`; keduanya bertabrakan di sel `1` pada `x = 1.50`, tetapi `|2 - 0| = 2` terlewat oleh `3×3` pada `p0`)*. **TIDAK** bila memakai **Swept Midpoint Indexing** (keduanya memiliki `m_A = 1.16` dan `m_B = 1.84`, keduanya di sel `1`!).
4. **Apakah setiap pasangan diproses tepat satu kali?**
   - **YA**: pada single-cell midpoint grid, setiap entitas aktif diberi indeks padat kanonikal `idx ∈ [0..M_active - 1]`. Loop reguler hanya memproses pasangan jika **`idx_a < idx_b`** (serta melewati entitas Boss); pass khusus Boss `5×5` memproses semua pasangan `(boss, non_boss)` dan `(boss_a, boss_b)` dengan `idx_a < idx_b` → **setiap pasangan unik diproses tepat 1× tanpa duplikasi**.
5. **Apakah urutan pasangan deterministik?**
   - **YA**: indeks padat `idx` diurutkan deterministik mengikuti urutan entitas aktif kanonikal (`entity_id` / spawn order), iterasi sel tetangga memakai urutan tetap `(dx, dy)`, dan guard `idx_a < idx_b` menghasilkan aliran pasangan 100% deterministik pada runtime yang sama.
6. **Apakah fallback bounded `K = 8` dapat melewatkan collision?**
   - **YA (DIKONFIRMASI SECARA EKSPLISIT).** Pada sel ekstrem (`cell_count > CAP_EXACT`), pembatasan strided/bounded `K = 8` adalah **aproksimasi pemisahan** dan **dapat melewatkan** pasangan bertabrakan. Tidak boleh disebut deteksi collision terjamin.
7. **Apakah density-gradient compression dapat mengizinkan tunneling fisik?**
   - **YA (DIKONFIRMASI SECARA EKSPLISIT).** Gradien kepadatan sel memberikan gaya dorong makro keluar tanpa penghalang TOI per-pasangan, sehingga dua monster di dalam sel ekstrem (`> 16` monster/sel) dapat saling melintasi koordinat hingga kerumunan menyebar kembali ke rezim normal.
8. **Apakah estimasi memori & kompleksitas tetap kredibel setelah menambah data swept CCD?**
   - **Memori**: `prev_world_pos` sudah dimiliki `MonsterEntity` di MV1 (`0` RAM tambahan); buffer reusable preallocated untuk `M = 3.700` meliputi `cell_head[1008]`, `cell_count[1008]`, `entity_next[M]`, `active_idx[M]`, `disp_x[M]`, `disp_y[M]`, `toi_min[M]` ≈ **`~82–100 KB`** total (masih sangat ringan untuk 4 GB RAM & Android, target `0` alokasi heap/tick).
   - **Kompleksitas CPU *(Estimasi Teoritis — Wajib Diukur)***: uji kuadratik TOI menambah ~`2–3×` operasi aritmetika pada pasangan yang lolos *midpoint bounding-circle pre-reject* (`dist_sq(m_A, m_B) <= (R + 0.5*(s_A+s_B))²`). Biaya milidetik aktual di GDScript 4 pada `3.700` monster **belum diukur** dan wajib divalidasi oleh benchmark MV2 & M5.

**Pemisahan Tegas 4 Kelas Perilaku**:
- **Exact Collision Detection**: Swept Midpoint Broad-Phase + Relative-Motion Segment TOI pada sel normal (`cell_count ≤ CAP_EXACT`).
- **Approximate Separation**: Bounded strided `K = 8` pairwise separation pada sel padat.
- **Density Compression**: Gradien kepadatan sel `O(1)` pada kerumunan ekstrem (dapat mengizinkan tunneling lokal sementara demi stabilitas `O(M)`).
- **Visual Overlap**: Tumpang-tindih piksel sprite Camera B di MV6/Phase 9C (terpisah dari fisika WU).

---

#### D. Investigasi Resolusi Deterministik (4 Metode × 6 Edge Cases)

| Metode Resolusi | 2 Monster Head-On | 3 Monster Simultan | Kelompok Padat di Wall | Posisi Hampir Identik (`< 1e-4`) | Vektor Pusat Nol (`dist == 0.0`) | Monster Mati Saat Proses |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **1. Sequential Impulse / In-Place Projection** | Tergantung urutan: entitas pertama yang diproses menggeser yang kedua → **asimetris** kecuali diurutkan kanonikal; rentan swap jika tanpa TOI. | Entitas ke-3 bisa mendorong entitas ke-2 menembus entitas ke-1 (butuh multi-pass). | Urutan sweep ke selatan bisa menekan barisan depan ke Wall bila tanpa clamp akhir. | Rentan dorongan searah yang tidak simetris. | Wajib fallback vektor deterministik agar tidak `NaN`. | Harus difilter sebelum sweep. |
| **2. Jacobi Double-Buffer Resolution** | **Simetris sempurna** (keduanya terdorong `±0.5 · push`), same-runtime deterministik, tetapi tanpa TOI tetap rentan swap-inversion pada `S_rel > R`. | Simetris, tanpa bias urutan, tetapi 1 pass hanya memisahkan sebagian (butuh damping/clamp agar tidak memantul). | Stabil bila digabung clamp batas Wall `y ≤ 28.0 - r` di akhir tick. | Stabil dengan `MAX_COLLISION_PUSH_WU` clamp. | Wajib fallback vektor deterministik non-nol. | Difilter sebelum build grid. |
| **3. Swept Collision Resolution (TOI Clamp + Slide)** | **Mencegah swap-inversion 100%**: kedua monster berhenti tepat di `t_impact` + proyeksi sisa gerak `(1 - t_impact)` ke tangen kontak! | Monster menyimpan `earliest_toi` (`min(toi_min[i], t_impact)`): aman dari tunneling, tetapi bila 2 kontak terjadi serentak dapat menyisakan overlap kecil yang butuh 1 pass koreksi posisi. | Wall `y = 28.0` diperlakukan sebagai batas bermassa tak hingga (tidak bergerak); gerak monster di-clamp di `y = 28.0 - r` dengan tangen horizontal sepanjang Wall. | Mengikuti matriks 5-kasus `t = 0` (§7.5.D2): memisahkan bebas jika *separating*, menahan komponen normal jika *approaching*, tanpa membekukan pasangan yang sudah menjauh. | Wajib fallback vektor deterministik berbasis `(idx_a, idx_b)`. | Difilter sebelum build grid. |
| **4. Deterministic Fixed-Iteration Solver (1 Pass Swept TOI + 1 Pass Jacobi Positional Correction)** *(Direkomendasikan)* | **Mencegah swap-inversion & glancing pass-through 100%** (Pass 1 TOI) + konvergensi jarak bersih (Pass 2 Jacobi). | Pass 1 menahan penetrasi di `earliest_toi`; Pass 2 memisahkan sisa overlap 3-benda secara simetris & stabil tanpa osilasi. | Wall diperlakukan sebagai boundary bermassa tak hingga; Pass 1 & Pass 2 keduanya diakhiri `clamp_world_pos` sehingga `y ≤ 28.0` tidak pernah ditembus dan barisan depan tidak terpental keluar `attack_range_wu`. | Pass 1 membiarkan gerak menjauh & hanya memblokir normal mendekat (§7.5.D2); Pass 2 Jacobi dengan clamp `MAX_COLLISION_PUSH_WU = 0.20 WU` memisahkan sisa overlap secara mulus tanpa membekukan atau meledakkan posisi. | **Fallback deterministik wajib**: `angle = float(((idx_a * 2654435761) ^ idx_b) & 1023) * (TAU / 1024.0)` → unit vector `(cos(angle), sin(angle))` (zero `NaN`, tidak menumpuk di satu garis horizontal!). | **Eksklusi praproses**: hanya entitas `ACTIVE` (`is_alive == true`, `arrival_delay_seconds <= 0.0`, bukan `PENDING_BOSS`) yang dimasukkan ke spatial hash grid; entitas mati pada fase combat tidak pernah ikut collision tick berikutnya. |

*(Catatan Determinisme: Urutan pasangan kanonikal `idx_a < idx_b` dan Jacobi double-buffer menjamin **same-runtime / repeated-run determinism**, tetapi sesuai §11.2 **tidak mengklaim** bit-identical floating-point lintas CPU/platform.)*

#### D2. Spesifikasi Eksak 5 Kasus Initial Overlap & Touching pada `t = 0` (Anti-Freeze)

Menyetel `t_impact = 0.0` secara membabi-buta saat `d0 < R` adalah **cacat desain** karena akan membekukan dua monster yang sudah tumpang-tindih tetapi sebenarnya sedang **bergerak menjauh (separating)**.

Definisikan pada awal tick (`t = 0`):
- `w0 = p_B0 - p_A0`, `d0 = |w0|`, `v_rel = dp_B - dp_A`, `R = r_A + r_B`
- Toleransi: `EPS_TOUCH = 1e-4 WU`, `EPS_COINC = 1e-6 WU`, `EPS_VEL = 1e-5 WU/tick`
- Jika `d0 > EPS_COINC`: normal kontak `n_hat = w0 / d0` (dari `A` ke `B`), kecepatan normal relatif `v_n = dot(v_rel, n_hat)` (`v_n < 0` berarti saling mendekat; `v_n > 0` berarti saling menjauh).

| # | Kondisi Awal (`t = 0`) | Syarat Matematis Eksak | Tindakan Pass 1 (Swept Movement / TOI) | Tindakan Pass 2 (Jacobi Positional Correction) | Hasil Deterministik |
| :-: | :--- | :--- | :--- | :--- | :--- |
| **1** | **Initially Overlapping & Separating** | `EPS_COINC < d0 < R - EPS_TOUCH` **dan** `v_n > EPS_VEL` | **TANPA CLAMP TOI (`t_impact = NONE`)!** Jangan membekukan gerak! Biarkan kedua entitas menjalankan langkah menjauh `p0 → p1` secara penuh. | Jika masih tersisa overlap pada posisi pasca-Pass 1 (`dist(p_A_swept, p_B_swept) < R`), **hitung ulang normal kontak dari posisi pasca-Pass 1** `n_hat_post = (p_B_swept - p_A_swept).normalized()` (atau fallback hash `n_fb` bila berimpit) — **jangan** memakai ulang `n_hat` awal tick yang sudah basi — lalu beri dorongan lembut Jacobi sepanjang `n_hat_post` (di-clamp `<= MAX_COLLISION_PUSH_WU`). | Pasangan terpisah mulus tanpa *freeze* artifisial & normal selalu akurat terhadap posisi aktual. |
| **2** | **Initially Overlapping & Approaching (atau Diam)** | `EPS_COINC < d0 < R - EPS_TOUCH` **dan** `v_n <= EPS_VEL` | **Blokir hanya komponen normal mendekat (pertahankan tangen slide!)**: hilangkan proyeksi normal penutup (`v_rel_allowed = v_rel - minf(0.0, v_n) * n_hat`) pada `t = 0` sehingga kedalaman penetrasi tidak bertambah dan swap-inversion mustahil, sementara gerak menyamping tetap mulus. | Pass 2 Jacobi mendorong `A` ke `-n_hat` dan `B` ke `+n_hat` sebesar `minf(0.5 * (R - dist), MAX_COLLISION_PUSH_WU)`. | Nol penetrasi tambahan, nol swap-inversion, nol *sticky freeze*. |
| **3** | **Initially Touching & Zero Normal Velocity (atau Separating)** | `|d0 - R| <= EPS_TOUCH` **dan** `v_n >= -EPS_VEL` | **TANPA CLAMP TOI (`t_impact = NONE`)**: gerak geser tangensial atau menjauh berlangsung utuh `p0 → p1`. | Tidak ada dorongan kecuali galat pembulatan membuat `dist < R - EPS_TOUCH`. | Geseran mulus sepanjang tetangga/Wall tanpa menempel. |
| **4** | **Initially Touching & Approaching** | `|d0 - R| <= EPS_TOUCH` **dan** `v_n < -EPS_VEL` | **Kontak pada `t_impact = 0.0` (Normal Block + Tangential Slide)**: blokir komponen normal penutup dan proyeksikan gerak ke tangen kontak. | Pass 2 Jacobi menyelesaikan sisa overlap mikro dari kontak 3-benda serentak. | Non-penetrasi bersih + sliding mulus. |
| **5** | **Coincident Centers (Normal Tidak Terdefinisi)** | `d0 <= EPS_COINC` | Gunakan **fallback normal deterministik** `n_fb = (cos(θ), sin(θ))` dengan `θ = float(((idx_a * 2654435761) ^ idx_b) & 1023) * (TAU / 1024.0)`. Jika `dot(v_rel, n_fb) < 0`, blokir komponen penutup sepanjang `n_fb`; jika `> 0`, biarkan menjauh! | Pass 2 Jacobi memisahkan simetris `A` sepanjang `-n_fb` dan `B` sepanjang `+n_fb` sebesar `minf(0.5 * R, MAX_COLLISION_PUSH_WU)`. | 100% deterministik, nol `NaN`, nol penumpukan garis 1D. |

- **Kontrak Interaksi Pass 1 (Swept) ↔ Pass 2 (Positional Correction)**: Pass 1 menerima `(p0, desired_p1)` dan menghasilkan posisi menengah `p_swept` yang bebas tunneling, bebas swap-inversion, dan bebas *freeze* pada pasangan *separating*. Pass 2 kemudian menerima `p_swept`, menjalankan tepat **1 pass Jacobi double-buffer** untuk merapikan sisa overlap awal/3-benda (clamp `<= MAX_COLLISION_PUSH_WU = 0.20 WU`), lalu menerapkan hard clamp batas medan `[r_i, 36.0 - r_i] × [0.0, 28.0 - r_i]`.

---

#### E. Analisis Keterbatasan Kerumunan Ekstrem (`100 / 500 / 1.000 / 2.467 / 3.700` — 4 Jenis Kepadatan)

Tanpa mengurangi jumlah monster, tanpa mengubah Threat Budget `ceil(wave/5)*200`, tanpa mengubah aturan spawn `y ∈ [0.5, 4.0] WU`, dan tanpa mengagregasi `MonsterEntity`, empat situasi kepadatan dibedakan secara jujur:

1. **Initial Spawn Overlap**: Pada Wave 99 (`3.700` monster masuk serentak pada tick 0–1 ke sabuk spawn efektif `115.50 WU²`), luas minimum teoritis hex-packing saja adalah **`620,35 WU²`** (`5,37×` sabuk spawn, seragam `r = 0.22`) / **`634,76 WU²`** (`5,50×`, campuran `3.600` Basic `0.22` + `100` Elite `0.30`), atau **`1.570,10 WU²`** (`13,59×`, seragam `r = 0.35`) / **`1.597,82 WU²`** (`13,83×`, campuran `0.35/0.45`). **Non-overlap sempurna saat spawn serentak adalah mustahil secara matematis.**
2. **Temporary Combat Compression**: Ketika puluhan/ratusan monster mengepung 1 Hero atau 1 regu Soldier, sel di sekitar titik target sementara melampaui `CAP_EXACT` lalu melonggar kembali saat monster mati atau menyebar.
3. **Continuous Movement Crowding**: Pada `100–500` monster (Wave 1–~25), kerumunan menyebar penuh di bawah `CAP_EXACT` sehingga Swept CCD Exact aktif 100%. Pada `1.000–3.700` monster, koridor sempit dan transisi awal sementara memicu kompresi terkendali sebelum menyebar di medan `1.008,00 WU²` (luas teoritis `61,5%` seragam / `63,0%` campuran pada `r = 0.22`, sedangkan okupansi dinamis aktual mendekati jenuh).
4. **Wall-Boundary Compression**: Lebar garis Wall adalah `36.0 WU`. Pada `r = 0.22 WU` (`diameter = 0.44 WU`), baris terdepan tepat di `y = 28.0` hanya dapat memuat secara fisik `floor(36.0 / 0.44) ≈ 81` Goblin berdampingan; sisa `~3.619` Goblin akan membentuk kedalaman kerumunan `~45` baris (`~19.8 WU` ke belakang, mencakup seluruh Rear + Front rows!) jika non-overlap dipaksakan di Wall.

**Alternatif Gameplay Terukur untuk Keputusan Developer (`PENDING DEVELOPER APPROVAL` — §17.1.A `C3` & `C6`)**:
- **Alternatif E1 (Two-Regime Collision Policy — `C3`, Direkomendasikan)**: Pertahankan 100% angka Phase 8D; jamin **Swept CCD Exact Anti-Tunneling** pada Rezim Normal (`cell_count ≤ CAP_EXACT`), dan izinkan transparan **Bounded Compression** pada sel ekstrem (`cell_count > CAP_EXACT`) hingga kerumunan menyebar.
- **Alternatif E2 (Komplementer — Deterministic Staggered Arrival Cadence, `C3` / M4B Opsi B2)**: Pertahankan total monster, TB, TC, 90/10, dan wilayah spawn `0.5–4.0 WU`, tetapi jadwalkan kedatangan bertahap deterministik sehingga jumlah monster serentak di sabuk spawn `115.50 WU²` jauh lebih kecil (mengurangi *Initial Spawn Overlap* secara drastis; memerlukan approval eksplisit developer karena mengubah pacing arrival).
- **Alternatif E3 (Aturan Jangkauan Serang Wall Saat Kompresi — Gerbang Formal `C6`, §17.1.A)**: Putuskan secara eksplisit apakah saat Wave 99 menekan Wall:
  - *(i) Physical Front-Rank Only*: hanya monster yang secara fisik berada dalam `attack_range_wu` dari `y = 28.0` yang menyerang Wall (konsisten fisik dengan collision, namun mengubah puncak DPS Wave 99 ke Wall), atau
  - *(ii) Rear-Zone Combat Parity*: entitas di `REAR` row (`tactical_zone ∈ {4,5,6}`) tetap mempertahankan paritas combat M3 saat kompresi Wall aktif.

---

#### F. Arsitektur Pipeline Collision Praktis yang Direkomendasikan (`PENDING DEVELOPER APPROVAL`)

Pipeline deterministik ringan untuk `3.700` monster pada `10 Hz`, laptop 4 GB Celeron/Pentium, dan Android kelas rendah:

1. **Movement Representation Prerequisite**: Gunakan **Representasi W1 (1 segmen linear per tick `0.1 s`, `L ≤ 0.36 WU`)** sehingga setiap langkah MV1/MV2 merupakan 1 segmen lurus `p0 → p1` (atau bila W2 multi-segmen dipilih, pecah uji narrow-phase pada `t_wp`, §7.5.C).
2. **Broad-Phase**: Flat Uniform Spatial Hash Grid (`36 × 28 @ 1.0 WU` = `1.008` sel) diindeks menggunakan **Swept Midpoint** `m = (p0 + p1) * 0.5`.
3. **Candidate Generation & Pair Ordering**:
   - Kumpulkan hanya entitas `ACTIVE` hidup dalam urutan kanonikal `idx ∈ [0..M_active - 1]` (entitas `DEAD`, `QUEUED`, `PENDING_BOSS` dikecualikan).
   - Sisipkan 1× per entitas ke `cell_head[c]` / `entity_next[idx]` + increment `cell_count[c]`.
   - Loop reguler memeriksa `3×3` sel (lengkap `100%` untuk `r ≤ 0.30 WU` karena `0.60 + 0.36 = 0.96 < 1.00 WU`) dengan guard **`idx_a < idx_b`** (skip Boss); pass khusus Boss memeriksa `5×5` sel (lengkap `100%` hingga `R + 0.36 ≤ 2.00 WU`) sehingga setiap pasangan unik diproses **tepat 1×** dalam urutan deterministik.
4. **Narrow-Phase (Rezim Normal: kedua sel `cell_count ≤ CAP_EXACT`, kandidat `16`)**:
   - **Pre-Reject Murah**: tolak pasangan jika `dist_sq(m_A, m_B) > (R + 0.5 * (s_A + s_B))²` (`~5` operasi skalar).
   - **Time-of-Impact (TOI) Detection**: jalankan matriks 5-kasus `t = 0` (§7.5.D2) terlebih dahulu (jangan membekukan pasangan *separating*!); jika tidak tumpang-tindih di `t = 0`, uji segmen gerak relatif `||(p_B0 - p_A0) + t · (dp_B - dp_A)||² = R²` untuk akar terkecil `t_impact ∈ [0.0, 1.0]`.
5. **Collision Resolution (Deterministic Fixed-Iteration: 1 Pass Swept TOI + 1 Pass Jacobi)**:
   - **Pass 1 (Swept TOI Clamp + Tangential Slide)**: simpan `earliest_toi[idx]` (dengan tie-break kanonikal `(idx_a, idx_b)` saat TOI sama) dan tangen kontak; batasi gerak maju pada `t_impact` agar tidak terjadi pass-through maupun swap-inversion.
   - **Pass 2 (Jacobi Double-Buffer Positional Separation)**: hitung `disp_x[idx], disp_y[idx]` dari overlap tersisa pada `p_swept` (dengan fallback sudut hash deterministik saat `dist == 0.0` dan clamp `<= MAX_COLLISION_PUSH_WU = 0.20 WU`), lalu terapkan serentak.
6. **Wall Boundary Handling**: hard clamp `x ∈ [r_i, 36.0 - r_i]`, `y ∈ [0.0, 28.0 - r_i]` setelah Pass 1 & Pass 2; Wall bermassa tak hingga; perbarui `lane`, `tactical_zone`, `at_wall`.
7. **Extreme-Density Fallback (`cell_count > CAP_EXACT`)**: beralih eksplisit ke **Bounded Compression Mode (Approximate — BUKAN anti-tunneling terjamin)** — gradien kepadatan sel `O(1)` mendorong monster menjauh dari sel terpadat + bounded strided separation (`K_STRIDE = 8`) sehingga biaya CPU tetap `O(M)` tanpa spike kuadratik.
8. **Memory Allocation Policy**: seluruh buffer (`cell_head`, `cell_count`, `entity_next`, `active_idx`, `disp_x`, `disp_y`, `toi_min`) di-prealokasi dan dipakai ulang antar tick (**`~82–100 KB`** untuk `3.700` monster; target **`0` per-tick heap allocation**).

> [!WARNING]
> **Trade-Off Jujur yang Memerlukan Persetujuan Developer**:
> Di bawah seluruh batasan yang sudah disetujui (`3.700` Goblin serentak pada sabuk spawn `115.50 WU²` / medan `1.008,00 WU²`, `10 Hz`, laptop 4 GB Celeron & Android), **tidak ada satu pun algoritma yang dapat menjamin sekaligus 100% hard non-overlap + 100% anti-tunneling di dalam sel ekstrem yang melebihi kapasitas ruang geometris DAN tetap ringan pada perangkat low-end**. Arsitektur rekomendasi di atas menjamin **anti-tunneling & deteksi eksak 100% di seluruh Rezim Normal (`cell_count ≤ CAP_EXACT`, gerak W1 atau split W2)**, sambil secara transparan menerapkan **Bounded Compression** pada sel ekstrem (ditambah opsi opsional staggered arrival E2 & gerbang Wall engagement `C6`).

---

#### G. Re-Evaluasi Tahap Implementasi MV1 vs MV2 dengan Kebutuhan Swept CCD (`C5` — `PENDING DEVELOPER APPROVAL`)

Menambahkan Swept CCD memperkuat alasan teknis perbandingan **MV1 vs MV2**:
- **Ketergantungan Swept CCD**: membutuhkan `world_pos` + `prev_world_pos` (sudah dibuat di MV1 untuk interpolasi!), swept midpoint spatial hash, radius collision, clamping batas Wall, serta clamping obstacle peta (`NavigationMap2D`) dan kontrak waypoint W1/W2.
- **Mengapa MV1 tetap tidak ideal untuk Swept CCD**: di MV1 belum ada `NavigationMap2D` / obstacle / whole-Wall multi-cell goal maupun harness benchmark `100..3.700`. Memasukkan Swept CCD + spatial hash + extreme-density fallback ke MV1 akan menaikkan kesulitan MV1 menjadi **`8–9 / 10`**, mencampurkan risiko paritas `10 Hz` dengan risiko solver CCD, dan tetap harus direvisi saat obstacle/waypoint MV2 ditambahkan.
- **Rekomendasi Teknis Tetap (`PENDING DEVELOPER APPROVAL — NOT LOCKED`)**: **Option B — Implementasikan Swept CCD & Spatial Hash Collision di MV2** (sementara **MV1** menyediakan `world_pos` dan `prev_world_pos` bersih sebagai fondasi siap pakai bagi Swept CCD MV2).

---

#### H. Spesifikasi Uji Penerimaan Collision & CCD Wajib (`12 Mandatory Test Cases`)

Seluruh pengujian collision wajib memisahkan dengan tegas tiga kategori perilaku agar tidak terjadi overclaiming:
- **Jaminan Exact CCD (`cell_count ≤ CAP_EXACT`, gerak W1 / split W2)**: 100% deteksi pasangan swept, nol swap-inversion, nol glancing pass-through, nol freeze pada pasangan *separating*.
- **Perilaku Aproksimasi (`cell_count > CAP_EXACT`)**: `Bounded Compression` aktif — CPU terikat `O(M)`, nol `NaN`/out-of-bounds, kerumunan menyebar deterministik.
- **Kasus Overlap / Tunneling Sementara yang Secara Eksplisit Diizinkan**: (1) *Initial Spawn Overlap* pada sabuk spawn `115.50 WU²` saat Wave 99 (`5,37×–5,50×` luas teoritis), (2) kompresi/tunneling lokal sementara di dalam sel ekstrem (`> CAP_EXACT`), dan (3) *Visual Overlap* sprite Camera B di MV6/Phase 9C.

**12 Test Case Wajib pada Suite Collision/CCD (MV2 / tahap yang disetujui pada `C5`)**:
1. **Initial Overlap While Separating**: `d0 < R`, `v_n > 0` → **tidak membeku** (`t_impact = NONE`), jarak meningkat penuh setelah 1 tick.
2. **Initial Overlap While Approaching**: `d0 < R`, `v_n < 0` → normal penutup diblokir, tangen slide tetap berjalan, Pass 2 Jacobi memisahkan tanpa swap-inversion.
3. **Coincident Centers (`d0 == 0.0`)**: fallback normal hash deterministik berbasis `(idx_a, idx_b)` memisahkan kedua entitas simetris tanpa `NaN` dan tanpa kolaps ke sumbu 1D tunggal.
4. **Head-On Swap-Inversion**: uji `Basic+Basic`, `Basic+Elite`, `Elite+Elite`, `Basic+Boss` pada `3.6 WU/s` (`S_rel = 0.72 > R`) & `3.0 WU/s` (`0.60 > R`) → berhenti pada `t_impact` eksak, nol pertukaran sisi.
5. **Glancing Pass-Through**: uji `Basic+Basic (h = 0.30)`, `Elite+Boss (h = 0.68)`, `Boss+Boss (h = 0.85)` → terdeteksi oleh segment CCD (bukan `MISSED` seperti deteksi diskret).
6. **Two Simultaneous Contacts Involving Three Monsters**: 3 monster bertemu serentak di 1 titik → `earliest_toi` + Pass 2 Jacobi stabil tanpa chain-tunneling, deadlock, atau osilasi.
7. **Multiple Contacts at Equal TOI**: 2 pasangan memiliki `t_impact` identik → urutan kanonikal `(idx_a, idx_b)` menghasilkan output same-runtime 100% deterministik.
8. **Movement Crossing a Navigation Waypoint Within One Tick**: uji gerak melintasi sudut waypoint/sel dalam 1 tick `0.1 s` (verifikasi pembatasan linear W1 atau split sub-segmen W2 agar monster di sudut tidak terlewat).
9. **Pair Across Spatial-Hash Cell Boundary**: pasangan yang pada `p0` berada di sel tetangga atau berjarak 2 sel (`A0 = 0.98` sel `0`, `B0 = 2.02` sel `2`) dan bertabrakan di sel `1` → 100% tertangkap oleh Swept Midpoint Indexing.
10. **Boss + Basic (`R = 0.67`) & Boss + Elite (`R = 0.75`) Broad-Phase Completeness**: uji tepi sel worst-case (`R + 0.36 = 1.03..1.11 > 1.00 WU`) → 100% tertangkap oleh dedicated `5×5` Boss pass (atau `C_col = 1.5 WU` `3×3`).
11. **`CAP_EXACT` Boundary (`16` vs `17` Entities in Cell)**: tepat `16` entitas di 1 sel menjalankan Exact Swept CCD penuh; tepat `17` entitas beralih deterministik ke Extreme-Density Bounded Compression tanpa crash, `NaN`, atau spike kuadratik.
12. **Deterministic Repeated-Run Output**: dua run berulang pada runtime yang sama dengan seed & input identik (termasuk paritas `1x / 2x / 4x` untuk jumlah fixed step sama) menghasilkan posisi akhir, target, Wall HP, dan reward identik.

---

## 8. Global Path-Distance Targeting

1. **Evaluasi Lintas Seluruh Medan**: Setiap monster aktif (`is_alive`, bukan `QUEUED`/`PENDING_BOSS`) membandingkan **traversable navigation path distance** dari `monster.world_pos` menuju:
   - Seluruh unit player yang masih hidup & aktif di medan (`DeploymentComposition` dengan `count > 0`, serta `HeroModel` yang hidup pada Party 1) yang **tidak dikecualikan** oleh aturan Retreat R4 (§10), dan
   - **Wall** (**`APPROVED` — Option A §2.8**: seluruh garis selatan Wall yang valid `y = 28.0 WU`, `x ∈ [0.0, 36.0]` sebagai multi-cell goal, merujuk satu sumber Wall HP tunggal `FortressModel.take_wall_damage()`).
2. **Tanpa Batas Jarak Aggro (`NO AGGRO DISTANCE LIMIT`)**: Tidak ada radius aggro maksimum. Jika satu unit player di `REAR-R` adalah target paling dekat secara path dibanding Wall (misal monster berada di `FRONT-R` atau terhalang menuju Wall), monster akan mengejar unit player tersebut lintas zona. Ini mengaktifkan mekanik taktis *luring/baiting* secara penuh.
3. **Kandidat Tidak Valid atau Tidak Terjangkau**:
   - Unit player yang mati (`count <= 0` / `PERMADEATH`), tidak aktif di battle, atau dikecualikan R4 langsung dilewati.
   - Kandidat dengan `path_dist == INF_DIST_CWU` (terblokir penuh oleh obstacle) diabaikan; jika seluruh unit player tak terjangkau tetapi Wall terjangkau → pilih Wall. *(Kasus ekstrem bila Wall pun tak terjangkau dicatat di §17.1.B D3 — `PENDING DEVELOPER APPROVAL`.)*
4. **Option A & Combat Parity**: Perubahan targeting hanya menentukan **siapa yang dikejar dan diserang monster**; seluruh perhitungan damage, mitigasi `DEF/MDEF`, trait Phase 8B, **Option A (excess damage discarded)**, Wall-only HP, dan reward settlement tidak berubah.

---

## 9. Tie-Break and Target Retention

### 9.1 Konstanta & Aturan Deterministik (LOCKED — 15 December 2026)
- **`TIE_DISTANCE_EPSILON_WU = 0.05` WU** (setara **`TIE_EPS_CWU = 5` centi-WU**).
- **Prioritas Player Unit vs Wall**: Jika `min_player_dist_cwu <= wall_dist_cwu + TIE_EPS_CWU`, maka **unit player menang atas Wall**. Wall hanya dipilih jika `wall_dist_cwu + TIE_EPS_CWU < min_player_dist_cwu` atau tidak ada unit player yang valid & terjangkau.
- **Seeded Random Tie-Break Antarsesama Player Unit**: Jika lebih dari satu unit player memiliki jarak `<= min_player_dist_cwu + TIE_EPS_CWU`, urutkan kandidat seri secara kanonikal berdasarkan `(target_kind, target_id)`, lalu pilih 1 indeks secara acak deterministik menggunakan seed `(battle_seed, monster.entity_id, monster.target_selection_epoch)`.
- **Target Retention (Zero Per-Tick Reroll)**: Setelah target dipilih, `target_selection_epoch` dinaikkan `+1` dan target tersebut **dipertahankan** pada tick-tick berikutnya sampai salah satu kondisi invalidation/retarget yang sah terjadi.

### 9.2 Pseudocode Tidak Ambigu (Targeting, Tie-Break, Retention & Invalidation)

```gdscript
const TIE_EPS_CWU: int = 5                 # 0.05 WU (APPROVED: 15 Dec 2026)
const RETARGET_HYSTERESIS_CWU: int = 25    # 0.25 WU (kandidat — PENDING DEVELOPER APPROVAL §17.1.B D5)
const INF_DIST_CWU: int = 2147483647

func evaluate_monster_target(
    monster: MonsterEntity,
    player_targets: Array,          # Semua Soldier/Hero hidup di battle
    nav_service: NavigationService,
    battle_seed: int,
    allow_periodic_recheck: bool
) -> void:
    # 1. Cek validitas target saat ini (Retention vs Invalidation)
    var has_valid_current: bool = false
    var current_dist_cwu: int = INF_DIST_CWU

    if monster.target_kind == "WALL":
        current_dist_cwu = nav_service.query_wall_distance_cwu(monster.world_pos, monster.movement_domain)
        has_valid_current = (current_dist_cwu < INF_DIST_CWU)
    elif monster.target_kind in ["SOLDIER", "HERO"] and not monster.target_id.is_empty():
        var cur_unit = find_living_player_target(player_targets, monster.target_kind, monster.target_id)
        if cur_unit != null and not is_excluded_by_retreat_r4(monster, cur_unit):
            current_dist_cwu = nav_service.query_unit_distance_cwu(monster.world_pos, cur_unit, monster.movement_domain)
            has_valid_current = (current_dist_cwu < INF_DIST_CWU)

    # Jika target saat ini masih valid dan bukan jadwal re-check berkala -> PERTAHANKAN (NO REROLL!)
    if has_valid_current and not allow_periodic_recheck:
        return

    # 2. Kumpulkan jarak path untuk seluruh kandidat player valid & terjangkau
    var wall_dist_cwu: int = nav_service.query_wall_distance_cwu(monster.world_pos, monster.movement_domain)
    var min_player_dist_cwu: int = INF_DIST_CWU
    var reachable_players: Array = []   # Array[{kind, id, dist_cwu}]

    for unit in player_targets:
        if not unit.is_alive_and_active():
            continue
        if is_excluded_by_retreat_r4(monster, unit):
            continue
        var d_cwu: int = nav_service.query_unit_distance_cwu(monster.world_pos, unit, monster.movement_domain)
        if d_cwu >= INF_DIST_CWU:
            continue
        reachable_players.append({"kind": unit.kind, "id": unit.id, "dist_cwu": d_cwu})
        if d_cwu < min_player_dist_cwu:
            min_player_dist_cwu = d_cwu

    # 3. Prioritas Player Unit vs Wall (APPROVED: Player menang jika seri dalam 0.05 WU)
    var choose_player: bool = (
        not reachable_players.is_empty()
        and (wall_dist_cwu >= INF_DIST_CWU or min_player_dist_cwu <= wall_dist_cwu + TIE_EPS_CWU)
    )

    if not choose_player:
        # Tidak ada unit player yang lebih dekat/seri terhadap Wall -> pilih WALL
        if monster.target_kind != "WALL":
            _assign_target(monster, "WALL", "WALL")
        return

    # 4. Jika target saat ini adalah unit player valid, tahan target KECUALI ada kandidat
    #    yang secara tegas lebih dekat melampaui hysteresis (mencegah per-tick tie reroll!)
    if has_valid_current and monster.target_kind != "WALL":
        if min_player_dist_cwu >= current_dist_cwu - RETARGET_HYSTERESIS_CWU:
            return   # Target lama tetap dipertahankan tanpa reroll!

    # 5. Kumpulkan semua kandidat player yang seri dengan jarak minimum (dalam TIE_EPS_CWU)
    var tied_candidates: Array = []
    for cand in reachable_players:
        if cand["dist_cwu"] <= min_player_dist_cwu + TIE_EPS_CWU:
            tied_candidates.append(cand)

    # 6. Urutkan kanonikal sebelum pengundian agar 100% independen dari urutan array
    tied_candidates.sort_custom(func(a, b):
        if a["kind"] != b["kind"]:
            return a["kind"] < b["kind"]
        return a["id"] < b["id"]
    )

    var chosen: Dictionary
    if tied_candidates.size() == 1:
        chosen = tied_candidates[0]
    else:
        # Deterministic Seeded RNG lokal — TIDAK menyentuh global RNG
        var rng := RandomNumberGenerator.new()
        rng.seed = hash("%d|%s|%d" % [battle_seed, monster.entity_id, monster.target_selection_epoch])
        var idx: int = rng.randi_range(0, tied_candidates.size() - 1)
        chosen = tied_candidates[idx]

    _assign_target(monster, chosen["kind"], chosen["id"])

func _assign_target(monster: MonsterEntity, new_kind: String, new_id: String) -> void:
    if monster.target_kind != new_kind or monster.target_id != new_id:
        monster.target_kind = new_kind
        monster.target_id = new_id
        monster.target_selection_epoch += 1
```

---

## 10. Retreat R4

### 10.1 Spesifikasi Mekanisme `R4 — State-Based Retreat Exclusion + retreat_epoch` (LOCKED — 15 December 2026)

*(Alternatif `R1`, `R2`, dan `R3` dari draft awal dinyatakan **`REJECTED / SUPERSEDED BY R4`**.)*

- **State pada Unit Player (`PartyModel` / `DeploymentComposition`)**:
  - `is_retreating: bool` — `true` selama unit berada dalam siklus `RETREAT` aktif; `false` saat `RETREAT` selesai atau diinterupsi oleh perintah baru (`HOLD_POSITION`, `MOVE`, `ADVANCE`, `PROTECT`, `FOCUS_TARGET`, `FOLLOW`).
  - `retreat_epoch: int` — dimulai dari `0`; bertambah `+1` setiap kali perintah `RETREAT` baru yang sah dimulai pada unit tersebut.
- **State pada `MonsterEntity`** *(hanya 2 field skalar, `O(1)` RAM, zero alokasi Array/Dictionary)*:
  - `excluded_retreat_target_id: String = ""`
  - `excluded_retreat_epoch: int = 0`
- **Alur Eksekusi Saat Perintah `RETREAT` Diterima Unit `U`**:
  1. Validasi bahwa `RETREAT` sah untuk unit `U`.
  2. Naikkan `U.retreat_epoch += 1`, set `U.is_retreating = true`, set `U.tactical_intent = "RETREAT"`.
  3. Lakukan satu pass deterministik atas monster aktif:
     - **Hanya** monster yang saat ini memenuhi `m.target_id == U.id` (atau anggota Hero dari `party_1` bila `RETREAT` dikeluarkan ke `party_1`):
       - Reset target: `m.target_kind = TARGET_NONE`, `m.target_id = ""`.
       - Catat pengecualian: `m.excluded_retreat_target_id = U.id`, `m.excluded_retreat_epoch = U.retreat_epoch`.
     - Monster yang menargetkan unit lain atau `WALL` **tidak disentuh sama sekali**.
  4. Pada jadwal evaluasi target normal berikutnya (bukan reroll per frame):
     ```gdscript
     func is_excluded_by_retreat_r4(monster: MonsterEntity, unit) -> bool:
         return (
             unit.is_retreating
             and monster.excluded_retreat_target_id == unit.id
             and monster.excluded_retreat_epoch == unit.retreat_epoch
         )
     ```
     - Selama `unit.is_retreating == true` dan `retreat_epoch` cocok → monster yang di-reset mengecualikan `U` dan memilih kandidat terdekat lain atau `WALL`.
     - Begitu `unit.is_retreating` menjadi `false` (Retreat selesai atau unit diberi perintah baru) → `is_excluded_by_retreat_r4()` otomatis `false` tanpa perlu sweep pembersihan atas 3.700 monster!
     - Jika di kemudian hari unit `U` melakukan `RETREAT` baru (`U.retreat_epoch` naik lagi), monster lama yang tidak lagi menarget `U` memiliki `excluded_retreat_epoch` lama sehingga **tidak mewarisi** exclusion state basi.

### 10.2 Audit Kondisi "Retreat Selesai" — `PENDING DEVELOPER APPROVAL`

> [!WARNING]
> **Temuan Audit Kode Aktual (`game_coordinator.gd:2626-2635`)**:
> Saat ini perintah `RETREAT` **langsung memindahkan unit secara instan** ke `get_retreat_target_zone()` dan menyetel `tactical_intent = "RETREAT"`, namun **tidak pernah secara otomatis mengubah `tactical_intent` kembali ke `"HOLD_POSITION"`**. Tidak ada durasi, tidak ada jarak tempuh mundur, dan tidak ada event "tiba di posisi aman".
>
> Karena R4 menolak *magic timer*, definisi eksak **"kapan `unit.is_retreating` berubah dari `true` menjadi `false`"** belum dapat diputuskan sepihak oleh AI dan berstatus **`PENDING DEVELOPER APPROVAL`** (lihat §17.1.B D1) sebelum **MV4** dimulai:
> - **Kandidat Penyelesaian A (Arrival-Based Continuous Retreat — Direkomendasikan untuk Gerak Kontinu)**: Unit player yang diberi `RETREAT` bergerak kontinu dalam WU menuju titik tujuan mundur aman (mis. anchor `REAR` row di kolomnya); `is_retreating` menjadi `false` secara deterministik tepat ketika `unit.world_pos.distance_to(retreat_goal_wu) <= ARRIVAL_EPS_WU` (atau lebih awal bila pemain memberi perintah baru).
> - **Kandidat Penyelesaian B (Explicit Command-Only Exit)**: `is_retreating` tetap `true` hingga pemain secara eksplisit mengeluarkan perintah baru (`HOLD_POSITION`, `MOVE`, `ADVANCE`, `PROTECT`, `FOCUS_TARGET`, `FOLLOW`). *(Risiko: jika unit mundur lalu dibiarkan tanpa perintah baru, monster yang sebelumnya di-reset tidak akan pernah menarget unit itu lagi walaupun unit sudah diam di belakang.)*
> - **Edge Case Tambahan yang Perlu Konfirmasi**: Apa perilaku jika unit **sudah berada di posisi paling belakang** (`REAR` row) lalu pemain menekan `RETREAT` lagi? (Apakah `RETREAT` ditolak agar tidak bisa di-spam di tempat, atau tetap diterima?)

### 10.3 Mandatory Test Specification untuk Retreat R4 (MV4)
Seluruh 7 skenario berikut wajib diimplementasikan dan lulus pada suite `tests/test_mv4_retreat_disengagement.gd`:
1. **Scoped Reset Only**: Reset target terjadi **hanya** pada monster yang sedang menargetkan unit `U` yang mundur.
2. **Isolation of Other Monsters**: Monster yang menargetkan unit lain (`V`) atau `WALL` tidak terpengaruh (`target_id` dan `target_selection_epoch` tetap utuh).
3. **No Immediate Reacquisition**: Pada tick simulasi langsung sesudah `RETREAT`, selama `U.is_retreating == true`, monster yang di-reset tidak mengunci ulang `U` meskipun `U` adalah unit terdekat secara path; monster beralih ke unit valid terdekat lain atau `WALL`.
4. **Re-Eligibility After Retreat Ends**: Setelah `U` menyelesaikan `RETREAT` (`is_retreating == false`), `U` kembali menjadi kandidat target legal pada jadwal retarget normal.
5. **Repeated Retreat Epoch Isolation**: `RETREAT` ke-2 pada unit `U` menaikkan `retreat_epoch` (`1 → 2`); monster yang hanya di-reset pada `epoch = 1` dan tidak menarget `U` pada saat `RETREAT` ke-2 **tidak** mewarisi exclusion state untuk `epoch = 2`.
6. **Simultaneous Multi-Unit Retreat**: Dua atau lebih unit (`U1`, `U2`) menerima `RETREAT` bersamaan; masing-masing memiliki `retreat_epoch` independen dan hanya monster pengejar masing-masing unit yang di-reset dan dikecualikan dari unit terkait.
7. **Command Interruption During Active Retreat**: Unit `U` yang masih dalam status `is_retreating == true` menerima perintah baru (`HOLD_POSITION` / `MOVE` / `ADVANCE` / `PROTECT` / `FOCUS_TARGET`); `is_retreating` segera berakhir (`false`) dan unit kembali menjadi kandidat target valid pada siklus retarget normal.

---

## 11. Fixed Timestep and Determinism

### 11.1 Kontrak Clock Fixed Timestep (`SIM_HZ = 10`, `SIM_DT = 0.1 s`) & Analisis Frame Pump

Untuk menjaga **determinisme simulasi yang konsisten** sekaligus **mencegah *spiral of death*** pada **laptop RAM 4 GB (Intel Celeron/Pentium) dan Android kelas rendah**, arsitektur clock dipisahkan secara ketat menjadi **dua jalur berbeda**:
1. **Deterministic Simulation Stepping** (`step_fixed_simulation_tick()` & `advance_simulation_time(delta_seconds)`) — untuk automated tests, manual stepping, dan replay. **TIDAK PERNAH membuang waktu simulasi secara diam-diam.**
2. **Real-Time Presentation Frame Pump** (`pump_realtime_frame(raw_frame_delta)`) — khusus loop render frame live untuk menyelaraskan waktu dinding (*wall-clock*) secara *best-effort* tanpa memicu *spiral of death*.

#### A. Jalur Simulasi Deterministik & Kompatibilitas Backward (`ZERO DROPPED SIMULATION TIME`)
Audit kode (`scripts/application/coordinators/game_coordinator.gd:108, 2774, 3089-3102`, `tests/test_m3_individual_combat_integration.gd:661-680`, dan `tests/test_phase6b_simulation_tick_pacing.gd:325-536`) mengonfirmasi bahwa suite existing secara eksplisit mengharapkan:
- `advance_simulation_time(1.0)` pada `1x` mengembalikan **`1`** dan menaikkan `get_battle_tick()` menjadi **`1`** (`2` pada `2x`, `4` pada `4x`).
- Oleh karena itu, MV1 memisahkan tegas **penghitung langkah tetap `10 Hz` (`_fixed_step_index`)** dari **penghitung ronde tempur `1 Hz` (`_battle_tick`)** agar **100% kompatibel mundur tanpa mematahkan test existing**:

```gdscript
const SIM_HZ: int = 10
const SIM_DT: float = 0.1   # 100 ms waktu simulasi tetap (APPROVED — 15 Dec 2026)

# 1. API MV1 Deterministik Baru (Headless / Unit Tests / Manual Fixed Stepping):
#    TIDAK PERNAH membuang waktu simulasi; mengembalikan jumlah EXACT fixed step 0.1 s.
func advance_fixed_simulation_time(delta_seconds: float) -> int:
    if not can_step_simulation() or delta_seconds <= 0.0:
        return 0
    _sim_accumulator += delta_seconds * _battle_speed
    var fixed_steps_taken: int = 0
    while _sim_accumulator >= SIM_DT - 1e-6 and can_step_simulation():
        step_fixed_simulation_tick()     # tepat 0.1 s waktu simulasi (_fixed_step_index += 1)
        _sim_accumulator = maxf(0.0, _sim_accumulator - SIM_DT)
        fixed_steps_taken += 1
    return fixed_steps_taken

# 2. API Backward-Compatible Existing (Phase 6B / M3 Tests):
#    Menjalankan fixed step 0.1 s secara penuh tanpa membuang waktu, lalu mengembalikan
#    jumlah ronde combat 1.0 s (_battle_tick increments) yang selesai agar test existing tetap PASS.
func advance_simulation_time(delta_seconds: float) -> int:
    var ticks_before: int = _battle_tick
    advance_fixed_simulation_time(delta_seconds)
    return _battle_tick - ticks_before

# 3. Manual Stepping:
#    - step_fixed_simulation_tick() -> tepat 1 fixed step (0.1 s); combat jalan saat _fixed_step_index % 10 == 0.
#    - step_simulation()            -> backward-compatible 1.0 s (menjalankan hingga 10 fixed step sampai 1 ronde 1.0 s tuntas).
```

#### B. Jalur Real-Time Frame Pump (`pump_realtime_frame`), Trace `raw_frame_delta = 2.0 s`, & `sim_alpha`
Parameter batas frame pump live:
- `SIM_HZ = 10`, `SIM_DT = 0.1 s` *(setiap 1 fixed step selalu tepat `0.1 s` waktu simulasi, tidak peduli kecepatan `1x`/`2x`/`4x`)*.
- `MAX_FRAME_DELTA_SECONDS = 0.25 s` *(clamp waktu dinding OS per render frame)*.
- `MAX_STEPS_PER_FRAME = 4` *(batas keras jumlah fixed step yang dijalankan dalam 1 render frame = maks `0.40 s` waktu simulasi/frame)*.
- `MAX_REALTIME_BACKLOG_SECONDS = SIM_DT * float(MAX_STEPS_PER_FRAME) = 0.40 s`.

**Pemisahan Eksplisit 6 Kondisi Waktu**:
1. **Deterministic Headless Stepping** (`advance_fixed_simulation_time()` / `step_fixed_simulation_tick()`): **0 waktu dibuang**; paritas deterministik hanya sah bila membandingkan **jumlah fixed step `K` yang sama dengan `0` waktu terbuang**.
2. **Normal Real-Time Frame Pumping** (`raw_frame_delta <= 0.25 s` & CPU cukup cepat): seluruh `raw_frame_delta * _battle_speed` dieksekusi ke fixed step `0.1 s` tanpa pemangkasan input maupun backlog.
3. **Catch-Up Behavior**: sisa `< SIM_DT` (dan backlog `<= 0.40 s` setelah mencapai `MAX_STEPS_PER_FRAME = 4`) dibawa ke render frame berikutnya agar tidak ada celah simulasi pada spike singkat.
4. **Intentionally Discarded Real-Time Backlog**: hanya terjadi di `pump_realtime_frame()` saat (a) `raw_frame_delta > 0.25 s` (dicatat pada `_realtime_input_clamped_seconds`), atau (b) backlog pasca-4-step melebihi `0.40 s` (dicatat pada `_realtime_catchup_dropped_seconds`). **Penting**: dua run *real-time* yang mengalami jumlah waktu terbuang (*dropped wall-clock time*) berbeda **TIDAK dijamin menghasilkan state identik pada waktu dinding yang sama**, karena keduanya telah mengeksekusi jumlah fixed step `K` yang berbeda!
5. **Pause Behavior**: saat `battle_paused == true`, seluruh fungsi stepping/pump langsung return `0`; `_sim_accumulator` tidak berubah dan `sim_alpha` membeku.
6. **`1x / 2x / 4x` Simulation Speed**: `_battle_speed` hanya mengalikan delta yang masuk ke `_sim_accumulator`; `SIM_DT` selalu `0.1 s`.

**Trace Eksak Saat `raw_frame_delta = 2.0 s` (Mulai dari `_sim_accumulator = 0.0`)**:

| Speed | Input OS `raw_frame_delta` | Setelah Clamp `MAX_FRAME_DELTA = 0.25 s` | Input Dibuang (`_realtime_input_clamped_seconds`) | Masuk ke `_sim_accumulator` | Fixed Step Dieksekusi (`MAX_STEPS = 4`) | Sisa Awal Sebelum Backlog Cap | Sisa Akhir di `_sim_accumulator` | Backlog Dibuang (`_realtime_catchup_dropped_seconds`) |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **`1x`** | `2.00 s` | `0.25 s` | **`+1.75 s`** | `+0.25 s` | **`2` step** (`0.20 s` sim) | `0.05 s` | `0.05 s` | `0.00 s` |
| **`2x`** | `2.00 s` | `0.25 s` | **`+1.75 s`** | `+0.50 s` | **`4` step** (`0.40 s` sim) | `0.10 s` | `0.10 s` | `0.00 s` |
| **`4x`** | `2.00 s` | `0.25 s` | **`+1.75 s`** | `+1.00 s` | **`4` step** (`0.40 s` sim) | `0.60 s` | **`0.40 s`** *(capped)* | **`+0.20 s`** |

- **Definisi `sim_alpha` (Strictly Presentation-Only)**:
  ```gdscript
  sim_alpha = clampf(_sim_accumulator / SIM_DT, 0.0, 1.0)
  ```
  `sim_alpha` **hanya** diekspos ke snapshot presentasi untuk interpolasi visual `prev_world_pos.lerp(world_pos, sim_alpha)` (MV6/Phase 9C) dan **dilarang keras** dibaca oleh logika domain, gerak, targeting, combat, atau reward.

**Analisis Matematis Catch-Up (Tanpa Overclaiming Pacing pada FPS Rendah)**:
- **Batas Kerja Fixed Step per Frame**:
  - Dengan batas keras **`MAX_STEPS_PER_FRAME = 4`**, maksimum waktu simulasi yang dieksekusi per render frame adalah **`4 × 0.1 s = 0.40 s`**.
  - Menskalakan step proporsional ke speed (`4 / 8 / 16` step = `0.4 s / 0.8 s / 1.6 s` sim per frame) tidak aman pada laptop 4 GB Celeron & Android di Wave 99 (`3.700` monster) karena memicu *spiral of death*.
- **Konsekuensi Batas Catch-Up terhadap `1x / 2x / 4x` & FPS**:

| Speed Multiplier | Kebutuhan Sim Time per 1 s Wall-Clock | Input Maks dari `MAX_FRAME_DELTA = 0.25 s` | Maks Eksekusi per Frame (`MAX_STEPS = 4`) | Batas Teoritis FPS Minimum Sebelum Pacing Real-Time Melambat |
| :---: | :---: | :---: | :---: | :--- |
| **`1x`** | `1.0 s` (`10` step/s) | `0.25 s` (`2.5` step) | `0.40 s` (`4` step) — *dibatasi input `0.25 s`* | **`4.0 FPS`** *(di bawah `4 FPS`, `raw_frame_delta > 0.25 s` sudah memangkas kelebihan waktu dinding)* |
| **`2x`** | `2.0 s` (`20` step/s) | `0.50 s` (`5.0` step) | `0.40 s` (`4` step) — *dibatasi `MAX_STEPS = 4`* | **`5.0 FPS`** *(di bawah `5 FPS`, 4 step = `0.4 s` sim tidak cukup mengejar `2x`; `0.25 s * 2 = 0.50 s` melebihi `0.40 s`)* |
| **`4x`** | `4.0 s` (`40` step/s) | `1.00 s` (`10.0` step) | `0.40 s` (`4` step) — *dibatasi `MAX_STEPS = 4`* | **`10.0 FPS`** *(di bawah `10 FPS`, 4 step = `0.4 s` sim tidak cukup mengejar `4x`; `0.25 s * 4 = 1.00 s` melebihi `0.40 s`)* |

> [!WARNING]
> **Batas Klaim Jujur Real-Time Pacing**:
> Simulasi **TIDAK mengklaim** dapat mempertahankan pacing real-time penuh pada FPS rendah sembarang. Pacing *wall-clock* nyata bersifat ***best-effort*** dan dibatasi oleh **DUA faktor sekaligus**: (1) batas frame pump (`MAX_FRAME_DELTA_SECONDS = 0.25 s` dan `MAX_STEPS_PER_FRAME = 4`), **dan** (2) biaya CPU aktual perangkat per fixed step `T_step` (kecepatan real-time hanya tercapai jika `battle_speed × SIM_HZ × T_step < 1.0`). Jika perangkat terlalu lambat (mis. `4x` di Wave 99 pada Celeron/Android), permainan melambat secara mulus (*graceful slow-motion*) tanpa macet/ANR.

- **Perilaku Eksak saat Frame Delta Melebihi Cap, Backlog, Pause, dan `1x/2x/4x`**:
  1. **Saat `raw_frame_delta > MAX_FRAME_DELTA_SECONDS` (`0.25 s`)**: kelebihan waktu dinding (`raw_frame_delta - 0.25 s`) **dibuang hanya pada batas input real-time** dan dicatat pada telemetri `_realtime_input_clamped_seconds` (mencegah lonjakan setelah alt-tab/background Android). Ini **tidak pernah** mengubah ukuran `SIM_DT` dan **tidak pernah** aktif pada `advance_simulation_time()`.
  2. **Backlog & Anti-Spiral-of-Death**:
     ```gdscript
     const MAX_FRAME_DELTA_SECONDS: float = 0.25
     const MAX_STEPS_PER_FRAME: int = 4
     const MAX_REALTIME_BACKLOG_SECONDS: float = SIM_DT * float(MAX_STEPS_PER_FRAME) # 0.4 s

     # Jalur LIVE RENDER FRAME ONLY (BUKAN untuk headless test / replay):
     func pump_realtime_frame(raw_frame_delta: float) -> int:
         if not can_step_simulation() or raw_frame_delta <= 0.0:
             return 0
         var safe_delta: float = clampf(raw_frame_delta, 0.0, MAX_FRAME_DELTA_SECONDS)
         if raw_frame_delta > MAX_FRAME_DELTA_SECONDS:
             _realtime_input_clamped_seconds += (raw_frame_delta - MAX_FRAME_DELTA_SECONDS)
         _sim_accumulator += safe_delta * _battle_speed
         var steps_taken: int = 0
         while _sim_accumulator >= SIM_DT and steps_taken < MAX_STEPS_PER_FRAME and can_step_simulation():
             step_fixed_simulation_tick()
             _sim_accumulator -= SIM_DT
             steps_taken += 1
         # Anti-spiral-of-death: sisa backlog di bawah MAX_REALTIME_BACKLOG_SECONDS tetap diakumulasi;
         # hanya kelebihan utang catch-up di atas 0.4 s yang dibuang & dicatat di telemetri agar frame tidak membeku.
         if steps_taken >= MAX_STEPS_PER_FRAME and _sim_accumulator > MAX_REALTIME_BACKLOG_SECONDS:
             _realtime_catchup_dropped_seconds += (_sim_accumulator - MAX_REALTIME_BACKLOG_SECONDS)
             _sim_accumulator = MAX_REALTIME_BACKLOG_SECONDS
         return steps_taken
     ```
  3. **Interaksi `Pause` & `1x / 2x / 4x` dengan Accumulator**:
     - `battle_paused == true`: `pump_realtime_frame()` dan `advance_simulation_time()` langsung return `0`; `_sim_accumulator` tidak berubah dan `sim_alpha` membeku penuh.
     - `battle_speed` (`1.0 / 2.0 / 4.0`) hanya mengalikan waktu yang masuk ke `_sim_accumulator`; setiap fixed step tetap `0.1 s`. Perubahan kecepatan di tengah battle tidak mereset `_sim_accumulator` maupun melompati step.
  4. **Perbedaan Deterministic Simulation Stepping vs Real-Time Pacing**:
     - **Deterministic Simulation Stepping** menjamin urutan state pada fixed step `1, 2, ..., K` untuk seed dan perintah terindeks-tick yang sama.
     - **Real-Time Pacing** hanya mengatur berapa cepat *wall-clock* mengeksekusi step `1..K` di layar pemain; melambatnya *wall-clock* saat lag **tidak merusak** integritas simulasi fixed-step.

### 11.2 Pemisahan 4 Tingkat Jaminan Determinisme (Tanpa Overstatement Lintas Platform)

Karena pergerakan kontinu 2D menggunakan operasi floating-point `Vector2` (`world_pos`, `velocity`, `normalized()`, vektor dorongan collision), dokumen ini **TIDAK mengklaim** *bit-identical floating-point state* lintas semua CPU/platform. Empat tingkat determinisme dipisahkan secara jujur:

| Tingkat Determinisme | Status Jaminan | Penjelasan Teknis & Pengujian |
| :--- | :---: | :--- |
| **1. Determinisme dalam Runtime / Platform yang Sama** | **`GUARANTEED`** | Pada OS, arsitektur CPU, dan build Godot yang sama, seed wave + urutan perintah terindeks-tick yang identik menghasilkan urutan state simulasi yang identik. |
| **2. Determinisme Lintas Run Berulang dengan Input Identik** | **`GUARANTEED & AUTOMATED-TESTED`** | Menjalankan ulang battle yang sama pada runtime sama via `1x`, `2x`, `4x`, `advance_simulation_time()`, atau manual stepping menghasilkan state akhir yang identik pada fixed step ke-`K`. |
| **3. Perilaku Deterministik Lintas Platform (Windows x64 vs Android ARM64)** | **`BEST-EFFORT / BOUNDED TOLERANCE`** | Jarak path grid integer **`centi-WU`** (`100` / `141`), pengurutan tie kanonikal `(kind, id)`, dan `RandomNumberGenerator` lokal ber-seed meminimalkan divergensi keputusan antar platform, namun perbedaan ULP/FMA pada `Vector2` float dapat menimbulkan selisih mikro posisi atau cabang batas tipis. |
| **4. Bit-Identical Floating-Point State Lintas Platform** | **`NOT GUARANTEED`** | Tidak dijamin dan tidak diperlukan untuk game single-player offline; kinematika full integer fixed-point **tidak** direncanakan pada MV1. |

- **Konversi Pacing Waktu Nyata (Menjaga 100% Balance Phase 8B–8F & M3)**:
  - `arrival_delay_ticks` lama (`1 Hz`) dikonversi ke `arrival_delay_seconds = float(arrival_delay_ticks) * 1.0` dan dikurangi `SIM_DT = 0.1 s` per fixed step (`1` legacy tick = `10` fixed step `0.1 s`), sementara `arrival_delay_ticks = int(ceil(arrival_delay_seconds))` dijaga sinkron untuk kompatibilitas snapshot/test M1–M4A.
  - Resolusi combat M3 (`CombatEngine.step_individual_simulation_tick()`) saat ini mengeksekusi 1 ronde pertukaran serangan per `1.0 s` (`dmg_pool = ceil(total_atk * 0.25)`, `e_press = ceil(atk * attack_speed)`). Pada MV1, gerak kontinu berjalan setiap `0.1 s` (`10 Hz`) sementara resolusi combat M3 dieksekusi pada cadence tetap **`1.0 s` (setiap 10 fixed step)** sehingga DPS, mitigasi `DEF/MDEF`, Blood Drain, dan balance Phase 8B–8F tetap **100% identik** (nol lonjakan DPS `10×`).
- **Rekomendasi Pengujian Determinisme Realistis**:
  1. *Same-runtime repeated-run parity*: dua run berulang dengan seed sama menghasilkan `world_pos`, target, kematian, Wall HP, dan reward identik.
  2. *Chunking & speed-multiplier parity*: `2 × advance_simulation_time(0.5)` vs `1 × advance_simulation_time(1.0)` vs `10 × step_fixed_simulation_tick()` menghasilkan state identik pada runtime yang sama.
  3. *Integer pathfinding parity*: jarak `centi-WU` dan tie-break RNG bersifat eksak berbasis integer/hash.
  4. *Cross-platform sanity check (bila diuji di Android M5)*: verifikasi paritas perilaku makro (wave composition, TB, Boss trigger, reward, dan posisi dalam toleransi epsilon kecil) tanpa mensyaratkan kesamaan bit float.

---

## 12. Simulation/Presentation Separation

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│ PRESENTATION LAYER (PrototypeDebugView / Phase 9C Isometric View — MV6)      │
│  - Reads detached GameStateSnapshot (prev_world_pos, world_pos, sim_alpha)   │
│  - render_pos_wu = prev_world_pos.lerp(world_pos, sim_alpha)                 │
│  - Projects render_pos_wu -> Camera B Screen Pixels (WU-to-px NOT LOCKED)    │
│  - ZERO mutation of domain state; ZERO WU numbers shown in player UI         │
└───────────────────────────────────────┬──────────────────────────────────────┘
                                        │ Detached Read-Only Snapshot (≤ 512 display cap)
┌───────────────────────────────────────┴──────────────────────────────────────┐
│ APPLICATION LAYER (GameCoordinator / GameController)                         │
│  - Owns fixed-step clock (SIM_HZ = 10, SIM_DT = 0.1 s) & 1x/2x/4x/Pause      │
│  - Owns authoritative _battle_monster_entities + _battle_pending_boss_entity │
│  - Full-population exact entity_id lookup (M4A contract preserved 100%)      │
└───────────────────────────────────────┬──────────────────────────────────────┘
                                        │ Fixed-Step Simulation Tick (SIM_DT = 0.1 s)
┌───────────────────────────────────────┴──────────────────────────────────────┐
│ DOMAIN / SIMULATION LAYER (Pure RefCounted — Zero SceneTree Dependency)      │
│  - MV1: BattlefieldCoordinateSpace (36x28 WU), MonsterEntity kinematics      │
│  - MV2: NavigationMap2D (36x28 grid @ 1.0 WU) + NavigationService            │
│  - MV3: TargetSelectionService (Global Path Dist + Player>Wall + Seeded Tie) │
│  - MV4: Retreat R4 (is_retreating + retreat_epoch + scoped target reset)     │
│  - M3 Core Intact: Option A, Wall-only HP, Phase 8B Traits, 1x Reward        │
└──────────────────────────────────────────────────────────────────────────────┘
```

- **Rendering Tidak Pernah Menentukan Simulasi**: FPS layar (`30 / 60 / 120 FPS`) hanya mengubah `sim_alpha = clampf(sim_accumulator / SIM_DT, 0.0, 1.0)` untuk kehalusan interpolasi visual.
- **Pause Freeze & Instant Resolve**: Saat `battle_paused == true`, `sim_alpha` membeku (nol drift). Saat `Instant Resolve`, visual langsung snap ke `world_pos` akhir.

---

## 13. MV1 Implementation Specification

> [!CAUTION]
> **STATUS MV1: SPECIFICATION ONLY — PENDING DEVELOPER APPROVAL.**
> **JANGAN menulis atau mengubah file runtime mana pun sebelum developer memberikan persetujuan eksplisit atas spesifikasi MV1 dan keputusan algoritma collision (§7.4 & §17.1.A).**

### 13.1 Ruang Lingkup Eksak MV1 (In-Scope vs Explicitly Out-of-Scope)
- **IN-SCOPE MV1**:
  1. Fondasi koordinat **World Unit (`WU`)** & batas medan **`36.0 × 28.0 WU`** (`OUTER_FIELD` `12 WU`, `FRONT` `8 WU`, `REAR` `8 WU`, 3 kolom × `12 WU`).
  2. Fondasi **Continuous 2D Movement** (`world_pos`, `prev_world_pos`, `velocity`, `move_speed_wu`).
  3. **Fixed Timestep `10 Hz`** (`SIM_HZ = 10`, `SIM_DT = 0.1 s`) dengan pemisahan tegas jalur deterministik (`advance_simulation_time()` / `step_fixed_simulation_tick()`) vs real-time frame pump (`pump_realtime_frame()`).
  4. **Derived `lane`** dan **Derived `tactical_zone`** otomatis dari `world_pos` tanpa teleport di batas zona.
  5. **Deterministic initial spawn coordinates (`APPROVED Option A`)** pada sabuk utara `OUTER_FIELD` **`y ∈ [0.5, 4.0] WU`** dan kolom lane awal (margin tepi `0.5 WU`) untuk seluruh monster reguler & delayed Boss `Dullahan`.
  6. Sinkronisasi anchor `world_pos_wu` untuk unit player (`PartyModel`, `DeploymentComposition`) dari `tactical_zone` mereka agar siap dikonsumsi MV2–MV3 (§13.2B).
  7. **Independensi dari Collision (`C1–C6`)**: MV1 dirancang **100% dapat diimplementasikan secara mandiri TANPA kode collision** apabila `C5` disetujui untuk MV2; MV1 tidak bergantung pada algoritma collision, radius, domain, maupun kebijakan kompresi (`C1–C6` tetap `PENDING DEVELOPER APPROVAL`).
- **EXPLICITLY OUT-OF-SCOPE MV1** *(Dilarang dikerjakan pada MV1)*:
  - **TIDAK** membangun `NavigationMap2D` / `NavigationService` / pathfinding global maupun multi-cell Wall reverse Dijkstra (itu **MV2**).
  - **TIDAK** mengubah aturan target selection ke global cross-lane path distance atau seeded tie-break (itu **MV3**).
  - **TIDAK** mengimplementasikan Retreat R4 target reset / exclusion (itu **MV4**).
  - **TIDAK** mengimplementasikan physical monster collision/CCD kecuali developer secara eksplisit memilih Option A pada `C5` (rekomendasi tetap MV2).
  - **TIDAK** menjalankan optimasi flyweight / dirty snapshot M4B (itu **M4B/MV5**).
  - **TIDAK** mengunci konversi `WU → screen pixels`, membuat sprite visual, atau mengubah layout UI 6 zona (itu **MV6 / Phase 9C**).

### 13.2 Audit Kepemilikan Data (`MonsterEntity` vs Sistem Movement Terpisah)

Setiap field diaudit secara ketat agar `MonsterEntity` tidak membengkak oleh logika sistem, sekaligus tidak menciptakan paralel dictionary yang rawan desync dengan M1 ownership registry:

| Field / Logika | Pemilik Otoritatif | Alasan Kepemilikan (Evidence-Based) |
| :--- | :--- | :--- |
| `world_pos: Vector2` | **`MonsterEntity`** | State spasial inti milik individu monster (`8 byte` primitif `Vector2` pada build float32 standar Godot 4). Menaruhnya di dictionary eksternal berisiko bocor memori/desync saat `MonsterEntity` mati, di-clone, atau di-deserialize (M1). |
| `prev_world_pos: Vector2` | **`MonsterEntity`** | Diperlukan langsung berpasangan dengan `world_pos` untuk snapshot detached & interpolasi presentasi (`8 byte`; nol alokasi heap). |
| `velocity: Vector2` | **`MonsterEntity`** | State gerak aktual per entitas (`WU/s`) pada tick berjalan (`8 byte`); berguna untuk telemetri debug dan verifikasi stabilitas gerak `10 Hz`. |
| `move_speed_wu: float` | **`MonsterEntity`** *(read-only static getter atau initialized dari katalog)* | Diturunkan deterministik dari tingkat kecepatan katalog Phase 8B (`move_speed_ticks` / `speed_tier`) saat konstruksi entitas, sehingga setiap entitas selalu mengetahui kecepatan dasarnya tanpa lookup tabel berulang tiap tick. |
| `_arrival_delay_fixed_steps: int` + `arrival_delay_seconds: float` + property `arrival_delay_ticks: int` | **`MonsterEntity`** | Backing integer `_arrival_delay_fixed_steps = ticks * 10` mencegah drift float `10 × 0.1 s`; setter/getter `arrival_delay_ticks` menjaga 100% backward compatibility terhadap test existing (`test_m4a:323,478,497`) yang menyetel `ent.arrival_delay_ticks = N` langsung! |
| `lane: String`, `tactical_zone: int`, `at_wall: bool` | **`MonsterEntity`** *(dipertahankan sebagai klasifikasi turunan)* | Menjaga 100% backward compatibility dengan M1–M4A, `GameStateSnapshot`, `counts_by_lane`, `counts_by_zone`, dan `PrototypeDebugView` 6 zona. Diperbarui oleh `sync_derived_spatial_classification()` setiap `world_pos` berubah. |
| `approach_distance: int`, `position_in_lane: float`, `lateral_offset: float` | **`MonsterEntity`** *(legacy compatibility fields — disinkronkan turunan dari `world_pos`)* | Dipertahankan agar test M1/M2/M3/M4A existing (`test_m1:365`, `test_m2:605-615`) tidak rusak: `approach_distance` (`0/1/2`), `position_in_lane ∈ [0.0, 1.0]`, dan `lateral_offset ∈ [-44.0, +44.0]` disinkronkan saat `set_world_position_wu()` dipanggil (tetap `0.0` pada `_reset_runtime_state()` sebelum manifest mengisi posisi spawn). |
| **Konstanta Medan `36 × 28 WU`, `derive_lane()`, `derive_tactical_zone()`, `clamp_world_pos()`, `speed_ticks_to_wu()`, `zone_center_wu()`, Pure Kinematic Integrator** | **Modul Domain Baru Terpisah**: `scripts/domain/movement/battlefield_coordinate_space.gd` (`RefCounted`, static/pure functions) | Aturan geometri medan dan rumus integrasi adalah aturan dunia (*world rules*), bukan state milik satu monster. Memisahkannya menjaga `MonsterEntity` tetap ramping, mudah diuji terisolasi, dan menjadi single source of truth bagi MV1, MV2, MV3, dan MV6. |
| `world_pos_wu: Vector2` (Zone Anchor Unit Player) | **`PartyModel` & `DeploymentComposition`** *(disinkronkan saat `_init`, `set_tactical_zone`, & `set_zone`)* | Zone anchor WU otoritatif bagi defender tanpa memperkenalkan gerak prajurit individual atau mengubah perintah Phase 6D (§13.2B). |
| `_sim_accumulator`, `_fixed_step_index`, `_combat_substep_counter`, `_realtime_input_clamped_seconds`, `_realtime_catchup_dropped_seconds`, `SIM_HZ = 10`, `SIM_DT = 0.1` | **`GameCoordinator`** *(+ penyesuaian frame pump di `GameController`)* | Clock battle dan pemisahan jalur deterministik vs real-time pump adalah tanggung jawab application coordinator, bukan tanggung jawab domain entity. |

> [!NOTE]
> **Kontrak Clone & Serialisasi M1 (`monster_entity.gd:1430-1580`)**:
> - `_copy_fields_to()` (`clone()` & `clone_with_ownership_transfer()`) **wajib** menyalin seluruh field MV1 baru (`world_pos`, `prev_world_pos`, `velocity`, `move_speed_wu`, `_arrival_delay_fixed_steps`, `arrival_delay_seconds`).
> - `to_dictionary()` menyertakan primitif datar (`world_pos_x`, `world_pos_y`, `prev_world_pos_x`, `prev_world_pos_y`, `velocity_x`, `velocity_y`, `move_speed_wu`, `arrival_delay_seconds`).
> - `validate_dictionary()` & `from_dictionary_validated()`: field MV1 baru bersifat **opsional** apabila tidak ada pada Dictionary legacy M1 (diturunkan deterministik dari `lane`/`tactical_zone`/`approach_distance`/`move_speed_ticks`/`arrival_delay_ticks`), **namun divalidasi secara ketat bila ada** (menolak tipe non-numerik, `NaN`, `INF`, koordinat di luar `[0, 36] × [0, 28]`, `move_speed_wu <= 0`, atau `arrival_delay_seconds < 0` tanpa sanitasi diam-diam).
> - **Field yang SENGAJA TIDAK ditambahkan di MV1**: `target_selection_epoch`, `excluded_retreat_target_id`, `excluded_retreat_epoch`, radius/buffer collision, dan referensi path/waypoint **tidak ditambahkan** pada MV1.

#### 13.2B Sinkronisasi Posisi Dunia Unit Player (`PartyModel` & `DeploymentComposition`)
Audit sumber (`scripts/domain/model/party_model.gd:24-25, 91-114`, `scripts/domain/model/deployment_composition.gd:28-29, 116-125`, `scripts/application/coordinators/game_coordinator.gd:2590-2635, 4183-4215`):
1. **Kepemilikan Otoritatif `tactical_zone`**:
   - **`PartyModel` (`party_1`)** adalah satu-satunya pemilik otoritatif `tactical_zone` (`1..6`) bagi seluruh Hero yang tergabung dalam Party 1 (`HeroModel` tidak memiliki zona tempur independen).
   - **`DeploymentComposition`** adalah satu-satunya pemilik otoritatif `tactical_zone` (`1..6`) bagi setiap regu Soldier (`composition_id`).
2. **Sifat Koordinat `world_pos_wu` di MV1 (Anchor Zona, BUKAN Posisi Fisik Individual)**:
   - Di MV1, `world_pos_wu: Vector2` adalah **anchor geometris zona taktis** (`BattlefieldCoordinateSpace.zone_center_wu(tactical_zone)` — §4.3), **bukan** posisi fisik gerak independen per prajurit atau hero. Tidak ada gerak prajurit individual atau mekanik gameplay baru.
3. **Inisialisasi & Pembaruan Saat Command Phase 6**:
   - Diinisialisasi di `_init()` via `zone_center_wu(tactical_zone)` dan diperbarui otomatis di dalam `set_tactical_zone()` dan `set_zone()`.
   - Seluruh perintah Phase 6D (`ADVANCE`, `MOVE`, `HOLD_POSITION`, `RETREAT`, `PROTECT`, `FOCUS_TARGET`, `FOLLOW`) tetap bekerja persis seperti sebelumnya tanpa perubahan perilaku gameplay di MV1; setiap perubahan zona otomatis menyinkronkan `world_pos_wu`.
4. **Representasi Multi-Hero & Multi-Squad di Zona Sama**:
   - Seluruh Hero dalam Party 1 berbagi anchor `party_1.world_pos_wu`; beberapa regu `DeploymentComposition` yang menempati `tactical_zone` sama berbagi anchor `zone_center_wu(tz)` pada MV1 (sub-slot visual tetap murni tanggung jawab layer presentasi Camera B).
5. **Detached Primitive Snapshot**:
   - `PartyModel.to_dictionary()` dan `DeploymentComposition.to_dictionary()` mengekspos primitif datar `world_pos_x: float` dan `world_pos_y: float` ke `GameStateSnapshot.battle_party_data` & `battle_deployments_data` (tanpa referensi objek mutable dan **tidak pernah** ditampilkan sebagai angka WU di UI pemain normal).

### 13.3 Kandidat File yang Akan Disentuh pada MV1 *(BELUM DIMODIFIKASI)*
1. **Baru**: `scripts/domain/movement/battlefield_coordinate_space.gd` — definisi batas `36 × 28 WU`, konstanta `SIM_HZ = 10` / `SIM_DT = 0.1`, pemetaan `speed → move_speed_wu`, `derive_lane()`, `derive_tactical_zone()`, `clamp_world_pos()`, `zone_center_wu()`, dan helper integrasi kinematik murni.
2. **Modifikasi Terbatas**: `scripts/domain/model/monster_entity.gd` — menambah `world_pos`, `prev_world_pos`, `velocity`, `move_speed_wu`, `arrival_delay_seconds`, method `set_world_position_wu()` / `sync_derived_spatial_classification()`, serta dukungan opsional backward-compatible pada `to_dictionary()` / `from_dictionary_validated()` dan `clone()`.
3. **Modifikasi Terbatas**: `scripts/domain/model/individual_spawn_manifest.gd` — menghitung koordinat spawn deterministik `world_pos` dalam sabuk utara `OUTER_FIELD` **`y ∈ [0.5, 4.0] WU`** (`APPROVED Option A`) dan `x` di dalam kolom lane awal dengan margin tepi `0.5 WU` menggunakan `_make_local_rng()` yang sudah ada, sekaligus mengisi `prev_world_pos = world_pos` (berlaku untuk seluruh monster reguler dan delayed Boss `Dullahan`).
4. **Modifikasi Terbatas**: `scripts/domain/model/party_model.gd` & `scripts/domain/model/deployment_composition.gd` — menambah `world_pos_wu: Vector2` yang otomatis tersinkron ke `zone_center_wu(tactical_zone)`.
5. **Modifikasi Terbatas**: `scripts/simulation/combat_engine.gd` — mengganti lompatan zona diskret pada jalur individual M3 menjadi langkah gerak kontinu `SIM_DT = 0.1 s` (tetap mempertahankan aturan targeting lane saat ini hingga MV3, serta mempertahankan seluruh combat/Option A/Wall-only HP/trait/reward).
6. **Modifikasi Terbatas**: `scripts/application/coordinators/game_coordinator.gd` & `scripts/presentation/controllers/game_controller.gd` — menambahkan konstanta `SIM_HZ = 10` / `SIM_DT = 0.1`, akumulator fixed timestep, dan `sim_alpha` pada snapshot tanpa memecahkan kontrak `step_simulation()` existing.
7. **Modifikasi Terbatas**: `scripts/domain/state/game_state_snapshot.gd` — menambah field internal detached `sim_alpha`, `world_pos_x`, `world_pos_y`, `prev_world_pos_x`, `prev_world_pos_y` pada record `monster_entities_data` (tetap batas `≤ 512`, tetap **tidak** ditampilkan sebagai angka WU di UI player).
8. **Test Baru**: `tests/test_mv1_wu_continuous_movement.gd`.

### 13.4 State Transitions & Update Order dalam Fixed Timestep (`SIM_DT = 0.1 s`)

**State Transition `MonsterEntity` pada MV1**:
```text
PENDING_BOSS ──(remaining_threat <= 50% initial TB)──► ACTIVE (y dalam OUTER_FIELD)
QUEUED       ──(arrival_delay_seconds <= 0.0)────────► MOVE_ADVANCING (OUTER_FIELD, tz=0)
MOVE_ADVANCING ──(melintas y=12.0 kontinu)───────────► MOVE_ADVANCING (FRONT, tz=1..3)
MOVE_ADVANCING ──(kontak defender / jarak serang)────► MOVE_HOLDING / COMBAT_ENGAGED
MOVE_ADVANCING ──(melintas y=20.0 kontinu)───────────► MOVE_ADVANCING (REAR, tz=4..6)
MOVE_ADVANCING ──(mencapai y=28.0 - attack_range_wu)─► MOVE_AT_WALL / COMBAT_ATTACKING_WALL
ANY ALIVE      ──(current_hp <= 0 & no resurrect)────► DEAD (reward_settled 1x)
```

**Urutan Update Deterministik per Fixed Tick (`SIM_DT = 0.1 s`, `10 Hz`)**:
1. **Snapshot Posisi Sebelumnya**: Untuk semua monster hidup, set `prev_world_pos = world_pos`.
2. **Arrival Queue Countdown (§13.4B)**: Untuk monster `QUEUED` (`_arrival_delay_fixed_steps > 0`), kurangi `_arrival_delay_fixed_steps -= 1` dan sinkronkan `arrival_delay_seconds` / `arrival_delay_ticks`; tetap `continue` (belum bergerak pada step ketika hitungan mencapai `0`, mulai bergerak pada step berikutnya — 100% paritas `combat_engine.gd:1892-1897`).
3. **Legacy Target Resolution & WU Destination Mapping (§13.4A)**: Evaluasi target legacy `_resolve_lane_target_info()` dan petakan ke destinasi `Vector2` WU.
4. **Continuous Movement Integration (`10 Hz`, §13.4A)**:
   - Jika tidak ter-engage di zona ber-defender dan belum di kontak Wall: hitung vektor linear langsung `dir = (dest_wu - world_pos).normalized()`, `step = minf(move_speed_wu * SIM_DT, maxf(0.0, dist - stop_dist_wu))`, perbarui `world_pos`, clamp ke `[0.0, 36.0] × [0.0, 28.0]`, perbarui `velocity`, dan panggil `sync_derived_spatial_classification()`.
5. **Combat, Trait, Delayed Boss & Victory/Game Over Resolution (`1.0 s` Cadence Parity Bridge — §13.4C)**:
   - Dieksekusi tepat ketika `_fixed_step_index % SIM_HZ == 0` (pertama kali pada `_fixed_step_index == 10` = `t = 1.0 s`, lalu `20, 30, ...`), **SETELAH** langkah movement pada tick tersebut, dan menaikkan `_battle_tick += 1`.
6. **Snapshot Refresh**: Perbarui detached snapshot (`≤ 512` display cap + full-population summary + `sim_alpha`).

#### 13.4A Destinasi & Arah Gerak Kontinu MV1 (Sebelum Pathfinding MV2 & Global Targeting MV3)
Audit sumber (`scripts/simulation/combat_engine.gd:1650-1729`): `_resolve_lane_target_info()` mengembalikan `{target_kind, target_id, tactical_zone}` pada lane monster saat ini (`SOLDIER` → `composition_id`, `HERO` → `hero_id`, atau `WALL`).
- **Terjemahan Target Legacy → Destinasi WU Eksak**:
  1. `target_kind == "SOLDIER"`: cari `DeploymentComposition` hidup (`composition_id == target_id`, `count > 0`) → `dest_wu = dep.world_pos_wu` (`zone_center_wu(dep.tactical_zone)`).
  2. `target_kind == "HERO"`: ambil `PartyModel` (`party_1`) → `dest_wu = party_1.world_pos_wu` (`zone_center_wu(party_1.tactical_zone)`).
  3. `target_kind == "WALL"` *(sebelum multi-cell reverse Dijkstra MV2 ada)*: destinasi langsung lurus ke selatan pada garis Wall **`dest_wu = Vector2(clampf(ent.world_pos.x, 0.0, 36.0), 28.0)`** — menjaga prinsip whole-Wall tanpa menumpuk semua monster ke `(18.0, 28.0)` dan tanpa memerlukan pathfinding MV2.
- **Aturan Vektor Gerak & Anti-Overshoot**:
  - Gerak menggunakan **vektor linear langsung** `to_dest = dest_wu - ent.world_pos`, `dist = to_dest.length()`.
  - **Stop / Arrival Distance**:
    - Untuk target `SOLDIER`/`HERO`: monster berhenti (`velocity = Vector2.ZERO`, `MOVE_HOLDING`, `COMBAT_ENGAGED`) segera setelah `ent.tactical_zone == target_tz` (mempertahankan paritas engagement zona M3) **atau** `dist <= ENGAGE_STOP_RADIUS_WU` (`0.50 WU`).
    - Untuk target `WALL`: monster berhenti (`velocity = Vector2.ZERO`, `MOVE_AT_WALL`, `COMBAT_ATTACKING_WALL`, `at_wall = true`) saat `28.0 - ent.world_pos.y <= WALL_CONTACT_RANGE_WU` (`0.50 WU` kandidat melee, data-driven).
  - **Zero Overshoot**: `step_dist = minf(ent.move_speed_wu * SIM_DT, maxf(0.0, dist - stop_dist_wu))` sehingga monster **tidak pernah** melampaui destinasi atau `y > 28.0`.
- **Pelestarian Free 2D Movement & Batasan Jujur MV1**:
  - Integrator kinematik MV1 **tidak pernah** mengunci `world_pos.x` pada kolom lane; apabila suatu destinasi berada di kolom lane berbeda (mis. pada unit test MV1 cross-lane atau saat defender target berpindah zona sebelum re-eval), monster bergerak mulus secara diagonal melintasi batas `x = 12.0` / `24.0` dan otomatis memperbarui `lane` & `tactical_zone` turunan tanpa teleport.
  - *Batasan jujur MV1*: Selama gameplay default MV1 masih menggunakan `_resolve_lane_target_info()` (sebelum MV3), destinasi target legacy berasal dari lane monster saat ini sehingga monster default akan bergerak terutama Utara→Selatan menuju defender di lane-nya atau lurus ke Wall `y = 28.0`.
- **Perubahan Zona Target & Invalidation**: Karena target legacy dievaluasi ulang tiap fixed step di MV1, saat target mati atau berpindah keluar dari lane, destinasi langsung berpindah ke target legacy berikutnya atau ke `Vector2(world_pos.x, 28.0)` (Wall) pada fixed step yang sama tanpa crash atau stuck.

#### 13.4B Semantik Arrival Delay (Bukti Sumber Kode)
Audit sumber (`game_coordinator.gd:108` `BASE_TICK_DURATION = 1.0`, `game_coordinator.gd:3089-3102`, `wave_generator.gd:353-367`, `monster_entity.gd:802-824`, `combat_engine.gd:1892-1897`):
- **Semantik Asli Terverifikasi**: 1 tick simulasi lama **benar-benar sama dengan `1.0` detik simulasi** (`BASE_TICK_DURATION = 1.0`). Pada `combat_engine.gd:1892-1897`, ketika `tactical_zone == 0` dan `arrival_delay_ticks > 0`, kode melakukan `arrival_delay_ticks -= 1`, menyetel `MOVE_QUEUED`, lalu **`continue`** (monster **tidak** bergerak pada tick di mana hitungan turun ke `0`, melainkan mulai bergerak pada **tick berikutnya**).
- **Representasi Baru Berbasis Fixed Step & Detik (Zero Drift Float)**:
  - Backing integer: `_arrival_delay_fixed_steps: int = maxi(0, p_arrival_delay_ticks) * SIM_HZ` (`1` legacy tick = tepat `10` fixed step = `1.0 s`).
  - `arrival_delay_seconds = float(_arrival_delay_fixed_steps) * SIM_DT`.
  - Property `arrival_delay_ticks`: getter `ceili(float(_arrival_delay_fixed_steps) / float(SIM_HZ))`, setter `_arrival_delay_fixed_steps = maxi(0, value) * SIM_HZ` — 100% kompatibel terhadap kode/test lama (`test_m4a:323,478,497`).
- **Aturan Aktivasi Eksak**:
  - `arrival_delay_ticks == 0` → `MOVE_ADVANCING` langsung pada **Step 1 (`t = 0.1 s`)** (paritas legacy Tick 1).
  - `arrival_delay_ticks == 1` (`10` fixed steps) → menunggu pada **Step 1..10 (`t = 0.1..1.0 s`)** dengan `continue` (tidak bergerak pada Step 10 ketika `_arrival_delay_fixed_steps` menyentuh `0`), lalu mulai langkah gerak pertamanya pada **Step 11 (`t = 1.1 s`)** — 100% paritas legacy Tick 2!
- **Delayed Boss (`combat_engine.gd:2187-2211`)**: Pemicu tetap dievaluasi pasca-combat ketika `remaining_threat <= initial_tb * 0.50` (tepat 1×/battle); Boss diaktifkan dengan `arrival_delay_ticks = 0` (`_arrival_delay_fixed_steps = 0`), `tactical_zone = 0`, `at_wall = false`, `MOVE_ADVANCING`, pada koordinat spawn yang disetujui **`y ∈ [0.5, 4.0] WU`** di kolom `boss_lane` (margin `0.5 WU`), dan mulai bergerak pada fixed step berikutnya.

#### 13.4C Paritas Cadence Combat M3 (`10:1` Movement-to-Combat Bridge)
Audit sumber (`combat_engine.gd:1846-2220`):
- **Tick Resolusi Combat Pertama**: **`_fixed_step_index == 10`** (`t = 1.0 s`), dan selanjutnya pada setiap kelipatan `_fixed_step_index % 10 == 0` (`20, 30, ...`), setara tepat dengan legacy `battle_tick = 1, 2, 3, ...`.
- **Urutan Eksekusi pada Tick Combat**: **Movement berjalan LEBIH DAHULU** (memperbarui `world_pos`, `lane`, `tactical_zone`, `at_wall`), **KEMUDIAN** resolusi combat M3 dieksekusi persis seperti `combat_engine.gd:1971-2220` (`zone_buckets[1..6]`, `dedup_aura_sources`, serangan Option A defender, tekanan monster, Blood Drain, Soldier casualties, Hero danger, Wall damage capped `min(raw, wall_hp_before)`, delayed Boss trigger, Victory/Game Over).
- **Monster yang Baru Engage di Tengah Detik**: Jika monster memasuki zona ber-defender atau kontak Wall pada Step 4 (`t = 0.4 s`), ia langsung berhenti (`MOVE_HOLDING` / `MOVE_AT_WALL`, `velocity = ZERO`) pada Step 4 dan **menunggu batas 1 detik berikutnya (Step 10, `t = 1.0 s`)** untuk mengeksekusi ronde serangannya — identik dengan cadence 1 Hz lama tanpa burst serangan prematur.
- **Target Masuk/Keluar Jangkauan Antar Batas 1 Detik**: Jika defender keluar zona pada Step 6, monster di zona itu langsung melanjutkan maju pada Step 6..10 dan tidak bertarung dengannya pada Step 10; jika defender masuk zona pada Step 7, monster di zona itu langsung berhenti pada Step 7 dan bertarung pada Step 10.
- **Pelestarian Penuh Mekanik M3**: Formula damage, Option A (excess damage discarded), Wall-only HP + capped overkill, Blood Drain, Resurrection (Skeleton Knight & Dullahan), Goblin Warlord aura, Phase 2, dan reward settlement 1× **tidak diubah sebaris pun**.
- **Spesifikasi Uji Paritas `1 Hz` vs `10 Hz`**: Dengan menonaktifkan perpindahan zona (monster & defender ditempatkan di zona yang sama pada `t = 0`), jalankan `N` detik simulasi (`N` legacy `1 Hz` ticks vs `10 × N` MV1 `10 Hz` fixed steps, mis. `N = 5` dan `N = 10` detik) → total damage defender, discarded excess Option A, Wall damage, Blood Drain heal, casualties, Resurrection, dan reward **wajib 100% identik**!

### 13.5 Deterministic Spawn Initialization & Derived Spatial Classification (MV1)

#### 13.5A Spawn Initialization (`APPROVED Option A`)
- Pada `IndividualSpawnManifest`:
  - Rentang spawn resmi (**`APPROVED BY DEVELOPER — 15 DECEMBER 2026`**, §2.7):
    - `SPAWN_Y_MIN_WU = 0.5`, `SPAWN_Y_MAX_WU = 4.0` *(selalu di dalam sabuk utara `OUTER_FIELD`, `tactical_zone == 0`)*.
    - Rentang `x` dalam kolom lane awal dengan margin tepi `0.5 WU`: `LEFT: [0.5, 11.5]`, `CENTER: [12.5, 23.5]`, `RIGHT: [24.5, 35.5]`.
  - Untuk setiap entitas reguler (Basic & Elite):
    - `spawn_x = snappedf(pos_rng.randf_range(col_min_x, col_max_x), 0.01)`
    - `spawn_y = snappedf(pos_rng.randf_range(0.5, 4.0), 0.01)`
  - `ent.set_world_position_wu(Vector2(spawn_x, spawn_y), true)` *(sekaligus menyetel `prev_world_pos = world_pos` dan menyinkronkan klasifikasi turunan)*.
  - Untuk delayed Boss (`Dullahan`): spawn deterministik di dalam wilayah spawn yang sama (`y ∈ [0.5, 4.0] WU`, `x` di dalam kolom `boss_lane` dengan margin tepi `0.5 WU`) saat threshold `≤ 50%` terpenuhi.
- Pada runtime yang sama, seed yang identik selalu menghasilkan himpunan koordinat `(x, y)` identik hingga perseratusan WU (`0.01 WU`).

#### 13.5B Aturan Batas Eksak Klasifikasi Spasial Turunan (`x ∈ {0, 12, 24, 36}`, `y ∈ {0, 12, 20, 28}`)
| Koordinat Uji | `derive_lane(x)` | `derive_tactical_zone(pos)` | Klasifikasi & Semantik Eksak |
| :--- | :---: | :---: | :--- |
| `x = 0.0`, `y = 0.0` | `LEFT` | `0` (`OUTER_FIELD`) | Batas barat-utara medan; `approach_distance = 2`, `at_wall = false`. |
| `x = 12.0`, `y = 12.0` | `CENTER` | `2` (`FRONT-C`) | Batas half-open `[12.0, 24.0)` & `[12.0, 20.0)` → milik `CENTER` & `FRONT-C`; `approach_distance = 0`. |
| `x = 24.0`, `y = 20.0` | `RIGHT` | `6` (`REAR-R`) | Batas half-open `[24.0, 36.0]` & `[20.0, 28.0]` → milik `RIGHT` & `REAR-R`; `approach_distance = 0`. |
| `x = 36.0`, `y = 28.0` | `RIGHT` | `6` (`REAR-R`) | Batas timur-selatan tepat di garis kontak Wall; `tactical_zone` tetap `6` (Wall terpisah dari 6 zona!), `at_wall = true` bila tidak ter-engage defender. |

- **Semantik `at_wall`**: `true` hanya apabila `world_pos.y >= 28.0 - WALL_CONTACT_RANGE_WU` (`tactical_zone ∈ {4, 5, 6}`) dan monster tidak sedang ter-engage defender di zona tersebut. **Wall tetap objek pertahanan terpisah di luar 6 zona taktis.**
- **Sinkronisasi Field Legacy (Kompatibilitas `test_m1:365` & `test_m2:605-615`)**:
  - `approach_distance`: jika `y < 4.0` → `2`; `4.0 <= y < 8.0` → `1`; `y >= 8.0` → `0`.
  - `position_in_lane`: `clampf(world_pos.y / 12.0, 0.0, 1.0)` saat di `OUTER_FIELD` (atau `clampf(world_pos.y / 28.0, 0.0, 1.0)` progres keseluruhan — **selalu dijaga dalam `[0.0, 1.0]`** agar lolos validator `test_m2:614-615`!).
  - `lateral_offset`: `clampf((world_pos.x - lane_center_x) * (44.0 / 6.0), -44.0, 44.0)` — **selalu dijaga dalam `[-44.0, +44.0]`** agar lolos `LANE_CORRIDOR_HALF_WIDTH = 44.0` di `test_m2:605-606`!
  - Pada `_reset_runtime_state()` (konstruksi mentah sebelum spawn manifest), `position_in_lane = 0.0` & `lateral_offset = 0.0` dipertahankan agar `test_m1:365` tetap PASS.
- **Koordinat Tidak Valid (`NaN`, `INF`, di luar batas)**: `set_world_position_wu()` **menolak** `is_nan` / `is_inf` (`return false`, state sebelumnya tidak berubah); `validate_dictionary()` menolak dengan error eksplisit `INVALID_WORLD_POS` tanpa sanitasi diam-diam.

### 13.6 MV1 Test Specification (`tests/test_mv1_wu_continuous_movement.gd` — `SPECIFIED ONLY / NOT YET IMPLEMENTED`)
1. **Coordinate Bounds, Clamping & Invalid Coordinate Rejection**: Uji batas `36 × 28 WU`, tepi `0.0 / 36.0 / 28.0`, dan penolakan ketat `NaN`/`INF` tanpa memutasi state valid.
2. **Exact Boundary Spatial Classification (`0 / 12 / 20 / 24 / 28 / 36`)**: Uji seluruh batas `x ∈ {0, 11.99, 12.0, 23.99, 24.0, 36.0}` & `y ∈ {0, 11.99, 12.0, 19.99, 20.0, 28.0}` → `lane`, `tactical_zone` (`0..6`), `approach_distance`, `at_wall`, `position_in_lane ∈ [0, 1]`, `lateral_offset ∈ [-44, +44]`, dan Wall terpisah dari 6 zona.
3. **Movement Destination Mapping & Target Invalidation**: Uji terjemahan target legacy (`SOLDIER` → `dep.world_pos_wu`, `HERO` → `party_1.world_pos_wu`, `WALL` → `(x, 28.0)`), anti-overshoot `step <= dist - stop_dist`, dan pergantian destinasi mulus saat target mati atau pindah keluar lane.
4. **Cross-Lane Continuous Movement Without Teleport**: Uji monster bergerak diagonal melintasi `x = 12.0` & `x = 24.0` dan vertikal melintasi `y = 12.0` & `y = 20.0` pada `SIM_DT = 0.1 s`; verifikasi setiap fixed step `delta_pos <= move_speed_wu * 0.1 + 1e-5` dan `lane`/`tactical_zone` terbarui otomatis tanpa lompatan koordinat.
5. **Spawn Initialization (`y ∈ [0.5, 4.0]`) & Arrival Delay Timing**: Verifikasi seluruh monster reguler & delayed Boss spawn di `y ∈ [0.5, 4.0]` + margin `x = 0.5 WU`; verifikasi `arrival_delay_ticks = 0` aktif pada Step 1, `arrival_delay_ticks = 1` menunggu tepat Steps 1..10 (`continue`) dan bergerak mulai Step 11, serta setter langsung `ent.arrival_delay_ticks = 5` tersinkron penuh dengan `_arrival_delay_fixed_steps`.
6. **10 Hz Stability & Speed Tier Calibration Verification**: Uji seluruh 5 tier katalog (`Bat/Bloodwing 3.6`, `Goblin/Warlord 3.0`, `Skeleton/Knight/Orc Berserker/Dullahan 2.2`, `Orc 1.8`, `Golem/Crystal Golem 1.2`) dari spawn ke Wall; verifikasi zero tunneling melewati `y = 28.0` dan catat waktu tempuh terukur.
7. **Combat Cadence Parity (`1 Hz` Legacy vs `10 Hz` MV1)**: Uji pada durasi simulasi sama (`5 s` & `10 s` dengan unit pada zona sama): combat berjalan tepat pada Step `10, 20, ...` (setelah movement), menghasilkan damage Option A, Wall damage, Blood Drain, Resurrection, aura, dan reward **100% identik** dengan 1 Hz lama; monster baru engage di Step 4 menunggu Step 10.
8. **Equal Fixed-Step Determinism & Backward-Compatible Clock API**:
   - Uji `advance_fixed_simulation_time()` (`2 × 0.5 s` vs `1 × 1.0 s` vs `10 × step_fixed_simulation_tick()`) dengan `0` waktu terbuang → hasil same-runtime identik.
   - Uji backward-compatible `advance_simulation_time(1.0)` mengembalikan `1` (`1x`), `2` (`2x`), `4` (`4x`) & memperbarui `get_battle_tick()` identik dengan `test_m3:661-680` dan `test_phase6b:325-536`.
9. **Real-Time Frame Pump Backlog & Pause Behavior**: Uji `pump_realtime_frame(2.0)` pada `1x` (`2` step, `1.75 s` input clamp, `0` backlog drop), `2x` (`4` step, `0.10 s` carry, `0` backlog drop), dan `4x` (`4` step, `0.40 s` cap, `0.20 s` backlog drop logged); uji Pause membekukan `_sim_accumulator` & `sim_alpha`; verifikasi `sim_alpha` tidak pernah memengaruhi hasil simulasi.
10. **Player Party & Deployment Anchor Synchronization**: Uji `PartyModel` & `DeploymentComposition` menginisialisasi `world_pos_wu = zone_center_wu(tz)`, menyinkronkan saat `MOVE`/`ADVANCE`/`RETREAT`, berbagi anchor saat beberapa unit di zona sama, dan mengekspos primitif datar `world_pos_x/y` di snapshot tanpa angka WU di UI player.
11. **Clone, Strict Serialization & M1–M4A Regression Protection**:
    - Uji `clone()`, `clone_with_ownership_transfer()`, `to_dictionary()`, dan `from_dictionary_validated()` untuk field MV1 baru (opsional pada legacy dict, validasi ketat pada nilai tidak valid).
    - Seluruh M1 (`36/36`), M2 (`15/15`), M3 (`38/38`), M4A (`20/20`, `≤ 512`, exact `entity_id`, 6 zona, Wall-only, zero WU di UI player), Full Regression `44/44` suites, & Smoke Playtest wajib PASS (`0 FAILED`, `0 LEAKS`).

### 13.7 Rollback Boundary, Acceptance Criteria & Updated Difficulty Estimate
- **Rollback Boundary**: Seluruh perubahan MV1 diisolasi dalam **1 commit atomik MV1** (tanpa menyentuh save/load, ekonomi, aset visual, collision `C1–C6`, atau scene final) sehingga dapat di-revert bersih ke baseline M4A (`9627e4f`).
- **Acceptance Criteria MV1**:
  1. Seluruh **11 kelompok test** di `tests/test_mv1_wu_continuous_movement.gd` PASS (`0 FAILED`, `0 LEAKS`).
  2. Seluruh kriteria stabilitas `10 Hz` (§6.4 #5), dual-clock backward compatibility (§11.1), dan paritas combat `10:1` (§13.4C) terpenuhi.
  3. Seluruh kontrak M1–M4A, Wall-only HP, Option A, dan Phase 1–8 regression + Smoke Playtest tetap PASS (`0 FAILED`, `0 LEAKS`). *(Catatan audit: test Phase 6/8/M3 yang secara implisit mengharapkan Goblin mencapai Wall dalam tepat 4 detik akan dicatat transparan bila terdampak oleh candidate speed pacing §6.1.)*
  4. Manual verification di Godot Editor memastikan 6 zona pada Debug UI memperlihatkan transisi kontinu tanpa teleport, tanpa angka WU di UI player normal, dan tanpa regresi pause/`1x`/`2x`/`4x`.
- **Estimasi Kesulitan MV1 (Diperbarui Pasca-Audit)**: **`6 / 10`** *(naik dari `5 / 10` karena kebutuhan menjaga backward compatibility penuh antara `_fixed_step_index` `10 Hz` vs `advance_simulation_time()` / `_battle_tick` `1 Hz` pada `test_m3` & `test_phase6b`, sinkronisasi property `arrival_delay_ticks` pada `test_m4a`, jembatan cadence combat `10:1`, dan audit pacing terhadap test lama)*.

---

## 14. MV1–MV6 Staging and Dependencies

### 14.1 Urutan Resmi (`S1` — LOCKED 15 December 2026)

| Tahap | Nama & Ruang Lingkup Inti | Prasyarat Wajib | Batas Scope Keras | Estimasi Kesulitan |
| :---: | :--- | :--- | :--- | :---: |
| **MV1** | **WU Coordinate & Continuous 2D Movement Foundation (`36×28 WU`, `10 Hz`, Dual-Clock Parity)** | Approval developer atas Dokumen ini & Spesifikasi MV1 (§13) | **TIDAK** membuat pathfinding global, **TIDAK** mengubah targeting ke global, **TIDAK** membuat R4 Retreat, **TIDAK** bergantung collision `C1–C6` bila `C5 = MV2` | `6 / 10` |
| **MV2** | **Pure-Domain Navigation & Pathfinding Service (`NavigationMap2D`, `NavigationService`, Reverse Flow Fields `36×28 @ 1.0 WU` + Benchmark Skala 3.700)** | MV1 `Automated PASS` + `Manual PASS` + `Developer Approved` | Standalone pure-domain + benchmark `10 Hz` vs `20 Hz` & `1.0 WU` vs `0.5 WU`; belum mengubah aturan targeting di `CombatEngine` | `7 / 10` |
| **MV3** | **Global Path-Distance Target Selection & Seeded Tie-Break (`Player > Wall` dalam `0.05 WU`, No Aggro Limit, Retention)** | MV1 + MV2 `DEVELOPER APPROVED` + persetujuan rekonsiliasi test fixed-lane lama (§17.1.B D7) | Mengganti targeting lane-locked di `CombatEngine` ke global path distance + seeded tie-break; Option A & Wall-only HP utuh | `7 / 10` |
| **MV4** | **Retreat Disengagement `R4` (`State-Based Retreat Exclusion + retreat_epoch`)** | MV3 `DEVELOPER APPROVED` + keputusan developer atas definisi *"Retreat selesai"* (§17.1.B D1) | Mengimplementasikan reset target scoped, `is_retreating` + `retreat_epoch`, dan seluruh 7 skenario test §10.3 | `5 / 10` |
| **M4B / MV5** | **Late-Game Scaling & Allocation Optimization pada Engine Movement Final** | MV4 `Developer Approved` + fresh reproducible pre-M4B baseline pada engine movement final | Flyweight static metadata, partisi `active/queued/dead`, staggered retarget scheduling, dirty-section snapshot, benchmark `100..3.700` | `7 / 10` |
| **M4C** | **Legacy Compatibility Audit & Safe Cleanup** | M4B/MV5 `Developer Approved` | Hanya pembersihan Kategori D (lazy on-demand `enemy_groups_data` adapter); Kategori E (`EnemyGroup` dll.) tetap utuh | `4 / 10` |
| **M5** | **Real-Device Runtime Profiling & Visual Integration Readiness** | M4C `Developer Approved` | Profiling nyata pada **Laptop 4 GB RAM (Celeron/Pentium)** & **Android** (`100..3.700` monster) | `6 / 10` |
| **MV6** | **Visual Sprite Movement & Frame-Rate Interpolation (`WU → Camera B Pixels`)** | M5 `Developer Approved` + gerbang visual **Phase 9C** dibuka developer | Layer presentasi murni (`prev_world_pos.lerp(world_pos, alpha)`); **Phase 9C tetap LOCKED** hingga saat itu | `6 / 10` |

### 14.2 Pemisahan 4 Status Verifikasi (Wajib Diterapkan di Semua Laporan)
Agar tidak pernah terjadi kerancuan status progres, setiap tahap dibedakan tegas dalam 4 status terpisah:
1. **`Design Document Approved`**: Dokumen spesifikasi & keputusan arsitektur telah disetujui developer *(belum ada kode yang ditulis)*.
2. **`Implementation Not Approved`**: Kode telah ditulis atau sedang dalam review, **belum** mendapat persetujuan penutupan dari developer.
3. **`Automated Tests Passed`**: Suite unit/integration/regression Godot headless telah dijalankan nyata dan lulus (`0 FAILED`, `0 LEAKS`).
4. **`Manual Godot Verification Passed`**: Developer telah memverifikasi secara langsung di Godot Editor dan memberikan persetujuan resmi (`Developer Approved`).

*(Status **M1, M2, M3, dan M4A** tetap **`Developer Approved`** dan tidak berubah. **Phase 9C** tetap **`LOCKED / NOT STARTED`**.)*

---

## 15. M4B Sequencing

- **Keputusan Resmi (`APPROVED BY DEVELOPER — 15 DECEMBER 2026`)**: **`S1 — MV1 → MV2 → MV3 → MV4 → M4B/MV5 → M4C → M5 → MV6`**.
- *(Opsi `S2` M4B-Lite sebelum MV1 dinyatakan **`REJECTED / SUPERSEDED BY S1`**.)*
- **Justifikasi Teknis S1**:
  1. Optimasi spatial partitioning lama (`zone_buckets[1..6]` per-lane) dan cache `lane_target_front`/`lane_target_rear` di `CombatEngine` akan segera dihapus saat gerak 2D bebas dan global path-distance targeting masuk di MV1–MV3. Mengoptimasinya lebih dulu merupakan pemborosan kerja (*throwaway optimization*).
  2. Fresh reproducible baseline sebelum M4B harus diukur pada **engine movement & pathfinding final** (MV4) agar dampak optimasi M4B benar-benar mencerminkan biaya riil di Wave 99 (`3.700` monster).
- **Analisis Optimasi Independen M4B *(Dokumentatif Saja — DILARANG Diimplementasikan Sekarang)***:
  - Komponen independen seperti *shared immutable static profile flyweight* (`monster_entity.gd`, proyeksi penghematan ~22–28 MB RAM Wave 99), partisi `active / queued / dead`, dan *dirty-section snapshot* tetap dicatat sebagai bahan kerja **M4B/MV5** (bukan dikerjakan sekarang).

---

## 16. Performance Assumptions and Benchmark Requirements

### 16.1 Batas Klaim Jujur (Fakta Terukur vs Asumsi Teoritis)
- **Fakta Terukur Historis (Desktop Headless ONLY — BUKAN Engine Movement Baru)**:
  - Rekam jejak M3 (`tests/test_m3_individual_combat_integration.gd::_test_22`, Godot v4.7.2 Windows, single-run 5-tick avg pada loop diskret lama): Wave 100 (`2.467` entitas) = `46.11–47.63 ms/tick`, delta static RAM `18.77 MB`; Wave 99 (`3.700` entitas) = `110.16–115.16 ms/tick`, delta static RAM `37.50 MB`.
- **Asumsi Teoritis yang BELUM Diukur (Wajib Di-Benchmark di MV2 & M4B/MV5)**:
  - Biaya milidetik aktual build 1× reverse Dijkstra field (`1.008` sel vs `4.032` sel) di GDScript 4.
  - Biaya milidetik aktual iterasi 3.700 monster kontinu + lookup flow field pada `10 Hz` vs eksperimen pembanding `20 Hz`.
  - Penghematan RAM aktual dari flyweight static metadata pada `M4B/MV5`.
  - **Belum ada bukti performa nyata** pada Laptop 4 GB RAM (Intel Celeron/Pentium) maupun perangkat Android low-end — keduanya **wajib** diverifikasi pada gerbang **M5**.

### 16.2 Matriks Benchmark Wajib (MV2, M4B/MV5, M5)

| Skenario Populasi | Jumlah Entitas | Metrik Wajib | Tahap & Lingkungan |
| :--- | :---: | :--- | :--- |
| Tier 1–4 Stress | `100 / 300 / 500 / 1.000` | Field rebuild ms, Movement tick avg & p99 ms, Target eval ms, Static RAM delta (MB), Leaks | MV2 & M4B/MV5 (Desktop Headless) → M5 (4 GB Laptop + Android) |
| Wave 100 (Skeleton + Dullahan) | `2.467` | Sama + perbandingan `1.0 WU` vs `0.5 WU` & eksperimen `10 Hz` vs `20 Hz` (MV2) | MV2 & M4B/MV5 (Desktop Headless) → M5 (4 GB Laptop + Android) |
| Wave 99 (Goblin Worst-Case) | `3.700` | Sama + mass retarget spike (`RETREAT` / unit mati) + snapshot ms | MV2 & M4B/MV5 (Desktop Headless) → M5 (4 GB Laptop + Android) |

---

## 17. Risks and Unresolved Decisions

> [!NOTE]
> **Keputusan yang Baru Saja Disetujui (`APPROVED BY DEVELOPER — 15 DECEMBER 2026`, Dipindahkan ke §2.7–§2.9)**:
> - **Monster Spawn Position**: **Option A (`y ∈ [0.5, 4.0] WU`, margin `x = 0.5 WU`, regular & delayed Boss)** → **`APPROVED`** (§2.7).
> - **Wall Navigation Goal**: **Option A (seluruh garis Wall valid `y = 28.0 WU`, Ground & Air terpisah, implementasi MV2, 1 Wall HP tunggal)** → **`APPROVED`** (§2.8).
> - **Monster Collision Requirement**: **Option B (physical collision/avoidance WAJIB aktif)** → **`APPROVED`** (§2.9); algoritma eksak tetap **`PENDING DEVELOPER APPROVAL`** (§17.1.A).

Seluruh item di bawah berstatus **`PENDING DEVELOPER APPROVAL`** dan **TIDAK BOLEH** dianggap sudah disetujui sebelum developer memberikan izin eksplisit.

### 17.1 Keputusan Desain & Gameplay yang Masih Terbuka — `PENDING DEVELOPER APPROVAL`

#### A. Tabel Keputusan Collision yang Masih Menunggu Persetujuan Developer — `PENDING DEVELOPER APPROVAL`
*(Kebutuhan tingkat tinggi **Physical Monster Collision Enabled** sudah **`APPROVED`** pada §2.9; keputusan algoritma, radius, kebijakan kerumunan ekstrem, domain, dan tahap implementasi berikut memerlukan persetujuan eksplisit developer sebelum implementasi)*:

| # | Keputusan Collision Terbuka | Opsi yang Dibandingkan | Rekomendasi Teknis (Diperbarui Pasca-Audit CCD §7.5) | Status |
| :-: | :--- | :--- | :--- | :---: |
| **C1** | **Algoritma Collision & Anti-Tunneling (§7.4.F & §7.5.B–F)** | (A) Discrete separation *(gagal swap-inversion & glancing miss)* vs (B) Full TOI queue *(stall di 3.700)* vs (D) Adaptive substeps *(`2–4×` grid rebuild)* vs **(E) Two-Tier Hybrid Swept Midpoint Spatial Hash + 1-Pass Segment TOI + 1-Pass Jacobi + Bounded Compression** | **Opsi (E) Hybrid Swept CCD Pipeline (§7.5.F)** — cegah tunneling 100% di Rezim Normal (`≤ CAP_EXACT`), `O(M)` aman di `3.700`, `~82–100 KB` reusable buffers (`0` alloc/tick) | `PENDING DEVELOPER APPROVAL` |
| **C2** | **Broad-Phase Swept & Kalibrasi Radius (§7.4.B, §7.4.D & §7.5.C)** | (A) Radius `0.35/0.45/0.65 WU` *(teoritis `1.570,10 WU²` seragam / `1.597,82 WU²` campuran > `1.008 WU²` di Wave 99; perlu `C_col = 2.0 WU` atau `5×5` utk swept)* vs **(B) Radius proporsional `0.22 / 0.30 / 0.45 WU` + Swept Midpoint Indexing (`3×3` @ `1.0 WU` reguler [`0.60+0.36=0.96 < 1.00`] + `5×5` Boss pass; gerak W1)** *(teoritis `620,35 WU²` [`61,5%`] seragam / `634,76 WU²` [`63,0%`] campuran di Wave 99)* | **Opsi (B) `0.22 / 0.30 / 0.45 WU` + Swept Midpoint Indexing + gerak linear W1** (`100%` broad-phase lengkap, zero multi-cell insertion) | `PENDING DEVELOPER APPROVAL` |
| **C3** | **Kebijakan Kerumunan Ekstrem (§7.4.G & §7.5.E)** | Hard non-overlap/anti-tunneling mutlak di sel ekstrem *(terbukti mustahil secara geometris di sabuk spawn `115,50 WU²` untuk `3.700` monster: `5,37×–5,50×` pada `r = 0.22`)* vs **Alternatif E1 (Two-Regime: Swept CCD Exact normal + Bounded Compression ekstrem)** + opsi komplementer **E2 (Staggered Arrival)** | **Two-Regime Policy (E1)** + tinjau apakah **E2** (staggered arrival) diperlukan | `PENDING DEVELOPER APPROVAL` |
| **C4** | **Domain Collision `GROUND` vs `AIR` (§7.4.E)** | (A) **Domain-Separated** (`GROUND↔GROUND` & `AIR↔AIR`; monster terbang melintas di atas darat) vs (B) Cross-Domain (semua monster ber-collision satu sama lain) | **Opsi (A) Domain-Separated** *(usulan teknis; belum terkunci di aturan Phase 8)* | `PENDING DEVELOPER APPROVAL` |
| **C5** | **Tahap Implementasi Collision + Swept CCD (§7.4.H & §7.5.G)** | (A) Di **MV1** bersama continuous movement vs (B) **Di MV2** bersama swept midpoint spatial grid, obstacle, whole-Wall goal, & benchmark `100..3.700` *(MV1 menyediakan `world_pos` & `prev_world_pos` bersih)* | **Opsi (B) — Implementasi di MV2** *(menjaga MV1 terfokus `6/10` & mencegah double-work saat obstacle/Wall MV2 masuk)* | `PENDING DEVELOPER APPROVAL` |
| **C6** | **Wall Attack Engagement Depth Saat Kompresi (Alternatif E3 — §7.5.E)** | (i) **Physical Front-Rank Only** *(hanya monster dalam `attack_range_wu` dari `y = 28.0` yang menyerang Wall — konsisten fisik dengan collision, tetapi mengubah puncak DPS Wave 99 ke Wall)* vs (ii) **Rear-Zone Combat Parity** *(monster di `REAR` row tetap mempertahankan paritas combat M3 saat terkompresi di belakang baris depan Wall)* | **Belum diputuskan — keputusan gameplay murni** *(wajib dipilih developer sebelum MV2/MV3; tidak boleh diputuskan sepihak oleh AI)* | `PENDING DEVELOPER APPROVAL` |

#### B. Keputusan Gameplay Terbuka Lainnya (MV2–MV4) — `PENDING DEVELOPER APPROVAL`

| # | Topik Audit | Pertanyaan Gameplay Terbuka | Kandidat / Rekomendasi | Status & Gerbang Wajib |
| :-: | :--- | :--- | :--- | :---: |
| **D1** | **Kondisi Pasti Unit Selesai `RETREAT`** *(Audit §10.2)* | Kode saat ini memindahkan unit instan dan **tidak pernah otomatis mengakhiri** `tactical_intent = "RETREAT"`. Kapan `unit.is_retreating` berubah menjadi `false`? Dan apakah `RETREAT` ditolak jika unit sudah di `REAR` row? | **Kandidat A (Rekomendasi)**: Gerak mundur kontinu menuju anchor `REAR`; berakhir otomatis saat tiba (`<= ARRIVAL_EPS_WU`) atau diberi perintah baru; ditolak jika sudah di `REAR`. **Kandidat B**: Hanya berakhir saat perintah baru. | `PENDING DEVELOPER APPROVAL` (Sebelum **MV4**) |
| **D2** | **Penanganan Target Mati / Tidak Valid** | Saat target unit player mati di tengah tick, apakah monster langsung mengevaluasi ulang pada tick yang sama (`0.1 s`) atau menunggu siklus periodic re-check? | **Rekomendasi**: Segera evaluasi ulang pada tick yang sama (invalidation event langsung). | `PENDING DEVELOPER APPROVAL` (Sebelum **MV3**) |
| **D3** | **Penanganan Path Sementara Tidak Tersedia (`INF`)** | Jika obstacle memblokir penuh jalur ke satu unit player (atau seluruh Wall), apa perilaku monster? | **Rekomendasi**: Abaikan unit player yang tak terjangkau & pilih target/Wall terjangkau berikutnya; jika seluruh Wall terblokir (dicegah validator peta) → berhenti aman (`MOVE_HOLDING`) tanpa crash/loop. | `PENDING DEVELOPER APPROVAL` (Sebelum **MV2 / MV3**) |
| **D4** | **Dynamic Obstacles** | Apakah Phase 9B memerlukan rintangan dinamis di tengah battle, atau cukup obstacle statis per peta dahulu? | **Rekomendasi**: Sediakan hook `map_revision` + bitmask overlay di MV2, tetapi tanpa mekanik barikade baru di Phase 9B (*no scope creep*). | `PENDING DEVELOPER APPROVAL` (Sebelum **MV2**) |
| **D5** | **Target Retention Saat Path Berubah** | Seberapa jauh lebih dekat (`RETARGET_HYSTERESIS_WU`, kandidat `0.25 WU`) dan seberapa sering (`N = 5` tick = `0.5 s`) monster boleh beralih ke unit player yang lebih dekat? | **Rekomendasi**: Pertahankan target lama kecuali kandidat baru lebih dekat melampaui hysteresis (`0.25 WU`) pada jadwal re-check berkala (`0.5 s`), atau saat invalid/Retreat. | `PENDING DEVELOPER APPROVAL` (Sebelum **MV3**) |
| **D6** | **Ground vs Air Navigation (`Bat` / `Bloodwing Bat`)** | Konfirmasi bahwa `MOVEMENT_AIR` terbang lurus melintasi rintangan darat namun tetap menarget & menyerang unit player darat maupun Wall sesuai aturan global path distance. | **Rekomendasi**: Ya — selaras dengan metadata `MOVEMENT_AIR` Phase 8B tanpa menambah mekanik anti-air baru. | `PENDING DEVELOPER APPROVAL` (Sebelum **MV2 / MV3**) |
| **D7** | **Rekonsiliasi Test Fixed-Lane Lama (`Phase 6E / 8B / M3`)** | Beberapa test lama menguji *"monster tidak boleh pindah lane"*. Konfirmasi rekonsiliasi assertion fixed-lane tersebut saat **MV3** dibuka tanpa melemahkan Option A, Wall-only HP, atau reward 1×. | **Rekomendasi**: Ya — daftar eksak test terdampak dilaporkan transparan sebelum MV3 dimulai. | `PENDING DEVELOPER APPROVAL` (Sebelum **MV3**) |

### 17.2 Keputusan Implementasi Teknis (Non-Gameplay / Kalibrasi Data-Driven)

| # | Parameter Teknis | Nilai Kandidat Awal | Cara Validasi |
| :-: | :--- | :--- | :--- |
| **T1** | `CELL_SIZE_WU` Grid Navigasi | `1.0 WU/sel` (`36 × 28 = 1.008` sel) | Di-benchmark vs `0.5 WU/sel` (`72 × 56`) di MV2 |
| **T2** | Pemetaan `move_speed_wu` (`1.2–3.6 WU/s`) | Tabel §6.1 (data-driven) | Diverifikasi pacing tempuh Approach → Wall di MV1 |
| **T3** | `MAX_FRAME_DELTA_SECONDS` & `MAX_STEPS_PER_FRAME` | `0.25 s` & `4` step/frame (live pump only) | Diuji stabilitas lag & `4x` pada MV1 & M5 |
| **T4** | Threshold Dirty Rebuild Flow Field Target Player | `>= 0.5 WU` perpindahan target | Diukur rasio cache hit & CPU rebuild di MV2 |
| **T5** | Interval Staggered Periodic Retarget | `N = 5` sim tick (`0.5 s`) | Diukur trade-off responsivitas vs CPU di MV3 / M4B |
| **T6** | Konversi `WU → Screen Pixels` & Ukuran Sprite | **Belum dikunci** (`32×32` vs `48×48`; Boss `64×64` vs `96×96`) | Divalidasi pada gerbang visual MV6 / Phase 9C |

---

## 18. Acceptance Criteria

Arsitektur Movement, Navigation, Pathfinding & Target Selection baru hanya dinyatakan **PASS** secara menyeluruh apabila seluruh kriteria berikut terpenuhi:
1. Seluruh koordinat, jarak, kecepatan, dan jangkauan simulasi menggunakan **World Unit (`WU`)** di ruang **`36.0 × 28.0 WU`**; tidak ada angka WU yang ditampilkan kepada pemain di UI normal; simulasi 100% independen dari piksel dan resolusi layar.
2. Seluruh monster reguler & delayed Boss `Dullahan` spawn secara deterministik dalam wilayah **`y ∈ [0.5, 4.0] WU`** + kolom lane awal dengan margin `0.5 WU` (`APPROVED Option A`).
3. Simulasi berjalan pada fixed timestep **`SIM_HZ = 10` (`SIM_DT = 0.1 s`)** dengan determinisme same-runtime / repeated-run penuh (terpisah dari real-time frame pump) dan lolos seluruh pengujian anti-tunneling, stabilitas, serta paritas cadence combat `10:1` (§6.4, §11.1–§11.2).
4. Monster bergerak 2D kontinu melintasi seluruh 6 zona taktis dan `OUTER_FIELD` tanpa teleport batas zona; `lane` dan `tactical_zone` terbarui otomatis sebagai klasifikasi turunan akurat; **physical monster-to-monster collision & anti-tunneling (CCD)** memenuhi kriteria terukur §7.4.G & §7.5.F.
5. Pemilihan target mengevaluasi seluruh Soldier/Hero hidup terjangkau lintas zona terhadap **seluruh garis Wall valid (`y = 28.0 WU`)** berdasarkan traversable path distance (tanpa batas jarak aggro; Ground & Air terpisah); unit player menang terhadap Wall dalam toleransi **`0.05 WU`**; seri antar unit player dipilih secara **seeded deterministic random** tanpa per-tick reroll.
6. `RETREAT` menerapkan **`R4 — State-Based Retreat Exclusion + retreat_epoch`** dan meloloskan seluruh 7 skenario pengujian §10.3.
7. Seluruh kontrak M1–M4A tetap 100% terjaga (`MonsterEntity` individual, Option A, Wall-only HP, batas tampilan 512 + full-population exact `entity_id` lookup, 6 zona taktis tanpa kartu Gate/Fortress, hidden-tab gating, reward 1×/kematian).
8. Benchmark otomatis pada `100 / 300 / 500 / 1.000 / 2.467 / 3.700` monster individual lolos tanpa degradasi tak terkendali (`0 LEAKS`), dan performa nyata pada **Laptop 4 GB RAM (Celeron/Pentium)** serta **Android** terverifikasi di gerbang **M5**.
9. Seluruh regression suite Phase 1–8 + M1–M4A + MV1–MV5 + Smoke Playtest lulus (`0 FAILED`, `0 LEAKS`).

---

## 19. Developer Approval Gates

| Gerbang | Status Saat Ini | Syarat untuk Berlanjut |
| :--- | :--- | :--- |
| **Phase 9A — Visual Foundation & Camera B** | **`APPROVED`** | Selesai & dikunci. |
| **Phase 9B — M1, M2, M3** | **`DEVELOPER APPROVED`** (`dfce87e`) | Selesai & dikunci; tidak boleh ditulis ulang. |
| **Phase 9B — M4A (Snapshot & Debug UI)** | **`DEVELOPER APPROVED`** (`9627e4f`, CLOSED) | Selesai & dikunci (Manual Godot Verification PASS). |
| **Movement Architecture Decisions (§2.1–§2.9)** | **`APPROVED`** (`15 December 2026`) | Free 2D WU, `R4`, `S1`, `10 Hz`, Player > Wall (`0.05 WU`), `36 × 28 WU`, Spawn `0.5–4.0 WU`, Whole-Wall Goal, & **Collision Enabled** terkunci. |
| **Physical Collision Requirement (§2.9)** | **`APPROVED`** (`15 December 2026`) | Kebutuhan fisik collision antar-monster terkunci. |
| **Collision Algorithm & CCD (§7.4–§7.5, C1)** | **`PENDING DEVELOPER APPROVAL`** | Developer memilih/menyetujui pipeline rekomendasi Hybrid Swept Midpoint Spatial Hash + 1-Pass Segment TOI + 1-Pass Jacobi. |
| **Collision Radius (§7.4.B, §7.5.C, C2)** | **`PENDING DEVELOPER APPROVAL`** | Developer memilih/menyetujui kandidat radius (`0.22 / 0.30 / 0.45 WU` vs `0.35 / 0.45 / 0.65 WU`). |
| **Extreme-Density Policy (§7.4.G, §7.5.E, C3)** | **`PENDING DEVELOPER APPROVAL`** | Developer memilih/menyetujui Two-Regime Policy (Swept CCD Exact normal + Bounded Compression ekstrem) & opsi E2 Staggered Arrival. |
| **Collision Domain (§7.4.E, C4)** | **`PENDING DEVELOPER APPROVAL`** | Developer memilih/menyetujui Domain-Separated (`GROUND↔GROUND` & `AIR↔AIR`) vs Cross-Domain. |
| **Collision Implementation Stage (§7.4.H, §7.5.G, C5)** | **`PENDING DEVELOPER APPROVAL`** | Developer memilih/menyetujui MV2 *(rekomendasi)* vs MV1. |
| **Wall Attack Engagement Depth Under Compression (§7.5.E, C6)** | **`PENDING DEVELOPER APPROVAL`** | Developer memilih Physical Front-Rank Only vs Rear-Zone Combat Parity saat kerumunan menekan Wall (E3). |
| **MV1 Implementation Specification (§13)** | **`SPECIFICATION ONLY / PENDING DEVELOPER APPROVAL`** | **HARD GATE**: Developer harus menyetujui §13 dan keputusan C5 secara eksplisit sebelum 1 baris kode MV1 ditulis. |
| **MV2 (Navigation Service & Wall Multi-Cell Goal)** | **`NOT STARTED`** | Membutuhkan MV1 `DEVELOPER APPROVED` + keputusan **§17.1.B (D3, D4, D6)**. |
| **MV3 (Global Path Targeting & Tie-Break)** | **`NOT STARTED`** | Membutuhkan MV2 `DEVELOPER APPROVED` + keputusan **§17.1.B (D2, D5, D7)**. |
| **MV4 (Retreat R4)** | **`NOT STARTED`** | Membutuhkan MV3 `DEVELOPER APPROVED` + keputusan **§17.1.B (D1)** (definisi *Retreat selesai*). |
| **M4B/MV5 (Late-Game Scaling)** | **`NOT STARTED`** | Membutuhkan MV4 `DEVELOPER APPROVED` + fresh pre-M4B baseline. |
| **M4C (Legacy Safe Cleanup)** | **`NOT STARTED`** | Membutuhkan M4B/MV5 `DEVELOPER APPROVED`. |
| **M5 (Real Device Profiling)** | **`NOT STARTED`** | Membutuhkan M4C `DEVELOPER APPROVED` + uji nyata Laptop 4 GB & Android. |
| **MV6 & Phase 9C+ (Visual Integration)** | **`NOT STARTED`** *(Phase 9C `LOCKED`)* | Membutuhkan M5 `DEVELOPER APPROVED` + pembukaan resmi Phase 9C oleh developer. |
