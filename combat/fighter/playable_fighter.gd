class_name PlayableFighter
extends Fighter

## 사람이 조작할 수 있는 Fighter (Plyin과 보스 공통 규격, combat_grammar.md 1장 키트 구조).
## 같은 Input Map 액션(player_*)을 같은 규칙으로 해석한다: 이동·점프·달리기·대시, O / 방향 SKILL / ULT / STYLE, COUNTER(RIT·ARC).
## 기술은 슬롯 표(아래 export)에 Attack 노드로 꽂는다 — 비어 있는 슬롯은 아무것도 안 한다.
## 슬롯 해석은 slot_attack(슬롯, 열) 한 곳: 열 = Plyin은 스타일(0 = A, 1 = B), 보스는 페이즈(boss.gd가 덮어씀).
## 입력은 누른 순간의 열로 기술을 정하고, 실행할 때 열이 바뀌었으면 버린다 (다른 기술로 바뀌어 나가지 않음 — 보스 페이즈 전환도 같음).
## STYLE 키: 기본은 스타일 전환 버퍼, 보스는 페이즈 전환 요청 (_on_style_pressed).
## 사람이 아닐 때(is_human() == false)는 자식 TestBehavior(test_behavior.gd)가 같은 Fighter API로 행동을 고른다.
## 역할 바꾸기 (툴킷 0 / 패드 왼쪽 스틱 누르기): swapped가 켜지면 기본이 사람인 쪽은 AI, AI인 쪽은 사람이 된다.
## 재시작해도 유지된다 (static).
## 키보드와 게임패드는 Input Map 액션으로 같아진다. 예외: 아날로그 달리기는 왼쪽 스틱 수평값(_stick_x)을 따로 기억한다.
## 키 배치와 커맨드 규칙: docs/design/plyin.md "조작". 수치는 각 Actor의 *_tuning.cfg.

## 역할을 바꿨는가 (모든 PlayableFighter 공통).
static var swapped := false

## 기본으로 사람이 조작하는가 (Plyin = true, 보스 = false).
@export var human_by_default: bool = false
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
## 선입력: O·SKILL·ULT·STYLE·DASH·JUMP·COUNTER를 이 프레임 동안 기억했다가, 행동(또는 캔슬)할 수 있게 되면 실행한다.
## 히트스톱 동안은 줄지 않는다. 종류마다 한 칸 — 다시 누르면 덮어쓴다(쌓이지 않음).
## 어떤 선입력이 실행되면 그보다 먼저 누른 다른 선입력은 버린다 (누른 순서 _seq — 묵은 입력이 뒤늦게 튀어나오지 않게).
@export var input_buffer_frames: int = 6
## 스타일. 0 = A, 1 = B. 스타일 전환 기술(style_ab / style_ba)이 없는 캐릭터(보스)는 B 열만 쓰고 STYLE 키를 무시한다.
## Plyin: A = 원거리 빛, B = 근거리 검. STYLE 키: A → AB(무적 전진 돌진) / B → BA(후퇴 + 밀치기).
## 스타일은 전환 동작이 시작되는 순간 바뀐다 [임시] — 전환이 끊겨도 되돌아가지 않는다.
@export_range(0, 1) var style: int = 1
## 슬롯 표. O는 연타 첫 타 — 맞히면 chain_next로 이어진다 (AO 3타 / BO 4타).
@export var o_a: Attack
@export var o_b: Attack
## 방향 커맨드 기술 (plyin.md "방향 커맨드").
@export var skill_up_b: Attack
@export var skill_neutral_b: Attack
@export var skill_down_b: Attack
@export var skill_up_a: Attack
@export var skill_neutral_a: Attack
@export var skill_down_a: Attack
@export var ult_a: Attack
@export var ult_b: Attack
## 스타일 전환 동작: A → B / B → A. 둘 다 비면 STYLE 키 무시.
@export var style_ab: Attack
## RIT·ARC 반격 직후 스타일을 무조건 B(근거리)로 — 반격 뒤 바로 밀어붙이게. 스타일 전환 기술이 있는 캐릭터만.
@export var reversal_to_b: bool = true
@export var style_ba: Attack

const STICK_ACTIONS := [&"player_move_left", &"player_move_right", &"player_command_up", &"player_command_down"]

var _running := false
var _run_dir := 0.0
var _last_tap_dir := 0.0
var _tap_timer := 0.0
var _stick_x := 0.0
var _stick_running := false
var _run_by_stick := false
var _attack_buffer := 0
## 버퍼에 든 기술: &"O"(실행할 때 연타 다음 타를 고름) 또는 누른 순간 스타일·방향으로 정한 Attack.
var _buffered: Variant = null
## 버퍼의 기술을 해석한 열(스타일·페이즈). 실행할 때 열이 다르면 버린다.
var _buffered_column := 1
var _style_buffer := 0
var _counter_buffer := 0
var _counter_state: State = State.FREE
var _dash_buffer := 0
## 대시 방향: 누른 순간의 좌우 입력(없으면 그때 바라보던 방향).
var _buffered_dash_dir := 1
var _jump_buffer := 0
## 누른 순서. 버퍼마다 누른 순간의 번호를 기억한다.
var _seq := 0
var _attack_seq := 0
var _style_seq := 0
var _dash_seq := 0
var _jump_seq := 0
var _counter_seq := 0

@onready var test_behavior: Node = get_node_or_null(^"TestBehavior")


## 역할을 바꾼다 (툴킷). 모든 PlayableFighter의 입력 상태를 비운다.
static func toggle_swap(tree: SceneTree) -> void:
	swapped = not swapped
	for fighter in tree.get_nodes_in_group(&"fighters"):
		if fighter is PlayableFighter:
			fighter._reset_control()


func _ready() -> void:
	super()
	for action in STICK_ACTIONS:
		InputMap.action_set_deadzone(action, stick_deadzone)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func is_human() -> bool:
	return human_by_default != swapped


func _reset_control() -> void:
	_attack_buffer = 0
	_style_buffer = 0
	_counter_buffer = 0
	_dash_buffer = 0
	_jump_buffer = 0
	_running = false
	_run_by_stick = false
	hold_direction = 0
	if test_behavior:
		test_behavior.reset_control()  # AI의 의도·루트·예약 정리
	log_event("조작 → %s" % ("사람" if is_human() else "AI"))


func _input(event: InputEvent) -> void:
	# shortcut: 왼쪽 스틱 X축으로 고정. 이동 축을 다른 스틱으로 바꾸면 이것도 바꿔야 한다.
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_X:
		_stick_x = event.axis_value


## 사람 입력과 AI(TestBehavior → BossAI)가 같은 선입력 버퍼(press_*)와 같은 실행 규칙을 쓴다.
## 버퍼는 공격·경직·히트스톱 중에도 받아둔다 (끝나는 순간 바로 나가도록). 히트스톱 동안은 어떤 선입력도 줄지 않는다.
func _pre_tick() -> void:
	if hitstop == 0:
		_age_buffers()
	if is_human():
		_read_input()
	elif test_behavior and hitstop == 0:
		test_behavior.control(self)
	# 대시 중 공격, 맞힌 공격 → 다음 기술 캔슬, ARC 자세 → 다음 기술 전환 (FREE의 공격은 _control에서)
	if (state == State.DASH or state == State.ATTACK or state == State.ARC) and hitstop == 0:
		_try_buffered()
	# COUNTER는 그 뒤에 읽는다: 누른 순간의 상태 = 이번 틱에 버퍼 공격이 시작된 뒤의 상태 (예전 순서 그대로)
	if is_human() and Input.is_action_just_pressed(&"player_counter"):
		press_counter()
	_run_counter()


func _age_buffers() -> void:
	_jump_buffer = maxi(_jump_buffer - 1, 0)
	_counter_buffer = maxi(_counter_buffer - 1, 0)
	if state == State.ATTACK and attack.holds_input():
		return  # 끝부분에 누른 행동은 끝날 때까지, 맞히기 전에 누른 행동은 맞힐 때까지 기억 (Attack.end_buffer_frames / hold_input_until_hit)
	_style_buffer = maxi(_style_buffer - 1, 0)
	_dash_buffer = maxi(_dash_buffer - 1, 0)
	if not is_changing_style():
		_attack_buffer = maxi(_attack_buffer - 1, 0)


## 사람 입력 → 버퍼. STYLE을 먼저 받는다: 같은 틱의 공격은 바뀔 스타일로 해석한다 (plyin.md "해석 규칙").
func _read_input() -> void:
	if Input.is_action_just_pressed(&"player_style"):
		_on_style_pressed()
	if Input.is_action_just_pressed(&"player_jump"):
		_jump_buffer = input_buffer_frames
		_jump_seq = _next_seq()
	if Input.is_action_just_pressed(&"player_dash"):
		var direction := signf(Input.get_axis(&"player_move_left", &"player_move_right"))
		press_dash(int(direction) if direction != 0.0 else facing)
	if Input.is_action_just_pressed(&"player_skill"):
		press_attack(_command_slot())
	elif Input.is_action_just_pressed(&"player_ult"):
		press_attack(&"ult")
	elif Input.is_action_just_pressed(&"player_attack"):
		press_attack(&"o")


## 공격 입력 한 번 (사람·AI 공통): slot = o / up / neutral / down / ult. 누른 순간의 열(스타일·페이즈)로 기술을 정해 버퍼에 넣는다.
## 연타가 있는 O는 실행할 때 다음 타를 고른다 (&"O"), 다음 타가 없는 O는 그 기술 그대로. 빈 슬롯은 버퍼를 비운다.
func press_attack(slot: StringName) -> void:
	var target := _target_column()
	var next := slot_attack(slot, target)
	_buffered = &"O" if slot == &"o" and next and next.chain_next else next
	_buffered_column = target
	_attack_buffer = input_buffer_frames if _buffered != null else 0
	_attack_seq = _next_seq()


## 대시 입력 한 번: 방향은 누른 순간 정한다 (+1 / -1).
func press_dash(direction: int) -> void:
	_buffered_dash_dir = direction
	_dash_buffer = input_buffer_frames
	_dash_seq = _next_seq()


## COUNTER 입력 한 번: 누른 순간의 상태도 기억한다 (_run_counter).
func press_counter() -> void:
	_counter_buffer = input_buffer_frames
	_counter_state = state
	_counter_seq = _next_seq()


## 아직 실행되지 않은 선입력이 있는가 (AI: 눌러 둔 행동이 버퍼에서 기다리는 중).
func has_pending_press() -> bool:
	return _attack_buffer > 0 or _dash_buffer > 0 or _counter_buffer > 0 or _jump_buffer > 0 or _style_buffer > 0


## 버퍼의 행동을 시작해 본다. STYLE이 먼저다 — 같이 누른 공격은 전환이 끝난 뒤에 나간다 (전환 중엔 공격 버퍼가 줄지 않는다).
## 다른 스타일일 때 해석된 공격은 버린다 (전환 때문에 다른 기술로 바뀌어 나가지 않게).
## 스타일 전환도 다른 기술처럼 FREE·대시 중, 또는 맞힌 공격의 캔슬로만 시작된다.
## O는 지금 맞힌 공격의 연타 다음 타, 공격 중이 아니면 연타 첫 타. 공격 중의 O는 연타 다음 타로만 이어진다
## (마지막 타 → 첫 타 무한 반복 방지). 시작했으면 버퍼를 비운다.
func _try_buffered() -> void:
	if _style_buffer > 0:
		if start_attack(style_ab if style == 0 else style_ba):
			style = 1 - style
			_style_buffer = 0
			_drop_older(_style_seq)
			log_event("스타일 → %s" % style_name())
		return
	if _attack_buffer <= 0:
		return
	if _buffered_column != _column():
		_attack_buffer = 0
		return
	var next: Attack = _buffered if _buffered is Attack else null
	if _buffered is StringName:
		next = attack.chain_next if state == State.ATTACK else slot_attack(&"o", _column())
	if next and start_attack(next):
		_attack_buffer = 0
		_drop_older(_attack_seq)


func _next_seq() -> int:
	_seq += 1
	return _seq


## seq보다 먼저 누른 선입력을 모두 버린다 (방금 실행된 행동보다 묵은 입력).
func _drop_older(seq: int) -> void:
	if _attack_seq < seq:
		_attack_buffer = 0
	if _style_seq < seq:
		_style_buffer = 0
	if _dash_seq < seq:
		_dash_buffer = 0
	if _jump_seq < seq:
		_jump_buffer = 0
	if _counter_seq < seq:
		_counter_buffer = 0


## SKILL을 누른 순간의 방향 커맨드 슬롯: 수직 입력이 우선(대각 위 = 위), ↑↓ 동시는 중립.
func _command_slot() -> StringName:
	var vertical := int(Input.is_action_pressed(&"player_command_down")) - int(Input.is_action_pressed(&"player_command_up"))
	return &"up" if vertical < 0 else &"down" if vertical > 0 else &"neutral"


## 슬롯 표: slot = o / up / neutral / down / ult, column = 지금 열(스타일 0 = A, 1 = B). 비어 있으면 null.
## 보스는 페이즈 열로 덮어쓴다.
func slot_attack(slot: StringName, column: int) -> Attack:
	var a := column == 0
	match slot:
		&"o":
			return o_a if a else o_b
		&"up":
			return skill_up_a if a else skill_up_b
		&"neutral":
			return skill_neutral_a if a else skill_neutral_b
		&"down":
			return skill_down_a if a else skill_down_b
		&"ult":
			return ult_a if a else ult_b
	return null


## 지금 열 (Plyin: 스타일). 보스: 페이즈.
func _column() -> int:
	return style


## 지금 눌린 공격을 해석할 열: STYLE이 버퍼에 있으면 바뀔 스타일.
func _target_column() -> int:
	return 1 - style if _style_buffer > 0 else style


## STYLE 키. 기본: 스타일 전환 기술이 있으면 버퍼에 넣는다. 보스는 페이즈 전환 요청으로 덮어쓴다.
func _on_style_pressed() -> void:
	if has_style_change():
		_style_buffer = input_buffer_frames
		_style_seq = _next_seq()


func _on_reversal() -> void:
	if not reversal_to_b or not has_style_change():
		return
	_style_buffer = 0  # 반격 전에 눌러 둔 전환은 버림
	if style == 0:
		style = 1
		log_event("반격 → 스타일 B (자동)")


func has_style_change() -> bool:
	return style_ab != null or style_ba != null


func is_changing_style() -> bool:
	return state == State.ATTACK and attack != null and attack.is_style_change


func style_name() -> String:
	return "A" if style == 0 else "B"


## 지금 열의 O 첫 타 (AI용).
func o_attack() -> Attack:
	return slot_attack(&"o", _column())


## COUNTER 키 하나: HITSTUN → RIT, FREE·가드 경직 → ARC, 공격 중 → 공격을 캔슬하고 ARC, 그 외 불가.
## 히트스톱 중 누른 입력만 잠깐 기억하는데, 누른 순간의 상태도 함께 기억해서 그 상태 그대로일 때만 쓴다
## (경직 중 누른 RIT가 경직이 끝난 뒤 ARC로 나가지 않게 — plyin.md "COUNTER").
func _run_counter() -> void:
	if _counter_buffer == 0 or hitstop > 0:
		return
	_counter_buffer = 0
	if state != _counter_state:
		return
	match state:
		State.HITSTUN:
			if start_rit():
				_drop_older(_counter_seq)
		State.FREE, State.ATTACK, State.GUARDSTUN:
			# COUNTER 전에 눌러 둔 입력은 ARC에서 나가지 않는다 (ARC 뒤에 새로 누른 입력만 전환에 씀)
			if start_arc():
				_drop_older(_counter_seq)


## 뒤로 가드는 피격 순간의 입력으로 판정한다 (판정 규칙은 Fighter). AI는 hold_direction을 직접 정한다.
func get_hold_direction() -> int:
	if not is_human():
		return hold_direction
	return int(signf(Input.get_axis(&"player_move_left", &"player_move_right")))


func _control(delta: float) -> void:
	if is_human():
		var direction := signf(Input.get_axis(&"player_move_left", &"player_move_right"))
		_update_running(direction, delta)
		velocity.x = direction * (run_speed if _running else move_speed)
		if direction != 0.0:
			set_facing(int(direction))
	elif test_behavior == null:
		super(delta)
	# AI: TestBehavior가 _pre_tick에서 이동(velocity)을 이미 정했다. 눌러 둔 행동은 사람과 같이 아래에서 실행
	if _jump_buffer > 0 and is_on_floor():
		velocity.y = -jump_velocity
		_jump_buffer = 0
		_drop_older(_jump_seq)
	# 대시: 누른 순간의 좌우 입력 방향, 없었으면 그때 바라보던 방향
	if _dash_buffer > 0 and start_dash(_buffered_dash_dir):
		_dash_buffer = 0
		_drop_older(_dash_seq)
		return
	# 점프와 같은 프레임에 누르면 점프 공격이 된다.
	_try_buffered()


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

	# 땅 위에서 상대 반대쪽으로는 달리지 않는다: 뒤로 = 걷기 = 가드 (plyin.md "가드", 2026-12-12).
	# 공중은 그대로 — 상대를 뛰어넘는 도중에 속도가 꺾이지 않게.
	var foe := _opponent()
	if _running and foe and is_on_floor() and signf(foe.global_position.x - global_position.x) == -_run_dir:
		_running = false


func is_running() -> bool:
	return _running


func debug_text() -> String:
	var text := super()
	var extra := "  [%s]" % ("조작" if is_human() else "AI %s" % (test_behavior.mode_name() if test_behavior else "-"))
	if has_style_change():
		extra += "  스타일 %s%s" % [style_name(), " (전환 대기)" if _style_buffer > 0 else ""]
	var line_end := text.find("\n")
	return text + extra if line_end < 0 else text.insert(line_end, extra)


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	# 끊긴 패드의 스틱이 기울어진 채로 남아 계속 걷거나 달리지 않게 한다 (그 순간 눌린 키보드 방향도 한 번 풀린다).
	if not connected:
		_stick_x = 0.0
		_stick_running = false
		for action in STICK_ACTIONS:
			Input.action_release(action)
