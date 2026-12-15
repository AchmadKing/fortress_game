# Phase 9B — Movement, Navigation, Pathfinding & Target Selection Architecture

> **Document Status**: **`DECISIONS APPROVED (15 DECEMBER 2026) — MV1 SPECIFICATION ONLY (PENDING DEVELOPER APPROVAL)`** *(Documentation & Specification Only; ZERO runtime code modified)*
> **Repository Baseline**: Commit `fce8d9c2fded3793c11d2ca96b3c9e6dd6818f31` (Runtime baseline unchanged since `b6955f4617f9ea897b1ff8fc5132f364231a9c38`; `M1`, `M2`, `M3` `DEVELOPER APPROVED` at `dfce87e`; `M4A` `DEVELOPER APPROVED` & CLOSED at `9627e4f`).
> **Phase Gates**: Phase 9A `APPROVED` | Phase 9B `IN PROGRESS` | M1–M4A `DEVELOPER APPROVED` | MV1 `SPECIFICATION ONLY — PENDING DEVELOPER APPROVAL` | MV2–MV4 `NOT STARTED` | M4B/MV5 `NOT STARTED` | M4C `NOT STARTED` | M5 `NOT STARTED` | MV6 `NOT STARTED` | Phase 9C+ `LOCKED / NOT STARTED`.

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

### 6.1 Pemetaan Kecepatan Katalog (`move_speed_ticks` → `move_speed_wu`)
Kecepatan pergerakan setiap monster didefinisikan dalam `WU/s` secara data-driven dari tingkat kecepatan katalog Phase 8B tanpa mengubah stat combat (`HP/ATK/DEF/MDEF/ASPD/TC`):

| Tingkat Kecepatan Phase 8B | Monster Contoh | `move_speed_ticks` Lama (1 Hz) | Baseline Awal `move_speed_wu` (MV1) | Perpindahan per Tick `10 Hz` (`0.1 s`) | Estimasi Waktu Tempuh `OUTER_FIELD → Wall` (`~22–28 WU`, tanpa halangan) |
| :--- | :--- | :---: | :---: | :---: | :---: |
| `SPEED_VERY_FAST` | Bat, Bloodwing Bat | `1` | `3.6 WU/s` | `0.36 WU/tick` | `~6.1–7.8 s` |
| `SPEED_FAST` | Goblin, Goblin Warlord | `1` | `3.0 WU/s` | `0.30 WU/tick` | `~7.3–9.3 s` |
| `SPEED_MEDIUM` | Skeleton, Skeleton Knight, Dullahan | `2` | `2.2 WU/s` | `0.22 WU/tick` | `~10.0–12.7 s` |
| `SPEED_MEDIUM_SLOW` | Orc, Orc Berserker | `3` | `1.8 WU/s` | `0.18 WU/tick` | `~12.2–15.6 s` |
| `SPEED_VERY_SLOW` | Golem, Crystal Golem | `4` | `1.2 WU/s` | `0.12 WU/tick` | `~18.3–23.3 s` |

*(Nilai `WU/s` bersifat data-driven dalam helper konfigurasi dan dapat dituning setelah playtest MV1 tanpa mengubah struktur kode.)*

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

### 7.4 Monster-to-Monster Physical Collision Architecture (`Requirement: APPROVED | Exact Algorithm: PENDING DEVELOPER APPROVAL`)

#### A. Pemisahan Tegas 3 Konsep Berbeda
| Konsep | Layer & Tanggung Jawab | Apa yang Dipecahkan |
| :--- | :--- | :--- |
| **1. Physical Monster-to-Monster Collision** *(WAJIB aktif — §2.9 `APPROVED`)* | **Domain / Simulasi (`WU`)** | Mencegah monster pada domain gerak yang sama (`GROUND↔GROUND`, `AIR↔AIR`) saling menembus dan menumpuk pada koordinat `(x, y)` identik seolah tidak memiliki volume fisik. |
| **2. Visual Overlap** | **Presentasi (`Camera B pixels`, MV6 / Phase 9C)** | Tumpang-tindih kotak gambar sprite isometrik (tinggi sprite `32×32`/`48×48`/`64×64` tetap dapat menutupi monster di belakangnya secara visual walau kaki WU mereka tidak bertumpuk) — ditangani via Y-sort dan LOD, **bukan** dengan memutasi posisi simulasi. |
| **3. Navigation Obstacle Avoidance** | **Navigasi (`NavigationMap2D` / `NavigationService`, MV2)** | Merutekan monster memutari rintangan peta statis/dinamis (batu, pilar, batas medan) menuju target player atau garis Wall. |

#### B. Perbandingan 3 Pendekatan Collision untuk `3.700` Monster (4 GB RAM Celeron/Pentium & Android)

| Kriteria Evaluasi | 1. Simple Local Separation / Steering (Tanpa Indeks Spasial / Bucket Kasar) | 2. **Lightweight Spatial Partitioning + Deterministic Position-Based Collision Resolution** *(Direkomendasikan)* | 3. RVO / ORCA (Velocity Obstacle Solver) *(Benchmark / Referensi Saja — BUKAN Pilihan Otomatis)* |
| :--- | :--- | :--- | :--- |
| **Kompleksitas Komputasional** | `O(M²)` jika brute-force (`3.700² = 13,69 juta` cek/tick — **tidak layak**); `O(M × k)` pada bucket kasar (masih rentan `k > 500` saat kerumunan padat). | **`O(M)`** untuk build flat uniform spatial hash grid (`36 × 28 = 1.008` sel) + **`O(M × min(k, K_MAX))`** untuk resolusi dorongan lokal (`K_MAX = 8–12` tetangga terdekat pada 3×3 sel). | **`O(M × k × iter)`** + konstruksi half-plane & linear programming per agen per tick (`k = 10–30`). Sangat berat di GDScript 4 untuk `3.700` agen pada CPU Celeron/Android. |
| **Determinisme** | Bergantung pada urutan iterasi bila mutasi posisi dilakukan *in-place* (Gauss-Seidel). | **Tinggi (Same-Runtime Deterministik)**: memakai **Jacobi double-buffer displacement** (`disp_x`, `disp_y` terakumulasi dulu dari `world_pos` awal tick, lalu diterapkan serentak) + urutan sweep kanonikal per index entitas → independen dari urutan tabrakan lokal. | Sensitif terhadap urutan half-plane & toleransi floating-point solver LP; sulit distabilkan lintas CPU tanpa implementasi C++. |
| **Alokasi Memori** | Rendah jika tanpa array dinamis, tetapi bucket berbasis `Array` dinamis per sel memicu GC churn tiap tick. | **Zero per-tick heap allocation**: 2 reusable `PackedInt32Array` (`cell_head[1008]`, `entity_next[M]`) + 2 reusable `PackedFloat32Array` (`disp_x[M]`, `disp_y[M]`) ≈ **`~64 KB` total untuk `3.700` monster**! | Membutuhkan array ORCA lines per agen (`PackedVector2Array` sementara) dan state velocity obstacle → tekanan GC & memori jauh lebih tinggi di GDScript. |
| **Perilaku Kerumunan Padat (`3.700` Monster di Wall / 1 Hero)** | Rentan osilasi/getaran (gaya tolak memantul bolak-balik pada `10 Hz`) atau ledakan dorongan jika tidak di-clamp. | **Stabil & terkendali**: setiap pasangan tumpang-tindih (`dist < r_a + r_b`) memberi dorongan lunak (*soft position separation*) dengan **clamp perpindahan maksimum per tick (`<= MAX_COLLISION_PUSH_WU`, mis. `0.20–0.25 WU`)**, hanya antar domain sama (`GROUND` tidak bertabrakan dengan `AIR`), dan **kompresi lunak adaptif** saat padat agar barisan belakang tidak memicu deadlock atau melontarkan monster menembus Wall (`clamp_world_pos` di akhir). | Secara teoritis mulus pada kepadatan sedang (`10–200` agen), tetapi pada kerumunan ekstrem `3.700` agen menuju satu target/Wall, solver ORCA sering menemukan infeasible LP dan jatuh kembali ke proyeksi fallback yang tetap bergetar sambil menghabiskan puluhan ms CPU. |
| **Bottleneck Utama** | Ledakan pasangan `O(M²)` atau bucket terlalu besar. | Satu sel bisa berisi ratusan monster saat Wave 99; dimitigasi keras oleh **`K_MAX` cap** per entitas (iterasi linked-list di 3×3 sel berhenti setelah `K_MAX` tetangga aktif diperiksa) + pemisahan partisi `ACTIVE` saja (entitas `DEAD`/`QUEUED` tidak masuk grid). | Biaya CPU per tick di GDScript terlalu tinggi untuk budget `10 Hz` / `4x` pada laptop 4 GB RAM & Android low-end. |

#### C. Rekomendasi Strategi Implementasi & Kriteria Penerimaan Terukur (`Algorithm: PENDING DEVELOPER APPROVAL`)
- **Rekomendasi Konkret**: **Pendekatan #2 — Zero-Allocation Flat Uniform Spatial Hash Grid (`36 × 28 @ 1.0 WU`, 1.008 sel) + Deterministic Bounded-Neighbor Jacobi Soft Position-Based Separation**:
  - **Domain Isolation**: `MOVEMENT_GROUND` hanya ber-collision dengan `MOVEMENT_GROUND`; `MOVEMENT_AIR` hanya ber-collision dengan `MOVEMENT_AIR` (`Bat` terbang bebas di atas `Goblin`).
  - **Parameter Awal Kandidat (`PENDING DEVELOPER APPROVAL`, data-driven)**:
    - `collision_radius_wu`: Basic `0.35 WU`, Elite `0.45 WU`, Boss `0.65 WU` *(kandidat awal untuk diuji di Wave 1, 10, 99)*.
    - `K_MAX_NEIGHBORS = 8` (maksimum tetangga yang diproses per monster per tick `10 Hz` pada area 3×3 sel).
    - `SEPARATION_STIFFNESS = 0.5` & `MAX_COLLISION_PUSH_WU = 0.20 WU` per tick `0.1 s` (mencegah ledakan posisi & getaran pada `10 Hz`).
  - **Urutan dalam Fixed Tick**: (1) integrasi gerak kontinu menuju tujuan, (2) bangun flat spatial hash grid dari entitas `ACTIVE`, (3) hitung `disp_x/disp_y` Jacobi bounded-neighbor & terapkan serentak, (4) `clamp_world_pos` ke `[0.0, 36.0] × [0.0, 28.0]` dan perbarui `lane`/`tactical_zone`/`at_wall`.
  - **Pertanyaan Penjadwalan (`PENDING DEVELOPER APPROVAL` §17.1.A)**: Konfirmasi apakah collision ringan ini dimasukkan langsung pada **MV1** (bersama continuous movement foundation) atau diaktifkan tepat pada **MV2** (bersama shared spatial grid & benchmark 3.700 monster).
- **Kriteria Penerimaan Terukur (Measurable Acceptance Criteria) untuk Collision**:
  1. **Non-Pass-Through**: Dua monster domain sama yang bergerak berpapasan atau menuju tujuan sama **tidak** saling menembus ke koordinat identik; setelah stabilisasi di kepadatan normal, jarak pusat `>= 0.80 × (r_a + r_b)`.
  2. **Zero Bounds Violation & Zero NaN**: Seluruh `world_pos` tetap di dalam `[0.0, 36.0] × [0.0, 28.0]` tanpa `NaN`/`INF` bahkan saat `3.700` monster berkumpul.
  3. **Zero Deadlock & Combat Parity**: Monster di dekat Wall tetap dapat mencapai dan mempertahankan jarak serang Wall tanpa terpental keluar-masuk `attack_range_wu`; Option A, Wall-only HP, dan reward 1× tidak berubah.
  4. **Same-Runtime Determinism**: Dua run berulang dengan seed & input sama pada runtime yang sama menghasilkan posisi akhir collision yang identik.
  5. **Zero Per-Tick Heap Allocation & Benchmarked Scaling**: Buffer `PackedInt32Array` / `PackedFloat32Array` dipakai ulang antar tick; waktu CPU collision diukur eksplisit pada `100 / 300 / 500 / 1.000 / 2.467 / 3.700` monster di Desktop Headless dan diverifikasi pada 4 GB Celeron/Pentium & Android di **M5**.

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

#### A. Jalur Simulasi Deterministik (`ZERO DROPPED SIMULATION TIME`)
```gdscript
const SIM_HZ: int = 10
const SIM_DT: float = 0.1   # 100 ms waktu simulasi tetap (APPROVED — 15 Dec 2026)

# Jalur deterministik murni (Headless / Unit Tests / Manual Stepping):
# TIDAK PERNAH membuang waktu simulasi; sisa < SIM_DT selalu dipertahankan eksak.
func advance_simulation_time(delta_seconds: float) -> int:
    if not can_step_simulation() or delta_seconds <= 0.0:
        return 0
    _sim_accumulator += delta_seconds * _battle_speed
    var steps_taken: int = 0
    while _sim_accumulator >= SIM_DT and can_step_simulation():
        step_fixed_simulation_tick()     # tepat 0.1 s waktu simulasi
        _sim_accumulator -= SIM_DT
        steps_taken += 1
    return steps_taken
```
- **Manual Stepping**: `step_fixed_simulation_tick()` mengeksekusi **tepat 1 fixed step (`0.1 s`)** dan menaikkan `_fixed_step_index += 1`. Kontrak `step_simulation()` existing tetap dipertahankan (`1.0 s` = `10` fixed step) agar seluruh `44` test suite Phase 1–8 & M1–M4A tetap kompatibel penuh.

#### B. Jalur Real-Time Frame Pump (`pump_realtime_frame`) & Koreksi Matematika Catch-Up
Parameter batas frame pump:
- `SIM_HZ = 10`, `SIM_DT = 0.1 s` *(setiap 1 fixed step selalu tepat `0.1 s` waktu simulasi, tidak peduli kecepatan `1x`/`2x`/`4x`)*.
- `MAX_FRAME_DELTA_SECONDS = 0.25 s` *(clamp waktu dinding OS per render frame)*.
- `MAX_STEPS_PER_FRAME = 4` *(batas keras jumlah fixed step yang dijalankan dalam 1 render frame)*.

**Analisis Matematis Eksak (Tanpa Overclaiming Pacing pada FPS Rendah)**:
- **Batas Kerja Fixed Step per Frame**:
  - Jika jumlah langkah per frame **dikunci tetap di `MAX_STEPS_PER_FRAME = 4`**, maka maksimum waktu simulasi yang dieksekusi dalam 1 render frame adalah **`4 × 0.1 s = 0.4 s`**.
  - Sebaliknya, jika seseorang mencoba menskalakan jumlah step proporsional terhadap multiplier kecepatan (`4` base-speed frame steps pada `1x` = `0.4 s` sim, `2x` = `0.8 s` sim [`8` step], `4x` = `1.6 s` sim [`16` step]), mengeksekusi `16` fixed step sekaligus dalam 1 render frame pada laptop 4 GB Celeron/Android saat `3.700` monster aktif akan langsung memicu ***spiral of death*** — oleh karena itu **batas keras tetap dikunci pada `MAX_STEPS_PER_FRAME = 4` (maks `0.4 s` sim/frame)**.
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
  6. Sinkronisasi anchor `world_pos_wu` untuk unit player (`PartyModel`, `DeploymentComposition`) dari `tactical_zone` mereka agar siap dikonsumsi MV2–MV3.
  7. *(Conditional pada Approval §17.1.A)*: Modul **Lightweight Monster-to-Monster Physical Collision** (kebutuhan **APPROVED §2.9**, algoritma eksak & penempatan MV1 vs MV2 **`PENDING DEVELOPER APPROVAL`**).
- **EXPLICITLY OUT-OF-SCOPE MV1** *(Dilarang dikerjakan pada MV1)*:
  - **TIDAK** membangun `NavigationMap2D` / `NavigationService` / pathfinding global maupun multi-cell Wall reverse Dijkstra (itu **MV2**).
  - **TIDAK** mengubah aturan target selection ke global cross-lane path distance atau seeded tie-break (itu **MV3**).
  - **TIDAK** mengimplementasikan Retreat R4 target reset / exclusion (itu **MV4**).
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
| `arrival_delay_seconds: float` | **`MonsterEntity`** | Konversi deterministik dari `arrival_delay_ticks` (`float(arrival_delay_ticks) * 1.0`) agar antrean kedatangan berkurang mulus pada `SIM_DT = 0.1 s` sambil menjaga `arrival_delay_ticks = int(ceil(arrival_delay_seconds))` tetap sinkron bagi M1–M4A. |
| `lane: String`, `tactical_zone: int`, `at_wall: bool` | **`MonsterEntity`** *(dipertahankan sebagai klasifikasi turunan)* | Menjaga 100% backward compatibility dengan M1–M4A, `GameStateSnapshot`, `counts_by_lane`, `counts_by_zone`, dan `PrototypeDebugView` 6 zona. Diperbarui oleh `sync_derived_spatial_classification()` setiap `world_pos` berubah. |
| `approach_distance: int`, `position_in_lane: float`, `lateral_offset: float` | **`MonsterEntity`** *(legacy compatibility fields — disinkronkan turunan dari `world_pos`)* | Dipertahankan agar test M1/M2/M3/M4A existing tidak rusak; `approach_distance` diturunkan dari `world_pos.y` saat di `OUTER_FIELD` (`y < 4 → 2`, `4 <= y < 8 → 1`, `8 <= y < 12 → 0`). |
| **Konstanta Medan `36 × 28 WU`, `derive_lane()`, `derive_tactical_zone()`, `clamp_world_pos()`, `speed_ticks_to_wu()`, `zone_center_wu()`, Pure Kinematic Integrator** | **Modul Domain Baru Terpisah**: `scripts/domain/movement/battlefield_coordinate_space.gd` (`RefCounted`, static/pure functions) | Aturan geometri medan dan rumus integrasi adalah aturan dunia (*world rules*), bukan state milik satu monster. Memisahkannya menjaga `MonsterEntity` tetap ramping, mudah diuji terisolasi, dan menjadi single source of truth bagi MV1, MV2, MV3, dan MV6. |
| `world_pos_wu: Vector2` (Unit Player) | **`PartyModel` & `DeploymentComposition`** *(disinkronkan saat `set_tactical_zone` / `set_zone`)* | Menyiapkan koordinat WU otoritatif bagi defender tanpa mengubah perilaku command Phase 6D pada MV1. |
| `_sim_accumulator`, `_fixed_step_index`, `_combat_substep_counter`, `_realtime_catchup_dropped_seconds`, `SIM_HZ = 10`, `SIM_DT = 0.1` | **`GameCoordinator`** *(+ penyesuaian frame pump di `GameController`)* | Clock battle dan pemisahan jalur deterministik vs real-time pump adalah tanggung jawab application coordinator, bukan tanggung jawab domain entity. |

> [!NOTE]
> **Field yang SENGAJA TIDAK ditambahkan di MV1**: `target_selection_epoch`, `excluded_retreat_target_id`, `excluded_retreat_epoch`, dan referensi path/waypoint **tidak ditambahkan** pada MV1 karena baru digunakan pada MV3 dan MV4 (prinsip *no scope creep*).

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
2. **Arrival Queue Countdown**: Untuk monster `QUEUED`, kurangi `arrival_delay_seconds = maxf(0.0, arrival_delay_seconds - SIM_DT)` dan sinkronkan `arrival_delay_ticks = int(ceil(arrival_delay_seconds))`. Jika `arrival_delay_seconds <= 0.0`, transisi ke `MOVE_ADVANCING`.
3. **Target Resolution (MV1 Parity)**: Pertahankan evaluasi target eksisting sementara (belum diubah ke global path-distance sampai MV3).
4. **Continuous Movement Integration (`10 Hz`)**:
   - Jika tidak ter-engage dan belum di jarak serang Wall: hitung `dir` menuju tujuan, `step = minf(move_speed_wu * SIM_DT, dist_to_stop)`, perbarui `world_pos`, clamp ke `[0.0, 36.0] × [0.0, 28.0]`, perbarui `velocity`, dan panggil `sync_derived_spatial_classification()` (`lane`, `tactical_zone`, `at_wall`).
5. **Combat & Trait Resolution (Cadence Parity Bridge `1.0 s` = Setiap `10` Fixed Steps)**:
   - Audit kode (`combat_engine.gd:1971-2080`) mengonfirmasi bahwa resolusi serangan M3 saat ini berbasis ronde `1.0 s` (`dmg_pool = ceil(total_atk * 0.25)` dan `e_press = ceil(atk * attack_speed)` tanpa per-tick `attack_cooldown`).
   - Pada MV1, untuk menjaga **100% paritas DPS, balance Phase 8B–8F, Option A, Wall-only HP (capped ke `wall_hp_before`), Blood Drain, Resurrection, Phase 2, dan Aura**, blok resolusi combat M3 dieksekusi pada cadence tetap **`1.0 s` (setiap 10 fixed steps)** — **tidak** diubah menjadi 10× per detik dan **tidak** mengubah formula combat M3.
6. **Delayed Boss Trigger Check**: Cek `remaining_regular_threat <= 50% * initial_regular_tb`; jika terpenuhi, aktifkan `pending_boss_entity` pada posisi spawn WU deterministik di `OUTER_FIELD` (bukan teleport ke tengah Wall).
7. **Victory / Game Over Resolution**: `wall_hp <= 0` selalu mengalahkan `VICTORY` pada tick yang sama.
8. **Snapshot Refresh**: Perbarui detached snapshot (`≤ 512` display cap + full-population summary + `sim_alpha`).

### 13.5 Deterministic Spawn Initialization & Zone Derivation (MV1 — `APPROVED Option A`)
- Pada `IndividualSpawnManifest`:
  - Rentang spawn resmi (**`APPROVED BY DEVELOPER — 15 DECEMBER 2026`**, §2.7):
    - `SPAWN_Y_MIN_WU = 0.5`, `SPAWN_Y_MAX_WU = 4.0` *(selalu di dalam sabuk utara `OUTER_FIELD`, `tactical_zone == 0`)*.
    - Rentang `x` dalam kolom lane awal dengan margin tepi `0.5 WU`: `LEFT: [0.5, 11.5]`, `CENTER: [12.5, 23.5]`, `RIGHT: [24.5, 35.5]`.
  - Untuk setiap entitas reguler (Basic & Elite):
    - `spawn_x = snappedf(pos_rng.randf_range(col_min_x, col_max_x), 0.01)`
    - `spawn_y = snappedf(pos_rng.randf_range(0.5, 4.0), 0.01)`
  - `ent.set_world_position_wu(Vector2(spawn_x, spawn_y), true)` *(sekaligus menyetel `prev_world_pos = world_pos` dan menyinkronkan `lane`/`tactical_zone`/`approach_distance`)*.
  - Untuk delayed Boss (`Dullahan`): spawn deterministik di dalam wilayah spawn yang sama (`y ∈ [0.5, 4.0] WU`, `x` di dalam kolom `boss_lane` dengan margin tepi `0.5 WU`) saat threshold `≤ 50%` terpenuhi.
- Pada runtime yang sama, seed yang identik selalu menghasilkan himpunan koordinat `(x, y)` identik hingga perseratusan WU (`0.01 WU`).

### 13.6 MV1 Test Specification (`tests/test_mv1_wu_continuous_movement.gd`)
1. **Coordinate Bounds & Clamping**: Uji batas `36 × 28 WU`, tepi `0.0`, `36.0`, `28.0`, dan penolakan koordinat `NaN`/`INF`.
2. **Derived Lane & Zone Classification**: Uji seluruh batas `x ∈ {0, 11.99, 12.0, 23.99, 24.0, 36.0}` dan `y ∈ {0, 11.99, 12.0, 19.99, 20.0, 28.0}` → tepat menghasilkan `0..6` dan `LEFT/CENTER/RIGHT`.
3. **Continuous Movement Without Zone Teleport**: Uji monster berjalan dari `OUTER_FIELD` hingga Wall (`y = 28.0`) pada `SIM_DT = 0.1 s`; verifikasi setiap fixed tick `delta_pos <= move_speed_wu * 0.1 + 1e-5` dan `tactical_zone` berubah mulus `0 → Front → Rear` tanpa lompatan koordinat.
4. **10 Hz Stability, Anti-Tunneling & Combat Cadence Parity**: Uji semua 5 tier kecepatan (`1.2` hingga `3.6 WU/s`); verifikasi tidak ada monster melewati `y > 28.0` atau melompati zona, `arrival_delay_ticks = 1` tepat berlangsung `10` fixed step (`1.0 s`), dan DPS combat 10 fixed step (`1.0 s`) setara 1 ronde M3 tanpa lonjakan `10×`.
5. **Deterministic Spawn Parity (`APPROVED Option A: y ∈ [0.5, 4.0]`)**: Verifikasi seluruh monster reguler dan delayed Boss `Dullahan` spawn di dalam `y ∈ [0.5, 4.0] WU` + kolom lane dengan margin `0.5 WU`; dua run berulang pada runtime sama dengan seed sama menghasilkan `world_pos` identik untuk Wave 1, Wave 10, dan Wave 99 (`3.700` entitas).
6. **Fixed Timestep, Speed Multiplier (`1x / 2x / 4x`), Pause & Frame Pump Parity**:
   - Uji `advance_simulation_time()` (jalur deterministik) dengan variasi chunk `delta` (`2 × 0.5 s` vs `1 × 1.0 s` vs `10 × step_fixed_simulation_tick()`) → pada runtime sama menghasilkan posisi WU akhir, HP, dan Wall HP **identik** (zero dropped simulation time).
   - Uji `pump_realtime_frame()` saat `raw_frame_delta = 2.0 s` (simulasi lag): input di-clamp ke `0.25 s`, langkah dibatasi `MAX_STEPS_PER_FRAME = 4` (`0.4 s` sim), telemetri `_realtime_input_clamped_seconds` / `_realtime_catchup_dropped_seconds` tercatat eksplisit, tidak spiral-of-death, dan setiap step tetap tepat `SIM_DT = 0.1 s`.
   - Uji `battle_paused == true`: `sim_alpha` membeku (nol drift).
7. **M1–M4A Protection & Backward Compatibility**:
   - M1 ownership registry (`36/36`), `to_dictionary()`/`from_dictionary_validated()`, static getter immutability tetap PASS.
   - M2 manifest validator (`15/15`) tetap PASS.
   - M3 individual combat, Option A, Wall-only HP, delayed Boss, reward 1× (`38/38`) tetap PASS.
   - M4A detached snapshot, batas `512`, full-population exact `entity_id` targeting, 6 zona taktis, zero WU di label player UI (`20/20`) tetap PASS.
   - Full Regression `44/44` suites + Smoke Playtest (`0 FAILED`, `0 LEAKS`).

### 13.7 Rollback Boundary, Acceptance Criteria & Difficulty Estimate
- **Rollback Boundary**: Seluruh perubahan MV1 diisolasi dalam **1 commit atomik MV1** (tanpa menyentuh save/load, ekonomi, aset visual, atau scene final) sehingga dapat di-revert bersih ke baseline M4A (`9627e4f`).
- **Acceptance Criteria MV1**:
  1. Seluruh 7 kelompok test di `tests/test_mv1_wu_continuous_movement.gd` PASS (`0 FAILED`, `0 LEAKS`).
  2. Seluruh kriteria stabilitas `10 Hz` (§6.4 #5) terpenuhi.
  3. Seluruh kontrak M1–M4A, Wall-only HP, Option A, dan Phase 1–8 regression + Smoke Playtest tetap PASS (`0 FAILED`, `0 LEAKS`).
  4. Manual verification di Godot Editor memastikan 6 zona pada Debug UI memperlihatkan transisi kontinu tanpa teleport, tanpa angka WU di UI player normal, dan tanpa regresi pause/`1x`/`2x`/`4x`.
- **Estimasi Kesulitan MV1**: **`5 / 10`** *(risiko utama ada pada menjaga paritas pacing `10 Hz` vs asumsi `1 Hz` pada sebagian test Phase 6/8 lama)*.

---

## 14. MV1–MV6 Staging and Dependencies

### 14.1 Urutan Resmi (`S1` — LOCKED 15 December 2026)

| Tahap | Nama & Ruang Lingkup Inti | Prasyarat Wajib | Batas Scope Keras | Estimasi Kesulitan |
| :---: | :--- | :--- | :--- | :---: |
| **MV1** | **WU Coordinate & Continuous 2D Movement Foundation (`36×28 WU`, `10 Hz`)** | Approval developer atas Dokumen ini & Spesifikasi MV1 | **TIDAK** membuat pathfinding global, **TIDAK** mengubah targeting ke global, **TIDAK** membuat R4 Retreat | `5 / 10` |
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

#### A. Algoritma & Penjadwalan Monster-to-Monster Physical Collision — `PENDING DEVELOPER APPROVAL`
*(Kebutuhan tingkat tinggi **Collision Enabled** sudah **`APPROVED`** pada §2.9; detail algoritma ringan & penjadwalan berikut menunggu persetujuan developer sebelum implementasi)*:
1. **Pemilihan Algoritma (§7.4)**: Konfirmasi penggunaan strategi rekomendasi **Zero-Allocation Flat Uniform Spatial Hash Grid (`36 × 28 @ 1.0 WU`, `1.008` sel) + Deterministic Bounded-Neighbor Jacobi Soft Position-Based Separation** (same-domain `GROUND↔GROUND` dan `AIR↔AIR`, zero `NavigationAgent2D`, zero full RVO/ORCA default).
2. **Parameter Awal Data-Driven**: Konfirmasi kandidat awal `collision_radius_wu` (Basic `0.35`, Elite `0.45`, Boss `0.65`), `K_MAX_NEIGHBORS = 8`, `SEPARATION_STIFFNESS = 0.5`, `MAX_COLLISION_PUSH_WU = 0.20 WU/tick` (diuji & dituning lewat benchmark).
3. **Batas Tahap Implementasi (MV1 vs MV2)**: Konfirmasi apakah modul collision ringan ini dibangun langsung pada **MV1** (bersama continuous movement foundation) atau diaktifkan pada **MV2** (bersama shared spatial grid & benchmark 3.700 monster).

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
4. Monster bergerak 2D kontinu melintasi seluruh 6 zona taktis dan `OUTER_FIELD` tanpa teleport batas zona; `lane` dan `tactical_zone` terbarui otomatis sebagai klasifikasi turunan akurat; **physical monster-to-monster collision aktif** memenuhi seluruh kriteria terukur §7.4.C.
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
| **Collision Algorithm & Staging (§7.4 & §17.1.A)** | **`PENDING DEVELOPER APPROVAL`** | Developer memilih/menyetujui algoritma collision ringan (rekomendasi: Flat Uniform Spatial Hash + Bounded Jacobi Separation) & penempatan MV1 vs MV2. |
| **MV1 Implementation Specification (§13)** | **`PENDING DEVELOPER APPROVAL`** *(Specification Only)* | **HARD GATE**: Developer harus menyetujui §13 dan §17.1.A secara eksplisit sebelum 1 baris kode MV1 ditulis. |
| **MV2 (Navigation Service & Wall Multi-Cell Goal)** | **`NOT STARTED`** | Membutuhkan MV1 `DEVELOPER APPROVED` + keputusan **§17.1.B (D3, D4, D6)**. |
| **MV3 (Global Path Targeting & Tie-Break)** | **`NOT STARTED`** | Membutuhkan MV2 `DEVELOPER APPROVED` + keputusan **§17.1.B (D2, D5, D7)**. |
| **MV4 (Retreat R4)** | **`NOT STARTED`** | Membutuhkan MV3 `DEVELOPER APPROVED` + keputusan **§17.1.B (D1)** (definisi *Retreat selesai*). |
| **M4B/MV5 (Late-Game Scaling)** | **`NOT STARTED`** | Membutuhkan MV4 `DEVELOPER APPROVED` + fresh pre-M4B baseline. |
| **M4C (Legacy Safe Cleanup)** | **`NOT STARTED`** | Membutuhkan M4B/MV5 `DEVELOPER APPROVED`. |
| **M5 (Real Device Profiling)** | **`NOT STARTED`** | Membutuhkan M4C `DEVELOPER APPROVED` + uji nyata Laptop 4 GB & Android. |
| **MV6 & Phase 9C+ (Visual Integration)** | **`NOT STARTED`** *(Phase 9C `LOCKED`)* | Membutuhkan M5 `DEVELOPER APPROVED` + pembukaan resmi Phase 9C oleh developer. |
