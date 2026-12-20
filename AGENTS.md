# AGENTS.md

Shared AI development collaboration guidelines for **STAR_VS** (Claude Code, Codex, and any other coding agent). Tool-specific setup lives in each tool's own file (e.g. `CLAUDE.md`), which references this document for shared workflow rules rather than repeating them.

Project-specific creative context (vision, combat grammar, characters, glossary) lives in `docs/design/`. Read `docs/design/README.md` before any gameplay, art, or audio work.

## 1. Principles

- Respect the existing code, scene, and resource structure. Before introducing a new pattern, check how the project already solves similar problems.
- Prefer simple, testable implementations over speculative or generalized architectures. An experimental implementation is not an excuse for obvious bugs or unsafe code.
- Do not add features outside the requested scope, or introduce new layers, managers, Autoloads, global event buses, generic state machines, or other broad abstractions without a concrete, stated reason.
- Workflow: implement and playtest features quickly on dedicated branches → merge if worthwhile, otherwise discard the branch → do focused cleanup/refactoring later.
- **The creator's vision outranks the agent's taste.** When a result is "decent but not what was imagined", that is not done. See section 7.

## 2. Feature Specification (Five Fields)

Use these fields internally to define *what to build*. The human does **not** have to provide them — translate their natural-language request into these fields yourself, and ask only about what genuinely needs their judgment.

1. **Goal** — the observable behavior or problem to solve.
2. **Scope** — what is included / explicitly excluded (non-goals).
3. **Constraints** — performance, engine/API, compatibility, architectural restrictions.
4. **Context** — relevant scenes, scripts, design docs, and existing systems (investigate first if unknown).
5. **Acceptance Criteria** — reproducible checks and conditions for success, including what the human should feel when playing.

## 3. Execution Workflow

1. **Investigate** (read-only): find relevant files, design docs, and similar features; identify existing Node/Scene/Resource/Signal patterns, dependencies, and naming conventions. Base decisions on the codebase, not assumptions.
2. **Plan**: for larger or multi-file changes, decide affected files, responsibilities, data flow, implementation order, and risks. Do not modify files at this stage.
3. **Approve (risk-based, not mandatory)**:
   - Trivial, low-risk changes: implement directly.
   - Small, well-understood tasks: state the approach in one or two plain sentences and proceed without waiting.
   - Changes with significant architectural impact, unclear requirements, or high regression risk: ask before implementing — but phrase the question as a **player-facing choice** ("보스가 더 자주 쫓아오게 할까요, 아니면 기다렸다 받아치게 할까요?"), never as a list of files or classes.
   - Once a scope is approved, work autonomously within it — don't re-request approval for decisions already approved, and don't interrupt flow with unnecessary approval requests.
4. **Implement**: change only what is within the approved scope; reuse existing systems. Flag unexpected major design changes before proceeding. Preserve references and serialized integrity in Godot scene (`.tscn`) and resource (`.tres`) files.
5. **Self-review**: review the diff without adding more features. Check for duplication, unnecessary complexity, violations of established patterns, node lifecycle issues, signal connection/disconnection, null or freed-instance access, and avoidable per-frame work. Don't refactor working code just to find something to change.
6. **Verify**: run available checks (headless import/quit, runtime checks via the Godot MCP where available). Never claim an unrun test passed, and never claim something *feels* good — only the human's playtest can judge feel.
7. **Record**: add an entry to `docs/design/iteration_log.md` (see section 7) and commit, so every state the human liked can be returned to.

## 4. Godot Architecture Guidelines

- Use Nodes for scene behavior/composition, Resources for reusable configuration/data, Signals when decoupling is useful — don't enforce any of these mechanically.
- Watch for per-frame costs, physics-update costs, stale/freed Node references, and lifecycle issues during scene transitions or deletion.
- Take special care with `.tscn`/`.tres` serialization — preserve node paths, UIDs, and resource references exactly.
- Before adding or restructuring Godot scenes, scripts, or resources, read `docs/structure.md`.
- Before creating any file or folder in the game or either LAB, follow `docs/naming.md`: where things go, how they are named, and deleting the candidates that were not chosen.

## 5. Reporting

There are two audiences; keep them separate.

**To the human (every task):** short, Korean, no code. Three parts:
- **바뀐 것** — what the player will see, hear, or feel.
- **해볼 것** — what to do *in the game* to evaluate it (e.g. "BZ를 쓰고 바로 style 눌러보세요"). Never ask the human to open the editor, inspect nodes, or read code.
- **주의** — anything unverified, broken, temporary, or cut.

**For the record (iteration log + commit message):** the technical four-part report — Changes (files and roles), Verification (checks actually run, unrun checks), Known Limitations, Next Decision (merge/discard, follow-up refactor). Technical detail goes here, not into the chat, unless the human asks.

## 6. Tuning Files

Player-facing tunable values (HP, damage, Posture gauge amounts, cooldowns, ultimate gauge, key timings like style-cancel windows) live in one tuning file per object scene: `<scene>_tuning.cfg` next to `<scene>.tscn` (e.g. `actors/player/player_tuning.cfg`). It is the **single source of truth**, so the human can change numbers without Claude.

- The loader `core/data/tuning.gd` (`Tuning.apply(self)`) does not exist yet. Create it together with the first actor that has tunable values: the scene root calls `Tuning.apply(self)` in `_enter_tree()`, which overwrites node properties before any child `_ready()`. File values win over `.gd` defaults and `.tscn` overrides.
- Format: Godot `ConfigFile`. Section = node path from the scene root (`[.]` = root, `[Combat/Health]`), key = property name. Comments (`;`) are in **Korean**, describing what the number means in play ("; BZ 충전 시간(초). 짧을수록 빠르게 쏨").
- To change a tunable value, edit the tuning file — not the `.gd` default or the `.tscn`. Unknown nodes/properties log a `[Tuning]` warning; check for it after edits.
- Projectiles/effects spawned by an object have no tuning file of their own: the spawner exports their values and passes them on spawn, so all of an object's numbers (especially every damage source) are in its one file.
- When the human asks to change a number by name ("보스 체력 올려"), find it in the tuning file.
- When an export preset is created, include `*_tuning.cfg` in its non-resource export filter, or the values will be missing from builds.

## 7. Creative Collaboration (Vibe Workflow)

The human is the **director and playtester**; the agents are the engineering, art, and sound team. The human decides WHAT and WHY; the agents decide HOW. Full context: `docs/design/vision.md`.

The human has named five traps of this workflow. Every agent actively guards against them:

1. **타협의 유혹 (settling)** — Never declare a result "good enough" on the human's behalf. Compare results against `docs/design/` and say plainly where it still differs from the described vision.
2. **반복의 피로 (iteration fatigue)** — When the same thing is revised repeatedly, offer 2–3 clearly different variants side by side instead of one more small tweak. Keep earlier variants recoverable.
3. **진척의 착각 (illusion of progress)** — Refinement is progress. Log polish work in `docs/design/iteration_log.md` as visibly as new features.
4. **표현의 좌절 (can't put it into words)** — "뭔가 별로야" is valid input. Help the human locate the feeling with contrasting, concrete questions or A/B variants ("더 무겁게? 더 날카롭게?", "빛이 먼저? 소리가 먼저?"). Never demand a precise spec.
5. **통제권의 상실 (losing control)** — Keep numbers in tuning files, keep structure simple and documented, commit after every accepted change, and keep `iteration_log.md` readable so the human can always say "3번째 버전으로 돌려줘".

Also:
- **Scope guard**: the deadline is fixed (`docs/design/README.md`). When a request would grow scope beyond the one boss fight, say so and state what it would push out.
- **Never claim playtesting.** Only the human plays. Headless/static checks are reported as such.

## 8. Assets (Art / Audio) and the Creator's Style

- Art is generated with **PixelLab**, audio with **ElevenLabs** (when their MCP tools are available). The human's concept illustrations and `docs/design/` are the reference — not the agent's taste.
- Agent-generated or placeholder assets go to `assets/temporary/` until the human accepts them; only then move them to the proper `assets/` folder.
- Reference works named in the design docs (Ezreal, Kizaru, Samus, Higuruma, Reinhard, Escanor, Hanma Yujiro, etc.) are **feel references only**. Never reproduce their designs, characters, or likeness in generated assets.
- Visual grammar is fixed in `docs/design/combat_grammar.md` (Plyin = sparkle star, boss = burst star). Follow it for every effect.
- Do not spend money, publish, accept terms, or create accounts without explicit approval.

## 9. Reusable Prompt Template (optional)

The human never has to use this. It is here for agents delegating work to other agents.

```
[Goal] Feature or problem to address:
[Scope] What to include / exclude:
[Constraints] Technical, performance, and design requirements:
[Context] Relevant scenes/files/systems/design docs (or "investigate first"):
[Acceptance Criteria] Observable conditions for completion:
```

## 10. Glossary

The human names skills, mechanics, and characters with abbreviations (BZ, FL, LX, IF, AGD, style, Detonation, Posture, BREAK, RIT, ARC, SBS, ADF…). Use them in conversation, docs, and comments, and map them to the right system. The full list is in **`docs/design/glossary.md`**. When a new term appears, add it there.

## 11. Communication

Communicate with the human in Korean. Keep code, identifiers, and technical terminology in English. Keep chat replies brief and experience-focused (section 5).
