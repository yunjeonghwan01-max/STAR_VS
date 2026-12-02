# Roadmap — 12월 21일까지 [제안]

> AI가 제안한 일정. 디렉터가 조정한다.

## 주차별

**1주차 (~12/7) — 뼈대가 플레이 가능해지는 주**
- 아레나 (한 화면 사각형, 임시 그래픽)
- Plyin: 이동, 점프, 무적 대쉬, style 전환, 핵심 연결기 (BZ, FL, LX, SN, SK), 캔슬 타이밍
- 보스 기본 페이즈: O, IF, BT, AGD, 기본 AI와 예고 동작
- 전투 규칙 BASE: 양쪽 O에 선딜·공격·후딜, 피격 경직 (`combat_rules.md` 0.1)
- POSTURE 게이지와 Stance Break State(SBS) (양쪽 공용)
- 우선도 P1–P3 + 방어 유형 (Guard / Super Armor / 무적)
- 튜닝 파일 시스템
- 아트는 임시 도형. PixelLab 도트 작업은 병행 시작.

**2주차 (~12/14) — 전부 채우는 주**
- 나머지 스킬과 궁극기 (AO/BO, SR, SG, NV / RULE, END)
- Reversal Initiative Transfer(RIT) → Active Retribution Counter(ARC)(재카운터 포함), 보스 BREAK, 랠리 강제 이격
- 보스 AI: 허점과 폭발적 공세 (`combat_rules.md` 8장)
- Detonation, BEYOND, 페이즈 전환
- 실제 아트·사운드 1차본 교체
- HUD (체력, 자세, ULT 게이지, style 표시, 쿨타임)
- **주말: 컷 판단**

**3주차 (~12/21) — 다듬는 주**
- 타격감, 연출, 밸런스
- 시연 흐름: 타이틀 → 연습 공간(조작 안내, 샌드백) → 보스전 → 승패 화면 → 바로 재도전
- **새 기능은 넣지 않는다**

## 컷 우선순위 (남길 순서)

1. style 전환 + 캔슬 타이밍 — 캐릭터의 심장
2. 핵심 연결기: BZ, FL, LX, SN, SK / 보스 O, IF, BT, AGD
3. 전투 BASE(선딜·공격·후딜, 경직) + POSTURE·SBS + 우선도 (전투가 전투로 성립하는 최소 조건)
3-1. RIT → ARC(재카운터 포함) → 보스 BREAK → 랠리 강제 이격 (`combat_rules.md`의 핵심 표현)
4. 페이즈 (Detonation → BEYOND)
5. 궁극기들
6. 화려한 독립 연출 (SR 지뢰, SG 화면 깨짐 등)

컷은 디렉터가 결정한다. AI는 근거와 대안을 제시한다.
