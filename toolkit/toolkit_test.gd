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
	# V: 그림 비교 — 실제 후보가 모두 열리는지, 시험용 시트로 몸·이펙트가 바뀌고 한 바퀴 돌면 원래대로인지
	var level: Node = load("res://levels/arena/arena.tscn").instantiate()
	root.add_child(level)
	await _frames(3)
	var toolkit: Node = root.get_node(^"Toolkit")
	for clip: SheetClip in toolkit.compare_sheets + toolkit.compare_effects:
		if clip and clip.problem() != "":
			ok = false
			print("[ToolkitTest] 실패: 비교 후보 %s" % clip.problem())
	var attack: Attack = level.get_node(^"Actors/Player/Combat/BZ")
	var fx: SheetVfx = attack.get_node(^"Beam")
	var body := attack.body_sheet
	var effect := fx.sheet
	var other := SheetClip.new()
	other.release = load("res://combat/effects/sheet_fixture/release.json")
	other.active = PackedStringArray(["emit:loop"])
	fx.stretch_from = 0  # 시험용 시트는 왼쪽을 보는 그림이라 늘리기를 못 쓴다
	# 설정 파일의 수치 후보가 실제로 들어왔고, 적힌 속성이 그 기술에 있는지
	var tuned: Attack = level.get_node("Actors/Player/Combat/" + toolkit.compare_attack)
	if toolkit.compare_values.is_empty() or not toolkit.compare_values.all(func(values: Dictionary) -> bool:
			return values.keys().all(func(key: String) -> bool: return key == "name" or key in tuned)):
		ok = false
		print("[ToolkitTest] 실패: 수치 후보 %s" % [toolkit.compare_values])
	toolkit.compare_attack = &"BZ"
	toolkit.compare_values = [] as Array[Dictionary]
	toolkit.compare_sheets = [other, null] as Array[SheetClip]
	toolkit.compare_effects = [null, other] as Array[SheetClip]
	var seen := []
	for i in 3:
		_key(KEY_V)
		await _frames(3)
		seen.append([attack.body_sheet, fx.sheet, fx._sprites.size()])
	if seen != [[other, effect, effect.layer_count()], [body, other, other.layer_count()], [body, effect, effect.layer_count()]]:
		ok = false
		print("[ToolkitTest] 실패: 그림 비교 %s" % [seen])
	# V: 수치 비교 — 후보 값이 들어가고, 다음 후보에 없는 속성과 한 바퀴 뒤에는 파일값으로 돌아오는지
	var fl: Attack = level.get_node(^"Actors/Player/Combat/FL")
	var seconds: float = fl.trace_seconds
	var bounces: int = fl.bounces
	toolkit.compare_attack = &"FL"
	toolkit.compare_sheets = [] as Array[SheetClip]
	toolkit.compare_effects = [] as Array[SheetClip]
	toolkit.compare_values = [{"name": "a", "trace_seconds": 1.5}, {"name": "b", "bounces": 3}] as Array[Dictionary]
	seen = []
	for i in 3:
		_key(KEY_V)
		await _frames(3)
		seen.append([fl.trace_seconds, fl.bounces])
	if seen != [[1.5, bounces], [seconds, 3], [seconds, bounces]]:
		ok = false
		print("[ToolkitTest] 실패: 수치 비교 %s" % [seen])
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
