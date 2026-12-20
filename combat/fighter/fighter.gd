class_name Fighter
extends CharacterBody2D

## Plyin과 보스가 공유하는 전투 몸통. 공통 행동(공격 시작, 피격 반응, 히트스톱, 밀어내기)을 실행한다.
## 무엇을 할지는 고르지 않는다: Player는 입력을 해석해서, Boss는 AI 판단으로 같은 API(start_attack 등)를 부른다.
##
## velocity는 _physics_process 한 곳에서 상태별로만 정한다 (입력이 넉백을 덮어쓰지 않도록):
##   FREE    - _control()이 정한다 (Player: 입력, Boss: AI)
##   ATTACK  - 공격이 정한다 (지상: 전진 또는 정지 / 공중: 관성 유지, 착지해도 공격은 이어짐)
##   DASH    - 정한 방향으로 dash_speed 고정 (방향 전환 불가). 공중 대시는 수직 속도 0에서 중력 없이 수평으로,
##             끝나면 기존 공중 이동처럼 0부터 다시 떨어진다. 벽에 막히면 바로 끝. FREE·DASH에서 공격으로 캔슬 가능
##   HITSTUN - 넉백 (땅에서는 마찰로 감속), 경직이 끝나면 FREE. pin 타격(BZ·FL)이면 경직 동안 제자리에 고정
##             (공중이어도 떨어지지 않음). 다음 pin 타격이 없으면 경직이 끝나는 대로 풀린다 — 시전이 끊겨도 같다
##   GUARDSTUN - 가드 경직. 밀려나기만 한다. 이 동안에도 계속 뒤를 누르고 있으면 다음 타격도 막는다
##   SBS     - 자세 격파 (Stance Break State). sbs_frames 동안 아무 행동 불가. 추가 피격은 피해·넉백만 받고
##             SBS를 끊거나 늘리지 않는다 — 궁극기(P3 = ADF)만 예외: SBS를 끝내고 그 타격의 경직·다운을 그대로 건다.
##             끝나면 자세 게이지를 0으로 되돌리고 FREE
##   다운    - HITSTUN의 한 형태. Hitbox.down_frames(ADF 결정타)에 맞으면 그 시간 동안 무적 + 자세 게이지 잠김(0),
##             RIT 신호 없음 → 결정타 뒤 콤보로 이어지지 않는다 (디렉터 2026-12-12). 끝나면 자세 0으로 FREE
## 히트스톱 중에는 아무것도 진행하지 않는다 (이동·중력·공격 구간·자세 회복·애니메이션 모두 정지).
##
## 뒤로 가드 (plyin.md "가드"): 피격 순간, 땅 위 + FREE(또는 GUARDSTUN) + 달리는 중 아님 + hold_direction이
## 공격자 위치의 반대쪽이면 가드. hold_direction은 Player는 입력으로, AI는 직접 정한다 — 같은 규칙.
## 공격 대 방어 (combat_rules.md 1.3): 공격 우선도 > 방어 우선도면 관통(피격). 가드는 guard_priority,
## 슈퍼아머는 공격 중인 Attack의 armor_priority (startup+active). 판정 순서·동시 충돌은 CombatArbiter.
##
## COUNTER (combat_rules.md 3장, STEP 2D). 동작·연출은 각 캐릭터의 rit_attack / arc_counter Attack이 가진다:
##   RIT - 피격 경직(HITSTUN) 중 맞을 때마다 확률(체력이 적을수록 높음)로, 경직 안의 무작위 순간에 rit_window 동안
##         신호(rit_color 깜빡임)가 뜬다. 그동안 start_rit() → 상대의 공격을 끊고 rit_attack 시작. 신호 없이 누르면
##         rit_miss_lockout 동안 RIT 불가 (연타 방지). allows_rit = false인 공격(RIT·ARC 타격)에 맞으면 신호 없음.
##   ARC - start_arc() → 카운터 자세(State.ARC): arc_startup 뒤 arc_window 동안 P2 이하 공격을 받아냄(COUNTERED,
##         피해 없음) → 상대를 arc_stun 동안 묶고 arc_counter 시작. 못 받으면 arc_recovery 뒤 FREE.
##         FREE·가드 경직에서, 또는 공격 중 언제든 공격을 캔슬해서 쓸 수 있다 (ARC = 캔슬 겸 반격, 2026-12-05).
##         전환 (STEP 4.5): arc_exit_from ~ arc_exit_until 동안 start_attack()이 받아들여지면 ARC를 끝내고 그 기술로 넘어간다
##         (O·SKILL·ULT·스타일 전환 — 다음 기술의 쿨타임·자원·조건은 그대로 검사, 거절되면 ARC 그대로). 같은 틱의 타격은
##         CombatArbiter가 행동 결정보다 먼저 판정하므로 받아낸 타격이 있으면 반격이 이긴다(반격 중엔 캔슬 불가 — #33).
##         같은 구간에 땅 위에서 뒤(상대 반대쪽)를 새로 누르면 ARC를 끝내고 뒤로 걷기 = 가드 (_arc_guard_exit).
##         ARC → ARC 재시작, 헛침 후딜(전환 구간 뒤)에서의 이탈은 없다.
##         RIT 대응 전용이 아닌 평범한 대치용 반격기다 — 상대 RIT 신호를 보고 쓰면 재카운터가 될 뿐.
##         원거리(투사체) 공격을 받아내면 적 앞까지 순간이동한 뒤 같은 반격. 자원·쿨타임은 보류.
##   재카운터가 RIT의 첫 동작(피격된 척 / 불길)만 받아치는 것은 타이밍으로 성립한다 [임시]: RIT는 첫 동작 동안
##   무적이고, 첫 동작이 끝난 뒤 ARC를 누르면 arc_startup 때문에 RIT 타격 전에 자세가 서지 않는다.
##
## 궁극기 자원 (combat_grammar.md 1장: 피해를 주거나 받으면 충전): 맞을 때 받은 피해 × ult_gain_taken, 때릴 때 준 피해 ×
## ult_gain_dealt (투사체 포함 — 맞는 쪽이 공격자에게 채워 준다). 궁극기(P3) 타격으로는 공격자 자원이 차지 않는다.
## ult_cost가 있는 공격은 시작할 때 자원을 쓰고, 맞히지 못하고 끝나면 일부를 돌려받는다 (Attack). 스타일 전환과 무관.
##
## '불' (STEP 4, 보스 IF+·BT+): 불 타격(Hitbox.burn_frames)에 맞으면(가드 제외) 그동안 burn_interval마다 burn_damage를
## 받는다. 새 불은 남은 시간을 덮어쓴다(쌓이지 않음). 타격이 아니라 지속 피해라 경직·히트스톱·자세 피해·RIT 신호가 없고
## Hurtbox를 거치지 않는다 — Health.take_damage만 부른다. 히트스톱 동안은 멈춘다.
## cooldown_scale: 기술을 쓸 때 쿨타임에 곱한다 (보스 BEYOND "쿨타임 감소"). 이미 돌고 있는 쿨타임은 바꾸지 않는다.
##
## 씬 구성: Visual, BodyCollision, Pushbox(Area2D), Combat/Health, Combat/Posture, Combat/Hurtbox,
##          Combat/<기술>(Attack), AnimationPlayer.

enum State { FREE, ATTACK, HITSTUN, DASH, GUARDSTUN, SBS, ARC }

const HIT_FLASH := Color(3.0, 3.0, 3.0)
const DASH_TINT := Color(0.55, 0.9, 1.6)
const GUARD_FLASH := Color(0.5, 1.8, 0.7)
const SBS_TINT := Color(1.6, 0.45, 1.5)
const KO_TINT := Color(0.35, 0.35, 0.35)
const ARMOR_FLASH := Color(2.2, 1.2, 0.3)
const CLASH_FLASH := Color(2.2, 2.2, 0.4)
const ARC_TINT := Color(0.6, 0.75, 1.5)
const ARC_MISS_TINT := Color(0.55, 0.55, 0.6)
const COUNTER_FLASH := Color(1.4, 2.4, 3.0)
const BURN_TINT := Color(2.0, 0.9, 0.4)
## ARC 카운터 자세의 방어 우선도 (combat_rules.md 3.2 확정: P2). P3은 관통.
const ARC_DEFENSE_PRIORITY := 2

@export var gravity: float = 2000.0
## 템포 배율 (2026-12-05, 1.0 = 각 기술 수치 그대로). 툴킷 7키로 프리셋 비교.
##   hitstun_scale·hitstop_scale: 내가 맞힌 상대의 경직 / 히트스톱(양쪽 멈춤) 배율 — 때린 쪽 값. 가드 경직은 그대로.
##   attack_tempo: 내 기술의 선딜·판정·후딜(캔슬 창 포함)을 한꺼번에 늘림 (1.2 = 20% 느리게, 1.0 이상). 이동·대시·ARC는 그대로.
##   juggle_speed_scale: 내가 맞아 공중에 뜬 경직의 슬로모션 배율 — 궤적 모양·거리는 그대로, 0.7이면 70% 속도로 천천히 (뜨는 넉백 ×s, 경직 중 중력 ×s²). 맞는 쪽 값.
@export var hitstun_scale: float = 1.0
@export var hitstop_scale: float = 1.0
@export var attack_tempo: float = 1.0
@export var juggle_speed_scale: float = 1.0
var _attack_clock := 0.0
## 피격 넉백이 땅에서 줄어드는 정도 (px/s²). 클수록 덜 밀려남.
@export var knockback_friction: float = 1200.0
## 벽 반동: 상대가 벽에 막혀 못 밀려난 넉백 거리를 이 비율만큼 때린 쪽(근접 공격)이 대신 뒤로 밀려난다. 0 = 끔.
@export var wall_push_scale: float = 1.0
var _wall_push := 0.0
## 대시 속도 (px/s).
@export var dash_speed: float = 1000.0
## 대시 지속 (프레임).
@export var dash_frames: int = 10
## 대시가 끝난(또는 끊긴) 뒤 다시 쓸 수 있을 때까지 (프레임).
@export var dash_cooldown: int = 18
## 착지 전 공중 대시 횟수.
@export var air_dashes: int = 1
## 대시를 공격으로 캔슬할 때 남기는 수평 속도 비율 (0~1). 공중 공격은 관성을 유지하므로 이 속도로 날아간다.
@export var dash_cancel_carry: float = 0.4
## SBS 지속 (프레임). 고정값 — 추가 피격으로 늘거나 줄지 않는다.
@export var sbs_frames: int = 120
## 가드의 방어 우선도. 이보다 높은 우선도의 공격은 가드를 뚫는다 [임시: 2 — 평타·스킬은 막고 궁극기는 못 막음].
@export_range(1, 3) var guard_priority: int = 2
## RIT 기술 (첫 Attack. 이어지는 동작은 follow_up). 비어 있으면 RIT 없음.
@export var rit_attack: Attack
## ARC 성공 시 반격 (첫 Attack). 비어 있으면 ARC 없음.
@export var arc_counter: Attack
## RIT 신호 확률: 체력이 가득일 때 / 거의 없을 때 (피격 한 번마다, 그 사이는 비례).
@export var rit_chance_full_hp: float = 0.3
@export var rit_chance_low_hp: float = 0.8
## RIT 신호가 떠 있는 시간 = 입력 가능 시간 (프레임).
@export var rit_window: int = 15
## 신호 없이 COUNTER를 누르면 이 동안 RIT 불가 (프레임).
@export var rit_miss_lockout: int = 20
## RIT 신호와 RIT 첫 동작의 색 (Plyin 스파클 / 보스 불길).
@export var rit_color: Color = Color(2.6, 2.6, 1.2)
## 순간이동할 때 상대 중심에서 떨어지는 거리 (px).
@export var teleport_distance: float = 70.0
## ARC: 자세를 잡기까지 / 받아내는 시간 / 못 받았을 때 빈틈 (프레임).
@export var arc_startup: int = 5
@export var arc_window: int = 24
@export var arc_recovery: int = 20
## ARC 성공 시 상대가 묶이는 시간 (프레임). 반격이 닿을 때까지.
@export var arc_stun: int = 40
## 콤보 중 맞힌 공격을 캔슬해 ARC로 들어가는 순간 양쪽 모두 이만큼 멈춘다 (프레임, 연출 — 서로의 남은 시간 관계는 그대로) [임시].
@export var arc_cancel_freeze: int = 10
## RIT 속임수가 드러나는 순간(맞은 척이 끝나고 발광으로 바뀌는 프레임) 양쪽 모두 이만큼 멈춘다 (프레임, ARC 캔슬처럼 어둠 + 패링 불꽃 + rit_sfx).
## 반격이 순간이동처럼 갑자기 튀어나와 어리둥절하지 않게 (디렉터 2026-12-07). 0이면 멈춤 없음.
@export var rit_freeze: int = 16
## RIT 순간이동 경로에 남기는 반짝임 개수 (hit_effect를 경로 위에 고르게). 0이면 없음 (plyin.md RIT 3단계).
@export var rit_trail_sparkles: int = 0
## 상태 이펙트 (STEP 5, 임시 그림 assets/temporary/effects — 비어 있으면 없음, 몸 색 틴트는 그대로 보조).
##   hit_effect: 내가 맞힐 때 상대 몸(판정이 겹친 곳)에 뜨는 내 문법의 별 (플라인 스파클 / 보스 💥) — 투사체 포함
##   rit_signal_effect: 내 RIT 신호가 켜지는 순간 번쩍 (몸을 따라감) / arc_entry_effect: ARC 자세 진입 / arc_counter_effect: ARC로 받아낸 순간
##   sbs_effect: SBS 동안 켜 두는 루프 (자식 노드, 머리 위)
@export var hit_effect: PackedScene
@export var rit_signal_effect: PackedScene
@export var arc_entry_effect: PackedScene
@export var arc_counter_effect: PackedScene
## 콤보 중 ARC 캔슬 연출 (온 맵 어둠 + 시전자 주위 프리즘 빛, arc_cancel_freeze 동안). 비어 있으면 정지만.
@export var arc_cancel_effect: PackedScene
## RIT 속임수가 드러나는 순간 내 몸에서 상대 쪽으로 튀는 패링 불꽃 (내 문법의 색 — ShapeVfx SHIELD). 시간 정지 어둠은 arc_cancel_effect를 같이 쓴다.
@export var rit_parry_effect: PackedScene
@export var sbs_effect: CanvasItem
## STEP 7A 공통 VFX (combat/effects — Vfx). 비어 있으면 없음.
##   impact_effect: 내가 맞힐 때 hit_effect와 함께 뜨는 내 문법의 터짐 (ShapeVfx BURST) — 히트스톱이 길수록 크다.
##                  RIT·ARC 반격이 시작되는 순간에도 내 몸에 크게 뜬다.
##   guard_effect: 내가 막을 때(가드) / 슈퍼아머로 버틸 때 내 몸 앞에 (ShapeVfx SHIELD, 몸을 따라감)
##   afterimage_color: 대시 잔상·순간이동 잔상 색 (알파 0 = 잔상 없음)
@export var impact_effect: PackedScene
@export var guard_effect: PackedScene
@export var afterimage_color: Color = Color(0, 0, 0, 0)
## STEP 7B 효과음 (combat/effects/sfx.gd — Sfx, 임시 소리 assets/temporary/audio). 비어 있으면 무음.
##   impact_sfx: 내가 맞힐 때 — 공격 시작이 아니라 판정 결과로 (가드당하면 안 울림). 히트스톱이 길수록(강한 타격) 크고 낮게.
##   dash_sfx: 대시·순간이동 / arc_cancel_sfx: 콤보 중 ARC 캔슬로 멈추는 순간
@export var impact_sfx: AudioStream
@export var dash_sfx: AudioStream
@export var arc_cancel_sfx: AudioStream
## RIT 속임수가 드러나는 순간 (패링 + 시간 정지). 높낮이는 shared_sfx_pitch.
@export var rit_sfx: AudioStream
## 두 캐릭터가 같이 쓰는 소리(대시·ARC 캔슬)의 높낮이 배율 — 보스는 낮고 무겁게.
@export var shared_sfx_pitch: float = 1.0
## ARC 자세에서 다른 기술로 빠져나갈 수 있는 구간 (arc_frame 기준, 양끝 포함) [임시, STEP 4.5].
## 기본: 자세가 선 뒤(받아냄 시작과 같음)부터 받아냄 구간 끝까지 — 헛침 후딜에선 못 빠져나감.
@export var arc_exit_from: int = 6
@export var arc_exit_until: int = 29
## '불' 지속 피해 간격 (프레임).
@export var burn_interval: int = 30
## 기술 쿨타임 배율 (1 = 그대로). 쓸 때 적용.
@export var cooldown_scale: float = 1.0
## 궁극기 자원 최대치와 충전 비율 (피해 1당).
@export var ult_max: float = 100.0
@export var ult_gain_dealt: float = 0.5
@export var ult_gain_taken: float = 0.3

var state: State = State.FREE
## +1 오른쪽, -1 왼쪽. Visual.scale.x와 같다.
var facing: int = 1
## LAB 몸 그림이 바꾸는 Sprite2D 설정. 걸기 전 값을 _body_before에 두고 되돌린다.
const BODY_SHEET_PROPERTIES: Array[StringName] = [&"hframes", &"vframes", &"region_enabled", &"region_rect", &"region_filter_clip_enabled", &"centered", &"flip_h", &"offset", &"position", &"texture_filter", &"z_index"]
var _body_before := {}
var attack: Attack = null
var hitstun: int = 0
var hitstop: int = 0
var dash_left: int = 0
var dash_cooldown_left: int = 0
var air_dashes_left: int = 0
var _dash_dir: int = 1
var guardstun: int = 0
var sbs_left: int = 0
## 지금 누르고 있는(또는 AI가 정한) 좌우 방향. -1 / 0 / +1. 뒤로 가드 판정에 쓴다.
var hold_direction: int = 0
## 디버그 HUD: 마지막 피격이 가드였는지.
var last_guarded: bool = false
## 히트스톱 동안 보여줄 색 (피격 흰색 / 가드 초록 / 슈퍼아머 주황 / 상쇄 노랑).
var _flash: Color = Color.WHITE
## 디버그 HUD용 마지막 전투 이벤트.
var last_event: String = ""
## RIT 신호가 남은 프레임. 0보다 크면 신호가 떠 있다 (상대도 본다).
var rit_signal: int = 0
var arc_frame: int = 0
## ARC 중 뒤(상대 반대쪽)가 한 번 떼졌는가 — ARC 전부터 누르던 뒤로는 ARC가 풀리지 않게.
var _arc_back_armed := false
var rng := RandomNumberGenerator.new()
var _rit_delay: int = -1
var _attacks: Array[Attack] = []
var _rit_lockout: int = 0
## 마지막 피격이 pin 타격이었다: HITSTUN 동안 제자리 고정.
var _pinned := false
## 지금 HITSTUN이 ADF 다운이다 (무적·자세 잠김).
var _down := false
## 고정이 그 판정이 켜져 있는 동안만일 때(Hitbox.pin_while_active) 그 판정. 꺼지면 고정만 풀린다.
var _pin_hitbox: HitboxComponent = null
## 궁극기 자원 (0 ~ ult_max).
var ult: float = 0.0
## '불' 남은 프레임 / 한 번에 받는 피해.
var burn_left: int = 0
var burn_damage: int = 0
## 이펙트 열기 (보스 페이즈 0~2 — FLAME 이펙트가 커지고 하얗게 달아오름). Boss가 정한다.
var vfx_heat: int = 0

@onready var visual: Node2D = $Visual
@onready var body_sprite: Sprite2D = get_node_or_null(^"Visual/Sprite2D")
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var pushbox: Area2D = $Pushbox
@onready var health: HealthComponent = $Combat/Health
@onready var hurtbox: HurtboxComponent = $Combat/Hurtbox
@onready var posture: PostureComponent = $Combat/Posture


func _ready() -> void:
	add_to_group(&"fighters")
	facing = 1 if visual.scale.x >= 0.0 else -1
	hurtbox.hit_received.connect(_on_hit_received)
	hurtbox.defense_check = defend_against
	posture.broken.connect(_enter_sbs)
	# HP 0이면 Hurtbox가 모든 타격을 거부한다 — 조용히 안 맞는 것처럼 보이지 않게 확실히 표시한다.
	health.died.connect(func() -> void: log_event("KO — 더 이상 맞지 않음. 5 또는 패드 Minus 길게: 재시작"))
	for node in $Combat.get_children():
		if node is Attack:
			node.hitbox.hit_landed.connect(_on_hit_landed.bind(node.hitbox))
			node.finished.connect(_on_attack_finished.bind(node))
			_attacks.append(node)


func _physics_process(delta: float) -> void:
	# 이 틱의 모든 타격을 먼저 판정한다 (틱당 한 번 — 처음 도착한 Fighter가 돌린다).
	# 하위 클래스의 행동 결정(_pre_tick)은 판정 뒤에 — 그래야 어느 Fighter가 먼저 처리되든 결과가 같다.
	CombatArbiter.step(get_tree())
	_pre_tick()
	if sbs_effect:
		sbs_effect.visible = state == State.SBS  # 히트스톱 중에도 격파 순간부터 보이게
	if hitstop > 0:
		hitstop -= 1
		animation_player.speed_scale = 0.0
		visual.modulate = _flash
		return
	animation_player.speed_scale = 1.0
	visual.modulate = Color.WHITE

	posture.tick()
	_tick_burn()
	for a in _attacks:
		if a.cooldown_left > 0:
			a.cooldown_left -= 1
	if dash_cooldown_left > 0:
		dash_cooldown_left -= 1
	if is_on_floor():
		air_dashes_left = air_dashes
	elif state != State.DASH:
		velocity.y += gravity * delta * (juggle_speed_scale * juggle_speed_scale if state == State.HITSTUN else 1.0)
	match state:
		State.FREE:
			_control(delta)
		State.ATTACK:
			# attack_tempo: 기술 한 프레임을 틱 tempo번에 한 번 진행. 쉬는 틱엔 기술 쪽 처리를 통째로 건너뜀 (속도는 이전 틱 그대로)
			_attack_clock += 1.0 / attack_tempo
			if _attack_clock < 1.0:
				pass
			elif attack.tick():
				_attack_clock -= 1.0
				if attack == rit_attack and attack.frame == _rit_reveal_frame():
					_rit_reveal()
				if attack.frame == attack.teleport_frame:
					if attack.teleport_front_range > 0.0:
						_teleport_ahead()
					else:
						_teleport_to(true)
				if attack.self_damage > 0 and attack.frame == attack.startup + 1 and health.hp > 1:
					health.take_damage(mini(attack.self_damage, health.hp - 1))
					log_event("%s 자폭 피해 -%d" % [attack.name, attack.self_damage])
				if is_on_floor() and attack.launch_velocity == Vector2.ZERO:
					velocity.x = facing * attack.advance_speed if attack.is_advancing() else 0.0
				if (attack.land_ends and is_on_floor() and attack.frame > 1) or (attack.hit_ends and attack.landed):
					attack.skip_to_end()
				attack.steer(self)
			else:
				var next := attack.follow_up if attack.landed or not attack.follow_up_needs_hit else null
				attack = null
				state = State.FREE
				if next:
					start_attack(next)
		State.HITSTUN:
			if _pinned and _pin_hitbox and not (is_instance_valid(_pin_hitbox) and _pin_hitbox.active):
				_pinned = false  # 빔이 꺼졌다 — 경직은 남고 그 자리에서 떨어짐
			if _pinned:
				velocity = Vector2.ZERO
			else:
				_slide_to_stop(delta)
			_tick_rit_signal()
			hitstun -= 1
			if hitstun <= 0:
				state = State.FREE
		State.ARC:
			_slide_to_stop(delta)
			arc_frame += 1
			if arc_frame > arc_startup + arc_window + arc_recovery:
				state = State.FREE
				log_event("ARC 헛침 — 자세 풀림")
			elif _arc_guard_exit():
				state = State.FREE
				log_event("ARC 전환 → 뒤로 걷기·가드 (%df째)" % arc_frame)
				_control(delta)
		State.GUARDSTUN:
			_slide_to_stop(delta)
			guardstun -= 1
			if guardstun <= 0:
				state = State.FREE
		State.SBS:
			_slide_to_stop(delta)
			sbs_left -= 1
			if sbs_left <= 0:
				state = State.FREE
				posture.reset()
				log_event("SBS 종료 — 자세 게이지 0")
		State.DASH:
			if afterimage_color.a > 0.0 and dash_left % 2 == 0:
				Afterimage.leave(self, afterimage_color)
			# 시작 프레임 포함 dash_frames 프레임 동안 이동한다.
			dash_left -= 1
			if dash_left > 0:
				velocity.x = _dash_dir * dash_speed
			else:
				velocity.x = 0.0
				_end_dash()

	if _rit_lockout > 0:
		_rit_lockout -= 1
	if state != State.HITSTUN:
		rit_signal = 0
		_rit_delay = -1
		if _down:
			_down = false
			posture.reset()
			log_event("다운 끝 — 자세 게이지 0")
	hurtbox.invincible = (attack != null and attack.is_invincible()) or _down

	if _wall_push != 0.0:
		move_and_collide(Vector2(_wall_push * delta, 0.0))
		_wall_push = move_toward(_wall_push, 0.0, knockback_friction * delta)
	var before_x := global_position.x
	move_and_slide()
	if state == State.DASH and is_on_wall():
		_end_dash()
	_push_apart(before_x)
	_update_animation()
	if state == State.DASH:
		visual.modulate = DASH_TINT
	elif state == State.SBS:
		# 깜빡여서 일반 경직과 구별
		visual.modulate = SBS_TINT if (sbs_left / 6) % 2 == 0 else Color.WHITE
	elif rit_signal > 0:
		visual.modulate = rit_color  # 깜빡이지 않고 창 내내 켜 둠 — 켜진 동안 = 누를 수 있는 동안
	elif state == State.ARC:
		# 받아냄 가능 = 진한 파랑, 자세 잡는 중 = 옅은 파랑, 헛침 후딜 = 회색
		visual.modulate = ARC_TINT if is_arc_active() else ARC_MISS_TINT if arc_frame > arc_startup + arc_window else ARC_TINT.lerp(Color.WHITE, 0.6)
	elif attack and attack.is_invincible():
		# RIT 첫 동작: 순간이동 전 앞 절반은 맞은 척(흰 번쩍), 그 뒤는 발광
		var feint := attack.teleport_frame > 0 and attack.frame * 2 < attack.teleport_frame
		visual.modulate = HIT_FLASH if feint else rit_color
	elif burn_left > 0 and (burn_left / 4) % 2 == 0:
		visual.modulate = BURN_TINT
	if health.is_dead():
		visual.modulate = KO_TINT


func _slide_to_stop(delta: float) -> void:
	if is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)


## 하위 클래스: 지금 달리는 중인지 (뒤로 달리기는 가드 불가). Player가 덮어쓴다.
func is_running() -> bool:
	return false


## 판정 직후, 히트스톱 여부와 상관없이 매 틱 부른다 (입력 버퍼, AI 결정 등). 하위 클래스가 덮어쓴다.
func _pre_tick() -> void:
	pass


## 지금 누르고 있는(또는 AI가 정한) 좌우 방향. Player는 입력을 그 순간 읽도록 덮어쓴다
## (판정이 어느 Fighter의 차례에 돌든 같은 입력을 보게).
func get_hold_direction() -> int:
	return hold_direction


## FREE 상태에서 매 프레임 이동과 행동을 고른다. Player는 입력, Boss는 AI로 덮어쓴다.
func _control(_delta: float) -> void:
	if is_on_floor():
		velocity.x = 0.0


## 상태에 맞는 애니메이션을 고른다. 하위 클래스가 덮어쓴다.
func _update_animation() -> void:
	pass


## ATTACK이면 그 기술의 자세(Attack.pose)를 틀고 true. 장 = 공격 단계(선딜 0 / 판정 1 / 후딜 2)로 고정 —
## 시간으로 재생하지 않으므로 템포·히트스톱·캔슬과 어긋나지 않는다. 매 프레임 지금 상태에서 다시 고른다(남는 자세 없음).
func _play_attack_pose() -> bool:
	if state != State.ATTACK or attack == null or not animation_player.has_animation(attack.pose):
		_drop_body_sheet()
		return false
	if _show_body_sheet():
		return true
	_drop_body_sheet()
	var index := clampi(attack.phase - Attack.Phase.STARTUP, 0, 2)
	if animation_player.assigned_animation != attack.pose:
		animation_player.play(attack.pose)
		animation_player.pause()
		animation_player.seek(index, true)  # 바로 적용 — 안 하면 이전 애니메이션의 장이 남는다
	elif animation_player.current_animation_position != index:
		animation_player.seek(index, true)
	return true


## 기술에 LAB 몸 그림(Attack.body_sheet)이 있으면 같은 Sprite2D에 걸고 true. 보스 색·잔상이 이 노드를 보므로 새 노드를 겹치지 않는다.
func _show_body_sheet() -> bool:
	var frame := attack.body_sheet.frame_of(attack, true) if attack.body_sheet else -1
	if frame < 0:
		return false
	if animation_player.assigned_animation != attack.pose:
		_drop_body_sheet()
		animation_player.play(attack.pose)
		animation_player.pause()  # 멈춰 둔 pose 위에 덮는다 — 끝나면 이 애니메이션에서 원래대로 이어진다
		animation_player.seek(0.0, true)
	if _body_before.is_empty():
		for property in BODY_SHEET_PROPERTIES:
			_body_before[property] = body_sprite.get(property)
	attack.body_sheet.apply(body_sprite, 0, frame)
	body_sprite.z_index = 1  # 검과 궤적이 몸 그림 안에 있으므로 상대 몸보다 앞에
	return true


## LAB 몸 그림이 걸려 있으면 원래 시트 설정으로 되돌린다 (그림·장은 AnimationPlayer가 다시 쓴다).
func _drop_body_sheet() -> void:
	if _body_before.is_empty():
		return
	for property: StringName in _body_before:
		body_sprite.set(property, _body_before[property])
	_body_before.clear()
	animation_player.seek(animation_player.current_animation_position, true)


## HITSTUN이면 경직 애니메이션(땅 = hit, 공중·뜨는 중 = launch)을 틀고 true. 새로 맞을 때마다 처음부터.
## 하위 클래스의 _update_animation이 맨 앞에서 부른다. 그 애니메이션이 없는 씬이면 false.
func _play_hitstun_animation(restart: bool = false) -> bool:
	if state != State.HITSTUN:
		return false
	_drop_body_sheet()
	var animation := &"hit" if is_on_floor() and velocity.y >= 0.0 else &"launch"
	if not animation_player.has_animation(animation):
		return false
	if restart or animation_player.assigned_animation != animation:
		animation_player.play(animation)
		animation_player.seek(0.0, true)  # 히트스톱(재생 정지) 중에도 충격 장이 바로 보이게
	return true


func set_facing(direction: int) -> void:
	facing = direction
	visual.scale.x = direction


## FREE, DASH(캔슬), 또는 맞힌 공격의 판정 이후(캔슬 — 맞혔을 때만 이어짐)일 때 시작된다.
## 쿨타임 중이거나, 순간이동 기술인데 범위 안에 적이 없으면 거절. 시작했으면 true.
func start_attack(next: Attack) -> bool:
	if next.cooldown_left > 0 or ult < next.ult_cost:
		return false
	if next.start_range > 0.0:
		var foe := _opponent()
		if foe == null or absf(foe.global_position.x - global_position.x) > next.start_range:
			return false
	if state == State.ATTACK and attack != next and attack.can_cancel_into(next):
		log_event("%s 캔슬 → %s" % [attack.name, next.name])
		attack.stop()
		attack = null
		state = State.FREE
	if can_leave_arc():
		log_event("ARC 전환 → %s (%df째)" % [next.name, arc_frame])
		state = State.FREE
	if state == State.DASH:
		velocity.x = _dash_dir * dash_speed * dash_cancel_carry
		_end_dash()
	if state != State.FREE:
		return false
	attack = next
	state = State.ATTACK
	_attack_clock = 0.0
	attack.start(facing)
	attack.cooldown_left = roundi(attack.cooldown * cooldown_scale)
	ult -= attack.ult_cost
	if attack.launch_velocity != Vector2.ZERO:
		velocity = Vector2(attack.launch_velocity.x * facing, attack.launch_velocity.y)
	elif is_on_floor():
		velocity.x = 0.0
	return true


## FREE일 때만, 쿨타임이 끝났고 공중이면 남은 공중 대시가 있을 때 시작된다. direction: +1 / -1. 시작했으면 true.
func start_dash(direction: int) -> bool:
	if state != State.FREE or dash_cooldown_left > 0:
		return false
	if not is_on_floor():
		if air_dashes_left <= 0:
			return false
		air_dashes_left -= 1
	velocity.y = 0.0  # 공중 대시는 수평으로. 같은 프레임의 점프도 대시가 덮는다
	state = State.DASH
	_dash_dir = direction
	dash_left = dash_frames
	velocity.x = direction * dash_speed
	Sfx.play(dash_sfx, self, 0.0, shared_sfx_pitch)
	return true


func _end_dash() -> void:
	state = State.FREE
	dash_left = 0
	dash_cooldown_left = dash_cooldown


## 피격 순간 Hurtbox가 묻는다: 이 공격에 대한 방어 결과 (공격 대 방어, combat_rules.md 1.3).
func defend_against(hitbox: HitboxComponent) -> HurtboxComponent.Result:
	if is_arc_active():
		if hitbox.attack_priority <= ARC_DEFENSE_PRIORITY:
			return HurtboxComponent.Result.COUNTERED
		log_event("ARC 관통: 공격 P%d > ARC P%d" % [hitbox.attack_priority, ARC_DEFENSE_PRIORITY])
	var attacker := hitbox.get_attacker() as Node2D
	var source := hitbox.get_parent() as Attack
	if attacker and can_guard_from(attacker.global_position.x) and (source == null or source.guardable):
		if hitbox.attack_priority <= guard_priority:
			return HurtboxComponent.Result.GUARDED
		log_event("가드 관통: 공격 P%d > 가드 P%d" % [hitbox.attack_priority, guard_priority])
	var armor := attack.current_armor() if attack else 0
	if armor > 0:
		if hitbox.attack_priority <= armor:
			return HurtboxComponent.Result.ARMORED
		log_event("슈퍼아머 관통: 공격 P%d > 아머 P%d" % [hitbox.attack_priority, armor])
	return HurtboxComponent.Result.HIT


## attacker_x에 있는 상대의 공격을 지금 가드할 수 있는가 (HUD 표시에도 쓴다).
func can_guard_from(attacker_x: float) -> bool:
	if not is_on_floor() or is_running():
		return false
	if state != State.FREE and state != State.GUARDSTUN:
		return false
	return get_hold_direction() == _away_from(attacker_x)


## attacker_x에서 멀어지는 방향 (+1 / -1). 같은 x면 등 뒤.
func _away_from(attacker_x: float) -> int:
	if attacker_x == global_position.x:
		return -facing
	return -1 if attacker_x > global_position.x else 1


func _on_hit_received(hitbox: HitboxComponent, result: HurtboxComponent.Result) -> void:
	var attacker: String = hitbox.get_attacker().name
	var by := hitbox.get_attacker() as Fighter
	var guarded := result == HurtboxComponent.Result.GUARDED
	hitstop = maxi(hitstop, roundi(hitbox.hitstop * (by.hitstop_scale if by else 1.0)))
	last_guarded = guarded
	_flash = GUARD_FLASH if guarded else HIT_FLASH
	if result == HurtboxComponent.Result.COUNTERED:
		_counter_success(hitbox)
		return
	var at := body_center()
	if hitbox.has_node(^"CollisionShape2D"):  # 폴리곤 판정(SG)은 겹친 곳 대신 몸 중심
		var overlap := _area_rect(hitbox).intersection(_area_rect(hurtbox))
		if overlap.has_area():
			at = overlap.get_center()
	if (guarded or result == HurtboxComponent.Result.ARMORED) and guard_effect:
		# SHIELD는 앞(+x)이 막는 면 — 공격이 오는 쪽을 향하게
		Vfx.play(guard_effect, at, self, true).scale.x = -1.0 if hitbox.global_position.x < global_position.x else 1.0
	if not guarded and by:
		if by.hit_effect:
			Vfx.play(by.hit_effect, at, self)
		var power := hitbox.hitstop * by.hitstop_scale
		if by.impact_effect:
			Vfx.play(by.impact_effect, at, by).scale = Vector2.ONE * clampf(0.5 + power / 16.0, 0.6, 1.8)
		Sfx.play(by.impact_sfx, by, minf(power / 2.0 - 8.0, 0.0), 1.1 - minf(power, 16.0) / 80.0)
		ShakeCamera.hit(get_tree(), power)
	var dealt := hitbox.guard_damage if guarded else hitbox.damage
	add_ult(dealt * ult_gain_taken)
	if by and hitbox.attack_priority < 3:
		by.add_ult(dealt * by.ult_gain_dealt)
	if result == HurtboxComponent.Result.ARMORED:
		# 슈퍼아머: 피해·자세 피해는 Hurtbox가 그대로 적용, 경직·넉백·행동 중단은 없음
		_flash = ARMOR_FLASH
		log_event("슈퍼아머로 버팀 ← %s (P%d ≤ 아머 P%d): -%d HP, 자세 +%.0f, 행동 유지" % [attacker, hitbox.attack_priority, attack.current_armor(), hitbox.damage, hitbox.posture_damage])
		return
	if state == State.SBS:
		if hitbox.attack_priority < 3:
			# SBS는 고정 시간: 추가 타격은 피해와 넉백만, 상태·남은 시간은 그대로
			velocity = hitbox.get_knockback_velocity()
			log_event("SBS 중 피격 ← %s: -%d HP (SBS 남은 %df 유지)" % [attacker, hitbox.damage, sbs_left])
			return
		# 궁극기(ADF)가 SBS를 끝낸다 → 아래에서 그 타격의 경직·다운
		log_event("SBS → %s에 끝남 (남은 %df)" % [hitbox.get_parent().name, sbs_left])
		sbs_left = 0
		posture.reset()
	if state == State.DASH:
		_end_dash()
	if attack:
		attack.stop()  # 맞으면 공격이 끊기고 판정도 즉시 꺼진다
		attack = null
	if guarded:
		state = State.GUARDSTUN
		guardstun = hitbox.guardstun
		velocity = Vector2(hitbox.get_knockback_velocity().x, 0.0)
		_wall_bounce(by, hitbox)
		log_event("가드 ← %s: -%d HP, 자세 +%.0f, 가드 경직 %df" % [attacker, hitbox.guard_damage, hitbox.guard_posture_damage, hitbox.guardstun])
	else:
		state = State.HITSTUN
		_down = hitbox.down_frames > 0
		hitstun = hitbox.down_frames if _down else roundi(hitbox.hitstun * (by.hitstun_scale if by else 1.0))
		if _down:
			hurtbox.invincible = true  # 히트스톱 동안에도 (매 틱 갱신은 히트스톱 뒤)
			posture.posture = 0.0
			posture.locked = true  # 이 타격의 자세 피해로 SBS가 되지 않게 — 다운이 끝나면 reset
		_pinned = hitbox.pin
		_pin_hitbox = hitbox if hitbox.pin and hitbox.pin_while_active else null
		velocity = Vector2.ZERO if _pinned else _juggle(hitbox.get_knockback_velocity())
		_wall_bounce(by, hitbox)
		if hitbox.burn_frames > 0:
			burn_left = hitbox.burn_frames
			burn_damage = hitbox.burn_damage
		log_event("피격 ← %s %s: -%d HP, 자세 +%.0f, %s %df%s, 히트스톱 %df" % [attacker, hitbox.get_parent().name, hitbox.damage, hitbox.posture_damage, "무적 다운" if _down else "경직", hitstun, " 고정" if _pinned else "", hitstop])
		_play_hitstun_animation(true)
		if _down:
			rit_signal = 0
			_rit_delay = -1
		else:
			_roll_rit_signal(hitbox)


## 벽 반동: 땅에서 받은 수평 넉백이 벽에 막히면, 막힌 거리만큼 때린 쪽(근접 공격만, 투사체 아님)이 대신 밀려난다.
## 구석에서도 한 대 맞을 때마다 간격이 벌어진다 (양쪽 다 적용).
func _wall_bounce(by: Fighter, hitbox: HitboxComponent) -> void:
	if by == null or not hitbox.get_parent() is Attack or velocity.y != 0.0 or velocity.x == 0.0 or not is_on_floor():
		return
	var travel := velocity.x * absf(velocity.x) / (2.0 * knockback_friction)  # 마찰로 멈출 때까지 갈 거리
	var wall := move_and_collide(Vector2(travel, 0.0), true)
	if wall == null or absf(wall.get_normal().x) < 0.7:
		return
	var blocked := absf(wall.get_remainder().x) * by.wall_push_scale
	by._wall_push = -signf(travel) * sqrt(2.0 * by.knockback_friction * blocked)
	log_event("벽 반동: %.0fpx 막힘 → %s 밀려남" % [blocked, by.name])


func _tick_burn() -> void:
	if burn_left <= 0:
		return
	burn_left -= 1
	if burn_left % burn_interval == 0 and not health.is_dead():
		health.take_damage(burn_damage)
		log_event("'불' -%d (남은 %df)" % [burn_damage, burn_left])


func add_ult(amount: float) -> void:
	ult = clampf(ult + amount, 0.0, ult_max)


## 툴킷: 궁극기 자원을 가득 채운다.
func fill_ult() -> void:
	ult = ult_max
	log_event("ULT 가득 (툴킷)")


func _on_attack_finished(landed: bool, finished_attack: Attack) -> void:
	if finished_attack.ult_cost > 0.0 and not landed:
		var refund := finished_attack.ult_cost * finished_attack.ult_refund_on_miss
		add_ult(refund)
		log_event("%s 빗나감 — 자원 %.0f 돌려받음 (%.0f 잃음)" % [finished_attack.name, refund, finished_attack.ult_cost - refund])


## 동시 충돌에서 같은 우선도로 상쇄됐다 (CombatArbiter가 부른다). 공격은 이어지지만 그 대상은 이번 공격 동안 다시 치지 않는다.
func on_clash(clash_hitstop: int, reason: String) -> void:
	hitstop = maxi(hitstop, clash_hitstop)
	_flash = CLASH_FLASH
	log_event(reason)


## 자세 격파: 하던 행동을 끊고 SBS. (피격 처리 직후 Posture가 부른다 — 가드·슈퍼아머 중이어도 똑같다)
func _enter_sbs() -> void:
	if state == State.DASH:
		_end_dash()
	if attack:
		attack.stop()
		attack = null
	state = State.SBS
	sbs_left = sbs_frames
	ShakeCamera.big(get_tree())
	log_event("자세 격파 → SBS %df" % sbs_frames)


## 맞을 때마다(일반 피격) RIT 신호를 굴린다: 성공하면 경직 안의 무작위 순간에 신호가 뜬다.
func _roll_rit_signal(hitbox: HitboxComponent) -> void:
	rit_signal = 0
	_rit_delay = -1
	var source := hitbox.get_parent() as Attack
	if rit_attack == null or (source and not source.allows_rit):
		return
	var missing := 1.0 - float(health.hp) / float(health.max_hp)
	if rng.randf() < lerpf(rit_chance_full_hp, rit_chance_low_hp, missing):
		_rit_delay = rng.randi_range(0, maxi(0, hitstun - rit_window))


func _tick_rit_signal() -> void:
	if rit_signal > 0:
		rit_signal -= 1
	if _rit_delay == 0:
		rit_signal = rit_window
		if rit_signal_effect:
			# 넉백으로 밀려도 신호가 몸에 붙어 있게 Effects 컨테이너 대신 내 자식으로
			Vfx.play(rit_signal_effect, body_center(), self, true)
		log_event("RIT 신호! (%df)" % rit_window)
	if _rit_delay >= 0:
		_rit_delay -= 1


## RIT: HITSTUN 중 신호가 떠 있으면 상대의 공격을 끊고 rit_attack을 시작한다. 시작했으면 true.
func start_rit() -> bool:
	if state != State.HITSTUN or rit_attack == null or health.is_dead():
		return false
	if rit_signal <= 0 or _rit_lockout > 0:
		if rit_signal <= 0:
			_rit_lockout = rit_miss_lockout
		log_event("RIT 실패 — %s" % ("신호 없음, %df 잠김" % rit_miss_lockout if rit_signal <= 0 else "잠김 %df" % _rit_lockout))
		return false
	var foe := _opponent()
	if foe:
		foe.interrupt_by_rit()
	state = State.FREE
	hitstun = 0
	rit_signal = 0
	velocity = Vector2.ZERO
	start_attack(rit_attack)
	log_event("RIT!")
	_on_reversal()
	return true


## RIT 첫 동작(맞은 척)이 끝나고 발광으로 바뀌는 프레임. 순간이동이 없는 RIT(보스)는 시작하자마자.
func _rit_reveal_frame() -> int:
	return maxi(ceili(rit_attack.teleport_frame / 2.0), 1)


## RIT 속임수가 드러나는 순간: 양쪽 정지 + 어둠(arc_cancel_effect) + 큰 터짐 + 상대 쪽 패링 불꽃 + 소리 → 그다음 순간이동.
func _rit_reveal() -> void:
	if rit_freeze > 0:
		_freeze_all(rit_freeze, rit_color)
	_reversal_flash()
	if rit_parry_effect:
		var foe := _opponent()
		var side: float = facing if foe == null or foe.global_position.x == global_position.x else signf(foe.global_position.x - global_position.x)
		Vfx.play(rit_parry_effect, body_center(), self, true).scale.x = side
	Sfx.play(rit_sfx, self, 0.0, shared_sfx_pitch)


## 연출 정지: 모든 파이터가 frames 동안 멈춘다 (히트스톱 — 서로의 남은 시간 관계는 그대로). 나는 tint로 빛나고 온 맵이 어두워진다.
func _freeze_all(frames: int, tint: Color) -> void:
	for fighter: Fighter in get_tree().get_nodes_in_group(&"fighters"):
		if fighter.hitstop <= 0:
			fighter._flash = fighter.visual.modulate  # 멈춘 동안 피격 번쩍이 다시 뜨지 않게 지금 색 유지
		fighter.hitstop = maxi(fighter.hitstop, frames)
	_flash = tint
	if arc_cancel_effect:
		Vfx.play(arc_cancel_effect, body_center(), self, true).duration = frames / float(Engine.physics_ticks_per_second)


## RIT·ARC 반격 순간: 내 문법의 큰 터짐 + 큰 흔들림 (공격권이 넘어갔다는 표시).
func _reversal_flash() -> void:
	if impact_effect:
		Vfx.play(impact_effect, body_center(), self).scale = Vector2.ONE * 2.2
	ShakeCamera.big(get_tree(), 0.8)


## RIT·ARC 반격이 시작된 순간. 하위 클래스가 덮어쓴다 (PlayableFighter: 스타일 B로).
func _on_reversal() -> void:
	pass


## 상대의 RIT: 하던 공격(콤보)이 끊긴다.
func interrupt_by_rit() -> void:
	if state == State.DASH:
		_end_dash()
	if state == State.ATTACK:
		attack.stop()
		attack = null
		state = State.FREE
		log_event("RIT에 공격이 끊김")


## ARC 카운터 자세. FREE·가드 경직에서(막고 받아치기, 2026-12-12), 또는 공격 중이면 공격을 캔슬해서. 시작했으면 true.
func start_arc() -> bool:
	if arc_counter == null:
		return false
	var combo_cancel := false
	if state == State.ATTACK and attack.cancelable and not (attack.locked_after_startup and attack.phase != Attack.Phase.STARTUP):
		combo_cancel = attack.landed  # 맞힌 공격을 캔슬 = 콤보 중 연결 ARC (헛친·선딜 캔슬은 멈춤 없음)
		var foe := _opponent()
		log_event("%s 캔슬 → ARC%s" % [attack.name, " (재카운터: 상대 RIT 신호)" if foe and foe.rit_signal > 0 else ""])
		attack.stop()
		attack = null
		state = State.FREE
	if state != State.FREE and state != State.GUARDSTUN:
		return false
	state = State.ARC
	arc_frame = 0
	_arc_back_armed = false
	_spawn_effect(arc_entry_effect)
	if combo_cancel and arc_cancel_freeze > 0:
		_freeze_all(arc_cancel_freeze, ARC_TINT)
		Sfx.play(arc_cancel_sfx, self, 0.0, shared_sfx_pitch)
	if is_on_floor():
		velocity.x = 0.0
	return true


## ARC 자세에서 지금 다른 기술로 넘어갈 수 있는가 (전환 구간).
func can_leave_arc() -> bool:
	return state == State.ARC and arc_frame >= arc_exit_from and arc_frame <= arc_exit_until


## 전환 구간에 땅 위에서 상대 반대쪽을 새로 누르면 연결기처럼 ARC를 끝내고 뒤로 걷기(가드)로 (디렉터 2026-12-13).
## ARC 전부터 누르던 뒤는 한 번 떼야 센다 (COUNTER 전 선입력이 ARC에서 나가지 않는 규칙과 같음).
func _arc_guard_exit() -> bool:
	var foe := _opponent()
	if foe == null:
		return false
	if get_hold_direction() != _away_from(foe.global_position.x):
		_arc_back_armed = true
		return false
	return _arc_back_armed and can_leave_arc() and is_on_floor()


## ARC 자세가 지금 공격을 받아낼 수 있는가 (자세를 잡은 뒤 arc_window 동안).
func is_arc_active() -> bool:
	return state == State.ARC and arc_frame > arc_startup and arc_frame <= arc_startup + arc_window


func _counter_success(hitbox: HitboxComponent) -> void:
	_flash = COUNTER_FLASH
	_spawn_effect(arc_counter_effect)
	var foe := hitbox.get_attacker() as Fighter
	if foe:
		foe.on_countered(arc_stun)
		if foe.global_position.x != global_position.x:
			set_facing(1 if foe.global_position.x > global_position.x else -1)
	state = State.FREE
	# 원거리(투사체 — Hitbox.source가 쏜 Actor) 공격을 받아내면 적 앞까지 순간이동한 뒤 같은 반격 (2026-12-05)
	if foe and hitbox.source:
		_teleport_to(false)
	start_attack(arc_counter)
	_reversal_flash()
	log_event("ARC 성공 ← %s %s: 받아냄 → 반격" % [hitbox.get_attacker().name, hitbox.get_parent().name])
	_on_reversal()


## 내 공격이 상대 ARC에 받아내졌다: 공격(이어지는 동작 포함)이 끊기고 stun 동안 묶인다.
func on_countered(stun: int) -> void:
	if state == State.DASH:
		_end_dash()
	if attack:
		attack.stop()
		attack = null
	state = State.HITSTUN
	hitstun = stun
	_pinned = false
	velocity = Vector2.ZERO
	hurtbox.invincible = false  # RIT 첫 동작이 끊겼다 — 히트스톱 동안 무적이 남지 않게
	_flash = COUNTER_FLASH
	log_event("ARC에 받아내짐 — %df 묶임" % stun)
	_play_hitstun_animation(true)


## 상대 뒤(behind, 상대 너머) 또는 앞(내 쪽)으로 teleport_distance만큼 떨어진 곳에 순간이동하고 상대를 본다.
## 벽에 막히면 벽 앞까지.
func _teleport_to(behind: bool) -> void:
	var foe := _opponent()
	if foe == null:
		return
	var side := signf(foe.global_position.x - global_position.x)
	if side == 0.0:
		side = facing
	var offset := side * teleport_distance if behind else -side * teleport_distance
	var from := body_center()
	_blink(foe.global_position.x + offset - global_position.x)
	if attack == rit_attack and hit_effect:
		var to := body_center()
		for i in rit_trail_sparkles:
			Vfx.play(hit_effect, from.lerp(to, (i + 0.5) / rit_trail_sparkles), self).scale *= 0.6
	set_facing(-int(side) if behind else int(side))
	if attack:
		attack.orient(facing)
	log_event("순간이동 → %s %s" % [foe.name, "뒤" if behind else "앞"])


## 앞쪽 teleport_front_range 안의 상대 앞에 나타난다. 없으면 (멀거나 뒤에 있음) 바라보는 쪽으로 teleport_step만.
func _teleport_ahead() -> void:
	var foe := _opponent()
	var ahead := (foe.global_position.x - global_position.x) * facing if foe else -1.0
	if ahead > 0.0 and ahead <= attack.teleport_front_range:
		_teleport_to(false)
	else:
		_blink(facing * attack.teleport_step)


## 떠난 자리에 잔상을 남기고 옆으로 옮긴다. 몸(BodyCollision)은 서로 통과하므로 벽에서만 멈춘다.
func _blink(distance: float) -> void:
	if afterimage_color.a > 0.0:
		Afterimage.leave(self, afterimage_color, 0.3)
	Sfx.play(dash_sfx, self, 0.0, shared_sfx_pitch)
	move_and_collide(Vector2(distance, 0.0))


func _on_hit_landed(target: HurtboxComponent, result: HurtboxComponent.Result, hitbox: HitboxComponent) -> void:
	hitstop = maxi(hitstop, roundi(hitbox.hitstop * hitstop_scale))
	_flash = Color.WHITE
	var labels := {HurtboxComponent.Result.HIT: "적중", HurtboxComponent.Result.GUARDED: "가드당함", HurtboxComponent.Result.ARMORED: "슈퍼아머에 막힘", HurtboxComponent.Result.COUNTERED: "ARC에 받아내짐"}
	log_event("%s → %s" % [labels.get(result, "?"), target.owner.name])


## 격투게임식 밀어내기: 몸(BodyCollision)은 서로 통과하고, Pushbox가 겹치면 겹친 만큼의 절반씩 서로 옆으로 민다.
## 한쪽이 벽에 막히면 다른 쪽이 다음 프레임들에 마저 밀려난다.
func _push_apart(before_x: float) -> void:
	var mine := _area_rect(pushbox)
	var moved := global_position.x - before_x
	for area in pushbox.get_overlapping_areas():
		var theirs := _area_rect(area)
		var overlap := minf(mine.end.x, theirs.end.x) - maxf(mine.position.x, theirs.position.x)
		if overlap <= 0.0:
			continue
		# 이동 전 위치로 방향을 정해, 대시처럼 빠른 이동이 상대를 뚫고 지나가지 않게 한다.
		var side := signf(mine.get_center().x - moved - theirs.get_center().x)
		if side == 0.0:
			side = 1.0 if pushbox.get_instance_id() > area.get_instance_id() else -1.0
		move_and_collide(Vector2(side * overlap * 0.5, 0.0))


## 피격 넉백: 띄우는 넉백이거나 이미 공중이면 juggle_speed_scale만큼 느리게 (중력도 ×s²라 궤적은 같음). 땅 위 수평 넉백은 그대로.
func _juggle(knockback: Vector2) -> Vector2:
	return knockback * juggle_speed_scale if knockback.y < 0.0 or not is_on_floor() else knockback


## 템포 배율 묶음 (경직, 히트스톱, 기술 속도, 에어본 속도) — 툴킷 프리셋용.
func get_tempo() -> Vector4:
	return Vector4(hitstun_scale, hitstop_scale, attack_tempo, juggle_speed_scale)


func set_tempo(value: Vector4) -> void:
	hitstun_scale = value.x
	hitstop_scale = value.y
	attack_tempo = value.z
	juggle_speed_scale = value.w


## 한 번 재생하는 이펙트를 내 몸 중심에 (비어 있으면 없음).
func _spawn_effect(scene: PackedScene) -> void:
	if scene:
		Vfx.play(scene, body_center(), self)


func body_center() -> Vector2:
	return _area_rect(hurtbox).get_center()


func _area_rect(area: Area2D) -> Rect2:
	var shape := area.get_node(^"CollisionShape2D") as CollisionShape2D
	return shape.global_transform * shape.shape.get_rect()


func log_event(text: String) -> void:
	last_event = text
	print("[Combat] %s %s" % [name, text])


func debug_text() -> String:
	var line := "%s  %s%s\n    HP   %s %d/%d\n    자세 %s %.0f/%.0f  (최근 +%.0f)\n    ULT  %s %.0f/%.0f" % [
		name, State.keys()[state], "  [KO]" if health.is_dead() else "",
		_bar(health.hp, health.max_hp), health.hp, health.max_hp,
		_bar(posture.posture, posture.max_posture), posture.posture, posture.max_posture, posture.last_damage,
		_bar(ult, ult_max), ult, ult_max]
	line += "\n   "
	var opponent := _opponent()
	if opponent:
		line += " 가드 %s" % ("가능" if can_guard_from(opponent.global_position.x) else "-")
	line += "  최근 가드 %s" % ("성공" if last_guarded else "-")
	if state == State.SBS:
		line += "  SBS 남은 %df" % sbs_left
	if state == State.GUARDSTUN:
		line += "  가드 경직 %df" % guardstun
	if attack:
		line += "  %s %s %d/%d%s" % [attack.name, Attack.Phase.keys()[attack.phase], attack.frame, attack.total_frames(), " 캔슬가능" if attack.can_cancel() else ""]
	var cooling := PackedStringArray()
	for a in _attacks:
		if a.cooldown_left > 0:
			cooling.append("%s %.1fs" % [a.name, a.cooldown_left / 60.0])
	if not cooling.is_empty():
		line += "  쿨 " + " ".join(cooling)
	if state == State.HITSTUN:
		line += "  %s %df%s" % ["무적 다운" if _down else "경직", hitstun, " 고정" if _pinned else ""]
	if rit_signal > 0:
		line += "  ★RIT 신호 %df" % rit_signal
	if burn_left > 0:
		line += "  '불' %df" % burn_left
	if _rit_lockout > 0:
		line += "  RIT 잠김 %df" % _rit_lockout
	if state == State.ARC:
		line += "  ARC %s%s %d/%d" % ["받아냄 가능" if is_arc_active() else "헛침 후딜" if arc_frame > arc_startup + arc_window else "-",
			" · 전환 가능" if can_leave_arc() else "", arc_frame, arc_startup + arc_window + arc_recovery]
	if hitstop > 0:
		line += "  히트스톱 %df" % hitstop
	if state == State.DASH:
		line += "  대시 %df" % dash_left
	line += "  대시쿨 %df  공중대시 %d/%d" % [dash_cooldown_left, air_dashes_left, air_dashes]
	if last_event:
		line += "\n    " + last_event
	return line


func _bar(value: float, maximum: float) -> String:
	var filled := roundi(clampf(value / maximum, 0.0, 1.0) * 12.0) if maximum > 0.0 else 0
	return "[" + "█".repeat(filled) + "·".repeat(12 - filled) + "]"


func _opponent() -> Fighter:
	for fighter in get_tree().get_nodes_in_group(&"fighters"):
		if fighter != self:
			return fighter
	return null
