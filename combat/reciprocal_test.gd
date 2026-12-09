extends SceneTree

## 양방향 전투(STEP 2A) 자가검사: 보스 → 플라인 적중, 공격·대시·공중 중 피격, 복귀, 자기 공격 무시,
## 보스 테스트 행동(PASSIVE / REPEAT / APPROACH), 툴킷 F6(… TRAINING → AI → PASSIVE)·F7(프레임 진행 포함). 동시 타격은 관찰만 출력한다.
## 실행: godot --path . --headless -s res://combat/reciprocal_test.gd

var _player: Fighter
var _boss: Fighter
var _ok := true


func _initialize() -> void:
	var level := Node2D.new()
	var floor_body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(4000, 40)
	shape.shape = rect
	floor_body.position = Vector2(0, 660)
	floor_body.add_child(shape)
	level.add_child(floor_body)
	_player = load("res://actors/player/player.tscn").instantiate()
	_boss = load("res://actors/enemies/boss/boss.tscn").instantiate()
	level.add_child(_player)
	level.add_child(_boss)
	root.add_child(level)
	# RIT 신호는 무작위 — 이 테스트는 RIT 이전 규칙만 본다 (RIT는 counter_test)
	_player.rit_attack = null
	_boss.rit_attack = null
	# 보스 O 연타(STEP 3)도 끈다 — 이 테스트는 O 한 방 기준
	_boss.get_node("Combat/O").chain_next = null
	root.add_child(load("res://toolkit/toolkit.tscn").instantiate())
	_run.call_deferred()


func _run() -> void:
	_boss.test_behavior.mode = 0  # 테스트 행동 명시 (보스 기본은 AI — tuning이 트리에 들어갈 때 덮어쓰므로 여기서)
	for f: Fighter in [_player, _boss]:
		f.set_tempo(Vector4.ONE)  # 프레임 수를 세는 검사: 템포 배율 1.0 기준 (실제 배율은 tuning 파일, 검사는 tempo_test)
	var o: Attack = _boss.get_node("Combat/O")
	var bo: Attack = _player.get_node("Combat/BO")
	var behavior: Node = _boss.get_node("TestBehavior")
	_place(400.0, 520.0)
	await _frames(10)

	# 1. 보스 → 플라인: 선딜 뒤 1회 적중, 경직, 보스 반대쪽으로 넉백, 히트스톱 동안 양쪽 정지, 자기 공격 무시
	var hp: int = _player.health.hp
	var boss_hp: int = _boss.health.hp
	behavior.request_attack()
	var hit_frame := -1
	var frozen := true
	for f in 80:
		await _frames(1)
		if hit_frame < 0 and _player.health.hp != hp:
			hit_frame = o.frame
			_check("플라인 경직 진입", _player.state == Fighter.State.HITSTUN)
			var px := _player.position.x
			var bx := _boss.position.x
			await _frames(o.hitbox.hitstop - 1)
			frozen = is_equal_approx(px, _player.position.x) and is_equal_approx(bx, _boss.position.x)
	_check("보스 공격은 선딜(%d) 뒤에 맞음 (보스 %d프레임째)" % [o.startup, hit_frame], hit_frame > o.startup)
	_check("한 번만 맞음 (HP %d → %d)" % [hp, _player.health.hp], _player.health.hp == hp - o.hitbox.damage)
	_check("히트스톱 동안 양쪽 정지", frozen)
	_check("플라인이 왼쪽(보스 반대)으로 밀림", _player.position.x < 400.0)
	_check("보스는 자기 공격에 안 맞음", _boss.health.hp == boss_hp)
	await _until_free()
	Input.action_press("player_move_right")
	await _frames(2)
	_check("경직 뒤 조작 복귀", is_equal_approx(_player.velocity.x, _player.move_speed))
	Input.action_release("player_move_right")

	# 2. 플라인 → 보스 (양방향)
	_place(400.0, 480.0)
	await _frames(5)
	boss_hp = _boss.health.hp
	await _tap("player_attack")
	await _frames(bo.startup + bo.hitbox.hitstop + 3)
	_check("플라인 → 보스 적중", _boss.health.hp == boss_hp - bo.hitbox.damage and _boss.state == Fighter.State.HITSTUN)
	await _until_free()

	# 3. 공격 중 피격 → 공격 중단, 판정 즉시 꺼짐 (플라인은 반대쪽을 보고 헛치는 중)
	_place(400.0, 520.0)
	await _frames(5)
	behavior.request_attack()
	await _until(func() -> bool: return o.frame >= o.startup - 3)
	_player.set_facing(-1)
	await _tap("player_attack")
	await _until(func() -> bool: return _player.state == Fighter.State.HITSTUN)
	_check("공격 중 피격 → 경직, 공격 끊김", _player.state == Fighter.State.HITSTUN and _player.attack == null and bo.phase == Attack.Phase.NONE and not bo.hitbox.active)
	await _until_free()

	# 4. 대시 중 피격 → 대시 끊김
	_place(330.0, 520.0)
	await _frames(_player.dash_cooldown + 5)
	behavior.request_attack()
	await _until(func() -> bool: return o.frame >= o.startup - 4)
	await _tap("player_dash")
	var dashed := _player.state == Fighter.State.DASH
	await _until(func() -> bool: return _player.state == Fighter.State.HITSTUN)
	_check("대시 중 피격 → 경직, 대시 끊김 (대시 중이었음: %s)" % dashed, dashed and _player.state == Fighter.State.HITSTUN and _player.dash_left == 0)
	await _until_free()

	# 5. 공중 피격 → 낙하 → 착지 뒤 복귀
	_place(400.0, 520.0)
	await _frames(5)
	behavior.request_attack()
	await _until(func() -> bool: return o.frame >= o.startup - 6)
	await _tap("player_jump")
	await _until(func() -> bool: return _player.state == Fighter.State.HITSTUN)
	_check("공중 피격", _player.state == Fighter.State.HITSTUN and not _player.is_on_floor())
	await _until_free()
	await _frames(40)
	_check("착지 뒤 조작 복귀", _player.is_on_floor() and _player.state == Fighter.State.FREE)

	# 6. 툴킷 F6: PASSIVE → REPEAT (사거리 밖에서도 반복 공격)
	_player.health.hp = _player.health.max_hp
	_place(100.0, 900.0)
	await _frames(5)
	_key(KEY_F6)
	await _frames(2)
	_check("F6 → REPEAT", behavior.mode_name() == "REPEAT")
	var attacks := await _count_boss_attacks(200)
	_check("REPEAT: 멀어도 반복 공격 (%d회)" % attacks, attacks >= 2)

	# 7. F6: APPROACH (다가와서 사거리 안에서 공격)
	_key(KEY_F6)
	await _until_free_boss()
	var start_x := _boss.position.x
	hp = _player.health.hp
	await _frames(240)
	_check("F6 → APPROACH", behavior.mode_name() == "APPROACH")
	_check("APPROACH: 다가옴 (%.0f → %.0f)" % [start_x, _boss.position.x], _boss.position.x < start_x - 300.0)
	_check("APPROACH: 사거리 안에서 공격해 맞힘", _player.health.hp < hp)

	# 8. F6: GUARD → ARC → TRAINING → AI → PASSIVE (공격 안 함)
	_key(KEY_F6)
	await _frames(2)
	_check("F6 → GUARD", behavior.mode_name() == "GUARD")
	_key(KEY_F6)
	await _frames(2)
	_check("F6 → ARC", behavior.mode_name() == "ARC")
	_key(KEY_F6)
	await _frames(2)
	_check("F6 → TRAINING", behavior.mode_name().begins_with("TRAINING"))
	_key(KEY_F6)
	await _frames(2)
	_check("F6 → AI", behavior.mode_name().begins_with("AI"))
	_key(KEY_F6)
	await _until_free_boss()
	_player.health.hp = _player.health.max_hp
	attacks = await _count_boss_attacks(150)
	_check("F6 → PASSIVE, 공격 안 함", behavior.mode_name() == "PASSIVE" and attacks == 0)

	# 9. F7: 프레임 진행 모드에서 요청 → F5 한 틱 뒤 공격 시작
	await _until_free()
	_key(KEY_F4)
	await _frames(2)
	_key(KEY_F7)
	await _frames(3)
	_check("정지 중엔 아직 공격 안 함", _boss.state != Fighter.State.ATTACK)
	_key(KEY_F5)
	await _frames(3)
	_check("F5 한 틱 뒤 공격 시작", _boss.state == Fighter.State.ATTACK and o.frame == 1)
	_key(KEY_F4)
	await _until_free_boss()

	# 10. F7은 경직 중이면 거절 (강제 공격 아님)
	_place(400.0, 480.0)
	await _frames(5)
	await _tap("player_attack")
	await _until(func() -> bool: return _boss.state == Fighter.State.HITSTUN)
	_key(KEY_F7)
	await _until_free_boss()
	await _frames(3)
	_check("경직 중 요청은 거절 (%s)" % _boss.last_event, _boss.state == Fighter.State.FREE and "거절" in _boss.last_event)

	# 관찰: 동시 타격 (판정 규칙은 PRIORITY 단계). 플라인 판정 시작을 보스와 맞춰 본다.
	for offset in [-1, 0, 1]:
		_player.health.hp = _player.health.max_hp
		_place(400.0, 500.0)
		await _frames(30)
		hp = _player.health.hp
		boss_hp = _boss.health.hp
		behavior.request_attack()
		await _until(func() -> bool: return o.frame >= o.startup - bo.startup + offset - 1)
		await _tap("player_attack")
		await _frames(30)
		print("[ReciprocalTest] 관찰 동시 타격 offset %+d: 플라인 피격 %s, 보스 피격 %s" % [offset, _player.health.hp < hp, _boss.health.hp < boss_hp])
		await _until_free()
		await _until_free_boss()

	# 11. HP 0 → KO 표시, 이후 타격은 거부 (조용히 안 맞는 상태로 보이지 않게)
	await _until_free()
	_player.health.hp = 1
	_player.posture.reset()
	_place(400.0, 520.0)
	await _frames(3)
	behavior.request_attack()
	await _until(func() -> bool: return _player.health.is_dead())
	_check("HP 0 → KO 이벤트 (%s)" % _player.last_event, _player.health.is_dead() and "KO" in _player.last_event)
	await _until_free()
	await _frames(5)
	_check("KO 중엔 회색", _player.visual.modulate == Fighter.KO_TINT)

	print("[ReciprocalTest] OK" if _ok else "[ReciprocalTest] FAIL")
	quit(0 if _ok else 1)


func _place(player_x: float, boss_x: float) -> void:
	_player.position = Vector2(player_x, 638)
	_boss.position = Vector2(boss_x, 638)
	_player.velocity = Vector2.ZERO
	_boss.velocity = Vector2.ZERO
	_player.set_facing(1 if boss_x > player_x else -1)
	_boss.set_facing(-1 if boss_x > player_x else 1)


func _count_boss_attacks(frames: int) -> int:
	var count := 0
	var was := false
	for i in frames:
		await physics_frame
		var now := _boss.state == Fighter.State.ATTACK
		if now and not was:
			count += 1
		was = now
	return count


## 2프레임 누름 (테스트에서 누른 프레임에 바로 떼면 just_pressed가 잡히지 않는다).
func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)


func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _until(condition: Callable) -> void:
	for i in 180:
		if condition.call():
			return
		await physics_frame


func _until_free() -> void:
	await _until(func() -> bool: return _player.state == Fighter.State.FREE)


func _until_free_boss() -> void:
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE)


func _check(label: String, condition: bool) -> void:
	if not condition:
		_ok = false
		print("[ReciprocalTest] 실패: %s" % label)
