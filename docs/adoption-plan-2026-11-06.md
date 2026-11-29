# Adoption Plan

> **Generated**: 2026-11-06
> **Project phase**: Production (inferred, no `project.stage` set)
> **Engine**: Not configured in project.yaml (project.godot lists 4.7, Forward Plus)
> **Template version**: v1.2.0
> **Workflow tier**: minimal (only the game brief, engine reference and project config are audited)

Work through these steps in order. Check off each item as you complete it.
Re-run `/adopt` anytime to check remaining gaps.

---

## Step 1: Fix Blocking Gaps

None found.

---

## Step 2: Fix High-Priority Gaps

### 2a. No game brief
`design/game-brief.md` does not exist, so the brief's fields could not be checked.
At the minimal tier the brief is the whole design record, and `/create-stories`
has nothing to work from without it. The game already exists, so draft the brief
from what is built: `/reverse-document` (or `/brainstorm` if you'd rather write
it from scratch), using `.claude/docs/templates/game-brief.md`.
**Time**: 30 min
- [ ] `design/game-brief.md` written, all six required fields filled in

### 2b. Engine not configured
`engine.name`, version, language, rendering and physics are unset in
`project.yaml` and `technical-preferences.md`. `project.godot` says 4.7 and
Forward Plus. `docs/engine-reference/godot/VERSION.md` still says
"Installed at pin time: NOT DETERMINED". Run `/setup-engine` to record the
installed editor version.
**Time**: 10 min
- [ ] `engine.*` set in `project.yaml`
- [ ] `VERSION.md` "Installed at pin time" filled in

---

## Step 3: Bootstrap Infrastructure

Not on the minimal path. The brief's build order is the plan. Next:
`/create-stories` (or `/dev-story` once stories exist).

---

## Step 4: Medium-Priority Gaps

### 4a. Naming conventions unset
`naming.*` is unconfigured. Set it with `/setup-engine`, or
`/settings naming.<key>=<value>`.
**Time**: 5 min
- [ ] naming conventions recorded

### 4b. Performance budgets unset
`performance.*` is unconfigured (target framerate, frame budget, draw calls).
**Time**: 5 min
- [ ] performance budgets recorded

---

## Step 5: Optional Improvements

None found.

Notes, not gaps:
- Code lives at the repo root (`Player/`, `Main.tscn`, `Materials/`, `Assets/`),
  not `src/`. Godot has no constraint here, but skills that say "the code root"
  need to be pointed at the root.
- No `tests/` folder yet. Not required at the minimal tier.

---

## What to Expect from Existing Stories

No stories exist yet. Nothing to preserve.

---

## Re-run

Run `/adopt` again after Step 2 to verify the HIGH gaps are resolved.
