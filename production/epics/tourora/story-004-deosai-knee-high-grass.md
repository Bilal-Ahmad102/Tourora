# Story 004: Deosai knee-high grass to the horizon

> **Epic**: Tourora
> **Status**: In Progress
> **Layer**: Presentation
> **Type**: Visual/Feel
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-11-08

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief build order step 1 (Deosai realism). Design: `design/quick-specs/deosai-knee-high-grass-2026-11-07.md`

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (`docs/engine-reference/godot/VERSION.md`, 4.7 timeline row)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal)

**Control Manifest Rules (this layer)**:
N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the quick spec, scoped to this story:*

- [ ] Grass reaches the player's knees at the default spawn view (screenshot)
- [ ] Real blades are visible to about 70 m, with no hard edge or pop when walking or flying
- [ ] The plain reads as grass to the horizon, with no visible line where the blades end (screenshots from 2 m and from 20 m up)
- [ ] Gusts visibly travel across the far plain and match the near blades' gusts (playtest)
- [ ] At least 60 fps at the default view, and the worst frame is under 33 ms while flying fast (`tools/capture/capture.gd`, `tools/capture/move_check.gd`)
- [ ] Sunny sways gently, and storm bends hard but blades stay visible
- [ ] Babusar Top renders unchanged (before/after within render noise), and Deosai's paths, river banks and lake shore still show
- [ ] Retained screenshots and fps numbers are saved in `production/qa/evidence/story-004-deosai-knee-high-grass/`, with the author's sign-off

---

## Implementation Notes

- Values and rules are in the quick spec's New Rules / Values table. Final numbers are tuned against screenshots.
- Near blades come from `Scripts/babusar/grass_field.gd`. New settings must default to the old behaviour so other maps are unchanged.
- The far layer is a new terrain-shader setting (default off), driven by the same gust settings as the blades.
- Check `docs/engine-reference/godot/` before using any 4.5+ rendering API.

---

## Out of Scope

*Handled by neighbouring stories — do not implement here:*

- Story 001: the rest of the Deosai realism pass (water audio, sign-off)
- Story 002: the other three maps
- Story 003: bug fixes

---

## Files

- `Scripts/babusar/grass_field.gd` — far_meshes, far_density_scale, near_full_radius, sync_terrain_wind: two-layer patches (defaults keep the old single layer)
- `Materials/babusar_terrain.gdshader` — far_grass group: wind-rippled grass colour past the blades (off by default)
- `Scenes/deosai.tscn` — knee-high grass_clump, new grass_clump_far, Grass radius 70, far layer on, far colours tuned, fade 55/70, bend_scale 0.5

---

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above.*

---

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**:
- Visual/Feel: a retained screenshot in `production/qa/evidence/story-004-deosai-knee-high-grass/` + sign-off in `production/qa/evidence/story-004-deosai-knee-high-evidence.md`

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `production/epics/tourora/story-001-deosai-realism-pass.md`
- Unlocks: None
