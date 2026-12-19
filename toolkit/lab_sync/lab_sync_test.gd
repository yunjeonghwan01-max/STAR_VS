extends SceneTree

## LAB 가져오기 자가검사. 임시 폴더(user://)의 가짜 LAB으로만 돌고 게임 파일은 건드리지 않는다.
## 최신 고르기·지정 버전, 이름 고정·남는 시트 삭제, 손상된 채택본 거절, 씬이 쓰는 구간이 사라지면 거절.
## 실행: godot --path . --headless -s res://toolkit/lab_sync/lab_sync_test.gd

const Sync := preload("res://toolkit/lab_sync/lab_sync.gd")

var _ok := true
var _root := "user://lab_sync_test_%d" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var lab := _root.path_join("lab")
	var dest := _root.path_join("game/test.fx")
	_make(lab, "a", 2, "v1")
	_make(lab, "b", 1, "v1")
	var labs := [_root.path_join("없는 LAB"), lab]

	var old := Sync.find_release(labs, "test.fx", "a")
	_check("지정한 채택본 (%s)" % old.reason, old.reason == "" and old.release.release_id == "a")
	_check("가져오기 1", Sync.install(old.dir, old.release, dest) == "")
	_check("고정된 이름 %s" % DirAccess.get_files_at(dest), Array(DirAccess.get_files_at(dest)) == ["main_0.png", "main_1.png", "release.json"])
	var saved: Dictionary = Sync.read_json(dest.path_join("release.json"))
	_check("게임 쪽 release.json도 고정된 이름", saved.effect.layers[0].pages == ["main_0.png", "main_1.png"] and Sync.check_release(dest, saved) == "")

	var latest := Sync.find_release(labs, "test.fx")
	_check("최신 = b (%s)" % latest.reason, latest.reason == "" and latest.release.release_id == "b")
	_check("가져오기 2", Sync.install(latest.dir, latest.release, dest) == "")
	_check("남는 시트 삭제 %s" % DirAccess.get_files_at(dest), Array(DirAccess.get_files_at(dest)) == ["main_0.png", "release.json"])
	_check("없는 ID 거절", Sync.find_release(labs, "none").reason != "")

	var file := FileAccess.open(latest.dir.path_join("resources/b_0.png"), FileAccess.READ_WRITE)
	file.seek_end()
	file.store_8(0)
	file.close()
	_check("내용이 바뀐 시트 거절", Sync.find_release(labs, "test.fx").reason != "")
	var broken: Dictionary = old.release.duplicate(true)
	broken.effect.segments[0].end = 3
	_check("구간이 안 맞으면 거절", Sync.check_release(old.dir, broken) != "")

	# 실제 BZ 연결로: 지금 채택본은 통과하고 길이를 알려주고, 구간·발사점이 사라지면 거절
	for id: String in ["plyin.bz", "plyin.bz.body"]:
		var path := Sync.DEST.path_join(id).path_join("release.json")
		var release: Dictionary = Sync.read_json(path)
		var report := PackedStringArray()
		_check("%s 연결 확인 %s" % [id, report], Sync.check_links(path, release, report) == "" and report.size() == 3 and "BZ 선딜 18f" in report[0])
		release.effect.segments[0].id = "renamed"
		_check("%s: 쓰는 구간이 사라지면 거절" % id, Sync.check_links(path, release, PackedStringArray()) != "")
	var body_path := Sync.DEST.path_join("plyin.bz.body/release.json")
	var body: Dictionary = Sync.read_json(body_path)
	body.effect.points = {}
	_check("발사점이 사라지면 거절", Sync.check_links(body_path, body, PackedStringArray()) != "")

	_remove(_root)
	print("[LabSyncTest] OK" if _ok else "[LabSyncTest] FAIL")
	quit(0 if _ok else 1)


## 2×1 칸 시트 pages장짜리 채택본.
func _make(lab: String, rid: String, pages: int, revision: String) -> void:
	var home := lab.path_join("test.fx").path_join(revision)
	var dir := home.path_join(rid)
	DirAccess.make_dir_recursive_absolute(dir.path_join("resources"))
	var names := []
	var files := {}
	for i in pages:
		var page := "resources/%s_%d.png" % [rid, i]
		Image.create(8, 4, false, Image.FORMAT_RGBA8).save_png(dir.path_join(page))
		names.append(page)
		files[page] = FileAccess.get_sha256(dir.path_join(page))
	var release := {"schema": 1, "release_id": rid, "name": rid, "effect_id": "test.fx", "files": files, "effect": {
		"fps": 60, "frames": pages * 2, "grid": [2, 1], "cell": [4, 4], "pivot": [2, 4],
		"segments": [{"id": "all", "start": 0, "end": pages * 2}], "layers": [{"id": "main", "pages": names}]}}
	_write(dir.path_join("release.json"), release)
	_write(home.path_join("latest.json"), {"schema": 1, "release_id": rid})


func _write(path: String, data: Dictionary) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(data))


func _remove(dir: String) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_remove(dir.path_join(sub))
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)


func _check(label: String, condition: bool) -> void:
	if not condition:
		_ok = false
		print("[LabSyncTest] 실패: %s" % label)
