extends SceneTree

## STEP 3 A 스타일 스킬 자가검사 (실제 아레나 사각형 안에서):
##   BZ - 광선 판정 = 그림 범위, 맵 끝 가까이의 적도 맞음, 맞은 적은 제자리 고정(공중 포함),
##        정상 종료·강제 중단(ARC 캔슬 / 시전자 피격) 모두에서 구속이 풀림
##   FL - 첫 구간은 앞으로 똑바로, 맵 끝에서 무작위 각도 반사 4번 → 다음 맵 끝에서 사라짐, 같은 벽 연속 반사 없음,
##        반사마다 다시 맞힐 수 있음, 같은 시드 = 같은 경로, 맞은 적 고정, 발사 전에 끊기면 빛줄기 없음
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
	_level.queue_free()
	print("[ASkillTest] OK" if _ok else "[ASkillTest] FAIL")
	quit(0 if _ok else 1)


func _test_bz() -> void:
	# 1. 판정 범위 = 그림 범위 (플라인 키 1.5배 × 맵 가로)
	await _setup(1200.0)
	var bz: Attack = _player.skill_neutral_a
	var shape := bz.hitbox.get_node(^"CollisionShape2D") as CollisionShape2D
	var hit_rect := Rect2(bz.hitbox.position - shape.shape.size / 2.0, shape.shape.size)
	var poly := (bz.visual as Polygon2D).polygon
	var drawn := Rect2(poly[0], Vector2.ZERO)
	for point in poly:
		drawn = drawn.expand(point)
	_check("BZ 판정 %s = 그림 %s" % [hit_rect, drawn], hit_rect.is_equal_approx(drawn))
	_check("BZ 높이 = 플라인 키(150)의 1.5배, 길이 = 맵 가로(1280)", is_equal_approx(hit_rect.size.y, 225.0) and is_equal_approx(hit_rect.size.x, 1280.0))

	# 2. 중립 SKILL(A) → BZ. 맵 오른쪽 끝 가까이(800px 밖)의 보스도 맞고, 공중에서 맞아도 그 자리에 고정
	var hp: int = _boss.health.hp
	await _tap("player_skill")
	_check("A 중립 SKILL → BZ", _player.attack == bz)
	await _until(func() -> bool: return bz.frame >= bz.startup)
	_boss.position.y = 560.0
	_boss.velocity = Vector2.ZERO
	await _until(func() -> bool: return _boss.health.hp < hp, 10)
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
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE, bz.hitbox.hitstun + 10)
	_check("BZ 정상 종료 → 보스 풀림 (%s)" % Fighter.State.keys()[_boss.state], _boss.state == Fighter.State.FREE)

	# 3. 강제 중단 (ARC 캔슬): 광선 판정이 바로 꺼지고 보스는 곧 풀림
	for interrupt in ["ARC 캔슬", "시전자 피격"]:
		await _setup(1000.0)
		bz = _player.skill_neutral_a
		hp = _boss.health.hp
		_player.start_attack(bz)
		await _until(func() -> bool: return _boss.health.hp < hp)
		await _until(func() -> bool: return _player.hitstop == 0)
		if interrupt == "ARC 캔슬":
			_player.start_arc()
		else:
			_player.hurtbox.receive_hit(_boss.o.hitbox)
		_check("BZ %s → 광선 꺼짐" % interrupt, _player.attack != bz and not bz.hitbox.active and not bz.visual.visible)
		await _until(func() -> bool: return _boss.state == Fighter.State.FREE, bz.hitbox.hitstun + 10)
		_check("BZ %s → 보스 풀림 (%s)" % [interrupt, Fighter.State.keys()[_boss.state]], _boss.state == Fighter.State.FREE)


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
		_check("FL 빛줄기가 나감", false)
		return
	_check("FL 첫 구간은 앞으로 똑바로 %s" % beam.velocity.normalized(), beam.velocity.normalized().is_equal_approx(Vector2.RIGHT))
	await _until(func() -> bool: return _boss.health.hp < hp, 30)
	var at := _boss.position
	await _frames(10)
	_check("FL에 맞은 보스는 그 자리에 고정 (%s)" % Fighter.State.keys()[_boss.state], _boss.state == Fighter.State.HITSTUN and _boss.position.distance_to(at) < 1.0)

	# 2. 반사 24발 (시드 0~23 + 시드 0 한 번 더): 4번 반사 뒤 사라짐, 같은 벽 연속 반사 없음, 반사 때 다시 맞힐 수 있음
	await _setup(900.0)
	fl = _player.skill_down_a
	fl.orient(1)
	var normals := []
	var points := []
	var done := [0]
	var reset_ok := [true]
	var seeds := range(24) + [0]
	for i in seeds.size():
		normals.append([])
		points.append([])
		fl.rng.seed = seeds[i]
		fl._on_strike()
		var shot: Projectile = _projectiles(&"FL").back()
		shot.bounced.connect(func(point: Vector2, normal: Vector2) -> void:
			normals[i].append(normal)
			points[i].append(point)
			reset_ok[0] = reset_ok[0] and shot.hitbox.hit_targets.is_empty())
		shot.tree_exited.connect(func() -> void: done[0] += 1)
	await _until(func() -> bool: return done[0] == seeds.size(), fl.lifetime + 20)
	var counts := normals.map(func(n: Array) -> int: return n.size())
	_check("FL 24발 모두 4번 반사 뒤 맵 끝에서 사라짐 %s" % [counts], counts.all(func(c: int) -> bool: return c == fl.bounces))
	var same_wall := 0
	for n in normals:
		for k in range(1, n.size()):
			if n[k].is_equal_approx(n[k - 1]):
				same_wall += 1
	_check("FL 같은 벽 연속 반사 없음 (%d번)" % same_wall, same_wall == 0)
	_check("FL 반사할 때마다 다시 맞힐 수 있음 (맞힌 대상 기록 초기화)", reset_ok[0])
	_check("FL 같은 시드 = 같은 반사 경로", points[0] == points[seeds.size() - 1] and not points[0].is_empty())
	var spread := normals.any(func(n: Array) -> bool: return n.size() > 1 and not n[1].is_equal_approx(normals[0][1]))
	_check("FL 시드가 다르면 다른 경로 (무작위 각도)", spread)

	# 3. 발사 전(선딜)에 끊기면 빛줄기 없음
	await _setup(900.0)
	fl = _player.skill_down_a
	_player.start_attack(fl)
	await _frames(3)
	_player.hurtbox.receive_hit(_boss.o.hitbox)
	await _frames(fl.startup + 5)
	_check("FL 선딜에 끊김 → 빛줄기 없음", _projectiles(&"FL").is_empty())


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
