extends Attack

## FL (FLASH, A 아래+SKILL): 손가락 총을 치켜든 뒤(선딜) 판정 첫 프레임에 얇은 빛줄기를 바라보는 방향으로 똑바로 쏜다.
## 빛줄기는 맵 끝에 닿는 순간 무작위 각도로 반사한다 — bounces번 반사한 뒤 다음 맵 끝에서 사라진다 (2026-12-05 명세).
## 반사 각도는 rng로 정한다: rng.seed를 정하면 같은 경로가 재현된다 (테스트).
## 이 노드의 Hitbox는 모양 없는 성질 틀 — [Combat/FL/Hitbox] 값이 쏘는 순간 빛줄기로 복사된다.

@export var projectile: PackedScene
## 빛줄기 속도 (px/s).
@export var speed: float = 2600.0
## 수명 (프레임). 반사를 다 하기 전에 다하면 그 자리에서 사라진다.
@export var lifetime: int = 180
## 반사 횟수. 이만큼 반사한 뒤 다음 맵 끝에서 사라진다.
@export var bounces: int = 4
## 반사 방향 = 벽의 법선에서 ±이 각도(도) 안의 무작위. 90 미만 — 벽을 따라 미끄러지지 않게.
@export var bounce_spread_deg: float = 60.0
## 맵 끝으로 보는 충돌 레이어 (1 = world).
@export_flags_2d_physics var world_mask: int = 1

var rng := RandomNumberGenerator.new()


func _on_strike() -> void:
	var beam := Projectile.spawn(projectile, self, Vector2(speed * hitbox.facing, 0.0), lifetime)
	beam.bounces_left = bounces
	beam.spread = deg_to_rad(bounce_spread_deg)
	beam.world_mask = world_mask
	beam.rng.seed = rng.randi()
