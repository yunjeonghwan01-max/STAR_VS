# Iteration Log — 반복 기록

> 새 기능만이 아니라 **다듬은 것도 진척**이다. 모든 변경을 여기에 남긴다.
> 디렉터는 "판정" 칸만 채우면 된다. "3번으로 돌려줘"라고 하면 그 커밋으로 되돌린다.

## 기록 형식

```
### #번호 — 날짜 — 대상 (예: BZ 연출)
- 무엇을 바꿨나 (플레이어가 느낄 것):
- 해볼 것:
- 커밋:
- 판정: 👍 유지 / 🔁 다시 / ↩️ 이전으로 / ⏸ 보류
- 디렉터 메모:
```

## 기록

### #0 — 2026-12-01 — 프로젝트 지침과 기획 문서
- 무엇을 바꿨나: 템플릿에서 만든 STAR_VS에 A세트 지침(AGENTS.md, CLAUDE.md)과 기획 문서(docs/design/)를 넣음. 게임 내용은 아직 없음.
- 해볼 것: 없음 (문서만)
- 커밋: (Claude Code에서 첫 커밋 시 기록)
- 판정:
- 디렉터 메모:

### #1 — 2026-12-01 — 첫 화면: 아레나 + 두 캐릭터 idle + Plyin 이동
- 무엇을 바꿨나: 한 화면 임시 아레나(어두운 단색)에 Plyin(왼쪽)과 보스(오른쪽)가 idle 애니로 서 있다. Plyin은 ←/→ 이동, Space 점프. 도트가 흐려지지 않게 Nearest 필터.
- 해볼 것: 실행 → 두 캐릭터 숨쉬기 속도, 화면 대비 크기, Plyin 걷는 속도·점프 높이 느낌.
- 기술 메모: `levels/arena/`, `actors/player/`(player.gd, player_tuning.cfg), `actors/enemies/boss/`, `core/data/tuning.gd`(+tuning_test.gd). 컨셉 일러스트 V1/V2는 `docs/design/refs/`로 이동. 검증: headless import / quit / tuning_test 통과, 실제 플레이 미확인. 걷기·점프 애니 없음(idle 재생), 보스는 서 있기만.
- 커밋: feat/arena-idle
- 판정:
- 디렉터 메모:

### #2 — 2026-12-01 — 애니메이션 방식 교체 (기술부채 정리)
- 무엇을 바꿨나: 화면상 변화 없음. 두 캐릭터를 AnimatedSprite2D → Sprite2D + AnimationPlayer로 교체. 앞으로 공격 판정·캔슬 구간·소리를 그림 프레임과 같은 타임라인에 맞출 수 있다.
- 해볼 것: #1과 똑같이 보이고 숨쉬는지만 확인.
- 기술 메모: idle = 9프레임 × 0.125초 루프 (기존 8fps와 동일). structure.md Actor 규칙에 추가. 검증: headless import / quit-after 통과.
- 커밋: feat/arena-idle
- 판정:
- 디렉터 메모:

### #3 — 2026-12-01 — 바라보는 방향 수정 + 방향 규칙
- 무엇을 바꿨나: Plyin이 가는 방향의 반대를 보던 문제 수정. 보스는 Plyin 쪽(왼쪽)을 보고 서 있음.
- 해볼 것: ←/→로 움직이며 Plyin이 가는 쪽을 보는지, 시작할 때 둘이 마주 보는지.
- 기술 메모: 원본 그림이 둘 다 왼쪽을 봄 → Sprite2D.flip_h = true. 규칙: Visual.scale.x +1 = 오른쪽 (structure.md). 보스 Visual.scale.x = -1. 검증: headless 런타임 확인.
- 커밋: feat/arena-idle
- 판정:
- 디렉터 메모:

### #4 — 2026-12-01 — 달리기·점프 애니메이션 (PixelLab 임시본)
- 무엇을 바꿨나: Plyin이 움직이면 달리고, 점프하면 웅크렸다 뛰어오르는 동작을 한다. 착지하면 다시 숨쉬기. 보스도 run/jump 동작을 갖고 있지만 아직 움직이는 로직이 없어 보이지 않음. 보스 1.2배 크기는 디렉터 수정 그대로 유지.
- 해볼 것: ←/→로 달려보고 발이 미끄러져 보이는지, 점프 동작이 몸이 뜨는 타이밍과 맞는지.
- 기술 메모: PixelLab animate_image(텍스트 애니메이션), 첫 프레임 = *_PIXEL_V1. 달리기 1차본은 idle에서 출발하는 모양이라 루프 불가 → 1차본의 달리는 프레임을 시작·끝 프레임으로 고정해 재생성. 시트는 assets/temporary/STAR_{PLAYER,ENEMY}_{run,jump}.png (3×3). jump는 0~2번(idle과 같은 자세) 건너뛰고 3~8번만 재생. 각 애니가 texture + frame을 키프레임. 보스 Visual 방향 규칙(flip_h/scale -1)이 에디터 저장으로 빠져 복구. 검증: headless 입력 시뮬레이션으로 idle→run→jump→idle 전환 확인. 사용: 생성 24회.
- 커밋: feat/arena-idle
- 판정:
- 디렉터 메모:
