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
| **Domain Party Audit**: `PartyModel.MAX_MEMBERS = 3` di domain saat ini; density test tetap menguji hingga **4 Hero** untuk headroom visual tanpa mengubah domain | **AUDITED** | `scripts/domain/model/party_model.gd:12` |

---

## 3. Battlefield Layout Diagram (Non-Final Technical Specification)

### 3.1 Komposisi Vertikal-Tengah Camera B (ASCII Technical Blueprint)
Skala koordinat dunia asli (*native pixel-art world space* sebelum `Camera2D.zoom = 2.0`, pusat `origin_x = 0`, `origin_y = 0`):

```text
                           screen_x = -128         screen_x = 0         screen_x = +128
                              (lx = -2)              (lx = 0)              (lx = +2)
                              LANE: LEFT           LANE: CENTER           LANE: RIGHT
                                  │                     │                     │
  y =   0 (dy = 0.0)   ───────────┼─────────────────────┼─────────────────────┼──────────
                                  │     NORTHERN ENEMY APPROACH (OUTER_FIELD) │
  y =  11 (dy = 0.35)       [FAR: d=2]             [FAR: d=2]             [FAR: d=2]
  y =  32 (dy = 1.00)     [APPROACH L]          [APPROACH C ★]          [APPROACH R]
  y =  53 (dy = 1.65)       [NEAR: d=0]           [NEAR: d=0]            [NEAR: d=0]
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
                              x = -192..+192 (384 px lanes; 448 px dgn buttress)

  Keterangan:
  - ★ Approach CENTER (lx=0, dy=1.0) & Gatehouse/Wall CENTER (lx=0, dy=6.5) tepat di screen_x = origin_x.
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
    subgraph NORTH["NORTHERN APPROACH AREA (OUTER_FIELD, tactical_zone = 0)"]
        AL["Approach LEFT<br/>lx = -2, dy = 0..2"]
        AC["Approach CENTER (Atas-Tengah)<br/>lx = 0, dy = 0..2<br/>+ Boss Dullahan Spawn"]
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

### 4.1 Target Framing & Titik Jangkar Kamera
- **Sumbu Simetri Vertikal**: Pusat Northern Approach `(lx = 0, dy = 1.0)` dan pusat Wall `(lx = 0, dy = 6.5)` terkunci pada `world_x = origin_x = 0`.
- **Titik Pusat Papan Dunia**:
  - Rentang horizontal aktif: `x ∈ [-192, +192]` (`384 px` untuk 3 lane) dan `x ∈ [-224, +224]` (`448 px` dengan buttress/tepi tembok).
  - Rentang vertikal aktif: `y ∈ [0, 240]` (`240 px` untuk ground + unit standar) hingga `y ∈ [-40, 240]` (`280 px` saat Boss `Dullahan` `64×64` px berada di titik `FAR` Approach `dy = 0.35`, atau `y ∈ [-68, 240]` = `308 px` jika Boss memakai kanvas `96×96` px).
  - Pusat vertikal ideal papan: `world_center_y ≈ 116 px` (menyeimbangkan headroom Approach utara dan parapet Wall selatan).
- **Kompensasi Sidebar pada Layar Battle (Temuan Teknis Penting)**:
  - Apabila Left Sidebar (`176 px` UI = `88 px` world pada `zoom = 2.0`) tetap terbuka saat `BATTLE`, titik pusat horizontal kamera **wajib mengarah ke pusat area playable sebelah kanan sidebar** (`camera_offset_x = -44 px` di ruang dunia, menggeser papan `+44 px` ke kanan), bukan pusat layar penuh — jika tidak, Lane LEFT berisiko tertutup sebagian oleh sidebar pada `1280×720`.
  - Opsi alternatif yang lebih lega secara visual: **Mode Battle HUD Kompak / Collapsible Sidebar** saat `STATE_BATTLE` aktif (keputusan UX ditandai untuk persetujuan developer sebelum Phase 9C).

### 4.2 Alokasi Anggaran Vertikal HUD vs World (Pada Kandidat `Camera2D.zoom = 2.0`)
Pada base viewport `1280 × 720` (`canvas_items`, `expand`) dengan `zoom = 2.0`, tinggi ruang dunia tetap **`360 px`** pada semua rasio aspek (`16:9`, `19.5:9`, `20:9`):

| Konfigurasi HUD Battle | Top HUD (UI → World) | Bottom HUD (UI → World) | Sisa Tinggi World Bebas | Kesesuaian Footprint (`240–280 px`) |
| :--- | :---: | :---: | :---: | :--- |
| **HUD Prototipe Bertumpuk** *(Global Header 48 + Tempo Bar 48; Command + Wall 112)* | `96 px` → `48 px` | `112 px` → `56 px` | **`256 px`** | **SEMPIT / RISIKO CLIPPING**: Ground `240 px` hanya menyisakan `8 px` margin atas & bawah; Boss `Dullahan` (`64–96 px`) di `FAR` Approach terpotong oleh Top HUD sebesar `12–40 px`. |
| **Compact Battle HUD (Direkomendasikan)** *(Single Top Bar ≤56 px; Compact Command + Wall Bar ≤88 px)* | `56 px` → `28 px` | `88 px` → `44 px` | **`288 px`** | **MEMADAI (untuk Boss `64×64`)**: Muat penuh untuk `240 px` ground + `40 px` headroom Boss `64×64` (`280 px ≤ 288 px`). Jika Boss menggunakan `96×96` (`308 px`), Approach `FAR` harus diturunkan sedikit ke `dy = 0.65` atau memakai `zoom` lebih kecil. |

---

## 5. Viewport Validation (Analitis Pre-Godot — Belum Divalidasi di Godot)

> [!WARNING]
> **Status Validasi**: Seluruh evaluasi di bawah adalah **perhitungan analitis/matematis**. Konfigurasi `project.godot` (`1280×720`, `canvas_items`, `expand`, `zoom = 2.0`) **BELUM diubah dan BELUM divalidasi secara runtime di Godot**.

### 5.1 Tabel Evaluasi 3 Resolusi Target (`zoom = 2.0`, `canvas_items` + `expand`)

| Kriteria Evaluasi | **`1280 × 720` (`16:9`)** | **`1560 × 720` (`19.5:9`)** | **`1600 × 720` (`20:9`)** |
| :--- | :--- | :--- | :--- |
| **Rasio Aspek Eksak** | `1.7778` (`16:9`) | `2.1667` (`19.5:9`) | `2.2222` (`20:9`) |
| **Ruang Dunia Total (`zoom 2×`)** | `640 × 360` px | `780 × 360` px (`+140 px` lebar) | `800 × 360` px (`+160 px` lebar) |
| **Lebar Playable (Sidebar 176 px Terbuka)** | `552 px` (margin `52 px`/sisi di luar `448 px` Wall) | `692 px` (margin `122 px`/sisi) | `712 px` (margin `132 px`/sisi) |
| **Lebar Playable (Sidebar Collapse/Hidden)** | `640 px` (margin `96 px`/sisi) | `780 px` (margin `166 px`/sisi) | `800 px` (margin `176 px`/sisi) |
| **1. Northern Approach Terlihat** | **PASS (dengan Compact HUD)**; risiko terpotong `12–40 px` pada Boss `FAR` jika HUD bertumpuk (`256 px`). | **PASS (dengan Compact HUD)**; kendala vertikal identik dengan `16:9`. | **PASS (dengan Compact HUD)**; kendala vertikal identik dengan `16:9`. |
| **2. Seluruh 6 Tactical Zones Terlihat** | **PASS** (`384 × 128 px` penuh di tengah layar). | **PASS** (`384 × 128 px` di tengah, ekstra ruang perimeter kiri/kanan). | **PASS** (`384 × 128 px` di tengah, ekstra ruang perimeter kiri/kanan). |
| **3. Wall Terlihat Utuh** | **PASS** (`384–448 px` lebar penuh + Wall HP bar di bawah). | **PASS** (utuh + ruang buttress/dekorasi samping). | **PASS** (utuh + ruang buttress/dekorasi samping). |
| **4. Ketiga Lane Mudah Dibedakan** | **PASS** (jarak antar centerline `128 px` world = `256 px` layar). | **PASS** (`256 px` layar antar centerline). | **PASS** (`256 px` layar antar centerline). |
| **5. Tidak Ada Elemen Penting Terpotong** | **RISIKO TINGGI** di vertikal jika Top+Bottom HUD `>144 px` UI; wajib *camera offset* jika sidebar terbuka. | **RISIKO PERIMETER & NOTCH**: `bg_battlefield_perimeter` `640×360` terlalu sempit (`780 > 640`) sehingga muncul ruang kosong `70 px`/sisi jika tidak tileable / diperlebar. | **RISIKO PERIMETER & NOTCH**: butuh `bg_battlefield_perimeter ≥ 800×360` (atau tileable) + *safe-area padding* `24–40 px` UI di tepi kiri/kanan untuk *punch-hole/notch* Android. |
| **6. Keseimbangan Komposisi** | Seimbang & rapat; pemanfaatan layar paling optimal. | Seimbang jika perimeter kiri/kanan diisi dekorasi pepohonan/tebing non-interaktif. | Seimbang jika HUD menempel ke *safe anchors* dan backdrop mengisi penuh `800 px`. |

### 5.2 Masalah Framing yang Ditemukan & Rekomendasi Perbaikan
1. **Masalah V1 — Keterbatasan Tinggi Vertikal (`256 px` pada HUD Bertumpuk)**:
   - *Rekomendasi*: Terapkan **Compact Battle HUD** (Top ≤ `56 px` UI, Bottom ≤ `88 px` UI → membuka `288 px` world height) dan batasi spawn visual `FAR` Boss di `dy ≥ 0.55` jika `Dullahan` memakai `96×96` px.
2. **Masalah V2 — Pergeseran Centerline jika Sidebar Terbuka**:
   - *Rekomendasi*: Hitung `camera.offset.x` secara dinamis terhadap lebar area battle aktual (`battle_viewport_rect`), atau gunakan sidebar *drawer/collapsible* saat `STATE_BATTLE` aktif.
3. **Masalah V3 — Lebar Backdrop Perimeter di `19.5:9` & `20:9` (`780–800 px` > `640 px`)**:
   - *Rekomendasi*: Desain `bg_battlefield_perimeter` (`P1`) sebagai **tileable perimeter terrain** atau kanvas minimal **`832 × 360` px** agar tidak pernah menampilkan celah kosong di layar `20:9` (`1600×720`) maupun rasio `21:9`.
4. **Masalah V4 — Mobile Display Cutout / Safe Area (`19.5:9` & `20:9`)**:
   - *Rekomendasi*: Gunakan `DisplayServer.get_display_safe_area()` pada `UILayer` (`CanvasLayer`) di Phase 9C+ agar tombol sudut kiri/kanan tetap `≥ 44×44` px dan tidak tertimpa kamera depan/rounded corner Android.

---

## 6. Unit Density Test Scenarios & Analysis

### 6.1 Geometri Ruang Internal Zona (`128 × 64` px Diamond — Kandidat Awal)
Pada diamond `128 × 64` px (`|x|/64 + |y|/32 ≤ 1`), lebar bentang horizontal (*chord width*) mengecil menjauhi pusat vertikal zona:
- `|y| = 0 px` (tengah zona): lebar usable = **`128 px`**
- `|y| = 8 px`: lebar usable = **`96 px`**
- `|y| = 12 px` (baris Defender / Enemy standar): lebar usable = **`80 px`**
- `|y| = 16 px`: lebar usable = **`64 px`**
- `|y| = 20 px`: lebar usable = **`48 px`**

*Catatan Penting*: Batas lebar `80 px` pada `|y| = 12 px` adalah temuan matematis kunci — **ukuran zona `2 × 2` tile belum terbukti cukup untuk skenario kepadatan ekstrem tanpa aturan sub-slot dan representative clustering yang disiplin.**

### 6.2 Matriks 6 Skenario Pengujian Kepadatan (*Unit Density Stress Matrix*)

| ID | Skenario Uji | Komposisi Unit dalam 1 Zona / 1 Lane (Tanpa Pengurangan Unit Gameplay) | Evaluasi Keterbacaan & Temuan | Solusi Teknis yang Diperlukan |
| :---: | :--- | :--- | :--- | :--- |
| **UD-1** | **Baseline Normal** | 1–3 Hero (`Party 1`) + 1 Soldier Squad (`x10`) + 1 Basic Enemy Group (`Goblin x15`) di Zone 2. | **BAIK**: Hero (selatan) dan Goblin (utara) terpisah jelas; `xN` badge terbaca; lane jelas. | Gunakan 1–3 sprite representatif + badge `xN` untuk grup agregat (bukan 15 sprite individual). |
| **UD-2** | **Max 4 Heroes + Multiple Soldier Squads** | **4 Hero** (`Aldric, Kael, Lyra, Seraphine` — headroom 4 hero meski domain saat ini `MAX_MEMBERS = 3`) + **3 Soldier Squads** berbeda (`Swordsman`, `Shield Infantry`, `Archer`) bersamaan di Zone 5. | **PADAT / RISIKO OVERLAP TINGGI**: 4 Hero (`~84 px`) + 3 Soldier cluster (`~72 px`) = `~156 px` > chord `80 px` di sisi selatan zona! Jika diletakkan sebaris, sprite pasti saling menutupi. | Terapkan **Formasi 2-Lapis Defender** di dalam zona: 4 Hero di lengkung tengah-selatan (`y = +4..+10`, memanfaatkan chord `96–112 px` dengan jarak `22 px` + mahkota/ring Hero), Soldier Squads dibatasi **maks 1 sprite representatif per regu (total maks 3 sprite soldier/zona)** di sayap selatan (`y = +16..+22`) + 1 badge gabungan/per-role `xN`. |
| **UD-3** | **Multi-Group Enemy Stack (Basic + Elite dalam 1 Lane)** | Wave tinggi (mis. Wave 50+): `Orc x25` (Basic) + `Orc Berserker x4` (Elite) bertempur bersamaan di Zone 2, sementara grup berikutnya masih bergerak di Approach CENTER (`MID`/`NEAR`). | **SEDANG–PADAT**: Jika 2 grup menumpuk di pusat utara yang sama, Elite (`48×48`) akan menutupi Basic (`32×32`) atau membingungkan target `FOCUS_TARGET`. | Tetapkan **Anchor Terpisah per Kelas Monster**: Elite mengambil slot utama utara-tengah (`x = 0, y = -12`), Basic mengapit di kiri/kanan (`x = -26/+26, y = -8`), dengan badge kelas (`Basic` vs `Elite Crown`) dan `xN` terpisah. |
| **UD-4** | **Large Enemy & Boss Wave (`Dullahan` + `Skeleton` + `Skeleton Knight` + `Golem`)** | Wave 10/50/100: **`Dullahan`** (`64×64` atau `96×96`) + `Skeleton Knight` (`48×48`) + `Skeleton x30` + Party 1 di Zone 2/5 (dan uji ukuran `Crystal Golem` `48–64 px`). | **KRITIS / OVERLAP VERTIKAL & HORIZONTAL**: `Dullahan` setinggi `56–84 px` menjulang ke atas melewati batas utara zona (menutupi kaki unit di Front Zone/Approach di belakangnya), sementara lebarnya (`48–64 px`) menyita hampir seluruh chord `80 px`. | 1. **Boss Center Reservation**: Boss selalu menempati anchor eksklusif `(0, -10)` dengan `Skeleton Knight`/`Skeleton` digeser ke sayap `x = ±36`.<br>2. **Boss HP Bar dipindah ke Top HUD** (bukan micro-bar raksasa di world).<br>3. Jika `Dullahan` memakai `96×96` dan uji Godot membuktikan overlap parah, turunkan ke `64×64` atau perlebar pitch zona (lihat Risiko R2). |
| **UD-5** | **Mixed Ground + Air (`Bat` / `Bloodwing Bat` + Ground Defenders)** | `Bloodwing Bat` (`48×48`, Air) + `Bat x20` (`32×32`, Air) menyerang 4 Hero + Soldier di Zone 1/2/3 atau menyerang Wall di Zone 4/5/6. | **RISIKO AMBIGUITAS LANE/BARIS**: Sprite udara melayang `-14` s/d `-18 px` ke atas dapat terlihat seolah berada di baris utara (Front Row) padahal secara logis berada di Rear Row! | 1. **Ground Shadow Wajib Terkunci di Koordinat Kaki Logis `(x, y)`** (`ShadowLayer`) sebagai jangkar lane/zona yang tak terbantahkan.<br>2. Sprite udara di `AirEntitiesLayer` (`z_index = 3`) berada tepat vertikal di atas bayangannya (offset `x = 0, y = -14 px`), sehingga lane `LEFT/CENTER/RIGHT` tetap sejajar vertikal. |
| **UD-6** | **Full 3-Lane Simultaneous Siege (Worst-Case Full Board)** | Ketiga lane (`LEFT`, `CENTER`, `RIGHT`) terisi penuh bersamaan di Approach + Front Row + Rear Row + Boss di `CENTER` + VFX serangan/aura aktif. | **RISIKO VISUAL NOISE**: Total 18+ micro-HP bars + 20+ angka `xN` + aura rings dapat membuat layar HP 6" penuh sesak. | 1. **Aggregated Micro-HUD**: Maks 1 micro-HP bar per `EnemyGroup` aktif (sembunyikan bar penuh bila belum terkena damage, tampilkan otomatis saat HP `<100%` atau Boss/Elite).<br>2. **VFX Opacity & Budget Cap**: Batasi overlay VFX simultan per zona (pool ringan) & gunakan warna latar terdesaturasi agar siluet unit tetap dominan. |

### 6.3 Ringkasan Pertanyaan Evaluasi Kepadatan
1. **Apakah Hero masih mudah dikenali?** Ya *dengan syarat* Hero menempati slot lengkung prioritas di depan/tengah-selatan zona, memiliki kontras warna/siluet khas, dan dipisahkan dari cluster Soldier (`UD-2`).
2. **Apakah kelompok prajurit tidak saling menutupi?** Hanya jika setiap `DeploymentComposition` dibatasi ke representasi ringkas (`1–2` sprite + `xN` badge, maks `3` sprite soldier/zona) dan menempati sub-slot deterministik; rendering 1:1 per prajurit tidak memungkinkan.
3. **Apakah musuh dapat dibedakan berdasarkan lane?** Ya — centerline vertikal (`-128, 0, +128`) dan batas diamond antar lane memisahkan `LEFT`, `CENTER`, dan `RIGHT` tanpa persilangan, selama unit udara tetap menambatkan ground shadow tepat di bawahnya (`UD-5`).
4. **Apakah Boss memiliki ruang visual yang cukup?** **Terkendali pada `64×64` px dengan Boss Center Reservation & HUD Boss Bar**, namun **berisiko sempit pada `96×96` px** di dalam zona `128×64` px — wajib diuji langsung pada Visual Vertical Slice di Godot.
5. **Apakah informasi battlefield tetap terbaca saat ramai?** Membutuhkan disiplin **Smart Micro-HUD** (tampilkan HP bar hanya saat relevan, pindahkan Boss HP ke Top HUD, batasi jumlah sprite representatif per grup).

---

## 7. Coordinate & Placement Specification

### 7.1 Persamaan Proyeksi & Transformasi (Konsisten 100% dengan Phase 9A)
Konstanta tile isometrik `2:1`:
- `TILE_W = 64.0`, `TILE_H = 32.0`, `HALF_W = 32.0`, `HALF_H = 16.0`.

Transformasi basis dari vektor koordinat taktis `[dy, lx]^T` ke indeks tile isometrik `[u, v]^T`:
```text
u = dy + lx
v = dy - lx
```
Matriks transformasi:
```text
M = | 1   1 |
    | 1  -1 |
det(M) = (1)(-1) - (1)(1) = -2 ≠ 0,   |det(M)| = 2
```
Transformasi invers eksak:
```text
lx = (u - v) / 2
dy = (u + v) / 2
```
Proyeksi **World 2D (Camera B)** dari `(lx, dy)` maupun `(u, v)`:
```text
screen_x = origin_x + (u - v) * HALF_W = origin_x + 64 * lx
screen_y = origin_y + (u + v) * HALF_H = origin_y + 32 * dy
```
*Verifikasi Centerline Vertikal*: Nilai `lx` konstan menghasilkan garis vertikal murni pada `screen_x` (`LEFT: -128`, `CENTER: 0`, `RIGHT: +128`), sementara kenaikan `dy` menggerakkan posisi lurus **NORTH → SOUTH** tanpa stagger yang mengaburkan lane.

### 7.2 Aturan Lane & Tactical Zone Assignment (Read-Only dari Domain)

| Domain `tactical_zone` | Domain `lane` | Rentang `lx` | Rentang `dy` | Pusat `(lx, dy)` | Pusat `(u, v)` | Pusat World `(x, y)` (`origin = 0,0`) |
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

### 7.3 Deterministic Sub-Slot Placement Table (Offset Piksel Relatif terhadap Pusat Zona)
Setiap entitas dihitung dari `zone_center + sub_slot_offset` (piksel dunia asli, *foot pivot*):

| Entitas | Kondisi / Slot | Offset `(dx, dy)` dari Pusat Zona | Catatan |
| :--- | :--- | :---: | :--- |
| **Party 1 Heroes** (1–4 slot) | Slot 0 / 1 / 2 / 3 | `(-24, +6)`, `(-8, +10)`, `(+8, +10)`, `(+24, +6)` *(untuk 1–3 hero pakai subset simetris tengah)* | Berada pada chord lebar `96–112 px`, di depan/utara Soldier agar Hero selalu menonjol. |
| **Soldier Squads** (1–3 grup) | Group 0 / 1 / 2 | `(0, +19)`, `(-22, +17)`, `(+22, +17)` | Maks 1–2 sprite representatif per grup + badge `xN`. |
| **Enemy — Basic** | Sendirian / Mengapit Elite-Boss | `(0, -10)` atau `(-28, -8)`, `(+28, -8)` | Grup besar menampilkan 1–3 sprite cluster kecil (`±6 px`) + badge `xN`. |
| **Enemy — Elite** | Tanpa Boss / Bersama Boss | `(0, -12)` atau `(-34, -10)` / `(+34, -10)` | Selalu terpisah dari pusat Boss agar siluet & trait VFX tetap terbaca. |
| **Enemy — Boss (`Dullahan`)** | Eksklusif | `(0, -10)` | Menempati pusat utara zona; unit lain otomatis bergeser ke sayap `±34 px`. |
| **Enemy — Air (`Bat`, `Bloodwing`)** | Ground Shadow / Sprite Visual | Shadow di `(slot_x, slot_y)`, Sprite di `(slot_x, slot_y - 14)` | Jaminan kejelasan lane & zona melalui bayangan tanah terkunci. |

### 7.4 Enemy Movement Presentation (`NORTH → SOUTH`)
Pergerakan visual selalu mengikuti state otoritatif `EnemyGroup` pada lane yang sama (tidak pernah memotong lane):
1. `tactical_zone == 0` (`OUTER_FIELD`):
   - `arrival_delay_ticks > 0` → belum terlihat di papan (menunggu jadwal kedatangan Phase 8D).
   - `approach_distance == 2` (`FAR`) → `dy = 0.35` (`y = 11.2`).
   - `approach_distance == 1` (`MID`) → `dy = 1.00` (`y = 32.0`).
   - `approach_distance == 0` (`NEAR`) → `dy = 1.65` (`y = 52.8`).
2. `tactical_zone ∈ {1, 2, 3}` (Front Row) → `dy = 3.0` (`y = 96.0`) + enemy sub-slot offset.
3. `tactical_zone ∈ {4, 5, 6}` (Rear Row):
   - Bertempur dengan defender → `dy = 5.0` (`y = 160.0`) + enemy sub-slot offset.
   - `at_wall == true` (kontak Wall) → `dy = 5.85` (`y = 187.2`, tepat di depan parapet Wall pada lane-nya).
4. **Interpolasi & Tempo**: Transisi antar titik menggunakan `Tween` visual murni dengan durasi `base_duration / battle_speed` (`1x/2x/4x`), berhenti seketika saat `battle_paused == true`, dan langsung snap saat `Instant Resolve`.

### 7.5 Screen-to-World Conversion untuk Input Tap / Selection
Untuk setiap klik mouse / tap layar pada posisi `screen_pt: Vector2`:
```text
1. Konversi ke koordinat dunia (mengompensasi Camera2D zoom, offset, & stretch):
   world_pt = battlefield_root.get_canvas_transform().affine_inverse() * screen_pt

2. Hitung indeks isometrik & koordinat taktis:
   dx = world_pt.x - origin_x
   dy_scr = world_pt.y - origin_y
   u  = (dx / 32.0 + dy_scr / 16.0) * 0.5
   v  = (dy_scr / 16.0 - dx / 32.0) * 0.5
   lx = (u - v) * 0.5         # ekuivalen dx / 64.0
   dy = (u + v) * 0.5         # ekuivalen dy_scr / 32.0

3. Evaluasi zona valid (hanya 6 Player Defensive Zones yang dapat dipilih untuk Deploy / MOVE):
   - Jika dy < 2.0 atau dy >= 6.0 atau lx < -3.0 atau lx > 3.0 → di luar Zone 1..6 (tolak / cek tap musuh untuk FOCUS_TARGET).
   - lane_col = 0 if lx < -1.0 else (1 if lx < 1.0 else 2)   # 0=LEFT, 1=CENTER, 2=RIGHT
   - depth_row = 0 if dy < 4.0 else 1                        # 0=FRONT, 1=REAR
   - tactical_zone = depth_row * 3 + lane_col + 1            # tepat 1..6
```
*Verifikasi Boundary*: Tap di pusat Zone 1 `(-128, 96)` → `lx = -2, dy = 3` → `lane_col = 0, depth_row = 0` → `tactical_zone = 1`. Tap di pusat Zone 6 `(+128, 160)` → `lx = +2, dy = 5` → `lane_col = 2, depth_row = 1` → `tactical_zone = 6`. **100% deterministik dan bebas dari bias visual kamera.**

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
| **R1** | **Tinggi Vertikal Ketat pada `zoom = 2.0` (`256 px` pada HUD bertumpuk)** | Tinggi | Terapkan Compact Battle HUD (`≤56 px` atas + `≤88 px` bawah → `288 px` bebas) dan validasi langsung di Godot pada Phase 9C. |
| **R2** | **Kepadatan Zona `128 × 64` px pada `UD-2` (4 Hero + 3 Soldier Squads) & `UD-4` (Boss `96×96` + Skeletons)** | Tinggi | Gunakan 2-tier sub-slot + representative cluster cap (`1–3` sprite + `xN`); jika uji visual Godot masih sesak, evaluasi pelebaran zona ke `3×2` tiles (`192×64` px) atau tetapkan Boss di `64×64` px. |
| **R3** | **Ukuran Backdrop Perimeter pada `19.5:9` (`780 px`) & `20:9` (`800 px`)** | Sedang | Pastikan `bg_battlefield_perimeter` (`P1`) tileable atau berukuran minimal `832 × 360` px (bukan `640×360` statis). |
| **R4** | **Pergeseran Centerline jika Sidebar 176 px Tetap Terbuka di Battle** | Sedang | Pusat `Camera2D` wajib memperhitungkan `playable_battle_rect`, atau buat sidebar *collapsible* saat `STATE_BATTLE`. |
| **R5** | **Overlap Parapet `wall_gatehouse_intact` (`128×96`) dengan Kaki Defender di Zone 5 (`y = 179`)** | Sedang | Kalibrasi tinggi parapet vs anchor `y = 208` pada saat prototipe layout di Godot (pastikan kaki unit Zone 5 tidak tertutup menara gerbang). |
| **R6** | **Belum Ada Validasi Runtime di Godot / Perangkat Android** | Tinggi | Seluruh angka `1280×720`, `1560×720`, `1600×720`, `zoom = 2.0`, dan `44×44` touch target masih berstatus **pre-Godot analytical**; wajib diuji pada Phase 9C sebelum produksi penuh P1/P2. |
| **R7** | **Keputusan Ukuran Final Kanvas Hero (`32×32` vs `48×48`), Boss (`64×64` vs `96×96`), dan Arah Hadap (`1` vs `2–4`)** | Sedang | Harus dikunci developer sebelum produksi batch P0/P1 agar tidak ada gambar ulang (*rework*). |

---

## 10. Acceptance Criteria Phase 9B

Status pemenuhan kriteria perencanaan & validasi analitis Phase 9B (penutupan penuh tetap menunggu review & persetujuan developer):

- [x] Battlefield layout Camera B terdokumentasi (Bagian 3.1 & 3.2 — diagram ASCII + Mermaid non-final).
- [x] Northern Approach (atas-tengah) dan Wall (bawah-tengah) berada pada komposisi vertikal-tengah yang benar (`screen_x = origin_x`).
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
