extends SceneTree

## STEP 4 보스 기술·페이즈 자가검사 (실제 아레나, 보스를 사람 조작으로 — 역할 바꾸기, 플라인은 PASSIVE AI·RIT 끔).
##   슬롯: 페이즈별 O / 중립·위·아래 SKILL / ULT(RULE / RULE+ / END), BEYOND STYLE 무시
##   NORMAL: BT → 연쇄 소폭발(날아간 상대 따라감)·헛치면 없음, AGD 함께 상승 → 낙하 → 착지 폭발 → 약간 에어본,
##           RULE 자원 없으면 안 나감·상승 → 범위 표시 → 낙하 지점에 직격(가드 불가, P3) → 충격파는 직격 맞은 상대 제외,
##           피하면 충격파만(가드 가능), 점프하면 충격파도 안 맞음, 자원은 돌려주지 않음
##   전환: STYLE → 전환 동작(무적) → DETONATION, 공격·경직·SBS 중엔 보류 후 행동 가능할 때 실행, 연타해도 한 단계,
##         역할 바꾸기에도 보류 유지, 출발 페이즈가 다르면 버림, 자원·자세·HP·RIT 잠김 유지, IF 쿨타임 → IF+로 이어짐,
##         NORMAL에 눌러 둔 RULE은 전환 뒤 안 나감, 자동 정책(체력 비율) 한 단계씩, AI도 같은 길
##   DETONATION: O+ > O 피해, IF+ 돌진 무적 → 닿으면 등 뒤 순간이동·띄움·'불', BT+ 연격 → 마무리 → 소형 폭발·'불',
##               AGD+ 공중 폭발로 던짐 → 등 뒤에 선착해 다시 띄움,
##               RULE+ 한가운데: 직격(제자리 경직) + 1초 뒤 바닥 폭발 둘 다 맞고 다운 / 피함: 충격파 두 번 다 가드 가능
##   BEYOND: 쿨타임 감소(새로 쓸 때), 빠른 이동·긴 대시, END 범위 밖이면 안 나감·잡기 → 연쇄 자폭(보스도 약간 피해) → 날림·RIT 신호 없음
##   대표 콤보 두 개: 연결 결과를 [Route]로 출력 (실패 아님 — 보고용), 선행 조건(SBS·자원)을 갖춘 결정타는 검사
## 실행: godot --path . --headless -s res://combat/boss_arsenal_test.gd

var _player: PlayableFighter
var _boss: PlayableFighter
var _level: Node
var _ok := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	PlayableFighter.swapped = true
	await _test_slots()
	await _test_normal()
	await _test_rule()
	await _test_phase()
	await _test_detonation()
	await _test_rule_plus()
	await _test_beyond()
	await _test_routes()
	PlayableFighter.swapped = false
	_level.queue_free()
	print("[BossArsenalTest] OK" if _ok else "[BossArsenalTest] FAIL")
	quit(0 if _ok else 1)


func _test_slots() -> void:
	await _setup(700.0)
	var names := {}
	for phase in 3:
		var row := []
		for slot in [&"o", &"neutral", &"up", &"down", &"ult"]:
			var a: Attack = _boss.slot_attack(slot, phase)
			row.append(String(a.name) if a else "-")
		names[phase] = row
	_check("NORMAL 슬롯 %s" % [names[0]], names[0] == ["O", "IF", "BT", "AGD", "RULE"])
	_check("DETONATION 슬롯 %s" % [names[1]], names[1] == ["O+", "IF+", "BT+", "AGD+", "RULE+"])
	_check("BEYOND 슬롯 %s" % [names[2]], names[2] == ["O+", "IF+", "BT+", "AGD+", "END"])
	# 실제 입력: 위 + SKILL = BT, 아래 + SKILL = AGD
	await _skill(&"up")
	_check("위 + SKILL → BT", _boss.attack and _boss.attack.name == &"BT")
	await _setup(700.0)
	await _skill(&"down")
	_check("아래 + SKILL → AGD", _boss.attack and _boss.attack.name == &"AGD")


func _test_normal() -> void:
	# BT: 맞히면 멀리 날리고 텀 뒤 연쇄 소폭발이 따라감
	await _setup(560.0)
	var hp: int = _player.health.hp
	await _skill(&"up")
	await _until(func() -> bool: return _boss.attack and _boss.attack.name == &"BTChain", 90)
	var flown := _player.position.x
	var chain_hits := await _count_hits(&"BTChain")
	_check("BT → BTChain: 멀리 날아감(400 → %.0f), 연쇄 %d타" % [flown, chain_hits], flown < 250.0 and chain_hits >= 3)
	_check("BT 피해 (-%d)" % (hp - _player.health.hp), hp - _player.health.hp >= 30)
	await _setup(1200.0)
	await _skill(&"up")
	var stages := await _stages()
	_check("BT 헛침 → 연쇄 없음 %s" % [stages], stages == ["BT"])

	# AGD: 함께 상승 → 사선 낙하 → 착지 폭발 → 약간 에어본
	await _setup(520.0)
	await _skill(&"down")
	stages = await _stages(func() -> void:
		if _boss.attack and _boss.attack.name == &"AGDDive" and not _boss.is_on_floor():
			_peak = minf(_peak, _player.position.y))
	_check("AGD → AGDDive → AGDBlast %s" % [stages], stages == ["AGD", "AGDDive", "AGDBlast"])
	_check("AGD: 플라인이 함께 떠오름 (최고 y %.0f)" % _peak, _peak < 500.0)
	_check("AGDBlast 뒤 플라인 경직 중 (%s)" % Fighter.State.keys()[_player.state], _player.state == Fighter.State.HITSTUN or _player.state == Fighter.State.SBS)


var _peak := 9999.0


func _test_rule() -> void:
	await _setup(700.0)
	var rule: Attack = _boss.slot_attack(&"ult", 0)
	await _tap(&"player_ult")
	_check("자원 0 → RULE 안 나감", _boss.attack == null)
	# 직격: 플라인이 가만히 뒤를 누르고(가드 자세) 있어도 P3·가드 불가 → 피격, 충격파는 다시 안 침
	_boss.fill_ult()
	await _tap(&"player_ult")
	_check("ULT → RULE, 자원 다 씀", _boss.attack == rule and _boss.ult == 0.0)
	await _until(func() -> bool: return rule.get_node(^"LandingMarker").visible, 80)
	var marker: Node2D = rule.get_node(^"LandingMarker")
	_check("범위 표시: 낙하 지점 = 플라인 위치 (%.0f / %.0f), 보스가 위로 (%.0f)" % [marker.global_position.x, _player.position.x, _boss.position.y],
		absf(marker.global_position.x - _player.position.x) < 2.0 and _boss.position.y < 400.0 and rule.get_node(^"MapMarker").visible)
	_player.test_behavior.mode = 3  # GUARD: 보스 반대쪽(뒤)을 누르고 있음
	var hp: int = _player.health.hp
	var results := []
	_player.hurtbox.hit_received.connect(func(hitbox: HitboxComponent, result: HurtboxComponent.Result) -> void:
		results.append([String(hitbox.get_parent().name), HurtboxComponent.Result.keys()[result]]))
	await _until(func() -> bool: return _boss.attack == null or _boss.attack.name == &"RULEWave", 120)
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE, 120)
	_check("RULE 직격: 가드 자세여도 피격, 충격파 중복 없음 %s (-%d)" % [results, hp - _player.health.hp], results == [["RULE", "HIT"]] and hp - _player.health.hp >= 60)
	_check("RULE 자원 돌려받지 않음 (%.0f)" % _boss.ult, _boss.ult == 0.0)
	_player.test_behavior.mode = 0

	# 피함: 표시 뒤 다른 곳으로 → 충격파만 (뒤를 누르면 가드)
	await _setup(700.0)
	rule = _boss.slot_attack(&"ult", 0)
	_boss.fill_ult()
	await _tap(&"player_ult")
	await _until(func() -> bool: return rule.get_node(^"LandingMarker").visible, 80)
	_player.position.x = 200.0
	_player.test_behavior.mode = 3
	results = []
	_player.hurtbox.hit_received.connect(func(hitbox: HitboxComponent, result: HurtboxComponent.Result) -> void:
		results.append([String(hitbox.get_parent().name), HurtboxComponent.Result.keys()[result]]))
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE, 200)
	_check("RULE 피함 → 충격파만, 가드 가능 %s" % [results], results == [["RULEWave", "GUARDED"]])

	# 점프해도 충격파는 맞음 (판정 높이가 통상 점프 최고점까지), 공중이라 가드 불가 (STEP 4.5)
	# 낙하 시작 몇 프레임 전에 통상 점프 — 최고점 근처·올라가는 중·막 뛴 순간
	for lead in [24, 12, 2]:
		await _setup(700.0)
		rule = _boss.slot_attack(&"ult", 0)
		_boss.fill_ult()
		await _tap(&"player_ult")
		await _until(func() -> bool: return rule.get_node(^"LandingMarker").visible, 80)
		_player.position.x = 200.0
		_player.test_behavior.mode = 3
		results = []
		_player.hurtbox.hit_received.connect(func(hitbox: HitboxComponent, result: HurtboxComponent.Result) -> void:
			results.append([String(hitbox.get_parent().name), HurtboxComponent.Result.keys()[result], int(640.0 - _player.position.y)]))
		await _until(func() -> bool: return rule.frame >= rule.startup - lead, 120)
		_player.velocity.y = -_player.jump_velocity
		await _until(func() -> bool: return _boss.state == Fighter.State.FREE, 200)
		_check("RULE: 낙하 %df 전 점프 → 충격파 피격, 가드 불가 %s" % [lead, results],
			results.size() == 1 and results[0][0] == "RULEWave" and results[0][1] == "HIT" and results[0][2] > 2)
		print("[BossArsenalTest] 낙하 %df 전 점프: 맞은 높이 %dpx" % [lead, results[0][2] if results else -1])


func _test_phase() -> void:
	# 1. STYLE → 전환 동작(무적) → DETONATION. 자원·자세·HP·RIT 잠김·공중 대시 유지, IF 쿨타임 → IF+
	await _setup(1100.0)
	_boss.health.hp = 800
	_boss.posture.add(30.0)
	_boss.ult = 40.0
	_boss._rit_lockout = 200
	_boss.inferno.cooldown_left = 100
	await _tap(&"player_style")
	_check("STYLE → 전환 동작, DETONATION", _boss.attack == _boss.to_detonation and _boss.phase == 1)
	await _frames(2)
	var result := _boss.hurtbox.receive_hit(_player.o_b.hitbox)
	_check("전환 동작 중 무적 (%s)" % HurtboxComponent.Result.keys()[result], result == HurtboxComponent.Result.REJECTED)
	var if_plus: Attack = _boss.slot_attack(&"neutral", 1)
	_check("유지: HP %d, 자세 %.0f, ULT %.0f, RIT 잠김 %d, IF+ 쿨 %d (IF 남은 쿨 이어받음)" % [_boss.health.hp, _boss.posture.posture, _boss.ult, _boss._rit_lockout, if_plus.cooldown_left],
		_boss.health.hp == 800 and _boss.posture.posture >= 29.0 and _boss.ult == 40.0 and _boss._rit_lockout > 0 and if_plus.cooldown_left > 80)
	_check("HUD에 DETONATION", "DETONATION" in _boss.debug_text())
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE)
	await _tap(&"player_ult")
	_check("DETONATION ULT(RULE+) → 자원 40이면 안 나감, 자원 그대로", _boss.attack == null and _boss.ult == 40.0)

	# 2. 공격 중 STYLE → 보류, 연타해도 한 단계, 공격이 끝나면 실행
	await _setup(1100.0)
	_boss.start_attack(_boss.o)
	for i in 4:
		await _tap(&"player_style")
	_check("공격 중 STYLE → 보류 (NORMAL → DETONATION)", _boss.phase == 0 and _boss.pending_to == 1 and _boss.attack == _boss.o)
	await _until(func() -> bool: return _boss.phase == 1, 90)
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE, 90)
	await _frames(5)
	_check("공격이 끝난 뒤 DETONATION, 연타했어도 한 단계 (%s)" % _boss.phase_name(_boss.phase), _boss.phase == 1 and _boss.pending_to == -1)

	# 3. 경직 중 STYLE → 경직을 끊지 않고 끝난 뒤 실행. 보류 중 역할 바꾸기 → 그대로 유지
	await _setup(1100.0)
	_boss.hurtbox.receive_hit(_player.o_b.hitbox)
	await _tap(&"player_style")
	_check("경직 중 STYLE → 보류, 경직 유지", _boss.state == Fighter.State.HITSTUN and _boss.pending_to == 1)
	PlayableFighter.toggle_swap(self)
	_check("보류 중 역할 바꾸기 → 보류 그대로", _boss.pending_from == 0 and _boss.pending_to == 1 and not _boss.is_human())
	PlayableFighter.toggle_swap(self)
	await _until(func() -> bool: return _boss.phase == 1, 90)
	_check("경직이 끝난 뒤 실행", _boss.phase == 1)

	# 4. SBS 중 → 보류, SBS를 끊지 않음
	await _setup(1100.0)
	_boss.posture.add(_boss.posture.max_posture)
	await _frames(2)
	await _tap(&"player_style")
	var sbs_left: int = _boss.sbs_left
	await _frames(10)
	_check("SBS 중 STYLE → 보류, SBS 유지 (%s, 남은 %d)" % [Fighter.State.keys()[_boss.state], _boss.sbs_left], _boss.state == Fighter.State.SBS and _boss.pending_to == 1 and _boss.phase == 0 and _boss.sbs_left < sbs_left)

	# 5. 출발 페이즈가 달라진 요청은 버림
	await _setup(1100.0)
	_boss.phase = 1
	_boss.pending_from = 0
	_boss.pending_to = 1
	await _frames(3)
	_check("출발 페이즈가 다른 요청 → 버림", _boss.phase == 1 and _boss.pending_to == -1 and _boss.attack == null)

	# 6. NORMAL에 눌러 둔 RULE은 전환 뒤 안 나감 (자원 그대로)
	await _setup(1100.0)
	_boss.fill_ult()
	_boss.start_attack(_boss.o)  # 헛치는 O
	await _frames(3)
	await _tap(&"player_style")
	await _tap(&"player_ult")
	await _until(func() -> bool: return _boss.phase == 1, 90)
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE, 90)
	await _frames(10)
	_check("NORMAL에 예약한 RULE → 전환 뒤 안 나감, 자원 %.0f" % _boss.ult, _boss.ult == 100.0 and _boss.attack == null)

	# 7. BEYOND까지, BEYOND에서 STYLE은 무시. 쿨타임 감소는 새로 쓸 때만
	await _tap(&"player_style")
	await _until(func() -> bool: return _boss.phase == 2, 60)
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE, 90)
	await _tap(&"player_style")
	_check("BEYOND에서 STYLE → 요청 없음", _boss.phase == 2 and _boss.pending_to == -1 and _boss.attack == null)
	if_plus = _boss.slot_attack(&"neutral", 2)
	if_plus.cooldown_left = 0
	_boss.start_attack(if_plus)
	_check("BEYOND 쿨타임 감소: IF+ %d → %d" % [if_plus.cooldown, if_plus.cooldown_left], if_plus.cooldown_left == roundi(if_plus.cooldown * _boss.beyond_cooldown_scale))

	# 8. 자동 정책: 체력 조건마다 한 단계씩 (같은 요청 경로)
	await _setup(1100.0)
	_boss.phase_policy = 2
	_boss.health.hp = int(_boss.health.max_hp * 0.2)
	await _until(func() -> bool: return _boss.phase == 1, 30)
	_check("자동: 체력 20%% → 먼저 DETONATION 한 단계", _boss.phase == 1)
	await _until(func() -> bool: return _boss.phase == 2, 120)
	_check("자동: 이어서 BEYOND (별도 요청)", _boss.phase == 2)
	# AI 쪽(조작 따라감)도 자동
	await _setup(1100.0)
	PlayableFighter.toggle_swap(self)
	_boss.test_behavior.mode = 0
	_boss.health.hp = int(_boss.health.max_hp * 0.5)
	await _until(func() -> bool: return _boss.phase == 1, 30)
	_check("AI 보스(조작 따라감 = 자동) 체력 50%% → DETONATION", _boss.phase == 1 and not _boss.is_manual_policy())
	PlayableFighter.toggle_swap(self)


func _test_detonation() -> void:
	# O+ > O
	var o_dmg := await _hit_damage(0, &"o", 520.0)
	var o_plus := await _hit_damage(1, &"o", 520.0)
	_check("O+ 피해 %d > O %d" % [o_plus, o_dmg], o_plus > o_dmg)
	# IF+: 돌진 중 무적, 닿으면 등 뒤 순간이동 → 띄움 + '불'
	await _setup(900.0, 1)
	await _skill(&"neutral")
	await _frames(4)
	var result := _boss.hurtbox.receive_hit(_player.o_b.hitbox)
	_check("IF+ 돌진 중 무적 (%s)" % HurtboxComponent.Result.keys()[result], result == HurtboxComponent.Result.REJECTED)
	await _until(func() -> bool: return _boss.attack and _boss.attack.name == &"IF+Burst", 60)
	await _frames(2)
	_check("IF+ 닿음 → 등 뒤(오른쪽에서 왔으니 왼쪽)로 순간이동 (보스 %.0f < 플라인 %.0f)" % [_boss.position.x, _player.position.x], _boss.position.x < _player.position.x)
	await _until(func() -> bool: return _player.burn_left > 0, 30)
	# 히트스톱이 끝나야 떠오른다 (고정 프레임 대기는 히트스톱 수치가 바뀌면 1프레임 차로 깨졌다)
	await _until(func() -> bool: return not _player.is_on_floor(), 30)
	_check("IF+Burst: 띄움 + '불'", _player.burn_left > 0 and not _player.is_on_floor())
	var hp: int = _player.health.hp
	await _until(func() -> bool: return _player.health.hp < hp, 40)
	_check("'불' 지속 피해", _player.health.hp < hp)
	# BT+: 연격 → 마무리 → 소형 폭발 + '불'
	await _setup(560.0, 1)
	await _skill(&"up")
	var stages := await _stages()
	_check("BT+ → BT+Finish → BT+Chain %s, '불'" % [stages], stages == ["BT+", "BT+Finish", "BT+Chain"] and _player.burn_left > 0)
	# AGD+: 공중 폭발로 던짐 → 등 뒤 선착 → 다시 띄움
	await _setup(520.0, 1)
	await _skill(&"down")
	stages = await _stages()
	_check("AGD+ → AGD+Blast → AGD+Drop %s" % [stages], stages == ["AGD+", "AGD+Blast", "AGD+Drop"])
	_check("AGD+Drop 뒤 플라인 경직·공중", _player.state != Fighter.State.FREE)


func _test_rule_plus() -> void:
	# 1. 낙하 지점 한가운데(가드 자세): 직격은 제자리 경직만 → 착지 1초 뒤 바닥 폭발도 맞고 다운
	await _setup(700.0, 1)
	var rule: Attack = _boss.slot_attack(&"ult", 1)
	_boss.fill_ult()
	await _tap(&"player_ult")
	_check("DETONATION ULT → RULE+, 자원 다 씀", rule and _boss.attack == rule and _boss.ult == 0.0)
	await _until(func() -> bool: return rule.get_node(^"LandingMarker").visible, 80)
	_player.test_behavior.mode = 3
	var log := []
	_player.hurtbox.hit_received.connect(func(hitbox: HitboxComponent, result: HurtboxComponent.Result) -> void:
		log.append([String(hitbox.get_parent().name), HurtboxComponent.Result.keys()[result], Engine.get_physics_frames(), _player.is_on_floor()]))
	await _until(func() -> bool: return log.size() >= 1, 120)
	await _frames(30)
	var grounded := _player.is_on_floor()
	var landed_at := Engine.get_physics_frames()
	await _until(func() -> bool: return log.size() >= 2, 120)
	var names := log.map(func(e: Array) -> String: return "%s:%s" % [e[0], e[1]])
	_check("RULE+ 한가운데: 직격 + 바닥 폭발 %s" % [names], names == ["RULE+:HIT", "RULEQuake:HIT"])
	_check("직격만으로는 안 뜸 (직격 30f 뒤 바닥 %s)" % grounded, grounded)
	if log.size() >= 2:
		var gap: int = log[1][2] - log[0][2]
		print("[BossArsenalTest] RULE+ 직격 → 바닥 폭발 %df (히트스톱 포함)" % gap)
		_check("두 번째 폭발 = 착지 약 1초 뒤 (%df)" % gap, gap >= 60 and gap <= 100)
	await _until(func() -> bool: return not _player.is_on_floor(), 40)
	_check("바닥 폭발로 다운(띄움)", not _player.is_on_floor())
	_player.test_behavior.mode = 0

	# 2. 피함 → 첫 충격파 + 바닥 폭발, 지상이면 둘 다 가드 가능
	await _setup(700.0, 1)
	rule = _boss.slot_attack(&"ult", 1)
	_boss.fill_ult()
	await _tap(&"player_ult")
	await _until(func() -> bool: return rule.get_node(^"LandingMarker").visible, 80)
	_player.position.x = 200.0
	_player.test_behavior.mode = 3
	var results := []
	_player.hurtbox.hit_received.connect(func(hitbox: HitboxComponent, result: HurtboxComponent.Result) -> void:
		results.append([String(hitbox.get_parent().name), HurtboxComponent.Result.keys()[result]]))
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE, 300)
	_check("RULE+ 피함 → 충격파 두 번, 둘 다 가드 %s" % [results], results == [["RULEWave+", "GUARDED"], ["RULEQuake", "GUARDED"]])
	_player.test_behavior.mode = 0


func _test_beyond() -> void:
	await _setup(1100.0, 2)
	var speed: float = _boss.move_speed
	_check("BEYOND: 빠른 이동 (%.0f), 긴 대시 (%.0f px/s × %df)" % [speed, _boss.dash_speed, _boss.dash_frames], speed > 240.0 and _boss.dash_speed * _boss.dash_frames > 1000.0 * 10)
	var end: Attack = _boss.slot_attack(&"ult", 2)
	_boss.fill_ult()
	await _tap(&"player_ult")
	_check("END: 범위 밖이면 안 나감, 자원 그대로", _boss.attack == null and _boss.ult == 100.0)
	await _setup(480.0, 2)
	_player.rit_chance_full_hp = 1.0
	_player.rit_chance_low_hp = 1.0
	_boss.fill_ult()
	var boss_hp: int = _boss.health.hp
	var hp: int = _player.health.hp
	end = _boss.slot_attack(&"ult", 2)
	await _tap(&"player_ult")
	_check("END 시작 (자원 다 씀) — %s, ULT %.0f, 거리 %.0f" % [_boss.attack.name if _boss.attack else "-", _boss.ult, absf(_boss.position.x - _player.position.x)], _boss.attack == end and _boss.ult == 0.0)
	var rit_seen := false
	var stages := []
	while _boss.state == Fighter.State.ATTACK:
		if stages.is_empty() or stages.back() != String(_boss.attack.name):
			stages.append(String(_boss.attack.name))
		rit_seen = rit_seen or _player.rit_signal > 0
		await _frames(1)
	_check("END → ENDBlast → ENDFinal %s, 플라인 -%d, RIT 신호 없음" % [stages, hp - _player.health.hp], stages == ["END", "ENDBlast", "ENDFinal"] and hp - _player.health.hp >= 60 and not rit_seen)
	_check("END 자폭: 보스도 약간 피해 (-%d)" % (boss_hp - _boss.health.hp), boss_hp - _boss.health.hp > 0 and boss_hp - _boss.health.hp <= 30)


## 대표 콤보: 각 단계 입력을 나갈 수 있는 첫 순간에 넣고, 앞 타격과 다음 타격 사이에 플라인이 풀렸는지(FREE) 본다.
func _test_routes() -> void:
	var normal := [[&"o", "O"], [&"neutral", "IF"], [&"down", "AGD"], [&"o", "O"], [&"up", "BT"], [&"ult", "RULE"]]
	var beyond := [[&"o", "O+"], [&"neutral", "IF+"], [&"down", "AGD+"], [&"o", "O+"], [&"up", "BT+"], [&"dash", "DASH"], [&"ult", "END"]]
	await _route("NORMAL", normal, 0)
	await _route("BEYOND", beyond, 2)
	# 선행 조건(상대 SBS, 자원 가득)을 갖춘 상태의 결정타
	for setup in [[0, &"RULE", 700.0], [2, &"END", 480.0]]:
		await _setup(setup[2], setup[0])
		_player.posture.add(_player.posture.max_posture)
		await _frames(2)
		_boss.fill_ult()
		var hp: int = _player.health.hp
		await _tap(&"player_ult")
		var name_ok: bool = _boss.attack != null and _boss.attack.name == setup[1]
		await _until(func() -> bool: return _boss.state == Fighter.State.FREE, 300)
		_check("상대 SBS + 자원 가득 → %s 발동·끝까지 (-%d)" % [setup[1], hp - _player.health.hp], name_ok and hp - _player.health.hp >= 60)


func _route(label: String, steps: Array, phase: int) -> void:
	await _setup(520.0, phase)
	var free_gap := false
	var log := PackedStringArray()
	var first_break := ""
	for step in steps:
		var slot: StringName = step[0]
		var expect: String = step[1]
		var started := false
		for i in 120:
			if _player.state == Fighter.State.FREE and _player.health.hp < _player.health.max_hp:
				free_gap = true  # 앞 단계 타격 뒤 플라인이 풀림
			if slot == &"dash":
				if _boss.start_dash(_boss.facing):
					started = true
			elif slot == &"ult":
				await _tap(&"player_ult")
			elif slot == &"o":
				await _tap(&"player_attack")
			else:
				await _skill(slot)
			if started or (_boss.attack and _boss.attack.name == expect):
				started = true
				break
			await _frames(1)
		if not started:
			log.append("%s 안 나감 (상태 %s, 쿨 %s, ULT %.0f)" % [expect, Fighter.State.keys()[_boss.state], _cooling(), _boss.ult])
			if first_break == "":
				first_break = expect
			break
		var before: int = _player.health.hp
		var hit := false
		for i in 150:
			if _player.state == Fighter.State.FREE and _player.health.hp < _player.health.max_hp:
				free_gap = true
			if _player.health.hp < before:
				hit = true
				break
			if slot == &"dash" and _boss.state == Fighter.State.FREE:
				hit = true
				break
			await _frames(1)
		var status := "연결" if hit and not free_gap else ("맞았지만 그 사이 플라인이 풀림" if hit else "안 맞음")
		log.append("%s %s (상대 %s, 자세 %.0f, 보스 ULT %.0f)" % [expect, status, Fighter.State.keys()[_player.state], _player.posture.posture, _boss.ult])
		if (not hit or free_gap) and first_break == "":
			first_break = expect
		free_gap = false
	print("[Route] %s: %s" % [label, " → ".join(log)])
	print("[Route] %s 처음 막힌 곳: %s" % [label, first_break if first_break else "없음 (끝까지 연결)"])


func _cooling() -> String:
	var names := PackedStringArray()
	for a in _boss._attacks:
		if a.cooldown_left > 0:
			names.append("%s %d" % [a.name, a.cooldown_left])
	return ", ".join(names)


func _hit_damage(phase: int, slot: StringName, boss_x: float) -> int:
	await _setup(boss_x, phase)
	var hp: int = _player.health.hp
	_boss.start_attack(_boss.slot_attack(slot, phase))
	await _until(func() -> bool: return _player.health.hp < hp, 60)
	return hp - _player.health.hp


## 지금 공격(과 이어지는 단계)이 끝날 때까지 단계 이름을 모은다.
func _stages(each: Callable = Callable()) -> Array:
	var stages := []
	_peak = 9999.0
	for i in 400:
		if _boss.state != Fighter.State.ATTACK:
			break
		if stages.is_empty() or stages.back() != String(_boss.attack.name):
			stages.append(String(_boss.attack.name))
		if each.is_valid():
			each.call()
		await _frames(1)
	return stages


func _count_hits(stage: StringName) -> int:
	var hits := 0
	var last: int = _player.health.hp
	while _boss.attack and _boss.attack.name == stage:
		if _player.health.hp < last:
			hits += 1
			last = _player.health.hp
		await _frames(1)
	return hits


func _setup(boss_x: float, phase := 0) -> void:
	if _level:
		_level.queue_free()
		await _frames(2)
	_level = load("res://levels/arena/arena.tscn").instantiate()
	root.add_child(_level)
	_player = _level.get_node(^"Actors/Player")
	_boss = _level.get_node(^"Actors/Boss")
	_player.test_behavior.mode = 0
	_boss.test_behavior.mode = 0  # 테스트 행동 명시 (보스 기본은 AI)
	for fighter: PlayableFighter in [_player, _boss]:
		fighter.rit_chance_full_hp = 0.0
		fighter.rit_chance_low_hp = 0.0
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
		print("[BossArsenalTest] 실패: %s" % label)
