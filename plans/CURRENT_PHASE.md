# Current Development Phase

## Phase 8 — Content Implementation: IN PROGRESS (Sub-Phase 8D IMPLEMENTED / PENDING MANUAL PLAYTEST)

### Status Fase & Sub-Fase
- **Phase 0–5**: **COMPLETED / CLOSED**
- **Phase 6 — Tactical Battle & Battlefield Systems**: **COMPLETED / CLOSED**
- **Phase 7 — Economy & Progression**: **COMPLETED / CLOSED** (7A–7G VERIFIED)
- **Pre-Phase 8 Prototype UI & Refinement**: **ACCEPTED / FROZEN** (Commit `ed34d2a`)
- **Phase 8 — Content Implementation**: **IN PROGRESS**
  - **Sub-Phase 8A — Content Data Foundation**: **PASS** (Commit `f2f25ad`, 21/21 tests PASS).
  - **Sub-Phase 8B — Enemy & Boss Content**: **PASS** (Commit `aebc560`, 24/24 Phase 8B tests PASS + Manual Playtest PASS).
  - **Sub-Phase 8C — Hero Content**: **LOCKED**
  - **Sub-Phase 8D — Wave & Hidden Stage System**: **IMPLEMENTED / PENDING MANUAL PLAYTEST** (Default gameplay flow `next_day`, `inspect_wave`, `get_next_wave_intel`, `start_battle(true)`, `init_battlefield`, `execute_battle`, Benteng Preview & Debug Telemetry terhubung penuh ke Phase 8D Wave Runtime sebagai single source of truth; Threat Budget `ceil(wave / 5) * 200`; 29/29 Phase 8D tests PASS; Full Regression 38/38 suites / 1.516 tests PASS; Smoke Playtest ALL PASS — belum dinyatakan PASS sebelum GitHub Audit & Manual Playtest ulang).
  - **Sub-Phase 8E — Content Integration**: **LOCKED**
  - **Sub-Phase 8F — Content Balance & Verification**: **LOCKED**
- **Phase 9 — Visual / UI / Pixel Art Integration**: **LOCKED**
- **Phase 10 — Save/Load, Mobile Optimization & Polish**: **LOCKED**

Dokumen arsitektur & detail Phase 8A–8D tersedia di [plans/PHASE_8.md](file:///d:/fortress_game/plans/PHASE_8.md).

---

### Batasan & Aturan Saat Ini

> [!IMPORTANT]
> **PHASE 8D — WAVE & HIDDEN STAGE SYSTEM: IMPLEMENTED / PENDING MANUAL PLAYTEST (BELUM PASS — MENUNGGU GITHUB AUDIT & MANUAL PLAYTEST ULANG).**
> **Threat Budget Formula Final**: `ceil(wave / 5) * 200` (Wave 1–5 = `200`, Wave 6–10 = `400`, ..., Wave 96–100 = `4000`; Boss di luar Threat Budget).
> **HARD STOP**: Jangan melanjutkan otomatis ke **Phase 8C**, **Phase 8E**, atau **Phase 8F** sebelum persetujuan eksplisit berikutnya.
> **Phase 1–7 (`COMPLETED / CLOSED`) dan Prototype UI (`ACCEPTED / FROZEN`) tetap terjaga tanpa regresi.**
