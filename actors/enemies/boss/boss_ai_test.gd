extends SceneTree

## 보스 AI 묶음 A 자가검사 (실제 아레나, 최신 디렉터 튜닝·묵직 템포 그대로, seed 고정). 플라인은 사람 조작(입력 없음 = 서 있음).
## 멀면 접근해서 공격, 걷기 의도 유지, 맞힌 O → 연타 → 다음 기술로 루트 진행, 가드당하면 O 연타만, 못 쓰는 기술 → 루트 끝·재평가,
## arc 단계(맞힌 O 캔슬 → ARC → 전환 O), 역할 바꾸기 → 예약 비움, DETONATION 열 해석, ADF에 SBS 조건 없음, 보스는 가드 안 함.
## 묶음 B: 폭주 = 일부러 끊지 않음, 시간 끝 → 콤보 마무리 뒤 GLOAT(공격·접근 없음, 시간 끝/맞으면 STALK), 폭주 중 맞으면 STALK + 재진입 간격,
## 페이즈 전환 직후 폭주, F8 기분 순환.
## 묶음 C: RIT 반응(지연 뒤, 신호 꺼지면 취소), GLOAT 보장 구간에 맞은 첫 타엔 RIT 없음, 재카운터 ARC, 읽기 ARC, 연달아 맞은 기술 학습.
## 끝에 페이즈별 루트가 실제로 어디까지 이어지는지 [Route] 측정 출력 (검사 아님 — 루트 조정용).
## 실행: godot --path . --headless -s res://actors/enemies/boss/boss_ai_test.gd

var _ok := true
var _level: Node
var _player: PlayableFighter
var _boss: PlayableFighter
var _ai: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_level = load("res://levels/arena/arena.tscn").instantiate()
	root.add_child(_level)
	_player = _level.get_node(^"Actors/Player")
	_boss = _level.get_node(^"Actors/Boss")
	_ai = _boss.get_node(^"BossAI")
	_check("보스 기본 모드 = AI", _boss.test_behavior.mode == _boss.test_behavior.Mode.AI)
	_player.rit_chance_full_hp = 0.0
	_player.rit_chance_low_hp = 0.0
	_boss.rit_chance_full_hp = 0.0
	_boss.rit_chance_low_hp = 0.0
	_player.style = 1  # B (근거리) — A면 AI가 대시로 거리를 지움
	_ai.pause_chance = Vector3.ZERO
	_ai.rampage_chance = Vector3.ZERO  # 기분 무작위 끔 — 묶음 B 검사에서 직접 켬
	_ai.gloat_after_combo = Vector3.ZERO
	_ai.recounter_chance = Vector3.ZERO  # 반응 무작위도 끔 — 묶음 C 검사에서 직접 켬
	_ai.read_arc_chance = Vector3.ZERO
	_ai.rit_reaction_chance = Vector3.ZERO
	var tuned_route: PackedStringArray = _ai.route_normal

	# 1. 멀면 걸어서 접근 → 사거리에서 공격, 걷기 의도는 walk_hold 최소만큼 유지
	await _round(500.0)
	var bx := _boss.position.x
	await _until(func() -> bool: return _ai._intent != _ai.Intent.NONE, 10)
	var walk_frames := 0
	while _ai._intent == _ai.Intent.WALK and walk_frames < 200:
		walk_frames += 1
		await _frames(1)
	_check("걷기 의도 유지 %df (최소 %d)" % [walk_frames, _ai.walk_hold.x], walk_frames >= _ai.walk_hold.x)
	var hp := _player.health.hp
	await _until(func() -> bool: return _player.health.hp < hp, 300)
	_check("다가와(%.0f → %.0f) 맞힘" % [bx, _boss.position.x], _boss.position.x < bx - 100.0 and _player.health.hp < hp)

	# 2. 맞힌 O → O2 → O3 → IF (루트 진행, 이어갈 확률 1)
	_ai.route_continue = Vector3.ONE
	await _round(_ai.o_range)
	var seen := await _watch_route()
	_check("O 연타 → 다음 기술로 진행 (%s)" % ", ".join(seen), seen.slice(0, 4) == PackedStringArray(["O", "O2", "O3", "IF"]))

	# 3. 가드당함: O 연타는 이어지지만 그 뒤 기술로는 안 감
	await _round(60.0, 60.0)  # 왼쪽 벽 가까이: 뒤로 눌러도 멀리 못 감 (O 사거리 안)
	Input.action_press(&"player_move_left")  # 보스 반대쪽 = 뒤로 가드
	seen = await _watch_route()
	Input.action_release(&"player_move_left")
	_check("가드: O 연타만 (%s)" % ", ".join(seen), seen.has("O2") and not seen.has("IF"))

	# 4. 다음 기술이 쿨타임 → 루트 끝, 다시 정함 (쿨타임 기술은 고르지 않음)
	await _round(_ai.o_range)
	var inferno := _boss.slot_attack(&"neutral", 0)
	inferno.cooldown_left = 9999
	seen = await _watch_route()
	_check("쿨타임 IF → O3에서 끝 (%s)" % ", ".join(seen), seen.has("O3") and not seen.has("IF"))
	_check("루트 끝 → 다시 정함 (%s)" % _ai.status(), _ai._intent != _ai.Intent.NONE)
	inferno.cooldown_left = 0

	# 5. arc 단계: 맞힌 O를 ARC로 캔슬 → 전환 구간에서 O
	_ai.route_normal = PackedStringArray(["o", "arc", "o"])
	await _round(_ai.o_range)
	seen = await _watch_route()
	_check("O → ARC → O (%s)" % ", ".join(seen), seen == PackedStringArray(["O", "ARC", "O"]))

	# 6. 역할 바꾸기 → 의도·루트·버퍼 비움
	_ai.route_normal = PackedStringArray(["o", "o", "o", "neutral"])
	await _round(_ai.o_range)
	await _until(func() -> bool: return _ai._linking or _ai._step >= 0, 60)
	PlayableFighter.toggle_swap(self)
	_check("역할 바꾸기 → 루트·예약·버퍼 비움", _ai._route.is_empty() and not _ai._linking and not _boss.has_pending_press())
	PlayableFighter.toggle_swap(self)
	_check("되돌림", _player.is_human() and not _boss.is_human())

	# 7. 보스는 가드하지 않는다
	await _round(60.0)  # O 사거리 (아머 없음) — 더 멀면 공격 중인 플라인에게 IF(아머)로 받아침
	var bo: Attack = _player.get_node(^"Combat/BO")
	_player.start_attack(bo)
	await _until(func() -> bool: return _boss.state == Fighter.State.HITSTUN or _boss.state == Fighter.State.GUARDSTUN, 60)
	_check("플라인 공격 → 보스 피격 (가드 아님, 누름 %d)" % _boss.hold_direction, _boss.state == Fighter.State.HITSTUN and _boss.hold_direction == 0)

	# 8. AI는 ADF(궁극기) 단계를 상대 SBS일 때만 고른다 (디렉터 2026-12-08) — 규칙은 그대로, 선택만
	await _round(300.0)
	_boss.fill_ult()
	_ai._route = PackedStringArray(["ult"])
	_check("AI: 상대 SBS 아니면 RULE 안 고름", _ai._choose(_boss, 0) == "")
	_ai.reset()
	# BT로 SBS → ARC 캔슬 → 전환 구간 첫 프레임에 RULE
	await _round(150.0)
	_boss.fill_ult()
	_player.posture.posture = _player.posture.max_posture - 1.0
	_ai.route_continue = Vector3.ONE
	_ai._go(_boss, PackedStringArray(["up", "arc", "ult"]), "테스트")
	var arc_at := -1
	var rule_at := -1
	for i in 240:
		if arc_at < 0 and _boss.state == Fighter.State.ARC:
			arc_at = i
		if rule_at < 0 and _boss.state == Fighter.State.ATTACK and _boss.attack.name == &"RULE":
			rule_at = i
			break
		await _frames(1)
	_check("BT → SBS → ARC → RULE (ARC %d, RULE %d)" % [arc_at, rule_at], arc_at >= 0 and rule_at > arc_at)
	# ARC 캔슬은 양쪽을 arc_cancel_freeze만큼 멈추고(연출), 그 뒤 전환 구간 첫 프레임에 나간다
	var earliest: int = _boss.arc_exit_from + _boss.arc_cancel_freeze
	_check("RULE은 전환 구간 첫 프레임에 (%df, 기준 %d)" % [rule_at - arc_at, earliest], rule_at - arc_at <= earliest + 1)
	await _until(func() -> bool: return _boss.attack == null or _boss.attack.name == &"RULEWave", 200)
	_check("SBS 안에 RULE 직격 (플라인 %s)" % Fighter.State.keys()[_player.state], _player.health.hp < _player.health.max_hp - 60)
	_ai.reset()

	# 10. 구석: 벽 반동으로 보스가 밀려나며 O 연타가 이어지고, 루트가 끝나면 물러난다
	_ai.route_normal = PackedStringArray(["o", "o", "o"])
	await _round(_ai.o_range, 40.0)
	var start_x := _boss.position.x
	seen = await _watch_route()
	_check("구석 O 연타 끝까지 (%s)" % ", ".join(seen), seen.has("O3"))
	_check("벽 반동: 보스가 밀려남 (%.0f → %.0f)" % [start_x, _boss.position.x], _boss.position.x > start_x + 30.0)
	await _until(func() -> bool: return _ai._intent == _ai.Intent.BACK, 60)
	var gap := _boss.position.x - _player.position.x
	await _until(func() -> bool: return _ai._intent != _ai.Intent.BACK, 120)
	_check("구석 풀어줌: 물러남 (간격 %.0f → %.0f)" % [gap, _boss.position.x - _player.position.x], _boss.position.x - _player.position.x > gap + 40.0)
	_ai.reset()

	# 11. 폭주: 연결 확률 0이어도 일부러 끊지 않음 → 시간이 다 되면 콤보를 마저 끝내고 GLOAT
	_ai.route_normal = PackedStringArray(["o", "o", "o", "neutral"])
	_ai.route_continue = Vector3.ZERO
	await _round(_ai.o_range)
	_ai._enter_rampage(_boss, "테스트")
	_ai._mood_left = 5  # 루트 도중에 시간 끝
	seen = await _watch_route()
	_check("폭주: 끊지 않고 IF까지 (%s)" % ", ".join(seen), seen.has("IF"))
	_check("폭주 시간 끝 → 콤보 마무리 뒤 GLOAT (%s)" % _ai.status(), _ai._mood == _ai.Mood.GLOAT)
	await _until(func() -> bool: return _ai._gloat_started, 200)
	var gloat_gap := absf(_boss.position.x - _player.position.x)
	var gloat_len: int = _ai._mood_left
	var attacked := false
	var closest := gloat_gap
	for i in gloat_len - 1:
		attacked = attacked or _boss.state == Fighter.State.ATTACK or _boss.state == Fighter.State.DASH
		closest = minf(closest, absf(_boss.position.x - _player.position.x))
		await _frames(1)
	_check("GLOAT %df: 공격·대시·접근 안 함 (간격 %.0f, 가장 가까이 %.0f)" % [gloat_len, gloat_gap, closest], not attacked and closest > gloat_gap - 1.0)
	await _until(func() -> bool: return _ai._mood == _ai.Mood.STALK, 10)
	_check("GLOAT 시간 끝 → STALK, 폭주 재진입 간격 (%d)" % _ai._rampage_cd, _ai._rampage_cd > 0)
	_ai.rampage_chance = Vector3.ONE
	_ai._decide(_boss, 300.0)
	_check("재진입 간격 동안은 폭주 안 함", _ai._mood == _ai.Mood.STALK)
	_ai.rampage_chance = Vector3.ZERO
	_ai.route_continue = Vector3.ONE

	# 12. GLOAT 중 첫 공략(맞음) → 바로 STALK
	await _round(60.0)
	_ai._set_mood(_ai.Mood.GLOAT, "테스트")
	await _until(func() -> bool: return _ai._gloat_started, 60)
	_check("GLOAT 보장 구간", _ai.in_gloat_guard())
	_player.start_attack(bo)
	await _until(func() -> bool: return _boss.state == Fighter.State.HITSTUN, 60)
	await _until(func() -> bool: return _ai._mood != _ai.Mood.GLOAT, 30)  # 히트스톱 뒤 첫 틱
	_check("GLOAT 중 맞음 → STALK (%s)" % _ai.status(), _ai._mood == _ai.Mood.STALK)

	# 13. 폭주 중 맞으면 바로 STALK (GLOAT 없음)
	await _round(60.0)
	_player.start_attack(bo)
	await _until(func() -> bool: return _boss.state == Fighter.State.HITSTUN, 60)
	_ai._enter_rampage(_boss, "테스트")
	await _until(func() -> bool: return _ai._mood != _ai.Mood.RAMPAGE, 30)
	_check("폭주 중 맞음 → STALK (%s)" % _ai.status(), _ai._mood == _ai.Mood.STALK and _ai._rampage_cd > 0)

	# 14. F8: STALK → RAMPAGE → GLOAT → STALK
	await _round(500.0)
	var moods := PackedStringArray()
	for i in 3:
		_ai.cycle_mood()
		moods.append(_ai.Mood.keys()[_ai._mood])
	_check("F8 기분 순환 (%s)" % " → ".join(moods), moods == PackedStringArray(["RAMPAGE", "GLOAT", "STALK"]))
	_check("F8 순환 뒤 GLOAT 색 꺼짐", _boss.modulate == Color.WHITE)

	# 16. RIT 반응: 내 신호가 뜨면 지연 뒤 RIT (사람과 같은 COUNTER 입력)
	_boss.rit_chance_full_hp = 1.0
	_boss.rit_chance_low_hp = 1.0
	_ai.rit_reaction_chance = Vector3.ONE
	await _round(60.0)
	_ai._intend(_ai.Intent.WAIT, 999, "테스트")
	_player.start_attack(bo)
	await _until(func() -> bool: return _boss.rit_signal > 0, 120)
	var signal_tick := Engine.get_physics_frames()
	await _until(func() -> bool: return _boss.attack == _boss.rit_attack, 40)
	var waited := Engine.get_physics_frames() - signal_tick
	_check("RIT 반응: 지연 %d틱 뒤 RIT (지연 %d)" % [waited, int(_ai.rit_reaction_delay.x)], _boss.attack == _boss.rit_attack and waited >= int(_ai.rit_reaction_delay.x))
	# 17. 지연이 신호 창보다 길면 실행 직전 재확인에서 취소
	_ai.rit_reaction_delay = Vector3(99, 99, 99)
	await _round(60.0)
	_ai._intend(_ai.Intent.WAIT, 999, "테스트")
	_player.start_attack(bo)
	await _until(func() -> bool: return _boss.rit_signal > 0, 120)
	await _until(func() -> bool: return _boss.rit_signal == 0, 60)
	await _frames(3)
	_check("신호가 꺼지면 예약 취소 (RIT 안 함)", _ai._rit_in == -1 and _boss.attack != _boss.rit_attack)
	_ai.rit_reaction_delay = Vector3(9, 7, 5)
	# 18. GLOAT 보장 구간에 맞은 첫 타: 신호가 떠도 RIT 안 함
	await _round(60.0)
	_ai._set_mood(_ai.Mood.GLOAT, "테스트")
	await _until(func() -> bool: return _ai._gloat_started, 60)
	_player.start_attack(bo)
	await _until(func() -> bool: return _boss.rit_signal > 0, 120)
	var rit_seen := false
	for i in 40:
		rit_seen = rit_seen or _boss.attack == _boss.rit_attack
		await _frames(1)
	_check("GLOAT 보장 구간 공략엔 RIT 반응 없음", not rit_seen)
	_ai.rit_reaction_chance = Vector3.ZERO
	_boss.rit_chance_full_hp = 0.0
	_boss.rit_chance_low_hp = 0.0

	# 19. 재카운터: 보스 콤보 중 플라인 RIT 신호 → ARC
	_player.rit_chance_full_hp = 1.0
	_player.rit_chance_low_hp = 1.0
	_ai.recounter_chance = Vector3.ONE
	_ai.route_normal = PackedStringArray(["o", "o", "o"])
	await _round(_ai.o_range)
	await _until(func() -> bool: return _player.rit_signal > 0, 200)
	await _until(func() -> bool: return _boss.state == Fighter.State.ARC or _boss.attack == _boss.arc_counter, 30)
	_check("재카운터: 플라인 RIT 신호 → 보스 ARC (%s)" % Fighter.State.keys()[_boss.state], _boss.state == Fighter.State.ARC or _boss.attack == _boss.arc_counter)
	_ai.recounter_chance = Vector3.ZERO
	_player.rit_chance_full_hp = 0.0
	_player.rit_chance_low_hp = 0.0

	# 20. 읽기 ARC: 보스가 FREE일 때 플라인이 가까이서 공격 시작 → ARC로 받아냄
	_ai.read_arc_chance = Vector3.ONE
	await _round(120.0)
	_ai._intend(_ai.Intent.WAIT, 999, "테스트")
	_player.start_attack(bo)
	await _until(func() -> bool: return _boss.state == Fighter.State.ARC or _boss.attack == _boss.arc_counter or _boss.state == Fighter.State.HITSTUN, 40)
	_check("읽기 ARC (%s)" % Fighter.State.keys()[_boss.state], _boss.state == Fighter.State.ARC or _boss.attack == _boss.arc_counter)
	# 21. 학습: 기본 확률 0이어도 같은 기술에 연달아 맞았으면 그 기술엔 읽기 ARC, 다른 기술엔 안 함
	_ai.read_arc_chance = Vector3.ZERO
	_ai.read_arc_learn = 0.5
	_ai.read_arc_learn_cap = 1.0
	await _round(120.0)
	_ai._intend(_ai.Intent.WAIT, 999, "테스트")
	_ai._last_hit_by = "BO"
	_ai._repeat = 2
	_player.start_attack(bo)
	await _until(func() -> bool: return _boss.state == Fighter.State.ARC or _boss.attack == _boss.arc_counter or _boss.state == Fighter.State.HITSTUN, 40)
	_check("학습: BO에 연달아 맞음 → BO 읽기 ARC", _boss.state == Fighter.State.ARC or _boss.attack == _boss.arc_counter)
	await _round(120.0)
	_ai._intend(_ai.Intent.WAIT, 999, "테스트")
	_ai._last_hit_by = "BO2"
	_ai._repeat = 2
	_player.start_attack(bo)
	await _until(func() -> bool: return _boss.state != Fighter.State.FREE, 40)
	_check("학습은 그 기술에만 (BO2 학습 → BO엔 ARC 안 함)", _boss.state != Fighter.State.ARC and _boss.attack != _boss.arc_counter)
	_ai.read_arc_learn = 0.1
	_ai.read_arc_learn_cap = 0.4

	# 측정: 페이즈별 기본 루트가 지금 수치로 어디까지 이어지나 (NORMAL → DETONATION → BEYOND)
	_ai.route_normal = tuned_route
	print("[Route] ── 측정 (이어갈 확률 1, 쿨타임·ULT 채움, 플라인이 o_range 앞에 서 있음) ──")
	await _measure()
	# 15. 페이즈 전환 직후 폭주 (기존 전환 동작이 끝나고 FREE가 되면)
	await _round(500.0)
	await _frames(2)
	_boss.request_phase_step("테스트")
	await _until(func() -> bool: return _boss.phase == 1 and _boss.state == Fighter.State.FREE, 300)
	await _frames(2)
	_check("페이즈 전환 직후 폭주 (%s)" % _ai.status(), _ai._mood == _ai.Mood.RAMPAGE)
	# 9. DETONATION: 같은 루트 단계가 강화 기술로 해석됨
	_check("DETONATION: neutral → IF+", _ai._resolve(_boss, "neutral") == _boss.skill_neutral_det)
	await _measure()
	await _next_phase()
	await _measure()

	_level.queue_free()
	print("[BossAITest] OK" if _ok else "[BossAITest] FAIL")
	quit(0 if _ok else 1)


func _next_phase() -> void:
	var next: int = _boss.phase + 1
	_boss.test_behavior.mode = _boss.test_behavior.Mode.PASSIVE
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE, 300)
	_boss.request_phase_step("테스트")
	await _until(func() -> bool: return _boss.phase == next and _boss.state == Fighter.State.FREE, 200)


## 측정: 지금 페이즈의 기본 루트를 처음부터.
func _measure() -> void:
	var phase: int = _boss.phase
	var route: PackedStringArray = [_ai.route_normal, _ai.route_detonation, _ai.route_beyond][phase]
	await _round(_ai.o_range)
	_boss.fill_ult()
	var seen := await _watch_route()
	print("[Route] %s: %s\n[Route]   실제: %s (%d/%d 단계)" % [["NORMAL", "DETONATION", "BEYOND"][phase], " ".join(route), " → ".join(seen), seen.size(), route.size()])


## 두 Fighter를 세우고 (보스 오른쪽 dist), 쿨타임·체력·자세를 처음으로, AI를 비우고 켠다.
func _round(dist: float, player_x := 400.0) -> void:
	_boss.test_behavior.mode = _boss.test_behavior.Mode.PASSIVE
	await _until(func() -> bool: return _boss.state == Fighter.State.FREE and _player.state == Fighter.State.FREE and _boss.is_on_floor() and _player.is_on_floor(), 400)
	for fighter: PlayableFighter in [_player, _boss]:
		for a in fighter._attacks:
			a.cooldown_left = 0
		fighter.health.hp = fighter.health.max_hp
		fighter.posture.reset()
		fighter.velocity = Vector2.ZERO
		fighter.burn_left = 0
	_player.position = Vector2(player_x, 638)
	_boss.position = Vector2(player_x + dist, 638)
	_player.set_facing(1)
	_boss.set_facing(-1)
	await _frames(3)
	_ai.reset()
	_boss.rng.seed = 7
	_player.rng.seed = 7  # 플라인 RIT 신호 시점도 무작위 — 고정 안 하면 재카운터 검사가 판마다 달라짐
	_boss.test_behavior.mode = _boss.test_behavior.Mode.AI


## 첫 루트가 끝날 때까지 실제로 시작된 단계 이름 (기술 이름 / ARC / DASH).
func _watch_route() -> PackedStringArray:
	var seen := PackedStringArray()
	await _until(func() -> bool: return not _ai._route.is_empty(), 120)
	var step := -1
	for i in 600:
		if _ai._route.is_empty() or _ai._step < step:
			break  # 끝 (같은 틱에 새 루트를 시작했으면 _step이 처음으로 돌아감)
		if _ai._step > step:
			step = _ai._step
			seen.append(_boss.attack.name if _boss.state == Fighter.State.ATTACK else Fighter.State.keys()[_boss.state])
		await _frames(1)
	return seen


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
		print("[BossAITest] 실패: %s" % label)
