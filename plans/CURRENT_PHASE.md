# Current Development Phase

## Phase 9B — Visual Layout & Technical Validation (IN PROGRESS / WAITING FOR DEVELOPER REVIEW)
## Next Gate — Phase 9C+ (LOCKED / NOT STARTED)

### Status Fase & Sub-Fase
- **Phase 0–5**: **COMPLETED / CLOSED**
- **Phase 6 — Tactical Battle & Battlefield Systems**: **COMPLETED / CLOSED**
- **Phase 7 — Economy & Progression**: **COMPLETED / CLOSED** (7A–7G VERIFIED)
- **Pre-Phase 8 Prototype UI & Refinement**: **ACCEPTED / FROZEN** (Commit `ed34d2a`)
- **Phase 8 — Content Implementation**: **COMPLETED / CLOSED** (150/150 dedicated Phase 8 tests PASS; Full Regression 40/40 suites / 1.592 tests PASS, 0 LEAKS; Smoke Playtest ALL PASS)
  - **Sub-Phase 8A — Content Data Foundation**: **PASS** (Commit `f2f25ad`, 21/21 tests PASS).
  - **Sub-Phase 8B — Enemy & Boss Content**: **PASS** (Commit `aebc560`, 24/24 Phase 8B tests PASS + Manual Playtest PASS).
  - **Sub-Phase 8C — Hero Content**: **PASS** (Commit `c6ea339`, 6 Hero final: `hero.aldric`, `hero.kael`, `hero.lyra`, `hero.elyndra`, `hero.seraphine`, `hero.riven`; default runtime recruitment Phase 8C tanpa `recruit_knight`; authoritative hero equipment restrictions termasuk Lyra/Riven Archer; 28/28 Phase 8C tests PASS + Manual Playtest PASS).
  - **Sub-Phase 8D — Wave & Hidden Stage System**: **PASS** (Commit `161f3dc`, default gameplay flow terhubung penuh ke Phase 8D Wave Runtime; Threat Budget `ceil(wave / 5) * 200`; 29/29 Phase 8D tests PASS + Manual Playtest PASS).
  - **Sub-Phase 8E — Content Integration**: **PASS** (Commit `33a3d92`, Enemy `DEF`/`MDEF` mitigation, Bloodwing Bat proportional & Wall Blood Drain, `ResourceLedger` classified Monster Cores + per-ID Monster Materials atomic settlement, auto-resolve reward parity, dynamic Phase 8 Focus Target, Battle Header / Wave Preview / Battle Result metadata + precomputed tactical gear loss, Hero content stats flow, single `_ensure_content_registry()` lazy init; 24/24 Phase 8E tests PASS + Manual Playtest PASS).
  - **Sub-Phase 8F — Content Balance & Verification**: **PASS** (Audit menyeluruh 8A–8E dengan 0 bug kontrak nyata, `KEEP CURRENT BALANCE` + dokumentasi `BALANCE CANDIDATES — FUTURE`, verifikasi 100-wave deterministik & full `ContentRegistry` validation; 24/24 Phase 8F tests PASS; Full Regression 40/40 suites / 1.592 tests PASS; Smoke Playtest ALL PASS).
- **Phase 9 — Visual / UI / Pixel Art Integration**: **IN PROGRESS (Planning & Validation Only)**
  - **Phase 9A — Visual Foundation & Asset Audit**: **APPROVED** ([PHASE_9A_VISUAL_FOUNDATION.md](PHASE_9A_VISUAL_FOUNDATION.md), [PHASE_9_ASSET_INVENTORY.md](PHASE_9_ASSET_INVENTORY.md); keputusan FINAL: Modern Pixel Art, **Camera B — Vertical-Centered Isometric** [Northern Approach atas-tengah, Wall bawah-tengah], menjaga Wall-only HP + 6 zona pertahanan + 3 lane NORTH → SOUTH, produksi aset 100% manual oleh developer).
  - **Phase 9B — Visual Layout & Technical Validation**: **IN PROGRESS / WAITING FOR DEVELOPER REVIEW** ([PHASE_9B_VISUAL_LAYOUT.md](PHASE_9B_VISUAL_LAYOUT.md); validasi analitis layout Camera B, framing `1152×648`/`1280×720`/`1560×720`/`1600×720`, 6 skenario kepadatan unit + audit containment `32×32`/`48×48` & oklusi Hero–Soldier, keputusan arsitektur **Setiap Monster = Entitas Individual**, **Overflow Damage LOCKED: Option A — Excess Damage Discarded** (termasuk `EnemyGroupEntityAdapter`), serta **Wall-only Defense HP** dengan overkill damage dibatasi sisa HP Wall tanpa Gate/Fortress HP terpisah; *Individual Monster Architecture Migration Plan* §12.6–§12.7 — **M1**: `Implemented: YES` / `36/36 PASS` / `Runtime Verified: YES (Desktop Headless)` / `Developer Approved: YES` (`dfce87e`); **M2**: `Implemented: YES (Gate 1 Hardened)` / `15/15 PASS` / `Runtime Verified: YES (Desktop Headless)` / `Developer Approved: YES` (`dfce87e`); **M3**: `Implemented: YES` / `38/38 PASS` + Full Regression `43` unit/integration suites / `1.681` verified tests + Smoke ALL PASS (`0 FAILED`, `0 LEAKS`; rekonsiliasi dari laporan historis `1.701` akibat `+20` overcount di `16d0470`) / `Runtime Verified: YES (Desktop Headless)` / `Developer Approved: YES` (`dfce87e`); **M4A**: `CLOSED / Developer Approved: YES` (`9627e4f` — individual `MonsterEntity` detached snapshot, max `512` displayed records, full-population simulation & exact `entity_id` targeting, 6 tactical zones `FRONT-L/C/R` + `REAR-L/C/R` dengan `OUTER_FIELD` terpisah, Wall-only defense HP tanpa kartu `GATE`/`FORTRESS`, hidden-tab refresh gating; `20/20` M4A PASS; `44` unit/integration suites / `1.701` tests + `1` Smoke Playtest = `45/45` scripts ALL PASS, `0 FAILED`; Manual Godot Verification: **PASS**); **Movement & Pathfinding Architecture** ([PHASE_9B_MOVEMENT_ARCHITECTURE.md](PHASE_9B_MOVEMENT_ARCHITECTURE.md)): **DECISIONS APPROVED (15 DECEMBER 2026)** — Free 2D Continuous Movement (`36 × 28 WU`, `10 Hz`), Spawn Position Option A (`y = 0.5–4.0 WU`, regular & delayed Boss), Whole-Wall Multi-Cell Navigation Goal Option A (Ground & Air terpisah, implementasi MV2, 1 Wall HP tunggal), Physical Monster Collision Option B (`APPROVED` requirement; collision algorithm & CCD, radius, extreme-density policy, collision domain, MV1/MV2 implementation stage, & Wall compression engagement depth `PENDING DEVELOPER APPROVAL` — §7.4–§7.5 & §17.1.A C1–C6), Retreat **R4** (`State-Based Retreat Exclusion + retreat_epoch`), Tie-Break Player > Wall (`0.05 WU`), Urutan Resmi **S1** (`MV1 → MV2 → MV3 → MV4 → M4B/MV5 → M4C → M5 → MV6`); **MV1**: `SPECIFICATION ONLY / PENDING DEVELOPER APPROVAL` *(diaudit & diperkuat: dual-clock `10 Hz` / `1 Hz` parity, `10:1` combat cadence bridge, `arrival_delay_ticks` getter/setter sync, anchor `PartyModel`/`DeploymentComposition`, 11 test spec MV1, independen dari collision `C1–C6` bila `C5 = MV2`)*; **MV2–MV6 / M4B–M5**: `NOT STARTED`; tanpa aset/scene visual final atau perubahan `project.godot`).
  - **Phase 9C dan seterusnya**: **LOCKED / NOT STARTED**
- **Phase 10 — Save/Load, Mobile Optimization & Polish**: **LOCKED**

Dokumen arsitektur, hasil verifikasi 8A–8F, serta daftar *Balance Candidates — Future* tersedia di [PHASE_8.md](PHASE_8.md).

---

### Batasan & Aturan Saat Ini

> [!IMPORTANT]
> **Phase 1–8: `COMPLETED / CLOSED` (Phase 8A–8F ALL `PASS`).**
> **Phase 9A: `APPROVED` | Phase 9B: `IN PROGRESS` (Planning & Layout Validation Only) | Phase 9C+: `LOCKED / NOT STARTED` | Phase 10: `LOCKED`.**
> **HARD STOP**: Jangan memulai **Phase 9C**, membuat aset/placeholder visual, membuat scene visual final, atau mengubah `project.godot` / kode gameplay sebelum hasil **Phase 9B** ditinjau dan disetujui secara eksplisit oleh developer.
> **Seluruh kontrak Phase 1–8 (`COMPLETED / CLOSED`) dan Prototype UI (`ACCEPTED / FROZEN`) terjaga tanpa regresi.**
