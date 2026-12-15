# Phase 9B — Visual Layout & Technical Validation

> **Status**: **`IN PROGRESS / WAITING FOR DEVELOPER REVIEW`** *(Menunggu review & persetujuan eksplisit developer sebelum dinyatakan COMPLETED atau memulai Phase 9C)*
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
| **Arsitektur Entitas Monster (LOCKED)** | **FINAL / LOCKED (Migrasi Diperlukan)** | **Setiap monster adalah entitas individual** (Unique ID, HP/ATK/DEF/MDEF, posisi/lane, movement, target, combat state, death & reward individual). **Dilarang** menggunakan `EnemyGroup` (shared HP pool) atau *visual grouping* sebagai pengganti entitas gameplay individual. *(Current Implementation: agregat `EnemyGroup`; Target & Migrasi: §12)* |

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
  - [SUPERSEDED — Movement Direction] Asumsi lama "no cross-lane crossing" di bawah ini DIGANTIKAN oleh
    keputusan desain baru Free 2D Movement & Global Path-Distance Targeting (lihat plans/PHASE_9B_MOVEMENT_ARCHITECTURE.md).
    Layout 6 zona (FRONT-L/C/R, REAR-L/C/R), OUTER_FIELD, Camera B, dan Wall-only HP tetap DIPERTAHANKAN UTUH:
      (Legacy M3 rails) LEFT: Approach L -> Zone 1 -> Zone 4 -> Wall | CENTER: Approach C -> Zone 2 -> Zone 5 -> Wall | RIGHT: Approach R -> Zone 3 -> Zone 6 -> Wall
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

### 5.1 Tabel Evaluasi 4 Ukuran Viewport (Analitis Pre-Godot — Belum Divalidasi di Godot)

| Kriteria Evaluasi | **`1152 × 648` (`16:9`, Default Project Saat Ini)** | **`1280 × 720` (`16:9`, Candidate Design Target)** | **`1560 × 720` (`19.5:9`, Wide Aspect Test)** | **`1600 × 720` (`20:9`, Wide Aspect Test)** |
| :--- | :--- | :--- | :--- | :--- |
| **Status Konfigurasi** | Default Godot aktif (`stretch=disabled`) | Kandidat desain (`canvas_items`, `expand`, `zoom=2.0`) — **belum aktif** | Uji layar lebar (`canvas_items`, `expand`, `zoom=2.0`) | Uji layar lebar (`canvas_items`, `expand`, `zoom=2.0`) |
| **Ruang Dunia Total (jika `zoom 2×`)** | `576 × 324` px | `640 × 360` px | `780 × 360` px (`+140 px` lebar) | `800 × 360` px (`+160 px` lebar) |
| **Lebar Playable (Sidebar 176 px / Collapsed)** | `488 px` (margin `+20 px`/sisi) / `576 px` | `552 px` (`+52 px`/sisi) / `640 px` | `692 px` (`+122 px`/sisi) / `780 px` | `712 px` (`+132 px`/sisi) / `800 px` |
| **Tinggi Bebas (HUD Bertumpuk / Compact HUD)** | **`220 px` / `252 px`** | `256 px` / `288 px` | `256 px` / `288 px` | `256 px` / `288 px` |
| **1. Northern Approach di Bagian Atas** | **TIDAK MEMADAI pada `zoom=2.0`**: bahkan dengan Compact HUD (`252 px`), Boss `64×64` di `FAR` (`284.8 px`) terpotong `-32.8 px`; di HUD bertumpuk (`220 px`), ground `240 px` sendiri terpotong `-20 px`. | **PASS (unit standar & Boss `64×64` dgn Compact HUD, margin `+3.2 px`)**; Boss `64×64` clip `-28.8 px` di HUD bertumpuk; Boss `96×96` clip `-24.8` s/d `-56.8 px`. | Identik dengan `1280×720` (tinggi dunia tetap `360 px`). | Identik dengan `1280×720` (tinggi dunia tetap `360 px`). |
| **2. Wall Tetap di Bagian Bawah** | **RISIKO TERPOTONG** di bawah jika HUD bertumpuk (`220 px < 240 px`); sempit pada Compact HUD. | **PASS** (`384–448 px` lebar penuh + Wall HP bar di bawah). | **PASS** (utuh + ruang buttress/dekorasi samping). | **PASS** (utuh + ruang buttress/dekorasi samping). |
| **3. Tiga Lane Mudah Dibedakan** | Margin samping sangat sempit (`+20 px`/sisi jika sidebar terbuka); jarak antar centerline `128 px` world. | **PASS** (jarak antar centerline `128 px` world = `256 px` layar). | **PASS** (`256 px` layar antar centerline). | **PASS** (`256 px` layar antar centerline). |
| **4. Keenam Tactical Zone Terbaca** | Sempit secara vertikal; risiko benturan dengan top/bottom HUD. | **PASS** (`384 × 128 px` penuh di tengah layar). | **PASS** (`384 × 128 px` di tengah, ekstra perimeter). | **PASS** (`384 × 128 px` di tengah, ekstra perimeter). |
| **5. Hero & Soldier Tidak Menutupi Berlebihan** | Risiko sama dengan `1280×720` + ruang layar lebih kecil untuk badge `xN`. | Terkendali untuk 1–2 Soldier Squads (`0.0%` overlap); **3H+3S simetris memiliki oklusi `54.5%` pada `SoldC`** (butuh uji staggered `22.7%`, `R8`). | Identik secara geometri zona (`128×64` world); ruang UI lebih lega. | Identik secara geometri zona (`128×64` world); ruang UI lebih lega. |
| **6. Boss Tidak Terpotong** | **FAIL pada `zoom=2.0`** (`-32.8 px` untuk `64×64`; `-60.8 px` untuk `96×96`). | **KETAT (`+3.2 px`) untuk `64×64` dgn Compact HUD**; **CLIP (`-24.8 px`) untuk `96×96`**. | Sama dengan `1280×720`. | Sama dengan `1280×720`. |
| **7. Keterbacaan Saat Monster Late Game Padat** | Paling rentan penuh sesak bila terlalu banyak sprite individual, animasi, dan micro-HUD tanpa optimasi. | Terjaga **hanya jika** memakai optimasi visual entitas individual (**Sprite Scaling, LOD, Animation Optimization, Viewport Culling**, §12.4) + Smart Micro-HUD (tanpa *visual grouping* pengganti entitas individual; wajib diuji profiling §12.5). | Terjaga dgn optimasi visual entitas individual (§12.4) + backdrop perimeter `≥ 832×360` (wajib profiling §12.5). | Terjaga dgn optimasi visual entitas individual (§12.4) + backdrop perimeter `≥ 832×360` + notch safe-area (wajib profiling §12.5). |
| **8. UI Tidak Menutupi Info Penting** | Risiko tinggi overlap UI & arena jika `zoom=2.0` dipaksa di `1152×648`. | Memerlukan **Compact Battle HUD** (`≤56` atas + `≤88` bawah) & offset kamera jika sidebar terbuka. | Memerlukan Compact Battle HUD + `bg_battlefield_perimeter` tileable / `≥ 832×360`. | Memerlukan Compact Battle HUD + `DisplayServer.get_display_safe_area()` (`24–40 px` padding tepi). |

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

#### Pemisahan Jarak Antarpusat, Containment `32×32` vs `48×48`, dan Margin Transparan
Karena ukuran final kanvas Hero **belum diputuskan** antara `32 × 32` px (`pivot (16, 28)`, `±16 px` horizontal) dan `48 × 48` px (`pivot (24, 42)`, `±24 px` horizontal — di mana ekstra `8 px`/sisi adalah margin transparan ayunan senjata/jubah), seluruh analisis containment dipisahkan tegas menjadi **4 lapisan**:
1. **Foot Pivot Containment**: `|x|/64 + |y|/32 ≤ 1.0`.
2. **Visible Body Silhouette Containment (`~18 px` lebar, `±9 px`)**: `|x| + 9 ≤ halfChord` (piksel tubuh padat karakter pada skala `1:1` texel density).
3. **Canvas `32×32` Containment (`±16 px`)**: `|x| + 16 ≤ halfChord`.
4. **Canvas `48×48` Containment (`±24 px`, termasuk margin transparan)**: `|x| + 24 ≤ halfChord`.

| Formasi Defender | Offset `(dx, dy)` | Jarak Pusat `Δx` | Gap Tubuh (`18 px`) | Foot & Body (`18 px`) vs Diamond | Kanvas `32×32` (`±16 px`) vs Diamond | Kanvas `48×48` (`±24 px`) vs Diamond |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **3 Heroes — Kapasitas Aktual Party 1** (`PartyModel.MAX_MEMBERS = 3`) | `(-24, +12)`, `(0, +15)`, `(+24, +12)` | **`24 px`** *(euc `24.19 px`)* | **`+6 px`** | **INSIDE** (`33≤40`, `9≤34`) | **INSIDE** (`40≤40` tepat di batas, `16≤34`) | **OUTSIDE `-8.0 px`** di slot L/R (`48>40`; margin transparan keluar batas diamond) — **BELUM TERVALIDASI** |
| **4 Heroes — Stress Test (2-Row Staggered)** | Depan: `(-26,+10), (+26,+10)`<br>Belakang: `(-13,+16), (+13,+16)` | Depan **`52 px`**<br>Belakang **`26 px`** | Depan **`+34 px`**<br>Belakang **`+8 px`** | **INSIDE** (`35≤44`, `22≤32`) | **INSIDE** (`42≤44`, `29≤32`) | **OUTSIDE di ke-4 slot**: `-6.0 px` depan (`50>44`) & `-5.0 px` belakang (`37>32`) — **BELUM TERVALIDASI** |
| **4 Heroes — Stress Test (1-Row Arc)** | `(-33,+10), (-11,+12), (+11,+12), (+33,+10)` | **`22 px`** | **`+4 px`** | **INSIDE** (`42≤44`, `20≤40`) | **OUTSIDE `-5.0 px`** di slot luar (`49>44`) | **OUTSIDE `-13.0 px`** di slot luar (`57>44`) — **BELUM TERVALIDASI** |
| **3 Soldier Squads** *(Tier Utara, `32×32`)* | `(-42, +2)`, `(0, +2)`, `(+42, +2)` *(2 regu: `(-42, +2), (+42, +2)`)* | **`42 px`** | **`+24 px`** | **INSIDE** (`51≤60`, `9≤60`) | **INSIDE** (`58≤60`, `16≤60`; gap antar-kanvas `+10 px`) | N/A *(Soldier tetap `32×32`)* |

*Kesimpulan Containment `48×48`*: Pada seluruh formasi 3 Hero maupun 4 Hero, **kanvas `48×48` TIDAK sepenuhnya berada di dalam batas diamond `128×64` px** (margin transparan keluar `5–13 px` ke tepi/zona sebelah). Oleh karena itu, opsi Hero **`48×48` berstatus BELUM TERVALIDASI** sampai uji visual prototipe di Godot membuktikan bahwa margin ayunan transparan yang melewati batas diamond tidak merusak keterbacaan antar-lane.

#### Audit Overlap 2D: 3 Heroes vs 3 Soldier Squads & Klasifikasi 3 Jenis Overlap
Perbedaan `world_y` (`Hero y = +12..+15` vs `Soldier y = +2`) dan Y-sort **tidak otomatis menghilangkan overlap siluet** ketika kedua kelompok berbagi koordinat `x`. Menggunakan bounding box siluet efektif `Hero = 18 × 25 px` (`[x-9, x+9] × [y-25, y]`) dan `Soldier = 18 × 22 px` (`[x-9, x+9] × [y-22, y]`):

| Pasangan / Skenario | Bounding Box Hero (Body) | Bounding Box Soldier (Body) | Irisan 2D (Body) | Klasifikasi Overlap & Penilaian |
| :--- | :---: | :---: | :---: | :--- |
| **2 Soldier (`±42, +2`) + 3 Hero (`-24, 0, +24`)** | `HeroL [-33,-15]×[-13,12]` | `SoldL [-51,-33]×[-20,2]` | **`0 × 15 px` (`0.0%`)** | **Bebas overlap siluet** di seluruh pasangan (tepi tubuh tepat bertemu di `x = ±33`). |
| **3 Soldier Simetris (`-42, 0, +42`) + 3 Hero (`-24, 0, +24`) — Pasangan Luar** | `HeroL [-33,-15]×[-13,12]` | `SoldL [-51,-33]×[-20,2]` | **`0 × 15 px` (`0.0%`)** | **Bebas overlap siluet** (hanya margin transparan kanvas saling menyentuh). |
| **3 Soldier Simetris (`-42, 0, +42`) + 3 Hero (`-24, 0, +24`) — Pasangan Tengah (`x = 0`)** | `HeroC [-9,+9]×[-10,15]` | `SoldC [-9,+9]×[-20,2]` | **`18 × 12 px` (`54.5%` tubuh Soldier)** | **RISIKO GANGGUAN KETERBACAAN**: Hero tengah di depan (Y-sort) menutupi lebih dari separuh tubuh Soldier tengah; hanya `10 px` atas (helm) yang terlihat! Pada kanvas: `32×32` overlap `59.4%`, `48×48` overlap `100%` kotak kanvas Soldier. |
| **Alternatif Staggered Horizontal (3S + 3H)** *(Soldiers `(-44,+2), (-12,+2), (+44,+2)` vs Heroes `(-24,+12), (+4,+15), (+26,+12)`)* | `HeroL [-33,-15]×[-13,12]`<br>`HeroC [-5,+13]×[-10,15]` | `SoldC [-21,-3]×[-20,2]` | `HeroL∩SoldC: 6×15` (**`22.7%`**)<br>`HeroC∩SoldC: 2×12` (**`6.1%`**)<br>`SoldL`/`SoldR`: **`0.0%`** | **Oklusi kedalaman ringan (terkendali)**: Memangkas oklusi puncak dari `54.5%` menjadi `22.7%`, namun mengorbankan simetri `x=0` dan membuat tepi `canvas32` `HeroR (+26,+12)` keluar `2 px` dari diamond (`42>40`). |
| **Alternatif Depth Shift** *(Naikkan `SoldC` ke `(0, -4)`)* | `HeroC [-9,+9]×[-10,15]` | `SoldC [-9,+9]×[-26,-4]` | `18 × 6 px` (`27.3%`) | **TIDAK AMAN SAAT PERTEMPURAN**: `SoldC` di `y = -4` (`[-26, -4]`) langsung bertabrakan dengan slot Enemy di `y = -10` (`[-35, -10]`). |

**Klasifikasi Tegas 3 Kategori Overlap (Pedoman QA Visual Phase 9C)**:
1. **Sprite / Canvas Overlap (Margin Transparan)**: Persinggungan area kosong pada kotak kanvas (`32×32` atau margin ayunan `48×48`) saat siluet tubuh tidak bersinggungan — *bukan* bug keterbacaan selama Y-sort konsisten.
2. **Intentional Depth Occlusion (Oklusi Kedalaman yang Disengaja)**: Irisan siluet parsial kecil (`≤ 25–30%` tinggi unit belakang, mis. tepi bahu/kaki pada Alternatif Staggered `22.7%`) yang wajar dalam perspektif isometrik dan menjaga kepala, siluet utama, serta badge `xN` unit belakang tetap terbaca.
3. **Readability-Breaking Placement Error (Kesalahan Penempatan yang Mengganggu Keterbacaan)**: Oklusi frontal berat (`> 50%` siluet unit belakang tertutup tepat di poros `x` yang sama — seperti pasangan tengah simetris `54.5%` pada 3 Hero + 3 Soldier) — **tidak boleh diklaim bebas overlap** dan wajib diatasi/diuji visual (perbandingan Alternatif Staggered vs badge `xN` ditinggikan) pada prototipe Godot Phase 9C.

*Catatan Paritas Matematis*: Karena 3 Hero dan 3 Soldier sama-sama berjumlah ganjil, **tidak ada formasi simetris terhadap `x = 0` yang bebas tabrakan poros tengah**. Oleh karena itu, pilihan akhir untuk kasus simultan **3 Hero + 3 Soldier Squads** (dan **4 Hero stress test + 3 Soldier Squads**) serta validasi kanvas Hero **`48×48`** dicatat eksplisit sebagai **unresolved issue (`R2`, `R8`)** yang wajib diverifikasi melalui uji visual di Godot tanpa mengubah `PartyModel`, sistem Soldier, maupun ukuran tactical zone sebelum terbukti tidak memadai.

### 6.2 Matriks 6 Skenario Pengujian Kepadatan (*Unit Density Stress Matrix*)

| ID | Skenario Uji | Komposisi Unit dalam 1 Zona / 1 Lane (Tanpa Pengurangan Unit Gameplay) | Evaluasi Keterbacaan & Temuan | Solusi Teknis yang Diperlukan |
| :---: | :--- | :--- | :--- | :--- |
| **UD-1** | **Baseline Normal** | 1–3 Hero (`Party 1`, kapasitas aktual) + 1 Soldier Squad (`x10`) + **15 entitas Goblin individual** *(Current Implementation masih agregat `EnemyGroup` hingga migrasi §12.6)* di Zone 2. | **BAIK (dengan distribusi ruang koridor lane)**: Hero (`y=+12..+15`), Soldier (`y=+2`), dan entitas Goblin individual (`y≤-6`) terpisah jelas oleh poros kedalaman; identitas family & lane terbaca. | Render **setiap monster sebagai entitas individual** (dilarang mengganti dengan *visual grouping*); gunakan **Sprite Scaling**, distribusi offset individual di koridor lane, dan count indicator hanya sebagai info HUD tambahan (§12.4). *(Soldier tetap mengikuti `DeploymentComposition` saat ini.)* |
| **UD-2** | **Kapasitas Aktual 3 Hero vs Visual Stress Test 4 Hero + 3 Soldier Squads** | Uji A (Aktual): **3 Hero** (`PartyModel.MAX_MEMBERS = 3`) + **3 Soldier Squads** di Zone 5.<br>Uji B (Stress Test Non-Domain): **4 Hero** + **3 Soldier Squads** bersamaan di Zone 5. | **Uji A (3 Hero + 3 Soldier)**: Body (`18 px`) & `canvas32` muat di dalam diamond, namun **`canvas48` keluar `8 px`** di slot L/R (**belum tervalidasi**). Pada formasi simetris, `HeroC (0,+15)` menutupi **`54.5%` siluet `SoldC (0,+2)`** (risiko gangguan keterbacaan!); pada 2 Soldier (`±42,+2`), overlap = `0.0%`.<br>**Uji B (4 Hero + 3 Soldier — Stress Test)**: 2-row staggered 4 Hero muat untuk body & `canvas32` (namun **`canvas48` keluar `5–6 px` di ke-4 slot**); 7 sprite sekaligus sangat padat & belum terbukti bebas oklusi. | 1. **Uji Perbandingan di Godot (Phase 9C)**: Bandingkan formasi simetris (dengan badge `xN` Soldier dinaikkan) vs **Alternatif Staggered Horizontal** (`Soldiers (-44,+2),(-12,+2),(+44,+2)` + `Heroes (-24,+12),(+4,+15),(+26,+12)`) yang menurunkan oklusi puncak `54.5% → 22.7%`.<br>2. **Soldier Squad Representation**: Berlaku khusus untuk `DeploymentComposition` prajurit (maks 1 sprite representatif + badge `xN` per regu saat ≥2 regu di zona yang sama — **bukan** untuk monster).<br>3. Tandai `48×48` Hero dan skenario 3H+3S / 4H+3S sebagai **unresolved issue (`R2`, `R8`)** yang wajib diuji visual tanpa mengubah `PartyModel`/Soldier/ukuran zona sebelum terbukti tidak memadai. |
| **UD-3** | **Multi-Entity Enemy Density (Basic + Elite Individual dalam 1 Lane)** | Wave tinggi (mis. Wave 50+): puluhan entitas `Orc` individual (Basic) + beberapa entitas `Orc Berserker` individual (Elite) bertempur bersamaan di Zone 2, sementara entitas individual berikutnya masih bergerak di Approach lane yang sama. | **SEDANG–PADAT**: Jika puluhan entitas Basic dan Elite saling tumpang tindih pada titik pusat yang sama, Elite (`48×48`) sulit dibedakan dari Basic dan target `FOCUS_TARGET` menjadi ambigu. | 1. **Sprite Scaling & Hierarki Visual**: Basic memakai skala lebih ringkas (ditentukan uji keterbacaan §12.4.A), Elite tampil lebih besar & menonjol dengan indikator Elite.<br>2. **Distribusi Individual per Koridor Lane**: Setiap entitas memiliki koordinat/offset individual deterministik di dalam lane-nya (Elite menempati jalur depan/tengah yang mudah dibaca, Basic mengisi ruang koridor sekitarnya) + **LOD & Animation Optimization** (§12.4.B–C). |
| **UD-4** | **Large Enemy & Boss Wave (`Dullahan` + `Skeleton` + `Skeleton Knight` + `Golem`)** | Wave 10/50/100: **`Dullahan`** (`64×64` atau `96×96` — belum final) muncul sebagai entitas individual di **`boss_lane` otoritatif** (`LEFT`, `CENTER`, atau `RIGHT`) bersama entitas `Skeleton Knight` individual (`48×48`) + entitas `Skeleton` individual + Party 1 (serta uji `Crystal Golem` `48–64 px`). | **KRITIS / OVERLAP VERTIKAL & HORIZONTAL**: `64×64` (`pivot (32,56)`) menjulang `56 px` ke atas (`y=+30` di Front Zone, `y=+94` di Rear Zone); `96×96` (`pivot (48,84)`) menjulang `84 px` ke atas (`y=+2` di Front Zone, `y=+66` di Rear Zone — menutupi hampir seluruh Front Zone di atasnya!) dan berpotensi clip `-24.8 px` di `FAR` Approach. | 1. **Boss Center Reservation (Per Lane Boss)**: Berlaku pada zona di **lane tempat Boss berada** (`boss_lane` otoritatif), anchor eksklusif `(0, -10)`, entitas pengiring individual menyebar di sayap koridor `|x| ∈ [24, 52] px`.<br>2. **Boss HP Bar dipindah ke Top HUD**.<br>3. Ukuran final Boss (`64×64` vs `96×96`) tetap keputusan developer setelah menimbang data bounding box §4.1. |
| **UD-5** | **Mixed Ground + Air (`Bat` / `Bloodwing Bat` Individual + Ground Defenders)** | Entitas individual `Bloodwing Bat` (`48×48`, Air) + puluhan entitas individual `Bat` (Air) menyerang Defender di Zone 1/2/3 atau menyerang Wall di Zone 4/5/6. | **RISIKO AMBIGUITAS LANE/BARIS**: Sprite udara yang melayang `-14` s/d `-18 px` ke atas dapat terlihat seolah berada di baris utara (Front Row) padahal posisi logisnya di Rear Row! | 1. **Ground Shadow Individual Terkunci di Koordinat Kaki Logis `(world_x, world_y)`** (`ShadowLayer`) sebagai jangkar lane/zona yang tak terbantahkan.<br>2. Setiap sprite udara di `AirEnemiesLayer` (`z_index = 4`) melayang vertikal tepat di atas bayangannya (offset `dx = 0, dy = -14 px`), menjaga alignment lane vertikal. |
| **UD-6** | **Full 3-Lane Simultaneous Siege (Worst-Case Full Board — Ratusan Entitas Individual)** | Ketiga lane (`LEFT`, `CENTER`, `RIGHT`) terisi penuh oleh ratusan entitas monster individual di Approach + Front Row + Rear Row + Boss pada `boss_lane` otoritatif + VFX serangan/aura aktif. | **RISIKO VISUAL NOISE & BEBAN RENDER**: Menampilkan micro-HP bar & animasi penuh untuk ratusan entitas individual sekaligus dapat membuat layar HP 6" penuh sesak dan membebani CPU/RAM/GPU. | 1. **Smart Micro-HUD Entitas Individual**: Sembunyikan micro-HP bar bagi Basic yang masih 100% HP; tampilkan kondisional hanya saat HP `< 100%` atau menjadi target aktif (Elite tetap mudah dibedakan; Boss HP di Top HUD). Count indicator per lane hanya info HUD tambahan.<br>2. **LOD, Animation Optimization & Viewport Culling** (§12.4.B–D) + **Object Pooling** (§12.5) tanpa menggabungkan gameplay atau mengubah hasil simulasi. |

### 6.3 Ringkasan Pertanyaan Evaluasi Kepadatan
1. **Apakah Hero masih mudah dikenali?** Ya secara urutan Y-sort (Hero di Tier Selatan `y = +10..+16`, digambar di depan Soldier, dengan jarak antar-Hero `Δx = 24 px` / `+6 px` body gap pada 3 Hero aktual), **namun** kanvas `48×48` keluar `5–8 px` dari batas diamond sehingga kelayakan `48×48` masih **belum tervalidasi**.
2. **Apakah kelompok prajurit tidak saling menutupi?** Antar-regu prajurit di Tier Utara (`(-42,+2), (0,+2), (+42,+2)`) tidak saling menutupi (`Δx = 42 px`, `+10 px` gap kanvas `32×32`, 1 sprite representatif + badge `xN`/regu). **Namun terhadap Hero**: untuk 1–2 Soldier Squads (`±42,+2`) overlap siluet = **`0.0%`**, sedangkan untuk **3 Soldier Squads + 3 Heroes simetris**, `HeroC (0,+15)` menutupi **`54.5%` siluet `SoldC (0,+2)`** — wajib diuji visual dengan Alternatif Staggered Horizontal (`maks 22.7%` oklusi) pada Phase 9C (`R8`).
3. **Apakah musuh dapat dibedakan berdasarkan lane?** Ya — centerline vertikal (`world_x = -128, 0, +128`) memisahkan `LEFT`, `CENTER`, dan `RIGHT` tanpa persilangan, setiap entitas monster bergerak pada koridor lane-nya sendiri, dan Boss mengikuti `boss_lane` otoritatif dari gameplay.
4. **Apakah Boss memiliki ruang visual yang cukup?** Pada **`64×64` px** terkendali dengan Boss Center Reservation & Compact HUD (`+3.2 px` margin di `FAR`); pada **`96×96` px** ruang vertikal sangat ketat (clip `-24.8 px` di `FAR` pada `zoom = 2.0` dan menjulang `84 px` ke zona atas) — keputusan ukuran final Boss menunggu developer & uji Godot.
5. **Apakah informasi battlefield tetap terbaca saat ramai?** Membutuhkan disiplin **Prioritas Visual (Hero > Boss > Elite Individual > Soldier Squad > Basic Individual dengan Sprite Scaling & LOD)**, **Smart Micro-HUD kondisional**, pemindahan Boss HP ke Top HUD, dan **validasi uji keterbacaan & profiling runtime** (§12.4–12.5) tanpa menggunakan *visual grouping* sebagai pengganti entitas monster individual.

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
| **Party 1 Heroes — Kapasitas Aktual (1–3 Hero, `MAX_MEMBERS = 3`)** | 1 Hero / 2 Hero / 3 Hero *(kandidat baseline)* | 1H: `(0, +14)`<br>2H: `(-16, +13), (+16, +13)`<br>3H: **`(-24, +12), (0, +15), (+24, +12)`** | 3H: `Δx = 24 px` (`+6 px` body gap); foot, body `18 px`, dan `canvas32` INSIDE diamond, **tetapi `canvas48` keluar `8.0 px` di slot L/R (BELUM TERVALIDASI)**. Bersama 3 Soldier simetris, `HeroC` menutupi `54.5%` `SoldC` (lihat alternatif staggered di bawah). |
| **Party 1 Heroes — Visual Stress Test (4 Hero, Non-Domain)** | 2-Row Staggered (0..3) | Depan: `(-26, +10), (+26, +10)`<br>Belakang: `(-13, +16), (+13, +16)` | `Δx = 52 px` (depan) & `26 px` (belakang); foot, body `18 px`, dan `canvas32` INSIDE diamond, **tetapi `canvas48` keluar `5–6 px` di ke-4 slot (BELUM TERVALIDASI)**. |
| **Soldier Squads (1–3 grup)** | 1 / 2 / 3 Regu *(kandidat baseline)* | 1G: `(0, +2)`<br>2G: **`(-42, +2), (+42, +2)`**<br>3G: **`(-42, +2), (0, +2), (+42, +2)`** | Tier Utara (`32×32`, `chord = 120 px`): `Δx = 42 px` (`+10 px` gap kanvas `32×32`, 100% INSIDE diamond). 2G di `±42` = **`0.0%` overlap siluet** dengan 3 Hero; 3G simetris menghasilkan oklusi `54.5%` pada `SoldC` oleh `HeroC`. |
| **Alternatif Staggered 3H + 3S** *(Opsi Uji Godot untuk Mengurangi Oklusi `x = 0`)* | 3 Soldier + 3 Hero Simultan | Soldiers: `(-44,+2), (-12,+2), (+44,+2)`<br>Heroes: `(-24,+12), (+4,+15), (+26,+12)` | Menurunkan oklusi siluet terburuk dari `54.5%` → **`22.7%`** (`HeroL∩SoldC`) & **`6.1%`** (`HeroC∩SoldC`); `SoldL`/`SoldR` = `0.0%`. *Trade-off*: asimetris & `HeroR` `canvas32` keluar `2 px` (`42>40`) — wajib uji visual Phase 9C (`R8`). |
| **Enemy — Basic (Entitas Individual — Target Final)** | Distribusi individual di koridor utara zona | `dx ∈ [-48, +48]`, `dy ∈ [-18, -6]` *(posisi individual deterministik di dalam batas koridor lane)* | Setiap monster Basic dirender sebagai entitas individual dengan **Sprite Scaling & LOD** (§12.4); **dilarang** mengganti entitas individual dengan *visual grouping* `1–3` sprite. *(Current Implementation masih membaca `EnemyGroup` hingga migrasi §12.6.)* |
| **Enemy — Elite (Entitas Individual — Target Final)** | Tanpa Boss / Bersama Boss di zona | Anchor menonjol `dx ∈ [-28, +28], dy ∈ [-14, -8]` *(saat Boss aktif di lane sama: sayap `|dx| ∈ [28, 48]`)* | Setiap monster Elite dirender sebagai entitas individual dengan ukuran/penampilan lebih menonjol dari Basic agar identitas & trait VFX tetap terbaca. *(Current Implementation masih membaca `EnemyGroup` hingga migrasi §12.6.)* |
| **Enemy — Boss (`Dullahan`)** | Eksklusif pada `boss_lane` otoritatif | `(0, -10)` | **Boss Center Reservation** hanya pada zona di lane tempat Boss berada (`LEFT`, `CENTER`, atau `RIGHT`); entitas pengiring individual di zona tersebut bergeser ke sayap koridor `|dx| ∈ [24, 52] px`. |
| **Enemy — Air (`Bat`, `Bloodwing` Individual)** | Ground Shadow / Sprite Visual | Shadow di `(entity_world_x, entity_world_y)`, Sprite di `(entity_world_x, entity_world_y - 14)` | Setiap entitas udara memiliki bayangan tanah terkunci di koordinat kaki logisnya agar identitas lane & zona tidak ambigu. |

### 7.4 Enemy Movement Presentation (`NORTH → SOUTH`) *(Sebagian Superseded oleh [PHASE_9B_MOVEMENT_ARCHITECTURE.md](PHASE_9B_MOVEMENT_ARCHITECTURE.md))*
> [!NOTE]
> **Pembaruan Arah Pergerakan (Superseded Notice)**: Asumsi lama pada bagian ini bahwa monster terkunci pada lane asal (*"tidak pernah memotong lane"*) dan melompat antar titik zona diskret telah **digantikan** oleh keputusan resmi (**APPROVED 15 December 2026**) **Free 2D Continuous Movement (`36 × 28 WU`, `10 Hz`) + Pathfinding + Frame-Rate Interpolation** pada [PHASE_9B_MOVEMENT_ARCHITECTURE.md](PHASE_9B_MOVEMENT_ARCHITECTURE.md). Tata letak 6 zona, `OUTER_FIELD`, Camera B, dan Wall-only HP tetap berlaku penuh.

- **Historical M3–M4A Baseline (Discrete Lane Presentation)**: Setiap **entitas monster individual (`MonsterEntity`)** saat ini menyimpan `lane`, `arrival_delay_ticks`, `approach_distance` / `position_in_lane`, `tactical_zone`, `movement_state`, dan `at_wall` pada lane otoritatifnya (`LEFT`, `CENTER`, atau `RIGHT`):
  1. `tactical_zone == 0` (`OUTER_FIELD`):
     - `arrival_delay_ticks > 0` → masih dalam antrean kedatangan (belum tampil di papan, tetapi jadwal kedatangan otoritatif tetap berjalan).
     - `approach_distance == 2` (`FAR`) → `dy ≈ 0.35` (`world_y ≈ 11.2`) + offset mikro individual dalam koridor lane.
     - `approach_distance == 1` (`MID`) → `dy ≈ 1.00` (`world_y ≈ 32.0`) + offset mikro individual.
     - `approach_distance == 0` (`NEAR`) → `dy ≈ 1.65` (`world_y ≈ 52.8`) + offset mikro individual.
  2. `tactical_zone ∈ {1, 2, 3}` (Front Row) → `dy = 3.0` (`world_y = 96.0`) + koordinat individual entitas di koridor utara zona.
  3. `tactical_zone ∈ {4, 5, 6}` (Rear Row):
     - Bertempur dengan defender → `dy = 5.0` (`world_y = 160.0`) + koordinat individual entitas.
     - `at_wall == true` (kontak Wall) → `dy = 5.85` (`world_y = 187.2`, tepat di depan parapet Wall pada lane-nya).
  4. **Interpolasi & Tempo**: Transisi visual antar titik mengikuti kecepatan battle (`1x/2x/4x`), berhenti seketika saat `battle_paused == true`, dan langsung snap saat `Instant Resolve`. **Viewport culling hanya menonaktifkan rendering entitas di luar layar dan tidak pernah memengaruhi pergerakan atau simulasi.**
- **Current Implementation (Saat Ini — Pra-Migrasi)**: Pergerakan tick saat ini masih dieksekusi pada tingkat objek agregat `EnemyGroup` (`combat_engine.gd`), sehingga seluruh monster dalam satu grup bergerak bersamaan. Migrasi ke pergerakan per-entitas individual dirinci pada **§12.6**.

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
│   └── WorldMicroHudLayer (Node2D, z_index = 6)        # Soldier xN badges, conditional individual monster HP bars, focus reticle, lane count HUD
└── UILayer (CanvasLayer, layer = 10)
    └── ManagementAndBattleHUD (Control — safe-area anchored, 9 pages, compact battle bars, modals)
```

### 8.2 Aturan Sorting, Depth & Input Priority
- **Sorting**: `EntitiesLayer.y_sort_enabled = true` mengurutkan Wall, Hero, Soldier, dan musuh darat secara otomatis berdasarkan koordinat `Y` kaki (*bottom-center pivot*). Karena `WallVisualNode` berada di `y = 208` (`dy = 6.5`), unit di Rear Row (`y = 148..187`) otomatis tergambar di belakang parapet depan Wall saat mendekat, sementara sprite yang berada di selatan parapet (bila ada) berada di depan.
- **Air Layer Separation**: `AirEnemiesLayer` berada pada `z_index = 4` (di atas `EntitiesLayer` `z_index = 3`) sehingga `Bat`/`Bloodwing Bat` tidak pernah terpotong di belakang kepala Hero/Wall, sementara bayangannya di `ShadowLayer` (`z_index = 2`) tetap menempel di tanah.
- **Input Priority**: `UILayer` (`Control`) menangkap event UI terlebih dahulu (`mouse_filter = STOP` pada tombol/panel); hanya tap pada area battlefield terbuka (`_unhandled_input`) yang diteruskan ke konversi *screen-to-world* untuk memilih `Zone 1..6` atau target `FOCUS_TARGET`.
- **Pemisahan Data Gameplay vs Presentasi**:
  - `BattlefieldIsoView` **hanya berlangganan** `GameCoordinator.state_changed(snapshot)` dan membaca: `battle_party_data`, `battle_deployments_data`, data monster (`enemy_groups_data` pada *Current Implementation* → berevolusi ke `monster_entities_data` individual pasca-migrasi §12.6), `fortress_data` (`get_wall_summary()`), `battle_speed`, `battle_paused`, `battle_tick`, `active_commander_intents`.
  - Seluruh aksi player (Deploy ke Zone 1..6, `MOVE`, `FOCUS_TARGET`, `PAUSE`, `1x/2x/4x`) tetap dikirim melalui `GameController` (API Phase 1–8 tidak diubah).
  - Node/instance visual di-pool dan di-update *in-place* berdasarkan `entity_id` (monster individual target) / `composition_id` / `hero_id` (tanpa menghancurkan & membuat ulang node tiap tick, menjaga kompatibilitas test in-place update Phase 6F dan efisiensi memori pada laptop 4 GB RAM & Android).

---

## 9. Known Risks & Unresolved Issues

| ID | Risiko / Isu Belum Selesai | Dampak | Mitigasi / Rencana Penyelesaian |
| :---: | :--- | :---: | :--- |
| **R1** | **Tinggi Vertikal Ketat pada `zoom = 2.0` (`256 px` HUD bertumpuk / `288 px` Compact HUD; Boss `64×64` butuh `284.8 px`, Boss `96×96` butuh `312.8 px`)** | Tinggi | Terapkan Compact Battle HUD (`≤56 px` atas + `≤88 px` bawah → `288 px` bebas) dan validasi langsung di Godot pada Phase 9C; untuk Boss `96×96` wajib penyesuaian headroom/posisi `FAR` atau `zoom`. |
| **R2** | **Containment Kanvas Hero `48×48` (`-5` s/d `-13 px` keluar diamond) & Kepadatan Zona `128 × 64` px pada `UD-2` (4 Hero Stress Test + 3 Soldier) & `UD-4` (Boss `96×96`)** | Tinggi | `48×48` Hero ditandai **BELUM TERVALIDASI** (bukan inside diamond); tetap pakai ukuran zona saat ini tanpa perubahan dini sampai uji visual Godot Phase 9C membuktikan apakah margin transparan/alternatif placement memadai. |
| **R8** | **Oklusi Frontal `HeroC (0,+15)` atas `SoldC (0,+2)` sebesar `54.5%` pada Formasi Simetris 3 Hero + 3 Soldier Squads** | Tinggi | Tidak diklaim bebas overlap; bandingkan di prototipe visual Phase 9C antara baseline simetris (+ elevated `xN` badge) vs **Alternatif Staggered Horizontal** (`maks 22.7%` oklusi bahu) sebelum memutuskan penyesuaian layout apa pun. |
| **R3** | **Ukuran Backdrop Perimeter pada `19.5:9` (`780 px`) & `20:9` (`800 px`)** | Sedang | Pastikan `bg_battlefield_perimeter` (`P1`) tileable atau berukuran minimal `832 × 360` px (bukan `640×360` statis). |
| **R4** | **Pergeseran Centerline jika Sidebar 176 px Tetap Terbuka di Battle** | Sedang | Pusat `Camera2D` wajib memperhitungkan `playable_battle_rect`, atau buat sidebar *collapsible* saat `STATE_BATTLE`. |
| **R5** | **Overlap Parapet `wall_gatehouse_intact` (`128×96`) dengan Kaki Defender di Zone 5 (`y = 179`)** | Sedang | Kalibrasi tinggi parapet vs anchor `y = 208` pada saat prototipe layout di Godot (pastikan kaki unit Zone 5 tidak tertutup menara gerbang). |
| **R6** | **Belum Ada Validasi Runtime di Godot / Perangkat Android** | Tinggi | Seluruh angka `1280×720`, `1560×720`, `1600×720`, `zoom = 2.0`, dan `44×44` touch target masih berstatus **pre-Godot analytical**; wajib diuji pada Phase 9C sebelum produksi penuh P1/P2. |
| **R7** | **Keputusan Ukuran Final Kanvas Hero (`32×32` vs `48×48`), Boss (`64×64` vs `96×96`), dan Arah Hadap (`1` vs `2–4`)** | Sedang | Harus dikunci developer sebelum produksi batch P0/P1 agar tidak ada gambar ulang (*rework*). |
| **R9** | **Gap Arsitektur Monster Agregat (`EnemyGroup` shared HP pool saat ini) vs Keputusan Target Entitas Monster Individual (`MonsterEntity`)** | **Tinggi** | Eksekusi **Individual Monster Architecture Migration Plan (§12.6)** secara bertahap (`M1–M5`) *setelah* persetujuan eksplisit developer; meliputi 9 script runtime & 10 test suite (362 referensi) serta pengujian performa 100/300/500/1.000/W99/W100 pada laptop 4 GB RAM & Android. |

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
- [x] Unit density test (`UD-1` s/d `UD-6`: kapasitas aktual 3 Hero + stress test 4 Hero, beberapa regu Soldier, beberapa grup musuh Basic/Elite, Boss `Dullahan` di `boss_lane` otoritatif, Ground & Air) terdokumentasi beserta kalkulasi containment `32×32` vs `48×48` dan audit oklusi 2D Hero–Soldier (Bagian 6 — *`48×48` & 3H+3S masih unresolved menunggu uji visual Godot*).
- [x] Koordinat, transformasi (`det = -2`, `|det| = 2`), inversi, sub-slot placement, pergerakan musuh, dan *screen-to-world* terdokumentasi konsisten dengan Phase 9A (Bagian 7).
- [x] Risiko visual dan teknis (`R1–R9`) dicatat secara transparan (Bagian 9).
- [x] Audit arsitektur monster saat ini (`EnemyGroup` agregat vs target **entitas monster individual**), strategi optimasi visual tanpa menggabungkan gameplay (§12.4), rencana profiling `100/300/500/1.000` + Wave 99/100 (§12.5), dan **Individual Monster Architecture Migration Plan** (§12.6) terdokumentasi lengkap tanpa modifikasi kode.
- [ ] **Manual review & persetujuan eksplisit developer** terhadap diagram, rancangan layout Phase 9B, dan rencana migrasi entitas monster individual (*menunggu konfirmasi developer*).

---

## 11. Manual Validation Checklist (Untuk Review Developer & Uji Awal Phase 9C)

### A. Review Dokumen Phase 9B (Saat Ini — Sebelum Approve Phase 9B)
- [ ] Diagram Camera B (Bagian 3) sesuai dengan visi visual Northern Approach (atas-tengah) → 6 Zona → Wall (bawah-tengah).
- [ ] Setuju dengan strategi **Compact Battle HUD** (`≤56 px` atas, `≤88 px` bawah) dan/atau **Collapsible Sidebar** saat `BATTLE` agar `zoom = 2.0` tidak memotong Boss di Approach.
- [ ] Setuju dengan strategi **Optimasi Visual Entitas Monster Individual** (**Sprite Scaling, LOD, Animation Optimization, Viewport Culling** — **tanpa *visual grouping* sebagai pengganti entitas monster individual**, count indicator hanya info HUD tambahan) + **2-Tier Sub-Slot** + **Boss Center Reservation**, serta menyetujui **Individual Monster Architecture Migration Plan (§12.6)** sebelum implementasi dimulai.
- [ ] Konfirmasi pilihan kanvas: Hero (`32×32` vs `48×48`), Boss `Dullahan` (`64×64` vs `96×96`), skala Basic vs Elite monster (via uji keterbacaan §12.4.A), dan jumlah arah hadap sprite (`1` vs `2–4`).
- [ ] Konfirmasi perluasan dimensi rekomendasi `bg_battlefield_perimeter` (`P1`) menjadi tileable / minimal `832 × 360` px untuk `19.5:9` & `20:9`.

### B. Checklist Validasi Runtime di Godot (Dieksekusi Hanya Setelah Phase 9C / Migrasi Disetujui)
- [ ] Uji framing pada jendela simulasi `1280×720` (`16:9`), `1560×720` (`19.5:9`), dan `1600×720` (`20:9`): tidak ada Approach, Zone 1–6, atau Wall yang terpotong.
- [ ] Uji akurasi tap/klik *screen-to-world* pada keempat sudut dan pusat setiap zona (`Zone 1..6`).
- [ ] Uji visual skenario `UD-2` (3 Hero + 3 Soldier: bandingkan Baseline Simetris `54.5%` oklusi vs Alternatif Staggered `22.7%`; serta Stress Test 4 Hero + uji margin kanvas Hero `48×48` bila dipilih), `UD-4` (`Dullahan` + Skeletons pada `boss_lane`), dan `UD-5` (`Bat`/`Bloodwing Bat` + Ground units) di layar `1280×720` & layar HP Android 6".
- [ ] Jalankan profiling performa runtime untuk skenario **100, 300, 500, 1.000 monster individual** + stress test **Wave 99 (`3.700` generated)** & **Wave 100 (`2.467` generated)** pada laptop RAM 4 GB (Celeron/Pentium) dan perangkat Android target (§12.5).
- [ ] Verifikasi seluruh regression suites (`40/40` baseline + test migrasi individual) + `test_playtest_smoke.gd` tetap `100% PASS, 0 FAILED, 0 LEAKS`.

---

## 12. Individual Monster Architecture, Late-Game Density & Migration Plan (Wave 1–100)

> [!IMPORTANT]
> **KEPUTUSAN ARSITEKTUR DEVELOPER (FINAL / LOCKED)**:
> **SETIAP MONSTER HARUS MENJADI ENTITAS INDIVIDUAL.**
> Sistem **tidak boleh** menjadikan satu grup monster (`EnemyGroup` dengan `quantity` dan `current_hp_pool` gabungan) sebagai satu unit gameplay final, dan **dilarang menggunakan *visual grouping* sebagai pengganti entitas gameplay individual**.
>
> Untuk menjaga kejujuran teknis, seluruh Bagian 12 memisahkan secara tegas tiga status:
> 1. **Current Implementation** — kondisi kode aktual saat ini (Phase 6–8, berbasis `EnemyGroup` agregat).
> 2. **Intended Final Architecture** — target arsitektur final **entitas monster individual** (`MonsterEntity`).
> 3. **Required Migration** — rencana migrasi bertahap dari implementasi saat ini ke arsitektur final (**belum diimplementasikan** pada Phase 9B; menunggu persetujuan eksplisit developer).

---

### 12.1 Audit Implementasi Aktual & Pemisahan 3 Status Arsitektur

Diaudit langsung pada kode repository:
- `scripts/domain/model/enemy_group.gd` (51 referensi)
- `scripts/simulation/wave_generator.gd` (36 referensi)
- `scripts/simulation/combat_engine.gd` (34 referensi)
- `scripts/application/coordinators/game_coordinator.gd` (42 referensi)
- `scripts/domain/content/phase8b_monster_catalog.gd`
- `scripts/domain/state/game_state_snapshot.gd` (5 referensi)
- `scripts/presentation/views/prototype_debug_view.gd` (9 referensi)
- `scripts/domain/model/enemy_archetype.gd` (11 referensi), `scripts/domain/content/wave_content_data.gd` (2), `scripts/application/controllers/game_controller.gd` (2)
- `scripts/domain/model/deployment_composition.gd` (§L21–35) & `scripts/domain/model/party_model.gd` (§L12)
- **Jejak Test Suite**: **10 test suites** (`362` referensi `EnemyGroup` / `quantity` / `current_hp_pool` lintas Phase 6A/6B/6E/6F, `test_battle_flow_correction.gd`, dan Phase 8B/8C/8D/8E/8F).

#### Jawaban Eksplisit 7 Pertanyaan Audit Implementasi Saat Ini

| # | Pertanyaan Audit | Jawaban Eksplisit | Bukti Kode Aktual (*Current Implementation*) |
| :---: | :--- | :---: | :--- |
| **1** | Apakah `EnemyGroup` hanya digunakan sebagai data komposisi wave? | **TIDAK.** | `EnemyGroup` mengalir ujung-ke-ujung dari `WaveGenerator.build_battle_runtime_context()` → `GameCoordinator._enemy_groups` → `CombatEngine.step_simulation_tick()` → `GameStateSnapshot.enemy_groups_data` → `PrototypeDebugView` & reward settlement. |
| **2** | Apakah `EnemyGroup` digunakan langsung sebagai entitas combat? | **YA.** | `CombatEngine.step_simulation_tick()` (`combat_engine.gd:90–338`, `446–527`) mengeksekusi movement, tekanan serangan (`quantity * eff_atk * eff_aspd`), damage (`_apply_tick_damage_to_group`), `FOCUS_TARGET`, Blood Drain, Resurrection, Phase 2, dan Skeleton Aura langsung pada objek `EnemyGroup`. |
| **3** | Apakah setiap monster saat ini memiliki HP individual? | **TIDAK** *(kecuali Boss `Dullahan` yang kebetulan ber-`quantity = 1`)*. | Basic dan Elite berbagi satu HP pool gabungan: `max_hp_pool = base_hp_per_unit * quantity` (`enemy_group.gd:171–172`), dengan jumlah hidup diturunkan dari `quantity = ceil(current_hp_pool / base_hp_per_unit)` (`enemy_group.gd:126, 310`). |
| **4** | Apakah satu serangan dapat membunuh satu monster tanpa mengurangi HP monster lain? | **TIDAK.** | Seluruh *overflow damage* langsung memotong `current_hp_pool` yang sama, sehingga melukai atau membunuh monster berikutnya dalam grup tersebut. Trait ambang HP (`Orc Berserker <=50%`, `Crystal Golem >=75%`, `Skeleton Knight UNDEAD_REVIVE`) juga dievaluasi pada `get_hp_ratio()` tingkat grup (`enemy_group.gd:260–310`). |
| **5** | Apakah posisi dan target monster disimpan individual? | **TIDAK.** | Seluruh monster dalam satu `EnemyGroup` berbagi satu `lane`, `tactical_zone`, `approach_distance`, `arrival_delay_ticks`, `at_wall`, dan satu hasil `select_monster_target()` (`combat_engine.gd:1541–1587`). |
| **6** | Apakah reward dihitung berdasarkan monster yang benar-benar mati? | **YA secara jumlah agregat** *(bukan dari event kematian entitas individual)*. | Reward dihitung dari selisih `defeated_qty = initial_quantity - eg.quantity` (`combat_engine.gd:1647–1653`, Boss mengecek `eg.is_defeated()`), lalu disalurkan ke `ResourceLedger.settle_classified_battle_loot()`. |
| **7** | Bagian mana yang harus diubah untuk mencapai arsitektur individual? | **Model entitas, output spawn runtime, loop combat/targeting/movement, snapshot & view.** | Membutuhkan model baru `MonsterEntity`, daftar/antrean spawn individual dari `WaveGenerator`, refactor `CombatEngine` & `GameCoordinator` (beserta spatial partitioning & tally kematian individual), update `GameStateSnapshot`/`PrototypeDebugView`, serta adapter/migrasi 10 test suite (rincian lengkap di **§12.6**). |

#### Perbandingan Tegas: Current Implementation vs Intended Final Architecture vs Required Migration

| Aspek Sistem | **Current Implementation** *(Phase 6–8 Saat Ini)* | **Intended Final Architecture** *(Target LOCKED)* | **Required Migration** *(§12.6 — Belum Dieksekusi)* |
| :--- | :--- | :--- | :--- |
| **Identitas Monster** | Maks `6` `EnemyGroup` reguler + `1` Boss (`group_id` per lane & kelas). | **Setiap monster memiliki Unique ID** (`goblin_001`, `goblin_002`, ..., `goblin_N`), `content_id`, `family_id`, `enemy_class`. | Buat domain model `MonsterEntity` ringan & generator ID deterministik. |
| **HP & Damage** | Shared `current_hp_pool` (`base_hp * quantity`); damage berlebih melimpah ke unit lain dalam grup. | **HP individual per monster** (`current_hp / max_hp`). Damage mengenai target yang diserang tanpa mengurangi HP monster lain; mati saat `current_hp <= 0`. | Ganti `_apply_tick_damage_to_group()` dengan resolusi damage & kematian per `MonsterEntity`. |
| **Stats & Trait** | Dihitung agregat per grup (`Orc Berserker <=50%`, `Crystal Golem >=75%`, `Skeleton Knight` revive pada rasio HP grup). | **ATK, DEF, MDEF, ASPD, range, dan trait dievaluasi individual per monster** (aura Warlord/Dullahan tetap berlaku pada entitas family terkait). | Pindahkan evaluasi trait & aura ke state individual `MonsterEntity` di `CombatEngine`. |
| **Posisi, Lane & Movement** | 1 posisi & 1 `move_progress` per `EnemyGroup`. | **Setiap monster memiliki posisi, lane (`LEFT/CENTER/RIGHT`), `tactical_zone`, `approach_distance`, dan `movement_state` sendiri** (`NORTH → SOUTH`). | Kelola pergerakan individual + indeks *spatial partitioning* per lane/zona. |
| **Targeting & Combat State** | 1 target per `EnemyGroup`. | **Setiap monster memiliki target sendiri, combat state sendiri, dan status hidup/mati sendiri** mengikuti aturan targeting Phase 8B/6E (unit terdekat di lane → Wall). | Implementasikan *efficient target lookup* per lane/zona untuk tiap `MonsterEntity`. |
| **Reward & Drop** | Dihitung dari `initial_quantity - eg.quantity` di akhir battle. | **Dihitung dari kematian aktual tiap monster individual** (guard 1× per entitas → `Monster Core` `BASIC/ELITE/BOSS` + `Monster Material` per-ID). | Tally kematian pada event kematian individual lalu teruskan ke `ResourceLedger.settle_classified_battle_loot()`. |
| **Presentasi Visual** | Wireframe teks `PrototypeDebugView` menampilkan `EnemyGroup`. | **Setiap monster dirender sebagai entitas individual** dengan optimasi visual (**Sprite Scaling, LOD, Animation Optimization, Viewport Culling** — **tanpa *visual grouping*** sebagai pengganti entitas gameplay). | Integrasi `BattlefieldIsoView` + *object pooling* & profiling runtime (§12.4–12.5). |
| **Formula Wave & Defender** | Threat Budget `ceil(wave/5)*200`, 90/10 Basic/Elite, 1 family/wave, Boss kelipatan 10 di luar TB (`≤50%`); Party 1 maks 3 Hero (`MAX_MEMBERS=3`); Soldier `DeploymentComposition`. | **TIDAK DIUBAH** — seluruh aturan Threat Budget, komposisi, jadwal Boss, 6 zona pertahanan, dan Wall-only HP dipertahankan penuh. | Zero perubahan formula wave & ekonomi; hanya output spawn menjadi entitas individual. |

#### Verifikasi Jumlah Generated Entities dari Kode Aktual (Wave 1–100)

> [!NOTE]
> **Verifikasi Audit Wave 99 vs Wave 100 (Berdasarkan `wave_generator.gd` & `phase8b_monster_catalog.gd`)**:
> 1. **Wave 100 adalah Boss Wave (`100 % 10 == 0`)**, sehingga `WaveGenerator.select_wave_family(100)` selalu memilih family **`skeleton`** agar konsisten dengan aturan 1 family per wave bersama Boss `Dullahan`. Hasil aktual **Wave 100** = **`2.400 Skeleton + 66 Skeleton Knight + 1 Dullahan = 2.467` generated entities** (`usedTB = 3.996,0`, `remainder = 4,0`).
> 2. **Puncak jumlah entitas aktual** terjadi pada **Wave 96–99 regular wave ber-family `goblin`** (mis. **Wave 99**, `TB = 4.000`, `Boss = 0`): **`3.600 Goblin + 100 Goblin Warlord = 3.700` generated entities** (`usedTB = 4.000,0`, `remainder = 0,0`).
> 3. Angka `3.701` (`3.600 Goblin + 100 Warlord + 1 Boss`) tidak terjadi pada kode default Phase 8D karena Boss saat ini hanya `Dullahan` (`skeleton`).

| Wave | Threat Budget (`ceil(W/5)*200`) | Boss Wave? | Family Contoh (1 Family/Wave) | Basic Generated (`90% TB`) | Elite Generated (`10% TB`) | Boss (Luar TB) | Total Generated Entities | Used TB / Remainder |
| :---: | :---: | :---: | :--- | :---: | :---: | :---: | :---: | :---: |
| **1** | `200` | Tidak | `goblin` *(terpadat W1)* | `180` Goblin (`TC 1.0`) | `5` Goblin Warlord (`TC 4.0`) | `0` | **`185`** | `200.0 / 0.0` |
| **1** | `200` | Tidak | `golem` *(terjarang W1)* | `30` Golem (`TC 6.0`) | `1` Crystal Golem (`TC 12.0`) | `0` | **`31`** | `192.0 / 8.0` |
| **25** | `1.000` | Tidak | `goblin` | `900` Goblin | `25` Goblin Warlord | `0` | **`925`** | `1000.0 / 0.0` |
| **25** | `1.000` | Tidak | `orc` | `300` Orc (`TC 3.0`) | `13` Orc Berserker (`TC 7.5`) | `0` | **`313`** | `997.5 / 2.5` |
| **50** | `2.000` | **Ya** | **`skeleton`** *(wajib Boss)* | `1.200` Skeleton (`TC 1.5`) | `33` Skeleton Knight (`TC 6.0`) | **`1` Dullahan** | **`1.234`** | `1998.0 / 2.0` |
| **75** | `3.000` | Tidak | `goblin` | `2.700` Goblin | `75` Goblin Warlord | `0` | **`2.775`** | `3000.0 / 0.0` |
| **75** | `3.000` | Tidak | `bat` *(Air)* | `1.800` Bat (`TC 1.5`) | `60` Bloodwing Bat (`TC 5.0`) | `0` | **`1.860`** | `3000.0 / 0.0` |
| **99** | `4.000` | Tidak | **`goblin`** *(puncak aktual)* | **`3.600`** Goblin | **`100`** Goblin Warlord | `0` | **`3.700`** | `4000.0 / 0.0` |
| **100** | `4.000` | **Ya** | **`skeleton`** *(wajib Boss)* | **`2.400`** Skeleton | **`66`** Skeleton Knight | **`1` Dullahan** | **`2.467`** | `3996.0 / 4.0` |

---

### 12.2 Rancangan Target Wave Generator & Aturan Combat Individual

#### A. Target Output Wave Generator (Tanpa Mengubah Formula Phase 8D)
`WaveGenerator` tetap mempertahankan **100%** aturan Phase 8D (`ThreatBudget = ceil(wave / 5) * 200`, alokasi `90% Basic / 10% Elite` berbasis TC, `1 family per wave`, Boss setiap kelipatan 10 di luar TB dengan trigger `remaining_regular_threat <= 50%`, dan distribusi lane deterministik berbasis seed).

Perubahan arsitektur hanya pada **hasil spawn runtime**: alih-alih menghentikan output pada 6 `EnemyGroup` agregat ber-HP pool, `WaveGenerator` menghasilkan **daftar/antrean data spawn untuk setiap monster individual**:
```text
Contoh konseptual (100 Goblin pada sebuah wave/lane):
  spawn_manifest / spawn_queue:
    - entity_id: "w1_goblin_001" (content_id: "enemy.goblin", lane: LEFT,   spawn_tick: 0, ...)
    - entity_id: "w1_goblin_002" (content_id: "enemy.goblin", lane: CENTER, spawn_tick: 0, ...)
    - entity_id: "w1_goblin_003" (content_id: "enemy.goblin", lane: RIGHT,  spawn_tick: 1, ...)
    ...
    - entity_id: "w1_goblin_100" (content_id: "enemy.goblin", lane: CENTER, spawn_tick: k, ...)
```
- **Optimasi Penyimpanan & Inisialisasi yang Diizinkan**: `WaveGenerator` diperbolehkan menyimpan jadwal spawn secara ringkas (*compact spawn schedule / lazy instantiation* + *object pooling*) agar RAM tetap hemat pada Wave 99 (`3.700` entitas), **selama setiap monster yang diinisialisasi ke dalam simulasi memiliki Unique ID dan state gameplay individual yang utuh**.

#### B. Aturan Target Combat Individual *(Catatan: Aturan #1 & #2 tentang fixed-lane telah **SUPERSEDED** oleh Free 2D Movement & Global Path-Distance Targeting di [PHASE_9B_MOVEMENT_ARCHITECTURE.md](PHASE_9B_MOVEMENT_ARCHITECTURE.md); aturan #3–#7 tetap berlaku penuh)*
1. **Pergerakan Individual per Lane *(Superseded — lihat [PHASE_9B_MOVEMENT_ARCHITECTURE.md](PHASE_9B_MOVEMENT_ARCHITECTURE.md) §2.1 & §6)***: Pada baseline M3–M4A, monster bergerak `NORTH → SOUTH` terkunci di lane masing-masing. Pada keputusan resmi 15 December 2026, monster bergerak 2D bebas berbasis World Unit (`36 × 28 WU`, `10 Hz`) lintas 6 zona tanpa terkunci lane.
2. **Targeting Otoritatif Individual *(Superseded — lihat [PHASE_9B_MOVEMENT_ARCHITECTURE.md](PHASE_9B_MOVEMENT_ARCHITECTURE.md) §2.2, §2.5 & §8–§10)***: Pada baseline M3–M4A, monster mencari defender terdekat pada lane-nya saja. Pada keputusan resmi 15 December 2026, monster membandingkan traversable path distance ke seluruh Soldier/Hero hidup lintas zona vs Wall (tanpa batas jarak aggro, Player menang atas Wall dalam `0.05 WU`, seeded random tie-break, dan Retreat `R4` State-Based Exclusion + `retreat_epoch`).
3. **Isolasi Damage & HP Individual**: Damage dari serangan diterapkan langsung ke `current_hp` monster target yang diserang (setelah mitigasi `DEF`/`MDEF` monster tersebut). **HP monster lain tidak ikut berubah akibat serangan single-target tersebut** *(tidak ada shared HP pool spillover)*.
4. **Kematian Individual**: Monster mati tepat ketika `current_hp <= 0` individual (dengan pengecualian mekanik resurrect eksplisit milik entitas tersebut: `Skeleton Knight` 100%/70% maks 3 kills, `Dullahan` 1× 50% Max HP). **Kematian satu monster tidak otomatis membunuh monster lain.**
5. **Reward dari Kematian Aktual**: `Monster Core` (`BASIC`/`ELITE`/`BOSS`) dan `Monster Material` per-ID diberikan tepat berdasarkan monster individual yang benar-benar mati (dijaga guard `reward_settled` 1× per entitas).
6. **Kontinuitas Simulasi**: Seluruh monster individual lain yang masih hidup tetap melanjutkan pergerakan, targeting, serangan, dan evaluasi trait/aura masing-masing.
7. **Status Hero & Soldier**: Hero tetap entitas individual (maks **3 Hero** aktual di Party 1 per `PartyModel.MAX_MEMBERS = 3`; 4 Hero hanya visual stress test). Prajurit (`DeploymentComposition`) tidak termasuk dalam keputusan migrasi monster ini dan tetap mempertahankan model regunya hingga ada keputusan desain terpisah dari developer.

---

### 12.3 Pemisahan Tiga Jenis Jumlah Entitas (Generated vs Alive vs Rendered)

**Prinsip Dasar**: Angka **`3.700`** (Wave 99 Goblin) maupun **`2.467`** (Wave 100 Skeleton Boss) adalah **Generated Entities** sepanjang satu wave — **bukan** bukti bahwa seluruh monster tersebut hidup bersamaan di arena atau seluruhnya terlihat pada layar di saat yang sama.

| Jenis Jumlah Entitas | Definisi Eksak (Target Individual Architecture) | Otoritas Sumber | Catatan Skala |
| :--- | :--- | :--- | :--- |
| **1. Generated Entities** | Total seluruh entitas monster individual yang dijadwalkan `WaveGenerator` untuk satu wave penuh (termasuk antrean belum spawn & `pending_boss`). | `WaveContentData` / Spawn Manifest | W1 Goblin `185`; W50 Boss `1.234`; W99 Goblin `3.700`; W100 Boss `2.467`. |
| **2. Alive Entities** | Total entitas `MonsterEntity` yang sudah masuk arena dan berstatus `is_alive == true` pada tick simulasi tertentu. | `CombatEngine` | Dinamis setiap tick; bergantung ritme kedatangan (*arrival cadence*), DPS/kill rate player, durasi battle, distribusi 3 lane, serta antrean spawn & pemicu Boss `≤50%`. **Tidak ditetapkan angka puncak tanpa data simulasi/profiling.** |
| **3. Rendered Entities** | Jumlah entitas individual yang sedang berada di dalam viewport aktif (`in_viewport == true`) sehingga sprite/animasinya benar-benar dirender oleh Godot. | Layer Presentasi (`BattlefieldIsoView`) | `Rendered ≤ Alive ≤ Generated`. Dapat lebih kecil dari `Alive` saat *viewport culling* aktif, tanpa pernah mengurangi atau menggabungkan entitas simulasi. |

---

### 12.4 Strategi Visual: Optimasi Tanpa Menggabungkan Gameplay

> [!CAUTION]
> **ATURAN KERAS PRESENTASI MONSTER (LOCKED)**:
> - **DILARANG menggunakan *visual grouping* sebagai pengganti entitas gameplay individual.**
> - **Count indicator** (mis. jumlah musuh tersisa pada header/lane) **hanya boleh digunakan sebagai informasi HUD tambahan**, dan **tidak boleh menggantikan sprite maupun state monster individual**.
> - Seluruh teknik optimasi di bawah **hanya memengaruhi efisiensi dan keterbacaan visual**, tidak pernah mengubah logika simulasi, jumlah entitas, HP, damage, targeting, kematian, maupun reward.

| Teknik Optimasi | Strategi Evaluasi & Penerapan Target | Batasan & Jaminan Integritas Gameplay |
| :--- | :--- | :--- |
| **A. Sprite Scaling** | • **Basic Monsters**: Ukuran sprite dapat dibuat lebih ringkas dibanding ukuran default jika diperlukan saat kepadatan tinggi.<br>• **Elite Monsters**: Ukuran dan siluet tetap lebih besar & menonjol daripada Basic agar prioritas ancaman langsung terbaca.<br>• **Boss (`Dullahan`)**: Tetap menjadi entitas individual terbesar dan paling dominan pada lane-nya.<br>• **Ukuran final** ditentukan melalui pengujian keterbacaan visual di layar `1280×720` & perangkat Android, bukan dikunci secara arbitrer di atas kertas. | Skala visual **tidak mengubah** stats, hitbox logis lane/zona, atau perilaku combat. |
| **B. Level of Detail (LOD)** | • **LOD Tinggi (Detail Penuh)**: Monster dekat garis tempur (Front/Rear Row), Elite, Boss, atau target `FOCUS_TARGET`.<br>• **LOD Sederhana**: Monster yang masih berada lebih jauh (Northern Approach) atau ketika kepadatan entitas individual di layar tinggi.<br>• Pengurangan detail animasi / efek sekunder saat kepadatan tinggi. | **LOD hanya mengubah kualitas representasi visual** — state HP, posisi, target, dan animasi logis gameplay tidak disatukan. |
| **C. Animation Optimization** | • Animasi lebih sederhana untuk monster yang masih jauh.<br>• Pengaturan/penjadwalan jumlah animasi kompleks yang aktif bersamaan.<br>• Pengurangan jumlah frame animasi (*frame stepping*) jika diperlukan saat kepadatan tinggi.<br>• Penggunaan animasi *idle* yang ringan. | **DILARANG membuat monster yang berbeda berbagi state animasi gameplay** (mis. fase ayunan serangan, hit-flash, atau kematian tetap milik masing-masing entitas individual). |
| **D. Viewport Culling** | • Mengurangi atau menonaktifkan rendering (`visible = false` / skip draw) untuk entitas yang berada di luar viewport aktif kamera (mis. entitas di luar area pandang saat layar/kamera fokus). | **Culling TIDAK BOLEH**: (1) menghentikan simulasi, (2) menghentikan pergerakan, (3) menghentikan serangan, (4) menghentikan damage, (5) mengubah target, atau (6) mengubah waktu kematian maupun reward. |
| **E. Sprite Size & Battlefield Density** | • Menguji secara visual kemampuan menampilkan banyak monster individual dengan ukuran sprite lebih ringkas di koridor 3 lane (`128 px` world/lane).<br>• **Tidak langsung memutuskan semua monster harus berukuran sangat kecil** — identitas monster (family, Basic vs Elite vs Boss) dan keterbacaan pertempuran tetap menjadi prioritas utama. | **Dilarang mengganti entitas individual dengan *visual grouping*.** Count indicator hanya info HUD tambahan. |
| **F. Antrean Kedatangan (Belum Spawn)** | • Monster individual yang masih berada dalam antrean `arrival_delay_ticks > 0` atau `pending_boss` belum ditempatkan sebagai sprite di papan; info antrean ditampilkan secara *read-only* pada Battle Header / tepi Approach. | Jadwal spawn individual tetap 100% mengikuti *arrival timing* otoritatif `WaveGenerator` / `CombatEngine`. |

---

### 12.5 Evaluasi Performa, Skenario Pengujian & Optimasi Simulasi Individual

> [!WARNING]
> **Kejujuran Performa (Pre-Profiling)**:
> - Dokumen ini **TIDAK mengklaim** performa entitas individual sudah lolos sebelum **profiling runtime aktual** dijalankan.
> - Dokumen ini **TIDAK menetapkan batas maksimum monster aktif secara sembarangan** sebelum pengujian dilakukan.
> - Catatan RAM kritis: **RAM 4 GB pada laptop pengembangan adalah total kapasitas RAM sistem** (digunakan bersama OS Windows, editor/driver, dan proses latar), **BUKAN alokasi RAM yang boleh digunakan penuh oleh proses game**.

#### A. Skenario Pengujian Performa Wajib *(Skenario Uji — Bukan Batas Aktif yang Dipaksakan)*
1. **100 monster individual** aktif bersamaan.
2. **300 monster individual** aktif bersamaan.
3. **500 monster individual** aktif bersamaan.
4. **1.000 monster individual** aktif bersamaan.
5. **Stress Test Wave 99 & Wave 100** (berdasarkan kode aktual Phase 8D):
   - **Wave 99 (`goblin`)**: `3.600` Goblin + `100` Goblin Warlord = **`3.700` generated entities**.
   - **Wave 100 (`skeleton` Boss)**: `2.400` Skeleton + `66` Skeleton Knight + `1` Dullahan = **`2.467` generated entities**.

#### B. 10 Metrik Profiling Wajib (Diukur Terpisah pada Setiap Skenario)
1. **Jumlah entitas monster aktif** (*Alive Entities*).
2. **Jumlah sprite aktif** (*Rendered Sprites*).
3. **Jumlah animasi aktif**.
4. **Jumlah VFX** aktif (serta *draw calls* terkait).
5. **FPS** (rata-rata & 1% low).
6. **Frame time** (ms — rata-rata & p99 spike).
7. **CPU usage** (%).
8. **RAM usage** proses game (MB, beserta headroom terhadap total RAM sistem 4 GB).
9. **Biaya movement dan targeting** (ms/tick).
10. **Biaya collision dan combat processing** (ms/tick).

#### C. Target Perangkat Pengujian
| Target Perangkat | Lingkungan Pengujian | Fokus Evaluasi |
| :--- | :--- | :--- |
| **1. Laptop Pengembangan** *(Total RAM sistem 4 GB — bukan budget game; Intel Celeron/Pentium, iGPU)* | Godot 4 (`1152×648` & `1280×720`, renderer `gl_compatibility`) pada kecepatan `1x`, `2x`, `4x` | Seluruh **10 metrik** di atas untuk `100 / 300 / 500 / 1.000` + stress test **Wave 99/100**; identifikasi bottleneck CPU tick vs draw calls vs lonjakan alokasi RAM/GC. |
| **2. Perangkat Android Target** *(mid/low-end landscape `16:9`, `19.5:9`, `20:9`)* | Android profile/debug build (`sensor_landscape`, renderer `gl_compatibility` / `mobile`) | Seluruh **10 metrik** di atas + kestabilan termal 10 menit pada kecepatan `4x` + akurasi sentuh `44×44` px & safe-area. |

#### D. Kandidat Optimasi Simulasi & Rendering Individual *(Wajib Menjaga Perilaku Gameplay Individual 100% Sama)*
Apabila hasil profiling menunjukkan beban tinggi pada skenario 300–1.000+ monster individual, optimasi berikut dievaluasi secara bertahap **tanpa pernah menggabungkan entitas atau mengubah hasil simulasi**:
1. **Spatial Partitioning**: Mengindeks `MonsterEntity` ke dalam bucket deterministik per `lane × tactical_zone` (dan segmen kedalaman di Northern Approach) sehingga pencarian tetangga/target tidak perlu memindai seluruh array monster (`O(N)` per bucket alih-alih `O(N²)`).
2. **Efficient Target Lookup**: Menyimpan cache/indeks defender terdepan dan monster terdepan per lane/zona pada awal setiap tick simulasi sehingga ratusan monster di lane yang sama dapat menemukan targetnya dalam waktu konstan/minimal secara deterministik.
3. **Reduced Update Frequency untuk Sistem Non-Kritis**: Memisahkan frekuensi update sistem non-kritis (mis. pembaruan HUD angka ringkasan, pemilihan LOD visual, telemetri debug) agar tidak berjalan setiap frame/tick penuh, sementara **tick combat, movement, damage, dan death tetap berjalan deterministik**.
4. **Object Pooling**: Menerapkan *object pool* untuk instansiasi data `MonsterEntity`, objek visual/sprite, VFX, dan proyektil agar menghindari alokasi/dealokasi massal (*GC / memory fragmentation*) selama wave 99–100.
5. **Optimasi Node & Rendering Godot**: Menghindari overhead ratusan–ribuan pohon `Node2D` kompleks (`Sprite2D + AnimationPlayer + Control HP Bar` per monster) dengan mengevaluasi arsitektur ringan di Godot 4 (mis. `CanvasItem` custom `_draw()` terbatch per layer/atlas, `RenderingServer` / `MultiMeshInstance2D` untuk sprite & bayangan bertekstur atlas, atau lightweight pooled sprite controller) — pilihan final ditetapkan berdasarkan data profiling nyata.

---

### 12.6 Individual Monster Architecture Migration Plan *(Status: M1–M3 & M4A Developer Approved; M4B Planning / Not Started; M4C & M5 Not Started)*

> [!NOTE]
> **Keputusan Persetujuan Developer**:
> - **M1 (`MonsterEntity` Foundation)**, **M2 (`IndividualSpawnManifest`)**, dan **M3 (`Individual Monster Combat Integration`)**: **Developer Approved** pada commit `dfce87e9882eb05d406538de7bed8f5ae2f72b6f`.
> - **M4A (`Snapshot Contract & Individual Monster Debug UI Migration`)**: **OFFICIALLY CLOSED / Developer Approved** pada commit `9627e4f14a711a375c15ffaed575cab3b896c9d7` setelah lolos seluruh automated tests (`20/20` M4A; `44` unit/integration suites / `1.701` tests + `1` Smoke Playtest = `45/45` scripts ALL PASS) **dan verifikasi manual di Godot Editor PASS**.
> - **M4B**: `Planning / Not Started` | **M4C**: `Not Started` | **M5**: `Not Started` | **Phase 9C+**: `LOCKED / NOT STARTED`.
>
> **Status Pelaksanaan Migrasi (Memisahkan `Implemented`, `Automated Test Passed`, `Runtime Verified`, dan `Developer Approved`)**:
> | Tahap | Ruang Lingkup | Implemented | Automated Test Passed | Runtime Verified | Developer Approved |
> | :---: | :--- | :---: | :---: | :---: | :---: |
> | **M1** | Pure-Domain `MonsterEntity` Foundation (`scripts/domain/model/monster_entity.gd`) & Unit Tests (`tests/test_m1_monster_entity_foundation.gd`) | **YES** *(Final audit ownership registry + generation-checked O(1) ownership & M3 individual mechanics)* | **YES (`36/36 PASS`, `0 FAILED`, `0 LEAKS`)** | **YES (Active runtime via M3 CombatEngine & GameCoordinator)** | **YES** *(Approved at `dfce87e`)* |
> | **M2** | Pure-Domain `IndividualSpawnManifest` & `IndividualSpawnEntry` (`scripts/domain/model/individual_spawn_manifest.gd`, `individual_spawn_entry.gd`) & Unit Tests (`tests/test_m2_individual_spawn_manifest.gd`) | **YES** *(Gate 1 hardened: 16-check entry-by-entry validator, rollback, double-release & GC safety, optional concurrent namespace)* | **YES (`15/15 PASS`, `0 FAILED`, `0 LEAKS`; W99 `3.700` & W100 `2.467` verified)** | **YES (Active runtime via M3 `GameCoordinator.init_phase8d_battlefield()`)** | **YES** *(Approved at `dfce87e`)* |
> | **M3** | `CombatEngine` & `GameCoordinator` Individual Combat Integration + `EnemyGroupEntityAdapter` (strict Option A) + Wall-only defense HP & capped overkill accounting (`FortressModel`, `CombatEngine`, `GameCoordinator`, `GameStateSnapshot`) + `tests/test_m3_individual_combat_integration.gd` | **YES** *(Approved baseline at `dfce87e`)* | **YES (`38/38 PASS`; Full Regression `43` unit/integration suites / `1.681` verified tests + Smoke ALL PASS [rekonsiliasi dari laporan historis `1.701` akibat `+20` overcount di `16d0470`; 0 test dihapus], `0 FAILED`, `0 LEAKS`)** | **YES (Desktop Headless runtime & Smoke Playtest PASS; laptop 4 GB / Android profiling di M5)** | **YES** *(Approved at `dfce87e`)* |
> | **M4A** | Detached Individual `MonsterEntity` Snapshot (`≤ 512` display cap + full-population summary), Full-Population Exact `entity_id` Lookup & `FOCUS_TARGET`, Six-Zone (`FRONT-L/C/R`, `REAR-L/C/R`) + Separate `OUTER_FIELD` Wall-Only Debug UI (tanpa Gate/Fortress cards), Hidden-Tab Refresh Gating, & `tests/test_m4a_snapshot_debug_ui_migration.gd` | **YES** *(CLOSED at `9627e4f`)* | **YES (`20/20 PASS`; `44` unit/integration suites / `1.701` tests + `1` Smoke Playtest = `45/45` scripts ALL PASS, `0 FAILED`, `0 LEAKS` di M1–M4A)** | **YES (Desktop Headless + `main_prototype.tscn` boot PASS + Manual Godot Verification PASS)** | **YES** *(Approved & CLOSED at `9627e4f`)* |
> | **M4B** | Late-Game Scaling & Allocation Optimization (`Wave 99/100`) — lihat §12.7.2 | **NOT STARTED (PLANNING)** | **NO** | **NO** | **NO (Planning / Not Started)** |
> | **M4C** | Legacy Compatibility Audit & Safe Cleanup — lihat §12.7.3 | **NOT STARTED** | **NO** | **NO** | **NO (Not Started)** |
> | **M5** | Runtime Profiling (`100–1.000` / W99–W100 pada 4 GB RAM & Android) & Visual Integration Readiness | **NOT STARTED** | **NO** | **NO** | **NO** |
>
> **Keputusan Overflow Damage (LOCKED)**: **OPTION A — EXCESS DAMAGE IS DISCARDED** (`actual_damage = min(incoming_damage, target.current_hp)`; kelebihan damage dibuang, tidak diteruskan ke monster lain).
> **Status Gerbang Fase Tidak Berubah**: Phase 9A tetap `APPROVED`, Phase 9B tetap `IN PROGRESS / WAITING FOR DEVELOPER REVIEW`, dan Phase 9C+ tetap `LOCKED / NOT STARTED`.

#### Hubungan & Rencana Transisi `EnemyGroup` → `MonsterEntity` (Fase Co-Existence M1)
- **Co-Existence Aman pada M1**: `EnemyGroup` (`scripts/domain/model/enemy_group.gd`) **tidak dihapus dan tidak dimodifikasi** pada M1. Seluruh alur runtime eksisting (`WaveGenerator`, `CombatEngine`, `GameCoordinator`, `GameStateSnapshot`, `PrototypeDebugView`, dan seluruh test Phase 1–8) tetap berjalan normal tanpa regresi.
- **Katalog Bersama & Proteksi Data Statis (Jujur terhadap Batasan GDScript 4)**: `MonsterEntity` mengonsumsi katalog data statis Phase 8A–8B (`EnemyContentData`, `BossContentData`, `ContentRegistry`, `Phase8BMonsterCatalog`) ke backing fields privat (`_...`) yang diekspos via **getter-only properties** (plus *defensive deep-copy* pada `traits`, `trait_definitions`, `mechanics_config`) serta snapshot pemisah `get_static_data_snapshot()` / `get_runtime_state_snapshot()`. Karena GDScript 4 tidak menerapkan compile-time private access pada variabel berawalan `_`, perlindungan bersifat **getter-only public API + detached immutable-by-convention**.
- **Metadata Trait Dipertahankan Tanpa Re-Implementasi di M1**: Metadata `traits`, `trait_definitions`, dan `mechanics_config` (termasuk `Skeleton Knight` resurrection, `Goblin Warlord` aura, dan mekanik `Dullahan`) disalin terpisah (*detached*) dari katalog ke `MonsterEntity` untuk kesiapan M3 tanpa mengimplementasikan ulang logika trait tersebut pada M1.
- **Urutan Transisi**: M1 (fondasi entitas terisolasi) → M2 (generator spawn individual paralel) → **Diskusi Desain Overflow Damage Pra-M3** → M3 (refactor `CombatEngine`/`GameCoordinator` + adapter kompatibilitas `EnemyGroup`) → M4 (snapshot/UI/migrasi test) → M5 (profiling runtime).

#### 1. Komponen Lama yang Menggunakan `quantity` dan `current_hp_pool`
- **Runtime Scripts (9 file)**:
  1. `scripts/domain/model/enemy_group.gd` — definisi utama `quantity`, `initial_quantity`, `base_hp_per_unit`, `max_hp_pool`, `current_hp_pool`, `get_hp_ratio()`, `apply_damage()`, `apply_blood_drain()`, `evaluate_revive()`, `get_effective_combat_stats()`.
  2. `scripts/simulation/wave_generator.gd` — `build_battle_runtime_context()` membangun maksimal `6` `EnemyGroup` reguler + `1` `pending_boss` `EnemyGroup`.
  3. `scripts/simulation/combat_engine.gd` — seluruh loop `step_simulation_tick()`, movement, serangan agregat (`quantity * atk * aspd`), `_apply_tick_damage_to_group()`, `FOCUS_TARGET`, Blood Drain, Resurrection, Boss trigger (`sum(eg.get_remaining_threat_cost())`), dan reward tally (`initial_quantity - eg.quantity`).
  4. `scripts/application/coordinators/game_coordinator.gd` — menyimpan `_enemy_groups`, `_pending_boss_group`, serialisasi snapshot, dan meneruskan `EnemyGroup` ke `CombatEngine`.
  5. `scripts/domain/state/game_state_snapshot.gd` — field `enemy_groups_data` & helper telemetri grup.
  6. `scripts/presentation/views/prototype_debug_view.gd` — menampilkan daftar `enemy_groups_data` (`quantity`, `current_hp_pool`) & tombol `FOCUS_TARGET` berbasis `group_id`.
  7. `scripts/domain/model/enemy_archetype.gd` — mapper legacy wave → `EnemyGroup` (kompatibilitas test lama).
  8. `scripts/domain/content/wave_content_data.gd` — metadata agregat komposisi wave.
  9. `scripts/presentation/controllers/game_controller.gd` — command wrapper yang meneruskan target ID ke coordinator (juga mengekspos `get_battle_enemy_groups()` untuk kompatibilitas).
- **Test Suites (audit terbaru M4C: 21 file — lihat klasifikasi lengkap pada §12.7.3)**: mencakup 18 suite legacy Phase 5–8 (`test_phase8e_content_integration.gd`, `test_phase8b_enemy_boss_content.gd`, `test_phase8f_balance_verification.gd`, `test_phase8d_wave_hidden_stage.gd`, `test_phase6a_battlefield_enemy_foundation.gd`, `test_phase6e_fortress_damage_casualty.gd`, `test_battle_flow_correction.gd`, `test_phase6f_tactical_battle_ui.gd`, `test_phase5_fortress_management.gd`, `test_phase6b_simulation_tick_pacing.gd`, `test_phase6d_battle_commands_engagement.gd`, `test_phase7e_fortress_hero_progression.gd`, `test_phase8c_hero_content.gd`, `test_phase7g_full_verification.gd`, `test_prototype_refinement_v2.gd`, `test_prototype_wireframe_ui.gd`, `test_mathematical_prototype.gd`, `test_phase6c_battle_formation_party.gd`) + 3 suite guard/adapter M1–M3 (`test_m1_monster_entity_foundation.gd`, `test_m2_individual_spawn_manifest.gd`, `test_m3_individual_combat_integration.gd`).

#### 2. Komponen yang Masih Dapat Digunakan (Zero Rewrite)
- **Seluruh Data Statis & Katalog Phase 8A–8C**: `ContentId`, `MonsterTaxonomy`, `EnemyContentData`, `BossContentData`, `HeroContentData`, `WaveContentData`, `ProgressionStageData`, `ContentRegistry`, `Phase8BMonsterCatalog`, `Phase8CHeroCatalog`.
- **Formula & Aturan Wave Phase 8D**: `ThreatBudget = ceil(wave / 5) * 200`, alokasi `90% Basic / 10% Elite`, `1 family per wave`, Boss setiap kelipatan 10 di luar TB (`≤50%` trigger), Hidden Stage `Stage 1..10`, `Day != Wave`, dan `WaveGenerator.generate_phase8_wave()`.
- **Sistem Ekonomi, Benteng, Hero & Defender**: `ResourceLedger` (termasuk `settle_classified_battle_loot()`), `FortressModel` (Wall-only HP), `PartyModel` (`MAX_MEMBERS = 3`), `HeroModel`, `DeploymentComposition`, `CommanderCommand`, `GameplayStateMachine`, `BattlefieldZone`, dan `MerchantModel`.

#### 3. Komponen yang Harus Diganti atau Direfaktor
- **Sudah Diimplementasikan & Disetujui Developer (M1–M3, Commit `dfce87e`)**:
  - `scripts/domain/model/monster_entity.gd` (`MonsterEntity`) + `tests/test_m1_monster_entity_foundation.gd` (`36/36 PASS`).
  - `scripts/domain/model/individual_spawn_entry.gd` & `scripts/domain/model/individual_spawn_manifest.gd` (`IndividualSpawnEntry` & `IndividualSpawnManifest`) + `tests/test_m2_individual_spawn_manifest.gd` (`15/15 PASS`).
  - `scripts/simulation/combat_engine.gd` (`step_individual_simulation_tick()`), `scripts/application/coordinators/game_coordinator.gd` (`_battle_monster_entities` + `_battle_pending_boss_entity`), `scripts/domain/model/enemy_group_entity_adapter.gd` (read-through compatibility adapter, strict Option A), `scripts/domain/model/fortress_model.gd` (Wall-only defense HP + capped overkill), & `tests/test_m3_individual_combat_integration.gd` (`38/38 PASS`).
- **Direncanakan untuk M4 (PLANNING — Menunggu Persetujuan Rencana M4A/M4B/M4C di §12.7)**:
  - **M4A**: `game_state_snapshot.gd`, `game_coordinator.gd` (detached snapshot contract), `game_controller.gd`, dan `prototype_debug_view.gd` (full individual entity display, Wall-only UI, `FOCUS_TARGET` berbasis `entity_id`).
  - **M4B**: `monster_entity.gd` (shared immutable static profile flyweight), `combat_engine.gd` & `game_coordinator.gd` (active/queued/dead partitioning & dirty-section snapshot updates).
  - **M4C**: `game_coordinator.gd`, `game_state_snapshot.gd`, dan `prototype_debug_view.gd` (lazy adapter projection & penghapusan branch UI legacy aman tanpa menghapus kelas kompatibilitas yang masih dipakai suite Phase 5–8).
- **Dipertahankan Sebagai Lapisan Kompatibilitas (Dilarang Dihapus pada M4)**: `enemy_group.gd`, `enemy_archetype.gd`, dan `enemy_group_entity_adapter.gd` tetap dipertahankan hingga suite test legacy Phase 5–8 selesai dimigrasi/dipensiunkan pasca-M4.

#### 4. Model Data Monster Individual (`MonsterEntity` — Implemented & Approved di M1–M3)
Diimplementasikan sebagai `RefCounted` ringan di `scripts/domain/model/monster_entity.gd` (tanpa node Godot, serializable ketat via `to_dictionary()` / `validate_dictionary()` / `from_dictionary_validated()` / `from_dictionary()` tanpa sanitasi diam-diam, `clone(false)` untuk ID baru, `clone_with_ownership_transfer()` untuk transfer kepemilikan atomik, `release_identity()` untuk retirement aman, validasi invarian termasuk ownership aktif, serta tanpa `quantity`/`current_hp_pool`):
```text
MonsterEntity (Pure Domain Model — Implemented M1 Hardened):
  # 1. Identitas Unik Instance (Getter-Only + Session ID Registry Anti-Tabrakan)
  - entity_id: String               # Auto-unique ("goblin_000001", melewati ID eksplisit/deserialisasi) atau ID eksplisit tervalidasi

  # 2. Data Statis (Detached Backing Fields + Getter-Only Public API + Defensive Deep-Copy)
  - monster_id: String              # "enemy.goblin", "enemy.orc_berserker", "boss.dullahan", dll.
  - display_name, family_id, monster_type, monster_class, movement_domain, is_boss
  - max_hp: int, atk: int, def: int, mdef: int, attack_speed: float, attack_range: int
  - move_speed_ticks: int, threat_cost: float, outside_threat_budget: bool, target_priority: String
  - monster_core_type: String, monster_material_id: String
  - traits: Array[String], trait_definitions: Array[Dictionary], mechanics_config: Dictionary  # getter mengembalikan deep copy

  # 3. Runtime State Individual (Milik Eksklusif Instance Ini)
  - current_hp: int, is_alive: bool, death_tick: int (-1 saat hidup; tidak tertimpa oleh mark_dead berulang)
  - lane: String ("LEFT" | "CENTER" | "RIGHT"), tactical_zone: int (0 atau 1..6)
  - approach_distance: int, position_in_lane: float, lateral_offset: float, arrival_delay_ticks: int, at_wall: bool
  - movement_state: String ("QUEUED" | "ADVANCING" | "HOLDING" | "AT_WALL" | "STOPPED"), ticks_until_advance: int
  - target_kind: String ("NONE" | "HERO" | "SOLDIER" | "WALL"), target_id: String
  - combat_state: String ("IDLE" | "APPROACHING" | "ENGAGED" | "ATTACKING_WALL" | "DEAD"), attack_cooldown: float

  # Catatan Field Lanjutan M3 (Belum Ditambahkan di M1):
  # revive_count, phase_2_active, reward_settled, spawned_tick -> ditambahkan saat M3 setelah kebijakan trait & overflow disepakati.
```

#### 5. Hubungan dengan `WaveGenerator`
- `WaveGenerator.generate_phase8_wave(wave_number, seed)` **tetap tidak berubah** (menghasilkan `WaveContentData` dengan TB, family, basic_count, elite_count, boss_id, dan lane counts).
- Fungsi baru/refaktor `WaveGenerator.build_individual_spawn_manifest(wave_content, seed)` memecah jumlah Basic & Elite per lane menjadi daftar/antrean entitas individual deterministik (`entity_id` berurutan, `lane`, `arrival_delay_ticks` bertahap/staggered agar tidak seluruh 3.600 Goblin menumpuk di satu piksel pada tick 0, serta `lateral_offset` deterministik dari seed), plus 1 entitas `pending_boss` (`Dullahan`) bila `is_boss_wave == true`.

#### 6. Integrasi dengan `CombatEngine`
- Menggantikan iterasi `_enemy_groups` dengan iterasi entitas aktif pada `CombatEngine` (memanfaatkan *spatial partitioning* per `lane × tactical_zone`).
- **Damage & Mitigasi Individual**: Serangan defender (Hero/Soldier) memilih 1 target `MonsterEntity` (atau beberapa target jika skill AoE eksplisit), menghitung mitigasi `DEF`/`MDEF` milik entitas tersebut, dan mengurangi `target.current_hp` saja. Tidak ada pengurangan HP monster lain akibat serangan single-target.
- **Evaluasi Trait Individual**:
  - `Goblin Warlord` Aura: mengecek keberadaan minimal 1 `Goblin Warlord` `is_alive == true` di zona/lane terkait untuk memberi `+10% ATK / +10% ASPD` ke entitas `Goblin` Basic.
  - `Orc Berserker`: aktif per individu saat `entity.current_hp / entity.max_hp <= 0.50` (`+50% ATK/DEF/ASPD`).
  - `Crystal Golem`: aktif per individu saat `entity.current_hp / entity.max_hp >= 0.75` (`+50% DEF/MDEF`).
  - `Skeleton Knight`: saat `entity.current_hp <= 0` individual, resurrect 100% (revive ke-1) dan 70% (revive ke-2), benar-benar mati pada kill ke-3.
  - `Bloodwing Bat`: menyembuhkan `entity.current_hp` sebesar 100% dari *actual post-mitigation damage* yang diberikan **oleh entitas Bloodwing Bat itu sendiri** (termasuk ke Wall).
  - `Dullahan`: spawn tertunda saat `sum(threat_cost entitas reguler alive + queued) <= 50% * initial_regular_tb`; Phase 2 saat HP `< 50%`; resurrect 1× ke `50% Max HP`; Skeleton Aura `+10% DEF` ke entitas family `skeleton`.

#### 7. Integrasi dengan Targeting dan Movement *(Baseline M3–M4A; Arah Target Berikutnya **SUPERSEDED** oleh [PHASE_9B_MOVEMENT_ARCHITECTURE.md](PHASE_9B_MOVEMENT_ARCHITECTURE.md))*
- *(Baseline M3–M4A saat ini)*: Setiap `MonsterEntity` yang `is_alive == true` dan `arrival_delay_ticks == 0` menjalankan langkah gerak diskret `NORTH → SOUTH` sesuai `move_speed_ticks` pada `lane`-nya sendiri, dengan target lookup per lane (`Front → Rear → Wall`).
- *(Keputusan Resmi 15 December 2026 — Belum Diimplementasikan; MV1 `SPECIFICATION ONLY — PENDING DEVELOPER APPROVAL`)*: Digantikan oleh gerak 2D bebas kontinu dalam World Unit (`36 × 28 WU`, `10 Hz`, spawn `0.5–4.0 WU`, whole-Wall multi-cell navigation goal, **physical monster collision enabled** [algoritma `PENDING DEVELOPER APPROVAL`]), pathfinding shared-grid target-centric flow field, pemilihan target global berdasarkan traversable path distance (tanpa batas jarak aggro; Player menang atas Wall dalam `0.05 WU`), seeded random tie-break, dan Retreat `R4` State-Based Exclusion + `retreat_epoch` ([PHASE_9B_MOVEMENT_ARCHITECTURE.md](PHASE_9B_MOVEMENT_ARCHITECTURE.md)).
- `FOCUS_TARGET` diarahkan ke `entity_id` tertentu pada populasi penuh (kontrak M4A tetap utuh).

#### 8. Integrasi dengan Death, Reward, Monster Core, dan Monster Materials
- Saat `entity.current_hp <= 0` dan entitas tidak memicu resurrect:
  1. Set `entity.is_alive = false`, `entity.combat_state = "DEAD"`, `entity.death_tick = current_tick`.
  2. Jika `not entity.reward_settled`: set `entity.reward_settled = true`, tambahkan `+1` ke `defeated_cores_by_class[entity.core_category]` (`BASIC`/`ELITE`/`BOSS`), dan tambahkan drop aktual ke `defeated_materials_by_id[entity.material_id]`.
  3. Kurangi `remaining_regular_threat -= entity.threat_cost` (untuk non-Boss) sehingga pemicu Boss `≤50%` tetap eksak berbasis TC.
- Di akhir pertempuran (`VICTORY`), akumulasi kematian individual diselesaikan secara atomik melalui **`ResourceLedger.settle_classified_battle_loot()`** yang sudah ada (zero duplikasi sistem ekonomi; `DEFEAT` tetap 0 reward per Phase 7B).

#### 9. Risiko Regresi & Strategi Pengujian
- **Risiko Regresi Utama**:
  1. **Kompatibilitas 10 Test Suites Existing (362 referensi `EnemyGroup`)**: Perubahan tanda tangan fungsi `CombatEngine`/`GameCoordinator` dapat mematahkan test Phase 6 & Phase 8 bila tidak dijaga adapter atau dimigrasi terstruktur.
  2. **Kebijakan Overflow Damage (LOCKED — OPTION A)**: **EXCESS DAMAGE IS DISCARDED** (`actual_damage = min(incoming_damage, target.current_hp)`). Sisa damage dibuang, tidak diteruskan ke monster lain, tidak memicu serangan tambahan otomatis, dan ditolak aman bila `<= 0`, `NaN`, atau `Infinity`. Sudah diimplementasikan dan diverifikasi pada M3.
  3. **Beban Memori & CPU di Simulasi Wave 99/100 (Rekaman Historis M3 Desktop Headless Benchmark — `tests/test_m3_individual_combat_integration.gd::_test_22`, Godot v4.7.2 Windows, rata-rata 5 tick single-run + `OS.get_static_memory_usage()`)**:
     - *Commit `a6521c8` (Wall-only HP refactor — diteruskan tanpa pengukuran ulang pada `dfce87e`)*:
       - Wave 1 (Goblin, `185` entitas): manifest `48.20 ms`, target all `3.25 ms`, individual tick avg `5.59 ms` (legacy `0.85 ms`), delta memori `1.928,5 KB` (`1.88 MB`).
       - Wave 10 (Skeleton + Dullahan, `247` entitas): manifest `61.46 ms`, target all `3.88 ms`, individual tick avg `4.48 ms` (legacy `0.49 ms`), delta memori `2.251,0 KB` (`2.20 MB`).
       - Wave 100 (Skeleton + Dullahan, `2.467` entitas): manifest `585.58 ms`, target all `40.04 ms`, individual tick avg `46.11 ms` (legacy `0.50 ms`), delta memori `19.221,0 KB` (`18.77 MB`).
       - Wave 99 (Goblin worst-case, `3.700` entitas serentak di tick 0): manifest `848.00 ms`, target all `58.62 ms`, individual tick avg `110.16 ms` (legacy `0.62 ms`), delta memori `38.398,1 KB` (`37.50 MB`).
     - *Commit `16d0470` (Adapter Option A fix — fungsi uji & definisi identik, run terpisah)*:
       - Wave 100 (`2.467` entitas): manifest `635.19 ms`, target all `41.15 ms`, individual tick avg `47.63 ms` (legacy `0.52 ms`), delta memori `19.221,0 KB` (`18.77 MB`).
       - Wave 99 (`3.700` entitas): manifest `935.42 ms`, target all `61.87 ms`, individual tick avg `115.16 ms` (legacy `0.62 ms`), delta memori `38.398,1 KB` (`37.50 MB`).
     - **Catatan Rekonsiliasi & Batas Klaim Mobile/4 GB RAM**: Perbedaan `46.11 ms` vs `47.63 ms` (Wave 100) dan `110.16 ms` vs `115.16 ms` (Wave 99) berasal dari dua run single-trial berbeda pada commit berbeda (`a6521c8` vs `16d0470`, plus jitter CPU/OS Windows), bukan kesalahan transkripsi; delta memori statis identik (`19.221,0 KB` / `38.398,1 KB`). Rincian rekonsiliasi penuh dan syarat *fresh reproducible pre-M4B baseline* tercantum pada **§12.7.2.A**. Seluruh angka ini adalah **Desktop Headless saja** — jangan menyimpulkan kesiapan laptop 4 GB RAM atau Android (gerbang wajib **M5**).
  4. **Desync Snapshot / UI**: Menyalin ribuan `Dictionary` setiap tick ke `GameStateSnapshot` akan memicu spike RAM/GC jika tidak memakai struktur ringkas atau pembaruan inkremental.
- **Strategi Pengujian Wajib Saat Migrasi**:
  1. Unit test murni `MonsterEntity` (identitas unik, HP, mitigasi, trait, resurrect, guard `reward_settled` 1×).
  2. Test isolasi combat individual: serangan single-target besar ke 1 monster **tidak** mengurangi HP monster tetangga; kematian 1 monster **tidak** membunuh monster lain.
  3. Test paritas wave & Boss: TB `ceil(wave/5)*200`, 90/10, 1 family/wave, Boss trigger `≤50%` berbasis TC entitas individual, deterministic seed.
  4. Test paritas reward & ekonomi: `1 actual dead monster = 1 Monster Core` terklasifikasi + `Monster Material` per-ID, `DEFEAT = 0 reward`, proteksi duplikasi settlement.
  5. Full regression seluruh `40+` test suites (`0 FAILED`, `0 LEAKS`) + `test_playtest_smoke.gd` + benchmark profiling `100 / 300 / 500 / 1.000` + Wave 99/100 pada laptop 4 GB RAM & Android.

#### 10. Tahapan Implementasi & Status Terkini
1. **Tahap M1 — Pure-Domain `MonsterEntity` & Unit Tests** — **`IMPLEMENTED` / `AUTOMATED TESTS PASSED (36/36)` / `RUNTIME VERIFIED: YES (via M3)` / `DEVELOPER APPROVED: YES` (`dfce87e`)**: `scripts/domain/model/monster_entity.gd` + `tests/test_m1_monster_entity_foundation.gd` selesai melewati final audit ownership registry, generation-checked O(1) ownership, dan perluasan mekanik individual M3 (`Option A`, resurrection, Phase 2, aura, Blood Drain, `claim_death_reward_once`).
2. **Tahap M2 — Hardened `IndividualSpawnManifest` & Unit Tests** — **`IMPLEMENTED` / `AUTOMATED TESTS PASSED (15/15)` / `RUNTIME VERIFIED: YES (via M3)` / `DEVELOPER APPROVED: YES` (`dfce87e`)**: `scripts/domain/model/individual_spawn_entry.gd` + `scripts/domain/model/individual_spawn_manifest.gd` + `tests/test_m2_individual_spawn_manifest.gd` lolos Gate 1 hardening (16 pemeriksaan validator entry-by-entry, rollback kegagalan parsial, double-release & GC cleanup, serta boundary Wave 99 `3.700` Goblin & Wave 100 `2.467` Skeleton + Dullahan) tanpa memodifikasi formula `WaveGenerator`.
3. **Tahap M3 — `CombatEngine` & `GameCoordinator` Individual Combat Integration** — **`IMPLEMENTED` / `AUTOMATED TESTS PASSED (38/38 + 44/44 Full Regression / 1.701 tests + Smoke ALL PASS)` / `RUNTIME VERIFIED: YES (Desktop Headless)` / `DEVELOPER APPROVED: YES` (`dfce87e`)**: `CombatEngine.step_individual_simulation_tick()`, `GameCoordinator` (single source of truth `_battle_monster_entities` + `_battle_pending_boss_entity`), `EnemyGroupEntityAdapter` (read-through compatibility boundary tanpa dual HP pool dengan penegakan ketat single-target Option A), konsistensi **Wall-only defense HP** (`FortressModel._wall_hp`/`_wall_max_hp`, `take_wall_damage()` dibatasi `min(calculated_damage, wall_hp_before)`, zona 4/5/6 serang Wall, Game Over berbasis `wall_hp <= 0`, tanpa Gate/Fortress HP terpisah), `GameStateSnapshot` (`wall_hp`, `wall_max_hp`, `monster_entities_summary`, `monster_entities_data`), dan `tests/test_m3_individual_combat_integration.gd` mengimplementasikan **Option A (Excess Damage Discarded)**, seluruh mekanik individual, delayed Boss `≤50%`, Wall HP & Game Over tie-breaker, Pause/1x/2x/4x, reward tepat 1× per final death, serta benchmark Wave 1/10/99/100.
4. **Tahap M4 — Snapshot/Debug UI Full Migration (`M4A`), Late-Game Scaling Optimization (`M4B`) & Safe Legacy Cleanup (`M4C`)**:
   - **M4A — `CLOSED / DEVELOPER APPROVED` (`9627e4f`) / `AUTOMATED TESTS PASSED (20/20 + 44 unit/integration suites / 1.701 tests + 1 Smoke Playtest = 45/45 scripts ALL PASS)` / `RUNTIME VERIFIED: YES (Desktop Headless + main_prototype.tscn boot PASS + Manual Godot Verification PASS)`**:
     - Individual `MonsterEntity` detached snapshot integration (`monster_entities_summary` dihitung dari populasi otoritatif penuh & `monster_entities_data` datar tanpa referensi `MonsterEntity`).
     - Batas tampilan maksimum **512** monster records (`truncation_limit = 512`, `displayed_count = min(total_count, 512)`, `is_truncated = total_count > 512`, urutan deterministik).
     - Simulasi populasi penuh & pencarian/targeting exact `entity_id` melampaui 512 (`GameCoordinator.lookup_battle_monster_entity()` & `command_focus_target_entity_id()` + UI search bar).
     - Tepat **6 zona taktis kanonikal** (`FRONT-L`, `FRONT-C`, `FRONT-R`, `REAR-L`, `REAR-C`, `REAR-R`) dengan `OUTER_FIELD` terpisah sebagai area pendekatan musuh.
     - **Wall** sebagai satu-satunya objek HP pertahanan (1 bar HP Wall terpisah + headline `GAME OVER — WALL BREACHED`), tanpa kartu pertahanan `GATE` atau `FORTRESS` terpisah.
     - Hidden-tab refresh gating selama battle tick & refresh instan saat tab dibuka.
     - **Manual verification di Godot Editor: PASS** dan telah menerima **Developer Approval**.
   - **M4B / MV5 — `PLANNING / NOT STARTED` *(Urutan S1 LOCKED 15 Dec 2026: dieksekusi SETELAH MV1–MV4)* **: Belum dimulai; sesuai keputusan urutan **S1** ([PHASE_9B_MOVEMENT_ARCHITECTURE.md](PHASE_9B_MOVEMENT_ARCHITECTURE.md) §2.3 & §15), M4B dijadwalkan sebagai **M4B/MV5** setelah prototipe movement & targeting (`MV1 → MV2 → MV3 → MV4`) stabil dan disetujui (dengan fresh pre-M4B baseline di atas engine movement final).
   - **M4C — `NOT STARTED`**: Belum dimulai; menunggu penyelesaian dan persetujuan M4B/MV5.
5. **Tahap M5 — Runtime Profiling & Visual Integration Readiness** — **`NOT STARTED`**: Jalankan benchmark `100 / 300 / 500 / 1.000 / 2.467 / 3.700` di laptop 4 GB RAM & perangkat Android untuk menentukan parameter Sprite Scaling, LOD, Animation Optimization, Viewport Culling, dan pooling visual/VFX sebelum produksi penuh aset Phase 9C.

---

### 12.7 M4 Preparation — Audit Findings & Phased Implementation Plan (`M4A` / `M4B` / `M4C`)

> [!IMPORTANT]
> **Status Subfase M4 & Pembaruan Urutan Resmi S1 (`APPROVED 15 DECEMBER 2026`)**:
> - **M4A (`Snapshot & Debug UI Migration`)**: **OFFICIALLY CLOSED / Developer Approved** pada commit `9627e4f14a711a375c15ffaed575cab3b896c9d7` (automated `20/20` + `45/45` scripts PASS & manual Godot verification PASS).
> - **Urutan Resmi Pasca-M4A (`S1` — LOCKED 15 Dec 2026)**: **`MV1 → MV2 → MV3 → MV4 → M4B/MV5 → M4C → M5 → MV6`** (menggantikan urutan lama `M4A → M4B → M4C` langsung; lihat [PHASE_9B_MOVEMENT_ARCHITECTURE.md](PHASE_9B_MOVEMENT_ARCHITECTURE.md) §2.3 & §14–§15).
> - **M4B / MV5 (`Late-Game Scaling`)**: **`PLANNING / NOT STARTED`** — dijadwalkan setelah MV4 stabil agar tidak mengoptimasi fixed-lane spatial buckets yang akan diganti.
> - **M4C (`Legacy Safe Cleanup`)**: **`NOT STARTED`** — menunggu M4B/MV5 selesai & disetujui.

#### Dekomposisi & Urutan Subfase M4 *(Catatan Urutan: M4B kini dijalankan sebagai **M4B/MV5** setelah MV1–MV4 sesuai keputusan S1)*
| Subfase | Fokus Utama | Alasan Urutan & Ketergantungan | Estimasi Kesulitan (1–10) |
| :---: | :--- | :--- | :---: |
| **M4A** | Snapshot Contract & Debug UI Full Migration | Dikerjakan **pertama** agar `PrototypeDebugView` tidak lagi bergantung pada `enemy_groups_data` (`quantity`/`current_hp_pool`) maupun kartu legacy `GATE`/`FORTRESS`, dan agar telemetri entitas individual + `FOCUS_TARGET` berbasis `entity_id` aktif sebagai observabilitas nyata sebelum optimasi M4B. | **5 / 10** |
| **M4B** | Late-Game Scaling & Allocation Optimization (`Wave 99/100`) | Dikerjakan **kedua** setelah kontrak snapshot M4A terkunci, sehingga optimasi profil statis bersama (*flyweight*), partisi `active / queued / dead`, dan *dirty-section snapshot* dapat diukur secara jujur terhadap jalur UI/snapshot final tanpa mengubah hasil combat/wave/reward. | **7 / 10** |
| **M4C** | Legacy Compatibility Audit & Safe Cleanup | Dikerjakan **terakhir** hanya setelah M4A & M4B lulus penuh, sehingga proyeksi adapter eager per-tick dan cabang UI legacy benar-benar sudah tidak punya pemanggil default sebelum dipindahkan ke *lazy on-demand* atau dibersihkan dengan risiko regresi minimal. | **4 / 10** |

---

#### 12.7.1 M4A — Snapshot & Debug UI Migration

##### A. Hasil Audit Kode Aktual (Baseline `dfce87e`)
1. **`scripts/domain/state/game_state_snapshot.gd` (`L60–75`, `L180–260`) & `scripts/application/coordinators/game_coordinator.gd` (`_update_snapshot`, `L4220–4278`)**:
   - **Detached / Read-Only**: Sudah aman (berisi `Dictionary` datar primitif, tanpa referensi `MonsterEntity` yang dapat dimutasi dari UI).
   - **Field yang Masih Kurang**: Entri `monster_entities_data` saat ini belum menyertakan `display_name`, `monster_type`, `movement_domain`, `arrival_delay_ticks`, `at_wall`, serta `lifecycle_status` eksplisit (`"QUEUED" | "ACTIVE" | "PENDING_BOSS" | "DEAD"`).
   - **Pending Boss Tidak Masuk Daftar Entitas**: `_battle_pending_boss_entity` belum diserialisasi ke `monster_entities_data` (hanya tampil sebagai string `"PENDING"` pada `monster_entities_summary["boss_status"]`).
   - **Pemotongan Diam-Diam 512 Entitas**: Saat `total_ents > 512`, `_update_snapshot()` memotong daftar hanya ke entitas aktif di zona `1..6` dengan batas keras `512`, **tanpa** menyertakan metadata `is_truncated`, `displayed_count`, dan `total_count` di `monster_entities_summary`.
   - **Overhead Salin Penuh Setiap Tick**: `_update_snapshot()` membangun ulang baik `monster_entities_data` maupun `enemy_groups_data` lalu memanggil `state_changed.emit(_current_state.clone())` (`duplicate(true)` penuh terhadap `warehouse_data`, `buildings_data`, `merchant_data`, `heroes_data`, dll.) pada **setiap** tick simulasi battle.
2. **`scripts/presentation/views/prototype_debug_view.gd` (`5.406` baris)**:
   - **0 Referensi ke Data Individual**: `prototype_debug_view.gd` saat ini memiliki **nol** referensi ke `snapshot.monster_entities_data` maupun `snapshot.monster_entities_summary`.
   - **4 Fungsi Masih Membaca `enemy_groups_data` (`quantity` & `current_hp_pool`)**:
     - `_get_zone_status()` (`L4382–4387`) — menghitung status zona dari `quantity` dan `current_hp_pool`.
     - `_get_zone_details_string()` (`L4417–4436`) — menampilkan format agregat `"%s (x%d, HP %d/%d)"`.
     - `_refresh_command_target_entity_options()` (`L4498–4515`) — mengisi pilihan `FOCUS_TARGET` hanya dari `content_id` milik `enemy_groups_data` tanpa `entity_id` individual dan tanpa pengurutan deterministik.
     - `_update_northern_six_zone_battlefield()` (`L5166–5198`) — membangun kartu/chip musuh dari `enemy_groups_data`.
   - **Churn Node UI Setiap Tick**: Meskipun tidak ada polling `_process()` (bagus — murni event-driven via `_on_state_changed()` di `L1176`), `_on_state_changed()` tetap me-render ulang seluruh tab yang sedang tersembunyi (Benteng, Rakyat, Gudang, Merchant, Debug, Battle) pada setiap tick, dan `_update_northern_six_zone_battlefield()` (`L5148–5161`) memanggil `remove_child()` + `queue_free()` lalu membuat ulang `PanelContainer`/`Label` baru setiap tick.
   - **Tampilan Legacy `WALL` / `GATE` / `FORTRESS`**: Bar utama sudah menampilkan `WALL | HP: 1000 / 1000`, namun `L3222`, `L4474`, `L4582`, `L4584`, `L4785`, dan `L5134` masih membaca alias legacy `snapshot.fortress_hp` / `f_data["current_hp"]` alih-alih field kanonikal `snapshot.wall_hp` / `f_data["wall_hp"]`; `_get_zone_status()` (`L4374–4410`) masih memisahkan cabang status `GATE` & `FORTRESS`; dan `_refresh_command_target_entity_options()` (`L4490–4495`) masih menawarkan `"FORTRESS"`, `"GATE"`, dan `"WALL"` sebagai 3 opsi terpisah.
3. **`scripts/presentation/controllers/game_controller.gd` & `scripts/simulation/combat_engine.gd`**:
   - `CombatEngine._select_defender_target_entity()` (`combat_engine.gd:2284–2296`) **sudah** mendukung pencocokan target `entity_id` individual, `monster_id`, atau `"BOSS"`.
   - `GameController` (`scripts/presentation/controllers/game_controller.gd:603`) masih mengekspos `get_battle_enemy_groups()` yang mengembalikan referensi adapter; perlu accessor read-only detached (`get_battle_monster_entities_summary()` dan `get_battle_monster_entities_data()`) di M4A.

##### B. Kontrak Detached Snapshot & 512-Entity Presentation Limit (M4A — LOCKED BY DEVELOPER)

> [!IMPORTANT]
> **Keputusan Developer (LOCKED untuk M4A)**:
> Batas maksimum monster yang ditampilkan pada daftar Debug UI adalah **512 entitas** (`truncation_limit = 512`). Batas ini **murni batas presentasi**, **BUKAN batas simulasi**. Seluruh monster tetap eksis dan diproses penuh pada state simulasi otoritatif (`_battle_monster_entities` & `_battle_pending_boss_entity`). Pemotongan daftar presentasi **tidak boleh** menghapus, menonaktifkan, melewatkan, atau memodifikasi `MonsterEntity` mana pun, serta tidak boleh memengaruhi combat, movement, targeting, reward, Wall damage, boss mechanics, ataupun telemetri.

1. **Kontrak `monster_entities_summary` (Dictionary Read-Only — Dihitung dari Populasi Otoritatif Penuh)**:
   - `total_count`: jumlah **seluruh** entitas monster otoritatif (bukan hanya yang ditampilkan).
   - `displayed_count`: tepat `min(total_count, 512)` saat daftar presentasi dibatasi 512.
   - `is_truncated`: `true` **hanya** apabila `total_count > 512` (`false` jika `total_count <= 512`).
   - `truncation_limit`: konstanta eksplisit `512`.
   - Seluruh angka ringkasan (`alive_count`, `active_count`, `queued_count`, `dead_count`, `remaining_threat`, `boss_status` [`"NONE" | "PENDING" | "ACTIVE" | "DEAD"`], `boss_entity_id`, `counts_by_lane` [`LEFT / CENTER / RIGHT`], `counts_by_zone` [`0..6`]) **wajib dihitung dari populasi entitas otoritatif penuh**, bukan hanya dari subset `≤ 512` yang ditampilkan.
2. **Kontrak `monster_entities_data` (Array of Detached Primitive Dictionaries — Maksimal 512 Record)**:
   - Berisi paling banyak **512** record presentasi datar yang sepenuhnya *detached* (tidak ada referensi `MonsterEntity` yang dapat dimutasi dari UI).
   - Setiap record memuat: `entity_id`, `monster_id`, `display_name`, `family_id`, `monster_type`, `monster_class`, `movement_domain`, `is_boss`, `lifecycle_status` (`"QUEUED" | "ACTIVE" | "PENDING_BOSS" | "DEAD"`), `is_alive`, `current_hp`, `max_hp`, `lane`, `tactical_zone`, `approach_distance`, `position_in_lane`, `lateral_offset`, `arrival_delay_ticks`, `at_wall`, `movement_state`, `combat_state`, `target_kind`, `target_id`, `threat_cost`, `revive_count`, `phase_2_active`.
   - `_battle_pending_boss_entity` (bila ada & belum spawn) muncul tepat **satu kali** dengan `lifecycle_status = "PENDING_BOSS"` dan `tactical_zone = 0`, lalu bertransisi bersih menjadi `"ACTIVE"` saat muncul tanpa entri duplikat.
   - **Pengurutan Deterministik**: diurutkan berdasarkan `(lifecycle_rank [ACTIVE=0, PENDING_BOSS=1, QUEUED=2, DEAD=3], lane_order [LEFT=0, CENTER=1, RIGHT=2], -tactical_zone, approach_distance, -position_in_lane, entity_id)` sebelum pemotongan ke 512, sehingga 512 entitas yang ditampilkan 100% stabil dan deterministik antar tick dan antar seed.
3. **Pemisahan Tegas Presentasi (≤ 512) vs Full-Population Entity Targeting (`FOCUS_TARGET`)**:
   - **Presentation Data (`monster_entities_data`)**: sengaja dibatasi maksimal **512** record untuk kestabilan tampilan UI.
   - **Target Lookup (Authoritative Full Population)**: pencarian & validasi target `FOCUS_TARGET` **TIDAK BOLEH** hanya membaca `monster_entities_data`. Lookup harus mengakses populasi entitas otoritatif penuh di `GameCoordinator` (terindeks atau dicari berdasarkan `entity_id` eksak) **tanpa membuat second source of truth** untuk state monster.
   - **Aturan Wajib Full-Population Targeting**:
     1. Setiap monster hidup yang *active* & *eligible* harus dapat ditemukan dan ditarget menggunakan `entity_id` eksaknya, termasuk entitas di luar 512 record yang ditampilkan.
     2. Target lookup tidak boleh bergantung pada truncation presentasi (`is_truncated` / `512`).
     3. Target yang dipilih wajib divalidasi terhadap state entitas otoritatif sebelum perintah diterapkan.
     4. Entitas `DEAD`, `QUEUED`, atau `PENDING_BOSS` wajib tetap mengikuti aturan kelayakan (*combat eligibility*) eksisting — **dilarang** menjadikannya dapat ditarget hanya demi memenuhi kebutuhan tampilan UI.
     5. Apabila target mati atau menjadi tidak layak setelah dipilih, jalankan perilaku *invalid-target / deterministic fallback* eksisting tanpa perubahan aturan combat.
     6. Jangan memperkenalkan sumber kebenaran kedua (*second source of truth*) untuk state monster.
     7. Debug UI wajib menyediakan interaksi praktis untuk mencari/menarget entitas di luar 512 record pertama (mis. input pencarian/lookup `entity_id` eksak atau interaksi setara) — **jangan** memaksa pengguna menggulir ribuan item dropdown.
4. **Wall-Only HP Presentation**: seluruh label & bar HP pertahanan di `PrototypeDebugView` membaca `snapshot.wall_hp` / `snapshot.wall_max_hp`; opsi `PROTECT`/`FOCUS_TARGET` hanya menampilkan `WALL` sebagai struktur pertahanan tunggal (tanpa HP `GATE` atau `FORTRESS` terpisah).

##### C. Ruang Lingkup & Kriteria Penerimaan M4A
- **File yang Diubah**: `scripts/domain/state/game_state_snapshot.gd`, `scripts/application/coordinators/game_coordinator.gd`, `scripts/presentation/controllers/game_controller.gd`, `scripts/presentation/views/prototype_debug_view.gd`.
- **Test Baru**: `tests/test_m4a_snapshot_debug_ui_migration.gd` — verifikasi detach/immutability snapshot, batas keras `≤ 512` record pada `monster_entities_data` + `displayed_count = min(total_count, 512)` + `is_truncated = (total_count > 512)` + `truncation_limit = 512`, akurasi summary populasi penuh (termasuk saat `> 512` entitas), konsistensi status `QUEUED`/`ACTIVE`/`PENDING_BOSS`/`DEAD`, pengurutan deterministik, pencarian & `FOCUS_TARGET` berdasarkan `entity_id` eksak pada entitas **di luar** 512 record pertama (serta penolakan/fallback deterministik untuk entitas `DEAD`/`QUEUED`/`PENDING_BOSS`), dan tampilan Wall-only tanpa HP `GATE`/`FORTRESS` terpisah.
- **Kriteria Penerimaan Wajib M4A**:
  1. Paling banyak **512** record monster pada daftar presentasi `monster_entities_data`.
  2. `monster_entities_summary` melaporkan `total_count`, `displayed_count`, `is_truncated`, `truncation_limit = 512`, serta seluruh status/lane/zone/remaining threat/boss status secara eksak dari populasi otoritatif penuh.
  3. Seluruh monster aktif yang layak (*eligible active living*) dapat dicari dan ditarget via `entity_id` eksak — **termasuk entitas yang terpotong dari 512 daftar tampil** — dengan validasi langsung terhadap state otoritatif tanpa *second source of truth*.
  4. Urutan daftar presentasi 100% deterministik.
  5. Tidak ada referensi `MonsterEntity` yang dapat dimutasi (*mutable reference*) yang diekspos ke lapisan presentasi.
  6. Tampilan & targeting struktur pertahanan sepenuhnya **Wall-only HP** (tanpa HP `GATE`/`FORTRESS` terpisah).
  7. Pending Boss muncul tepat **satu kali** dan bertransisi bersih menjadi aktif tanpa duplikasi.
  8. **Nol perubahan** pada gameplay, formula wave, reward, movement, atau perilaku combat (`PrototypeDebugView` tidak lagi memakai `quantity`/`current_hp_pool` sebagai otoritas; tab tersembunyi tidak di-render ulang saat battle tick).
  9. Seluruh `44/44` regression suites existing (`1.701` tests), test baru M4A, dan Smoke Playtest lulus wajib (`0 FAILED`, `0 LEAKS`).
- **Strategi Rollback**: Revert atomik 1 commit M4A (tidak menyentuh logika combat/wave/save).

---

#### 12.7.2 M4B — Late-Game Scaling & Allocation Optimization

##### A. Rekonsiliasi Baseline Historis (Desktop Headless ONLY — Bukan Laptop 4 GB / Android)
> [!WARNING]
> **Peringatan Baseline & Lingkungan Pengukuran**:
> 1. Seluruh angka historis di bawah berasal dari pengukuran **Desktop Headless saja** (Godot v4.7.2, Windows) menggunakan fungsi `tests/test_m3_individual_combat_integration.gd::_test_22_wave_1_10_99_100_performance_and_memory_benchmarks()` (rata-rata 5 tick simulasi berturut-turut via `Time.get_ticks_usec()` dalam **1 kali run tunggal tanpa warmup/median multi-run**, plus delta `OS.get_static_memory_usage()`).
> 2. **Rekonsiliasi Perbedaan Angka Historis (`110.16 ms` vs `115.16 ms` pada Wave 99; `46.11 ms` vs `47.63 ms` pada Wave 100)**:
>    - Audit riwayat Git memastikan kedua set angka menggunakan **definisi pengujian yang sama** (`test_22`, 5-tick avg) namun dijalankan pada **commit berbeda** (*bukan kesalahan transkripsi*):
>      - **Commit `16d0470`** (*enforce single-target damage in compatibility adapter*): Wave 100 = **`47.63 ms`** (manifest `635.19 ms`, target `41.15 ms`, mem delta `19.221,0 KB`), Wave 99 = **`115.16 ms`** (manifest `935.42 ms`, target `61.87 ms`, mem delta `38.398,1 KB`).
>      - **Commit `a6521c8`** (*enforce wall-only defense hp*): Wave 100 = **`46.11 ms`** (manifest `585.58 ms`, target `40.04 ms`, mem delta `19.221,0 KB`), Wave 99 = **`110.16 ms`** (manifest `848.00 ms`, target `58.62 ms`, mem delta `38.398,1 KB`).
>      - *(Sebagai catatan historis awal, commit pertama M3 `b0dff08` mencatat Wave 100 = `77.69 ms` / Wave 99 = `161.12 ms` sebelum penyempurnaan lanjutan M3.)*
>    - **Koreksi Atribusi Commit**: Commit `dfce87e` (*cap wall damage to remaining hp*) tidak memperbarui tabel benchmark di `plans/PHASE_9B_VISUAL_LAYOUT.md`; label sebelumnya yang menyebut angka `a6521c8` sebagai baseline `dfce87e` dikoreksi di sini.
>    - **Status Baseline M4B (Wajib Pengukuran Ulang)**: Karena variansi wall-clock single-run (`46.11–47.63 ms` untuk Wave 100; `110.16–115.16 ms` untuk Wave 99 — sementara delta static RAM deterministik identik di `19.221,0 KB` dan `38.398,1 KB`), kedua rekaman historis dipertahankan secara transparan dan **M4B WAJIB menjalankan fresh reproducible multi-run benchmark pada commit pra-M4B yang eksak sebelum membandingkan peningkatan performa M4B**. Tidak ada benchmark yang dijalankan ulang pada tugas koreksi dokumentasi ini.
> 3. **Batas Klaim Mobile**: Hasil Desktop Headless **tidak membuktikan** kesiapan laptop 4 GB RAM maupun perangkat Android; keduanya tetap menjadi gerbang verifikasi nyata pada **M5**.

| Skenario Wave (Rekaman Historis Desktop Headless — `test_22`, 5-tick single run) | Entitas | Commit `16d0470` (Gen / Target / Tick Avg) | Commit `a6521c8` *(terakhir dicatat; belum diukur ulang di `dfce87e`)* (Gen / Target / Tick Avg) | Delta Static RAM (`OS.get_static_memory_usage`, identik di kedua run) |
| :--- | :---: | :---: | :---: | :---: |
| Wave 1 (Goblin) | `185` | `48.66 ms` / `3.39 ms` / `5.62 ms` *(leg `0.97 ms`)* | `48.20 ms` / `3.25 ms` / `5.59 ms` *(leg `0.85 ms`)* | `1.928,5 KB` (`1.88 MB`) |
| Wave 10 (Skeleton + Dullahan) | `247` | `64.05 ms` / `4.01 ms` / `4.82 ms` *(leg `0.51 ms`)* | `61.46 ms` / `3.88 ms` / `4.48 ms` *(leg `0.49 ms`)* | `2.251,0 KB` (`2.20 MB`) |
| Wave 100 (Skeleton + Dullahan) | `2.467` | `635.19 ms` / `41.15 ms` / **`47.63 ms`** *(leg `0.52 ms`)* | `585.58 ms` / `40.04 ms` / **`46.11 ms`** *(leg `0.50 ms`)* | `19.221,0 KB` (`18.77 MB`) |
| Wave 99 (Goblin worst-case) | `3.700` | `935.42 ms` / `61.87 ms` / **`115.16 ms`** *(leg `0.62 ms`)* | `848.00 ms` / `58.62 ms` / **`110.16 ms`** *(leg `0.62 ms`)* | `38.398,1 KB` (`37.50 MB`) |

##### B. Bottleneck Nyata yang Teridentifikasi & Rencana Optimasi Terbukti
1. **Per-Entity Deep-Copy Metadata Statis (~10,4 KB/entitas = 37,5 MB pada Wave 99)**:
   - *Bukti*: `MonsterEntity.initialize_from_enemy_content()` (`monster_entity.gd:709–712`) melakukan deep-copy `_traits`, `_trait_definitions`, `_mechanics_config`, `aura_config`, dan `hp_threshold_buffs` untuk **setiap** instance — padahal Wave 99 hanya memiliki 2 jenis monster (`enemy.goblin`, `enemy.goblin_warlord`).
   - *Solusi M4B*: Gunakan **shared immutable static profile flyweight** (1 profil statis per `monster_id` di-cache read-only), sementara public getter (`traits`, `trait_definitions`, `mechanics_config`) tetap mengembalikan salinan defensif saat dipanggil — menjaga seluruh kontrak M1 (`test_20`–`test_23`) 100% hijau dengan proyeksi penurunan RAM ~60–75% dan percepatan konstruksi manifest secara signifikan.
2. **Partisi Entity `Active` / `Queued` / `Dead` di Hot Loop Simulasi**:
   - *Bukti*: Saat ini `CombatEngine.step_individual_simulation_tick()` memindai seluruh daftar `_battle_monster_entities` termasuk entitas yang sudah `DEAD` atau masih `QUEUED` (`arrival_delay_ticks > 0`).
   - *Solusi M4B*: Pertahankan partisi deterministik `active_entities`, `queued_entities`, dan `dead_entities` (diperbarui secara terurut di akhir fase movement/death). Entitas `DEAD` dikeluarkan dari hot loop combat sambil tetap tersimpan untuk settlement 1× & telemetri.
3. **Evaluasi Staggered Arrival vs Runtime Active-Window**:
   - *Bukti*: `WaveGenerator.generate_phase8_wave()` (`wave_generator.gd:355–367`) saat ini menetapkan `lane_stagger_max_ticks = 1`, sehingga seluruh `3.600` Goblin tiba dalam rentang 0–1 tick dan seluruh `3.700` entitas aktif serentak di tick 0–1.
   - *Batasan Ketat*: Formula `ThreatBudget = ceil(wave / 5) * 200`, rasio `90% Basic / 10% Elite`, 1 family per wave, Boss kelipatan 10 di luar TB (`≤50%` trigger), Option A, Wall-only HP, dan jumlah monster/reward **tidak boleh berubah**.
   - *Pilihan Desain (Menunggu Keputusan Developer — lihat §12.8)*:
     - **Opsi B1 (Pure Runtime Optimization Only — Zero Pacing Change)**: Tidak mengubah `lane_stagger_max_ticks` pada `WaveGenerator`; optimasi difokuskan pada flyweight static profile, partisi `active/queued/dead`, indeks bucket `lane × zone` per-tick tanpa realokasi berulang, dan dirty-section snapshot.
     - **Opsi B2 (Deterministic Staggered Arrival Schedule)**: Menambahkan jadwal kedatangan bertahap deterministik (staggered spawn cadence) pada `IndividualSpawnManifest` untuk wave berpopulasi tinggi (mengubah pacing kedatangan di Northern Approach tanpa mengubah total monster, TB, TC, 90/10, atau reward).
4. **Dirty-Section Snapshot Updates pada `STATE_BATTLE`**:
   - *Bukti*: `_update_snapshot()` saat ini menyalin `warehouse_data`, `buildings_data`, `merchant_data`, `heroes_data`, dan `enemy_groups_data` pada setiap combat tick walau hanya state battle yang berubah.
   - *Solusi M4B*: Tandai section kotor (*dirty flags*) sehingga selama `STATE_BATTLE`, hanya battle summary/delta & Wall HP yang diperbarui tiap tick; section manajemen non-battle disalin ulang hanya bila dimutasi.
5. **Evaluasi Jujur Object Pooling untuk `MonsterEntity` (TIDAK Direkomendasikan pada M4B)**:
   - Wave 99 mengalokasikan entitas **sekali saat inisialisasi wave**, bukan setiap frame; sementara pooling `MonsterEntity` menimbulkan risiko tinggi terhadap ownership token M1, guard `reward_settled`, dan referensi basi (*stale reference*) di test/runtime. Oleh karena itu, **object pooling ditunda untuk sprite/VFX di M5** dan tidak diterapkan pada domain `MonsterEntity` di M4B kecuali hasil profiling pasca-flyweight masih menunjukkan lonjakan GC yang terukur.
6. **Tanpa Multithreading**: Seluruh simulasi tetap *single-threaded* deterministik di GDScript untuk menjaga reproduksibilitas penuh dan menghindari race condition di perangkat mobile low-end.

##### C. Matriks Benchmark Wajib M4B & M5
| Skenario Uji | Jumlah Entitas | Metrik Wajib Diukur | Lingkungan M4B (Automated) | Lingkungan M5 (Real Device Gate) |
| :--- | :---: | :--- | :---: | :---: |
| Stress Tier 1 | `100` | Gen ms, Tick avg & p99 ms, Target ms, Snapshot ms, Peak/Delta Static RAM (MB), Leak count | Desktop Headless (Godot 4) | Laptop 4 GB RAM + Android Device |
| Stress Tier 2 | `300` | Gen ms, Tick avg & p99 ms, Target ms, Snapshot ms, Peak/Delta Static RAM (MB), Leak count | Desktop Headless (Godot 4) | Laptop 4 GB RAM + Android Device |
| Stress Tier 3 | `500` | Gen ms, Tick avg & p99 ms, Target ms, Snapshot ms, Peak/Delta Static RAM (MB), Leak count | Desktop Headless (Godot 4) | Laptop 4 GB RAM + Android Device |
| Stress Tier 4 | `1.000` | Gen ms, Tick avg & p99 ms, Target ms, Snapshot ms, Peak/Delta Static RAM (MB), Leak count | Desktop Headless (Godot 4) | Laptop 4 GB RAM + Android Device |
| Wave 100 (Skeleton + Dullahan) | `2.467` | Gen ms, Tick avg & p99 ms, Target ms, Snapshot ms, Peak/Delta Static RAM (MB), Leak count | Desktop Headless (Godot 4) | Laptop 4 GB RAM + Android Device |
| Wave 99 (Goblin Worst-Case) | `3.700` | Gen ms, Tick avg & p99 ms, Target ms, Snapshot ms, Peak/Delta Static RAM (MB), Leak count | Desktop Headless (Godot 4) | Laptop 4 GB RAM + Android Device |

##### D. Ruang Lingkup & Kriteria Penerimaan M4B
- **File yang Diubah**: `scripts/domain/model/monster_entity.gd` (shared immutable static profile internal), `scripts/domain/model/individual_spawn_manifest.gd` (jika Opsi B2 disetujui atau optimasi konstruksi), `scripts/simulation/combat_engine.gd` (partisi `active/queued/dead` & cache bucket), `scripts/application/coordinators/game_coordinator.gd` (dirty-section snapshot & manajemen partisi), `scripts/domain/state/game_state_snapshot.gd`.
- **Test Baru**: `tests/test_m4b_lategame_scaling_benchmark.gd` — paritas deterministik hasil battle/damage/death/reward sebelum vs sesudah optimasi, proteksi immutability static profile flyweight, serta suite benchmark otomatis `100 / 300 / 500 / 1.000 / 2.467 / 3.700` dengan laporan terukur dan `0 LEAKS`.
- **Kriteria Penerimaan**: Penurunan terukur pada waktu manifest gen, waktu tick rata-rata/p99, dan delta static RAM pada `2.467` & `3.700` entitas di Desktop Headless; 100% paritas hasil combat/wave/reward (termasuk Option A, Boss trigger `≤50%`, Wall-only HP); `44/44` suite existing + M4A + M4B + Smoke PASS (`0 FAILED`, `0 LEAKS`).
- **Strategi Rollback**: Revert atomik 1 commit M4B (kembali ke baseline M4A tanpa memengaruhi kontrak snapshot/UI).

---

#### 12.7.3 M4C — Legacy Compatibility Audit & Safe Cleanup

##### A. Inventaris & Klasifikasi Referensi Legacy (Audit Penuh Commit `dfce87e`)
Audit grep penuh terhadap `EnemyGroup`, `EnemyGroupEntityAdapter`, `current_hp_pool`, `max_hp_pool`, `enemy_groups_data`, `group_id`, `gate_hp`, dan `fortress_hp` menemukan **15 runtime scripts** dan **21 test files**, diklasifikasikan ke dalam 5 kategori tegas:

| Kategori | Definisi | File / Komponen (Jumlah Referensi) | Tindakan pada M4C |
| :---: | :--- | :--- | :--- |
| **A** | **Still Required for Compatibility** *(diperlukan runtime compatibility / API alias)* | `enemy_group.gd` (58), `combat_engine.gd` (53 — jalur legacy `step_simulation_tick()` & `calculate_classified_battle_rewards()`), `wave_generator.gd` (36 — `build_battle_runtime_context()`), `enemy_archetype.gd` (14), `enemy_group_entity_adapter.gd` (10), `progression_rules.gd` (4), `individual_spawn_entry.gd` (3), `wave_content_data.gd` (2), `fortress_model.gd` (2 — alias `gate_hp`/`current_hp` ke `_wall_hp`), `individual_spawn_manifest.gd` (2), `headless_simulator.gd` (2), `monster_entity.gd` (1 — komentar/guard anti-pool). | **PERTAHANKAN UTUH** — jangan dihapus atau diputus. |
| **B** | **Presentation-Only Derived Summary** *(hanya proyeksi turunan untuk tampilan)* | `prototype_debug_view.gd` (19 — dimigrasi penuh pada M4A), `game_state_snapshot.gd` (14 — `enemy_groups_data`, `gate_hp`, `fortress_hp`), `game_coordinator.gd` (bagian dari 46 ref: `_rebuild_enemy_group_adapters()`, `_sync_enemy_group_adapters()`, serialisasi `enemy_groups_data`). | **MIGRASI DI M4A**, lalu evaluasi lazy projection di M4C. |
| **C** | **Test-Only Legacy Contract** *(hanya dikonsumsi suite regresi existing)* | **21 test files**: `test_phase8e` (95), `test_phase6a` (44), `test_phase8b` (44), `test_phase8f` (43), `test_phase8d` (39), `test_phase6e` (38), `test_m3` (37), `test_battle_flow_correction` (26), `test_phase6f` (20), `test_phase5` (11), `test_phase6b` (7), `test_phase6d` (6), `test_phase7e` (5), `test_phase8c` (4), `test_m1` (3), `test_phase7g` (2), `test_prototype_refinement_v2` (2), `test_prototype_wireframe_ui` (2), `test_m2` (1), `test_mathematical_prototype` (1), `test_phase6c` (1). | **PERTAHANKAN 100% HIJAU** — jangan menonaktifkan atau melonggarkan assertion test. |
| **D** | **Safe Candidate for Cleanup in M4C** *(aman dibersihkan/di-lazy-kan SETELAH M4A + M4B lulus)* | (1) Sinkronisasi eager `_sync_enemy_group_adapters()` & serialisasi `enemy_groups_data` pada setiap tick battle di `game_coordinator.gd` → ubah menjadi **lazy on-demand** hanya saat compatibility caller meminta `get_battle_enemy_groups()` / `enemy_groups_data`. (2) Sisa cabang mati `GATE`/`FORTRESS` pada `_get_zone_status()` dan opsi duplikat `"FORTRESS"`/`"GATE"` di `_refresh_command_target_entity_options()` (`prototype_debug_view.gd`) jika belum tuntas di M4A. (3) Guard verifikasi bahwa tidak ada kode default runtime yang menulis balik ke `EnemyGroup` agregat. | **EKSEKUSI AMAN DI M4C** setelah M4A + M4B PASS. |
| **E** | **Unsafe to Remove Before Later Migration** *(dilarang dihapus pada M4)* | Penghapusan file/kelas `EnemyGroup`, `EnemyArchetype`, `EnemyGroupEntityAdapter`, jalur legacy `CombatEngine`, `WaveGenerator.build_battle_runtime_context()`, serta alias kompatibilitas `FortressModel.gate_hp`/`current_hp`. | **DILARANG DIHAPUS DI M4** — menunggu rencana pensiun suite legacy pasca-M4 / Phase 9+. |

##### B. Ruang Lingkup & Kriteria Penerimaan M4C
- **File yang Diubah**: `scripts/application/coordinators/game_coordinator.gd`, `scripts/domain/state/game_state_snapshot.gd`, `scripts/presentation/views/prototype_debug_view.gd` (hanya pembersihan Kategori D).
- **Test Baru**: `tests/test_m4c_legacy_compatibility_guard.gd` — verifikasi bahwa battle default tidak lagi menjalankan proyeksi eager `EnemyGroup` per tick, pemanggil compatibility (`get_battle_enemy_groups()`, test Phase 6–8) tetap mendapat proyeksi valid secara on-demand, dan tidak ada regresi pada seluruh 21 test suite legacy/M1–M3.
- **Kriteria Penerimaan**: Zero eager adapter rebuild pada hot tick path; seluruh `44/44` suite existing + M4A + M4B + M4C + Smoke Playtest PASS (`0 FAILED`, `0 LEAKS`).
- **Strategi Rollback**: Revert atomik 1 commit M4C (mengembalikan sinkronisasi eager adapter tanpa memengaruhi M4A atau M4B).

---

#### 12.7.4 Ringkasan Checklist Implementasi M4 (`M4A → M4B → M4C`)

| Item | M4A — Snapshot & Debug UI | M4B — Late-Game Scaling | M4C — Legacy Safe Cleanup |
| :--- | :--- | :--- | :--- |
| **Prasyarat** | Review & izin mulai developer atas kontrak M4A terkunci | M4A PASS, fresh pre-M4B baseline, & izin developer | M4A + M4B PASS & izin developer |
| **File Eksak** | `game_state_snapshot.gd`, `game_coordinator.gd`, `game_controller.gd`, `prototype_debug_view.gd` | `monster_entity.gd`, `individual_spawn_manifest.gd` *(opsional B2)*, `combat_engine.gd`, `game_coordinator.gd`, `game_state_snapshot.gd` | `game_coordinator.gd`, `game_state_snapshot.gd`, `prototype_debug_view.gd` |
| **Suite Existing Wajib Hijau** | `44/44` suites (`1.701` tests) + Smoke Playtest | `44/44` suites + M4A + Smoke Playtest | `44/44` suites + M4A + M4B + Smoke Playtest |
| **Test Baru Wajib** | `tests/test_m4a_snapshot_debug_ui_migration.gd` | `tests/test_m4b_lategame_scaling_benchmark.gd` (`100/300/500/1.000/2.467/3.700`) | `tests/test_m4c_legacy_compatibility_guard.gd` |
| **Verifikasi Runtime** | Desktop Headless + Manual Debug UI inspection (≤512 list + full summary, searchable full-population `FOCUS_TARGET` `entity_id`, Wall-only, Pending Boss 1×) | Fresh reproducible pre-M4B & post-M4B Desktop Headless benchmark (`100..3.700`) + deterministic parity *(laptop 4 GB & Android tetap di M5)* | Desktop Headless full regression + lazy adapter verification + Smoke Playtest |
| **Strategi Rollback** | Revert 1 commit terisolasi M4A | Revert 1 commit terisolasi M4B | Revert 1 commit terisolasi M4C |
| **Kesulitan (1–10)** | `5 / 10` | `7 / 10` | `4 / 10` |
| **Risiko Utama** | Regresi UI wireframe/tab visibility atau format telemetry yang dibaca `test_prototype_wireframe_ui` / `test_phase6f` | Kebocoran mutasi shared static profile (melanggar M1 `test_20`–`test_23`) atau perubahan urutan deterministik jika partisi/stagger salah | Memutus caller compatibility lama yang mengasumsikan `snapshot.enemy_groups_data` selalu terisi eager pada tick 0 |

---

### 12.8 Keputusan yang Masih Memerlukan Persetujuan Developer
1. **Status Persetujuan M1–M3 (CLOSED / APPROVED)**: M1, M2, dan M3 telah **disetujui developer** pada commit `dfce87e9882eb05d406538de7bed8f5ae2f72b6f`. Tidak ada perubahan ulang pada baseline M1–M3.
2. **Keputusan Desain M4A — 512-Entity Display Limit & Full-Population `entity_id` Targeting (LOCKED / APPROVED)**: Batas presentasi Debug UI dikunci di maksimal **512** record (`truncation_limit = 512`, `displayed_count = min(total_count, 512)`, `is_truncated = (total_count > 512)`), summary dihitung dari populasi otoritatif penuh, dan `FOCUS_TARGET` tetap mencari/memvalidasi seluruh entitas hidup yang layak menggunakan `entity_id` eksak secara independen dari truncation presentasi (§12.7.1.B).
3. **Status Persetujuan M4A (CLOSED / APPROVED — Commit `9627e4f`)**: M4A (`Snapshot Contract & Individual Monster Debug UI Migration`, termasuk batas tampilan `≤ 512`, simulasi populasi penuh & exact-`entity_id` targeting, 6 zona taktis `FRONT-L/C/R` & `REAR-L/C/R`, `OUTER_FIELD` terpisah, Wall-only defense HP tanpa kartu `GATE`/`FORTRESS`, dan hidden-tab refresh gating) telah lolos **manual verification di Godot Editor** dan resmi **CLOSED / Developer Approved**.
4. **Keputusan Desain M4B — Staggered Arrival (`Opsi B1` vs `Opsi B2`)**: Apakah M4B dibatasi pada **Opsi B1** (*pure runtime optimization*: flyweight static profile + partisi `active/queued/dead` + dirty snapshot, zero perubahan pacing arrival) terlebih dahulu, atau **Opsi B2** juga mengizinkan jadwal kedatangan bertahap deterministik untuk wave berpopulasi tinggi (mengubah pacing kedatangan tanpa mengubah TB/TC/90-10/jumlah monster/reward)? *(Sebelum membandingkan hasil M4B, wajib menjalankan fresh reproducible multi-run benchmark pada commit pra-M4B.)*
5. **Keputusan Desain M4C — Kebijakan Proyeksi Adapter Legacy**: Konfirmasi bahwa `enemy_groups_data` pada jalur battle default boleh diubah menjadi *lazy on-demand* di M4C (tetap 100% tersedia saat diminta caller/test compatibility) sambil mempertahankan kelas `EnemyGroup`/`EnemyArchetype`/`EnemyGroupEntityAdapter` (Kategori E) hingga pasca-M4.
6. **Konfirmasi Arah Optimasi Visual Non-Gameplay (§12.4)**: Sprite Scaling (Basic vs Elite vs Boss via uji keterbacaan), LOD, Animation Optimization, Viewport Culling, dan penggunaan count indicator hanya sebagai informasi HUD tambahan (diuji di M5).
7. **Konfirmasi Status Soldier (`DeploymentComposition`)**: Tetap menggunakan model regu agregat untuk saat ini (terpisah dari keputusan monster individual) atau akan direview secara terpisah.
8. **Konfirmasi Rencana Migrasi Target Viewport**: Dari default `1152×648` (yang tidak memadai untuk `zoom = 2.0`) ke kandidat `1280×720` (`canvas_items`, `expand`) saat Phase 9C dibuka.
