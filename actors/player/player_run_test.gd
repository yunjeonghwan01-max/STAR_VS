extends SceneTree

## 달리기 입력 자가검사. 실행: godot --path . --headless -s res://actors/player/player_run_test.gd

var _player: CharacterBody2D


func _initialize() -> void:
	_player = load("res://actors/player/player.tscn").instantiate()
	root.add_child(_player)
	_run.call_deferred()


func _run() -> void:
	var walk: float = _player.move_speed
	var run: float = _player.run_speed
	var ok := true

	await _hold("player_move_right", 3)
	ok = ok and _check("한 번 누르면 걷기", walk)
	await _idle(20)  # 두 번 누르기 인정 시간보다 오래 쉼
	await _hold("player_move_right", 3)
	ok = ok and _check("천천히 두 번이면 걷기", walk)

	await _idle(2)
	await _hold("player_move_right", 3)
	ok = ok and _check("빠르게 두 번 누르면 달리기", run)
	await _idle(2)
	ok = ok and _check("놓으면 멈춤", 0.0)
	await _idle(20)
	await _hold("player_move_right", 3)
	ok = ok and _check("멈춘 뒤 다시 누르면 걷기", walk)

	await _idle(20)
	await _hold("player_move_left", 1)
	await _idle(2)
	await _hold("player_move_left", 3)
	ok = ok and _check("왼쪽도 두 번이면 달리기", -run)
	await _hold("player_move_right", 3)
	ok = ok and _check("반대로 누르면 걷기", walk)

	print("[PlayerRunTest] OK" if ok else "[PlayerRunTest] FAIL")
	quit(0 if ok else 1)


func _hold(action: StringName, frames: int) -> void:
	Input.action_press(action)
	for i in frames:
		await physics_frame
	Input.action_release(action)


func _idle(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(label: String, expected: float) -> bool:
	var ok := is_equal_approx(_player.velocity.x, expected)
	if not ok:
		print("[PlayerRunTest] %s: velocity.x=%s, 기대 %s" % [label, _player.velocity.x, expected])
	return ok
