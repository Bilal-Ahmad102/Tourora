# Quick Design Spec: Deosai knee-high grass to the horizon

**Type**: Addition
**System**: Grass (`Scripts/babusar/grass_field.gd`, `Materials/grass.gdshader`) and terrain (`Materials/babusar_terrain.gdshader`)
**GDD Reference**: `design/game-brief.md` (no GDD at `workflow: minimal`), plus `production/epics/tourora/story-001-deosai-realism-pass.md`
**Date**: 2026-11-07

## Change Summary

Deosai's grass grows from ankle height to knee height, stays dense around the player, and reads as grass all the way to the horizon. Real swaying blades are drawn out to 70 m. Past that, the terrain itself is painted as a wind-rippled grass surface that matches the blades. Deosai only.

## Motivation

The player should feel immersed in the meadow, wading through it rather than walking over a lawn. Grass currently ends at 30 m, and the plain beyond reads as bare ground. Knee height is a deliberate step past the reference photos (ankle height). The author chose it as a compromise between realism and immersion.

## Design Delta

Current state (Story 001, as built): blades 0.10–0.28 m tall, drawn to 28 m, fading out between 22 and 32 m. Past that there's terrain colour only.

This spec changes that to:

1. **Height:** blades 0.35–0.60 m, which reaches the player's knees (the Xbot model is about 1.8 m tall, knee about 0.5 m). Blades get 3 segments instead of 2 so taller blades bend smoothly.
2. **Near, 0–25 m:** full density, about 10.5 clumps per m² scaled by the terrain's grass cover, as now.
3. **Mid, 25–70 m:** clumps placed at a lower density (about one third), but each one wider, so coverage looks the same at distance. Blades fade out between 55 and 70 m.
4. **Far, beyond 55 m:** the terrain shader blends Deosai's ground toward the grass tip colours. It adds moving wind bands driven by the same gust settings as the blades, so gusts visibly sweep across the plain to the horizon. The blend is gated by a new terrain setting that's off by default.
5. **Wind:** the bend scales with blade height, using Story 001's `bend_scale`, retuned so sunny weather sways gently and storm bends hard without flattening.

## New Rules / Values

| Setting | Where | Old | New |
|---|---|---|---|
| `min_height` / `max_height` | `grass_clump` (deosai.tscn) | 0.10 / 0.28 | 0.35 / 0.60 |
| `segments` | `grass_clump` | 2 | 3 |
| `min_width` / `max_width` | `grass_clump` | 0.014 / 0.026 | 0.020 / 0.035 |
| `radius` | `Grass` node | 28 | 70 |
| `fade_start` / `fade_end` | `grass_mat` | 22 / 32 | 55 / 70 |
| `far_density_scale` (new, default 1.0 = off) | `grass_field.gd` | n/a | 0.33 beyond `near_full_radius` |
| `near_full_radius` (new) | `grass_field.gd` | n/a | 25 m |
| `far_grass` (new, default 0 = off) | terrain shader | n/a | 1.0 on Deosai |
| `bend_scale` | grass materials | 0.25 | retuned in a playtest (starting at about 0.5) |

Final values are tuned against screenshots. The budget for every value is 60 fps.

## Affected Systems

| System | Impact | Action |
|---|---|---|
| Grass field | Distance-based density | New settings, defaults keep other maps unchanged |
| Grass shader | None in code (uses existing fade and height settings) | Deosai values only |
| Terrain shader | New far-grass layer | New uniform, off by default |
| Babusar Top | Shares the grass and terrain code | Must render unchanged |
| Player push | Taller blades are pushed aside around the player | Verify `push_radius` still reads right |

## Acceptance Criteria

- [ ] Grass reaches the player's knees at the default spawn view (screenshot).
- [ ] Real blades are visible to about 70 m, with no hard edge or pop when walking or flying.
- [ ] The plain reads as grass to the horizon, with no visible line where the blades end (screenshot from 2 m and from 20 m up).
- [ ] Gusts visibly travel across the far plain and match the near blades' gusts (playtest).
- [ ] At least 60 fps at the default view, and while flying fast the worst frame is under 33 ms, measured with `tools/capture/capture.gd` and `tools/capture/move_check.gd`.
- [ ] Sunny sways gently, and storm bends hard but blades stay visible (capture at both).
- [ ] No regression: Babusar Top renders unchanged (before/after pixel difference within render noise), and Deosai's paths, river banks and lake shore still show.

## GDD Update Required?

No. There's no grass GDD at this tier. The brief should note that Deosai's grass is deliberately taller than the reference photos (one line under Art & audio direction).
