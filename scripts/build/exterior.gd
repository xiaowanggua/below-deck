@tool
class_name Exterior
extends RefCounted
## Outside the locked zones: the hull shell down into the sea, the main deck over the hold with its
## hatch covers and container stacks (what the bridge and mess windows look out on), the foredeck
## and bow, deck floodlights on the superstructure front. Built once, never streamed.

const HW := 16.0            ## hull half beam (outer face of the interior skin)
const DECK_Z0 := -100.0     ## fore end of the hold / start of the foredeck
const SUPER_Z := -50.0      ## superstructure front
const AFT := -6.0
const BOW_TIP := -126.0
const KEEL := -12.0
const LIGHT := ShipBuilder.LIGHT_COL

var b: ShipBuilder
var k: Kit


func _init(builder: ShipBuilder) -> void:
	b = builder
	k = b.k


func build() -> void:
	_hull()
	k.flush("X_Hull")
	_main_deck()
	k.flush("X_Deck")
	_foredeck()
	k.flush("X_Foredeck")
	_lights()
	k.flush("X_Lights")


func _hull() -> void:
	k.collect_nav = false
	var t := 0.12
	for sx: float in [-1.0, 1.0]:
		# shell below the main deck along the parallel body, outside the interior skins
		k.box(&"wall_ext", Vector3(sx * (HW + t * 0.5), (KEEL - 0.3) * 0.5, (DECK_Z0 + AFT) * 0.5), Vector3(t, -KEEL - 0.3, AFT - DECK_Z0), Basis.IDENTITY, false)
		# sheer strake and rubbing band
		k.box(&"paint_black", Vector3(sx * (HW + t + 0.04), -0.6, (DECK_Z0 + AFT) * 0.5), Vector3(0.08, 0.25, AFT - DECK_Z0), Basis.IDENTITY, false)
		# bulwark along the cargo deck
		k.box(&"wall_ext", Vector3(sx * (HW + t * 0.5), 0.45, (DECK_Z0 + SUPER_Z) * 0.5), Vector3(t, 1.2, SUPER_Z - DECK_Z0), Basis.IDENTITY, true)
		k.pipe(&"paint_grey", PackedVector3Array([Vector3(sx * (HW + 0.06), 1.1, DECK_Z0), Vector3(sx * (HW + 0.06), 1.1, SUPER_Z)]), 0.05, 10)
		for i in 28:
			k.box(&"wall_ext", Vector3(sx * (HW - 0.12), 0.5, DECK_Z0 + 0.9 + i * 1.8), Vector3(0.24, 1.0, 0.05), Basis.IDENTITY, false)
	# stern: aft of the superstructure, a short poop deck closing the hull
	k.box(&"wall_ext", Vector3(0, (KEEL - 0.3) * 0.5, AFT + t * 0.5), Vector3(HW * 2.0 + t * 2.0, -KEEL - 0.3, t), Basis.IDENTITY, false)
	k.aabb(&"deck_ext", Vector3(-HW, -0.3, -14.0), Vector3(HW, 0.0, AFT), true)
	k.box(&"wall_ext", Vector3(0, 0.45, AFT - 0.06), Vector3(HW * 2.0, 1.2, 0.12), Basis.IDENTITY, false)
	k.collect_nav = true


func _main_deck() -> void:
	k.surface = Kit.SURF_WET
	k.aabb(&"deck_ext", Vector3(-HW, -0.3, DECK_Z0), Vector3(HW, 0.0, SUPER_Z), true)
	k.surface = Kit.SURF_METAL
	# three hatch covers with container stacks lashed on top
	for h in 3:
		var z0 := DECK_Z0 + 2.0 + h * 16.0
		var z1 := z0 + 14.0
		k.box(&"roof", Vector3(0, 0.35, (z0 + z1) * 0.5), Vector3(24.0, 0.7, z1 - z0), Basis.IDENTITY, true)
		k.box(&"paint_grey", Vector3(0, 0.72, (z0 + z1) * 0.5), Vector3(0.3, 0.04, z1 - z0), Basis.IDENTITY, false)
		for col in 8:
			var x := -10.5 + col * 3.0
			for row in 2:
				var zc := z0 + 3.6 + row * 6.6
				var hgt := 1 + (b.rng.randi() % 3)
				if (col + row + h) % 5 == 0:
					hgt = 0
				for lvl in hgt:
					var mats := [&"container_red", &"container_blue", &"container_grey", &"container_green", &"container_white"]
					Spaces.container(b, Vector3(x, 0.7 + lvl * 2.6, zc), b.rf(-0.3, 0.3), mats[b.rng.randi() % mats.size()])
		# lashing bridge between hatches
		if h < 2:
			var zl := z1 + 1.0
			k.box(&"paint_yellow", Vector3(0, 2.4, zl), Vector3(26.0, 0.08, 1.2), Basis.IDENTITY, false)
			for x2 in 7:
				k.box(&"paint_yellow", Vector3(-12.0 + x2 * 4.0, 1.2, zl), Vector3(0.12, 2.4, 0.12), Basis.IDENTITY, false)
			b.railing(PackedVector3Array([Vector3(-13.0, 2.44, zl - 0.6), Vector3(13.0, 2.44, zl - 0.6)]), 1.0, &"paint_yellow", 2.0, false)
	for p: Vector3 in [Vector3(-14.0, 0, -60), Vector3(14.5, 0, -78), Vector3(-14.5, 0, -92), Vector3(0, 0, -51.4), Vector3(8, 0, -51.2)]:
		b.puddle(p, b.rf(2.0, 3.2), b.rf(0, 180))


func _foredeck() -> void:
	var outline := PackedVector2Array([
		Vector2(-HW, DECK_Z0), Vector2(HW, DECK_Z0), Vector2(HW * 0.85, -112.0), Vector2(HW * 0.45, -121.0),
		Vector2(0.0, BOW_TIP), Vector2(-HW * 0.45, -121.0), Vector2(-HW * 0.85, -112.0)])
	k.surface = Kit.SURF_WET
	k.extrude(&"deck_ext", outline, Vector3(0, 0.6, 0), Vector3.RIGHT, Vector3.BACK, 0.9, true)
	k.surface = Kit.SURF_METAL
	for i in range(1, outline.size()):
		var p0 := outline[i]
		var p1 := outline[(i + 1) % outline.size()]
		var a := Vector3(p0.x, 0.6, p0.y)
		var c := Vector3(p1.x, 0.6, p1.y)
		var d := c - a
		var bs := ShipBuilder.facing(d)
		k.box(&"wall_ext", (a + c) * 0.5 + Vector3(0, 0.55, 0), Vector3(0.14, 1.1, d.length()), bs, true)
		k.box(&"wall_ext", (a + c) * 0.5 + Vector3(0, -6.3, 0), Vector3(0.14, 12.6, d.length()), bs, false)
		k.pipe(&"paint_grey", PackedVector3Array([a + Vector3(0, 1.15, 0), c + Vector3(0, 1.15, 0)]), 0.05, 10)
	# forecastle front step down to the main deck
	k.box(&"wall_ext", Vector3(0, 0.15, DECK_Z0 + 0.06), Vector3(HW * 2.0, 0.9, 0.12), Basis.IDENTITY, false)
	# windlasses, chain, bitts and the foremast
	for s: float in [-1.0, 1.0]:
		var wc := Vector3(s * 3.5, 0.6, -110.0)
		k.box(&"paint_green", wc + Vector3(0, 0.5, 0), Vector3(2.0, 1.0, 1.8), Basis.IDENTITY, true)
		k.cyl(&"paint_green", wc + Vector3(-1.1, 1.3, 0), wc + Vector3(1.1, 1.3, 0), 0.7, 20, true, true)
		k.cyl(&"metal_rusty", wc + Vector3(-0.9, 1.3, 0), wc + Vector3(0.9, 1.3, 0), 0.75, 20, true, true)
		b.model(Props.M % "chain_pile", wc + Vector3(0, 0, -3.5), 20.0 * s, 1.6, -1, false)
		for dz: float in [-0.3, 0.3]:
			k.cyl(&"paint_black", Vector3(s * 9.0, 0.6, -104.0 + dz), Vector3(s * 9.0, 1.2, -104.0 + dz), 0.18, 12, true, true)
	k.cyl(&"wall_ext", Vector3(0, 0.6, -117.0), Vector3(0, 12.0, -117.0), 0.22, 14)
	k.box(&"wall_ext", Vector3(0, 9.0, -117.0), Vector3(4.0, 0.14, 0.14), Basis.IDENTITY, false)
	b.model(Props.M % "rope_coil", Vector3(-8.0, 0.6, -106.0), 0.0, 1.6, -1, false)
	b.model(Props.M % "rope_coil", Vector3(8.5, 0.6, -107.0), 70.0, 1.6, -1, false)


func _lights() -> void:
	# floodlights on the superstructure front light the container stacks and the rain
	for x: float in [-9.0, 0.0, 9.0]:
		var pos := Vector3(x, 9.2, SUPER_Z - 0.3)
		var dir := Vector3(0, -0.45, -1).normalized()
		k.push(Transform3D(ShipBuilder.facing_any(-dir), pos))
		k.box(&"paint_grey", Vector3(0, 0, 0.05), Vector3(0.45, 0.3, 0.2), Basis.IDENTITY, false)
		k.box(&"bulb_warm", Vector3(0, 0, -0.06), Vector3(0.38, 0.24, 0.02), Basis.IDENTITY, false)
		k.pop()
		var l := b.spot(pos - Vector3(0, 0, 0.2), dir, LIGHT, 6.0 if x == 0.0 else 3.5, 60.0, 50.0, x == 0.0)
		l.light_volumetric_fog_energy = 2.0
		l.distance_fade_begin = 90.0
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	mi.mesh = sm
	mi.material_override = b.mats.get_mat(&"bulb_warm")
	mi.position = Vector3(0, 12.1, -117.0)
	b.dyn_root.add_child(mi)
	var o := b.omni(Vector3(0, 12.1, -117.0), LIGHT, 1.2, 8.0, false)
	o.distance_fade_begin = 120.0
