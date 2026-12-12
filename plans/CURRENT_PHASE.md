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
  - **Phase 9A — Visual Foundation & Asset Audit**: **APPROVED** ([plans/PHASE_9A_VISUAL_FOUNDATION.md](file:///d:/fortress_game/plans/PHASE_9A_VISUAL_FOUNDATION.md), [plans/PHASE_9_ASSET_INVENTORY.md](file:///d:/fortress_game/plans/PHASE_9_ASSET_INVENTORY.md); keputusan FINAL: Modern Pixel Art, **Camera B — Vertical-Centered Isometric** [Northern Approach atas-tengah, Wall bawah-tengah], menjaga Wall-only HP + 6 zona pertahanan + 3 lane NORTH → SOUTH, produksi aset 100% manual oleh developer).
  - **Phase 9B — Visual Layout & Technical Validation**: **IN PROGRESS / WAITING FOR DEVELOPER REVIEW** ([plans/PHASE_9B_VISUAL_LAYOUT.md](file:///d:/fortress_game/plans/PHASE_9B_VISUAL_LAYOUT.md); validasi analitis layout Camera B, framing `1152×648`/`1280×720`/`1560×720`/`1600×720`, 6 skenario kepadatan unit + audit containment `32×32`/`48×48` & oklusi Hero–Soldier, keputusan arsitektur **Setiap Monster = Entitas Individual** [audit `EnemyGroup` agregat saat ini vs target `MonsterEntity` individual, strategi optimasi visual tanpa *visual grouping*, rencana profiling `100/300/500/1.000` + Wave 99/100 pada RAM 4 GB/Android, serta *Individual Monster Architecture Migration Plan* §12.6 — **M1**: `Implemented: YES` / `Automated Tests Passed: YES (36/36)` / `Runtime Verified: NO` / `Developer Approved: NO`; **M2**: `Implemented: YES` / `Automated Tests Passed: YES (12/12)` / `Runtime Verified: NO (Standalone)` / `Developer Approved: NO`; **M3–M5**: `NOT STARTED`], spesifikasi 4 ruang koordinat & sub-slot, dan persiapan integrasi teknis; tanpa perubahan gameplay/scene/konfigurasi/aset — menunggu review & persetujuan eksplisit developer).
  - **Phase 9C dan seterusnya**: **LOCKED / NOT STARTED**
- **Phase 10 — Save/Load, Mobile Optimization & Polish**: **LOCKED**

Dokumen arsitektur, hasil verifikasi 8A–8F, serta daftar *Balance Candidates — Future* tersedia di [plans/PHASE_8.md](file:///d:/fortress_game/plans/PHASE_8.md).

---

### Batasan & Aturan Saat Ini

> [!IMPORTANT]
> **Phase 1–8: `COMPLETED / CLOSED` (Phase 8A–8F ALL `PASS`).**
> **Phase 9A: `APPROVED` | Phase 9B: `IN PROGRESS` (Planning & Layout Validation Only) | Phase 9C+: `LOCKED / NOT STARTED` | Phase 10: `LOCKED`.**
> **HARD STOP**: Jangan memulai **Phase 9C**, membuat aset/placeholder visual, membuat scene visual final, atau mengubah `project.godot` / kode gameplay sebelum hasil **Phase 9B** ditinjau dan disetujui secara eksplisit oleh developer.
> **Seluruh kontrak Phase 1–8 (`COMPLETED / CLOSED`) dan Prototype UI (`ACCEPTED / FROZEN`) terjaga tanpa regresi.**
