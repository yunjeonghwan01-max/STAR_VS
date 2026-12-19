extends SceneTree

## LAB 시트 재생기(SheetClip · SheetVfx · Attack.body_sheet) 자가검사. 시험용 채택본: combat/effects/sheet_fixture.
## 1) 프레임 계산 (fit / once / loop / end)  2) 잘못된 연결은 이유를 말함
## 3) 실제 아레나, 두 캐릭터 같은 코드: 몸·이펙트가 매 틱 계산과 같음, 히트스톱 정지, 템포, 좌우·발사점, 피격 중단, 원래 몸으로 복귀
## 4) 기술 없이 단독 재생
## 실행: godot --path . --headless -s res://combat/sheet_test.gd

const RELEASE := "res://combat/effects/sheet_fixture/release.json"

## 모든 노드의 _process가 끝난 뒤 알린다 (SceneTree.process_frame은 _process 전에 나와서 한 프레임 전 그림을 보게 된다).
class AfterProcess extends Node:
	signal done
	func _process(_delta: float) -> void:
		done.emit()

var _ok := true
var _after := AfterProcess.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_frames()
	_test_problems()
	_after.process_priority = 1000
	root.add_child(_after)
	var level: Node = load("res://levels/arena/arena.tscn").instantiate()
	root.add_child(level)
	var player: PlayableFighter = level.get_node(^"Actors/Player")
	var boss: PlayableFighter = level.get_node(^"Actors/Boss")
	for fighter: PlayableFighter in [player, boss]:
		fighter.rit_chance_full_hp = 0.0
		fighter.rit_chance_low_hp = 0.0
		fighter.test_behavior.mode = 0
		fighter.set_tempo(Vector4.ONE)
	await _test_fighter(player, boss, player.skill_neutral_a)
	await _test_fighter(boss, player, boss.o)
	await _test_free(level)
	level.queue_free()
	print("[SheetTest] OK" if _ok else "[SheetTest] FAIL")
	quit(0 if _ok else 1)


func _clip(startup: Array, active: Array, recovery: Array) -> SheetClip:
	var clip := SheetClip.new()
	clip.release = load(RELEASE)
	clip.startup = PackedStringArray(startup)
	clip.active = PackedStringArray(active)
	clip.recovery = PackedStringArray(recovery)
	return clip


func _full() -> SheetClip:
	return _clip(["charge:fit"], ["open:once", "emit:loop", "shrink:end"], ["trail:once"])


func _test_frames() -> void:
	var clip := _full()
	_check("시험용 채택본 열림 (%s)" % clip.problem(), clip.problem() == "" and clip.layer_count() == 2)
	var row := func(phase: Attack.Phase, length: int, hold := false) -> Array:
		return range(length).map(func(i: int) -> int: return clip.frame_at(phase, i, length, hold))
	_same("fit 늘이기", row.call(Attack.Phase.STARTUP, 8), [0, 0, 1, 1, 2, 2, 3, 3])
	_same("fit 줄이기", row.call(Attack.Phase.STARTUP, 2), [0, 2])
	_same("once → loop → end", row.call(Attack.Phase.ACTIVE, 12), [4, 5, 6, 7, 8, 9, 6, 7, 8, 10, 11, 12])
	_same("end보다 짧은 단계도 마지막 장에서 끝남", row.call(Attack.Phase.ACTIVE, 2), [11, 12])
	_same("once 뒤 이펙트는 사라짐", row.call(Attack.Phase.RECOVERY, 5), [13, 14, 15, -1, -1])
	_same("once 뒤 몸은 마지막 장 유지", row.call(Attack.Phase.RECOVERY, 5, true), [13, 14, 15, 15, 15])
	_same("공격 없음", [clip.frame_at(Attack.Phase.NONE, 0, 0)], [-1])
	clip.effect = clip.effect.duplicate()
	clip.effect.fps = 10
	_same("10fps 반복 = 6프레임마다 한 장", [12, 17, 18, 35, 36].map(func(i: int) -> int: return clip.frame_at(Attack.Phase.ACTIVE, i, 100)), [6, 6, 7, 9, 6])


func _test_problems() -> void:
	for bad: Array in [["none:loop"], ["emit:again"], ["emit"], ["open:fit", "emit:loop"], ["shrink:end", "emit:loop"]]:
		_check("잘못된 연결 거절 %s" % [bad], _clip([], bad, []).problem() != "")
	_check("채택본 없음 거절", SheetClip.new().problem() != "")


func _test_fighter(fighter: PlayableFighter, foe: PlayableFighter, attack: Attack) -> void:
	var who := "%s %s" % [fighter.name, attack.name]
	var clip := _full()
	var fx := SheetVfx.new()
	fx.sheet = clip
	fx.follow_point = &"muzzle"
	fx.position = Vector2(18, 0)
	attack.body_sheet = clip
	attack.add_child(fx)
	var sprite := fighter.body_sprite
	var before := Fighter.BODY_SHEET_PROPERTIES.map(func(p: StringName) -> Variant: return sprite.get(p))
	var restored := func() -> bool: return before == Fighter.BODY_SHEET_PROPERTIES.map(func(p: StringName) -> Variant: return sprite.get(p))
	fighter.position = Vector2(1000, 638)
	foe.position = Vector2(200, 638)
	await _settle(fighter)

	# 매 틱: 몸·이펙트 = 계산값. 왼쪽을 봄 → 발사점 (앞 3, 위 7) + 앞 18이 왼쪽으로
	fighter.set_facing(-1)
	fighter.start_attack(attack)
	var wrong := PackedStringArray()
	var seen := {}
	while fighter.attack == attack:
		await _tick()
		if fighter.attack != attack:
			break
		var want := clip.frame_of(attack)
		var body := clip.frame_of(attack, true)
		seen[want] = true
		if fx.frame != want or fx.visible != (want >= 0) or sprite.region_rect != _region(body) or sprite.texture.resource_path.get_file() != "main_%d.png" % (body / 8):
			wrong.append("%s %d" % [Attack.Phase.keys()[attack.phase], attack.phase_frame()])
		if want >= 4 and want >= 0 and not fx.position.is_equal_approx(Vector2(-21, -7)):
			wrong.append("발사점 %s" % fx.position)
		if want >= 0 and fx.scale.x != -1.0:
			wrong.append("방향")
	_check("%s: 매 틱 몸·이펙트 = 공격 단계 %s" % [who, wrong.slice(0, 5)], wrong.is_empty() and seen.has(0) and seen.has(12) and seen.has(13))
	await _tick()
	_check("%s: 끝나면 이펙트 꺼짐, 몸 복귀 (%s)" % [who, fighter.animation_player.assigned_animation], not fx.visible and restored.call() and fighter.animation_player.assigned_animation == (&"idle_b" if fighter.animation_player.has_animation(&"idle_b") else &"idle"))

	# 히트스톱: 둘 다 그 장에서 멈췄다가 이어짐
	await _start(fighter, attack)
	await _until(func() -> bool: return attack.phase == Attack.Phase.ACTIVE)
	await _tick()
	fighter.hitstop = 12
	var held := [fx.frame, sprite.region_rect]
	for i in 10:
		await _tick()
		_check("%s: 히트스톱 정지" % who, [fx.frame, sprite.region_rect] == held and fx.visible)
	await _until(func() -> bool: return fx.frame != held[0])

	# 피격 중단: 이펙트 즉시 꺼짐, 몸은 경직 그림으로 (히트스톱 중에도)
	fighter.hurtbox.receive_hit((foe.o_b if foe.name == &"Player" else foe.o).hitbox)
	await _tick()
	_check("%s: 피격 → 이펙트 꺼짐, 경직 그림 (%s)" % [who, fighter.animation_player.assigned_animation], fighter.state == Fighter.State.HITSTUN and not fx.visible and restored.call() and fighter.animation_player.assigned_animation in [&"hit", &"launch"])

	# 템포 2배: 같은 장이 두 틱씩 (맞으면 히트스톱이 길이에 더해지므로 판정을 끔)
	var shape := attack.hitbox.get_node(^"CollisionShape2D") as CollisionShape2D
	shape.disabled = true
	await _settle(fighter)
	fighter.set_tempo(Vector4(1, 1, 2, 1))
	await _start(fighter, attack)
	var from := Engine.get_physics_frames()
	while fighter.attack == attack:
		await _tick()
		if fighter.attack == attack and fx.frame != clip.frame_of(attack):
			_check("%s: 템포 2배에서도 같은 장" % who, false)
	var ticks := Engine.get_physics_frames() - from
	_check("%s: 템포 2배 → 두 배 길이 (%d틱 / %df)" % [who, ticks, attack.total_frames()], absi(int(ticks) - attack.total_frames() * 2) <= 3)
	fighter.set_tempo(Vector4.ONE)
	shape.disabled = false

	# 같은 pose를 쓰는 옛 3장 방식이 바로 이어져도 원래 그림
	await _start(fighter, attack)
	await _tick()
	attack.body_sheet = null
	await _tick()
	_check("%s: LAB 그림이 없으면 pose 3장 (%s)" % [who, sprite.texture.resource_path.get_file()], restored.call() and sprite.texture.resource_path.begins_with("res://assets/") and sprite.frame == attack.phase - Attack.Phase.STARTUP)
	fx.queue_free()
	await _settle(fighter)


func _test_free(level: Node) -> void:
	var fx := SheetVfx.new()
	fx.sheet = _clip([], [], [])
	level.add_child(fx)
	await _tick()
	_check("단독 재생: 시트 길이만큼 (%.3f초)" % fx.duration, is_equal_approx(fx.duration, 16.0 / 60.0) and fx.visible and fx.frame >= 0)
	var id := fx.get_instance_id()
	await _until(func() -> bool: return not is_instance_id_valid(id))
	_check("단독 재생 → 사라짐", not is_instance_id_valid(id))


func _region(frame: int) -> Rect2:
	return Rect2(frame % 8 % 4 * 8, frame % 8 / 4 * 10, 8, 10)


func _start(fighter: PlayableFighter, attack: Attack) -> void:
	attack.cooldown_left = 0
	_check("%s 시작" % attack.name, fighter.start_attack(attack))


func _settle(fighter: PlayableFighter) -> void:
	await _until(func() -> bool: return fighter.state == Fighter.State.FREE and fighter.is_on_floor() and fighter.hitstop == 0)
	await _tick()


## 물리 한 틱 + 그 뒤 그리기 처리(_process)까지.
func _tick() -> void:
	await physics_frame
	await _after.done


func _until(condition: Callable, limit := 400) -> void:
	for i in limit:
		if condition.call():
			return
		await _tick()
	_check("시간 초과 대기", false)


func _same(label: String, got: Array, want: Array) -> void:
	_check("%s %s ≠ %s" % [label, got, want], got == want)


func _check(label: String, condition: bool) -> void:
	if not condition:
		_ok = false
		print("[SheetTest] 실패: %s" % label)
