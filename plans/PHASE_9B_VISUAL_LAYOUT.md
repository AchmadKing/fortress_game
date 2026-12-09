# Phase 9B — Visual Layout & Technical Validation

> **Status**: `IN PROGRESS` *(Menunggu review & persetujuan eksplisit developer sebelum dinyatakan COMPLETED atau memulai Phase 9C)*
> **Phase 9A Gate**: **`APPROVED`** (`plans/PHASE_9A_VISUAL_FOUNDATION.md`, `plans/PHASE_9_ASSET_INVENTORY.md` — Commit `1065164`).
> **Phase 9C+ Gate**: **`LOCKED / NOT STARTED`** *(Dilarang membuat aset, scene visual final, atau mengubah `project.godot` sebelum Phase 9B disetujui)*.
> **Baseline Codebase**: Commit `1065164` (`Phase 1–8: COMPLETED / CLOSED`; `scenes/prototype/main_prototype.tscn` tetap satu-satunya scene; `assets/` masih kosong `.gitkeep`).

---

## 1. Objective & Scope

### 1.1 Objective
Phase 9B memvalidasi secara teknis dan matematis **komposisi medan laga Camera B (Vertical-Centered Isometric)**, **framing kamera pada tiga rasio viewport Android landscape**, **kepadatan unit maksimum**, **spesifikasi koordinat & placement**, serta **arsitektur integrasi presentasi** *sebelum* developer memulai produksi aset pixel art dan *sebelum* scene visual dibangun di Godot pada Phase 9C+.

### 1.2 Scope & Batasan Ketat
- **Masuk Scope Phase 9B**:
  - Diagram teknis non-final tata letak battlefield Camera B.
  - Evaluasi analitis framing kamera & safe-area pada `1280×720` (`16:9`), `1560×720` (`19.5:9`), dan `1600×720` (`20:9`).
  - Skenario uji kepadatan unit (*Unit Density Stress Matrix*) tanpa mengurangi jumlah unit gameplay.
  - Spesifikasi eksak koordinat dunia, lane, tactical zone, placement sub-slot, pergerakan musuh, proyeksi kamera, dan inversi *screen-to-world*.
  - Persiapan teknis struktur node, layer, depth sorting, input selection, dan kontrak pemisahan domain vs presentasi.
- **Di Luar Scope (DILARANG pada Phase 9B)**:
  - Tidak membuat/menghasilkan gambar, sprite, tileset, ilustrasi, atau placeholder art.
  - Tidak membuat scene `.tscn` visual final dan tidak mengintegrasikan aset ke Godot.
  - Tidak mengubah `project.godot`, script `.gd`, formula combat, ekonomi, hero, monster, wave, atau sistem Phase 1–8.
- **Catatan Kejujuran Validasi**: Seluruh evaluasi viewport dan kepadatan pada dokumen ini bersifat **validasi matematis & tata letak teknis (pre-Godot)** — **belum divalidasi secara runtime di Godot Editor/device Android** hingga scene prototipe non-final diuji pada tahap berikutnya.

---

## 2. Referensi Keputusan Phase 9A (APPROVED — Tidak Diubah)

| Keputusan | Status | Acuan |
| :--- | :---: | :--- |
| **Art Style**: Modern Pixel Art (1:1 texel density, tinted dark outline, palet terkendali) | **FINAL / APPROVED** | `plans/PHASE_9A_VISUAL_FOUNDATION.md` §2.1 |
| **Camera Orientation**: **Camera B — Vertical-Centered Isometric** (`64 × 32` tiles, proyeksi `2:1`) | **FINAL / APPROVED** | `plans/PHASE_9A_VISUAL_FOUNDATION.md` §3.B |
| **Komposisi Wajib**: Northern Approach di **atas-tengah**, Wall di **bawah-tengah**, arah **NORTH → SOUTH** | **FINAL / APPROVED** | `plans/PHASE_9A_VISUAL_FOUNDATION.md` §3.B |
| **Struktur Logis Tetap**: 3 lane (`LEFT`, `CENTER`, `RIGHT`) × 2 depth rows = **6 Tactical Zones (`Zone 1..6`)**, **Wall-only HP** | **FINAL / APPROVED** | `DeploymentComposition`, `GameCoordinator.get_wall_summary()` |
| **Produksi Aset**: 100% manual oleh developer menggunakan pixel-art tools pilihannya sendiri | **FINAL / APPROVED** | `plans/PHASE_9A_VISUAL_FOUNDATION.md` §4 |
| **Inventaris Aset**: 140 item (`16 P0`, `95 P1`, `29 P2`), 5 Basic, 5 Elite, 1 Boss `Dullahan`, 6 Heroes | **FINAL / APPROVED** | `plans/PHASE_9_ASSET_INVENTORY.md` |
| **Domain Party Audit** | `PartyModel.MAX_MEMBERS = 3` di domain saat ini; 3 Hero dievaluasi sebagai kapasitas aktual Party 1, sedangkan **4 Hero** dievaluasi khusus sebagai *visual stress test* tanpa mengubah domain | `scripts/domain/model/party_model.gd:12` |
| **Domain Boss Lane Audit** | `WaveGenerator` (`boss_lane_mode = "SEEDED"`) memilih `boss_lane ∈ {LEFT, CENTER, RIGHT}` secara deterministik & `CombatEngine` memunculkan Boss di `boss_lane` otoritatif (`CENTER` hanya fallback invalid) — Boss **tidak dikunci** ke `CENTER` | `scripts/simulation/wave_generator.gd:422-427`, `combat_engine.gd:349-366` |

---

## 3. Battlefield Layout Diagram (Non-Final Technical Specification)

### 3.1 Komposisi Vertikal-Tengah Camera B (ASCII Technical Blueprint)
Skala **Projected World Coordinates** (`world_x`, `world_y` — koordinat 2D pra-`Camera2D`, pusat `origin_x = 0`, `origin_y = 0`):

```text
                           world_x = -128          world_x = 0          world_x = +128
                              (lx = -2)              (lx = 0)              (lx = +2)
                              LANE: LEFT           LANE: CENTER           LANE: RIGHT
                                  │                     │                     │
  y =   0 (dy = 0.0)   ───────────┼─────────────────────┼─────────────────────┼──────────
                                  │     NORTHERN ENEMY APPROACH (OUTER_FIELD) │
  y =  11.2 (dy = 0.35)     [FAR: d=2]             [FAR: d=2]             [FAR: d=2]
  y =  32.0 (dy = 1.00)   [APPROACH L]          [APPROACH C ★]          [APPROACH R]
  y =  52.8 (dy = 1.65)     [NEAR: d=0]           [NEAR: d=0]            [NEAR: d=0]
                                  ▼                     ▼                     ▼
  y =  64 (dy = 2.0)   ═══════════╪═════════════════════╪═════════════════════╪══════════
                         ◇ FRONT ROW (Depth Row 0 — dy ∈ [2.0, 4.0), tinggi 64 px) ◇
                       ┌──────────────────┬──────────────────┬──────────────────┐
  y =  96 (dy = 3.0)   │  ZONE 1 · FRONT-L│  ZONE 2 · FRONT-C│  ZONE 3 · FRONT-R│
                       │  lx=-2, dy=3     │  lx= 0, dy=3     │  lx=+2, dy=3     │
                       │  (u=1, v=5)      │  (u=3, v=3)      │  (u=5, v=1)      │
                       │  [Enemy ↑ / Def ↓]│ [Enemy ↑ / Def ↓]│ [Enemy ↑ / Def ↓]│
                       ├──────────────────┼──────────────────┼──────────────────┤
  y = 128 (dy = 4.0)     ◇ REAR ROW  (Depth Row 1 — dy ∈ [4.0, 6.0), tinggi 64 px) ◇
                       │  ZONE 4 · REAR-L │  ZONE 5 · REAR-C │  ZONE 6 · REAR-R │
  y = 160 (dy = 5.0)   │  lx=-2, dy=5     │  lx= 0, dy=5     │  lx=+2, dy=5     │
                       │  (u=3, v=7)      │  (u=5, v=5)      │  (u=7, v=3)      │
                       │  [Enemy ↑ / Def ↓]│ [Enemy ↑ / Def ↓]│ [Enemy ↑ / Def ↓]│
                       └──────────────────┴──────────────────┴──────────────────┘
                                  ▼                     ▼                     ▼
  y = 192 (dy = 6.0)   ═══════════╪═════════════════════╪═════════════════════╪══════════
  y = 208 (dy = 6.5)   ▓▓▓▓ WALL SEGMENT ▓▓▓ [══ GATEHOUSE MOTIF ══] ▓▓▓ WALL SEGMENT ▓▓▓
  y = 224 (dy = 7.0)   ═══════════════════ ONE UNIFIED WALL HP BAR ═══════════════════════
                              world_x = -192..+192 (384 px lanes; 448 px dgn buttress)

  Keterangan:
  - ★ Approach CENTER (lx=0, dy=1.0) & Gatehouse/Wall CENTER (lx=0, dy=6.5) tepat di world_x = origin_x.
  - Boss Dullahan muncul di Approach sesuai `boss_lane` otoritatif Phase 8D (`LEFT`, `CENTER`, atau `RIGHT`).
  - Setiap zona direpresentasikan pada grid tile diamond 64×32 (proyeksi isometrik 2:1); kotak di atas
    menunjukkan batas alur logis 3 lane × 2 row tanpa menggeser centerline vertikal tiap lane.
  - Tidak ada jalur lintas-lane (no cross-lane crossing):
      LEFT   : Approach L → Zone 1 → Zone 4 → Wall
      CENTER : Approach C → Zone 2 → Zone 5 → Wall
      RIGHT  : Approach R → Zone 3 → Zone 6 → Wall
```

### 3.2 Diagram Alur Lane & Pemetaan Layer (Mermaid)
```mermaid
flowchart TD
    subgraph NORTH["NORTHERN APPROACH AREA (OUTER_FIELD, tactical_zone = 0) — Boss Spawn Sesuai boss_lane Otoritatif"]
        AL["Approach LEFT<br/>lx = -2, dy = 0..2"]
        AC["Approach CENTER (Atas-Tengah)<br/>lx = 0, dy = 0..2"]
        AR["Approach RIGHT<br/>lx = +2, dy = 0..2"]
    end

    subgraph FRONT["DEPTH ROW 0 — FRONT DEFENSIVE ZONES (dy = 2..4)"]
        Z1["Zone 1 · FRONT-L<br/>lx = -2, dy = 3"]
        Z2["Zone 2 · FRONT-C<br/>lx = 0, dy = 3"]
        Z3["Zone 3 · FRONT-R<br/>lx = +2, dy = 3"]
    end

    subgraph REAR["DEPTH ROW 1 — REAR DEFENSIVE ZONES (dy = 4..6)"]
        Z4["Zone 4 · REAR-L<br/>lx = -2, dy = 5"]
        Z5["Zone 5 · REAR-C<br/>lx = 0, dy = 5"]
        Z6["Zone 6 · REAR-R<br/>lx = +2, dy = 5"]
    end

    WALL["WALL — BAWAH-TENGAH (lx = 0, dy = 6.5)<br/>ONE UNIFIED WALL HP AUTHORITY"]

    AL --> Z1 --> Z4 --> WALL
    AC --> Z2 --> Z5 --> WALL
    AR --> Z3 --> Z6 --> WALL
```

---

## 4. Camera Composition (Camera B — Vertical-Centered Isometric)

### 4.1 Target Framing, Titik Jangkar Kamera & Boss Bounding Box Eksak
- **Sumbu Simetri Vertikal**: Pusat Northern Approach `(lx = 0, dy = 1.0)` dan pusat Wall `(lx = 0, dy = 6.5)` terkunci pada `world_x = origin_x = 0`.
- **Rentang Horizontal Aktif (`world_x`)**: `[-192, +192]` (`384 px` untuk 3 lane) dan `[-224, +224]` (`448 px` dengan buttress/tepi tembok).
- **Rentang Vertikal Aktif & Kalkulasi Boss Bounding Box (Konsisten dengan Foot Pivot Phase 9A §3.C — Ukuran Final Boss Belum Ditetapkan)**:
  - Ground + margin bawah Wall (`world_y`): `[0.0, +240.0]` (`240.0 px`).
  - Pada titik `FAR` Approach (`approach_distance = 2`, `dy = 0.35`), foot pivot Boss berada di `world_y = 32 × 0.35 = +11.2 px`:

| Kandidat Kanvas Boss *(Belum Final)* | Foot Pivot `(px, py)` | Tinggi di Atas / Bawah Pivot | Bounding Box `world_y` di `FAR` (`foot = 11.2`) | Total Rentang ke Dasar Wall (`240.0`) | Margin vs HUD Bertumpuk (`256 px`) | Margin vs Compact HUD (`288 px`) | Bounding Box di Front Zone (`y = 86`) | Bounding Box di Rear Zone (`y = 150`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **`64 × 64` px** | `(32, 56)` | `56 px` atas / `8 px` bawah | **`[-44.8, +19.2]`** | **`284.8 px`** | **`-28.8 px`** (clip) | **`+3.2 px`** (sangat ketat) | `[+30.0, +94.0]` | `[+94.0, +158.0]` |
| **`96 × 96` px** | `(48, 84)` | `84 px` atas / `12 px` bawah | **`[-72.8, +23.2]`** | **`312.8 px`** | **`-56.8 px`** (clip berat) | **`-24.8 px`** (**masih clip**) | `[+2.0, +98.0]` | `[+66.0, +162.0]` |

  - *Konsekuensi Teknis*: Untuk `64 × 64` px, Compact Battle HUD (`288 px` bebas) hanya menyisakan margin total `3.2 px` pada `dy = 0.35`. Untuk `96 × 96` px, kanvas atas (`-72.8 px`) **masih terpotong `24.8 px` bahkan pada Compact HUD (`288 px`)** — sehingga jika developer memilih `96 × 96` px, dibutuhkan penyesuaian tambahan (mis. headroom atas `28 px` hanya untuk ayunan/transparan, menurunkan titik `FAR`, atau menurunkan `Camera2D.zoom`).
- **Kompensasi Sidebar pada Layar Battle (Temuan Teknis Penting)**:
  - Apabila Left Sidebar (`176 px` UI = `88 px` world pada kandidat `zoom = 2.0`) tetap terbuka saat `BATTLE`, titik pusat horizontal kamera **wajib mengarah ke pusat area playable sebelah kanan sidebar** (`camera_offset_x = -44 px` di ruang dunia, menggeser papan `+44 px` ke kanan), bukan pusat layar penuh — jika tidak, Lane LEFT berisiko tertutup sebagian oleh sidebar pada `1280×720`.
  - Opsi alternatif yang lebih lega secara visual: **Mode Battle HUD Kompak / Collapsible Sidebar** saat `STATE_BATTLE` aktif (keputusan UX menunggu persetujuan developer sebelum Phase 9C).

### 4.2 Alokasi Anggaran Vertikal HUD vs World (Asumsi Kandidat Desain: `1280×720`, `canvas_items`, `expand`, `Camera2D.zoom = 2.0`)
Di bawah asumsi target desain (`1280 × 720` + `Camera2D.zoom = 2.0`), tinggi ruang dunia tetap **`360 px`** pada semua rasio pengujian (`16:9`, `19.5:9`, `20:9`):

| Konfigurasi HUD Battle | Top HUD (UI → World) | Bottom HUD (UI → World) | Sisa Tinggi World Bebas | Kesesuaian Footprint (`240.0 / 284.8 / 312.8 px`) |
| :--- | :---: | :---: | :---: | :--- |
| **HUD Prototipe Bertumpuk** *(Global Header 48 + Tempo Bar 48; Command + Wall 112)* | `96 px` → `48 px` | `112 px` → `56 px` | **`256 px`** | **SEMPIT / CLIPPING**: Ground `240 px` hanya menyisakan `8 px` margin atas & bawah; Boss `64×64` di `FAR` terpotong **`28.8 px`** dan Boss `96×96` terpotong **`56.8 px`**. |
| **Compact Battle HUD (Rekomendasi)** *(Single Top Bar ≤56 px; Compact Command + Wall Bar ≤88 px)* | `56 px` → `28 px` | `88 px` → `44 px` | **`288 px`** | **KETAT (Boss `64×64`) / CLIP (Boss `96×96`)**: Ground `240 px` muat lega; Boss `64×64` (`284.8 px`) muat dengan margin ketat **`+3.2 px`**; Boss `96×96` (`312.8 px`) **masih terpotong `24.8 px`** di `dy = 0.35`. |

---

## 5. Viewport Validation (Analitis Pre-Godot — Belum Divalidasi di Godot)

> [!WARNING]
> **Status Validasi & Pemisahan Baseline**: Konfigurasi `project.godot` aktual **BELUM diubah** dan seluruh angka pada Bagian 5 adalah **evaluasi analitis di bawah asumsi target desain** — **bukan** konfigurasi aktif proyek dan **belum divalidasi secara runtime di Godot**.

### 5.0 Pemisahan Konfigurasi Project Aktual vs Target Desain vs Resolusi Pengujian

| Lapisan Baseline | Nilai / Konfigurasi | Status |
| :--- | :--- | :---: |
| **1. Konfigurasi Project Aktual (`project.godot` saat ini)** | Tidak ada `[display]` / `[rendering]` → default Godot **`1152 × 648`**, `stretch/mode = disabled`, `stretch/aspect = keep`, texture filter **`Linear`** | **AKTIF (Tidak diubah pada Phase 9B)** |
| **2. Target Desain Kandidat (Asumsi Evaluasi Phase 9B)** | Base viewport **`1280 × 720`** (`16:9`), `stretch/mode = canvas_items`, `stretch/aspect = expand`, `Camera2D.zoom = Vector2(2.0, 2.0)` (kanvas dunia efektif `640 × 360`), `texture_filter = Nearest` | **BELUM AKTIF / BELUM DIVALIDASI DI GODOT** |
| **3. Tiga Resolusi Pengujian Target** | **`1280 × 720`** (`16:9`), **`1560 × 720`** (`19.5:9`), dan **`1600 × 720`** (`20:9`) — dievaluasi dengan asumsi `canvas_items` + `expand` + `Camera2D.zoom = 2.0` | **ANALITIS (Wajib diuji di Godot pada Phase 9C)** |

*Penjelasan Asumsi Teknis*: Dengan `stretch/mode = canvas_items` dan `stretch/aspect = expand`, Godot mengunci tinggi logis UI di `720 px` (`360 px` world pada `zoom = 2.0`) sambil memperluas lebar secara horizontal untuk `19.5:9` (`1560×720` → `780×360` world) dan `20:9` (`1600×720` → `800×360` world) tanpa *black bars*. Jika developer nanti memilih `viewport` stretch atau base viewport selain `1280×720`, seluruh angka di bawah harus dihitung ulang.

### 5.1 Tabel Evaluasi 3 Resolusi Pengujian Target (Asumsi: Target Desain `1280×720`, `canvas_items`, `expand`, `zoom = 2.0`)

| Kriteria Evaluasi | **`1280 × 720` (`16:9`)** | **`1560 × 720` (`19.5:9`)** | **`1600 × 720` (`20:9`)** |
| :--- | :--- | :--- | :--- |
| **Rasio Aspek Eksak** | `1.7778` (`16:9`) | `2.1667` (`19.5:9`) | `2.2222` (`20:9`) |
| **Ruang Dunia Total (`zoom 2×`)** | `640 × 360` px | `780 × 360` px (`+140 px` lebar) | `800 × 360` px (`+160 px` lebar) |
| **Lebar Playable (Sidebar 176 px Terbuka)** | `552 px` (margin `52 px`/sisi di luar `448 px` Wall) | `692 px` (margin `122 px`/sisi) | `712 px` (margin `132 px`/sisi) |
| **Lebar Playable (Sidebar Collapse/Hidden)** | `640 px` (margin `96 px`/sisi) | `780 px` (margin `166 px`/sisi) | `800 px` (margin `176 px`/sisi) |
| **1. Northern Approach Terlihat** | **PASS (unit standar & Boss `64×64` dgn Compact HUD, margin `+3.2 px`)**; Boss `64×64` clip `28.8 px` di HUD bertumpuk; Boss `96×96` clip `24.8–56.8 px`. | Identik dengan `16:9` (tinggi dunia tetap `360 px`). | Identik dengan `16:9` (tinggi dunia tetap `360 px`). |
| **2. Seluruh 6 Tactical Zones Terlihat** | **PASS** (`384 × 128 px` penuh di tengah layar). | **PASS** (`384 × 128 px` di tengah, ekstra ruang perimeter kiri/kanan). | **PASS** (`384 × 128 px` di tengah, ekstra ruang perimeter kiri/kanan). |
| **3. Wall Terlihat Utuh** | **PASS** (`384–448 px` lebar penuh + Wall HP bar di bawah). | **PASS** (utuh + ruang buttress/dekorasi samping). | **PASS** (utuh + ruang buttress/dekorasi samping). |
| **4. Ketiga Lane Mudah Dibedakan** | **PASS** (jarak antar centerline `128 px` world = `256 px` layar). | **PASS** (`256 px` layar antar centerline). | **PASS** (`256 px` layar antar centerline). |
| **5. Tidak Ada Elemen Penting Terpotong** | **RISIKO TINGGI** di vertikal jika Top+Bottom HUD `>144 px` UI atau Boss `96×96` di `dy=0.35`; wajib *camera offset* jika sidebar terbuka. | **RISIKO PERIMETER & NOTCH**: `bg_battlefield_perimeter` `640×360` terlalu sempit (`780 > 640`) sehingga muncul ruang kosong `70 px`/sisi jika tidak tileable / diperlebar. | **RISIKO PERIMETER & NOTCH**: butuh `bg_battlefield_perimeter ≥ 800×360` (atau tileable) + *safe-area padding* `24–40 px` UI di tepi kiri/kanan untuk *punch-hole/notch* Android. |
| **6. Keseimbangan Komposisi** | Seimbang & rapat; pemanfaatan layar paling optimal. | Seimbang jika perimeter kiri/kanan diisi dekorasi pepohonan/tebing non-interaktif. | Seimbang jika HUD menempel ke *safe anchors* dan backdrop mengisi penuh `800 px`. |

### 5.2 Masalah Framing yang Ditemukan & Rekomendasi Perbaikan
1. **Masalah V1 — Keterbatasan Tinggi Vertikal (`256 px` HUD Bertumpuk / `288 px` Compact HUD)**:
   - *Rekomendasi*: Terapkan **Compact Battle HUD** (`≤56 px` atas, `≤88 px` bawah → `288 px` bebas) untuk memuat Boss `64×64` (`284.8 px`). Jika developer memilih Boss `96×96` (`312.8 px`), diperlukan penyesuaian tambahan (memastikan bagian atas kanvas `96×96` hanyalah margin transparan ayunan, menyesuaikan posisi visual `FAR`, atau mengevaluasi `zoom < 2.0`).
2. **Masalah V2 — Pergeseran Centerline jika Sidebar Terbuka**:
   - *Rekomendasi*: Hitung `camera.offset.x` secara dinamis terhadap lebar area battle aktual (`battle_viewport_rect`), atau gunakan sidebar *drawer/collapsible* saat `STATE_BATTLE` aktif.
3. **Masalah V3 — Lebar Backdrop Perimeter di `19.5:9` & `20:9` (`780–800 px` > `640 px`)**:
   - *Rekomendasi*: Desain `bg_battlefield_perimeter` (`P1`) sebagai **tileable perimeter terrain** atau kanvas minimal **`832 × 360` px** agar tidak pernah menampilkan celah kosong di layar `20:9` (`1600×720`) maupun rasio `21:9`.
4. **Masalah V4 — Mobile Display Cutout / Safe Area (`19.5:9` & `20:9`)**:
   - *Rekomendasi*: Gunakan `DisplayServer.get_display_safe_area()` pada `UILayer` (`CanvasLayer`) di Phase 9C+ agar tombol sudut kiri/kanan tetap `≥ 44×44` px dan tidak tertimpa kamera depan/rounded corner Android.

---

## 6. Unit Density Test Scenarios & Analysis

### 6.1 Geometri Ruang Internal Zona (`128 × 64` px Diamond) & Analisis Jarak Antar-Sprite
Pada diamond `128 × 64` px (`|x|/64 + |y|/32 ≤ 1`), lebar bentang horizontal (*chord width*) mengecil menjauhi pusat vertikal zona:
- `|y| = 0 px` (tengah zona): lebar usable = **`128 px`** (`halfChord = 64.0 px`)
- `|y| = 2 px`: lebar usable = **`120 px`** (`halfChord = 60.0 px`)
- `|y| = 10 px`: lebar usable = **`88 px`** (`halfChord = 44.0 px`)
- `|y| = 12 px`: lebar usable = **`80 px`** (`halfChord = 40.0 px`)
- `|y| = 15 px`: lebar usable = **`68 px`** (`halfChord = 34.0 px`)
- `|y| = 16 px`: lebar usable = **`64 px`** (`halfChord = 32.0 px`)

#### Pemisahan Jarak Antarpusat vs Jarak Kosong Antarbatas Sprite
Untuk menghindari ketidaksesuaian perhitungan (seperti temuan audit sebelumnya di mana slot `-24, -8, +8, +24` hanya berjarak pusat `16 px` dan menghasilkan overlap tubuh `-2 px`), seluruh perhitungan memisahkan secara eksplisit:
- **Jarak Antarpusat (*Center-to-Center Distance*)**: `Δx = |x₂ - x₁|` (dan Euclidean `√(Δx² + Δy²)`).
- **Jarak Kosong Antarbatas Tubuh (*Visible Body Gap*)**: `Δx - body_width` (menggunakan lebar siluet efektif `~18 px` untuk Hero/Soldier `1:1` texel density; jika negatif = overlap siluet tubuh).
- **Jarak Kosong Antarbatas Kanvas (*Canvas Box Gap*)**: `Δx - canvas_width` (`32 px` untuk `32×32`, `48 px` untuk `48×48`; nilai negatif menandakan area margin transparan kanvas saling bersinggungan, bukan selalu overlap piksel figur selama *Visible Body Gap* `> 0`).
- **Uji Keterkurungan Diamond (*Diamond Containment*)**: mengecek batas kaki (`|x|/64 + |y|/32 ≤ 1`), batas tubuh (`|x| + 9 ≤ halfChord`), dan batas kanvas `32×32` (`|x| + 16 ≤ halfChord`).

#### Hasil Perhitungan Formasi 2-Lapis Defender (Tanpa Overlap Tak Disengaja & Benar Secara Y-Sort)
**Koreksi Y-Sort Kunci**: Dalam Camera B, koordinat `world_y` lebih besar digambar **di depan**. Oleh karena itu, **Party 1 Heroes ditempatkan pada Tier Selatan (`y = +10..+16`, di depan secara Y-sort agar Hero tidak pernah tertutup Soldier)**, sedangkan **Soldier Squads ditempatkan pada Tier Utara-Defender (`y = +2`, memanfaatkan chord terlebar `120 px`)**:

| Formasi Defender | Offset `(dx, dy)` | Jarak Antarpusat `Δx` | Gap Tubuh (`18 px`) | Gap Kanvas `32×32` | Gap Kanvas `48×48` | Dalam Diamond (`body` / `canvas32`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **3 Heroes — Kapasitas Aktual Party 1** (`PartyModel.MAX_MEMBERS = 3`) | `(-24, +12)`, `(0, +15)`, `(+24, +12)` | **`24 px`** *(euc `24.19 px`)* | **`+6 px`** (bebas overlap) | `-8 px` *(margin transparan)* | `-24 px` *(margin ayunan)* | **100% INSIDE** (`body 33≤40`, `canvas32 40≤40`) |
| **4 Heroes — Visual Stress Test (2-Row Staggered, Direkomendasikan)** | Depan: `(-26, +10), (+26, +10)`<br>Belakang: `(-13, +16), (+13, +16)` | Depan **`52 px`**<br>Belakang **`26 px`** | Depan **`+34 px`**<br>Belakang **`+8 px`** | Depan **`+20 px`**<br>Belakang `-6 px` | Depan **`+4 px`**<br>Belakang `-22 px` | **100% INSIDE** (`42≤44` & `29≤32`) |
| **4 Heroes — Visual Stress Test (1-Row Arc, Alternatif)** | `(-33, +10), (-11, +12), (+11, +12), (+33, +10)` | **`22 px`** | **`+4 px`** | `-10 px` | `-26 px` | Body INSIDE (`42≤44`), **Canvas32 keluar `5 px`** (`49>44`) |
| **3 Soldier Squads** *(Tier Utara-Defender, 1 sprite representatif + badge `xN`/regu)* | `(-42, +2)`, `(0, +2)`, `(+42, +2)` *(2 regu: `(-36, +2), (+36, +2)`)* | **`42 px`** | **`+24 px`** | **`+10 px`** (0 overlap kanvas!) | N/A *(Soldier `32×32`)* | **100% INSIDE** (`body 51≤60`, `canvas32 58≤60`) |

*Catatan Jujur*: Ketika **4 Hero (stress test) + 3 Soldier Squads** aktif bersamaan (total 7 sprite defender di sisi selatan satu zona), seluruh 7 kaki dan tubuh berada 100% di dalam diamond dan tidak saling menutup secara horizontal — **namun** hal ini hanya tercapai dengan membatasi setiap regu prajurit menjadi **1 sprite representatif + badge kuantitas `xN`** (tidak merender banyak sprite penuh per regu) serta mengandalkan Y-sort Hero di depan Soldier. Kelayakan visual tetap **wajib diuji langsung di Godot** sebelum ukuran zona dikunci.

### 6.2 Matriks 6 Skenario Pengujian Kepadatan (*Unit Density Stress Matrix*)

| ID | Skenario Uji | Komposisi Unit dalam 1 Zona / 1 Lane (Tanpa Pengurangan Unit Gameplay) | Evaluasi Keterbacaan & Temuan | Solusi Teknis yang Diperlukan |
| :---: | :--- | :--- | :--- | :--- |
| **UD-1** | **Baseline Normal** | 1–3 Hero (`Party 1`, kapasitas aktual) + 1 Soldier Squad (`x10`) + 1 Basic Enemy Group (`Goblin x15`) di Zone 2. | **BAIK**: Hero (`y=+12..+15`), Soldier (`y=+2`), dan Goblin (`y=-10`) terpisah jelas dengan jarak tubuh `≥ +6 px`; lane & `xN` badge terbaca. | Gunakan 1–3 sprite representatif + badge `xN` untuk grup agregat (bukan 15 sprite individual). |
| **UD-2** | **Kapasitas Aktual 3 Hero vs Visual Stress Test 4 Hero + 3 Soldier Squads** | Uji A (Aktual): **3 Hero** (`PartyModel.MAX_MEMBERS = 3`) + **3 Soldier Squads** di Zone 5.<br>Uji B (Stress Test Non-Domain): **4 Hero** + **3 Soldier Squads** bersamaan di Zone 5. | **Uji A (3 Hero + 3 Soldier)**: Muat 100% di dalam diamond (`Δx Hero = 24 px`, `+6 px` body gap; `Δx Soldier = 42 px`, `+10 px` canvas gap; Hero di depan secara Y-sort).<br>**Uji B (4 Hero + 3 Soldier — Stress Test)**: 1-row 4 Hero keluar `5 px` di tepi kanvas; **2-row staggered 4 Hero** (`Δx 52/26 px`) muat 100% di dalam diamond, namun 7 sprite total membuat sisi selatan sangat padat. | 1. **Formasi 2-Lapis Terbalik (Y-Sort Safe)**: Soldier Squads di Tier Utara (`y=+2`), Heroes di Tier Selatan (`y=+10..+16`) agar Hero tidak pernah tertutup Soldier.<br>2. **Representative Cap**: Maks **1 sprite representatif + badge `xN`** per Soldier Squad saat ≥2 regu berada di zona yang sama (prioritas visual: Hero > Boss/Elite > Soldier representative > Basic cluster).<br>3. Wajib uji visual di Godot untuk konfirmasi apakah `48×48` Hero memerlukan zona lebih lebar. |
| **UD-3** | **Multi-Group Enemy Stack (Basic + Elite dalam 1 Lane)** | Wave tinggi (mis. Wave 50+): `Orc x25` (Basic) + `Orc Berserker x4` (Elite) bertempur bersamaan di Zone 2, sementara grup berikutnya masih bergerak di Approach lane yang sama (`MID`/`NEAR`). | **SEDANG–PADAT**: Jika 2 grup menumpuk di pusat utara yang sama, Elite (`48×48`) akan menutupi Basic (`32×32`) atau membingungkan target `FOCUS_TARGET`. | Tetapkan **Anchor Terpisah per Kelas Monster**: Elite mengambil slot utama utara-tengah `(0, -12)`, Basic mengapit di kiri/kanan `(-28, -8)` / `(+28, -8)` (`Δx = 28 px`, `+10 px` body gap terhadap Basic `18 px`), dengan badge kelas & `xN` terpisah. |
| **UD-4** | **Large Enemy & Boss Wave (`Dullahan` + `Skeleton` + `Skeleton Knight` + `Golem`)** | Wave 10/50/100: **`Dullahan`** (`64×64` atau `96×96` — belum final) muncul di **`boss_lane` otoritatif** (`LEFT`, `CENTER`, atau `RIGHT`) bersama `Skeleton Knight` (`48×48`) + `Skeleton x30` + Party 1 (serta uji `Crystal Golem` `48–64 px`). | **KRITIS / OVERLAP VERTIKAL & HORIZONTAL**: `64×64` (`pivot (32,56)`) menjulang `56 px` ke atas (`y=+30` di Front Zone, `y=+94` di Rear Zone); `96×96` (`pivot (48,84)`) menjulang `84 px` ke atas (`y=+2` di Front Zone, `y=+66` di Rear Zone — menutupi hampir seluruh Front Zone di atasnya!) dan berpotensi clip `-24.8 px` di `FAR` Approach. | 1. **Boss Center Reservation (Per Lane Boss)**: Berlaku pada zona di **lane tempat Boss berada** (`boss_lane` otoritatif), anchor eksklusif `(0, -10)`, unit pengiring bergeser ke sayap `x = ±34 px`.<br>2. **Boss HP Bar dipindah ke Top HUD**.<br>3. Ukuran final Boss (`64×64` vs `96×96`) tetap keputusan developer setelah menimbang data bounding box §4.1. |
| **UD-5** | **Mixed Ground + Air (`Bat` / `Bloodwing Bat` + Ground Defenders)** | `Bloodwing Bat` (`48×48`, Air) + `Bat x20` (`32×32`, Air) menyerang Defender di Zone 1/2/3 atau menyerang Wall di Zone 4/5/6. | **RISIKO AMBIGUITAS LANE/BARIS**: Sprite udara melayang `-14` s/d `-18 px` ke atas dapat terlihat seolah berada di baris utara (Front Row) padahal secara logis berada di Rear Row! | 1. **Ground Shadow Wajib Terkunci di Koordinat Kaki Logis `(world_x, world_y)`** (`ShadowLayer`) sebagai jangkar lane/zona yang tak terbantahkan.<br>2. Sprite udara di `AirEnemiesLayer` (`z_index = 4`) berada tepat vertikal di atas bayangannya (offset `dx = 0, dy = -14 px`), menjaga alignment lane vertikal. |
| **UD-6** | **Full 3-Lane Simultaneous Siege (Worst-Case Full Board)** | Ketiga lane (`LEFT`, `CENTER`, `RIGHT`) terisi penuh bersamaan di Approach + Front Row + Rear Row + Boss pada `boss_lane` otoritatif + VFX serangan/aura aktif. | **RISIKO VISUAL NOISE**: Total 18+ micro-HP bars + 20+ angka `xN` + aura rings dapat membuat layar HP 6" penuh sesak. | 1. **Aggregated Micro-HUD**: Maks 1 micro-HP bar per `EnemyGroup` aktif (sembunyikan bar penuh bila belum terkena damage, tampilkan otomatis saat HP `<100%` atau Boss/Elite).<br>2. **VFX Opacity & Budget Cap**: Batasi overlay VFX simultan per zona (pool ringan) & gunakan warna latar terdesaturasi agar siluet unit tetap dominan. |

### 6.3 Ringkasan Pertanyaan Evaluasi Kepadatan
1. **Apakah Hero masih mudah dikenali?** Ya — pada kapasitas aktual **3 Hero** (`Δx = 24 px`, `+6 px` body gap, 100% di dalam diamond) dan stress test **4 Hero 2-row** (`Δx = 52/26 px`, `+34/+8 px` body gap), Hero berada di Tier Selatan sehingga digambar **di depan** Soldier oleh Y-sort.
2. **Apakah kelompok prajurit tidak saling menutupi?** Ya — hingga 3 Soldier Squads di Tier Utara (`(-42, +2), (0, +2), (+42, +2)`) memiliki jarak pusat `42 px` (`+10 px` gap penuh pada kanvas `32×32`, 100% di dalam diamond) **dengan syarat** tiap regu dibatasi ke 1 sprite representatif + badge `xN`.
3. **Apakah musuh dapat dibedakan berdasarkan lane?** Ya — centerline vertikal (`world_x = -128, 0, +128`) memisahkan `LEFT`, `CENTER`, dan `RIGHT` tanpa persilangan, dan Boss mengikuti `boss_lane` otoritatif dari gameplay.
4. **Apakah Boss memiliki ruang visual yang cukup?** Pada **`64×64` px** terkendali dengan Boss Center Reservation & Compact HUD (`+3.2 px` margin di `FAR`); pada **`96×96` px** ruang vertikal sangat ketat (clip `-24.8 px` di `FAR` pada `zoom = 2.0` dan menjulang `84 px` ke zona atas) — keputusan ukuran final Boss menunggu developer & uji Godot.
5. **Apakah informasi battlefield tetap terbaca saat ramai?** Membutuhkan disiplin **Prioritas Visual (Hero > Boss/Elite > Soldier Representative > Basic Cluster)**, **Smart Micro-HUD**, dan pemindahan Boss HP ke Top HUD.

---

## 7. Coordinate & Placement Specification

### 7.1 Pemisahan 4 Ruang Koordinat & Persamaan Proyeksi (Konsisten 100% dengan Phase 9A)
Untuk menghilangkan ambiguitas antara ruang proyeksi pra-kamera dan piksel layar pasca-kamera, Phase 9B memisahkan secara tegas **4 ruang koordinat**:

1. **Tactical Coordinates `(lx, dy)`**: Koordinat logis lane (`lx ∈ [-3, +3]`) dan kedalaman **NORTH → SOUTH** (`dy ∈ [0, 7]`).
2. **Isometric Tile Coordinates `(u, v)`**: Indeks `TileMapLayer` isometrik `2:1` (`TILE_W = 64.0`, `TILE_H = 32.0`, `HALF_W = 32.0`, `HALF_H = 16.0`) via transformasi basis dari vektor `[dy, lx]^T`:
   ```text
   u = dy + lx
   v = dy - lx

   Matriks M = | 1   1 |    →  det(M) = (1)(-1) - (1)(1) = -2 ≠ 0,   |det(M)| = 2
               | 1  -1 |

   Inverse eksak:
   lx = (u - v) / 2
   dy = (u + v) / 2
   ```
3. **Projected World Coordinates `(world_x, world_y)`**: Posisi 2D di dalam `BattlefieldIsoView` **sebelum** transformasi `Camera2D` (`zoom`, `offset`) dan stretch viewport:
   ```text
   world_x = origin_x + (u - v) * HALF_W = origin_x + 64 * lx
   world_y = origin_y + (u + v) * HALF_H = origin_y + 32 * dy
   ```
   *(Catatan keselarasan terminologi Phase 9A: simbol `screen_x`/`screen_y` pada rumus proyeksi dasar Phase 9A merujuk pada ruang proyeksi 2D pra-kamera ini, yang pada Phase 9B diperjelas menjadi `world_x`/`world_y` agar tidak tumpang tindih dengan koordinat piksel layar pasca-`Camera2D`.)*
4. **Screen / Viewport Coordinates `(screen_x, screen_y)` (`screen_pt`)**: Koordinat piksel aktual pada layar/viewport **setelah** transformasi `Camera2D` dan stretch (`canvas_items`, `expand`):
   ```text
   screen_pt = battlefield_root.get_canvas_transform() * Vector2(world_x, world_y)
   ```

*Verifikasi Centerline Vertikal*: Nilai `lx` konstan menghasilkan garis vertikal murni pada `world_x` (`LEFT: -128`, `CENTER: 0`, `RIGHT: +128`), sementara kenaikan `dy` menggerakkan posisi lurus **NORTH → SOUTH** tanpa stagger yang mengaburkan identitas lane.

### 7.2 Aturan Lane & Tactical Zone Assignment (Read-Only dari Domain)

| Domain `tactical_zone` | Domain `lane` | Rentang `lx` | Rentang `dy` | Pusat `(lx, dy)` | Pusat `(u, v)` | Pusat Projected World `(world_x, world_y)` (`origin = 0,0`) |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `0` (`OUTER_FIELD`) | `LEFT` | `[-3.0, -1.0)` | `[0.0, 2.0)` | `(-2.0, 1.0)` | `(-1.0, 3.0)` | `(-128, 32)` |
| `0` (`OUTER_FIELD`) | `CENTER` | `[-1.0, +1.0)` | `[0.0, 2.0)` | `( 0.0, 1.0)` | `( 1.0, 1.0)` | `(   0, 32)` |
| `0` (`OUTER_FIELD`) | `RIGHT` | `[+1.0, +3.0]` | `[0.0, 2.0)` | `(+2.0, 1.0)` | `( 3.0, -1.0)` | `(+128, 32)` |
| **`1` (`FRONT-L`)** | `LEFT` | `[-3.0, -1.0)` | `[2.0, 4.0)` | `(-2.0, 3.0)` | `( 1.0, 5.0)` | `(-128, 96)` |
| **`2` (`FRONT-C`)** | `CENTER` | `[-1.0, +1.0)` | `[2.0, 4.0)` | `( 0.0, 3.0)` | `( 3.0, 3.0)` | `(   0, 96)` |
| **`3` (`FRONT-R`)** | `RIGHT` | `[+1.0, +3.0]` | `[2.0, 4.0)` | `(+2.0, 3.0)` | `( 5.0, 1.0)` | `(+128, 96)` |
| **`4` (`REAR-L`)** | `LEFT` | `[-3.0, -1.0)` | `[4.0, 6.0)` | `(-2.0, 5.0)` | `( 3.0, 7.0)` | `(-128, 160)` |
| **`5` (`REAR-C`)** | `CENTER` | `[-1.0, +1.0)` | `[4.0, 6.0)` | `( 0.0, 5.0)` | `( 5.0, 5.0)` | `(   0, 160)` |
| **`6` (`REAR-R`)** | `RIGHT` | `[+1.0, +3.0]` | `[4.0, 6.0)` | `(+2.0, 5.0)` | `( 7.0, 3.0)` | `(+128, 160)` |
| **Wall (Unified HP)** | `L / C / R` | `[-3.0, +3.0]` | `[6.0, 7.0]` | `( 0.0, 6.5)` | `( 6.5, 6.5)` | `(   0, 208)` |

### 7.3 Deterministic Sub-Slot Placement Table (Offset Piksel World Relatif terhadap Pusat Zona)
Setiap entitas dihitung dari `zone_center_world + sub_slot_offset` (piksel *Projected World*, acuan **foot pivot**):

| Entitas | Kondisi / Slot | Offset `(dx, dy)` dari Pusat Zona | Jarak Pusat `Δx` & Catatan Bounding Box |
| :--- | :--- | :---: | :--- |
| **Party 1 Heroes — Kapasitas Aktual (1–3 Hero, `MAX_MEMBERS = 3`)** | 1 Hero / 2 Hero / 3 Hero | 1H: `(0, +14)`<br>2H: `(-16, +13), (+16, +13)`<br>3H: **`(-24, +12), (0, +15), (+24, +12)`** | 3H: `Δx = 24 px` (`+6 px` body gap, 100% di dalam diamond termasuk kanvas `32×32`); Tier Selatan sehingga Y-sort menggambar Hero **di depan** Soldier. |
| **Party 1 Heroes — Visual Stress Test (4 Hero, Non-Domain)** | 2-Row Staggered (0..3) | Depan: `(-26, +10), (+26, +10)`<br>Belakang: `(-13, +16), (+13, +16)` | `Δx = 52 px` (depan, `+34 px` body / `+20 px` canvas32 / `+4 px` canvas48) & `26 px` (belakang, `+8 px` body); 100% di dalam diamond. |
| **Soldier Squads (1–3 grup)** | 1 / 2 / 3 Regu | 1G: `(0, +2)`<br>2G: `(-36, +2), (+36, +2)`<br>3G: **`(-42, +2), (0, +2), (+42, +2)`** | Tier Utara-Defender (`chord = 120 px`): `Δx = 42 px` (`+24 px` body gap, **`+10 px` gap kanvas `32×32`**), 100% di dalam diamond; maks 1 sprite representatif + badge `xN` per regu saat ≥2 regu. |
| **Enemy — Basic** | Sendirian / Mengapit Elite-Boss | `(0, -10)` atau `(-28, -8)`, `(+28, -8)` | `Δx = 28 px` dari pusat (`+10 px` body gap); grup besar menampilkan 1–3 sprite cluster mikro (`±5 px`) + badge `xN`. |
| **Enemy — Elite** | Tanpa Boss / Bersama Boss | `(0, -12)` atau `(-34, -10)` / `(+34, -10)` | Terpisah dari anchor Boss agar siluet Elite (`48×48`) & trait VFX tetap terbaca. |
| **Enemy — Boss (`Dullahan`)** | Eksklusif pada `boss_lane` otoritatif | `(0, -10)` | **Boss Center Reservation** hanya pada zona di lane tempat Boss berada (`LEFT`, `CENTER`, atau `RIGHT`); unit lain di zona tersebut bergeser ke sayap `±34 px`. |
| **Enemy — Air (`Bat`, `Bloodwing`)** | Ground Shadow / Sprite Visual | Shadow di `(slot_x, slot_y)`, Sprite di `(slot_x, slot_y - 14)` | Bayangan tanah terkunci di koordinat kaki logis agar identitas lane & zona tidak ambigu. |

### 7.4 Enemy Movement Presentation (`NORTH → SOUTH`)
Pergerakan visual selalu mengikuti state otoritatif `EnemyGroup` pada `lane` yang diberikan gameplay (`LEFT`, `CENTER`, atau `RIGHT` — termasuk `boss_lane` otoritatif untuk `Dullahan`, tidak pernah memotong lane):
1. `tactical_zone == 0` (`OUTER_FIELD`):
   - `arrival_delay_ticks > 0` → belum terlihat di papan (menunggu jadwal kedatangan Phase 8D).
   - `approach_distance == 2` (`FAR`) → `dy = 0.35` (`world_y = 11.2`).
   - `approach_distance == 1` (`MID`) → `dy = 1.00` (`world_y = 32.0`).
   - `approach_distance == 0` (`NEAR`) → `dy = 1.65` (`world_y = 52.8`).
2. `tactical_zone ∈ {1, 2, 3}` (Front Row) → `dy = 3.0` (`world_y = 96.0`) + enemy sub-slot offset.
3. `tactical_zone ∈ {4, 5, 6}` (Rear Row):
   - Bertempur dengan defender → `dy = 5.0` (`world_y = 160.0`) + enemy sub-slot offset.
   - `at_wall == true` (kontak Wall) → `dy = 5.85` (`world_y = 187.2`, tepat di depan parapet Wall pada lane-nya).
4. **Interpolasi & Tempo**: Transisi antar titik menggunakan `Tween` visual murni dengan durasi `base_duration / battle_speed` (`1x/2x/4x`), berhenti seketika saat `battle_paused == true`, dan langsung snap saat `Instant Resolve`.

### 7.5 Screen-to-World Conversion untuk Input Tap / Selection
Untuk setiap klik mouse / tap layar pada **Screen Coordinates** `screen_pt = Vector2(screen_x, screen_y)`:
```text
1. Screen → Projected World (mengompensasi Camera2D zoom, offset, & stretch viewport):
   world_pt = battlefield_root.get_canvas_transform().affine_inverse() * screen_pt
   world_x = world_pt.x
   world_y = world_pt.y

2. Projected World → Isometric Tile (u, v) → Tactical (lx, dy):
   dx   = world_x - origin_x
   dy_w = world_y - origin_y
   u    = (dx / 32.0 + dy_w / 16.0) / 2.0
   v    = (dy_w / 16.0 - dx / 32.0) / 2.0
   lx   = (u - v) / 2.0         # ekuivalen dx / 64.0
   dy   = (u + v) / 2.0         # ekuivalen dy_w / 32.0

3. Evaluasi Tactical Zone valid (hanya 6 Player Defensive Zones untuk Deploy / MOVE):
   - Jika dy < 2.0 atau dy >= 6.0 atau lx < -3.0 atau lx > 3.0 → di luar Zone 1..6 (tolak / cek tap musuh untuk FOCUS_TARGET).
   - lane_col  = 0 if lx < -1.0 else (1 if lx < 1.0 else 2)  # 0=LEFT, 1=CENTER, 2=RIGHT
   - depth_row = 0 if dy < 4.0 else 1                         # 0=FRONT, 1=REAR
   - tactical_zone = depth_row * 3 + lane_col + 1             # tepat 1..6
```
*Verifikasi Boundary*: Tap yang memetakan ke `world_pt = (-128, 96)` → `(u=1, v=5)` → `(lx=-2, dy=3)` → `tactical_zone = 1`. Tap yang memetakan ke `world_pt = (+128, 160)` → `(u=7, v=3)` → `(lx=+2, dy=5)` → `tactical_zone = 6`. **100% konsisten, bijektif (`det = -2`), dan bebas dari ambiguitas ruang koordinat.**

---

## 8. Technical Integration Preparation (Referensi Phase 9C+)

### 8.1 Struktur Node & Hierarki Layer yang Direkomendasikan
```text
BattleSceneRoot (Node)
├── GameController (Node — existing intent boundary, tidak berubah)
├── WorldViewport / BattlefieldIsoView (Node2D — read-only observer GameStateSnapshot)
│   ├── BattlefieldCamera (Camera2D — zoom kandidat 2.0, pixel snap, offset playable rect)
│   ├── BackgroundLayer (Node2D, z_index = -10)         # bg_battlefield_perimeter (≥ 800×360)
│   ├── TerrainLayer (TileMapLayer, z_index = 0)        # 64×32 iso tiles (Approach + Zones 1..6)
│   ├── TacticalZoneLayer (Node2D, z_index = 1)         # 6 instances overlay_zone_border/selected
│   ├── ShadowLayer (Node2D, z_index = 2)               # Ground shadows (ground & air anchor)
│   ├── EntitiesLayer (Node2D, z_index = 3, y_sort_enabled = true)
│   │   ├── WallVisualNode (Node2D)                     # wall_segment + wall_gatehouse (1 Wall HP)
│   │   ├── DefenderUnitsRoot (Node2D)                  # Party 1 HeroSprites + SoldierSquadSprites
│   │   └── GroundEnemiesRoot (Node2D)                  # Basic, Elite (ground), Boss Dullahan
│   ├── AirEnemiesLayer (Node2D, z_index = 4, y_sort_enabled = true) # Bat & Bloodwing hover
│   ├── VfxLayer (Node2D, z_index = 5)                  # Projectiles, slashes, heal, boss VFX
│   └── WorldMicroHudLayer (Node2D, z_index = 6)        # Compact xN badges, micro HP bars, focus reticle
└── UILayer (CanvasLayer, layer = 10)
    └── ManagementAndBattleHUD (Control — safe-area anchored, 9 pages, compact battle bars, modals)
```

### 8.2 Aturan Sorting, Depth & Input Priority
- **Sorting**: `EntitiesLayer.y_sort_enabled = true` mengurutkan Wall, Hero, Soldier, dan musuh darat secara otomatis berdasarkan koordinat `Y` kaki (*bottom-center pivot*). Karena `WallVisualNode` berada di `y = 208` (`dy = 6.5`), unit di Rear Row (`y = 148..187`) otomatis tergambar di belakang parapet depan Wall saat mendekat, sementara sprite yang berada di selatan parapet (bila ada) berada di depan.
- **Air Layer Separation**: `AirEnemiesLayer` berada pada `z_index = 4` (di atas `EntitiesLayer` `z_index = 3`) sehingga `Bat`/`Bloodwing Bat` tidak pernah terpotong di belakang kepala Hero/Wall, sementara bayangannya di `ShadowLayer` (`z_index = 2`) tetap menempel di tanah.
- **Input Priority**: `UILayer` (`Control`) menangkap event UI terlebih dahulu (`mouse_filter = STOP` pada tombol/panel); hanya tap pada area battlefield terbuka (`_unhandled_input`) yang diteruskan ke konversi *screen-to-world* untuk memilih `Zone 1..6` atau target `FOCUS_TARGET`.
- **Pemisahan Data Gameplay vs Presentasi**:
  - `BattlefieldIsoView` **hanya berlangganan** `GameCoordinator.state_changed(snapshot)` dan membaca: `battle_party_data`, `battle_deployments_data`, `enemy_groups_data`, `fortress_data` (`get_wall_summary()`), `battle_speed`, `battle_paused`, `battle_tick`, `active_commander_intents`.
  - Seluruh aksi player (Deploy ke Zone 1..6, `MOVE`, `FOCUS_TARGET`, `PAUSE`, `1x/2x/4x`) tetap dikirim melalui `GameController` (API Phase 1–8 tidak diubah).
  - Node visual di-pool / di-update *in-place* berdasarkan `group_id` / `composition_id` / `hero_id` (tanpa menghancurkan & membuat ulang node tiap tick, menjaga kompatibilitas test in-place update Phase 6F dan performa mobile Android).

---

## 9. Known Risks & Unresolved Issues

| ID | Risiko / Isu Belum Selesai | Dampak | Mitigasi / Rencana Penyelesaian |
| :---: | :--- | :---: | :--- |
| **R1** | **Tinggi Vertikal Ketat pada `zoom = 2.0` (`256 px` HUD bertumpuk / `288 px` Compact HUD; Boss `64×64` butuh `284.8 px`, Boss `96×96` butuh `312.8 px`)** | Tinggi | Terapkan Compact Battle HUD (`≤56 px` atas + `≤88 px` bawah → `288 px` bebas) dan validasi langsung di Godot pada Phase 9C; untuk Boss `96×96` wajib penyesuaian headroom/posisi `FAR` atau `zoom`. |
| **R2** | **Kepadatan Zona `128 × 64` px pada `UD-2` (Stress Test 4 Hero + 3 Soldier Squads) & `UD-4` (Boss `96×96` menjulang `84 px` + Skeletons)** | Tinggi | Gunakan Formasi 2-Lapis Terbalik (Soldier `y=+2` di utara, Hero `y=+10..+16` di depan via Y-sort) + representative cap 1 sprite/regu prajurit; jika uji visual Godot masih sesak, evaluasi pelebaran zona ke `3×2` tiles (`192×64` px). |
| **R3** | **Ukuran Backdrop Perimeter pada `19.5:9` (`780 px`) & `20:9` (`800 px`)** | Sedang | Pastikan `bg_battlefield_perimeter` (`P1`) tileable atau berukuran minimal `832 × 360` px (bukan `640×360` statis). |
| **R4** | **Pergeseran Centerline jika Sidebar 176 px Tetap Terbuka di Battle** | Sedang | Pusat `Camera2D` wajib memperhitungkan `playable_battle_rect`, atau buat sidebar *collapsible* saat `STATE_BATTLE`. |
| **R5** | **Overlap Parapet `wall_gatehouse_intact` (`128×96`) dengan Kaki Defender di Zone 5 (`y = 179`)** | Sedang | Kalibrasi tinggi parapet vs anchor `y = 208` pada saat prototipe layout di Godot (pastikan kaki unit Zone 5 tidak tertutup menara gerbang). |
| **R6** | **Belum Ada Validasi Runtime di Godot / Perangkat Android** | Tinggi | Seluruh angka `1280×720`, `1560×720`, `1600×720`, `zoom = 2.0`, dan `44×44` touch target masih berstatus **pre-Godot analytical**; wajib diuji pada Phase 9C sebelum produksi penuh P1/P2. |
| **R7** | **Keputusan Ukuran Final Kanvas Hero (`32×32` vs `48×48`), Boss (`64×64` vs `96×96`), dan Arah Hadap (`1` vs `2–4`)** | Sedang | Harus dikunci developer sebelum produksi batch P0/P1 agar tidak ada gambar ulang (*rework*). |

---

## 10. Acceptance Criteria Phase 9B

Status pemenuhan kriteria perencanaan & validasi analitis Phase 9B (penutupan penuh tetap menunggu review & persetujuan developer):

- [x] Battlefield layout Camera B terdokumentasi (Bagian 3.1 & 3.2 — diagram ASCII + Mermaid non-final).
- [x] Northern Approach (atas-tengah) dan Wall (bawah-tengah) berada pada komposisi vertikal-tengah yang benar (`world_x = origin_x`).
- [x] Ketiga lane (`LEFT`, `CENTER`, `RIGHT`) memiliki centerline vertikal jelas (`-128, 0, +128`) tanpa persilangan dan mudah dibedakan.
- [x] Enam tactical zones (`Zone 1..6`, 3 lane × 2 depth row) terpetakan lengkap secara analitis.
- [x] Framing `1280×720` (`16:9`) dievaluasi secara matematis beserta masalah vertikal & sidebar (Bagian 5 — *belum diuji di Godot*).
- [x] Framing `1560×720` (`19.5:9`) dievaluasi secara matematis beserta kebutuhan perimeter backdrop & safe-area (Bagian 5 — *belum diuji di Godot*).
- [x] Framing `1600×720` (`20:9`) dievaluasi secara matematis beserta kebutuhan perimeter `≥ 800×360` & notch padding (Bagian 5 — *belum diuji di Godot*).
- [x] Unit density test (`UD-1` s/d `UD-6`: maks 4 Hero, beberapa regu Soldier, beberapa grup musuh Basic/Elite, Boss `Dullahan`, Ground & Air) terdokumentasi beserta solusi teknisnya (Bagian 6).
- [x] Koordinat, transformasi (`det = -2`, `|det| = 2`), inversi, sub-slot placement, pergerakan musuh, dan *screen-to-world* terdokumentasi konsisten dengan Phase 9A (Bagian 7).
- [x] Risiko visual dan teknis (`R1–R7`) dicatat secara transparan (Bagian 9).
- [ ] **Manual review & persetujuan eksplisit developer** terhadap diagram dan rancangan layout Phase 9B (*menunggu konfirmasi developer*).

---

## 11. Manual Validation Checklist (Untuk Review Developer & Uji Awal Phase 9C)

### A. Review Dokumen Phase 9B (Saat Ini — Sebelum Approve Phase 9B)
- [ ] Diagram Camera B (Bagian 3) sesuai dengan visi visual Northern Approach (atas-tengah) → 6 Zona → Wall (bawah-tengah).
- [ ] Setuju dengan strategi **Compact Battle HUD** (`≤56 px` atas, `≤88 px` bawah) dan/atau **Collapsible Sidebar** saat `BATTLE` agar `zoom = 2.0` tidak memotong Boss di Approach.
- [ ] Setuju dengan aturan **Representative Cluster Cap** (`1–3` sprite + `xN` badge) + **2-Tier Sub-Slot** + **Boss Center Reservation** untuk mengatasi batas chord `80 px` pada zona `128×64`.
- [ ] Konfirmasi pilihan kanvas: Hero (`32×32` vs `48×48`), Boss `Dullahan` (`64×64` vs `96×96`), dan jumlah arah hadap sprite (`1` vs `2–4`).
- [ ] Konfirmasi perluasan dimensi rekomendasi `bg_battlefield_perimeter` (`P1`) menjadi tileable / minimal `832 × 360` px untuk `19.5:9` & `20:9`.

### B. Checklist Validasi Runtime di Godot (Dieksekusi Hanya Setelah Phase 9C Disetujui)
- [ ] Uji framing pada jendela simulasi `1280×720` (`16:9`), `1560×720` (`19.5:9`), dan `1600×720` (`20:9`): tidak ada Approach, Zone 1–6, atau Wall yang terpotong.
- [ ] Uji akurasi tap/klik *screen-to-world* pada keempat sudut dan pusat setiap zona (`Zone 1..6`).
- [ ] Uji visual skenario `UD-2` (4 Hero + 3 Soldier squads), `UD-4` (`Dullahan` + Skeletons), dan `UD-5` (`Bat`/`Bloodwing Bat` + Ground units) di layar `1280×720` & layar HP Android 6".
- [ ] Verifikasi `40/40` regression suites (`1.592/1.592` tests) + `test_playtest_smoke.gd` tetap `100% PASS, 0 FAILED, 0 LEAKS`.
