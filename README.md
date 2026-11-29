# Fortress Game

Sebuah game bergenre **Pixel-Art Fantasy Fortress Management / Strategy Simulation** yang dirancang untuk platform mobile Android dengan prinsip arsitektur yang bersih, modular, dan performan.

---

## 📌 Ringkasan Proyek

- **Nama Proyek**: Fortress Game (`fortress_game`)
- **Genre**: Pixel-Art Fantasy Fortress Management / Strategy Simulation
- **Engine**: Godot Engine (Godot 4)
- **Target Platform**: Mobile Android (*PC digunakan sebagai development/testing environment*)
- **Development Environment**: VS Code, Antigravity AI, Godot Editor, Git + GitHub
- **Repository**: [https://github.com/AchmadKing/fortress_game.git](https://github.com/AchmadKing/fortress_game.git)

---

## ⚙️ Development Principle

> **"Setup first. Development later."**

Tujuan tahap ini adalah membuat proyek mudah dikembangkan, mudah dipahami AI, mudah dipelihara, dan memiliki urutan pekerjaan yang terstruktur secara jelas.

---

## 🚦 Status Pengembangan

- **Fase Selesai**:
  - `Phase 0 — Workspace & Development Environment Setup`: **COMPLETED**
  - `Phase 1 — Core Game Architecture`: **COMPLETED / APPROVED**
  - `Phase 2 — Mathematical / Systems Prototype`: **COMPLETED**
  - `Phase 3 — Gameplay Prototype`: **COMPLETED**
  - `Phase 4 — Hero System`: **COMPLETED / CLOSED**
  - `Phase 5 — Fortress & Management Systems`: **COMPLETED / CLOSED**
  - `Phase 6 — Tactical Battle & Battlefield Systems`: **COMPLETED / CLOSED**
    - 7 zona kanonikal medan laga (`OUTER_FIELD` s/d `FORTRESS`).
    - Simulasi battle deterministik berbasis tick clock & kontrol tempo (Pause, Speed 1x/2x/4x, Step Tick, Instant Resolve).
    - Formasi taktis (`BALANCED`, `DEFENSIVE`, `AGGRESSIVE`), partisipasi eksklusif Party 1, dan mekanika aura kepemimpinan & chemistry.
    - Eksekusi 7 perintah komandan (`ADVANCE`, `MOVE`, `HOLD_POSITION`, `RETREAT`, `PROTECT`, `FOCUS_TARGET`, `FOLLOW`).
    - *Damage routing* struktural (Tembok $\rightarrow$ Gerbang $\rightarrow$ Benteng Utama) dan resolusi korban serdadu & pahlawan (*permadeath*).
    - Tactical Battle UI terintegrasi (`PrototypeDebugView`) dengan validasi interaktif dan telemetri real-time.
- **Fase Aktif (In Progress)**:
  - `Phase 7 — Economy & Progression`: **IN PROGRESS**
    - `Sub-Phase 7A — Resource Authority & Economy Domain Model`: **COMPLETED / VERIFIED** (27/27 tests PASS).
      - Single Source of Truth otoritas sumber daya benteng (`ResourceLedger`).
      - 5 Sumber Daya Kanonikal: Gold (kas awal 150), Monster Core, Monster Material, Basic Material, Rare Material.
      - Transaksi atomik multi-resource dengan *strict rollback* saat saldo tidak mencukupi.
      - Penegakan kunci transaksi saat `GAME_OVER` (*freeze* mutlak).
      - Sinkronisasi nol desinkronisasi antara `GameCoordinator`, `EconomyManager`, dan `GameStateSnapshot`.
    - `Sub-Phase 7B — Battle Reward Settlement & Loot Engine`: **COMPLETED / VERIFIED** (35/35 tests PASS).
      - Kontrak `BattleResult` deterministik (Gold kanonikal $\text{floor}(B \times 1.30)$, Monster Core provisi, Monster Material provisi).
      - Settlement atomik multi-resource ke `ResourceLedger` benteng saat status Victory.
      - Isolasi mutlak 0 jarahan saat Defeat dan pembekuan transaksi saat Game Over.
      - Proteksi eksekusi berulang (*duplicate settlement protection*) via tracking ID settlement unik.
      - Sinkronisasi telemetri HUD dan dialog hasil pertempuran pada `PrototypeDebugView`.
    - `Sub-Phase 7C — Expense Normalization & Dynamic Sinks`: **COMPLETED / VERIFIED** (38/38 tests PASS).
      - Normalisasi seluruh sink pengeluaran via Single Source of Truth `ResourceLedger`.
      - Pengeluaran berkala: upah warga sipil, upah serdadu, dan biaya reparasi fisik/perlengkapan pandai besi.
      - Pengeluaran hero: rekrutmen kanonikal 500 Gold dan ascension `current_star * 150` Gold.
      - Pengeluaran proyek konstruksi: 50 Gold dengan mekanisme refund otomatis saat dibatalkan.
      - Penanganan kas defisit tanpa saldo negatif/utang tak terhingga serta mitigasi moral dengan batas bawah aman $\ge 30$.
    - `Sub-Phase 7D — Merchant & Supply Depot System`: **COMPLETED / VERIFIED** (50/50 tests PASS).
      - Model domain murni `MerchantModel` dengan 4–6 slot inventaris terbatas untuk `BASIC_MATERIAL` dan `RARE_MATERIAL`.
      - Konfigurasi harga & rentang stok terpusat berstatus **PROVISIONAL / CONFIG CANDIDATE**.
      - Pembelian tunggal & bulk atomik melalui `GameController → GameCoordinator → MerchantModel → ResourceLedger` dengan strict rollback.
      - Penyegaran stok deterministik berbasis wave & seed tanpa real-time timer, terkunci saat `BATTLE` & `GAME_OVER`.
      - Isolasi snapshot deep-copy `merchant_data` dan integrasi panel debug `MERCHANT / SUPPLY DEPOT` di `PrototypeDebugView`.
    - `Sub-Phase 7E — Fortress & Hero Progression Economy`: **COMPLETED / VERIFIED** (55/55 tests PASS, termasuk koreksi cap diskon Blacksmith kanonikal 60%).
      - Otoritas aturan progresi murni `ProgressionRules` dengan konfigurasi biaya & kapasitas terpusat (**PROVISIONAL / CONFIG CANDIDATE**).
      - Upgrade atomik multi-resource 9 fasilitas benteng (Lv 1–5) via `ResourceLedger` dengan gerbang level `fortress_main` dan rollback penuh.
      - Kurva kapasitas deterministik (Soldier, Worker, Warehouse, Hero Roster, Housing), bonus stat Fortress/Wall/Gate, diskon Blacksmith (cap kanonikal 60%), dan efisiensi Training Facility.
      - Integrasi ascension pahlawan bintang tinggi (`3★→5★`) sambil mempertahankan formula Gold kanonikal `current_star * 150`.
      - Isolasi snapshot deep-copy `progression_data`, kunci state (`BATTLE`/`GAME_OVER`), dan referensi teknis `plans/PHASE_7E_PROGRESSION_IMPLEMENTATION.md`.
    - `Sub-Phase 7F — Economy & Merchant UX Integration`: **COMPLETED / VERIFIED** (50/50 tests PASS).
      - Treasury Card 5 resource kanonikal + deficit banner, Economy Summary kapasitas, dan Upkeep Telemetry read-only dari `EconomyManager`.
      - Merchant / Supply Depot UX dengan status slot eksplisit (`AVAILABLE`, `OUT OF STOCK`, `INSUFFICIENT GOLD`, `BATTLE LOCK`, `GAME OVER`, `INVALID STATE`), `BUY 1`, `BUY 3`, dan `[DEBUG] Refresh Stock`.
      - Building Progression & Hero Ascension preview biaya penuh, koreksi dinamis Training EXP yield, Blacksmith UX cap 60%, dan header kapasitas Warehouse.
      - State locks konsisten (`BATTLE`/`RESULT`/`GAME_OVER`) dan target sentuh mobile $\ge 44 \times 44$ px di seluruh kontrol `PrototypeDebugView`.
      - Referensi teknis `plans/PHASE_7F_ECONOMY_MERCHANT_UX.md`.
    - `Sub-Phase 7G — Full Economy Verification & Phase 7 Exit Gate`: **NEXT / LOCKED (PENDING APPROVAL)**
- **Fase Berikutnya (Locked)**:
  - `Phase 8 — Content Implementation`: **LOCKED**
  - `Phase 9 — Visual / UI / Pixel Art Integration`: **LOCKED**
  - `Phase 10 — Save/Load, Mobile Optimization & Polish`: **LOCKED**

> [!NOTE]
> **Catatan Visual Pertempuran (Phase 6/7 vs Phase 9):**
> Implementasi Phase 6 dan Phase 7 fokus pada simulasi logika taktis, otoritas perbendaharaan, pacing, dan visualisasi debug telemetry (`PrototypeDebugView`). Lapisan visual akhir (pixel-art sprite, animasi unit berjalan/menyerang, proyektil panah/sihir, particle VFX, dan audio) dirancang secara terpisah pada **Phase 9** dan akan diintegrasikan di atas fondasi simulasi ini tanpa merusak atau mengubah logika pertempuran kanonikal.

Rincian perencanaan dan aturan proyek dapat dilihat pada:
- [Roadmap Pengembangan](plans/ROADMAP.md)
- [Status Fase Aktif](plans/CURRENT_PHASE.md)
- [Rencana Arsitektur Phase 7 (Ekonomi & Progresi)](plans/PHASE_7_ECONOMY_PROGRESSION_PLAN.md)
- [Rencana Arsitektur Phase 6 (Tactical Battle)](plans/PHASE_6_TACTICAL_BATTLE_PLAN.md)
- [Aturan Kerja Pengembangan (AGENTS.md)](AGENTS.md)
- [Changelog Proyek](plans/CHANGELOG.md)

---

## 🚀 Rencana Fitur Utama (High-Level Future Concept)
- Sistem pertahanan benteng
- Manajemen sumber daya & fasilitas
- Mekanik strategi pertahanan gelombang musuh (*wave strategy*)

---

## 🛠️ Instalasi & Menjalankan
1. Clone repository:
   ```bash
   git clone https://github.com/AchmadKing/fortress_game.git
   ```
2. Buka folder proyek di **Godot Engine 4.x**.
3. Buka proyek di editor atau VS Code untuk development.
