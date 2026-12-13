extends SceneTree

## 방어·자세(STEP 2B) 자가검사: 뒤로 가드 방향·조건, 피격 / 가드의 HP·자세 결과, 자세 회복,
## SBS 진입·유지·종료, SBS 중 행동 제한과 추가 피격, 플라인·보스 공통 규칙, 프레임 진행·슬로모, 보스 TRAINING(첫 타 후 가드).
## 실행: godot --path . --headless -s res://combat/defense_test.gd

var _player: Fighter
var _boss: Fighter
var _o: Attack
var _bo: Attack
var _behavior: Node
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
	_o = _boss.get_node("Combat/O")
	_bo = _player.get_node("Combat/BO")
	_behavior = _boss.get_node("TestBehavior")
	var hit: HitboxComponent = _o.hitbox

	# 1. 올바른 방향(보스 반대쪽) 지상 가드: 칩 피해, 가드 자세 피해, 가드 경직
	var r := await _boss_attack_on_player(470.0, 520.0, "player_move_left")
	_check("뒤로 가드 성공", r.state == Fighter.State.GUARDSTUN and r.guarded)
	_check("가드: HP -%d (%d)" % [hit.guard_damage, r.hp_loss], r.hp_loss == hit.guard_damage)
	_check("가드: 자세 +%.0f (%.0f)" % [hit.guard_posture_damage, r.posture], is_equal_approx(r.posture, hit.guard_posture_damage))

	# 2. 잘못된 방향 / 중립 → 피격
	r = await _boss_attack_on_player(400.0, 520.0, "player_move_right")
	_check("보스 쪽으로 누르면 피격", r.state == Fighter.State.HITSTUN and not r.guarded)
	_check("피격: HP -%d, 자세 +%.0f" % [hit.damage, hit.posture_damage], r.hp_loss == hit.damage and is_equal_approx(r.posture, hit.posture_damage))
	r = await _boss_attack_on_player(400.0, 520.0, "")
	_check("중립이면 피격", r.state == Fighter.State.HITSTUN)

	# 3. 보스가 반대편에 있으면 가드 방향도 반대
	r = await _boss_attack_on_player(330.0, 280.0, "player_move_right")
	_check("보스가 왼쪽 → 오른쪽 누르면 가드", r.guarded)
	r = await _boss_attack_on_player(400.0, 280.0, "player_move_left")
	_check("보스가 왼쪽 → 왼쪽 누르면 피격", not r.guarded and r.state == Fighter.State.HITSTUN)

	# 4. 공중 / 공격 중에는 가드 불가. 뒤로는 달리지 않으므로(걷기) 두 번 눌러도 가드
	r = await _boss_attack_on_player(470.0, 520.0, "player_move_left", "jump")
	_check("공중에서 뒤를 눌러도 피격 (공중: %s)" % r.airborne, r.airborne and not r.guarded)
	r = await _boss_attack_on_player(440.0, 520.0, "player_move_left", "run")
	_check("뒤로 두 번 눌러도 걷기 → 가드 (달리기: %s)" % r.running, not r.running and r.guarded)
	r = await _boss_attack_on_player(470.0, 520.0, "player_move_left", "attack")
	_check("공격 중엔 뒤를 눌러도 피격", not r.guarded and r.state == Fighter.State.HITSTUN)

	# 5. 경직 중엔 가드 불가, 가드 경직 중엔 계속 가드
	var extra := _extra_hitbox()
	r = await _boss_attack_on_player(400.0, 520.0, "")
	Input.action_press("player_move_left")
	await _frames(2)
	_check("경직 중 추가 타격은 뒤를 눌러도 피격", _player.hurtbox.receive_hit(extra) == HurtboxComponent.Result.HIT)
	await _until(func() -> bool: return _player.state == Fighter.State.FREE)
	r = await _boss_attack_on_player(470.0, 520.0, "player_move_left", "", true)
	_check("가드 경직 중 추가 타격도 가드", _player.hurtbox.receive_hit(extra) == HurtboxComponent.Result.GUARDED)
	Input.action_release("player_move_left")
	await _until(func() -> bool: return _player.state == Fighter.State.FREE)

	# 5b. 가드 경직 중 COUNTER → ARC (막고 받아치기)
	r = await _boss_attack_on_player(470.0, 520.0, "player_move_left", "", true)
	await _tap("player_counter")
	await _until(func() -> bool: return _player.state != Fighter.State.GUARDSTUN, 30)  # 히트스톱 중 누른 입력은 히트스톱이 끝나야 나감
	_check("가드 경직 중 COUNTER → ARC (%s)" % Fighter.State.keys()[_player.state], r.guarded and _player.state == Fighter.State.ARC)

	# 5c. ARC 전환 구간에 뒤를 새로 누르면 ARC 끝 → 뒤로 걷기·가드. ARC 전부터 누르던 뒤로는 안 풀림
	await _until(func() -> bool: return _player.can_leave_arc(), 30)
	await _frames(2)
	_check("ARC 전부터 누르던 뒤로는 ARC 유지 (%s)" % Fighter.State.keys()[_player.state], _player.state == Fighter.State.ARC)
	Input.action_release("player_move_left")
	await _frames(1)
	Input.action_press("player_move_left")
	var arc_x := _player.position.x
	await _frames(3)
	_check("ARC 전환 구간에 뒤를 새로 누르면 → 뒤로 걷기 (%s)" % Fighter.State.keys()[_player.state],
		_player.state == Fighter.State.FREE and _player.position.x < arc_x and _player.can_guard_from(_boss.global_position.x))
	Input.action_release("player_move_left")
	await _until(func() -> bool: return _player.state == Fighter.State.FREE and _boss.state == Fighter.State.FREE, 300)

	# 6. 자세 게이지: 회복 지연 뒤 서서히 감소, 0 아래로 안 내려감
	var p: PostureComponent = _boss.posture
	p.reset()
	p.add(50.0)
	await _frames(p.recovery_delay - 5)
	_check("회복 지연 동안은 그대로 (%.1f)" % p.posture, is_equal_approx(p.posture, 50.0))
	await _frames(25)
	_check("지연 뒤 서서히 회복 (%.1f)" % p.posture, p.posture < 50.0 and p.posture > 30.0)
	await _frames(200)
	_check("0 아래로 안 내려감", p.posture == 0.0)

	# 7. 보스 GUARD 모드 → 가드로 자세가 꽉 차면 SBS (가드도 자세 격파는 못 막는다)
	_behavior.mode = _behavior.Mode.GUARD
	_place(400.0, 480.0)
	_boss.health.hp = _boss.health.max_hp
	await _frames(5)
	p.reset()
	p.add(p.max_posture - _bo.hitbox.guard_posture_damage + 1.0)
	var boss_hp := _boss.health.hp
	await _tap("player_attack")
	await _until(func() -> bool: return _boss.state == Fighter.State.SBS)
	_check("보스 가드 → 자세 격파 → SBS", _boss.state == Fighter.State.SBS and _boss.last_guarded and _boss.health.hp == boss_hp - _bo.hitbox.guard_damage)
	_check("SBS 동안 자세 잠김 (%.0f)" % p.posture, p.locked and p.posture == p.max_posture)

	# 8. SBS 중 행동 불가, 추가 피격은 피해만 (SBS 시간 유지)
	await _frames(_bo.hitbox.hitstop + 2)
	_behavior.request_attack()
	await _frames(3)
	_check("SBS 중 공격 요청 거절", _boss.state == Fighter.State.SBS and "거절" in _boss.last_event)
	await _until(func() -> bool: return _player.state == Fighter.State.FREE)
	var left_before: int = _boss.sbs_left
	boss_hp = _boss.health.hp
	await _tap("player_attack")
	await _until(func() -> bool: return _boss.health.hp < boss_hp)
	var spent := left_before - _boss.sbs_left
	_check("SBS 중 피격: 피해만, 상태 유지", _boss.state == Fighter.State.SBS and _boss.health.hp == boss_hp - _bo.hitbox.damage)
	_check("SBS 시간이 늘거나 리셋되지 않음 (%d → %d)" % [left_before, _boss.sbs_left], spent > 0 and _boss.sbs_left < left_before)

	# 9. 프레임 진행·슬로모 중에도 SBS는 물리 틱 단위로 줄어든다 (히트스톱이 끝난 뒤부터 잰다)
	await _until(func() -> bool: return _boss.hitstop == 0)
	_key(KEY_F4)
	await _process_frames(3)
	var frozen: int = _boss.sbs_left
	await _process_frames(5)
	_check("프레임 진행 모드: 정지", _boss.sbs_left == frozen)
	for i in 3:
		_key(KEY_F5)
		await _frames(2)
	_check("F5 세 번 = SBS 3프레임 (%d → %d)" % [frozen, _boss.sbs_left], frozen - _boss.sbs_left == 3)
	_key(KEY_F4)
	_key(KEY_F3)
	await _frames(1)
	var slow_start: int = _boss.sbs_left
	await _frames(10)
	_check("슬로모에서도 틱당 1 (%d → %d)" % [slow_start, _boss.sbs_left], slow_start - _boss.sbs_left == 10)
	_key(KEY_F3)

	# 10. SBS 종료 → FREE, 자세 0
	await _until(func() -> bool: return _boss.state != Fighter.State.SBS, 300)
	_check("SBS 끝 → FREE, 자세 0", _boss.state == Fighter.State.FREE and p.posture == 0.0 and not p.locked)
	_behavior.mode = _behavior.Mode.PASSIVE

	# 11. 플라인도 같은 규칙: 맞아서 자세 격파 → SBS, 입력 무시
	_player.posture.reset()
	_player.posture.add(_player.posture.max_posture - hit.posture_damage + 1.0)
	r = await _boss_attack_on_player(400.0, 520.0, "")
	_check("플라인 자세 격파 → SBS", _player.state == Fighter.State.SBS)
	await _tap("player_attack")
	await _tap("player_dash")
	_check("SBS 중 공격·대시 입력 무시", _player.state == Fighter.State.SBS and _player.attack == null)
	await _until(func() -> bool: return _player.state == Fighter.State.FREE, 300)
	_check("플라인 SBS 끝 → 조작 복귀, 자세 0", _player.state == Fighter.State.FREE and _player.posture.posture == 0.0)

	# 12. 보스 TRAINING(첫 타 후 가드): 첫 타 피격 → 경직 풀림 → 다음 타 가드 → 조용히 training_reset 지나면 다시 피격
	_behavior.mode = _behavior.Mode.TRAINING
	_boss.posture.reset()
	await _until(func() -> bool: return _player.state == Fighter.State.FREE and _boss.state == Fighter.State.FREE, 300)
	_place(400.0, 480.0)
	await _frames(3)
	await _tap("player_attack")
	await _until(func() -> bool: return _boss.state == Fighter.State.HITSTUN, 60)
	_check("TRAINING 첫 타는 노가드 (%s)" % _behavior.mode_name(), _boss.state == Fighter.State.HITSTUN and not _boss.last_guarded)
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE and _player.state == Fighter.State.FREE, 300)
	await _frames(2)
	_check("경직 풀림 → 가드 (%s)" % _behavior.mode_name(), "가드" in _behavior.mode_name() and not "노가드" in _behavior.mode_name())
	_place(400.0, 480.0)
	await _tap("player_attack")
	await _until(func() -> bool: return _boss.state == Fighter.State.GUARDSTUN or _boss.state == Fighter.State.HITSTUN, 60)
	_check("다음 타는 가드", _boss.state == Fighter.State.GUARDSTUN)
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE and _player.state == Fighter.State.FREE, 300)
	await _frames(_behavior.training_reset + 2)
	_check("조용히 %df → 노가드 (%s)" % [_behavior.training_reset, _behavior.mode_name()], "노가드" in _behavior.mode_name())
	_place(400.0, 480.0)
	await _tap("player_attack")
	await _until(func() -> bool: return _boss.state == Fighter.State.GUARDSTUN or _boss.state == Fighter.State.HITSTUN, 60)
	_check("초기화 뒤 첫 타는 다시 피격", _boss.state == Fighter.State.HITSTUN)
	_behavior.mode = _behavior.Mode.PASSIVE

	extra.queue_free()
	print("[DefenseTest] OK" if _ok else "[DefenseTest] FAIL")
	quit(0 if _ok else 1)


## 보스 공격 1회를 플라인에게 맞히고(또는 막게 하고) 결과를 돌려준다.
## hold: 누르고 있을 방향 액션("" = 중립). extra: "jump" / "run" / "attack" — 판정 직전에 할 행동.
## keep_holding: true면 결과를 확인한 뒤에도 hold를 떼지 않는다.
func _boss_attack_on_player(player_x: float, boss_x: float, hold: String, extra := "", keep_holding := false) -> Dictionary:
	await _until(func() -> bool: return _player.state == Fighter.State.FREE and _boss.state == Fighter.State.FREE, 300)
	_place(player_x, boss_x)
	_player.health.hp = _player.health.max_hp
	if _player.posture.posture < _player.posture.max_posture - 40.0:
		_player.posture.reset()
	await _frames(3)
	var hp := _player.health.hp
	var posture_before := _player.posture.posture
	_behavior.request_attack()
	match extra:
		"jump":
			await _until(func() -> bool: return _o.frame >= _o.startup - 6)
			await _tap("player_jump")
		"run":
			await _until(func() -> bool: return _o.frame >= _o.startup - 7)
			await _tap(hold)
			await _tap(hold)
		"attack":
			await _until(func() -> bool: return _o.frame >= _o.startup - 3)
			_player.set_facing(-1 if boss_x > player_x else 1)
			await _tap("player_attack")
	var running := false
	if hold != "":
		Input.action_press(hold)
	for i in 60:
		running = running or _player.is_running()
		if _player.health.hp != hp or _player.last_guarded and _player.state == Fighter.State.GUARDSTUN:
			break
		await _frames(1)
	var result := {
		"state": _player.state,
		"guarded": _player.last_guarded and _player.health.hp == hp - _o.hitbox.guard_damage,
		"hp_loss": hp - _player.health.hp,
		"posture": _player.posture.posture - posture_before,
		"airborne": not _player.is_on_floor(),
		"running": running,
	}
	if hold != "" and not keep_holding:
		Input.action_release(hold)
	return result


func _extra_hitbox() -> HitboxComponent:
	var extra: HitboxComponent = _o.hitbox.duplicate()
	extra.source = _boss
	root.add_child(extra)
	return extra


func _place(player_x: float, boss_x: float) -> void:
	_player.position = Vector2(player_x, 638)
	_boss.position = Vector2(boss_x, 638)
	_player.velocity = Vector2.ZERO
	_boss.velocity = Vector2.ZERO
	_player.set_facing(1 if boss_x > player_x else -1)
	_boss.set_facing(-1 if boss_x > player_x else 1)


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


func _process_frames(count: int) -> void:
	for i in count:
		await process_frame


func _until(condition: Callable, limit := 180) -> void:
	for i in limit:
		if condition.call():
			return
		await physics_frame


func _check(label: String, condition: bool) -> void:
	if not condition:
		_ok = false
		print("[DefenseTest] 실패: %s" % label)
