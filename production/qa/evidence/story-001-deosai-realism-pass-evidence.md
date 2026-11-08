# Evidence: Story 001, Deosai realism pass

> **Story**: `production/epics/tourora/story-001-deosai-realism-pass.md`
> **Captured**: 2026-11-07, Godot 4.7.2, 1920x1080 window, via `tools/capture/capture.gd`
> **Screenshots**: `production/qa/evidence/story-001-deosai-realism-pass/`
> **Stamp**: `production/qa/evidence/story-001-deosai-realism-pass/stamp.txt`

## Acceptance criteria

| # | Criterion | Result | Evidence |
|---|---|---|---|
| 1 | Reference photos in `Reference/Deosai/` | Met: 11 photos with credits | `Reference/Deosai/CREDITS.txt` |
| 2 | Terrain and ground match the references | Met for colour (golden-tan plain, brown hills). Slight mauve in bare patches remains. No extra rock on slopes | `30-final-day.png`, `20b-noon.png` vs `00-baseline-day.png` |
| 3 | Grass quality, close and far | Met: golden, lighter than ground, blends at distance; density raised 3.5 → 10.5 clumps/m² on 2026-11-07, reads as a continuous meadow | `31-perf-grass-day.png` |
| 4 | Grass sway follows the weather | Met for bend amount (sunny upright, windy and storm low). The motion itself is DEFERRED to a playtest | `sway-sheet.png`, `29-sway-*.png` |
| 5 | Sky and lighting at sunrise, noon, sunset, night | Met: deep blue noon, gold dawn, soft sunset, starry night | `22b-sunrise.png`, `20b-noon.png`, `23b-sunset.png`, `24c-night.png` |
| 6 | Water and vegetation | Partly met: real river reaches have stony banks and continuous water. Lake reads pale at a distance (sky reflection). No streams near the spawn, because the map data has none | `08d-river-a-wide.png`, `27-lake-river.png` |
| 7 | Audio | Met: wind, birds, rain and night insects, plus running water added 2026-11-08 (`Assets/Audio/stream.ogg`, CC0). Measured water level: 0.94 beside a stream, 0.30 at the lake shore, 0 on the open plain, 0 on maps without a terrain. How it sounds is DEFERRED to a playtest | `tools/capture/audio_check.gd` output |
| 8 | 60 fps at the default view | Met: 72 fps at the default view with the denser grass (13.8 ms), measured while the GPU reported a hardware power brake. The fix was anisotropic filtering 16× → 4× on Deosai (no visible difference on this ground) | capture tool, 300 frames, `31-perf-grass-day.png` |
| 9 | Day, dusk and storm screenshots, plus sign-off | Screenshots retained. Sign-off pending | `30-final-day.png`, `23b-sunset.png`, `25-storm.png` |

## Other maps

Babusar Top was captured with and without the shared shader changes. Before vs after differs on 2.4% of pixels; two runs of identical code differ on 6.5%. So it is unchanged within render noise (`10-babusar-before.png`, `10-babusar-after.png`).

## Known issues

- A bright square glint on the lake at night (moon reflection through the strong ripples).
- Storm rain streaks are long and thick (pre-existing, weather particles).
- `25-storm.png`, `26-snow.png`, `28-windy.png` and `29-sway-storm.png` were taken before the last sunrise, night and sway tuning.

## Sign-off

- [ ] Author sign-off: ______________________ Date: __________
