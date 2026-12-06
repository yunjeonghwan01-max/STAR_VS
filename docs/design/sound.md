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

생성: ElevenLabs Sound Effects. 휘두름 2개는 v3(실험 1, 공식 API), 나머지는 MCP(v2, mp3 44.1kHz 192kbps). 원본 mp3와 처리 스크립트는 `claude_comu/sfx/`에 있다(git 제외). 처리는 앞 무음 자르기 → 길이 자르기와 끝 페이드 → 피크 음량(소리끼리의 상대 크기) → 16bit WAV 순서다. 다시 만들 때는 `claude_comu/sfx/process.py`를 쓴다.

게임용 파일은 모두 `assets/temporary/audio/`에 있다(디렉터 승인 전).

| 파일 | 쓰는 곳 | 길이 / 피크 | 프롬프트 (요청 길이) |
|---|---|---|---|
| `plyin_slash_light.wav` (+`_vary.tres`) | 플라인 BO 1·3타 판정 첫 프레임 — "얇고 가볍게" | 0.41s / -8 dB | 실험 1 `C_v3_pi60_10` (v3, pi 0.6, 1.0s, 같은 검격 프롬프트) → hp400 + 앞 무음 자르기 (`fav_C_v3_pi60_10_hp400_trim`) |
| `plyin_slash_strong.wav` (+`_vary.tres`) | 플라인 BO 2·4타 — "강하고 빠르게" | 0.29s / -6 dB | 실험 1 `B_v3_pi60_06_a` (v3, pi 0.6, 0.6s) → hp400 + 앞 무음 자르기 (`fav_B_v3_pi60_06_a_hp400_trim`) |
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

## 도구 조사 — ElevenLabs SFX (2026-12-06)

- **연결된 MCP**: `elevenlabs-mcp` 0.12.2(PyPI 최신), SDK `elevenlabs` 2.81. `text_to_sound_effects`가 넘기는 값은 text·duration(MCP가 0.5~5초로 제한)·loop·output_format뿐이다. **`model_id`·`prompt_influence`는 넘기지 않는다.**
  - 그래서 STEP 7B의 6개는 서버 기본 모델 **`eleven_text_to_sound_v2`**(공식 문서: deprecated, 2027-03-01 제거)로 만들어졌고, prompt_influence는 기본값 0.3이었다.
- **API** `POST /v1/sound-generation`: `model_id`(v2 / **v3**), `prompt_influence` 0~1(기본 0.3, 높을수록 프롬프트에 충실하고 변동이 적음), `duration_seconds` 0.5~30(생략하면 자동), `loop`, `output_format`(wav_48000 등 포함 — 44.1kHz PCM/WAV는 Pro 이상).
  - seed·변주·레퍼런스 오디오 입력은 없다.
  - v3는 공식 설명상 여러 지시를 더 잘 따르고, 더 자연스럽고, 차임처럼 높은 음에서 덜 찢어진다.
- **MCP 밖에서 v3 쓰기**: 같은 API 키로 공식 API를 직접 부른다(`claude_comu/sfx/lab/run.py`). MCP를 고치거나 바꿀 필요는 없다.
- **Flows 템플릿 API**: Pro 이상(현재 Creator — 402). Studio·Sound Effects 웹 화면에도 v3가 있다고 하지만, 타임라인 레이어링·SFX 편집·라이브러리는 문서에 명시가 없다(웹앱 수동 작업).
- **비용**:
  - 문서 기준은 길이를 지정하면 초당 40크레딧이다.
  - STEP 7B 6개(요청 합 5.1초)는 실측 58크레딧이 줄었다(7708 → 7766). 문서 기준보다 적은데, 이유는 모른다.
  - 잔여는 약 11.7만 크레딧이다.
- **후처리**: Python + numpy·scipy·soundfile(mp3 디코딩)이 있다. 자르기·페이드·음량·필터·피치·레이어 합성이 가능하다. FFmpeg는 없다(필요하면 설치).
  - 게임 안에서는 Sfx.play 두 번으로 레이어할 수 있다(추가 코드 없음).

## 실험 1 — v2/v3 · prompt_influence · 길이 · 형식 + 후처리 (2026-12-06)

- **어디에**: `claude_comu/sfx/lab/`(git 제외). 원본 `raw/`(받은 그대로)과 후처리 `processed/`를 나눴다.
  - 비교·청취 페이지는 `index.html`(브라우저로 열기)이다.
  - 매개변수는 `raw/generation.json`·`processing.json`에, 수치는 `analysis.json`에 있다.
  - 재현 순서: `run.py --go` → `analyze.py` → `post.py` → `build_page.py`.
- **생성**: 공식 API 직접 호출로 13회, 프롬프트는 STEP 7B `plyin_slash`와 같다.
  - A — v2/v3 × 2회 (pi 0.3, 0.6s)
  - B — v3 pi 0 / 0.6 / 0.9 (×2)
  - C — v3 길이 0.5 / 1.0 / 자동
  - D — v3 wav_48000
- **크레딧**: **142** (7766 → 7908). 요청 길이 합이 9.5초라 약 15크레딧/초다.
  - 문서의 40/초보다 적다. v2와 v3의 차이는 따로 재지 못했다.
  - 계수기는 수십 초 늦게 반영된다(직후 14 → 몇 분 뒤 142).
- **수치로 본 것** (들어 본 판단 아님):
  - **v2와 v3**:
    - v2는 2개 모두 피크가 0 dBFS에 닿았고 클리핑 샘플이 1개씩 있었다. v3는 클리핑이 0이다.
    - 12kHz 위 '공기' 비율은 v3 0.19 / v2 0.11~0.14로, v3가 더 높다. 저음은 v2가 더 많다.
    - 문서의 "v3는 고음이 덜 찢어진다"와 맞는다.
  - **v3 앞 무음**: 첫 소리까지 26~105ms 무음이 있다. 판정 타이밍에 맞추려면 trim이 꼭 필요하다.
  - **변동**: 같은 조건 두 번의 스펙트럼 닮음은 v2 0.94, v3(pi 0.3) 0.98, pi 0.6 0.98, pi 0.9 0.93이다. 2회씩이라 결론을 내기엔 이르다.
  - **prompt_influence**: 0은 가장 짧고 고음 위주(끝 184ms)였다. 0.6~0.9는 시작이 늦어지는 경향이 있었다(58~105ms).
  - **길이**: 0.5초는 가장 작았다(-6 dB). 자동은 2.0초를 만들었지만 소리는 0.41초에서 끝나고 나머지는 무음이다. 짧은 효과음은 길이를 정하는 편이 낫다.
  - **형식**: **Creator 요금제에서도 wav_48000(무손실) 받기가 된다.** 문서상 Pro가 필요한 건 44.1kHz PCM/WAV뿐이다.
- **후처리** (기준 `D_v3_pi60_06_wav48`, 각각 하나씩만 적용하고 모두 피크 -3 dBFS로 맞춤):
  - **Trim**: 0.6초 → 0.20초, 정점이 61 → 43ms로 당겨졌다.
  - **Envelope**: punch(+6 dB 어택, 50ms 감쇠) / soft(150ms 감쇠).
  - **Pitch**: -3 / +3 / -7반음. 길이도 같이 변하고, -7반음에서는 공기가 0.02로 사라진다.
  - **Filter**: 하이패스 400Hz / 8kHz 하이셸프 +6 dB.
  - **Layering**: 합성 저음 쿵(85Hz) / 합성 프리즘 차임(비정수배 배음 4개).
  - **조합**: trim → punch → air → chime.
  - 모든 처리가 의도한 방향으로 수치가 움직였다(중심 주파수·저음·공기·정점 시점). 소리 품질 판단은 디렉터 청취로만 할 수 있다.

### 디렉터 청취 결과 (실험 1) → 플라인 검격의 기준 [제안 — 수치에서 읽은 공통점]
- **좋음**: `A_v3_pi30_06_b`, `B_v3_pi00_06`, `B_v3_pi60_06_a`, `C_v3_pi60_10`. **별로**: `D`. D의 후처리 중에서는 그나마 `40_filter_hp400`.
- **좋은 쪽의 공통점**:
  - 저음(200Hz 미만)이 거의 없다(0.00~0.03, D는 0.08 — 저음을 깎은 hp400만 남은 것과 맞음).
  - 첫 소리에서 70~120ms 동안 차오른 뒤 정점이 온다(휘두르는 모양). D는 29ms 만에 정점이 와서 "때림"에 가깝다.
  - 소리 몸통은 160~260ms다(D 107ms).
- **v3 쓸 때의 기준(가설)**: 저음 없이, 짧게 차오르는 휘두름. 다음 생성 프롬프트와 후처리(hp400)에 반영한다.
  - D처럼 즉시 정점이 오는 소리는 휘두름이 아니라 "맞힘" 후보로 볼 만하다.
- **실험 2 (무료, 후처리만)**: 좋아한 4개 × (hp400 / hp400 + 앞 무음 자르기 = 게임용 후보). 결과는 `processed/fav_*`에 있고, 페이지 3번째 표에 들어 있다.

## 실험 2 — 대표 소리 5개 v3 재생성 (2026-12-06, 디렉터 승인 "A로 진행")

- **어디에**: `claude_comu/sfx/lab2/`(git 제외). 원본은 `raw/`(받은 그대로, wav_48000), 손질본은 `processed/*_game.wav`.
  - 비교 페이지 `index.html`에서 소리마다 지금 게임 소리(v2), v3 원본 4개, 각각의 손질본을 나란히 들을 수 있다.
  - 생성 조건은 `raw/generation.json`(프롬프트 포함), 손질 매개변수는 `processing.json`에 있다.
  - 재현 순서: `run.py --go` → `credits.py` → `post.py`.
- **생성**: 소리마다 v3 4개(pi 0.3 ×2, 0.6 ×2)이고 길이는 고정했다(플라인 맞힘·보스 맞힘 0.6 / 폭발 1.2 / 대시 0.5 / ARC 캔슬 1.0초).
  - 프롬프트는 v3 권장대로 동작과 상황을 묘사하고, "One-shot"으로 시작한다.
  - 플라인·대시·ARC에는 "no low rumble"을 넣었다.
- **손질**: 플라인 맞힘·대시는 하이패스 400Hz, ARC는 300Hz로 저음을 깎았다(실험 1 선호). 보스 두 소리는 30Hz 미만만 깎아 저음을 살렸다.
  - 모두 앞 무음을 자르고 끝을 페이드했다. 비교용이라 피크는 -3 dBFS로 맞췄다.
- **크레딧**: **176** (7908 → 8084). 요청 길이 합이 15.6초라 약 11크레딧/초다.
- **수치로 본 것** (청취 전):
  - **플라인 맞힘**: v3가 아주 짧고 작게 나왔다.
    - 원본 소리는 60~130ms 안에 끝나고, 피크가 -2 ~ -22 dB였다.
    - pi60_b는 거의 무음 수준을 키운 것이라 잡음 위주일 수 있다.
  - **대시**: 프롬프트에 "no low rumble"을 넣었는데도 원본 저음 비율이 0.63~0.80으로 높았다. 손질에서 다 깎았다(v3도 부정 지시를 잘 안 따름).
  - **ARC 캔슬**: 앞 무음이 123~361ms로 길었다(손질에서 자름). 대부분 차오르다 정점에서 끊기는 모양이다("suddenly stops"를 반영).
    - pi60_a는 고음·공기가 가장 많고(중심 10kHz) 가장 반짝인다.
  - **보스 폭발**: pi30_a·pi60_a는 정점이 첫 18ms 안에 오는 즉발형이다. pi30_b·pi60_b는 85~200ms 뒤에 정점이 오는 "쿵이 늦게 오는" 모양이다.
  - **보스 맞힘**: pi60_b는 저음이 0.72로 가장 묵직하고 즉발(9ms)이다. 나머지는 중음 크래클이 더 많다.
