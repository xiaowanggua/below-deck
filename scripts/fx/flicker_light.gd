@tool
extends Node
## Drives lights + an emissive material with a failing-lamp pattern.
## modes: flicker (fluorescent starter struggling), buzz (mostly on, brief dropouts),
##        emergency (slow pulse), strobe, dying (dim and unstable), lightning (driven externally)

@export var mode := "flicker"
var lights: Array = []
var material: Material
var _base := []
var _mat_base := 1.0
var _t := 0.0
var _state := 1.0
var _next := 0.0
var _hold := 0.0


func _ready() -> void:
	for l in lights:
		_base.append((l as Light3D).light_energy)
		(l as Light3D).set_meta(&"base_energy", (l as Light3D).light_energy)   # LightGuard reads it, not the flicker
	if material is StandardMaterial3D:
		_mat_base = (material as StandardMaterial3D).emission_energy_multiplier
	_t = randf() * 10.0


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	var v := 1.0
	match mode:
		"flicker":
			_next -= delta
			if _next <= 0.0:
				if _hold > 0.0:
					_state = 1.0 if randf() < 0.55 else randf_range(0.0, 0.15)
					_next = randf_range(0.02, 0.09)
					_hold -= 1.0
				else:
					_state = 1.0 if randf() < 0.4 else 0.0
					_next = randf_range(0.4, 3.5) if _state > 0.5 else randf_range(0.6, 2.5)
					_hold = float(randi_range(2, 9))
			v = _state
		"buzz":
			_next -= delta
			if _next <= 0.0:
				_state = randf_range(0.05, 0.3) if _state > 0.5 else 1.0
				_next = randf_range(0.03, 0.12) if _state < 0.5 else randf_range(1.5, 8.0)
			v = _state * (0.96 + 0.04 * sin(_t * 377.0))
		"emergency":
			v = 0.25 + 0.75 * pow(0.5 + 0.5 * sin(_t * 2.6), 2.0)
		"tv":
			_next -= delta
			if _next <= 0.0:
				_state = randf_range(0.45, 1.0)
				_next = randf_range(0.04, 0.25)
			v = lerpf(v, _state, 0.8)
		"strobe":
			v = 1.0 if fmod(_t, 1.6) < 0.08 else 0.0
		"dying":
			v = 0.35 + 0.25 * sin(_t * 9.0) * sin(_t * 2.3) + (randf() * 0.2 if randf() < 0.1 else 0.0)
			if randf() < 0.004:
				v = 0.0
	for i in lights.size():
		if is_instance_valid(lights[i]):
			(lights[i] as Light3D).light_energy = _base[i] * v
	if material is StandardMaterial3D:
		(material as StandardMaterial3D).emission_energy_multiplier = _mat_base * maxf(v, 0.04)
