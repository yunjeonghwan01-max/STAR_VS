extends Projectile

## FL 빛줄기. 관통하며 날아가다 맵 끝(world 충돌)에 닿은 순간, 그 벽의 법선 ±spread 안의 무작위 방향으로 반사한다.
## 반사할 때마다 같은 대상을 다시 칠 수 있다(저글링). 반사가 남지 않았으면 그 맵 끝에서 사라진다.
## 같은 벽에 붙어 연속 반사하지 않게: 반사점에서 벽 밖으로 WALL_GAP만큼 띄우고, 새 방향은 항상 벽에서 멀어진다.
## 모서리에서 바로 전 벽으로 되돌아가는 방향이 나오면 접선 성분을 뒤집어 모서리를 빠져나간다.
## 지나온 경로는 Trail(Line2D, top_level)로 남는다.

signal bounced(point: Vector2, normal: Vector2)

const WALL_GAP := 2.0
## 바로 전 반사점에서 이 거리(px) 안에서 다시 반사하면 모서리로 본다.
const CORNER := 80.0

var bounces_left := 0
var spread := 0.0
var world_mask := 1
var rng := RandomNumberGenerator.new()
var _last_normal := Vector2.ZERO
var _last_point := Vector2.INF

@onready var trail: Line2D = $Trail


func _launched() -> void:
	super()
	pierce = true
	trail.points = PackedVector2Array([global_position, global_position])


func _move(delta: float) -> void:
	var space := get_world_2d().direct_space_state
	var remaining := velocity.length() * delta
	for i in 4:  # 한 틱에 모서리에서 여러 번 반사할 수 있다
		var to := global_position + velocity.normalized() * remaining
		var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, to, world_mask))
		if hit.is_empty():
			global_position = to
			break
		remaining -= global_position.distance_to(hit.position)
		global_position = hit.position + hit.normal * WALL_GAP
		trail.set_point_position(trail.get_point_count() - 1, global_position)
		if bounces_left <= 0:
			vanish()
			return
		_bounce(hit.normal)
	trail.set_point_position(trail.get_point_count() - 1, global_position)


func _bounce(normal: Vector2) -> void:
	bounces_left -= 1
	var angle := rng.randf_range(-spread, spread)
	var direction := normal.rotated(angle)
	if direction.dot(_last_normal) < 0.0 and global_position.distance_to(_last_point) < CORNER:
		direction = normal.rotated(-angle)
	velocity = direction * velocity.length()
	_last_normal = normal
	_last_point = global_position
	hitbox.reset_hits()
	trail.add_point(global_position)
	bounced.emit(global_position, normal)
