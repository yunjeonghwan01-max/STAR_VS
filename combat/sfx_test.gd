extends SceneTree

## STEP 7B 효과음 자가검사 (실제 아레나, 소리는 못 들음 — 언제·무엇이·어느 버스로 울리는지만):
## 버스(SFX + Master 리미터), 판정 첫 프레임 휘두름 소리, 맞힘 소리는 판정 결과로(가드면 안 울림), 강한 타격이 더 크고 낮게,
## 겹침 제한(같은 프레임 중복 무시·동시 최대 수), 다 울리면 사라짐, 대시(보스는 낮게), ARC 캔슬.
## 실행: godot --path . --headless -s res://combat/sfx_test.gd

var _ok := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var sfx_bus := AudioServer.get_bus_index(&"SFX")
	_check("SFX 버스 → Master, Master에 리미터", sfx_bus > 0 and AudioServer.get_bus_send(sfx_bus) == &"Master"
			and AudioServer.get_bus_effect_count(0) > 0 and AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter)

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
	boss.position = Vector2(480, 638)
	player.set_facing(1)
	await _frames(3)

	# 1. BO 판정 첫 프레임에 휘두름 소리 (SFX 버스, Effects에)
	var bo: Attack = player.get_node(^"Combat/BO")
	player.start_attack(bo)
	await _until(func() -> bool: return bo.phase == Attack.Phase.ACTIVE, 30)
	var swing := _voice(effects, bo.active_sfx)
	_check("BO 판정 첫 프레임 → 휘두름 소리 (SFX 버스)", swing != null and swing.bus == &"SFX" and swing.playing)

	# 2. 맞힘 소리는 판정 결과로
	await _until(func() -> bool: return bo.landed, 10)
	var hit := _voice(effects, player.impact_sfx)
	_check("BO 맞힘 → 플라인 맞힘 소리", hit != null and hit.playing)

	# 3. 다 울리면 사라짐
	var ids := [swing.get_instance_id() if swing else 0, hit.get_instance_id() if hit else 0]
	await _until(func() -> bool: return not is_instance_id_valid(ids[0]) and not is_instance_id_valid(ids[1]), 120)
	_check("다 울린 소리는 사라짐", not is_instance_id_valid(ids[0]) and not is_instance_id_valid(ids[1]))

	# 4. 강한 타격(히트스톱 김)은 더 크고 낮게 — 공식 그대로 두 세기를 비교
	var weak := Sfx.play(player.impact_sfx, player, minf(3.0 / 2.0 - 8.0, 0.0), 1.1 - 3.0 / 80.0)
	await _frames(Sfx.MIN_GAP_FRAMES)
	var strong := Sfx.play(player.impact_sfx, player, minf(16.0 / 2.0 - 8.0, 0.0), 1.1 - 16.0 / 80.0)
	_check("강한 타격 소리가 더 크고 낮다", weak and strong and strong.volume_db > weak.volume_db and strong.pitch_scale < weak.pitch_scale)

	# 5. 겹침 제한: 같은 프레임 중복은 무시, 동시에 MAX_VOICES개까지
	await _frames(Sfx.MIN_GAP_FRAMES)
	var first := Sfx.play(boss.impact_sfx, boss)
	_check("같은 프레임에 같은 소리 두 번 → 두 번째 무시", first != null and Sfx.play(boss.impact_sfx, boss) == null)
	for i in Sfx.MAX_VOICES + 2:
		await _frames(Sfx.MIN_GAP_FRAMES)
		Sfx.play(boss.impact_sfx, boss)
	await process_frame
	_check("같은 소리는 동시에 %d개까지 (%d)" % [Sfx.MAX_VOICES, _voices(effects, boss.impact_sfx)], _voices(effects, boss.impact_sfx) <= Sfx.MAX_VOICES)

	# 6. 가드당한 공격은 맞힘 소리 없음
	await _until(func() -> bool: return player.state == Fighter.State.FREE and boss.state == Fighter.State.FREE, 120)
	await _until(func() -> bool: return _voices(effects, boss.impact_sfx) == 0, 120)
	player.position = Vector2(400, 638)
	boss.position = Vector2(520, 638)
	boss.start_attack(boss.o)
	await _until(func() -> bool: return boss.attack.frame >= boss.attack.startup - 1, 40)
	Input.action_press(&"player_move_left")
	await _until(func() -> bool: return player.state == Fighter.State.GUARDSTUN, 20)
	await _frames(1)
	_check("가드 → 보스 맞힘 소리 안 울림", player.state == Fighter.State.GUARDSTUN and _voices(effects, boss.impact_sfx) == 0)
	Input.action_release(&"player_move_left")

	# 7. 대시 소리: 플라인은 원래 높이, 보스는 shared_sfx_pitch만큼 낮게 (같은 소리)
	await _until(func() -> bool: return _ready_to_dash(player) and _ready_to_dash(boss), 120)
	player.position = Vector2(200, 638)
	boss.position = Vector2(700, 638)
	player.start_dash(-1)
	var plyin_dash := _voice(effects, player.dash_sfx)
	await _frames(Sfx.MIN_GAP_FRAMES)
	boss.start_dash(1)
	var boss_dash := _last_voice(effects, boss.dash_sfx)
	_check("대시 소리: 보스가 더 낮다 (%.2f / %.2f)" % [plyin_dash.pitch_scale if plyin_dash else 0.0, boss_dash.pitch_scale if boss_dash else 0.0],
			plyin_dash and boss_dash and boss_dash != plyin_dash and boss_dash.pitch_scale < plyin_dash.pitch_scale)

	# 8. 콤보 중 ARC 캔슬 → 캔슬 소리
	await _until(func() -> bool: return player.state == Fighter.State.FREE and boss.state == Fighter.State.FREE, 120)
	player.position = Vector2(400, 638)
	boss.position = Vector2(480, 638)
	player.set_facing(1)
	player.start_attack(bo)
	await _until(func() -> bool: return bo.landed and bo.cancelable, 40)
	player.start_arc()
	_check("맞힌 BO를 ARC로 캔슬 → 캔슬 소리", player.state == Fighter.State.ARC and _voice(effects, player.arc_cancel_sfx) != null)

	level.queue_free()
	# 울리던 소리가 오디오 서버에서 풀릴 때까지 (믹스 스레드는 실제 시간으로 돈다 — 곧바로 끝내면 종료 때 참조가 남았다는 경고)
	for i in 5:
		OS.delay_msec(30)
		await process_frame
	print("[SfxTest] OK" if _ok else "[SfxTest] FAIL")
	quit(0 if _ok else 1)


func _ready_to_dash(fighter: Fighter) -> bool:
	return fighter.state == Fighter.State.FREE and fighter.dash_cooldown_left == 0


func _voice(container: Node, stream: AudioStream) -> AudioStreamPlayer:
	for child in container.get_children():
		if child is AudioStreamPlayer and child.stream == stream and not child.is_queued_for_deletion():
			return child
	return null


func _last_voice(container: Node, stream: AudioStream) -> AudioStreamPlayer:
	var found: AudioStreamPlayer = null
	for child in container.get_children():
		if child is AudioStreamPlayer and child.stream == stream and not child.is_queued_for_deletion():
			found = child
	return found


func _voices(container: Node, stream: AudioStream) -> int:
	var count := 0
	for child in container.get_children():
		if child is AudioStreamPlayer and child.stream == stream and not child.is_queued_for_deletion():
			count += 1
	return count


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
		print("[SfxTest] 실패: %s" % label)
