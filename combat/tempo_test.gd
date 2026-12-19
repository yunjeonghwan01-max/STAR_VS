extends SceneTree

## 템포 배율 자가검사 (실제 아레나 + 툴킷): 경직·히트스톱 배율(때린 쪽 값), 기술 속도(선딜~후딜 전체), 공중 경직 중 중력, 툴킷 프리셋 순환.
## 실행: godot --path . --headless -s res://combat/tempo_test.gd

var _ok := true
var _player: PlayableFighter
var _boss: PlayableFighter


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var level: Node = load("res://levels/arena/arena.tscn").instantiate()
	root.add_child(level)
	_player = level.get_node(^"Actors/Player")
	_boss = level.get_node(^"Actors/Boss")
	for fighter: PlayableFighter in [_player, _boss]:
		fighter.rit_chance_full_hp = 0.0
		fighter.rit_chance_low_hp = 0.0
		fighter.test_behavior.mode = 0
		fighter.set_tempo(Vector4.ONE)  # 배율 1.0에서 출발 (파일 템포는 바뀔 수 있음)
	await _frames(3)

	# 경직·히트스톱: 보스 O가 플라인을 맞힌 순간의 값 (배율 1.0 / 1.5)
	var base := await _hit_values()
	_boss.hitstun_scale = 1.5
	_boss.hitstop_scale = 1.5
	var scaled := await _hit_values()
	_check("경직 ×1.5 (%d → %d)" % [base.x, scaled.x], scaled.x == roundi(base.x * 1.5))
	_check("맞은 쪽 히트스톱 ×1.5 (%d → %d)" % [base.y, scaled.y], scaled.y == roundi(base.y * 1.5))
	_check("때린 쪽 히트스톱 ×1.5 (%d → %d)" % [base.z, scaled.z], scaled.z == roundi(base.z * 1.5))
	_boss.hitstun_scale = 1.0
	_boss.hitstop_scale = 1.0

	# 기술 속도: 허공에 O — 시작부터 끝까지 틱 수
	var normal := await _attack_ticks(1.0)
	var slow := await _attack_ticks(1.2)
	print("[TempoTest] 보스 O %d틱 → tempo 1.2: %d틱" % [normal, slow])
	_check("기술 속도 ×1.2", absf(float(slow) / normal - 1.2) < 0.06)

	# 에어본 슬로모션: 같은 넉백으로 띄워 다시 같은 높이로 올 때까지 — 거리는 같고 시간만 1/s
	var arc_normal := await _juggle_arc(1.0)
	var arc_slow := await _juggle_arc(0.6)
	print("[TempoTest] 띄움 궤적 %.0fpx/%d틱 → 슬로모션 ×0.6: %.0fpx/%d틱" % [arc_normal.x, arc_normal.y, arc_slow.x, arc_slow.y])
	_check("에어본: 거리 같음", absf(arc_slow.x / arc_normal.x - 1.0) < 0.06)
	_check("에어본: 체공 ×1/0.6", absf(arc_slow.y / arc_normal.y - 1.0 / 0.6) < 0.1)

	# 툴킷 프리셋: 묵직 → 아주 묵직 → 파일값
	var toolkit: Node = load("res://toolkit/toolkit.tscn").instantiate()
	root.add_child(toolkit)
	var file_tempo := _player.get_tempo()
	toolkit.cycle_tempo()
	_check("프리셋 1 (%s)" % toolkit.tempo_label(), _player.get_tempo() == toolkit.tempo_presets[0] and _boss.get_tempo() == toolkit.tempo_presets[0])
	toolkit.cycle_tempo()
	_check("프리셋 2 (%s)" % toolkit.tempo_label(), _boss.get_tempo() == toolkit.tempo_presets[1])
	toolkit.cycle_tempo()
	_check("파일값으로 돌아옴", _player.get_tempo() == file_tempo and toolkit.tempo_label() == "파일값")

	toolkit.queue_free()
	level.queue_free()
	print("[TempoTest] OK" if _ok else "[TempoTest] FAIL")
	quit(0 if _ok else 1)


## 보스 O 적중 순간 (플라인 경직, 플라인 히트스톱, 보스 히트스톱).
func _hit_values() -> Vector3i:
	await _reset()
	var got := [Vector3i.ZERO]
	var record := func(_hitbox: HitboxComponent, _result: HurtboxComponent.Result) -> void:
		got[0] = Vector3i(_player.hitstun, _player.hitstop, 0)
	_player.hurtbox.hit_received.connect(record)
	_boss.start_attack(_boss.o)
	await _until(func() -> bool: return got[0] != Vector3i.ZERO, 40)
	_player.hurtbox.hit_received.disconnect(record)
	# 보스 쪽은 같은 틱 판정 뒤 record_hit로 걸림 — 이 틱의 감소(1)를 되돌려 본다
	got[0].z = _boss.hitstop + 1
	return got[0]


func _attack_ticks(tempo: float) -> int:
	await _reset()
	_player.position = Vector2(150, 638)  # 맞으면 O2로 이어지므로 닿지 않게
	_boss.position = Vector2(1100, 638)
	await _frames(2)
	_boss.attack_tempo = tempo
	_boss.start_attack(_boss.o)
	var ticks := 0
	while _boss.attack == _boss.o and ticks < 200:
		await physics_frame
		ticks += 1
	_boss.attack_tempo = 1.0
	return ticks


## 플라인을 공중 경직으로 띄워 같은 높이로 돌아올 때까지 (수평 거리, 틱 수).
func _juggle_arc(scale: float) -> Vector2:
	await _reset()
	_player.position = Vector2(300, 300)
	_boss.position = Vector2(1100, 638)
	await _frames(1)
	_player.juggle_speed_scale = scale
	_player.state = Fighter.State.HITSTUN
	_player.hitstun = 300
	_player.velocity = _player._juggle(Vector2(300, -800))
	var ticks := 0
	var start_y := _player.position.y
	await _frames(1)
	ticks += 1
	while _player.position.y < start_y and ticks < 300:
		await physics_frame
		ticks += 1
	var result := Vector2(_player.position.x - 300.0, ticks)
	_player.juggle_speed_scale = 1.0
	_player.hitstun = 1
	return result


func _reset() -> void:
	await _until(func() -> bool: return _player.state == Fighter.State.FREE and _boss.state == Fighter.State.FREE and _player.hitstop == 0 and _boss.hitstop == 0 and _player.is_on_floor(), 300)
	_player.position = Vector2(400, 638)
	_boss.position = Vector2(520, 638)
	_boss.o.cooldown_left = 0
	await _frames(2)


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
	print("[TempoTest] %s: %s" % ["OK" if condition else "실패", label])
