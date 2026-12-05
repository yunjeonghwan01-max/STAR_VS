extends Projectile

## SR 별빛. 날아가는 동안엔 판정이 꺼져 있고 닿음만 감지한다.
##   공중: 점점 느려지며 날다가 적에 닿거나 수명(fuse)이 다하면 폭발
##   바닥(world)에 닿으면 멈춰 지뢰 — 적이 닿거나 mine_life가 다하면 폭발
##   폭발: 판정 반경을 explosion_radius로 키우고 explosion_frames 동안 켠다 (여러 적에게 한 번씩) → 사라짐
## 폭발 그림(ExplosionVisual)은 반경 80px 기준이라 반경에 맞춰 키운다 — 보이는 범위 = 판정 범위.

signal exploded(reason: String)

const DRAWN_RADIUS := 80.0

var drag_per_second := 0.08
var mine_life := 600
var explosion_radius := 80.0
var explosion_frames := 6
var world_mask := 1
var is_mine := false
var exploding := false

@onready var _shape: CircleShape2D = ($Hitbox/CollisionShape2D as CollisionShape2D).shape
@onready var _explosion_visual: Node2D = $ExplosionVisual


func _ready() -> void:
	_shape = _shape.duplicate()  # 별빛마다 폭발 반경이 따로 커진다
	($Hitbox/CollisionShape2D as CollisionShape2D).shape = _shape
	_explosion_visual.visible = false


func _launched() -> void:
	pierce = true  # 판정은 폭발 때만 켠다


func _move(delta: float) -> void:
	if exploding:
		return
	if not is_mine:
		velocity *= pow(drag_per_second, delta)
		var to := global_position + velocity * delta
		var hit := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, to, world_mask))
		if hit.is_empty():
			global_position = to
		else:
			global_position = hit.position + hit.normal * 2.0
			velocity = Vector2.ZERO
			is_mine = true
			lifetime = mine_life
			modulate = Color(1.4, 1.2, 0.8)
	if _enemy_touching():
		_explode("닿음")


func _expire() -> void:
	if exploding:
		vanish()
	else:
		_explode("지뢰 시간" if is_mine else "시간차")


func _enemy_touching() -> bool:
	for area in hitbox.get_overlapping_areas():
		var hurtbox := area as HurtboxComponent
		if hurtbox and hurtbox.can_be_hit():
			return true
	return false


func _explode(reason: String) -> void:
	exploding = true
	_shape.radius = explosion_radius
	hitbox.active = true
	lifetime = explosion_frames
	$Visual.visible = false
	_explosion_visual.visible = true
	_explosion_visual.scale = Vector2.ONE * explosion_radius / DRAWN_RADIUS
	exploded.emit(reason)
