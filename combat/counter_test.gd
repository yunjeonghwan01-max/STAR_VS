extends SceneTree

## COUNTER(STEP 2D) 자가검사: RIT 신호·입력·연타 잠금, 플라인 RIT(상대 공격 끊기, 무적 첫 동작, 뒤로 순간이동, 띄우기),
## 보스 RIT(지면 강타 → 순간이동 → 어퍼컷, 가드 불가), ARC(받아냄 → 묶기 → 연타 → 멀리 날림, P3 관통, 헛침),
## 재카운터(첫 동작 중 ARC는 성공 / 순간이동 뒤 ARC는 실패), ARC의 공격 캔슬, SBS 중 RIT 불가.
## 확률은 테스트가 0 또는 1로 고정한다 (보스 테스트 행동의 자동 반응도 끔).
## 실행: godot --path . --headless -s res://combat/counter_test.gd

var _player: Fighter
var _boss: Fighter
var _bo: Attack
var _o: Attack
var _level: Node2D
var _ok := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 1. 플라인 RIT: 신호 → COUNTER 입력 → 보스 공격 끊김, 무적 첫 동작, 보스 뒤로 순간이동, 띄움, RIT 타격엔 신호 없음
	await _setup()
	_set_chance(_player, 1.0)
	await _boss_hits_player()
	await _until(func() -> bool: return _player.rit_signal > 0)
	_check("피격 경직 중 RIT 신호", _player.rit_signal > 0 and _player.state == Fighter.State.HITSTUN)
	_boss.start_attack(_o)  # 끊길 공격 (콤보 중이라고 가정)
	await _frames(1)
	_set_chance(_boss, 1.0)  # RIT 타격(allows_rit = false)에는 신호가 없어야 한다
	var boss_hp: int = _boss.health.hp
	await _tap("player_counter")
	_check("COUNTER → RIT 시작", _player.state == Fighter.State.ATTACK and _player.attack == _player.rit_attack)
	_check("RIT가 보스 공격을 끊음", _boss.attack == null and _boss.state == Fighter.State.FREE)
	_check("RIT 첫 동작 무적", _player.hurtbox.invincible)
	await _until(func() -> bool: return _boss.state == Fighter.State.HITSTUN)
	_check("순간이동: 보스 뒤(오른쪽)로 (%.0f vs %.0f)" % [_player.position.x, _boss.position.x], _player.position.x > _boss.position.x and _player.facing == -1)
	_check("RIT 적중 -%d" % _player.rit_attack.hitbox.damage, _boss.health.hp == boss_hp - _player.rit_attack.hitbox.damage)
	await _until(func() -> bool: return not _boss.is_on_floor(), 30)
	_check("띄움 (보스 공중)", not _boss.is_on_floor())
	var signal_seen := false
	while _boss.state == Fighter.State.HITSTUN:
		signal_seen = signal_seen or _boss.rit_signal > 0
		await _frames(1)
	_check("RIT에 맞은 쪽엔 RIT 신호 없음", not signal_seen)

	# 2. 신호 없이 COUNTER → RIT 실패, 잠김 (연타 방지). 잠긴 동안 신호가 떠도 실패
	await _setup()
	await _boss_hits_player()
	await _until(func() -> bool: return _player.hitstop == 0)
	await _tap("player_counter")
	_check("신호 없이 누르면 RIT 안 나감", _player.state == Fighter.State.HITSTUN and "RIT 잠김" in _player.debug_text())
	_player.rit_signal = 10
	_check("잠긴 동안은 신호가 있어도 실패", not _player.start_rit())

	# 3. 재카운터 성공: RIT 첫 동작 중 보스가 ARC → RIT를 받아내고 반격 (연타 → 멀리 날림), 반격엔 신호 없음
	await _setup()
	_set_chance(_player, 1.0)
	await _boss_hits_player()
	await _until(func() -> bool: return _player.rit_signal > 0)
	boss_hp = _boss.health.hp
	var player_hp: int = _player.health.hp
	_player.style = 0
	_check("플라인 RIT", _player.start_rit())
	_check("RIT 반격 → 스타일 B로 자동 전환", _player.style == 1)
	_check("보스 ARC (첫 동작 중)", _boss.start_arc())
	await _until(func() -> bool: return _boss.attack == _boss.arc_counter)
	_check("ARC가 RIT를 받아냄: 보스 무피해, 플라인 묶임", _boss.health.hp == boss_hp and _player.state == Fighter.State.HITSTUN and _player.attack == null)
	signal_seen = false
	var start_x := _player.position.x
	for i in 120:
		signal_seen = signal_seen or _player.rit_signal > 0
		await _frames(1)
	var slash: HitboxComponent = _boss.arc_counter.hitbox
	_check("ARC 연타 (-%d ≥ 3타)" % (player_hp - _player.health.hp), player_hp - _player.health.hp >= 3 * slash.damage + _boss.arc_counter.follow_up.hitbox.damage)
	_check("ARC 마무리로 멀리 날아감 (%.0f → %.0f)" % [start_x, _player.position.x], absf(_player.position.x - start_x) > 250.0)
	_check("ARC 반격엔 RIT 신호 없음", not signal_seen)

	# 4. 재카운터 실패: 순간이동(첫 동작 끝) 뒤에 누른 ARC는 늦다 → RIT 적중
	await _setup()
	_set_chance(_player, 1.0)
	await _boss_hits_player()
	await _until(func() -> bool: return _player.rit_signal > 0)
	boss_hp = _boss.health.hp
	_player.start_rit()
	await _until(func() -> bool: return _player.attack and _player.attack.frame >= _player.attack.teleport_frame)
	_boss.start_arc()
	await _until(func() -> bool: return _boss.health.hp < boss_hp or _boss.attack == _boss.arc_counter)
	_check("첫 동작 뒤 ARC는 늦음 → RIT 적중", _boss.health.hp < boss_hp and _boss.state == Fighter.State.HITSTUN)

	# 5. ARC는 공격을 언제든 캔슬한다 (캔슬 겸 반격). 플라인은 COUNTER 키로
	await _setup()
	_boss.start_attack(_o)
	await _frames(2)
	_check("공격 중 ARC → 공격 캔슬", _boss.start_arc() and _boss.state == Fighter.State.ARC and _boss.attack == null and not _o.hitbox.active)
	_player.start_attack(_bo)
	await _frames(2)
	await _tap("player_counter")
	_check("플라인 공격 중 COUNTER → 캔슬 ARC", _player.state == Fighter.State.ARC and _player.attack == null)

	# 6. ARC가 평타를 받아냄 / 7. P3는 관통 / 8. 헛치면 빈틈 뒤 FREE
	await _setup()
	_boss.start_arc()
	await _frames(_boss.arc_startup + 1)
	boss_hp = _boss.health.hp
	_player.start_attack(_bo)
	await _until(func() -> bool: return _boss.attack == _boss.arc_counter)
	_check("ARC: 평타 받아냄 (보스 무피해, 플라인 묶임)", _boss.health.hp == boss_hp and _player.state == Fighter.State.HITSTUN)
	_check("ARC: 공격자 쪽을 보고 반격", _boss.facing == -1)

	await _setup()
	_bo.hitbox.attack_priority = 3
	_boss.start_arc()
	await _frames(_boss.arc_startup + 1)
	_player.start_attack(_bo)
	await _until(func() -> bool: return _boss.state != Fighter.State.ARC)
	_check("ARC: P3 관통 → 피격", _boss.state == Fighter.State.HITSTUN)

	await _setup()
	_boss.start_arc()
	await _frames(_boss.arc_startup + _boss.arc_window + _boss.arc_recovery + 2)
	_check("ARC 헛침 → 빈틈 뒤 FREE", _boss.state == Fighter.State.FREE)

	# 8-1. 원거리(투사체) 공격을 받아내면 적 앞까지 순간이동해 반격
	await _setup()
	_boss.position.x = 1000.0
	_player.start_arc()
	await _frames(_player.arc_startup + 1)
	var shot := HitboxComponent.new()
	var shot_shape := CollisionShape2D.new()
	shot_shape.shape = RectangleShape2D.new()
	shot.add_child(shot_shape)
	shot.collision_layer = 0
	shot.collision_mask = 2  # player_hurtbox
	shot.source = _boss
	shot.facing = -1
	shot.position = _player.position + Vector2(0, -75)
	_level.add_child(shot)
	shot.active = true
	boss_hp = _boss.health.hp
	await _until(func() -> bool: return _player.attack == _player.arc_counter)
	shot.active = false
	_check("투사체 ARC → 보스 앞으로 순간이동 (%.0f, 보스 %.0f)" % [_player.position.x, _boss.position.x], absf(_boss.position.x - _player.teleport_distance - _player.position.x) < 5.0 and _player.facing == 1)
	_check("투사체 ARC → 보스 묶임", _boss.state == Fighter.State.HITSTUN)
	await _until(func() -> bool: return _boss.health.hp < boss_hp)
	_check("투사체 ARC → 반격 적중", _boss.health.hp < boss_hp)

	# 8-2. ARC 반격 중엔 시전자도 다른 행동 불가 (캔슬·ARC 캔슬 금지), 끝나도 상대보다 먼저 못 움직임
	await _setup()
	_player.start_arc()
	await _frames(_player.arc_startup + 1)
	_boss.start_attack(_o)
	await _until(func() -> bool: return _player.attack and _player.attack.landed)
	await _until(func() -> bool: return _player.hitstop == 0)
	var lx: Attack = _player.skill_up_b
	_check("ARC 반격을 맞힌 뒤에도 스킬로 캔슬 불가", not _player.start_attack(lx) and _player.attack != lx)
	_check("ARC 반격 중 ARC 캔슬 불가", not _player.start_arc() and _player.state == Fighter.State.ATTACK)
	var finish: Attack = _player.arc_counter.follow_up
	await _until(func() -> bool: return _player.attack == finish and finish.landed, 120)
	_check("ARC 마무리도 캔슬 불가", not _player.start_attack(lx))
	await _until(func() -> bool: return _player.state == Fighter.State.FREE or _boss.state == Fighter.State.FREE, 180)
	_check("ARC 뒤 시전자가 상대보다 먼저 못 움직임 (플라인 %s / 보스 %s)" % [Fighter.State.keys()[_player.state], Fighter.State.keys()[_boss.state]], _player.state != Fighter.State.FREE or _boss.state == Fighter.State.FREE)

	# 8-1. PASSIVE(샌드백) 보스는 RIT 신호가 떠도 RIT·재카운터를 안 함 (다른 모드는 반응)
	await _setup()
	_set_chance(_boss, 1.0)
	_boss.test_behavior.rit_response_chance = 1.0
	_boss.test_behavior.rit_reaction = 0
	_boss.test_behavior.mode = _boss.test_behavior.Mode.PASSIVE
	_player.start_attack(_bo)
	await _until(func() -> bool: return _boss.rit_signal > 0)
	await _frames(_boss.rit_window)
	_check("PASSIVE 보스는 RIT 신호에 반응 안 함", _boss.attack != _boss.rit_attack)
	_boss.test_behavior.mode = _boss.test_behavior.Mode.REPEAT
	await _setup()
	_set_chance(_boss, 1.0)
	_boss.test_behavior.rit_response_chance = 1.0
	_boss.test_behavior.rit_reaction = 0
	_boss.test_behavior.mode = _boss.test_behavior.Mode.REPEAT
	_player.start_attack(_bo)
	await _until(func() -> bool: return _boss.attack == _boss.rit_attack, 120)
	_check("REPEAT 보스는 RIT 신호에 반응", _boss.attack == _boss.rit_attack)

	# 9. 보스 RIT: 플라인 공격 끊기 → 지면 강타 → 순간이동 → 어퍼컷. 뒤를 눌러도 가드 불가
	await _setup()
	_set_chance(_boss, 1.0)
	_player.start_attack(_bo)
	await _until(func() -> bool: return _boss.rit_signal > 0)
	_player.start_attack(_bo)
	player_hp = _player.health.hp
	Input.action_press("player_move_left")  # 보스(오른쪽) 반대 = 뒤로 가드 자세
	_check("보스 RIT 시작", _boss.start_rit())
	_check("보스 RIT가 플라인 공격을 끊음", _player.attack == null)
	await _until(func() -> bool: return _player.health.hp < player_hp)
	_check("지면 강타: 가드 불가 → 피격", _player.state == Fighter.State.HITSTUN)
	var upper: Attack = _boss.rit_attack.follow_up
	await _until(func() -> bool: return _player.health.hp < player_hp - _boss.rit_attack.hitbox.damage)
	Input.action_release("player_move_left")
	_check("순간이동: 보스가 플라인 뒤(왼쪽)로", _boss.position.x < _player.position.x)
	_check("어퍼컷 적중 (-%d)" % upper.hitbox.damage, _player.health.hp == player_hp - _boss.rit_attack.hitbox.damage - upper.hitbox.damage)
	await _until(func() -> bool: return not _player.is_on_floor(), 30)
	_check("어퍼컷으로 띄움", not _player.is_on_floor())

	# 10. SBS 중엔 RIT 불가
	await _setup()
	_set_chance(_boss, 1.0)
	_boss.posture.add(_boss.posture.max_posture)
	await _frames(1)
	_boss.rit_signal = 10
	_check("SBS 중 RIT 불가", _boss.state == Fighter.State.SBS and not _boss.start_rit())

	# 11. 플라인 FREE에서 COUNTER → ARC 자세
	await _setup()
	await _tap("player_counter")
	_check("FREE에서 COUNTER → ARC", _player.state == Fighter.State.ARC)

	_level.queue_free()
	print("[CounterTest] OK" if _ok else "[CounterTest] FAIL")
	quit(0 if _ok else 1)


func _boss_hits_player() -> void:
	_boss.start_attack(_o)
	await _until(func() -> bool: return _player.state == Fighter.State.HITSTUN)


func _set_chance(fighter: Fighter, chance: float) -> void:
	fighter.rit_chance_full_hp = chance
	fighter.rit_chance_low_hp = chance


func _setup() -> void:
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
	_boss.test_behavior.mode = 0  # 테스트 행동 명시 (보스 기본은 AI)
	for f: Fighter in [_player, _boss]:
		f.set_tempo(Vector4.ONE)  # 프레임 수를 세는 검사: 템포 배율 1.0 기준 (실제 배율은 tuning 파일, 검사는 tempo_test)
	_bo = _player.get_node("Combat/BO")
	_o = _boss.get_node("Combat/O")
	_o.chain_next = null  # O 한 방 기준 (보스 O 연타는 combo_test)
	_set_chance(_player, 0.0)
	_set_chance(_boss, 0.0)
	_boss.test_behavior.rit_response_chance = 0.0
	_boss.test_behavior.recounter_chance = 0.0
	_player.position = Vector2(400, 638)
	_boss.position = Vector2(500, 638)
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
	_check("시간 초과 대기", false)


func _check(label: String, condition: bool) -> void:
	if not condition:
		_ok = false
		print("[CounterTest] 실패: %s" % label)
