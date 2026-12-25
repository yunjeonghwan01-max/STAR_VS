# LX — 둘다 — 새로
- 요청 (그대로): "사용 가능한 모든걸 이용해서 LX의 VFX 및 애니메이션을 한번 만들어봐." / 이어서 "알아서 하렴. 일단 지금은 니 능력을 테스트하는 것이라, 너가 처음부터 완성까지 한번 해봐"
- 실행 조건: 지상에서 위+SKILL(B 스타일). 앞으로 포물선 도약 약 350px → 착지 무렵 베기, 도약 4f부터 닿으면 바로 벰 → 에어본. 앞: style(BA) 또는 AO 3타 → ARC → style. 뒤: SN.
- 박자: 선딜 30 / 판정 6 / 후딜 14 → 그림 칸 15/3/7 (바꾸지 않음)
- 이전 모습 (2026-12-25 촬영): 빌린 찌르기 자세 하나로 전 구간 정지, 판정 때 파란 초승달 도형(Polygon2D `Visual`) + 공용 타격 섬광.
- 게이트 (2026-12-25):
  - G1 생략 — 박자가 있고 문제 제기 없음.
  - G2 ☑ "생성해봐. 알아서 해보렴" — 막대 자세 그대로, PixelLab 상한 12회.
  - G3 ☑ 위 말로 위임, Claude 판단 — 5장 모두 palette·one_body·bones 통과, 검 합성 후 손에 붙음.
  - G4·G5·G6 ☑ "알아서 하렴 … 처음부터 완성까지" — 디렉터가 고르지 않고 Claude가 정함. 모양 A, 색 Claude 시안, 기본으로 채택. 디렉터 확인 전이라 저장소마다 커밋 하나로 남겨 되돌리기 쉽게 함.
- 역할: LX의 검 동작은 원래 Codex 담당이나 디렉터가 이번만 "Claude가 검 포함 전부"로 맡김.
- 비용: 승인 12 / 사용 4 (ab1 CROUCH→AIR 16장 2회, bc1 AIR→STRIKE 8장 1회, cd1 STRIKE→RECOVER 8장 1회). 대기↔ 연결은 빼서 절약.

## 몸
- 계약: 빛을 싣는 곳 = 검신(교차점 → 검끝). 첫 판정 칸 교차점 (87,133), 검끝 (8,121), 칸 좌표, 왼쪽 보기, 앞으로 약 9° 위. 판정(80×90, 중심 앞 50·위 70)이 검신 높이와 겹침.
- 막대 자세: `ANIM/characters/plyin_lx_keys_v1.json` → `ANIM/comu/LX/sticks.gif`. pose_073을 베기 자세로 쓰고 먼 손을 손잡이로 옮김. IDLE_B / CROUCH(웅크려 검을 뒤 허리로) / AIR(몸 앞으로, 검을 뒤 어깨 위로 감아 듦) / STRIKE(낮은 런지, 양손 검 수평 찌르기) / RECOVER(검끝을 앞 아래로 내리며 일어섬).
- 키포즈 `ANIM/comu/LX/keys/*.png`는 검 없이 만들고(생성기 입력), 검은 `toolkit/sheet_metrics/plyin_lx_sword.py`가 같은 검 원본(`blade_prism_aa_128`, 0.85배, B 대기의 `sword()`)을 칸마다 합성 → `ANIM/comu/LX/sword/`, `ANIM/comu/LX/between/sword/`. 장마다 검 교차점 `ANIM/comu/LX/sword/muzzle.json`.
- 중간 장: `ANIM/characters/plyin_lx_between.json`, 원본 `ANIM/comu/LX/between/raw/`. 세 묶음 모두 의상 유지·팔레트 밖 색 0. 머리가 많이 움직여 `inbetween.py`에 head.reach(기본 60/20 그대로, LX 60/50)를 넣음. bc1은 첫 장에서 런지로 뛰고, 검을 섞으면 머리 위로 떠서 손에서 떨어져 5·7번만 끝 키의 검으로 씀(`sword_end`).
- 출력 `ANIM/exports/plyin.lx.body.json` → 릴리스 20261225-174934-e7eb. 도약 CROUCH×2 ab1_2·4·6·8·11·14 AIR×7 / 베기 bc1_5 bc1_7 STRIKE / 회복 cd1_3 cd1_5 cd1_7×2 RECOVER×3.

## 이펙트
- 모양 3안(PixelLab My effects 'strike a/b/c'): A 검끝 찌르기 섬광 / B 올려베기 초승달 / C 프리즘 세 갈래. 찌르기 몸과 방향이 같은 A를 고름.
- `kinetic.py split`으로 회색 시트를 테두리(1px 고리)·몸통(회색)·심(흰색) 세 레이어로 나눔 → `VFX/packs/plyin.lx/v2` (5칸 30fps, 베기 0-3 / 잔광 3-5, 4.1 MB).
- 색: 테두리 #1B2A6E(남색, 밝은 배경 대비) / 몸통 #8FDCFF / 심 #FFFFFF. `VFX/studio/tools/Adopt.tscn`(채택본 저장 버튼과 같은 exporter)으로 릴리스 20261225-180534-7faa.
- v1(잔광 5칸)은 회복 때 수평 빛줄기가 내려가는 검과 따로 남아 v2로 줄이고 v1은 지움.
- 연결: `player.tscn` LX에 `body_sheet`, 자식 `Light`(SheetVfx, strike:once / after:once, muzzle 따라감). 옛 Polygon2D `Visual` 삭제.

## 확인
- 촬영 거리 420·110: 첫 판정 칸에 런지 찌르기 + 가장 큰 빛, 빛 시작점이 검 손잡이, 빛 각도 = 검 각도, 잔광은 회복 약 1/3에서 끝남. 히트스톱·중단은 공격 시계를 따르는 공용 재생기(코드 확인, 따로 촬영 안 함).
- 왼쪽 보기 촬영 없음. 도약 4f에 닿으면 선 자세(STRIKE)가 공중에서 나옴.
- 다음 할 일: 디렉터 플레이 판정. 싫으면 저장소마다 이번 커밋만 되돌리면 이전 LX.
