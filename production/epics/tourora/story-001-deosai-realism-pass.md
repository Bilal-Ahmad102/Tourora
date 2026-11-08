# Story 001: Deosai realism pass

> **Epic**: Tourora
> **Status**: In Progress
> **Layer**: Presentation
> **Type**: Visual/Feel
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-11-07

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief build order step 1 (Deosai first)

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

- [ ] Deosai reference photos are added under `Reference/Deosai/` and used as the comparison bar (none exist yet)
- [ ] Terrain and ground: shape, textures and rock placement match the references from walking height
- [ ] Grass quality: blade density, colour and detail hold up at close range and in the distance
- [ ] Grass sway: grass bends and ripples with wind strength, and the sway follows the weather preset
- [ ] Sky and lighting: clouds, sun and fog read as a high-altitude plateau at sunrise, noon, sunset and night
- [ ] Water and vegetation: the lake and streams look like water, and the flowers and plants look natural
- [ ] Audio: wind, birds, water and ambient sound match the place and change with weather and time of day
- [ ] Frame rate stays at or above 60 fps on the developer's machine at the default view
- [ ] Retained screenshots (day, dusk, storm) are saved in `production/qa/evidence/`, with the author's sign-off

---

## Implementation Notes

- Existing pieces in `Scenes/deosai.tscn`: Sky3D, `WeatherManager`, `Terrain`, `Grass`, `Rocks`, `Lake`, `SnowCover`, `AmbientAudio`.
- Grass sway is driven by the weather presets (`grass_bend`, `gust_speed`, `flutter` in `Scripts/weather_manager.gd`) and `Materials/grass.gdshader`.
- Check `docs/engine-reference/godot/` before using any 4.5+ rendering API.

---

## Out of Scope

*Handled by neighbouring stories — do not implement here:*

- Story 002: realism on Lighthouse Point, Babusar Top and Bistro
- Story 003: bug fixes

---

## Files

- `Materials/grass.gdshader` — new uniforms bend_scale, root_ao, wet_color, wet_green (defaults keep other maps unchanged)
- `Materials/babusar_terrain.gdshader` — new uniforms wet_tint, wet_reach, bank_reach, bank_min_height, cobble_tile, wet_darken, stream_clarity, stream_ripple_*, stream_width (all off by default)
- `Scripts/babusar/grass_field.gd` — wet_reach export, per-plant water closeness as MultiMesh custom data
- `Scenes/deosai.tscn` — Deosai-only values: grass, ground, lake, sky, sun, stars, fog
- `tools/capture/capture.gd` — new dev-only capture tool (not game code)
- `Reference/Deosai/` — 11 reference photos and CREDITS.txt
- `Scripts/ambient_audio.gd` — running-water layer near streams, softer at the lake (off without a terrain)
- `Assets/Audio/stream.ogg` — CC0 mountain stream loop, credited in `Assets/Audio/CREDITS.txt`
- `tools/capture/audio_check.gd` — measures the water layer at a stream, the lake shore and the plain

---

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above.*

---

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**:
- Visual/Feel: a retained screenshot in `production/qa/evidence/` + sign-off in `production/qa/evidence/deosai-realism-evidence.md`

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: None
- Unlocks: `production/epics/tourora/story-002-realism-pass-other-maps.md`
