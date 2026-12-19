extends SceneTree

## sheet_metrics·sheet_cleanup 자가검사: 같은 그림은 차이 0, 절반 크기는 scale ≈ 0.5, 다듬기는 팔레트·발 위치·중심선 유지, 외곽선 색 옮기기, 칸 안 이동.
## 실행: godot --path . --headless -s res://toolkit/sheet_metrics/sheet_metrics_test.gd

const Metrics := preload("sheet_metrics.gd")
const Cleanup := preload("sheet_cleanup.gd")


func _initialize() -> void:
	var ok := true
	var img := Image.create(40, 80, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(10, 10, 20, 60), Color(0.2, 0.3, 0.8))
	img.fill_rect(Rect2i(14, 4, 12, 8), Color(0.1, 0.1, 0.1))
	var palette := Metrics.palette_of(img)
	var ref := Metrics.measure(img)

	var same := Metrics.compare(Metrics.measure(img, palette), ref)
	ok = _check("같은 그림 scale 1", is_equal_approx(same["scale"], 1.0)) and ok
	ok = _check("같은 그림 off_pal 0", same["off_pal"] == 0.0) and ok

	var half := img.duplicate() as Image
	half.resize(20, 40, Image.INTERPOLATE_NEAREST)
	var h := Metrics.compare(Metrics.measure(half, palette), ref)
	ok = _check("절반 크기 scale ≈ 0.5 (%.3f)" % h["scale"], absf(h["scale"] - 0.5) < 0.05) and ok
	ok = _check("절반 크기 키 ≈ 절반 (%d / %d)" % [h["h"], ref["h"]], absi(h["h"] * 2 - ref["h"]) <= 2) and ok

	var blurred := img.duplicate() as Image
	blurred.resize(20, 40, Image.INTERPOLATE_BILINEAR)
	blurred.resize(40, 80, Image.INTERPOLATE_BILINEAR)
	var b := Metrics.compare(Metrics.measure(blurred, palette), ref)
	ok = _check("흐린 그림은 off_pal > 0 (%.3f)" % b["off_pal"], b["off_pal"] > 0.0) and ok

	var sheet := Image.create(80, 80, false, Image.FORMAT_RGBA8)
	sheet.blit_rect(img, Rect2i(0, 0, 40, 80), Vector2i(40, 0))
	var cells := Metrics.split_cells(sheet, "2x1")
	ok = _check("칸 나누기: 둘째 칸이 원본과 같음", cells.size() == 2 and Metrics.measure(cells[1])["area"] == ref["area"]) and ok

	var cleaned := Cleanup.clean(blurred, palette)
	ok = _check("다듬기 후 off_pal 0", Metrics.measure(cleaned, palette)["off_pal"] == 0.0) and ok
	var roomy := Image.create(40, 120, false, Image.FORMAT_RGBA8)  # 머리 위 여유가 있어야 잘리지 않는다
	roomy.blit_rect(img, Rect2i(0, 0, 40, 80), Vector2i(0, 30))
	var tall := Cleanup.clean(roomy, palette, 1.1)
	var t := Metrics.measure(tall)
	ok = _check("세로 1.1배: 키 %d → %d" % [ref["h"], t["h"]], absi(t["h"] - roundi(ref["h"] * 1.1)) <= 1) and ok
	ok = _check("세로 늘려도 발 위치 그대로", _bottom(tall) == _bottom(roomy)) and ok
	var thin := Cleanup.clean(img, palette, 1.0, 0.5, 20)
	var n := Metrics.measure(thin)
	ok = _check("가로 0.5배: 폭 %d → %d" % [ref["w"], n["w"]], absi(n["w"] * 2 - ref["w"]) <= 2) and ok
	ok = _check("가로 줄여도 중심선 그대로", absi(thin.get_used_rect().get_center().x - img.get_used_rect().get_center().x) <= 1) and ok

	# 외곽선 옮기기: 원본은 흰 몸에 파란 선, 시트는 같은 흰 몸에 검은 선 → 파란 선이 된다
	var blue := Color8(64, 91, 156)
	var white := Color8(240, 240, 245)
	var src := Image.create(30, 30, false, Image.FORMAT_RGBA8)
	src.fill_rect(Rect2i(5, 5, 20, 20), blue)
	src.fill_rect(Rect2i(6, 6, 18, 18), white)
	var gen := src.duplicate() as Image
	gen.fill_rect(Rect2i(5, 5, 20, 20), Color8(32, 32, 40))
	gen.fill_rect(Rect2i(6, 6, 18, 18), white)
	var n_changed := Cleanup.apply_outline(gen, Cleanup.learn_outline(src))
	ok = _check("외곽선 검정 → 원본 파랑 (%d픽셀)" % n_changed, n_changed > 0 and gen.get_pixel(15, 5) == blue and gen.get_pixel(15, 15) == white) and ok
	var moved := Cleanup.shift(img, Vector2i(3, -2))
	ok = _check("칸 안 이동", moved.get_used_rect().position == img.get_used_rect().position + Vector2i(3, -2)) and ok

	print("[SheetMetricsTest] %s" % ("통과" if ok else "실패"))
	quit(0 if ok else 1)


func _bottom(img: Image) -> int:
	return img.get_used_rect().end.y


func _check(label: String, cond: bool) -> bool:
	if not cond:
		print("[SheetMetricsTest] 실패: %s" % label)
	return cond
