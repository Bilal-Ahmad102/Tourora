# Quick Design Spec: GodotGrass field on Deosai

**Type**: Addition
**System**: Deosai grass: new `Scripts/godot_grass_field.gd` and `Materials/spatial_veg_godot_grass.gdshader`, plus the Settings screen
**GDD Reference**: `design/game-brief.md` (no GDD at `workflow: minimal`), plus `production/epics/tourora/story-004-deosai-knee-high-grass.md`
**Supersedes**: the Deosai part of `design/quick-specs/godotgrass-blade-look-2026-11-08.md` (Babusar keeps that spec's look)
**Date**: 2026-11-08

## Change Summary

Deosai's grass becomes the GodotGrass (https://github.com/2Retr0/GodotGrass, MIT) field: one blade per instance, in tiles that follow the camera out to 200 m. Its shader is ported as written, with only the colours changed and our weather driving the wind. A grass density slider goes in Settings.

## Motivation

The author wants Deosai's grass to look like the GodotGrass repo, not our clumps with its shading. The first pass (blades inside our clumps) was not approved: too short and thin, and the player did not crush it in play.

## Design Delta

Current state (Story 004 + first Story 005 pass): clumps of 16 blades, 0.35–0.60 m, placed by `grass_field.gd` per 10 m patch out to 70 m, with a far terrain grass layer beyond.

This spec changes Deosai to:

1. **Tiles, as in GodotGrass's `main.gd`:** 5 m tiles cover a 200 m radius around the camera. Density by tile distance from the camera:

   | Distance | Density | Blade mesh |
   |---|---|---|
   | < 12 m | 1.0 | high |
   | < 40 m | 0.5 | high |
   | < 70 m | 0.25 | low |
   | < 100 m | 0.1 | low |
   | ≤ 200 m | 0.02 | low |

   A density of 1.0 is 10 × 10 blades per m². There are five shared MultiMeshes, one per row, and tiles shift by one tile when the camera crosses a tile edge.
2. **Ground:** in the vertex shader, each blade's root is lifted to the terrain height from Deosai's near height texture, where GodotGrass used its noise heightmap. Blades shrink to zero where the terrain's grass cover is low: roads, rock, stream banks, lake.
3. **Shader:** GodotGrass's `grass.gdshader` line for line: height 0.4–2.0 × 0.75 m, clumping, bend, view-space thickening, rounded normals, AO, distance flattening, `ANISOTROPY`, and its `light()`.
   - Only the colour uniforms are set per map: `base_color`, `tip_color`, `subsurface_scattering_color`.
   - The wind's `TIME`-based scroll becomes our accumulated `gust_phase`, and `wind_speed` comes from the weather (sunny about 1, storm about 3), so changing the weather never makes the pattern jump.
   - `player_position` is the player, so blades crush flat as in the repo.
4. **Shadows:** off.
5. **Density slider:** "Grass density" in Settings, 0–100%, default 100%, saved between sessions. Like the repo's slider, it scales every density step (the 0.02 row stays on unless density is 0) and rebuilds the five MultiMeshes live.
6. **Kept on Deosai:** flowers and stones stay on `grass_field.gd`, with its grass clumps removed. Story 004's far terrain grass layer stays, with its start moved out to where the blades end (tuned by screenshot).
7. **Babusar Top and Lighthouse Point:** unchanged from their current state.
8. **Licence:** the shader, the blade meshes and the tile logic credit GodotGrass (Ethan Truong, MIT). `Materials/LICENSE-GodotGrass.txt` stays.

## New Rules / Values

| Setting | Where | Value |
|---|---|---|
| `tile_size` | `godot_grass_field.gd` | 5.0 m |
| `map_radius` | `godot_grass_field.gd` | 200 m |
| LOD rows | `godot_grass_field.gd` | 12 / 40 / 70 / 100 / 200 m at 1.0 / 0.5 / 0.25 / 0.1 / 0.02 |
| `density` | Settings, saved | 0–1, default 1.0 |
| `base_color`, `tip_color`, `subsurface_scattering_color` | Deosai material | tuned to Deosai's straw gold |
| `wind_speed` | from weather | sunny ≈ 1, storm ≈ 3 |
| `cast_shadow` | tiles | off |
| far terrain grass start | `babusar_terrain.gdshader` on Deosai | moved to where blades end |

## Affected Systems

| System | Impact | Action Required |
|--------|--------|-----------------|
| Deosai grass | Replaced | New field node and shader |
| `grass_field.gd` on Deosai | Grass clumps removed | Keeps flowers and stones |
| Settings | New slider | Save and apply grass density |
| WeatherManager | Drives wind | Feed the new field like the old one |
| Terrain far grass (Story 004) | Start distance | Retune on Deosai |
| Babusar Top, Lighthouse Point | None | Must render unchanged |

## Acceptance Criteria

- [ ] Deosai spawn view shows GodotGrass's field: single blades, knee to chest high, its shading, Deosai's colours. Shown in a screenshot beside a GodotGrass reference shot.
- [ ] No blades on the road, the stream banks or the lake (screenshot)
- [ ] Walking through lays blades flat around the player (screenshot, then the author's playtest)
- [ ] Sunny sways gently, storm bends hard (screenshots, then the author's playtest)
- [ ] The Settings slider at 0%, 50% and 100% visibly changes density and is still set after a restart
- [ ] At least 60 fps at Deosai's default view at 100% density, and the worst frame under 33 ms while flying fast (`tools/capture/capture.gd`, `tools/capture/move_check.gd`)
- [ ] No regression: Babusar Top and Lighthouse Point unchanged (before/after)

## GDD Update Required?

No. There's no grass GDD at this tier.

## As Built (2026-11-08)

Where this differs from the spec above, this section wins. The shader is GodotGrass's as written except:

| Change | Why |
|---|---|
| `NODE_POSITION_WORLD` replaced by `MODEL_MATRIX[3].xyz` | The repo's tiles are MultiMeshes; the second is the blade's own position, so each blade gets its own hash and noise |
| `TIME` replaced by `wind_time_direction` / `wind_time_strength` | Advanced by `GodotGrassField` from the weather: direction by `wind_strength / 0.3`, gusts by `gust_speed / 0.05` |
| `wind_noise`, `clump_noise` use `repeat_enable` | Map coordinates run to thousands of meters; the default clamps them to one edge pixel |
| Blades lifted to the terrain from `height_map`, hidden below `near_splat_b.b` 0.35–0.75 and under `snow_cover` | The repo's ground is a noise heightmap with grass everywhere |
| Tiles sit at the player's ground height; cull box widened by `relief_margin` 60 m | The shader lifts each blade, so the engine's cull box must reach it |
| `ground` colours | `base_color` (0.3, 0.22, 0.08), `tip_color` (0.8, 0.6, 0.24), subsurface (1, 0.85, 0.5) |
| Terrain far grass (Story 004), Deosai | `far_grass_start/end` 70/150 (was 40/70), `far_grass_color` (0.58, 0.44, 0.19), dry (0.72, 0.54, 0.25), so the plain beyond the thin far blades reads as gold |
| Flowers and stones | Still `grass_field.gd`; its grass clumps and `tuft_density` are off on Deosai |
| Minimap | `map_hud.gd` hides nodes in group `hide_from_minimap` while it bakes the map, or the blades paint it dark |
| Settings | `grass_amount` (0–1, default 1.0, saved) and a "Grass density" slider, separate from the Graphics presets |

Known: the far blades (one per 25 m², widened ×76 at 200 m) show as pale triangles on a flat colour from low angles; the terrain layer is tuned to hide most of them.
