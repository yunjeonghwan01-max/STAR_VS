extends SceneTree

## STEP 3 묶음 1 자가검사: BO 4연타가 진짜 콤보(보스 경직이 안 풀림), 헛친 BO는 다음 타로 안 넘어감,
## 맞힌 공격만 스킬로 캔슬(LX → SN → SK), SN 5연 베기 전부 적중 + 마지막 타 넉백, SK 범위 안 등 뒤 순간이동 / 범위 밖 미발동,
## 쿨타임, 방향 커맨드 해석, 보스 O → O2 → O3, IF 슈퍼아머 돌진.
## RIT·보스 자동 반응은 끈다 (무작위 제거).
## 실행: godot --path . --headless -s res://combat/combo_test.gd

var _player: Fighter
var _boss: Fighter
var _level: Node2D
var _ok := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 1. BO 4연타 = 진짜 콤보: 각 타가 맞은 뒤 O → 다음 타, 첫 타부터 4타까지 보스는 경직에서 못 벗어남
	await _setup(470.0)
	var bo: Attack = _player.o_b
	var hp: int = _boss.health.hp
	await _tap("player_attack")
	await _until(func() -> bool: return _boss.health.hp < hp)
	var escaped := false
	for next_name in ["BO2", "BO3", "BO4"]:
		var before: int = _boss.health.hp
		await _until(func() -> bool: return _player.hitstop == 0)
		await _tap("player_attack")
		_check("맞힌 뒤 O → %s" % next_name, _player.attack != null and _player.attack.name == next_name)
		for i in 60:
			if _boss.health.hp < before:
				break
			escaped = escaped or _boss.state == Fighter.State.FREE
			await _frames(1)
		_check("%s 적중" % next_name, _boss.health.hp < before)
	_check("1~4타 동안 보스가 경직에서 못 벗어남 (진짜 콤보)", not escaped)
	await _until(func() -> bool: return not _boss.is_on_floor(), 20)
	_check("BO4는 띄움", not _boss.is_on_floor())

	# 1-1. BO4 순간이동: 앞쪽 범위 안의 보스 → 그 앞에서 벰 / 범위 밖·등 뒤 → 앞으로 짧게만
	await _setup(650.0)
	hp = _boss.health.hp
	await _teleport_bo4()
	_check("BO4: 떨어진 보스 앞에 나타남 (%.0f, 보스 %.0f)" % [_player.position.x, _boss.position.x], absf(_boss.position.x - _player.teleport_distance - _player.position.x) < 5.0 and _player.facing == 1)
	await _until(func() -> bool: return _boss.health.hp < hp, 20)
	_check("BO4: 나타나며 적중", _boss.health.hp < hp)
	for boss_x: float in [1000.0, 250.0]:
		await _setup(boss_x)
		var from := _player.position.x
		await _teleport_bo4()
		var moved := _player.position.x - from
		_check("BO4: 보스가 %.0f → 앞으로 짧게만 (%.0f)" % [boss_x, moved], moved >= _player.attack.teleport_step and moved < _player.attack.teleport_step + 25.0 and _player.facing == 1)

	# 2. 헛친 BO는 다음 타로 안 넘어감 (후딜 끝까지), 끝나면 다시 첫 타
	await _setup(1000.0)
	bo = _player.o_b
	await _tap("player_attack")
	await _until(func() -> bool: return _player.attack and _player.attack.phase == Attack.Phase.RECOVERY)
	await _tap("player_attack")
	_check("헛친 BO 중 O → 다음 타 아님", _player.attack == bo)
	await _until(func() -> bool: return _player.state == Fighter.State.FREE)
	await _tap("player_attack")
	_check("끝난 뒤 O → 다시 첫 타", _player.attack == bo)

	# 3. 맞힌 공격만 스킬 캔슬: LX(맞힘) → 중립 SKILL = SN 캔슬 → SN 연격·마무리 넉백
	await _setup(470.0)
	var lx: Attack = _player.skill_up_b
	var sn: Attack = _player.skill_neutral_b
	var sk: Attack = _player.skill_down_b
	hp = _boss.health.hp
	_player.start_attack(lx)
	await _until(func() -> bool: return lx.landed)
	_check("LX 적중 → 보스 공중", lx.landed)
	await _until(func() -> bool: return _player.hitstop == 0)
	await _tap("player_skill")
	_check("LX 맞힌 뒤 중립 SKILL → SN 캔슬", _player.attack == sn)
	var start_x := _boss.position.x
	var stages: Array[Attack] = []
	var stage := sn
	while stage:
		stages.append(stage)
		stage = stage.follow_up
	var last: Attack = stages[-1]
	var sn_escaped := false
	for i in 200:
		if last.landed:
			break
		sn_escaped = sn_escaped or _boss.state == Fighter.State.FREE
		await _frames(1)
	var landed := stages.filter(func(a: Attack) -> bool: return a.landed).map(func(a: Attack) -> String: return a.name)
	_check("SN %d타 모두 적중 (%s)" % [stages.size(), ", ".join(landed)], stages.size() == 5 and landed.size() == 5)
	_check("LX → SN 5타 동안 보스가 경직에서 못 벗어남", not sn_escaped)
	await _frames(20)
	_check("SN 마지막 타로 멀리 날림 (%.0f → %.0f)" % [start_x, _boss.position.x], _boss.position.x - start_x > 80.0)

	# 4. SK: 범위 안이면 등 뒤로 순간이동해 띄움 / 쿨타임 중엔 다시 안 나감
	if _player.attack:  # SN 마지막 타가 이미 끝났을 수도 있다
		_player.attack.stop()
	_player.attack = null
	_player.state = Fighter.State.FREE
	await _frames(2)
	hp = _boss.health.hp
	Input.action_press("player_command_down")
	await _tap("player_skill")
	Input.action_release("player_command_down")
	await _frames(2)
	_check("아래+SKILL → SK", _player.attack == sk)
	_check("SK: 보스 등 뒤(오른쪽)로 순간이동 (%.0f vs %.0f)" % [_player.position.x, _boss.position.x], _player.position.x > _boss.position.x and _player.facing == -1)
	await _until(func() -> bool: return _boss.health.hp < hp)
	_check("SK 적중", _boss.health.hp < hp)
	await _tap("player_attack")
	for i in 12:  # 히트스톱 동안은 버퍼에서 기다린다
		if _player.attack == _player.o_b:
			break
		await _frames(1)
	_check("SK 맞힌 뒤 O → BO 첫 타로 캔슬 (%s)" % (_player.attack.name if _player.attack else "-"), _player.attack == _player.o_b)
	await _until(func() -> bool: return _player.state == Fighter.State.FREE)
	_check("쿨타임 중 SN·SK 재사용 거절", not _player.start_attack(sn) and not _player.start_attack(sk) and sn.cooldown_left > 0)

	# 3-1. LX: 앞에 적이 없으면 도약 끝에서야 벰 / 도약 중 적을 만나면 그 순간 미리 벰
	await _setup(1500.0)
	lx = _player.skill_up_b
	var first_active := -1
	var start := _player.position.x
	_player.start_attack(lx)
	while _player.attack == lx:
		if lx.hitbox.active and first_active < 0:
			first_active = lx.frame
		await _frames(1)
	_check("LX: 적 없음 → 도약 끝(%d프레임)에서 벰 (%d), 앞으로 %.0f 이동" % [lx.startup + 1, first_active, _player.position.x - start], first_active == lx.startup + 1 and _player.position.x - start > 200.0)
	await _setup(600.0)
	lx = _player.skill_up_b
	hp = _boss.health.hp
	first_active = -1
	_player.start_attack(lx)
	for tick in range(1, lx.startup + 2):  # 건너뛰면 frame 번호는 판정 첫 프레임으로 바뀌므로 틱 수를 센다
		await _frames(1)
		if lx.hitbox.active:
			first_active = tick
			break
	await _until(func() -> bool: return lx.landed, 20)
	_check("LX: 도약 중 적을 만나면 미리 벰 (%d틱째 < %d) → 적중" % [first_active, lx.startup + 1], first_active > 0 and first_active <= lx.startup and _boss.health.hp < hp)

	# 5. 헛친 스킬은 캔슬 불가, SK는 범위 밖이면 안 나감(쿨타임도 안 씀)
	await _setup(1000.0)
	sn = _player.skill_neutral_b
	lx = _player.skill_up_b
	_player.start_attack(sn)
	await _frames(sn.startup + 2)
	_check("헛친 SN 중엔 LX로 캔슬 불가", not _player.start_attack(lx) and _player.attack == sn)
	await _setup(1000.0)
	sk = _player.skill_down_b
	_check("SK: 범위(%.0f) 밖이면 안 나감" % sk.start_range, not _player.start_attack(sk) and sk.cooldown_left == 0)

	# 6. 방향 커맨드: 위 = LX, 아래 = SK, 중립·↑↓ 동시 = SN
	await _setup(1000.0)
	lx = _player.skill_up_b
	sn = _player.skill_neutral_b
	sk = _player.skill_down_b
	_check("중립 → SN", _player.slot_attack(_player._command_slot(), _player.style) == sn)
	Input.action_press("player_command_up")
	_check("위 → LX", _player.slot_attack(_player._command_slot(), _player.style) == lx)
	Input.action_press("player_command_down")
	_check("↑↓ 동시 → SN", _player.slot_attack(_player._command_slot(), _player.style) == sn)
	Input.action_release("player_command_up")
	_check("아래 → SK", _player.slot_attack(_player._command_slot(), _player.style) == sk)
	Input.action_release("player_command_down")

	# 7. 보스 O → O2 → O3 (맞으면 이어 침)
	await _setup(500.0)
	var o: Attack = _boss.o
	hp = _player.health.hp
	_boss.start_attack(o)
	await _until(func() -> bool: return o.chain_next.chain_next.landed, 240)
	_check("보스 O 3연타 (-%d)" % (hp - _player.health.hp), hp - _player.health.hp == o.hitbox.damage + o.chain_next.hitbox.damage + o.chain_next.chain_next.hitbox.damage)
	await _until(func() -> bool: return not _player.is_on_floor(), 30)
	_check("O3 반동으로 뜸", not _player.is_on_floor())

	# 8. IF: 슈퍼아머로 BO를 버티고 돌진해 띄움
	await _setup(600.0)
	var inferno: Attack = _boss.inferno
	hp = _player.health.hp
	_boss.start_attack(inferno)
	await _until(func() -> bool: return absf(_boss.position.x - _player.position.x) < 150.0)
	_player.start_attack(_player.o_b)
	await _until(func() -> bool: return _player.health.hp < hp, 60)
	_check("IF: BO를 슈퍼아머로 버팀 (공격 유지)", _boss.attack == inferno or "슈퍼아머" in _boss.last_event)
	_check("IF 적중", _player.health.hp < hp)
	await _until(func() -> bool: return not _player.is_on_floor(), 30)
	_check("IF로 띄움", not _player.is_on_floor())

	_level.queue_free()
	print("[ComboTest] OK" if _ok else "[ComboTest] FAIL")
	quit(0 if _ok else 1)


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
	_player.rit_attack = null
	_boss.rit_attack = null
	_boss.test_behavior.recounter_chance = 0.0
	_boss.test_behavior.mode = 0  # 테스트 행동 명시 (보스 기본은 AI)
	_player.position = Vector2(400, 638)
	_boss.position = Vector2(boss_x, 638)
	_player.set_facing(1)
	_boss.set_facing(-1)
	await _frames(4)


## BO4를 바로 시작해 순간이동한 프레임까지.
func _teleport_bo4() -> void:
	var bo4: Attack = _player.get_node("Combat/BO4")
	_player.start_attack(bo4)
	await _until(func() -> bool: return bo4.frame >= bo4.teleport_frame, 20)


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
		print("[ComboTest] 실패: %s" % label)
