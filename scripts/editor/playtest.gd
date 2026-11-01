class_name Playtest
extends RefCounted
## Runs the game in its own window from the map as it is in the editor (unsaved edits included):
## every zone is written to a scratch folder and the game starts in the open zone, at its spawn
## point or at a chosen spot.

const SCRATCH := "user://editor_play/maps"


static func run(doc: MapDoc, at := Vector4.INF) -> int:
	DirAccess.make_dir_recursive_absolute(SCRATCH + "/zones")
	doc.export_to(SCRATCH)
	var args := PackedStringArray(["--path", ProjectSettings.globalize_path("res://"), "--",
		"--maps=" + ProjectSettings.globalize_path(SCRATCH), "--zone=" + doc.ids[doc.zi]])
	if at != Vector4.INF:
		args.append("--at=%.2f,%.2f,%.2f,%.1f" % [at.x, at.y, at.z, at.w])
	return OS.create_process(OS.get_executable_path(), args)
