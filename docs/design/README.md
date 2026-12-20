# STAR_VS 기획 문서 (docs/design)

**학교 시연용(1월 초로 연기, 날짜 미정) Vertical Slice. 보스전 딱 하나.**
평타 수준의 작품은 사양이다. 만든 사람이 어떤 아티스트인지가 보여야 한다.

## 문서 목록

| 문서 | 내용 | 주로 누가 쓰나 |
|---|---|---|
| [vision.md](vision.md) | 왜 만드는가, 작업 방식, 다섯 가지 함정 | 디렉터의 말 |
| [combat_rules.md](combat_rules.md) | 전투 규칙 V1 (PRIORITY, COMBO, Reversal Initiative Transfer(RIT)·Active Retribution Counter(ARC), RALLY, POSTURE, Stance Break State(SBS)·Absolute Dominion Finisher(ADF), STYLE CHANGE, AI, 보스 BREAK). 전투 판정은 여기가 기준 | 디렉터 기획 |
| [combat_grammar.md](combat_grammar.md) | 두 캐릭터가 공유하는 전투 문법 (키트 구조, 자세 게이지, 대쉬·점프, 무한콤보 방지, 비주얼 문법) | 공동 |
| [plyin.md](plyin.md) | 플레이어 Plyin(플라인) | 디렉터 기획 + 구현 메모 |
| [boss.md](boss.md) | 보스 RAVIAX, "폭발의 왕" | 디렉터 기획 + 구현 메모 |
| [sound.md](sound.md) | 전투 사운드 방향·구조·소리 목록 (프롬프트·파일 경로) | 디렉터 방향 + AI 기록 |
| [glossary.md](glossary.md) | 약칭 사전 (BZ, IF, style, Detonation…) | 공동 |
| [roadmap.md](roadmap.md) | 시연까지: 수렴 원칙 + 필수/증폭, 일정, 컷 순서 | 공동 |
| [pipeline_plan.md](pipeline_plan.md) | GAME ↔ VFX LAB ↔ ANIM LAB 통합 계획과 개발 사이클 | 공동 |
| [open_questions.md](open_questions.md) | 아직 정하지 않은 것 | 공동 |
| [../naming.md](../naming.md) | 이름과 폴더 규칙 (게임, 두 LAB 공통) | 공동 |
| [iteration_log.md](iteration_log.md) | 반복 기록. 무엇을 바꿨고, 마음에 들었는지 | AI가 기록, 디렉터가 판정 |
| `refs/` | 컨셉 일러스트 (Godot import 제외) | 디렉터 |

## 표기 규칙

- **[확정]** 디렉터가 정한 것. AI가 임의로 바꾸지 않는다.
- **[제안]** AI가 제안했고 아직 플레이로 검증 안 된 것. 플레이 후 확정하거나 버린다.
- **[미정]** 비어 있는 것. `open_questions.md`에도 올린다.
- `0.?초`, `??도`처럼 기획에서 비워둔 숫자는 각 오브젝트의 `*_tuning.cfg`에서 정한다.
