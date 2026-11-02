class_name ItemInteract
extends StaticBody3D
## The working part of an interactive item (scripts in scripts/map/items/interactive/): its own
## collision box, a status LED and a sound, and an interact() the host can use with E. The static
## geometry of the item is built by its item script; this node sits on top of it and is what the
## player ray hits. The parasite has no hands, so only the host can work these.

signal switched(on: bool)

const LED_ON := Color(0.35, 1.0, 0.45)
const LED_OFF := Color(0.5, 0.2, 0.12)

var kind := "switch"          ## switch, alarm, keypad, intercom, valve, fire, winch, hoist
var style := "item"           ## the player's "hands only" check: not a plain door, so the parasite can't
var mats: MatLib
var box := Vector3(0.3, 0.3, 0.2)
var box_center := Vector3(0, 1.3, 0.05)
var on := true
var led_at: Variant = null    ## local offset of the LED; null = front top of the box

var _audio: AudioStreamPlayer3D
var _led: MeshInstance3D
var _led_mat: StandardMaterial3D
var _light: OmniLight3D
var _t := 0.0
var _alarm_t := 0.0


func _ready() -> void:
	add_to_group(&"interactable")
	add_to_group(&"item_interact")
	add_to_group(StringName(kind))
	collision_layer = 1
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = box
	cs.shape = sh
	cs.position = box_center
	add_child(cs)
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 3.0
	_audio.position = box_center
	add_child(_audio)
	_led_mat = StandardMaterial3D.new()
	_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_led_mat.albedo_color = Color(0.02, 0.02, 0.02)
	_led_mat.emission_enabled = true
	_led = MeshInstance3D.new()
	var qm := BoxMesh.new()
	qm.size = Vector3(0.04, 0.02, 0.012)
	_led.mesh = qm
	_led.material_override = _led_mat
	_led.position = led_at if led_at is Vector3 else box_center + Vector3(box.x * 0.32, box.y * 0.32, box.z * 0.5 + 0.012)
	_led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_led)
	if kind == "alarm":
		_light = OmniLight3D.new()
		_light.light_color = ShipBuilder.LIGHT_COL
		_light.omni_range = 4.0
		_light.light_energy = 0.0
		_light.position = box_center + Vector3(0, 0.25, 0.2)
		add_child(_light)
	_update_led()


func _process(delta: float) -> void:
	_t += delta
	if kind == "alarm" and on:
		_alarm_t -= delta
		if _alarm_t <= 0.0:
			_alarm_t = 1.2
			_sound("alarm_short", 0.9, -8.0)
		var beat := 0.5 + 0.5 * sin(_t * 9.0)
		if _light:
			_light.light_energy = beat * 1.1
		_led_mat.emission_energy_multiplier = 1.0 + beat * 2.0
	elif _light:
		_light.light_energy = 0.0


## The host's E. Each kind has its own click, state and light.
func interact() -> void:
	match kind:
		"switch", "keypad", "breaker":
			on = not on
			_sound("console_beep", 1.0 if on else 0.8, -10.0)
		"alarm":
			on = not on
			_alarm_t = 0.0 if on else 99.0
			if not on and _light:
				_light.light_energy = 0.0
			_sound("console_beep", 1.3 if on else 0.9, -8.0)
		"intercom":
			on = not on
			_sound("creak_02", 1.6, -14.0)
		"valve":
			on = not on
			_sound("creak_01", 1.0 if on else 0.85, -8.0)
		"fire":
			on = not on
			_sound("metal_bang_distant_02", 1.2, -8.0)
		"winch", "hoist":
			on = not on
			_sound("chain_rattle_02", 1.0, -6.0)
		_:
			on = not on
			_sound("console_beep", 1.0, -10.0)
	_update_led()
	switched.emit(on)


func _update_led() -> void:
	_led_mat.emission = LED_ON if on else LED_OFF
	_led_mat.emission_energy_multiplier = 2.0 if on else 0.6


func _sound(base: String, pitch := 1.0, db := 0.0) -> void:
	if not is_inside_tree():
		return
	Sfx.play_at(base, global_position + global_basis * box_center, db, pitch)
