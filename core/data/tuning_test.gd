extends SceneTree

## Tuning 자가검사. 실행: godot --path . --headless -s res://core/data/tuning_test.gd


func _init() -> void:
	var path := "user://tuning_test.cfg"
	var config := ConfigFile.new()
	config.set_value(".", "position", Vector2(3, 4))
	config.set_value("Child", "visible", false)
	config.set_value("Child", "no_such_property", 1)
	config.set_value("Missing", "visible", false)
	config.save(path)

	var root := Node2D.new()
	var child := Node2D.new()
	child.name = "Child"
	root.add_child(child)
	Tuning.apply_file(root, path)

	var ok := root.position == Vector2(3, 4) and not child.visible
	root.free()
	DirAccess.remove_absolute(path)
	print("[TuningTest] OK" if ok else "[TuningTest] FAIL")
	quit(0 if ok else 1)
