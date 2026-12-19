extends Node

## 보스 AI "야수" (STEP 6 — docs/design/boss.md "AI"). TestBehavior 모드 AI가 매 틱(히트스톱 제외) control()을 부른다.
## 행동은 사람과 같은 길로만: press_attack / press_dash / press_counter → 선입력 버퍼 → Fighter 규칙
## (캔슬·쿨타임·자원·사거리·ARC 전환 구간)이 판정한다. AI가 규칙을 건너뛰는 일은 없다. 보스는 가드하지 않는다.
## 기분 세 가지 — STALK(압박): 상황을 보고 의도를 정해 일정 시간 유지하고, 기술이 실제로 맞으면 콤보 루트를 이어 간다.
## RAMPAGE(폭주): 멈칫·걷기 유지·일부러 끊기 없이 행동 가능해지는 즉시 다음 행동 (규칙은 그대로). 시간이 다 되면 하던 콤보를 끝내고 GLOAT.
## GLOAT(여유 = 큰 허점): 후속타까지 다 끝나고 행동 가능해진 순간부터 gloat_frames 동안 공격·접근 안 함. 맞으면(첫 공략) 끝 → STALK.
## 반응 (묶음 C): RIT(내 신호) · 재카운터 ARC(플라인 신호) · 읽기 ARC(플라인이 가까이서 공격 시작) — 사건마다 확률 1회 →
## 지연(프레임) → 실행 직전 다시 확인, 아니면 취소. GLOAT 보장 구간엔 반응 없음(그때 맞은 첫 타의 RIT도 없음), 그 뒤엔 확률 낮춤.
## 같은 기술에 연달아 맞으면 그 기술의 읽기 ARC 확률이 오른다 (상한).
## 수치·루트 = boss_tuning.cfg [BossAI]. 페이즈별 값은 Vector3(NORMAL, DETONATION, BEYOND). 무작위는 보스 rng (테스트에서 seed 고정).

enum Intent { NONE, WALK, WAIT, DASH, ATTACK, BACK }
enum Mood { STALK, RAMPAGE, GLOAT }

## 걷기 속도 (픽셀/초).
@export var walk_speed := Vector3(150.0, 200.0, 240.0)
## 이 거리(픽셀, 중심 사이 수평) 안이면 O.
@export var o_range := 90.0
## 이 거리 안이면 BT 후보.
@export var bt_range := 230.0
## 이 거리 안이면 IF 돌진 후보.
@export var if_range := 360.0
## 이보다 멀면 대시로 접근 (상대가 A 스타일이면 if_range 밖부터).
@export var dash_distance := Vector3(620.0, 460.0, 320.0)
## 상대가 이만큼(픽셀) 위에 떠 있고 수평 anti_air_range 안이면 AGD (대공).
@export var anti_air_height := 80.0
@export var anti_air_range := 220.0
## 상대 자세 게이지가 이 비율 이상이면(또는 가드 경직이면) 가까이서 BT로 압박.
@export var posture_press := 0.6
## 걷기 의도를 유지하는 시간 (프레임, 최소~최대). 그 전에 사거리에 닿거나 상대가 SBS가 되면 다시 정한다.
@export var walk_hold := Vector2i(20, 40)
## 의도를 정할 때 멈칫(노려봄)할 확률 / 멈칫 시간 (프레임).
@export var pause_chance := Vector3(0.25, 0.12, 0.05)
@export var pause_frames := Vector3(36.0, 24.0, 14.0)
## 맞힌 기술에서 루트의 다음 기술로 이어갈 확률 (맞은 순간 1회). O 연타는 확률 없이 끝까지.
@export var route_continue := Vector3(0.55, 0.75, 0.9)
## 콤보 루트. 단계 = o / up / neutral / down / ult (페이즈 열은 slot_attack이 해석) / arc (맞힌 공격 캔슬 → ARC → 전환) / dash.
## "ult|up" = 앞의 것을 쓸 수 없으면 뒤의 것. 고른 기술의 단계부터 들어간다 (없으면 그 기술 하나).
## ult(ADF) 단계는 상대가 SBS일 때만 고른다 — 결정타가 아무 때나 나오면 결정타로 안 보인다 (디렉터 2026-12-08).
## 규칙(ADF는 자원만 있으면 쓸 수 있음)은 그대로, AI의 선택만. "arc", "ult" = 맞힌 기술을 ARC로 캔슬 → 전환 구간 첫 프레임에 궁극기.
## 기본값은 2026-12-06 묵직 템포·디렉터 수치로 측정해 끝까지 맞는 루트 (boss_ai_test 측정 출력).
## 구석 풀어주기: 콤보(루트)가 끝났을 때 상대 뒤 벽까지 corner_margin(픽셀) 안이면, release_frames 동안 공격 없이 뒤로 물러난다.
@export var corner_margin := 140.0
@export var release_frames := Vector3(60.0, 45.0, 30.0)
## ── RAMPAGE (폭주) ──
## 결정 기회(의도를 새로 정할 때)마다 한 번 굴리는 폭주 진입 확률.
@export var rampage_chance := Vector3(0.06, 0.12, 0.2)
## 폭주 지속 (프레임). 끝나면 하던 콤보를 마저 끝내고 GLOAT. 보스가 맞으면(경직·SBS) 바로 끝 → STALK (GLOAT 없음).
@export var rampage_frames := Vector3(180.0, 240.0, 300.0)
## 폭주가 끝난 뒤 다시 폭주할 수 있을 때까지 (프레임). 페이즈 전환 직후 폭주는 이것과 상관없이 들어감.
@export var rampage_cooldown := 360
## 상대가 A 스타일로 bt_range 밖에서 이만큼(프레임) 버티면 폭주 (원거리 견제 지속 계기).
@export var zoning_frames := 150
## 폭주 중엔 이보다 멀면 대시 (대시 쿨타임이 돌았을 때).
@export var rampage_dash_distance := 230.0
## ── GLOAT (여유 = 큰 허점) ──
## 여유 시간 (프레임) — 후속타까지 끝나고 실제로 행동 가능해진 순간부터 셈. 그동안 공격·접근 안 함.
@export var gloat_frames := Vector3(90.0, 60.0, 40.0)
## 그중 처음 이 시간(프레임)은 반응(RIT·ARC — 묶음 C)도 안 함 = 첫 공략 기회 확정.
@export var gloat_guard := Vector3(30.0, 30.0, 24.0)
## STALK에서 콤보 루트를 끝까지 맞혔을 때 GLOAT로 갈 확률 (끝난 순간 1회).
@export var gloat_after_combo := Vector3(0.5, 0.35, 0.2)
## GLOAT 임시 표시 (몸 전체 색 배율).
@export var gloat_tint := Color(1.5, 1.4, 1.0)
## ── 반응 (사건마다 1회 판정 → 지연 → 재확인) ──
## RIT: 내 RIT 신호가 뜬 순간 반응할 확률 / 반응 지연 (프레임, 신호 창 rit_window보다 짧아야 함).
@export var rit_reaction_chance := Vector3(0.35, 0.5, 0.65)
@export var rit_reaction_delay := Vector3(9.0, 7.0, 5.0)
## 재카운터: 플라인 RIT 신호가 뜬 순간 ARC로 받아칠 확률 / 지연.
@export var recounter_chance := Vector3(0.15, 0.25, 0.4)
@export var recounter_delay := Vector3(8.0, 6.0, 4.0)
## 읽기 ARC: STALK 중 보스가 FREE일 때 플라인이 이 거리(픽셀) 안에서 공격을 시작한 순간의 확률 / 지연.
@export var read_arc_range := 180.0
@export var read_arc_chance := Vector3(0.05, 0.1, 0.15)
@export var read_arc_delay := Vector3(6.0, 5.0, 4.0)
## 같은 기술에 연달아 맞을 때마다 그 기술의 읽기 ARC 확률 +이만큼, 더한 값의 상한.
@export var read_arc_learn := 0.1
@export var read_arc_learn_cap := 0.4
## GLOAT 보장 구간이 지난 뒤 반응 확률 배율 (허점이 진짜 허점이게).
@export var gloat_reaction_scale := 0.3
@export var route_normal := PackedStringArray(["o", "o", "o", "neutral", "down", "arc", "o", "up", "arc", "ult"])
@export var route_detonation := PackedStringArray(["o", "o", "o", "neutral", "down", "arc", "up", "arc", "ult"])
@export var route_beyond := PackedStringArray(["o", "o", "o", "neutral", "down", "arc", "ult|up"])

var _intent := Intent.NONE
var _hold := 0
var _why := ""
var _target: Fighter = null
## 진행 중인 루트 (비어 있으면 없음)와 실제로 시작된 단계.
var _route := PackedStringArray()
var _step := -1
## 다음 단계를 눌러 두고 실제 시작을 기다리는 중 / 고른 단계 / 기다리는 대상(Attack, &"arc", &"dash") / 누를 때 하던 공격.
## _cur = 실제로 시작된 지금 단계 (대안 중 고른 것).
var _linking := false
var _next := ""
var _cur := ""
var _expect: Variant = null
var _from: Attack = null
## 이 기술에서 더 잇지 않는다 (일부러 끊음·못 씀). / 이미 판정한 기술 (기술 하나에 한 번만 굴림).
var _last := false
var _judged: Attack = null
## 지금 단계 기술이 실제로 맞았나 (끝 기록용). / 방금 끝난 루트가 끝까지 맞았나 (GLOAT 판정용).
var _step_hit := false
var _route_landed := false
## 기분 / 남은 프레임 (RAMPAGE 지속, GLOAT 여유) / GLOAT 보장 구간 남은 프레임 / GLOAT 시간을 세기 시작했나 (후속타 끝 대기).
var _mood := Mood.STALK
var _mood_left := 0
var _guard_left := 0
var _gloat_started := false
var _rampage_cd := 0
## 상대 원거리 견제 지속 (프레임) / 마지막으로 본 페이즈 (-1 = 아직) / 페이즈 전환 폭주 대기.
var _zoning := 0
var _seen_phase := -1
var _phase_rampage := false
## 반응 예약: 남은 지연 (-1 = 없음). ARC는 이유("재카운터"/"읽기")와 읽은 상대 공격.
var _rit_in := -1
var _arc_in := -1
var _arc_why := ""
var _arc_read: Attack = null
## 신호·공격 시작 감지용 (지난 틱 값).
var _saw_rit := false
var _saw_target_rit := false
var _saw_target_attack: Attack = null
## 이번 피격(마지막으로 맞은 한 대)에서의 반응 배율 — GLOAT 보장 구간에 맞은 첫 타 = 0.
var _hit_scale := 1.0
## 연달아 맞은 상대 기술 / 횟수 (읽기 ARC 학습).
var _last_hit_by := ""
var _repeat := 0


func _ready() -> void:
	add_to_group(&"boss_ai")
	(get_parent().get_node(^"Combat/Hurtbox") as HurtboxComponent).hit_received.connect(_on_hit_received)


func control(boss: PlayableFighter) -> void:
	boss.hold_direction = 0  # 보스는 막지 않는다
	_target = boss._opponent()
	if _target == null or boss.health.is_dead() or _target.health.is_dead():
		if not _route.is_empty():
			_end_route("KO")
		if boss.state == Fighter.State.FREE and boss.is_on_floor():
			boss.velocity.x = 0.0
		return
	_tick_mood(boss)
	_react(boss)
	if not _route.is_empty():
		_follow_route(boss)
		if _route.is_empty():
			_on_route_end(boss)
	if boss.state != Fighter.State.FREE:
		_hold = 0  # 맞았거나 대시 중이었다 — 풀리면 새로 정함
		return
	if _mood == Mood.GLOAT and _target_winding_ult():
		_set_mood(Mood.STALK, "상대 궁극기 선딜 — 여유 끝")
	if _mood == Mood.GLOAT:
		_gloat(boss)
	elif _route.is_empty():
		_stalk(boss)
	elif boss.is_on_floor():
		boss.velocity.x = 0.0  # 눌러 둔 행동이 나가길 기다리는 중


## 역할 바꾸기·모드 순환: 기분·의도·루트·예약을 모두 비운다.
func reset() -> void:
	_clear_route()
	_set_mood(Mood.STALK, "초기화")
	_rampage_cd = 0
	_zoning = 0
	_seen_phase = -1
	_phase_rampage = false
	_rit_in = -1
	_arc_in = -1
	_arc_read = null
	_saw_rit = false
	_saw_target_rit = false
	_saw_target_attack = null
	_hit_scale = 1.0
	_repeat = 0
	_last_hit_by = ""


func _clear_route() -> void:
	_route = PackedStringArray()
	_step = -1
	_linking = false
	_next = ""
	_cur = ""
	_expect = null
	_from = null
	_last = false
	_judged = null
	_step_hit = false
	_intent = Intent.NONE
	_hold = 0
	_why = ""


## HUD (TestBehavior.mode_name): 기분(남은 f) · 의도 · 루트(지금 단계는 [ ]).
func status() -> String:
	var mood: String = Mood.keys()[_mood]
	if _mood == Mood.RAMPAGE:
		mood += " %df" % _mood_left
	elif _mood == Mood.GLOAT:
		mood += (" %df%s" % [_mood_left, " 보장" if _guard_left > 0 else ""]) if _gloat_started else " (후속타 끝 대기)"
	var text := "AI %s · %s %s" % [mood, Intent.keys()[_intent], _why]
	if not _route.is_empty():
		var steps := PackedStringArray()
		for i in _route.size():
			steps.append("[%s]" % _route[i] if i == _step else _route[i])
		text += " · 루트 " + " ".join(steps)
	return text


# ── STALK: FREE일 때 의도를 정하고 유지한다 ──

func _stalk(boss: PlayableFighter) -> void:
	if not boss.is_on_floor():
		return  # 공중: 내려올 때까지
	boss.velocity.x = 0.0
	var dist := absf(_target.global_position.x - boss.global_position.x)
	_hold -= 1
	if _intent != Intent.NONE and _target_winding_ult() and not _why.begins_with("궁극기 선딜"):
		_hold = 0  # 상대가 궁극기를 모은다 — 바로 끊으러
	if _intent == Intent.WALK and (dist <= o_range or _target.state == Fighter.State.SBS or _mood == Mood.RAMPAGE):
		_hold = 0  # 다가갔다 / 상황 급변 — 다시 정함
	if _hold <= 0:
		_decide(boss, dist)
	if _intent == Intent.WALK or _intent == Intent.WAIT:
		_face(boss)
	if _intent == Intent.WALK:
		boss.velocity.x = boss.facing * walk_speed[boss._column()]
	elif _intent == Intent.BACK:
		_face(boss)
		boss.velocity.x = -boss.facing * walk_speed[boss._column()]


## 결정 기회: 거리(수평·수직)·상대 상태·스타일·공격 여부·자세 게이지·기술 가용으로 의도를 하나 정한다.
func _decide(boss: PlayableFighter, dist: float) -> void:
	_face(boss)
	var phase := boss._column()
	var t := _target
	var above := boss.global_position.y - t.global_position.y
	var styled := t as PlayableFighter
	var ranged := styled != null and styled.has_style_change() and styled.style == 0
	var poking := t.state == Fighter.State.ATTACK
	var pressed := t.state == Fighter.State.GUARDSTUN or t.posture.posture >= posture_press * t.posture.max_posture
	if _mood == Mood.STALK and _rampage_cd == 0:
		if _zoning >= zoning_frames:
			_enter_rampage(boss, "원거리 견제 지속")
		elif boss.rng.randf() < rampage_chance[phase]:
			_enter_rampage(boss, "결정 기회")
	var rampage := _mood == Mood.RAMPAGE
	if _target_winding_ult():
		# ADF는 SBS가 아니면 막혀야 한다: 선딜을 보면 멈칫 없이 끊으러 간다 (디렉터 2026-12-12)
		if dist <= o_range:
			_attack(boss, "o", "궁극기 선딜 → 끊기")
		elif dist <= if_range and _can_use(boss, &"neutral", dist):
			_attack(boss, "neutral", "궁극기 선딜 → 돌진으로 끊기")
		elif boss.dash_cooldown_left == 0:
			boss.press_dash(boss.facing)
			_intend(Intent.DASH, 1, "궁극기 선딜 → 대시")
		else:
			_intend(Intent.WALK, 1, "궁극기 선딜 → 접근")
	elif not rampage and _intent != Intent.WAIT and boss.rng.randf() < pause_chance[phase]:
		_intend(Intent.WAIT, int(pause_frames[phase]), "멈칫 — 노려봄")
	elif t.state == Fighter.State.SBS and _can_use(boss, &"ult", dist):
		_attack(boss, "ult", "상대 SBS → 궁극기")
	elif t.state == Fighter.State.SBS and _ult_ready(boss) and boss.dash_cooldown_left == 0:
		_go(boss, PackedStringArray(["dash", "ult"]), "상대 SBS → 대시 → 궁극기")  # END: 180px 안으로
	elif not t.is_on_floor() and above > anti_air_height and dist <= anti_air_range and _can_use(boss, &"down", dist):
		_attack(boss, "down", "대공")
	elif dist <= o_range:
		if pressed and _can_use(boss, &"up", dist):
			_attack(boss, "up", "자세 압박")
		else:
			_attack(boss, "o", "근접")
	elif dist <= if_range and (ranged or poking) and _can_use(boss, &"neutral", dist):
		_attack(boss, "neutral", "견제 뚫기 (아머)")
	elif dist <= bt_range and _can_use(boss, &"up", dist):
		_attack(boss, "up", "중거리 강타")
	elif dist <= if_range and _can_use(boss, &"neutral", dist):
		_attack(boss, "neutral", "돌진")
	elif (dist > (rampage_dash_distance if rampage else dash_distance[phase]) or (ranged and dist > if_range)) and boss.dash_cooldown_left == 0:
		boss.press_dash(boss.facing)
		_intend(Intent.DASH, 1, "대시 접근")
	else:
		_intend(Intent.WALK, 1 if rampage else boss.rng.randi_range(walk_hold.x, walk_hold.y), "접근")


## 상대가 궁극기(ult_cost가 있는 기술) 선딜 중.
func _target_winding_ult() -> bool:
	return _target.state == Fighter.State.ATTACK and _target.attack.ult_cost > 0.0 and _target.attack.phase == Attack.Phase.STARTUP


func _intend(intent: Intent, hold: int, why: String) -> void:
	_intent = intent
	_hold = hold
	_why = why
	print("[BossAI] %s — %s" % [Intent.keys()[intent], why])


func _can_use(boss: PlayableFighter, slot: StringName, dist: float) -> bool:
	var a := boss.slot_attack(slot, boss._column())
	return a != null and a.cooldown_left == 0 and boss.ult >= a.ult_cost and (a.start_range <= 0.0 or dist <= a.start_range)


## 상대 뒤(보스 반대쪽) corner_margin 안에 벽이 있나.
func _cornered(boss: PlayableFighter) -> bool:
	var away := signf(_target.global_position.x - boss.global_position.x)
	var wall := _target.move_and_collide(Vector2(away * corner_margin, 0.0), true)
	return wall != null and absf(wall.get_normal().x) > 0.7


func _ult_ready(boss: PlayableFighter) -> bool:
	var a := boss.slot_attack(&"ult", boss._column())
	return a != null and a.cooldown_left == 0 and boss.ult >= a.ult_cost


func _face(boss: PlayableFighter) -> void:
	var dx := _target.global_position.x - boss.global_position.x
	if dx != 0.0:
		boss.set_facing(1 if dx > 0.0 else -1)


# ── 콤보 루트 ──

## 지금 페이즈 루트에서 step부터 (없으면 그 기술 하나).
func _attack(boss: PlayableFighter, step: String, why: String) -> void:
	var route: PackedStringArray = [route_normal, route_detonation, route_beyond][boss._column()]
	var i := route.find(step)
	_go(boss, route.slice(i) if i >= 0 else PackedStringArray([step]), why)


func _go(boss: PlayableFighter, route: PackedStringArray, why: String) -> void:
	_route = route
	_step = -1
	_last = false
	_judged = null
	_intend(Intent.ATTACK, 0, why)
	_link_or_stop(boss)


## 매 틱: 눌러 둔 단계가 실제로 시작됐는지 보고, 지금 단계가 실제로 맞았으면 다음 단계를 누른다.
func _follow_route(boss: PlayableFighter) -> void:
	var state := boss.state
	if state == Fighter.State.HITSTUN or state == Fighter.State.GUARDSTUN or state == Fighter.State.SBS:
		_end_route("끊김 (%s)" % Fighter.State.keys()[state])
		return
	if _linking:
		if _started(boss):
			_step += 1
			_cur = _next
			_linking = false
			_judged = null
			_step_hit = false
			_log("→ %s" % _step_label(boss))
		elif state == Fighter.State.ATTACK and boss.attack != _from:
			_end_route("다른 행동으로 바뀜 (%s)" % boss.attack.name)  # 페이즈 전환 동작, ARC 반격 등
			return
		elif boss.has_pending_press():
			return  # 버퍼가 기다리는 중 (캔슬 창·ARC 전환 구간·대시 끝) — 실패 아님
		elif state == Fighter.State.FREE:
			_end_route("연결 실패 — %s 안 나감" % _next)
			return
		else:
			_press(boss, _next)  # 아직 이어질 수 있다: 다시 누름
			return
	if state == Fighter.State.ATTACK and boss.attack.landed and not _target.last_guarded:
		_step_hit = true
	if state == Fighter.State.FREE:
		var what := _cur + (" 맞음" if _step_hit else " 안 맞음")
		if _step >= _route.size() - 1:
			_route_landed = _step_hit
			_end_route("끝까지 (마지막 %s)" % what)
		elif _last:
			_end_route("여기까지 (%s)" % what)
		else:
			_end_route("%s — 멈춤" % what)
		return
	if _last or _step >= _route.size() - 1:
		return
	if _cur == "arc" or _cur == "dash":
		_link_or_stop(boss)  # ARC 자세·대시에서 바로 다음 기술 (전환 구간·대시 공격)
		return
	var next := _route[_step + 1]
	if state != Fighter.State.ATTACK or boss.attack == _judged or not _hit_confirmed(boss, next):
		return
	_judged = boss.attack
	if not (next == "o" and boss.attack.chain_next) and _mood != Mood.RAMPAGE and boss.rng.randf() >= route_continue[boss._column()]:
		_last = true
		_log("일부러 끊음 (%s 뒤)" % boss.attack.name)
		return
	_link_or_stop(boss)


## 지금 기술이 실제로 맞았나 (가드 아님). 후속 동작(BT → BTChain 등)이 있으면 마지막 동작에서 판정.
## 가드당하면 O 연타만 기존 규칙대로 이어진다.
func _hit_confirmed(boss: PlayableFighter, next: String) -> bool:
	var a := boss.attack
	if a.follow_up != null or not a.can_cancel():
		return false
	return not _target.last_guarded or (next == "o" and a.chain_next != null)


func _link_or_stop(boss: PlayableFighter) -> void:
	var step := _choose(boss, _step + 1)
	if step:
		_link(boss, step)
	else:
		_last = true
		_log("%s 못 씀 (쿨타임·자원) — 여기까지" % _route[_step + 1])


func _link(boss: PlayableFighter, step: String) -> void:
	_linking = true
	_next = step
	_expect = _resolve(boss, step)
	_from = boss.attack
	_press(boss, step)


## i번 단계의 대안("ult|up") 중 지금 쓸 수 있는 첫 번째, 없으면 "". fresh = 공격 캔슬이 아니라 새로 시작(ARC 전환 뒤).
## 대시는 지금 행동이 끝난 뒤 FREE에서 나가므로 쿨타임은 실행 때 판정. ARC는 그다음 단계도 쓸 수 있어야 한다 (헛 ARC 방지).
func _choose(boss: PlayableFighter, i: int, fresh := false) -> String:
	for step in _route[i].split("|"):
		var ok := step == "dash"
		if step == "arc":
			ok = boss.arc_counter != null and i + 1 < _route.size() and _choose(boss, i + 1, true) != ""
		elif not ok:
			var a: Attack = _resolve(boss, step, fresh)
			ok = a != null and a.cooldown_left == 0 and boss.ult >= a.ult_cost and (step != "ult" or _target.state == Fighter.State.SBS)
		if ok:
			return step
	return ""


## 단계가 시작시킬 것: Attack (O는 공격 중이면 연타 다음 타), 또는 &"arc" / &"dash".
func _resolve(boss: PlayableFighter, step: String, fresh := false) -> Variant:
	if step == "arc" or step == "dash":
		return StringName(step)
	if step == "o" and boss.state == Fighter.State.ATTACK and not fresh:
		return boss.attack.chain_next
	return boss.slot_attack(step, boss._column())


func _press(boss: PlayableFighter, step: String) -> void:
	if step == "arc":
		boss.press_counter()
	elif step == "dash":
		var dx := _target.global_position.x - boss.global_position.x
		boss.press_dash(boss.facing if dx == 0.0 else int(signf(dx)))
	else:
		boss.press_attack(step)


func _started(boss: PlayableFighter) -> bool:
	if _expect is Attack:
		return boss.state == Fighter.State.ATTACK and boss.attack == _expect
	if _expect == &"arc":
		return boss.state == Fighter.State.ARC
	return boss.state == Fighter.State.DASH


func _end_route(why: String) -> void:
	_log(why)
	_clear_route()


# ── 기분: RAMPAGE·GLOAT ──

## 매 틱 (히트스톱 제외): 기분 시간, 끝 조건, 계기(견제 지속·페이즈 전환), GLOAT 시작 시점.
func _tick_mood(boss: PlayableFighter) -> void:
	if _rampage_cd > 0:
		_rampage_cd -= 1
	var styled := _target as PlayableFighter
	var far := absf(_target.global_position.x - boss.global_position.x) > bt_range
	_zoning = _zoning + 1 if far and styled != null and styled.has_style_change() and styled.style == 0 else 0
	var phase := boss._column()
	if _seen_phase >= 0 and phase != _seen_phase:
		_phase_rampage = true
	_seen_phase = phase
	var hurt := boss.state == Fighter.State.HITSTUN or boss.state == Fighter.State.SBS
	match _mood:
		Mood.RAMPAGE:
			if hurt:
				_set_mood(Mood.STALK, "폭주 끊김 (%s)" % Fighter.State.keys()[boss.state])
			else:
				_mood_left -= 1
				if _mood_left <= 0 and _route.is_empty():
					_set_mood(Mood.GLOAT, "폭주 끝")
		Mood.GLOAT:
			if hurt:
				_set_mood(Mood.STALK, "첫 공략당함 — 정상 시간")
			elif _gloat_started:
				_mood_left -= 1
				_guard_left = maxi(_guard_left - 1, 0)
				if _mood_left <= 0:
					_set_mood(Mood.STALK, "여유 끝")
			elif _route.is_empty() and boss.state == Fighter.State.FREE and boss.is_on_floor():
				_gloat_started = true
				_mood_left = int(gloat_frames[phase])
				_guard_left = int(gloat_guard[phase])
				_tint(true)
				print("[BossAI] GLOAT 시작 — %df (보장 %df)" % [_mood_left, _guard_left])
	if _phase_rampage and boss.state == Fighter.State.FREE and _route.is_empty():
		_phase_rampage = false
		_enter_rampage(boss, "페이즈 전환 직후")


## 루트가 막 끝났다: 폭주 시간이 다 됐으면 GLOAT, STALK에서 끝까지 맞혔으면 확률로 GLOAT, 아니면 구석 풀어주기.
func _on_route_end(boss: PlayableFighter) -> void:
	var landed := _route_landed
	_route_landed = false
	if boss.state != Fighter.State.FREE and boss.state != Fighter.State.ATTACK:
		return  # 맞아서 끊김 — _tick_mood가 다음 틱에 처리
	if _mood == Mood.RAMPAGE:
		if _mood_left <= 0:
			_set_mood(Mood.GLOAT, "폭주 끝 — 콤보 마무리")
	elif _mood == Mood.STALK:
		if landed and boss.rng.randf() < gloat_after_combo[boss._column()]:
			_set_mood(Mood.GLOAT, "콤보 다 맞힘 — 여유")
		elif boss.state == Fighter.State.FREE and _cornered(boss):
			_intend(Intent.BACK, int(release_frames[boss._column()]), "구석 풀어줌 — 물러남")


## GLOAT 중 (FREE): 공격·접근 없음. 상대를 바라보고 서 있고, 상대가 구석이면 뒤로 물러난다.
func _gloat(boss: PlayableFighter) -> void:
	if not boss.is_on_floor():
		return
	_face(boss)
	var back := _gloat_started and _cornered(boss)
	boss.velocity.x = -boss.facing * walk_speed[boss._column()] if back else 0.0
	_intent = Intent.BACK if back else Intent.WAIT
	_why = "여유 — 물러남" if back else "여유"


func _enter_rampage(boss: PlayableFighter, why: String) -> void:
	_set_mood(Mood.RAMPAGE, why)
	_mood_left = int(rampage_frames[boss._column()])
	_hold = 0


func _set_mood(mood: Mood, why: String) -> void:
	if _mood == Mood.RAMPAGE and mood != Mood.RAMPAGE:
		_rampage_cd = rampage_cooldown
	if mood != _mood:
		print("[BossAI] 기분 %s → %s — %s" % [Mood.keys()[_mood], Mood.keys()[mood], why])
	_mood = mood
	_mood_left = 0
	_guard_left = 0
	_gloat_started = false
	_tint(false)
	if mood != Mood.RAMPAGE:
		_intent = Intent.NONE
		_hold = 0


# ── 반응 ──

## 보스가 맞은 순간 (Hurtbox 신호, 히트스톱 전): 이번 피격의 반응 배율과 읽기 ARC 학습.
func _on_hit_received(hitbox: HitboxComponent, _result: HurtboxComponent.Result) -> void:
	_hit_scale = 0.0 if in_gloat_guard() else gloat_reaction_scale if _mood == Mood.GLOAT else 1.0
	var by := hitbox.get_parent().name
	_repeat = _repeat + 1 if by == _last_hit_by else 0
	_last_hit_by = by


## 매 틱 (히트스톱 제외): 사건 감지 → 1회 판정 → 지연 → 재확인 → press_counter (사람과 같은 버퍼·규칙).
func _react(boss: PlayableFighter) -> void:
	var phase := boss._column()
	var scale := _reaction_scale()
	# RIT: 내 신호가 뜬 순간
	var own := boss.rit_signal > 0
	if own and not _saw_rit:
		_rit_in = _roll(boss, rit_reaction_chance[phase] * _hit_scale, rit_reaction_delay[phase], "RIT")
	_saw_rit = own
	if _rit_in >= 0:
		if not own or boss.state != Fighter.State.HITSTUN:
			_rit_in = -1
		elif _rit_in == 0:
			_rit_in = -1
			_clear_route()
			boss.press_counter()
			print("[BossAI] 반응 RIT")
		else:
			_rit_in -= 1
	# 재카운터: 플라인 신호가 뜬 순간
	var theirs := _target.rit_signal > 0
	if theirs and not _saw_target_rit and _arc_in < 0:
		_arc_in = _roll(boss, recounter_chance[phase] * scale, recounter_delay[phase], "재카운터 ARC")
		_arc_why = "재카운터"
		_arc_read = null
	_saw_target_rit = theirs
	# 읽기 ARC: STALK 중 내가 FREE일 때 플라인이 가까이서 공격을 시작한 순간
	var started := _target.attack if _target.state == Fighter.State.ATTACK else null
	if started and started != _saw_target_attack and _arc_in < 0 and _mood == Mood.STALK and boss.state == Fighter.State.FREE 			and absf(_target.global_position.x - boss.global_position.x) <= read_arc_range:
		var learned := minf(read_arc_learn * _repeat, read_arc_learn_cap) if started.name == _last_hit_by else 0.0
		_arc_in = _roll(boss, (read_arc_chance[phase] + learned) * scale, read_arc_delay[phase], "읽기 ARC ← %s" % started.name)
		_arc_why = "읽기"
		_arc_read = started
	_saw_target_attack = started
	if _arc_in >= 0:
		if not _arc_still_valid(boss):
			_arc_in = -1
		elif _arc_in == 0:
			_arc_in = -1
			_clear_route()
			boss.press_counter()
			print("[BossAI] 반응 ARC (%s)" % _arc_why)
		else:
			_arc_in -= 1


## 확률 1회: 반응하면 지연(프레임), 아니면 -1.
func _roll(boss: PlayableFighter, chance: float, delay: float, what: String) -> int:
	if chance <= 0.0:
		return -1
	var yes := boss.rng.randf() < chance
	print("[BossAI] %s %s (%.0f%%)" % [what, "반응 예정" if yes else "안 함", chance * 100.0])
	return int(delay) if yes else -1


## GLOAT: 보장 구간 0, 그 뒤 gloat_reaction_scale, 아니면 1.
func _reaction_scale() -> float:
	if _mood != Mood.GLOAT:
		return 1.0
	return 0.0 if in_gloat_guard() else gloat_reaction_scale


## ARC 실행 직전: 이유가 아직 유효하고 내가 ARC를 낼 수 있는 상태인가 (공격 중이면 캔슬 가능한 공격만 — 판정은 Fighter).
func _arc_still_valid(boss: PlayableFighter) -> bool:
	if _reaction_scale() == 0.0:
		return false
	var can := boss.state == Fighter.State.FREE or (boss.state == Fighter.State.ATTACK and boss.attack.cancelable)
	if not can:
		return false
	if _arc_why == "재카운터":
		return _target.rit_signal > 0 or _target.state == Fighter.State.ATTACK
	return _target.state == Fighter.State.ATTACK and _target.attack == _arc_read and _arc_read.phase != Attack.Phase.RECOVERY


## GLOAT 보장 구간인가 (이때는 RIT·ARC 반응 안 함).
func in_gloat_guard() -> bool:
	return _mood == Mood.GLOAT and (not _gloat_started or _guard_left > 0)


## 툴킷 F8: 기분 강제 순환 STALK → RAMPAGE → GLOAT (후속타 끝나면 시작) → STALK.
func cycle_mood() -> void:
	var boss := get_parent() as PlayableFighter
	if boss == null or boss.is_human():
		return
	_clear_route()
	match _mood:
		Mood.STALK:
			_enter_rampage(boss, "F8")
		Mood.RAMPAGE:
			_set_mood(Mood.GLOAT, "F8")
		_:
			_set_mood(Mood.STALK, "F8")


func _tint(on: bool) -> void:
	var body := get_parent() as CanvasItem
	if body:
		body.modulate = gloat_tint if on else Color.WHITE


func _step_label(boss: PlayableFighter) -> String:
	return boss.attack.name if _expect is Attack else _cur.to_upper()


func _log(text: String) -> void:
	print("[Route] %s" % text)
