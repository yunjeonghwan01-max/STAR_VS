extends SceneTree

## 승패 화면 자가검사: 보스가 쓰러지면 K.O → ko_hold 뒤 정지 + YOU WIN + 재도전 포커스(BGM은 계속), 패드 Y로 재도전 = 새 판.
## 실행: godot --path . --headless -s res://ui/menus/result_screen_test.gd

var _ok := true


func _initialize() -> void:
	change_scene_to_file("res://app/main.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null:
		await process_frame
	await process_frame
	var screen := current_scene.get_node("ResultScreen")
	_check("연결", screen.player != null and screen.boss != null and not screen.get_node("KO").visible)
	screen.ko_hold = 0.1
	screen.boss.health.take_damage(screen.boss.health.hp)
	await process_frame
	_check("쓰러짐 → K.O, 아직 안 멈춤", screen.get_node("KO").visible and not screen.get_node("Menu").visible and not paused)
	await create_timer(0.3).timeout
	_check("ko_hold 뒤 → 정지 + 메뉴", paused and screen.get_node("Menu").visible)
	_check("보스 쓰러짐 = YOU WIN", screen.get_node("Menu/Box/Result").text == "YOU WIN")
	_check("재도전에 포커스", screen.get_node("Menu/Box/Retry").has_focus())
	var bgm := current_scene.get_node("Bgm") as AudioStreamPlayer
	_check("BGM 재생 중 (BGM 버스, 정지 중에도)", bgm.playing and bgm.bus == &"BGM" and (bgm.stream as AudioStreamOggVorbis).loop)
	var old := current_scene
	# 패드 Y(= player_attack)로 선택된 재도전을 누른다
	var press := InputEventAction.new()
	press.action = &"player_attack"
	press.pressed = true
	root.push_input(press)
	while current_scene == old or current_scene == null:
		await process_frame
	await process_frame
	var fresh := current_scene.get_node("ResultScreen")
	_check("재도전 → 새 판 (안 멈춤, 메뉴 숨김, 보스 체력 가득)", not paused and not fresh.get_node("Menu").visible and fresh.boss.health.hp == fresh.boss.health.max_hp)
	print("[ResultTest] OK" if _ok else "[ResultTest] FAIL")
	quit(0 if _ok else 1)


func _check(label: String, cond: bool) -> void:
	if not cond:
		_ok = false
		print("[ResultTest] 실패: %s" % label)
