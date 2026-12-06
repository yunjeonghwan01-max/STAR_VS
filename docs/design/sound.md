# 전투 사운드 (STEP 7B)

전투의 위력·속도감·타격감·긴장감을 귀로 전한다. 모든 기술에 소리를 붙이는 게 목적이 아니라, 전투 경험의 완성도를 높이는 것이 목적이다. BGM은 별도 작업.

## 방향 [확정 — 디렉터 STEP 7B 명세]

- **플라인**: 빛·별·프리즘·에너지·날카로운 검격. 세련되고 선명하고 빠름. A 스타일 = 신비로운 에너지·공간감 / B 스타일 = 날카로운 절삭음·강렬한 타격음.
- **보스**: 폭발·열기·압력·육중한 충격. 강한 저음, 짧고 폭발적인 타격. DETONATION·BEYOND에선 더 격렬하고 위협적으로.
- 기술 소리는 필요한 시점에만 나눠 울린다: 선딜(준비·충전·예고) / 판정(검격·발사·돌진·폭발) / 맞힘(실제 적중 — **판정 결과**로) / 끝(소멸·잔향).

## 구조

- `Sfx.play(stream, from, volume_db, pitch)` (`combat/effects/sfx.gd`): 위치 없는 AudioStreamPlayer를 레벨 Effects에 붙여 한 번 울리고 사라진다. 버스 SFX.
- **겹침**:
  - 같은 소리는 동시에 3개까지, 2프레임 안에 다시 오면 무시한다 (다단히트).
  - 음높이·음량 흔들림은 `*_vary.tres`(AudioStreamRandomizer)가 맡는다.
  - Master 버스에 리미터(-0.5 dB)가 있어 클리핑을 막는다.
- **히트스톱·슬로모**: 소리는 실제 시간으로 울린다. 멈춘 화면 위로 타격음이 그대로 터진다.
- **버스** (`default_bus_layout.tres`): Master ← SFX / BGM / UI. 음량은 버스별로 따로 조절한다.
- **연결 지점**:
  - 판정 첫 프레임: `Attack.active_sfx`.
  - 맞힘: `Fighter.impact_sfx`. 때린 쪽 소리이고, 가드당하면 울리지 않는다. 히트스톱이 길수록(강한 타격) 크고 낮게 울린다.
  - 대시·순간이동: `dash_sfx`.
  - 콤보 중 ARC 캔슬: `arc_cancel_sfx`.
  - 두 캐릭터가 같이 쓰는 소리(대시·ARC 캔슬)의 높낮이는 `shared_sfx_pitch`(각 `*_tuning.cfg`)로 정한다. 보스는 0.7.

## 소리 목록

생성: ElevenLabs Sound Effects (`text_to_sound_effects`, mp3 44.1kHz 192kbps). 원본 mp3와 처리 스크립트는 `claude_comu/sfx/`에 있다(git 제외). 처리는 앞 무음 자르기 → 길이 자르기와 끝 페이드 → 피크 음량(소리끼리의 상대 크기) → 16bit WAV 순서다. 다시 만들 때는 `claude_comu/sfx/process.py`를 쓴다.

게임용 파일은 모두 `assets/temporary/audio/`에 있다(디렉터 승인 전).

| 파일 | 쓰는 곳 | 길이 / 피크 | 프롬프트 (요청 길이) |
|---|---|---|---|
| `plyin_slash.wav` (+`_vary.tres`) | 플라인 BO 1~4 판정 첫 프레임 | 0.45s / -8 dB | Single fast sword slash swoosh, bright thin blade cutting through air, ending in a crisp high crystal-glass shimmer, very sharp immediate attack, dry, no music, no voice, no background noise, game sound effect (0.6s) |
| `plyin_hit.wav` (+`_vary.tres`) | 플라인이 맞힐 때 (모든 기술·투사체) | 0.35s / -3 dB | Single sharp impact of a glowing light blade striking a body, crisp punchy thwack layered with a bright crystalline glass sparkle ting, immediate transient, short tail, dry, no music, no voice, no background noise, game hit sound effect (0.7s) |
| `boss_blast.wav` | 보스 BT·BT+·BTChain(+)·BT+Finish·AGDBlast·AGD+Blast·AGD+Drop·IF+Burst 판정 첫 프레임 | 0.85s / -1 dB | Single powerful close explosion, sharp cracking fiery burst at the very start, deep heavy low-frequency boom, short rumbling fire tail, no music, no voice, no background noise, game sound effect (1.5s) |
| `boss_hit.wav` (+`_vary.tres`) | 보스가 맞힐 때 | 0.30s / -2 dB | Single heavy brutal punch impact, deep bass body thump with a short fiery crackle, very punchy immediate transient, short tail, dry, no music, no voice, no background noise, fighting game hit sound effect (0.8s) |
| `arc_cancel.wav` | 콤보 중 ARC 캔슬 (두 캐릭터, 보스는 낮게) | 0.75s / -5 dB | Time freeze magic effect: sudden sharp whoosh sucked inward, then a bright shimmering prism chime ring that hangs in the air, clean and magical, no music, no voice, no background noise, game sound effect (1.0s) |
| `dash.wav` | 대시·순간이동 (두 캐릭터, 보스는 낮게) | 0.30s / -10 dB | Very fast short air whoosh of a quick dash, single swish passing by, clean and tight, dry, no music, no voice, no background noise, game sound effect (0.5s) |

생성할 때 파형만 분석했다(아래 수치). 귀로 들어 본 사람은 아직 없다.
- `plyin_slash`: 고음 위주이고, 130ms쯤 가장 크다. 휘두름이 살짝 늦게 차오른다.
- `plyin_hit`: 원본이 매우 작고(-26 dB) 꼬리가 길었다. 0.35초에서 자르고 키웠다.
- `boss_blast`: 저음이 94%이고, 앞쪽이 가장 크다.
- `boss_hit`: 150ms 안에 끝나는 펀치다.
- `arc_cancel`: 280ms쯤 가장 크다. ARC 캔슬 정지(10f = 0.17초)보다 길게 울린다.
- `dash`: 앞 14ms 무음을 잘라냈다.

## 아직 없는 소리 (대표 소리 판정 뒤)

- **공통**: 가드·상쇄·슈퍼아머, SBS 발생, RIT 신호·발동, ARC 진입·반격 성공.
- **플라인**: A/B 스타일 전환, A 스타일 소리(BO 외 SN·SK·AO·BZ·LX·FL·SR·SG), 궁극기.
- **보스**: O·IF·AGD 휘두름, 페이즈 전환·각성, 궁극기(RULE·END), GLOAT.
