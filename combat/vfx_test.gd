extends SceneTree

## STEP 7A 공통 VFX 자가검사 (실제 아레나): 한 번 재생 후 사라짐, 히트스톱 정지 선택, 대상 추적, 앞/뒤 레이어,
## 기술 판정 첫 프레임에 뜨는 이펙트(판정 범위와 같은 자리), 맞힘 터짐, 가드 스파크, 대시 잔상, 상태 표시(ARC·SBS·아머),
## 루프 이펙트가 다시 켜지면 처음부터, 화면 흔들림, RIT 속임수 공개 연출(정지·어둠·패링 불꽃·소리 → 그 뒤 순간이동).
## 실행: godot --path . --headless -s res://combat/vfx_test.gd

var _ok := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var level: Node = load("res://levels/arena/arena.tscn").instantiate()
	root.add_child(level)
	var player: PlayableFighter = level.get_node(^"Actors/Player")
	var boss: PlayableFighter = level.get_node(^"Actors/Boss")
	var effects: Node = level.get_node(^"Effects")
	var camera: ShakeCamera = level.get_node(^"ShakeCamera")
	for fighter: PlayableFighter in [player, boss]:
		fighter.rit_chance_full_hp = 0.0
		fighter.rit_chance_low_hp = 0.0
		fighter.test_behavior.mode = 0
	player.position = Vector2(400, 638)
	boss.position = Vector2(480, 638)
	player.set_facing(1)
	await _frames(3)

	# 1. 플라인 BO4: 판정 첫 프레임에 사선 빛줄기가 BO4의 자식(따라감)으로, 판정 범위 자리에 (BO 1~3타의 궤적은 몸 그림에 있다)
	var bo: Attack = player.get_node(^"Combat/BO4")
	player.start_attack(bo)
	await _until(func() -> bool: return _child_of(bo, ShapeVfx) != null, 30)
	var slash := _child_of(bo, ShapeVfx) as ShapeVfx
	var shape := bo.hitbox.get_node(^"CollisionShape2D") as CollisionShape2D
	var hit_rect := Rect2(bo.hitbox.position - shape.shape.size / 2.0, shape.shape.size)
	_check("BO4 판정 첫 프레임 → 사선 빛줄기 (판정 %s = 그림 범위 %s)" % [hit_rect, slash.reach() if slash else Rect2()],
			slash != null and slash.shape == ShapeVfx.Shape.DIAGONAL and bo.phase == Attack.Phase.ACTIVE and slash.reach().is_equal_approx(hit_rect))

	# 2. 맞힘: 보스에 플라인 스파클 시트 + 프리즘 터짐 (Effects에 고정)
	await _until(func() -> bool: return bo.landed, 10)
	await _frames(1)
	var impact := _scene_in(effects, player.impact_effect) as ShapeVfx
	_check("맞힘 → 터짐 + 시트 스파크가 Effects에", impact != null and _scene_in(effects, player.hit_effect) != null and impact.look == Vfx.Look.PRISM)

	# 3. 히트스톱 정지 선택: 베기 잔상(freeze)은 히트스톱 동안 시간이 멈추고, 터짐(안 멈춤)은 계속 흐른다
	player.hitstop = 20
	var slash_age := slash.age
	var impact_age := impact.age
	await _frames(5)
	_check("히트스톱 중: 베기 잔상 멈춤 (%.3f → %.3f) / 터짐은 흐름 (%.3f → %.3f)" % [slash_age, slash.age, impact_age, impact.age],
			is_equal_approx(slash.age, slash_age) and impact.age > impact_age)
	player.hitstop = 0

	# 4. 한 번 재생하고 사라짐
	var ids := [slash.get_instance_id(), impact.get_instance_id()]
	await _until(func() -> bool: return not is_instance_id_valid(ids[0]) and not is_instance_id_valid(ids[1]), 60)
	_check("한 번 재생 후 사라짐", not is_instance_id_valid(ids[0]) and not is_instance_id_valid(ids[1]))

	# 5. 가드 → 내 몸에 붙은 스파크 (앞 레이어), 공격이 오는 쪽(오른쪽)을 향함
	await _until(func() -> bool: return player.state == Fighter.State.FREE and boss.state == Fighter.State.FREE, 120)
	player.position = Vector2(400, 638)
	boss.position = Vector2(520, 638)
	boss.start_attack(boss.o)
	await _until(func() -> bool: return boss.attack.frame >= boss.attack.startup - 1, 40)
	Input.action_press(&"player_move_left")  # 뒤로 가드 (일찍 누르면 걸어서 멀어짐)
	await _until(func() -> bool: return player.state == Fighter.State.GUARDSTUN, 20)
	var shield := _scene_in(player, player.guard_effect) as Vfx
	_check("가드 → 몸을 따라가는 가드 스파크 (앞, 오른쪽을 향함)", shield != null and shield.z_index > 0 and shield.scale.x > 0.0)
	Input.action_release(&"player_move_left")
	_check("보스 O 판정 → 주먹 이펙트 (FLAME)", (_child_of(boss.o, ShapeVfx) as ShapeVfx) != null and (_child_of(boss.o, ShapeVfx) as ShapeVfx).look == Vfx.Look.FLAME)

	# 6. 대시 잔상: 몸 뒤 레이어, 제자리에 남음
	await _until(func() -> bool: return player.state == Fighter.State.FREE and player.dash_cooldown_left == 0, 120)
	player.position = Vector2(200, 638)
	player.start_dash(-1)
	await _frames(2)
	var ghost := _child_of(effects, Afterimage) as Afterimage
	_check("대시 → 잔상이 Effects에 (뒤 레이어)", ghost != null and ghost.z_index < 0)
	var ghost_x := ghost.global_position.x if ghost else 0.0
	await _frames(3)
	_check("잔상은 제자리 (%.0f → %.0f), 몸은 이동 (%.0f)" % [ghost_x, ghost.global_position.x if is_instance_valid(ghost) else -1.0, player.global_position.x],
			is_instance_valid(ghost) and is_equal_approx(ghost.global_position.x, ghost_x) and player.global_position.x < ghost_x - 30.0)

	# 7. 상태 표시: ARC(받아냄 구간), SBS, 보스 아머(IF 선딜)
	await _until(func() -> bool: return player.state == Fighter.State.FREE, 60)
	var arc_aura := player.get_node(^"ArcAura") as CanvasItem
	var sbs_aura := player.get_node(^"SbsAura") as CanvasItem
	_check("평소엔 상태 표시 꺼짐", not arc_aura.visible and not sbs_aura.visible)
	player.start_arc()
	await _until(func() -> bool: return player.is_arc_active(), 20)
	await _frames(1)
	_check("ARC 받아냄 구간 → ARC 고리", arc_aura.visible)
	await _until(func() -> bool: return player.state != Fighter.State.ARC, 120)
	await _frames(1)
	_check("ARC 끝 → 꺼짐", not arc_aura.visible)
	player.posture.add(player.posture.max_posture)
	await _frames(2)
	_check("SBS → 남은 시간 고리", player.state == Fighter.State.SBS and sbs_aura.visible)
	await _until(func() -> bool: return player.state != Fighter.State.SBS, 200)
	await _frames(1)
	_check("SBS 끝 → 꺼짐", not sbs_aura.visible)
	var armor_aura := boss.get_node(^"ArmorAura") as CanvasItem
	await _until(func() -> bool: return boss.state == Fighter.State.FREE, 120)
	var inferno: Attack = boss.get_node(^"Combat/IF")
	boss.start_attack(inferno)
	await _frames(2)
	_check("보스 IF 선딜(슈퍼아머) → 아머 테두리", armor_aura.visible and inferno.current_armor() > 0)
	await _until(func() -> bool: return inferno.current_armor() == 0, 60)
	await _frames(1)
	_check("아머 꺼지면 테두리도 꺼짐", not armor_aura.visible)

	# 8. 루프 이펙트(선딜 표시)는 다시 켜질 때 처음부터: 보스 BT 모으기
	await _until(func() -> bool: return boss.state == Fighter.State.FREE, 120)
	var burst: Attack = boss.get_node(^"Combat/BT")
	var charge := burst.startup_visual as Vfx
	boss.start_attack(burst)
	await _frames(10)
	var first_age := charge.age
	await _until(func() -> bool: return boss.state == Fighter.State.FREE, 300)
	burst.cooldown_left = 0
	boss.start_attack(burst)
	await _frames(4)  # attack_tempo > 1이면 첫 틱을 건너뛸 수 있다
	_check("BT 모으기: 선딜 동안 켜짐, 다시 켜지면 처음부터 (%.3f → %.3f)" % [first_age, charge.age], charge.visible and first_age > 0.1 and charge.age < first_age)

	# 9. 화면 흔들림: 큰 사건에 흔들리고 곧 멈춤
	ShakeCamera.big(self)
	await process_frame
	await process_frame
	_check("큰 사건 → 화면 흔들림 (%.1f px)" % camera.offset.length(), camera.offset.length() > 0.0)
	await _frames(40)
	_check("흔들림은 곧 멈춤", camera.offset.length() < 0.01)

	# 10. RIT 연출 (디렉터 2026-12-07): 맞은 척 동안엔 조용, 속임수가 드러나는 순간 양쪽 정지 + 어둠 + 패링 불꽃 + 소리,
	#     순간이동은 정지가 끝난 뒤
	await _until(func() -> bool: return boss.state == Fighter.State.FREE and player.state == Fighter.State.FREE, 300)
	player.position = Vector2(400, 638)
	boss.position = Vector2(480, 638)
	await _frames(2)
	player.hurtbox.receive_hit(boss.o.hitbox)
	await _until(func() -> bool: return player.hitstop == 0 and boss.hitstop == 0, 30)
	player.rit_signal = 10
	var start_x := player.position.x
	_check("RIT 시작", player.start_rit())
	var reveal: int = player._rit_reveal_frame()
	var feint_quiet := true
	while player.attack == player.rit_attack and player.rit_attack.frame < reveal:
		feint_quiet = feint_quiet and _scene_in(player, player.arc_cancel_effect) == null and _scene_in(player, player.rit_parry_effect) == null
		await _frames(1)
	await _frames(1)
	var parry := _scene_in(player, player.rit_parry_effect) as ShapeVfx
	var sound := false
	for child in effects.get_children():
		sound = sound or (child is AudioStreamPlayer and child.stream == player.rit_sfx)
	_check("맞은 척(%d프레임) 동안엔 연출 없음" % (reveal - 1), feint_quiet)
	_check("속임수가 드러나는 순간: 양쪽 정지 (플라인 %d / 보스 %d, 기준 %d)" % [player.hitstop, boss.hitstop, player.rit_freeze],
			player.hitstop >= player.rit_freeze - 2 and boss.hitstop >= player.rit_freeze - 2)
	_check("어둠 + 패링 불꽃(보스 쪽을 향함) + RIT 소리", _scene_in(player, player.arc_cancel_effect) != null and parry != null and parry.scale.x > 0.0 and sound)
	_check("정지 동안엔 아직 순간이동 안 함 (%.0f)" % player.position.x, is_equal_approx(player.position.x, start_x))
	await _until(func() -> bool: return player.position.x > boss.position.x, 60)
	_check("정지가 끝난 뒤 보스 뒤로 순간이동 (%.0f > %.0f)" % [player.position.x, boss.position.x], player.position.x > boss.position.x)
	var trail := 0
	for child in effects.get_children():
		if child.scene_file_path == player.hit_effect.resource_path and child.global_position.x > start_x and child.global_position.x < player.position.x:
			trail += 1
	_check("이동 경로에 반짝임 %d개 (기준 %d)" % [trail, player.rit_trail_sparkles], trail == player.rit_trail_sparkles and trail > 0)

	level.queue_free()
	print("[VfxTest] OK" if _ok else "[VfxTest] FAIL")
	quit(0 if _ok else 1)


func _child_of(node: Node, type: Variant) -> Node:
	for child in node.get_children():
		if is_instance_of(child, type):
			return child
	return null


func _scene_in(container: Node, scene: PackedScene) -> Node:
	for child in container.get_children():
		if child.scene_file_path == scene.resource_path:
			return child
	return null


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
		print("[VfxTest] 실패: %s" % label)
