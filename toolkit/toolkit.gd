extends CanvasLayer

## 개발 툴킷. 게임 일시정지와 상관없이 항상 동작한다.
##   F1 / 1   디버그 HUD
##   F2 / 2   Hitbox(빨강) · Hurtbox(초록) · Pushbox(노랑) 표시
##   F3 / 3   슬로모션
##   F4 / 4   프레임 진행 모드 (게임 정지)
##   F5       프레임 진행 모드에서 물리 틱 1회 진행
##   F6·F7·F9는 지금 AI 쪽(기본 보스, 역할을 바꾸면 플라인)에 듣는다.
##   F6       AI 테스트 행동 순환 (PASSIVE → REPEAT → APPROACH → GUARD → ARC → TRAINING: 첫 타 후 가드 → AI: 진짜 보스 AI, 보스 기본)
##   F7       보스에게 공격 1회 요청 (다음 물리 틱에 FREE일 때만 — 프레임 진행 모드면 F5로 진행)
##   F9       보스 O 슈퍼아머 순환 (없음 → P1 → P2 → P3)
##   F8       보스 AI 기분 강제 순환 (STALK → RAMPAGE 폭주 → GLOAT 여유 → STALK) — AI 모드일 때
##   8        두 Fighter의 궁극기 자원(ULT)을 가득 채움 (SG 시험용)
##   M        BGM 후보 곡 순환 (후보가 여러 개일 때, 재시작해도 유지)
##   V        비교: 기술 하나(compare_attack)의 LAB 몸 그림·이펙트·수치(compare_values)를 순환 (지금 것 → 후보들), 재시작하면 지금 것
##   7        템포 프리셋 순환 (파일값 → 묵직 → 아주 묵직) — 두 Fighter 모두, 재시작하면 파일값
##   0 / 패드 왼쪽 스틱 누르기   역할 바꾸기: 내가 보스를 조작하고 플라인은 AI (다시 누르면 원래대로, 재시작해도 유지)
##   5        재시작 / 패드 Minus 길게 누르기(restart_hold_time초)
##   Esc / 6 / 패드 Plus   일시정지

## 패드 Minus를 이 시간(초) 동안 눌러야 재시작. 중간에 떼면 취소.
@export var restart_hold_time: float = 1.0
## 슬로모션 배속.
@export var slow_motion_scale: float = 0.25
## 템포 프리셋: 이름과 (경직, 히트스톱, 기술 속도, 에어본 슬로모션) 배율 — Fighter.get_tempo() 순서. 0번 = 각 tuning 파일 값.
@export var tempo_preset_names: Array[String] = ["묵직", "아주 묵직"]
@export var tempo_presets: Array[Vector4] = [Vector4(1.3, 1.6, 1.15, 0.8), Vector4(1.5, 2.0, 1.3, 0.65)]
## 그림 비교 (V): 이 기술의 몸 그림(body_sheet)과 이펙트(자식 SheetVfx의 sheet)를 후보들과 바꿔 본다. 두 목록의 같은 번호가 한 후보.
## 비운 칸(null)이나 짧은 목록은 지금 것 그대로. 둘 다 비면 키가 꺼진다.
@export var compare_attack: StringName
@export var compare_sheets: Array[SheetClip]
@export var compare_effects: Array[SheetClip]
## 수치 후보: {"name": 화면에 뜰 이름, 기술의 속성 이름: 값, …}. 후보에 없는 속성은 파일값으로 돌아간다.
@export var compare_values: Array[Dictionary]
@export var hud_color: Color = Color.WHITE

var _frame_advance := false
var _step_pending := false
var _restart_hold_start := -1
var _restart_fired := false
var _tempo_index := 0
var _compare_index := 0
var _compare_original := {}  # Attack·SheetVfx → 원래 그림, [Attack, "values"] → 원래 수치
var _tempo_saved := {}  # Fighter → 파일값 (처음 바꿀 때 저장)

@onready var debug_hud: Control = $DebugHud
@onready var compare_label: Label = $CompareLabel


func _enter_tree() -> void:
	Tuning.apply(self)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# 모든 게임 노드보다 늦게 물리 처리해야, 틱 1회 진행 뒤 같은 틱 안에서 다시 멈출 수 있다.
	process_physics_priority = 1000
	# 재시작으로 툴킷이 새로 생기면 정지·슬로모션 상태도 처음으로.
	get_tree().paused = false
	Engine.time_scale = 1.0
	debug_hud.modulate = hud_color
	debug_hud.visible = false  # 기본 꺼짐 (시연). tool_toggle_hud로 켬


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("tool_toggle_hud"):
		debug_hud.visible = not debug_hud.visible
	elif event.is_action_pressed("tool_toggle_hitboxes"):
		_toggle_collision_shapes()
	elif event.is_action_pressed("tool_slow_motion"):
		Engine.time_scale = 1.0 if Engine.time_scale != 1.0 else slow_motion_scale
	elif event.is_action_pressed("tool_frame_advance"):
		_frame_advance = not _frame_advance
		get_tree().paused = _frame_advance
	elif event.is_action_pressed("tool_step"):
		if _frame_advance:
			get_tree().paused = false
			_step_pending = true
	elif event.is_action_pressed("tool_boss_mode"):
		get_tree().call_group(&"test_behavior", &"cycle_mode")
	elif event.is_action_pressed("tool_boss_attack"):
		get_tree().call_group(&"test_behavior", &"request_attack")
	elif event.is_action_pressed("tool_boss_armor"):
		get_tree().call_group(&"test_behavior", &"cycle_armor")
	elif event.is_action_pressed("tool_fill_ult"):
		get_tree().call_group(&"fighters", &"fill_ult")
	elif event.is_action_pressed("tool_ai_mood"):
		get_tree().call_group(&"boss_ai", &"cycle_mood")
	elif event.is_action_pressed("tool_bgm_next"):
		get_tree().call_group(&"bgm", &"next_track")
	elif event.is_action_pressed("tool_compare_body"):
		cycle_body()
	elif event.is_action_pressed("tool_tempo_preset"):
		cycle_tempo()
	elif event.is_action_pressed("tool_swap_control"):
		PlayableFighter.toggle_swap(get_tree())
	elif event.is_action_pressed("tool_restart"):
		get_tree().reload_current_scene()
	elif event.is_action_pressed("tool_pause") and not _frame_advance:
		get_tree().paused = not get_tree().paused


func cycle_tempo() -> void:
	_tempo_index = (_tempo_index + 1) % (tempo_presets.size() + 1)
	for fighter: Fighter in get_tree().get_nodes_in_group(&"fighters"):
		if not _tempo_saved.has(fighter):
			_tempo_saved[fighter] = fighter.get_tempo()
		fighter.set_tempo(_tempo_saved[fighter] if _tempo_index == 0 else tempo_presets[_tempo_index - 1])
		var t := fighter.get_tempo()
		print("[Toolkit] 템포: %s — %s 경직 ×%.2f, 히트스톱 ×%.2f, 기술 속도 ×%.2f, 에어본 ×%.2f" % [tempo_label(), fighter.name, t.x, t.y, t.z, t.w])


## 비교할 그림·수치를 다음 후보로. 기술을 쓰는 중이면 그 순간부터 바뀐다.
func cycle_body() -> void:
	var count := compare_count()
	if count == 0:
		return
	_compare_index = (_compare_index + 1) % (count + 1)
	for fighter: Fighter in get_tree().get_nodes_in_group(&"fighters"):
		var attack := fighter.get_node_or_null("Combat/" + compare_attack) as Attack
		if attack == null:
			continue
		var body := _candidate(compare_sheets, attack, attack.body_sheet)
		if body != attack.body_sheet:
			attack.body_sheet = body
		for fx in attack.get_children().filter(func(node: Node) -> bool: return node is SheetVfx):
			var effect := _candidate(compare_effects, fx, fx.sheet)
			if effect != fx.sheet:
				fx.swap(effect)
		compare_label.text = "%s %s  %s" % [compare_attack, "ABCDEFGH"[_compare_index], _apply_values(attack)]
		compare_label.visible = true


func compare_count() -> int:
	return maxi(maxi(compare_sheets.size(), compare_effects.size()), compare_values.size())


## 지금 번호의 수치 후보를 기술에 넣고 그 이름을 돌려준다. 다음에 쏠 때부터 바뀐다.
func _apply_values(attack: Attack) -> String:
	var saved: Dictionary = _compare_original.get_or_add([attack, "values"], {})
	for key in saved:
		attack.set(key, saved[key])
	if compare_values.is_empty() or _compare_index > compare_values.size():
		return ""
	if _compare_index == 0:
		return "파일값"
	var values := compare_values[_compare_index - 1]
	for key in values:
		if key != "name":
			saved.get_or_add(key, attack.get(key))
			attack.set(key, values[key])
	return values.get("name", "")


## 지금 번호의 후보. 없으면 owner의 원래 그림 (처음 볼 때 current로 기억한다).
func _candidate(list: Array[SheetClip], owner_node: Node, current: SheetClip) -> SheetClip:
	if not _compare_original.has(owner_node):
		_compare_original[owner_node] = current
	var chosen: SheetClip = list[_compare_index - 1] if _compare_index > 0 and _compare_index <= list.size() else null
	return chosen if chosen else _compare_original[owner_node]


## HUD·출력용 이름.
func tempo_label() -> String:
	return "파일값" if _tempo_index == 0 else tempo_preset_names[_tempo_index - 1]


func _process(_delta: float) -> void:
	# 실제 시간으로 잰다 (슬로모션·정지 중에도 1초는 1초).
	if Input.is_action_pressed("tool_restart_hold"):
		if _restart_hold_start < 0:
			_restart_hold_start = Time.get_ticks_msec()
		elif not _restart_fired and Time.get_ticks_msec() - _restart_hold_start >= restart_hold_time * 1000.0:
			_restart_fired = true
			get_tree().reload_current_scene()
	else:
		_restart_hold_start = -1
		_restart_fired = false


func _physics_process(_delta: float) -> void:
	if _step_pending:
		_step_pending = false
		get_tree().paused = true


func is_frame_advance() -> bool:
	return _frame_advance


func _toggle_collision_shapes() -> void:
	var tree := get_tree()
	tree.debug_collisions_hint = not tree.debug_collisions_hint
	for shape in tree.root.find_children("*", "CollisionShape2D", true, false):
		shape.queue_redraw()
