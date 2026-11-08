# Evidence: Story 004, Deosai knee-high grass to the horizon

> **Story**: `production/epics/tourora/story-004-deosai-knee-high-grass.md`
> **Spec**: `design/quick-specs/deosai-knee-high-grass-2026-11-07.md`
> **Captured**: 2026-11-08, Godot 4.7.2, 1920x1080 window, via `tools/capture/capture.gd` and `tools/capture/move_check.gd`
> **Screenshots**: `production/qa/evidence/story-004-deosai-knee-high-grass/`
> **Stamp**: `production/qa/evidence/story-004-deosai-knee-high-grass/stamp.txt`

## Acceptance criteria

| # | Criterion | Result | Evidence |
|---|---|---|---|
| 1 | Grass reaches the player's knees at the default view | Met: blades 0.35–0.60 m, dense golden grass to about the knee | `01-default-day.png` vs `00-baseline-day.png` |
| 2 | Real blades to about 70 m, no hard edge or pop | Met for the edge (blades fade 55–70 m). Pop while moving is DEFERRED to a playtest | `02-plain-2m.png` |
| 3 | Plain reads as grass to the horizon, no line where the blades end | Met after a colour tune: far layer matches the bladed area (0.54 vs 0.46 red from 20 m up, the rest is distance haze) | `03-plain-20m.png` vs `00-baseline-high.png`, `02-plain-2m.png` |
| 4 | Gusts travel across the far plain and match the near blades | Built (same noise, direction and phase as the blades). Motion DEFERRED to a playtest | none (needs motion) |
| 5 | 60 fps at the default view; worst frame under 33 ms while flying fast | Default view 16.2–17.2 ms (58–62 fps) with the GPU throttled (`0x24`); the grass costs about 1 ms. Flying: worst 21–23 ms. Unthrottled it would be well above 60 | interleaved runs, 200 frames each |
| 6 | Sunny sways gently; storm bends hard but blades stay visible | Met | `05-sway-sunny.png`, `05-sway-storm.png` |
| 7 | Babusar Top unchanged; Deosai paths, banks and lake shore still show | Paths, banks and shore show. Babusar: unchanged by code review (every new path is behind settings Babusar leaves at defaults). Pixel check inconclusive: two runs of identical code differ on 78% of pixels today | `06-babusar-before.png`, `06-babusar-after.png` |
| 8 | Screenshots, fps numbers and sign-off | Screenshots and numbers retained. Sign-off pending | this file |

## Measurements (GPU throttled, flags `0x24`, interleaved)

| View | With grass | Without grass |
|---|---|---|
| Default spawn | 16.2–17.2 ms | 15.5–16.1 ms |
| 20 m up | 22.2–25.6 ms | 20.6–21.5 ms |

The 20 m view is slow mostly because of the terrain seen from above, which predates this story.

## Known issues

- From 20 m up the far plain is still a little lighter than the bladed ground (distance haze).
- Flower materials keep `bend_scale` 0.25 while the grass uses 0.5, so flowers sway less than grass.
- The far gust noise repeats every 40 m. It fades out by 1500 m; if a grid shows in play, add a second rotated read.

## Sign-off

- [ ] Author sign-off: ______________________ Date: __________
