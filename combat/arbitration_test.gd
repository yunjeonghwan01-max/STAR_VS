extends SceneTree

## 전투 판정(STEP 2C) 자가검사: 같은 틱의 동시 충돌(우선도 승패·상쇄), 씬 트리 순서 무관, 순차 타격과의 구분,
## 피해·자세 중복 없음, 슈퍼아머(버팀·관통·자세 격파), 가드 대 우선도, 공중 공격 충돌, 상쇄 히트스톱.
## 공격은 테스트가 Fighter.start_attack()으로 직접 시작해 판정 시작 틱을 정확히 맞춘다.
## 실행: godot --path . --headless -s res://combat/arbitration_test.gd

var _player: Fighter
var _boss: Fighter
var _bo: Attack
var _o: Attack
var _level: Node2D
var _ok := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for boss_first in [false, true]:
		var order := "보스 먼저" if boss_first else "플라인 먼저"

		# 1. 같은 우선도(P1 = P1) 동시 충돌 → 상쇄: 양쪽 HP·자세 그대로, 양쪽 같은 히트스톱, 그 공격으로는 더 안 맞음
		await _setup(boss_first)
		var s := _snapshot()
		await _simultaneous(0)
		_check("[%s] 상쇄 → 둘 다 노랑 히트스톱 같음 (%d, %d)" % [order, _player.hitstop, _boss.hitstop], _player.hitstop == _boss.hitstop and _player.hitstop > 0)
		_check("[%s] 상쇄 이벤트" % order, "상쇄" in _player.last_event and "상쇄" in _boss.last_event)
		await _until(func() -> bool: return _player.state == Fighter.State.FREE and _boss.state == Fighter.State.FREE)
		_check("[%s] 상쇄 → 피해·자세 피해 없음 (공격이 끝날 때까지)" % order, _snapshot() == s)

		# 2. 다른 우선도(P2 > P1) 동시 충돌 → 높은 쪽만 적중, 낮은 쪽 타격 무효 (정확히 한 번)
		await _setup(boss_first)
		_bo.hitbox.attack_priority = 2
		s = _snapshot()
		await _simultaneous(0)
		await _frames(2)
		_check("[%s] P2 승리: 보스만 -%d, 자세 +%.0f" % [order, _bo.hitbox.damage, _bo.hitbox.posture_damage], _boss.health.hp == s.boss_hp - _bo.hitbox.damage and is_equal_approx(_boss.posture.posture, _bo.hitbox.posture_damage))
		_check("[%s] P1 패배: 플라인 무피해, 보스 공격 끊김" % order, _player.health.hp == s.player_hp and _boss.state == Fighter.State.HITSTUN and _boss.attack == null)
		_check("[%s] 판정 근거에 우선도" % order, "우선도" in CombatArbiter.last_report)

		# 3. 순차 타격(플라인 판정이 1틱 먼저) → 우선도 비교 없이 먼저 맞힌 쪽만 적중
		await _setup(boss_first)
		s = _snapshot()
		await _simultaneous(-1)
		await _frames(2)
		_check("[%s] 1틱 먼저 → 플라인만 적중, 보스 공격 끊김" % order, _boss.health.hp < s.boss_hp and _player.health.hp == s.player_hp and _boss.attack == null)
		await _setup(boss_first)
		s = _snapshot()
		await _simultaneous(1)
		await _frames(2)
		_check("[%s] 1틱 늦게 → 보스만 적중" % order, _player.health.hp < s.player_hp and _boss.health.hp == s.boss_hp)

	# 4. 슈퍼아머 P1: P1 평타에 버팀 — 피해·자세는 받고, 경직·넉백·공격 중단 없음, 공격은 끝까지 나간다
	await _setup(false)
	_o.armor_priority = 1
	var s := _snapshot()
	_boss.start_attack(_o)
	await _frames(4)
	_player.start_attack(_bo)
	await _until(func() -> bool: return _boss.health.hp < s.boss_hp)
	_check("슈퍼아머: 피해 -%d, 자세 +%.0f" % [_bo.hitbox.damage, _bo.hitbox.posture_damage], _boss.health.hp == s.boss_hp - _bo.hitbox.damage and is_equal_approx(_boss.posture.posture, _bo.hitbox.posture_damage))
	_check("슈퍼아머: 공격 유지", _boss.state == Fighter.State.ATTACK and _boss.attack == _o and "슈퍼아머" in _boss.last_event)
	await _until(func() -> bool: return _player.health.hp < s.player_hp)
	_check("슈퍼아머: 버틴 공격이 플라인에게 적중", _player.health.hp == s.player_hp - _o.hitbox.damage)

	# 5. 슈퍼아머 관통: P2 공격 > 아머 P1 → 일반 피격
	await _setup(false)
	_o.armor_priority = 1
	_bo.hitbox.attack_priority = 2
	_boss.start_attack(_o)
	await _frames(4)
	_player.start_attack(_bo)
	await _until(func() -> bool: return _boss.state != Fighter.State.ATTACK)
	_check("아머 관통 → 경직, 공격 끊김", _boss.state == Fighter.State.HITSTUN and _boss.attack == null)

	# 6. 슈퍼아머 중에도 자세 격파는 절대적 → SBS
	await _setup(false)
	_o.armor_priority = 3
	_boss.posture.add(_boss.posture.max_posture - _bo.hitbox.posture_damage + 1.0)
	_boss.start_attack(_o)
	await _frames(4)
	_player.start_attack(_bo)
	await _until(func() -> bool: return _boss.state != Fighter.State.ATTACK)
	_check("아머 중 자세 격파 → SBS, 공격 끊김", _boss.state == Fighter.State.SBS and _boss.attack == null)

	# 7. 가드 대 우선도: P1 공격은 가드(P2)에 막힘, P3 공격은 가드를 뚫음
	for p in [1, 3]:
		await _setup(false)
		_o.hitbox.attack_priority = p
		s = _snapshot()
		Input.action_press("player_move_left")
		_boss.start_attack(_o)
		await _until(func() -> bool: return _player.health.hp < s.player_hp)
		Input.action_release("player_move_left")
		if p == 1:
			_check("P1 공격 → 가드", _player.state == Fighter.State.GUARDSTUN and _player.health.hp == s.player_hp - _o.hitbox.guard_damage)
		else:
			_check("P3 공격 → 가드 관통 피격", _player.state == Fighter.State.HITSTUN and _player.health.hp == s.player_hp - _o.hitbox.damage)

	# 8. 공중 공격도 같은 규칙: 점프 중 BO와 보스 O가 같은 틱 → 상쇄
	await _setup(false)
	_player.velocity.y = -400.0
	s = _snapshot()
	await _simultaneous(0)
	_check("공중 공격 충돌도 상쇄 (공중: %s)" % (not _player.is_on_floor()), "상쇄" in _player.last_event and _snapshot() == s)

	# 9. 프레임 진행(F4/F5): 상쇄 히트스톱이 양쪽에서 F5 한 번에 정확히 1씩 줄어든다
	await _setup(false)
	root.add_child(load("res://toolkit/toolkit.tscn").instantiate())
	await _simultaneous(0)
	_key(KEY_F4)
	for i in 3:  # 입력은 처리 프레임에 반영된다 — 정지가 걸린 뒤에 읽는다
		await process_frame
	var stop_before := _player.hitstop
	for i in 2:
		_key(KEY_F5)
		await _frames(2)
	_check("F5 두 번 = 양쪽 히트스톱 2 감소 (%d → %d / %d)" % [stop_before, _player.hitstop, _boss.hitstop], stop_before - _player.hitstop == 2 and _player.hitstop == _boss.hitstop)
	_key(KEY_F4)

	_level.queue_free()
	print("[ArbitrationTest] OK" if _ok else "[ArbitrationTest] FAIL")
	quit(0 if _ok else 1)


## 판정 시작 틱을 맞춰 양쪽 공격을 시작한다. offset < 0: 플라인 판정이 그만큼 먼저, > 0: 늦게.
func _simultaneous(offset: int) -> void:
	var lead := _o.startup - _bo.startup + offset
	_boss.start_attack(_o)
	await _frames(lead)
	_player.start_attack(_bo)
	# 첫 판정 틱까지 (그 틱의 결과를 바로 본다 — 히트스톱이 끝나기 전)
	await _until(func() -> bool: return CombatArbiter.last_report != "")


func _setup(boss_first: bool) -> void:
	if _level:
		_level.queue_free()
		await _frames(2)
	CombatArbiter.last_report = ""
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
	if boss_first:
		_level.add_child(_boss)
		_level.add_child(_player)
	else:
		_level.add_child(_player)
		_level.add_child(_boss)
	root.add_child(_level)
	_boss.test_behavior.mode = 0  # 테스트 행동 명시 (보스 기본은 AI)
	for f: Fighter in [_player, _boss]:
		f.set_tempo(Vector4.ONE)  # 프레임 수를 세는 검사: 템포 배율 1.0 기준 (실제 배율은 tuning 파일, 검사는 tempo_test)
	# RIT 신호는 무작위 — 이 테스트는 RIT 이전 규칙만 본다 (RIT는 counter_test)
	_player.rit_attack = null
	_boss.rit_attack = null
	_bo = _player.get_node("Combat/BO")
	_o = _boss.get_node("Combat/O")
	_player.position = Vector2(400, 638)
	_boss.position = Vector2(500, 638)
	_player.set_facing(1)
	_boss.set_facing(-1)
	await _frames(4)


func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)


func _snapshot() -> Dictionary:
	return {"player_hp": _player.health.hp, "boss_hp": _boss.health.hp,
			"player_posture": _player.posture.posture, "boss_posture": _boss.posture.posture}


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
		print("[ArbitrationTest] 실패: %s" % label)
