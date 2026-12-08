extends Vfx

## 상태 표시 (STEP 7A): 파이터의 자식으로 두면 그 상태인 동안만 스스로 켜진다. 몸 중심(Hurtbox)에 그린다.
##   ARC   - 받아냄 가능 구간 = 몸을 감싸는 굵은 고리가 돎 / 자세 잡는 중 = 가는 고리가 조여 옴 (헛침 후딜엔 없음 — 회색 틴트)
##   SBS   - 격파 순간 파편이 튀고, SBS 남은 시간만큼 줄어드는 고리 (다 줄면 풀림)
##   ARMOR - 슈퍼아머가 켜진 동안(기술의 선딜+판정) 몸 둘레에 주황 테두리가 일렁임
## look = 그 파이터의 문법 색 (ARC 고리). SBS·ARMOR는 두 캐릭터 같은 색 — 상태 자체를 읽게.

enum Kind { ARC, SBS, ARMOR }

const SBS_COLOR := Color(0.95, 0.25, 0.85)
const ARMOR_COLOR := Color(1.0, 0.6, 0.1)

@export var kind: Kind = Kind.ARC
@export var look: Look = Look.PRISM


func _ready() -> void:
	duration = 0.0
	super()
	visible = false


func _process(delta: float) -> void:
	visible = is_instance_valid(fighter) and _on()
	super(delta)


func _on() -> bool:
	match kind:
		Kind.ARC:
			return fighter.state == Fighter.State.ARC and fighter.arc_frame <= fighter.arc_startup + fighter.arc_window
		Kind.SBS:
			return fighter.state == Fighter.State.SBS
		_:
			return fighter.attack != null and fighter.attack.current_armor() > 0


func _draw() -> void:
	var center := to_local(fighter.body_center())
	var body := fighter.hurtbox.get_node(^"CollisionShape2D").shape.get_rect().size as Vector2
	var r := body.y * 0.6
	match kind:
		Kind.ARC:
			var c := palette(look)
			if fighter.is_arc_active():
				var pulse := 1.0 + 0.06 * sin(time * 30.0)
				draw_arc(center, r * pulse, 0.0, TAU, 40, c[0], 10.0)
				draw_arc(center, r * pulse, 0.0, TAU, 40, c[1], 6.0)
				for i in 4:
					var at := center + Vector2.from_angle(time * 5.0 + i * PI / 2.0) * r * pulse
					if look == Look.PRISM:
						draw_sparkle(at, 13.0, 0.3, 0.0, c[0])
						draw_sparkle(at, 10.0, 0.3, 0.0, prism(i * 0.25 + time))
					else:
						draw_burst(at, 13.0, 6.0, 6, time * 4.0, c[0], i)
						draw_burst(at, 10.0, 5.0, 6, time * 4.0, c[2], i)
			else:
				var p := float(fighter.arc_frame) / maxf(fighter.arc_startup, 1)
				draw_arc(center, r * (1.8 - 0.8 * p), 0.0, TAU, 40, Color(c[1], 0.4 + 0.5 * p), 2.0)
		Kind.SBS:
			var left := float(fighter.sbs_left) / maxf(fighter.sbs_frames, 1)
			draw_arc(center, r, 0.0, TAU, 40, Color(0.1, 0.0, 0.1, 0.35), 8.0)
			draw_arc(center, r, -PI / 2.0, -PI / 2.0 + TAU * left, 40, Color(0.15, 0.0, 0.15), 9.0)
			draw_arc(center, r, -PI / 2.0, -PI / 2.0 + TAU * left, 40, SBS_COLOR, 5.0)
			var burst := clampf(age / 0.35, 0.0, 1.0)
			if burst < 1.0:
				for i in 10:
					var dir := Vector2.from_angle(TAU * i / 10.0 + 0.3)
					var at := center + dir * r * (0.5 + 1.3 * burst)
					var shard := PackedVector2Array([at + dir * 16.0, at + dir.orthogonal() * 6.0, at - dir * 8.0, at - dir.orthogonal() * 6.0])
					draw_colored_polygon(shard, Color(SBS_COLOR, 1.0 - burst))
				draw_arc(center, r * (0.6 + 1.2 * burst), 0.0, TAU, 40, Color(1, 1, 1, 1.0 - burst), 6.0 * (1.0 - burst) + 1.0)
		Kind.ARMOR:
			var rect := Rect2(center - body * 0.5, body).grow(6.0 + 3.0 * sin(time * 25.0))
			draw_rect(rect, Color(0.3, 0.08, 0.0, 0.8), false, 7.0)
			draw_rect(rect, Color(ARMOR_COLOR, 0.75 + 0.25 * sin(time * 40.0)), false, 4.0)
