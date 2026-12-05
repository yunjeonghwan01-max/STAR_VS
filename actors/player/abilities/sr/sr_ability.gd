extends Attack

## SR (STARRY, A 위+SKILL): 하늘로 뛰어올라(launch_velocity, 선딜) 손가락을 탁! — 판정 첫 프레임에 등 뒤에서 별빛 count개가
## 바라보는 방향 대각선 아래로 날아간다. 처음엔 빠르다가 점점 멈춘 듯 느려진다 (plyin.md SR).
## 별빛은 시전 동작과 따로 산다(시전이 끝나거나 끊겨도): fuse가 지나거나 적에 닿으면 폭발, 바닥에 닿으면 지뢰로 남아
## 적이 닿을 때(또는 mine_life 뒤) 폭발. 이 노드의 Hitbox는 모양 없는 성질 틀 — 폭발의 타격 성질이 별빛으로 복사된다.

@export var star: PackedScene
## 별빛 개수.
@export var count: int = 5
## 처음 속도 (px/s). 별마다 0.85~1.15배로 고르게 나눈다.
@export var speed: float = 900.0
## 날아가는 각도: 수평에서 아래로 (도). 별마다 ±spread_deg 사이로 고르게 흩어진다.
@export var angle_deg: float = 40.0
@export var spread_deg: float = 18.0
## 1초 뒤에 남는 속도 비율 (0~1). 작을수록 빨리 멈춘 듯 느려진다.
@export var drag_per_second: float = 0.08
## 공중 별빛이 폭발할 때까지 (프레임, 3초 미만).
@export var fuse: int = 150
## 바닥에 닿아 지뢰가 된 별빛이 저절로 폭발할 때까지 (프레임).
@export var mine_life: int = 600
## 폭발 반경 (px)과 판정이 켜져 있는 시간 (프레임).
@export var explosion_radius: float = 80.0
@export var explosion_frames: int = 6
## 바닥으로 보는 충돌 레이어 (1 = world).
@export_flags_2d_physics var world_mask: int = 1


func _on_strike() -> void:
	for i in count:
		var t := float(i) / maxf(count - 1, 1) - 0.5  # -0.5 ~ 0.5
		var angle := deg_to_rad(angle_deg + spread_deg * 2.0 * t)
		var direction := Vector2(cos(angle) * hitbox.facing, sin(angle))
		var light := Projectile.spawn(star, self, direction * speed * (1.0 + 0.3 * t), fuse)
		light.global_position += Vector2(-hitbox.facing * 12.0 * i, -10.0 * i)  # 등 뒤에 부채꼴로
		light.drag_per_second = drag_per_second
		light.mine_life = mine_life
		light.explosion_radius = explosion_radius
		light.explosion_frames = explosion_frames
		light.world_mask = world_mask
