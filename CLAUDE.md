# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

@AGENTS.md

Shared development workflow, approval/risk policy, reporting format, vibe-workflow rules, and Godot collaboration principles are defined there and apply here too. Use Claude Code's Plan Mode selectively for complex or high-risk work per that policy — it is not required for every task.

## Project overview

**STAR_VS** (working title) is a 2D action **boss-fight Vertical Slice** built in Godot 4.7, to be demonstrated at school. Deadline: **early January 2027** (postponed from 2026-12-21; exact date TBD). Scope: **exactly one boss fight** — Plyin (the player, a being of light) vs. the King of Explosions (the boss, name TBD).

The goal is not an average, "decent" game: the creator's own artistic identity must be visible in it. The creator works as **director and playtester** through natural language; Claude handles code, scenes, art (PixelLab), and audio (ElevenLabs).

Before any gameplay, art, or audio work, read `docs/design/README.md` (index of vision, combat grammar, characters, glossary, roadmap, open questions).

The project was created from the IBBD Prototype Base template. The template's folder architecture, Scene Tree vocabulary, developer toolkit, and combat pipeline are kept as-is; game-specific systems are added on top.

Engine settings worth knowing:
- The effective renderer is **Compatibility** (`renderer/rendering_method="gl_compatibility"`), even though `config/features` still lists `"Forward Plus"`.
- 2D physics uses Godot's default 2D engine. `3d/physics_engine="Jolt Physics"` only affects 3D.

## Running and editing

Open and run the project through the Godot 4.7 editor (`.vscode/settings.json` holds the editor path for the VS Code Godot extension; adjust it per machine). The main scene is `app/main.tscn` (set via `run/main_scene` in `project.godot`, referenced by UID).

To sanity-check the project from the terminal (replace `godot` with the local Godot 4.7 executable):
```
godot --path . --headless --import   # parse/import all resources
godot --path . --headless --quit     # load the project and exit
```

Small headless self-checks exist (listed in `docs/structure.md` section 5; run each with `godot --path . --headless -s res://<path>`). Add one where it catches a real regression (e.g. combo/cancel timing); don't build a test framework for its own sake.

## Tools available to Claude

- **Godot MCP** (`addons/godot_mcp/`, enabled in `project.godot`): editor/runtime control. It is tooling, not game content — leave it out of the folder conventions in `docs/structure.md`.
- **PixelLab MCP**: pixel-art characters, animations, effects. Follow `AGENTS.md` section 8 and the visual rules in `docs/design/`.
- **ElevenLabs MCP**: sound effects, voice, music. Same rules.

Check that a tool is actually available before relying on it; if it is not, say so instead of silently substituting.

## Project structure

The structure rules — folder responsibilities, file/node/input naming, Scene Tree vocabulary and presets, the combat pipeline contract, collision layer principles, engine-constraint exceptions — are defined in **`docs/structure.md`**. Read it before adding or restructuring scenes, scripts, or resources, and update it when the structure changes.

Key points (details in `docs/structure.md`):
- Top-level folders are fixed by responsibility: `app/ actors/ combat/ world/ levels/ ui/ camera/ managers/ toolkit/ core/ assets/`. Empty ones hold a `.gitkeep`; delete it once a real file lands there. Never group files by type (`_scenes/`, `_scripts/`) or in a catch-all `systems/`.
- Pre-created folders do not license pre-created content: no empty role nodes, empty level scenes, or speculative Manager/Component scripts.
- A scene and its script share a basename (`player.tscn` + `player.gd`); files are `snake_case`, nodes are `PascalCase`, input actions are `player_*` (gameplay) or `tool_*` (developer tools). Move `.uid` (scripts) and `.import` (images) files together with their source file; never hand-edit them. Do not hard-code another file's `res://` path in scripts: inherit via `class_name`, and take scenes as `@export var ...: PackedScene` assigned in the `.tscn`.

## Architecture

`app/main.tscn` is a plain `Node` shell. It holds the current level instance and the `Toolkit`. Level content (TileMap, actors, world objects) never goes directly into Main.

`toolkit/toolkit.tscn` (`toolkit/toolkit.gd`) is a `CanvasLayer` that provides an always-on developer toolkit, independent of the game's pause state (`process_mode = PROCESS_MODE_ALWAYS`). It listens for dedicated `tool_*` input actions and currently supports:
- `tool_toggle_hud` — show/hide the debug HUD
- `tool_restart` — reload the current scene
- `tool_pause` — toggle `get_tree().paused`

The debug HUD (`toolkit/debug_hud.gd`) renders FPS, frame time, and current scene name every frame. Debug tools useful for this game (e.g. reset boss HP, force boss phase, fill ultimate gauge) belong here as further `tool_*` actions.

All damage flows through one path, provided in `combat/components/`: `HitboxComponent` → `HurtboxComponent.receive_hit(hitbox)` → `HealthComponent.take_damage()`. Attackers own a `HitboxComponent` that carries the hit properties (damage, hitstun, knockback, hitstop) and is toggled via its `active` flag (it dedupes per `reset_hits()`); actions run through `Fighter` (`combat/fighter/`, shared body of Plyin and the boss) and `Attack` (`combat/attacks/`, frame-data phases); defenders own `Combat/Health` + `Combat/Hurtbox` (with the `health` export wired) and react only through the `hit_received` / `damaged` / `died` signals — actor scripts have no `take_damage()`, and targets are never looked up via `area.owner` or `has_method()`. Keep the components' API and behavior stable; game-specific attack logic belongs in the game's own actors/abilities.
- Game mechanics layered on top of a hit (Posture gauge, hitstun/launch, combo decay, burn) react to these signals or are carried by the attacker; they must not fork a second damage path.

Actors follow the vocabulary in `docs/structure.md`: `Visual` (only this flips with facing), `BodyCollision` (the `CollisionShape2D` itself — direct child of the body), `Combat`, and `Sensors` / `Components` / `Audio` only when actually needed. An actor-specific skill lives in `actors/<actor>/abilities/<name>/` and moves to `combat/` only once a second user exists.
- Plyin and the boss are designed with the **same kit grammar** (O / 3 skills / ULT / unique mechanic, see `docs/design/combat_grammar.md`). Shared kit logic (skill slots, cancel windows, Posture gauge) is the "second user" case: once both actors need it, extract it into `combat/` instead of duplicating it.

To add a new level, create it under `levels/<name>/` with the level vocabulary (`World`, `Actors`, `Projectiles`, `Effects` as needed) and instance it as a child of `Main` in `app/main.tscn`. Runtime projectiles/effects are added to the level's `Projectiles` / `Effects` containers, not to the spawner's parent. The boss arena is a single-screen rectangle (FL reflects off its edges; BZ spans its full width).
