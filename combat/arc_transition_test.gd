extends SceneTree

## STEP 4.5 ARC 확장 자가검사 (실제 아레나). ARC 자세 → O·SKILL·ULT(·스타일) 전환.
##   플라인(사람): 중립 ARC → O, 공격 → ARC → 기술, O → COUNTER만이면 O 재발동 없음, 공격 판정 잔류 없음, AO 탄은 그대로,
##     전환 거절(쿨타임·자원)이면 ARC 타이밍 그대로, 헛침 후딜에선 전환 없음, ARC → ARC 재시작 없음, SBS에서 ARC 없음,
##     같은 틱 받아냄 + 전환 → 반격이 이김(기술 쿨타임 안 씀), 빗나감 + 전환 → 기술, Fighter 처리 순서를 바꿔도 같음
##   보스(역할 바꾸기): ARC 전환도 페이즈 슬롯대로(NORMAL BT, DETONATION IF+, DETONATION ULT RULE+),
##     공격 → ARC → 플라인 RIT → 반격 성공, 대표 연결 측정(직접 캔슬 / ARC)을 [Link]로, ARC → O → ARC 반복을 [Loop]로 출력
## 실행: godot --path . --headless -s res://combat/arc_transition_test.gd

var _player: PlayableFighter
var _boss: PlayableFighter
var _level: Node
var _ok := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	PlayableFighter.swapped = false
	await _test_plyin_exit()
	await _test_rejects()
	for boss_first in [false, true]:
		await _test_same_tick(true, boss_first)
		await _test_same_tick(false, boss_first)
	await _test_loop()
	PlayableFighter.swapped = true
	await _test_boss_slots()
	await _test_boss_rit()
	await _test_links()
	PlayableFighter.swapped = false
	_level.queue_free()
	print("[ArcTransitionTest] OK" if _ok else "[ArcTransitionTest] FAIL")
	quit(0 if _ok else 1)


func _test_plyin_exit() -> void:
	# 중립 ARC → O: 전환 구간이 열리는 순간 나간다
	await _setup(1100.0)
	await _tap(&"player_counter")
	_check("COUNTER → ARC", _player.state == Fighter.State.ARC)
	await _tap(&"player_attack")
	var left_at := await _arc_exit_frame()
	_check("중립 ARC → O (%d프레임째 전환)" % left_at, _player.attack == _player.o_b and left_at == _player.arc_exit_from)

	# 공격(판정 중) → ARC: 판정이 바로 꺼짐, O 재발동 없음, 그대로 헛침 후딜 → FREE
	await _setup(1100.0)
	await _tap(&"player_attack")
	await _until(func() -> bool: return _player.attack and _player.attack.phase == Attack.Phase.ACTIVE, 20)
	await _tap(&"player_counter")
	_check("판정 중 ARC → BO 판정 꺼짐", _player.state == Fighter.State.ARC and not _player.o_b.hitbox.active)
	var attacked := false
	for i in 70:
		attacked = attacked or _player.state == Fighter.State.ATTACK
		await _frames(1)
	_check("O → COUNTER만 → O 재발동 없음, 헛침 뒤 FREE", not attacked and _player.state == Fighter.State.FREE)

	# 헛친 BO → ARC → SKILL(아래 = SK가 아니라 중립 SN으로): 맞히지 않았어도 ARC를 거치면 기술로
	await _setup(1100.0)
	await _tap(&"player_attack")
	await _frames(3)
	await _tap(&"player_counter")
	await _skill(&"neutral")
	left_at = await _arc_exit_frame()
	_check("헛친 BO → ARC → SN (%d프레임째)" % left_at, _player.attack == _player.skill_neutral_b)

	# AO 탄은 ARC로 끊어도 그대로 날아감
	await _setup(1100.0)
	_player.style = 0
	await _tap(&"player_attack")
	await _until(func() -> bool: return _level.get_node(^"Projectiles").get_child_count() > 0, 30)
	await _tap(&"player_counter")
	var shot: Node2D = _level.get_node(^"Projectiles").get_child(0)
	var x := shot.global_position.x
	await _frames(5)
	_check("AO → ARC: 탄은 계속 날아감 (%.0f → %.0f)" % [x, shot.global_position.x], _player.state == Fighter.State.ARC and is_instance_valid(shot) and shot.global_position.x > x)
	# A 스타일 ARC → STYLE(AB) 전환도 같은 길
	await _tap(&"player_style")
	await _arc_exit_frame()
	_check("ARC → 스타일 전환(AB)", _player.attack == _player.style_ab and _player.style == 1)


func _test_rejects() -> void:
	# 쿨타임 중 SKILL, 자원 없는 ULT → 거절, ARC 그대로
	await _setup(1100.0)
	var sn: Attack = _player.skill_neutral_b
	sn.cooldown_left = 300
	_player.ult = 0.0
	await _tap(&"player_counter")
	await _frames(6)
	await _skill(&"neutral")
	await _tap(&"player_ult")
	await _frames(2)
	_check("쿨타임 SKILL·자원 없는 ULT → 거절, ARC 그대로 (%d프레임째, 자원 %.0f)" % [_player.arc_frame, _player.ult],
		_player.state == Fighter.State.ARC and _player.arc_frame > 10 and _player.ult == 0.0 and sn.cooldown_left > 280)
	# ARC → ARC 재시작 없음
	var frame := _player.arc_frame
	await _tap(&"player_counter")
	_check("ARC 중 COUNTER → 재시작 없음 (%d → %d)" % [frame, _player.arc_frame], _player.arc_frame > frame)
	# 헛침 후딜(전환 구간 뒤)에선 O로 못 빠져나감
	await _until(func() -> bool: return _player.arc_frame > _player.arc_exit_until, 40)
	await _tap(&"player_attack")
	_check("헛침 후딜 → 전환 없음 (%s)" % Fighter.State.keys()[_player.state], _player.state == Fighter.State.ARC)
	# SBS 중 COUNTER → ARC 없음
	await _setup(1100.0)
	_player.posture.add(_player.posture.max_posture)
	await _frames(2)
	await _tap(&"player_counter")
	_check("SBS 중 COUNTER → ARC 없음", _player.state == Fighter.State.SBS)


## 같은 틱에 ARC가 받아낼 타격 + 전환 입력: 받아내면 반격(SN 쿨타임 안 씀), 빗나가면 SN.
func _test_same_tick(hit: bool, boss_first: bool) -> void:
	await _setup(520.0 if hit else 1100.0)
	if boss_first:
		_level.get_node(^"Actors").move_child(_boss, 0)
	var sn: Attack = _player.skill_neutral_b
	_player.start_arc()
	_boss.start_attack(_boss.o)
	await _until(func() -> bool: return _boss.o.hitbox.active, 40)
	# 이번 틱: 판정(받아냄?) → 행동 결정(버퍼의 SN)
	_player._buffered = sn
	_player._buffered_column = _player.style
	_player._attack_buffer = _player.input_buffer_frames
	await _frames(1)
	var order := "보스 먼저" if boss_first else "플라인 먼저"
	if hit:
		var countered: bool = _player.attack == _player.arc_counter
		await _frames(40)
		_check("같은 틱 받아냄 + SN (%s) → 반격, SN 안 씀 (쿨 %d)" % [order, sn.cooldown_left], countered and sn.cooldown_left == 0)
	else:
		_check("같은 틱 빗나감 + SN (%s) → SN (ARC %d프레임째)" % [order, _player.arc_frame], _player.attack == sn and sn.cooldown_left > 0)


## ARC → O → ARC 반복 실험 (보고용): 한 바퀴 길이, O 판정이 나왔는가, 받아내지 못하는 프레임.
func _test_loop() -> void:
	await _setup(470.0)
	var cycles := PackedStringArray()
	await _tap(&"player_counter")
	for c in 3:
		var start := Engine.get_physics_frames()
		var gap := 0
		var o_out := false
		await _tap(&"player_attack")
		for i in 40:
			if _player.state == Fighter.State.ATTACK:
				break
			gap += 0 if _player.is_arc_active() else 1
			await _frames(1)
		# O가 시작되자마자 COUNTER
		await _tap(&"player_counter")
		for i in 40:
			if _player.state == Fighter.State.ARC:
				break
			o_out = o_out or _player.o_b.hitbox.active
			gap += 1
			await _frames(1)
		for i in 20:
			if _player.can_leave_arc():
				break
			gap += 0 if _player.is_arc_active() else 1
			await _frames(1)
		cycles.append("%df (O 판정 %s, 받아냄 못 하는 프레임 %d)" % [Engine.get_physics_frames() - start, "나옴" if o_out else "안 나옴", gap])
	print("[Loop] ARC → O → ARC 반복: %s" % " / ".join(cycles))


func _test_boss_slots() -> void:
	await _setup(1100.0)
	await _tap(&"player_counter")
	await _skill(&"up")
	await _arc_exit_frame()
	_check("보스 NORMAL: ARC → 위 SKILL = BT", _boss.attack and _boss.attack.name == &"BT")
	await _setup(1100.0, 1)
	_boss.fill_ult()
	await _tap(&"player_counter")
	await _frames(6)
	await _tap(&"player_ult")
	await _frames(2)
	_check("보스 DETONATION: ARC → ULT = RULE+, 자원 씀", _boss.attack and _boss.attack.name == &"RULE+" and _boss.ult == 0.0)
	await _setup(1100.0, 1)
	await _tap(&"player_counter")
	await _frames(6)
	await _skill(&"neutral")
	await _frames(1)
	_check("보스 DETONATION: ARC → 중립 SKILL = IF+", _boss.attack and _boss.attack.name == &"IF+")


## 보스 O 적중 → 플라인 RIT 신호 → 보스 ARC → 플라인 RIT를 받아내 반격.
func _test_boss_rit() -> void:
	await _setup(520.0)
	_player.rit_chance_full_hp = 1.0
	_player.rit_chance_low_hp = 1.0
	await _tap(&"player_attack")
	await _until(func() -> bool: return _player.rit_signal > 0, 60)
	await _tap(&"player_counter")
	await _frames(4)  # 플라인(AI 대신 테스트)이 신호를 보고 반응: TestBehavior rit_reaction 6f와 같음
	_check("플라인 RIT 시작", _player.start_rit())
	await _until(func() -> bool: return _boss.attack == _boss.arc_counter, 50)
	_check("보스 공격 → ARC → 플라인 RIT → 반격", _boss.attack == _boss.arc_counter)


## 대표 연결: 앞 기술의 mark 단계가 맞힌 뒤(히트스톱 끝) 다음 입력 — 직접(맞힌 공격 캔슬) / ARC 경유.
## 상대가 다음 타격 전에 풀렸는지와 남은 경직·선딜을 [Link]로 출력. RULE·END 자원은 8키처럼 채운다.
func _test_links() -> void:
	var cases := [
		["AGD → O", 0, 520.0, &"down", &"AGDBlast", &"o", 0.0],
		["O → BT", 0, 520.0, &"o", &"O", &"up", 0.0],
		["BT → RULE", 0, 560.0, &"up", &"BT", &"ult", 0.0],
		["BT → RULE (상대 SBS 직전)", 0, 560.0, &"up", &"BT", &"ult", 70.0],
	]
	for c in cases:
		for use_arc in [false, true]:
			await _link(c[0], c[1], c[2], c[3], c[4], c[5], c[6], use_arc)


func _link(label: String, phase: int, boss_x: float, first: StringName, mark: StringName, second: StringName, posture: float, use_arc: bool) -> void:
	await _setup(boss_x, phase)
	_boss.fill_ult()
	_player.posture.add(posture)
	await _input(first)
	await _until(func() -> bool: return _boss.attack and _boss.attack.name == mark and _boss.attack.landed, 200)
	await _until(func() -> bool: return _boss.hitstop == 0, 20)
	var stun := "%s %d" % [Fighter.State.keys()[_player.state], _player.hitstun if _player.state == Fighter.State.HITSTUN else _player.sbs_left]
	var t0 := Engine.get_physics_frames()
	if use_arc:
		await _tap(&"player_counter")
	var started := -1
	var freed := -1
	var hit := -1
	var hp: int = _player.health.hp
	var next: Attack = _boss.slot_attack(second, phase)
	for i in 240:
		if started < 0 and i % 3 == 0 and not (use_arc and _boss.state == Fighter.State.ARC and not _boss.can_leave_arc() and i > 0):
			await _input(second)
		if started < 0 and _boss.attack == next:
			started = Engine.get_physics_frames() - t0
		if freed < 0 and _player.state == Fighter.State.FREE:
			freed = Engine.get_physics_frames() - t0
		if started >= 0 and _player.health.hp < hp:
			hit = Engine.get_physics_frames() - t0
			break
		if started >= 0 and _boss.state == Fighter.State.FREE:
			break
		await _frames(1)
	var result := "적중 +%df%s" % [hit, " (그 전 +%df에 상대 풀림)" % freed if freed >= 0 and freed < hit else " — 연결"] if hit >= 0 else "안 맞음"
	print("[Link] %s %s: 상대 %s / %s 시작 +%df, %s" % [label, "ARC 경유" if use_arc else "직접 캔슬", stun, next.name, started, result])


## 전환되는 순간의 arc_frame (못 빠져나가면 -1).
func _arc_exit_frame() -> int:
	var fighter := _player if not PlayableFighter.swapped else _boss
	var last := -1
	for i in 40:
		if fighter.state != Fighter.State.ARC:
			return last if fighter.state == Fighter.State.ATTACK else -1  # 전환은 그 틱의 행동 결정에서 — arc_frame이 오르기 전
		last = fighter.arc_frame
		await _frames(1)
	return -1


func _setup(boss_x: float, phase := 0) -> void:
	if _level:
		_level.queue_free()
		await _frames(2)
	_level = load("res://levels/arena/arena.tscn").instantiate()
	root.add_child(_level)
	_player = _level.get_node(^"Actors/Player")
	_boss = _level.get_node(^"Actors/Boss")
	for fighter: PlayableFighter in [_player, _boss]:
		fighter.rit_chance_full_hp = 0.0
		fighter.rit_chance_low_hp = 0.0
		fighter.test_behavior.mode = 0
		fighter.test_behavior.recounter_chance = 0.0
		fighter.test_behavior.rit_response_chance = 0.0
	_player.position = Vector2(400, 638)
	_boss.position = Vector2(boss_x, 638)
	_player.set_facing(1)
	_boss.set_facing(-1)
	await _frames(3)
	while _boss.phase < phase:
		_boss.request_phase_step("테스트")
		await _until(func() -> bool: return _boss.state == Fighter.State.FREE and _boss.pending_to == -1, 120)
	_boss.position = Vector2(boss_x, 638)
	_boss.set_facing(-1)
	await _frames(2)


func _input(slot: StringName) -> void:
	if slot == &"o":
		await _tap(&"player_attack")
	elif slot == &"ult":
		await _tap(&"player_ult")
	else:
		await _skill(slot)


func _skill(slot: StringName) -> void:
	var dir: StringName = &"player_command_up" if slot == &"up" else &"player_command_down" if slot == &"down" else &""
	if dir:
		Input.action_press(dir)
	await _tap(&"player_skill")
	if dir:
		Input.action_release(dir)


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
		print("[ArcTransitionTest] 실패: %s" % label)
