extends SceneTree

## HUD 자가검사: 메인 씬에서 HUD가 두 Fighter에 연결되고, 사인 통이 궁극기 자원만큼 차고,
## 사인 뒤에 캐릭터가 오면 흐려지고, 시간이 0이 되면 게임이 멈추는지.
## 실행: godot --path . --headless -s res://ui/hud/hud_test.gd

var _ok := true


func _initialize() -> void:
	change_scene_to_file("res://app/main.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null:
		await process_frame
	await process_frame
	var hud := current_scene.get_node("Hud")
	_check("HUD가 Plyin·RAVIAX에 연결", hud.player != null and hud.boss != null)
	hud.player.ult = hud.player.ult_max * 0.5
	await process_frame
	var fill: float = (hud.get_node("PlyinSign").material as ShaderMaterial).get_shader_parameter(&"fill")
	_check("사인 통 = 궁극기 50%% (%.2f)" % fill, is_equal_approx(fill, 0.5))
	hud.player.global_position = Vector2(60.0, 640.0)
	await process_frame
	_check("사인 뒤의 캐릭터 → 사인 흐림", hud.get_node("PlyinSign").modulate.a < 1.0)
	_check("기본 = 무한 시간", hud._time_left == INF)
	for i in 5:
		await process_frame
	_check("무한이면 멈추지 않음", not paused and hud._time_left == INF)
	hud._time_left = 0.05
	for i in 10:
		await process_frame
	_check("시간 0 → 게임 정지", paused)
	print("[HudTest] OK" if _ok else "[HudTest] FAIL")
	quit(0 if _ok else 1)


func _check(label: String, cond: bool) -> void:
	if not cond:
		_ok = false
		print("[HudTest] 실패: ", label)
