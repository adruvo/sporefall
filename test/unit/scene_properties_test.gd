extends GdUnitTestSuite
## A scene can set any variable of its script in the editor, but an exported build keeps only
## those marked with @export. Without this test the difference shows in the finished game only.


func test_scenes_set_only_exported_variables() -> void:
	var checked: int = 0
	for path: String in _scenes("res://src"):
		var packed: PackedScene = load(path)
		var state: SceneState = packed.get_state()
		for node: int in state.get_node_count():
			var script: Script = _script_of(state, node)
			if script == null:
				continue
			for property: int in state.get_node_property_count(node):
				var wanted: StringName = state.get_node_property_name(node, property)
				for entry: Dictionary in script.get_script_property_list():
					if entry["name"] != wanted:
						continue
					var usage: int = entry["usage"]
					var note: String = "%s sets %s, which has no @export" % [path, wanted]
					checked += 1
					(
						assert_bool(usage & PROPERTY_USAGE_STORAGE != 0)
						. override_failure_message(note)
						. is_true()
					)
	assert_int(checked).is_greater(0)


func _script_of(state: SceneState, node: int) -> Script:
	for property: int in state.get_node_property_count(node):
		if state.get_node_property_name(node, property) == &"script":
			var value: Variant = state.get_node_property_value(node, property)
			if value is Script:
				return value
	return null


func _scenes(folder: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".tscn"):
			found.append(folder.path_join(file))
	for child: String in DirAccess.get_directories_at(folder):
		found.append_array(_scenes(folder.path_join(child)))
	return found
