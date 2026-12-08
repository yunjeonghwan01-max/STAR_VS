class_name Vfx
extends Node2D

## 모든 이펙트의 공통 바탕 (STEP 7A). 그림만, 판정 없음.
##   재생: duration초 한 번 재생하고 스스로 사라짐 (one-shot) / duration = 0이면 계속 돎 (loop — 끄려면 visible·queue_free).
##   위치: play(follow = false) → 레벨 Effects 컨테이너, 그 자리에 고정 / follow = true → from의 자식으로 붙어 따라감.
##   크기·회전·좌우: Node2D의 scale·rotation 그대로 (좌우 = scale.x = facing).
##   레이어: back = true면 몸 뒤(z -1), 아니면 몸 앞(z 10). 배경은 World(z -10)라 뒤 레이어도 배경 위에 보인다.
##   히트스톱: freeze_in_hitstop = true면 붙은 파이터가 히트스톱인 동안 시간이 멈춘다 (베기 잔상이 타격 순간에 걸림).
##             false면 히트스톱에도 계속 움직인다 (피격 스파크가 정지 화면 위로 터짐).
## 루프 이펙트가 다시 보이게 되면 시간이 처음부터 다시 흐른다 (StartupVisual처럼 켜고 끄는 노드).
## 일시정지(툴킷)에선 멈추고, 슬로모(time_scale)엔 같이 느려진다.
## 그리는 도구(draw_sparkle 등)와 두 캐릭터의 색(palette)도 여기 — Plyin = 프리즘 스파클, 보스 = 💥 버스트 (combat_grammar.md 3).

enum Look { PRISM, FLAME }

## 재생 시간 (초). 0 = 루프.
@export var duration: float = 0.3
@export var freeze_in_hitstop: bool = false
@export var back: bool = false

## 지난 시간 (초, 히트스톱 정지 반영). 수명은 이걸로 센다.
var age := 0.0
## 깜빡임·회전용 시간 (히트스톱 정지는 반영, _holding은 무시 — 멈춰 있는 동안에도 반짝임은 돈다).
var time := 0.0
## 히트스톱 기준 파이터 (play가 정함 — from이 파이터면 그것, 아니면 from의 owner).
var fighter: Fighter


## scene을 at(전역 위치)에 재생한다. follow면 from의 자식으로(따라감), 아니면 레벨 Effects 컨테이너에(고정).
static func play(scene: PackedScene, at: Vector2, from: Node, follow := false) -> Vfx:
	return attach(scene.instantiate() as Vfx, at, from, follow)


## 이미 만든 fx를 play처럼 붙인다 (씬 없이 코드로 만드는 이펙트 — Afterimage).
static func attach(fx: Vfx, at: Vector2, from: Node, follow := false) -> Vfx:
	fx.fighter = from as Fighter if from is Fighter else from.owner as Fighter
	var parent := from
	if not follow:
		parent = from.get_tree().get_first_node_in_group(&"effect_container")
		# shortcut: 컨테이너가 없는 테스트 레벨에선 부른 노드의 부모에 붙인다. 레벨은 항상 Effects를 둔다 (structure.md)
		if parent == null:
			parent = from.get_parent()
	parent.add_child(fx)
	fx.global_position = at
	return fx


func _ready() -> void:
	z_index = -1 if back else 10
	if fighter == null:
		fighter = owner as Fighter if owner is Fighter else get_parent() as Fighter
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			age = 0.0
			time = 0.0)


func _process(delta: float) -> void:
	if not visible:
		return
	if not (freeze_in_hitstop and is_instance_valid(fighter) and fighter.hitstop > 0):
		time += delta
		if not _holding():
			age += delta
	if duration > 0.0 and age >= duration:
		queue_free()
		return
	queue_redraw()


## 0 → 1 진행도 (루프면 0).
func progress() -> float:
	return clampf(age / duration, 0.0, 1.0) if duration > 0.0 else 0.0


## true를 돌려주는 동안 시간이 멈춘다 (하위 클래스: 판정이 켜진 동안 가장 밝은 순간 유지 등).
func _holding() -> bool:
	return false


## 두 캐릭터의 색: [테두리(흰 배경 위에서도 보이게), 몸통, 심, 강조]. heat = 보스 페이즈(0~2) — 높을수록 하얗게 달아오름.
static func palette(look: Look, heat := 0) -> Array[Color]:
	if look == Look.PRISM:
		return [Color(0.06, 0.1, 0.35), Color(0.3, 0.78, 1.0), Color(1, 1, 1), Color(0.75, 0.55, 1.0)]
	var h := clampf(heat / 2.0, 0.0, 1.0)
	return [Color(0.25, 0.02, 0.0).lerp(Color(0.12, 0.0, 0.02), h), Color(1.0, 0.3, 0.05).lerp(Color(0.85, 0.05, 0.1), h),
			Color(1.0, 0.85, 0.35).lerp(Color(1.0, 0.97, 0.85), h), Color(1.0, 0.55, 0.1)]


## 프리즘 색 (h = 0~1 무지개 위치).
static func prism(h: float, alpha := 1.0) -> Color:
	return Color.from_hsv(fposmod(h, 1.0), 0.75, 1.0, alpha)


## 마름모 기반 4갈래 스파클: 상하좌우 뾰족한 끝 + 오목한 허리 (thin = 허리 / 끝 비율).
func draw_sparkle(center: Vector2, tip: float, thin: float, rot: float, color: Color) -> void:
	if tip < 0.5 or color.a <= 0.0:
		return
	var points := PackedVector2Array()
	for k in 8:
		var r := tip if k % 2 == 0 else tip * thin
		points.append(center + Vector2.from_angle(rot - PI / 2.0 + k * PI / 4.0) * r)
	draw_colored_polygon(points, color)


## 💥 버스트 별: spikes개 뾰족한 끝, 끝 길이가 seed로 들쭉날쭉.
func draw_burst(center: Vector2, outer: float, inner: float, spikes: int, rot: float, color: Color, seed := 0) -> void:
	if outer < 0.5 or color.a <= 0.0:
		return
	var points := PackedVector2Array()
	for k in spikes * 2:
		var r := inner
		if k % 2 == 0:
			r = outer * (0.7 + 0.3 * _hash(seed * 31 + k))
		points.append(center + Vector2.from_angle(rot + k * PI / spikes) * r)
	draw_colored_polygon(points, color)


## 원호 띠 (초승달 베기): a_from → a_to 구간, 두께가 width_from → width_to로 변함. 바깥 가장자리가 radius.
func draw_crescent(center: Vector2, radius: float, a_from: float, a_to: float, width_from: float, width_to: float, color: Color) -> void:
	if absf(a_to - a_from) < 0.01:
		return
	var steps := 14
	var prev_out := Vector2.ZERO
	var prev_in := Vector2.ZERO
	for i in steps + 1:
		var t := float(i) / steps
		var dir := Vector2.from_angle(lerpf(a_from, a_to, t))
		var out := center + dir * radius
		var inn := center + dir * maxf(radius - maxf(lerpf(width_from, width_to, t), 0.6), 0.0)
		if i > 0:
			draw_colored_polygon(PackedVector2Array([prev_out, out, inn, prev_in]), color)
		prev_out = out
		prev_in = inn


## 끝이 가늘어지는 줄 (찌르기·궤적): points를 따라 두께 width_from → width_to.
## 마디마다 사각형 하나씩 — 제자리에 겹친 점·급하게 꺾인 궤적에서도 다각형이 깨지지 않게.
func draw_taper(points: PackedVector2Array, width_from: float, width_to: float, color: Color) -> void:
	var last := points.size() - 1
	for i in last:
		var a := points[i]
		var b := points[i + 1]
		if a.distance_squared_to(b) < 0.25:
			continue
		var normal := (b - a).orthogonal().normalized()
		var wa := maxf(lerpf(width_from, width_to, float(i) / last), 0.6) * 0.5
		var wb := maxf(lerpf(width_from, width_to, float(i + 1) / last), 0.6) * 0.5
		draw_colored_polygon(PackedVector2Array([a + normal * wa, b + normal * wb, b - normal * wb, a - normal * wa]), color)


## 0~1 고정 난수 (같은 n이면 같은 값 — 매 프레임 흔들리지 않게).
static func _hash(n: int) -> float:
	return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)
