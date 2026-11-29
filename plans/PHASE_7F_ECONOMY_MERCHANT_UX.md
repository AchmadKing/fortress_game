# Phase 7F — Economy & Merchant UX Integration

## Ringkasan

Dokumen ini mendokumentasikan implementasi **Sub-Phase 7F — Economy & Merchant UX Integration** beserta **Targeted 7E Correction** pada proyek `fortress_game`.

Seluruh perubahan tetap mematuhi arsitektur kanonikal (**Extend, Don't Break**):
- **Single Source of Truth**: `ResourceLedger` untuk seluruh saldo sumber daya, `EconomyManager` untuk telemetri upah/defisit, `MerchantModel` untuk inventaris pedagang, dan `ProgressionRules` untuk biaya/kapasitas progresi.
- **Strict Layer Flow**: `PrototypeDebugView` → `GameController` → `GameCoordinator` → Domain/Simulation → `GameStateSnapshot` → Reactive UI Refresh (`state_changed`).
- **Zero Duplication**: Tidak ada duplicate economy manager, duplicate warehouse, duplicate merchant manager, atau kalkulasi ulang formula ekonomi di layer UI.
- **No Polling / No Real-Time Timers**: Nol `_process()` polling, nol timer real-time, dan tanpa pixel art / visual theme final (tetap Phase 9).

---

## 1. Targeted 7E Correction — Blacksmith Maximum Discount (60%)

Sebelum integrasi UX Phase 7F, dilakukan koreksi kompatibilitas Phase 7E pada `scripts/domain/model/progression_rules.gd`:
- Batas maksimum total diskon reparasi Blacksmith dikembalikan dari `0.75` (75%) ke batas kanonikal **60%** (`CANONICAL_BLACKSMITH_MAX_DISCOUNT = 0.60`, dengan alias kompatibilitas `PROVISIONAL_BLACKSMITH_TOTAL_DISCOUNT_CAP = 0.60`).
- Kombinasi `worker_discount` (`blacksmith_workers * 0.12`) + `level_bonus` (`0%` s/d `+20%`) tetap aktif dan secara deterministik dibatasi pada `<= 0.60`.
- Diverifikasi melalui uji khusus `test_g4_blacksmith_total_discount_clamped_at_canonical_60_percent` pada `tests/test_phase7e_progression_economy.gd` (**55/55 PASS**), membuktikan reparasi equipment Tier 5 tidak pernah turun di bawah biaya diskon 60% (`90 Gold`) dan seluruh kontrak Phase 7C terjaga.

---

## 2. Integrasi UX pada `PrototypeDebugView`

### A. Treasury Card & Deficit Banner
- Menampilkan seluruh 5 sumber daya kanonikal dari `GameStateSnapshot.resources_data`:
  - `Gold`
  - `Monster Core`
  - `Monster Material`
  - `Basic Material`
  - `Rare Material`
- Menampilkan banner peringatan khusus `[ECONOMIC DEFICIT] Unpaid Upkeep: X Gold` saat `snapshot.has_economic_deficit == true` dan otomatis tersembunyi saat saldo normal.
- Mempertahankan label telemetri `_lbl_treasury` demi kompatibilitas 100% dengan test suite fase sebelumnya.

### B. Economy Summary
- Membaca kapasitas operasional dari `snapshot.progression_data` dan `snapshot.population_data`:
  - `Population` (`total / housing_capacity`)
  - `Soldiers` (`current / soldier_capacity`)
  - `Workers` (`current / worker_capacity`)
  - `Heroes` (`living / hero_roster_capacity`)
  - `Warehouse` (`used / warehouse_capacity`)

### C. Upkeep / Wage Telemetry (Read-Only)
- `EconomyManager.get_upkeep_telemetry(population)` menyediakan breakdown read-only (`civilian_upkeep`, `soldier_upkeep`, `mercenary_upkeep`, `total_upkeep`, `paid_amount`, `unpaid_amount`, `has_deficit`, `status`) yang diteruskan oleh `GameCoordinator` ke `GameStateSnapshot.economy_data["upkeep_telemetry"]` dan didelegasikan via `GameController.get_upkeep_telemetry()`.
- `PrototypeDebugView` murni merender breakdown tersebut (`Civilian`, `Soldiers`, `Mercenaries`, `Total`, `Paid`, `Unpaid`, `Status: PAID` / `DEFICIT -X G`) tanpa menghitung ulang rumus gaji.

### D. Merchant / Supply Depot UX
- Merender 4–6 slot inventaris dari `snapshot.merchant_data`:
  - Nama material (`Basic Material` / `Rare Material`), `Stock: X / Y`, `Price: Z Gold`.
  - Tag status eksplisit per slot: `AVAILABLE`, `OUT OF STOCK`, `INSUFFICIENT GOLD`, `BATTLE LOCK`, `GAME OVER`, `INVALID STATE`.
  - Tombol `BUY 1` dan bulk `BUY 3` yang terhubung ke `GameController.purchase_merchant_item()` dengan tooltip alasan penonaktifan.
  - Tombol penyegaran debug berlabel eksplisit `[DEBUG] Refresh Stock` yang terhubung ke `GameController.refresh_merchant_stock()`.

### E. Building Progression UX
- Merender 9 fasilitas benteng dari `snapshot.buildings_data`:
  - `Level X / 5 -> Next Lv Y` atau `Level 5 / 5 [MAX]`.
  - Biaya lengkap `Gold + Basic Material + Rare Material` dan prasyarat `Req: Fortress Lv N`.
  - Status tombol `UPGRADE`, `[ LOCKED ]` (dengan tooltip alasan spesifik: `Need Fortress Level X`, `Insufficient Gold`, `Insufficient Basic Material`, `Insufficient Rare Material`, `Locked during Battle`, `Locked on Game Over`), atau `[ MAX ]`.

### F. Hero Ascension UX
- Panel detail pahlawan menampilkan preview kenaikan bintang (`LblHeroAscensionPreview`) dari `hero_data["ascension_preview"]`:
  - Transisi bintang (`★ -> ★★` s/d `★★★★ -> ★★★★★`) atau `[MAX POTENTIAL]`.
  - Biaya penuh termasuk material bintang tinggi (`450 Gold + 1 Rare Material` untuk `3★→4★`, `600 Gold + 2 Rare Material + 1 Monster Core` untuk `4★→5★`).
  - Status terkunci beserta alasan spesifik pada preview dan tombol `BtnAscendHero`.

### G. Hero Training UX Correction (Dynamic Yield)
- Menghilangkan angka statis `+40 EXP` pada tombol dan feedback latihan.
- Tombol `BtnTrainHero` dan banner umpan balik `[LATIHAN]` membaca `training_exp_yield` dinamis dari `snapshot.progression_data` / `controller.get_training_exp_yield()` (`+40 EXP` pada Lv 1 → `+50 EXP` Lv 2 → `+60 EXP` Lv 3 → `+80 EXP` Lv 5) serta menampilkan beban `+15 Fatigue`.

### H. Blacksmith UX
- Menampilkan ringkasan `LblBlacksmithSummary` dari `snapshot.progression_data`:
  - Level Blacksmith & jumlah pekerja, `Worker Discount`, `Building Bonus`, `Effective Discount`, dan `Maximum: 60%` (tidak pernah menampilkan 75%).
- Tombol reparasi perlengkapan membaca biaya dari `controller.get_equipment_repair_cost()` dan mematuhi lock `BATTLE` / `GAME_OVER` serta validasi Gold.

### I. Warehouse UX
- Menampilkan header kapasitas `Warehouse Capacity: X / Y` di atas tabel konservasi gudang bersama (`USBL | DMGD | HERO | REGD | TOTAL`) tanpa menambahkan hard-enforcement kapasitas diam-diam.

### J. State Locks & Mobile Touch Targets ($\ge 44 \times 44$ px)
- **State Locks**:
  - `PREPARATION`, `WAVE_PREVIEW`, `RECOVERY`: kontrol ekonomi & progresi diizinkan sesuai aturan masing-masing domain.
  - `BATTLE`, `RESULT`, `GAME_OVER`: seluruh kontrol mutasi ekonomi, pedagang, reparasi, rekrutmen, dan progresi dinonaktifkan dengan label/alasan eksplisit.
- **Mobile Touch Targets**:
  - Seluruh tombol interaktif baru & terkait (Merchant `BUY 1`, `BUY 3`, `[DEBUG] Refresh Stock`; Building `BtnUp_*`; Blacksmith `BtnRepairEq_*`; Structure repair `BtnRepFort`/`Wall`/`Gate`; Hero `BtnRecruitHero`, `BtnAscendHero`, `BtnTrainHero`, `BtnRestHero`) menegakkan `custom_minimum_size >= Vector2(44, 44)`.

### K. Structured Action Feedback
- Upgrade bangunan: `[UPGRADE SUCCESS] <id> Lv A -> Lv B (...)` / `[UPGRADE FAILED] <id>: <reason>`
- Transaksi merchant: `[PURCHASE SUCCESS] +<qty> <material> | -<gold> Gold` / `[PURCHASE FAILED] <reason>`
- Ascension pahlawan: `[ASCENSION] [ASCENSION SUCCESS] ...` / `[DITOLAK] [ASCENSION FAILED] ...` (memelihara kompatibilitas penuh Phase 4G)
- Latihan pahlawan: `[LATIHAN] ... (+<dynamic_exp> EXP, +15 Fatigue)`

---

## 3. Verifikasi & Cakupan Pengujian

Suite khusus `tests/test_phase7f_economy_merchant_ux.gd` memverifikasi **50 skenario** lintas Group A–K:
- **Group A (6 tests)**: Treasury Card (5 resource + deficit banner show/clear)
- **Group B (5 tests)**: Economy Summary (Population, Soldiers, Workers, Heroes, Warehouse)
- **Group C (4 tests)**: Upkeep Telemetry (`PAID`, `DEFICIT`, unpaid amount, konsistensi `EconomyManager`)
- **Group D (10 tests)**: Merchant UX (slots, price, stock/max, BUY 1, BUY 3, insufficient gold, out of stock, battle lock, game over lock, `[DEBUG]` refresh)
- **Group E (5 tests)**: Building Progression UX (level & cost, MAX level, Fortress req locked, upgrade success + feedback, failure specific reason)
- **Group F (5 tests)**: Hero Ascension UX (current/potential star, 1★→2★ Gold, 4★→5★ Gold+Rare+Core, insufficient material lock, ascension success & max potential lock)
- **Group G (3 tests)**: Hero Training UX (dynamic EXP Lv 1→3, fatigue & dynamic feedback, once-per-wave & battle locks)
- **Group H (3 tests)**: Blacksmith UX (effective discount & bonus, canonical 60% max never 75%, repair cost & locks)
- **Group I (3 tests)**: Mobile Touch Targets ($\ge 44 \times 44$ px pada seluruh kontrol ekonomi, merchant, progresi, repair, hero)
- **Group J (3 tests)**: State Locks (`PREPARATION`/`WAVE_PREVIEW`/`RECOVERY`, `BATTLE`/`RESULT`, `GAME_OVER`)
- **Group K (3 tests)**: Reactive Refresh & Warehouse Capacity Table

### Hasil Verifikasi Final
- **Phase 7F Suite**: **50/50 PASS**
- **Phase 7E Suite (+ 60% Blacksmith Cap Correction)**: **55/55 PASS**
- **Phase 7A / 7B / 7C / 7D**: **27/27**, **35/35**, **38/38**, **50/50 PASS**
- **Full Regression**: **30/30 suites PASS** (**1.232** unit/integration tests PASS)
- **Prototype Scene Smoke Playtest**: **ALL PASS, 0 ERRORS**
