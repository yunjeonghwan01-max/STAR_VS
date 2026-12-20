extends SceneTree

## FL 경로 비교 창: 게임과 같은 생성기(FLPath)·같은 튜닝 값으로 여러 발을 한 화면에 펼쳐 놓고 본다. 게임은 실행하지 않는다.
##   Space 새로 12발 · Tab 고른 경로 ↔ 예전 완전 무작위 · ↑↓ 반사 횟수 · ←→ 쏘는 위치 · S 그림 저장 · Esc 닫기
## 실행: Open_FL_Paths.cmd / 표만: godot --path . --headless -s res://toolkit/fl_paths/fl_paths.gd -- stats
##       그림만 저장: … -s res://toolkit/fl_paths/fl_paths.gd -- shot=<파일.png>

const TUNING := "res://actors/player/player_tuning.cfg"
## 아레나 안쪽 (levels/arena/arena.tscn의 벽에서 FL이 띄우는 2px를 뺀 것)과 바닥에 선 플라인의 손끝 높이.
const BOX := Rect2(2, 2, 1276, 636)
const MUZZLE_Y := 535.0


class Sheet extends Node2D:
	const COLUMNS := 4
	const SIZE := Vector2(300, 150)

	var bounces := 8
	var spread := 1.0
	var tuned := Vector2i(12, 4)
	var plain := false
	var start_x := 365.0
	var round_seed := 1
	var paths: Array[PackedVector2Array] = []

	func make(count: int, first_seed: int) -> Array[PackedVector2Array]:
		var made: Array[PackedVector2Array] = []
		var search := Vector2i.ONE if plain else tuned
		for i in count:
			var rng := RandomNumberGenerator.new()
			rng.seed = first_seed * 1000 + i
			made.append(FLPath.generate(Vector2(start_x, MUZZLE_Y), 1, BOX, bounces, spread, search.x, search.y, rng))
		return made

	func refresh() -> void:
		paths = make(12, round_seed)
		queue_redraw()

	func _unhandled_key_input(event: InputEvent) -> void:
		if not event.is_pressed():
			return
		match event.keycode:
			KEY_SPACE: round_seed += 1
			KEY_TAB: plain = not plain
			KEY_UP: bounces = mini(bounces + 1, 16)
			KEY_DOWN: bounces = maxi(bounces - 1, 1)
			KEY_RIGHT: start_x = minf(start_x + 150.0, 1265.0)
			KEY_LEFT: start_x = maxf(start_x - 150.0, 65.0)
			KEY_S:
				var path := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("fl_paths_%d.png" % Time.get_unix_time_from_system())
				get_viewport().get_texture().get_image().save_png(path)
				print("[FLPaths] ", path)
				return
			KEY_ESCAPE:
				get_tree().quit()
				return
			_: return
		refresh()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.06, 0.08, 0.15))
		var coverage := 0.0
		var gap := 0.0
		for i in paths.size():
			var at := Vector2(16 + i % COLUMNS * 316, 76 + i / COLUMNS * 196)
			var points := PackedVector2Array()
			for p in paths[i]:
				points.append(at + p / Vector2(1280, 640) * SIZE)
			draw_rect(Rect2(at, SIZE), Color(0.35, 0.42, 0.65), false, 1.0)
			for k in points.size() - 1:
				draw_line(points[k], points[k + 1], Color(0.3, 0.78, 1.0, 0.45), 6.0)
			for k in points.size() - 1:
				draw_line(points[k], points[k + 1], Color.WHITE, 2.0)
			draw_circle(points[0], 4.0, Color(1.0, 0.85, 0.35))
			var m := FLPath.measure(paths[i], BOX)
			coverage += m.coverage / paths.size()
			gap += m.gap / paths.size()
			draw_string(font, at + Vector2(0, SIZE.y + 18), "채움 %.0f%%   빈 곳 %.0fpx   되짚음 %d" % [m.coverage * 100.0, m.gap, m.repeats], HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		draw_string(font, Vector2(16, 30), "%s   반사 %d번   평균 채움 %.0f%%   평균 빈 곳 %.0fpx   서로 다른 정도 %.2f" % [
			"예전 완전 무작위" if plain else "고른 경로", bounces, coverage * 100.0, gap, FLPath.variety(paths, BOX)], HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
		draw_string(font, Vector2(16, 56), "Space 새로 쏘기   Tab 방식 바꾸기   ↑↓ 반사 횟수   ←→ 쏘는 위치   S 그림 저장   Esc 닫기", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.7, 0.78, 0.95))


func _initialize() -> void:
	var config := ConfigFile.new()
	config.load(TUNING)
	var sheet := Sheet.new()
	sheet.bounces = config.get_value("Combat/FL", "bounces")
	sheet.spread = deg_to_rad(config.get_value("Combat/FL", "bounce_spread_deg"))
	sheet.tuned = Vector2i(config.get_value("Combat/FL", "path_candidates"), config.get_value("Combat/FL", "path_tries"))
	var args := OS.get_cmdline_user_args()
	if "stats" in args:
		_stats(sheet)
		sheet.free()
		quit()
		return
	root.add_child(sheet)
	sheet.refresh()
	for arg in args:
		if arg.begins_with("shot="):
			sheet.plain = "plain" in args
			sheet.refresh()
			for i in 3:
				await process_frame
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_png(arg.trim_prefix("shot="))
			quit()


## 방식 × 반사 횟수마다 100발: 채움(운 나쁜 5% / 중앙), 빈 곳, 되짚음, 서로 다른 정도(앞 40발), 한 발 계산 시간.
func _stats(sheet: Sheet) -> void:
	print("방식 | 반사 | 채움 하위5% | 채움 중앙 | 빈 곳 평균 | 되짚음 | 다른 정도 | 첫 반사각 편차 | 계산 ms")
	for bounces in [6, 8, 10, 12]:
		for plain in [true, false]:
			sheet.plain = plain
			sheet.bounces = bounces
			var began := Time.get_ticks_usec()
			var paths := sheet.make(100, 1)
			var ms := (Time.get_ticks_usec() - began) / 100000.0
			var coverages := []
			var gap := 0.0
			var repeats := 0.0
			var angle := 0.0
			for points in paths:
				var m := FLPath.measure(points, BOX)
				coverages.append(m.coverage * 100.0)
				gap += m.gap / 100.0
				repeats += m.repeats / 100.0
				angle += pow(rad_to_deg((points[2] - points[1]).angle_to(Vector2.LEFT)), 2.0) / 100.0
			coverages.sort()
			print("%s | %d | %.0f%% | %.0f%% | %.0fpx | %.2f | %.2f | %.0f도 | %.1f" % ["무작위" if plain else "고른 경로", bounces,
				coverages[5], coverages[50], gap, repeats, FLPath.variety(paths.slice(0, 40), BOX), sqrt(angle), ms])
