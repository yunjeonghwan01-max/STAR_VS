extends SceneTree

## STEP 3 스타일 전환 자가검사: BA(뒷걸음 + 밀치기) / AB(무적 전진 돌진), 전환으로 자원·제한이 초기화되지 않음,
## STYLE + 공격 동시 입력(전환 먼저, 공격은 바뀐 스타일), 전환 전에 눌린 공격은 다른 기술로 바뀌어 나가지 않음,
## 전환 중 피격, AO 거리 비례 피해, A에서 쏜 AO가 AB 후 B 기술 중에 맞아도 AO로 판정됨, HUD 스타일 표시.
## RIT·보스 자동 반응은 끈다 (무작위 제거).
## 실행: godot --path . --headless -s res://combat/style_test.gd

var _player: Fighter
var _boss: Fighter
var _level: Node2D
var _ok := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 1. BA: B → A. 스타일은 전환이 시작되는 순간 A, 뒤로 물러나며 앞의 보스를 밀어냄 (피해 없음)
	await _setup(470.0, 1)
	var hp: int = _boss.health.hp
	var px := _player.position.x
	var bx := _boss.position.x
	await _tap("player_style")
	_check("STYLE(B) → BA, 스타일 A", _player.attack == _player.style_ba and _player.style == 0)
	await _until(func() -> bool: return _player.state == Fighter.State.FREE)
	await _frames(10)
	_check("BA: 빠르게 뒤로 빠짐 (%.0f → %.0f)" % [px, _player.position.x], _player.position.x < px - 150.0)
	_check("BA: 보스는 거의 안 밀리고 경직, 피해 없음 (%.0f → %.0f)" % [bx, _boss.position.x], absf(_boss.position.x - bx) < 40.0 and _boss.health.hp == hp)
	_check("HUD에 스타일 A", "스타일 A" in _player.debug_text())

	# 1-1. BA 저격 자리 → FL → BZ (디렉터 2026-12-07): BA 중 눌러 둔 아래+SKILL은 물러남이 끝난 뒤 FL로 나가고,
	#      BA 경직(살짝 띄움) → FL 고정(공중) → BZ(공중)까지 보스가 한 번도 풀리지 않음
	await _setup(470.0, 1)
	var freed := [false]
	var chain_hits: Array[String] = []
	var airborne := {}  # 맞은 기술 → 그때 보스 높이(px, 0 = 바닥)
	var ground_y := _boss.position.y
	_boss.hurtbox.hit_received.connect(func(hitbox: HitboxComponent, _r: HurtboxComponent.Result) -> void:
		var shot := hitbox.get_parent() as Projectile
		var id := String(shot.skill_id) if shot else String(hitbox.get_parent().name)
		chain_hits.append(id)
		if not airborne.has(id):
			airborne[id] = roundi(ground_y - _boss.position.y))
	await _tap("player_style")
	Input.action_press("player_command_down")
	await _tap("player_skill")
	Input.action_release("player_command_down")
	_check("BA 중 누른 FL로 물러남이 끊기지 않음", _player.attack == _player.style_ba)
	for i in 90:
		if chain_hits.has("FL"):
			break
		freed[0] = freed[0] or (chain_hits.has("BA") and _boss.state == Fighter.State.FREE)
		await _frames(1)
	_check("BA → FL 적중, 그동안 보스 안 풀림 (맞은 순서 %s)" % [chain_hits], chain_hits.has("BA") and chain_hits.has("FL") and not freed[0])
	await _tap("player_skill")
	for i in 90:
		if chain_hits.has("BZ"):
			break
		freed[0] = freed[0] or _boss.state == Fighter.State.FREE
		await _frames(1)
	_check("FL → BZ 적중, 그동안 보스 안 풀림 (맞은 순서 %s)" % [chain_hits], chain_hits.has("BZ") and not freed[0])
	print("[StyleTest] BA → FL → BZ 맞을 때 보스 높이: %s" % [airborne])
	_check("BA로 띄운 보스를 FL·BZ가 공중에서 맞힘 (%s)" % [airborne], airborne.get("FL", 0) > 20 and airborne.get("BZ", 0) > 20)
	# 빔을 맞는 동안 = 공중 고정, 빔이 꺼진 뒤 = 못 움직인 채 떨어짐 (디렉터 2026-12-07: 고정과 후폭풍 분리)
	var bz: Attack = _player.skill_neutral_a
	var held_y := _boss.position.y
	var moved_during_beam := 0.0
	while bz.hitbox.active:
		moved_during_beam = maxf(moved_during_beam, absf(_boss.position.y - held_y))
		await _frames(1)
	var off_y := _boss.position.y
	var stunned_while_falling := true
	for i in 12:
		await _frames(1)
		stunned_while_falling = stunned_while_falling and (_boss.state == Fighter.State.HITSTUN or _boss.is_on_floor())
	_check("빔 동안 공중 고정 (최대 %.1fpx 움직임)" % moved_during_beam, moved_during_beam < 1.0)
	_check("빔이 꺼진 뒤 못 움직인 채 떨어짐 (%.0f → %.0f, 경직 유지 %s)" % [off_y, _boss.position.y, stunned_while_falling], _boss.position.y > off_y + 20.0 and stunned_while_falling)

	# 2. AB: A → B. 돌진 중 무적 (맞아도 거부), 앞으로 돌진, 스타일 B
	await _setup(900.0, 0)
	px = _player.position.x
	await _tap("player_style")
	_check("STYLE(A) → AB, 스타일 B", _player.attack == _player.style_ab and _player.style == 1)
	await _frames(1)
	var result := _player.hurtbox.receive_hit(_boss.o.hitbox)
	_check("AB 돌진 중 무적 (%s)" % HurtboxComponent.Result.keys()[result], result == HurtboxComponent.Result.REJECTED and _player.attack == _player.style_ab)
	await _until(func() -> bool: return _player.state == Fighter.State.FREE)
	_check("AB: 앞으로 돌진 (%.0f → %.0f)" % [px, _player.position.x], _player.position.x > px + 150.0)
	_check("HUD에 스타일 B", "스타일 B" in _player.debug_text())

	# 3. 전환으로 HP·자세·공중 대시·쿨타임·RIT 잠김이 초기화되지 않음 (공중에서 전환)
	await _setup(1100.0, 0)
	_player.health.hp = 70
	_player.posture.add(40.0)
	_player.position.y = 150.0
	await _frames(2)
	_player.air_dashes_left = 0
	var sn: Attack = _player.skill_neutral_b
	sn.cooldown_left = 100
	_player._rit_lockout = 300
	_player.ult = 40.0
	await _tap("player_style")
	await _until(func() -> bool: return _player.state == Fighter.State.FREE)
	_check("전환해도 HP 그대로 (%d)" % _player.health.hp, _player.health.hp == 70)
	_check("전환해도 자세 게이지 그대로 (%.0f)" % _player.posture.posture, _player.posture.posture >= 39.0)
	_check("공중 전환해도 공중 대시가 돌아오지 않음 (공중 %s, 남은 %d)" % [not _player.is_on_floor(), _player.air_dashes_left], not _player.is_on_floor() and _player.air_dashes_left == 0)
	_check("전환해도 쿨타임은 이어서 줄기만 함 (%d)" % sn.cooldown_left, sn.cooldown_left > 0 and sn.cooldown_left < 100)
	_check("전환해도 RIT 잠김 유지 (%d)" % _player._rit_lockout, _player._rit_lockout > 0)
	_check("전환해도 궁극기 자원 유지 (%.0f)" % _player.ult, _player.ult == 40.0)

	# 4. STYLE + O 같은 틱(B): 전환이 먼저, O는 바뀐 스타일(A)의 AO로 — BO는 나가지 않음
	await _setup(1100.0, 1)
	var started := []
	Input.action_press("player_style")
	Input.action_press("player_attack")
	await _frames(2)
	Input.action_release("player_style")
	Input.action_release("player_attack")
	for i in 60:
		if _player.attack and (started.is_empty() or started.back() != _player.attack.name):
			started.append(String(_player.attack.name))
		await _frames(1)
	_check("STYLE + O 동시: BA → AO 순서 (%s)" % [started], started == ["BA", "AO"])

	# 5. 전환 전에 눌러 둔 공격은 버림: 헛친 BO 끝 무렵 O(B) → STYLE → BO가 끝나면 BA만, BO·AO는 나가지 않음
	await _setup(1100.0, 1)
	var bo: Attack = _player.o_b
	_player.start_attack(bo)
	await _until(func() -> bool: return bo.frame >= bo.total_frames() - 5)
	await _tap("player_attack")
	await _tap("player_style")
	started = []
	for i in 120:
		if _player.attack and (started.is_empty() or started.back() != _player.attack.name):
			started.append(String(_player.attack.name))
		await _frames(1)
	_check("전환 전에 눌린 O는 버려짐 (%s)" % [started], started == ["BO", "BA"] and _player.style == 0)

	# 6. 전환 중 피격: BA가 끊겨도 스타일은 A 그대로 [임시], 밀치기 판정도 꺼짐
	await _setup(1100.0, 1)
	await _tap("player_style")
	result = _player.hurtbox.receive_hit(_boss.o.hitbox)
	_check("BA 중 피격 → 경직, 전환 동작 끊김, 스타일 A 유지", result == HurtboxComponent.Result.HIT and _player.state == Fighter.State.HITSTUN and _player.attack == null and _player.style == 0 and not _player.style_ba.hitbox.active)

	# 7. AO: 멀리서 맞힐수록 셈 (가까이 200px / 멀리 700px)
	var near := await _ao_damage(600.0)
	var far := await _ao_damage(1100.0)
	_check("AO 거리 비례: 가까이 -%d < 멀리 -%d" % [near, far], near > 0 and far > near)

	# 8. A에서 쏜 AO가 AB 뒤 B 기술(SN) 중에 맞아도: 쏜 사람 = 플라인, 기술 = AO, AO의 피해 규칙
	await _setup(1700.0, 0)
	var hits := []
	_boss.hurtbox.hit_received.connect(func(hitbox: HitboxComponent, _r: HurtboxComponent.Result) -> void:
		var shot := hitbox.get_parent() as Projectile  # 탄은 맞히면 사라지므로 그 순간에 기록한다
		hits.append([String(shot.skill_id) if shot else "?", String(_player.attack.name) if _player.attack else "-", _player.style, hitbox.damage, hitbox.get_attacker()]))
	await _tap("player_attack")
	await _until(func() -> bool: return _player.state == Fighter.State.FREE)
	await _tap("player_style")
	await _until(func() -> bool: return _player.state == Fighter.State.FREE)
	sn = _player.skill_neutral_b
	_player.start_attack(sn)
	await _until(func() -> bool: return not hits.is_empty(), 60)
	if hits.is_empty():
		_check("AO가 보스에 닿음", false)
	else:
		var ao: Attack = _player.o_a
		_check("B 기술(%s, 스타일 %s) 중 맞은 것은 AO 탄: 기술 %s, 쏜 사람 %s, 피해 %d > 기본 %d" % [hits[0][1], "AB"[hits[0][2]], hits[0][0], hits[0][4].name, hits[0][3], ao.hitbox.damage],
			hits[0][0] == "AO" and hits[0][4] == _player and hits[0][1].begins_with("SN") and hits[0][2] == 1 and hits[0][3] > ao.hitbox.damage)
		_check("AO 적중이 SN을 '맞힌 공격'으로 만들지 않음 (캔슬 안 열림)", not sn.landed)

	# 9. 헛친 A 스킬(FL·SR)은 판정이 나온 뒤 STYLE로 즉시 전환 가능, 다른 스킬로는 여전히 캔슬 불가 (BZ는 한번 쏘면 끝까지 — a_skill_test)
	for id in ["FL", "SR"]:
		await _setup(2600.0, 0)
		var skill: Attack = _player.get_node("Combat/" + id)
		_player.start_attack(skill)
		await _frames(2)
		_check("%s 선딜 중엔 전환 불가" % id, not _player.start_attack(_player.style_ab))
		await _until(func() -> bool: return skill.phase != Attack.Phase.STARTUP)
		await _frames(1)
		_check("헛친 %s → 다른 스킬 캔슬 불가" % id, not _player.start_attack(_player.o_a) and not skill.landed)
		await _tap("player_style")
		_check("헛친 %s 직후 STYLE → AB" % id, _player.attack == _player.style_ab and _player.style == 1)

	_level.queue_free()
	print("[StyleTest] OK" if _ok else "[StyleTest] FAIL")
	quit(0 if _ok else 1)


## A 스타일에서 AO 한 발로 보스가 받은 피해.
func _ao_damage(boss_x: float) -> int:
	await _setup(boss_x, 0)
	var hp: int = _boss.health.hp
	await _tap("player_attack")
	await _until(func() -> bool: return _boss.health.hp < hp, 90)
	return hp - _boss.health.hp


func _setup(boss_x: float, style: int) -> void:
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
	_player.rit_attack = null
	_boss.rit_attack = null
	_boss.test_behavior.recounter_chance = 0.0
	_boss.test_behavior.mode = 0  # 테스트 행동 명시 (보스 기본은 AI)
	_player.style = style
	_player.position = Vector2(400, 638)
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
	_check("시간 초과 대기", false)


func _check(label: String, condition: bool) -> void:
	if not condition:
		_ok = false
		print("[StyleTest] 실패: %s" % label)
