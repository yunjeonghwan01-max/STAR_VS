class_name Tuning
extends RefCounted

## 씬 옆의 <scene>_tuning.cfg 값을 노드 속성에 덮어쓴다.
## 씬 루트의 _enter_tree()에서 Tuning.apply(self)로 부른다 (자식 _ready() 전에 적용).
## 섹션 = 루트 기준 노드 경로([.] = 루트), 키 = 속성 이름.


static func apply(root: Node) -> void:
	if root.scene_file_path.is_empty():
		return
	var path := root.scene_file_path.get_basename() + "_tuning.cfg"
	if FileAccess.file_exists(path):
		apply_file(root, path)


static func apply_file(root: Node, path: String) -> void:
	var config := ConfigFile.new()
	var error := config.load(path)
	if error != OK:
		push_warning("[Tuning] %s 읽기 실패 (%s)" % [path, error_string(error)])
		return

	for section in config.get_sections():
		var node := root.get_node_or_null(NodePath(section))
		if node == null:
			push_warning("[Tuning] %s: 노드 없음 [%s]" % [path, section])
			continue
		for key in config.get_section_keys(section):
			if not key in node:
				push_warning("[Tuning] %s: [%s]에 속성 없음 '%s'" % [path, section, key])
				continue
			node.set(key, config.get_value(section, key))
