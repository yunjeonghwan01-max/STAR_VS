class_name HitboxComponent
extends Area2D

## 공격 판정 영역. active인 동안 매 물리 프레임, 겹친 상대 진영 HurtboxComponent에 receive_hit(self)를 부른다.
## reset_hits()부터 다음 reset_hits()까지(= 한 번의 공격 판정) 같은 Hurtbox는 한 번만 친다.
## 다단히트는 공격 쪽이 reset_hits()를 주기적으로 부르면 된다.
##
## 타격 성질(피해·경직·넉백·히트스톱·자세 피해, 가드 시 값)은 이 Hitbox가 가진다. 결과(피격 / 가드 / 거부)는 Hurtbox가 정한다.
## 상대 진영 구분은 collision mask(상대 Hurtbox 레이어)로 한다 — 자기 Hurtbox는 mask에 없으므로 자기 공격에 맞지 않는다.

signal hit_landed(hurtbox: HurtboxComponent, result: HurtboxComponent.Result)

const ACTIVE_COLOR := Color(1.0, 0.15, 0.1, 0.55)
const INACTIVE_COLOR := Color(1.0, 0.4, 0.3, 0.12)

@export var damage: int = 10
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
	# 모든 Fighter보다 먼저 판정해서, 적중 프레임에 양쪽이 같은 프레임부터 히트스톱에 들어가게 한다.
	process_physics_priority = -1
	_set_debug_color(INACTIVE_COLOR)


func _physics_process(_delta: float) -> void:
	if not active:
		return
	for area in get_overlapping_areas():
		var hurtbox := area as HurtboxComponent
		if hurtbox == null or hurtbox in hit_targets:
			continue
		var result := hurtbox.receive_hit(self)
		if result != HurtboxComponent.Result.REJECTED:
			hit_targets.append(hurtbox)
			hit_landed.emit(hurtbox, result)
		if not active:  # 적중 처리 중 공격이 끊겼으면 즉시 멈춘다
			return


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
