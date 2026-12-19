# Body animation

Paths: ANIM = `../STAR_VS_Anim_Lab/STAR_Animation_Lab`. Commands and formats: `tools.md`.
Method: approved stick poses → the original Idle pixels moved onto those poses → PixelLab fills only between two pinned keys → original head put back → frames picked and timed → fitted to the attack's phases.

Plyin only. RAVIAX has no split pixel parts: for the boss say so, and use the director's own sheets (A4 fallback b) from A5 on.

## New animation

### A1. Intent and cells
1. Write in one line each: what the body does in startup / at the hit / in recovery, and where the force comes from (legs, hips, shoulder).
2. Cells at 30 fps = attack frames / 2, rounded up. Example BZ 18/60/18 → 9/30/9.
3. Poses: IDLE, wind-up, strike (the extreme), recovery. Add a fifth only for a real change of direction. An active of 8 frames or less gets **one** strike pose and no in-betweens inside it.

### A2. Rhythm (G1), only when the attack or its timing is new
Build the Attack node with an existing `pose`, its Hitbox, and a `ShapeVfx` (`vfx.md` V2). Values go in the tuning file. `forge.py film`, tests, then let the director fight with it.

### A3. Sticks (G2)
1. Who draws: a signature skill = the director's rough if given, else your draft. Generic motions = your draft. Read joints off a marked reference only as motion, never copy a design.
2. Write `ANIM/characters/plyin_<attack>_keys_v1.json` (start from `characters/plyin_keypose_test.json`). Set `ms` to the real phase lengths: frames × 16.7.
3. Posing rules:
   - Exaggerate: at game size a pose that looks slightly too strong reads right.
   - One clear line from back foot to leading hand in the strike; the wind-up bends the opposite way.
   - Legs: bend first, travel second. Knees never both straight except in IDLE.
   - Head stays upright; it can move, never rotate.
   - Foreshortening may shorten a bone, never lengthen it (`[LONG]` = fix it).
   - Planted foot: same toe coordinates in consecutive poses.
4. `python scripts/keypose.py sticks <json>` must print `[OK]`. Look at `sticks.png`.
5. **Gate G2**: show `sticks.gif` and `sticks.png`, and in the same question ask for the generation cap. Estimate: a connection that moves legs = 16 frames = 2 generations, a small one = 8 frames = 1; double it for one retry. Four connections ≈ 6–12.

### A4. Key poses (G3)
1. `python scripts/keypose.py build <json>` → `[OK]`. Free, about 3 s.
2. View `review.png`, then each `keys/<POSE>.png` enlarged 4–5×. Compare with IDLE and fix in this order:

| Seen | Fix in the pose's JSON |
|---|---|
| arm should pass in front of the body | `"front": ["ARM_R", "HAND_R"]` (far arm) or `["ARM_L", "FOREARM_L", "HAND_L"]` (near arm) |
| far arm straight although the sticks bend it | it is one rigid piece, shoulder→wrist. Straighten the stick pose, or redraw it with a `sleeve` op on `ARM_R` (`tools.md`; tested, but the sleeve loses its gold trim) |
| square or cut cuff, wrong hand shape | pixel op at `["E:near_hand", dx, dy]` / `["E:far_hand", dx, dy]` |
| coat hangs although the body rushes forward | on COAT_MIDDLE, COAT_BACK **and** COAT_FLAPS: `{"extra_deg": -28, "bend": [0.4, 4, 60]}`. Range -20/0.5 (heavy) to -50/0.3 (streaming; pieces may come loose, then `one_body` fails). `extra_deg` alone does almost nothing: `bend` holds the hem down |
| gap at hip or shoulder | move the joint 1–3 px first, then a small op |
| `islands_dropped` larger than a coat scrap | the pose tore something off; reduce the bend |
| shoe sinks or floats | `"grounded": true` (standing) / `false` + own y (air) |

3. Hand edits in Aseprite are allowed: save under a new name in `<out>/keys/`, palette colours only.
4. Fallbacks, in order: (a) pose the Blender rig (`docs/plyin_rig_v2_guide.md`), read its joints, put them in the same JSON, when depth or foreshortening is wrong; (b) the director's own sheet cleaned with `toolkit/sheet_metrics/sheet_cleanup.gd`; (c) Skeleton V3 only as a rough to look at, never as final (it lost 40–60 % of the gold trim).
5. **Gate G3**: `review.png`. After acceptance these PNGs are frozen.

### A5. In-betweens (spends generations)
1. Write `ANIM/characters/plyin_<attack>_inbetween_v1.json` (format in `tools.md`). For IDLE use `output/plyin_bz_animation_v1_leg/frames/0_IDLE.png`, the untouched original, not the rebuilt one.
2. Connections: IDLE→wind-up, wind-up→strike, strike→recovery, recovery→IDLE. For a fast hit, generate wind-up→strike only to take 0–2 smear frames from it.
3. Upload both keys (`tools.md`), then `animate_image_pixminimax` with:
   - `first_frame_url`, `last_frame_url`; `frame_count` 16 when legs or body travel, else 8; a `seed`; `no_background` true
   - `view: "side"`, `direction: "south-west"`, `subject_description` (hair, coat, trousers; plain words), `initial_pose`
   - `description` = body motion only, **in order**: "First the front knee bends and lifts, then the hips slide back, then the torso leans back and the coat follows late. Empty hands, nothing else appears."
   - Forbidden in the text: light, beam, shoot, slash, sword, magic, names. They create objects.
4. Add each tag to `transitions`; `wait_for_jobs`; `forge.py fetch <inbetween.json> <frame_count> <tag>=<job>`; `forge.py strip <inbetween.json> <tag>`. Update the spent count.
5. Judge the strip:

| Seen | Action |
|---|---|
| `to-end` drops almost to its floor in 1–2 frames, the rest only shakes the coat | pose jumped: 16 frames and a more explicit order |
| `CUT AT EDGE` | do not use those frames; if all along, regenerate with less travel in the text |
| object, glow or extra limb appeared | reject the take; shorten the text |
| skin-coloured lump at an elbow, broken hand | reject those frames only |
| `gold` far below both keys | outfit collapsed: reject |
| face differs | normal; A6 restores it |

One retry per connection (new seed + changed text). Still bad: use fewer frames or none. Key poses alone are a valid result.

### A6. Pick, time, export
1. Choose frames so the eye reads: **legs move first in startup → the torso snaps at the hit → coat late → a hold → recovery does not stand up while the attack still locks**.
2. Write `ANIM/exports/<actor>.<attack>.body.json` (copy `exports/plyin.bz.body.json`), segments `ready`, `fire`, `finish`, cells as in A1.
   - First active cell = the strike key itself or at most 1 frame before it. The hit must not wait for an in-between. (BZ's slow lean over 4 cells is right only for a long beam.)
   - `hold`: uneven. Long on the wind-up peak and the strike, 1 on travel.
   - `shift`: hop or recoil in px. Rise fast, hang, fall accelerating, land at 0 by the end. Keep it small: the hurtbox does not follow it (BZ used 8 and 16).
   - Long active: alternate 2–3 near-identical frames or a 1 px `shift`; a still body under a moving effect looks dead.
   - `muzzle`: where the effect starts (fist, palm, blade tip) per frame, in cell px. From sticks: the joint plus `[0, ground_shift]` from `checks.json`. Between two keys move it linearly.
   - `margin` if a shift would cut the drawing.
3. Candidates need their own ids (`plyin.lx.body.b`), because each id has one fixed folder in the game.
4. `forge.py build <inbetween.json> <export.json>`: every step must succeed, and the printed phase and segment lengths must match.

### A7. Wire, film, test
1. In the actor `.tscn`: JSON ext_resource, SheetClip sub_resource, `body_sheet` on the attack (snippet in `tools.md`). `fit` for all three unless a loop is needed. For candidates leave `body_sheet` alone and use `compare_sheets` in `toolkit/toolkit.tscn`.
2. `forge.py film <Attack>` (`gap=110` for melee, `air=150` for air attacks). Check per column: feet on the floor, no size jump from idle to frame 1, no pop at the end, strike visible on the first active frame, effect origin on the hand.
3. Tests: `combat/sheet_test`, `combat/pose_test`, `combat/a_skill_test`, `toolkit/toolkit_test`.

### A8. Compare (G6) and finish
Tell the director: start, use the attack, press `V` to change A/B/C; the letter is at the bottom left. Then SKILL.md section 5.

## Fix an animation: where to enter

Always film the current state first, name the frame where the problem is, and only then change something.

| Complaint | Likely cause | Enter at |
|---|---|---|
| 갑작스럽다, 뚝 끊긴다 | travel happens in one cell; legs and torso together | A6 (frames, `hold`), then A5 with 16 frames |
| 느리다, 힘이 없다 | too many in-betweens before the hit; strike not on the first active cell | A6: delete frames |
| 떠오르는 느낌이 없다 / 너무 뜬다 | `shift` curve | A6 |
| 뻣뻣하다, 죽어 있다 | hold too long, coat not late | A6, then A5 |
| 자세가 별로다 | key pose | A3 (new sticks, G2) |
| 옷·손이 깨졌다 | key pose drawing, or a bad frame | A4 (key) or the A5 table (frame) |
| 얼굴이 흔들린다 | head not restored | `forge.py build` with the in-between config; read `checks.json` |
| 빛이 손에서 떨어져 있다 | `muzzle` | A6 |
| 박자가 안 맞는다 | frame data or segment modes | ask: change the attack's speed, or only the drawing? |

## Evidence (iteration log)
#6–#8 text-written motion missed the intent, sticks fixed it · #52 exaggerated sticks + approval worked for hit/launch · #93–#94 Skeleton V3 and outfit transfer damage Plyin's costume; changing conditions did not help · #95 outside sheets stay consistent but come out softer and wider · TASK 07 rotating the head breaks glasses and eyes · #102 pinned keys keep palette and outfit; 8 frames jump · #103 16 ordered frames move evenly; snapping the legs looked abrupt, snapping the torso is right · #104 adopted · #105 stick→pixel build without Blender.
