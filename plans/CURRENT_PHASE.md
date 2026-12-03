# Current Development Phase

## Phase 8E — IMPLEMENTED / PENDING MANUAL PLAYTEST
## Next Gate — 8F Content Balance & Verification

### Status Fase & Sub-Fase
- **Phase 0–5**: **COMPLETED / CLOSED**
- **Phase 6 — Tactical Battle & Battlefield Systems**: **COMPLETED / CLOSED**
- **Phase 7 — Economy & Progression**: **COMPLETED / CLOSED** (7A–7G VERIFIED)
- **Pre-Phase 8 Prototype UI & Refinement**: **ACCEPTED / FROZEN** (Commit `ed34d2a`)
- **Phase 8 — Content Implementation**: **IN PROGRESS**
  - **Sub-Phase 8A — Content Data Foundation**: **PASS** (Commit `f2f25ad`, 21/21 tests PASS).
  - **Sub-Phase 8B — Enemy & Boss Content**: **PASS** (Commit `aebc560`, 24/24 Phase 8B tests PASS + Manual Playtest PASS).
  - **Sub-Phase 8C — Hero Content**: **PASS** (Commit `c6ea339`, 6 Hero final: `hero.aldric`, `hero.kael`, `hero.lyra`, `hero.elyndra`, `hero.seraphine`, `hero.riven`; default runtime recruitment Phase 8C tanpa `recruit_knight`; authoritative hero equipment restrictions termasuk Lyra/Riven Archer; 28/28 Phase 8C tests PASS + Manual Playtest PASS).
  - **Sub-Phase 8D — Wave & Hidden Stage System**: **PASS** (Commit `161f3dc`, default gameplay flow terhubung penuh ke Phase 8D Wave Runtime; Threat Budget `ceil(wave / 5) * 200`; 29/29 Phase 8D tests PASS + Manual Playtest PASS).
  - **Sub-Phase 8E — Content Integration**: **IMPLEMENTED / PENDING MANUAL PLAYTEST** (Enemy `DEF`/`MDEF` mitigation termasuk Orc Berserker/Crystal Golem/Dullahan Skeleton Aura, Bloodwing Bat proportional & Wall Blood Drain, `ResourceLedger` classified Monster Cores + per-ID Monster Materials atomic settlement, auto-resolve reward parity, dynamic Phase 8 Focus Target tanpa legacy tokens, Battle Header / Wave Preview / Battle Result classified loot + precomputed tactical gear loss, Hero content stats flow sambil menjaga legacy starter compatibility, dan single `_ensure_content_registry()` lazy init; 24/24 Phase 8E tests PASS, 0 LEAKS; Full Regression 39/39 suites / 1.568 tests PASS; Smoke Playtest ALL PASS — belum dinyatakan PASS sebelum Manual Playtest).
  - **Sub-Phase 8F — Content Balance & Verification**: **NEXT GATE (LOCKED — MENUNGGU MANUAL PLAYTEST 8E)**
- **Phase 9 — Visual / UI / Pixel Art Integration**: **LOCKED**
- **Phase 10 — Save/Load, Mobile Optimization & Polish**: **LOCKED**

Dokumen arsitektur & detail Phase 8A–8E tersedia di [plans/PHASE_8.md](file:///d:/fortress_game/plans/PHASE_8.md).

---

### Batasan & Aturan Saat Ini

> [!IMPORTANT]
> **Phase 8E — IMPLEMENTED / PENDING MANUAL PLAYTEST (BELUM PASS).**
> **Next Gate — 8F Content Balance & Verification.**
> **HARD STOP**: Jangan melanjutkan otomatis ke **Phase 8F** atau **Phase 9** sebelum Manual Playtest 8E disetujui secara eksplisit.
> **Phase 1–7 (`COMPLETED / CLOSED`), Prototype UI (`ACCEPTED / FROZEN`), dan Phase 8A–8D (`PASS`) tetap terjaga tanpa regresi.**
