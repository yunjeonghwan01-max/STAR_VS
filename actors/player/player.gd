extends CharacterBody2D

## Plyin. 지금은 좌우 이동·점프·중력과 idle/run/jump/land 애니메이션만 있다.
## 수치는 player_tuning.cfg에서 덮어쓴다.

@export var move_speed: float = 320.0
@export var jump_velocity: float = 720.0
@export var gravity: float = 2000.0

@onready var visual: Node2D = $Visual
@onready var animation_player: AnimationPlayer = $AnimationPlayer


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
	_update_animation()


func _update_animation() -> void:
	var animation := &"idle"
	if not is_on_floor():
		animation = &"jump"
	elif velocity.x != 0.0:
		animation = &"run"
	elif animation_player.assigned_animation == &"jump" \
			or (animation_player.assigned_animation == &"land" and animation_player.is_playing()):
		# 막 착지했으면 land를 끝까지 보여주고 idle로. 착지하며 달리면 바로 run.
		animation = &"land"
	# assigned_animation은 재생이 끝나도 남아 있어서, 한 번만 도는 jump가 공중에서 다시 시작되지 않는다.
	if animation_player.assigned_animation != animation:
		animation_player.play(animation)
