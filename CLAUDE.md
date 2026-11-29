# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project overview

Bistro-Demo-Tweaked is a Godot 4.4 (Forward+) showcase project built on the Amazon Lumberyard Bistro reference scene, demonstrating lighting/rendering quality and a walkable, physics-enabled environment. It is primarily a content/scene project — gameplay logic is a thin layer (`Scripts/`) driving lighting, UI, scalability settings, and prop audio around a large static level (`MainScene.tscn`).

There is no build step, package manager, or test suite for the Godot side — it's an editor project, not a standard software repo. A separate `backend/` folder holds a real Node.js/TypeScript/Prisma/PostgreSQL API (see "Backend" below) that is fully independent of the Godot project and has its own build/test tooling.

## Backend (`backend/`)

A standalone Express + Prisma + PostgreSQL API implementing authentication and session management (register/login/refresh/logout, JWT access tokens + rotating DB-backed refresh tokens, RBAC via a `Role` enum). Wired into the Godot client via the `AuthManager` autoload (see "Auth UI" below). See `backend/README.md` for setup, the endpoint list, and a manual curl walkthrough.

Key design points worth knowing before touching this code:
- Sessions are **not** stateless JWT-only: each login/refresh creates a row in the `Session` table (`backend/prisma/schema.prisma`) storing only a sha256 hash of the refresh token, never the raw value.
- Refresh tokens rotate on every use (`backend/src/modules/auth/session.service.ts`) — presenting an already-used (revoked) refresh token is treated as a compromise signal and revokes every session for that user, not just the one token.
- An expired access token returns `401 { "error": "TOKEN_EXPIRED" }` specifically (distinct from `TOKEN_INVALID`) so a client knows to call `/auth/refresh` rather than immediately bouncing to login.
- Commands: `cd backend && npm run dev` (server), `npm test` (vitest + supertest integration tests against a real Postgres via `docker compose up -d`), `npx prisma migrate dev` (schema changes), `npm run seed` (creates `admin@example.com` / `user@example.com` dev accounts), `npm run build` (tsc to `dist/`).
- Single test: `npx vitest run tests/auth.integration.test.ts -t "<test name>"`. Copy `.env.example` to `.env` first.
- The Godot client reaches the API through `AuthManager.BASE_URL` (hardcoded to `http://localhost:4000` in `Scripts/AuthManager.gd`). If you change the backend port, change it there too.

## Running the project

- Requires Godot 4.4+ (engine binary is external to this repo, e.g. `~/Documents/Godot_v4.7.2-stable_linux.x86_64`).
- Open the project: `godot --path . -e` (editor) or run directly: `godot --path . --scene res://MainScene.tscn`.
- Entry point is `res://MainScene.tscn` (set via `run/main_scene` in `project.godot`).
- On Linux hybrid-GPU laptops (Intel iGPU + NVIDIA), launch with `prime-run` to force the discrete GPU — this scene is GPU-heavy (SDFGI, physical light units, SSR/SSIL, soft shadows, TAA) and will crawl on an iGPU.
- There are no automated tests; verification is done by running the scene in-editor or via an exported `Build/{Linux,Mac,Windows}` binary and checking visually/interactively.

## Architecture

### Scene composition
`MainScene.tscn` is a single large scene assembled from many instanced sub-scenes (not a scripted scene graph): `Level Geometry` (Sections 01–05 + Ground, each an instanced `.tscn`/mesh), `Props`, `Patches` (collision blockers, window panes, decorative props, physics test cubes), `Night Lights` (street lamps), `Reflection Probes`, `Audio`, and `Foliage Areas`. Most of these instanced pieces live under `Scenes/SectionNN/` and have no script logic of their own — behavior is driven by the small set of scripts in `Scripts/` attached to a few key nodes.

### The `UI` node is the hub
`Scripts/UIController.gd` (attached to the `UI` node, instanced from `Scenes/UI.tscn`) is the central controller. It holds `@export` references to most of the scene's controllable actors (sun light, `WorldEnvironment`, night light groups, lamp meshes/materials, day/night audio players) and exposes two data-driven resources injected via the inspector:
- `settings: ScalabilitySettings` — quality presets (see below)
- `lighting_scenarios: LightingScenarios` — time-of-day presets (see below)

Any other script that needs to trigger a lighting or quality change does so *through* the `UI` node's exported fields rather than owning that state itself (see `LightChangeUtil.gd`, which holds an `@export var UI: UIController` and calls back into `UI`'s fields).

### Lighting scenario system (Resource-driven, not hardcoded)
- `Scripts/Lighting.gd` — a `Resource` describing one time-of-day state: sun `rotation`/`temp`/`lux`, `sky_nits`, `night_lights` flag, and exposure params.
- `Scripts/LightingScenarios.gd` — a `Resource` bundling four `Lighting` instances: `dusk`, `noon`, `afternoon`, `night`.
- `Resources/LightingScenarios.tres` is the actual data (see `Resources/LightingScenariosNote.md` for the "filmic" non-physical rationale behind the chosen values — realistic sun angles would leave the level in shadow since it's surrounded by buildings).
- `UIController._on_time_selected()` / `apply_time()` smoothly lerps between two `Lighting` states over `TIME_CHANGE_DURATION` (4s), cross-fading day/night ambience and music, toggling street-lamp visibility and shadow casting, and swapping the directional shadow atlas resolution/emission materials at the halfway point.
- `Scripts/LightChangeUtil.gd` is an editor `@tool` script (see the "Light Change Utility" node) that lets you **instantly** snap to a lighting scenario from the editor via inspector buttons (`@export_tool_button`) — useful for authoring/tuning without waiting for the runtime lerp.

### Scalability/quality system (same Resource pattern)
- `Scripts/Settings.gd` — a `Resource` describing one quality tier: `sun_angle`, `ssr`/`ssao`/`ssil`/`sdfgi` toggles, `night_shadows`, MSAA/FXAA/3D-scaling modes.
- `Scripts/ScalabilitySettings.gd` — bundles `low`/`normal`/`high` `Settings` instances.
- `Resources/ScalabilitySettings.tres` is the actual data.
- `UIController._on_quality_selected()` / `apply_settings()` applies a tier directly (no lerp) by toggling `WorldEnvironment.environment` flags and calling `RenderingServer.viewport_set_*` for MSAA/AA/3D-scaling.
- Resolution scaling is independent of quality tier: `UIController._on_res_selected()` sets a target vertical resolution and `_on_viewport_resize()` computes the corresponding `viewport_set_scaling_3d_scale` ratio (used with `scaling_3d/mode=2` = FSR2, set in `project.godot`).

### Prop audio system (3-part collaboration)
Physics-enabled props that should make impact/scrape sounds compose three scripts:
1. `Scripts/PropAudioPlayer.gd` — sibling node holding sound arrays and thresholds; on `_ready()` it dynamically assigns `Scripts/PropAudioPlayerHelper.gd` as the script of its parent `RigidBody3D` (`parent_with_helper.set_script(...)`) so the parent forwards `_physics_process`/`_integrate_forces` calls back into it.
2. `Scripts/PropAudioPlayerHelper.gd` — the forwarding shim installed onto the `RigidBody3D` parent.
3. `Scripts/PropAudioStreamer.gd` — a disposable `AudioStreamPlayer3D` (from `Scenes/PropStreamPlayer.tscn`) that plays one stream and frees itself when done; instantiated per impact so overlapping impacts don't cut each other off.

Impact loudness is derived from `_integrate_forces` contact impulse relative to `impulse_force_ceiling_for_prop_impact_play`; continuous scrape sound loops and fades based on contact velocity vs. `VELOCITY_CEILING_FOR_SCRAPE_PLAY`.

### Foliage rustle audio
`Scripts/FoliageArea.gd` (on the `Foliage Areas` node) tracks overlapping physics bodies itself (rather than relying on `body_exited` signals, which can misfire during fast movement) by diffing `get_overlapping_bodies()` every `_physics_process` against its own `collider_audio_pair` list. Volume attenuates based on the colliding body's velocity (linear or angular, whichever is greater, or `CharacterBody3D.get_real_velocity()` for the player).

### Player character
The player is the third-party `Godot-Human-For-Scale/Human-For-Scale.tscn` addon (drag-and-drop character controller, first/third person, sprint/jump/noclip/flashlight/physics-gun) — it is not custom code in this repo; see `Godot-Human-For-Scale/README.md` for its controls. Don't modify it in place for project-specific behavior; prefer composing around it.

### VR mode (`VRPlayer`)
`Scenes/VRPlayer.tscn` + `Scripts/VRPlayer.gd` is an OpenXR rig (XROrigin3D, camera, two controllers) instanced next to `Human-For-Scale` in `MainScene.tscn`. OpenXR is enabled in `project.godot` (`[xr]`). If no runtime is running, the rig frees itself on `_ready`. When a runtime is present, it waits for an `AuthManager` login or session restore, because the 2D login modal can't be seen in a headset. It then frees the desktop player, sets `use_xr`, and replaces FSR2 with bilinear scaling. Movement: left stick walks relative to the head, right stick snap-turns, and arrow keys stand in for the stick on simulated runtimes.

In VR the `UI` node is reparented into a SubViewport on a 3D panel. The left menu or B/Y button toggles the panel. A laser on the right hand turns its hit point into mouse events pushed into that SubViewport, and the trigger clicks. Because of this move, `UIController` targets `main_viewport` (the root) and never `get_viewport()`, and it skips 3D scaling changes while `use_xr` is on. Logging out or a session expiring turns `use_xr` off so the 2D login screen shows on the desktop window, and logging in again re-enters VR.

### Auth UI (`AuthManager` + `LoginScreen`)
`Scripts/AuthManager.gd` is the project's first autoload singleton (registered in `project.godot`) — the only code that talks to the `backend/` API or touches local session state. It owns the access/refresh tokens, the current user dict, an `HTTPRequest` + `Timer` pair (both `PROCESS_MODE_ALWAYS` so they keep working while the game is paused), and persists only the refresh token (never the access token or password) to `user://session.cfg` via `ConfigFile`. Refresh tokens rotate on every use, mirroring the backend's session design — `AuthManager` overwrites its stored token with the rotated value from every `/auth/refresh` response.

`Scenes/LoginScreen.tscn` + `Scripts/LoginScreen.gd` is a modal gate instanced as a sibling of `UI` in `MainScene.tscn`. It drives itself purely off `AuthManager` signals (`session_restored`, `login_succeeded`, `session_expired`, etc.) and blocks the game via `get_tree().paused = true` — since no other node in the project overrides `process_mode`, pausing alone freezes the player controller and `UIController` by inheritance, with no changes needed to either. It sets `Input.mouse_mode = MOUSE_MODE_VISIBLE` on open but deliberately does **not** restore it on close — the Human-For-Scale controller re-captures the mouse on its own next unpaused tick, which is how the modal coexists with that addon without editing it. On launch it attempts a silent `/auth/refresh` before showing the login form, so a returning player skips straight past it.

The modal's dark rounded look comes from shared `StyleBox` resources in `Materials/` (`panel_dark_rounded.tres`, `field_dark_rounded{,_hover,_focus}.tres`). Reuse them for new auth UI rather than styling inline. Each register-only field has a matching `*_label` export, and `_apply_mode()` toggles the label and the field together.

`UIController.gd` has a small `account_label`/`logout_button` pair wired to the same `AuthManager` signals, proving the round-trip end-to-end in the existing HUD rather than just closing the modal.

### Mesh/asset import conventions
See `Meshes/Mesh_Guide.md` for the exact Blender/import steps used for collision-occlusion meshes (`*_ColOcc.glb`: generate physics, Mesh+Occluder occluder type, Trimesh shape) versus prop meshes (`*_Props.glb`: dynamic light baking, meshes extracted for per-instance RigidBody creation).

## Gotchas

- After first opening the project in the editor, Godot's importer will modify hundreds of `*.res`/`.import` files — this is expected churn from the importer, not real changes, and is safe to discard (per `README.md`).
- `.godot/` (editor cache) and `Build/*` (export binaries) are gitignored; don't try to hand-edit anything under `.godot/`.
- Audio loudness targets are documented in `Audio/ReferenceVolumes.md` (e.g. footsteps -28 dB RMS, ambient -48 dB RMS) — match these when adding new prop/ambient sounds rather than picking arbitrary levels.
- `TOURORA SDS.docx` in the repo root is an unrelated academic Software Design Specification for a separate FYP project ("Tourora", a 3D virtual tour platform) that reuses this project's scene/UI as mockup screenshots — it is not documentation for this codebase.

## Git conventions

- Commits are authored by the user only. Do not add `Co-Authored-By` or session-attribution trailers.
- Run commit messages and any written summaries through the `/the-humanizer` skill before finalizing.
