# Current Development Phase

## Phase 8C — IMPLEMENTED
## Next Gate — 8E Content Integration

### Status Fase & Sub-Fase
- **Phase 0–5**: **COMPLETED / CLOSED**
- **Phase 6 — Tactical Battle & Battlefield Systems**: **COMPLETED / CLOSED**
- **Phase 7 — Economy & Progression**: **COMPLETED / CLOSED** (7A–7G VERIFIED)
- **Pre-Phase 8 Prototype UI & Refinement**: **ACCEPTED / FROZEN** (Commit `ed34d2a`)
- **Phase 8 — Content Implementation**: **IN PROGRESS**
  - **Sub-Phase 8A — Content Data Foundation**: **PASS** (Commit `f2f25ad`, 21/21 tests PASS).
  - **Sub-Phase 8B — Enemy & Boss Content**: **PASS** (Commit `aebc560`, 24/24 Phase 8B tests PASS + Manual Playtest PASS).
  - **Sub-Phase 8C — Hero Content**: **IMPLEMENTED (PENDING MANUAL PLAYTEST)** (6 Hero final: `hero.aldric`, `hero.kael`, `hero.lyra`, `hero.elyndra`, `hero.seraphine`, `hero.riven`; default runtime recruitment kini menghasilkan hero konten Phase 8C dari `ContentRegistry`/`Phase8CHeroCatalog` sehingga `recruit_knight` tidak lagi menjadi hasil rekrutmen normal; hero equipment restrictions ditegakkan secara otoritatif pada domain/API layer termasuk pembatasan Archer Lyra & Riven; 28/28 Phase 8C tests PASS, 0 LEAKS; Full Regression 38/38 suites / 1.544 tests PASS; Smoke Playtest ALL PASS — manual playtest tetap wajib sebelum dinyatakan PASS).
  - **Sub-Phase 8D — Wave & Hidden Stage System**: **IMPLEMENTED / PENDING MANUAL PLAYTEST** (Default gameplay flow `next_day`, `inspect_wave`, `get_next_wave_intel`, `start_battle(true)`, `init_battlefield`, `execute_battle`, Benteng Preview & Debug Telemetry terhubung penuh ke Phase 8D Wave Runtime sebagai single source of truth; Threat Budget `ceil(wave / 5) * 200`; 29/29 Phase 8D tests PASS — behavior tidak diubah oleh 8C).
  - **Sub-Phase 8E — Content Integration**: **NEXT GATE (LOCKED — MENUNGGU AUDIT & PLAYTEST 8C)**
  - **Sub-Phase 8F — Content Balance & Verification**: **LOCKED**
- **Phase 9 — Visual / UI / Pixel Art Integration**: **LOCKED**
- **Phase 10 — Save/Load, Mobile Optimization & Polish**: **LOCKED**

Dokumen arsitektur & detail Phase 8A–8D tersedia di [plans/PHASE_8.md](file:///d:/fortress_game/plans/PHASE_8.md).

---

### Batasan & Aturan Saat Ini

> [!IMPORTANT]
> **Phase 8C — IMPLEMENTED (BELUM PASS — MENUNGGU GITHUB AUDIT & MANUAL PLAYTEST).**
> **Next Gate — 8E Content Integration.**
> **HARD STOP**: Jangan melanjutkan otomatis ke **Phase 8E** atau **Phase 8F** sebelum GitHub Audit & Manual Playtest 8C disetujui secara eksplisit.
> **Phase 1–7 (`COMPLETED / CLOSED`), Prototype UI (`ACCEPTED / FROZEN`), dan Phase 8D behavior tetap terjaga tanpa regresi.**
