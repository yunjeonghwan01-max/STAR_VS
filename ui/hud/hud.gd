extends CanvasLayer

## 플레이어용 HUD 1단계 (디렉터 구상 2026-12-08, AI_comu/refs/HUD 구상.png).
## 위: 이름 + 체력 + 자세(체력 바로 아래 얇게), 가운데 육각형 시간.
## 아래: 사인 모양 궁극기 통(액체로 차오름 + 정확한 %) + 모드 (Plyin A/B, RAVIAX N/D/B — 지나간 페이즈는 타서 꺼짐).
## 왼쪽 Plyin / 오른쪽 RAVIAX를 거울처럼. 스킬 쿨타임과 RIT/ARC 자원은 그리지 않는다 (디렉터 결정).

const PLYIN_COLOR := Color(0.35, 0.78, 1.0)
const RAVIAX_COLOR := Color(1.0, 0.27, 0.2)
const PLATE := Color(0.04, 0.04, 0.09, 0.78)
const BAR_W := 500.0
const BAR_Y := 40.0
const BAR_H := 24.0

@export var player: PlayableFighter
@export var boss: PlayableFighter
## 라운드 시간(초). 0 이하 = 무한(∞ 표시, 디렉터 2026-12-08). 시간이 다 되면 게임을 멈춘다 [임시: 시간 초과 판정은 미정].
@export var round_time: float = 0.0

var _time_left: float
@onready var _canvas: Control = $Canvas
@onready var _signs: Array[TextureRect] = [$PlyinSign, $RaviaxSign]


func _enter_tree() -> void:
	Tuning.apply(self)


func _ready() -> void:
	_time_left = round_time if round_time > 0.0 else INF
	_canvas.draw.connect(_draw_hud)


func _process(delta: float) -> void:
	if _time_left > 0.0 and _time_left != INF:
		_time_left = maxf(_time_left - delta, 0.0)
		if _time_left == 0.0:
			get_tree().paused = true
	for i in 2:
		var fighter := player if i == 0 else boss
		var sign := _signs[i]
		var ratio := clampf(fighter.ult / fighter.ult_max, 0.0, 1.0)
		var mat := sign.material as ShaderMaterial
		mat.set_shader_parameter(&"fill", ratio)
		mat.set_shader_parameter(&"full_glow", 1.0 if ratio >= 1.0 else 0.0)
		# 구석(벽)에 몰린 캐릭터가 사인 뒤에 오면 가리지 않게 흐리게
		sign.modulate.a = 0.3 if _behind(sign, player) or _behind(sign, boss) else 1.0
	_canvas.queue_redraw()


func _behind(sign: Control, fighter: Fighter) -> bool:
	var feet := fighter.get_global_transform_with_canvas().origin
	return sign.get_rect().intersects(Rect2(feet.x - 40.0, feet.y - 170.0, 80.0, 170.0))


func _draw_hud() -> void:
	_draw_side(player, false, "PLYIN", PLYIN_COLOR, ["A", "B"], player.style)
	_draw_side(boss, true, "RAVIAX", RAVIAX_COLOR, ["N", "D", "B"], boss.get(&"phase"))
	# 가운데 시간: 꼭짓점이 위인 육각형
	var c := Vector2(640.0, 58.0)
	var hex := PackedVector2Array()
	for k in 7:
		hex.append(c + Vector2.from_angle(-PI / 2.0 + k * PI / 3.0) * 44.0)
	_canvas.draw_colored_polygon(hex, PLATE)
	_canvas.draw_polyline(hex, Color.WHITE, 3.0)
	if _time_left == INF:
		# ∞: 기본 글꼴에 글리프가 없을 수 있어 렘니스케이트를 직접 그린다
		var inf := PackedVector2Array()
		for k in 41:
			var t := k * TAU / 40.0
			var d := 1.0 + sin(t) * sin(t)
			inf.append(c + Vector2(cos(t), sin(t) * cos(t)) * 24.0 / d)
		_canvas.draw_polyline(inf, Color(0, 0, 0, 0.85), 9.0)
		_canvas.draw_polyline(inf, Color.WHITE, 4.0)
	else:
		_text(str(ceili(_time_left)), Vector2(c.x - 50.0, c.y + 14.0), 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 100.0)


## mirrored = 오른쪽(보스): 바는 바깥(화면 끝)에 붙어서 가운데 쪽부터 줄어든다.
func _draw_side(fighter: Fighter, mirrored: bool, title: String, color: Color, modes: Array, mode: int) -> void:
	var x0 := 1240.0 - BAR_W if mirrored else 40.0
	var hp := float(fighter.health.hp) / fighter.health.max_hp
	var posture := fighter.posture.posture / fighter.posture.max_posture
	# 이름 + 캐릭터 심볼 (Plyin 반짝이 별 4갈래 / RAVIAX 폭발 별 6갈래)
	var points := 6 if mirrored else 4
	var inner := 0.5 if mirrored else 0.3
	var name_x := x0 + BAR_W - 230.0 if mirrored else x0 + 30.0
	_text(title, Vector2(name_x, BAR_Y - 8.0), 26, color, HORIZONTAL_ALIGNMENT_RIGHT if mirrored else HORIZONTAL_ALIGNMENT_LEFT, 200.0)
	for s in [Vector2(x0 + (BAR_W - 14.0 if mirrored else 14.0), BAR_Y - 16.0), Vector2(x0 + (BAR_W - 260.0 if mirrored else 260.0), BAR_Y - 20.0), Vector2(x0 + (16.0 if mirrored else BAR_W - 16.0), BAR_Y - 14.0)]:
		_star(s, 9.0, points, inner, color)
	# 체력
	var plate := Rect2(x0, BAR_Y, BAR_W, BAR_H)
	_canvas.draw_rect(plate.grow(3.0), PLATE)
	var w := BAR_W * hp
	_canvas.draw_rect(Rect2(x0 + BAR_W - w if mirrored else x0, BAR_Y, w, BAR_H), color)
	_canvas.draw_rect(plate, color.lightened(0.4), false, 2.0)
	# 자세: 체력 아래 얇게, 바깥쪽을 조금 들여서. SBS(잠김) 동안엔 깜빡임
	var pw := BAR_W - 30.0
	var px := x0 if mirrored else x0 + 30.0
	var py := BAR_Y + BAR_H + 6.0
	_canvas.draw_rect(Rect2(px, py, pw, 8.0).grow(2.0), PLATE)
	var posture_color := Color(1.0, 0.85, 0.3) if not fighter.posture.locked or Time.get_ticks_msec() / 120 % 2 == 0 else Color.WHITE
	_canvas.draw_rect(Rect2(px + pw - pw * posture if mirrored else px, py, pw * posture, 8.0), posture_color)
	# 아래: % + 모드 (사인 옆, 가운데 쪽)
	var sign := _signs[1 if mirrored else 0]
	var ult := clampf(fighter.ult / fighter.ult_max, 0.0, 1.0)
	var align := HORIZONTAL_ALIGNMENT_RIGHT if mirrored else HORIZONTAL_ALIGNMENT_LEFT
	var tx := sign.position.x - 212.0 if mirrored else sign.get_rect().end.x + 12.0
	_text("%d%%" % floori(ult * 100.0), Vector2(tx, 668.0), 22, color.lightened(0.3) if ult < 1.0 else Color.WHITE, align, 200.0)
	var x := tx + 200.0 if mirrored else tx
	var order := range(modes.size())
	if mirrored:
		order.reverse()
	for k in order:
		var current: bool = k == mode
		var size := 40 if current else 22
		var c := color if current else (color.darkened(0.6) if mirrored and k < mode else Color(1, 1, 1, 0.35))
		var width := ThemeDB.fallback_font.get_string_size(modes[k], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		if mirrored:
			x -= width
		_text(modes[k], Vector2(x, 708.0), size, c)
		x += -10.0 if mirrored else width + 10.0


func _text(s: String, pos: Vector2, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var font := ThemeDB.fallback_font
	_canvas.draw_string_outline(font, pos, s, align, width, size, 6, Color(0, 0, 0, 0.85))
	_canvas.draw_string(font, pos, s, align, width, size, color)


func _star(center: Vector2, radius: float, points: int, inner: float, color: Color) -> void:
	var poly := PackedVector2Array()
	for k in points * 2:
		poly.append(center + Vector2.from_angle(-PI / 2.0 + k * PI / points) * (radius if k % 2 == 0 else radius * inner))
	_canvas.draw_colored_polygon(poly, color)
