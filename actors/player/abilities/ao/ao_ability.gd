extends Attack

## AO (A 평타): 판정 첫 프레임에 빛 탄을 수평으로 쏜다. 쏜 위치에서 멀리 가서 맞을수록 세다 (plyin.md AO).
## 이 노드의 Hitbox는 모양 없는 성질 틀 — [Combat/AO/Hitbox]의 피해·경직 등이 쏘는 순간 탄으로 복사된다.

@export var projectile: PackedScene
## 탄 속도 (px/s).
@export var speed: float = 1400.0
## 탄 수명 (프레임).
@export var lifetime: int = 60
## 쏜 위치에서 100px 멀어질 때마다 더하는 피해.
@export var bonus_damage_per_100px: float = 2.0


func _on_strike() -> void:
	var shot := Projectile.spawn(projectile, self, Vector2(speed * hitbox.facing, 0.0), lifetime)
	shot.bonus_damage_per_100px = bonus_damage_per_100px
