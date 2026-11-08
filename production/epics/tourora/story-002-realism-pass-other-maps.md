# Story 002: Realism pass on the other three maps

> **Epic**: Tourora
> **Status**: In Progress
> **Layer**: Presentation
> **Type**: Visual/Feel
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-11-08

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

- [x] The order of the three maps is chosen by the author: 1. Babusar Top, 2. Lighthouse Point, 3. Bistro (chosen 2026-11-08)
- [x] Story 001's grass, sky and audio improvements are applied to each map where they fit (sky on all three; far grass and streams on Babusar; city sound on Bistro)
- [x] Each map is checked against real photos of its location (`Reference/BabusarTop/`, `Reference/LighthousePoint/`, `Reference/Bistro/` as Paris stand-in)
- [x] 60 fps holds at the default view on each map on the developer's machine (Babusar 72, Lighthouse 144, Bistro 77, measured with the GPU throttled)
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

- `Scenes/babusar_top.tscn` — sky, green valley meadow, darker shale, stream banks (scene values)
- `Scenes/lighthouse_point.tscn` — open lawn, plants and trees removed, concrete walk, sky, spawn facing the lighthouse
- `Scenes/bistro.tscn` — warmer daylight, sky, city sound layers
- `Scripts/ambient_audio.gd` — optional city_day / city_night layers (off unless set)
- `Assets/Bistro/Materials/Stone/Brick_Large_Beige.tres`, `Concrete_Smooth.tres` — cream tint (gitignored, local only)
- `Reference/LighthousePoint/`, `Reference/Bistro/` — reference photos with credits
- `tools/capture/audio_check.gd` — now prints every active layer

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
