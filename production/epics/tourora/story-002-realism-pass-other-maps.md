# Story 002: Realism pass on the other three maps

> **Epic**: Tourora
> **Status**: Ready
> **Layer**: Presentation
> **Type**: Visual/Feel
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: not started

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief build order step 2 (realism passes on the other maps)

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (`docs/engine-reference/godot/VERSION.md`, 4.7 timeline row)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal)

**Control Manifest Rules (this layer)**:
N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief: a map works when exploring it feels like being in the real location.*

- [ ] The order of the three maps (Lighthouse Point, Babusar Top, Bistro) is chosen by the author and written here when the story starts (INTENT UNKNOWN in the brief)
- [ ] Story 001's grass, sky and audio improvements are applied to each map where they fit
- [ ] Each map is checked against real photos of its location (`Reference/BabusarTop/` exists; add references for the others)
- [ ] 60 fps holds at the default view on each map on the developer's machine
- [ ] One day and one night screenshot per map are saved in `production/qa/evidence/`, with the author's sign-off

---

## Implementation Notes

- Reuse what Story 001 builds. Do not fork the shaders per map.
- Map scenes: `Scenes/lighthouse_point.tscn`, `Scenes/babusar_top.tscn`, `Scenes/bistro.tscn`.

---

## Out of Scope

*Handled by neighbouring stories — do not implement here:*

- Story 001: the Deosai realism pass
- Story 003: bug fixes

---

## Files

- `Scenes/lighthouse_point.tscn`
- `Scenes/babusar_top.tscn`
- `Scenes/bistro.tscn`
- Shared shaders and scripts changed by Story 001

---

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above.*

---

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**:
- Visual/Feel: a retained screenshot in `production/qa/evidence/` + sign-off in `production/qa/evidence/other-maps-realism-evidence.md`

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `production/epics/tourora/story-001-deosai-realism-pass.md`
- Unlocks: None
