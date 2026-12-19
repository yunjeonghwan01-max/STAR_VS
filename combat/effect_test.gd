extends SceneTree

## STEP 5 상태 이펙트 자가검사 (실제 아레나): 맞히면 맞힌 쪽 별이 Effects 컨테이너에 떴다가 사라짐, 가드엔 없음,
## 경직 애니(땅 hit / 뜨는 중 launch), SBS 동안만 머리 위 별, ARC 진입·RIT 신호 이펙트(몸에 붙음), 콤보 중 ARC 캔슬 정지, 보스 페이즈 각성 폭발 + 코트 불(페이즈마다 하나만).
## 실행: godot --path . --headless -s res://combat/effect_test.gd

var _ok := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var level: Node = load("res://levels/arena/arena.tscn").instantiate()
	root.add_child(level)
	var player: PlayableFighter = level.get_node(^"Actors/Player")
	var boss: PlayableFighter = level.get_node(^"Actors/Boss")
	var effects: Node = level.get_node(^"Effects")
	for fighter: PlayableFighter in [player, boss]:
		fighter.rit_chance_full_hp = 0.0
		fighter.rit_chance_low_hp = 0.0
		fighter.test_behavior.mode = 0
	player.position = Vector2(400, 638)
	boss.position = Vector2(520, 638)
	await _frames(3)

	# 보스 O가 플라인을 맞힘 → 보스 💥 스파크
	boss.start_attack(boss.o)
	await _until(func() -> bool: return effects.get_child_count() > 0, 40)
	var spark := effects.get_child(0) as Effect
	_check("맞히면 맞힌 쪽 별이 Effects에 (%s)" % [spark.scene_file_path.get_file() if spark else "-"], spark != null and spark.scene_file_path == boss.hit_effect.resource_path)
	_check("땅에서 경직 → hit 애니 (%s)" % player.animation_player.assigned_animation, player.state == Fighter.State.HITSTUN and player.animation_player.assigned_animation == &"hit")
	player.velocity.y = -300.0  # 뜨는 중이면 launch
	player._play_hitstun_animation()
	_check("뜨는 중 경직 → launch 애니", player.animation_player.assigned_animation == &"launch")
	await _until(func() -> bool: return effects.get_child_count() == 0, 120)
	_check("한 번 재생하고 사라짐", effects.get_child_count() == 0)

	# 가드 → 별 없음
	await _until(func() -> bool: return boss.state == Fighter.State.FREE and player.state == Fighter.State.FREE, 120)
	player.position = Vector2(400, 638)
	boss.position = Vector2(520, 638)
	boss.start_attack(boss.o)
	# 플라인은 사람 조작: 보스 반대쪽(뒤)을 누르면 가드. 선딜 내내 누르면 걸어서 사거리 밖으로 빠지므로 판정 직전에만 누른다
	await _until(func() -> bool: return boss.o.frame >= boss.o.startup - 2, 40)
	Input.action_press(&"player_move_left")
	await _until(func() -> bool: return player.state == Fighter.State.GUARDSTUN, 40)
	await _frames(1)
	_check("가드엔 별 없음", effects.get_child_count() == 0)
	Input.action_release(&"player_move_left")

	# SBS 동안만 머리 위 별
	player.posture.add(player.posture.max_posture)
	await _frames(2)
	_check("SBS → 머리 위 별 켜짐", player.state == Fighter.State.SBS and player.sbs_effect.visible)
	await _until(func() -> bool: return player.state != Fighter.State.SBS, 200)
	await _frames(1)
	_check("SBS 끝 → 꺼짐", not player.sbs_effect.visible)

	# ARC 진입, RIT 신호
	player.start_arc()
	await _frames(1)
	_check("ARC 진입 이펙트", _has(effects, player.arc_entry_effect))
	player.rit_chance_full_hp = 1.0
	player.rit_chance_low_hp = 1.0
	await _until(func() -> bool: return player.state == Fighter.State.FREE and boss.state == Fighter.State.FREE, 120)
	player.position = Vector2(400, 638)
	boss.position = Vector2(520, 638)
	await _until(func() -> bool: return boss.start_attack(boss.o), 60)
	await _until(func() -> bool: return player.rit_signal > 0, 60)
	await _frames(1)
	_check("RIT 신호 번쩍 (몸을 따라감)", _has(player, player.rit_signal_effect))
	_check("RIT 신호 동안 몸 색 고정", player.visual.modulate == player.rit_color)

	# 맞힌 공격을 캔슬해 ARC → 양쪽이 arc_cancel_freeze 동안 멈춤. 헛친 공격 캔슬은 안 멈춤
	player.rit_chance_full_hp = 0.0
	player.rit_chance_low_hp = 0.0
	await _until(func() -> bool: return player.state == Fighter.State.FREE and boss.state == Fighter.State.FREE, 180)
	player.position = Vector2(400, 638)
	boss.position = Vector2(480, 638)
	player.set_facing(1)
	var bo: Attack = player.get_node(^"Combat/BO")
	player.start_attack(bo)
	await _until(func() -> bool: return bo.landed and player.hitstop == 0, 60)
	player.start_arc()
	_check("맞힌 공격 캔슬 ARC → 양쪽 멈춤 (%d / %d)" % [player.hitstop, boss.hitstop], player.state == Fighter.State.ARC and player.hitstop >= player.arc_cancel_freeze and boss.hitstop >= player.arc_cancel_freeze)
	await _until(func() -> bool: return player.state == Fighter.State.FREE and boss.state == Fighter.State.FREE, 180)
	player.position = Vector2(100, 638)
	player.start_attack(bo)
	await _frames(1)
	player.start_arc()
	_check("헛친 공격 캔슬 ARC → 안 멈춤", player.state == Fighter.State.ARC and player.hitstop == 0 and boss.hitstop == 0)

	# 보스 각성: DETONATION → 폭발 + 주황 불, BEYOND → 검붉은 폭발 + 검붉은 불만
	await _until(func() -> bool: return boss.state == Fighter.State.FREE, 120)
	boss.request_phase_step("테스트")
	await _until(func() -> bool: return boss.phase == 1, 60)
	await _frames(1)
	_check("DETONATION 각성 폭발 + 코트 불", _has(effects, boss.detonation_awaken) and boss.detonation_fire.visible and not boss.beyond_fire.visible)
	await _until(func() -> bool: return boss.state == Fighter.State.FREE, 120)
	boss.request_phase_step("테스트")
	await _until(func() -> bool: return boss.phase == 2, 60)
	await _frames(1)
	_check("BEYOND 각성 폭발 + 검붉은 불만", _has(effects, boss.beyond_awaken) and boss.beyond_fire.visible and not boss.detonation_fire.visible)

	level.queue_free()
	print("[EffectTest] OK" if _ok else "[EffectTest] FAIL")
	quit(0 if _ok else 1)


func _has(container: Node, scene: PackedScene) -> bool:
	for child in container.get_children():
		if child.scene_file_path == scene.resource_path:
			return true
	return false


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
		print("[EffectTest] 실패: %s" % label)
