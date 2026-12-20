extends SceneTree

## STEP 3 A 스타일 스킬 자가검사 (실제 아레나 사각형 안에서):
##   BZ - 광선 판정 = 그림 범위, 맵 끝 가까이의 적도 맞음, 맞은 적은 제자리 고정(공중 포함),
##        정상 종료·시전자 피격에서 구속이 풀림, 한번 쏘면 끝까지(ARC·STYLE·기술 캔슬 불가) / 선딜만 ARC 취소 / 끝나기 직전 선입력
##   FL - 첫 구간은 앞으로 똑바로, 순회 타격 한 번 + 고정 → 작렬 타격 한 번 (빛이 여러 번 지나도), 작렬까지 안 풀림,
##        반사 횟수·맵 안·같은 벽 연속 없음, 경로 길이가 달라도 같은 시간에 작렬, 같은 시드 = 같은 경로, 완전 무작위보다 고르게 퍼짐,
##        벽에 붙어 쏴도 맵 안, 발사 전에 끊기면 빛 없음, 순회를 ARC가 받아내면 작렬 없음
##   SR - 뛰어올라 등 뒤에서 별빛, 시전이 끝나도 별빛은 남음, 공중 별빛 시간차 폭발, 바닥 별빛은 지뢰로 남아 닿으면 폭발,
##        날아가는 별빛이 적에 닿으면 바로 폭발, 선딜에 끊기면 별빛 없음
##   ULT 자원 - 준 피해·받은 피해로 참 (투사체 포함)
##   SG - 자원 없으면 안 나감, 시작할 때 다 씀, 명중 → 회전(맞은 상대 중심, 다단·고정) → 초신성으로 날림·자원 반환 없음,
##        빗나감 → 후속 없음·50%만 잃음, 선딜에 끊김 → 50% 반환 [임시]
##   NV - (B 궁극기) 자원 다 씀, 선딜 동안 모으기 → 빛기둥(세로 판정·그림), 가드 중인 보스도 뚫고 피해·무적 다운·띄움, 빗나가도 반환 없음
## RIT·보스 자동 반응은 끈다 (무작위 제거).
## 실행: godot --path . --headless -s res://combat/a_skill_test.gd

var _player: Fighter
var _boss: Fighter
var _level: Node
var _ok := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_bz()
	await _test_fl()
	await _test_sr()
	await _test_sg()
	await _test_nv()
	_level.queue_free()
	print("[ASkillTest] OK" if _ok else "[ASkillTest] FAIL")
	quit(0 if _ok else 1)


func _test_bz() -> void:
	# 1. 판정 범위 = 그림 범위 (플라인 키 1.5배 × 맵 가로)
	await _setup(1200.0)
	var bz: Attack = _player.skill_neutral_a
	bz.orient(1)
	var shape := bz.hitbox.get_node(^"CollisionShape2D") as CollisionShape2D
	var hit_rect := Rect2(bz.hitbox.position - shape.shape.size / 2.0, shape.shape.size)
	var beam := bz.get_node(^"Beam") as SheetVfx
	var drawn := _beam_rows(beam)
	_check("BZ 광선 그림 높이 ≈ 판정 %s (그림 위 %.0f, 아래 %.0f)" % [hit_rect, drawn.x, drawn.y], absf(drawn.x - hit_rect.position.y) < 20.0 and absf(drawn.y - hit_rect.end.y) < 20.0)
	_check("BZ 높이 = 플라인 키(150)의 1.5배, 길이 = 맵 가로(1280)", is_equal_approx(hit_rect.size.y, 225.0) and is_equal_approx(hit_rect.size.x, 1280.0))

	# 2. 중립 SKILL(A) → BZ. 맵 오른쪽 끝 가까이(800px 밖)의 보스도 맞고, 공중에서 맞아도 그 자리에 고정
	var hp: int = _boss.health.hp
	await _tap("player_skill")
	_check("A 중립 SKILL → BZ", _player.attack == bz)
	await _until(func() -> bool: return bz.frame >= bz.startup)
	_boss.position.y = 560.0
	_boss.velocity = Vector2.ZERO
	await _until(func() -> bool: return _boss.health.hp < hp, 10)
	await _drawn()
	var far: Sprite2D = beam._far[0]
	var end := far.to_global(Vector2(far.region_rect.size.x, 0)).x - _player.global_position.x
	_check("BZ 광선 그림 끝 = 판정 끝 (%.1f / %.1f)" % [end, hit_rect.end.x], beam.visible and absf(end - hit_rect.end.x) < 1.0)
	_check("BZ 몸 = LAB 발사 그림 (%s)" % _player.body_sprite.texture.resource_path, "plyin.bz.body" in _player.body_sprite.texture.resource_path)
	var pinned_at := _boss.position
	var moved := 0.0
	var hits := 0
	var last_hp: int = _boss.health.hp
	while _player.attack == bz and bz.phase != Attack.Phase.RECOVERY:
		moved = maxf(moved, _boss.position.distance_to(pinned_at))
		if _boss.health.hp < last_hp:
			hits += 1
			last_hp = _boss.health.hp
		await _frames(1)
	_check("BZ 다단히트 (%d타)" % (hits + 1), hits >= 3)
	_check("BZ에 맞은 보스는 공중에서도 고정 (최대 %.1fpx 움직임)" % moved, moved < 1.0)
	# 정상 종료: 광선이 꺼지면 경직이 끝나는 대로 풀림
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE, roundi(bz.hitbox.hitstun * _player.hitstun_scale) + 10)
	_check("BZ 정상 종료 → 보스 풀림 (%s)" % Fighter.State.keys()[_boss.state], _boss.state == Fighter.State.FREE)

	# 3. 한번 쏘면 끝까지 (디렉터 2026-12-07): 맞혀도 ARC·STYLE·다른 기술로 못 끊음 / 모으는 선딜에선 ARC로 취소 /
	#    빔 중간에 누른 입력은 버려지고, 끝나기 직전에 누른 입력은 끝나자마자 나감
	await _setup(1000.0)
	bz = _player.skill_neutral_a
	_player.start_attack(bz)
	await _frames(bz.startup - 4)
	_check("BZ 모으는 중(%d프레임째) ARC → 취소" % bz.frame, _player.start_arc() and _player.attack == null)
	await _frames(10)
	await _drawn()
	_check("선딜에 취소된 BZ는 광선 안 나감", not bz.hitbox.active and not (bz.get_node(^"Beam") as SheetVfx).visible)

	await _setup(1000.0)
	bz = _player.skill_neutral_a
	hp = _boss.health.hp
	_player.start_attack(bz)
	await _until(func() -> bool: return _boss.health.hp < hp)
	await _until(func() -> bool: return _player.hitstop == 0)
	_check("맞힌 BZ: ARC로 못 끊음", not _player.start_arc() and _player.attack == bz)
	_check("맞힌 BZ: STYLE·다른 기술로 못 끊음", not _player.start_attack(_player.style_ab) and not _player.start_attack(_player.skill_down_a) and _player.attack == bz)
	await _tap("player_attack")  # 빔 중간 입력 → 버림 (선입력 버퍼보다 한참 전)
	await _until(func() -> bool: return bz.phase == Attack.Phase.RECOVERY and bz.frame >= bz.total_frames() - 3, 200)
	_check("빔 중간에 누른 O로는 안 끊김", _player.attack == bz)
	await _tap("player_attack")
	var ended_at := -1
	var ticks := 2  # _tap이 2틱 걸림
	while _player.attack != _player.o_a and ticks < 20:
		await _frames(1)
		ticks += 1
		if ended_at < 0 and _player.attack != bz:
			ended_at = ticks
	# BZ가 끝난 틱 다음 틱에 시작 (공격이 끝난 틱엔 새 공격을 안 냄 — 다른 선입력과 같은 규칙)
	_check("끝나기 직전 누른 O → BZ 끝나자마자 AO (끝 %d틱, AO %d틱)" % [ended_at, ticks], _player.attack == _player.o_a and ended_at > 0 and ticks - ended_at <= 1)

	# 대표 콤보 첫 연결 BZ → FL: 끝나기 전(끝부분 선입력 구간) 아래+SKILL → BZ 끝나자마자 FL, 그 FL이 맞을 때까지 보스가 묶여 있음
	await _setup(1000.0)
	bz = _player.skill_neutral_a
	hp = _boss.health.hp
	var fl_hit := [false]
	_boss.hurtbox.hit_received.connect(func(hitbox: HitboxComponent, _r: HurtboxComponent.Result) -> void:
		var shot := hitbox.get_parent() as Projectile
		if shot and shot.skill_id == &"FL":
			fl_hit[0] = true)
	_player.start_attack(bz)
	await _until(func() -> bool: return _boss.health.hp < hp)
	# 끝부분 선입력 구간(end_buffer_frames)의 맨 앞에서 누름 — 보통 선입력(6f)보다 한참 일찍
	await _until(func() -> bool: return bz.in_end_buffer(), 200)
	var early := bz.total_frames() - bz.frame
	Input.action_press("player_command_down")
	await _tap("player_skill")
	Input.action_release("player_command_down")
	var freed := false
	for i in 60:
		if fl_hit[0]:
			break
		freed = freed or _boss.state == Fighter.State.FREE
		await _frames(1)
	_check("BZ 끝나기 %d프레임 전 선입력 FL → 적중, 그때까지 보스 묶임 (FL 적중 %s, 중간에 풀림 %s)" % [early, fl_hit[0], freed], fl_hit[0] and not freed)

	# 시전자 피격은 여전히 BZ를 끊고, 광선이 꺼져 보스는 곧 풀림
	await _setup(1000.0)
	bz = _player.skill_neutral_a
	hp = _boss.health.hp
	_player.start_attack(bz)
	await _until(func() -> bool: return _boss.health.hp < hp)
	await _until(func() -> bool: return _player.hitstop == 0)
	_player.hurtbox.receive_hit(_boss.o.hitbox)
	await _drawn()
	_check("BZ 시전자 피격 → 광선 꺼짐", _player.attack != bz and not bz.hitbox.active and not (bz.get_node(^"Beam") as SheetVfx).visible)
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE, roundi(bz.hitbox.hitstun * _player.hitstun_scale) + 10)
	_check("BZ 시전자 피격 → 보스 풀림 (%s)" % Fighter.State.keys()[_boss.state], _boss.state == Fighter.State.FREE)


## 방출 구간 그림에서 광선 몸통의 위·아래 (플라인 발 기준 px). 삐져나온 빛줄기는 빼려고 중앙값을 쓴다.
func _beam_rows(beam: SheetVfx) -> Vector2:
	if beam.sheet.problem() != "":
		return Vector2.ZERO
	var effect := beam.sheet.effect
	var body := (beam.get_parent() as Attack).body_sheet
	var center: float = body.point(beam.follow_point, 1).y + beam.position.y
	var cell := Vector2i(int(effect.cell[0]), int(effect.cell[1]))
	var per_page := int(effect.grid[0]) * int(effect.grid[1])
	var tops: Array[float] = []
	var bottoms: Array[float] = []
	var page: Image = null
	var opened := -1
	for frame in range(20, 48, 4):
		if frame / per_page != opened:
			opened = frame / per_page
			page = (beam.sheet._pages[0][opened] as Texture2D).get_image()
		var corner := Vector2i(frame % per_page % int(effect.grid[0]), frame % per_page / int(effect.grid[0])) * cell
		for x in [600, 800, 1000]:
			var rows := range(cell.y).filter(func(y: int) -> bool: return page.get_pixel(corner.x + x, corner.y + y).a > 0.5)
			tops.append(rows[0])
			bottoms.append(rows[-1])
	tops.sort()
	bottoms.sort()
	return Vector2(tops[tops.size() / 2] - effect.pivot[1], bottoms[bottoms.size() / 2] - effect.pivot[1]) * beam.scale.y + Vector2.ONE * center


## 그림(_process)이 지금 상태를 반영할 때까지.
func _drawn() -> void:
	await process_frame
	await process_frame


func _test_fl() -> void:
	# 1. 아래 + SKILL(A) → FL. 첫 구간은 바라보는 방향으로 똑바로, 맞은 보스는 그 자리에 고정
	await _setup(900.0)
	var fl: Attack = _player.skill_down_a
	var hp: int = _boss.health.hp
	Input.action_press("player_command_down")
	await _tap("player_skill")
	Input.action_release("player_command_down")
	_check("A 아래 SKILL → FL", _player.attack == fl)
	var beam: Projectile = await _wait_projectile(&"FL")
	if beam == null:
		_check("FL 빛이 나감", false)
		return
	_check("FL 첫 구간은 앞으로 똑바로 (%s → %s)" % [beam.points[0], beam.points[1]], beam.points[0].y == beam.points[1].y and beam.points[1].x > 1270.0)
	var took: Array[int] = []
	_boss.hurtbox.hit_received.connect(func(hitbox: HitboxComponent, _r: HurtboxComponent.Result) -> void: took.append(hitbox.damage))
	await _until(func() -> bool: return _boss.health.hp < hp, 30)
	var at := _boss.position
	var freed := false
	while beam.step < beam.Step.FADE:
		freed = freed or _boss.state != Fighter.State.HITSTUN
		await _frames(1)
	_check("FL 순회 타격 → 작렬 타격 (%s), 작렬까지 그 자리에 고정" % [took], took.slice(-1) == [fl.burst.damage] and hp - _boss.health.hp == fl.hitbox.damage + fl.burst.damage and not freed and _boss.position.distance_to(at) < 1.0)

	# 2. 빛이 여러 번 지나는 구석의 보스도 한 발에 두 번만 (순회 1 + 작렬 1), 작렬은 항상 같은 시각
	await _setup(1180.0)
	fl = _player.skill_down_a
	fl.orient(1)
	var box := Rect2(2, 2, 1276, 636).grow(0.5)
	var paths: Array[PackedVector2Array] = []
	var plain: Array[PackedVector2Array] = []
	var totals := []
	var burst_ages := []
	for s in range(6) + [0]:
		hp = _boss.health.hp
		fl.rng.seed = s
		fl._on_strike()
		var shot: Projectile = _projectiles(&"FL").back()
		paths.append(shot.points)
		shot.burst.connect(func() -> void: burst_ages.append(shot.age))
		await _until(func() -> bool: return _projectiles(&"FL").is_empty(), 90)
		totals.append(hp - _boss.health.hp)
	_check("FL 한 발에 순회·작렬 한 번씩 %s" % [totals], totals.all(func(d: int) -> bool: return d == fl.hitbox.damage + fl.burst.damage))
	_check("FL 경로 길이와 상관없이 같은 시각에 작렬 %s" % [burst_ages], burst_ages.size() == 7 and burst_ages.all(func(a: int) -> bool: return a == burst_ages[0]))
	_check("FL 같은 시드 = 같은 경로, 다른 시드 = 다른 경로", paths[0] == paths[6] and paths[0] != paths[1])

	# 3. 경로 24발: 반사 횟수, 맵 안, 같은 벽 연속 없음, 완전 무작위보다 고르게
	paths.clear()
	var coverage := Vector2.ZERO
	for s in 24:
		for tuned in [true, false]:
			var rng := RandomNumberGenerator.new()
			rng.seed = s
			var path := FLPath.generate(Vector2(365, 535), 1, box.grow(-0.5), fl.bounces, deg_to_rad(fl.bounce_spread_deg), fl.path_candidates if tuned else 1, fl.path_tries if tuned else 1, rng)
			(paths if tuned else plain).append(path)
			coverage[0 if tuned else 1] += FLPath.measure(path, box).coverage / 24.0
	var sound := func(path: PackedVector2Array) -> bool:
		for i in path.size() - 1:
			var a := path[i]
			var b := path[i + 1]
			if not box.has_point(b) or (a.x == b.x and (a.x < 3.0 or a.x > 1277.0)) or (a.y == b.y and (a.y < 3.0 or a.y > 637.0)):
				return false
		return path.size() == fl.bounces + 2
	_check("FL 경로: 반사 %d번, 맵 안, 같은 벽 연속 없음" % fl.bounces, (paths + plain).all(sound))
	_check("FL 경로가 완전 무작위보다 고르게 퍼짐 (채움 %.2f > %.2f)" % [coverage.x, coverage.y], coverage.x > coverage.y + 0.1)

	# 4. 벽에 붙어 벽 쪽으로 쏴도 (손끝은 벽 속) 경로는 맵 안
	_player.position.x = 1250.0
	await _frames(2)
	fl.orient(1)
	fl._on_strike()
	var near_wall: PackedVector2Array = _projectiles(&"FL").back().points
	_check("FL 벽에 붙어 쏴도 맵 안 %s" % [near_wall], Array(near_wall).all(func(p: Vector2) -> bool: return box.has_point(p)))

	# 5. 순회를 ARC로 받아내면 작렬 없이 사라짐, 피해 없음
	await _setup(700.0)
	fl = _player.skill_down_a
	fl.orient(1)
	hp = _boss.health.hp
	_boss.start_arc()
	await _until(func() -> bool: return _boss.is_arc_active(), 30)
	fl._on_strike()
	await _until(func() -> bool: return _projectiles(&"FL").is_empty(), 10)
	await _frames(20)
	_check("FL을 ARC로 받아냄 → 작렬 없음, 보스 피해 %d" % (hp - _boss.health.hp), hp == _boss.health.hp)

	# 6. 발사 전(선딜)에 끊기면 빛 없음
	await _setup(900.0)
	fl = _player.skill_down_a
	_player.start_attack(fl)
	await _frames(3)
	_player.hurtbox.receive_hit(_boss.o.hitbox)
	await _frames(fl.startup + 5)
	_check("FL 선딜에 끊김 → 빛 없음", _projectiles(&"FL").is_empty())


func _test_sr() -> void:
	# 1. 위 + SKILL(A) → SR: 뛰어올라 판정 첫 프레임에 등 뒤에서 별빛 count개
	await _setup(1200.0)
	var sr: Attack = _player.skill_up_a
	Input.action_press("player_command_up")
	await _tap("player_skill")
	Input.action_release("player_command_up")
	_check("A 위 SKILL → SR", _player.attack == sr)
	await _until(func() -> bool: return not _projectiles(&"SR").is_empty(), 40)
	var stars := _projectiles(&"SR")
	var px := _player.global_position.x
	_check("SR: 뛰어오름 + 등 뒤에서 별빛 %d개" % stars.size(), not _player.is_on_floor() and stars.size() == sr.count and stars.all(func(s: Node2D) -> bool: return s.global_position.x < px))
	var reasons := {}
	for star in stars:
		star.exploded.connect(func(reason: String) -> void: reasons[reason] = reasons.get(reason, 0) + 1)
	await _until(func() -> bool: return _player.state == Fighter.State.FREE)
	_check("SR 시전이 끝나도 별빛은 남음 (%d개)" % _projectiles(&"SR").size(), _projectiles(&"SR").size() == sr.count)
	await _frames(sr.fuse + 5)
	var mines := _projectiles(&"SR").filter(func(s: Node) -> bool: return s.is_mine and not s.exploding)
	_check("SR: 공중 별빛은 시간차 폭발 %s, 바닥 별빛은 지뢰로 남음 (%d개)" % [reasons, mines.size()], reasons.get("시간차", 0) > 0 and not mines.is_empty())
	if not mines.is_empty():
		var hp: int = _boss.health.hp
		_boss.position.x = mines[0].global_position.x
		await _until(func() -> bool: return _boss.health.hp < hp, 20)
		_check("SR 지뢰에 보스가 닿으면 폭발해 맞힘 %s" % [reasons], reasons.get("닿음", 0) > 0 and _boss.health.hp < hp)

	# 2. 날아가는 별빛이 적에 닿으면 시간차 전에 바로 폭발
	await _setup(520.0)
	sr = _player.skill_up_a
	var hp: int = _boss.health.hp
	_player.start_attack(sr)
	await _until(func() -> bool: return not _projectiles(&"SR").is_empty(), 40)
	var early := [false]
	for star in _projectiles(&"SR"):
		star.exploded.connect(func(reason: String) -> void: early[0] = early[0] or (reason == "닿음" and star.lifetime > 0))
	await _until(func() -> bool: return _boss.health.hp < hp, 90)
	_check("SR 별빛이 날아가다 보스에 닿으면 바로 폭발", early[0] and _boss.health.hp < hp)

	# 3. 선딜에 끊기면 별빛 없음
	await _setup(1200.0)
	sr = _player.skill_up_a
	_player.start_attack(sr)
	await _frames(3)
	_player.hurtbox.receive_hit(_boss.o.hitbox)
	await _frames(sr.startup + 5)
	_check("SR 선딜에 끊김 → 별빛 없음", _projectiles(&"SR").is_empty())


func _test_sg() -> void:
	# 1. 궁극기 자원: AO 1타 → 플라인은 준 피해 × ult_gain_dealt, 보스는 받은 피해 × ult_gain_taken
	await _setup(440.0)
	var hp: int = _boss.health.hp
	_player.start_attack(_player.o_a)
	await _until(func() -> bool: return _boss.health.hp < hp, 60)
	var dealt := hp - _boss.health.hp
	_check("ULT 충전: 플라인 %.1f (= %d × %.1f), 보스 %.1f (= %d × %.1f)" % [_player.ult, dealt, _player.ult_gain_dealt, _boss.ult, dealt, _boss.ult_gain_taken],
		is_equal_approx(_player.ult, dealt * _player.ult_gain_dealt) and is_equal_approx(_boss.ult, dealt * _boss.ult_gain_taken))

	# 2. 자원이 모자라면 ULT(A) 안 나감
	await _setup(560.0)
	var sg: Attack = _player.ult_a
	await _tap("player_ult")
	_check("자원 0 → ULT(A) 안 나감", _player.attack == null)
	await _frames(_player.input_buffer_frames + 2)

	# 3. 자원 가득 → SG: 시작할 때 다 씀 → 명중 → 회전(보스 중심, 다단·고정) → 초신성으로 날림, 자원 반환 없음
	#    보스 RIT 확률 100%여도 궁극기 도중엔 RIT 신호가 안 뜸 (RIT으로 탈출 불가)
	_boss.rit_attack = _boss.get_node(^"Combat/RIT")
	_boss.rit_chance_full_hp = 1.0
	_boss.rit_chance_low_hp = 1.0
	_player.fill_ult()
	hp = _boss.health.hp
	await _tap("player_ult")
	_check("자원 가득 → ULT(A) = SG, 자원을 다 씀 (%.0f)" % _player.ult, _player.attack == sg and _player.ult == 0.0)
	var spin: Attack = sg.follow_up
	var nova: Attack = spin.follow_up
	await _until(func() -> bool: return _player.attack == spin, 90)
	_check("SG 첫 별 명중 → 회전 단계", _player.attack == spin and sg.landed)
	var body := (_boss.hurtbox.get_node(^"CollisionShape2D") as Node2D).global_position
	_check("회전 별 중심 = 맞은 보스 몸 중심 (%s / %s)" % [spin.hitbox.global_position, body], spin.hitbox.global_position.distance_to(body) < 1.0)
	var spin_hits := 0
	var last: int = _boss.health.hp
	var at := _boss.position
	var moved := 0.0
	var rit_seen := false
	while _player.attack == spin:
		rit_seen = rit_seen or _boss.rit_signal > 0 or _boss.attack == _boss.rit_attack
		if _boss.health.hp < last:
			spin_hits += 1
			last = _boss.health.hp
		moved = maxf(moved, _boss.position.distance_to(at))
		await _frames(1)
	_check("SG 회전 다단히트 %d타, 보스 고정 (%.1fpx), 별이 줄어듦 (%.2f)" % [spin_hits, moved, spin.hitbox.scale.x], spin_hits >= 4 and moved < 1.0 and spin.hitbox.scale.x < 0.6)
	_check("SG 회전 → 초신성", _player.attack == nova)
	_check("SG 도중 보스 RIT 신호·발동 없음", not rit_seen)
	await _until(func() -> bool: return not _boss.is_on_floor(), 30)
	_check("초신성으로 보스를 날림", not _boss.is_on_floor())
	await _until(func() -> bool: return _player.state == Fighter.State.FREE, 90)
	_check("SG 명중 → 자원 반환 없음, 궁극기 타격으로는 내 자원이 안 참 (%.0f)" % _player.ult, _player.ult == 0.0)

	# 4. 빗나감 → 회전·초신성 없이 끝, 자원 50%만 잃음
	await _setup(1100.0)
	sg = _player.ult_a
	_player.fill_ult()
	_player.start_attack(sg)
	var stages := []
	while _player.state == Fighter.State.ATTACK:
		if stages.is_empty() or stages.back() != String(_player.attack.name):
			stages.append(String(_player.attack.name))
		await _frames(1)
	_check("SG 빗나감 → 후속 없음 %s, 자원 %.0f (50%%만 잃음)" % [stages, _player.ult], stages == ["SG"] and is_equal_approx(_player.ult, 50.0))

	# 5. 선딜에 끊김 → 50% 반환 [임시] (+ 맞아서 찬 자원)
	await _setup(560.0)
	sg = _player.ult_a
	_player.fill_ult()
	_player.start_attack(sg)
	await _frames(5)
	_player.hurtbox.receive_hit(_boss.o.hitbox)
	var expected: float = 50.0 + _boss.o.hitbox.damage * _player.ult_gain_taken
	_check("SG 선딜에 끊김 → 자원 %.1f (= 50 반환 + 맞아서 %.1f)" % [_player.ult, expected - 50.0], _player.attack == null and is_equal_approx(_player.ult, expected))


func _test_nv() -> void:
	# 1. B 스타일 + 자원 가득 → ULT = NV, 시작할 때 다 씀. 보스는 뒤로 가드 중 (GUARD 모드)
	await _setup(440.0)
	_player.style = 1
	_boss.test_behavior.mode = 3
	await _frames(3)
	var nv: Attack = _player.ult_b
	_player.fill_ult()
	var hp: int = _boss.health.hp
	await _tap("player_ult")
	_check("자원 가득 → ULT(B) = NV, 자원을 다 씀 (%.0f)" % _player.ult, nv != null and _player.attack == nv and _player.ult == 0.0)
	await _frames(2)  # 그림은 첫 tick에서 켜진다
	_check("NV 선딜: 머리 위 모으기", nv.startup_visual.visible and not nv.visual.visible)
	await _until(func() -> bool: return nv.phase == Attack.Phase.ACTIVE, 100)
	var box := (nv.hitbox.get_node(^"CollisionShape2D").shape as RectangleShape2D).size
	_check("NV 판정: 빛기둥 (세로 %.0f > 가로 %.0f), 그림이 켜짐" % [box.y, box.x], box.y > box.x * 2.0 and nv.visual.visible)
	await _until(func() -> bool: return _boss.health.hp < hp, 20)
	_check("가드 중인 보스도 뚫음 (-%d HP) → 무적 다운, 자세 0" % [hp - _boss.health.hp],
		not _boss.last_guarded and hp - _boss.health.hp >= nv.hitbox.damage and _boss._down and _boss.posture.posture == 0.0)
	await _until(func() -> bool: return not _boss.is_on_floor(), 30)
	_check("NV로 보스를 띄움", not _boss.is_on_floor())

	# 2. 빗나감 → 자원 반환 없음
	await _setup(1100.0)
	_player.style = 1
	_player.fill_ult()
	_player.start_attack(_player.ult_b)
	await _until(func() -> bool: return _player.state == Fighter.State.FREE, 200)
	_check("NV 빗나감 → 자원 반환 없음 (%.0f)" % _player.ult, _player.ult == 0.0)


func _projectiles(id: StringName) -> Array:
	return _level.get_node(^"Projectiles").get_children().filter(func(p: Node) -> bool: return p is Projectile and p.skill_id == id and not p.is_queued_for_deletion())


func _wait_projectile(id: StringName) -> Projectile:
	for i in 60:
		var found := _projectiles(id)
		if not found.is_empty():
			return found[0]
		await _frames(1)
	return null


## 실제 아레나(벽·바닥·천장 사각형 + Projectiles 컨테이너). 플라인 (320) A 스타일, 보스 boss_x.
func _setup(boss_x: float) -> void:
	if _level:
		_level.queue_free()
		await _frames(2)
	_level = load("res://levels/arena/arena.tscn").instantiate()
	root.add_child(_level)
	_player = _level.get_node(^"Actors/Player")
	_boss = _level.get_node(^"Actors/Boss")
	_player.rit_attack = null
	_boss.rit_attack = null
	_boss.test_behavior.recounter_chance = 0.0
	_boss.test_behavior.mode = 0  # 테스트 행동 명시 (보스 기본은 AI)
	_player.style = 0
	_player.position = Vector2(320, 638)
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
		print("[ASkillTest] 실패: %s" % label)
