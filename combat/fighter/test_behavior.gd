extends Node

## 테스트 행동 (진짜 AI 아님). 사람이 조작하지 않는 PlayableFighter(기본은 보스, 역할 바꾸기 뒤엔 Plyin)가 무엇을 할지 고른다.
## PlayableFighter의 자식 노드 TestBehavior. 실제 AI가 생기면 이 노드를 지우거나 바꾸면 된다 — Fighter는 control()만 부른다.
## O = 그 캐릭터의 지금 열(스타일·페이즈)의 O 첫 타(o_attack()), 돌진 기술 = rush_slot 슬롯의 기술 (보스 neutral = IF·IF+, Plyin up = LX).
## 기술은 사람 입력과 같은 slot_attack → start_attack 경로로 나간다. 페이즈는 바꾸지 않는다 (보스 자동 전환 정책이 따로 요청).
## 툴킷 명령(F6·F7·F9)은 사람이 조작하지 않는 쪽에만 듣는다.
##   PASSIVE  - 가만히 서 있는 샌드백 (RIT·재카운터도 안 함 — 콤보 실험용)
##   REPEAT   - 공격이 끝나고 repeat_interval 프레임마다 플레이어 쪽을 보고 O (사거리 무시 — 판정·타이밍 실험용)
##   APPROACH - 사거리 안이면 O, if_range 안이면 rush_slot 기술(쿨타임이면 걸음), 더 멀면 걸어서(아주 멀면 대시로) 접근,
##              끝나면 approach_wait 프레임 대기
## O가 맞으면(가드 포함) 모든 모드에서 연타 다음 타(chain_next)로 이어 친다 (STEP 3).
##   GUARD    - 제자리에서 플라인 반대쪽을 누르고 있다 (뒤로 가드 검증·자세 압박 실험용. 기획상 보스는 원래 가드하지 않는다)
##   ARC      - 제자리에서 ARC 카운터 자세를 반복 (repeat_interval 간격). 플라인 공격을 받아내는 샌드백
##   TRAINING - 격투게임 연습장 "첫 타 후 가드": 처음엔 노가드, 맞은 뒤 경직이 한 번이라도 풀리면(FREE) 그때부터 가드.
##              training_reset 프레임 동안 아무것도 안 맞으면(경직·가드 경직·SBS 아님) 다시 노가드. 공격·카운터 안 함
##   AI       - 진짜 AI: 형제 노드 BossAI(actors/enemies/boss/boss_ai.gd)에 통째로 맡긴다 (보스 기본 모드). BossAI가 없으면(플라인) 순환에서 건너뜀.
##              F7(공격 요청)은 이 모드에선 무시된다.
## PASSIVE를 뺀 모드 공통 카운터 (STEP 2D, 임시 반응 — 진짜 AI 아님):
##   자기 RIT 신호가 뜨면 rit_response_chance 확률로 rit_reaction 프레임 뒤 RIT,
##   플라인의 RIT 신호가 뜨면 recounter_chance 확률로 recounter_reaction 프레임 뒤 ARC (공격 중이면 캔슬 = 재카운터).
## 툴킷: F6 모드 순환, F7 공격 1회 요청 (FREE일 때만 받아들인다), F9 O 슈퍼아머 순환.
## 로그 접두어 [BossTest]는 예전 이름 그대로 둔다 (테스트 출력 호환).

enum Mode { PASSIVE, REPEAT, APPROACH, GUARD, ARC, TRAINING, AI }

@export var mode: Mode = Mode.PASSIVE
## REPEAT·ARC: 공격(자세)이 끝난 뒤 다음까지 (프레임).
@export var repeat_interval: int = 60
## APPROACH: 이 거리(px, 중심 사이) 안이면 공격.
@export var attack_range: float = 140.0
## APPROACH: 걷는 속도 (px/s).
@export var approach_speed: float = 180.0
## APPROACH: 이 거리보다 멀면 대시로 접근. 0이면 대시 안 씀.
@export var approach_dash_distance: float = 600.0
## APPROACH: 공격이 끝난 뒤 쉬는 시간 (프레임).
@export var approach_wait: int = 40
## APPROACH: 공격 사거리 밖이고 이 거리(px) 안이면 rush_slot 기술.
@export var if_range: float = 320.0
## APPROACH의 돌진 기술 슬롯 (o / up / neutral / down). 비어 있으면 안 씀.
@export var rush_slot: StringName = &""
## 자기 RIT 신호를 보고 RIT를 쓸 확률 (0~1) / 반응까지 (프레임).
@export var rit_response_chance: float = 0.5
@export var rit_reaction: int = 6
## 플라인의 RIT 신호를 보고 ARC로 받아칠 확률 (0~1) / 반응까지 (프레임).
@export var recounter_chance: float = 0.3
@export var recounter_reaction: int = 6
## TRAINING: 마지막으로 맞거나 막은 뒤 이 프레임 동안 조용하면 다시 노가드 [임시].
@export var training_reset: int = 90

var _wait := 0
var _attack_requested := false
## 반응까지 남은 프레임 (-1 = 이번 신호에는 반응 안 함 / 신호 없음).
var _rit_in := -1
var _recounter_in := -1
var _saw_own_signal := false
var _saw_target_signal := false
## TRAINING: 이번 연습에서 맞았나 / 가드 중인가 / 조용히 지난 프레임.
var _training_hit := false
var _training_guard := false
var _training_quiet := 0


@onready var _fighter: PlayableFighter = get_parent()
@onready var _ai: Node = get_node_or_null(^"../BossAI")


func _ready() -> void:
	add_to_group(&"test_behavior")


func cycle_mode() -> void:
	if _fighter.is_human():
		return
	mode = ((mode + 1) % Mode.size()) as Mode
	if mode == Mode.AI and _ai == null:
		mode = Mode.PASSIVE
	reset_control()
	_training_hit = false
	_training_guard = false
	print("[BossTest] %s 모드: %s" % [_fighter.name, Mode.keys()[mode]])


## O 첫 타의 슈퍼아머를 순환한다: 없음 → P1 → P2 → P3 (툴킷 F9).
func cycle_armor() -> void:
	if _fighter.is_human():
		return
	var attack: Attack = _fighter.o_attack()
	attack.armor_priority = (attack.armor_priority + 1) % 4
	print("[BossTest] O 슈퍼아머: %s" % ("없음" if attack.armor_priority == 0 else "P%d" % attack.armor_priority))


## 다음 물리 틱에 공격 1회를 요청한다. 그때 FREE가 아니면 거절된다.
func request_attack() -> void:
	if not _fighter.is_human():
		_attack_requested = true


## 역할 바꾸기·모드 순환: 기다림과 AI의 의도·루트·예약을 비운다 (버퍼는 PlayableFighter가 비움).
func reset_control() -> void:
	_wait = 0
	_rit_in = -1
	_recounter_in = -1
	if _ai:
		_ai.reset()


func mode_name() -> String:
	if mode == Mode.AI and _ai:
		return _ai.status()
	if mode == Mode.TRAINING:
		return "TRAINING (%s)" % ("가드" if _training_guard else "노가드")
	return Mode.keys()[mode]


## Fighter가 사람이 조작하지 않을 때 매 물리 틱(히트스톱 제외) 상태와 상관없이 부른다. 행동은 FREE일 때만 고른다.
func control(boss: PlayableFighter) -> void:
	if mode == Mode.AI and _ai:
		_ai.control(boss)
		return
	var attack := boss.o_attack()
	var target := _target(boss)
	boss.hold_direction = 0
	if mode == Mode.TRAINING:
		_training(boss)
	if (mode == Mode.GUARD or (mode == Mode.TRAINING and _training_guard)) and target:
		boss.hold_direction = -1 if target.global_position.x > boss.global_position.x else 1
	if mode != Mode.PASSIVE and mode != Mode.TRAINING:
		_counters(boss, target)
	if boss.state == Fighter.State.ATTACK and boss.attack.chain_next and boss.attack.can_cancel():
		boss.start_attack(boss.attack.chain_next)
	if boss.state == Fighter.State.ATTACK or boss.state == Fighter.State.ARC:
		_wait = approach_wait if mode == Mode.APPROACH else repeat_interval
		return
	if _attack_requested:
		_attack_requested = false
		if boss.state == Fighter.State.FREE:
			_face_target(boss)
			boss.start_attack(attack)
		else:
			boss.log_event("공격 요청 거절 (%s)" % Fighter.State.keys()[boss.state])
		return
	if boss.state != Fighter.State.FREE:
		return
	if boss.is_on_floor():
		boss.velocity.x = 0.0
	if _wait > 0:
		_wait -= 1
		return
	if target == null:
		return
	match mode:
		Mode.REPEAT:
			_face_target(boss)
			boss.start_attack(attack)
		Mode.ARC:
			_face_target(boss)
			boss.start_arc()
		Mode.APPROACH:
			_face_target(boss)
			var distance := absf(target.global_position.x - boss.global_position.x)
			if distance <= attack_range:
				boss.start_attack(attack)
			elif distance <= if_range and _rush(boss) and boss.start_attack(_rush(boss)):
				pass
			elif approach_dash_distance > 0.0 and distance > approach_dash_distance and boss.start_dash(boss.facing):
				pass
			else:
				boss.velocity.x = boss.facing * approach_speed


func _training(boss: Fighter) -> void:
	var busy := boss.state == Fighter.State.HITSTUN or boss.state == Fighter.State.GUARDSTUN or boss.state == Fighter.State.SBS
	if busy:
		_training_quiet = 0
		_training_hit = _training_hit or boss.state != Fighter.State.GUARDSTUN
		return
	if _training_hit and not _training_guard:
		_training_guard = true  # 콤보가 끊겼다: 이제부터 가드
		boss.log_event("연습: 경직 풀림 → 가드")
	_training_quiet += 1
	if _training_quiet >= training_reset and (_training_hit or _training_guard):
		_training_hit = false
		_training_guard = false
		boss.log_event("연습: %df 조용 → 노가드로 초기화" % training_reset)


## 신호마다 한 번만 반응 여부를 정하고, 정했으면 반응 시간 뒤에 실행한다 (그 전에 신호가 꺼지면 취소).
func _counters(boss: Fighter, target: Fighter) -> void:
	var own_signal := boss.rit_signal > 0
	if own_signal and not _saw_own_signal:
		_rit_in = rit_reaction if randf() < rit_response_chance else -1
	_saw_own_signal = own_signal
	if not own_signal:
		_rit_in = -1
	elif _rit_in == 0:
		boss.start_rit()
		_rit_in = -1
	elif _rit_in > 0:
		_rit_in -= 1

	var target_signal := target != null and target.rit_signal > 0
	if target_signal and not _saw_target_signal:
		_recounter_in = recounter_reaction if randf() < recounter_chance else -1
	_saw_target_signal = target_signal
	if not target_signal:
		_recounter_in = -1
	elif _recounter_in == 0:
		boss.start_arc()
		_recounter_in = -1
	elif _recounter_in > 0:
		_recounter_in -= 1


func _rush(fighter: PlayableFighter) -> Attack:
	return fighter.slot_attack(rush_slot, fighter._column()) if rush_slot else null


func _face_target(boss: Fighter) -> void:
	var target := _target(boss)
	if target and target.global_position.x != boss.global_position.x:
		boss.set_facing(1 if target.global_position.x > boss.global_position.x else -1)


func _target(boss: Fighter) -> Fighter:
	for fighter in boss.get_tree().get_nodes_in_group(&"fighters"):
		if fighter != boss:
			return fighter
	return null
