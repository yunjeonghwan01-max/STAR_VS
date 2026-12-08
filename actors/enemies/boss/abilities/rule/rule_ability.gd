extends Attack

## RULE (보스 NORMAL 궁극기 · ADF, boss.md): 화염을 뿌리며 하늘로 점프 → 범위 2개 표시(맵 전체 / 낙하 지점 근접)
## → mark 동안 그 위에 떠 있다가 → 판정 구간에 빠르게 수직 낙하 (Hitbox = 직격: 가드 불가·P3). 땅에 닿으면 끝나고(land_ends)
## follow_up RULEWave(맵 전체 바닥 충격파, 가드 가능·약함 — 직격 맞은 상대는 다시 안 침)로 이어진다.
## 선딜 = 상승(rise_frames, launch_velocity) + 표시·정지. 낙하 지점 = 표시하는 순간의 상대 위치 — 그 뒤 피하면 된다.
## 표시 그림(MapMarker / LandingMarker)은 바닥에 고정된다 (top_level).

## 상승하는 프레임 수. 그 뒤 선딜이 끝날 때까지 낙하 지점 위에 떠서 범위를 표시한다.
@export var rise_frames: int = 30
## 낙하 속도 (px/s).
@export var dive_speed: float = 2600.0
## 바닥을 찾는 레이어 (아레나 World = 1).
@export_flags_2d_physics var world_mask: int = 1

var _marked := false

@onready var _map_marker: Node2D = $MapMarker
@onready var _landing_marker: Node2D = $LandingMarker


func _ready() -> void:
	super()
	for marker in [_map_marker, _landing_marker]:
		marker.top_level = true
		marker.visible = false


func start(facing: int) -> void:
	super(facing)
	_marked = false


func steer(body: CharacterBody2D) -> void:
	if phase == Phase.STARTUP and frame > rise_frames:
		if not _marked:
			_mark(body)
		body.velocity = Vector2.ZERO
	elif phase == Phase.ACTIVE:
		body.velocity = Vector2(0.0, dive_speed)


func stop() -> void:
	super()
	_map_marker.visible = false
	_landing_marker.visible = false


## 낙하 지점을 정하고 그 위로 옮겨 범위를 표시한다.
func _mark(body: CharacterBody2D) -> void:
	_marked = true
	var foe: Node2D = (body as Fighter)._opponent()
	var landing_x := foe.global_position.x if foe else body.global_position.x
	body.move_and_collide(Vector2(landing_x - body.global_position.x, 0.0))
	var query := PhysicsRayQueryParameters2D.create(body.global_position, body.global_position + Vector2(0.0, 2000.0), world_mask)
	var hit := body.get_world_2d().direct_space_state.intersect_ray(query)
	var floor_y: float = hit.position.y if hit else body.global_position.y
	_map_marker.global_position = Vector2(body.global_position.x, floor_y)
	_landing_marker.global_position = Vector2(body.global_position.x, floor_y)
	_map_marker.visible = true
	_landing_marker.visible = true
