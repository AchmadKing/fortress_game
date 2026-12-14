# Phase 9B — Movement, Navigation, Pathfinding & Target Selection Architecture

> **Status**: **`DESIGN & AUDIT DRAFT — WAITING FOR DEVELOPER REVIEW`** *(Documentation-Only; ZERO runtime code modified)*
> **Repository Baseline**: Commit `b6955f4617f9ea897b1ff8fc5132f364231a9c38` (`M1`, `M2`, `M3` Developer Approved at `dfce87e`; `M4A` Developer Approved & CLOSED at `9627e4f`).
> **Phase Gates**: Phase 9A `APPROVED` | Phase 9B `IN PROGRESS` | M4B `PLANNING / NOT STARTED` | M4C `NOT STARTED` | M5 `NOT STARTED` | Phase 9C+ `LOCKED / NOT STARTED`.

---

## 1. Executive Summary

Dokumen ini menetapkan rancangan teknis arsitektur **Free 2D Continuous Movement, Pathfinding, Global Path-Distance Target Selection, Seeded Tie-Break, dan Retreat Disengagement** untuk sistem monster individual (`MonsterEntity`) pada **fortress_game**.

Keputusan arsitektur yang disetujui menggantikan asumsi lama *"fixed-lane rails / no cross-lane movement"* dengan pergerakan 2D bebas berbasis **World Unit (WU)** sambil **mempertahankan seluruh kontrak gameplay inti yang sudah disetujui**:
- Setiap monster tetap menjadi **`MonsterEntity` individual** (tanpa shared HP pool atau aggregate combat group; M1–M4A tetap utuh).
- **Enam zona taktis** (`FRONT-L`, `FRONT-C`, `FRONT-R`, `REAR-L`, `REAR-C`, `REAR-R`) dan **`OUTER_FIELD`** tetap dipertahankan sebagai klasifikasi spasial/taktis & presentasi (bukan rel pergerakan yang mengunci monster).
- **Wall** tetap satu-satunya objek HP pertahanan benteng.
- **Kamera B (Vertical-Centered Isometric)** tetap menjadi arah presentasi visual Phase 9.
- Formula wave Phase 8D (`ThreatBudget = ceil(wave / 5) * 200`, TC, `90/10` Basic/Elite, 1 family/wave, Boss setiap 10 wave di luar TB dengan trigger `≤50%`), **Option A (Excess Damage Discarded)**, reward settlement, dan **batas tampilan Debug UI 512 + full-population exact-`entity_id` lookup** tetap tidak berubah.

Untuk mendukung populasi late-game hingga **3.700 monster individual** (Wave 99 Goblin worst-case) pada **laptop 4 GB RAM dan perangkat Android**, arsitektur yang direkomendasikan adalah **Custom Lightweight Pure-Domain 2D Navigation Grid + Target-Centric Reverse Flow/Distance Fields** (dengan jalur udara langsung untuk `MOVEMENT_AIR`), memisahkan tegas:
1. **NavigationService** (pure-domain `RefCounted`, 100% deterministik, tanpa `Node` per monster),
2. **MonsterEntity continuous movement state** (`Vector2` WU, `WU/s`),
3. **Fixed-timestep simulation** di `CombatEngine`, dan
4. **Frame-rate-independent visual interpolation** pada layer presentasi.

---

## 2. Current Codebase Audit (Baseline `b6955f4`)

Audit langsung terhadap kode runtime aktual (`scripts/` & `tests/`) menemukan 10 fakta implementasi saat ini:

| # | Aspek Audit | Implementasi Aktual di Repository (`b6955f4`) | Sumber Kode Eksak |
| :-: | :--- | :--- | :--- |
| **1** | **Representasi Posisi Monster** | Diskret berbasis `lane` (`LEFT`/`CENTER`/`RIGHT`), `tactical_zone` (`0` = `OUTER_FIELD`, `1..6` = 6 zona), dan `approach_distance` (`2 → 1 → 0`). Field `position_in_lane: float` (`0.0..1.0`) dan `lateral_offset: float` (`-48.0..+48.0`) hanya diisi 1× saat spawn di `IndividualSpawnManifest` dan **tidak pernah diperbarui saat simulasi**. Unit player (`PartyModel`, `DeploymentComposition`) juga hanya menyimpan `current_zone` & `tactical_zone` diskret (belum memiliki koordinat `Vector2` WU). | `scripts/domain/model/monster_entity.gd:220-230`, `scripts/domain/model/individual_spawn_manifest.gd:198-199`, `scripts/domain/model/party_model.gd:24-25`, `scripts/domain/model/deployment_composition.gd:28-29` |
| **2** | **Algoritma Pergerakan & Cadence** | Berbasis countdown tick diskret (`ticks_until_advance -= 1`). Saat `<= 0`, di-reset ke `maxi(1, ent.move_speed_ticks)` (nilai katalog Phase 8B: Goblin/Bat=`1`, Skeleton=`2`, Orc=`3`, Golem=`4` tick per lompatan) lalu melompat ke tahap berikutnya bila tidak ter-engage defender di zona saat ini. | `scripts/simulation/combat_engine.gd:1910-1946`, `scripts/domain/content/phase8b_monster_catalog.gd:48,66,84,102,120` |
| **3** | **Kontinu vs Transisi Zona** | **100% transisi diskret per zona/tahap** (`approach_distance 2→1→0` → teleport ke zona depan lane `1/2/3` → teleport ke zona belakang lane `4/5/6` + `at_wall = true`). Belum ada gerak 2D kontinu, vektor kecepatan, maupun path following. | `scripts/simulation/combat_engine.gd:1913-1939` |
| **4** | **Aturan Target Selection** | **Terkunci pada lane sendiri** (`TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL`). `CombatEngine` mem-precompute 6 slot `(lane × front/rear)` per tick via `_resolve_lane_target_info()`: memindai hanya `[front_tz, rear_tz]` (atau `[rear_tz, front_tz]`) pada `ent.lane`, memilih `DeploymentComposition` hidup pertama lalu `HeroModel` hidup pertama berdasarkan urutan array (tanpa hitung jarak, tanpa lintas-lane, tanpa random tie-break), dan fallback ke `WALL` bila lane kosong. Target ditimpa ulang setiap tick. | `scripts/simulation/combat_engine.gd:1650-1730, 1873-1903` |
| **5** | **Arti & Implementasi `RETREAT`** | `send_commander_command(TYPE_RETREAT)` memanggil `get_retreat_target_zone(current_zone)` (`CENTER_APPROACH→GATE`, `LEFT_FLANK/RIGHT_FLANK→WALL`, `GATE/WALL→FORTRESS`) dan langsung memindahkan `PartyModel`/`DeploymentComposition` secara instan ke zona mundur + menyetel `tactical_intent = "RETREAT"`. **Tidak mereset `target_kind`/`target_id` pada monster mana pun yang sedang menarget unit tersebut.** | `scripts/application/coordinators/game_coordinator.gd:2476-2495, 2626-2635` |
| **6** | **Metrik Jarak Saat Ini** | **Tidak ada metrik jarak kontinu** (bukan Euclidean, bukan Manhattan, bukan path distance). Seluruh kedekatan hanya dihitung dari kesamaan `tactical_zone` dan hop integer `approach_distance`. | `scripts/simulation/combat_engine.gd:1661-1729, 1905-1939` |
| **7** | **Penggunaan `lane` & `tactical_zone`** | Dipakai sekaligus sebagai: (a) rel gerak keras (`get_front_tactical_zone_for_lane`, `get_rear_tactical_zone_for_lane`), (b) filter target keras, (c) bucket pertarungan `zone_buckets[1..6]`, (d) kunci deduplikasi aura `trait|lane|tz`, dan (e) klasifikasi ringkasan snapshot (`counts_by_lane`, `counts_by_zone`) + tampilan Debug UI 6 zona. | `scripts/simulation/combat_engine.gd:1881, 1948-1956`, `scripts/application/coordinators/game_coordinator.gd:4965-5035`, `scripts/presentation/views/prototype_debug_view.gd:4480-4670` |
| **8** | **Arsitektur Deterministic / Seeded RNG** | Dua pola deterministik tanpa global RNG (`randf`/`randi` tidak dipakai di domain): (a) hash stateless `CombatEngine._seeded_float(seed_val, key, step_num)` untuk resurrect/casualty/wear, dan (b) `RandomNumberGenerator` lokal ber-seed `(wave, seed, salt)` di `IndividualSpawnManifest._make_local_rng()` & `WaveGenerator`. Siap dipakai untuk tie-break deterministik. | `scripts/simulation/combat_engine.gd:1453`, `scripts/domain/model/individual_spawn_manifest.gd:170` |
| **9** | **Simulation Timestep & Presentation Interpolation** | `GameCoordinator.BASE_TICK_DURATION = 1.0` detik (`1 Hz` pada `1x`, `2 Hz` pada `2x`, `4 Hz` pada `4x`), dijalankan lewat `advance_simulation_time(delta)` atau `GameController._battle_timer` one-shot `Timer` (`delay = 1.0 / maxf(0.5, speed)`). **Belum ada interpolasi presentasi visual** (`PrototypeDebugView` adalah wireframe UI event-driven tanpa `_process()` sprite interpolation). | `scripts/application/coordinators/game_coordinator.gd:108, 2774, 3089-3102`, `scripts/presentation/controllers/game_controller.gd:847-878` |
| **10** | **Bottleneck Performa untuk 3.700 Monster** | (a) Deep-copy metadata statis per instance `MonsterEntity` (`~10,4 KB/entitas` → `37,50 MB` static RAM delta di Wave 99), (b) iterasi seluruh `3.700` entitas setiap tick (`110,16–115,16 ms/tick` rekaman historis Desktop Headless single-run), (c) serialisasi snapshot penuh + kloning section non-battle setiap tick, dan (d) **risiko utama jika pathfinding dibuat naif per monster (`3.700 × T` query A* per tick)** yang akan melipatgandakan biaya CPU secara drastis pada perangkat 4 GB RAM & Android. | `scripts/domain/model/monster_entity.gd:709-712`, `scripts/simulation/combat_engine.gd:1885-1956`, `plans/PHASE_9B_VISUAL_LAYOUT.md` §12.7.2 |

### Konflik Asumsi Kode/Dokumen Lama terhadap Keputusan Baru
| Asumsi Lama | Konflik dengan Desain Baru | Dampak Migrasi |
| :--- | :--- | :--- |
| `lane_behavior = "PERSISTENT_LANE"` & `TARGET_NEAREST_UNIT_IN_LANE_THEN_WALL` (`phase8b_monster_catalog.gd`, `combat_engine.gd`) | Monster kini bebas bergerak lintas-lane & lintas-zona dan menarget unit player terdekat secara global. | Metadata katalog lama tetap kompatibel mundur untuk legacy test, sementara runtime movement baru membaca mode free-movement & global path-distance target selection. |
| `BASE_TICK_DURATION = 1.0 s` (`1 Hz` tick diskret) | Gerak kontinu `WU/s` pada `1 Hz` akan melompat terlalu jauh per tick dan terasa kasar saat retarget/collision. | Perlu fixed simulation sub-step/tick lebih rapat (mis. `10 Hz` = `0,10 s` atau `20 Hz` = `0,05 s`) untuk gerak kontinu sambil menjaga kecepatan aksi/ASPD & cooldown tetap setara secara waktu nyata (`detik`). |
| `PartyModel` & `DeploymentComposition` hanya menyimpan `tactical_zone: int` | Jarak path dari monster ke Soldier/Hero tidak terdefinisi eksak tanpa koordinat WU target. | Unit player perlu posisi WU otoritatif (diturunkan atau disinkronkan dari zona/formasi/perintah gerak). |
| `get_retreat_target_zone()` masih merujuk `"GATE"`/`"FORTRESS"` & tidak mereset target monster | Konflik dengan desain 6 zona + Wall-only dan persyaratan Retreat mereset target monster yang mengejar unit mundur. | Perintah `RETREAT` wajib mengosongkan referensi target monster yang mengincar unit mundur + menerapkan kebijakan disengagement yang disetujui developer (§9). |
| `PHASE_9B_VISUAL_LAYOUT.md` §3.1, §7.4, §12.2, §12.6.7 menyebut *"no cross-lane crossing"* | Digantikan oleh keputusan Free 2D Movement. | Hanya klausul fixed-lane yang ditandai *superseded* di `PHASE_9B_VISUAL_LAYOUT.md`; layout 6 zona, Camera B, dan Wall-only HP tetap dipertahankan utuh. |

---

## 3. Approved Movement Decisions (LOCKED)

1. **Internal Distance Unit — World Unit (`WU`)**:
   - `WU` adalah satu-satunya satuan jarak gameplay internal (`posisi`, `jarak`, `attack_range`, `kecepatan` dalam `WU/s`).
   - `WU` **tidak pernah ditampilkan** kepada player di UI normal (tidak ada label koordinat/jarak/kecepatan WU pada HUD player).
   - Kalkulasi gameplay **tidak boleh bergantung** pada dimensi piksel sprite maupun resolusi viewport.
   - Layer presentasi mengonversi `WU → screen pixels`. Faktor konversi `WU-to-pixel` **belum dikunci** pada tahap ini dan dicatat sebagai parameter integrasi visual yang divalidasi pada tahap prototipe visual berikutnya.
2. **Free 2D Movement**:
   - Monster bergerak bebas 2D dengan pathfinding; **tidak terkunci pada lane asal**.
   - Monster dapat melintasi seluruh **6 zona taktis** (`FRONT-L/C/R`, `REAR-L/C/R`) secara kontinu tanpa teleport saat melintasi batas zona.
   - `OUTER_FIELD` tetap area pendekatan utara; **Wall** tetap objek pertahanan terpisah dan satu-satunya sumber HP benteng.
   - `lane` dan `tactical_zone` tetap tersedia sebagai **klasifikasi spasial turunan** dari koordinat `(x, y)` WU untuk telemetri, UI 6 zona, dan snapshot M4A, tetapi **tidak membatasi navigasi**.
3. **Global Path-Distance Target Selection (No Aggro Distance Limit)**:
   - Setiap monster mengevaluasi seluruh kandidat **Soldier/Hero** hidup yang dapat dijangkau (lintas lane & lintas zona), membandingkan **traversable navigation path distance** terhadap setiap kandidat dan terhadap **Wall**, lalu memilih yang **terdekat**.
   - Jika ada unit player lebih dekat daripada Wall → kejar unit player tersebut; jika tidak → bergerak menuju Wall.
   - **Tanpa batas jarak aggro (`NO AGGRO DISTANCE LIMIT`)**: monster mengejar target terpilih sejauh apa pun selama target tetap valid, menciptakan mekanik taktis *baiting/luring* yang dikendalikan pemain.
4. **Seeded Random Tie-Break**:
   - Apabila beberapa kandidat valid memiliki jarak navigasi minimum yang sama (dalam toleransi floating-point aman), pilih salah satu secara acak menggunakan **seeded deterministic RNG** proyek.
   - **Jangan reroll setiap tick**: pertahankan target terpilih hingga kondisi retarget eksplisit terpenuhi.
   - Wajib 100% reproduksibel pada automated tests dengan seed terkontrol.
5. **Retreat & Target Reset**:
   - Saat player mengeluarkan `RETREAT` pada Soldier/Party, seluruh monster yang sedang menarget unit mundur tersebut **wajib mereset referensi targetnya** dan mengevaluasi ulang target valid berikutnya atau Wall.
   - Monster yang menarget unit lain **tidak boleh di-reset**.
   - Kebijakan pencegahan re-lock seketika ke unit yang sama dianalisis pada **§9** dan memerlukan persetujuan eksplisit developer.
6. **Individual Monster Integrity**:
   - Setiap monster tetap `MonsterEntity` independen (unique `entity_id`, HP, stats, posisi WU, movement state, target, combat state, kematian, dan reward settlement individual). M1–M4A tetap utuh.

---

## 4. World Unit (`WU`) Coordinate Model

### 4.1 Ruang Koordinat Logis (Independen dari Piksel & Viewport)
Medan pertempuran didefinisikan sebagai bidang 2D kontinu dalam **World Unit (`WU`)** dengan sumbu:
- **`x` (Lateral, Barat → Timur / Kiri → Kanan)**: `x ∈ [0.0, FIELD_WIDTH_WU]`, dengan centerline medan di `x = FIELD_WIDTH_WU / 2.0`.
- **`y` (Kedalaman, Utara → Selatan / Approach → Wall)**: `y ∈ [0.0, FIELD_DEPTH_WU]`, di mana `y = 0.0` adalah batas utara `OUTER_FIELD` dan `y = WALL_LINE_Y_WU` adalah garis kontak **Wall**.

*Contoh dimensi kanonikal awal (kandidat parameter data-driven, belum dikunci ke piksel)*:
- `FIELD_WIDTH_WU = 36.0 WU` (3 kolom lane masing-masing lebar `12.0 WU`: `LEFT [0..12)`, `CENTER [12..24)`, `RIGHT [24..36]`).
- `OUTER_FIELD` (Northern Approach): `y ∈ [0.0, 12.0)` (`depth = 12.0 WU`).
- **Front Row (Zones 1–3)**: `y ∈ [12.0, 20.0)` (`depth = 8.0 WU`) → `Zone 1 (FRONT-L)`, `Zone 2 (FRONT-C)`, `Zone 3 (FRONT-R)`.
- **Rear Row (Zones 4–6)**: `y ∈ [20.0, 28.0)` (`depth = 8.0 WU`) → `Zone 4 (REAR-L)`, `Zone 5 (REAR-C)`, `Zone 6 (REAR-R)`.
- **Wall Contact Line**: segmen horizontal pada `y = 28.0 WU`, `x ∈ [0.0, 36.0]` (objek pertahanan tunggal; monster menyerang titik kontak terdekat di sepanjang garis Wall yang dapat dijangkau).

### 4.2 Klasifikasi Spasial Turunan (Bukan Rel Pergerakan)
Dari koordinat kontinu `pos: Vector2` (WU), fungsi pure-domain menentukan klasifikasi turunan secara deterministik:
- `derive_lane(pos.x) -> String`: `LEFT` jika `x < 12.0`, `CENTER` jika `12.0 <= x < 24.0`, `RIGHT` jika `x >= 24.0`.
- `derive_tactical_zone(pos) -> int`:
  - `0` (`OUTER_FIELD`) jika `pos.y < 12.0`
  - `1 / 2 / 3` (`FRONT-L/C/R`) jika `12.0 <= pos.y < 20.0`
  - `4 / 5 / 6` (`REAR-L/C/R`) jika `pos.y >= 20.0`
- Saat monster melintasi batas `x = 12.0` atau `y = 20.0`, `pos` berubah mulus secara kontinu tanpa lompatan/teleport, sementara `lane` dan `tactical_zone` terbarui otomatis untuk telemetri M4A, `counts_by_zone`, dan Debug UI 6 zona.

### 4.3 Representasi Posisi Unit Player & Parameter Konversi Visual
- **Player Units (`PartyModel` / `HeroModel` / `DeploymentComposition`)**: memiliki koordinat `world_pos_wu: Vector2` (default diinisialisasi di anchor zona taktisnya, mis. pusat zona `1..6`, dan bergerak kontinu saat perintah `MOVE`/`ADVANCE`/`RETREAT` atau mengikuti target).
- **Konversi `WU → Screen Pixels` (Belum Dikunci)**: layer presentasi (`Camera B — Vertical-Centered Isometric`) memetakan `(x_wu, y_wu) → (world_px_x, world_px_y)` menggunakan skala presentasi terpisah (`wu_to_iso_scale`) yang **tidak pernah dibaca oleh domain/simulasi** dan akan dikunci saat uji visual Phase 9C.

---

## 5. Continuous Movement Model

- **State Gerak Per-Entitas (`MonsterEntity`)**:
  - `world_pos: Vector2` (posisi aktual dalam WU)
  - `prev_world_pos: Vector2` (posisi pada awal tick simulasi sebelumnya, khusus interpolasi presentasi)
  - `move_speed_wu: float` (kecepatan dalam `WU/s`, diturunkan secara data-driven dari katalog monster tanpa mengubah stat combat/balance)
  - `velocity: Vector2` (vektor arah × kecepatan aktual dalam `WU/s`)
  - `attack_range_wu: float` (jarak serang internal dalam WU)
  - `at_wall: bool` (true bila jarak path ke segmen Wall `<= attack_range_wu`)
- **Integrasi Pergerakan Fixed-Timestep (`dt_sim`)**:
  1. Jika entitas `DEAD`, `PENDING_BOSS`, atau `QUEUED` (`arrival_delay_ticks > 0`): tidak bergerak.
  2. Jika target valid berada dalam `attack_range_wu` (dan LOS/kontak terpenuhi untuk melee/ranged): `velocity = Vector2.ZERO`, `movement_state = MOVE_HOLDING` (atau `MOVE_AT_WALL`), `combat_state = COMBAT_ENGAGED` (atau `COMBAT_ATTACKING_WALL`).
  3. Jika di luar `attack_range_wu`: ambil vektor arah satuan `dir` menuju waypoint/gradien path navigasi berikutnya, hitung `step = min(move_speed_wu * dt_sim, dist_to_waypoint)`, perbarui `world_pos += dir * step`, clamp ke batas medan valid `[0..FIELD_WIDTH_WU] × [0..WALL_LINE_Y_WU]`, lalu perbarui klasifikasi turunan `lane` dan `tactical_zone`.
- **Pemetaan Kecepatan Katalog (`move_speed_ticks` → `WU/s`, Kandidat Awal — Perlu Konfirmasi Balancing Visual)**:
  - `SPEED_VERY_FAST` (Bat, Bloodwing Bat): mis. `3.6 WU/s`
  - `SPEED_FAST` (Goblin, Goblin Warlord): mis. `3.0 WU/s`
  - `SPEED_MEDIUM` (Skeleton, Skeleton Knight, Dullahan): mis. `2.2 WU/s`
  - `SPEED_MEDIUM_SLOW` (Orc, Orc Berserker): mis. `1.8 WU/s`
  - `SPEED_VERY_SLOW` (Golem, Crystal Golem): mis. `1.2 WU/s`
  *(Nilai absolut `WU/s` ditandai sebagai parameter konfigurasi data-driven yang dikalibrasi agar total waktu tempuh Approach → Wall tetap sebanding dengan pacing Phase 8B–8F.)*
- **Domain Gerak (`MOVEMENT_GROUND` vs `MOVEMENT_AIR`)**:
  - `MOVEMENT_GROUND`: mengikuti grid/graf navigasi yang menghindari rintangan tanah (barikade/terrain tak dapat dilalui).
  - `MOVEMENT_AIR` (`Bat`, `Bloodwing Bat`): menavigasi lapisan udara (mengabaikan rintangan tanah rendah, tetap dibatasi batas medan luar & jarak serang ke target/Wall).

---

## 6. Free Movement & Navigation Model

- Medan pertempuran direpresentasikan oleh satu **Shared Navigation Map** milik sesi pertempuran (bukan per monster).
- Monster di `OUTER_FIELD` maupun di salah satu dari **6 zona taktis** dapat menavigasi ke titik mana pun yang dapat dilalui (`traversable`) di seluruh medan:
  - Monster dari `FRONT-L` dapat berbelok ke `FRONT-C`, `FRONT-R`, `REAR-C`, dst. jika unit player terdekat berada di sana.
  - Rintangan statis/taktis (mis. batu, pilar, celah medan di masa depan) menandai sel sebagai *blocked* pada layer `GROUND` sehingga monster memutari rintangan secara natural.
- **Zero Teleport on Zone Crossing**: tidak ada fungsi `tactical_zone = get_front_tactical_zone_for_lane()`. Transisi zona terjadi semata-mata karena `world_pos` melewati koordinat batas zona.
- **Wall sebagai Multi-Cell Goal Segment**: Wall bukan 1 titik di tengah (`CENTER`), melainkan seluruh garis selatan (`y = WALL_LINE_Y_WU`, `x ∈ [0, FIELD_WIDTH_WU]`), sehingga monster yang menuju Wall mengambil rute terpendek menuju titik Wall terdekat di jalurnya tanpa seluruh 3.700 monster menumpuk di satu piksel tengah.

---

## 7. Path-Distance Target Selection

### 7.1 Algoritma Pemilihan Target per Monster
Untuk setiap `MonsterEntity` `m` yang `ACTIVE` dan membutuhkan evaluasi target:
1. Kumpulkan seluruh kandidat unit player valid (`Soldier` deployment dengan `count > 0` dan `Hero` hidup di medan laga; tidak sedang di-exclude oleh aturan Retreat §9).
2. Untuk setiap kandidat `c`, hitung **`path_dist(m.world_pos, c)`** menggunakan **traversable navigation path distance** (layer `GROUND` untuk monster darat, layer `AIR` untuk monster udara). Kandidat tak terjangkau (`path_dist == INF`) diabaikan.
3. Hitung **`path_dist(m.world_pos, WALL_SEGMENT)`** menggunakan traversable navigation path distance menuju segmen Wall.
4. Cari jarak minimum global `d_min` dari seluruh kandidat unit player yang terjangkau:
   - Jika terdapat minimal satu kandidat unit player dengan `path_dist(m, c) <= path_dist(m, WALL) + TIE_EPS` (atau secara ketat `< path_dist(m, WALL)` — lihat klarifikasi tie Player-vs-Wall di §8 & §17):
     - Kumpulkan seluruh kandidat unit player yang memenuhi `|path_dist(m, c) - d_min| <= TIE_DISTANCE_EPSILON_WU`.
     - Jika jumlah kandidat seri `== 1` → pilih kandidat tersebut.
     - Jika jumlah kandidat seri `> 1` → jalankan **Deterministic Seeded Random Tie-Break (§8)**.
   - Jika tidak ada kandidat unit player yang lebih dekat daripada Wall (atau tidak ada unit player terjangkau) → pilih **`WALL`**.
5. **No Aggro Distance Limit**: tidak ada cutoff `MAX_AGGRO_RANGE`. Monster yang telah memilih unit player `c` akan mengejar `c` lintas seluruh medan selama `c` tetap valid dan lebih dekat (atau hingga kondisi retarget terjadi). Pemain dapat sengaja memancing (*bait/lure*) monster menjauh dari Wall atau mengarahkannya ke zona pembantaian.

### 7.2 Kebijakan Retensi Target vs Kondisi Retarget Eksplisit
Agar monster tidak berosilasi (*thrashing*) dan tie-break tidak di-reroll setiap tick, monster **mempertahankan targetnya** hingga salah satu kondisi retarget eksplisit terjadi:
1. Target saat ini menjadi tidak valid (unit mati / `count == 0` / keluar dari medan).
2. Target saat ini terkena perintah **`RETREAT`** (memicu reset target wajib §9).
3. Target saat ini tidak lagi dapat dijangkau (`path_dist == INF`).
4. Terdapat kandidat lain yang **secara tegas lebih dekat** melewati ambang histeresis tipis (`candidate_dist < current_target_dist - RETARGET_HYSTERESIS_WU`, mis. `0.25 WU`) saat interval re-evaluasi berkala dijalankan, sehingga monster tetap responsif bila unit player baru mencegat di depannya tanpa reroll pada jarak seri.
5. Target saat ini adalah `WALL` dan sebuah unit player masuk menjadi lebih dekat daripada `WALL`.

---

## 8. Random Tie-Break Behavior & Floating-Point Tolerance

- **Kebijakan Toleransi Floating-Point (`TIE_DISTANCE_EPSILON_WU`)**:
  - Kesetaraan float eksak (`a == b`) tidak reliabel lintas operasi diagonal `sqrt(2)` dan arsitektur CPU ARM/x64.
  - Didefinisikan konstanta deterministik: **`TIE_DISTANCE_EPSILON_WU = 0.05` WU** (atau perbandingan integer *fixed-point* jarak dalam satuan `centi-WU` = `round(dist * 100)` pada grid pathfinding — sangat direkomendasikan karena menghilangkan drift float sepenuhnya!).
  - Dua kandidat `A` dan `B` dianggap **seri (tied)** apabila `abs(dist_A - dist_B) <= TIE_DISTANCE_EPSILON_WU`.
- **Urutan Kandidat Kanonikal Sebelum Pengundian**:
  - Sebelum memilih acak dari daftar seri `tied_candidates`, urutkan daftar secara leksikografis berdasarkan `(target_kind, target_id)` agar hasil pengundian **tidak pernah bergantung pada urutan iterasi Dictionary/Array**.
- **Deterministic Seeded Selection (Tanpa Global RNG)**:
  - Gunakan fungsi hash deterministik atau `RandomNumberGenerator` lokal ber-seed dari tuple `(battle_seed, entity.entity_id, entity.target_selection_epoch)`:
    - `target_selection_epoch` adalah counter integer per `MonsterEntity` yang **hanya bertambah saat monster benar-benar memilih target baru** (bukan setiap tick!).
    - Implikasi:
      1. **No per-tick reroll**: selama target valid & tidak ada retarget, target dipertahankan.
      2. **Reproducible**: seed dan urutan aksi yang sama selalu memilih kandidat seri yang identik di Desktop maupun Android.
      3. **Independen antar monster**: 100 Goblin di titik yang sama tetap tersebar natural memilih di antara 2 target seri karena `entity_id` berbeda, bukan 100% menumpuk pada target yang sama.
- **Tie antara Player Unit vs Wall (Pertanyaan Klarifikasi §17)**:
  - Rekomendasi default: bila jarak unit player dan Wall sama persis (dalam `TIE_DISTANCE_EPSILON_WU`), **prioritaskan unit player** (menjaga sifat *body-blocking* & *luring*), atau masukkan keduanya ke undian seri — dicatat sebagai keputusan minor untuk konfirmasi developer.

---

## 9. Retreat Disengagement Analysis & Alternatives

### 9.1 Analisis Masalah Inti (*Immediate Re-Acquisition Loop*)
Saat player mengeluarkan perintah **`RETREAT`** kepada unit `U`:
1. Seluruh monster yang `target_id == U.id` mereset targetnya (`target_kind = NONE`, `target_id = ""`).
2. Namun pada tick evaluasi berikutnya, `U` masih berada di sekitar posisi lamanya (karena baru mulai mundur).
3. Jika aturan pemilihan target langsung mengevaluasi `U` kembali tanpa aturan disengagement, `U` kemungkinan besar **masih menjadi kandidat terdekat** → monster **langsung mengunci ulang `U` pada tick yang sama** → perintah `RETREAT` gagal melepaskan kejaran musuh (*disengage*).

### 9.2 Evaluasi 4 Alternatif Disengagement

| Opsi | Mekanisme | Kelebihan | Risiko / Implikasi Gameplay |
| :---: | :--- | :--- | :--- |
| **R1** | **Temporary Timed Exclusion** *(mengecualikan unit `U` dari kandidat monster yang di-reset selama `T_exclude` detik, mis. `X` detik — durasi HARUS disetujui developer)* | Sangat jelas dan dapat diprediksi; memberi jendela waktu nyata bagi unit `U` untuk mundur sementara monster beralih ke defender lain atau Wall. | Risiko *kite/cheese* jika player dapat spam `RETREAT` tanpa cooldown; memerlukan penentuan angka durasi `T_exclude` (tidak boleh dikarang diam-diam). |
| **R2** | **State-Based Exclusion During Active Retreat** *(unit `U` dikecualikan bagi monster yang di-reset selama `U.tactical_intent == RETREAT` dan masih bergerak mundur ke tujuan mundurnya; berakhir segera saat `U` tiba di posisi aman atau menerima perintah baru)* | **Zero magic-number timer!** Selaras 100% dengan state perintah `RETREAT`; unit yang sedang mundur benar-benar lepas dari aggro monster pengejar sampai selesai mundur atau kembali bertempur. | Jika unit `U` adalah satu-satunya defender dan monster beralih ke Wall, Wall menerima tekanan saat `U` mundur (trade-off taktis yang wajar); perlu aturan jelas bila `U` sudah berada di posisi mundur (tidak bisa spam `RETREAT` di tempat). |
| **R3** | **Exclusion Until Monster Acquires & Resolves Another Target (atau Kontak Wall)** *(monster yang di-reset tidak boleh memilih `U` lagi sampai ia mengunci target lain dan target baru itu tidak valid, atau ia mencapai Wall)* | Disengagement kuat dan permanen terhadap pengejaran awal tanpa timer. | Bisa terasa janggal jika `U` kemudian maju tepat di depan wajah monster tersebut (mencegat di depan Wall) namun monster tetap mengabaikan `U` karena masih terkunci ke Wall. |
| **R4** | **Hybrid: State-Based Retreat Exclusion + Intercept Break (`R2` + Re-Engage Trigger)** *(eksklusi berlaku selama `U` dalam status `RETREAT` aktif [seperti R2] DAN terhapus otomatis bila `U` selesai mundur, diberi perintah baru seperti `HOLD`/`ADVANCE`/`MOVE`, atau secara eksplisit berada dalam jarak serang melee monster setelah selesai mundur)* | Menghilangkan magic timer, mencegah spam `RETREAT` di tempat (hanya berlaku bila `RETREAT` valid & benar-benar mengubah state/tujuan mundur), dan tetap terasa alami: begitu unit selesai mundur atau kembali bertempur, monster dapat menargetnya lagi sesuai jarak path. | Sedikit lebih banyak state per pasangan/unit (`retreat_epoch` pada unit `U` + `ignored_target_id`/`ignored_retreat_epoch` pada `MonsterEntity` — hanya 2 field ringan, tanpa koleksi besar!). |

### 9.3 Rekomendasi *(REQUIRES DEVELOPER APPROVAL)*
- **Rekomendasi**: **Opsi R4 (State-Based Retreat Exclusion dengan `retreat_epoch` — tanpa timer durasi arbitrer)**, dengan catatan:
  - Perintah `RETREAT` menaikkan `U.retreat_epoch += 1` dan menandai `U.is_retreating = true` hingga `U` mencapai tujuan mundur atau diberi perintah taktis lain.
  - Setiap monster yang sedang menarget `U` mereset targetnya dan menyimpan `(excluded_target_id = U.id, excluded_retreat_epoch = U.retreat_epoch)` (hanya 2 scalar field di `MonsterEntity`, `O(1)` memori, `0` alokasi Array/Dictionary).
  - Selama `U.is_retreating == true` dan `U.retreat_epoch == monster.excluded_retreat_epoch`, monster tersebut mengecualikan `U` dan memilih target valid terdekat berikutnya atau Wall.
  - Monster lain yang **tidak** sedang menarget `U` tetap tidak terpengaruh.
  - **Penting**: Aturan ini merupakan **keputusan gameplay baru** dan **TIDAK diimplementasikan** sampai developer memilih secara eksplisit antara **R1**, **R2**, **R3**, atau **R4** (§17).

---

## 10. Pathfinding Technology Comparison (Godot 4)

Evaluasi objektif 4 pendekatan untuk **3.700 monster individual** pada **laptop 4 GB RAM & Android** dengan arsitektur domain murni (`RefCounted`):

| Kriteria Evaluasi | 1. `NavigationServer2D` / `NavigationAgent2D` | 2. `AStarGrid2D` (Godot Built-in) | 3. `AStar2D` (Graph Nodes) | 4. **Custom Pure-Domain 2D Grid + Target-Centric Reverse Flow/Distance Fields** *(Recommended)* |
| :--- | :--- | :--- | :--- | :--- |
| **Continuous 2D Movement** | Baik (navmesh polygon + path smoothing) | Baik jika ditambah string-pulling / waypoint smoothing | Baik untuk graf waypoint tetap | **Sangat Baik** (gradien kontinu / bilinear flow vector + LOS shortcut / string-pulling pada koordinat `Vector2` WU) |
| **Arbitrary Destination Positions** | Ya (di dalam navmesh) | Ya (snap ke sel grid terdekat + offset sub-sel) | Terbatas ke node graf (kurang fleksibel untuk titik sembarang) | **Ya** (snap sel grid untuk field + vektor presisi sub-sel ke titik target eksak) |
| **Cross-Zone Navigation** | Ya | Ya | Ya (perlu edge manual) | **Ya** (1 grid tunggal mencakup `OUTER_FIELD` + seluruh 6 zona taktis + garis Wall) |
| **Obstacle Handling** | Sangat baik (polygon navmesh) | Sangat baik (solid cells) | Terbatas (harus rebuild edge graf) | **Sangat baik** (bitset/PackedByteArray cell solid; mudah mendukung obstacle statis & dinamis) |
| **Path-Distance untuk Perbandingan Target (`M × T`)** | **Sangat mahal**: harus memanggil `map_get_path()` per monster × per target (`3.700 × T` panggilan C++ + alokasi `PackedVector2Array`) | **Mahal jika per-monster**: `3.700 × T` panggilan `get_point_path()` saat semua monster retarget bersamaan | Sama mahalnya (`O(M × T × E log V)`) | **`O(1)` per `(monster, target)`!** Cukup 1× Dijkstra/BFS terbalik per target aktif (`T ≤ 10`) → tabel `PackedFloat32Array` ukuran `~1.728` sel memberi jarak path eksak ke setiap target untuk seluruh 3.700 monster! |
| **Runtime Allocation Cost** | **Tinggi**: 3.700 `NavigationAgent2D` Node = 3.700 SceneTree nodes + ratusan MB/overhead signal + alokasi array path tiap query | Sedang–Tinggi jika dipanggil per-entitas (alokasi `PackedVector2Array` berulang) | Sedang | **Sangat Rendah**: ~`10` reusable `PackedFloat32Array` + `PackedInt32Array` (`< 200 KB` total RAM), zero per-monster Node, zero per-tick path array allocation |
| **Performa pada 3.700 Monster** | **Tidak direkomendasikan** untuk 1 `NavigationAgent2D` per monster (SceneTree & avoidance RVO sangat berat di mobile) | Layak hanya dengan budgeting/caching agresif; tetap rentan spike saat mass retarget (mis. `RETREAT` atau unit mati) | Rentan spike saat mass retarget | **Ideal secara algoritmik**: biaya navigasi berskala dengan jumlah **target (`T`)**, bukan jumlah **monster (`M`)**; mass retarget `3.700` monster tetap `O(M × T)` lookup array sederhana! *(Wajib dibuktikan lewat prototype benchmark!)* |
| **4 GB RAM Laptop & Android** | Buruk bila 1 Agent/monster; butuh `NavigationServer2D` raw API tanpa Node | Cukup baik bila dibatasi budget query | Cukup baik | **Sangat cocok**: memori statis minimal (`< 1 MB`), zero SceneTree bloat, ramah GC Android |
| **Deterministic Testing & Reproducibility** | **Lemah**: `NavigationServer2D` melakukan sinkronisasi map secara *async* antar physics frame; sulit diuji sinkron di headless domain test | **Baik** (sinkron, `RefCounted`), tetapi urutan internal tie C++ perlu diverifikasi | **Baik** (sinkron, `RefCounted`) | **Sempurna**: 100% sinkron, pure-domain `RefCounted`, urutan ekspansi deterministik penuh, dapat diuji langsung di headless unit tests tanpa SceneTree |
| **Integrasi dengan Pure-Domain Architecture** | Melanggar isolasi domain (bergantung pada SceneTree / PhysicsServer / NavigationServer) | Cocok (`RefCounted`), dapat dipakai sebagai *fallback point-to-point A** bila diperlukan | Cocok (`RefCounted`) | **Native**: cocok 100% dengan `CombatEngine` / `GameCoordinator` / `MonsterEntity` pure-domain |

### Pemisahan Tegas Fakta Terverifikasi vs Asumsi Memerlukan Benchmark
- **Fakta Terverifikasi**:
  - `NavigationAgent2D` adalah `Node` Godot; menempatkan 3.700 `Node` agent di SceneTree bertentangan dengan arsitektur pure-domain proyek dan batasan mobile (`plans/PHASE_9B_VISUAL_LAYOUT.md` §12.5).
  - Jumlah target aktif player + Wall (`T`) jauh lebih kecil (`2–10`) dibanding jumlah monster late-game (`M = 3.700`), sehingga kompleksitas target-centric flow field `O(T × V + M × T)` secara asimtotik jauh lebih rendah daripada per-monster A* `O(M × T × V log V)`.
  - `PackedFloat32Array` ukuran `48 × 36 = 1.728` sel hanya memakan `~6,9 KB` per target field (10 target = `< 70 KB`).
- **Asumsi yang WAJIB Divalidasi Lewat Prototype Benchmark (Jangan Diklaim Sebelum Diukur)**:
  - Waktu aktual (ms) pembangunan 1 reverse Dijkstra field `1.728` sel di GDScript 4 pada Desktop Headless, laptop 4 GB RAM, dan Android.
  - Waktu aktual (ms/tick) iterasi gerak kontinu + lookup flow field untuk `3.700` monster pada `10 Hz` vs `20 Hz` di GDScript 4.
  - Apakah `AStarGrid2D` (implementasi C++ bawaan Godot) lebih cepat dari Dijkstra GDScript untuk query jarang / grid lebih halus, atau apakah kombinasi **C++ `AStarGrid2D` untuk validasi/fallback + GDScript coarse flow field (`cell = 1.0 WU`, `36 × 28 = 1.008` sel)** memberi performa terbaik.

---

## 11. Proposed Architecture & Data Ownership

```text
┌─────────────────────────────────────────────────────────────────────────┐
│ PRESENTATION LAYER (Godot Scene / PrototypeDebugView / Phase 9C IsoView)│
│  - Reads detached GameStateSnapshot (prev_pos, curr_pos, alpha)         │
│  - Visual sprite interpolation at display FPS (60 FPS)                  │
│  - WU -> Isometric Screen Pixel projection (Camera B)                   │
│  - ZERO mutation of domain state; WU values NEVER shown in player UI    │
└────────────────────────────────────┬────────────────────────────────────┘
                                     │ Detached Read-Only Snapshot
┌────────────────────────────────────┴────────────────────────────────────┐
│ APPLICATION LAYER (GameCoordinator / GameController)                    │
│  - Owns fixed-step battle clock & speed (1x / 2x / 4x / Pause)          │
│  - Owns authoritative _battle_monster_entities + pending boss           │
│  - Translates RETREAT command -> target reset + retreat_epoch update    │
│  - Exposes full-population exact entity_id lookup (M4A contract intact) │
└────────────────────────────────────┬────────────────────────────────────┘
                                     │ Authoritative Simulation Step
┌────────────────────────────────────┴────────────────────────────────────┐
│ DOMAIN / SIMULATION LAYER (Pure RefCounted — Zero SceneTree Dependency) │
│  1. NavigationMap2D & NavigationService:                                │
│     - Shared 2D grid (e.g., 36x28 cells @ 1.0 WU/cell = 1,008 cells)    │
│     - Static/dynamic obstacle bitmask (GROUND layer vs AIR layer)       │
│     - Cached TargetFlowField per active target anchor + WALL segment    │
│     - O(1) query_path_distance(pos, target_key) & sample_flow_dir(...)  │
│  2. TargetSelectionService:                                             │
│     - Global nearest path-distance comparison (all player units vs WALL)│
│     - Deterministic seeded random tie-break (centi-WU / epsilon policy) │
│     - Retreat exclusion & retarget trigger evaluation                   │
│  3. MonsterEntity (Pure Domain Model):                                  │
│     - Owns individual world_pos, prev_world_pos, velocity, target_kind, │
│       target_id, target_selection_epoch, retreat exclusion scalars,     │
│       derived lane & tactical_zone, HP, stats, traits, death, reward    │
│  4. CombatEngine:                                                       │
│     - Runs fixed-step movement + engagement + Option A combat + Wall HP │
└─────────────────────────────────────────────────────────────────────────┘
```

### Kepemilikan Data & Prinsip Local Avoidance
- **Single Source of Truth**: `MonsterEntity` tetap satu-satunya pemilik posisi, target, HP, dan status hidupnya; `NavigationService` tidak pernah menyimpan HP atau state combat monster.
- **Local Collision Avoidance (OFF Secara Default)**:
  - **Dilarang** mengaktifkan RVO/ORCA/per-agent avoidance untuk `3.700` monster tanpa bukti profiling nyata (biaya tetangga `O(N × k)` pada kepadatan ratusan monster di 1 titik sangat berat di mobile).
  - Sebagai gantinya, variasi posisi natural dicapai ringan melalui: (a) titik spawn tersebar deterministik di `OUTER_FIELD`, (b) Wall sebagai segmen lebar (bukan 1 titik), dan (c) evaluasi opsional *lightweight grid-density push* pada tahap profiling M5 hanya jika uji visual menunjukkan tumpukan yang mengganggu keterbacaan.

---

## 12. Simulation vs Visual Interpolation

- **Fixed Simulation Timestep**:
  - Simulasi berjalan dengan timestep tetap **`SIM_DT`** (kandidat: **`0.10 s` / `10 Hz`** — atau `0.05 s` / `20 Hz`, diputuskan setelah benchmark prototipe) yang dikendalikan akumulator waktu `accumulator += delta * battle_speed` (`1x / 2x / 4x`, berhenti total saat `battle_paused == true`).
  - Keuntungan `10 Hz` (`0.10 s` per step):
    - Pada `1x` speed: hanya `10` sim tick/detik (`100 ms` budget/tick); pada `4x` speed: `40` sim tick/detik (`25 ms` budget/tick) — jauh lebih ramah mobile dibanding `60 Hz`!
    - Pergerakan Goblin (`3.0 WU/s`) hanya `0.30 WU` per sim tick — mulus, presisi untuk jarak serang & crossing batas zona, dan 100% deterministik pada `1x`, `2x`, `4x`, dan headless test!
  - **Pacing Combat Tetap Setara**: attack cooldown (`1.0 / attack_speed`), arrival delay, dan efek periodik dikonversi berbasis detik simulasi (`sim_time_elapsed += SIM_DT`) sehingga DPS dan balance Phase 8B–8F tetap konsisten.
- **Visual Interpolation Independen dari Sim Tick**:
  - Setiap `MonsterEntity` menyimpan `prev_world_pos` dan `world_pos`.
  - Layer presentasi menghitung faktor interpolasi `alpha = clampf(time_accumulator / SIM_DT, 0.0, 1.0)` setiap render frame (`_process`), lalu merender sprite pada:
    `render_world_pos = prev_world_pos.lerp(world_pos, alpha)` → diproyeksikan ke koordinat layar Camera B.
  - Saat `battle_paused == true`, `alpha` membeku (nol drift). Saat `Instant Resolve`, posisi langsung snap ke hasil akhir.

---

## 13. Performance Strategy for 3,700 Monsters

Seluruh strategi berikut menjaga 100% kesetaraan jumlah monster, TB, TC, 90/10, boss timing, Option A, dan reward:

1. **Target-Centric Reverse Flow Fields (`O(T × V)` alih-alih `O(M × T × V log V)`)**:
   - Grid navigasi `36 × 28 = 1.008` sel (`1.0 WU/sel`).
   - Jumlah target aktif `T` = jumlah regu/hero player aktif + `1` segmen Wall (tipikal `T = 2..10`).
   - 1× reverse BFS/Dijkstra dari sel Wall (statis — dihitung **1× per battle** kecuali obstacle berubah!) + 1× per unit player aktif **hanya saat unit player berpindah melampaui `>= 0.5 WU`** (*dirty cache invalidation*).
   - Selama unit player diam (mayoritas waktu battle!), **biaya rebuild pathfinding = `0 ms/tick`**!
2. **Path / Retarget Scheduling & Invalidation Events**:
   - Monster **tidak** melakukan re-evaluasi global setiap frame.
   - Re-evaluasi target hanya berjalan pada: (a) spawn pertama / keluar dari `QUEUED`, (b) invalidation event (`target mati`, `RETREAT`, `target unreachable`), atau (c) **staggered periodic re-check** (mis. setiap monster memeriksa kandidat lebih dekat setiap `N = 5` sim tick, terdistribusi deterministik lewat `(sim_tick + entity_spawn_index) % N == 0` → hanya `3.700 / 5 = 740` monster mengecek retarget per tick!).
3. **Spatial Partitioning untuk Combat & Range Queries**:
   - Indeks entitas hidup ke dalam bucket grid sel/zona (`zone_buckets[0..6]` atau coarse spatial hash `6 × 5`) sehingga pencarian target oleh defender (`Hero`/`Soldier`) tetap `O(1)` lokal tanpa memindai seluruh 3.700 monster.
4. **Shared Immutable Static Metadata (Sinergi M4B)**:
   - Menghilangkan deep-copy `_traits`/`_trait_definitions`/`_mechanics_config` per instance `MonsterEntity` (proyeksi hemat ~`22–28 MB` static RAM pada Wave 99 — wajib diukur di M4B).
5. **Active / Queued / Dead Partitioning**:
   - Entitas `DEAD` dan `QUEUED` dipisahkan dari loop gerak & combat aktif sehingga hanya monster `ACTIVE` yang diproses pada hot path.
6. **Penolakan Prematur terhadap Multithreading & Object Pooling**:
   - **Tanpa multithreading**: simulasi single-threaded deterministik di GDScript menghindari overhead sinkronisasi thread dan race condition di mobile low-end.
   - **Tanpa object pooling `MonsterEntity` pada tahap awal**: alokasi entitas terjadi 1× per wave (bukan per frame), sementara pooling membawa risiko tinggi terhadap ownership token M1 dan guard `reward_settled`; hanya dipertimbangkan ulang jika profiling nyata membuktikan GC spike tak teratasi.

---

## 14. Determinism & Testing Strategy

- **100% Pure-Domain Headless Testability**: `NavigationMap2D`, `NavigationService`, `TargetSelectionService`, dan integrasi gerak kontinu di `CombatEngine` seluruhnya `RefCounted` (tanpa SceneTree, tanpa `NavigationServer2D` async delay).
- **Fixed-Point / Epsilon Tie Determinism**: jarak sel disimpan dengan bobot integer kanonikal (mis. orthogonal = `100`, diagonal = `141`, setara `1.00 WU` / `1.41 WU` dalam *centi-WU*) sehingga perbandingan jarak lintas platform (Windows x64 vs Android ARM64) bebas drift floating-point.
- **Reproducible Seeded Tie-Break Tests**: seed sama → pilihan target seri 100% identik; seed berbeda / `entity_id` berbeda → distribusi acak terverifikasi tanpa reroll per tick.
- **Replay Parity**: menjalankan battle dengan kecepatan `1x`, `2x`, `4x`, atau `step_simulation()` manual menghasilkan posisi WU akhir, target, kematian, Wall HP, dan reward **bit-identical** karena seluruhnya menggunakan `SIM_DT` tetap yang sama.

---

## 15. Migration Impact on M1–M4A (Backward Compatibility)

| Komponen Approved (M1–M4A) | Dampak Migrasi Movement | Jaminan Proteksi |
| :--- | :--- | :--- |
| **M1 (`MonsterEntity`)** | Menambah field runtime kontinu (`world_pos`, `prev_world_pos`, `velocity`, `move_speed_wu`, `attack_range_wu`, `target_selection_epoch`, retreat exclusion scalars) + method sync `lane`/`tactical_zone` turunan. | Seluruh 36 test M1 (ownership registry, static data getter-only, strict deserialization, Option A, trait mechanics) **wajib tetap 100% PASS**. |
| **M2 (`IndividualSpawnManifest`)** | Menginisialisasi `world_pos` WU deterministik di koridor `OUTER_FIELD` (`y ∈ [0..12)`, `x` sesuai lane hint & lateral offset deterministik). | Formula TB `ceil(wave/5)*200`, 90/10, 1 family/wave, Boss luar TB, dan 15 test M2 **tidak berubah**. |
| **M3 (`CombatEngine` & `GameCoordinator`)** | Menambah/mengganti step gerak diskret menjadi gerak kontinu + global path-distance target selection + `RETREAT` target reset. | Option A (excess damage discarded), semua trait Phase 8B, delayed Boss `≤50%`, Wall-only HP + capped overkill, reward 1×/kematian, dan 38 test M3 tetap dijaga paritasnya (test M3 yang menguji asumsi fixed-lane lama diaudit transparan bersama developer saat tahap terkait dibuka). |
| **M4A (`GameStateSnapshot` & `PrototypeDebugView`)** | `monster_entities_data` dapat menambah `world_pos_x` / `world_pos_y` internal untuk layer presentasi visual (tidak ditampilkan sebagai angka WU di UI player); `lane` & `tactical_zone` terbarui otomatis sebagai klasifikasi turunan. | Batas tampilan **512**, summary populasi penuh, full-population exact `entity_id` lookup, 6 zona taktis `FRONT/REAR L/C/R` + `OUTER_FIELD`, Wall-only HP bar & Game Over, dan hidden-tab gating **tetap 100% utuh**. |
| **Player Models (`PartyModel`, `DeploymentComposition`)** | Menambah koordinat `world_pos` WU (disinkronkan dengan `tactical_zone` & perintah `MOVE`/`ADVANCE`/`RETREAT`). | Kapasitas Party 1 (`MAX_MEMBERS = 3`), isolasi Party 2/Reserve, dan sistem equipment/deployment tetap utuh. |

---

## 16. Proposed Implementation Staging & M4B Sequencing Review

### 16.1 Tahapan Implementasi yang Diusulkan (`MV1 → MV6`)

| Tahap | Ruang Lingkup | File Eksak yang Disentuh | Prasyarat | Test Baru Wajib | Verifikasi Manual | Risiko Utama | Kesulitan (1–10) | Batas Rollback |
| :---: | :--- | :--- | :--- | :--- | :--- | :--- | :---: | :--- |
| **MV1** | **WU Coordinate & Continuous Movement Foundation** *(tanpa mengubah aturan targeting dulu; tambah `world_pos`, `prev_world_pos`, `move_speed_wu`, `derive_lane`/`derive_tactical_zone`, `SIM_DT`)* | `monster_entity.gd`, `individual_spawn_manifest.gd`, `party_model.gd`, `deployment_composition.gd`, `game_state_snapshot.gd` | Approval desain dokumen ini | `tests/test_mv1_wu_continuous_movement.gd` (konversi zona turunan, gerak kontinu tanpa teleport, determinisme spawn WU, M1–M4A regression) | Cek Debug UI 6 zona menunjukkan transisi zona mulus saat `world_pos` melintas batas | Drift pacing antara `1 Hz` lama dan `SIM_DT` baru; penyesuaian `to_dictionary()`/`from_dictionary()` M1 | **5 / 10** | Revert 1 commit MV1 |
| **MV2** | **Pure-Domain Navigation & Pathfinding Service** *(shared `NavigationMap2D`, `NavigationService`, obstacle bitmask `GROUND`/`AIR`, reverse Dijkstra/flow field `O(T × V)` + micro-benchmark 3.700 monster)* | Baru: `scripts/domain/navigation/navigation_map_2d.gd`, `scripts/domain/navigation/navigation_service.gd` | MV1 PASS & approved | `tests/test_mv2_navigation_pathfinding.gd` (rute keliling obstacle, ground vs air, multi-cell Wall goal, determinisme centi-WU, benchmark build/query 3.700) | Headless benchmark report (Desktop Headless) | Grid terlalu kasar menyebabkan sudut patah, terlalu halus memperlambat rebuild field | **7 / 10** | Hapus 2 file standalone MV2 (nol dampak runtime) |
| **MV3** | **Global Cross-Zone Path-Distance Target Selection & Seeded Tie-Break** *(ganti lane-lock di `CombatEngine` ke global nearest path distance vs Wall, no aggro limit, seeded random tie-break, retarget hysteresis)* | `combat_engine.gd`, `game_coordinator.gd`, `monster_entity.gd` | MV1 + MV2 PASS & approved | `tests/test_mv3_global_path_targeting_tiebreak.gd` (cross-lane chase, baiting/luring tanpa batas aggro, obstacle membuat unit jauh secara garis lurus jadi lebih dekat/jauh secara path, seeded tie-break reproduksibel tanpa per-tick reroll) | Playtest debug: pancing monster dari LEFT ke RIGHT melintasi zona | Konflik dengan test Phase 6E/8B/M3 lama yang secara eksplisit mengasumsikan *"tidak pernah pindah lane"* (perlu daftar rekonsiliasi eksplisit) | **7 / 10** | Revert 1 commit MV3 |
| **MV4** | **Retreat Disengagement & Target Reset** *(reset target monster yang mengejar unit mundur + implementasi opsi disengagement yang disetujui developer dari §9)* | `game_coordinator.gd`, `combat_engine.gd`, `monster_entity.gd`, `party_model.gd`, `deployment_composition.gd` | MV3 PASS & keputusan §9 (R1/R2/R3/R4) disetujui | `tests/test_mv4_retreat_disengagement.gd` (reset hanya monster terkait, tidak reset monster lain, tidak langsung re-lock ke unit mundur, re-acquire legal sesuai aturan disetujui) | Playtest manual: tekan `RETREAT` saat dikejar, verifikasi monster melepas target & beralih ke unit lain/Wall | Edge case: unit mundur di zona paling belakang / spam `RETREAT` | **5 / 10** | Revert 1 commit MV4 |
| **MV5** | **Large-Population Optimization (3.700 Monster) & M4B Integration** *(shared immutable static profile flyweight, active/queued/dead partition, staggered retarget scheduling, dirty-section snapshot, benchmark `100/300/500/1.000/2.467/3.700`)* | `monster_entity.gd`, `combat_engine.gd`, `game_coordinator.gd`, `navigation_service.gd`, `game_state_snapshot.gd` | MV4 PASS & fresh pre-optimization baseline | `tests/test_m4b_lategame_scaling_benchmark.gd` (`100..3.700` benchmark + deterministic parity + 0 leaks) | Desktop Headless automated benchmark *(Laptop 4 GB & Android tetap gerbang M5)* | Kebocoran immutability static flyweight atau perubahan hasil deterministik akibat staggered scheduling | **7 / 10** | Revert 1 commit MV5 |
| **MV6** | **Visual Sprite Movement & Frame-Rate Interpolation** *(membaca `prev_world_pos`/`world_pos` + `alpha`, proyeksi `WU → Camera B screen pixels`, pause freeze, zero WU text di player UI — dieksekusi saat scene visual dibuka)* | Layer presentasi visual (pra-Phase 9C / Phase 9C) | MV5 PASS + persetujuan Phase 9C | Automated interpolation & pause-freeze tests + visual inspection | Uji visual di Godot Editor (1x/2x/4x/Pause, crossing 6 zona tanpa teleport) | Kalibrasi `WU-to-pixel` terhadap ukuran sprite `32×32`/`48×48` & Boss `64×64`/`96×96` | **6 / 10** | Isolasi penuh di presentation layer |

### 16.2 Review Urutan M4B terhadap Migrasi Movement *(Rekomendasi Penting)*
Audit rencana M4B eksisting (§12.7.2 `plans/PHASE_9B_VISUAL_LAYOUT.md`) menunjukkan bahwa **M4B memiliki dua kelompok kerja yang sifatnya sangat berbeda**:
1. **Komponen M4B yang Independen dari Movement (Aman Dikerjakan Lebih Awal *atau* Digabung di MV5)**:
   - Shared immutable static profile flyweight (`monster_entity.gd`, memangkas ~`22–28 MB` RAM Wave 99).
   - Dirty-section snapshot updates saat `STATE_BATTLE` (`game_coordinator.gd`).
   - Pemisahan `active / queued / dead` di `GameCoordinator`.
2. **Komponen M4B yang Bergantung Erat pada Movement (TIDAK Efisien Jika Dikerjakan Sebelum Movement Prototype)**:
   - Optimasi spatial partitioning lama (`zone_buckets[1..6]` per-lane fixed-rail) dan cache `lane_target_front/rear` akan **segera usang** begitu free 2D movement + global path-distance targeting masuk.
   - Fresh pre-M4B benchmark yang dijalankan di atas loop diskret lama tidak lagi mewakili biaya nyata loop gerak kontinu + pathfinding!

**Rekomendasi Urutan**:
- **Opsi Urutan S1 (Direkomendasikan — Hindari Kerja Ganda)**:
  1. Eksekusi **MV1 → MV2 (Movement Foundation & Navigation Prototype)** terlebih dahulu untuk memvalidasi biaya nyata flow-field + gerak kontinu,
  2. Lanjutkan **MV3 → MV4 (Global Path-Distance Targeting & Retreat Disengagement)**,
  3. Gabungkan/eksekusi **M4B sebagai MV5** (flyweight + active/queued/dead + staggered retarget + dirty snapshot + benchmark `100..3.700` langsung pada mesin movement final),
  4. Lalu **M4C** (legacy safe cleanup) dan **M5** (profiling nyata Laptop 4 GB & Android).
- **Opsi Urutan S2 (Alternatif Jika RAM Wave 99 Ingin Diturunkan Segera)**:
  - Jalankan **M4B-Lite** (*hanya* flyweight static profile + dirty-section snapshot + active/dead partition, tanpa mengutak-atik spatial rail lama), lalu lanjut `MV1 → MV4 → benchmark ulang → M4C → M5`.

---

## 17. Risks & Unresolved Decisions Requiring Developer Approval

Seluruh keputusan berikut **belum dikunci** dan memerlukan persetujuan eksplisit developer sebelum implementasi dimulai:

1. **Kebijakan Retreat Disengagement (§9)**: Pilih **R1** (Timed Exclusion + tentukan durasi), **R2** (State-Based During Active Retreat), **R3** (Until Other Target/Wall), atau **R4** *(Rekomendasi: State-Based Retreat Exclusion + `retreat_epoch`, zero magic timer)*.
2. **Urutan M4B vs Movement Migration (§16.2)**: Pilih **Opsi S1** *(Rekomendasi: MV1–MV4 dulu, lalu M4B/MV5 di atas engine movement final agar tidak mengoptimasi loop rail lama)* atau **Opsi S2** *(M4B-Lite RAM/snapshot dulu, baru MV1–MV4)*.
3. **Simulation Fixed Timestep (`SIM_DT`)**: Konfirmasi kandidat **`10 Hz` (`0.10 s`)** vs **`20 Hz` (`0.05 s`)** untuk gerak kontinu (akan diuji trade-off CPU vs kehalusan pada benchmark MV2).
4. **Tie-Break Player Unit vs Wall**: Saat jarak path ke unit player sama persis dengan jarak path ke Wall (dalam toleransi `0.05 WU` / `5 centi-WU`), apakah **unit player selalu menang** *(rekomendasi)* atau ikut diundi acak bersama Wall?
5. **Rekonsiliasi Test Fixed-Lane Lama (`Phase 6E / Phase 8B / M3`)**: Beberapa test lama secara eksplisit menguji *"monster tidak pernah berpindah lane"* dan *"monster hanya menarget unit di lane yang sama"*. Konfirmasi bahwa saat **MV3** dimulai, test tersebut direkonsiliasi/diperbarui untuk mencerminkan aturan baru *Free 2D Cross-Zone Movement & Global Path-Distance Targeting* tanpa melemahkan jaminan Option A, Wall-only HP, atau reward 1×.
6. **Dimensi Medan WU & Kecepatan `WU/s` Awal (§4–§5)**: Konfirmasi apakah dimensi kandidat `36.0 × 28.0 WU` (6 zona `12 × 8 WU` + Approach `36 × 12 WU`) dan pemetaan kecepatan `1.2–3.6 WU/s` dapat dijadikan baseline awal MV1 (tetap data-driven dan dapat dituning sebelum Phase 9C).
7. **Konversi `WU → Screen Pixels` & Ukuran Sprite**: Tetap **belum dikunci** pada tahap ini; akan divalidasi saat integrasi visual MV6 / Phase 9C.

---

## 18. Acceptance Criteria for Future Implementation

Implementasi arsitektur movement baru hanya dinyatakan **PASS** apabila memenuhi seluruh kriteria berikut:
1. Seluruh posisi, jarak, jangkauan, dan kecepatan simulasi menggunakan **World Unit (`WU`)** internal; tidak ada nilai WU ditampilkan di UI player normal, dan simulasi 100% independen dari ukuran piksel/resolusi layar.
2. Monster bergerak kontinu 2D lintas seluruh **6 zona taktis** (`FRONT-L/C/R`, `REAR-L/C/R`) dan `OUTER_FIELD` tanpa teleport pada batas zona; `lane` dan `tactical_zone` terbarui otomatis sebagai klasifikasi turunan akurat.
3. Pemilihan target mengevaluasi seluruh Soldier/Hero terjangkau lintas zona berdasarkan **traversable path distance** terhadap kandidat dan Wall, tanpa batas jarak aggro (*luring/baiting* bekerja lintas seluruh medan).
4. Jarak seri dalam toleransi aman (`TIE_DISTANCE_EPSILON_WU` / *centi-WU*) memilih target secara acak deterministik ber-seed, **tidak reroll tiap tick**, dan 100% reproduksibel di automated tests.
5. `RETREAT` mereset target seluruh monster yang mengejar unit mundur (tanpa mereset monster lain) dan menjalankan kebijakan disengagement yang disetujui developer (§9) tanpa immediate re-lock bug.
6. Seluruh integritas individual M1–M4A tetap terjaga (`MonsterEntity` independen, Option A, Wall-only HP, batas tampilan 512 + full-population exact-`entity_id` targeting, 6 zona taktis tanpa Gate/Fortress cards, hidden-tab gating, reward 1×/kematian).
7. Benchmark otomatis pada `100 / 300 / 500 / 1.000 / 2.467 / 3.700` monster individual lolos tanpa degradasi tak terkendali dan tanpa memory leak (`0 LEAKS`), dengan profil perangkat nyata (Laptop 4 GB RAM & Android) diverifikasi pada gerbang M5.
8. Seluruh regression suite + Smoke Playtest lulus (`0 FAILED`, `0 LEAKS`).
