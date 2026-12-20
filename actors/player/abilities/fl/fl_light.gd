extends Vfx

## FL 빛의 임시 그림 (코드로 그린 선과 별 — 최종 VFX 아님). 부모 투사체의 단계를 그대로 그린다: 시계가 하나라 판정과 어긋나지 않는다.
## 순회 = 가늘고 차가운 선 / 작렬 = 판정 폭 그대로의 흰빛 + 반사점의 별 / 잔광 = 가늘어지며 사라짐.

const THIN := 5.0

@onready var shot := get_parent()


func _draw() -> void:
	if shot.points.is_empty() or shot.age == 0:
		return
	draw_set_transform_matrix(global_transform.affine_inverse())  # 경로는 전역 좌표
	var c := palette(Look.PRISM)
	var width := THIN
	var alpha := 0.75
	match shot.step:
		shot.Step.HOLD:
			alpha = 0.4  # 터지기 직전 한 번 어두워진다
		shot.Step.BURST:
			width = shot.radius * 2.0
			alpha = 1.0
		shot.Step.FADE:
			var t := clampf(float(shot.age - shot.burst_at - shot.burst_frames) / maxi(shot.fade_frames, 1), 0.0, 1.0)
			width = shot.radius * 1.4 * pow(1.0 - t, 2.0) + 1.0
			alpha = 1.0 - t
	var bright: bool = shot.step >= shot.Step.BURST
	_path(width + 6.0, Color(c[0], alpha * 0.8))
	_path(width, Color(c[1], alpha))
	_path(width * (0.6 if bright else 0.4), Color(c[2], alpha))
	for i in range(1, shot.leg + (2 if bright else 1)):  # 지나온 반사점 (작렬부터는 끝점도)
		var tip := (width * 2.2 if bright else 14.0)
		draw_sparkle(shot.points[i], tip + 5.0, 0.22, 0.0, Color(c[0], alpha))
		draw_sparkle(shot.points[i], tip, 0.22, 0.0, Color(c[2], alpha))
	if shot.step == shot.Step.TRACE:
		draw_sparkle(shot.global_position, 34.0, 0.25, 0.0, c[0])
		draw_sparkle(shot.global_position, 28.0, 0.25, 0.0, c[2])


func _path(width: float, color: Color) -> void:
	for i in shot.leg + 1:
		var to: Vector2 = shot.global_position if i == shot.leg else shot.points[i + 1]
		draw_line(shot.points[i], to, color, width)
