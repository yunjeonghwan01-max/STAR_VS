# KINETIC profile: STAR_VS

Facts about this project only. The process is the global `kinetic` skill (`~/.claude/skills/kinetic/`).

## Project
- 2D boss fight, Godot 4.7, side view, pixel art, 60 Hz, sheets at 30 fps (1 cell = 2 attack frames). Renderer: Compatibility.
- Repositories: GAME (this one), `ANIM=../STAR_VS_Anim_Lab/STAR_Animation_Lab`, `VFX=../STAR_VS_VFX_Lab`. Commit each separately.
- Read: `docs/design/combat_grammar.md`, `plyin.md` or `boss.md`, `glossary.md`; attack nodes in `actors/**/<actor>.tscn`, numbers in `<actor>_tuning.cfg` (startup, active_frames, recovery, Hitbox).
- Log: `docs/design/iteration_log.md`. Job cards: `docs/design/kinetic/<attack>.md`. Director's summary: `docs/design/pipeline_plan.md` section 6.
- Report: **바뀐 것 / 해볼 것 / 주의**, Korean, no code.
- `AI_comu/` holds other people's reference art: never upload or commit it. Names and places for new files: `docs/naming.md`.

## Characters and style

| Character | Visual grammar | Original art | Cell | Limits |
|---|---|---|---|---|
| Plyin | 4/8-point sparkle star, prism light blue and white | `ANIM/references/plyin_original.png`, idle key `ANIM/comu/BZ/keys/idle.png` | 224×204, pivot (113,196), ground y 196, faces left, 1 px = 1 game px | 48-colour palette; head never rotates |
| RAVIAX | burst star 💥, flame red and yellow | sheets in `assets/` | per sheet | no split parts: `keypose.py` cannot pose him. Key poses need the director's own sheet, cleaned with `toolkit/sheet_metrics/sheet_cleanup.gd` |

Bright light on a light background needs a navy outline or a solid body. Hard silhouettes, no realistic smoke.

## Tools

Run from the GAME root in Git Bash with
`export PYTHONUTF8=1 PYTHONDONTWRITEBYTECODE=1 K=.claude/kinetic/kinetic.py ANIM=../STAR_VS_Anim_Lab/STAR_Animation_Lab VFX=../STAR_VS_VFX_Lab GODOT="$LOCALAPPDATA/Godot/Godot.exe"` (repeat in every call; variables do not persist).

| Slot | Command | Good result |
|---|---|---|
| environment check | `python $K doctor` | no `MISS` |
| pose preview | `(cd $ANIM && python scripts/keypose.py sticks characters/<c>.json)` | `[OK]`, `<out>/sticks.gif` + `sticks.png` |
| sword (B style) | keys and in-betweens without the sword, `"sword": [pommel, tip]` per pose in the keys JSON; `python toolkit/sheet_metrics/plyin_lx_sword.py <keys.json> [<between.json>]` → `<out>/sword/` + `muzzle.json` (sword cross per frame) | no `[CUT]` on frames you use |
| key pose | `(cd $ANIM && python scripts/keypose.py build characters/<c>.json)`, free, 3 s | `[OK]`, `<out>/review.png`, `keys/<POSE>.png` |
| director poses Plyin by hand | `$ANIM/run_joint.cmd` (Blender doll, JoInT tab), free, 1 s a draft | `output/plyin_joint/pose_NNN.json` + `.png`; check: `python scripts/joint_preview.py characters/plyin_joint.json` → `[OK]` |
| in-between | PixelLab `animate_image_pixminimax` (skill's `references/pixellab.md`), view `side`, direction `south-west` | |
| ↳ download | `python $K fetch $ANIM/characters/<ib>.json <frame_count> <tag>=<job_id>` | `OK <tag>` |
| ↳ judge | `python $K strip $ANIM/characters/<ib>.json <tag> ...` | look at `<out>/strip.png` |
| restore + export + import (body) | `python $K build $ANIM/characters/<ib>.json $ANIM/exports/<e>.json` (`-` = no in-betweens) | `[OK]` twice, `[LabSync] 완료` |
| import (effect), or go back | `"$GODOT" --headless --path . -s res://toolkit/lab_sync/lab_sync.gd -- <id> [release_id]` | `[LabSync] 완료` |
| blockout | `ShapeVfx` (`combat/effects/shape_vfx.gd`: SLASH THRUST RUSH BEAM GATHER BURST RING SHIELD STREAK × PRISM/FLAME) as `StartupVisual` / `Visual` or `active_vfx`; sizes itself from the Hitbox | |
| effect shape | PixelLab `vfx_workbench`, free | |
| split one grey sheet into colour layers | `python $K split <export.json> <folder>` → rim (1 px ring, for a dark outline), body (greys), core (pure white) | three `.json` for `pack` |
| effect package | `python $K pack <id>/<rev> "<title>" <seg:a-b,...> <layer>=<sheet.json> ... [add=<layer>]`; re-check: `"$GODOT" --headless --path $VFX/studio --script res://tools/check_pack.gd -- <id>/<rev>` | `[정상]` |
| colour | director: `VFX/Open_VFX_Lab.cmd` → pick the effect at the top left → colours → name → **채택본 저장**. Only when the director hands colour over: `"$GODOT" --path $VFX/studio res://tools/Adopt.tscn -- --pack=<id>/<rev> --name=<이름> --color=<target>:#RRGGBB,...` (needs a window) | new folder in `VFX/releases/<id>/<rev>/`; `RELEASE` line |
| film | `python $K film <Attack> [boss] [air=150] [gap=110] [crop=x,y,w,h]` | `[Capture] N장`, look at `film_*.png` |
| compare | key `V`, letter at the bottom left; lists in `toolkit/toolkit.tscn` (below) | |
| test | one: `"$GODOT" --headless --path . -s res://<test>.gd`; all: `res://toolkit/run_all_tests.gd` (about 10 min: run in the background) | `OK` / `0개 실패` |

- `film`: the user stands at x 400 facing right, the target `gap` px ahead (default 750), screen 1280×720. Default crop 180,360,420,340; use `crop=180,220,900,480` for the boss, long effects and air attacks. Rows = A and every `V` candidate. A window opens for a few seconds. `<Attack>` = node name under `Combat`; with `boss`, in `boss.tscn` (`O`, `IF`, `BT`…). Use the first attack of a chain.
- Related tests. Body: `combat/sheet_test`, `combat/pose_test`, `combat/a_skill_test`, `toolkit/toolkit_test`. Effect: `combat/sheet_test`, `combat/vfx_test`, `combat/a_skill_test`, `toolkit/toolkit_test`.

## Formats

**Key poses**: docstring of `keypose.py`; start from `characters/plyin_keypose_test.json`, save as `characters/plyin_<attack>_keys_v1.json`. `ms` = phase frames × 16.7. `near_*` = the limb nearer the camera. Joints: pelvis waist chest neck head head_top, {near,far}_{shoulder elbow wrist hand hip knee ankle toe}. Layers: COAT_BACK COAT_FLAPS SHOE_R SHIN_R THIGH_R COAT_MIDDLE SHOE_L SHIN_L THIGH_L TORSO ARM_R HAND_R HEAD ARM_L SHOULDER FOREARM_L HAND_L (R = far, L = near). Drawing ops (`"ops"`):
- pixels: `{"layer": "HAND_R", "replace": true, "origin": ["E:far_hand", -5, -6], "key": {"s": <palette index>}, "rows": ["..ss", ".sss"]}`
- tube: `{"layer": "ARM_R", "op": "sleeve", "replace": true, "path": ["E:far_shoulder", "E:far_elbow", "E:far_wrist"], "width": [11, 9, 8], "ramp": [3, 2, 5, 9, 15], "outline": 10, "outline_light": 15, "noise": 1.2, "ramp_span": 1.9}`
- palette indices: `ANIM/palettes/plyin_original_palette.json`. Hands to copy from: the `HAND_R` / `HAND_L` ops in `characters/plyin_bz_pixel_v1.json` and `plyin_bz_anim_v1.json`.

**In-betweens**: copy `characters/plyin_bz_between.json`.
`{"out": "comu/<ATTACK>/between", "keys": {"IDLE": "...png", "WINDUP": "..."}, "head": <same as BZ>, "transitions": [{"raw": "ab1", "from": "IDLE", "to": "WINDUP"}]}`
Tag = letters of the two keys + take number; add it to `transitions` before `strip`, remove rejected ones before `build`. Results `<out>/frames/<tag>_<n>.png`, n from 1. In `strip`: `to-end` = distance to the end key, `gold` = costume trim, `CUT AT EDGE` = clipped.

**Export**: docstring of `scripts/export_release.py`; example `exports/plyin.bz.body.json`. Segments `ready`, `fire`, `finish`. `frames`, `hold`, `shift`, `muzzle` have one entry per listed frame; `margin` if a shift would cut the drawing. `muzzle` from sticks = joint + `[0, ground_shift]` of `checks.json`. Candidates get their own id (`plyin.lx.body.b`): one id = one fixed folder in the game.

**Effect pack**: `VFX/packs/README.md`. Korean names in `segments[].label`, `targets[].label`. A merged coloured sheet uses `palette.v1`.

**Wiring** (`<actor>.tscn`; keep existing ids, add unique new ones):
```
[ext_resource type="JSON" path="res://assets/temporary/lab/plyin.lx.body/release.json" id="lab_lx_body"]

[sub_resource type="Resource" id="lx_body_sheet"]
script = ExtResource("v_sheet_clip")
release = ExtResource("lab_lx_body")
startup = PackedStringArray("ready:fit")
active = PackedStringArray("fire:fit")
recovery = PackedStringArray("finish:fit")

; in the existing [node name="LX" ...] block:
body_sheet = SubResource("lx_body_sheet")

; new child, with its own SheetClip sub_resource made the same way from the effect's release:
[node name="Light" type="Node2D" parent="Combat/LX"]
script = ExtResource("v_sheet_vfx")
sheet = SubResource("lx_light_sheet")
follow_point = &"muzzle"
```
- `v_sheet_clip` and `v_sheet_vfx` exist in `player.tscn`; in `boss.tscn` add them first (`res://combat/effects/sheet_clip.gd`, `sheet_vfx.gd`).
- Segment modes: `fit` (stretch to the phase, must be alone), `once`, `loop`, `end` (ends exactly with the phase, must be last). Effects: startup `gather:fit`; active `strike:once`, or `open:once, emit:loop, shrink:end`; recovery `after:once`.
- Do not name the effect node `Visual` or `StartupVisual`. `position` is only a small correction; `scale` fits the hitbox; a beam shorter than its hitbox uses `stretch_from` + `reach`; `back = true` draws it behind the body. F2 in the game shows hitboxes.
- The shared hit spark is `Fighter.hit_effect` / `impact_effect`.

**Candidates** (`toolkit/toolkit.tscn`; resources before the first node, properties on node `Toolkit`). Same index = one bundle, `null` = keep the current one. `V` swaps every SheetVfx directly under the attack; an attack with only a `ShapeVfx` has nothing to swap, so wire the new sheet and show both films.
```
[ext_resource type="Script" path="res://combat/effects/sheet_clip.gd" id="cmp_clip"]
compare_attack = &"LX"
compare_sheets = Array[ExtResource("cmp_clip")]([SubResource("cmp_body_b"), null])
compare_effects = Array[ExtResource("cmp_clip")]([null, SubResource("cmp_fx_c")])
```

## Repairs: Plyin key poses (step A4)

| Seen | Fix in the pose's JSON |
|---|---|
| arm should pass in front of the body | `"front": ["ARM_R", "HAND_R"]` (far arm) or `["ARM_L", "FOREARM_L", "HAND_L"]` (near arm) |
| far arm straight although the sticks bend it | it is one rigid piece, shoulder→wrist. Straighten the stick pose, or redraw it with the `sleeve` op above (tested, but the sleeve loses its gold trim) |
| square or cut cuff, wrong hand shape | pixel op at `["E:near_hand", dx, dy]` / `["E:far_hand", dx, dy]` |
| coat hangs although the body rushes forward | on COAT_MIDDLE, COAT_BACK **and** COAT_FLAPS: `{"extra_deg": -28, "bend": [0.4, 4, 60]}` under `"transform"`. Range -20/0.5 (heavy) to -50/0.3 (streaming; pieces may come loose, then `one_body` fails). `extra_deg` alone does almost nothing: `bend` holds the hem down |
| gap at hip or shoulder | move the joint 1–3 px first, then a small op |
| `[LONG]` | a drawn bone is longer than the real one: shorten it |
| `islands_dropped` larger than a coat scrap | the pose tore something off; reduce the bend |
| shoe sinks or floats | `"grounded": true` (standing) / `false` + own y (air) |

Better joints from 3D: pose the JoInT doll (`$ANIM/run_joint.cmd`).

## Budgets and traps

- Effect sheets of one attack ≤ 30 MB of texture memory [임시]. BZ uses 112 MB, the demo PC is unmeasured.
- Texture side ≤ 8192 px in the game (16384 in the LAB). `pack` refuses more.
- Importing a candidate under the normal id replaces the current art.
- Going back to an old release may also need its old segment modes in the `.tscn` (BZ body `20261219-205626-f9a2` needs `fire:loop`).
- A left-facing sheet cannot use `stretch_from`.
- `.cmd` wrappers end with `pause`; call the underlying command instead.
- Godot stops drawing when its window is covered. `toolkit/capture_attack.gd` draws by itself, so missing columns mean a real error: read the printed `ERROR` lines.
- Do not run `film`, `build` or an import while the test run is going: they change the same project.
- Commands over about 8,000 characters are refused by the shell: write long files with the Write tool.
- Stop only processes you started: other Godot windows may be the director's. `project.godot` often has an unrelated editor change: leave it out of commits.
- Generated art stays in `assets/temporary/` until the director accepts it. Effekseer files are not used by the game.

## Proof table (2026-12-25)

| Part | State |
|---|---|
| In-betweens, head restore, timing, import, body comparison with `V` | Proven, adopted on BZ |
| Key poses from sticks (`keypose.py`) | Tested on a wind-up and a lunge, through export and import into a filmed BO hit as candidate B: outfit and head intact. No pose adopted yet; hands and cuffs need touch-up |
| Effect from zero: grey workbench layers → pack → colour → game | LX (#144): one grey sheet split by `split` into rim/body/core, coloured with `Adopt.tscn`, wired and filmed. Colours were Claude's (director delegated); not yet judged in play |
| Effect colour → release → game | Proven on BZ (its drawing came from outside) |
| Effect comparison with `V` | Automated test only |
| A full `both` run | LX (#144): sticks → keys → 3 in-between runs (4 generations) → sword composited per cell → body + effect in game, filmed. Director has not played it yet |
| Light sword on a moving body | LX: keys and in-betweens drawn without the sword, the sword composited per cell (`plyin_lx_sword.py`). Interpolating between two keys leaves the sword off the hands when the generated motion is not linear: use only frames near a key |
| Fast slashes, RAVIAX bodies | Not proven |

## Evidence (iteration log)
#6–#8 text-written motion missed the intent, sticks fixed it · #50 workbench effects already run in the game · #52 exaggerated sticks + approval worked for hit/launch · #60, #64 code shapes follow hitbox size, readability first · #93–#94 Skeleton V3 and outfit transfer damage Plyin's costume (40–60 % of the gold trim lost) · #95 outside sheets stay consistent but come out softer and wider · TASK 07 rotating the head breaks glasses and eyes · #101 memory · #102 pinned keys keep palette and outfit, 8 frames jump · #103 16 ordered frames move evenly; BZ float = 8 px back, 16 px up · #104 adopted · #105 stick→pixel build, grey effect layers.
