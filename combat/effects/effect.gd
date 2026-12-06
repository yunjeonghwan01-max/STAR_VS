class_name Effect
extends Vfx

## 스프라이트시트 이펙트 (PixelLab vfx_workbench 출력 — 격자 시트, 피벗 = offset). 재생·위치·레이어 규칙은 Vfx.
## 씬: 이 스크립트를 붙인 Node2D 하나. texture·hframes·vframes·offset(-피벗)·frame_count·fps·loop를 씬에서 정한다.
## loop = false: frame_count / fps초 한 번 재생하고 사라짐 (Vfx.play로). loop = true: 계속 돎 (Actor 자식으로 두고 visible로 켜고 끔).

@export var texture: Texture2D
@export var hframes: int = 1
@export var vframes: int = 1
@export var offset: Vector2 = Vector2.ZERO
@export var frame_count: int = 8
@export var fps: float = 20.0
@export var loop: bool = false


func _ready() -> void:
	duration = 0.0 if loop else frame_count / fps
	super()


func _draw() -> void:
	var size := texture.get_size() / Vector2(hframes, vframes)
	var index := int(age * fps) % frame_count
	var cell := Vector2(index % hframes, index / hframes) * size
	draw_texture_rect_region(texture, Rect2(offset, size), Rect2(cell, size))
