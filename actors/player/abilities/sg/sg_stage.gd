extends Attack

## SG 후속 단계 (SGSpin 회전·수축 / SGNova 초신성). 첫 별(first)에 맞은 상대의 몸 중심에 별을 옮겨 시작하고,
## 단계 동안 별 판정과 그림을 함께 돌리며(시간의 제곱 — 점점 빠르게) end_scale까지 줄인다. 보이는 별 = 판정 별.
## Visual은 중심이 (0, 0)인 그림이고, 시작할 때 Hitbox 자리로 옮긴다.

## 첫 별 (SG). 그 별이 맞힌 상대(last_target)를 중심으로 쓴다. 비어 있거나 맞힌 상대가 없으면 제자리.
@export var first: Attack
## 이 단계 동안 도는 바퀴 수.
@export var spin_turns: float = 0.0
## 단계가 끝날 때 크기 비율 (1 = 그대로).
@export var end_scale: float = 1.0

@onready var _home: Vector2 = hitbox.position


func start(facing: int) -> void:
	super(facing)
	hitbox.position = Vector2(_home.x * facing, _home.y)
	if first and first.last_target:
		hitbox.global_position = first.last_target.get_node(^"CollisionShape2D").global_position
	visual.position = hitbox.position
	_turn(0.0)


func tick() -> bool:
	var alive := super()
	if alive:
		_turn(float(frame) / total_frames())
	return alive


func _turn(t: float) -> void:
	var size := lerpf(1.0, end_scale, t)
	hitbox.rotation = spin_turns * TAU * t * t
	hitbox.scale = Vector2(size, size)
	visual.rotation = hitbox.rotation
	visual.scale = hitbox.scale
