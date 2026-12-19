---
name: star-forge
description: Make or fix an attack's body animation, its visual effect, or both together for STAR_VS (Plyin, RAVIAX), from idea to adopted in-game art. Use when the director asks to create, replace, retime or repair a skill's motion, pose, in-betweens, beam, slash, hit light, colour or sync between body and effect ("BZ 다리가 갑작스러워", "LX 베기 새로 만들자", "이펙트가 약해"). Not for damage/frame-data balance, AI behaviour, sound or background art.
argument-hint: "[애니|이펙트|둘다] <기술 이름> <원하는 것 또는 걸리는 점>"
---

# star-forge (provisional name)

One process for three jobs. The director decides WHAT; you run every step below, stop only at the gates, and never skip a check.

## 1. Route

| Request is about | Mode | Read before acting |
|---|---|---|
| pose, body, legs, coat, motion, weight | `anim` (애니) | `references/animation.md` |
| light, beam, slash trail, colour, size of the effect | `vfx` (이펙트) | `references/vfx.md` |
| a new skill, or body and effect do not match | `both` (둘다) | `references/combined.md` first, then the two above |

No mode word given: infer it from the table. Always also read `references/tools.md` (commands, formats, prices, traps).
Then decide **new** or **fix**. Fix = the attack already has accepted art: enter at the step named in the fix table of that reference, not at step 1.

## 2. Before step 1

1. `python .claude/skills/star-forge/scripts/forge.py doctor`. Any `MISS` = stop and say what is missing.
2. `git status --short` in GAME and both LABs. Changes you did not make stay untouched and uncommitted.
3. Read the attack: its node in `actors/**/<actor>.tscn`, its section in `<actor>_tuning.cfg` (startup, active_frames, recovery, Hitbox), the Attack exports, and its description in `docs/design/plyin.md` or `boss.md` + `combat_grammar.md`.
4. Open or create the job card `docs/design/forge/<attack>.md` (section 6). If one exists, resume at its first unfinished step.

## 3. Gates (the only places the director is needed)

| Gate | Show | Ask | Never do before it |
|---|---|---|---|
| G1 박자 | the blockout, playable in game | is the rhythm right? | draw final art |
| G2 자세 | `sticks.gif` (real time) + `sticks.png` | are these poses right? + the generation cap, in the same question | spend any generation |
| G3 키포즈 | `review.png` | accept, or which pose is off | generate in-betweens |
| G4 모양 | 2–3 effect shapes (GIF) | which shape | build a pack |
| G5 색 | VFX Studio open on the pack | pick colours, press **채택본 저장** | import the effect |
| G6 실전 | `V` in the game, A = current | which letter, or what bothers you | replace the default |

- `anim` uses G1 G2 G3 G6, `vfx` G1 G4 G5 G6, `both` all. Skip G1 when the attack's timing already exists and is not being questioned. A fix keeps only the gates from its entry step on.
- A fix that skips G2 but needs generations still asks for a cap first.
- Ask one question per gate, about what is seen or felt, never about files. Give your recommendation.
- Work that does not depend on an open gate continues while you wait.
- Approval of one gate, or of one generation cap, does not carry over to another attack.

## 4. Hard rules

1. Accepted key poses are read-only. A changed pose is a new file name and goes through G3 again.
2. Never overwrite raw generations, adopted releases or packs that have a release. New revision instead.
3. Never spend more PixelLab generations than approved. Count them on the job card. `vfx_workbench`, uploads and `get_balance` are free.
4. Upload only our own art, with neutral file names (`a.png`) and generic job names. No project, skill or personal names. Reference works and `claude_comu/` are never uploaded.
5. Art follows `combat_grammar.md`: Plyin = 4/8-point sparkle star, prism light; RAVIAX = burst star, flame. Readability of both fighters beats decoration.
6. Frame data belongs to the attack. Art is fitted to the phases; never change startup/active/recovery, damage or hitbox to suit a drawing without the director's word.
7. Look at every image a command tells you to LOOK AT before going on. Numbers passing is not enough.
8. Never say it feels good. Say what you saw and what is unchecked.
9. Speed and impact win over smoothness. If in-betweens soften a hit, remove frames.
10. Same complaint twice on one item: stop tweaking, make 2–3 clearly different candidates.
11. A step fails twice for the same reason: stop, report the cause, offer the fallback in that reference. Do not adopt a poor result to finish.

## 5. Finish (after G6 says "이걸로")

1. Make the chosen candidate the default under the normal id, empty `compare_sheets` / `compare_effects`, delete candidate folders from `assets/temporary/lab/`. Keep their LAB sources.
2. `forge.py film <attack>` once more, then the full test run (`references/tools.md`). All must pass.
3. Entry in `docs/design/iteration_log.md`; close the job card; commit GAME and each touched LAB separately. Stage files by name. Do not push.
4. Report in Korean, no code: **바뀐 것 / 해볼 것 / 주의** (include generations spent and anything unchecked).

## 6. Job card

```
# <기술> — 애니|이펙트|둘다 — 새로|고침
- 요청 (그대로): "..."
- 실행 조건: 지상|공중, 거리, 앞뒤 기술
- 박자: 선딜 N / 판정 N / 후딜 N (프레임) → 시트 칸 N/N/N
- 게이트: G1 ☐ G2 ☐ G3 ☐ G4 ☐ G5 ☐ G6 ☐ (날짜 + 디렉터 말 그대로, 건너뛴 것은 이유)
- 생성권: 승인 N / 사용 N
- 파일: 자세 설정, 중간 장 설정, 내보내기 설정, 팩, 채택 번호
- 후보: A 지금 / B ... / C ...
- 다음 할 일:
```
Update it after every step, so a new session continues without asking.

## 7. How far this is proven (2026-12-19)

| Part | State |
|---|---|
| In-betweens, head restore, timing, import, body comparison with `V` | Proven, adopted on BZ |
| Key poses from sticks (`keypose.py`) | Tested on a wind-up and a lunge, through export and import into a filmed BO hit as candidate B: outfit and head intact. No pose adopted yet; hands and cuffs need touch-up |
| Effect from zero: grey workbench layers → pack | Tested up to a valid Studio pack. Not yet coloured, adopted or used in a fight |
| Effect colour → release → game | Proven on BZ (its drawing came from outside) |
| Effect comparison with `V` | Automated test only |
| Fast slashes, a full `both` run, RAVIAX bodies | Not proven. `keypose.py` knows only Plyin |

Tell the director when a job relies on an unproven row. Update this table when a job proves or breaks one.
