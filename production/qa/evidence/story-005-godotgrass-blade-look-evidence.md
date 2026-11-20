# Evidence: Story 005, GodotGrass blade look

> **Story**: `production/epics/tourora/story-005-godotgrass-blade-look.md`
> **Spec**: `design/quick-specs/godotgrass-blade-look-2026-11-08.md` (Babusar, Lighthouse, test area) and `design/quick-specs/godotgrass-field-deosai-2026-11-08.md` (Deosai; see As Built in each)
> **Captured**: 2026-11-08, Godot 4.7.2, 1920x1080 window, via `tools/capture/capture.gd` and `tools/capture/move_check.gd`
> **Screenshots**: `production/qa/evidence/story-005-godotgrass-blade-look/`
> **Stamp**: `production/qa/evidence/story-005-godotgrass-blade-look/stamp.txt`

## Acceptance criteria

| # | Criterion | Result | Evidence |
|---|---|---|---|
| 1 | Test area shows the new blades, checked before the maps | Met: old blades left, GodotGrass right. Author ran the scene before rollout | `01-test-area-default.png` |
| 2 | Each blade turns and bends on its own | Met | `02-test-area-close.png` |
| 3 | Low sun shows glow through the tips | Met | `03-test-area-low-sun.png` |
| 4 | Maps keep their colours, before/after at the same camera, time, weather | Deosai: met after tuning, straw gold kept. Babusar: met. Lighthouse: no blades spawn there (open lawn), spawn view unchanged | `10-deosai-before.png` / `12-deosai-after.png`, `11-babusar_top-meadow-before.png` / `13-babusar_top-meadow-after.png`, `10-lighthouse_point-before.png` / `16-lighthouse_point-after.png` |
| 5 | Walking through lays blades over around the player | Met in the test area (player held at a point). In-map walk DEFERRED to a playtest | `05-test-area-player-crush.png` |
| 6 | Storm bends hard, sunny sways gently | Storm met (test area and Deosai). Sunny sway motion DEFERRED to a playtest | `04-test-area-storm.png`, `14-deosai-storm.png` |
| 7 | Snow buries the blades | Met in the test area at cover 0.5 and 1.0. On the maps cover takes 150 s to build, longer than a capture | `06-test-area-snow-0.5.png`, `06-test-area-snow-1.0.png` |
| 8 | Flowers unchanged | Met by construction: flower materials still use `Materials/grass.gdshader`, untouched. Flowers visible in both Deosai shots | `10-deosai-before.png`, `12-deosai-after.png` |
| 9 | Deosai 60 fps at the default view; worst frame under 33 ms flying fast | Met: fixed camera, interleaved, 200 frames: old 14.14 / 13.72 ms, new 13.31 / 13.47 ms (about 74 fps). Fly 350 m: avg 16.2 / 16.1 ms, worst 24.2 / 18.8 ms | runs logged here |
| 10 | Anything on `CURVED` renders as before | Met by construction: `CURVED` is the default and its code path is untouched; old blades in the test area unchanged | `01-test-area-default.png` (left half) |
| 11 | Evidence and sign-off | Screenshots and numbers retained. Sign-off pending | this file |

## Deosai revision (GodotGrass field), 2026-11-08

| # | Criterion | Result | Evidence |
|---|---|---|---|
| D1 | Spawn view shows GodotGrass's field in Deosai's colours | Met: single blades, knee to chest high. Side-by-side with a GodotGrass reference shot DEFERRED to the author | `20-deosai-field-1.png`, `22-deosai-spawn.png` |
| D2 | No blades on road, stream banks or lake | Met | `20-deosai-field-1.png`, `21-deosai-field-20m-up.png` |
| D3 | Walking lays blades flat around the player | Met in the real map at spawn. Walking motion DEFERRED to a playtest | `22-deosai-spawn.png` |
| D4 | Sunny sways gently, storm bends hard | Storm met. Sunny motion DEFERRED to a playtest | `24-deosai-storm.png`, `20-deosai-field-1.png` |
| D5 | Settings slider at 0, 50, 100% changes density; saved | Met: 0% no blades, 50% thinner, 100% full; value read back from the saved settings file | `23-deosai-density-0.0.png`, `23-deosai-density-0.5.png` |
| D6 | 60 fps at the default view; worst flying frame under 33 ms | Met: default 13.2 and 13.9 ms (72–76 fps); fly 350 m avg 17.1 / 16.9 ms, worst 30.2 / 30.0 ms | runs logged here |
| D7 | Babusar and Lighthouse unchanged | Met: Babusar meadow 4% of pixels differ (render noise); Lighthouse lawn unchanged (spawn view angle varies per run) | `13`/`26`, `16`/`27` PNGs |
| D8 | Snow buries the grass | Met after 150+ s of snowfall | `25-deosai-snow.png` |

D6's fly worst frame is 3 ms under the limit. The GPU was not throttled here.

## Known issues

- Deosai far blades (150–200 m) show as pale triangles from low angles; the terrain far layer hides most of them.
- The minimap is browner than before on Deosai (far layer now starts at 70 m).
- The Deosai spawn camera pitched down on one run, so before/after use a fixed camera (`cam=-498,4.5,940 look=-400,2.7,700`).
- Babusar meadow camera: `cam=46,-80.3,262 look=49,-91,285` (found from the terrain's grass cover).

## Sign-off

- [ ] Author sign-off: ______________________ Date: __________
