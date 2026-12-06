# Phase 9A — Visual Foundation & Asset Audit

> **Status**: `DRAFT / PENDING DEVELOPER REVIEW & APPROVAL`
> **Phase 9 Gate**: **Phase 9 — Visual / UI / Pixel Art Integration tetap `LOCKED / NOT STARTED`** hingga dokumen Phase 9A ini dan `plans/PHASE_9_ASSET_INVENTORY.md` ditinjau serta disetujui secara eksplisit oleh developer.
> **Baseline Codebase**: Commit `dd40dec` (`Phase 8 — Content Implementation: COMPLETED / CLOSED`).

Dokumen ini menyediakan hasil audit visual/teknis repository saat ini, spesifikasi visual **Modern Pixel Art** dengan kamera **Isometric**, alur produksi aset manual oleh developer, struktur folder aset Godot, serta rencana *Visual Vertical Slice* sebagai fondasi sebelum implementasi Phase 9B dimulai.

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

### 2.1 Keputusan Visual Terkunci
1. **Art Style**: **Modern Pixel Art** — atmosfer benteng fantasi abad pertengahan (*medieval fantasy fortress*), kerapatan piksel (*texel density*) seragam `1:1` di seluruh objek dunia, *selective tinted dark outline* (hindari hitam pekat `#000000` murni; gunakan bayangan gelap terwarna seperti `#14101c` / `#1b1521`), shading 3–4 tingkat yang tajam (*hue-shifted highlights & shadows*), palet warna terkendali (latar medan sedikit terdesaturasi agar unit, efek serangan, dan proyektil langsung menonjol pada layar mobile landscape).
2. **Kamera Medan Tempur**: **Isometric** — sudut pandang 2:1 dimetrik isometrik untuk memberikan kedalaman spasial bagi Wall, 6 zona pertahanan, dan pergerakan gelombang musuh.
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

#### Perbandingan Opsi Resolusi Dasar (Android Mobile Landscape 16:9)

| Opsi | Base Viewport | Effective World Pixel Canvas | Kelebihan | Trade-Off / Risiko |
| :--- | :---: | :---: | :--- | :--- |
| **Opsi A (Direkomendasikan)** | **`1280 × 720`** (`canvas_items`, `expand`) | **`640 × 360`** via `Camera2D.zoom = Vector2(2, 2)` | 1. Kompatibel penuh dengan layout UI existing & target sentuh `≥ 44×44` px tanpa merusak test.<br>2. Pixel art dunia tetap digambar di kanvas ringkas `640×360` (hemat tenaga produksi manual, faktor skala integer `2×` ke 720p & `3×` ke 1080p).<br>3. Teks & angka manajemen (Gold, HP, Wave, Hero detail) tetap sangat tajam dan mudah dibaca di layar HP 6"–7". | Membutuhkan disiplin skala `2×` pada ikon/panel pixel-art UI (`16×16` → render `32×32`, `9-slice` skala `2×`) agar harmoni visual UI dan dunia tetap konsisten. |
| **Opsi B (Pure Low-Res Pixel Viewport)** | `640 × 360` (`viewport`, `keep`/`expand`) | `640 × 360` (`zoom = 1×`) | Pixel grid seragam mutlak antara dunia dan UI tanpa pengecualian. | Semua UI manajemen 9 halaman & `MIN_TOUCH_TARGET = 44×44` tidak muat di 360px tinggi (memaksa refactor besar layout UI & test) serta teks panjang sulit dibaca pada font bitmap kecil di layar HP. |
| **Opsi C (High-Res Pixel Art)** | `960 × 540` (`canvas_items`, `expand`) | `960 × 540` (`zoom = 1×`) | Ruang ekstra di layar medan laga. | Beban menggambar manual naik ~2.25× (tile harus `96×48`, karakter `48×48`–`64×64`), sprite terasa lebih kecil di layar mobile 6". |

#### Rekomendasi Konfigurasi Proyek (Untuk Disetujui Sebelum Phase 9B — Belum Diterapkan ke `project.godot`)
- **Base Viewport**: `1280 × 720` (rasio aspek `16:9`, landscape mobile).
- **Window Orientation (Android)**: `sensor_landscape` (hanya landscape).
- **Stretch Mode**: `canvas_items` dengan `stretch/aspect = "expand"` (menyesuaikan layar HP modern 19.5:9 / 20:9 tanpa *black bar* vertikal; area battlefield ekstra di kiri/kanan menampilkan dekorasi pinggiran medan tempur, sementara HUD menempel ke *safe anchors*).
- **World Pixel Scale**: `2×` (`Camera2D.zoom = Vector2(2, 2)` → kanvas efektif medan tempur `640 × 360` texel; seluruh sprite dunia & tile `1:1` texel density).
- **UI Pixel Scale**: Aset UI pixel art (ikon `16×16`, 9-slice panel, tombol) dirender pada skala integer `2×` (`32×32` px di layar `1280×720`) dengan `texture_filter = Nearest` dan tombol interaktif minimum `44 × 44` px (`48 × 48` px ideal di Android).
- **Texture Filtering & Rendering**:
  - `rendering/textures/canvas_textures/default_texture_filter = 0` (`Nearest`)
  - `rendering/2d/snap/snap_2d_transforms_to_pixel = true`
  - `rendering/2d/snap/snap_2d_vertices_to_pixel = true`
  - Renderer mobile: `gl_compatibility` atau `mobile` (ringan untuk hardware terbatas & Android mid/low-end).

---

### 3.B Spesifikasi Grid Isometrik

#### 1. Dimensi Tile & Rasio Proyeksi
- **Dimensi Tile Dasar**: **`64 × 32` px** (rasio dimetrik klasik `2 : 1` — menghasilkan garis diagonal bersih `2 px horizontal : 1 px vertikal` tanpa artefak tangga).
- **Konstanta Proyeksi**: `TILE_W = 64`, `TILE_H = 32`, `HALF_W = 32`, `HALF_H = 16`.

#### 2. Konvensi Koordinat Dunia ↔ Layar
Menggunakan koordinat grid logis `(gx, gy)` dengan:
- **`gx`** meningkat dari **LEFT → CENTER → RIGHT** (sumbu Lane, rentang aktif `0..5`, 2 tile per lane).
- **`gy`** meningkat dari **NORTH → SOUTH** (sumbu Kedalaman, rentang aktif `0..6`):
  - `gy = 0..1` : **Enemy Approach Area (North)** — di luar 6 zona pertahanan (`OUTER_FIELD`).
  - `gy = 2..3` : **Depth Row 0 — Front Defense Row** (`Zone 1, 2, 3`).
  - `gy = 4..5` : **Depth Row 1 — Rear Defense Row** (`Zone 4, 5, 6`).
  - `gy = 6`    : **Wall Line** (garis pertahanan selatan — ONE Unified Wall HP).

Formula transformasi deterministik **Grid → Screen (World 2D)**:
```text
screen_x = origin_x + (gx - gy) * HALF_W
screen_y = origin_y + (gx + gy) * HALF_H
```
Formula invers **Screen → Grid** (untuk klik/tap pemilihan zona oleh player):
```text
dx = screen_x - origin_x
dy = screen_y - origin_y
gx = floor((dx / HALF_W + dy / HALF_H) * 0.5)
gy = floor((dy / HALF_H - dx / HALF_W) * 0.5)
```

#### 3. Pemetaan Eksak 6 Zona Logis + Approach + Wall
Setiap zona pertahanan menempati tepat **`2 × 2` tile isometrik** (`128 × 64` px footprint) agar cukup lega untuk menampilkan Party 1 (hingga 4 hero), regu serdadu, dan grup musuh yang bertempur tanpa saling menumpuk:

| Elemen Logis | `tactical_zone` | Lane | Rentang Grid `(gx, gy)` | Titik Pusat Grid `(cx, cy)` | Peran Visual |
| :--- | :---: | :---: | :---: | :---: | :--- |
| Approach LEFT | `0` (`OUTER_FIELD`) | `LEFT` | `gx: 0..1, gy: 0..1` | `(0.5, 0.5)` | Koridor utara kiri (spawn & `FAR→MID→NEAR`) |
| Approach CENTER | `0` (`OUTER_FIELD`) | `CENTER` | `gx: 2..3, gy: 0..1` | `(2.5, 0.5)` | Koridor utara tengah (+ jalur spawn Boss `Dullahan`) |
| Approach RIGHT | `0` (`OUTER_FIELD`) | `RIGHT` | `gx: 4..5, gy: 0..1` | `(4.5, 0.5)` | Koridor utara kanan |
| **Zone 1 (FRONT-L)** | `1` | `LEFT` | `gx: 0..1, gy: 2..3` | `(0.5, 2.5)` | Zona pertahanan depan kiri |
| **Zone 2 (FRONT-C)** | `2` | `CENTER` | `gx: 2..3, gy: 2..3` | `(2.5, 2.5)` | Zona pertahanan depan tengah |
| **Zone 3 (FRONT-R)** | `3` | `RIGHT` | `gx: 4..5, gy: 2..3` | `(4.5, 2.5)` | Zona pertahanan depan kanan |
| **Zone 4 (REAR-L)** | `4` | `LEFT` | `gx: 0..1, gy: 4..5` | `(0.5, 4.5)` | Zona pertahanan belakang kiri (dekat Wall) |
| **Zone 5 (REAR-C)** | `5` | `CENTER` | `gx: 2..3, gy: 4..5` | `(2.5, 4.5)` | Zona pertahanan belakang tengah (depan gerbang Wall) |
| **Zone 6 (REAR-R)** | `6` | `RIGHT` | `gx: 4..5, gy: 4..5` | `(4.5, 4.5)` | Zona pertahanan belakang kanan (dekat Wall) |
| **Wall (Unified HP)** | — | `L / C / R` | `gx: 0..5, gy: 6` | `(2.5, 6.0)` | Tembok benteng membentang utuh di sisi selatan (dengan motif gerbang di `gx: 2..3`) |

#### 4. Kalkulasi Footprint Layar (Kesesuaian dengan `640 × 360`)
Untuk papan aktif `6 × 7` tile (`gx ∈ [0..5]`, `gy ∈ [0..6]`):
- **Lebar diamond aktif**: `(6 + 7) × 32 = 416 px` — menyisakan `224 px` (`~112 px` kiri & kanan) pada kanvas `640 px` untuk pinggiran tanah/tebing, dekorasi perimeter, dan ruang bernapas UI.
- **Tinggi diamond aktif**: `(6 + 7) × 16 = 208 px` + tinggi struktur Wall & puncak sprite (`~48–56 px`) = **`~264 px`** — pas di dalam tinggi `360 px` dengan ruang aman untuk header HUD atas (`~44 px` efektif) dan bar perintah komandan bawah (`~52 px` efektif).

#### 5. Posisi Unit, Depth Sorting & Pergerakan Musuh
- **Sub-Slot Posisi Unit dalam 1 Zona (`2 × 2` tile)**:
  - Sisi selatan zona (`+0.35 gy`): Slot **Defender** (Party 1 hero diposisikan dalam formasi mikro 2–4 slot terpisah; regu Soldier agregat ditampilkan sebagai cluster 1–3 sprite representatif + badge kuantitas `xN`).
  - Sisi utara zona (`-0.35 gy`): Slot **Enemy Group** (berhadapan langsung dengan defender dalam satu zona tanpa tumpang tindih; grup besar menampilkan 1–3 sprite representatif + badge kuantitas `xN` agar performa mobile ringan dan layar tetap terbaca).
- **Pivot & Depth Sorting**:
  - Seluruh sprite entitas menggunakan **foot pivot** di tengah-bawah (`origin = bottom-center` di kaki kontak tanah).
  - `EntitiesLayer.y_sort_enabled = true` mengurutkan kedalaman secara otomatis dan deterministik berdasarkan koordinat `Y` kaki.
  - Urutan layer `z_index` tetap: `0` Terrain (`TileMapLayer`) → `1` Zone Borders & Ground Shadows → `2` Y-Sorted Ground Units & Wall → `3` Aerial Units (`Bat`, `Bloodwing Bat`: bayangan di `Y` tanah, sprite melayang `-12` s/d `-16` px di atasnya) → `4` Projectiles & VFX → `5` World HP/Status micro-bars.
- **Representasi Pergerakan Musuh**:
  - Ketika `CombatEngine` memajukan `EnemyGroup` satu langkah pada lane-nya (`Approach FAR → MID → NEAR → Front Zone → Rear Zone → Wall Contact`), lapisan visual menginterpolasi posisi sprite secara mulus (`Tween`, durasi proporsional kecepatan `1x/2x/4x`, jeda otomatis saat `PAUSE`) sambil memainkan animasi `walk` lalu `attack` saat kontak. Logika tick tetap 100% deterministik.

---

### 3.C Spesifikasi Sprite & Aset Grafis

Seluruh ukuran di bawah dinyatakan dalam **piksel asli (*native texels*)** sebelum skala render `2×`:

| Kategori Aset | Kanvas Rekomendasi | Tinggi Figur Efektif | Pivot / Anchor | Arah Hadap (*Facing*) | Catatan Teknis |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **Soldier** (Representatif) | `32 × 32` px | 20–24 px | `(16, 28)` | Menghadap **North-East / North** (ke arah musuh) | 1 sprite utama (Swordsman) untuk P0; varian Shield/Spear/Archer opsional P2. |
| **Heroes (6)** | `32 × 32` px *(atau `48 × 48` px untuk ayunan senjata/jubah lebar)* | 24–26 px | `(16, 28)` / `(24, 42)` | Menghadap **North-East / North** | Tinggi tubuh konsisten antar 6 hero; siluet dan warna jubah/senjata harus langsung membedakan peran (Tank, Bruiser, Archer, Mage, Priest, Burst). |
| **Basic Enemies (4)** (`Goblin`, `Skeleton`, `Orc`, `Bat`) | `32 × 32` px | Goblin 16–18 px, Bat 16–20 px, Skeleton 22–24 px, Orc 26–28 px | `(16, 28)` | Menghadap **South-West / South** (ke arah Wall) | `Bat` digambar melayang di bagian atas kanvas; shadow diletakkan terpisah di titik kaki. |
| **Basic Enemy Besar** (`Golem`) | `48 × 48` px | 34–38 px | `(24, 42)` | Menghadap **South-West / South** | Siluet batu tebal & bahu lebar. |
| **Elite Enemies (5)** (`Goblin Warlord`, `Skeleton Knight`, `Orc Berserker`, `Crystal Golem`, `Bloodwing Bat`) | `48 × 48` px *(Crystal Golem boleh `64 × 64` px)* | 26–42 px | `(24, 42)` / `(32, 56)` | Menghadap **South-West / South** | Wajib memiliki penanda visual Elite jelas (jubah/panji, kristal bercahaya, aura darah, baju zirah bertanduk) agar langsung dibedakan dari Basic di layar HP. |
| **Boss** (`Dullahan — The Headless Knight`) | `64 × 64` px *(atau `96 × 96` px jika berkuda/tebasan lebar)* | 48–56 px | `(32, 56)` / `(48, 84)` | Menghadap **South-West / South** | Siluet kepala terpisah/api spektral biru-ungu; dukungan visual untuk Phase 2 (aura menyala) & Resurrection. |
| **Ground & Terrain Tiles** | `64 × 32` px | — | Center `(32, 16)` | Isometrik 2:1 | Seamless tiling, kontras rendah agar unit mudah dibaca. |
| **Wall Modular Segments** | `64 × 64` px *(footprint `64 × 32`, parapet +32 px)* | 32–40 px vertikal | `(32, 48)` | Mengikuti sisi selatan (`gx` axis) | 3 state kerusakan: Intact (`>60%`), Damaged (`25–60%`), Critical (`<25%`). |
| **Wall Central Gatehouse** | `128 × 96` px *(footprint `2` tile)* | 56–64 px vertikal | `(64, 80)` | Tengah Wall (`gx: 2..3, gy: 6`) | Motif visual gerbang pada Wall tunggal (bukan HP bar terpisah). |
| **Environment Props** | `32 × 32` s/d `64 × 64` px | Bervariasi | Bottom-center | Isometrik 2:1 | Batu, rumput, banner, obor/brazier, pepohonan pinggir medan. |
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

### Ruang Lingkup Aset Minimal Vertical Slice (`P0`)
1. **1 Wall**: Segmen modular tembok selatan (`Intact` + `Damaged` + motif gerbang) yang merespons `get_wall_summary()` (ONE Unified Wall HP).
2. **1 Lingkungan Medan Tempur Isometrik**: Ground tiles dasar (`64 × 32`) yang membentuk koridor pendekatan utara (`OUTER_FIELD`) dan papan `6 × 7` tile isometrik.
3. **6 Zona Pertahanan Logis yang Terlihat Jelas**: Visualisasi overlay/marker untuk `Zone 1..6` (`FRONT-L/C/R`, `REAR-L/C/R`) yang menyorot zona terpilih & menerima interaksi deployment/MOVE.
4. **1 Soldier**: `soldier_swordsman` (`idle` + `walk`).
5. **1 Hero**: `hero.aldric` (`Aldric — Iron Warden`, `idle` + `walk`).
6. **1 Basic Enemy**: `enemy.goblin` (`Goblin`, `idle` + `walk`).

### Kriteria Penerimaan Teknis (*Technical Acceptance Criteria*) Vertical Slice
1. **Zero Gameplay Regression**: Seluruh **40/40 suites (1.592/1.592 tests)** dan **Smoke Playtest** tetap **100% PASS, 0 FAILED, 0 LEAKS**.
2. **Strict Domain Isolation**: `BattlefieldIsoView` tidak pernah memodifikasi state domain; seluruh posisi unit, HP Wall, status battle, dan wave dibaca satu arah dari `GameStateSnapshot`.
3. **6-Zone & Lane Parity**: Setiap perubahan zona (`Zone 1..6`) dan pergerakan musuh pada lane `LEFT / CENTER / RIGHT` dari North Approach menuju Wall tampil akurat sesuai data `CombatEngine` tanpa cross-lane teleport.
4. **Wall-Only HP Parity**: Kerusakan pada Wall memperbarui satu Wall HP bar dan status visual tembok tanpa memunculkan bar Gate/Fortress terpisah di gameplay UI.
5. **Pixel Art Crispness**: Tidak ada blur/anti-aliasing (`Nearest` filter, pixel snap aktif, tidak ada shimmer saat kamera diam atau bergerak).
6. **Depth Sorting Accuracy**: Tidak ada glitch tumpuk depan-belakang antara Wall, Soldier, Hero, dan Goblin pada seluruh kombinasi zona 1–6.
7. **Mobile Landscape Readability & Performance**: Terbaca jelas pada simulasi `1280×720` dan rasio mobile `19.5:9` (`1600×720`), tombol sentuh `≥ 44×44` px, performa stabil ringan tanpa shader/physics berat.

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

## 7. Keputusan Desain Terbuka (Menunggu Konfirmasi Developer Sebelum Phase 9B)

Sebelum Phase 9 dibuka dan Phase 9B dimulai, developer dimohon mengonfirmasi 5 poin berikut:

1. **Resolusi Base Viewport**: Menyetujui **Opsi A (`1280 × 720` `canvas_items`/`expand` + `Camera2D zoom 2×` = kanvas pixel art dunia `640 × 360`)** demi kompatibilitas UI & test existing, atau memilih Opsi B (`640 × 360` pure pixel viewport)?
2. **Orientasi Isometrik N→S**:
   - **A (Diagonal True Isometric)**: North di kanan-atas → South/Wall di kiri-bawah (sumbu grid murni `(gx, gy)` pada `TileMapLayer` standar Godot).
   - **B (Vertical-Centered Isometric)**: North di atas-tengah → South/Wall di bawah-tengah (lebih simetris secara visual untuk 3 lane kiri-tengah-kanan, memakai grid diamond bergantian).
3. **Skala Kanvas Hero & Boss**: Apakah seluruh 6 Hero memakai kanvas seragam `32 × 32` px (atau `48 × 48` px agar senjata panjang/efek tebasan tidak terpotong) dan `Dullahan` memakai `64 × 64` px (berjalan) atau `96 × 96` px (berkuda/jubah besar)?
4. **Arah Hadap Unit**: Apakah unit cukup **1 arah hadap utama** (Defender menghadap North/atas-kanan, Enemy menghadap South/bawah-kiri — hemat waktu produksi 50%–75%) atau membutuhkan 2–4 arah hadap?
5. **Ruang Lingkup Vertical Slice (`P0`)**: Apakah daftar P0 di `plans/PHASE_9_ASSET_INVENTORY.md` (1 Wall + Isometric Ground + 6 Zone Overlays + 1 Soldier + Aldric + Goblin dengan `idle`/`walk`) sudah sesuai sebagai paket aset pertama yang akan diproduksi developer?
