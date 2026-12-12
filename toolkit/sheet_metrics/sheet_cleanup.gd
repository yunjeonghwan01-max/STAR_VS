extends SceneTree

## 생성 시트를 확정 원본에 맞게 다듬는다: 원본 팔레트로 색 맞춤, 반투명 제거, (선택) 발 기준 세로 늘리기.
## 실행: godot --path . --headless -s res://toolkit/sheet_metrics/sheet_cleanup.gd -- <기준.png> <열x행> <시트.png> <열x행> <결과.png> [세로배율]
##   예: ... -- res://assets/characters/player/STAR_PLAYER_idle.png 3x3 claude_comu/Plyin-Proportions.png 6x1 res://assets/temporary/out.png 1.08
## 기준은 첫 칸의 색만 쓴다. 세로배율 1.08 = 각 칸을 발 높이는 그대로 두고 8% 길게. 결과는 시트와 같은 칸 크기.
## 그 다음 sheet_metrics.gd로 효과를 확인한다.

const Metrics := preload("sheet_metrics.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 5:
		push_error("[SheetCleanup] 인자: <기준.png> <열x행> <시트.png> <열x행> <결과.png> [세로배율]")
		quit(1)
		return
	var ref_img := Metrics.load_image(args[0])
	var sheet_img := Metrics.load_image(args[2])
	if ref_img == null or sheet_img == null:
		quit(1)
		return
	var palette := Metrics.palette_of(Metrics.split_cells(ref_img, args[1])[0])
	var stretch := float(args[5]) if args.size() >= 6 else 1.0
	var cells := Metrics.split_cells(sheet_img, args[3])
	var cw := cells[0].get_width()
	var ch := cells[0].get_height()
	var cols := sheet_img.get_width() / cw
	var out := Image.create(sheet_img.get_width(), sheet_img.get_height(), false, Image.FORMAT_RGBA8)
	for i in cells.size():
		var cell := clean(cells[i], palette, stretch)
		out.blit_rect(cell, Rect2i(0, 0, cw, ch), Vector2i((i % cols) * cw, (i / cols) * ch))
	var path := args[4] if args[4].begins_with("res://") or args[4].is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(args[4])
	var err := out.save_png(path)
	if err != OK:
		push_error("[SheetCleanup] 저장 실패(%d): %s" % [err, path])
		quit(1)
		return
	print("[SheetCleanup] 저장: %s (칸 %d, 팔레트 %d색, 세로 %.2f배)" % [path, cells.size(), palette.size(), stretch])
	quit(0)


static func clean(cell: Image, palette: Array[Color], stretch: float = 1.0) -> Image:
	var img := cell.duplicate() as Image
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(0, 0, 0, 0) if p.a <= 0.5 else nearest_color(p, palette))
	if is_equal_approx(stretch, 1.0):
		return img
	return stretch_from_feet(img, stretch)


static func nearest_color(p: Color, palette: Array[Color]) -> Color:
	var best := palette[0]
	var best_d := INF
	for c in palette:
		var d := Metrics._dist(p, c)
		if d < best_d:
			best_d = d
			best = c
	return best


## 칠해진 가장 아래 줄(발)은 제자리, 위로만 늘린다. 칸 밖으로 나가는 머리 위는 잘린다.
static func stretch_from_feet(img: Image, s: float) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var foot := -1
	for y in range(h - 1, -1, -1):
		for x in w:
			if img.get_pixel(x, y).a > 0.5:
				foot = y
				break
		if foot >= 0:
			break
	if foot < 0:
		return img
	var tall := img.duplicate() as Image
	tall.resize(w, roundi(h * s), Image.INTERPOLATE_NEAREST)
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var dst_y := foot - roundi((foot + 0.5) * s - 0.5)
	out.blit_rect(tall, Rect2i(0, 0, w, tall.get_height()), Vector2i(0, dst_y))
	return out
