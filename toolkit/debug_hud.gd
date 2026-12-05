extends Control

## 개발용 HUD: FPS, 씬, 시간 상태, 그리고 각 Fighter의 상태·공격 구간·HP·경직·히트스톱·마지막 전투 이벤트.


@onready var info_label: Label = $InfoLabel


func _process(_delta: float) -> void:
	var fps := Engine.get_frames_per_second()
	var frame_time: float = 1000.0 / max(fps, 1)
	var tree := get_tree()

	var text := (
		"STAR DEBUG\n"
		+ "FPS: %d\n" % fps
		+ "Frame Time: %.2f ms\n" % frame_time
		+ "Scene: %s" % (tree.current_scene.name if tree.current_scene else "-")
	)
	if Engine.time_scale != 1.0:
		text += "   SLOW x%.2f" % Engine.time_scale
	if owner.tempo_label():
		text += "   템포: %s" % owner.tempo_label()
	if owner.is_frame_advance():
		text += "   FRAME ADVANCE (F5)"
	elif tree.paused:
		text += "   PAUSED"
	if CombatArbiter.last_report:
		text += "\n최근 판정: " + CombatArbiter.last_report
	for fighter in tree.get_nodes_in_group(&"fighters"):
		text += "\n\n" + fighter.debug_text()
		if fighter.health.is_dead():
			text += "\n    HP 0 — 5 또는 패드 Minus 길게: 재시작"
	info_label.text = text
