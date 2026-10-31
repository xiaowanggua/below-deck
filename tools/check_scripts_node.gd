extends Node
## Compiles every script under res://scripts (autoloads available). godot --headless res://tools/check_scripts.tscn
func _ready() -> void:
	var bad := 0
	for f in _walk("res://scripts"):
		var s := load(f) as GDScript
		if s == null or not s.can_instantiate():
			print("FAIL ", f)
			bad += 1
	print("checked, failures: ", bad)
	get_tree().quit()

func _walk(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_walk(dir.path_join(d)))
	return out
