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

enum Phase { NONE, STARTUP, ACTIVE, RECOVERY }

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
## true면 선딜 동안 무적 (RIT의 첫 동작 — 맞지 않고, 판정이 나오는 순간부터 맞을 수 있다).
@export var invincible_startup: bool = false
## false면 이 공격에 맞아도 RIT 신호가 뜨지 않는다 (RIT·ARC 자체의 타격).
@export var allows_rit: bool = true
## false면 가드로 막을 수 없다 (RIT 타격 [임시] — 끊긴 상대가 뒤만 눌러 RIT를 막으면 재카운터(ARC)의 의미가 사라지므로).
@export var guardable: bool = true

var phase: Phase = Phase.NONE
## start() 후 지난 프레임 (첫 tick이 1).
var frame: int = 0

@onready var hitbox: HitboxComponent = $Hitbox
@onready var visual: Node2D = get_node_or_null(^"Visual")
@onready var _hitbox_x: float = hitbox.position.x


func _ready() -> void:
	if visual:
		visual.visible = false


func start(facing: int) -> void:
	frame = 0
	phase = Phase.STARTUP
	orient(facing)
	hitbox.reset_hits()
	hitbox.active = false


## 방향을 맞춘다 (시작할 때, 순간이동으로 돌아섰을 때).
func orient(facing: int) -> void:
	hitbox.facing = facing
	hitbox.position.x = _hitbox_x * facing
	if visual:
		visual.scale.x = facing


## 한 프레임 진행. 끝났으면 false.
func tick() -> bool:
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
	return true


## 중단 (피격 등). 판정은 그 즉시 꺼진다.
func stop() -> void:
	phase = Phase.NONE
	hitbox.active = false
	if visual:
		visual.visible = false


func total_frames() -> int:
	return startup + active_frames + recovery


func is_advancing() -> bool:
	return phase == Phase.STARTUP or phase == Phase.ACTIVE


## 지금 슈퍼아머가 켜져 있으면 그 방어 우선도, 아니면 0.
func current_armor() -> int:
	return armor_priority if is_advancing() else 0


func is_invincible() -> bool:
	return invincible_startup and phase == Phase.STARTUP
