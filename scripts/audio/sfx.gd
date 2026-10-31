extends Node
## Sound library + one-shot players. Streams are looked up by name in assets/audio/{sfx,amb};
## numbered variants (name_01, name_02 ...) are picked at random. Missing sounds are silent.

const DIRS := ["res://assets/audio/sfx/", "res://assets/audio/amb/"]
const EXTS := ["ogg", "wav", "mp3"]

var _cache := {}


func _enter_tree() -> void:
	_setup_buses()


func _setup_buses() -> void:
	if AudioServer.get_bus_index(&"SFX") != -1:
		return
	# SFX: steel interiors ring — short bright reverb
	AudioServer.add_bus()
	var sfx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(sfx, &"SFX")
	AudioServer.set_bus_send(sfx, &"Master")
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.55
	rv.damping = 0.35
	rv.spread = 0.8
	rv.hipass = 0.15
	rv.dry = 0.85
	rv.wet = 0.22
	rv.predelay_msec = 25.0
	AudioServer.add_bus_effect(sfx, rv)
	# Ambience: beds, with a low-pass that closes when you're deep inside
	AudioServer.add_bus()
	var amb := AudioServer.bus_count - 1
	AudioServer.set_bus_name(amb, &"Amb")
	AudioServer.set_bus_send(amb, &"Master")
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 9000.0
	AudioServer.add_bus_effect(amb, lp)
	# Outside: storm sounds, muffled by hull when indoors
	AudioServer.add_bus()
	var ext := AudioServer.bus_count - 1
	AudioServer.set_bus_name(ext, &"Outside")
	AudioServer.set_bus_send(ext, &"Master")
	var lp2 := AudioEffectLowPassFilter.new()
	lp2.cutoff_hz = 600.0
	AudioServer.add_bus_effect(ext, lp2)
	var comp := AudioEffectCompressor.new()
	comp.threshold = -10.0
	comp.ratio = 3.0
	AudioServer.add_bus_effect(0, comp)


func _variants(base: String) -> Array:
	if _cache.has(base):
		return _cache[base]
	var list := []
	for dir in DIRS:
		for ext in EXTS:
			var p: String = dir + base + "." + ext
			if ResourceLoader.exists(p):
				list.append(load(p))
		for i in range(1, 10):
			for ext in EXTS:
				var p2: String = dir + "%s_%02d.%s" % [base, i, ext]
				if ResourceLoader.exists(p2):
					list.append(load(p2))
	_cache[base] = list
	return list


func get_stream(base: String) -> AudioStream:
	var list := _variants(base)
	if list.is_empty():
		return null
	return list[randi() % list.size()]


func get_loop(base: String) -> AudioStream:
	var s := get_stream(base)
	if s == null:
		return null
	s = s.duplicate()
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	elif s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	elif s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	return s


func play_2d(base: String, db := 0.0, pitch := 1.0, bus: StringName = &"SFX") -> void:
	var s := get_stream(base)
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.bus = bus
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func play_at(base: String, pos: Vector3, db := 0.0, pitch := 1.0, unit := 6.0) -> void:
	var s := get_stream(base)
	if s == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	p.unit_size = unit
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.bus = &"SFX"
	p.max_db = 6.0
	get_tree().current_scene.add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)
