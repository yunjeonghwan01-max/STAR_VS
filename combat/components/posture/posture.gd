class_name PostureComponent
extends Node

## 자세 게이지 (POSTURE). HP와 별개로 "최근까지 이어진 압박"을 나타낸다 (combat_rules.md 5장).
##   - 맞거나 막을 때 Hurtbox가 add()로 쌓는다 (양은 공격의 Hitbox가 정한다).
##   - 마지막으로 쌓인 뒤 recovery_delay 프레임이 지나면 프레임마다 recovery_per_frame씩 줄어든다.
##   - 최대치에 닿으면 broken → Fighter가 SBS에 들어간다. SBS 동안은 잠겨서 쌓이지도 줄지도 않는다(locked).
## 프레임 단위로 세므로 Fighter가 매 물리 틱(히트스톱 제외) tick()을 부른다 — 슬로모·프레임 진행에서도 같은 결과.

signal broken

@export var max_posture: float = 100.0
## 마지막 자세 피해 뒤 회복이 시작되기까지 (프레임).
@export var recovery_delay: int = 90
## 회복이 시작된 뒤 프레임마다 줄어드는 양.
@export var recovery_per_frame: float = 0.5

var posture: float = 0.0
## SBS 중에는 true. reset()으로 풀린다.
var locked: bool = false
## 디버그 HUD용 마지막 자세 피해량.
var last_damage: float = 0.0
var _since_damage: int = 0


func add(amount: float) -> void:
	if locked or amount <= 0.0:
		return
	posture = minf(posture + amount, max_posture)
	last_damage = amount
	_since_damage = 0
	if posture >= max_posture:
		locked = true
		broken.emit()


func tick() -> void:
	if locked:
		return
	_since_damage += 1
	if _since_damage > recovery_delay:
		posture = maxf(posture - recovery_per_frame, 0.0)


## SBS가 끝나면 0으로 되돌린다.
func reset() -> void:
	posture = 0.0
	locked = false
	_since_damage = 0
