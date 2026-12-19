class_name SheetVfx
extends Vfx

## LAB 채택본 시트 이펙트 (공용 — 기술·캐릭터 이름을 넣지 않는다). 색·그림은 LAB, 길이는 게임이 정한다.
## 기술에 붙임: Attack의 자식 + sheet에 단계 연결 → 세 단계를 혼자 다 그리고, 기술이 멈추면 같이 멈추고 끊기면 바로 꺼진다.
##   씬에서 준 position은 앞 = +x 기준. follow_point가 있으면 기술 몸 그림(body_sheet)의 그 자리(예: muzzle)를 따라간다.
##   (Attack이 판정 구간에만 켜는 Visual·StartupVisual 이름은 쓰지 않는다.)
## 단독: sheet에 단계 연결 없음 → Vfx 시계로. duration = 0 반복, 그 외에는 시트 길이만큼 한 번 (값은 무시).

@export var sheet: SheetClip
@export var follow_point: StringName

## 지금 보이는 시트 프레임. 안 보이면 -1.
var frame := -1
var _attack: Attack
var _sprites: Array[Sprite2D] = []
var _base: Vector2
var _size: Vector2


func _ready() -> void:
	super()
	_base = position
	_size = scale.abs()
	_attack = get_parent() as Attack if sheet and sheet.is_phased() else null
	var problem := sheet.problem() if sheet else "sheet가 비어 있음"
	if problem == "" and sheet.is_phased() and _attack == null:
		problem = "단계 연결은 Attack의 자식일 때만 됨"
	if problem != "":
		push_error("[SheetVfx] %s: %s" % [get_path(), problem])
		visible = false
		set_process(false)
		return
	for i in sheet.layer_count():
		var sprite := Sprite2D.new()
		if sheet.is_additive(i):
			var add := CanvasItemMaterial.new()
			add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			sprite.material = add
		add_child(sprite)
		_sprites.append(sprite)
	if _attack:
		duration = 0.0
		_follow_attack()
	else:
		if duration > 0.0:
			duration = float(sheet.effect.frames) / float(sheet.effect.fps)
		_show(0)


func _process(delta: float) -> void:
	if _attack:
		_follow_attack()
		return
	super(delta)
	if visible and not is_queued_for_deletion():
		_show(int(age * float(sheet.effect.fps)) % int(sheet.effect.frames))


func _follow_attack() -> void:
	var next := sheet.frame_of(_attack)
	visible = next >= 0
	if next < 0:
		frame = -1
		return
	var at := _base
	if follow_point and _attack.body_sheet:
		var point: Variant = _attack.body_sheet.point(follow_point, _attack.body_sheet.frame_of(_attack, true))
		if point != null:
			at += point
	var facing := _attack.hitbox.facing
	position = Vector2(at.x * facing, at.y)
	scale = Vector2(_size.x * facing, _size.y)
	_show(next)


func _show(next: int) -> void:
	if next == frame:
		return
	frame = next
	for i in _sprites.size():
		sheet.apply(_sprites[i], i, next)
