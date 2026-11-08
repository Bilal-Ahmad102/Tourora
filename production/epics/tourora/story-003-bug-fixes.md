# Story 003: Bug fixes

> **Epic**: Tourora
> **Status**: In Progress
> **Layer**: Core
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-11-08

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief build order, "bug fixes run alongside" the realism passes

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (`docs/engine-reference/godot/VERSION.md`, 4.7 timeline row)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal)

**Control Manifest Rules (this layer)**:
N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [x] Each bug is listed below with repro steps before any fix is started
- [x] Each listed bug is fixed and re-checked in the running game (3 fixed, 1 explained as not a game bug)
- [x] No new errors appear in the Godot output when loading the four maps (checked: 0 errors; the only warning is the existing 'Live weather needs a logged in session')

### Bug list

*Chosen by the author on 2026-11-08. Repro commands use `<godot> --path . -s res://tools/capture/capture.gd -- ...`.*

1. **Deosai lake: bright square glint at night.** A hard-edged white rectangle on the lake, from the moon's reflection through the strong ripples (`ripple_strength` 0.8 in `lake_mat`).
   - Repro: `scene=res://Scenes/deosai.tscn time=23 weather=sunny cam=725,16,-153 look=400,120,-153`
   - Seen in: `production/qa/evidence/story-001-deosai-realism-pass/24c-night.png`
   - Fixed when: no hard-edged shape on the water; the moon's reflection is a soft streak or spot.
2. **Lighthouse Point: sea horizon glows white at night.** A bright white band where the sea meets the sky.
   - Repro: `scene=res://Scenes/lighthouse_point.tscn time=22 weather=sunny`
   - Seen in: `production/qa/evidence/story-002-realism-pass-other-maps/13-lighthouse-night.png`
   - Fixed when: the night horizon is dark, at most a faint moonlit sheen.
3. **Storm rain streaks are long and thick.** Rain lines read as white sticks on every map.
   - Repro: `scene=res://Scenes/deosai.tscn time=14 weather=storm` (and `babusar_top`)
   - Seen in: `production/qa/evidence/story-001-deosai-realism-pass/25-storm.png`
   - Fixed when: rain reads as thin, fast streaks; heavy but not solid sticks.
4. **Objects leaked at shutdown.** Quitting prints `ObjectDB instances were leaked at exit` and `resources still in use at exit`.
   - Repro: quit any map; run with `--verbose` to list what leaked.
   - Fixed when: quitting each of the four maps prints neither message (or each remaining one is explained as engine-side).
   - **Finding (2026-11-08): not a game bug.** With `--verbose --quit-after 200 res://Scenes/<map>.tscn`, all four maps (Bistro, Deosai, Babusar Top, Lighthouse Point) quit with 0 leak lines. The messages appear only in Movie Maker mode (`--write-movie`): Bistro printed `161 ObjectDB instances were leaked at exit` and `25 resources still in use`, e.g. the Bistro prop sound `Scrape_Plastic.wav` (an AudioStreamWAV the movie writer's audio capture still holds). `tools/capture/capture.gd` and `move_check.gd` quit cleanly too. Explained as engine-side recording behaviour; no code change.

---

## Implementation Notes

Fix one bug at a time. Re-check the same repro steps after each fix.

---

## Out of Scope

*Handled by neighbouring stories — do not implement here:*

- Story 001 and Story 002: realism work

---

## Files

- `Materials/lake_water.gdshader` — new water_roughness setting (default keeps the old mirror)
- `Scenes/deosai.tscn` — lake_mat water_roughness 0.3
- `Assets/Ocean/shaders/water.gdshader` — specular now scaled by the light's colour and energy
- `Scripts/weather_manager.gd` — rain only: thinner, more numerous, faster, distance-faded
- `tools/capture/capture.gd` — vsync option

---

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above.*

---

## Test Evidence

**Story Type**: Logic
**Required evidence**:
- Logic: `tests/unit/` test where the bug is testable. Tests are waived (advisory) at `qa.level: minimal`.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: None
- Unlocks: None
