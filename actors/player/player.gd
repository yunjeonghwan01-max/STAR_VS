extends CharacterBody2D

## Plyin. 지금은 걷기·달리기(방향키 두 번)·점프·중력과 idle/walk/run/jump/land 애니메이션만 있다.
## 수치는 player_tuning.cfg에서 덮어쓴다.

@export var move_speed: float = 320.0
@export var jump_velocity: float = 720.0
@export var gravity: float = 2000.0
@export var run_speed: float = 420.0
## 같은 방향키를 이 시간(초) 안에 두 번 누르면 달리기.
@export var run_tap_window: float = 0.25

var _running := false
var _run_dir := 0.0
var _last_tap_dir := 0.0
var _tap_timer := 0.0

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
	_update_running(direction, delta)
	velocity.x = direction * (run_speed if _running else move_speed)
	# Visual.scale.x: +1 = 오른쪽, -1 = 왼쪽 (structure.md 방향 규칙)
	if direction != 0.0:
		visual.scale.x = signf(direction)

	move_and_slide()
	_update_animation()


## 격투게임식 달리기: 같은 방향 두 번 탭으로 시작, 그 방향을 놓거나 반대로 누르면 끝(공중에서도 유지).
func _update_running(direction: float, delta: float) -> void:
	_tap_timer = maxf(_tap_timer - delta, 0.0)
	var tap := 0.0
	if Input.is_action_just_pressed("player_move_right"):
		tap = 1.0
	elif Input.is_action_just_pressed("player_move_left"):
		tap = -1.0
	if tap != 0.0:
		if tap == _last_tap_dir and _tap_timer > 0.0:
			_running = true
			_run_dir = tap
		_last_tap_dir = tap
		_tap_timer = run_tap_window
	if _running and signf(direction) != _run_dir:
		_running = false


func _update_animation() -> void:
	var animation := &"idle"
	if not is_on_floor():
		animation = &"jump"
	elif velocity.x != 0.0 and _running:
		animation = &"run"
	elif velocity.x != 0.0:
		animation = &"walk"
	elif animation_player.assigned_animation == &"jump" \
			or (animation_player.assigned_animation == &"land" and animation_player.is_playing()):
		# 막 착지했으면 land를 끝까지 보여주고 idle로. 착지하며 움직이면 바로 walk/run.
		animation = &"land"
	# assigned_animation은 재생이 끝나도 남아 있어서, 한 번만 도는 jump가 공중에서 다시 시작되지 않는다.
	if animation_player.assigned_animation != animation:
		animation_player.play(animation)
