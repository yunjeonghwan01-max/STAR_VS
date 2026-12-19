extends PlayableFighter

## 폭발의 왕. Plyin과 같은 조작 규격(PlayableFighter). 열 = 페이즈 (NORMAL → DETONATION → BEYOND, boss.md).
## 슬롯 표 (STEP 4 테스트 배치): O = O / O+, 중립 SKILL = IF / IF+, 위 SKILL = BT / BT+, 아래 SKILL = AGD / AGD+,
## ULT = RULE(NORMAL) / RULE+(DETONATION) / END(BEYOND). NORMAL은 PlayableFighter의 B 열(o_b, skill_*_b, ult_b)을 쓰고,
## DETONATION·BEYOND는 *_det 슬롯 (BEYOND는 명시된 변화 — 쿨타임 감소·속도·대시·END — 만 다르고 기술은 DETONATION 그대로).
##
## 페이즈 전환 (STEP 4): 요청은 request_phase_step() 한 곳 — 수동(STYLE 키) / 자동(체력 비율, [임시] 60%·25%) 정책이 같은 길로
## 요청하고, AI 행동은 페이즈를 직접 바꾸지 않는다. 요청은 (출발, 목표) 한 단계로 보류되며 겹쳐 쌓이지 않는다.
## FREE(행동 가능, 공중 포함)·히트스톱 아님일 때만 실행 — 공격·경직·SBS·ARC·대시 중엔 기다린다 (전환으로 탈출 불가).
## 실행 직전 출발 페이즈가 그대로인지 다시 본다. 실행 = 전환 동작(to_detonation / to_beyond, 선딜 동안 무적 [제안])을
## 시작하는 순간 페이즈가 바뀐다. HP·자세·ULT·카운터 잠김·공중 대시는 그대로, 같은 슬롯 기술의 남은 쿨타임은
## 새 기술로 이어진다 (IF → IF+). BEYOND: 이후 쓰는 기술의 쿨타임 × beyond_cooldown_scale, 이동·달리기 빨라짐, 대시가 길고 빠름.
## 역할 바꾸기는 페이즈·보류 요청을 건드리지 않는다.
## 기본은 AI: 자식 TestBehavior 모드 AI → 형제 BossAI(boss_ai.gd, boss.md "AI — 야수"). 테스트 행동은 F6. 수치는 boss_tuning.cfg.

enum BossPhase { NORMAL, DETONATION, BEYOND }
enum PhasePolicy { FOLLOW_CONTROL, MANUAL, AUTO }

## 전환 정책: FOLLOW_CONTROL = 사람이 조작하면 수동(STYLE 키), AI면 자동 / MANUAL = 항상 수동 / AUTO = 항상 자동.
@export var phase_policy: PhasePolicy = PhasePolicy.FOLLOW_CONTROL
## 자동: 체력 비율이 이 이하가 되면 다음 페이즈 요청 [임시 — open_questions "페이즈 전환 조건 60% / 25% 안"]. 0이면 그 자동 전환 없음.
@export var detonation_hp_ratio: float = 0.6
@export var beyond_hp_ratio: float = 0.25
## DETONATION·BEYOND 슬롯.
@export var o_det: Attack
@export var skill_up_det: Attack
@export var skill_neutral_det: Attack
@export var skill_down_det: Attack
## DETONATION ULT (RULE+) / BEYOND ULT (END).
@export var ult_det: Attack
@export var ult_beyond: Attack
## 전환 동작.
@export var to_detonation: Attack
@export var to_beyond: Attack
## BEYOND: 쓰는 기술의 쿨타임 배율 / 걷기·달리기 배율 / 대시 속도·길이(프레임) [임시].
@export var beyond_cooldown_scale: float = 0.6
@export var beyond_speed_scale: float = 1.25
@export var beyond_dash_speed: float = 2400.0
@export var beyond_dash_frames: int = 6
## 페이즈 색 (몸 그림에 곱함): NORMAL / DETONATION(빨강·노랑 불) / BEYOND(검붉은 불).
@export var phase_tints: Array[Color] = [Color.WHITE, Color(1.35, 0.85, 0.45), Color(0.8, 0.3, 0.3)]
## 각성 이펙트 (STEP 5, 임시 그림): 페이즈가 바뀌는 순간 몸 중심의 대폭발, 그 페이즈 동안 켜 두는 코트 밑단 불 (자식 노드).
@export var detonation_awaken: PackedScene
@export var beyond_awaken: PackedScene
## 페이즈 전환 순간 퍼지는 💥 충격파 (STEP 7A, ShapeVfx RING). 화면도 크게 흔들린다.
@export var phase_wave: PackedScene
@export var detonation_fire: CanvasItem
@export var beyond_fire: CanvasItem

var phase: BossPhase = BossPhase.NORMAL
## 보류된 전환 요청 (출발 → 목표). -1이면 없음.
var pending_from: int = -1
var pending_to: int = -1

@onready var o: Attack = $Combat/O
@onready var inferno: Attack = $Combat/IF
@onready var _sprite: CanvasItem = $Visual/Sprite2D


func _enter_tree() -> void:
	Tuning.apply(self)


## 임시: 경직 애니메이션만 있고 나머지는 idle (달리기·점프 시트는 아직 연결 안 함).
func _update_animation() -> void:
	if _play_hitstun_animation() or _play_attack_pose():
		return
	if animation_player.assigned_animation != &"idle":
		animation_player.play(&"idle")


func slot_attack(slot: StringName, column: int) -> Attack:
	if column == BossPhase.NORMAL:
		return super(slot, 1)
	match slot:
		&"o":
			return o_det
		&"up":
			return skill_up_det
		&"neutral":
			return skill_neutral_det
		&"down":
			return skill_down_det
		&"ult":
			return ult_beyond if column == BossPhase.BEYOND else ult_det
	return null


func _column() -> int:
	return phase


func _target_column() -> int:
	return phase


func _on_style_pressed() -> void:
	if is_manual_policy():
		request_phase_step("STYLE")


func is_manual_policy() -> bool:
	return phase_policy == PhasePolicy.MANUAL or (phase_policy == PhasePolicy.FOLLOW_CONTROL and is_human())


## 다음 페이즈 한 단계를 요청한다. 이미 보류 중이거나 BEYOND면 무시. 요청을 받았으면 true.
func request_phase_step(reason: String) -> bool:
	if pending_to >= 0:
		return false
	if phase == BossPhase.BEYOND:
		log_event("페이즈 전환 요청 무시 — 이미 BEYOND (%s)" % reason)
		return false
	pending_from = phase
	pending_to = phase + 1
	log_event("페이즈 전환 요청 %s → %s (%s)" % [phase_name(pending_from), phase_name(pending_to), reason])
	return true


func _pre_tick() -> void:
	if not is_manual_policy():
		_check_auto()
	super()
	_try_phase()


func _check_auto() -> void:
	var ratio := float(health.hp) / float(health.max_hp)
	if phase == BossPhase.NORMAL and detonation_hp_ratio > 0.0 and ratio <= detonation_hp_ratio:
		request_phase_step("자동: 체력 %.0f%%" % (ratio * 100.0))
	elif phase == BossPhase.DETONATION and beyond_hp_ratio > 0.0 and ratio <= beyond_hp_ratio:
		request_phase_step("자동: 체력 %.0f%%" % (ratio * 100.0))


func _try_phase() -> void:
	if pending_to < 0 or state != State.FREE or hitstop > 0 or health.is_dead():
		return
	if phase != pending_from:
		log_event("페이즈 전환 요청 버림 — 이미 %s" % phase_name(phase))
		pending_from = -1
		pending_to = -1
		return
	var motion := to_detonation if pending_to == BossPhase.DETONATION else to_beyond
	if motion and not start_attack(motion):
		return
	_enter_phase(pending_to as BossPhase)
	pending_from = -1
	pending_to = -1


func _enter_phase(next: BossPhase) -> void:
	for slot in [&"o", &"up", &"neutral", &"down", &"ult"]:
		var before := slot_attack(slot, phase)
		var after := slot_attack(slot, next)
		if before and after and before != after:
			after.cooldown_left = maxi(after.cooldown_left, before.cooldown_left)
	phase = next
	vfx_heat = phase
	if phase == BossPhase.BEYOND:
		cooldown_scale = beyond_cooldown_scale
		move_speed *= beyond_speed_scale
		run_speed *= beyond_speed_scale
		dash_speed = beyond_dash_speed
		dash_frames = beyond_dash_frames
	_sprite.self_modulate = phase_tints[phase]
	_spawn_effect(detonation_awaken if phase == BossPhase.DETONATION else beyond_awaken)
	_spawn_effect(phase_wave)
	ShakeCamera.big(get_tree(), 1.5)
	if detonation_fire:
		detonation_fire.visible = phase == BossPhase.DETONATION
	if beyond_fire:
		beyond_fire.visible = phase == BossPhase.BEYOND
	log_event("페이즈 → %s" % phase_name(phase))


static func phase_name(value: int) -> String:
	return BossPhase.keys()[value]


func debug_text() -> String:
	var text := super()
	var extra := "  %s [%s]%s" % [phase_name(phase), "수동" if is_manual_policy() else "자동",
		" 보류 → %s" % phase_name(pending_to) if pending_to >= 0 else ""]
	if o.armor_priority > 0:
		extra += "  O아머 P%d %s" % [o.armor_priority, "[켜짐]" if attack == o and o.current_armor() > 0 else "(O 선딜·판정 중에만)"]
	var line_end := text.find("\n")
	return text + extra if line_end < 0 else text.insert(line_end, extra)
