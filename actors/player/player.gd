extends CharacterBody2D

## Plyin. 지금은 좌우 이동·점프·중력만 있다.
## 수치는 player_tuning.cfg에서 덮어쓴다.

@export var move_speed: float = 320.0
@export var jump_velocity: float = 720.0
@export var gravity: float = 2000.0

@onready var visual: Node2D = $Visual


func _enter_tree() -> void:
	Tuning.apply(self)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	if Input.is_action_just_pressed("player_jump") and is_on_floor():
		velocity.y = -jump_velocity

	var direction := Input.get_axis("player_move_left", "player_move_right")
	velocity.x = direction * move_speed
	# Visual.scale.x: +1 = 오른쪽, -1 = 왼쪽 (structure.md 방향 규칙)
	if direction != 0.0:
		visual.scale.x = signf(direction)

	move_and_slide()
