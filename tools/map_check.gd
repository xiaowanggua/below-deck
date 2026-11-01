extends Node
## Runs every map check (scripts/map/checks/) over every zone and prints the issues; exits with 1
## when any zone has an error. godot --headless --path . res://tools/map_check.tscn [-- --maps=dir]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--maps="):
			ZoneDefs.load_all(a.trim_prefix("--maps="))
	ZoneDefs.ensure()
	var errors := 0
	var warnings := 0
	for zi in ZoneDefs.count():
		var issues := MapValidator.new().run(zi, ZoneDefs.zone(zi))
		print("%-14s %d issue(s)" % [ZoneDefs.id_of(zi), issues.size()])
		for i: Dictionary in issues:
			print("   %s  L%d  %s  @ %s" % ["ERR " if i.sev == "err" else "warn", int(i.get("layer", 0)), i.msg, i.at])
			if i.sev == "err":
				errors += 1
			else:
				warnings += 1
	print("map check: %d error(s), %d warning(s)" % [errors, warnings])
	get_tree().quit(1 if errors > 0 else 0)
