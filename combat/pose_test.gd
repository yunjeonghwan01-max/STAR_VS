extends SceneTree

## 공격 자세 자가검사 (roadmap M2 "공격 중 서 있기만 하는 기술 0").
## 1) 두 캐릭터의 모든 Attack에 pose가 있고 그 애니메이션이 AnimationPlayer에 있다 (누락은 기술 이름으로 실패).
## 2) 실제 아레나: 장 = 공격 단계(선딜 0 / 판정 1 / 후딜 2), 공격 중 맞으면 자세가 남지 않고 경직 애니로, 끝나면 idle.
## 실행: godot --path . --headless -s res://combat/pose_test.gd

var _ok := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var level: Node = load("res://levels/arena/arena.tscn").instantiate()
	root.add_child(level)
	var player: PlayableFighter = level.get_node(^"Actors/Player")
	var boss: PlayableFighter = level.get_node(^"Actors/Boss")

	# 1. 배정 누락
	for fighter: PlayableFighter in [player, boss]:
		var missing := PackedStringArray()
		for node in fighter.get_node(^"Combat").get_children():
			if node is Attack and not fighter.animation_player.has_animation(node.pose):
				missing.append("%s(%s)" % [node.name, node.pose])
		_check("%s 자세 누락 없음 %s" % [fighter.name, missing], missing.is_empty())

	# 2. 장 = 단계
	for fighter: PlayableFighter in [player, boss]:
		fighter.rit_chance_full_hp = 0.0
		fighter.rit_chance_low_hp = 0.0
		fighter.test_behavior.mode = 0
		fighter.set_tempo(Vector4.ONE)
	player.position = Vector2(200, 638)
	boss.position = Vector2(1000, 638)
	await _frames(3)
	var bo: Attack = player.get_node(^"Combat/BO")
	var ao: Attack = player.get_node(^"Combat/AO")  # 몸 그림(body_sheet)이 없는 기술 — 있는 기술은 sheet_test
	var sprite: Sprite2D = player.get_node(^"Visual/Sprite2D")
	player.start_attack(ao)
	await _frames(1)
	_check("AO 선딜 → cast 0장 (%s %d)" % [player.animation_player.assigned_animation, sprite.frame], player.animation_player.assigned_animation == &"cast" and sprite.frame == 0)
	await _until(func() -> bool: return ao.phase == Attack.Phase.ACTIVE, 30)
	await _frames(1)
	_check("AO 판정 → 1장 (%d)" % sprite.frame, sprite.frame == 1)
	await _until(func() -> bool: return ao.phase == Attack.Phase.RECOVERY, 30)
	await _frames(1)
	_check("AO 후딜 → 2장 (%d)" % sprite.frame, sprite.frame == 2)
	await _until(func() -> bool: return player.state == Fighter.State.FREE, 60)
	await _frames(1)
	_check("끝나면 B 대기 = 검 (%s)" % player.animation_player.assigned_animation, player.style == 1 and player.animation_player.assigned_animation == &"idle_b")
	player.style = 0
	await _frames(1)
	_check("A 대기 = 맨손 (%s)" % player.animation_player.assigned_animation, player.animation_player.assigned_animation == &"idle")
	player.style = 1
	Input.action_press(&"player_move_right")
	await _frames(2)
	_check("B 걷기 = 검 (%s)" % player.animation_player.assigned_animation, player.animation_player.assigned_animation == &"walk_b")
	Input.action_release(&"player_move_right")
	await _frames(2)
	Input.action_press(&"player_move_right")  # 빠르게 두 번 = 달리기
	await _frames(2)
	_check("B 달리기 = 검 (%s)" % player.animation_player.assigned_animation, player.animation_player.assigned_animation == &"run_b")
	Input.action_release(&"player_move_right")
	await _frames(2)

	# 3. 공격 중 맞음 → 자세 대신 경직 애니
	player.start_attack(bo)
	await _frames(1)
	player.hurtbox.receive_hit(boss.o.hitbox)
	await _frames(2)
	_check("공격 중 피격 → hit (%s)" % player.animation_player.assigned_animation, player.state == Fighter.State.HITSTUN and player.animation_player.assigned_animation == &"hit")

	# 4. 보스도 같은 규칙
	await _until(func() -> bool: return boss.state == Fighter.State.FREE, 60)
	boss.start_attack(boss.o)
	await _frames(1)
	_check("보스 O → punch (%s)" % boss.animation_player.assigned_animation, boss.animation_player.assigned_animation == &"punch")

	level.queue_free()
	print("[PoseTest] OK" if _ok else "[PoseTest] FAIL")
	quit(0 if _ok else 1)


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
		print("[PoseTest] 실패: %s" % label)
