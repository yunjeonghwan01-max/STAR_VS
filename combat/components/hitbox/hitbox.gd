class_name HitboxComponent
extends Area2D

## 공격 판정 영역. 스스로 결과를 적용하지 않는다: active인 동안 CombatArbiter가 매 물리 틱 겹친 상대 Hurtbox를
## 후보로 모아 우선도 등을 비교한 뒤, 성립한 타격만 Hurtbox.receive_hit(self)로 적용하고 record_hit()로 알려준다.
## reset_hits()부터 다음 reset_hits()까지(= 한 번의 공격 판정) 같은 Hurtbox는 한 번만 친다 (무효·상쇄된 대상 포함).
## 다단히트는 공격 쪽이 reset_hits()를 주기적으로 부르면 된다.
##
## 타격 성질(피해·경직·넉백·히트스톱·자세 피해, 가드 시 값)은 이 Hitbox가 가진다. 결과(피격 / 가드 / 거부)는 Hurtbox가 정한다.
## 상대 진영 구분은 collision mask(상대 Hurtbox 레이어)로 한다 — 자기 Hurtbox는 mask에 없으므로 자기 공격에 맞지 않는다.

signal hit_landed(hurtbox: HurtboxComponent, result: HurtboxComponent.Result)

const ACTIVE_COLOR := Color(1.0, 0.15, 0.1, 0.55)
const INACTIVE_COLOR := Color(1.0, 0.4, 0.3, 0.12)

@export var damage: int = 10
## 공격 우선도 (combat_rules.md 1.1): 1 = 평타, 2 = 일반 스킬, 3 = 궁극기.
@export_range(1, 3) var attack_priority: int = 1
## 피격 경직 (프레임, 1/60초).
@export var hitstun: int = 0
## 넉백 속도 (px/s). x는 공격자가 바라보는 방향 기준 앞(+) / 뒤(-), y는 위(-) / 아래(+).
@export var knockback: Vector2 = Vector2.ZERO
## 히트스톱 (프레임). 맞은 쪽과 때린 쪽이 함께 멈춘다 (가드도 같다).
@export var hitstop: int = 0
## 맞았을 때 쌓이는 자세 피해.
@export var posture_damage: float = 0.0
## 가드했을 때 받는 피해 (칩 대미지).
@export var guard_damage: int = 0
## 가드했을 때 쌓이는 자세 피해.
@export var guard_posture_damage: float = 0.0
## 가드했을 때 못 움직이는 시간 (프레임, 가드 경직).
@export var guardstun: int = 0
## true면 맞은 쪽은 경직 동안 그 자리에 고정된다 — 공중이어도 떨어지지 않고 넉백도 없다 (BZ 구속, FL 고정).
@export var pin: bool = false
## pin과 함께: 고정은 이 판정이 켜져 있는 동안만. 꺼지면(방출 끝·끊김) 남은 경직 동안 못 움직인 채 자연스럽게 떨어진다
## (BZ: 빔을 맞는 동안 공중 고정 → 끝나면 후폭풍으로 추락, 디렉터 2026-12-07).
@export var pin_while_active: bool = false
## '불'(지속 피해, 보스 IF+·BT+): 맞은(가드 아님) 상대에게 burn_frames 동안 burn_damage씩 불이 붙는다 (Fighter). 0이면 없음.
@export var burn_frames: int = 0
@export var burn_damage: int = 0
## ADF 결정타 다운: 맞은(가드 아님) 상대는 hitstun 대신 이 시간(프레임, 템포 배율 없음) 동안 무적 다운 — 추가 콤보 불가 (Fighter). 0이면 없음.
@export var down_frames: int = 0

## 켜져 있는 동안만 판정한다. monitoring과 달리 피격 콜백 안에서 꺼도 그 즉시 꺼진다.
var active := false:
	set(value):
		active = value
		_set_debug_color(ACTIVE_COLOR if value else INACTIVE_COLOR)
## 공격자. 비어 있으면 owner(이 Hitbox를 가진 씬 루트)를 쓴다. 투사체는 스폰한 Actor를 넣는다.
var source: Node = null
## 공격자가 바라보는 방향 (+1 오른쪽 / -1 왼쪽). 넉백 x에 곱한다.
var facing: int = 1
var hit_targets: Array[HurtboxComponent] = []


func _ready() -> void:
	add_to_group(&"hitboxes")
	_set_debug_color(INACTIVE_COLOR)


## CombatArbiter가 타격을 적용한 뒤 부른다.
func record_hit(hurtbox: HurtboxComponent, result: HurtboxComponent.Result) -> void:
	hit_targets.append(hurtbox)
	hit_landed.emit(hurtbox, result)


func reset_hits() -> void:
	hit_targets.clear()


func get_attacker() -> Node:
	return source if source else owner


func get_knockback_velocity() -> Vector2:
	return Vector2(knockback.x * facing, knockback.y)


func _set_debug_color(color: Color) -> void:
	for child in get_children():
		if child is CollisionShape2D:
			child.debug_color = color
