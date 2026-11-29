# Prototype UI Refactor — Wireframe-Aligned Gameplay UI (Pre-Phase 8 Stabilization)

## 1. Alasan Refactor

Sebelum refactor ini, `PrototypeDebugView` bertindak sebagai dashboard pengembang 3-kolom yang menumpuk seluruh subsistem secara bersamaan di satu layar (fortress telemetry, populasi, pekerja, serdadu, deployment, hero, ekonomi, merchant, battle telemetry, event log, dan progresi bangunan). Pola tersebut mempersulit playtest manual gameplay.

Refactor ini menyelaraskan **lapisan presentasi prototipe** (*Pre-Phase 8 UI Stabilization*) dengan wireframe low-fidelity yang disetujui:
- **Navigasi sidebar berbasis halaman** (hanya satu halaman aktif yang terlihat pada satu waktu).
- **Header global ringkas** yang tidak memakan ruang gameplay utama.
- **Satu Northern Defense Line HP bar** pada layar gameplay utama.
- **Layar Battle terdedikasi** dengan **Northern Battlefield terkunci tepat 6 zona** dan representasi visual **dummy unit**.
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
GameCoordinator (+ read-only get_next_wave_intel, get_defense_line_summary, repair_defense_line)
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
| 6 | `MARKET` | `🛒 MARKET` | Pembelian material dengan Gold menggunakan `MerchantModel` Phase 7D |
| 7 | `PERBAIKAN_BENTENG` | `🛡 PERBAIKAN BENTENG` | Reparasi terpadu ONE Northern Defense Line |
| 8 | `BATTLE` | `⚔ BATTLE` | Layar pertempuran terdedikasi: 6 zona utara, dummy unit, perintah komandan & modal log |
| 9 | `DEBUG` | `⚙ DEBUG` | Telemetri teknis, raw 7-zone domain info, struktural wall/gate/fortress, bangunan/konstruksi & event log |

**Menu yang Sengaja TIDAK Ditambahkan**: Mission, Story, Research, World Map, Building Upgrade menu, Construction menu, dan Supply Depot menu (istilah Supply Depot diganti menjadi **Market** pada gameplay UI).

---

## 4. Tanggung Jawab Tiap Halaman

- **Global Header**: Menampilkan `Gold`, `Monster Core`, `Monster Material`, `Basic Material`, `Rare Material`, `Population`, `Day / Wave`, `[STATE]`, dan tag `[DEFICIT]` bila terjadi defisit upah.
- **🏰 BENTENG**: Menampilkan `Northern Defense Line` (1 HP bar), intelijen gelombang berikutnya (nomor wave, jenis musuh, estimasi kuantitas, threat/difficulty, special traits, arah pendekatan `NORTH → SOUTH`), ringkasan populasi/pasukan/hero/resource, dan aksi kontekstual utama. Tidak menampilkan raw event log, deployment editor, merchant, maupun daftar upgrade bangunan.
- **👥 RAKYAT**: Menampilkan Total/Civilians/Workers/Soldiers/Mercenaries, kapasitas operasional, konversi & alokasi pekerja (`Idle`, `Blacksmith`, `Repair`, `Construction`), rekrutmen serdadu zero-sum, moral, serta telemetri upkeep read-only dari `EconomyManager`.
- **⚔ PASUKAN**: Menampilkan jumlah serdadu tersedia vs ditempatkan, ringkasan peran, Deployment Builder (Count, Primary, Secondary, Armor, role preview, quick presets, Edit/Cancel), serta tabel alokasi & konservasi Shared Warehouse. Terkunci otomatis selama `BATTLE` / `RESULT` / `GAME_OVER`.
- **🦸 HERO**: Mengelompokkan rekrutmen hero (Mercenary Guild), Party Management (Party 1 & 2), Hero Roster, dan Hero Detail Panel (stats, equip/unequip/swap, skills/talents, chemistry, dynamic Training EXP, Rest, dan Ascension preview lengkap).
- **🔨 BLACKSMITH**: Menampilkan stok material (`Basic`, `Rare`, `Monster Material`, `Monster Core`), bagian Resep Tempa yang secara jujur menampilkan hanya resep domain eksisting (saat ini belum ada resep crafting di domain Phase 1–7 — tidak mengarang resep baru), dan Bengkel Reparasi perlengkapan (diskon maksimum kanonikal **60%**).
- **🛒 MARKET**: Menggunakan `MerchantModel` Phase 7D untuk jual-beli `Basic Material` dan `Rare Material` dengan status eksplisit (`AVAILABLE`, `OUT OF STOCK`, `INSUFFICIENT GOLD`, `BATTLE LOCK`, `GAME OVER`, `INVALID STATE`), tombol `BUY 1`, `BUY 3`, serta tombol `[DEBUG] Refresh Stock`.
- **🛡 PERBAIKAN BENTENG**: Menampilkan **ONE Northern Defense Line** HP bar, kebutuhan Repair Worker, estimasi biaya Gold (`0.15 Gold/HP`), Material (`0`), estimasi pemulihan HP, dan tombol `[REPAIR NORTHERN DEFENSE LINE]` yang mendelegasikan ke `repair_structure()` eksisting.
- **⚔ BATTLE**: Layar tempur terdedikasi dengan top bar tempo (`PAUSE`, `1x`, `2x`, `4x`, `Step Tick`, `Instant Resolve`), **6-Zone Northern Battlefield**, **ONE Northern Defense Line HP bar**, kontrol perintah komandan eksisting (`ADVANCE`, `MOVE`, `HOLD POSITION`, `RETREAT`, `PROTECT`, `FOCUS TARGET`, `FOLLOW`), tombol `[VIEW BATTLE LOG]`, serta overlay `RESULT` dan `GAME OVER`.
- **⚙ DEBUG**: Menyimpan seluruh telemetri teknis tanpa dihapus: raw `TxtDebugTelemetryLog`, raw 7-zone canonical battle telemetry, raw structural telemetry (`Fortress`, `Wall`, `Gate` + tombol reparasi granular), panel debug fasilitas/konstruksi, dan kontrol sesi/simulasi.

---

## 5. Konsep Northern Defense Line & Northern Battlefield (6 Zona Terkunci)

### Northern Defense Line (One Gameplay HP Bar)
- Pada seluruh layar gameplay (`Benteng`, `Perbaikan Benteng`, `Battle`), `WALL + GATE + FORTRESS` dipresentasikan sebagai **satu garis pertahanan utara** (`Northern Defense Line`) berbasis pool kekalahan otoritatif `FortressModel.current_hp / max_hp` (mencapai `0` → `GAME OVER`).
- Tidak dibuat sistem HP kedua; rincian struktural `Fortress / Wall / Gate` tetap dapat diinspeksi di halaman `⚙ DEBUG`.

### Northern Battlefield (Tepat 6 Zona — NORTH → SOUTH)
Pertempuran berlangsung **hanya di sisi UTARA benteng** (3 jalur horizontal × 2 baris kedalaman = tepat 6 zona):

```
                 NORTH (Entry: LEFT / CENTER / RIGHT)
                                  ↓
        ┌──────────────────┬──────────────────┬──────────────────┐
        │ ZONE 1 · FRONT-L │ ZONE 2 · FRONT-C │ ZONE 3 · FRONT-R │
        ├──────────────────┼──────────────────┼──────────────────┤
        │ ZONE 4 · REAR-L  │ ZONE 5 · REAR-C  │ ZONE 6 · REAR-R  │
        └──────────────────┴──────────────────┴──────────────────┘
        ══════════════════ NORTHERN DEFENSE LINE ═════════════════
                                 SOUTH
```

Pemetaan visual read-only dari zona domain `CombatEngine` (tanpa menulis ulang simulasi):
- `OUTER_FIELD` (pendekatan dari Utara) → `ZONE 1 / 2 / 3` (`FRONT-L / C / R`) dengan tag `[N↓]`
- `LEFT_FLANK` → `ZONE 1 (FRONT-L)`
- `CENTER_APPROACH` → `ZONE 2 (FRONT-C)`
- `RIGHT_FLANK` → `ZONE 3 (FRONT-R)`
- `WALL` → `ZONE 4 (REAR-L)` / `ZONE 6 (REAR-R)`
- `GATE` / `FORTRESS` → `ZONE 5 (REAR-C)`

### Dummy Units (Representasi Ringan Non-Final)
Setiap entitas otoritatif pada snapshot dirender sebagai chip berwarna ringan di dalam zona tujuannya:
- **Enemies (Merah)**: `👹 Goblin`, `🏹 Gob.Archer`, `🪓 Orc`, `🗿 Troll`, `🪵 Siege`, `🦇 Flyer`, `👑 Boss`.
- **Soldiers (Biru)**: `⚔ Swordsman`, `🛡 Shield`, `🔱 Spearman`, `🏹 Archer`, `🪖 Heavy`.
- **Heroes (Emas)**: `⭐ Knight`, `🔮 Mage`, `🎯 H.Archer`, `✨ Priest`.

---

## 6. Perilaku Battle Log & Responsive Mobile
- **Battle Log**: Dihapus dari tampilan permanen layar utama; diakses sesuai permintaan lewat tombol `[📜 VIEW BATTLE LOG]` di halaman Battle yang membuka `BattleLogModal` (tertutup secara default, ditutup via `[X]`). Log lengkap tetap tersedia di `⚙ DEBUG`.
- **Mobile Landscape Prototype**: Seluruh tombol sidebar, aksi utama, kontrol battle, dan modal memiliki ukuran sentuh minimum `>= 44x44` px.

---

## 7. Apa yang Sengaja TIDAK Diimplementasikan
- Tidak ada fitur konten baru Phase 8 (enemy baru, hero baru, resep crafting baru, story/mission/research/world map).
- Tidak ada aset pixel art final, shader, animasi tempur final, VFX/SFX, atau tema UI final (tetap Phase 9).
- Tidak ada sistem Save/Load baru (tetap Phase 10).
- Tidak ada rewrite `CombatEngine`, `ResourceLedger`, `EconomyManager`, `MerchantModel`, atau `ProgressionRules`.

---

## 8. Verifikasi Pengujian & Checklist Playtest

- **Wireframe UI Suite** (`tests/test_prototype_wireframe_ui.gd`): **40 / 40 PASS** (Group A–L, termasuk simulasi alur end-to-end 39 langkah).
- **Full Regression Suite**: **32 / 32 suites PASS**, **1.387 unit & integration tests PASS, 0 FAILED, 0 SKIPPED**.
- **Prototype Scene Smoke Playtest** (`tests/test_playtest_smoke.gd`): **ALL PASS, 0 ERRORS**.
- **Manual Developer Visual Playtest**: Menunggu inspeksi visual langsung di Godot Editor oleh developer sebagai gerbang penerimaan visual akhir.
