class_name ShapeVfx
extends Vfx

## 도형 이펙트 (임시 그림 — 코드로 그린 도형, STEP 7A). 모양(shape) × 캐릭터 문법(look: PRISM 플라인 / FLAME 보스).
## 기술에 붙으면(attack) 그 기술의 판정 범위(Hitbox 모양)에 맞춰 크기·위치를 정한다 — 그림이 판정과 어긋나지 않게.
## 기술에 붙는 길: Attack.active_vfx (판정 첫 프레임에 한 번, 시전자를 따라감) / StartupVisual·Visual 노드 (그 구간 동안 켜짐).
##   SLASH   초승달 베기 — 판정 범위를 휩쓰는 원호 (rising이면 아래 → 위)
##   THRUST  찌르기·주먹 — 판정 범위를 앞으로 뻗는 줄 (끝에 스파클 / 💥)
##   RUSH    연속 — PRISM: 판정 범위 안 무작위 높이의 찌르기 여러 줄 / FLAME: 무작위 자리의 작은 폭발 (판정이 켜진 동안 계속)
##   BEAM    광선 — 판정 범위 그대로 (BZ Visual)
##   GATHER  모으기 — anchor로 빛·불씨가 모이고 중심이 커짐 (선딜 동안, 진행도 = 기술 프레임 / 선딜)
##   BURST   터짐 — 스파클 폭발 / 💥 (피격 스파크, 폭발 기술)
##   RING    충격파 — 퍼지는 고리 (flat으로 납작하게)
##   SHIELD  막음 — 앞쪽 원호 + 튀는 불티 count개 (가드·슈퍼아머, RIT 패링 불꽃)
##   STREAK  궤적 — 지나온 자리를 잇는 꼬리 (투사체, 돌진, 낙하)
##   DIAGONAL 사선 베기 — 판정 범위를 뒤쪽 아래 → 앞쪽 위로 지르는 곧은 빛줄기. 처음부터 다 보이고 가늘어진다 (첫 프레임에 히트스톱이 걸려도 온전하게)

enum Shape { SLASH, THRUST, RUSH, BEAM, GATHER, BURST, RING, SHIELD, STREAK, DIAGONAL }

@export var shape: Shape = Shape.BURST
@export var look: Look = Look.PRISM
## 크기 배율.
@export var size: float = 1.0
## 기술 판정이 없을 때(피격 스파크 등)의 반지름 (px).
@export var radius: float = 40.0
## 기술 판정이 없을 때의 중심 / GATHER·STREAK의 기준점 (바라보는 방향 기준, 앞 = +x).
@export var anchor: Vector2 = Vector2.ZERO
## SLASH: 아래에서 위로 올려 벤다.
@export var rising: bool = false
## RUSH: 초당 줄·폭발 수 / BURST: 뾰족한 끝 수 / STREAK: 기억하는 자리 수.
@export var count: int = 8
## 진행도가 여기까지 오면, 붙은 기술의 판정이 켜져 있는 동안 멈춰 있는다 (광선·연격·돌진). 0 = 안 멈춤.
@export_range(0.0, 1.0) var hold_at: float = 0.0
## 세로 배율 (RING을 바닥에 납작하게).
@export var flat: float = 1.0
## 몸통 색 덮어쓰기 (알파 > 0일 때 — 가드·아머 스파크).
@export var tint: Color = Color(0, 0, 0, 0)

## 붙은 기술. Attack의 자식 노드면 부모, active_vfx로 뜨면 Attack이 넣는다.
var attack: Attack
## 보스 페이즈 열기 (0~2) — FLAME이 하얗게 달아오르고 커진다. -1 = 붙은 파이터의 vfx_heat를 그때그때 따름.
var heat := -1
var _seed := 0
var _trail := PackedVector2Array()
var _active_end := -1.0


func _ready() -> void:
	super()
	if attack == null:
		attack = get_parent() as Attack
	_seed = get_instance_id() % 997


func _process(delta: float) -> void:
	if shape == Shape.STREAK and visible and not (freeze_in_hitstop and is_instance_valid(fighter) and fighter.hitstop > 0):
		_trail.append(to_global(anchor))
		if _trail.size() > count:
			_trail.remove_at(0)
	if _active_end < 0.0 and not _attack_active() and time > 0.0:
		_active_end = time
	super(delta)


func _holding() -> bool:
	return hold_at > 0.0 and progress() >= hold_at and _attack_active()


func _attack_active() -> bool:
	return is_instance_valid(attack) and attack.phase == Attack.Phase.ACTIVE


## 붙은 기술의 판정 범위 (내 좌표 — 바라보는 방향 기준). 판정 모양이 없으면 Hitbox 자리 둘레 radius.
func reach() -> Rect2:
	if not is_instance_valid(attack):
		return Rect2(anchor - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	var node := attack.hitbox.get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if node == null:
		return Rect2(to_local(attack.hitbox.global_position) - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	var box := node.global_transform * node.shape.get_rect()
	return Rect2(to_local(box.position), Vector2.ZERO).expand(to_local(box.end))


func _draw() -> void:
	var hot := heat if heat >= 0 else (fighter.vfx_heat if is_instance_valid(fighter) else 0)
	var colors := palette(look, hot)
	if tint.a > 0.0:
		colors = [tint.darkened(0.75), tint, tint.lightened(0.7), tint.lightened(0.3)]
	var t := progress()
	var grow := 1.0 + (0.12 * hot if look == Look.FLAME else 0.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, flat))
	match shape:
		Shape.SLASH:
			_draw_slash(colors, t, grow)
		Shape.THRUST:
			var r := reach()
			_draw_thrust(colors, Vector2(r.position.x - 12.0, r.get_center().y), r.end.x, clampf(r.size.y * 0.35, 8.0, 34.0) * size * grow, t, 1.0)
		Shape.RUSH:
			_draw_rush(colors, grow)
		Shape.BEAM:
			_draw_beam(colors)
		Shape.GATHER:
			_draw_gather(colors, grow)
		Shape.BURST:
			var r := reach()
			var big := maxf(r.size.x, r.size.y) * 0.5 if is_instance_valid(attack) else radius
			_draw_burst(colors, r.get_center(), big * size * grow, t, maxi(count, 4))
		Shape.RING:
			_draw_ring(colors, t, grow)
		Shape.SHIELD:
			_draw_shield(colors, t)
		Shape.STREAK:
			_draw_streak(colors, t, grow)
		Shape.DIAGONAL:
			_draw_diagonal(colors, t, grow)


func _fade(t: float, from: float) -> float:
	return 1.0 if t <= from else clampf(1.0 - (t - from) / (1.0 - from), 0.0, 1.0)


func _alpha(color: Color, a: float) -> Color:
	return Color(color, color.a * a)


func _draw_slash(c: Array[Color], t: float, grow: float) -> void:
	var r := reach()
	var pivot := Vector2(r.position.x, r.get_center().y)
	var outer := maxf(r.end.x - pivot.x, 30.0)
	var half := clampf(atan2(r.size.y * 0.8, outer), deg_to_rad(35.0), deg_to_rad(75.0))
	var from := half if rising else -half
	var to := -from
	var sweep := 0.35
	var head := 1.0 - pow(1.0 - minf(t / sweep, 1.0), 3.0)
	var tail := maxf(head - 0.8, 0.0) if t < sweep else lerpf(0.2, head, (t - sweep) / (1.0 - sweep))
	var a := _fade(t, sweep)
	var width := clampf(r.size.x * 0.45, 8.0, 40.0) * size * grow
	var a0 := lerpf(from, to, tail)
	var a1 := lerpf(from, to, head)
	draw_crescent(pivot, outer + 3.0, a0, a1, 0.0, width + 6.0, _alpha(c[0], a * 0.9))
	draw_crescent(pivot, outer, a0, a1, 0.0, width, _alpha(c[1], a))
	draw_crescent(pivot, outer - 1.0, a0, a1, 0.0, width * 0.35, _alpha(c[2], a))
	var tip := pivot + Vector2.from_angle(a1) * (outer - width * 0.3)
	if look == Look.PRISM:
		draw_crescent(pivot, outer - width + 2.0, a0, a1, 0.0, maxf(width * 0.18, 2.0), prism(time * 2.0, a))
		draw_sparkle(tip, 15.0 * size * a, 0.3, time * 8.0, _alpha(c[0], a))
		draw_sparkle(tip, 11.0 * size * a, 0.3, time * 8.0, _alpha(c[2], a))
		for i in 4:
			var at := pivot + Vector2.from_angle(lerpf(a0, a1, _hash(_seed + i))) * (outer - width * 0.5)
			draw_sparkle(at, (4.0 + 4.0 * sin(time * 30.0 + i)) * size * a, 0.3, 0.0, prism(i * 0.25 + time, a))
	else:
		for i in 6:
			var dir := Vector2.from_angle(lerpf(a0, a1, _hash(_seed + i)))
			var at := pivot + dir * (outer - width * 0.5) + dir * t * 40.0 + Vector2(0, -t * 50.0)
			draw_circle(at, (3.0 + 2.0 * _hash(_seed + i + 9)) * (1.0 - t) * grow, _alpha(c[2] if i % 2 else c[3], a))


func _draw_diagonal(c: Array[Color], t: float, grow: float) -> void:
	var r := reach()
	var along := Vector2(r.size.x, -r.size.y) * 0.5
	var from := r.get_center() - along * 1.9
	var to := r.get_center() + along * 2.4 * size
	from = from.lerp(to, t * t)  # 꼬리가 위로 빨려 올라간다
	var middle := from.lerp(to, 0.6)
	var side := (to - from).normalized().orthogonal() * r.size.y * 0.1 * (1.0 - t) * size * grow
	for layer: Array in [[c[0], 1.35], [c[1], 1.0], [c[2], 0.5]]:
		var half: Vector2 = side * layer[1]
		if half.length() > 0.5:
			draw_colored_polygon(PackedVector2Array([from, middle + half, to, middle - half]), _alpha(layer[0], _fade(t, 0.6)))
	var tip := 34.0 * (1.0 - t) * size
	draw_sparkle(middle, tip + 4.0, 0.18, 0.0, _alpha(c[0], 1.0 - t))
	draw_sparkle(middle, tip, 0.18, 0.0, _alpha(c[2], 1.0 - t))


func _draw_thrust(c: Array[Color], start: Vector2, end_x: float, width: float, t: float, a_scale: float) -> void:
	var reach_t := 0.25
	var head_x := lerpf(start.x, end_x, 1.0 - pow(1.0 - minf(t / reach_t, 1.0), 3.0))
	var a := _fade(t, reach_t) * a_scale
	var tail_x := start.x if t < reach_t else lerpf(start.x, head_x, (t - reach_t) / (1.0 - reach_t))
	var points := PackedVector2Array()
	for i in 6:
		points.append(Vector2(lerpf(tail_x, head_x, i / 5.0), start.y))
	draw_taper(points, 0.0, width + 6.0, _alpha(c[0], a * 0.9))
	draw_taper(points, 0.0, width, _alpha(c[1], a))
	draw_taper(points, 0.0, width * 0.35, _alpha(c[2], a))
	var tip := Vector2(head_x, start.y)
	if look == Look.PRISM:
		draw_sparkle(tip, width * 1.3 + 4.0, 0.25, 0.0, _alpha(c[0], a))
		draw_sparkle(tip, width * 1.1, 0.25, 0.0, _alpha(c[2], a))
		draw_sparkle(tip, width * 0.7, 0.3, PI / 4.0, prism(time * 2.0, a))
	else:
		draw_burst(tip, width * 1.4 + 4.0, width * 0.6, 7, time * 3.0, _alpha(c[0], a), _seed)
		draw_burst(tip, width * 1.3, width * 0.55, 7, time * 3.0, _alpha(c[1], a), _seed)
		draw_burst(tip, width * 0.8, width * 0.35, 7, time * 3.0 + 0.3, _alpha(c[2], a), _seed + 1)


func _draw_rush(c: Array[Color], grow: float) -> void:
	var r := reach()
	var interval := 1.0 / maxf(count, 1)
	var life := 0.1 if look == Look.PRISM else 0.16
	var a := _fade(progress(), maxf(hold_at, 0.01))
	var newest := int(time / interval)
	for i in range(maxi(newest - int(life / interval) - 1, 0), newest + 1):
		var born := i * interval
		if _active_end >= 0.0 and born > _active_end:
			break
		var t := (time - born) / life
		if t < 0.0 or t > 1.0:
			continue
		var y := r.position.y + r.size.y * (0.15 + 0.7 * _hash(_seed + i))
		if look == Look.PRISM:
			_draw_thrust(c, Vector2(r.position.x - 20.0, y), r.end.x + 10.0, clampf(r.size.y * 0.12, 4.0, 14.0) * size, t, a)
		else:
			var at := Vector2(r.position.x + r.size.x * _hash(_seed + i * 7), y)
			_draw_burst(c, at, clampf(minf(r.size.x, r.size.y) * 0.3, 14.0, 40.0) * size * grow, t, 7)


func _draw_beam(c: Array[Color]) -> void:
	var r := reach()
	var k := clampf(age / 0.06, 0.0, 1.0)
	var h := r.size.y * lerpf(0.25, 1.0, k) * (1.0 + 0.03 * sin(time * 70.0))
	var cy := r.get_center().y
	var x0 := r.position.x
	var w := r.size.x
	draw_rect(Rect2(x0, cy - h * 0.5 - 4.0, w, h + 8.0), _alpha(c[0], 0.85))
	draw_rect(Rect2(x0, cy - h * 0.5, w, h), _alpha(c[1], 0.9))
	draw_rect(Rect2(x0, cy - h * 0.3, w, h * 0.6), c[1].lerp(c[2], 0.5))
	draw_rect(Rect2(x0, cy - h * 0.1, w, h * 0.2), c[2])
	var segments := 24
	for i in segments:
		var color := prism(float(i) / segments - time * 3.0)
		var sx := x0 + w * i / segments
		draw_rect(Rect2(sx, cy - h * 0.5, w / segments + 1.0, 3.0), color)
		draw_rect(Rect2(sx, cy + h * 0.5 - 3.0, w / segments + 1.0, 3.0), color)
	for i in 14:
		var sx := x0 + fposmod(_hash(_seed + i) * w + time * 1400.0, w)
		var sy := cy + (h * 0.4) * (_hash(_seed + i + 50) * 2.0 - 1.0)
		draw_sparkle(Vector2(sx, sy), 7.0 + 5.0 * sin(time * 40.0 + i), 0.28, 0.0, c[2] if i % 3 else prism(i * 0.13))
	draw_sparkle(Vector2(x0, cy), h * 0.55 + 6.0, 0.22, 0.0, _alpha(c[0], 0.9))
	draw_sparkle(Vector2(x0, cy), h * 0.5, 0.22, 0.0, c[2])


func _draw_gather(c: Array[Color], grow: float) -> void:
	var p := clampf(float(attack.frame) / maxf(attack.startup, 1), 0.0, 1.0) if is_instance_valid(attack) else fposmod(time, 1.0)
	var reach_r := 90.0 * size * grow
	draw_arc(anchor, reach_r * (1.0 - p) + 6.0, 0.0, TAU, 32, _alpha(c[0], 0.5 * p + 0.2), 3.0)
	draw_arc(anchor, reach_r * (1.0 - p) + 6.0, 0.0, TAU, 32, _alpha(c[1], 0.6 * p + 0.2), 1.5)
	for i in 10:
		var phase := fposmod(time * 2.5 + _hash(_seed + i), 1.0)
		var at := anchor + Vector2.from_angle(TAU * _hash(_seed + i + 20)) * reach_r * (1.0 - phase)
		if look == Look.PRISM:
			draw_sparkle(at, 4.0 + 6.0 * phase, 0.3, 0.0, prism(i * 0.1 + time))
		else:
			draw_circle(at, 2.0 + 4.0 * phase, c[2] if i % 2 else c[3])
	var core := (8.0 + 26.0 * p) * size * grow * (1.0 + 0.15 * sin(time * 35.0))
	if look == Look.PRISM:
		draw_sparkle(anchor, core + 5.0, 0.25, time * 2.0, c[0])
		draw_sparkle(anchor, core, 0.25, time * 2.0, c[2])
		draw_sparkle(anchor, core * 0.6, 0.3, time * 2.0 + PI / 4.0, prism(time * 2.0))
	else:
		draw_burst(anchor, core + 5.0, core * 0.5, 8, time * 4.0, c[0], _seed)
		draw_burst(anchor, core, core * 0.45, 8, time * 4.0, c[1], _seed)
		draw_burst(anchor, core * 0.6, core * 0.3, 8, time * 4.0 + 0.4, c[2], _seed + 1)


func _draw_burst(c: Array[Color], center: Vector2, big: float, t: float, spikes: int) -> void:
	var e := 1.0 - pow(1.0 - t, 3.0)
	var a := 1.0 - t * t
	var r := big * (0.55 + 0.65 * e)
	if look == Look.PRISM:
		for i in spikes * 2:
			var dir := Vector2.from_angle(TAU * i / (spikes * 2) + _seed)
			draw_line(center + dir * r * 0.3, center + dir * r * (0.7 + 0.7 * e), _alpha(c[0] if i % 2 else prism(float(i) / spikes), a), 2.0)
		draw_sparkle(center, r * 1.12, 0.2, 0.0, _alpha(c[0], a))
		draw_sparkle(center, r, 0.2, 0.0, _alpha(c[1], a))
		draw_sparkle(center, r * 0.55, 0.3, PI / 4.0, _alpha(c[2], a))
		draw_sparkle(center, r * 0.6, 0.18, 0.0, _alpha(c[2], a))
		for i in spikes:
			var at := center + Vector2.from_angle(TAU * i / spikes + PI / spikes) * big * (0.4 + 1.1 * e)
			draw_sparkle(at, 9.0 * (1.0 - t) * size, 0.3, 0.0, prism(float(i) / spikes + time, a))
	else:
		draw_burst(center, r * 1.12, r * 0.5, spikes, 0.0, _alpha(c[0], a), _seed)
		draw_burst(center, r, r * 0.45, spikes, 0.0, _alpha(c[1], a), _seed)
		draw_burst(center, r * 0.75, r * 0.35, spikes, 0.25, _alpha(c[3], a), _seed + 1)
		draw_burst(center, r * 0.45, r * 0.22, spikes, 0.5, _alpha(c[2], a), _seed + 2)
		for i in spikes:
			var dir := Vector2.from_angle(TAU * _hash(_seed + i))
			draw_circle(center + dir * big * (0.5 + 1.2 * e) + Vector2(0, -20.0 * t), 4.0 * (1.0 - t) * size, _alpha(c[2] if i % 2 else c[3], a))


func _draw_ring(c: Array[Color], t: float, grow: float) -> void:
	var e := 1.0 - pow(1.0 - t, 2.0)
	var a := 1.0 - t
	var r := radius * size * grow * (0.2 + 1.4 * e)
	var w := lerpf(26.0, 3.0, t) * size
	draw_arc(anchor, r, 0.0, TAU, 48, _alpha(c[0], a), w + 6.0)
	draw_arc(anchor, r, 0.0, TAU, 48, _alpha(c[1], a), w)
	draw_arc(anchor, r - w * 0.2, 0.0, TAU, 48, _alpha(c[2], a), w * 0.35)


func _draw_shield(c: Array[Color], t: float) -> void:
	var a := 1.0 - t
	var r := radius * size * (0.8 + 0.3 * t)
	var center := anchor - Vector2(r * 0.6, 0.0)
	var half := deg_to_rad(55.0)
	draw_arc(center, r, -half, half, 16, _alpha(c[0], a), 9.0)
	draw_arc(center, r, -half, half, 16, _alpha(c[1], a), 5.0)
	draw_arc(center, r, -half * 0.7, half * 0.7, 12, _alpha(c[2], a), 2.0)
	for i in count:
		var dir := Vector2.from_angle(lerpf(-half, half, _hash(_seed + i)))
		var from := center + dir * r
		var to := from + (dir + Vector2(0.6, 0.0)).normalized() * (10.0 + 40.0 * t) * size
		draw_line(from + (to - from) * 0.5, to, _alpha(c[2] if i % 2 else c[1], a), 2.0 * size)


func _draw_streak(c: Array[Color], t: float, grow: float) -> void:
	if _trail.size() < 2:
		return
	var a := _fade(t, maxf(hold_at, 0.5)) if duration > 0.0 else 1.0
	var points := PackedVector2Array()
	for point in _trail:
		points.append(to_local(point))
	var width := radius * size * grow
	draw_taper(points, 0.0, width + 6.0, _alpha(c[0], a * 0.8))
	draw_taper(points, 0.0, width, _alpha(c[1], a * 0.9))
	draw_taper(points, 0.0, width * 0.4, _alpha(c[2], a))
	for i in points.size():
		if i % 2 == 1:
			continue
		if look == Look.PRISM:
			draw_sparkle(points[i], (3.0 + 3.0 * sin(time * 30.0 + i)) * size, 0.3, 0.0, prism(i * 0.1 + time, a))
		else:
			draw_circle(points[i] + Vector2(0, -6.0 * i * t), 3.0 * grow, _alpha(c[3], a))
