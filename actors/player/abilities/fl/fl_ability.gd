extends Attack

## FL (FLASH, A 아래+SKILL): 손가락 총을 치켜든 뒤(선딜) 판정 첫 프레임에 빛을 쏜다. 쏘는 순간 반사 경로 전체를 미리 정한다 (FLPath).
##   순회: 빛이 trace_seconds 동안 전체 경로를 훑는다 — 경로가 길든 짧든 같은 시간. 닿은 적에게 약한 타격 한 번 + 고정
##   작렬: 끝에 닿은 직후(burst_delay) 지나온 경로 전체가 한꺼번에 빛난다. 경로에 걸친 적에게 주 타격 한 번
## 이 노드의 Hitbox = 순회 타격, Burst = 작렬 타격의 성질 틀 (모양 없음 — 쏘는 순간 빛으로 복사된다).
## 경로는 rng로 정한다: rng.seed를 정하면 같은 경로가 재현된다 (테스트).

## 맵 끝을 찾는 거리 (px). 이 안에 벽이 없으면 여기를 맵 끝으로 본다 (벽 없는 테스트 레벨).
const REACH := 1400.0
## 반사점을 벽에서 띄우는 거리 (px).
const WALL_GAP := 2.0

@export var projectile: PackedScene
@export_group("경로")
## 반사 횟수. 이만큼 반사한 뒤 다음 맵 끝에서 작렬한다.
@export var bounces: int = 8
## 반사 방향 = 벽의 법선에서 ±이 각도(도) 안. 90 미만 — 벽을 따라 미끄러지지 않게.
@export var bounce_spread_deg: float = 60.0
## 반사마다 견줘 보는 각도 수 / 통째로 만들어 견주는 경로 수. 둘 다 1 = 예전의 완전 무작위.
@export var path_candidates: int = 12
@export var path_tries: int = 4
@export_group("연출")
## 전체 경로를 훑는 시간 (초).
@export var trace_seconds: float = 0.2
## 다 훑은 뒤 작렬까지 멈칫 / 작렬 판정이 켜진 시간 / 잔광 (프레임). 멈칫은 1 이상 — 마지막 구간에 닿은 적도 순회 타격을 먼저 받게.
@export var burst_delay: int = 2
@export var burst_frames: int = 4
@export var fade_frames: int = 20
## 빛줄기 반지름 (px): 판정 폭이자 작렬 순간의 그림 폭.
@export var radius: float = 22.0
## 작렬 순간의 화면 흔들림 (맞히지 못해도, ShakeCamera.big 배율). 0 = 없음.
@export var burst_shake: float = 0.6
## 맵 끝으로 보는 충돌 레이어 (1 = world).
@export_flags_2d_physics var world_mask: int = 1

var rng := RandomNumberGenerator.new()

@onready var burst: HitboxComponent = $Burst


func _on_strike() -> void:
	var box := _arena()
	var start := hitbox.global_position.clamp(box.position, box.end)
	var path := FLPath.generate(start, hitbox.facing, box, bounces, deg_to_rad(bounce_spread_deg), path_candidates, path_tries, rng)
	var trace_frames := maxi(roundi(trace_seconds * Engine.physics_ticks_per_second), 1)
	var shot := Projectile.spawn(projectile, self, Vector2.ZERO, trace_frames + maxi(burst_delay, 1) + burst_frames + fade_frames)
	shot.global_position = start
	shot.points = path
	shot.trace_frames = trace_frames
	shot.burst_at = trace_frames + maxi(burst_delay, 1)
	shot.burst_frames = burst_frames
	shot.fade_frames = fade_frames
	shot.radius = radius
	shot.burst_shake = burst_shake
	for key in Projectile.HIT_PROPERTIES:
		shot.burst_hit[key] = burst.get(key)
	var m := FLPath.measure(path, box, FLPath.COARSE)
	(owner as Fighter).log_event("FL 경로: 채움 %.0f%%, 가장 큰 빈 곳 %.0fpx, 되짚음 %d" % [m.coverage * 100.0, m.gap, m.repeats])


## 쏘는 높이에서 상하좌우로 벽을 찾은 사각형. 몸 중심에서 잰다 — 벽에 붙어 쏘면 손끝은 이미 벽 속이다.
func _arena() -> Rect2:
	var from := Vector2((owner as Node2D).global_position.x, hitbox.global_position.y)
	var space := get_world_2d().direct_space_state
	var box := Rect2(from, Vector2.ZERO)
	for direction: Vector2 in [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(from, from + direction * REACH, world_mask))
		box = box.expand(hit.position - direction * WALL_GAP if hit else from + direction * REACH)
	return box
