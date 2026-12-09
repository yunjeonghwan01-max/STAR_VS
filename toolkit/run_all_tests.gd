extends SceneTree

## 모든 헤드리스 자가검사(`*_test.gd`)를 각각 별도 Godot 프로세스로 돌리고 요약한다. 커밋 전에 한 번.
## 실행: godot --path . --headless -s res://toolkit/run_all_tests.gd
## 실패한 검사는 '[…Test] 실패' 줄과 SCRIPT ERROR를 함께 보여준다. 하나라도 실패하면 종료 코드 1.


func _initialize() -> void:
	var tests := PackedStringArray()
	_collect("res://", tests)
	tests.sort()
	var failed := PackedStringArray()
	for path in tests:
		var output := []
		var code := OS.execute(OS.get_executable_path(), ["--path", ProjectSettings.globalize_path("res://"), "--headless", "-s", path], output, true)
		var lines := "".join(output).split("\n")
		var errors := Array(lines).filter(func(l: String) -> bool: return "Test] 실패" in l or "SCRIPT ERROR" in l)  # 게임 로그의 "RIT 실패" 등은 제외
		if code == 0 and errors.is_empty():
			print("  OK    %s" % path)
			continue
		failed.append(path)
		print("  FAIL  %s (종료 코드 %d)" % [path, code])
		for line in errors.slice(0, 6):
			print("          %s" % line.strip_edges())
	print("[AllTests] %d개 중 %d개 실패%s" % [tests.size(), failed.size(), "" if failed.is_empty() else ": " + ", ".join(failed)])
	quit(0 if failed.is_empty() else 1)


func _collect(dir_path: String, into: PackedStringArray) -> void:
	for sub in DirAccess.get_directories_at(dir_path):
		if not sub.begins_with(".") and sub != "addons":
			_collect(dir_path.path_join(sub), into)
	for file in DirAccess.get_files_at(dir_path):
		if file.ends_with("_test.gd"):
			into.append(dir_path.path_join(file))
