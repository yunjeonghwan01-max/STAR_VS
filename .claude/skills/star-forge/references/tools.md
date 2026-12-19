# Commands, formats, prices, traps

Run from the GAME root in Git Bash with
`export PYTHONUTF8=1 PYTHONDONTWRITEBYTECODE=1 F=.claude/skills/star-forge/scripts/forge.py ANIM=../STAR_VS_Anim_Lab/STAR_Animation_Lab VFX=../STAR_VS_VFX_Lab GODOT="$LOCALAPPDATA/Godot/Godot.exe"` (repeat in every call; variables do not persist).

## Commands

| Purpose | Command | Good result |
|---|---|---|
| environment | `python $F doctor` | no `MISS` |
| stick preview | `(cd $ANIM && python scripts/keypose.py sticks characters/<c>.json)` | `[OK]`, `<out>/sticks.gif` |
| key poses | `(cd $ANIM && python scripts/keypose.py build characters/<c>.json)` | `[OK]`, `<out>/review.png` |
| download a generation | `python $F fetch $ANIM/characters/<ib>.json <frame_count> <tag>=<job_id>` | `OK <tag>` |
| judge raw frames | `python $F strip $ANIM/characters/<ib>.json <tag> ...` | look at `<out>/strip.png` |
| clean + export + import | `python $F build $ANIM/characters/<ib>.json $ANIM/exports/<e>.json` (`-` = no in-betweens) | `[OK]` twice, `[LabSync] 완료` |
| effect pack | `python $F pack <id>/<rev> "<title>" <seg:a-b,...> <layer>=<sheet.json> ... [add=<layer>]` | `[정상]` |
| re-check a pack | `"$GODOT" --headless --path $VFX/studio --script res://tools/check_pack.gd -- <id>/<rev>` | `[정상]` |
| import, or go back | `"$GODOT" --headless --path . -s res://toolkit/lab_sync/lab_sync.gd -- <id> [release_id]` | `[LabSync] 완료` |
| film the real fight | `python $F film <Attack> [boss] [air=150] [gap=110] [crop=x,y,w,h]` | `[Capture] N장`, look at `film_*.png` |
| one test | `"$GODOT" --headless --path . -s res://<test>.gd` | `OK` |
| all tests | `"$GODOT" --headless --path . -s res://toolkit/run_all_tests.gd` | `0개 실패` |

`film`: the user stands at x 400 facing right, the target `gap` px ahead (default 750), screen 1280×720. Default crop 180,360,420,340; use `crop=180,220,900,480` for the boss, long effects and air attacks. Rows = A and every `V` candidate. A window opens for a few seconds. `<Attack>` = node name under `Combat`; with `boss`, in `boss.tscn` (`O`, `IF`, `BT`…). Use the first attack of a chain: follow-ups are filmed with it.

## Formats

**Key poses**: the docstring of `keypose.py` is the spec. Cell 224×204, pivot (113,196), ground y 196, faces left, 1 px = 1 game px. `near_*` = the limb nearer the camera. Joints: pelvis waist chest neck head head_top, {near,far}_{shoulder elbow wrist hand hip knee ankle toe}. Layers: COAT_BACK COAT_FLAPS SHOE_R SHIN_R THIGH_R COAT_MIDDLE SHOE_L SHIN_L THIGH_L TORSO ARM_R HAND_R HEAD ARM_L SHOULDER FOREARM_L HAND_L (R = far, L = near). Drawing ops (`"ops"`, same as `pass2` in `characters/plyin_bz_pixel_v1.json`):
- pixels: `{"layer": "HAND_R", "replace": true, "origin": ["E:far_hand", -5, -6], "key": {"s": <palette index>}, "rows": ["..ss", ".sss"]}`
- tube: `{"layer": "ARM_R", "op": "sleeve", "replace": true, "path": ["E:far_shoulder", "E:far_elbow", "E:far_wrist"], "width": [11, 9, 8], "ramp": [3, 2, 5, 9, 15], "outline": 10, "outline_light": 15, "noise": 1.2, "ramp_span": 1.9}`
- palette indices: `palettes/plyin_original_palette.json`. Hands to copy from: the `HAND_R` / `HAND_L` ops in `characters/plyin_bz_pixel_v1.json` and `plyin_bz_anim_v1.json`.

**In-betweens**: copy `characters/plyin_bz_inbetween_v1.json`.
`{"out": "output/<name>", "keys": {"IDLE": "...png", "WINDUP": "..."}, "head": <same as BZ>, "transitions": [{"raw": "ab1", "from": "IDLE", "to": "WINDUP"}]}`
Tag = letters of the two keys + take number. Remove rejected tags from `transitions` before `build`. Raw frame 0 = the first key; results `<out>/frames/<tag>_<n>.png`, n from 1.

**Export**: docstring of `scripts/export_release.py`; example `exports/plyin.bz.body.json`. `frames`, `hold`, `shift`, `muzzle` have one entry per listed frame.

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
`v_sheet_clip` and `v_sheet_vfx` exist in `player.tscn`; in `boss.tscn` add them first (`res://combat/effects/sheet_clip.gd`, `sheet_vfx.gd`).
Segment modes: `fit` (stretch to the phase, must be alone), `once`, `loop`, `end` (ends exactly with the phase, must be last).

**Candidates** (`toolkit/toolkit.tscn`; resources before the first node, properties on node `Toolkit`):
```
[ext_resource type="Script" path="res://combat/effects/sheet_clip.gd" id="cmp_clip"]
compare_attack = &"LX"
compare_sheets = Array[ExtResource("cmp_clip")]([SubResource("cmp_body_b"), null])
compare_effects = Array[ExtResource("cmp_clip")]([null, SubResource("cmp_fx_c")])
```

## PixelLab

Load tool schemas with ToolSearch first. Upload: `get_upload_url`, run the curl it returns on copies named `a.png`, `b.png`; use the returned `upload:<id>` (kept 3 days).

| Tool | Generations | Use |
|---|---|---|
| `vfx_workbench`, uploads, `get_balance` | 0 | effects |
| `animate_image_pixminimax` at 224×204 | 8 frames 1, 16 frames 2, 24 frames 3 | in-betweens |
| `edit_image_pixen` | 1 | last resort for one hand; check the palette after |
| `estimate_skeleton` | 0.1 | read joints from a sprite |
| `animate_with_skeleton_v3` | 2–4 | rough only |
| `transfer_outfit` | 25 | do not use |

Read `get_balance` before and after and write the difference on the job card. 8 jobs at once. `vfx_workbench export` adds an entry to the account's My effects: export only what is needed, and never delete entries unless asked.

## Traps

- Godot stops drawing when its window is covered. `capture_attack.gd` draws by itself and waits for every attack frame, so missing columns mean a real error: read the printed `ERROR` lines.
- Texture side ≤ 8192 px in the game (16384 in the LAB). `pack` refuses more.
- One id always lands in one game folder: importing a candidate under the normal id replaces the current art.
- Going back to an old release may also need its old segment modes in the `.tscn` (BZ body `20261219-205626-f9a2` needs `fire:loop`).
- A left-facing sheet cannot use `stretch_from`.
- `.cmd` wrappers end with `pause`; call the underlying command instead.
- Commands over about 8,000 characters are refused by the shell: write long files with the Write tool.
- Stop only processes you started: other Godot windows may be the director's.
- Generated art stays in `assets/temporary/` until the director accepts it.
