extends Fighter

## 폭발의 왕. O 3연타(O → O2 → O3, 맞으면 이어짐)와 IF(슈퍼아머 돌진). 진짜 AI는 아직 없다.
## 무엇을 할지는 자식 TestBehavior(boss_test_behavior.gd)가 고른다 — 진짜 AI로 바꿀 때 그 노드만 교체한다.
## AI도 Player와 같은 Fighter API(start_attack, start_dash, set_facing)를 직접 부른다.
## 수치는 boss_tuning.cfg.

@onready var o: Attack = $Combat/O
@onready var inferno: Attack = $Combat/IF
@onready var test_behavior: Node = get_node_or_null(^"TestBehavior")


func _enter_tree() -> void:
	Tuning.apply(self)


func _pre_tick() -> void:
	if test_behavior and hitstop == 0:
		test_behavior.control(self, o)


## TestBehavior가 FREE의 행동(velocity 포함)을 이미 정했다. 없으면 기본(땅에서 정지).
func _control(delta: float) -> void:
	if test_behavior == null:
		super(delta)


func debug_text() -> String:
	var text := super()
	if test_behavior == null:
		return text
	var mode := "  모드 %s" % test_behavior.mode_name()
	if o.armor_priority > 0:
		mode += "  O아머 P%d %s" % [o.armor_priority, "[켜짐]" if attack == o and o.current_armor() > 0 else "(O 선딜·판정 중에만)"]
	var line_end := text.find("
")
	return text + mode if line_end < 0 else text.insert(line_end, mode)
