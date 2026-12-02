extends Node

## 보스 테스트 행동 (진짜 AI 아님). 전투 검증용으로 보스가 무엇을 할지 고른다.
## Boss의 자식 노드 TestBehavior. 실제 AI가 생기면 이 노드를 지우거나 바꾸면 된다 — Boss는 control()만 부른다.
##   PASSIVE  - 가만히 서 있는 샌드백
##   REPEAT   - 공격이 끝나고 repeat_interval 프레임마다 플레이어 쪽을 보고 O (사거리 무시 — 판정·타이밍 실험용)
##   APPROACH - 사거리 밖이면 걸어서(멀면 대시로) 접근, 사거리 안이면 O, 끝나면 approach_wait 프레임 대기
##   GUARD    - 제자리에서 플라인 반대쪽을 누르고 있다 (뒤로 가드 검증·자세 압박 실험용. 기획상 보스는 원래 가드하지 않는다)
## 툴킷: F6 모드 순환, F7 공격 1회 요청 (FREE일 때만 받아들인다), F8 O 슈퍼아머 순환.

enum Mode { PASSIVE, REPEAT, APPROACH, GUARD }

@export var mode: Mode = Mode.PASSIVE
## REPEAT: 공격이 끝난 뒤 다음 공격까지 (프레임).
@export var repeat_interval: int = 60
## APPROACH: 이 거리(px, 중심 사이) 안이면 공격.
@export var attack_range: float = 140.0
## APPROACH: 걷는 속도 (px/s).
@export var approach_speed: float = 180.0
## APPROACH: 이 거리보다 멀면 대시로 접근. 0이면 대시 안 씀.
@export var approach_dash_distance: float = 600.0
## APPROACH: 공격이 끝난 뒤 쉬는 시간 (프레임).
@export var approach_wait: int = 40

var _wait := 0
var _attack_requested := false


func _ready() -> void:
	add_to_group(&"boss_test_behavior")


func cycle_mode() -> void:
	mode = ((mode + 1) % Mode.size()) as Mode
	_wait = 0
	print("[BossTest] 모드: %s" % Mode.keys()[mode])


## 보스 O의 슈퍼아머를 순환한다: 없음 → P1 → P2 → P3 (툴킷 F8).
func cycle_armor() -> void:
	var attack: Attack = get_parent().o
	attack.armor_priority = (attack.armor_priority + 1) % 4
	print("[BossTest] O 슈퍼아머: %s" % ("없음" if attack.armor_priority == 0 else "P%d" % attack.armor_priority))


## 다음 물리 틱에 공격 1회를 요청한다. 그때 FREE가 아니면 거절된다.
func request_attack() -> void:
	_attack_requested = true


func mode_name() -> String:
	return Mode.keys()[mode]


## Boss가 매 물리 틱(히트스톱 제외) 상태와 상관없이 부른다. 행동은 FREE일 때만 고른다.
func control(boss: Fighter, attack: Attack) -> void:
	var target := _target(boss)
	boss.hold_direction = 0
	if mode == Mode.GUARD and target:
		boss.hold_direction = -1 if target.global_position.x > boss.global_position.x else 1
	if boss.state == Fighter.State.ATTACK:
		_wait = repeat_interval if mode == Mode.REPEAT else approach_wait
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
		Mode.APPROACH:
			_face_target(boss)
			var distance := absf(target.global_position.x - boss.global_position.x)
			if distance <= attack_range:
				boss.start_attack(attack)
			elif approach_dash_distance > 0.0 and distance > approach_dash_distance and boss.start_dash(boss.facing):
				pass
			else:
				boss.velocity.x = boss.facing * approach_speed


func _face_target(boss: Fighter) -> void:
	var target := _target(boss)
	if target and target.global_position.x != boss.global_position.x:
		boss.set_facing(1 if target.global_position.x > boss.global_position.x else -1)


func _target(boss: Fighter) -> Fighter:
	for fighter in boss.get_tree().get_nodes_in_group(&"fighters"):
		if fighter != boss:
			return fighter
	return null
