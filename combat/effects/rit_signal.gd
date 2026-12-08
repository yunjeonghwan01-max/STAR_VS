extends Vfx

## RIT 신호: 신호가 켜진 동안(Fighter.rit_signal > 0) 몸 중심에 붙어 있는 프리즘 마름모 sparkle.
## 켜지는 순간 크게 터졌다 줄어들고, 창 내내 맥동·회전, 꺼지면 짧게 사라진다. 모든 것 위에 그린다 (ARC 어둠 포함).
## 시간은 _process — 히트스톱 중에도 반짝인다. Fighter가 자식으로 붙인다 (_tick_rit_signal).

const Z := 103

## 중심 sparkle 크기 (끝점까지 px).
@export var size: float = 64.0
## 켜지는 순간 크기 배율 (→ 1로 줄어듦) / 줄어드는 시간 (초).
@export var pop_scale: float = 2.4
@export var poptime: float = 0.12
## 둘레를 도는 작은 sparkle 개수 / 궤도 반경 (px).
@export var orbit_count: int = 6
@export var orbit_radius: float = 70.0
## 꺼진 뒤 사라지는 시간 (초).
@export var fadetime: float = 0.12

var _fade := -1.0


func _ready() -> void:
	duration = 0.0  # 신호가 꺼질 때까지 (Vfx 루프) — 꺼지면 스스로 사라짐
	super()
	z_index = Z
	z_as_relative = false


func _process(delta: float) -> void:
	if _fade < 0.0 and (not is_instance_valid(fighter) or fighter.rit_signal <= 0):
		_fade = 0.0
	if _fade >= 0.0:
		_fade += delta
		if _fade >= fadetime:
			queue_free()
			return
	super(delta)


func _draw() -> void:
	var alpha := 1.0 if _fade < 0.0 else 1.0 - _fade / fadetime
	var pop := lerpf(pop_scale, 1.0, clampf(time / poptime, 0.0, 1.0))
	var pulse := 1.0 + 0.12 * sin(time * 40.0)
	var s := size * pop * pulse
	var spin := time * 3.0
	# 프리즘 층: 색마다 조금씩 크고 기울어진 마름모 — 무지개 테두리처럼 갈라진다
	var layers := 6
	for i in range(layers - 1, -1, -1):
		var hue := fmod(float(i) / layers + time * 1.5, 1.0)
		draw_sparkle(Vector2.ZERO, s * (1.0 + 0.09 * (i + 1)), 0.28, spin * 0.15 + 0.05 * (i - layers / 2.0), Color.from_hsv(hue, 0.85, 1.0, alpha * 0.9))
	# 흰 중심 + 45° 돌린 작은 보조 sparkle
	draw_sparkle(Vector2.ZERO, s, 0.22, 0.0, Color(1, 1, 1, alpha))
	draw_sparkle(Vector2.ZERO, s * 0.45, 0.3, PI / 4.0, Color(1, 1, 0.85, alpha))
	# 둘레를 도는 작은 프리즘 sparkle (깜빡이며 크기 변화)
	for i in orbit_count:
		var angle := TAU * i / orbit_count + spin
		var twinkle := 0.5 + 0.5 * sin(time * 30.0 + i * 1.7)
		var at := Vector2.from_angle(angle) * orbit_radius * pop
		var hue := fmod(float(i) / orbit_count + time, 1.0)
		draw_sparkle(at, 18.0 * (0.6 + 0.6 * twinkle), 0.25, 0.0, Color.from_hsv(hue, 0.7, 1.0, alpha))
		draw_sparkle(at, 8.0 * (0.6 + 0.6 * twinkle), 0.25, 0.0, Color(1, 1, 1, alpha))

