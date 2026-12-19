extends SceneTree

## AO 3연타 자가검사 (실제 아레나, 실제 입력): 1 → 2 → 3타가 진짜 콤보 + 3타 띄움, 헛친 1타는 안 이어짐,
## 3타 → ARC → STYLE(AB) → LX / 3타 → BZ (맞힌 뒤·선입력·늦은 입력) 동안 보스가 경직에서 못 벗어남, 3타 → 대시 → 1타 무한 반복은 안 됨.
## 가운데와 구석(벽) 모두, 첫 타는 가까이·사거리 끝 모두. RIT·보스 자동 반응은 끈다 (무작위 제거).
## 실행: godot --path . --headless -s res://combat/ao_test.gd

var _player: Fighter
var _boss: Fighter
var _level: Node2D
var _ok := true
## 첫 타가 맞은 뒤 보스가 한 번이라도 경직에서 풀렸는가.
var _freed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var ao3: Attack
	# 1. 헛친 1타는 2타로 안 이어짐
	await _setup(300.0, 900.0)
	await _tap(&"player_attack")
	await _until(func() -> bool: return _player.attack and _player.attack.phase == Attack.Phase.RECOVERY)
	await _tap(&"player_attack")
	_check("헛친 AO 중 O → 2타 아님", _player.attack == _player.o_a)

	# [이름, 플라인 x, 보스 x]: 붙어서 / 1타 사거리 끝 / 보스가 벽에 붙음
	for spot in [["가까이", 400.0, 460.0], ["사거리 끝", 400.0, 570.0], ["벽", 1130.0, 1230.0]]:
		# 2. ARC → STYLE → LX. late = 전환할 수 있게 된 뒤 STYLE을 늦게 누른 프레임
		for late in [0, 10]:
			if await _launch(spot):
				await _tap(&"player_counter")
				await _until(func() -> bool: return _player.state == Fighter.State.ARC, 30)
				await _until(func() -> bool: return _player.can_leave_arc(), 40)
				await _frames(late)
				await _tap(&"player_style")
				await _until(func() -> bool: return _player.attack == _player.style_ab, 10)
				Input.action_press(&"player_command_up")
				await _tap(&"player_skill")
				Input.action_release(&"player_command_up")
				var lx: Attack = _player.skill_up_b
				await _until(func() -> bool: return lx.landed, 90)
				print("[AOTest] %s ARC(+%d) → AB → LX: 적중 %s, 남은 경직 %d" % [spot[0], late, lx.landed, _left])
				_check("%s: 3타 → ARC(+%d) → STYLE → LX 연결" % [spot[0], late], lx.landed and not _freed)

		# 3. BZ: 맞힌 직후 / 3타 선딜에 미리 / 후딜 중 늦게
		for when in ["직후", "선입력", "늦게"]:
			if await _launch(spot, &"player_skill" if when == "선입력" else &""):
				if when == "늦게":
					await _until(func() -> bool: return _player.hitstop == 0, 30)
					await _frames(15)
				if when != "선입력":
					await _tap(&"player_skill")
				var bz: Attack = _player.skill_neutral_a
				await _until(func() -> bool: return bz.landed, 90)
				print("[AOTest] %s BZ %s: 적중 %s, 남은 경직 %d" % [spot[0], when, bz.landed, _left])
				_check("%s: 3타 → BZ (%s) 연결" % [spot[0], when], bz.landed and not _freed)

		# 4. 3타가 맞기 전에 더 누른 O는 곧 버려짐 (후딜이 끝난 뒤 1타가 혼자 나가지 않게)
		if await _launch(spot, &"player_attack"):
			ao3 = _player.o_a.chain_next.chain_next
			await _until(func() -> bool: return _player.attack != ao3, 120)
			await _frames(3)
			_check("%s: 3타 중 더 누른 O → 뒤늦은 1타 없음" % spot[0], _player.attack == null)

		# 5. 3타 뒤 캔슬 없이 대시 → 1타는 보스가 풀린 뒤에야 닿음 (무한 콤보 아님)
		if await _launch(spot):
			ao3 = _player.o_a.chain_next.chain_next
			await _until(func() -> bool: return _player.attack != ao3, 120)
			var relanded := false
			for i in 60:
				if _freed:
					break
				if _player.state == Fighter.State.FREE:
					if absf(_boss.position.x - _player.position.x) > 180.0:
						_player.start_dash(1)
					else:
						_player.start_attack(_player.o_a)
				relanded = relanded or (_player.attack == _player.o_a and _player.o_a.landed)
				await _frames(1)
			_check("%s: 3타 → 다시 1타는 콤보 아님" % spot[0], not relanded)

	_level.queue_free()
	print("[AOTest] OK" if _ok else "[AOTest] FAIL")
	quit(0 if _ok else 1)


## O 연타로 3타까지 맞힌다. early = 3타 선딜에 미리 누를 액션. 실패하면 false.
func _launch(spot: Array, early := &"") -> bool:
	await _setup(spot[1], spot[2])
	var ao: Attack = _player.o_a
	await _tap(&"player_attack")
	await _until(func() -> bool: return ao.landed, 30)
	_freed = false
	for next: Attack in [ao.chain_next, ao.chain_next.chain_next]:
		await _until(func() -> bool: return _player.hitstop == 0, 30)
		await _tap(&"player_attack")
		await _until(func() -> bool: return _player.attack == next, 20)
		if early and next.chain_next == null:
			await _tap(early)
		await _until(func() -> bool: return next.landed, 30)
		_check("%s: %s 적중, 보스 안 풀림" % [spot[0], next.name], next.landed and not _freed)
		if not next.landed:
			return false
	await _until(func() -> bool: return _boss.hitstop > 0 or not _boss.is_on_floor(), 10)
	_check("%s: 3타는 띄움 (%.0f)" % [spot[0], _boss.velocity.y], _boss.velocity.y < 0.0)
	return true


var _left := 0


func _physics_process(_delta: float) -> bool:
	if is_instance_valid(_boss):
		if _boss.state == Fighter.State.FREE:
			_freed = true
		if _boss.hitstop == 0 and _boss.state == Fighter.State.HITSTUN:
			_left = _boss.hitstun
	return false


func _setup(player_x: float, boss_x: float) -> void:
	if _level:
		_level.queue_free()
		await _frames(2)
	_level = load("res://levels/arena/arena.tscn").instantiate()
	root.add_child(_level)
	_player = _level.get_node(^"Actors/Player")
	_boss = _level.get_node(^"Actors/Boss")
	_player.rit_attack = null
	_boss.rit_attack = null
	_boss.test_behavior.recounter_chance = 0.0
	_boss.test_behavior.mode = 0  # 테스트 행동 명시 (보스 기본은 AI)
	_player.style = 0
	_player.position = Vector2(player_x, 638)
	_boss.position = Vector2(boss_x, 638)
	_player.set_facing(1)
	_boss.set_facing(-1)
	await _frames(4)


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


func _check(label: String, condition: bool) -> void:
	if not condition:
		_ok = false
		print("[AOTest] 실패: %s" % label)
