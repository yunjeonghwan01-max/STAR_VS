extends SceneTree

## 툴킷 자가검사: 프레임 진행 모드(F4)에서 게임이 멈추고, F5 한 번에 물리 틱이 정확히 1회만 진행되는지.
## 실행: godot --path . --headless -s res://toolkit/toolkit_test.gd

var _ticks := 0


func _initialize() -> void:
	root.add_child(load("res://toolkit/toolkit.tscn").instantiate())
	var counter := Node.new()
	counter.set_physics_process(true)
	counter.set_script(_counter_script())
	root.add_child(counter)
	_run.call_deferred(counter)


func _run(counter: Node) -> void:
	await _frames(3)
	_key(KEY_F4)
	await _frames(2)
	var start: int = counter.ticks
	await _frames(5)
	var ok: bool = counter.ticks == start and paused
	_key(KEY_F5)
	await _frames(5)
	ok = ok and counter.ticks == start + 1 and paused
	_key(KEY_F5)
	await _frames(5)
	ok = ok and counter.ticks == start + 2
	_key(KEY_F4)
	await _frames(5)
	ok = ok and counter.ticks > start + 2 and not paused
	if not ok:
		print("[ToolkitTest] 실패: ticks=%d start=%d paused=%s" % [counter.ticks, start, paused])
	# V: 몸 그림 비교 — 후보가 모두 열리고, 한 바퀴 돌면 원래 그림
	var level: Node = load("res://levels/arena/arena.tscn").instantiate()
	root.add_child(level)
	await _frames(3)
	var toolkit: Node = root.get_node(^"Toolkit")
	var attack: Attack = level.get_node("Actors/Player/Combat/" + toolkit.compare_attack)
	var original := attack.body_sheet
	var seen := []
	for i in toolkit.compare_sheets.size() + 1:
		_key(KEY_V)
		await _frames(3)
		seen.append(attack.body_sheet)
	var problems: Array = toolkit.compare_sheets.map(func(clip: SheetClip) -> String: return clip.problem())
	if seen != toolkit.compare_sheets + [original] or problems.any(func(text: String) -> bool: return text != ""):
		ok = false
		print("[ToolkitTest] 실패: 몸 그림 비교 %s %s" % [seen, problems])
	level.queue_free()
	print("[ToolkitTest] OK" if ok else "[ToolkitTest] FAIL")
	quit(0 if ok else 1)


func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _counter_script() -> GDScript:
	var script := GDScript.new()
	script.source_code = "extends Node\nvar ticks := 0\nfunc _physics_process(_d):\n\tticks += 1\n"
	script.reload()
	return script
