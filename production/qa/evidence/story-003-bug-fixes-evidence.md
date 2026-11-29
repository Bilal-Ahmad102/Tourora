# Evidence: Story 003, bug fixes

> **Story**: `production/epics/tourora/story-003-bug-fixes.md`
> **Captured**: 2026-11-08, Godot 4.7.2, via `tools/capture/capture.gd`
> **Screenshots**: `production/qa/evidence/story-003-bug-fixes/`
> **Stamp**: `production/qa/evidence/story-003-bug-fixes/stamp.txt`

| # | Bug | Root cause | Fix | Result | Evidence |
|---|---|---|---|---|---|
| 1 | Deosai lake: hard glint at night | The lake was a near-perfect mirror (roughness 0.04), so the moon's disc reflected as the sky cubemap's own stepped texels. Inferred from the stepped, sheared shape; no proof beyond the fix working | New `water_roughness` setting in `lake_water.gdshader` (default 0.04, so nothing else changes); Deosai sets 0.3 | Hard rectangle gone: a faint soft patch remains. By day the lake is now deep blue, not a pale mirror of the sky (closer to the photos) | `00-bug1-before.png`, `01-bug1-after.png`, `02-bug1-day-after.png` |
| 2 | Lighthouse Point: white horizon band at night | The ocean shader's `light()` added specular without multiplying by the light colour and energy, so the dim moon lit the horizon like the noon sun | One line in `Assets/Ocean/shaders/water.gdshader`: specular times `LIGHT_COLOR / PI` | White band gone: a faint blue sheen. Noon sun glints remain; noon sea brightness 100 → 84 | `00-bug2-before.png`, `01-bug2-after.png` |
| 3 | Storm rain streaks long and thick | Each drop was a 2 × 50 cm quad, and drops near the camera became solid sticks | Rain only: thinner (1 × 30 cm), 8000 drops, faster, and a distance fade so nothing within 1 m is drawn | Thin streaks on Deosai and Babusar Top. Snow unchanged: 2034 flake pixels before and after | `00-bug3-before*.png`, `01-bug3-after*.png`, `03-snow-*.png` |
| 4 | Objects leaked at shutdown | Not a game bug. Only Movie Maker mode (`--write-movie`) reports leaks | None | Normal launch and quit on all four maps: 0 leak lines | story file, bug 4 finding |

**Other maps:** the lake shader and the ocean files are used by one map each (Deosai, Lighthouse Point). Only the rain change reaches all four maps, as intended.

**fps** (same session, GPU throttled): Deosai 72, Lighthouse Point 142, Babusar Top 75 during storm rain with twice the drops.

**Side effects to know about**
- Sea glints on Lighthouse Point now follow the light's energy: overcast, storm and dusk seas are dimmer than before.
- Deosai's lake looks deeper blue by day.

## Sign-off

- [ ] Author sign-off: ______________________ Date: __________
