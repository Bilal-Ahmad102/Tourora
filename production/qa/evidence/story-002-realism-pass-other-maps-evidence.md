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

## 2. Lighthouse Point (2026-11-08)

Reference photos: `Reference/LighthousePoint/` (17, Wikimedia Commons, credited). Only `Scenes/lighthouse_point.tscn` changed; the shared grass and weather scripts are untouched.

| Area | Change | Evidence |
|---|---|---|
| Spawn | Turned 180°: now faces the lighthouse across the lawn | `12-after-spawn.png` vs `11-before-spawn.png` |
| Lawn | Tall grass layers removed (about 104k clumps); 20 flower and shrub spawns removed (ice plant and dandelion kept); bare-dirt ring and dirt patches turned to grass, matte | `12-after-lawn.png` vs `11-before-lawn.png` |
| Trees | 23 trees removed from the open lawn; the southern belt kept as the inland grove | `12-after-cliff.png` vs `11-before-cliff.png` |
| Sky | Story 001 sky values | `12-after-spawn.png` |
| Walk | Dark asphalt swapped for the project's `concrete_floor_worn_001` | `12-after-cliff.png` |
| Ice plant | Visible to 80 m (was 35 m) | still sparse; see Known issues |

**fps** (same run, GPU power brake `0x400`): spawn 76 → 144, lawn view 106 → 147, cliff view 91 → 140.

**Known issues:** the ice plant band along the cliff top is still barely visible; no Monterey cypress model exists (kept trees are the wrong species); the cliff is a flat extruded wall without the photos' strata and overhangs; the picket railing is two rails.

## 3. Bistro

Not started.

## Sign-off

- [ ] Author sign-off: ______________________ Date: __________
