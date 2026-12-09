extends GutTest
## Every scene under res://src must instantiate headless without errors.

const SCENE_ROOT: String = "res://src"


func test_all_scenes_instantiate() -> void:
	var scenes: PackedStringArray = _find_scenes(SCENE_ROOT)
	assert_gt(scenes.size(), 0, "expected at least one scene")
	for path: String in scenes:
		var packed: PackedScene = load(path) as PackedScene
		assert_not_null(packed, "load %s" % path)
		if packed == null:
			continue
		var node: Node = packed.instantiate()
		assert_not_null(node, "instantiate %s" % path)
		if node != null:
			# Entering the tree runs _ready(), which is where wiring errors show up.
			add_child_autofree(node)


func _find_scenes(dir_path: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for file_name: String in DirAccess.get_files_at(dir_path):
		if file_name.get_extension() == "tscn":
			found.append(dir_path.path_join(file_name))
	for sub: String in DirAccess.get_directories_at(dir_path):
		found.append_array(_find_scenes(dir_path.path_join(sub)))
	return found
