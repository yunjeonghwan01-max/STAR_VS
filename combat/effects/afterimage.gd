class_name Afterimage
extends Vfx

## 잔상 (STEP 7A): 그 순간 파이터의 몸 그림(Visual)을 복사해 제자리(몸 뒤)에 남기고, 색을 입혀 사라진다.
## 대시 중 몇 프레임마다, 순간이동 직전 자리에 (Fighter). 씬 없이 코드로 만든다.

var _color := Color.WHITE


static func leave(from: Fighter, color: Color, seconds := 0.18) -> void:
	var fx := Afterimage.new()
	fx.duration = seconds
	fx.back = true
	fx._color = color
	var copy := from.visual.duplicate(0) as Node2D
	copy.position = from.visual.position
	copy.modulate = Color.WHITE
	fx.add_child(copy)
	attach(fx, from.global_position, from)


func _process(delta: float) -> void:
	modulate = Color(_color, _color.a * (1.0 - progress()))
	super(delta)
