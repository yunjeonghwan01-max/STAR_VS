extends PlayableFighter

## 폭발의 왕. Plyin과 같은 조작 규격(PlayableFighter): 슬롯 표는 boss.tscn — O = O 3연타(O → O2 → O3, 맞으면 이어짐),
## 중립 SKILL = IF(슈퍼아머 돌진) [임시]. 스타일이 없어 B 열만 쓰고 STYLE 키는 무시한다 (고유 메커니즘 Detonation은 아직 없음).
## 기본은 AI: 자식 TestBehavior(combat/fighter/test_behavior.gd, 진짜 AI 아님)가 고른다. 역할 바꾸기(툴킷 0)로 사람이 조작.
## 수치는 boss_tuning.cfg.

@onready var o: Attack = $Combat/O
@onready var inferno: Attack = $Combat/IF


func _enter_tree() -> void:
	Tuning.apply(self)


func debug_text() -> String:
	var text := super()
	if o.armor_priority == 0:
		return text
	var armor := "  O아머 P%d %s" % [o.armor_priority, "[켜짐]" if attack == o and o.current_armor() > 0 else "(O 선딜·판정 중에만)"]
	var line_end := text.find("\n")
	return text + armor if line_end < 0 else text.insert(line_end, armor)
