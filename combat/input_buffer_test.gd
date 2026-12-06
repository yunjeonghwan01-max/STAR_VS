extends SceneTree

## 선입력(PlayableFighter) 자가검사: 히트스톱 동안 버퍼가 줄지 않음(공격·점프·대시·COUNTER), 행동 불가 중 누른
## 점프·대시가 풀리는 순간 실행, 대시 방향은 누른 순간 기준, 유효 시간이 지나면 버림, 나중 입력이 실행되면 묵은 입력은 버림,
## 맞힌 공격 → 선입력 O로 연타 캔슬. 보스(같은 PlayableFighter)도 사람 조작이면 같은 규칙.
## 실행: godot --path . --headless -s res://combat/input_buffer_test.gd

var _player: PlayableFighter
var _boss: PlayableFighter
var _level: Node2D
var _ok := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 1. 맞는 중(히트스톱) 누른 입력은 히트스톱 동안 줄지 않는다
	await _setup(480.0)
	_boss.start_attack(_boss.o)
	await _until(func() -> bool: return _player.state == Fighter.State.HITSTUN and _player.hitstop > 3)
	Input.action_press(&"player_jump")
	Input.action_press(&"player_dash")
	Input.action_press(&"player_attack")
	Input.action_press(&"player_counter")
	await _frames(1)
	Input.action_release(&"player_jump")
	Input.action_release(&"player_dash")
	Input.action_release(&"player_attack")
	Input.action_release(&"player_counter")
	await _frames(2)
	var full := _player.input_buffer_frames
	_check("히트스톱 동안 점프·대시·공격·COUNTER 버퍼 그대로 (%d %d %d %d / %d)" % [_player._jump_buffer, _player._dash_buffer, _player._attack_buffer, _player._counter_buffer, full],
		_player.hitstop > 0 and _player._jump_buffer == full and _player._dash_buffer == full and _player._attack_buffer == full and _player._counter_buffer == full)
	# 경직이 버퍼보다 길면 풀릴 때쯤엔 이미 버려짐 (유효 시간)
	await _until(func() -> bool: return _player.state == Fighter.State.FREE)
	await _frames(2)
	_check("유효 시간이 지난 점프는 안 나감", _player.is_on_floor() and _player.state == Fighter.State.FREE)

	# 2. 경직이 풀리기 직전에 누른 점프 → 풀리는 순간 점프
	await _setup(480.0)
	_boss.start_attack(_boss.o)
	await _until(func() -> bool: return _player.state == Fighter.State.HITSTUN and _player.hitstop == 0 and _player.hitstun <= 3)
	await _tap(&"player_jump")
	await _until(func() -> bool: return not _player.is_on_floor(), 10)
	_check("경직 끝 직전 점프 → 풀리자마자 점프", not _player.is_on_floor())

	# 3. 공격 후딜 끝 직전에 ←+대시를 누르고 바로 ← 를 놓아도 ← 로 대시 (방향은 누른 순간 기준)
	await _setup(1200.0)
	var bo: Attack = _player.o_b
	var total := await _attack_length(bo)
	await _frames(2)
	_player.start_attack(bo)
	await _frames(total - 5)
	Input.action_press(&"player_move_left")
	Input.action_press(&"player_dash")
	# 가상 입력은 다음 물리 틱에 읽힌다 — 버퍼에 들어간 걸 본 뒤(아직 후딜) ← 를 놓는다
	await _until(func() -> bool: return _player._dash_buffer > 0, 5)
	var still_attacking := _player.state == Fighter.State.ATTACK
	Input.action_release(&"player_move_left")
	Input.action_release(&"player_dash")
	_check("대시 선입력이 후딜 중에 들어감", still_attacking)
	await _until(func() -> bool: return _player.state == Fighter.State.DASH, 10)
	_check("후딜 중 선입력 대시 → 누른 순간 방향(←) (속도 %.0f, 바라봄 %d)" % [_player.velocity.x, _player.facing], _player.state == Fighter.State.DASH and _player.velocity.x < 0.0)

	# 4. 맞힌 BO의 히트스톱 중 점프 → O: O(나중)가 연타 캔슬로 나가면 묵은 점프는 버림
	await _setup(470.0)
	_player.start_attack(_player.o_b)
	await _until(func() -> bool: return _player.o_b.landed and _player.hitstop > 2)
	await _tap(&"player_jump")
	await _tap(&"player_attack")
	await _until(func() -> bool: return _player.attack != null and _player.attack.name == "BO2", 30)
	_check("선입력 O → 연타 캔슬 BO2", _player.attack != null and _player.attack.name == "BO2")
	_check("나중 입력이 나가면 묵은 점프는 버림", _player._jump_buffer == 0)
	await _until(func() -> bool: return _player.state == Fighter.State.FREE)
	await _frames(2)
	_check("연타가 끝난 뒤 점프 안 나감", _player.is_on_floor())

	# 5. 연타(같은 키 여러 번)는 한 칸 — 쌓여서 여러 번 나가지 않는다 (헛친 BO 후딜 중 O 3번)
	await _setup(1200.0)
	_player.start_attack(_player.o_b)
	await _until(func() -> bool: return _player.attack and _player.attack.phase == Attack.Phase.RECOVERY)
	for i in 3:
		await _tap(&"player_attack")
	var starts := 0
	var was_attacking := true
	for i in 120:
		var attacking := _player.state == Fighter.State.ATTACK
		if attacking and not was_attacking:
			starts += 1
		was_attacking = attacking
		await _frames(1)
	_check("후딜 중 O 3번 → 끝난 뒤 많아야 한 번 (%d번)" % starts, starts <= 1)

	# 6. 보스도 같은 시스템 (사람 조작): 경직 끝 직전 점프 → 점프
	PlayableFighter.toggle_swap(self)
	await _setup(520.0)
	_player.start_attack(_player.o_b)
	await _until(func() -> bool: return _boss.state == Fighter.State.HITSTUN and _boss.hitstop == 0 and _boss.hitstun <= 3)
	await _tap(&"player_jump")
	await _until(func() -> bool: return not _boss.is_on_floor(), 10)
	_check("보스(사람 조작)도 선입력 점프", not _boss.is_on_floor())
	PlayableFighter.toggle_swap(self)

	print("[InputBufferTest] OK" if _ok else "[InputBufferTest] FAIL")
	quit(0 if _ok else 1)


## 헛친 공격이 끝날 때까지 걸리는 틱 수.
func _attack_length(attack: Attack) -> int:
	_player.start_attack(attack)
	var count := 0
	while _player.state != Fighter.State.FREE and count < 300:
		await physics_frame
		count += 1
	return count


func _setup(boss_x: float) -> void:
	if _level:
		_level.queue_free()
		await _frames(2)
	_level = Node2D.new()
	var floor_body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(4000, 40)
	shape.shape = rect
	floor_body.position = Vector2(0, 660)
	floor_body.add_child(shape)
	_level.add_child(floor_body)
	_player = load("res://actors/player/player.tscn").instantiate()
	_boss = load("res://actors/enemies/boss/boss.tscn").instantiate()
	_level.add_child(_player)
	_level.add_child(_boss)
	root.add_child(_level)
	for fighter: PlayableFighter in [_player, _boss]:
		fighter.rit_attack = null
		fighter.test_behavior.mode = 0
		fighter.test_behavior.recounter_chance = 0.0
	_boss.get_node(^"Combat/O").chain_next = null
	_player.position = Vector2(400, 638)
	_boss.position = Vector2(boss_x, 638)
	_player.set_facing(1)
	_boss.set_facing(-1)
	await _frames(4)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _frames(1)
	Input.action_release(action)
	await _frames(1)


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
		print("[InputBufferTest] 실패: %s" % label)
	else:
		print("[InputBufferTest] OK: %s" % label)
