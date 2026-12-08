extends SceneTree

## DASH 자가검사: 방향, 거리·지속, 공중 대시(수평·횟수·착지 복구), 쿨타임, 벽, 공격 캔슬, 피격 중단, 밀어내기 관통.
## 실행: godot --path . --headless -s res://combat/dash_test.gd

var _player: Fighter
var _boss: Fighter
var _ok := true


func _initialize() -> void:
	var level := Node2D.new()
	level.add_child(_wall(Vector2(0, 660), Vector2(4000, 40)))  # 바닥 (윗면 y=640)
	level.add_child(_wall(Vector2(1500, 500), Vector2(40, 400)))  # 오른쪽 벽 (왼면 x=1480)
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
	var speed: float = _player.dash_speed
	var frames: int = _player.dash_frames
	_park_boss()
	_place(400.0)
	await _frames(20)

	# 1. 제자리 대시 = 바라보는 방향, 거리 = 속도 × 프레임
	_player.set_facing(-1)
	var x := _player.position.x
	await _tap("player_dash")
	_check("대시 상태", _player.state == Fighter.State.DASH)
	await _until_free()
	var moved := x - _player.position.x
	var expected := speed * frames / 60.0
	_check("제자리 대시는 바라보는 왼쪽으로 %.0f (기대 %.0f)" % [moved, expected], absf(moved - expected) < speed / 60.0 + 1.0)

	# 2. 쿨타임: 끝나자마자 다시 누르면 안 나감, 쿨타임 뒤엔 나감
	await _tap("player_dash")
	_check("쿨타임 중엔 대시 안 됨", _player.state != Fighter.State.DASH)
	await _frames(_player.dash_cooldown)
	await _tap("player_dash")
	_check("쿨타임 뒤엔 대시", _player.state == Fighter.State.DASH)
	await _until_free()

	# 3. 방향 입력 대시 + 방향 전환 불가
	await _frames(_player.dash_cooldown)
	Input.action_press("player_move_right")
	await _tap("player_dash")
	Input.action_release("player_move_right")
	Input.action_press("player_move_left")
	await _frames(3)
	_check("오른쪽 입력 대시, 도중 왼쪽 눌러도 오른쪽", _player.velocity.x > 0.0 and _player.state == Fighter.State.DASH)
	Input.action_release("player_move_left")
	await _until_free()

	# 4. 공중 대시: 수평 이동(높이 유지), 1회 제한, 착지 후 복구
	await _frames(_player.dash_cooldown)
	await _tap("player_jump")
	await _frames(8)
	await _tap("player_dash")
	var y := _player.position.y
	await _frames(frames - 3)
	_check("공중 대시는 수평 (높이 변화 %.1f)" % (_player.position.y - y), absf(_player.position.y - y) < 1.0)
	_check("공중 대시 1회 소모", _player.air_dashes_left == 0)
	await _until_free()
	await _frames(_player.dash_cooldown)
	await _tap("player_dash")
	_check("공중 대시는 착지 전 1회만", _player.is_on_floor() or _player.state != Fighter.State.DASH)
	await _until_landed()
	await _frames(_player.dash_cooldown)
	_check("착지하면 공중 대시 복구", _player.air_dashes_left == _player.air_dashes)

	# 5. 벽에 막히면 대시 즉시 종료
	_place(1440.0)
	_player.set_facing(1)
	await _frames(_player.dash_cooldown + 2)
	await _tap("player_dash")
	await _frames(3)
	_check("벽에 막히면 대시 끝 (벽 안 뚫음 x=%.0f)" % _player.position.x, _player.state != Fighter.State.DASH and _player.position.x < 1480.0)

	# 6. 대시 → 공격 캔슬
	_place(400.0)
	_player.set_facing(1)
	await _frames(_player.dash_cooldown + 5)
	await _tap("player_dash")
	await _frames(2)
	await _tap("player_attack")
	_check("대시를 공격으로 캔슬", _player.state == Fighter.State.ATTACK)
	await _until_free()
	_check("공격 뒤 조작 복귀", _player.state == Fighter.State.FREE)

	# 7. 대시 중 피격 → 대시 끝, 경직 (보스 대신 플레이어를 직접 때린다)
	await _frames(_player.dash_cooldown)
	await _tap("player_dash")
	var hitbox: HitboxComponent = _player.get_node("Combat/BO/Hitbox").duplicate()
	hitbox.hitstun = 15
	hitbox.hitstop = 3
	hitbox.knockback = Vector2(100, 0)
	hitbox.source = _boss
	root.add_child(hitbox)
	_player.hurtbox.receive_hit(hitbox)
	_check("피격하면 대시 끝 → 경직", _player.state == Fighter.State.HITSTUN and _player.dash_left == 0)
	_check("피격 후 쿨타임 시작", _player.dash_cooldown_left == _player.dash_cooldown)
	hitbox.queue_free()
	await _until_free()

	# 8. 보스에게 대시해도 뚫고 지나가지 않음 (밀어내기)
	_boss.position = Vector2(700, 640)
	_place(560.0)
	_player.set_facing(1)
	await _frames(_player.dash_cooldown + 5)
	for i in 3:
		await _tap("player_dash")
		await _until_free()
		await _frames(_player.dash_cooldown)
	_check("보스를 뚫지 않음 (플레이어 %.0f < 보스 %.0f)" % [_player.position.x, _boss.position.x], _player.position.x < _boss.position.x)

	print("[DashTest] OK" if _ok else "[DashTest] FAIL")
	quit(0 if _ok else 1)


func _wall(pos: Vector2, size: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.position = pos
	body.add_child(shape)
	return body


func _park_boss() -> void:
	_boss.position = Vector2(-2000, 640)


func _place(x: float) -> void:
	_player.position = Vector2(x, 638)
	_player.velocity = Vector2.ZERO


## 2프레임 누름 (테스트에서 누른 프레임에 바로 떼면 just_pressed가 잡히지 않는다).
func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _until_free() -> void:
	for i in 120:
		if _player.state == Fighter.State.FREE:
			return
		await physics_frame


func _until_landed() -> void:
	for i in 180:
		if _player.is_on_floor():
			return
		await physics_frame


func _check(label: String, condition: bool) -> void:
	if not condition:
		_ok = false
		print("[DashTest] 실패: %s" % label)
