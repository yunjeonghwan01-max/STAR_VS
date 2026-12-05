extends SceneTree

## 게임패드 입력 자가검사 (가상 이벤트). 실제 프로콘 연결 검증은 아니다.
## 스틱 데드존·걷기·달리기·히스테리시스, 점프 버튼 두 개, 연결 해제.
## 실행: godot --path . --headless -s res://actors/player/player_input_test.gd

var _player: CharacterBody2D
var _ok := true


func _initialize() -> void:
	_player = load("res://actors/player/player.tscn").instantiate()
	root.add_child(_player)
	_run.call_deferred()


func _run() -> void:
	var walk: float = _player.move_speed
	var run: float = _player.run_speed

	await _stick(0.15)
	_check("데드존 안쪽(0.15)은 안 움직임", _player.velocity.x == 0.0)
	await _stick(0.5)
	_check("0.5는 걷기", is_equal_approx(_player.velocity.x, walk))
	await _stick(0.9)
	_check("0.9는 달리기", is_equal_approx(_player.velocity.x, run))
	await _stick(0.78)
	_check("달리다 0.78은 히스테리시스로 계속 달림", is_equal_approx(_player.velocity.x, run))
	await _stick(0.6)
	_check("0.6으로 줄이면 걷기", is_equal_approx(_player.velocity.x, walk))
	await _stick(-0.9)
	_check("왼쪽 0.9는 왼쪽 달리기", is_equal_approx(_player.velocity.x, -run))
	await _stick(0.0)
	_check("중립이면 멈춤", _player.velocity.x == 0.0)

	await _stick(0.9)
	Input.joy_connection_changed.emit(0, false)
	await _frames(2)
	_check("연결 해제 시 멈춤", _player.velocity.x == 0.0)

	var jumps := [0]
	var count := func() -> void:
		if Input.is_action_just_pressed(&"player_jump"):
			jumps[0] += 1
	physics_frame.connect(count)
	_button(JOY_BUTTON_A, true)
	_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	await _frames(3)
	_button(JOY_BUTTON_A, false)
	await _frames(2)
	_button(JOY_BUTTON_RIGHT_SHOULDER, false)
	await _frames(2)
	_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	await _frames(3)
	_button(JOY_BUTTON_RIGHT_SHOULDER, false)
	physics_frame.disconnect(count)
	_check("B+R 동시 누름은 점프 입력 1번, R 단독도 1번 (%d)" % jumps[0], jumps[0] == 2)

	print("[PlayerInputTest] OK" if _ok else "[PlayerInputTest] FAIL")
	quit(0 if _ok else 1)


func _stick(value: float) -> void:
	_send_axis(value)
	await _frames(3)


func _send_axis(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = value
	Input.parse_input_event(event)


func _button(index: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = pressed
	Input.parse_input_event(event)


func _frames(count: int) -> void:
	# 가상 입력 이벤트는 다음 idle 프레임에 전달된다 — 물리 프레임만 기다리면 아직 안 왔을 수 있다
	await process_frame
	for i in count:
		await physics_frame


func _check(label: String, condition: bool) -> void:
	if not condition:
		_ok = false
		print("[PlayerInputTest] 실패: %s" % label)
