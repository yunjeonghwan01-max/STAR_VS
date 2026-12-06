extends Node2D

## 콤보 중 ARC 캔슬 연출: 온 맵이 어두워지고 시전자 주위만 프리즘 빛이 번쩍. 시전자 자식으로 붙어 duration 뒤 사라진다.
## 어둠은 z_index DARK_Z(전역)로 그려지고, 그동안 시전자만 그 위(CASTER_Z)로 올라온다 — 상대·월드·투사체는 어둠 아래.
## HUD(CanvasLayer)는 영향 없음. 시간은 _process — 파이터가 멈춘(히트스톱) 동안에도 돈다.

const DARK_Z := 100
const CASTER_Z := 101
const LIGHT_Z := 102

## 지속 (초). Fighter가 arc_cancel_freeze에 맞춰 넣는다.
@export var duration: float = 0.17
## 어둠 진하기 (0~1).
@export var darkness: float = 0.75
## 프리즘 빛 반경 (px).
@export var radius: float = 90.0

var _time := 0.0
var _caster: Node2D
var _caster_z := 0
var _dark: ColorRect


func _ready() -> void:
	_caster = get_parent() as Node2D
	_caster_z = _caster.z_index
	_caster.z_index = CASTER_Z
	_caster.z_as_relative = false
	_dark = ColorRect.new()
	_dark.color = Color(0, 0, 0, 0)
	_dark.position = Vector2(-6000, -6000)  # 화면 어디든 덮을 만큼 크게 (시전자 기준)
	_dark.size = Vector2(12000, 12000)
	_dark.z_index = DARK_Z
	_dark.z_as_relative = false
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dark)
	z_index = LIGHT_Z
	z_as_relative = false


func _exit_tree() -> void:
	if is_instance_valid(_caster):
		_caster.z_index = _caster_z
		_caster.z_as_relative = true


func _process(delta: float) -> void:
	_time += delta
	if _time >= duration:
		queue_free()
		return
	var t := _time / duration
	# 어둠: 순간 확 → 끝 30%에서 걷힘
	_dark.color.a = darkness * clampf((1.0 - t) / 0.3, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var t := _time / duration
	var flash := 1.0 - t  # 처음 가장 밝고 점점 사그라듦
	var r := radius * (0.6 + 0.6 * t)  # 바깥으로 퍼짐
	var spin := _time * 6.0
	# 무지개 고리
	var segments := 36
	for i in segments:
		var a0 := TAU * i / segments + spin
		var color := Color.from_hsv(float(i) / segments, 0.7, 1.0, flash)
		draw_arc(Vector2.ZERO, r, a0, a0 + TAU / segments + 0.02, 3, color, 6.0)
	# 프리즘 광선 (색마다 다른 각도로 뻗는 빛줄기)
	var rays := 12
	for i in rays:
		var angle := TAU * i / rays - spin * 0.5
		var color := Color.from_hsv(float(i) / rays, 0.6, 1.0, flash)
		var length := r * (1.6 if i % 2 == 0 else 1.15)
		draw_line(Vector2.from_angle(angle) * r * 0.3, Vector2.from_angle(angle) * length, color, 3.0 if i % 2 == 0 else 2.0)
	# 중심 흰 번쩍
	draw_circle(Vector2.ZERO, r * 0.35 * flash, Color(1, 1, 1, 0.8 * flash))
