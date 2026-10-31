@tool
extends Node3D
## Standing water keeps level with true gravity, so in the ship's frame it tilts against the roll
## and sloshes up the sides of its compartment.

var _base_y := 0.0
var _slosh := Vector2.ZERO
var _slosh_v := Vector2.ZERO


func _ready() -> void:
	_base_y = position.y


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var g := ShipMotion.gravity_local
	var target := Vector2(atan2(-g.z, -g.y), atan2(g.x, -g.y))
	# lagging spring = slosh
	_slosh_v += ((target - _slosh) * 3.0 - _slosh_v * 0.9) * delta
	_slosh += _slosh_v * delta
	rotation = Vector3(_slosh.x, 0.0, _slosh.y)
