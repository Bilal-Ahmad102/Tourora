# Story 005: GodotGrass blade look

> **Epic**: Tourora
> **Status**: In Progress
> **Layer**: Presentation
> **Type**: Visual/Feel
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-11-08

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Realism pass (Stories 001 and 002). Design: `design/quick-specs/godotgrass-blade-look-2026-11-08.md` (Babusar, Lighthouse, test area), revised for Deosai by `design/quick-specs/godotgrass-field-deosai-2026-11-08.md`

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (`docs/engine-reference/godot/VERSION.md`, 4.7 timeline row)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal)

**Control Manifest Rules (this layer)**:
N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the quick spec:*

- [ ] Test area shows the new blades on a patch of terrain (screenshot), checked before the real maps change
- [ ] Each blade turns and bends on its own, not as a rigid clump (close screenshot)
- [ ] Low sun behind the field shows the subsurface glow at the tips (screenshot facing the sun)
- [ ] Deosai, Babusar Top and Lighthouse Point keep their colours, with before/after screenshots at the same camera, time and weather
- [ ] Walking through the grass lays blades over around the player
- [ ] Storm bends hard, and sunny sways gently (weather menu playtest)
- [ ] Snow still buries the blades
- [ ] Flowers look unchanged (before/after)
- [ ] Deosai holds at least 60 fps at the default view, and the worst frame stays under 33 ms flying fast (`tools/capture/capture.gd`, `tools/capture/move_check.gd`)
- [ ] No regression: anything still on the `CURVED` blade renders exactly as before
- [ ] Evidence saved in `production/qa/evidence/story-005-godotgrass-blade-look/`, with the author's sign-off

*Revision 2026-11-08, Deosai (from `design/quick-specs/godotgrass-field-deosai-2026-11-08.md`; replaces the Deosai parts above):*

- [ ] Deosai spawn view shows GodotGrass's field: single blades, knee to chest high, its shading, Deosai's colours, beside a GodotGrass reference shot
- [ ] No blades on the road, the stream banks or the lake (screenshot)
- [ ] Walking through lays blades flat around the player (screenshot, then the author's playtest)
- [ ] Sunny sways gently, storm bends hard (screenshots, then the author's playtest)
- [ ] The Settings "Grass density" slider at 0%, 50% and 100% visibly changes density and is still set after a restart
- [ ] At least 60 fps at Deosai's default view at 100% density; worst frame under 33 ms flying fast
- [ ] Babusar Top and Lighthouse Point unchanged (before/after)

---

## Implementation Notes

- Source: https://github.com/2Retr0/GodotGrass (MIT, Ethan Truong). Port `assets/shaders/spatial/grass.gdshader` and the blade shapes from `assets/grass/grass_high.obj` / `grass_low.obj`. Nothing from `addons/` or `main.gd`.
- Clumps stay the unit of placement. Per-blade root offset goes in `UV2`. (Babusar and Lighthouse only after the revision.)
- Deosai revision: port GodotGrass's tile LOD from `main.gd` (5 m tiles, 200 m, five shared MultiMeshes) and its shader as written; terrain height and grass cover come from the terrain's textures in the shader; wind from our weather; density slider in Settings. Still nothing from `addons/` (imgui).
- Wind comes from our `gust_phase` / `flutter_phase` / `wind_strength`, not GodotGrass's `TIME` and `wind_speed`.
- Test area first. The real maps change only after the author has seen the test-area screenshots.
- Check `docs/engine-reference/godot/` before using any 4.5+ rendering API.

---

## Out of Scope

- Story 004: Deosai grass height, reach, far layer (re-checked here, not changed)
- Flower shading
- Grass placement and density

---

## Files

Materials/spatial_veg_grass_blade.gdshader — blade shader for Babusar, Lighthouse, test area (GodotGrass look in our clumps)
Materials/spatial_veg_godot_grass.gdshader — new: GodotGrass shader ported for Deosai (terrain height, cover, weather wind)
Materials/LICENSE-GodotGrass.txt — MIT notice
Assets/Grass/grass_high.obj, grass_low.obj — new: GodotGrass blade meshes
Scripts/godot_grass_field.gd — new: tile LOD field, density rebuild, wind from weather
Scripts/grass_clump.gd — blade_shape option (CURVED default, GODOT_HIGH, GODOT_LOW), UV2 blade roots
Scripts/grass_test_area.gd, Scenes/test_area.tscn — test field
Scripts/settings.gd, Scripts/ui/settings_panel.gd — grass_amount setting and Grass density slider
Scripts/ui/map_hud.gd — hide group hide_from_minimap while baking the map
Scenes/deosai.tscn — GodotGrass field node, clumps off, far terrain grass retuned
Scenes/babusar_top.tscn, Scenes/lighthouse_point.tscn — blade-look materials and clumps

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above.*

---

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**:
- Visual/Feel: retained screenshots in `production/qa/evidence/story-005-godotgrass-blade-look/` + sign-off in `production/qa/evidence/story-005-godotgrass-blade-look-evidence.md`

**Status**: [x] Screenshots and evidence file created; sign-off pending

---

## Dependencies

- Depends on: `production/epics/tourora/story-004-deosai-knee-high-grass.md` (same blades on Deosai)
- Unlocks: None
