extends SceneTree

## STEP 3 A 스타일 스킬 자가검사 (실제 아레나 사각형 안에서):
##   BZ - 광선 판정 = 그림 범위, 맵 끝 가까이의 적도 맞음, 맞은 적은 제자리 고정(공중 포함),
##        정상 종료·강제 중단(ARC 캔슬 / 시전자 피격) 모두에서 구속이 풀림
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
