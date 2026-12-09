extends SceneTree

## 전투 기반(STEP 1) 자가검사: 구간 판정, 1회 적중, 경직·넉백·히트스톱, 좌우 반전, 점프 공격, 버퍼, 밀어내기.
## 실행: godot --path . --headless -s res://combat/combat_test.gd

var _player: Fighter
var _boss: Fighter
var _ok := true


func _initialize() -> void:
	var level := Node2D.new()
	var floor_body := StaticBody2D.new()
	var floor_shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(4000, 40)
	floor_shape.shape = rect
	floor_body.position = Vector2(0, 660)
	floor_body.add_child(floor_shape)
	level.add_child(floor_body)
	_player = load("res://actors/player/player.tscn").instantiate()
	_boss = load("res://actors/enemies/boss/boss.tscn").instantiate()
	level.add_child(_player)
	level.add_child(_boss)
	root.add_child(level)
	# RIT 신호는 무작위 — 이 테스트는 RIT 이전 규칙만 본다 (RIT는 counter_test)
	_player.rit_attack = null
	_boss.rit_attack = null
	_run.call_deferred()


func _run() -> void:
	_boss.test_behavior.mode = 0  # 테스트 행동 명시 (보스 기본은 AI — tuning이 트리에 들어갈 때 덮어쓰므로 여기서)
	for f: Fighter in [_player, _boss]:
		f.set_tempo(Vector4.ONE)  # 프레임 수를 세는 검사: 템포 배율 1.0 기준 (실제 배율은 tuning 파일, 검사는 tempo_test)
	var bo: Attack = _player.get_node("Combat/BO")
	var hit: HitboxComponent = bo.hitbox
	_place(300.0, 380.0)
	await _frames(10)

	# 1. 구간, 1회 적중, 히트스톱, 넉백
	var hp: int = _boss.health.hp
	await _tap("player_attack")
	var hit_frame := -1
	var frozen_ok := true
	for f in range(1, 60):
		if _boss.health.hp != hp and hit_frame < 0:
			hit_frame = f
			var boss_x := _boss.position.x
			var player_x := _player.position.x
			await _frames(hit.hitstop - 1)
			frozen_ok = is_equal_approx(boss_x, _boss.position.x) and is_equal_approx(player_x, _player.position.x)
			f += hit.hitstop - 1
		await _frames(1)
	_check("선딜 동안은 안 맞음 (적중 %d프레임째)" % hit_frame, hit_frame > bo.startup)
	_check("한 번만 맞음", _boss.health.hp == hp - hit.damage)
	_check("히트스톱 동안 둘 다 정지", frozen_ok)
	_check("보스가 오른쪽(플레이어 반대)으로 밀림", _boss.position.x > 380.0)
	_check("공격 뒤 FREE로 복귀", _player.state == Fighter.State.FREE and _boss.state == Fighter.State.FREE)
	Input.action_press("player_move_right")
	await _frames(2)
	_check("공격 뒤 다시 걸을 수 있음", is_equal_approx(_player.velocity.x, _player.move_speed))
	Input.action_release("player_move_right")

	# 2. 헛친 공격: 판정이 active 프레임에만 켜짐
	_place(100.0, 900.0)
	await _frames(5)
	await _tap("player_attack")
	var active_count := 0
	while _player.state == Fighter.State.ATTACK:
		if hit.active:
			active_count += 1
		await _frames(1)
	_check("판정은 active %d프레임만 켜짐 (%d)" % [bo.active_frames, active_count], active_count == bo.active_frames)

	# 3. 왼쪽을 보고 공격
	_place(500.0, 420.0)
	await _frames(5)
	_player.set_facing(-1)
	hp = _boss.health.hp
	await _tap("player_attack")
	await _frames(bo.startup + hit.hitstop + 4)
	_check("왼쪽 공격도 맞음", _boss.health.hp == hp - hit.damage)
	_check("왼쪽으로 밀림", _boss.position.x < 420.0)
	await _until_free()

	# 4. 점프 공격 + 착지해도 공격 유지
	_place(100.0, 900.0)
	await _frames(5)
	await _tap("player_jump")
	await _frames(3)
	await _tap("player_attack")
	_check("공중에서 공격 시작", _player.state == Fighter.State.ATTACK and not _player.is_on_floor())
	await _until_free()

	# 5. 입력 버퍼: 후딜 끝나기 직전에 누른 공격이 이어서 나감
	await _tap("player_attack")
	await _frames(bo.total_frames() - 3)
	await _tap("player_attack")
	await _frames(4)
	_check("후딜 중 미리 누른 공격이 나감", _player.state == Fighter.State.ATTACK and bo.frame <= 3)
	await _until_free()

	# 6. 밀어내기: 겹쳐 놓으면 서로 밀려나 겹침이 풀림 (몸은 통과)
	_place(600.0, 610.0)
	await _frames(30)
	var gap := absf(_boss.position.x - _player.position.x)
	_check("밀어내기로 떨어짐 (거리 %.0f)" % gap, gap > 40.0)

	print("[CombatTest] OK" if _ok else "[CombatTest] FAIL")
	quit(0 if _ok else 1)


func _place(player_x: float, boss_x: float) -> void:
	_player.position = Vector2(player_x, 600)
	_boss.position = Vector2(boss_x, 600)
	_player.velocity = Vector2.ZERO
	_boss.velocity = Vector2.ZERO
	_player.set_facing(1 if boss_x > player_x else -1)


## 2프레임 누름. 테스트에서 누른 프레임에 바로 떼면 just_pressed가 잡히지 않는다 (실제 키 입력은 항상 더 길다).
func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _until_free() -> void:
	for i in 120:
		if _player.state == Fighter.State.FREE and _boss.state == Fighter.State.FREE:
			return
		await physics_frame


func _check(label: String, condition: bool) -> void:
	if not condition:
		_ok = false
		print("[CombatTest] 실패: %s" % label)
