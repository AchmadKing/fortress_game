# Phase 9A — Visual Foundation & Asset Audit

> **Status**: `DRAFT / PENDING DEVELOPER REVIEW & APPROVAL`
> **Phase 9 Gate**: **Phase 9 — Visual / UI / Pixel Art Integration tetap `LOCKED / NOT STARTED`** hingga dokumen Phase 9A ini dan `plans/PHASE_9_ASSET_INVENTORY.md` ditinjau serta disetujui secara eksplisit oleh developer.
> **Baseline Codebase**: Commit `dd40dec` (`Phase 8 — Content Implementation: COMPLETED / CLOSED`).

Dokumen ini menyediakan hasil audit visual/teknis repository saat ini, spesifikasi visual **Modern Pixel Art** dengan kamera **Camera B — Vertical-Centered Isometric**, alur produksi aset manual oleh developer, struktur folder aset Godot, serta rencana *Visual Vertical Slice* sebagai fondasi sebelum implementasi Phase 9B dimulai.

---

## 1. Audit Repository & Arsitektur Visual Saat Ini

Seluruh temuan berikut diverifikasi langsung dari file repository saat ini (tanpa asumsi):

### 1.1 Versi Godot & Konfigurasi `project.godot`
- **Godot Engine Terpasang**: `4.7.2.stable.official.ed1daf0bf` (`config_version=5`).
- **Status `project.godot` Ter-commit (`HEAD`)**:
  - Hanya berisi `[application] config/name="fortress_game"` (working copy lokal menambahkan `config/features=PackedStringArray("4.7")`).
  - **Belum ada `[display]`**: saat ini jatuh ke default Godot (**1152 × 648**, `stretch/mode="disabled"`, `stretch/aspect="keep"`, orientasi belum dikunci ke landscape).
  - **Belum ada `[rendering]`**: saat ini jatuh ke default texture filter **`Linear`** (akan memburamkan sprite pixel art jika tidak diatur ke **`Nearest`** pada Phase 9B).
  - **Belum ada `application/run/main_scene`**: scene prototipe dijalankan secara manual.
- **Aturan Phase 9A**: `project.godot` **tidak diubah** pada Phase 9A; rekomendasi perubahan konfigurasi dicatat pada Bagian 3A untuk persetujuan sebelum Phase 9B.

### 1.2 Struktur Scene Saat Ini
Terdapat **1 file scene (`.tscn`)** di seluruh repository:
- `scenes/prototype/main_prototype.tscn`
  ```text
  MainPrototype (Node — scripts/presentation/scenes/main_prototype.gd)
  ├── GameController (Node — scripts/presentation/controllers/game_controller.gd)
  └── PrototypeDebugView (Control, full-rect — scripts/presentation/views/prototype_debug_view.gd)
  ```
- **Tidak ada** scene battlefield `Node2D` terpisah, **tidak ada** `Camera2D`, **tidak ada** `TileMapLayer`, **tidak ada** `Sprite2D` / `AnimatedSprite2D`, **tidak ada** `CanvasLayer` HUD terpisah, dan **tidak ada** Godot `Theme` / `.tres` resource.

### 1.3 Arsitektur UI Manajemen & Referensi Wireframe
- **Referensi Wireframe Low-Fi**: Diarsipkan di `docs/design/wireframes/fortress-main-screen/` (`Main.dc.html`, `README.md`, artboard landscape `960 × 440` — dokumentasi desain, bukan kode runtime).
- **Implementasi UI Prototipe Saat Ini (`PrototypeDebugView`, 5.406 baris)**:
  - Dibangun 100% secara prosedural dengan node `Control` native Godot (`PanelContainer`, `VBoxContainer`, `HBoxContainer`, `GridContainer`, `HFlowContainer`, `Button`, `Label`, `ProgressBar`, `RichTextLabel`).
  - Reaktif penuh terhadap sinyal `GameCoordinator.state_changed(snapshot: GameStateSnapshot)` dengan **0 polling `_process()`**.
  - **Global Header Ringkas**: 5 sumber daya kanonikal (`Gold`, `Monster Core`, `Monster Material`, `Basic Material`, `Rare Material`), `Population`, `Day X | Wave Y`, `[STATE]`, tombol `[NEXT DAY]`, dan tag `[DEFICIT]`.
  - **Left Sidebar — 9 Halaman Disetujui**: `BENTENG`, `RAKYAT`, `PASUKAN`, `HERO`, `BLACKSMITH`, `MARKET`, `PERBAIKAN_BENTENG`, `BATTLE`, `DEBUG`.
  - **Standar Sentuh Mobile**: `MIN_TOUCH_TARGET = Vector2(44, 44)` telah ditegakkan pada tombol interaktif dan diverifikasi di test otomatis.
  - **Overlay & Modal**: `[VIEW BATTLE LOG]` modal, `RESULT` overlay, dan `GAME_OVER` overlay.

### 1.4 Implementasi Logis 6 Zona Pertahanan & Wall-Only HP Saat Ini
Medan laga logis yang telah disetujui dan berjalan di runtime (`DeploymentComposition`, `GameCoordinator`, `CombatEngine`, `PrototypeDebugView`):
- **Lapisan A — Northern Enemy Approach Area (`OUTER_FIELD`, `tactical_zone = 0`)**:
  - Berada di sisi **Utara**, **di luar** 6 zona pertahanan player.
  - Musuh tidak pernah spawn di dalam Zona 1–6; musuh bergerak dari **NORTH → SOUTH** melewati tahap pendekatan `FAR → MID → NEAR` pada 3 jalur konsisten (`LEFT`, `CENTER`, `RIGHT`).
- **Lapisan B — 6 Zona Pertahanan Player (`tactical_zone = 1..6`, 3 Lanes × 2 Depth Rows)**:
  - **Row 0 (Front / Utara)**: `Zone 1 (FRONT-L)`, `Zone 2 (FRONT-C)`, `Zone 3 (FRONT-R)`
  - **Row 1 (Rear / Selatan, dekat Wall)**: `Zone 4 (REAR-L)`, `Zone 5 (REAR-C)`, `Zone 6 (REAR-R)`
  - **Lane Persistence**:
    - `LEFT`: `Approach LEFT → Zone 1 → Zone 4 → Wall`
    - `CENTER`: `Approach CENTER → Zone 2 → Zone 5 → Wall`
    - `RIGHT`: `Approach RIGHT → Zone 3 → Zone 6 → Wall`
- **Lapisan C — ONE Unified Wall HP**:
  - `GameCoordinator.get_wall_summary()` menyatukan otoritas HP pertahanan gameplay pada `FortressModel.current_hp / max_hp` (mencakup gerbang secara konseptual — tidak ada bar terpisah untuk Gate/Fortress/Defense Line di gameplay UI).
- **Jembatan Kompatibilitas Domain Legacy (Tetap Dipertahankan)**:
  - `BattlefieldZone` (7 konstanta internal Phase 6A) dan field internal `FortressModel.wall_hp` / `gate_hp` tetap dipertahankan sebagai jembatan kompatibilitas internal (`DeploymentComposition.tactical_zone_to_canonical()` & `canonical_to_tactical_zone()`) untuk zero-regression test Phase 1–7 dan telemetri `DEBUG`. Presentasi Phase 9 **hanya** menampilkan 3 lapis visual kanonikal di atas (Approach North + 6 Defensive Zones + 1 Wall).

### 1.5 Audit Direktori Aset & Sumber Daya Terimpor
- Direktori eksisting: `assets/art/.gitkeep`, `assets/audio/.gitkeep`, `assets/fonts/.gitkeep`, `ui/.gitkeep`, `systems/.gitkeep`, `scenes/.gitkeep`.
- **Total Aset Visual / Audio / Font Terimpor Saat Ini**:
  - Gambar / Sprite / Tileset (`.png`, `.webp`, `.svg`): **0**
  - Resource Animasi / Theme (`.tres`, `.res`): **0**
  - Audio (`.wav`, `.ogg`, `.mp3`): **0**
  - Font Kustom (`.ttf`, `.otf`): **0**

### 1.6 Suite Test Otomatis & Smoke Command Saat Ini
- **Total Script Test**: **41 script** di `tests/` (**40** unit & integration suites = **1.592 tests PASS** + **1** Scene Smoke Playtest).
- **Perintah Smoke Test Headless**:
  ```powershell
  & "<GODOT_CONSOLE_EXE>" --headless --path "d:\fortress_game" --script "res://tests/test_playtest_smoke.gd"
  ```
- **Suite UI & Prototype Penting untuk Regresi Phase 9**:
  - `tests/test_playtest_smoke.gd`
  - `tests/test_prototype_wireframe_ui.gd` (40 tests)
  - `tests/test_prototype_refinement_v2.gd` (23 tests)
  - `tests/test_phase6f_tactical_battle_ui.gd` (75 tests)
  - `tests/test_phase7f_economy_merchant_ux.gd` (50 tests)
  - `tests/test_phase8e_content_integration.gd` (24 tests)
  - `tests/test_phase8f_balance_verification.gd` (24 tests)

---

## 2. Arah Visual yang Disetujui & Batasan Gameplay

### 2.1 Keputusan Visual Terkunci (FINAL)
1. **Art Style**: **Modern Pixel Art** — atmosfer benteng fantasi abad pertengahan (*medieval fantasy fortress*), kerapatan piksel (*texel density*) seragam `1:1` di seluruh objek dunia, *selective tinted dark outline* (hindari hitam pekat `#000000` murni; gunakan bayangan gelap terwarna seperti `#14101c` / `#1b1521`), shading 3–4 tingkat yang tajam (*hue-shifted highlights & shadows*), palet warna terkendali (latar medan sedikit terdesaturasi agar unit, efek serangan, dan proyektil langsung menonjol pada layar mobile landscape).
2. **Kamera Medan Tempur**: **Camera B — Vertical-Centered Isometric** (*FINAL*) — proyeksi isometrik `2:1` yang memposisikan **Northern Approach di atas-tengah** dan **Wall di bawah-tengah** komposisi layar agar pergerakan musuh **NORTH → SOUTH** dan 3 lane (`LEFT`, `CENTER`, `RIGHT`) mudah diikuti secara visual pada layar mobile landscape.
3. **Produksi Aset**: **100% manual oleh developer** menggunakan perangkat lunak pixel art pilihan developer sendiri. Antigravity tidak menghasilkan gambar/sprite dan tidak memilih aplikasi pixel art untuk developer.

### 2.2 Aturan Tegas Pemisahan Presentasi vs Gameplay
> [!IMPORTANT]
> **Isometric adalah keputusan presentasi visual semata.**
> Integrasi visual Phase 9 **TIDAK BOLEH** mengubah logika gameplay, formula combat, ekonomi, hero, enemy, maupun wave:
> - Tetap tepat **3 logical lanes** (`LEFT`, `CENTER`, `RIGHT`).
> - Tetap tepat **2 depth rows** (`FRONT`, `REAR`).
> - Tetap tepat **6 logical defense zones** (`Zone 1..6`).
> - Musuh tetap datang dari **NORTH menuju SOUTH** melalui Northern Approach Area di luar Zona 1–6.
> - Tetap **ONE Wall HP authority** (`get_wall_summary()`).
> - Seluruh aturan pergerakan Party 1, serdadu agregat, 7 perintah komandan, dan simulasi tick deterministik tetap menjadi otoritas tunggal (`CombatEngine` / `GameCoordinator`).

### 2.3 Target Arsitektur Pemisahan Layer (Referensi Phase 9B+)
```text
GameCoordinator (Domain & Simulation — Single Source of Truth)
        │  signal: state_changed(snapshot: GameStateSnapshot)
        ▼
GameController (Intent API — Read/Write Boundary)
        ├───────────────────────────────────────────┐
        ▼                                           ▼
BattlefieldIsoView (Node2D + Camera2D)       GameHUD / ManagementUI (CanvasLayer + Control)
├── TerrainLayer (TileMapLayer, 64×32 iso)   ├── GlobalHeader (Resources, Pop, Day/Wave)
├── ZoneOverlayLayer (Zone 1..6 highlights)  ├── SidebarNav (9 Approved Pages)
├── ShadowLayer (unit ground shadows)        ├── PagePanels (Management / Battle Controls)
├── EntitiesLayer (y_sort_enabled = true)    └── Modals & Overlays (Battle Log, Result, GameOver)
│   ├── WallVisual (south fortification)
│   ├── HeroSprites & SoldierSquadSprites
│   └── GroundEnemySprites & BossSprite
├── AirEntitiesLayer (Bat / Bloodwing hover)
└── VfxLayer (Projectiles, Slashes, Floating VFX)
```
*Catatan: `BattlefieldIsoView` bersifat **read-only observer** terhadap `GameStateSnapshot`; animasi dan interpolasi gerak murni kosmetik di atas posisi zona logis.*

---

## 3. Spesifikasi Visual Teknis

### 3.A Resolusi, Rasio Aspek & Pixel Density

#### Evaluasi Pengaturan Saat Ini
Saat ini `project.godot` tidak mendefinisikan `[display]`, sehingga Godot memakai `1152×648` tanpa stretch dan filter `Linear`. Selain itu, UI prototipe existing (`PrototypeDebugView`) serta test UI Phase 3–8 bergantung pada ukuran tombol sentuh minimum `44 × 44` px dan lebar panel ~`960–1280` px.

#### Perbandingan Opsi Resolusi Dasar (Android Mobile Landscape — **BELUM FINAL / BELUM DIVALIDASI DI GODOT**)

| Opsi | Base Viewport | Effective World Pixel Canvas | Kelebihan | Trade-Off / Risiko |
| :--- | :---: | :---: | :--- | :--- |
| **Opsi A (Rekomendasi Awal — BELUM DIVALIDASI DI GODOT)** | **`1280 × 720`** (`16:9`, `canvas_items`, `expand`) | **`640 × 360`** via `Camera2D.zoom = Vector2(2, 2)` | 1. Kompatibel penuh dengan layout UI existing & target sentuh `≥ 44×44` px tanpa merusak test.<br>2. Pixel art dunia tetap digambar di kanvas ringkas `640×360` (hemat tenaga produksi manual, faktor skala integer `2×` ke 720p & `3×` ke 1080p).<br>3. Teks & angka manajemen (Gold, HP, Wave, Hero detail) tetap sangat tajam dan mudah dibaca di layar HP 6"–7". | Membutuhkan disiplin skala `2×` pada ikon/panel pixel-art UI (`16×16` → render `32×32`, `9-slice` skala `2×`) agar harmoni visual UI dan dunia tetap konsisten; belum diuji langsung di Godot viewport. |
| **Opsi B (Pure Low-Res Pixel Viewport)** | `640 × 360` (`16:9`, `viewport`, `keep`/`expand`) | `640 × 360` (`zoom = 1×`) | Pixel grid seragam mutlak antara dunia dan UI tanpa pengecualian. | Semua UI manajemen 9 halaman & `MIN_TOUCH_TARGET = 44×44` tidak muat di 360px tinggi (memaksa refactor besar layout UI & test) serta teks panjang sulit dibaca pada font bitmap kecil di layar HP. |
| **Opsi C (High-Res Pixel Art)** | `960 × 540` (`16:9`, `canvas_items`, `expand`) | `960 × 540` (`zoom = 1×`) | Ruang ekstra di layar medan laga. | Beban menggambar manual naik ~2.25× (tile harus `96×48`, karakter `48×48`–`64×64`), sprite terasa lebih kecil di layar mobile 6". |

#### Rekomendasi Konfigurasi Proyek (Kandidat — **BELUM FINAL / BELUM DIVALIDASI DI GODOT** — Belum Diterapkan ke `project.godot`)
- **Base Viewport (Rekomendasi — BELUM DIVALIDASI DI GODOT)**: `1280 × 720` (`16:9`, landscape mobile).
- **Target Rasio Aspek Mobile yang Harus Diuji**:
  - `1280 × 720` = **`16:9`** (baseline standar)
  - `1560 × 720` = **`19.5:9`** (smartphone modern layar lebar)
  - `1600 × 720` = **`20:9`** (smartphone ultrawide)
- **Window Orientation (Android)**: `sensor_landscape` (hanya landscape).
- **Stretch Mode (Kandidat — Belum Final)**: `canvas_items` dengan `stretch/aspect = "expand"` (menyesuaikan layar `16:9`, `19.5:9`, dan `20:9` tanpa *black bar* vertikal; area battlefield ekstra di kiri/kanan menampilkan dekorasi pinggiran medan tempur, sementara HUD menempel ke *safe anchors*).
- **World Pixel Scale (Kandidat — Belum Final)**: `2×` (`Camera2D.zoom = Vector2(2, 2)` → kanvas efektif medan tempur `640 × 360` texel; seluruh sprite dunia & tile `1:1` texel density).
- **UI Pixel Scale**: Aset UI pixel art (ikon `16×16`, 9-slice panel, tombol) dirender pada skala integer `2×` (`32×32` px di layar `1280×720`) dengan `texture_filter = Nearest` dan tombol interaktif minimum `44 × 44` px (`48 × 48` px ideal di Android).
- **Texture Filtering & Rendering (Kandidat — Belum Final)**:
  - `rendering/textures/canvas_textures/default_texture_filter = 0` (`Nearest`)
  - `rendering/2d/snap/snap_2d_transforms_to_pixel = true`
  - `rendering/2d/snap/snap_2d_vertices_to_pixel = true`
  - Renderer mobile: `gl_compatibility` atau `mobile` (ringan untuk hardware terbatas & Android mid/low-end).

---

### 3.B Spesifikasi Grid Isometrik — Camera B (Vertical-Centered Isometric — FINAL)

#### 1. Dimensi Tile & Rasio Proyeksi
- **Dimensi Tile Dasar**: **`64 × 32` px** (rasio dimetrik klasik `2 : 1` — menghasilkan garis diagonal bersih `2 px horizontal : 1 px vertikal` tanpa artefak tangga).
- **Konstanta Proyeksi**: `TILE_W = 64`, `TILE_H = 32`, `HALF_W = 32`, `HALF_H = 16`.
- **Target Komposisi Camera B (FINAL)**:
  - **Northern Approach** berada di **atas-tengah** komposisi layar.
  - **Wall** (satu-satunya objek HP pertahanan) berada di **bawah-tengah** komposisi layar.
  - Titik tengah Northern Approach dan titik tengah Wall berada pada **satu garis vertikal komposisi layar** (`screen_x == center_x`).
  - Arah pergerakan musuh tetap **NORTH → SOUTH**, dengan 3 lane (`LEFT`, `CENTER`, `RIGHT`) terpisah dan mudah diikuti secara visual tanpa mengubah `tactical_zone`, ID Zone 1–6, lane, depth row, atau posisi domain.

#### 2. Evaluasi Matematis Transformasi Proyeksi & Framing Camera B
Mengubah *offset* kamera semata pada proyeksi diagonal standar `(u - v) * HALF_W, (u + v) * HALF_H` **tidak** menghasilkan orientasi Camera B: jika sumbu kedalaman dipetakan langsung ke `+v` saja, pusat Approach `(u=2.5, v=0.5)` dan pusat Wall `(u=2.5, v=6.0)` akan bergeser horizontal sebesar `Δx = -176 px` (`Δy = +88 px`, miring diagonal), dan memutar seluruh raster pixel art sebesar `atan(2) ≈ 63.435°` di layar akan merusak ketajaman *pixel-grid* 2:1.

Solusi matematis yang mempertahankan **proyeksi isometrik 2:1 murni tanpa distorsi rotasi piksel** sekaligus **dapat dibalik (*invertible*) secara eksak** adalah perubahan basis pada **layer presentasi** antara koordinat taktis `(lx, dy)` dan koordinat tile isometrik standar Godot `(u, v)`:
- **`lx`** = sumbu lane (LEFT → CENTER → RIGHT, simetris di sekitar `0`, mis. `LEFT: [-3..-1)`, `CENTER: [-1..+1)`, `RIGHT: [+1..+3)`).
- **`dy`** = sumbu kedalaman **NORTH → SOUTH** (`Approach: [0..2)`, `Front Row Zone 1..3: [2..4)`, `Rear Row Zone 4..6: [4..6)`, `Wall Line: [6..7]`).

Transformasi basis dari `[dy, lx]^T` ke koordinat tile isometrik 2:1 `[u, v]^T` dengan matriks `[[1, 1], [1, -1]]` (`det = -2 ≠ 0 (|det| = 2)`, bijektif):
```text
u = dy + lx
v = dy - lx
```
Proyeksi **Tile `(u, v)` → Screen (World 2D)** menggunakan `TileMapLayer` isometrik `64 × 32` standar tanpa rotasi sprite:
```text
screen_x = origin_x + (u - v) * HALF_W   = origin_x + lx * TILE_W
screen_y = origin_y + (u + v) * HALF_H   = origin_y + dy * TILE_H
```
Verifikasi vertikal-tengah Camera B:
- Pusat Northern Approach (`lx = 0, dy = 1.0` → `u = 1.0, v = 1.0`): `screen_x = origin_x`, `screen_y = origin_y + 32`.
- Pusat Wall (`lx = 0, dy = 6.5` → `u = 6.5, v = 6.5`): `screen_x = origin_x`, `screen_y = origin_y + 208`.
- Kedua titik berada tepat pada garis vertikal `screen_x == origin_x`!

Transformasi invers **Screen → Tile `(u, v)` → Koordinat Taktis `(lx, dy)`** (untuk klik/tap pemilihan zona oleh player; tetap mendukung kompensasi `Camera2D` offset/zoom atau rotasi presentasi opsional melalui invers transformasi 2D):
```text
world_pt = camera_canvas_transform.affine_inverse() * screen_pt
dx = world_pt.x - origin_x
dy_scr = world_pt.y - origin_y
u  = (dx / HALF_W + dy_scr / HALF_H) * 0.5
v  = (dy_scr / HALF_H - dx / HALF_W) * 0.5
lx = (u - v) * 0.5
dy = (u + v) * 0.5
```
*Catatan Komposisi & Orientasi Lane Camera B*: Sesuai rumus proyeksi `screen_x = origin_x + 64 * lx` dan `screen_y = origin_y + 32 * dy`, nilai `lx` menentukan posisi horizontal lane sedangkan `dy` menentukan progres kedalaman secara vertikal. Akibatnya, ketiga lane (`LEFT`, `CENTER`, `RIGHT`) masing-masing memiliki **centerline vertikal** yang jelas dan terpisah pada komposisi layar (`origin_x - 128`, `origin_x`, `origin_x + 128`), dengan musuh bergerak lurus **NORTH → SOUTH** dari Northern Approach (atas-tengah) menuju Wall (bawah-tengah). Tile diamond `64 × 32` tetap menampilkan karakteristik proyeksi isometrik `2:1`; kedalaman visual diperkuat melalui bentuk tile isometrik, shading, elevasi parapet/bastion, dan dekorasi — **tanpa menggeser posisi logis lane dan tanpa menambahkan stagger yang membuat jalur musuh sulit dilacak**. Presentasi visual tidak boleh mengubah identitas `tactical_zone`, lane, depth row, maupun koordinat domain. **Framing final Camera B wajib dibuktikan terlebih dahulu melalui layout/diagram teknis non-final pada awal Phase 9B sebelum pembuatan scene Godot.**

#### 3. Pemetaan Eksak 6 Zona Logis + Approach + Wall (Presentation Coordinates)
Sebagai **kandidat awal** (*harus diuji kepadatan unitnya pada Visual Vertical Slice*), setiap zona pertahanan direpresentasikan pada klaster tile isometrik `2 × 2` (`128 × 64` px diamond footprint) tanpa mengubah identitas domain (`tactical_zone 1..6`, `OUTER_FIELD`, `LEFT/CENTER/RIGHT`):

| Elemen Logis (Domain Tetap) | `tactical_zone` | Lane | Pusat Taktis `(lx, dy)` | Pusat Tile Iso `(u, v)` | Peran Visual (Camera B) |
| :--- | :---: | :---: | :---: | :---: | :--- |
| Approach LEFT | `0` (`OUTER_FIELD`) | `LEFT` | `(-2.0, 1.0)` | `(-1.0, 3.0)` | Koridor utara kiri (atas-kiri; `FAR→MID→NEAR`) |
| Approach CENTER | `0` (`OUTER_FIELD`) | `CENTER` | `( 0.0, 1.0)` | `( 1.0, 1.0)` | Koridor utara tengah (**atas-tengah**; + jalur spawn Boss `Dullahan`) |
| Approach RIGHT | `0` (`OUTER_FIELD`) | `RIGHT` | `(+2.0, 1.0)` | `( 3.0, -1.0)` | Koridor utara kanan (atas-kanan) |
| **Zone 1 (FRONT-L)** | `1` | `LEFT` | `(-2.0, 3.0)` | `( 1.0, 5.0)` | Zona pertahanan depan kiri |
| **Zone 2 (FRONT-C)** | `2` | `CENTER` | `( 0.0, 3.0)` | `( 3.0, 3.0)` | Zona pertahanan depan tengah |
| **Zone 3 (FRONT-R)** | `3` | `RIGHT` | `(+2.0, 3.0)` | `( 5.0, 1.0)` | Zona pertahanan depan kanan |
| **Zone 4 (REAR-L)** | `4` | `LEFT` | `(-2.0, 5.0)` | `( 3.0, 7.0)` | Zona pertahanan belakang kiri (dekat Wall) |
| **Zone 5 (REAR-C)** | `5` | `CENTER` | `( 0.0, 5.0)` | `( 5.0, 5.0)` | Zona pertahanan belakang tengah (depan gerbang Wall) |
| **Zone 6 (REAR-R)** | `6` | `RIGHT` | `(+2.0, 5.0)` | `( 7.0, 3.0)` | Zona pertahanan belakang kanan (dekat Wall) |
| **Wall (Unified HP)** | — | `L / C / R` | `( 0.0, 6.5)` | `( 6.5, 6.5)` | Tembok benteng membentang di sisi **bawah-tengah** (dengan motif gerbang tengah pada lane `CENTER`) |

#### 4. Estimasi Footprint Layar (Kandidat Awal untuk Kanvas Efektif `640 × 360` — Belum Divalidasi di Godot)
Untuk rentang aktif 3 lane (`lx ∈ [-3..+3]`) × kedalaman `dy ∈ [0..7]` pada tile `64 × 32`:
- **Estimasi lebar papan aktif**: `6 × 64 = 384 px` (+ tepi diamond isometrik `~64 px` = `~448 px`) — menyisakan `~96 px` di kiri & kanan pada kanvas `640 px` (dan lebih lebar lagi pada rasio mobile `19.5:9` / `20:9`) untuk dekorasi pinggiran dan panel samping.
- **Estimasi tinggi papan aktif**: `7 × 32 = 224 px` + tinggi struktur Wall & puncak sprite (`~48–56 px`) = **`~272–280 px`** — memberi ruang untuk header HUD atas dan kontrol perintah bawah, **namun kelapangan kepadatan unit tetap wajib divalidasi secara nyata pada Visual Vertical Slice Phase 9B**.

#### 5. Posisi Unit, Depth Sorting & Pergerakan Musuh
- **Sub-Slot Posisi Unit dalam 1 Zona (Kandidat — Wajib Diuji Kepadatannya)**:
  - Sisi selatan zona (`+dy` lebih dekat ke Wall): Slot **Defender** (Party 1 hingga 4 hero diposisikan dalam formasi mikro terpisah; regu Soldier agregat ditampilkan sebagai cluster 1–3 sprite representatif + badge kuantitas `xN`).
  - Sisi utara zona (`-dy` lebih dekat ke Approach): Slot **Enemy Group** (berhadapan dengan defender pada lane yang sama; grup besar menampilkan 1–3 sprite representatif + badge kuantitas `xN` agar performa mobile ringan).
  - *Catatan Audit*: Apakah footprint `128 × 64` px per zona cukup lega untuk skenario terpadat (4 Hero + Soldier squad + beberapa grup musuh + Golem/Boss + Air unit) **belum terbukti** dan menjadi kriteria uji wajib pada Visual Vertical Slice (lihat Bagian 5).
- **Pivot & Depth Sorting**:
  - Seluruh sprite entitas menggunakan **foot pivot** di tengah-bawah (`origin = bottom-center` di kaki kontak tanah).
  - `EntitiesLayer.y_sort_enabled = true` mengurutkan kedalaman secara otomatis dan deterministik berdasarkan koordinat `Y` kaki (unit di sisi Utara / Approach lebih jauh di belakang, unit di sisi Selatan / Wall lebih dekat di depan).
  - Urutan layer `z_index` tetap: `0` Terrain (`TileMapLayer`) → `1` Zone Borders & Ground Shadows → `2` Y-Sorted Ground Units & Wall → `3` Aerial Units (`Bat`, `Bloodwing Bat`: bayangan di `Y` tanah, sprite melayang `-12` s/d `-16` px di atasnya) → `4` Projectiles & VFX → `5` World HP/Status micro-bars.
- **Representasi Pergerakan Musuh**:
  - Ketika `CombatEngine` memajukan `EnemyGroup` satu langkah pada lane-nya (`Approach FAR → MID → NEAR → Front Zone → Rear Zone → Wall Contact`), lapisan visual menginterpolasi posisi sprite dari **atas (North) ke bawah (South)** secara mulus (`Tween`, durasi proporsional kecepatan `1x/2x/4x`, jeda otomatis saat `PAUSE`) sambil memainkan animasi `walk` lalu `attack` saat kontak. Logika tick tetap 100% deterministik.

---

### 3.C Spesifikasi Sprite & Aset Grafis

Seluruh ukuran di bawah dinyatakan dalam **piksel asli (*native texels*)** sebelum skala render (kandidat `2×`; ukuran final kanvas Hero/Boss dan jumlah arah hadap masih **belum final**). Katalog Phase 8B memiliki tepat **5 Basic Enemies** (`Goblin`, `Skeleton`, `Orc`, `Golem`, `Bat`), **5 Elite Enemies**, dan **1 Boss** (`Dullahan`).

| Kategori Aset | Kanvas Rekomendasi | Tinggi Figur Efektif | Pivot / Anchor | Arah Hadap (*Facing* — Camera B) | Catatan Teknis |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **Soldier** (Representatif) | `32 × 32` px | 20–24 px | `(16, 28)` | Menghadap **North** (ke arah atas / musuh; opsi 3/4 belakang-samping) | 1 sprite utama (Swordsman) untuk P0; varian Shield/Spear/Archer opsional P2. |
| **Heroes (6)** *(Ukuran kanvas belum final)* | `32 × 32` px *(kandidat alternatif: `48 × 48` px untuk ayunan senjata/jubah lebar)* | 24–26 px | `(16, 28)` / `(24, 42)` | Menghadap **North** (ke arah atas / musuh; jumlah arah hadap belum final) | Tinggi tubuh konsisten antar 6 hero; siluet dan warna jubah/senjata harus langsung membedakan peran (Tank, Bruiser, Archer, Mage, Priest, Burst). |
| **Basic Enemies — 5 Total** *(4 ukuran standar: `Goblin`, `Skeleton`, `Orc`, `Bat`)* | `32 × 32` px | Goblin 16–18 px, Bat 16–20 px, Skeleton 22–24 px, Orc 26–28 px | `(16, 28)` | Menghadap **South** (ke arah bawah / Wall) | 4 dari 5 Basic Enemy Phase 8B; `Bat` digambar melayang di bagian atas kanvas dengan shadow terpisah di titik kaki. |
| **Basic Enemies — 5 Total** *(1 ukuran besar: `Golem`)* | `48 × 48` px | 34–38 px | `(24, 42)` | Menghadap **South** (ke arah bawah / Wall) | Basic Enemy ke-5 dari katalog Phase 8B (`enemy.golem`); membutuhkan kanvas lebih besar karena siluet batu tebal & bahu lebar. |
| **Elite Enemies (5)** (`Goblin Warlord`, `Skeleton Knight`, `Orc Berserker`, `Crystal Golem`, `Bloodwing Bat`) | `48 × 48` px *(Crystal Golem kandidat `64 × 64` px)* | 26–42 px | `(24, 42)` / `(32, 56)` | Menghadap **South** (ke arah bawah / Wall) | Wajib memiliki penanda visual Elite jelas (jubah/panji, kristal bercahaya, aura darah, baju zirah bertanduk) agar langsung dibedakan dari Basic di layar HP. |
| **Boss** (`Dullahan — The Headless Knight`) *(Ukuran kanvas belum final)* | `64 × 64` px *(kandidat alternatif: `96 × 96` px jika berkuda/tebasan lebar)* | 48–56 px | `(32, 56)` / `(48, 84)` | Menghadap **South** (ke arah bawah / Wall) | Siluet kepala terpisah/api spektral biru-ungu; dukungan visual untuk Phase 2 (aura menyala) & Resurrection. |
| **Ground & Terrain Tiles** | `64 × 32` px | — | Center `(32, 16)` | Isometrik `2:1` (Camera B) | Seamless tiling, kontras rendah agar unit mudah dibaca. |
| **Wall Modular Segments** | `64 × 64` px *(footprint `64 × 32`, parapet +32 px)* | 32–40 px vertikal | `(32, 48)` | Mengikuti garis bawah-tengah Wall (proyeksi isometrik `2:1`) | 3 state kerusakan: Intact (`>60%`, **P0**), Damaged (`25–60%`, **P1**), Critical (`<25%`, **P1**). |
| **Wall Central Gatehouse** | `128 × 96` px *(footprint 2 tile)* | 56–64 px vertikal | `(64, 80)` | Tengah Wall (`CENTER` lane, bawah-tengah) | Motif visual gerbang bagian dari ONE Unified Wall (`Intact` = **P0**; `Damaged`/`Critical` = **P1**; bukan HP bar terpisah). |
| **Environment Props** | `32 × 32` s/d `64 × 64` px | Bervariasi | Bottom-center | Isometrik `2:1` | Batu, rumput, banner, obor/brazier, pepohonan pinggir medan. |
| **Hero Portraits (UI)** | `48 × 48` px *(atau `32 × 32` px)* | Bust/Kepala-Bahu | Top-left UI | Menghadap 3/4 kanan | Digunakan di Hero Roster, Hero Detail, Recruitment, Party 1 bar. |
| **Equipment Icons** | `16 × 16` px *(render `32 × 32`)* | Full icon | Center | 45° diagonal klasik | 1px outline gelap terwarna; mudah dibedakan pada latar panel gelap. |
| **UI & Resource Icons** | `16 × 16` px *(render `32 × 32`)* | Full icon | Center | Datar / frontal | Gold, 3 Monster Core, 11 Monster Material, Basic/Rare Material, 9 Sidebar Icons, 7 Command Icons. |
| **Visual Effects (VFX)** | `16 × 16` / `32 × 32` / `64 × 64` px | Sesuai tipe | Center / Foot | Sesuai arah | Gunakan warna kontras tinggi; hindari alpha gradient blur agar tetap murni Modern Pixel Art. |

---

### 3.D Spesifikasi Animasi

Seluruh sprite sheet diekspor sebagai **horizontal strip PNG-32 RGBA** (1 file per animasi) dengan ukuran frame konstan tanpa padding acak sehingga mudah diimpor menjadi `SpriteFrames` di Godot:

| State Animasi | Jumlah Frame | Target FPS | Loop | Berlaku Untuk | Catatan Teknis |
| :--- | :---: | :---: | :---: | :--- | :--- |
| `idle` | 4 | 6–8 FPS | Ya | Semua karakter (Soldier, 6 Heroes, 10 Enemies, Boss) | Gerak napas halus / kepakan sayap (`Bat`, `Bloodwing Bat`) / nyala api (`Dullahan`). |
| `walk` | 4–6 | 8–10 FPS | Ya | Semua karakter | Siklus langkah/terbang sinkron dengan pergerakan antar zona. |
| `attack` | 4–6 | 10–12 FPS | Tidak | Semua karakter | Frame 1: *anticipation*, Frame 2–3: *impact/release* (penanda hit/spawn proyektil), Frame 4–6: *recovery*. |
| `hit` | 2 | 10–12 FPS | Tidak | Semua karakter | *Recoil* singkat + *flash* warna terang (~0.16–0.20 detik). |
| `death` | 4–6 | 8–10 FPS | Tidak | Semua karakter | Jatuh / hancur / larut menjadi asap tulang; berhenti di frame terakhir sebelum *fade-out*. |
| `skill` | 4–6 | 10–12 FPS | Tidak | 6 Heroes, Boss `Dullahan` | Pose unik skill (`Iron Wall`, `Vanguard Strike`, `Precise Shot`, `Arcane Burst`, `Dawn Heal`, `Shadow Mark`, `Headless Charge`). |
| `revive` | 4–6 | 8–10 FPS | Tidak | `Skeleton Knight`, `Dullahan` | Rekonstruksi tulang / kebangkitan (mendukung trait `Undead Revive` & Boss `Resurrection`). |
| `phase2_idle` / `aura` | 4 | 8–10 FPS | Ya | `Dullahan` Phase 2, `Orc Berserker`, `Crystal Golem`, `Goblin Warlord` | Dapat berupa overlay VFX terpisah agar tidak menggandakan seluruh sprite sheet karakter. |
| `projectile` | 2–4 | 10–12 FPS | Ya | Arrow, Shadow Arrow, Arcane Bolt, Holy Bolt | Diikuti animasi `impact` 3–4 frame saat mengenai target. |
| `healing` | 4–6 | 10 FPS | Tidak | `Seraphine` (`Dawn Heal`), `Bloodwing Bat` (`Blood Drain`) | Partikel cahaya emas naik (heal) & energi merah masuk (blood drain). |

---

## 4. Alur Produksi Aset Manual (Manual Asset Production Workflow)

Seluruh aset pixel art final dibuat secara manual oleh developer menggunakan perangkat lunak pixel art pilihan developer sendiri.

```text
Visual Specification (Phase 9A — Dokumen ini)
        ↓
Developer Creates Assets (Manual oleh Developer)
        ↓
Export Assets (PNG-32 RGBA, horizontal strip / tile sheet, sesuai naming)
        ↓
Technical Validation (Cek dimensi, pivot, transparansi, naming, import preset Nearest)
        ↓
Developer Approval (Sign-off visual & teknis)
        ↓
Godot Integration (Phase 9B+: Scene, SpriteFrames, TileSet, Theme, Snapshot Binding)
        ↓
Visual QA (Playtest di PC & skala layar Android landscape + Regression Tests)
```

### Pembagian Tanggung Jawab
- **Developer**: Pembuatan seluruh aset pixel art (desain, palet, animasi, ekspor PNG), peninjauan visual, serta persetujuan akhir di setiap gerbang fase.
- **Antigravity AI**: Perencanaan teknis, dokumentasi spesifikasi, validasi teknis file aset (dimensi, format, naming, referensi), integrasi scene/script/resource di Godot setelah aset tersedia & disetujui, serta eksekusi uji regresi otomatis.
- **Larangan Tegas**: Antigravity tidak menghasilkan gambar/sprite, tidak membuat aset placeholder berbasis AI, dan tidak memilihkan aplikasi pixel art untuk developer.

### Checklist Validasi Teknis Sebelum Integrasi Godot
1. Format file: **PNG-32 RGBA** lossless, latar belakang transparan bersih (tanpa *halo* putih/abu).
2. Dimensi tepat sesuai tabel spesifikasi; untuk sprite sheet horizontal, `total_width == frame_width × frame_count` dan `total_height == frame_height`.
3. Kerapatan piksel konsisten `1:1` (tidak ada *mixels* / skala campuran dalam satu sprite).
4. Foot pivot konsisten di titik tengah-bawah sesuai kontrak tiap kategori.
5. Penamaan file mengikuti konvensi `snake_case` pada Bagian 6.
6. Pengaturan impor Godot: `Compress Mode = Lossless`, `Mipmaps = Off`, `Texture Filter = Nearest`.

---

## 5. Rencana Visual Vertical Slice (Untuk Phase 9B — Belum Diimplementasikan)

Sebelum memproduksi seluruh aset penuh (P1/P2), Phase 9B akan memvalidasi pipeline visual melalui **Visual Vertical Slice** terkecil yang representatif:

### Ruang Lingkup Aset Minimal Vertical Slice (`P0` — Sinkron 1:1 dengan 16 Item `P0` di `PHASE_9_ASSET_INVENTORY.md`)
- **Environment (`6 P0`)**:
  1. **Medan Tempur Isometrik (Camera B)**: `tileset_fortress_ground_iso64x32` + `tileset_approach_north_iso64x32` (koridor utara atas-tengah & papan 6 zona).
  2. **6 Zona Pertahanan Logis**: Menggunakan ulang **2 aset overlay bersama** (`overlay_zone_border_iso` + `overlay_zone_selected_iso`) yang di-instance pada `Zone 1..6` (`FRONT-L/C/R`, `REAR-L/C/R`) — **bukan 6 file gambar terpisah**.
  3. **1 Wall (`Intact` + Gatehouse Motif)**: `wall_segment_intact` + `wall_gatehouse_intact` (motif gerbang merupakan bagian dari Wall tunggal yang sama untuk ONE Unified Wall HP). *State `Damaged` dan `Critical` tetap berada di `P1` sesuai inventaris.*
- **UI Minimal (`6 P0`)**: `ui_panel_primary_9slice`, `ui_btn_primary_states`, `ui_bar_wall_hp`, `ico_res_gold`, `ico_battle_tempo_sheet`, `ico_cmd_sheet`.
- **Characters (`3 P0` — `idle` & `walk` awal; animasi tempur dilengkapi pada `P1`)**:
  1. **1 Soldier**: `spr_soldier_swordsman` (`idle` + `walk`).
  2. **1 Hero**: `spr_hero_aldric` (`Aldric — Iron Warden`, `idle` + `walk`).
  3. **1 Basic Enemy**: `spr_enemy_goblin` (`Goblin`, `idle` + `walk`).
- **Effects (`1 P0`)**: `vfx_unit_shadow` (bayangan tanah unit).
- **Equipment (`0 P0`)**: Seluruh ikon equipment masuk `P1`/`P2`.

### Kriteria Penerimaan Teknis (*Technical Acceptance Criteria*) Vertical Slice
1. **Zero Gameplay Regression**: Seluruh **40/40 suites (1.592/1.592 tests)** dan **Smoke Playtest** tetap **100% PASS, 0 FAILED, 0 LEAKS**.
2. **Strict Domain Isolation**: `BattlefieldIsoView` tidak pernah memodifikasi state domain; seluruh posisi unit, HP Wall, status battle, dan wave dibaca satu arah dari `GameStateSnapshot`.
3. **Camera B Framing & Non-Final Layout Proof**: Sebelum pembuatan scene penuh Phase 9B, layout/diagram teknis non-final membuktikan titik tengah Northern Approach (atas-tengah) dan Wall (bawah-tengah) selaras vertikal, 3 lane dapat diikuti dengan jelas dari Utara ke Selatan, dan transformasi screen-to-grid bekerja akurat untuk tap/klik zona.
4. **6-Zone & Lane Parity**: Setiap perubahan zona (`Zone 1..6`) dan pergerakan musuh pada lane `LEFT / CENTER / RIGHT` dari North Approach menuju Wall tampil akurat sesuai data `CombatEngine` tanpa cross-lane teleport.
5. **Wall-Only HP Parity**: Kerusakan pada Wall memperbarui satu Wall HP bar (`ui_bar_wall_hp`) tanpa memunculkan bar Gate/Fortress terpisah di gameplay UI (transisi sprite Wall `Damaged`/`Critical` menyusul di P1).
6. **Pixel Art Crispness**: Tidak ada blur/anti-aliasing (`Nearest` filter, pixel snap aktif, tidak ada shimmer saat kamera diam atau bergerak).
7. **Depth Sorting Accuracy**: Tidak ada glitch tumpuk depan-belakang antara Wall, Soldier, Hero, dan Goblin pada seluruh kombinasi zona 1–6.
8. **Unit Density & Visual Readability Stress Test (WAJIB DIUJI)**: Ukuran zona (`2 × 2` tile kandidat) belum dianggap terbukti cukup hingga lulus uji kepadatan visual untuk skenario:
   - Hingga **4 Hero** dalam satu Party 1 pada satu zona.
   - **Soldier squad** yang direpresentasikan dengan beberapa sprite dan badge kuantitas (`xN`).
   - **Beberapa grup musuh** dalam lane yang sama (misal Basic + Elite bersamaan).
   - **Musuh besar** (`Golem`, `Crystal Golem`) dan **Boss** (`Dullahan`).
   - **Unit ground dan air** (`Bat`, `Bloodwing Bat`) pada zona yang sama beserta bayangan tanahnya.
9. **Mobile Landscape Readability & Performance**: Terbaca jelas pada simulasi rasio aspek **`16:9` (`1280 × 720`)**, **`19.5:9` (`1560 × 720`)**, dan **`20:9` (`1600 × 720`)**, tombol sentuh `≥ 44×44` px, performa stabil ringan tanpa shader/physics berat.

---

## 6. Usulan Struktur Folder Aset & Konvensi Penamaan Godot

> [!NOTE]
> Struktur di bawah adalah **usulan rencana** untuk diterapkan saat aset mulai masuk pada Phase 9B+. Tidak ada file atau direktori eksisting yang dipindahkan atau diubah namanya pada Phase 9A.

```text
res://assets/
├── art/
│   ├── environment/
│   │   ├── tiles/              # Ground, approach, grass/dirt/stone 64x32 tilesets
│   │   ├── wall/               # Wall segments (intact/damaged/critical) & gatehouse motif
│   │   ├── overlays/           # Zone 1..6 highlights, lane indicators, selection markers
│   │   ├── background/         # Perimeter backdrop / distant hills / horizon
│   │   └── props/              # Rocks, trees, banners, braziers, debris
│   ├── characters/
│   │   ├── soldiers/           # soldier_swordsman (+ future P2 variants)
│   │   ├── heroes/             # aldric/, kael/, lyra/, elyndra/, seraphine/, riven/
│   │   ├── enemies/
│   │   │   ├── basic/          # goblin/, skeleton/, orc/, golem/, bat/
│   │   │   └── elite/          # goblin_warlord/, skeleton_knight/, orc_berserker/, crystal_golem/, bloodwing_bat/
│   │   └── bosses/             # dullahan/
│   ├── equipment/
│   │   └── icons/              # 16x16 icons (sword, spear, bow, shield, armor, staff, wand, robe, holy)
│   ├── ui/
│   │   ├── panels/             # 9-slice panel frames, modals, headers, sidebar
│   │   ├── buttons/            # Normal, hover, pressed, disabled 9-slice buttons
│   │   ├── bars/               # Wall HP, Hero HP, EXP, Fatigue/Morale bar frames & fills
│   │   ├── icons/
│   │   │   ├── resources/      # Gold, Basic/Rare Material, 3 Monster Cores, 11 Monster Materials
│   │   │   ├── sidebar/        # 9 approved sidebar page icons
│   │   │   ├── commands/       # 7 commander command icons + tempo icons
│   │   │   └── status/         # Stars, trait/aura badges, lock, deficit, daily action
│   │   └── portraits/          # 6 Hero UI portraits (+ Soldier/Boss portraits)
│   └── effects/
│       ├── attacks/            # Melee slashes, crush impacts
│       ├── projectiles/        # Arrows, arcane bolts, holy bolts + impact bursts
│       ├── status/             # Heal, blood drain, berserk, crystal armor, aura rings
│       └── death_revive/       # Death puffs, undead revive, boss delayed arrival & phase 2
├── animations/
│   ├── characters/             # Godot SpriteFrames (.tres) per character/enemy/boss
│   └── effects/                # Godot SpriteFrames (.tres) per VFX
├── audio/
│   ├── sfx/                    # Combat hits, UI clicks, boss horn, wall impact (Phase 9/10)
│   └── bgm/                    # Management & Battle loops (Phase 9/10)
└── fonts/                      # Pixel-crisp TTF/OTF fonts for UI & telemetry
```

### Konvensi Penamaan Wajib (`snake_case`, huruf kecil, tanpa spasi)

| Jenis File | Pola Penamaan | Contoh |
| :--- | :--- | :--- |
| **Static Sprite / Prop** | `<category>_<name>[_<state>].png` | `wall_segment_intact.png`, `wall_gatehouse_damaged.png`, `prop_brazier.png` |
| **Animation Sprite Sheet** | `spr_<entity_id>_<anim>.png` | `spr_hero_aldric_idle.png`, `spr_enemy_goblin_walk.png`, `spr_boss_dullahan_skill.png` |
| **SpriteFrames Resource** | `anim_<entity_id>.tres` | `anim_hero_aldric.tres`, `anim_enemy_goblin.tres`, `anim_boss_dullahan.tres` |
| **Tileset Texture** | `tileset_<biome>_iso64x32.png` | `tileset_fortress_ground_iso64x32.png` |
| **Godot TileSet Resource** | `ts_<biome>_iso.tres` | `ts_fortress_ground_iso.tres` |
| **UI Panel / Button / Bar** | `ui_<type>_<name>[_<state>].png` | `ui_panel_primary_9slice.png`, `ui_btn_action_pressed.png`, `ui_bar_wall_hp_fill.png` |
| **UI / Equipment / Resource Icon** | `ico_<domain>_<name>.png` | `ico_res_gold.png`, `ico_core_boss.png`, `ico_mat_dullahan_reins.png`, `ico_eq_sword.png` |
| **Portrait** | `por_<entity_id>.png` | `por_hero_aldric.png`, `por_boss_dullahan.png` |
| **VFX Sprite Sheet** | `vfx_<category>_<name>.png` | `vfx_proj_arrow.png`, `vfx_heal_dawn.png`, `vfx_boss_dullahan_phase2.png` |
| **Godot UI Theme** | `theme_fortress_pixel.tres` | Disimpan di `res://ui/themes/theme_fortress_pixel.tres` |

---

## 7. Ringkasan Status Keputusan Desain

### 7.1 Keputusan yang Sudah FINAL
1. **Art Style**: **Modern Pixel Art**.
2. **Kamera Medan Tempur**: **Camera B — Vertical-Centered Isometric** (Northern Approach di atas-tengah, Wall di bawah-tengah, proyeksi isometrik `2:1`).
3. **Produksi Aset**: **100% manual oleh developer** menggunakan perangkat lunak pixel art pilihan developer sendiri.
4. **Struktur Medan Laga & Pertahanan Tetap**: 6 zona pertahanan (`3 lanes × 2 depth rows`), 3 lane (`LEFT / CENTER / RIGHT`), arah serangan **NORTH → SOUTH**, dan **Wall-only HP**.

### 7.2 Keputusan yang Belum Final (Menunggu Konfirmasi / Validasi Developer Sebelum Phase 9B)
Poin berikut **belum disetujui** dan tidak boleh diklaim final sebelum konfirmasi developer dan/atau validasi langsung di Godot:

1. **Base Viewport Resolution**: Rekomendasi awal `1280 × 720` (`16:9`, `canvas_items`/`expand` + `Camera2D zoom 2×` = kanvas dunia `640 × 360`) — **BELUM DIVALIDASI DI GODOT**.
2. **Ukuran Final Kanvas Hero & Boss**: Hero `32 × 32` px vs `48 × 48` px, serta `Dullahan` `64 × 64` px vs `96 × 96` px.
3. **Jumlah Arah Hadap Sprite**: 1 arah hadap utama (Defender menghadap North, Enemy menghadap South) vs 2–4 arah hadap.
4. **Hasil Validasi Kepadatan Unit**: Kelapangan kandidat ukuran zona `2 × 2` tile (`128 × 64` px) untuk 4 Hero + Soldier squad + beberapa grup musuh + Golem/Boss + unit ground & air — wajib diuji pada Visual Vertical Slice.
5. **Konfigurasi Rendering & Stretch Final**: Pilihan final `canvas_items` vs `viewport`, `expand` vs `keep`, renderer `gl_compatibility` vs `mobile`, dan pixel snap pada pengujian layar `16:9` (`1280×720`), `19.5:9` (`1560×720`), dan `20:9` (`1600×720`).
