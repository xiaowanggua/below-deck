extends SceneTree
## Re-save map JSON files in the editor's diff-friendly layout (MapIO.stringify), e.g. after a
## script edited them:  godot --headless --path . -s res://tools/reformat_map.gd -- maps/zones/hold.json


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var path := a if a.begins_with("res://") else "res://" + a
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data == null:
			push_error("can't parse " + path)
			continue
		MapIO.save_json(path, data)
		print("reformatted ", path)
	quit()
