extends Projectile

## AO 빛 탄. 피해 = 기본(쏜 기술의 Hitbox.damage) + 쏜 위치에서 날아간 거리에 비례한 보너스.

var bonus_damage_per_100px := 0.0
var _base_damage := 0
var _origin := Vector2.ZERO


func _launched() -> void:
	super()
	_base_damage = hitbox.damage
	_origin = global_position


func _move(delta: float) -> void:
	super(delta)
	hitbox.damage = _base_damage + roundi(bonus_damage_per_100px * global_position.distance_to(_origin) / 100.0)
