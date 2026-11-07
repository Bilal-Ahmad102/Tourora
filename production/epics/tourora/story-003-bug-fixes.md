# Story 003: Bug fixes

> **Epic**: Tourora
> **Status**: Blocked — BLOCKED: no bug list yet. List the bugs you've seen in this story, then set Status to Ready.
> **Layer**: Core
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: not started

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

- [ ] Each bug is listed below with repro steps before any fix is started
- [ ] Each listed bug is fixed and re-checked in the running game
- [ ] No new errors appear in the Godot output when loading the four maps

### Bug list

*(empty — add bugs here)*

---

## Implementation Notes

Fix one bug at a time. Re-check the same repro steps after each fix.

---

## Out of Scope

*Handled by neighbouring stories — do not implement here:*

- Story 001 and Story 002: realism work

---

## Files

- To be filled in per bug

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
