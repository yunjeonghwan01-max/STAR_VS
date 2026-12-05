class_name Effect
extends Sprite2D

## 스프라이트시트 이펙트 (PixelLab vfx_workbench 출력 — 격자 시트, 피벗 = offset). 그림만, 판정 없음.
## 씬: 이 스크립트를 붙인 Sprite2D 하나. texture·hframes·vframes·offset(-피벗)·frame_count·fps·loop를 씬에서 정한다.
## loop = false: 한 번 재생하고 사라짐 (spawn으로 레벨 Effects 컨테이너에). loop = true: 계속 돎 (Actor 자식으로 두고 visible로 켜고 끔).
## 일시정지(툴킷)에선 멈추고, 슬로모(time_scale)엔 같이 느려진다.

@export var frame_count: int = 8
@export var fps: float = 20.0
@export var loop: bool = false

var _time := 0.0


## at(전역 위치)에 한 번 재생. 레벨의 Effects 컨테이너(그룹 effect_container)에 붙는다.
static func spawn(scene: PackedScene, at: Vector2, from: Node) -> Effect:
	var fx := scene.instantiate() as Effect
	var container := from.get_tree().get_first_node_in_group(&"effect_container")
	# shortcut: 컨테이너가 없는 테스트 레벨에선 부른 노드의 부모에 붙인다. 레벨은 항상 Effects를 둔다 (structure.md)
	(container if container else from.get_parent()).add_child(fx)
	fx.global_position = at
	return fx


func _process(delta: float) -> void:
	_time += delta
	var index := int(_time * fps)
	if index >= frame_count:
		if not loop:
			queue_free()
			return
		index %= frame_count
	frame = index
