# Evidence: Story 002, realism pass on the other three maps

> **Story**: `production/epics/tourora/story-002-realism-pass-other-maps.md`
> **Order** (author, 2026-11-08): 1. Babusar Top, 2. Lighthouse Point, 3. Bistro
> **Screenshots**: `production/qa/evidence/story-002-realism-pass-other-maps/`

## 1. Babusar Top (2026-11-08)

Only `Scenes/babusar_top.tscn` changed (scene values). No shared shader, script or default changed, so Deosai, Lighthouse Point and Bistro can't be affected.

| Area | Change | Evidence |
|---|---|---|
| Sky | Deosai's sky values: thinner atmosphere, bluer tint, brighter sun, firmer cumulus, softer dawn, stronger stars and moon | `05-day.png`, `05-dawn.png`, `05-night.png`, `05-storm.png` |
| Valley meadow | Far-grass layer on in alpine green, meadow tint greener. Tuned to the sunlit reference meadow: (0.51, 0.55, 0.31) in game vs (0.53, 0.55, 0.37) in the photos | `04-tuned-south.png` vs `01-before-south.png` |
| Shale and rock | Darker, cooler slate, scree, rock and arid earth | `03-after-north.png` vs `01-before-north.png` |
| Streams | Stony banks, wider water, green wet ground (`bank_min_height` left at default: the streams sit 190–235 m below the pass) | `04-tuned-valley.png`, `04-tuned-south.png` |
| Lighting | Unchanged by the author's choice: late-afternoon sun already gives the photos' contrast | `06-light-1630.png`, `06-light-1730.png` |

**fps** (same run, GPU power brake `0x400`): default view 73.2 before, 71–72 after.

**Not done:** braided streams (the data has one line per stream), brighter cloud tops (set by the shared weather presets).

## 2. Lighthouse Point

Not started.

## 3. Bistro

Not started.

## Sign-off

- [ ] Author sign-off: ______________________ Date: __________
