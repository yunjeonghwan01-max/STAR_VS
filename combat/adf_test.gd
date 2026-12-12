extends SceneTree

## ADF 타이밍 자가검사 (실제 아레나, 디렉터 2026-12-12): SBS에선 바로 쓰면 아슬아슬하게 꽂히고, 아니면 막히고 후딜로 위험해진다.
##   보스(역할 바꾸기): 상대 SBS → BT → ARC → RULE이 SBS가 끝나기 전에 꽂힘 → 상대 무적 다운(SBS 끝·자세 0·추가 타격 안 들어감),
##     보스가 먼저 풀리지만 다운이 끝나기 전엔 못 때림. RULE+ 직격은 SBS를 끝내고 경직 → 두 번째 폭발로 다운
##   플라인: 보스 SBS 20f 뒤 NV → SBS 안에 적중·다운 / 늦게(70f 뒤) 누르면 SBS가 먼저 끝남 / 보스 AI는 날 NV 선딜을 끊음
## SBS 시작부터 적중까지 걸린 프레임을 [ADF]로 출력한다.
## 실행: godot --path . --headless -s res://combat/adf_test.gd

var _player: PlayableFighter
var _boss: PlayableFighter
var _level: Node
var _ok := true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	PlayableFighter.swapped = true
	await _test_rule(0, "RULE")
	await _test_rule(1, "RULE+")
	PlayableFighter.swapped = false
	await _test_nv(20, true)
	await _test_nv(70, false)
	await _test_nv_interrupted()
	_level.queue_free()
	print("[AdfTest] OK" if _ok else "[AdfTest] FAIL")
	quit(0 if _ok else 1)


## 보스 콤보 끝(BT가 SBS를 만듦 → ARC → ULT)과 같은 순서로 쓴다.
func _test_rule(phase: int, label: String) -> void:
	await _setup(560.0, phase)
	_boss.fill_ult()
	_player.posture.add(_player.posture.max_posture - 1.0)
	await _skill(&"up")
	await _until(func() -> bool: return _player.state == Fighter.State.SBS, 120)
	var t0 := Engine.get_physics_frames()
	await _until(func() -> bool: return _boss.hitstop == 0, 40)
	await _tap(&"player_counter")
	var ult := _boss.slot_attack(&"ult", phase)
	for i in 40:
		if _boss.attack == ult:
			break
		if _boss.can_leave_arc():
			await _tap(&"player_ult")
		else:
			await _frames(1)
	_check("%s 시작" % label, _boss.attack == ult)
	var hp := _player.health.hp
	var sbs_end := -1
	var hit := -1
	var left := 0
	for i in 200:
		if sbs_end < 0 and _player.state != Fighter.State.SBS:
			sbs_end = Engine.get_physics_frames() - t0
		if _player.health.hp < hp:
			hit = Engine.get_physics_frames() - t0
			break
		left = _player.sbs_left
		await _frames(1)
	print("[ADF] 상대 SBS → BT → ARC → %s: 적중 +%df, SBS는 %s" % [label, hit, "적중으로 끝남 (%df 남았었음)" % left if sbs_end < 0 or sbs_end >= hit else "+%df에 먼저 끝남" % sbs_end])
	_check("%s가 SBS 안에 꽂힘" % label, hit >= 0 and (sbs_end < 0 or sbs_end >= hit))
	if phase == 1:
		_check("RULE+ 직격: SBS 끝 → 경직(다운 아님)", _player.state == Fighter.State.HITSTUN and not _player._down)
		hp = _player.health.hp
		await _until(func() -> bool: return _player._down, 120)
		_check("RULE+ 두 번째 폭발 → 다운", _player._down and _player.health.hp < hp)
	await _check_down(_boss, _player, label)


func _test_nv(delay: int, lands_in_sbs: bool) -> void:
	await _setup(470.0)
	_player.fill_ult()
	_boss.posture.add(_boss.posture.max_posture)
	await _frames(1)
	var t0 := Engine.get_physics_frames()
	await _frames(delay)
	await _tap(&"player_ult")
	var hp := _boss.health.hp
	var sbs_end := -1
	var hit := -1
	var left := 0
	for i in 200:
		if sbs_end < 0 and _boss.state != Fighter.State.SBS:
			sbs_end = Engine.get_physics_frames() - t0
		if _boss.health.hp < hp:
			hit = Engine.get_physics_frames() - t0
			break
		left = _boss.sbs_left
		await _frames(1)
	var in_sbs := hit >= 0 and (sbs_end < 0 or sbs_end >= hit)
	print("[ADF] 보스 SBS %df 뒤 NV: 적중 +%df, SBS는 %s" % [delay, hit, "적중으로 끝남 (%df 남았었음)" % left if in_sbs else "+%df에 먼저 끝남" % sbs_end])
	_check("NV %df 뒤 — SBS 안 적중 %s" % [delay, lands_in_sbs], in_sbs == lands_in_sbs)
	if lands_in_sbs:
		await _check_down(_player, _boss, "NV")


## 보스 AI(기본 모드): 가까이서 NV를 모으면 끊는다.
func _test_nv_interrupted() -> void:
	await _setup(520.0)
	_boss.test_behavior.mode = 6  # TestBehavior AI
	_player.fill_ult()
	var nv := _player.slot_attack(&"ult", _player.style)
	await _tap(&"player_ult")
	_check("NV 시작", _player.attack == nv)
	var hp := _boss.health.hp
	await _until(func() -> bool: return _player.attack != nv, 120)
	_check("보스 AI가 NV 선딜을 끊음 (보스 피해 없음, 플라인 %s)" % Fighter.State.keys()[_player.state], _boss.health.hp == hp and _player.state == Fighter.State.HITSTUN)


## 결정타 뒤: 맞은 쪽 무적 다운·자세 0, 추가 타격 안 들어감, 시전자가 먼저 풀리고 다운이 끝나면 자세 잠김도 풀림.
func _check_down(caster: Fighter, target: Fighter, label: String) -> void:
	_check("%s → 무적 다운, 자세 0" % label, target._down and target.hurtbox.invincible and target.posture.posture == 0.0)
	var caster_free := -1
	var i := 0
	while target._down and i < 200:
		if caster_free < 0 and caster.state == Fighter.State.FREE:
			caster_free = i
		_check("%s 다운 중 무적" % label, target.hurtbox.invincible)
		i += 1
		await _frames(1)
	print("[ADF] %s 적중 뒤: 시전자 +%df에 풀림, 다운 +%df에 끝" % [label, caster_free, i])
	_check("%s 시전자가 다운보다 먼저 풀림" % label, caster_free >= 0 and caster_free < i)
	await _frames(1)
	_check("%s 다운 끝 → 자세 잠김 풀림" % label, not target.posture.locked and not target.hurtbox.invincible)


func _setup(boss_x: float, phase := 0) -> void:
	if _level:
		_level.queue_free()
		await _frames(2)
	_level = load("res://levels/arena/arena.tscn").instantiate()
	root.add_child(_level)
	_player = _level.get_node(^"Actors/Player")
	_boss = _level.get_node(^"Actors/Boss")
	for fighter: PlayableFighter in [_player, _boss]:
		fighter.rit_chance_full_hp = 0.0
		fighter.rit_chance_low_hp = 0.0
		fighter.test_behavior.mode = 0  # PASSIVE
		fighter.test_behavior.recounter_chance = 0.0
		fighter.test_behavior.rit_response_chance = 0.0
	_player.position = Vector2(400, 638)
	_boss.position = Vector2(boss_x, 638)
	_player.set_facing(1)
	_boss.set_facing(-1)
	await _frames(3)
	while _boss.phase < phase:
		_boss.request_phase_step("테스트")
		await _until(func() -> bool: return _boss.state == Fighter.State.FREE and _boss.pending_to == -1, 120)
	_boss.position = Vector2(boss_x, 638)
	_boss.set_facing(-1)
	await _frames(2)


func _skill(slot: StringName) -> void:
	var dir: StringName = &"player_command_up" if slot == &"up" else &"player_command_down" if slot == &"down" else &""
	if dir:
		Input.action_press(dir)
	await _tap(&"player_skill")
	if dir:
		Input.action_release(dir)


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
		print("[AdfTest] 실패: %s" % label)
