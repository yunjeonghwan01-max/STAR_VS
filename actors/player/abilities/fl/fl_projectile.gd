extends Projectile

## FL 빛. 이미 정해진 경로(points)를 trace_frames 동안 훑고, 끝에 닿은 직후 경로 전체가 한꺼번에 작렬한 뒤 잔광으로 사라진다.
##   TRACE 훑는 중 — 지나온 경로에 순회 타격 (대상마다 한 번)
##   HOLD  멈칫 — 순회 타격은 아직 켜져 있음 (마지막 구간에 닿은 적까지)
##   BURST 작렬 — 같은 경로, 성질만 작렬 타격(burst_hit)으로 바꿔 대상마다 다시 한 번
##   FADE  잔광 — 판정 없음
## 판정 모양은 지나온 구간마다 캡슐 하나: 한 프레임에 수백 px를 가도 사이의 적을 건너뛰지 않고, 작렬 때는 이미 다 깔려 있다.
## 시전자의 히트스톱과 상관없이 흐른다 (다른 투사체와 같음). ARC에 받아내지면 작렬 없이 사라진다 (Projectile).

signal burst

enum Step { TRACE, HOLD, BURST, FADE }

var points := PackedVector2Array()
var trace_frames := 12
var burst_at := 14
var burst_frames := 4
var fade_frames := 20
var radius := 22.0
var burst_shake := 0.0
## 작렬 타격의 성질 (쏘는 순간 복사 — HIT_PROPERTIES).
var burst_hit := {}

var step := Step.TRACE
var age := 0
## 빛 머리가 지나고 있는 구간 (points[leg] → points[leg + 1]). 머리 = global_position.
var leg := 0
var _leg_start := 0.0
var _shapes: Array[CollisionShape2D] = []


func _launched() -> void:
	super()
	pierce = true
	# 판정은 쏜 자리에 두고 머리만 움직인다
	hitbox.top_level = true
	hitbox.global_position = global_position


func _move(_delta: float) -> void:
	age += 1
	if step == Step.TRACE:
		_trace_to(INF if age >= trace_frames else _length() * age / trace_frames)
		if age >= trace_frames:
			step = Step.HOLD
	elif step == Step.HOLD and age >= burst_at:
		step = Step.BURST
		for key: StringName in burst_hit:
			hitbox.set(key, burst_hit[key])
		hitbox.reset_hits()
		ShakeCamera.big(get_tree(), burst_shake)
		burst.emit()
	elif step == Step.BURST and age >= burst_at + burst_frames:
		step = Step.FADE
		hitbox.active = false


func _length() -> float:
	var total := 0.0
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	return total


## 빛 머리를 경로의 distance(px) 지점까지 옮기며 지나온 구간에 판정을 깐다.
func _trace_to(distance: float) -> void:
	while true:
		var full := points[leg].distance_to(points[leg + 1])
		global_position = points[leg].move_toward(points[leg + 1], distance - _leg_start)
		_lay(points[leg], global_position)
		if distance - _leg_start < full or leg == points.size() - 2:
			return
		_leg_start += full
		leg += 1


func _lay(from: Vector2, to: Vector2) -> void:
	if _shapes.size() <= leg:
		var node := CollisionShape2D.new()
		node.shape = CapsuleShape2D.new()
		node.debug_color = HitboxComponent.ACTIVE_COLOR
		hitbox.add_child(node)
		_shapes.append(node)
	var capsule := _shapes[leg].shape as CapsuleShape2D
	capsule.radius = radius
	capsule.height = from.distance_to(to) + radius * 2.0
	_shapes[leg].position = (from + to) / 2.0 - hitbox.global_position
	_shapes[leg].rotation = (to - from).angle() + PI / 2.0
