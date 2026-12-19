extends SceneTree

## 생성 시트를 확정 원본에 맞게 다듬는다. 원본 팔레트로 색 맞춤·반투명 제거는 항상, 나머지는 옵션.
## 실행: godot --path . --headless -s res://toolkit/sheet_metrics/sheet_cleanup.gd -- <기준.png> <열x행> <시트.png> <열x행> <결과.png> [옵션...]
##   예: ... -- res://assets/characters/player/STAR_PLAYER_idle.png 3x3 claude_comu/PLYIN_Smash.png 6x1 res://assets/temporary/out.png --outline --shift=26,-7
## 기준은 첫 칸만 쓴다. 옵션:
##   --outline        바깥 외곽선 색을 원본처럼: 원본에서 "안쪽 색 → 외곽선 색" 짝을 배워, 시트의 어두운 바깥 외곽선을 바꿈.
##                    (GPT는 바깥선을 거의 검정으로 그려 무거워 보임. 원본은 옷 색에 맞춘 파랑 계열 선)
##   --stretch=1.08   발 높이는 그대로 두고 8% 길게
##   --squeeze=0.85   시트 첫 칸 몸 중심선 기준으로 15% 좁게 (팔다리·몸통이 두꺼워 보일 때). 모든 칸이 같은 중심선
##   --shift=x,y      모든 칸 내용을 칸 안에서 옮김 (첫 칸이 게임 대기 그림과 겹치도록 맞출 때)
## 그 다음 sheet_metrics.gd로 효과를 확인한다.

const Metrics := preload("sheet_metrics.gd")
const DARK_OUTLINE := 0.3  # 이 밝기보다 어두운 바깥 외곽선만 바꾼다
const DIRS4: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 5:
		push_error("[SheetCleanup] 인자: <기준.png> <열x행> <시트.png> <열x행> <결과.png> [--outline] [--stretch=] [--squeeze=] [--shift=x,y]")
		quit(1)
		return
	var opts := {"outline": false, "stretch": 1.0, "squeeze": 1.0, "shift": Vector2i.ZERO}
	for a in args.slice(5):
		if a == "--outline":
			opts["outline"] = true
		elif a.begins_with("--stretch="):
			opts["stretch"] = float(a.get_slice("=", 1))
		elif a.begins_with("--squeeze="):
			opts["squeeze"] = float(a.get_slice("=", 1))
		elif a.begins_with("--shift="):
			var xy := a.get_slice("=", 1).split(",")
			opts["shift"] = Vector2i(int(xy[0]), int(xy[1]))
		else:
			push_error("[SheetCleanup] 모르는 옵션: %s" % a)
			quit(1)
			return
	var ref_img := Metrics.load_image(args[0])
	var sheet_img := Metrics.load_image(args[2])
	if ref_img == null or sheet_img == null:
		quit(1)
		return
	var ref_cell := Metrics.split_cells(ref_img, args[1])[0]
	var palette := Metrics.palette_of(ref_cell)
	var outline_map := learn_outline(ref_cell) if opts["outline"] else {}
	var cells := Metrics.split_cells(sheet_img, args[3])
	var used := cells[0].get_used_rect()
	var center_x := used.position.x + used.size.x / 2
	var cw := cells[0].get_width()
	var ch := cells[0].get_height()
	var cols := sheet_img.get_width() / cw
	var out := Image.create(sheet_img.get_width(), sheet_img.get_height(), false, Image.FORMAT_RGBA8)
	var changed := 0
	for i in cells.size():
		var cell := clean(cells[i], palette, opts["stretch"], opts["squeeze"], center_x)
		if i > 0 and not outline_map.is_empty():  # 첫 칸은 원본 그대로 붙인 대기 그림
			changed += apply_outline(cell, outline_map)
		if opts["shift"] != Vector2i.ZERO:
			cell = shift(cell, opts["shift"])
		out.blit_rect(cell, Rect2i(0, 0, cw, ch), Vector2i((i % cols) * cw, (i / cols) * ch))
	var path := args[4] if args[4].begins_with("res://") or args[4].is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(args[4])
	var err := out.save_png(path)
	if err != OK:
		push_error("[SheetCleanup] 저장 실패(%d): %s" % [err, path])
		quit(1)
		return
	print("[SheetCleanup] 저장: %s (칸 %d, 팔레트 %d색, 세로 %.2f배, 가로 %.2f배, 외곽선 %d픽셀 바꿈, 이동 %s)" % [path, cells.size(), palette.size(), opts["stretch"], opts["squeeze"], changed, opts["shift"]])
	quit(0)


static func clean(cell: Image, palette: Array[Color], stretch: float = 1.0, squeeze: float = 1.0, center_x: int = -1) -> Image:
	var img := cell.duplicate() as Image
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(0, 0, 0, 0) if p.a <= 0.5 else nearest_color(p, palette))
	if not is_equal_approx(stretch, 1.0):
		img = stretch_from_feet(img, stretch)
	if not is_equal_approx(squeeze, 1.0):
		img = squeeze_x(img, squeeze, center_x if center_x >= 0 else img.get_width() / 2)
	return img


## 원본 바깥 외곽선 픽셀마다 "안쪽 2칸 색 → 외곽선 색"을 세어, 안쪽 색마다 가장 흔한 외곽선 색을 고른다.
static func learn_outline(ref: Image) -> Dictionary:
	var counts := {}
	for y in ref.get_height():
		for x in ref.get_width():
			var inner := _inner_color(ref, x, y)
			if inner.a == 0.0:
				continue
			var key := inner.to_rgba32()
			var edge := ref.get_pixel(x, y).to_rgba32()
			if not counts.has(key):
				counts[key] = {}
			counts[key][edge] = counts[key].get(edge, 0) + 1
	var out := {}
	for key in counts:
		var best := 0
		var best_n := -1
		for edge in counts[key]:
			if counts[key][edge] > best_n:
				best_n = counts[key][edge]
				best = edge
		out[key] = Color.hex(best)
	return out


## 어두운 바깥 외곽선 픽셀을 배운 색으로 바꾼다. 안쪽 색이 표에 없으면 가장 가까운 안쪽 색의 짝. 바꾼 수를 돌려준다.
static func apply_outline(img: Image, map: Dictionary) -> int:
	var keys: Array[Color] = []
	for k in map:
		keys.append(Color.hex(k))
	var changes := {}
	for y in img.get_height():
		for x in img.get_width():
			var inner := _inner_color(img, x, y)
			if inner.a == 0.0 or img.get_pixel(x, y).get_luminance() >= DARK_OUTLINE:
				continue
			var k := inner.to_rgba32()
			changes[Vector2i(x, y)] = map[k] if map.has(k) else map[nearest_color(inner, keys).to_rgba32()]
	for p in changes:
		img.set_pixelv(p, changes[p])
	return changes.size()


## 바깥 외곽선(투명과 4방향으로 맞닿은 칠한 픽셀)이면 투명 반대쪽으로 2칸 들어간 색, 아니면 투명색.
static func _inner_color(img: Image, x: int, y: int) -> Color:
	if not Metrics._filled(img, x, y):
		return Color(0, 0, 0, 0)
	for d in DIRS4:
		if not Metrics._filled(img, x + d.x, y + d.y):
			var q := Vector2i(x, y) - d * 2
			if Metrics._filled(img, q.x, q.y) and Metrics._filled(img, x - d.x, y - d.y):
				return img.get_pixelv(q)
			return Color(0, 0, 0, 0)  # 두께 3 미만인 가는 곳은 건드리지 않는다
	return Color(0, 0, 0, 0)


static func shift(img: Image, by: Vector2i) -> Image:
	var out := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), by)
	return out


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


## center_x 열은 제자리, 좌우를 그 열 쪽으로 모은다.
static func squeeze_x(img: Image, s: float, center_x: int) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var narrow := img.duplicate() as Image
	narrow.resize(maxi(roundi(w * s), 1), h, Image.INTERPOLATE_NEAREST)
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	out.blit_rect(narrow, Rect2i(0, 0, narrow.get_width(), h), Vector2i(center_x - roundi((center_x + 0.5) * s - 0.5), 0))
	return out
