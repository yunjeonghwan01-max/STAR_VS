# Body and effect together

Use for a new skill, or when body and effect are each fine but do not belong together.
The two share **one clock** (the attack's phases) and **one point** (`muzzle`).

## Order for a new skill

| # | Step | Uses | Gate |
|---|---|---|---|
| C1 | Contract (below) on the job card | A1 + V1 | |
| C2 | Rhythm: attack node, hitbox, borrowed pose, `ShapeVfx` | A2 + V2 | G1 |
| C3 | Sticks for all poses; say in words where the light will be in each | A3 | G2 |
| C4 | Key poses | A4 | G3 |
| C5 | In-betweens and effect shapes, side by side | A5, V3 | G4 |
| C6 | Body export with `muzzle` filled for every cell; pack of the chosen shape | A6, V4 | |
| C7 | Director colours | V5 | G5 |
| C8 | Wire both, then check the sync list | A7, V6, V7 | |
| C9 | Compare bundles | A8, V8 | G6 |

C5 is the only parallel point: before C4 the strike hand is not fixed, and an effect drawn for the wrong hand is redone.

## Contract (C1)

| Field | Example (BZ) |
|---|---|
| Phases in frames and cells | 18/60/18 → 9/30/9 |
| Which joint carries the effect | far hand |
| That point at the first active frame, cell px (fill in after C4) | 78,58 |
| Angle of the strike | 0° (forward) |
| First active frame: body shows / effect shows | torso starts to snap back / full star and open beam |
| Who moves during active | effect loud, body drifts 16 px |
| Recovery | effect gone in about a third, body still low |

Emphasis: startup = body leads, first active frames = both, rest of active = effect, recovery = body.

## Sync list (C8), read from the film

1. First active column: strike pose **and** largest effect together. If one is late, fix the late one.
2. Effect origin within 4 px of the hand in every column. Constant error → node `position`; changing error → `muzzle`.
3. Effect angle = arm angle (±10°). Otherwise redraw the effect (V3), not the arm.
4. Hit freeze: both stop together. Automatic with SheetClip; a separate AnimationPlayer or timer is forbidden.
5. Interrupted attack: both vanish at once. Same reason.
6. Facing left and right: the same picture mirrored (`film` shows right only; check left in the tests or in play, and say so).
7. The effect hides the strike pose for at most 4 frames.

## Comparing

`compare_sheets[i]` and `compare_effects[i]` are one bundle: B = index 0 of both, C = index 1. `null` = keep the current one. Useful set: B = new body + old effect, C = old body + new effect, D = both new. It shows which half makes the difference. Never more than four letters.

## Fix: which half?

| Complaint | Do |
|---|---|
| 따로 논다 | film, run the sync list, fix only the first failing line |
| 타격감이 없다 | 1) strike on the first active cell? 2) effect peak there too? 3) hitstop and hit spark (tuning: ask) 4) sound (outside this skill, say so) |
| 바꿨더니 전보다 못하다 | bundles B/C/D above, keep the better half |
| 몸만 / 이펙트만 이상하다 | that mode's fix table |

After a change to a key pose: re-check `muzzle`, angle and the sync list. After a change to the effect's pivot: re-check line 2.
