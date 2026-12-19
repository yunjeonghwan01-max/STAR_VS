class_name SheetVfx
extends Vfx

## LAB 채택본 시트 이펙트 (공용 — 기술·캐릭터 이름을 넣지 않는다). 색·그림은 LAB, 길이는 게임이 정한다.
## 기술에 붙임: Attack의 자식 + sheet에 단계 연결 → 세 단계를 혼자 다 그리고, 기술이 멈추면 같이 멈추고 끊기면 바로 꺼진다.
##   씬에서 준 position은 앞 = +x 기준. follow_point가 있으면 기술 몸 그림(body_sheet)의 그 자리(예: muzzle)를 따라간다.
##   (Attack이 판정 구간에만 켜는 Visual·StartupVisual 이름은 쓰지 않는다.)
## 단독: sheet에 단계 연결 없음 → Vfx 시계로. duration = 0 반복, 그 외에는 시트 길이만큼 한 번 (값은 무시).

@export var sheet: SheetClip
@export var follow_point: StringName
## 그림이 판정보다 짧을 때 먼 쪽만 늘린다 (광선): 시트 칸의 이 x(px)부터 칸 끝까지를 기술 원점에서 앞으로 reach(px)까지 펼친다. 0 = 안 늘림.
@export var stretch_from: int = 0
@export var reach: float = 0.0

## 지금 보이는 시트 프레임. 안 보이면 -1.
var frame := -1
var _attack: Attack
var _sprites: Array[Sprite2D] = []
var _far: Array[Sprite2D] = []  # 늘린 먼 쪽 (레이어마다 하나, stretch_from이 있을 때만)
var _base: Vector2
var _size: Vector2


func _ready() -> void:
	super()
	_base = position
	_size = scale.abs()
	_open()


## 다른 시트로 바꿔 끼운다 (툴킷 비교). 자리·크기·늘리기 설정은 그대로.
func swap(next: SheetClip) -> void:
	for sprite: Sprite2D in _sprites + _far:
		sprite.free()
	_sprites.clear()
	_far.clear()
	frame = -1
	sheet = next
	set_process(true)
	_open()


func _open() -> void:
	_attack = get_parent() as Attack if sheet and sheet.is_phased() else null
	var problem := sheet.problem() if sheet else "sheet가 비어 있음"
	if problem == "" and sheet.is_phased() and _attack == null:
		problem = "단계 연결은 Attack의 자식일 때만 됨"
	if problem == "" and stretch_from > 0 and (_attack == null or sheet.effect.get("faces", "right") == "left" or stretch_from >= int(sheet.effect.cell[0])):
		problem = "stretch_from은 기술에 붙은 오른쪽 보는 시트에서 칸 안쪽만 됨"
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
		if stretch_from > 0:
			var far := sprite.duplicate() as Sprite2D
			add_child(far)
			_far.append(far)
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
	_stretch((reach - at.x) / _size.x)


func _show(next: int) -> void:
	if next == frame:
		return
	frame = next
	for i in _sprites.size():
		sheet.apply(_sprites[i], i, next)


## 먼 쪽 조각을 앞으로 end(시트 px, pivot 기준)까지 편다. 발사점이 움직여도 끝은 판정 끝에 남는다.
func _stretch(end: float) -> void:
	for i in _far.size():
		var near := _sprites[i]
		var far := _far[i]
		var cell := Rect2(near.region_rect.position, Vector2(sheet.effect.cell[0], sheet.effect.cell[1]))
		sheet.apply(far, i, frame)
		near.region_rect = Rect2(cell.position, Vector2(stretch_from, cell.size.y))
		far.region_rect = Rect2(cell.position + Vector2(stretch_from, 0), Vector2(cell.size.x - stretch_from, cell.size.y))
		var from := sheet.offset.x + stretch_from - float(sheet.effect.pivot[0])
		far.offset.x = 0.0
		far.position.x = from
		far.scale.x = maxf((end - from) / far.region_rect.size.x, 0.0)
