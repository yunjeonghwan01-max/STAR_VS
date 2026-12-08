extends CanvasLayer

## 승패 화면 (roadmap M1). 누가 쓰러지면 화면에 K.O → ko_hold초 뒤 게임을 멈추고 결과 + 재도전 / 닫기.
## 연출(시간 정지·백열 등)은 roadmap A3에서.

@export var player: Fighter
@export var boss: Fighter
## K.O 글자만 보여주는 시간(초, 실제 시간). 그동안 전투는 계속 흘러 마지막 타격이 끝까지 보인다.
@export var ko_hold: float = 1.5

var _ko := false
@onready var _ko_label: Label = $KO
@onready var _menu: Control = $Menu
@onready var _result: Label = $Menu/Box/Result


func _enter_tree() -> void:
	Tuning.apply(self)


func _ready() -> void:
	_ko_label.hide()
	_menu.hide()
	for fighter in [player, boss]:
		if fighter:
			fighter.health.died.connect(_on_died)
	$Menu/Box/Retry.pressed.connect(_retry)
	$Menu/Box/Close.pressed.connect(get_tree().quit)


func _on_died() -> void:
	if _ko:
		return
	_ko = true
	_ko_label.show()
	_ko_label.pivot_offset = _ko_label.size * 0.5
	_ko_label.scale = Vector2(2.5, 2.5)
	create_tween().tween_property(_ko_label, ^"scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(ko_hold, true, false, true).timeout
	# 그 사이 상대도 쓰러졌을 수 있으니 결과는 지금 정한다.
	var player_down := player.health.is_dead()
	var boss_down := boss.health.is_dead()
	_result.text = "DRAW" if player_down and boss_down else ("YOU LOSE" if player_down else "YOU WIN")
	get_tree().paused = true
	_menu.show()
	$Menu/Box/Retry.grab_focus()


## 패드 Y(닌텐도 인쇄 — 게임의 O 버튼, player_attack)로도 선택된 버튼을 누른다 (디렉터 2026-12-08). 키보드 Z도 같음.
func _unhandled_input(event: InputEvent) -> void:
	if _menu.visible and event.is_action_pressed("player_attack"):
		var focused := get_viewport().gui_get_focus_owner() as Button
		if focused:
			get_viewport().set_input_as_handled()
			focused.pressed.emit()


func _retry() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
