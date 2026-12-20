extends Vfx

## FL — 순회 경로를 따라 작렬 순간 프리즘이 양쪽으로 갈라진다.
@onready var shot := get_parent()


func _draw() -> void:
	if shot.points.is_empty() or shot.age == 0:
		return
	draw_set_transform_matrix(global_transform.affine_inverse())  # 경로는 전역 좌표
	var c := palette(Look.PRISM)
	var burst: bool = shot.step == shot.Step.BURST
	var fade: bool = shot.step == shot.Step.FADE
	var alpha := 0.45 if shot.step == shot.Step.HOLD else 1.0
	if fade:
		var t := float(shot.age - shot.burst_at - shot.burst_frames) / maxi(shot.fade_frames, 1)
		alpha = 0.65 * pow(1.0 - t, 2.0)
	var power := 1.0 if shot.age == shot.burst_at else 0.72
	var core := 5.0 * power if burst else (1.0 if fade else 1.6)
	# 판정 폭은 옅은 빛으로 표시하고 중심에만 백색을 모은다.
	if not fade:
		_path(shot.radius * 2.0, Color(c[1], alpha * (0.16 if burst else 0.055)))
	_path(core * 5.0, Color(c[1], 0.22 * alpha))
	_path(core * 3.0, Color(c[1], 0.42 * alpha))
	_path(core + 3.0, Color(c[0], 0.55 * alpha))
	_path(core + 2.0, Color(c[1], alpha))
	_path(core, Color(c[2], alpha))
	for i in shot.leg + 1:
		var a: Vector2 = shot.points[i]
		var b: Vector2 = shot.global_position if i == shot.leg else shot.points[i + 1]
		var dir := a.direction_to(b)
		if dir == Vector2.ZERO:
			continue
		var tip := 42.0 * power if burst else 10.0
		if shot.step == shot.Step.TRACE and i == shot.leg:
			tip = 23.0
			draw_line(b - dir * minf(120.0, a.distance_to(b)), b, c[2], 3.0)
		if burst or fade:
			var spread := 10.0 * power if burst else 16.0 - alpha * 10.0
			for side in [-1.0, 1.0]:
				var mid := a.lerp(b, 0.35 if side < 0 else 0.65)
				var offset: Vector2 = dir.orthogonal() * spread * side
				var tint: Color = c[3] if side < 0 else c[1]
				draw_colored_polygon(PackedVector2Array([a, mid + offset, b, mid + offset * 0.65]), Color(tint, alpha))
				draw_line(a, mid + offset, Color(c[2], alpha * 0.85), 1.0)
		draw_sparkle(b, tip * 1.45, 0.13, 0.0, Color(c[1], alpha * 0.7))
		draw_sparkle(b, tip, 0.09, 0.0, Color(c[2], alpha))


func _path(width: float, color: Color) -> void:
	for i in shot.leg + 1:
		var to: Vector2 = shot.global_position if i == shot.leg else shot.points[i + 1]
		draw_line(shot.points[i], to, color, width)
