# Quick Design Spec: GodotGrass blade look

**Type**: Tweak
**System**: Grass (`Materials/grass.gdshader`, `Scripts/grass_clump.gd`; placement by `Scripts/babusar/grass_field.gd` and Lighthouse Point's scatter, unchanged)
**GDD Reference**: `design/game-brief.md` (no GDD at `workflow: minimal`), plus `production/epics/tourora/story-004-deosai-knee-high-grass.md`
**Date**: 2026-11-08

## Change Summary

The grass blades take on the look of GodotGrass (https://github.com/2Retr0/GodotGrass, MIT): its blade shape, a per-blade bend and turn around the root, rounded shading, and its lighting with subsurface glow. Placement, density, reach, wind, weather, snow and each map's colours stay as they are. It goes into `Scenes/test_area.tscn` first, then Deosai, Babusar Top and Lighthouse Point.

## Motivation

GodotGrass's blades read rounder and catch backlight better than ours, especially with low sun through the field. The author wants that look on the real maps.

## Design Delta

Current state (no GDD; as built in `Materials/grass.gdshader`): each blade in a clump bends by a sideways offset from the clump's root, and every blade in a clump turns the same way. Lighting is wrapped diffuse plus a translucency term plus a gloss highlight. Flowers use the same shader, told apart by `COLOR.b`.

This spec changes that to:

1. **New shader** `Materials/spatial_veg_grass_blade.gdshader`, for blades only. Flowers stay on `Materials/grass.gdshader`, untouched.
2. **Blade shape.** `GrassClumpMesh` gets `blade_shape`: `CURVED` (today's blade and the default, so anything not switched over is unchanged), `GODOT_HIGH` (GodotGrass's 11-vertex, 5-row blade) or `GODOT_LOW` (its 3-vertex blade). Each blade's root offset inside the clump goes into `UV2`, so the shader can turn and bend each blade around its own root. Clumps stay the unit of placement, so instance counts don't change.
3. **Ported from GodotGrass's `grass.gdshader`, per blade:**
   - **Turn:** random yaw ±0.15·TAU, plus clump noise × `clumping_factor`, blended toward the gust direction by gust strength.
   - **Bend:** a rotation about the root that grows with height. Rest bend is `mix(0.12, 0.25, rnd)·π` at the tip. Wind turbulence adds to it, using GodotGrass's tip-delayed sample.
   - **Crush:** within `push_radius` of the player, blades lie over toward 0.45·π.
   - **Thickening:** edge-on blades widen in view space, and widen further with distance to cover the thinner far density.
   - **Fragment:** normals rounded across the blade (±0.12·π), vertical AO `mix(0.1, 1, h²)`, colour and normal flattening toward the ground with distance (`exp(-d·0.017)`), roughness 1 → 0.4 from root to tip, anisotropy 0.85.
   - **`light()`:** diffuse `pow(4, N·L)/4` (never fully dark), subsurface `max(-V·L, 0)·0.5·sss_color`, specular scaled by diffuse.
4. **Kept from ours and wired into the ported shader:** `wind_strength`, `gust_phase`, `flutter_phase`, `wind_direction`, `gust_scale` (WeatherManager and `grass_field.gd` drive these; GodotGrass's own `TIME`-based wind and `wind_speed` are dropped), `bend_scale`, the `clump_height_min`/`max` range, `snow_cover` burial, `fade_start`/`fade_end`, `wet_green` custom data, and the base/tip/dry/dead colours. GodotGrass's global `heightmap` uniforms are dropped. Blades sit on our terrain through the instance transform.
5. **No imgui.** Nothing comes in from `addons/imgui-godot`, `addons/jigglebones` or GodotGrass's `main.gd`.
6. **Licence.** The shader header credits "GodotGrass by Ethan Truong (2Retr0), MIT", and the licence text is copied to `Materials/LICENSE-GodotGrass.txt`.

## New Rules / Values

| Setting | Where | Old | New |
|---|---|---|---|
| `blade_shape` (new) | `GrassClumpMesh` | n/a | `CURVED` default; `GODOT_HIGH` on near clumps, `GODOT_LOW` on Deosai's `grass_clump_far` |
| `UV2` (new) | `GrassClumpMesh` | unused | blade root offset in the clump (x, z) |
| blade material shader | `grass_mat` in deosai, babusar_top, lighthouse_point | `grass.gdshader` | `spatial_veg_grass_blade.gdshader` |
| `clumping_factor` (new) | blade shader | n/a | 0.5 (GodotGrass default) |
| `sss_color` (new) | blade shader | n/a | (1.0, 0.75, 0.1); per map in tuning |
| `rest_bend_min` / `rest_bend_max` (new) | blade shader | n/a | 0.12 / 0.25 (×π, at the tip) |
| `crush_bend` (new) | blade shader | n/a | 0.45 (×π) |
| `distance_flatten` (new) | blade shader | n/a | 0.017 per m |
| `light_wrap`, `translucency`, `gloss`, `shininess`, `back_side_light`, `translucency_tint` | blade shader | in use | dropped (replaced by the GodotGrass light model) |
| colours, fade, bend_scale, heights, density, radius | all maps | as now | unchanged |
| flower materials | all maps | `grass.gdshader` | unchanged |

## Affected Systems

| System | Impact | Action Required |
|--------|--------|-----------------|
| Grass blades (shader + clump mesh) | New look | New shader, `blade_shape` option |
| Flowers | Share the old shader | None; stay on `grass.gdshader` |
| `grass_field.gd` / Lighthouse scatter | Place clumps | None |
| WeatherManager | Drives wind uniforms | None; same uniform names |
| Story 004 (Deosai knee-high grass) | Same blades | Its acceptance criteria re-checked on the new look |
| Test area | No grass today | Add a small terrain patch with a `Grass` node |

## Acceptance Criteria

- [ ] Test area shows the new blades on a patch of terrain (screenshot), checked before the real maps change
- [ ] Each blade turns and bends on its own, not as a rigid clump (close screenshot)
- [ ] Low sun behind the field shows the subsurface glow at the tips (screenshot facing the sun)
- [ ] Deosai, Babusar Top and Lighthouse Point keep their colours, with before/after screenshots at the same camera, time and weather
- [ ] Walking through the grass lays blades over around the player
- [ ] Storm bends hard, and sunny sways gently (weather menu playtest)
- [ ] Snow still buries the blades
- [ ] Flowers look unchanged (before/after)
- [ ] Deosai holds at least 60 fps at the default view, and the worst frame stays under 33 ms flying fast (`tools/capture/capture.gd`, `tools/capture/move_check.gd`), which are Story 004's numbers
- [ ] No regression: anything still on the `CURVED` blade renders exactly as before
- [ ] Evidence saved in `production/qa/evidence/story-005-godotgrass-blade-look/`

## GDD Update Required?

No. There's no grass GDD at this tier.

## As Built (2026-11-08)

Tuned against screenshots in `production/qa/evidence/story-005-godotgrass-blade-look/`. Where this differs from the table above, this section wins.

| Setting | Spec | Built | Why |
|---|---|---|---|
| `rest_bend_min` / `rest_bend_max` | 0.12 / 0.25 | 0.08 / 0.18 | GodotGrass's bend drooped too much on our shorter blades |
| `gust_bend` | n/a | 0.06 (×π at the tip, at reference wind) | Wind turbulence size, replacing GodotGrass's `wind_speed` |
| tip `ROUGHNESS` | 0.4 | 0.7 | Glossier tips mirrored the sky blue |
| `ANISOTROPY` | 0.85 | dropped | No tangents on the blades, and it cost fragment time |
| `light_gain` (new) | n/a | 1.4 | Brings backlit glow up to the old shader's level |
| `back_side_light` | dropped | kept, 0.6 | Without it, blades seen from behind went dark navy on Deosai |
| `normal_up_lean` (new) | n/a | 0.45 (grass.gdshader's value) | GodotGrass's sideways normals made the maps' blades dark and blue-grey |
| `distance_widen` (new) | n/a | 0.3 default, 0 on all three maps | The maps' far layers are already wide; widening on top caused overdraw |
| `tip_curve` (new) | n/a | 1.6 | GodotGrass's 4 left most of the blade in the root colour |
| near blade width | unchanged | ×1.5 | The GodotGrass blade tapers in a straight line |
| far blade width (`GODOT_LOW`) | unchanged | ×2 | One triangle covers half the area of the old quad |
| Lighthouse Point | swap | materials and clumps switched, still unspawned | The headland is an open lawn since commit 8c3edec; author chose to keep it |
