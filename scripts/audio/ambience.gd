extends Node
## Ambient soundscape: layered beds whose mix follows where the player is (deck level, outside,
## engine room), positional loops, and one-shot events driven by the sea (creaks, slams, bangs).

const LOOPS_3D := [
	# name, position, volume dB, unit size, max distance
	["engine_drone", Vector3(0, -6.0, -29.0), 2.0, 8.0, 46.0],
	["factory_machinery", Vector3(9.4, -7.0, -37.0), -10.0, 5.0, 30.0],
	["steam_hiss", Vector3(7.4, -2.5, -30.0), -8.0, 2.5, 14.0],
	["cargo_hold", Vector3(0, -6.0, -77.0), -6.0, 12.0, 50.0],
	["drips", Vector3(-6.0, -8.5, -92.0), -10.0, 2.0, 10.0],
	["drips", Vector3(5.0, -8.5, -66.0), -12.0, 2.0, 10.0],
	["freezer_hum", Vector3(12.0, 1.5, -47.0), -6.0, 3.0, 14.0],
	["chain_rattle", Vector3(0.0, -2.0, -80.0), -16.0, 3.5, 18.0],
]

var _beds := {}
var _next_bang := 30.0
var _player: Node3D


func _ready() -> void:
	_bed("hull_waves", -9.0, &"Amb")
	_bed("dark_drone", -17.0, &"Amb")
	_bed("engine_drone", -20.0, &"Amb", 0.7)
	_bed("rain_on_metal", -12.0, &"Amb")
	_bed("storm_rain_wind", -6.0, &"Outside")
	_bed("vent_air", -60.0, &"Amb")
	for l in LOOPS_3D:
		var s := Sfx.get_loop(l[0])
		if s == null:
			continue
		var p := AudioStreamPlayer3D.new()
		p.stream = s
		p.volume_db = l[2]
		p.unit_size = l[3]
		p.max_distance = l[4]
		p.bus = &"SFX"
		p.autoplay = true
		p.position = l[1]
		add_child(p)
	_attach_hums.call_deferred()
	ShipMotion.hull_stress.connect(_on_stress)
	ShipMotion.wave_impact.connect(_on_impact)


func _bed(name: String, db: float, bus: StringName, pitch := 1.0) -> void:
	var s := Sfx.get_loop(name)
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = bus
	add_child(p)
	p.play(randf() * maxf(s.get_length() - 1.0, 0.0))
	_beds[name] = {player = p, base = db}


func _attach_hums() -> void:
	var hum := Sfx.get_loop("fluorescent_hum")
	if hum == null:
		return
	for n in get_tree().get_nodes_in_group(&"fluoro_hum"):
		var p := AudioStreamPlayer3D.new()
		p.stream = hum
		p.volume_db = -16.0
		p.unit_size = 1.2
		p.max_distance = 7.0
		p.bus = &"SFX"
		p.pitch_scale = randf_range(0.95, 1.05)
		(n as Node3D).add_child(p)
		p.play(randf() * 5.0)


func _process(delta: float) -> void:
	_player = Game.player
	if _player == null:
		return
	var pos := _player.global_position
	var high := clampf((pos.y + 1.0) / 8.0, 0.0, 1.0)          # bridge decks hear the storm
	var below := clampf(-pos.y / 6.0, 0.0, 1.0)                  # hold and engine room hear the sea
	var engine := clampf(1.0 - Vector2(pos.x, pos.z + 29.0).length() / 40.0, 0.0, 1.0)
	_set_bed("storm_rain_wind", lerpf(-30.0, -8.0, high))
	_set_bed("rain_on_metal", lerpf(-30.0, -12.0, high * 0.6 + (1.0 - below) * 0.3))
	_set_bed("hull_waves", lerpf(-14.0, -5.0, below))
	_set_bed("engine_drone", lerpf(-26.0, -9.0, engine))
	_set_bed("vent_air", -6.0 if _player.get(&"in_duct") else -60.0)
	var ext := AudioServer.get_bus_index(&"Outside")
	if ext >= 0:
		var lp := AudioServer.get_bus_effect(ext, 0) as AudioEffectLowPassFilter
		lp.cutoff_hz = lerpf(lp.cutoff_hz, lerpf(500.0, 3500.0, high), 1.0 - exp(-4.0 * delta))
	_next_bang -= delta
	if _next_bang <= 0.0:
		_next_bang = randf_range(35.0, 90.0)
		var dir := Vector3(randf_range(-1, 1), randf_range(-0.6, 0.2), randf_range(-1, 1)).normalized()
		Sfx.play_at("metal_bang_distant", pos + dir * randf_range(12.0, 22.0), 4.0, randf_range(0.75, 1.0), 14.0)


func _set_bed(name: String, db: float) -> void:
	if not _beds.has(name):
		return
	var p: AudioStreamPlayer = _beds[name].player
	p.volume_db = lerpf(p.volume_db, db, 0.05)


func _on_stress(strength: float) -> void:
	if _player == null or randf() > 0.75:
		return
	var dir := Vector3(randf_range(-1, 1), randf_range(-0.3, 0.6), randf_range(-1, 1)).normalized()
	Sfx.play_at("creak", _player.global_position + dir * randf_range(3.0, 9.0), lerpf(-6.0, 4.0, strength), randf_range(0.7, 1.05), 8.0)


func _on_impact(strength: float) -> void:
	Sfx.play_2d("wave_slam", lerpf(-12.0, 0.0, strength), randf_range(0.8, 1.0), &"Amb")
	if _player:
		Sfx.play_at("creak", _player.global_position + Vector3(randf_range(-4, 4), 2.0, randf_range(-4, 4)), -2.0, 0.8, 10.0)
