# Structure V0 — 폴더 / Scene Tree 규칙

- 이 문서는 **현재 코드 구조를 설명하는 규칙서**다. 구조를 바꾸면 이 문서도 같이 고친다.
- 이 템플릿에서 생성한 프로젝트도 이 규칙을 그대로 이어서 사용한다.

> **Scene은 필요한 역할만 가진다. 같은 역할은 프로젝트 어디에서나 같은 문법으로 표현한다.**
>
> **기능은 발산한다. 문법은 수렴한다.**

이 규칙은 부모 클래스나 강제 Schema가 아니라 **Convention / Preset**이다.
Godot 엔진의 실제 제약이 이 문서와 충돌하면 **엔진 제약이 우선**한다 (아래 "엔진 제약에 따른 예외" 참고).

---

## 0. 템플릿 정책

> **STAR_VS 프로젝트 메모**: 이 프로젝트는 IBBD Prototype Base 템플릿에서 생성한 **게임 프로젝트**다. 아래 정책은 템플릿 시절의 것이며, 이 프로젝트에서는 다음만 다르다.
> - "게임 전용 시스템/콘텐츠는 포함하지 않는다"는 **해당하지 않는다**. Plyin, 보스, 어빌리티, 레벨, Collision Layer 체계, 게임 전용 입력 액션은 이 프로젝트에서 만든다 (이 문서의 폴더·문법 규칙을 따라서).
> - 게임 기획은 `docs/design/`에 있다. 두 캐릭터의 공통 키트 문법은 `docs/design/combat_grammar.md`.
> - 나머지 정책(폴더 선생성, 역할 Node 비선제 생성, 같은 문법 유지)은 그대로 적용한다.

이 프로젝트는 **2D 액션 게임을 Claude Code와 함께 개발하기 위한 베이스 템플릿**이다. 범용(전 장르) 템플릿이 아니다.

| 정책 | 내용 |
|---|---|
| 공통 디렉터리는 미리 생성한다 | 아래 1장의 폴더/하위 폴더는 처음부터 존재한다 (빈 폴더는 `.gitkeep`). 폴더 구조 자체가 "새 파일을 어디에 두는가"의 명시적 아키텍처다. **실제 파일이 생기면 그 폴더의 `.gitkeep`은 삭제한다.** |
| 공통 Combat Pipeline은 기본 제공한다 | `combat/components/`의 `HitboxComponent` / `HurtboxComponent` / `HealthComponent` (4장) |
| 역할 Node는 선제 생성하지 않는다 | 폴더는 미리 있지만, 빈 `Visual` / `Audio` / `Sensors` Node, 빈 Level 씬, "나중에 필요할 것 같은" Manager/Component 스크립트는 만들지 않는다. 필요해지면 그때 생긴다 |
| 게임 전용 시스템/콘텐츠는 포함하지 않는다 | Player, Enemy, Ability, Projectile, Level, Collision Layer 체계, 게임 전용 입력 액션은 템플릿에서 생성한 각 프로젝트가 만든다 |
| 같은 문법을 계속 쓴다 | 폴더 구조와 Scene Tree Vocabulary는 새 프로젝트에서도 일관되게 사용한다. 새 이름/새 구조를 발명하기 전에 기존 Vocabulary를 먼저 찾는다 |

> 원본 구조 규칙서(V0)의 "빈 폴더를 미리 만들지 않는다"는 원칙은 **이 템플릿에 한해 폴더에 대해서만** 변경했다. Node·스크립트에 대해서는 원칙을 그대로 유지한다.

---

## 1. 최상위 폴더

| 폴더 | 책임 | 하위 폴더 / 현재 내용 |
|---|---|---|
| `app/` | 게임 최상위 Shell. Level 콘텐츠를 직접 두지 않는다 | `main.tscn`, `main.gd` |
| `actors/` | 자기 상태를 가지고 행동하는 존재 | `player/`, `enemies/<enemy>/`, `npcs/` |
| `combat/` | 어느 한 Actor에 종속되지 않는 **공용 전투 언어** | `components/` (`health/`, `hitbox/`, `hurtbox/`), `attacks/`, `projectiles/`, `effects/` |
| `world/` | 살아 있지 않은 World Object / World 리소스 | `tiles/`, `platforms/`, `hazards/`, `interactables/`, `props/`, `backgrounds/` |
| `levels/` | 부품을 조립한 실제 게임 공간 | `<level>/<level>.tscn` |
| `ui/` | 플레이어용 화면 UI (개발용 UI는 `toolkit/`) | `hud/`, `menus/`, `dialogue/`, `transitions/` |
| `camera/` | Camera 자체와 공용 Camera 기능 (Rig, Shake, Follow, Limit 등) | — |
| `managers/` | **게임 전체 범위**의 상태/흐름을 실제로 조율하는 고수준 관리자 (GameManager, SceneManager, SaveManager, AudioManager 등) | — |
| `toolkit/` | 개발자용 기능 (플레이어용 UI 아님). `tool_*` 입력 액션과 대응 | `toolkit.tscn`, `toolkit.gd`, `debug_hud.gd` |
| `core/` | 여러 영역이 공유하는 **저수준** 기반 | `physics/`, `state/`, `data/` |
| `assets/` | 원본 Asset (이미지, 오디오, 폰트) | `characters/`, `environment/`, `effects/`, `audio/`, `fonts/`, `temporary/` |
| `docs/` | 프로젝트 문서 (이 규칙서, 게임 기획) | `structure.md`, `naming.md`(세 프로젝트 공통 이름 규칙), `design/` (기획 문서, `refs/` 컨셉 일러스트는 `.gdignore`로 import 제외) |

### 폴더별 주의

- `managers/`: `EnemyManager`, `DoorManager` 같은 객체별 Manager는 만들지 않는다. Manager는 `core/`가 아니다. Autoload로 등록할지는 실제 필요가 생길 때 결정한다.
- `core/`: "어디 둘지 모르겠다"의 대피소가 아니다. **특정 객체에 속하지 않으며 실제로 여러 영역에서 공통 사용되는가?**에 "예"일 때만 둔다. 그래서 `utils/`는 만들지 않았다.
- `assets/temporary/`: 임시/AI 생성/플레이스홀더 Asset을 정식 Asset과 섞지 않고 격리한다. STAR_VS에서는 PixelLab/ElevenLabs 생성물이 디렉터의 승인을 받기 전까지 여기에 둔다.
- `_scenes/`, `_scripts/`, `_resources/`처럼 **파일 형식으로 나누는 폴더**와 거대한 `systems/` 폴더는 만들지 않는다.

### 판단 기준

새 파일/Scene을 만들 때 이 순서로 판단한다.

1. **주된 정체성**은 무엇인가?
   행동하는 존재 → `actors` / 전투 공통 기능·공격 → `combat` / 환경 요소 → `world` / 실제 맵 → `levels` / 화면 UI → `ui` / 카메라 → `camera` / 게임 전역 흐름 → `managers` / 개발 도구 → `toolkit` / 정말 전역적인 저수준 기반 → `core`
   - 같은 객체라도 주된 정체성에 따라 갈린다. 처치 가능한 독 식물 → `actors/enemies/poison_plant/`, 맵에 고정된 함정 → `world/hazards/poison_plant/`.
2. **누가 / 왜** 이 공격을 쓰는가 → `actors/<actor>/abilities/<name>/`
   - Ability 폴더 하나가 기술 전체를 담는다: 사용하는 쪽 `<name>_ability.gd` (Actor의 `Combat/` 아래 노드: 입력/발동 조건, 쿨다운, 스폰) + 스폰되는 쪽 `<name>_projectile.gd/.tscn` 등. 스폰물이 없는 기술(근접공격 등)은 노드 스크립트 하나만 둔다.
   - 사용처가 하나뿐이면 그 Actor 아래에 둔다. 두 번째 사용처가 실제로 생기면 그때 `combat/attacks|projectiles|effects/`로 올린다 (복제하지 않는다 — `class_name` 중복).
3. 공격과 피격 **자체가 어떻게** 작동하는가 → `combat/`
4. Raw 이미지/오디오 → `assets/`, 그것을 사용하는 Godot 리소스(`.tres`)는 사용하는 쪽 (예: TileSet → `world/tiles/`)
5. 이미 같은 의미의 문법이 있는가? 있으면 재사용한다.
6. 정말 Component / Core / Base Class가 필요한가? 재사용 근거가 생긴 뒤 분리한다.

---

## 2. 파일 명명

세 프로젝트 공통 이름 규칙(기술 폴더, 후보, 버전, 시안)은 [naming.md](naming.md). 아래는 게임 안의 규칙이다.

- 같은 기능의 Scene과 Script는 **같은 basename**: `player.tscn` + `player.gd`. (`X.tscn.gd` 형식은 쓰지 않는다)
- 파일/폴더명은 `snake_case`.
- `.tscn`, `.gd`, `.tres`는 같은 기능이면 같은 기능 폴더에 둔다.
- `.uid` 파일은 Godot이 관리한다. 스크립트를 옮길 때는 `.uid`도 함께 옮기고, 손으로 편집하지 않는다.
- 이미지를 옮길 때는 `.import`도 함께 옮긴다 (UID 유지). Asset 파일명 자체는 불필요하게 바꾸지 않는다.
- 스크립트에 다른 파일의 `res://` 경로를 직접 쓰지 않는다. 상속은 `class_name`으로, Scene 참조는 `@export var ...: PackedScene`으로 받고 값은 `.tscn`에서 지정한다 (UID로 저장되어 파일 이동에 안전).

## 3. 노드 / 입력 명명

- 노드 이름은 **PascalCase**.
- **역할 노드는 역할 이름**: `Visual`, `BodyCollision`, `Collision`, `Combat`, `Health`, `Hurtbox`, `Hitbox`, `Sensors`, `Components`, `Audio`, `InteractionArea`.
- **역할 안의 단일 leaf는 타입 이름**: `CollisionShape2D`, `AnimatedSprite2D`, `Polygon2D`, `Sprite2D`.
- 입력 액션은 `snake_case`이고 namespace로 시작한다: 게임플레이 `player_*`, 개발 도구 `tool_*`.

---

## 4. Scene Tree Vocabulary

### Actor

```text
ActorRoot (CharacterBody2D)
├── Visual          보이는 요소. 좌우 반전은 여기서만 (판정 노드를 뒤집지 않는다)
├── BodyCollision   Actor ↔ World 물리 충돌. Hitbox/Hurtbox와 별개 (Actor끼리는 통과)
├── Pushbox         Actor끼리 밀어내기 (Area2D + CollisionShape2D). 겹치면 Fighter가 옆으로 민다
├── Combat (Node2D) Health, Hurtbox, 기술 노드(Attack + 자식 Hitbox/Visual) 등
├── Sensors         감지만 한다. 판단/행동은 Actor/State가 한다
├── Components      재사용 가치가 실제로 있는 행동 Component
└── Audio
```

- **캐릭터 애니메이션은 `Visual/Sprite2D` + Root 직속 `AnimationPlayer`** 로 한다 (AnimatedSprite2D 쓰지 않음). 효과음·이펙트 스폰도 이 타임라인 키프레임으로 맞춘다. `AnimationPlayer`는 `Visual` 밖에 둔다.
- **공격 구간(startup/active/recovery)과 Hitbox on/off는 AnimationPlayer가 아니라 `Attack`의 프레임 카운터가 쥔다** (2026-12-03 변경). 이유: 수치를 `*_tuning.cfg`에서 바로 조절하고, 히트스톱 때 카운터만 멈추면 되기 때문. 공격 그림이 생기면 애니메이션 길이를 프레임 데이터에 맞춘다. 단위는 물리 프레임(1/60초).

- **방향 규칙**: `Visual.scale.x = 1`이면 **오른쪽**, `-1`이면 왼쪽을 본다. 코드는 `Visual.scale.x`에 바라보는 방향(+1/-1)만 넣는다. 원본 그림이 왼쪽을 보고 있으면 씬에서 `Sprite2D.flip_h = true`로 한 번 맞춰 두고, 코드에서 그림 방향을 보정하지 않는다. 새 스프라이트를 넣을 때 그림 방향부터 확인한다 (현재 Plyin·보스 원본 모두 왼쪽을 봄 → `flip_h = true`).

전부 필수가 아니다. 예를 들어 Sensor와 Audio가 없는 적은 `Visual`, `BodyCollision`, `Combat`만 가진다.

- `Sensors`: Sensor는 정보를 제공하고 행동을 결정하지 않는다. (감지 → Sensor, 판단 → Actor/State, 행동 → Actor/Component)
- `Components`: 둘 이상의 객체에서 실제로 재사용하거나 Root의 책임을 명확하게 줄일 때만 분리한다.

### 그 외 Preset

```text
Environment:   Root ├ Visual └ Collision            (필요하면 Sensors 추가)
Hazard:        Root ├ Visual ├ Hitbox └ Collision(optional)
Interactable:  Root ├ Visual ├ InteractionArea └ Components
Projectile:    Root ├ Visual ├ Hitbox ├ Collision(optional) └ Lifetime
Attack:        Root ├ Hitbox ├ Visual(optional) └ Lifetime
```

- 폴더는 객체의 **주된 정체성**, Scene Tree는 객체의 **실제 역할 구성**을 표현한다. Environment가 Sensors를 갖거나 Actor가 InteractionArea를 갖는 것은 정상적인 Composition이다.
- 같은 의미의 역할을 객체마다 다른 이름(`DetectionArea`, `AggroRange`, `TriggerThing`…)으로 만들지 않는다. 그것이 진짜 구조 붕괴다.
- 추상 Container Node는 Root 아래 한 단계를 기본으로 하고 남발하지 않는다 (`Systems/Components/CombatSystems/...` 금지).

### 타격 / 피격 문법 (Hitbox → Hurtbox → Health) — 기본 제공

모든 데미지는 이 한 경로로만 흐른다. `combat/components/`.

```text
HitboxComponent (Area2D)  ──active 동안 겹침 검사──▶  HurtboxComponent (Area2D)  ──▶  HealthComponent (Node)
  damage, hitstun, knockback, hitstop                 receive_hit(hitbox)                     hp, take_damage()
  active, facing, source                              hit_received(hitbox) → Fighter 반응      damaged / died 시그널
  reset_hits() 사이 같은 Hurtbox 1회                    invincibility_duration                  died → Actor가 처리
  hit_landed 시그널 → 공격 쪽(히트스톱)
```

| Component | 파일 | 공개 API | Signal |
|---|---|---|---|
| `HealthComponent` (Node) | `health/health.gd` | `max_hp`, `hp`, `take_damage(amount) -> bool`, `is_dead()` | `damaged(amount)`, `died` |
| `PostureComponent` (Node) | `posture/posture.gd` | `max_posture`, `posture`, `recovery_delay`(f), `recovery_per_frame`, `locked`, `add(amount)`, `tick()`, `reset()` | `broken` |
| `HurtboxComponent` (Area2D) | `hurtbox/hurtbox.gd` | `health`, `posture`, `defense_check: Callable`, `invincibility_duration`, `invincible`, `can_be_hit()`, `receive_hit(hitbox) -> Result`(`REJECTED`/`HIT`/`GUARDED`/`ARMORED`) | `hit_received(hitbox, guarded)` |
| `HitboxComponent` (Area2D) | `hitbox/hitbox.gd` | `damage`, `attack_priority`(1~3), `hitstun`(f), `knockback`(px/s, x=앞), `hitstop`(f), `posture_damage`, `guard_damage`, `guard_posture_damage`, `guardstun`(f), `pin`(경직 동안 제자리 고정), `active`, `facing`, `source`, `hit_targets`, `reset_hits()`, `record_hit()`, `get_attacker()`, `get_knockback_velocity()` | `hit_landed(hurtbox, result)` |

- 공격 쪽은 `HitboxComponent`를 가진다. 판정 on/off는 `active`로 한다 (`monitoring`을 켜고 끄지 않는다 — 피격 콜백 안에서도 즉시 꺼지게). Hitbox는 `process_physics_priority = -1`로 모든 Fighter보다 먼저 판정한다. 중복 방지는 Hitbox가 하고, 다단히트는 `reset_hits()`를 주기적으로 부른다.
- 타격 성질(피해·경직·넉백·히트스톱·자세 피해·가드 시 값, 나중에 우선도)은 Hitbox가 가진다 — 스윗스팟·투사체도 같은 모양.
- **감지 / 판정 / 적용을 나눈다** (STEP 2C):
  1. 감지 — Hitbox는 스스로 아무것도 적용하지 않는다 (그룹 `hitboxes`, `active`, `hit_targets`, `record_hit()`).
  2. 판정 — `CombatArbiter`(`combat/arbiter/combat_arbiter.gd`, static)가 매 물리 틱 처음(모든 Fighter가 `_physics_process` 첫 줄에서 `step()`을 부르고 틱당 한 번만 실행) 모든 active Hitbox의 겹친 Hurtbox를 후보로 모아, 같은 틱에 서로를 친 쌍은 우선도로 비교(다르면 높은 쪽만, 같으면 상쇄)한 뒤 남은 타격만 정렬된 순서로 적용한다. 씬 트리 순서와 결과가 무관. 최근 판정 근거는 `CombatArbiter.last_report`.
  3. 적용 — Hurtbox가 방어 결과(`defense_check`로 피격 순간 Fighter에 묻는다: HIT / GUARDED / ARMORED)를 정해 Health·Posture에 한 번씩 적용하고 `hit_received(hitbox, result)`로 알린다.
- 하위 클래스(Player·Boss)의 행동 결정은 `_pre_tick()`(판정 직후)에서 한다 — `_physics_process`를 덮어쓰지 않는다. 가드 입력은 `get_hold_direction()`으로 판정 순간에 읽는다.
- `source`가 비어 있으면 Hitbox의 `owner`(씬 루트)가 공격자다. 투사체는 스폰한 Actor를 `source`에 넣는다.
- 맞는 쪽은 `Combat/Health` + `Combat/Hurtbox`(→ `health` export 연결)를 가진다. Actor 스크립트는 `take_damage()`를 갖지 않고 시그널로만 반응한다.
- 피격 대상을 `area.owner` / `has_method()`로 찾지 않는다. `HurtboxComponent` 타입으로 판별한다.
- 컴포넌트는 씬에 저장된 노드로 쓰는 것을 기본으로 한다. `owner`가 없으면(코드로만 생성) `HealthComponent` 로그와 `HurtboxComponent` 경고는 컴포넌트 자신의 노드 이름을 쓴다.
- `take_damage()`는 피격마다 `[Health] <owner> HP: x/y`를 `print`한다 (디버그 로그).

### Fighter / Attack — 전투 행동 실행

| 스크립트 | 파일 | 역할 |
|---|---|---|
| `Fighter` (CharacterBody2D) | `combat/fighter/fighter.gd` | Player와 Boss의 공통 몸통. 상태(`FREE`/`ATTACK`/`HITSTUN`/`DASH`/`GUARDSTUN`/`SBS`), 뒤로 가드·슈퍼아머 방어 판정(`defend_against`, `guard_priority`), 상쇄 반응(`on_clash`), 자세 격파 → SBS, 중력, 방향(`set_facing`), `start_attack(attack)`(DASH 중이면 캔슬), `start_dash(direction)`, 피격 반응(경직·넉백·공격 중단), 히트스톱, Pushbox 밀어내기, `debug_text()`. **velocity는 `_physics_process` 한 곳에서 상태별로만 정한다.** 하위 클래스는 `_control()`(FREE일 때 행동 고르기)과 `_update_animation()`만 덮어쓴다 |
| `PlayableFighter` (Fighter) | `combat/fighter/playable_fighter.gd` | 사람이 조작할 수 있는 Fighter — Plyin·보스 공통 규격. Input Map(`player_*`) 해석(이동·달리기·점프·대시, O / 방향 SKILL / ULT / STYLE, COUNTER), 입력 버퍼, 슬롯 표 export(`o_a`/`o_b`, `skill_up/neutral/down_a/b`, `ult_a/b`, `style_ab`/`style_ba` — 비면 그 입력 무시). 슬롯 해석은 `slot_attack(슬롯, 열)` 한 곳 — 열 = Plyin 스타일 / 보스 페이즈(`boss.gd`가 덮어씀), 버퍼의 기술은 실행할 때 열이 바뀌었으면 버림. STYLE 키는 `_on_style_pressed()` (Plyin 스타일 전환 / 보스 페이즈 전환 요청). `is_human()`이 아니면 자식 `TestBehavior`가 행동을 고른다. 사람 입력과 AI는 같은 선입력 버퍼(`press_attack`/`press_dash`/`press_counter`)와 같은 실행 규칙을 쓴다. 역할 바꾸기: `static swapped`, `toggle_swap(tree)` (툴킷 0, 재시작해도 유지) |
| `TestBehavior` (Node) | `combat/fighter/test_behavior.gd` | 사람이 조작하지 않는 PlayableFighter의 테스트 행동. `o_attack()`·`rush_slot`(slot_attack로 지금 열의 돌진 기술)·연타·RIT/재카운터 반응. PASSIVE는 반응도 안 함. 모드 AI = 형제 `BossAI`에 위임(보스 기본). 페이즈는 바꾸지 않는다. 툴킷 F6·F7·F9는 AI 쪽에만 |
| `BossAI` (Node) | `actors/enemies/boss/boss_ai.gd` | 보스 전용 진짜 AI "야수" (boss.md "AI"): 의도(유지 시간) + 콤보 루트(실제 피격·실제 시작 확인). 행동은 `press_*` 버퍼로만. 수치 `boss_tuning.cfg [BossAI]` |
| `Attack` (Node2D) | `combat/attacks/attack.gd` | 기술 하나의 프레임 구간 실행기. `startup`/`active_frames`/`recovery`(f), `advance_speed`, `armor_priority`(0~3, startup+active 동안). `start(facing)` / `tick()` / `stop()`. 자식 `Hitbox`(필수), `Visual`(선택, active 동안 표시) |

- 입력 해석은 `PlayableFighter` 한 곳 (Input Map 액션 → 방향·상태 해석 → Fighter API). 사람이 조작하는 쪽만 입력을 읽고, 다른 쪽은 TestBehavior(AI)가 같은 Fighter API를 직접 부른다. Plyin·보스 스크립트엔 캐릭터만의 것(애니메이션, HUD 추가 줄)만 둔다.
- 기술 노드는 `Combat/<약칭>` (예: `Combat/BO`). 수치는 `[Combat/BO]`(구간) / `[Combat/BO/Hitbox]`(타격) 튜닝 섹션.
- 좌우: Attack은 Hitbox **위치**만 방향에 맞춰 옮기고(판정 노드는 뒤집지 않음), Attack의 `Visual`만 `scale.x`로 뒤집는다.
- Attack 동작 옵션 (STEP 4): `invincible_active`(판정 중 무적), `land_ends`(착지하면 끝 → follow_up), `hit_ends`(맞히면 끝 → follow_up), `self_damage`(시전자 피해, 체력 1 남김), `start_range`(이 거리 안에 적이 없으면 시작 안 함), `steer(body)`(하위 스크립트가 매 틱 시전자 속도를 정함). `FollowStage`(`combat/attacks/follow_stage.gd`): 앞 단계(`first`)가 맞힌 상대 몸 중심으로 옮겨 시작(`track`이면 따라감), 회전·수축, `skip_hits_of`.
- '불'(지속 피해): Hitbox `burn_frames`/`burn_damage` → 맞은(가드 제외) Fighter가 `burn_interval`마다 `Health.take_damage` — 타격이 아니라 Hurtbox를 거치지 않는다(경직·히트스톱·자세·RIT 없음). `Fighter.cooldown_scale`은 쓸 때 쿨타임에 곱한다(보스 BEYOND).
- `Projectile` (Node2D, `combat/projectiles/projectile.gd`): 독립 공격(투사체·설치물). `Projectile.spawn(scene, attack, velocity, frames)`이 쏜 Attack의 Hitbox 성질·`collision_mask`·`facing`을 복사하고 `source` = 쏜 Actor, `skill_id` = 기술 이름으로 레벨의 `Projectiles` 컨테이너(그룹 `projectile_container`)에 붙인다. 쏜 뒤엔 시전자와 따로 산다 (수명 `lifetime`, `pierce`, `_move` / `_expire` 덮어쓰기). 쏘는 Attack의 Hitbox는 모양 없는 "성질 틀"이다.

### 기술 흐름 — 입력 → 실행 → 판정 → 정리 (STEP 3)

1. **입력** (`playable_fighter.gd` `_pre_tick`, 사람이 조작하는 쪽만): 누른 순간 스타일·방향으로 기술(Attack)을 골라 버퍼에 넣는다(`input_buffer_frames`). STYLE은 같은 틱의 공격보다 먼저 받고, 같이 누른 공격은 바뀔 스타일로 해석한다. 버퍼의 기술은 해석한 스타일과 지금 스타일이 다르면 버린다. Boss(AI)는 입력 없이 Fighter API를 부른다.
2. **실행** (`Fighter.start_attack`): 쿨타임·궁극기 자원(`ult_cost`)·순간이동 범위를 검사하고, FREE·DASH 중이거나 지금 공격이 맞힌 뒤(`can_cancel`)일 때만 시작한다. 스타일 전환(AB/BA)도 Attack이라 같은 규칙. `Attack.tick()`이 선딜(`StartupVisual`) → 판정(`Visual`, 첫 프레임 `_on_strike()` — 투사체 발사) → 후딜을 센다. 끝나면 `follow_up`(맞혔을 때만이면 `follow_up_needs_hit`).
3. **판정** (`CombatArbiter.step`): 근접·광선·투사체·폭발 모두 active Hitbox → 같은 틱 후보 → 우선도·상쇄 → `Hurtbox.receive_hit` → Fighter의 `defend_against`(ARC·가드·아머) → `hit_received`(경직·`pin` 고정·RIT 신호·궁극기 자원 충전). 투사체 타격은 쏜 Actor·`skill_id`·쏠 때 복사한 성질로 판정되고, 시전자의 지금 공격을 "맞힌 공격"으로 만들지 않는다.
4. **정리**: 끝나거나 끊기면 `Attack.stop()` 한 곳에서 판정·그림을 끄고 `finished(landed)`를 낸다(궁극기 빗나감 반환). 시전에 묶인 것(광선 판정, 전진 속도, 아직 쏘지 않은 투사체)은 함께 사라진다 — 예약 콜백이 없다(발사는 프레임 카운터의 `_on_strike`). `pin` 구속은 경직이 다하면 풀리므로 따로 해제할 것이 없다. 이미 쏜 Projectile은 자기 수명대로.

**기술별 위치** (수치는 모두 Actor의 `*_tuning.cfg` `[Combat/<약칭>]` / `[Combat/<약칭>/Hitbox]`):

| 기술 | 노드 | 스크립트 | 스폰물 |
|---|---|---|---|
| BO1~4, LX, SN(→SN2→SN3→SN4→SN5), SK, BZ, AB, BA, RIT, ARC(→ARCFinish) | `Player/Combat/<약칭>` | `combat/attacks/attack.gd` | — |
| FL | `Player/Combat/FL` | `abilities/fl/fl_ability.gd` | `fl_projectile.tscn` (순회 → 작렬). 경로 생성·평가 = `abilities/fl/fl_path.gd` (FLPath), 임시 그림 = `fl_light.gd`, 작렬 타격 성질 = `[Combat/FL/Burst]` |
| SR | `Player/Combat/SR` | `abilities/sr/sr_ability.gd` | `sr_star.tscn` (시간차 폭발·지뢰) |
| SG → SGSpin → SGNova | `Player/Combat/SG…` | SG: `attack.gd`, 후속: `combat/attacks/follow_stage.gd` (FollowStage) | — |
| 보스 O→O2→O3, IF, RIT→RITUpper, ARC→ARCFinish, BT, AGD…, 강화형(+), END, ToDetonation/ToBeyond | `Boss/Combat/<약칭>` | `attack.gd`, 연쇄·자폭·충격파 후속 = `follow_stage.gd` | — |
| 보스 RULE → RULEWave | `Boss/Combat/RULE` | `actors/enemies/boss/abilities/rule/rule_ability.gd` (상승·표시·낙하 — `steer`) | — |

**새 기술 추가 절차**:
1. Actor 씬 `Combat/` 아래에 `<약칭>` 노드(`attack.gd`) + 자식 `Hitbox`(+ 모양) + `Visual`(판정과 같은 범위의 그림) [+ `StartupVisual`].
2. 프레임·타격 수치를 tuning 파일 `[Combat/<약칭>]` / `[…/Hitbox]`에 한국어 주석과 함께 넣는다.
3. 입력으로 쓸 기술이면 Actor 씬 루트의 슬롯 표(`o_a`/`o_b`, `skill_*_a/b`, `ult_a/b`)에 연결한다 — Plyin·보스 같은 방식.
4. 투사체·특수 동작이 필요하면 `actors/<actor>/abilities/<약칭>/`에 `<약칭>_ability.gd`(Attack 하위, `_on_strike`) + 스폰물(`Projectile` 하위)을 둔다. 두 번째 사용처가 생기면 `combat/`으로 올린다.
5. 자가검사(`combat/*_test.gd`)에 발동·판정·끊김을 한 줄씩 추가한다.

### Collision Layer 원칙

템플릿은 구체적인 레이어 번호/이름을 정하지 않는다 (게임마다 진영 구성이 다르다). 레이어를 정할 때 다음 원칙을 따른다.

- 레이어 이름은 `project.godot`의 `[layer_names]`에 정의한다. 코드에서 상수가 필요하면 `core/physics/collision_layers.gd`에 같은 번호로 둔다.
- "땅을 밟는 바디"와 "공격/피격 트리거"를 서로 다른 노드·레이어로 분리한다.
- 바디(CharacterBody2D)는 world만 mask한다.
- Hitbox(Area2D)는 상대 진영의 Hurtbox 레이어만 mask한다.
- Hurtbox(Area2D)는 layer만 가지고 mask는 0 (스스로 감지하지 않고 감지당하기만 한다).

STAR_VS 레이어:

| 번호 | 이름 | 누가 layer | 누가 mask |
|---|---|---|---|
| 1 | world | 아레나 바닥·벽 | Actor 바디 |
| 2 | player_hurtbox | Player Hurtbox | 보스 Hitbox |
| 3 | enemy_hurtbox | Boss Hurtbox | Player Hitbox |
| 4 | pushbox | 모든 Pushbox | 모든 Pushbox |

Actor 바디는 layer 0 / mask world — Actor끼리는 통과하고 Pushbox로 밀어낸다. 자기 Hurtbox는 자기 Hitbox의 mask에 없으므로 자기 공격에 맞지 않는다.

### Level

```text
LevelRoot (Node2D)
├── World         TileMap, Platforms, Hazards, Interactables, Props, Background 등
├── Actors        Player, Enemies, NPCs
├── Projectiles   런타임 투사체 Container
├── Effects       런타임 이펙트 Container
├── SpawnPoints   (필요할 때)
└── CameraPoints  (필요할 때)
```

- 새 맵을 만들기 위해 `main.tscn`을 복제하지 않는다. `levels/<name>/<name>.tscn`을 만들고 Main 아래에 인스턴스한다.
- 런타임 스폰물(투사체/이펙트)은 생성 주체의 `get_parent()`에 붙이지 않고 Level의 `Projectiles` / `Effects` Container에 붙인다 (스폰 위치가 생성 주체의 부모 구조에 의존하지 않게).
  - Actor에 붙어 다녀야 하는 이펙트는 그 이펙트를 만든 노드(반전되지 않는 노드)의 자식으로 붙이고 좌우 반전은 값으로 넘긴다.
  - 이펙트는 모두 `Vfx`(`combat/effects/vfx.gd`)를 바탕으로 한다: `Vfx.play(scene, 위치, from, follow)` — follow면 from의 자식(따라감), 아니면 Effects. 한 번 재생(duration) / 루프(0), 앞/뒤 레이어(back), 히트스톱 정지 여부(freeze_in_hitstop). 시트 그림 = `Effect`, LAB 채택본 시트 = `SheetVfx`(아래), 코드 도형 = `ShapeVfx`, 상태 표시 = `state_aura.gd`, 잔상 = `Afterimage`. 기술의 이펙트 역할: 선딜 = `StartupVisual` 노드, 판정 = `Attack.active_vfx`(또는 `Visual` 노드), 맞힘 = `Fighter.hit_effect`·`impact_effect`.
  - LAB 채택본(`release.json` + 시트)은 `SheetClip`(`combat/effects/sheet_clip.gd`)으로 공격 단계에 연결한다: 단계마다 `"구간:방식"`(fit / once / loop / end). 몸 = `Attack.body_sheet`(같은 `Visual/Sprite2D`에 걸고 끝나면 되돌림, 없으면 `pose` 3장), 이펙트 = Attack의 자식 `SheetVfx`. 따로 재생하지 않고 `Attack`의 단계·프레임에서 계산하므로 히트스톱·템포·중단과 맞는다. 이 코드에 기술·캐릭터 이름을 넣지 않는다. 광선처럼 그림이 판정보다 짧으면 `SheetVfx.stretch_from`·`reach`로 먼 쪽만 늘린다.
  - LAB 채택본은 손으로 복사하지 않고 `toolkit/lab_sync/Import_LAB.cmd`로 가져온다 → `assets/temporary/lab/<id>/` (경로·이름 고정, 검사 실패 시 그대로 둠). 사용법은 `docs/design/pipeline_plan.md`.
  - 효과음은 `Sfx.play(stream, from, ...)` (`combat/effects/sfx.gd`) — 위치 없는 AudioStreamPlayer를 Effects에 붙여 한 번 울리고 사라짐, 버스 SFX, 같은 소리 동시 3개·2프레임 간격 제한. 판정 첫 프레임 = `Attack.active_sfx`, 맞힘 = `Fighter.impact_sfx`(판정 결과로), `dash_sfx`·`arc_cancel_sfx`. 버스는 `default_bus_layout.tres`(Master 리미터 ← SFX·BGM·UI). 소리 목록·프롬프트는 `docs/design/sound.md`.
- 배경(World)은 z_index -10 — 몸 뒤 레이어 이펙트(z -1)가 배경 위, 몸 아래에 그려진다. 화면 흔들림은 Level의 `ShakeCamera`(`camera/shake_camera.tscn`, 그룹 `shake_camera`).
- 필요 없는 Container는 Scene의 목적에 따라 생략한다.

### Main

```text
Main (Node)
├── <CurrentLevel>   현재 Level 인스턴스 (Level이 생기면)
└── Toolkit          항상 켜진 개발 툴킷 (PROCESS_MODE_ALWAYS)
```

`CurrentLevel` 같은 분류용 컨테이너는 두지 않는다. 런타임 Level 교체 코드가 생겨서 삽입 지점이 실제로 필요해지면 그때 만든다.

---

## 5. 현재 실제 Scene Tree

```text
Main (Node)                                   app/main.tscn   (run/main_scene)
├── Arena (Node2D)                            levels/arena/arena.tscn
│   ├── World
│   │   ├── Background (ColorRect)            임시 단색 배경
│   │   ├── Bounds (StaticBody2D)             Floor / Ceiling / WallLeft / WallRight (CollisionShape2D)
│   │   └── FloorVisual (ColorRect)
│   ├── Actors
│   │   ├── Player (PlayableFighter)          actors/player/player.tscn (+ player.gd, player_tuning.cfg) — 기본 사람 조작
│   │   │   ├── Visual/Sprite2D               3×3 시트, frame은 AnimationPlayer가 바꾼다
│   │   │   ├── BodyCollision
│   │   │   ├── AnimationPlayer               idle (A) / idle_b (B, 검) / walk / run / jump / land / hit·launch (경직, Fighter._play_hitstun_animation)
│   │   │   ├── Pushbox
│   │   │   ├── Combat
│   │   │   │   ├── Health / Posture / Hurtbox
│   │   │   │   ├── BO → BO2 → BO3 → BO4 (Attack) 평타 4연타 (chain_next, 맞혔을 때만)
│   │   │   │   ├── LX / SN → SN2 → SN3 → SN4 → SN5 / SK (Attack) B 스킬 (skill_up_b / skill_neutral_b / skill_down_b)
│   │   │   │   ├── AO → AO2 → AO3 (Attack) A 평타 3연타 (chain_next, 맞혔을 때만)
│   │   │   │   ├── SR / BZ / FL (Attack, SR·FL은 abilities/ 스크립트) A 스킬 (skill_up_a / skill_neutral_a / skill_down_a)
│   │   │   │   ├── SG → SGSpin → SGNova (Attack) A 궁극기 (ult_a): 명중했을 때만 회전 → 초신성
│   │   │   │   ├── AB / BA (Attack)          style 전환: A→B 무적 돌진 / B→A 뒷걸음 + 밀치기
│   │   │   │   ├── RIT (Attack)              rit_attack: 무적 선딜(맞은 척 → 발광) → 순간이동 → 발밑 빛
│   │   │   │   └── ARC → ARCFinish (Attack)  arc_counter: 원형 참격 다단히트 → follow_up 애스터리즘 마무리
│   │   │   └── TestBehavior                combat/fighter/test_behavior.gd (rush_slot = up → LX) — 역할을 바꿨을 때만 씀
│   │   └── Boss (PlayableFighter)            actors/enemies/boss/boss.tscn (+ boss.gd, boss_tuning.cfg) — 기본 AI, 페이즈 NORMAL → DETONATION → BEYOND (boss.md "STEP 4")
│   │       ├── Visual/Sprite2D
│   │       ├── BodyCollision
│   │       ├── AnimationPlayer               idle / hit·launch (경직)
│   │       ├── Pushbox
│   │       ├── Combat
│   │       │   ├── Health / Posture / Hurtbox
│   │       │   ├── O → O2 → O3 (Attack)      O 3연타 (chain_next, 맞혔을 때만)
│   │       │   ├── IF (Attack)               슈퍼아머 돌진
│   │       │   ├── BT → BTChain, AGD → AGDDive → AGDBlast, RULE → RULEWave   NORMAL 위·아래 SKILL, ULT (RULE: abilities/rule/rule_ability.gd)
│   │       │   ├── O+ → O2+ → O3+, IF+ → IF+Burst, BT+ → BT+Finish → BT+Chain, AGD+ → AGD+Blast → AGD+Drop   DETONATION·BEYOND 슬롯
│   │       │   ├── END → ENDBlast → ENDFinal (Attack)   BEYOND ULT
│   │       │   ├── ToDetonation / ToBeyond (Attack)     페이즈 전환 동작 (무적, 캔슬 불가)
│   │       │   ├── RIT → RITUpper (Attack)   rit_attack: 불길(무적) → 지면 강타 → follow_up 순간이동 어퍼컷
│   │       │   └── ARC → ARCFinish (Attack)  arc_counter: 연쇄 폭발 다단히트 → follow_up 큰 폭발
│   │       ├── TestBehavior                  combat/fighter/test_behavior.gd (rush_slot = neutral → IF / IF+) — PASSIVE / REPEAT / APPROACH / GUARD / ARC / TRAINING + RIT·재카운터 확률 반응, AI(기본) = BossAI에 위임
│   │       └── BossAI                        actors/enemies/boss/boss_ai.gd — 진짜 AI "야수" (STEP 6)
│   └── Projectiles (Node2D)                  그룹 projectile_container — FL 빛줄기, SR 별빛 (Projectile)
├── Hud (CanvasLayer, layer 2)               ui/hud/hud.tscn — 플레이어용 HUD (player/boss export = 아레나의 두 Fighter, hud_tuning.cfg: round_time, 0 = 무한 ∞)
│   ├── Canvas (Control)                     체력·자세·이름·시간·%·모드를 _draw로
│   └── PlyinSign / RaviaxSign (TextureRect) 사인 궁극기 통 (ui/hud/sign_fill.gdshader)
├── ResultScreen (CanvasLayer, layer 3)      ui/menus/result_screen.tscn — 승패: 누가 쓰러지면 K.O → ko_hold초 뒤 정지 + 결과 + 재도전/닫기 (패드 Y = player_attack로도 선택, process_mode ALWAYS, result_screen_tuning.cfg)
├── Bgm (AudioStreamPlayer, bus BGM)         app/bgm.tscn — 전투 BGM. 후보 곡 tracks, 도입 loop_start초 뒤부터 반복, 툴킷 M으로 곡 순환(재시작해도 유지), bgm_tuning.cfg: volume_db·default_track
└── Toolkit (CanvasLayer)                     toolkit/toolkit.tscn
    └── DebugHud (Control)                    toolkit/debug_hud.gd
        └── InfoLabel (Label)
```

- `Tuning` (`core/data/tuning.gd`): 씬 루트가 `_enter_tree()`에서 `Tuning.apply(self)`. 자가검사: `godot --path . --headless -s res://core/data/tuning_test.gd`.
- `Toolkit` (`toolkit.gd`, `toolkit_tuning.cfg`): F1 HUD, F2 Hitbox(빨강)·Hurtbox(초록)·Pushbox(노랑) 표시, F3 슬로모션, F4 프레임 진행 모드, F5 틱 1회 진행, F6 AI 쪽 테스트 행동 순환, F7 AI 쪽 공격 1회 요청, F9 AI 쪽 O 슈퍼아머 순환, F8 보스 AI 기분 강제 순환(STALK → RAMPAGE → GLOAT), `8` 궁극기 자원 가득, `7` 템포 프리셋 순환(파일값 → 묵직 → 아주 묵직, 두 Fighter 모두 — 재시작하면 파일값), `0`/패드 왼쪽 스틱 누르기 역할 바꾸기(내가 보스, 플라인은 AI — 재시작해도 유지), `5`/패드 Minus 길게 재시작, Esc/`6`/패드 Plus 일시정지. 재시작하면 정지·슬로모션이 풀린다.
- `DebugHud`: FPS, 씬, 슬로모션·정지 상태, Fighter마다 상태·공격 구간·HP·경직·히트스톱·마지막 전투 이벤트.
- 입력 배치와 커맨드 규칙: `docs/design/plyin.md` "조작".
- 시트 측정·다듬기 (`toolkit/sheet_metrics/`, 게임에 안 들어가는 에셋 파이프라인 도구): 생성 시트를 확정 원본과 숫자로 비교(`sheet_metrics.gd`: 몸 크기·키·폭·원본 팔레트 밖 색·반투명·외곽 밝기·뾰족한 끝)하고, 원본 팔레트 맞춤·발 기준 세로 늘리기(`sheet_cleanup.gd`). 사용법은 각 파일 맨 위. 다른 공격·보스 시트에도 그대로 쓴다. `plyin_idle_b.py`는 기존 idle에 내린 팔과 빛의 검을 그려 B 대기 시트를 만든다.
- 기술 그림 공정 KINETIC: 과정은 공용 스킬(`~/.claude/skills/kinetic/`, 이 저장소 밖), STAR 전용 정보와 도구는 `.claude/kinetic/`(`profile.md` + `kinetic.py`). 실제 전투를 프레임마다 찍는 `toolkit/capture_attack.gd`를 쓴다 (게임에 안 들어감). 기술별 진행 기록은 `docs/design/kinetic/`.
- FL 경로 비교 창: `toolkit/fl_paths/Open_FL_Paths.cmd` (12발을 펼쳐 채움·빈 곳·되짚음·다른 정도를 봄). 표만: `godot --path . --headless -s res://toolkit/fl_paths/fl_paths.gd -- stats`.
- `V` 비교 후보 중 수치는 `toolkit_tuning.cfg`의 `compare_values` (기술은 `toolkit.tscn`의 `compare_attack`).
- 전체 자가검사 한 번에: `godot --path . --headless -s res://toolkit/run_all_tests.gd` (모든 `*_test.gd`를 따로 실행하고 OK/FAIL 요약, 실패 있으면 종료 코드 1). 커밋 전에 돌린다 — 일부만 돌리면 다른 검사의 실패가 "원래 있던 것"으로 쌓인다.
- 프레임 수를 세는 검사는 시작할 때 `set_tempo(Vector4.ONE)`으로 템포 배율을 1.0에 고정하거나, 고정 프레임 대신 조건(`_until`)으로 기다린다. tuning 파일의 템포·히트스톱이 바뀌어도 검사가 깨지지 않게.
- 헤드리스 자가검사 (`godot --path . --headless -s res://<경로>`): `core/data/tuning_test.gd`, `actors/player/player_run_test.gd`, `actors/player/player_input_test.gd`(가상 패드 이벤트), `combat/combat_test.gd`, `combat/dash_test.gd`, `combat/reciprocal_test.gd`, `combat/defense_test.gd`, `combat/arbitration_test.gd`, `combat/counter_test.gd`(RIT·ARC·재카운터), `combat/combo_test.gd`(연타·스킬 캔슬·쿨타임·방향 커맨드·보스 O 연타·IF), `combat/ao_test.gd`(실제 아레나: AO 3연타 → ARC·STYLE·LX / BZ 연결), `combat/sheet_test.gd`(LAB 시트 재생기 — 두 캐릭터, 시험용 채택본 `combat/effects/sheet_fixture/`), `combat/style_test.gd`(AB/BA·스타일 버퍼·전환 중 피격·투사체 소유권), `combat/a_skill_test.gd`(실제 아레나: BZ·FL·SR·SG·궁극기 자원), `levels/arena/arena_test.gd`(실제 main 씬 — 에디터 저장으로 스크립트가 지워지지 않았는지), `toolkit/toolkit_test.gd`(프레임 진행, V 몸 그림 비교), `toolkit/lab_sync/lab_sync_test.gd`(LAB 가져오기: 최신·지정 버전, 손상·사라진 구간 거절), `toolkit/sheet_metrics/sheet_metrics_test.gd`(시트 측정·다듬기: 같은 그림 차이 0·절반 크기·팔레트 맞춤·발 위치 유지), `ui/hud/hud_test.gd`(HUD 연결·사인 통 = 궁극기 자원·사인 뒤 캐릭터면 흐림·기본 무한 시간·시간 0 → 정지), `ui/menus/result_screen_test.gd`(쓰러짐 → K.O → 정지·결과·재도전 포커스 → 재도전 = 새 판), `combat/swap_test.gd`(역할 바꾸기: 보스 조작·플라인 AI·재시작 유지), `combat/boss_arsenal_test.gd`(보스 페이즈별 슬롯·모든 기술·페이즈 전환 보류/버림/역할 바꾸기/자동·BEYOND·END, 대표 콤보 연결을 `[Route]`로 출력), `combat/adf_test.gd`(ADF 타이밍: SBS → RULE·RULE+·NV가 SBS 안에 꽂힘·늦으면 SBS가 먼저 끝남·무적 다운과 시전자 후딜·보스 AI의 NV 선딜 끊기, `[ADF]` 측정 출력), `combat/arc_transition_test.gd`(ARC 자세 → O·SKILL·ULT·스타일 전환, 거절·잔류 판정·같은 틱 반격 우선(처리 순서 양쪽)·보스 페이즈 슬롯, 직접 캔슬과 ARC 경유 연결을 `[Link]`, ARC → O → ARC 반복을 `[Loop]`로 출력), `combat/vfx_test.gd`(공통 VFX: 한 번 재생 후 사라짐·히트스톱 정지 선택·대상 추적·레이어·판정 첫 프레임 이펙트가 판정 범위와 같은 자리·맞힘 터짐·가드 스파크·대시 잔상·ARC/SBS/아머 상태 표시·선딜 루프 재시작·화면 흔들림), `combat/sfx_test.gd`(효과음: 버스·리미터, 판정 첫 프레임 휘두름 소리, 맞힘 소리는 판정 결과로·가드면 없음, 강한 타격이 크고 낮게, 겹침 제한, 다 울리면 사라짐, 보스 대시 낮게, ARC 캔슬 — 소리 자체는 못 들음), `combat/effect_test.gd`(상태 이펙트: 맞힌 쪽 별이 Effects에 떴다 사라짐·가드엔 없음·SBS 루프·ARC 진입·RIT 신호·보스 각성 폭발과 코트 불), `combat/pose_test.gd`(공격 자세: 모든 Attack에 pose와 그 애니메이션 — 누락 기술 이름 출력, 장 = 선딜/판정/후딜, 공격 중 피격 → hit, 끝나면 idle), `combat/tempo_test.gd`(템포 배율: 경직·히트스톱 ×배율, 기술 속도, 에어본 슬로모션 — 거리 같고 체공 1/s, 툴킷 프리셋 순환), `combat/input_buffer_test.gd`(선입력: 히트스톱 중 버퍼 유지·경직/후딜 끝 직전 점프·대시 실행·대시 방향은 누른 순간·유효 시간 경과 시 버림·나중 입력 실행 시 묵은 입력 버림·연타 쌓임 없음·사람이 조작하는 보스도 같음), `actors/enemies/boss/boss_ai_test.gd`(보스 AI: 접근·의도 유지·맞힌 O → 루트 진행·가드면 O 연타만·쿨타임 → 재평가·O → ARC → O·역할 바꾸기 예약 비움·가드 안 함·ADF에 SBS 조건 없음·DETONATION 열, 페이즈별 루트가 어디까지 이어지는지 `[Route]` 측정 출력). 보스 행동에 기대는 검사는 TestBehavior 모드를 명시한다 (보스 기본 = AI).

---

## 6. 엔진 제약에 따른 예외

| 항목 | 내용 | 이유 |
|---|---|---|
| `BodyCollision` | 컨테이너가 아니라 `CollisionShape2D` 노드 자체의 이름 | CharacterBody2D의 충돌 모양은 직계 자식이어야 동작한다 |
| `Collision` (Area2D, 지형 감지용) | layer 0이어도 `monitorable`은 켜 둔다 | `monitorable = false`인 Area2D는 TileMap 바디를 감지하지 못한다 (Godot 4.7 확인) |
| `Lifetime` | 별도 노드가 필요할 만큼의 로직이 없으면 스크립트 변수(`max_lifetime` 등)로 대체해도 된다 | 빈 역할 Node를 만들지 않는다 |
| 반전되면 안 되는 표시 노드 (`Label` 등) | `Visual` 밖, Root 직속에 둔다 | `Visual` 아래에 두면 좌우 반전 때 글자가 뒤집힌다 |

## 7. 개정

이 문서는 영구 불변 규칙이 아니다. 특정 역할 Node가 계속 빈 Node가 되거나, 두 폴더의 책임 경계가 계속 애매하거나, AI가 규칙을 반복적으로 오해하면 개정한다.
수정 기준은 "더 이론적으로 아름다운가?"가 아니라 **"실제 제작 마찰을 줄이는가?"**다.
