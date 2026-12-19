# Visual effect

VFX = `../STAR_VS_VFX_Lab`. Commands and formats: `tools.md`.
Method: a blockout sized from the hitbox → white/grey drawings, one sheet per colour → the director colours them in VFX Studio → import → fitted to the attack's phases.

## Parts of an effect

| Part | Where it lives | Job |
|---|---|---|
| gather | SheetVfx segment in `startup` (or `StartupVisual`) | warns, points at the origin |
| strike | SheetVfx in `active` | shows exactly where it hits |
| after | SheetVfx in `recovery` | decays fast; never looks like it still hits |
| impact | the shared hit spark on the target | used by many attacks: do not change it for one |

## New effect

### V1. Brief
Write: the shape in one sentence; the owner's grammar (Plyin sparkle star + prism, RAVIAX burst star + flame); hitbox size and centre; phases in frames; what must stay visible; the colours (2–3 layers: outer, body, core). Budget: all sheets of the attack ≤ 30 MB of texture memory [임시] (width × height × 4 per layer; `forge.py pack` prints it).

### V2. Blockout (G1)
If the attack has no effect yet, add a `ShapeVfx` (`combat/effects/shape_vfx.gd`: SLASH THRUST RUSH BEAM GATHER BURST RING SHIELD STREAK × PRISM/FLAME) as `StartupVisual` / `Visual` or `active_vfx`. It sizes itself from the Hitbox. It is also the fallback that stays if the new art fails.

### V3. Shape (G4), free
1. `vfx_workbench` `start --fps 30`, then `render` with a full recipe. Fixed choices:
   - canvas = hitbox + room, ≤ 1024; `origin` = the point that will sit on the hand (it becomes the pivot). The effect goes to the **right**.
   - `"outline": {"mode": "none"}`, `"tones": 4`, `"detail": 0.2`, no sprite, no dithering.
   - `"ramps": {"main": ["#787878", "#a8a8a8", "#d8d8d8", "#ffffff"]}` and only this ramp. Colour is the director's, in Studio.
   - `frames` = the cells needed over all segments (attack frames / 2 at 30 fps) + 1 blank last frame.
2. Timing: biggest in the first 1–2 strike frames, then shrink. Hard silhouettes, 2-frame holds. No smoke clouds, no soft fog.
3. Layers that fit: slash = `arc` profile `slash`; star = `rays` count 4 or 8, jitter 0; beam = `beam` angle 90; gather = `particles` converge; debris = `particles` sparkle (Plyin) or chunk/streak (RAVIAX); flame = `flame`/`puffs`; anything else = `shape` with points. `describe recipe` lists every field.
4. Look at all frames. Fix: blank tail (raise the `life` ends), mud (fewer layers), cut at the edge (canvas), unreadable at 1×.
5. Make 2–3 clearly different shapes (not sizes). Export each as a whole and give the director the GIFs. **Gate G4.**

Working recipe (tested): canvas 320×240, 10 frames, origin [110,130]; `arc` x100 y130 radius 95 start -110 sweep 190 thickness 34 soft 0 squash 0.85 taper 40 head 0.35 tail 0.3 life [0,0.8]; `rays` x205 y135 count 4 length keys 20→60→0 width 14 life [0.15,0.7]; `particles` burst sparkle count 10 together speed 80 spread 130 size [3,9] life [0.2,1]; all `z: front`.

Other sources, same next step: a sheet the director made or had made (white/grey layers, or one merged coloured sheet → `palette.v1`, see `VFX/packs/README.md`), or a code-drawn effect when it must react to the fight each frame (stay with `ShapeVfx`, skip V4–V6).

### V4. Pack
1. From the chosen step make one render per colour layer with every other layer `enabled: false`, and `export` each with a generic name. Same canvas, frames and fps for all.
2. `forge.py pack <id>/v1 "<title>" gather:0-9,strike:9-13,after:13-18 outer=<url>.json core=<url>.json add=outer`
   Order = back to front. `add=` for glow layers only: pure light vanishes on a bright background, so keep the main body normal. Use the `.json` files of the export reply (folder URL + file name).
3. It must print `[정상]` and the memory size. Give Korean names in `effect.json` (`segments[].label`, `targets[].label`), then re-check the pack.

### V5. Colour (G5), the director's hands
Ask them to: open `Open_VFX_Lab.cmd` → 1 → pick the effect at the top left → change colours → name it → **채택본 저장**. Never press it for them. Done when `VFX/releases/<id>/<rev>/` has a new folder.

### V6. Import and wire
1. Import `<id>` (`tools.md`).
2. Add a `SheetVfx` node as a child of the Attack (snippet in `tools.md`). Do **not** name it `Visual` or `StartupVisual`. One node draws all three phases.
   - `startup = ["gather:fit"]`; `active = ["strike:once"]` for short hits, `["open:once", "emit:loop", "shrink:end"]` for long ones; `recovery = ["after:once"]`.
   - `follow_point = &"muzzle"` when the attack has a `body_sheet`; `position` is then only a small correction.
   - `scale` so the drawing covers the hitbox: never smaller than it hits, at most about 15 % larger.
   - A beam shorter than its hitbox: `stretch_from` + `reach`.
3. Turn off the blockout for this attack (keep its scene file).

### V7. Film and test
`forge.py film <Attack>`, once at a distance and once with `gap=110`. Check: strike visible on the first active frame; nothing left that looks dangerous after active; both bodies readable; origin on the hand in every cell; readable on the bright and the dark side of the arena. Tests: `combat/sheet_test`, `combat/vfx_test`, `combat/a_skill_test`, `toolkit/toolkit_test`.

### V8. Compare (G6) and finish
Candidates: own ids (`plyin.lx.b`), listed in `compare_effects` of `toolkit/toolkit.tscn`. `V` swaps every SheetVfx directly under that attack and keeps position and scale, so candidates need the same cell scale and pivot meaning. An attack that only has a `ShapeVfx` has nothing to swap: wire the new sheet and show both films. Then SKILL.md section 5.

## Fix an effect: where to enter

Film the current state first and name the frame.

| Complaint | Enter at |
|---|---|
| 색이 별로다 | V5: open Studio, adopt again, import. No code |
| 약하다, 안 보인다 | V3: bigger first 2 frames, brighter core. If it is only size: `scale` in V6 |
| 판정이랑 안 맞는다 | V6 `position`/`scale`/`reach`; F2 in the game shows the hitboxes |
| 늦게 나온다, 질질 끈다 | V6 segment modes; then V3 timing |
| 캐릭터를 가린다 | V3: thinner body layer, room around the origin; or node `back = true` |
| 손에서 떨어진다 | body `muzzle` (animation A6) or `follow_point` |
| 모양이 싫다 | V3 with a new revision `v2` |
| 플라인/보스 같지 않다 | V1: grammar, then V3 |

A drawing change is always a new revision; Studio carries the old colours over.

## Evidence (iteration log)
#50 workbench effects already run in the game · #60, #64 code shapes follow hitbox size, readability first, navy outline for light on light · LAB 02/03 hard silhouettes and no smoke read best; additive white disappears on bright backgrounds · #101 BZ uses 112 MB of textures, about 60 % of the arena, demo PC unmeasured · #105 grey workbench layers pass the Studio check. Effekseer files are not used by the game.
