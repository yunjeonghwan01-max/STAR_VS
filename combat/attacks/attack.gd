class_name Attack
extends Node2D

## 기술 하나의 프레임 구간 실행기: startup(선딜) → active(판정) → recovery(후딜).
## Fighter가 start()하고 매 물리 프레임 tick()한다. 히트스톱 중에는 tick()하지 않으므로 구간도 멈춘다.
## 타격 성질(피해·경직·넉백·히트스톱)은 자식 Hitbox가 가진다.
## 수치는 Actor의 <scene>_tuning.cfg: [Combat/<기술>] 구간 / [Combat/<기술>/Hitbox] 타격.
##
## 좌우: 판정 노드는 뒤집지 않고(structure.md) Hitbox 위치만 방향에 맞춰 옮긴다. 보이는 Visual만 scale로 뒤집는다.
##
## RIT·ARC 같은 여러 동작 기술 (STEP 2D): follow_up으로 다음 Attack을 잇고, rehit_interval로 판정 중 다단히트,
## teleport_frame에 상대 뒤로 순간이동(Fighter가 실행), invincible_startup이면 선딜 동안 무적.
##
## 스킬 (STEP 3): cooldown(시작할 때부터 셈), chain_next(평타 연타의 다음 타), launch_velocity(시작 순간 내 몸의 속도),
## start_range(이 거리 안에 적이 없으면 시작 안 함 — SK 순간이동, END 잡기). landed = 이번 공격이 적중·가드됐는가 — 맞힌 공격만
## 다음 기술로 캔슬된다 (Fighter.start_attack, 2026-12-05 디렉터).
##
## 투사체·광선 기술 (STEP 3 A 스타일): 하위 스크립트가 _on_strike()(판정 첫 프레임)에서 Projectile을 쏜다.
## 선딜 동안만 보이는 StartupVisual(있으면)로 모으기·법진 같은 준비 동작을 보여준다.
## 궁극기: ult_cost만큼 자원이 있어야 시작하고 시작할 때 쓴다. 맞히지 못하고 끝나면(빗나감·끊김) ult_refund_on_miss만큼
## 돌려준다 (Fighter가 finished 시그널로). follow_up_needs_hit이면 맞혔을 때만 다음 단계로 (SG: 첫 별 명중/실패 분기).
## 보스 기술 (STEP 4): invincible_active(판정 중에도 무적 — IF+ 돌진), land_ends(공중 동작이 착지하면 바로 끝 → follow_up),
## hit_ends(맞히면 바로 끝 → follow_up — IF+), self_damage(판정 첫 프레임에 시전자가 받는 피해 — END 자폭, 체력 1은 남김), steer()(하위 스크립트가 매 틱 시전자 속도를 정함 — RULE).

## 시작한 공격이 끝났다 (끝까지 갔거나 끊겼거나). landed = 이번에 맞혔는가.
signal finished(landed: bool)

enum Phase { NONE, STARTUP, ACTIVE, RECOVERY }

## 공격 중 몸 자세: Fighter의 AnimationPlayer 애니메이션 이름 (3장 = 선딜 / 판정 / 후딜). 비어 있으면 자세 없음 — pose_test가 잡는다.
@export var pose: StringName
## LAB에서 만든 몸 그림 (여러 장, 칸 크기 자유). 있으면 pose의 3장 대신 이걸 단계에 맞춰 보여준다. 비어 있거나 그 단계 그림이 없으면 pose.
@export var body_sheet: SheetClip
## 선딜 (프레임, 1/60초).
@export var startup: int = 5
## 판정이 켜져 있는 프레임 수.
@export var active_frames: int = 3
## 후딜 (프레임).
@export var recovery: int = 14
## 지상에서 startup·active 동안 앞으로 미끄러지는 속도 (px/s). 0이면 제자리.
@export var advance_speed: float = 0.0
## 슈퍼아머 방어 우선도 (combat_rules.md 1.3). 0 = 없음, 1~3 = 그 이하 우선도의 공격에는 경직·행동 중단 없이 버팀.
## 켜지는 구간: startup + active (후딜 제외 — 1.3의 기본 후보).
@export_range(0, 3) var armor_priority: int = 0
## 끝까지 나가면(끊기지 않으면) 이어서 시작할 공격. 비어 있으면 없음.
@export var follow_up: Attack
## 판정 중 이 프레임마다 같은 대상을 다시 친다 (다단히트). 0이면 한 번만.
@export var rehit_interval: int = 0
## 이 프레임(1부터)에 Fighter가 상대 뒤로 순간이동하고 돌아선다. 0이면 안 함.
@export var teleport_frame: int = 0
## 0보다 크면 teleport_frame에 상대 뒤가 아니라 앞으로 (BO4): 바라보는 쪽 이 거리(px) 안에 상대가 있으면 그 앞, 없으면 teleport_step만큼만 앞으로.
@export var teleport_front_range: float = 0.0
@export var teleport_step: float = 0.0
## true면 선딜 동안 무적 (RIT의 첫 동작 — 맞지 않고, 판정이 나오는 순간부터 맞을 수 있다).
@export var invincible_startup: bool = false
## true면 판정 구간 동안에도 무적 (IF+ 돌진). 후딜은 무적 아님.
@export var invincible_active: bool = false
## true면 공중에서 시작한 뒤 땅에 닿는 순간 남은 구간을 건너뛰고 끝난다 → follow_up (AGD 낙하, RULE 낙하).
@export var land_ends: bool = false
## true면 맞히는(적중·가드) 순간 남은 구간을 건너뛰고 끝난다 → follow_up (IF+: 닿으면 바로 순간이동).
@export var hit_ends: bool = false
## 판정 첫 프레임에 시전자가 받는 피해 (END 자폭 — 체력 1은 남긴다). 0이면 없음.
@export var self_damage: int = 0
## false면 이 공격에 맞아도 RIT 신호가 뜨지 않는다 (RIT·ARC 자체의 타격).
@export var allows_rit: bool = true
## false면 가드로 막을 수 없다 (RIT 타격 [임시] — 끊긴 상대가 뒤만 눌러 RIT를 막으면 재카운터(ARC)의 의미가 사라지므로).
@export var guardable: bool = true
## 다시 쓸 수 있을 때까지 (프레임, 시작한 순간부터). 0이면 없음.
@export var cooldown: int = 0
## 평타 연타: 이 공격이 맞았을 때 O를 다시 누르면 나가는 다음 타.
@export var chain_next: Attack
## 시작 순간 내 몸에 주는 속도 (px/s, x는 바라보는 방향 기준 앞 +). 0이면 없음 — 있으면 지상 전진(advance_speed)은 쓰지 않는다.
@export var launch_velocity: Vector2 = Vector2.ZERO
## 이 거리(px, 중심 사이) 안에 적이 없으면 시작하지 않는다 (SK 순간이동 범위, END "매우 가까운 영역"). 0이면 거리 무관.
@export var start_range: float = 0.0
## 선딜 중 이 프레임부터, 판정 범위에 맞을 수 있는 적이 들어오면 남은 선딜을 건너뛰고 바로 판정을 낸다
## (LX: 도약 끝에서 베되, 도약 중 적을 만나면 미리 벰). 0이면 안 함.
@export var strike_on_contact_from: int = 0
## false면 맞혀도 다른 기술(ARC 캔슬 포함)로 끊을 수 없다 — 끝까지 나간다 (ARC 반격: 반격 뒤 추격 콤보 금지).
@export var cancelable: bool = true
## true면 판정이 나온 뒤(판정·후딜)엔 어떤 캔슬도 안 된다 — 맞혀도, ARC·style도 (BZ: 한번 쏘면 끝까지, 디렉터 2026-12-07).
## 선딜 동안은 ARC로만 취소된다. 끝나기 직전 눌러 둔 입력은 선입력 버퍼가 끝나는 순간 낸다.
@export var locked_after_startup: bool = false
## 남은 프레임이 이만큼 이하일 때 누른 행동(공격·STYLE·대시)은 끝날 때까지 기억했다가 끝나자마자 낸다 (선입력 버퍼가 그동안 줄지 않음).
## 0이면 보통 선입력(input_buffer_frames)만. BZ 끝 → FL을 넉넉히 받으려고 (디렉터 2026-12-07).
@export var end_buffer_frames: int = 0
## true면 선딜·판정 동안 누른 행동을 맞힐 때까지 기억했다가 맞는 순간 캔슬로 낸다 (AO3 → BZ 선입력). 빗나가면 보통 선입력처럼 곧 버려진다.
@export var hold_input_until_hit: bool = false
## true면 판정이 나온 뒤엔 맞히지 않아도 style 전환으로 캔슬된다 (A 스킬 FL·SR: 시전 직후 즉시 전환, combat_grammar.md 6). locked_after_startup이 우선.
@export var style_cancel: bool = false
## style 전환 동작(AB / BA)이다.
@export var is_style_change: bool = false
## true면 이 공격이 맞혔을 때만 follow_up으로 이어진다.
@export var follow_up_needs_hit: bool = false
## 시작할 때 쓰는 궁극기 자원. 0이면 없음. 이만큼 없으면 시작하지 않는다.
@export var ult_cost: float = 0.0
## 맞히지 못하고 끝나면 ult_cost의 이 비율(0~1)을 돌려준다.
@export_range(0.0, 1.0) var ult_refund_on_miss: float = 0.0
## 판정 첫 프레임에 한 번 뜨는 이펙트 (STEP 7A — 베기 잔상·주먹·폭발 등, Vfx). 시전자를 따라가고, 판정이 끝나도 잠깐 남아 사라진다.
## 역할 구분: 선딜 = StartupVisual 노드(선딜 동안 켜짐) / 판정 = 이것 또는 Visual 노드(판정 동안 켜짐) / 맞힘 = Fighter.hit_effect·impact_effect.
@export var active_vfx: PackedScene
## 판정 첫 프레임에 울리는 소리 (휘두름·발사·폭발 — STEP 7B Sfx). 맞힘 소리는 Fighter.impact_sfx. 비어 있으면 무음.
@export var active_sfx: AudioStream

var phase: Phase = Phase.NONE
## start() 후 지난 프레임 (첫 tick이 1).
var frame: int = 0
var cooldown_left: int = 0
## 이번 공격이 적중(HIT) 또는 가드(GUARDED)됐는가. 슈퍼아머에 막힌 것은 아니다.
var landed: bool = false
## 마지막으로 맞힌(적중·가드) 상대 Hurtbox. 다음 단계가 그 상대에게 중심을 맞출 때 쓴다 (SG).
var last_target: HurtboxComponent = null

@onready var hitbox: HitboxComponent = $Hitbox
@onready var visual: Node2D = get_node_or_null(^"Visual")
@onready var startup_visual: Node2D = get_node_or_null(^"StartupVisual")
@onready var _hitbox_x: float = hitbox.position.x


func _ready() -> void:
	if visual:
		visual.visible = false
	if startup_visual:
		startup_visual.visible = false
	hitbox.hit_landed.connect(_on_hit_landed)
	if body_sheet and body_sheet.problem() != "":
		push_error("[SheetClip] %s 몸 그림: %s" % [name, body_sheet.problem()])


func _on_hit_landed(hurtbox: HurtboxComponent, result: HurtboxComponent.Result) -> void:
	if result == HurtboxComponent.Result.HIT or result == HurtboxComponent.Result.GUARDED:
		landed = true
		last_target = hurtbox


func start(facing: int) -> void:
	frame = 0
	phase = Phase.STARTUP
	landed = false
	last_target = null
	cooldown_left = cooldown
	orient(facing)
	hitbox.reset_hits()
	hitbox.active = false


## 방향을 맞춘다 (시작할 때, 순간이동으로 돌아섰을 때).
func orient(facing: int) -> void:
	hitbox.facing = facing
	hitbox.position.x = _hitbox_x * facing
	if visual:
		visual.scale.x = facing
	if startup_visual:
		startup_visual.scale.x = facing


## 한 프레임 진행. 끝났으면 false.
func tick() -> bool:
	if strike_on_contact_from > 0 and frame >= strike_on_contact_from - 1 and frame < startup and _enemy_in_reach():
		frame = startup  # 이번 틱이 판정 첫 프레임
	frame += 1
	if frame <= startup:
		phase = Phase.STARTUP
	elif frame <= startup + active_frames:
		phase = Phase.ACTIVE
	elif frame <= total_frames():
		phase = Phase.RECOVERY
	else:
		stop()
		return false
	hitbox.active = phase == Phase.ACTIVE
	if phase == Phase.ACTIVE and rehit_interval > 0 and frame > startup + 1 and (frame - startup - 1) % rehit_interval == 0:
		hitbox.reset_hits()
	if visual:
		visual.visible = phase == Phase.ACTIVE
	if startup_visual:
		startup_visual.visible = phase == Phase.STARTUP
	if phase == Phase.ACTIVE and frame == startup + 1:
		if active_vfx:
			Vfx.play(active_vfx, global_position, self, true).scale.x = hitbox.facing
		Sfx.play(active_sfx, self)
		_on_strike()
	return true


## 판정 첫 프레임에 한 번. 투사체를 쏘는 기술(하위 스크립트)이 덮어쓴다.
func _on_strike() -> void:
	pass


## Fighter가 매 틱(구간 진행 뒤) 부른다. 시전자 속도를 직접 정하는 기술(RULE 상승·정지·낙하)이 덮어쓴다.
func steer(_body: CharacterBody2D) -> void:
	pass


## 남은 구간을 건너뛴다: 다음 tick에 끝나고 follow_up으로 (land_ends).
func skip_to_end() -> void:
	frame = total_frames()


## 꺼져 있어도 판정 범위에 맞을 수 있는 상대 Hurtbox가 겹쳐 있는가.
func _enemy_in_reach() -> bool:
	for area in hitbox.get_overlapping_areas():
		var hurtbox := area as HurtboxComponent
		if hurtbox and hurtbox.can_be_hit():
			return true
	return false


## 중단 (피격 등) 또는 끝. 판정은 그 즉시 꺼진다.
func stop() -> void:
	var was_running := phase != Phase.NONE
	phase = Phase.NONE
	hitbox.active = false
	if visual:
		visual.visible = false
	if startup_visual:
		startup_visual.visible = false
	if was_running:
		finished.emit(landed)


func total_frames() -> int:
	return startup + active_frames + recovery


## 지금 단계가 시작된 뒤 지난 프레임 (단계의 첫 프레임 = 0). 그림(SheetClip)이 이걸로 장을 고른다.
func phase_frame() -> int:
	var before := 0
	if phase == Phase.ACTIVE:
		before = startup
	elif phase == Phase.RECOVERY:
		before = startup + active_frames
	return maxi(frame - before - 1, 0)


## 지금 단계의 길이 (프레임).
func phase_length() -> int:
	match phase:
		Phase.STARTUP: return startup
		Phase.ACTIVE: return active_frames
		Phase.RECOVERY: return recovery
	return 0


## 지금 끝부분 선입력 구간인가 (end_buffer_frames).
func in_end_buffer() -> bool:
	return end_buffer_frames > 0 and phase != Phase.NONE and total_frames() - frame < end_buffer_frames


## 지금 누른 행동을 선입력 시간과 상관없이 기억하는가.
func holds_input() -> bool:
	return in_end_buffer() or (hold_input_until_hit and is_advancing())


func is_advancing() -> bool:
	return phase == Phase.STARTUP or phase == Phase.ACTIVE


## 지금 슈퍼아머가 켜져 있으면 그 방어 우선도, 아니면 0.
func current_armor() -> int:
	return armor_priority if is_advancing() else 0


## 맞힌 뒤라서 다음 기술로 캔슬할 수 있는가 (판정이 나온 뒤부터).
func can_cancel() -> bool:
	return cancelable and not locked_after_startup and landed and phase != Phase.STARTUP and phase != Phase.NONE


## 지금 next로 캔슬할 수 있는가: 맞힌 뒤(can_cancel), 또는 style_cancel 기술이 판정을 낸 뒤 style 전환으로.
func can_cancel_into(next: Attack) -> bool:
	if locked_after_startup:
		return false
	if can_cancel():
		return true
	return cancelable and style_cancel and next.is_style_change and (phase == Phase.ACTIVE or phase == Phase.RECOVERY)


func is_invincible() -> bool:
	return (invincible_startup and phase == Phase.STARTUP) or (invincible_active and phase == Phase.ACTIVE)
