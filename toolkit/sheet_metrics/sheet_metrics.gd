extends SceneTree

## 생성 시트(GPT·PixelLab 등)를 확정 원본 그림과 숫자로 비교한다. 게임 코드가 아닌 에셋 파이프라인 도구.
## 실행: godot --path . --headless -s res://toolkit/sheet_metrics/sheet_metrics.gd -- <기준.png> <열x행> <시트.png> <열x행> [결과.csv]
##   예: ... -- res://assets/characters/player/STAR_PLAYER_idle.png 3x3 res://assets/temporary/STAR_PLAYER_overhead_gpt_test.png 6x1
## 기준은 첫 칸만 쓴다. 시트는 칸마다 한 줄. 배경은 투명, 투명 채널이 없으면 왼쪽 위 픽셀 색을 배경으로 본다.
##
## 지표 (기준 대비 비율은 1.00이 같음):
##   scale      sqrt(칠해진 면적 / 기준 면적). 자세가 웅크려도 덜 흔들리는 "몸 크기". 1보다 작으면 작아진 것
##   h, w       칠해진 영역의 키·폭(px). 자세에 따라 당연히 변함
##   off_pal    기준 팔레트에서 먼(거리 > 24/255) 색 픽셀 비율. 높을수록 원본에 없는 중간색 = 뭉개짐
##   colors     칸 안의 서로 다른 색 수
##   semi_a     반투명 픽셀 비율 (가장자리 안티에일리어싱)
##   outline_l  외곽(투명과 맞닿은) 픽셀의 평균 밝기 0~1. 원본보다 높으면 외곽선이 흐림 = 말랑함
##   tips       뾰족한 끝(이웃 8칸 중 칠해진 칸 ≤ 2) 수 / 외곽 픽셀 수 × 100. 낮을수록 끝이 뭉툭

const OFF_PALETTE_DIST := 24.0 / 255.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 4:
		push_error("[SheetMetrics] 인자: <기준.png> <열x행> <시트.png> <열x행> [결과.csv]")
		quit(1)
		return
	var ref_img := load_image(args[0])
	var sheet_img := load_image(args[2])
	if ref_img == null or sheet_img == null:
		quit(1)
		return
	var ref_cells := split_cells(ref_img, args[1])
	var sheet_cells := split_cells(sheet_img, args[3])
	var ref := measure(ref_cells[0])
	var palette := palette_of(ref_cells[0])
	var rows: Array[Dictionary] = []
	for cell in sheet_cells:
		rows.append(compare(measure(cell, palette), ref))
	var text := format_table(ref, rows)
	print(text)
	if args.size() >= 5:
		var f := FileAccess.open(args[4], FileAccess.WRITE)
		if f == null:
			push_error("[SheetMetrics] CSV를 쓸 수 없음: %s" % args[4])
		else:
			f.store_string(to_csv(rows))
	quit(0)


static func load_image(path: String) -> Image:
	var img := Image.load_from_file(path if path.is_absolute_path() or path.begins_with("res://") else ProjectSettings.globalize_path("res://").path_join(path))
	if img == null or img.is_empty():
		push_error("[SheetMetrics] 그림을 읽을 수 없음: %s" % path)
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img


## "6x1" → 칸 그림 배열 (왼쪽 위부터 가로로).
static func split_cells(img: Image, grid: String) -> Array[Image]:
	var parts := grid.to_lower().split("x")
	var cols := maxi(int(parts[0]), 1)
	var rows := maxi(int(parts[1]) if parts.size() > 1 else 1, 1)
	var cw := img.get_width() / cols
	var ch := img.get_height() / rows
	var bg := img.get_pixel(0, 0)
	var keyed := bg.a > 0.5  # 투명 채널이 없는 그림: 왼쪽 위 색을 배경으로 지운다
	var out: Array[Image] = []
	for r in rows:
		for c in cols:
			var cell := img.get_region(Rect2i(c * cw, r * ch, cw, ch))
			if keyed:
				for y in ch:
					for x in cw:
						if _dist(cell.get_pixel(x, y), bg) < 0.02:
							cell.set_pixel(x, y, Color(0, 0, 0, 0))
			out.append(cell)
	return out


static func palette_of(img: Image) -> Array[Color]:
	var seen := {}
	var out: Array[Color] = []
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x, y)
			if p.a > 0.5 and not seen.has(p.to_rgba32()):
				seen[p.to_rgba32()] = true
				out.append(Color(p.r, p.g, p.b, 1.0))
	return out


## palette가 비어 있으면 off_pal은 0.
static func measure(img: Image, palette: Array[Color] = []) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var area := 0
	var semi := 0
	var off := 0
	var edge := 0
	var edge_l := 0.0
	var tips := 0
	var colors := {}
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1
	for y in h:
		for x in w:
			var p := img.get_pixel(x, y)
			if p.a > 0.0 and p.a < 1.0:
				semi += 1
			if p.a <= 0.5:
				continue
			area += 1
			colors[p.to_rgba32()] = true
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
			if not palette.is_empty() and _nearest_dist(p, palette) > OFF_PALETTE_DIST:
				off += 1
			var n8 := 0
			var is_edge := false
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if dx == 0 and dy == 0:
						continue
					var filled := _filled(img, x + dx, y + dy)
					n8 += int(filled)
					if not filled and (dx == 0 or dy == 0):
						is_edge = true
			if is_edge:
				edge += 1
				edge_l += p.get_luminance()
			if n8 <= 2:
				tips += 1
	return {
		"area": area,
		"h": max_y - min_y + 1 if area > 0 else 0,
		"w": max_x - min_x + 1 if area > 0 else 0,
		"colors": colors.size(),
		"semi_a": float(semi) / maxf(area, 1),
		"off_pal": float(off) / maxf(area, 1),
		"outline_l": edge_l / maxf(edge, 1),
		"tips": 100.0 * tips / maxf(edge, 1),
	}


static func compare(m: Dictionary, ref: Dictionary) -> Dictionary:
	var out := m.duplicate()
	out["scale"] = sqrt(float(m["area"]) / maxf(ref["area"], 1))
	return out


static func format_table(ref: Dictionary, rows: Array[Dictionary]) -> String:
	var lines := PackedStringArray()
	lines.append("[SheetMetrics] 기준: h %d  w %d  colors %d  semi_a %.3f  outline_l %.3f  tips %.1f" % [ref["h"], ref["w"], ref["colors"], ref["semi_a"], ref["outline_l"], ref["tips"]])
	lines.append("칸  scale   h    w   off_pal  colors  semi_a  outline_l  tips")
	var scales := PackedFloat32Array()
	for i in rows.size():
		var r := rows[i]
		scales.append(r["scale"])
		lines.append("%-3d %5.2f  %4d %4d   %5.3f   %5d   %5.3f   %6.3f   %5.1f" % [i, r["scale"], r["h"], r["w"], r["off_pal"], r["colors"], r["semi_a"], r["outline_l"], r["tips"]])
	lines.append("scale 평균 %.2f, 칸 사이 흔들림(표준편차) %.3f" % [_mean(scales), _std(scales)])
	return "\n".join(lines)


static func to_csv(rows: Array[Dictionary]) -> String:
	var keys := ["scale", "h", "w", "off_pal", "colors", "semi_a", "outline_l", "tips"]
	var lines := PackedStringArray(["cell," + ",".join(keys)])
	for i in rows.size():
		var vals := PackedStringArray([str(i)])
		for k in keys:
			vals.append(str(rows[i][k]))
		lines.append(",".join(vals))
	return "\n".join(lines) + "\n"


static func _filled(img: Image, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() and img.get_pixel(x, y).a > 0.5


static func _dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


static func _nearest_dist(p: Color, palette: Array[Color]) -> float:
	var best := INF
	for c in palette:
		best = minf(best, _dist(p, c))
		if best == 0.0:
			break
	return best


static func _mean(v: PackedFloat32Array) -> float:
	var s := 0.0
	for x in v:
		s += x
	return s / maxf(v.size(), 1)


static func _std(v: PackedFloat32Array) -> float:
	var m := _mean(v)
	var s := 0.0
	for x in v:
		s += (x - m) * (x - m)
	return sqrt(s / maxf(v.size(), 1))
