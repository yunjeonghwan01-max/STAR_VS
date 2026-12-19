class_name SheetClip
extends Resource

## LAB 채택본(release.json + 시트)을 공격 단계에 붙이는 연결표. 몸(Attack.body_sheet)과 이펙트(SheetVfx)가 같이 쓴다.
## 재생하지 않고 계산한다: 보여줄 프레임 = 함수(공격 단계, 단계 안에서 지난 프레임). 그래서 히트스톱·템포·중단과 어긋나지 않는다.
##
## 단계마다 "구간:방식"을 순서대로 적는다 (구간 이름은 release.json의 segments). 예: BZ active = ["open:once", "emit:loop", "shrink:end"]
##   fit   단계 길이에 맞춰 늘이거나 줄임 (그 단계에 하나만)
##   once  제 속도로 한 번
##   loop  제 속도로 반복 (end가 시작될 때까지)
##   end   단계가 끝나는 순간에 마지막 장이 오게
## 좌표는 채택본의 pivot이 원점, 앞(바라보는 쪽)이 +x.

const MODES: Array[String] = ["fit", "once", "loop", "end"]

## LAB 채택본의 release.json. 시트는 같은 폴더 기준 경로로 읽는다.
@export var release: JSON:
	set(value):
		release = value
		_opened = false
@export var startup: PackedStringArray
@export var active: PackedStringArray
@export var recovery: PackedStringArray
## pivot을 이만큼 옮겨 그린다 (px, 앞 = +x).
@export var offset: Vector2 = Vector2.ZERO

var effect := {}
var _pages: Array = []  # [레이어][장] = Texture2D
var _segments := {}  # 이름 → Vector2i(시작, 길이)
var _opened := false
var _problem := ""


## 쓸 수 없는 이유. 문제 없으면 "".
func problem() -> String:
	if not _opened:
		_opened = true
		_problem = _open()
	return _problem


func is_phased() -> bool:
	return not (startup.is_empty() and active.is_empty() and recovery.is_empty())


func layer_count() -> int:
	return _pages.size()


func is_additive(layer: int) -> bool:
	return effect.layers[layer].get("blend", effect.get("blend", "normal")) == "add"


## 공격의 지금 순간에 보여줄 프레임. 없으면 -1. hold = 그림이 먼저 끝나면 마지막 장 유지 (몸) / 아니면 사라짐 (이펙트).
func frame_of(attack: Attack, hold := false) -> int:
	return frame_at(attack.phase, attack.phase_frame(), attack.phase_length(), hold)


func frame_at(phase: Attack.Phase, elapsed: int, length: int, hold := false) -> int:
	if problem() != "":
		return -1
	var parts := _parts(phase)
	if parts.is_empty() or length <= 0:
		return -1
	elapsed = clampi(elapsed, 0, length - 1)
	var fps := int(effect.fps)
	var last: Vector2i = _segments[parts[-1][0]]
	var has_end: bool = parts[-1][1] == "end"
	if has_end:
		var into := elapsed - (length - ceili(last.y * 60.0 / fps))
		if into >= 0:
			return last.x + mini(into * fps / 60, last.y - 1)
	var at := elapsed * fps / 60
	var shown := -1
	for part: PackedStringArray in parts:
		var segment: Vector2i = _segments[part[0]]
		match part[1]:
			"fit":
				return segment.x + elapsed * segment.y / length
			"loop":
				return segment.x + at % segment.y
			"once":
				if at < segment.y:
					return segment.x + at
				at -= segment.y
				shown = segment.x + segment.y - 1
	return shown if hold or has_end else -1  # end를 기다리는 틈은 앞 그림을 유지


## 이 프레임에 보여줄 발사점 같은 자리 (release의 points, 앞 = +x). 없으면 null.
func point(name: StringName, frame: int) -> Variant:
	var list: Array = effect.get("points", {}).get(String(name), [])
	if frame < 0 or frame >= list.size() or not list[frame] is Array:
		return null
	var forward := float(list[frame][0]) - float(effect.pivot[0])
	return Vector2(-forward if _faces_left() else forward, float(list[frame][1]) - float(effect.pivot[1])) + offset


## sprite가 이 프레임을 그리게 한다. sprite의 부모가 바라보는 쪽으로 뒤집힌다고 본다 (그림은 항상 오른쪽을 보게).
func apply(sprite: Sprite2D, layer: int, frame: int) -> void:
	var cols := int(effect.grid[0])
	var per_page := cols * int(effect.grid[1])
	var cell := Vector2(effect.cell[0], effect.cell[1])
	var index := frame % per_page
	sprite.texture = _pages[layer][frame / per_page]
	sprite.hframes = 1
	sprite.vframes = 1
	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	sprite.region_rect = Rect2(Vector2(index % cols, index / cols) * cell, cell)
	sprite.centered = false
	sprite.flip_h = _faces_left()
	sprite.offset = Vector2(float(effect.pivot[0]) - cell.x if _faces_left() else -float(effect.pivot[0]), -float(effect.pivot[1]))
	sprite.position = offset
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if effect.get("sampling") == "linear" else CanvasItem.TEXTURE_FILTER_NEAREST


func _faces_left() -> bool:
	return effect.get("faces", "right") == "left"


## 단계의 [구간, 방식] 목록.
func _parts(phase: Attack.Phase) -> Array:
	var source := PackedStringArray()
	match phase:
		Attack.Phase.STARTUP: source = startup
		Attack.Phase.ACTIVE: source = active
		Attack.Phase.RECOVERY: source = recovery
	return Array(source).map(func(text: String) -> PackedStringArray: return text.split(":"))


func _open() -> String:
	effect = {}
	_pages = []
	_segments = {}
	if release == null or not release.data is Dictionary or int(release.data.get("schema", 0)) != 1:
		return "release.json(schema 1)이 아님"
	var data: Variant = release.data.get("effect")
	if not data is Dictionary:
		return "release.json에 effect가 없음"
	for key: String in ["fps", "frames", "grid", "cell", "pivot", "segments", "layers"]:
		if not data.has(key):
			return "effect.%s가 없음" % key
	if int(data.fps) <= 0 or int(data.frames) <= 0:
		return "fps·frames는 1 이상이어야 함"
	var size := Vector2i(int(data.grid[0]) * int(data.cell[0]), int(data.grid[1]) * int(data.cell[1]))
	var needed := ceili(float(data.frames) / (int(data.grid[0]) * int(data.grid[1])))
	var pages: Array = []
	for layer: Dictionary in data.layers:
		var textures: Array[Texture2D] = []
		for page: String in layer.pages:
			var path := release.resource_path.get_base_dir().path_join(page)
			var texture: Texture2D = load(path) if ResourceLoader.exists(path) else null
			if texture == null:
				return "시트를 읽을 수 없음: %s" % path
			if Vector2i(texture.get_size()) != size:
				return "%s 크기 %s ≠ 칸 × 개수 %s" % [page, texture.get_size(), size]
			textures.append(texture)
		if textures.size() < needed:
			return "레이어 %s 시트 %d장 < 필요한 %d장" % [layer.id, textures.size(), needed]
		pages.append(textures)
	for segment: Dictionary in data.segments:
		if int(segment.start) < 0 or int(segment.end) <= int(segment.start) or int(segment.end) > int(data.frames):
			return "구간 %s 범위가 잘못됨" % segment.id
		_segments[String(segment.id)] = Vector2i(int(segment.start), int(segment.end) - int(segment.start))
	for phase: Attack.Phase in [Attack.Phase.STARTUP, Attack.Phase.ACTIVE, Attack.Phase.RECOVERY]:
		var parts := _parts(phase)
		for i in parts.size():
			if parts[i].size() != 2 or not parts[i][1] in MODES or not _segments.has(parts[i][0]):
				return "모르는 구간 또는 방식: %s" % ":".join(parts[i])
			if (parts[i][1] == "fit" and parts.size() > 1) or (parts[i][1] == "end" and i < parts.size() - 1):
				return "%s: fit은 혼자, end는 마지막에만" % ":".join(parts[i])
	effect = data
	_pages = pages
	return ""
