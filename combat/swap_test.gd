extends SceneTree

## 역할 바꾸기 자가검사 (실제 아레나 + 툴킷):
##   키 0 → 보스가 사람 조작, 플라인은 AI / 같은 Input Map으로 보스 O(연타)·중립 SKILL(IF)·이동·COUNTER(ARC),
##   보스의 STYLE 키 = 페이즈 전환 요청 (STEP 4, 전환 동작은 ARC로도 끊기지 않음), 플라인 AI는 다가와 공격해 맞힘, 사람 입력은 플라인에 안 들어감,
##   F6은 AI 쪽에만, 재시작(새 씬)해도 바뀐 역할 유지, 다시 0 → 원래대로.
## 실행: godot --path . --headless -s res://combat/swap_test.gd

var _player: PlayableFighter
var _boss: PlayableFighter
var _level: Node
var _ok := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(load("res://toolkit/toolkit.tscn").instantiate())
	await _setup(1300.0)
	_check("처음: 플라인 사람, 보스 AI", _player.is_human() and not _boss.is_human())

	# 1. 키 0 → 역할 바뀜
	await _key(KEY_0)
	_check("0 → 플라인 AI, 보스 사람", not _player.is_human() and _boss.is_human())
	_check("HUD: 보스 [조작], 플라인 [AI …]", "[조작]" in _boss.debug_text() and "[AI APPROACH]" in _player.debug_text())
	# 2–5는 보스 조작만 본다: AI 플라인이 다가와 때리면 보스가 경직·가드 경직이라 COUNTER가 안 나간다 (6에서 AI를 따로 본다)
	_player.test_behavior.mode = 0  # PASSIVE

	# 2. 보스 조작: O → O 연타 첫 타, 플라인은 O 입력에 반응하지 않음
	await _tap("player_attack")
	_check("O → 보스 O (%s), 플라인은 입력으로 공격 안 함" % (_boss.attack.name if _boss.attack else "-"), _boss.attack == _boss.o and _player.attack == null)
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE)

	# 3. 중립 SKILL → IF, STYLE = 페이즈 전환 (스타일은 그대로)
	_boss.inferno.cooldown_left = 0
	await _tap("player_skill")
	_check("중립 SKILL → 보스 IF", _boss.attack == _boss.inferno)
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE)
	await _tap("player_style")
	_check("보스 STYLE → 페이즈 전환 동작 (스타일 %d)" % _boss.style, _boss.style == 1 and _boss.attack == _boss.to_detonation and _boss.phase == 1)
	await _tap("player_counter")
	_check("전환 동작은 ARC로 안 끊김", _boss.attack == _boss.to_detonation)
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE)

	# 4. 이동: 오른쪽 입력 → 보스가 오른쪽으로 move_speed
	_boss.set_facing(-1)
	var bx := _boss.position.x
	Input.action_press("player_move_right")
	await _frames(10)
	Input.action_release("player_move_right")
	_check("오른쪽 입력 → 보스 이동 (%.0f → %.0f), 오른쪽을 봄" % [bx, _boss.position.x], _boss.position.x > bx + 20.0 and _boss.facing == 1)

	# 5. COUNTER → 보스 ARC 자세
	await _frames(4)
	await _tap("player_counter")
	_check("COUNTER → 보스 ARC", _boss.state == Fighter.State.ARC)
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE)

	# 6. 플라인 AI: 다가와서 공격해 보스를 맞힘
	await _setup(1100.0)
	var hp: int = _boss.health.hp
	var px := _player.position.x
	await _until(func() -> bool: return _boss.health.hp < hp, 400)
	_check("플라인 AI가 다가와(%.0f → %.0f) 보스를 맞힘 (-%d)" % [px, _player.position.x, hp - _boss.health.hp], _player.position.x > px + 100.0 and _boss.health.hp < hp)

	# 7. F6은 AI 쪽(플라인)에만
	var player_mode: int = _player.test_behavior.mode
	var boss_mode: int = _boss.test_behavior.mode
	await _key(KEY_F6)
	_check("F6 → 플라인 AI 모드만 바뀜", _player.test_behavior.mode != player_mode and _boss.test_behavior.mode == boss_mode)

	# 8. 재시작(새 씬)해도 유지 → 다시 0이면 원래대로, 플라인이 입력으로 BO
	await _setup(1300.0)
	_check("새 씬에서도 바뀐 역할 유지", not _player.is_human() and _boss.is_human())
	await _key(KEY_0)
	_check("다시 0 → 원래대로", _player.is_human() and not _boss.is_human())
	_boss.test_behavior.mode = 0
	await _tap("player_attack")
	_check("원래대로: O → 플라인 BO, 보스는 안 움직임", _player.attack == _player.o_b and _boss.attack == null)

	PlayableFighter.swapped = false
	_level.queue_free()
	print("[SwapTest] OK" if _ok else "[SwapTest] FAIL")
	quit(0 if _ok else 1)


func _setup(boss_x: float) -> void:
	if _level:
		_level.queue_free()
		await _frames(2)
	_level = load("res://levels/arena/arena.tscn").instantiate()
	root.add_child(_level)
	_player = _level.get_node(^"Actors/Player")
	_boss = _level.get_node(^"Actors/Boss")
	for fighter: PlayableFighter in [_player, _boss]:
		fighter.rit_chance_full_hp = 0.0
		fighter.rit_chance_low_hp = 0.0
		fighter.test_behavior.recounter_chance = 0.0
	_boss.test_behavior.mode = 0  # 테스트 행동 명시 (보스 기본은 AI)
	_player.position = Vector2(320, 638)
	_boss.position = Vector2(boss_x, 638)
	_player.set_facing(1)
	_boss.set_facing(-1)
	await _frames(4)


func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)
		# 키 이벤트는 다음 idle 프레임에 전달된다 (물리 프레임만 기다리면 아직 안 왔을 수 있음)
		for i in 2:
			await process_frame
		await _frames(2)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _until(condition: Callable, limit := 180) -> void:
	for i in limit:
		if condition.call():
			return
		await physics_frame
	_check("시간 초과 대기", false)


func _check(label: String, condition: bool) -> void:
	if not condition:
		_ok = false
		print("[SwapTest] 실패: %s" % label)
