extends Fighter

## Plyin. 입력을 해석해 Fighter의 공통 행동(이동, 점프, 공격)을 고른다.
## 키보드와 게임패드는 Input Map 액션으로 같아진다 — 이 스크립트는 장치를 구분하지 않는다.
## 예외 하나: 아날로그 달리기는 스틱을 얼마나 기울였는지가 필요해서 왼쪽 스틱 수평값(_stick_x)을 따로 기억한다.
## 키 배치와 커맨드 규칙: docs/design/plyin.md "조작". 수치는 player_tuning.cfg.

@export var move_speed: float = 320.0
@export var jump_velocity: float = 720.0
@export var run_speed: float = 420.0
## 같은 방향키를 이 시간(초) 안에 두 번 누르면 달리기 (키보드·스틱 공통).
@export var run_tap_window: float = 0.25
## 스틱 중립 범위. 이 안쪽 기울기는 입력이 없는 것으로 본다 (이동·커맨드 액션에 적용).
@export var stick_deadzone: float = 0.2
## 스틱 수평 기울기가 이 이상이면 달리기.
@export var stick_run_threshold: float = 0.8
## 달리기를 멈추는 기준을 이만큼 낮춘다. 경계에서 걷기/달리기가 깜빡이지 않게.
@export var stick_run_hysteresis: float = 0.05
## 공격 입력을 이 프레임 동안 기억했다가, 행동할 수 있게 되면 실행한다.
@export var input_buffer_frames: int = 6

const STICK_ACTIONS := [&"player_move_left", &"player_move_right", &"player_command_up", &"player_command_down"]

var _running := false
var _run_dir := 0.0
var _last_tap_dir := 0.0
var _tap_timer := 0.0
var _stick_x := 0.0
var _stick_running := false
var _run_by_stick := false
var _attack_buffer := 0
var _counter_buffer := 0
var _counter_state: State = State.FREE

@onready var bo: Attack = $Combat/BO


func _enter_tree() -> void:
	Tuning.apply(self)


func _ready() -> void:
	super()
	for action in STICK_ACTIONS:
		InputMap.action_set_deadzone(action, stick_deadzone)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _input(event: InputEvent) -> void:
	# shortcut: 왼쪽 스틱 X축으로 고정. 이동 축을 다른 스틱으로 바꾸면 이것도 바꿔야 한다.
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_X:
		_stick_x = event.axis_value


func _pre_tick() -> void:
	# 버퍼는 공격·경직·히트스톱 중에도 받아둔다 (끝나는 순간 바로 나가도록).
	if Input.is_action_just_pressed(&"player_attack"):
		_attack_buffer = input_buffer_frames
	elif _attack_buffer > 0:
		_attack_buffer -= 1
	# 대시 중 공격 → 캔슬 (FREE의 공격은 _control에서)
	if state == State.DASH and hitstop == 0 and _attack_buffer > 0 and start_attack(bo):
		_attack_buffer = 0
	_handle_counter()


## COUNTER 키 하나: HITSTUN → RIT, FREE → ARC, 공격 중 → 상대 RIT 신호가 떠 있으면 캔슬 ARC(재카운터), 그 외 불가.
## 히트스톱 중 누른 입력만 잠깐 기억하는데, 누른 순간의 상태도 함께 기억해서 그 상태 그대로일 때만 쓴다
## (경직 중 누른 RIT가 경직이 끝난 뒤 ARC로 나가지 않게 — plyin.md "COUNTER").
func _handle_counter() -> void:
	if Input.is_action_just_pressed(&"player_counter"):
		_counter_buffer = input_buffer_frames
		_counter_state = state
	elif _counter_buffer > 0:
		_counter_buffer -= 1
	if _counter_buffer == 0 or hitstop > 0:
		return
	_counter_buffer = 0
	if state != _counter_state:
		return
	match state:
		State.HITSTUN:
			start_rit()
		State.FREE, State.ATTACK:
			start_arc()


## 뒤로 가드는 피격 순간의 입력으로 판정한다 (판정 규칙은 Fighter).
func get_hold_direction() -> int:
	return int(signf(Input.get_axis(&"player_move_left", &"player_move_right")))


func _control(delta: float) -> void:
	var direction := signf(Input.get_axis(&"player_move_left", &"player_move_right"))
	_update_running(direction, delta)
	velocity.x = direction * (run_speed if _running else move_speed)
	if direction != 0.0:
		set_facing(int(direction))
	if Input.is_action_just_pressed(&"player_jump") and is_on_floor():
		velocity.y = -jump_velocity
	# 대시: 좌우 입력이 있으면 그 방향, 없으면 바라보는 방향
	if Input.is_action_just_pressed(&"player_dash") and start_dash(int(direction) if direction != 0.0 else facing):
		return
	# 점프와 같은 프레임에 누르면 점프 공격이 된다.
	if _attack_buffer > 0 and start_attack(bo):
		_attack_buffer = 0


## 달리기 두 가지:
##   더블탭 - 같은 방향 두 번으로 시작, 그 방향을 놓거나 반대로 누르면 끝 (공중에서도 유지)
##   스틱   - 수평 기울기 stick_run_threshold 이상이면 달림
func _update_running(direction: float, delta: float) -> void:
	_tap_timer = maxf(_tap_timer - delta, 0.0)
	var tap := 0.0
	if Input.is_action_just_pressed(&"player_move_right"):
		tap = 1.0
	elif Input.is_action_just_pressed(&"player_move_left"):
		tap = -1.0
	if tap != 0.0:
		if tap == _last_tap_dir and _tap_timer > 0.0:
			_running = true
			_run_dir = tap
		_last_tap_dir = tap
		_tap_timer = run_tap_window
	if _running and direction != _run_dir:
		_running = false

	var tilt := absf(_stick_x)
	var threshold := stick_run_threshold - (stick_run_hysteresis if _stick_running else 0.0)
	_stick_running = tilt >= threshold
	if _stick_running and direction == signf(_stick_x):
		_running = true
		_run_dir = direction
		_run_by_stick = true
	elif _run_by_stick:
		_running = false
		_run_by_stick = false


func is_running() -> bool:
	return _running


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	# 끊긴 패드의 스틱이 기울어진 채로 남아 계속 걷거나 달리지 않게 한다 (그 순간 눌린 키보드 방향도 한 번 풀린다).
	if not connected:
		_stick_x = 0.0
		_stick_running = false
		for action in STICK_ACTIONS:
			Input.action_release(action)


func _update_animation() -> void:
	var animation := &"idle"
	if not is_on_floor():
		animation = &"jump"
	elif state == State.DASH:
		animation = &"run"  # 임시: 대시 애니메이션이 아직 없다 (색으로 구분)
	elif state != State.FREE:
		animation = &"idle"  # 임시: 공격·피격 애니메이션이 아직 없다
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
