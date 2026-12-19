extends SceneTree

## LAB 채택본 → 게임 가져오기. 게임 안 경로와 파일 이름은 늘 같아서 씬을 다시 연결하지 않는다.
## 실행: toolkit/lab_sync/Import_LAB.cmd [기술 ID] [채택 번호]
##   인자 없음 = 이미 가져온 것 전부를 최신 채택본으로 / ID = 그것만 (처음 가져올 때도) / 채택 번호 = 그 버전으로 (되돌리기)
## 파일 해시·칸·구간·씬 연결을 먼저 모두 검사하고, 하나라도 틀리면 게임 파일을 건드리지 않는다. Effekseer 파일은 가져오지 않는다.

const LABS: Array[String] = ["../STAR_VS_VFX_Lab/releases", "../STAR_VS_Anim_Lab/STAR_Animation_Lab/releases"]
const DEST := "res://assets/temporary/lab"
const MAX_TEXTURE := 8192
const PHASES := {"startup": "선딜", "active": "판정", "recovery": "후딜"}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var labs := LABS.map(func(path: String) -> String: return ProjectSettings.globalize_path("res://").path_join(path).simplify_path())
	var ids := PackedStringArray([args[0]]) if args.size() > 0 else (DirAccess.get_directories_at(DEST) if DirAccess.dir_exists_absolute(DEST) else PackedStringArray())
	var failed := false
	var changed := PackedStringArray()
	for id in ids:
		var found := find_release(labs, id, args[1] if args.size() > 1 else "")
		var dest := DEST.path_join(id)
		var current: Variant = read_json(dest.path_join("release.json"))
		if found.reason == "" and current is Dictionary and current.get("release_id") == found.release.release_id:
			print("[LabSync] %s: 이미 %s (%s)" % [id, current.name, current.release_id])
			continue
		var reason: String = found.reason
		var report := PackedStringArray()
		if reason == "":
			reason = check_links(dest.path_join("release.json"), found.release, report)
		if reason == "":
			reason = install(found.dir, found.release, dest)
		if reason != "":
			failed = true
			print("[LabSync] %s: 가져오지 않음 — %s" % [id, reason])
			continue
		changed.append(id)
		print("[LabSync] %s: %s (%s) 가져옴" % [id, found.release.name, found.release.release_id])
		for line in report:
			print("    " + line)
	if not changed.is_empty():
		var output := []
		OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--import"], output, true)
		for id in changed:
			var clip := SheetClip.new()
			clip.release = ResourceLoader.load(DEST.path_join(id).path_join("release.json"), "", ResourceLoader.CACHE_MODE_IGNORE)
			if clip.problem() != "":
				failed = true
				print("[LabSync] %s: 게임에서 열 수 없음 — %s" % [id, clip.problem()])
	if failed:
		print("[LabSync] 실패한 항목이 있음")
	else:
		print("[LabSync] 완료")
	quit(1 if failed else 0)


## {"reason", "dir", "release"}. rid가 비면 버전마다의 latest 중 가장 나중 것.
static func find_release(labs: Array, id: String, rid := "") -> Dictionary:
	var best := ""
	var best_dir := ""
	for lab: String in labs:
		var home := lab.path_join(id)
		if not DirAccess.dir_exists_absolute(home):
			continue
		for revision in DirAccess.get_directories_at(home):
			var latest: Variant = read_json(home.path_join(revision).path_join("latest.json"))
			var candidate: String = rid if rid != "" else (str(latest.get("release_id", "")) if latest is Dictionary else "")
			var dir := home.path_join(revision).path_join(candidate)
			if candidate != "" and candidate > best and FileAccess.file_exists(dir.path_join("release.json")):
				best = candidate
				best_dir = dir
	if best == "":
		return {"reason": "LAB에 채택본이 없음 %s" % rid, "dir": "", "release": {}}
	var release: Variant = read_json(best_dir.path_join("release.json"))
	var reason := check_release(best_dir, release)
	if reason == "" and release.effect_id != id:
		reason = "채택본 ID가 %s임" % release.effect_id
	return {"reason": reason, "dir": best_dir, "release": release}


## 채택본이 온전하고 게임이 읽을 수 있는 모양인가. 문제 없으면 "".
static func check_release(dir: String, release: Variant) -> String:
	if not release is Dictionary or release.get("schema") != 1.0:
		return "release.json(schema 1)이 아님"
	for key: String in ["release_id", "name", "effect_id", "effect", "files"]:
		if not release.has(key):
			return "%s가 없음" % key
	var effect: Dictionary = release.effect
	for key: String in ["fps", "frames", "grid", "cell", "pivot", "segments", "layers"]:
		if not effect.has(key):
			return "effect.%s가 없음" % key
	var end := 0
	for segment: Dictionary in effect.segments:
		if int(segment.start) != end or int(segment.end) <= end:
			return "구간 %s가 앞 구간과 이어지지 않음" % segment.id
		end = int(segment.end)
	if end != int(effect.frames):
		return "구간 합 %d장 ≠ 전체 %d장" % [end, effect.frames]
	for point: String in effect.get("points", {}):
		if effect.points[point].size() != end:
			return "자리 %s가 프레임마다 있지 않음" % point
	var size := Vector2i(int(effect.grid[0]) * int(effect.cell[0]), int(effect.grid[1]) * int(effect.cell[1]))
	if size.x <= 0 or size.y <= 0 or maxi(size.x, size.y) > MAX_TEXTURE:
		return "시트 크기 %s (한 변 최대 %d)" % [size, MAX_TEXTURE]
	var needed := ceili(float(end) / (int(effect.grid[0]) * int(effect.grid[1])))
	for layer: Dictionary in effect.layers:
		if not String(layer.id).is_valid_filename():
			return "레이어 이름 %s" % layer.id
		if layer.pages.size() != needed:
			return "레이어 %s 시트 %d장 ≠ 필요한 %d장" % [layer.id, layer.pages.size(), needed]
		for page: String in layer.pages:
			if page.is_absolute_path() or ".." in page:
				return "%s: 채택본 밖의 파일" % page
			var path := dir.path_join(page)
			if FileAccess.get_sha256(path) == "" or FileAccess.get_sha256(path) != release.files.get(page):
				return "%s 내용이 채택할 때와 다름" % page
			var image := Image.load_from_file(path)
			if image == null or image.get_size() != size:
				return "%s 크기가 칸 × 개수 %s와 다름" % [page, size]
	return ""


## 이 그림을 쓰는 기술들과 구간이 맞는지 본다. 사라진 구간·자리를 쓰면 이유를, 아니면 ""와 길이 비교(report).
static func check_links(path: String, release: Dictionary, report: PackedStringArray) -> String:
	if not FileAccess.file_exists(path):
		return ""  # 처음 가져옴 — 아직 쓰는 씬이 없다
	var lengths := {}
	for segment: Dictionary in release.effect.segments:
		lengths[segment.id] = roundi((segment.end - segment.start) * 60.0 / release.effect.fps)
	for scene_path in _scenes_using("res://actors", path):
		var scene := (load(scene_path) as PackedScene).instantiate()
		Tuning.apply(scene)
		var reason := ""
		for node in scene.find_children("*", "", true, false):
			var fx := node as SheetVfx
			var attack: Attack = node as Attack if node is Attack else (node.get_parent() as Attack if fx else null)
			var clip: SheetClip = fx.sheet if fx else (attack.body_sheet if attack else null)
			if fx and fx.follow_point and attack and attack.body_sheet and attack.body_sheet.release.resource_path == path and not release.effect.get("points", {}).has(String(fx.follow_point)):
				reason = "%s가 따라가는 자리 %s가 없음" % [attack.name, fx.follow_point]
			if clip == null or clip.release == null or clip.release.resource_path != path or attack == null:
				continue
			for phase: String in PHASES:
				var parts: PackedStringArray = clip.get(phase)
				var line := PackedStringArray()
				for part in parts:
					var segment := part.get_slice(":", 0)
					if not lengths.has(segment):
						reason = "%s가 쓰는 구간 %s가 새 채택본에 없음" % [attack.name, segment]
					line.append("%s %df" % [part, lengths.get(segment, 0)])
				var length: int = attack.active_frames if phase == "active" else attack.get(phase)
				report.append("%s %s %df ← %s" % [attack.name, PHASES[phase], length, " + ".join(line) if line else "없음"])
		scene.free()
		if reason != "":
			return reason
	return ""


## 고정된 이름으로 dest에 쓴다. 중간에 실패하면 원래 파일로 되돌린다. 성공하면 "".
static func install(dir: String, release: Dictionary, dest: String) -> String:
	var files := {}
	release = release.duplicate(true)
	var hashes := {}
	for layer: Dictionary in release.effect.layers:
		for i in layer.pages.size():
			var file := "%s_%d.png" % [layer.id, i]
			files[file] = FileAccess.get_file_as_bytes(dir.path_join(layer.pages[i]))
			hashes[file] = release.files[layer.pages[i]]
			layer.pages[i] = file
	release.files = hashes
	for key: String in ["effekseer", "effekseer_name"]:
		release.erase(key)
	files["release.json"] = (JSON.stringify(release, "\t", false) + "\n").to_utf8_buffer()  # 맨 마지막에 쓴다
	if DirAccess.make_dir_recursive_absolute(dest) != OK:
		return "%s 폴더를 만들 수 없음" % dest
	var before := {}
	for file in DirAccess.get_files_at(dest):
		before[file] = FileAccess.get_file_as_bytes(dest.path_join(file))
	for file: String in files:
		if not _write(dest.path_join(file), files[file]):
			for old: String in before:
				_write(dest.path_join(old), before[old])
			return "%s 쓰기 실패 — 원래 파일로 되돌림" % file
	for file: String in before:
		if not files.has(file.trim_suffix(".import")):
			DirAccess.remove_absolute(dest.path_join(file))
	return ""


static func _write(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(bytes)
	file.close()
	return FileAccess.get_file_as_bytes(path) == bytes


static func _scenes_using(dir: String, path: String) -> PackedStringArray:
	var found := PackedStringArray()
	for sub in DirAccess.get_directories_at(dir):
		found.append_array(_scenes_using(dir.path_join(sub), path))
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".tscn") and path in FileAccess.get_file_as_string(dir.path_join(file)):
			found.append(dir.path_join(file))
	return found


static func read_json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
