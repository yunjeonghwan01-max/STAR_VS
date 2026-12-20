class_name FLPath
extends RefCounted

## FL 경로 생성과 평가. 사각형 맵 안에서 점 목록(발사점 → 벽 → 벽 …)을 만든다. 게임(fl_ability)과 비교 창(toolkit/fl_paths)이 같이 쓴다.
##   첫 구간은 수평. 벽에 닿으면 그 벽의 법선 ±spread 안의 각도로 반사 — 거울 반사가 아니다 (2026-12-05 명세 그대로).
##   첫 반사각은 완전 무작위 (쏠 때마다 다른 그림이 나오는 근원).
##   그 뒤로는 각도 후보 candidates개 중 빈 곳을 많이 채우는 쪽을 높은 확률로 고른다 (가장 좋은 것만 고르면 매번 비슷해진다).
##   같은 첫 반사로 경로를 tries개 만들어 점수가 가장 높은 것을 쓴다 (첫 반사가 같아야 선별이 다양성을 줄이지 않는다).
##   candidates = tries = 1이면 예전의 완전 무작위 경로.

## 빛에서 이 거리(px) 안이면 채워진 곳으로 센다.
const NEAR := 70.0
## 후보를 비교할 때 이보다 먼 거리는 같게 본다 (px).
const FAR := 200.0
## 후보를 고르는 느슨함. 0에 가까우면 항상 가장 좋은 것.
const LOOSENESS := 0.35
## 생성할 때 맵을 재는 칸 (px). 40이면 더 정확하지만 약 4배 느리다.
const COARSE := 80.0
## 바로 전 반사점에서 이 거리(px) 안이면 모서리로 본다: 전 벽으로 되돌아가는 각도를 뒤집어 빠져나간다.
const CORNER := 80.0


static func generate(start: Vector2, facing: int, box: Rect2, bounces: int, spread: float, candidates: int, tries: int, rng: RandomNumberGenerator) -> PackedVector2Array:
	var cells := _cells(box, COARSE)
	var first_angle := rng.randf_range(-spread, spread)
	var best := PackedVector2Array()
	var best_score := -INF
	for i in maxi(tries, 1):
		var normal := Vector2(-facing, 0)
		var points := PackedVector2Array([start, Vector2(box.end.x if facing > 0 else box.position.x, start.y)])
		var near := _distances(cells, points)
		var last_normal := Vector2.ZERO
		for bounce in bounces:
			var from := points[-1]
			var ends: Array[Array] = []
			var nears: Array[PackedFloat32Array] = []
			var gains := PackedFloat32Array()
			for c in (1 if bounce == 0 else maxi(candidates, 1)):
				var angle := first_angle if bounce == 0 else lerpf(-spread, spread, (c + rng.randf()) / maxi(candidates, 1))
				var direction := normal.rotated(angle)
				if direction.dot(last_normal) < 0.0 and from.distance_to(points[-2]) < CORNER:
					direction = normal.rotated(-angle)
				var hit := _cast(from, direction, box)
				var after := near.duplicate()
				var gain := 0.0
				for k in cells.size():
					var d := cells[k].distance_to(Geometry2D.get_closest_point_to_segment(cells[k], from, hit[0]))
					if d < near[k]:
						after[k] = d
						gain += minf(near[k], FAR) - minf(d, FAR)
				ends.append(hit)
				nears.append(after)
				gains.append(gain)
			var pick := _pick(gains, rng)
			near = nears[pick]
			last_normal = normal
			points.append(ends[pick][0])
			normal = ends[pick][1]
		var score := _score(_summary(near, points))
		if score > best_score:
			best_score = score
			best = points
	return best


## 경로 평가: coverage(채워진 비율 0~1), gap(빛에서 가장 먼 곳까지 px = 가장 큰 빈 곳), repeats(나란히 겹쳐 되짚은 구간 쌍).
static func measure(points: PackedVector2Array, box: Rect2, cell := 40.0) -> Dictionary:
	return _summary(_distances(_cells(box, cell), points), points)


## 여러 발이 서로 얼마나 다른가 (0 = 모두 같은 그림, 1 = 겹치는 곳 없음): 빛이 지나간 칸이 두 발끼리 다른 비율의 평균.
static func variety(paths: Array[PackedVector2Array], box: Rect2) -> float:
	var cells := _cells(box, 40.0)
	var lit: Array[PackedFloat32Array] = []
	for points in paths:
		lit.append(_distances(cells, points))
	var total := 0.0
	var pairs := 0
	for i in lit.size():
		for j in range(i + 1, lit.size()):
			var both := 0
			var either := 0
			for k in cells.size():
				var a := lit[i][k] < 35.0
				var b := lit[j][k] < 35.0
				both += int(a and b)
				either += int(a or b)
			total += 1.0 - float(both) / maxi(either, 1)
			pairs += 1
	return total / maxi(pairs, 1)


static func _pick(gains: PackedFloat32Array, rng: RandomNumberGenerator) -> int:
	var best := 0.0
	for gain in gains:
		best = maxf(best, gain)
	if best <= 0.0:
		return rng.randi_range(0, gains.size() - 1)
	var weights := PackedFloat32Array()
	for gain in gains:
		weights.append(exp((gain - best) / (LOOSENESS * best)))
	return rng.rand_weighted(weights)


static func _score(m: Dictionary) -> float:
	return m.coverage - 0.25 * m.gap / 300.0 - 0.08 * m.repeats


static func _summary(near: PackedFloat32Array, points: PackedVector2Array) -> Dictionary:
	var lit := 0
	var gap := 0.0
	for d in near:
		lit += int(d < NEAR)
		gap = maxf(gap, d)
	return {"coverage": float(lit) / near.size(), "gap": gap, "repeats": _repeats(points)}


## 방향 차이 12도 안이고 절반 넘게 NEAR 안에 붙어 있는 구간 쌍의 수 (150px보다 짧은 구간은 안 센다).
static func _repeats(points: PackedVector2Array) -> int:
	var found := 0
	for i in points.size() - 1:
		var a := points[i + 1] - points[i]
		if a.length() < 150.0:
			continue
		for j in range(i + 1, points.size() - 1):
			var b := points[j + 1] - points[j]
			if b.length() < 150.0 or absf(a.normalized().dot(b.normalized())) < cos(deg_to_rad(12.0)):
				continue
			var close := 0
			for s in 12:
				var at := points[j] + b * (s / 11.0)
				close += int(at.distance_to(Geometry2D.get_closest_point_to_segment(at, points[i], points[i + 1])) < NEAR)
			found += int(close > 6)
	return found


static func _cells(box: Rect2, cell: float) -> PackedVector2Array:
	var counts := (box.size / cell).round().max(Vector2.ONE)
	var cells := PackedVector2Array()
	for y in int(counts.y):
		for x in int(counts.x):
			cells.append(box.position + box.size * (Vector2(x, y) + Vector2(0.5, 0.5)) / counts)
	return cells


static func _distances(cells: PackedVector2Array, points: PackedVector2Array) -> PackedFloat32Array:
	var near := PackedFloat32Array()
	for at in cells:
		var d := INF
		for i in points.size() - 1:
			d = minf(d, at.distance_to(Geometry2D.get_closest_point_to_segment(at, points[i], points[i + 1])))
		near.append(d)
	return near


## box 안의 from에서 direction으로 가다 닿는 벽: [닿은 점, 그 벽의 안쪽 법선].
static func _cast(from: Vector2, direction: Vector2, box: Rect2) -> Array:
	var tx := INF
	var ty := INF
	if not is_zero_approx(direction.x):
		tx = ((box.end.x if direction.x > 0.0 else box.position.x) - from.x) / direction.x
	if not is_zero_approx(direction.y):
		ty = ((box.end.y if direction.y > 0.0 else box.position.y) - from.y) / direction.y
	var at := (from + direction * maxf(minf(tx, ty), 0.0)).clamp(box.position, box.end)
	return [at, Vector2(-signf(direction.x), 0.0) if tx < ty else Vector2(0.0, -signf(direction.y))]
