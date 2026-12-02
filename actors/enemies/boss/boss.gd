extends Fighter

## 폭발의 왕. 지금은 AI 없이 서서 맞기만 한다 (STEP 1 전투 테스트 대상).
## AI가 생기면 _control()을 덮어써서 Player와 같은 Fighter API(start_attack 등)를 직접 부른다.
## 수치는 boss_tuning.cfg.


func _enter_tree() -> void:
	Tuning.apply(self)
