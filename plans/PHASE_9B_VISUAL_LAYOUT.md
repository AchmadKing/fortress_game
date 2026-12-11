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
| **7. Keterbacaan Saat Monster Late Game Padat** | Paling rentan penuh sesak bila terlalu banyak badge/HP bar. | Terjaga **hanya jika** memakai Visual Grouping / Representative Rendering (§12.3) + Smart Micro-HUD. | Terjaga dgn Visual Grouping (§12.3) + backdrop perimeter `≥ 832×360`. | Terjaga dgn Visual Grouping (§12.3) + backdrop perimeter `≥ 832×360` + notch safe-area. |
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
| **UD-1** | **Baseline Normal** | 1–3 Hero (`Party 1`, kapasitas aktual) + 1 Soldier Squad (`x10`) + 1 Basic Enemy Group (`Goblin x15`) di Zone 2. | **BAIK**: Hero (`y=+12..+15`), Soldier (`y=+2`), dan Goblin (`y=-10`) terpisah jelas dengan jarak tubuh `≥ +6 px`; lane & `xN` badge terbaca. | Gunakan 1–3 sprite representatif + badge `xN` untuk grup agregat (bukan 15 sprite individual). |
| **UD-2** | **Kapasitas Aktual 3 Hero vs Visual Stress Test 4 Hero + 3 Soldier Squads** | Uji A (Aktual): **3 Hero** (`PartyModel.MAX_MEMBERS = 3`) + **3 Soldier Squads** di Zone 5.<br>Uji B (Stress Test Non-Domain): **4 Hero** + **3 Soldier Squads** bersamaan di Zone 5. | **Uji A (3 Hero + 3 Soldier)**: Body (`18 px`) & `canvas32` muat di dalam diamond, namun **`canvas48` keluar `8 px`** di slot L/R (**belum tervalidasi**). Pada formasi simetris, `HeroC (0,+15)` menutupi **`54.5%` siluet `SoldC (0,+2)`** (risiko gangguan keterbacaan!); pada 2 Soldier (`±42,+2`), overlap = `0.0%`.<br>**Uji B (4 Hero + 3 Soldier — Stress Test)**: 2-row staggered 4 Hero muat untuk body & `canvas32` (namun **`canvas48` keluar `5–6 px` di ke-4 slot**); 7 sprite sekaligus sangat padat & belum terbukti bebas oklusi. | 1. **Uji Perbandingan di Godot (Phase 9C)**: Bandingkan formasi simetris (dengan badge `xN` Soldier dinaikkan) vs **Alternatif Staggered Horizontal** (`Soldiers (-44,+2),(-12,+2),(+44,+2)` + `Heroes (-24,+12),(+4,+15),(+26,+12)`) yang menurunkan oklusi puncak `54.5% → 22.7%`.<br>2. **Representative Cap**: Maks **1 sprite representatif + badge `xN`** per Soldier Squad saat ≥2 regu berada di zona yang sama.<br>3. Tandai `48×48` Hero dan skenario 3H+3S / 4H+3S sebagai **unresolved issue (`R2`, `R8`)** yang wajib diuji visual tanpa mengubah `PartyModel`/Soldier/ukuran zona sebelum terbukti tidak memadai. |
| **UD-3** | **Multi-Group Enemy Stack (Basic + Elite dalam 1 Lane)** | Wave tinggi (mis. Wave 50+): `Orc x25` (Basic) + `Orc Berserker x4` (Elite) bertempur bersamaan di Zone 2, sementara grup berikutnya masih bergerak di Approach lane yang sama (`MID`/`NEAR`). | **SEDANG–PADAT**: Jika 2 grup menumpuk di pusat utara yang sama, Elite (`48×48`) akan menutupi Basic (`32×32`) atau membingungkan target `FOCUS_TARGET`. | Tetapkan **Anchor Terpisah per Kelas Monster**: Elite mengambil slot utama utara-tengah `(0, -12)`, Basic mengapit di kiri/kanan `(-28, -8)` / `(+28, -8)` (`Δx = 28 px`, `+10 px` body gap terhadap Basic `18 px`), dengan badge kelas & `xN` terpisah. |
| **UD-4** | **Large Enemy & Boss Wave (`Dullahan` + `Skeleton` + `Skeleton Knight` + `Golem`)** | Wave 10/50/100: **`Dullahan`** (`64×64` atau `96×96` — belum final) muncul di **`boss_lane` otoritatif** (`LEFT`, `CENTER`, atau `RIGHT`) bersama `Skeleton Knight` (`48×48`) + `Skeleton x30` + Party 1 (serta uji `Crystal Golem` `48–64 px`). | **KRITIS / OVERLAP VERTIKAL & HORIZONTAL**: `64×64` (`pivot (32,56)`) menjulang `56 px` ke atas (`y=+30` di Front Zone, `y=+94` di Rear Zone); `96×96` (`pivot (48,84)`) menjulang `84 px` ke atas (`y=+2` di Front Zone, `y=+66` di Rear Zone — menutupi hampir seluruh Front Zone di atasnya!) dan berpotensi clip `-24.8 px` di `FAR` Approach. | 1. **Boss Center Reservation (Per Lane Boss)**: Berlaku pada zona di **lane tempat Boss berada** (`boss_lane` otoritatif), anchor eksklusif `(0, -10)`, unit pengiring bergeser ke sayap `x = ±34 px`.<br>2. **Boss HP Bar dipindah ke Top HUD**.<br>3. Ukuran final Boss (`64×64` vs `96×96`) tetap keputusan developer setelah menimbang data bounding box §4.1. |
| **UD-5** | **Mixed Ground + Air (`Bat` / `Bloodwing Bat` + Ground Defenders)** | `Bloodwing Bat` (`48×48`, Air) + `Bat x20` (`32×32`, Air) menyerang Defender di Zone 1/2/3 atau menyerang Wall di Zone 4/5/6. | **RISIKO AMBIGUITAS LANE/BARIS**: Sprite udara melayang `-14` s/d `-18 px` ke atas dapat terlihat seolah berada di baris utara (Front Row) padahal secara logis berada di Rear Row! | 1. **Ground Shadow Wajib Terkunci di Koordinat Kaki Logis `(world_x, world_y)`** (`ShadowLayer`) sebagai jangkar lane/zona yang tak terbantahkan.<br>2. Sprite udara di `AirEnemiesLayer` (`z_index = 4`) berada tepat vertikal di atas bayangannya (offset `dx = 0, dy = -14 px`), menjaga alignment lane vertikal. |
| **UD-6** | **Full 3-Lane Simultaneous Siege (Worst-Case Full Board)** | Ketiga lane (`LEFT`, `CENTER`, `RIGHT`) terisi penuh bersamaan di Approach + Front Row + Rear Row + Boss pada `boss_lane` otoritatif + VFX serangan/aura aktif. | **RISIKO VISUAL NOISE**: Total 18+ micro-HP bars + 20+ angka `xN` + aura rings dapat membuat layar HP 6" penuh sesak. | 1. **Aggregated Micro-HUD**: Maks 1 micro-HP bar per `EnemyGroup` aktif (sembunyikan bar penuh bila belum terkena damage, tampilkan otomatis saat HP `<100%` atau Boss/Elite).<br>2. **VFX Opacity & Budget Cap**: Batasi overlay VFX simultan per zona (pool ringan) & gunakan warna latar terdesaturasi agar siluet unit tetap dominan. |

### 6.3 Ringkasan Pertanyaan Evaluasi Kepadatan
1. **Apakah Hero masih mudah dikenali?** Ya secara urutan Y-sort (Hero di Tier Selatan `y = +10..+16`, digambar di depan Soldier, dengan jarak antar-Hero `Δx = 24 px` / `+6 px` body gap pada 3 Hero aktual), **namun** kanvas `48×48` keluar `5–8 px` dari batas diamond sehingga kelayakan `48×48` masih **belum tervalidasi**.
2. **Apakah kelompok prajurit tidak saling menutupi?** Antar-regu prajurit di Tier Utara (`(-42,+2), (0,+2), (+42,+2)`) tidak saling menutupi (`Δx = 42 px`, `+10 px` gap kanvas `32×32`, 1 sprite representatif + badge `xN`/regu). **Namun terhadap Hero**: untuk 1–2 Soldier Squads (`±42,+2`) overlap siluet = **`0.0%`**, sedangkan untuk **3 Soldier Squads + 3 Heroes simetris**, `HeroC (0,+15)` menutupi **`54.5%` siluet `SoldC (0,+2)`** — wajib diuji visual dengan Alternatif Staggered Horizontal (`maks 22.7%` oklusi) pada Phase 9C (`R8`).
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
| **Party 1 Heroes — Kapasitas Aktual (1–3 Hero, `MAX_MEMBERS = 3`)** | 1 Hero / 2 Hero / 3 Hero *(kandidat baseline)* | 1H: `(0, +14)`<br>2H: `(-16, +13), (+16, +13)`<br>3H: **`(-24, +12), (0, +15), (+24, +12)`** | 3H: `Δx = 24 px` (`+6 px` body gap); foot, body `18 px`, dan `canvas32` INSIDE diamond, **tetapi `canvas48` keluar `8.0 px` di slot L/R (BELUM TERVALIDASI)**. Bersama 3 Soldier simetris, `HeroC` menutupi `54.5%` `SoldC` (lihat alternatif staggered di bawah). |
| **Party 1 Heroes — Visual Stress Test (4 Hero, Non-Domain)** | 2-Row Staggered (0..3) | Depan: `(-26, +10), (+26, +10)`<br>Belakang: `(-13, +16), (+13, +16)` | `Δx = 52 px` (depan) & `26 px` (belakang); foot, body `18 px`, dan `canvas32` INSIDE diamond, **tetapi `canvas48` keluar `5–6 px` di ke-4 slot (BELUM TERVALIDASI)**. |
| **Soldier Squads (1–3 grup)** | 1 / 2 / 3 Regu *(kandidat baseline)* | 1G: `(0, +2)`<br>2G: **`(-42, +2), (+42, +2)`**<br>3G: **`(-42, +2), (0, +2), (+42, +2)`** | Tier Utara (`32×32`, `chord = 120 px`): `Δx = 42 px` (`+10 px` gap kanvas `32×32`, 100% INSIDE diamond). 2G di `±42` = **`0.0%` overlap siluet** dengan 3 Hero; 3G simetris menghasilkan oklusi `54.5%` pada `SoldC` oleh `HeroC`. |
| **Alternatif Staggered 3H + 3S** *(Opsi Uji Godot untuk Mengurangi Oklusi `x = 0`)* | 3 Soldier + 3 Hero Simultan | Soldiers: `(-44,+2), (-12,+2), (+44,+2)`<br>Heroes: `(-24,+12), (+4,+15), (+26,+12)` | Menurunkan oklusi siluet terburuk dari `54.5%` → **`22.7%`** (`HeroL∩SoldC`) & **`6.1%`** (`HeroC∩SoldC`); `SoldL`/`SoldR` = `0.0%`. *Trade-off*: asimetris & `HeroR` `canvas32` keluar `2 px` (`42>40`) — wajib uji visual Phase 9C (`R8`). |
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
| **R2** | **Containment Kanvas Hero `48×48` (`-5` s/d `-13 px` keluar diamond) & Kepadatan Zona `128 × 64` px pada `UD-2` (4 Hero Stress Test + 3 Soldier) & `UD-4` (Boss `96×96`)** | Tinggi | `48×48` Hero ditandai **BELUM TERVALIDASI** (bukan inside diamond); tetap pakai ukuran zona saat ini tanpa perubahan dini sampai uji visual Godot Phase 9C membuktikan apakah margin transparan/alternatif placement memadai. |
| **R8** | **Oklusi Frontal `HeroC (0,+15)` atas `SoldC (0,+2)` sebesar `54.5%` pada Formasi Simetris 3 Hero + 3 Soldier Squads** | Tinggi | Tidak diklaim bebas overlap; bandingkan di prototipe visual Phase 9C antara baseline simetris (+ elevated `xN` badge) vs **Alternatif Staggered Horizontal** (`maks 22.7%` oklusi bahu) sebelum memutuskan penyesuaian layout apa pun. |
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
- [x] Unit density test (`UD-1` s/d `UD-6`: kapasitas aktual 3 Hero + stress test 4 Hero, beberapa regu Soldier, beberapa grup musuh Basic/Elite, Boss `Dullahan` di `boss_lane` otoritatif, Ground & Air) terdokumentasi beserta kalkulasi containment `32×32` vs `48×48` dan audit oklusi 2D Hero–Soldier (Bagian 6 — *`48×48` & 3H+3S masih unresolved menunggu uji visual Godot*).
- [x] Koordinat, transformasi (`det = -2`, `|det| = 2`), inversi, sub-slot placement, pergerakan musuh, dan *screen-to-world* terdokumentasi konsisten dengan Phase 9A (Bagian 7).
- [x] Risiko visual dan teknis (`R1–R8`) dicatat secara transparan (Bagian 9).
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
- [ ] Uji visual skenario `UD-2` (3 Hero + 3 Soldier: bandingkan Baseline Simetris `54.5%` oklusi vs Alternatif Staggered `22.7%`; serta Stress Test 4 Hero + uji margin kanvas Hero `48×48` bila dipilih), `UD-4` (`Dullahan` + Skeletons pada `boss_lane`), dan `UD-5` (`Bat`/`Bloodwing Bat` + Ground units) di layar `1280×720` & layar HP Android 6".
- [ ] Verifikasi `40/40` regression suites (`1.592/1.592` tests) + `test_playtest_smoke.gd` tetap `100% PASS, 0 FAILED, 0 LEAKS`.

---

## 12. Late-Game Visual Density & Rendering Strategy (Wave 1–100)

Bagian ini memverifikasi skala jumlah entitas dari implementasi aktual Phase 8 (`Wave 1` s/d `Wave 100`), memisahkan secara tegas jumlah entitas simulasi vs visual, mengevaluasi strategi representasi visual, dan merancang rencana profiling performa untuk hardware development terbatas (RAM 4 GB, Intel Celeron/Pentium) serta perangkat Android target.

### 12.1 Hasil Audit Sumber Kode & Verifikasi Jumlah Monster (Wave 1–100)

Diaudit langsung dari:
- `scripts/simulation/wave_generator.gd` (§L131–144, L160–221, L323–480, L512–610)
- `scripts/domain/content/phase8b_monster_catalog.gd` (§L41–330, L374–433)
- `scripts/domain/model/deployment_composition.gd` (§L21–35)
- `scripts/domain/model/party_model.gd` (§L12)

**Fakta Implementasi Aktual yang Terverifikasi**:
1. **Formula Threat Budget**: `ThreatBudget = ceil(wave / 5) * 200` (`Wave 1–5 = 200`, `Wave 25 = 1.000`, `Wave 50 = 2.000`, `Wave 75 = 3.000`, `Wave 96–100 = 4.000`).
2. **Alokasi 90/10 per Satu Family**: `basic_count = floor(TB * 0.90 / basic_tc)` dan `elite_count = floor(TB * 0.10 / elite_tc)`. Sisa `remainder_threat` **tidak** digulirkan ke unit lain.
3. **Aturan Boss Wave (Kelipatan 10)**: `is_boss_wave(wave)` aktif pada `Wave 10, 20, ..., 50, ..., 100`. `select_wave_family()` **selalu memilih `boss_wave_family = "skeleton"`** (`wave_generator.gd:218–220`) agar selaras dengan family Boss `Dullahan` (aturan 1 wave = 1 family, tanpa mencampur family). Boss berada **di luar Threat Budget** dan dipicu saat `remaining_regular_threat <= 50% * initial_TB`.
4. **Kapasitas Defender Aktual**: `PartyModel.MAX_MEMBERS = 3` (maksimal **3 Hero** aktif di Party 1; 4 Hero hanya visual stress test). Prajurit menggunakan model agregat `DeploymentComposition` (`count`, `composition_id`, `resolved_role`, `tactical_zone`) — bukan 1 entitas individual per prajurit.
5. **Struktur Agregat Runtime (`build_battle_runtime_context`)**: Untuk satu wave (termasuk Wave 99 & 100), generator hanya menghasilkan paling banyak **6 `EnemyGroup` reguler** (`3 Basic` + `3 Elite` di 3 lane `LEFT/CENTER/RIGHT`) + **1 `pending_boss`** = **maks 7 objek `EnemyGroup` simulasi** dengan `base_approach_distance = 2`, `lane_stagger_max_ticks = 1` (Basic `delay ∈ {0, 1}`), dan `elite_arrival_delay_ticks = 1` (Elite `delay ∈ {1, 2}`).

#### Koreksi Verifikasi Wave 100 vs Angka `3.701` Sebelumnya
> [!IMPORTANT]
> **Temuan Audit Wave 100 (`2.467` vs `3.701`)**:
> Angka sebelumnya (`3.600 Goblin + 100 Goblin Warlord + 1 Dullahan = 3.701`) **tidak terjadi pada kode default Phase 8D saat ini**, karena:
> 1. **Wave 100 adalah Boss Wave (`100 % 10 == 0`)**, sehingga `WaveGenerator.select_wave_family(100)` **selalu memaksa family `skeleton`** (bukan `goblin`) demi mematuhi aturan **1 family per wave** bersama `Dullahan` (`skeleton`). Hasil aktual **Wave 100** = **`2.400 Skeleton + 66 Skeleton Knight + 1 Dullahan = 2.467` generated entities** (`usedTB = 3.996,0`, `remainder = 4,0`).
> 2. **Skenario jumlah entitas tertinggi aktual** terjadi pada **Wave 96–99 regular wave ber-family Goblin** (mis. **Wave 99**, `TB = 4.000`, `Boss = 0`): **`3.600 Goblin + 100 Goblin Warlord = 3.700` generated entities** (`usedTB = 4.000,0`, `remainder = 0,0`).
> 3. Angka `3.701` hanya dapat terjadi secara hipotetis apabila suatu konfigurasi masa depan menambahkan Boss family Goblin pada Wave 100 (bukan perilaku default saat ini).

#### Tabel Verifikasi Jumlah Generated Entities (Hasil Kode Aktual Phase 8B/8D)

| Wave | Threat Budget | Boss Wave? | Family Contoh (1 Family/Wave) | Basic Generated (`90% TB`) | Elite Generated (`10% TB`) | Boss (Luar TB) | Total Generated Entities | Used TB / Remainder | Maks Objek `EnemyGroup` Simulasi |
| :---: | :---: | :---: | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **1** | `200` | Tidak | `goblin` *(terpadat W1)* | `180` Goblin (`TC 1.0`) | `5` Goblin Warlord (`TC 4.0`) | `0` | **`185`** | `200.0 / 0.0` | `≤ 6` |
| **1** | `200` | Tidak | `golem` *(terjarang W1)* | `30` Golem (`TC 6.0`) | `1` Crystal Golem (`TC 12.0`) | `0` | **`31`** | `192.0 / 8.0` | `≤ 6` |
| **25** | `1.000` | Tidak | `goblin` | `900` Goblin | `25` Goblin Warlord | `0` | **`925`** | `1000.0 / 0.0` | `≤ 6` |
| **25** | `1.000` | Tidak | `orc` | `300` Orc (`TC 3.0`) | `13` Orc Berserker (`TC 7.5`) | `0` | **`313`** | `997.5 / 2.5` | `≤ 6` |
| **50** | `2.000` | **Ya** | **`skeleton`** *(wajib Boss)* | `1.200` Skeleton (`TC 1.5`) | `33` Skeleton Knight (`TC 6.0`) | **`1` Dullahan** | **`1.234`** | `1998.0 / 2.0` | `≤ 6 + 1 Boss` |
| **75** | `3.000` | Tidak | `goblin` | `2.700` Goblin | `75` Goblin Warlord | `0` | **`2.775`** | `3000.0 / 0.0` | `≤ 6` |
| **75** | `3.000` | Tidak | `bat` *(Air)* | `1.800` Bat (`TC 1.5`) | `60` Bloodwing Bat (`TC 5.0`) | `0` | **`1.860`** | `3000.0 / 0.0` | `≤ 6` |
| **99** | `4.000` | Tidak | **`goblin`** *(puncak aktual)* | **`3.600`** Goblin | **`100`** Goblin Warlord | `0` | **`3.700`** | `4000.0 / 0.0` | `≤ 6` |
| **100** | `4.000` | **Ya** | **`skeleton`** *(wajib Boss)* | **`2.400`** Skeleton | **`66`** Skeleton Knight | **`1` Dullahan** | **`2.467`** | `3996.0 / 4.0` | `≤ 6 + 1 Boss` |

---

### 12.2 Pemisahan Tiga Jenis Jumlah Entitas (Generated vs Alive vs Rendered)

**Prinsip Dasar**: Angka `3.700` (Wave 99 Goblin) maupun `2.467` (Wave 100 Skeleton Boss) adalah jumlah **Generated Entities** sepanjang wave, **bukan** jumlah sprite yang harus dirender bersamaan di layar.

| Jenis Jumlah Entitas | Definisi Eksak | Otoritas Sumber | Skala pada Wave 99 / 100 |
| :--- | :--- | :--- | :--- |
| **1. Generated Entities** | Total seluruh unit monster logis yang dihasilkan `WaveGenerator` untuk 1 wave (termasuk yang masih antre & `pending_boss`). | `WaveContentData` | Wave 99 Goblin: `3.700`; Wave 100 Boss: `2.467`. |
| **2. Alive Entities** | Total unit logis yang sedang hidup (`sum(eg.quantity)` untuk grup `is_defeated() == false`) pada tick tertentu selama pertempuran. | `CombatEngine` / `EnemyGroup.quantity` | Dinamis per tick; **belum ditetapkan angka puncak maksimumnya** karena bergantung hasil simulasi/profiling aktual. |
| **3. Rendered Entities (Visual Sprites & Overlays)** | Jumlah aktual node visual (`Sprite2D` / `AnimatedSprite2D` karakter, plus VFX, badge, HP bar, dan elemen UI yang dihitung terpisah) yang benar-benar digambar di layar oleh `BattlefieldIsoView`. | Layer Presentasi (Phase 9C+) | Mengikuti formula estimasi di bawah (bukan hard cap dan belum hasil profiling); jumlah sprite musuh per grup terikat pada strategi representatif, sementara total node visual bergantung jumlah squad, VFX, dan elemen UI aktif. |

#### Formula Estimasi Rendered Sprite Count (Estimasi Awal — Bukan Hard Cap / Belum Hasil Profiling)
Komponen visual dipisahkan secara eksplisit agar tidak mencampurkan sprite karakter dengan efek atau elemen UI:
```text
Rendered_Character_Sprites = H + sum(B_i) + sum(E_j) + Boss + sum(S_k)
Total_Visual_Nodes         = Rendered_Character_Sprites + N_vfx + N_badges + N_hp_bars + N_ui_overlays
```
Rincian komponen:
- **`H` (Hero)**: Maksimum **`3` sprite** individual (kapasitas aktual `PartyModel.MAX_MEMBERS = 3`; 4 Hero hanya visual stress test).
- **`B_i` & `E_j` (Basic & Elite Monsters)**: Berdasarkan `WaveGenerator` saat ini, maksimal **`6` `EnemyGroup` reguler per wave** (`≤ 3` Basic + `≤ 3` Elite lintas 3 lane), masing-masing kandidat **`1–3` sprite representatif** (sehingga `0..9` Basic pada Opsi C1 atau `0..3` pada Opsi C2; `0..3` Elite pada Opsi D1 atau `0..9` bila memakai cluster `1–3`).
- **`Boss` (`Dullahan`)**: Maksimum **`1` sprite** individual ketika sudah muncul (`boss_status == ACTIVE`).
- **`S_k` (Soldier Squads)**: Bergantung pada jumlah `DeploymentComposition` aktif (`K`) dan strategi representasinya (mis. `1` sprite/regu saat ≥2 regu berbagi zona, atau `2–3` sprite saat 1 regu sendirian). **Jumlah `K` tidak dikunci sebagai hard cap di sini.**
- **`N_vfx`, `N_badges`, `N_hp_bars`, `N_ui_overlays`**: VFX serangan/aura/proyektil, badge `xN`, micro HP bar, dan elemen UI overlay dihitung **terpisah** dari sprite karakter dan **belum memiliki hard cap terverifikasi** sebelum profiling runtime.

*Contoh Ilustratif Estimasi Awal (bukan batas maksimum & bukan hasil profiling)*: Pada skenario contoh dengan asumsi `H = 3` Hero, `3` Basic `EnemyGroup` × `3` sprite (`9`, Opsi C1), `3` Elite `EnemyGroup` × `1` sprite (`3`, Opsi D1), `Boss = 1`, dan asumsi `K = 3` Soldier `DeploymentComposition` × `1` sprite (`3`), estimasi awal menghasilkan **`19` sprite karakter** (atau `25` bila 3 Elite memakai cluster `3` sprite), **di luar** `N_vfx`, badge `xN`, micro HP bar, dan elemen UI yang dihitung terpisah.

#### Faktor yang Memengaruhi Jumlah Alive Entities Bersamaan
1. **Jadwal & Kecepatan Kedatangan**: `arrival_delay_ticks` (Basic `0–1`, Elite `1–2`), `approach_distance` (`FAR → MID → NEAR`), dan `move_speed_ticks` per family (`Goblin/Bat = 1`, `Skeleton = 2`, `Orc = 3`, `Golem = 4`).
2. **Kecepatan Eliminasi (Player DPS & Kill Rate)**: Semakin tinggi DPS Party 1 + Soldier Squads, semakin cepat `EnemyGroup.current_hp_pool` dan `quantity` menyusut sebelum grup berikutnya mencapai Wall.
3. **Durasi Pertempuran & Efek Trait**: Trait defensif (`Crystal Armor`, `Undead Revive` 2×, `Blood Drain`, `Dullahan` Resurrection 1×) memperpanjang waktu hidup grup di zona tempur.
4. **Distribusi ke 3 Lane (`LEFT / CENTER / RIGHT`)**: Total wave dipecah secara deterministik berbobot ke 3 lane terpisah (`lane_weight_jitter = 0.35`), sehingga satu lane tidak selalu menampung 100% populasi.
5. **Antrean Kedatangan & Boss Trigger**: Grup dengan `arrival_delay_ticks > 0` belum maju di arena, dan `Dullahan` baru masuk arena **setelah** ≥50% Threat Budget reguler berhasil dieliminasi (sehingga Boss tidak pernah hadir bersamaan dengan 100% populasi awal wave!).

*Catatan Kejujuran*: Dokumen ini **tidak mengarang angka maksimum monster hidup bersamaan**; angka aktual per skenario harus dicatat dari hasil simulasi & profiling runtime.

---

### 12.3 Evaluasi Strategi Representasi Visual (A–F) & Trade-Off

| Entitas | Opsi Strategi Visual | Kelebihan | Trade-Off / Risiko | Rekomendasi Awal (Belum Final) |
| :--- | :--- | :--- | :--- | :--- |
| **A. Hero** | **Sprite Individual** (1 sprite per hero aktif di Party 1). | Identitas 6 Hero Phase 8C, skill, status HP/permadeath langsung terbaca. | Kapasitas aktual **maks 3 Hero** (`PartyModel.MAX_MEMBERS = 3`); 4 Hero hanya visual stress test (§6.1). | **Individual (maks 3 sprite aktual)** — wajib individual. |
| **B. Soldier** | **Opsi B1**: 1 sprite representatif per `DeploymentComposition` + badge `xN`.<br>**Opsi B2**: Cluster 2–3 sprite per regu + badge `xN`.<br>**Opsi B3**: 1 sprite per prajurit. | **B1**: Bebas sesak (3 regu = 3 sprite, `+10 px` gap kanvas `32×32`, §6.1), performa paling ringan.<br>**B2**: Terasa seperti "pasukan" saat hanya 1 regu di zona. | **B3 tidak layak** (puluhan prajurit menghancurkan keterbacaan zona `128×64`). **B2** penuh sesak bila ≥2–3 regu berkumpul bersama 3 Hero. | **Adaptif B1/B2**: 1 regu sendirian boleh 2–3 sprite mikro + `xN`; jika ≥2 regu di zona yang sama, otomatis **1 sprite representatif/regu + badge `xN`**. |
| **C. Basic Monsters** *(hingga 3.600 di W99)* | **Opsi C1**: 1–3 sprite representatif per `EnemyGroup` (skala visual bertingkat: 1 sprite jika `qty < 10`, 2 sprite `10–99`, 3 sprite `≥100`) + badge `xN`.<br>**Opsi C2**: 1 sprite tunggal + stacked silhouette + badge `xN`.<br>**Opsi C3**: Render massal puluhan/ratusan sprite. | **C1**: Memperlihatkan skala "gerombolan" tanpa merusak FPS atau batas zona; identitas 1 family per wave sangat jelas.<br>**C2**: Paling bersih secara visual di layar HP 6". | **C3 tidak layak** di laptop 4 GB RAM & mobile (menghancurkan FPS & menutupi 6 zona). **C1** perlu kalibrasi offset mikro (`±5 px`) agar tidak bertabrakan dengan Elite/Boss. | **Kandidat Utama: Opsi C1 (cluster 1–3 sprite + badge `xN`)** dengan fallback ke **C2** jika profiling/QA mobile menunjukkan zona terlalu padat. |
| **D. Elite Monsters** *(hingga 100 di W99 ≈ 33/lane)* | **Opsi D1**: 1 sprite representatif per Elite `EnemyGroup` + **Elite Crown badge** + badge `xN` (jika `qty > 1`) + aura/trait VFX.<br>**Opsi D2**: Sprite individual per unit Elite. | **D1**: Elite (`48×48`) tetap jauh lebih menonjol daripada Basic (`32×32`) meski Wave 99 menghasilkan 100 Goblin Warlord; konsisten 1:1 dengan `EnemyGroup`. | **D2 hanya layak di early game** (`1–5` Elite di Wave 1), tetapi **gagal total di late game** (`33+` Elite per lane di Wave 99). | **Kandidat Utama: Opsi D1 (1 sprite `48×48` per grup + Elite Crown + `xN`)** agar konsisten dari Wave 1 hingga Wave 100. |
| **E. Boss (`Dullahan`)** | **1 Entitas Visual Individual Eksklusif** pada `boss_lane` otoritatif + Boss Center Reservation + Top HUD Boss Bar. | Kehadiran Boss tak tertandingi; mekanik Phase 2, Resurrection, dan Skeleton Aura terbaca jelas. | Membutuhkan keputusan final ukuran kanvas (`64×64` vs `96×96`) dan validasi bounding box (§4.1). | **Individual Eksklusif** (ukuran final `64×64` vs `96×96` menunggu keputusan developer). |
| **F. Monster Belum Masuk Arena (Antrean Kedatangan)** | Grup dengan `arrival_delay_ticks > 0` atau `pending_boss` (`PENDING`) **tidak dirender sebagai sprite di papan**, melainkan ditampilkan lewat **Lane Arrival Queue Badge** di tepi atas Northern Approach / Battle Header (`Incoming: L/C/R`, `Boss: PENDING ≤50%`). | Mengurangi clutter & draw calls; memberi info antisipasi taktis ke player tanpa memaksa sprite menumpuk di luar layar. | Harus dipastikan antrean visual bersifat **read-only** terhadap `arrival_delay_ticks` & `boss_status` — **tidak pernah mengubah waktu kedatangan atau tick simulasi**. | **Read-Only Lane Arrival Queue Indicator** di tepi utara / Battle Header. |

**Ringkasan Rekomendasi Strategi Paling Layak**: **Domain-Aligned Aggregate Representative Rendering** (A Individual ≤3 Hero + B Adaptif 1–3 Soldier + C Cluster 1–3 Basic + `xN` + D 1 Elite + Crown + `xN` + E Individual Boss + F Read-Only Arrival Queue). Strategi ini menerapkan ***bounded enemy-group rendering*** terhadap pertumbuhan kuantitas monster di dalam satu `EnemyGroup` (karena generator saat ini membatasi maksimal **6 `EnemyGroup` reguler** per wave + 1 Boss), sementara total biaya visual keseluruhan medan laga tetap bergantung pada jumlah `EnemyGroup` aktif, jumlah `DeploymentComposition` (`K`), jumlah sprite representatif per regu, serta jumlah VFX dan elemen UI aktif (tidak diklaim `O(1)` untuk seluruh battlefield sebelum batasan squad dan efek diverifikasi).

---

### 12.4 Delapan Skenario Pengujian Kepadatan Late-Game (`LG-1` s/d `LG-8`)

*(Seluruh skenario mematuhi aturan 1 family per wave — tanpa mencampur family.)*

| ID | Kategori | Skenario Spesifik (Terverifikasi Kode) | Fokus Evaluasi Keterbacaan & Performa |
| :---: | :--- | :--- | :--- |
| **LG-1** | **Early Game** | **Wave 1** (`TB 200`): `goblin` (`180 Goblin + 5 Goblin Warlord = 185`) dan `golem` (`30 Golem + 1 Crystal Golem = 31`). | Baseline visual bersih; kontras ukuran Basic vs Elite; tidak terasa kosong maupun sesak. |
| **LG-2** | **Mid Game** | **Wave 25** (`TB 1.000`, `goblin`: `900 + 25 = 925`) & **Wave 50 Boss** (`TB 2.000`, `skeleton`: `1.200 + 33 + 1 Dullahan = 1.234`). | Transisi angka badge `xN` 3 digit (`x300+`/lane), kemunculan Boss tertunda pada `≤1.000 TB`, stabilitas frame time. |
| **LG-3** | **Late Game Peak** | **Wave 75** (`TB 3.000`, `goblin`: `2.775` / `bat` Air: `1.860`), **Wave 99 Goblin** (`TB 4.000`, **`3.600 Goblin + 100 Warlord = 3.700`** — puncak entitas reguler), & **Wave 100 Boss** (`TB 4.000`, **`2.400 Skeleton + 66 Skeleton Knight + 1 Dullahan = 2.467`**). | Memvalidasi *bounded enemy-group rendering* saat `quantity` per grup mencapai `x1.200+`/lane; memastikan tidak ada overflow teks badge 4 digit (`x1200`) serta mengukur biaya aktual squad & VFX. |
| **LG-4** | **Boss Wave Presence** | **Wave 100** saat remaining regular threat menyentuh `≤ 2.000 TB`: `Skeleton` (Basic) + `Skeleton Knight` (Elite + revive) + `Dullahan` (Boss + Phase 2 + Skeleton Aura) aktif bersamaan pada `boss_lane` otoritatif. | Boss tidak terpotong HUD, Boss Center Reservation memisahkan pengiring, Skeleton Aura & Phase 2 VFX tetap terbaca. |
| **LG-5** | **High-Density Backlog** | Grup Basic masih bertempur di Front/Rear zones ketika grup Elite (`arrival_delay_ticks = 1–2`) dan/atau `Dullahan` memasuki Northern Approach (`FAR → MID → NEAR`) di lane yang sama. | Antrean kedatangan terbaca jelas, tidak ada tumpukan sprite tak terbaca di perbatasan Approach → Front Row. |
| **LG-6** | **Multi-Lane Activity** | Ketiga lane (`LEFT`, `CENTER`, `RIGHT`) aktif bertempur simultan di Front Row, Rear Row, dan kontak Wall (`at_wall = true`). | Tiga centerline vertikal tetap jelas tanpa kebingungan lane, Wall HP & dampak Wall tetap terlihat. |
| **LG-7** | **Full Unit Density** | Kapasitas aktual **3 Hero** (`Party 1`) + **2–3 Soldier Squads** + Basic & Elite + Boss (plus uji opsional stress test 4 Hero non-domain). | Hero tetap mudah dikenali, evaluasi oklusi 3H+3S (`R8`) dan containment kanvas Hero (`R2`). |
| **LG-8** | **UI Overlay Readability** | Seluruh elemen UI aktif di atas medan padat Wave 99/100: Compact Battle Header, Boss HP Bar, tempo `1x/2x/4x`, 7 perintah komandan, Focus Target reticle, badge `xN`, micro HP bar, dan modal `[VIEW BATTLE LOG]`. | Tidak ada tombol `< 44×44` px, teks angka 4 digit tidak terpotong, UI tidak menutupi Approach/Zone 1–6/Wall. |

---

### 12.5 Rendering, Performa & Rencana Profiling

#### Pemisahan 5 Konsep Performa & Rendering (Kesimpulan Arsitektural Sementara)
1. **Simulation Entity Limit**: Kapasitas entitas logis pada `CombatEngine` / `EnemyGroup`. Pada generator saat ini, model agregat `EnemyGroup` mengurangi jumlah objek simulasi dibandingkan pendekatan satu objek per monster (maksimal `6` `EnemyGroup` reguler + `1` Boss per wave meski `sum(quantity) = 3.700`), di mana `quantity` dan `current_hp_pool` dikelola secara agregat. Secara arsitektural hal tersebut **berpotensi mengurangi overhead simulasi**, **namun FPS, frame time, penggunaan RAM, dan biaya CPU aktual belum terbukti dan tetap harus diverifikasi melalui profiling runtime**.
2. **Visible Entity Count**: Jumlah entitas/grup logis yang saat ini berada di area medan tempur aktif (di luar grup yang masih `arrival_delay_ticks > 0` atau `pending_boss` berstatus `PENDING`).
3. **Rendered Sprite Count**: Jumlah aktual node sprite karakter (`Sprite2D`/`AnimatedSprite2D`), yang diukur **terpisah** dari jumlah VFX aktif, badge `xN`, micro HP bar, dan elemen UI overlay.
4. **Visual Grouping / Aggregation**: Pemetaan 1 `EnemyGroup` (atau 1 `DeploymentComposition`) menjadi kandidat sprite representatif + badge `xN` sehingga menghasilkan ***bounded enemy-group rendering*** terhadap pertumbuhan kuantitas monster di dalam satu grup; biaya visual keseluruhan tetap dipengaruhi oleh jumlah `EnemyGroup` aktif, jumlah `DeploymentComposition`, strategi representasi squad, serta jumlah VFX dan elemen UI aktif.
5. **Culling & Visual Simplification**: Tidak merender sprite untuk grup yang masih dalam antrean kedatangan (`arrival_delay_ticks > 0` atau `pending_boss`), menyederhanakan micro-HP bar untuk Basic yang belum terluka, serta mengevaluasi pooling node VFX setelah profiling — tanpa pernah memengaruhi logika atau kecepatan simulasi.

> [!IMPORTANT]
> **Pemisahan Mutlak Simulasi vs Rendering (Jaminan Integritas Gameplay)**:
> - **Visual grouping tidak menggabungkan atau mengurangi unit gameplay.**
> - `quantity`, `current_hp_pool`, `ATK`, `DEF`/`MDEF`, targeting, perhitungan kematian individual, `Monster Core` (`1 defeated monster = 1 Monster Core`: `BASIC`/`ELITE`/`BOSS`), dan `Monster Materials` per-ID tetap mengikuti domain model secara eksak.
> - **Satu sprite representatif tidak berarti satu monster gameplay**; badge `xN` hanya menampilkan kuantitas logis (`EnemyGroup.quantity` / `DeploymentComposition.count`).
> - **Culling visual tidak boleh menghentikan atau memperlambat simulasi.**
> - Monster yang belum memasuki arena (`arrival_delay_ticks > 0` dan `pending_boss`) tetap mengikuti *arrival timing* otoritatif `WaveGenerator` / `CombatEngine`.
> - Tidak ada usulan optimasi visual pada dokumen ini yang mengubah aturan gameplay Phase 1–8.

#### Rencana Profiling & Pengujian Performa (Tanpa Menetapkan Hard Cap Sprite Sebelum Profiling)
Batas maksimum (*hard cap*) sprite maupun VFX **tidak ditetapkan sebelum ada hasil profiling runtime** pada Phase 9C. Pengujian wajib mencatat **8 metrik berikut secara terpisah** pada kedua target perangkat:
1. Jumlah `EnemyGroup` aktif.
2. Total `quantity` monster yang masih hidup (*Alive Entities*).
3. Jumlah `DeploymentComposition` aktif.
4. Jumlah sprite karakter aktif (`Sprite2D` / `AnimatedSprite2D`).
5. Jumlah VFX aktif (efek serangan, proyektil, aura, partikel — terpisah dari sprite karakter).
6. Draw calls.
7. FPS (rata-rata & 1% low) dan frame time (ms).
8. Penggunaan RAM proses game (MB) — **catatan kritis: RAM 4 GB pada laptop pengembangan adalah total kapasitas RAM sistem (dipakai bersama OS, layanan latar, dan proses lain), BUKAN alokasi RAM yang boleh digunakan penuh oleh game**.

| Target Perangkat | Lingkungan Uji | Skenario Profiling Wajib | Fokus Pencatatan Metrik |
| :--- | :--- | :--- | :--- |
| **1. Laptop Pengembangan** *(Total RAM sistem 4 GB — bukan budget game; CPU Intel Celeron/Pentium, iGPU)* | Godot 4 windowed (`1152×648` & `1280×720`, renderer `gl_compatibility`) pada `1x`, `2x`, dan `4x` speed | `LG-1` (W1), `LG-3` (W99 Goblin `3.700` & W100 Boss `2.467`), `LG-6` (3-lane siege), `LG-8` (full HUD + VFX) | Catat seluruh **8 metrik terpisah** di atas + penggunaan VRAM tekstur + spike alokasi/GC saat spawn, death, dan tick `4x`; evaluasi headroom terhadap total RAM sistem 4 GB. |
| **2. Perangkat Mobile Android Target** *(mid/low-end landscape `16:9`, `19.5:9`, `20:9`)* | Android debug/profile build (landscape `sensor_landscape`, renderer `gl_compatibility` / `mobile`) | Skenario identik (`LG-1`, `LG-3`, `LG-6`, `LG-8`) + uji sentuh `44×44` px & stabilitas termal 10 menit | Catat seluruh **8 metrik terpisah** di atas + uji *safe-area/notch* + stabilitas frame time di kecepatan `4x` tanpa *thermal frame drop*. |

---

### 12.6 Keputusan Late-Game yang Masih Memerlukan Persetujuan Developer
1. Memilih kebijakan representasi **Basic Monster** (Opsi **C1** 1–3 sprite representatif bertingkat + `xN` vs Opsi **C2** 1 sprite + `xN`) dan **Elite Monster** (Opsi **D1** 1 sprite `48×48` + Elite Crown + `xN`).
2. Menyetujui kebijakan **Soldier Squad** adaptif (`2–3` sprite jika 1 regu sendirian; otomatis `1` sprite + `xN` jika ≥2 regu berbagi zona).
3. Menyetujui **Read-Only Lane Arrival Queue Indicator** untuk monster yang belum masuk arena (`arrival_delay_ticks > 0` & `pending_boss`).
4. Mengonfirmasi rencana migrasi target viewport dari default `1152×648` (yang tidak memadai untuk `zoom = 2.0`) ke kandidat `1280×720` (`canvas_items`, `expand`) saat Phase 9C dibuka.
