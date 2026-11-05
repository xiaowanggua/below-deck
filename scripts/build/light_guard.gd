class_name LightGuard
extends RefCounted
## Keeps light on its own side of the walls.
##
## In Godot a light that casts no shadow goes straight through walls, slabs and doors. After a zone
## (or, in the editor, an item) is built, every light without a shadow is checked against the zone
## grid: if its range reaches into a space on the other side of a wall (another room, the corridor
## behind a bulkhead, the deck above), it is fixed —
##   * a main light gets its shadow turned on;
##   * a weak fill light, or any light when shadows aren't allowed (the low quality presets drop
##     shadows to save time), is shortened so that it stops before the other space.
## Spot lights only count what falls inside their cone, so a lamp facing away from a wall doesn't
## pay for the room behind it. The original range and shadow flag are kept in metadata, so the guard
## can run again (quality change, editor rebuild) without drifting.
##
## Spaces are found by flood fill on the zone grid with the same rule the walls are built with
## (ShipLayout._edge_kind): cells joined without a wall are one space, and a cell continues upward
## through a void ("O") or a grating (".") above it. Other zones next to this one count as other
## spaces too.

const FILL_ENERGY := 0.6        ## a weak light (below this, and short) is a fill: shorten it, no shadow
const FILL_RANGE := 5.0         ## a weak light reaching further than this is room fill: it gets a shadow
const SAMPLES := 3              ## per axis, points tried inside a cell for the spot cone test

var zi := 0
var z: Dictionary
var row0 := 0
var layers: Array = []          ## [{y, top, rows}]
var region := {}                ## Vector3i(l, i, j) -> region id
var _others: Array = []         ## [{zi, row0, layers}] other played zones (for spaces across the zone edge)


static func guard_tree(root: Node, zone_index: int, allow_shadow := true) -> Dictionary:
	var g := LightGuard.new(zone_index)
	var stats := {checked = 0, shadowed = 0, shortened = 0}
	if root == null:
		return stats
	for n in root.find_children("*", "Light3D", true, false):
		var r := g.guard(n as Light3D, allow_shadow)
		stats.checked += 1
		if r == "shadow":
			stats.shadowed += 1
		elif r == "short":
			stats.shortened += 1
	return stats


func _init(zone_index: int) -> void:
	zi = zone_index
	z = ZoneDefs.zone(zi)
	row0 = int(z.get("row0", 0))
	layers = _layers_of(z)
	_flood()
	for oz in ZoneDefs.campaign:
		if oz != zi and oz >= 0 and oz < ZoneDefs.count():
			var ozd := ZoneDefs.zone(oz)
			_others.append({zi = oz, row0 = int(ozd.get("row0", 0)), layers = _layers_of(ozd)})


static func _layers_of(zd: Dictionary) -> Array:
	var out := []
	var ls: Array = zd.get("layers", [])
	for i in ls.size():
		var ly: Dictionary = ls[i]
		var y := float(ly.get("y", 0.0))
		var top: float
		if i == ls.size() - 1:
			top = y + (float(ly.h) if float(ly.get("h", 0.0)) > 0.0 else 2.8)
		else:
			top = float((ls[i + 1] as Dictionary).y) - ShipLayout.SLAB
		out.append({y = y, top = top, rows = ly.get("map", ly.get("rows", []))})
	return out


func ch(l: int, i: int, j: int) -> String:
	if l < 0 or l >= layers.size():
		return "#"
	var rows: Array = layers[l].rows
	if j < 0 or j >= rows.size() or i < 0 or i >= (rows[j] as String).length():
		return "#"
	return (rows[j] as String)[i]


## Same rule as ShipLayout._edge_kind for two walkable cells: no wall (or only a railing) between.
static func joined(t: String, u: String) -> bool:
	if t == u:
		return true
	if t == "O" or u == "O":
		var other := u if t == "O" else t
		return other == "." or other == "C" or other == "X" or other == "K"
	return ShipLayout.is_open_space(t) and ShipLayout.is_open_space(u)


func _flood() -> void:
	var next_id := 0
	for l in layers.size():
		var rows: Array = layers[l].rows
		for j in rows.size():
			for i in (rows[j] as String).length():
				var key := Vector3i(l, i, j)
				if region.has(key) or not ZoneDefs.walkable(ch(l, i, j)):
					continue
				var stack: Array[Vector3i] = [key]
				region[key] = next_id
				while not stack.is_empty():
					var c: Vector3i = stack.pop_back()
					var t := ch(c.x, c.y, c.z)
					var nbrs: Array[Vector3i] = []
					for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var n := Vector3i(c.x, c.y + d.x, c.z + d.y)
						if joined(t, ch(n.x, n.y, n.z)) and ZoneDefs.walkable(ch(n.x, n.y, n.z)):
							nbrs.append(n)
					# no slab between this cell and the one above / below
					var up := ch(c.x + 1, c.y, c.z)
					if up == "O" or up == ".":
						nbrs.append(Vector3i(c.x + 1, c.y, c.z))
					if (t == "O" or t == ".") and ZoneDefs.walkable(ch(c.x - 1, c.y, c.z)):
						nbrs.append(Vector3i(c.x - 1, c.y, c.z))
					for n in nbrs:
						if not region.has(n):
							region[n] = next_id
							stack.append(n)
				next_id += 1


## Layer whose space holds height y (a light under a deckhead belongs to the deck below it).
func layer_at(y: float) -> int:
	var best := -1
	for l in layers.size():
		if y >= float(layers[l].y) - 0.05:
			best = l
	return best


## Inside of a cell: the cell square less half a wall on each side, from the deck to the deckhead.
static func cell_box(ly: Dictionary, r0: int, i: int, j: int) -> AABB:
	var t := ZoneDefs.T * 0.5
	var x0 := ZoneDefs.X0 + i * ZoneDefs.S + t
	var z0 := ZoneDefs.Z0 + (r0 + j) * ZoneDefs.S + t
	return AABB(Vector3(x0, float(ly.y), z0), Vector3(ZoneDefs.S - 2.0 * t, float(ly.top) - float(ly.y), ZoneDefs.S - 2.0 * t))


## Nearest distance from the light to any space other than its own that it can reach (INF: none).
func reach_into_other(l: Light3D, rng: float) -> float:
	var p := l.global_position
	var ll := layer_at(p.y)
	if ll < 0:
		return INF
	var i0 := floori((p.x - ZoneDefs.X0) / ZoneDefs.S)
	var j0 := floori((p.z - ZoneDefs.Z0) / ZoneDefs.S) - row0
	var own: int = region.get(Vector3i(ll, i0, j0), -1)
	if own < 0:
		return INF                    # inside a wall or a duct: nothing sensible to compare with
	var spot := l as SpotLight3D
	var axis := -l.global_basis.z.normalized()
	var cos_cone := cos(deg_to_rad(minf(spot.spot_angle, 89.9))) if spot else -2.0
	var cells := ceili(rng / ZoneDefs.S) + 1
	var best := INF
	for l2 in layers.size():
		var ly: Dictionary = layers[l2]
		if float(ly.top) < p.y - rng or float(ly.y) > p.y + rng:
			continue
		for j in range(j0 - cells, j0 + cells + 1):
			for i in range(i0 - cells, i0 + cells + 1):
				var key := Vector3i(l2, i, j)
				if region.has(key):
					if int(region[key]) == own:
						continue
					best = minf(best, _dist(p, cell_box(ly, row0, i, j), axis, cos_cone))
				elif j < 0 or j >= (ly.rows as Array).size():
					best = minf(best, _dist_other_zone(p, float(ly.y), i, row0 + j, rng, axis, cos_cone))
	return best


## A cell just past this zone's ends that another played zone builds (the next hold, the engine room).
func _dist_other_zone(p: Vector3, y: float, gx: int, gz: int, rng: float, axis: Vector3, cos_cone: float) -> float:
	var best := INF
	for oz: Dictionary in _others:
		for ly: Dictionary in oz.layers:
			if absf(float(ly.y) - y) > 0.01 and (float(ly.top) < p.y - rng or float(ly.y) > p.y + rng):
				continue
			var j: int = gz - int(oz.row0)
			var rows: Array = ly.rows
			if j < 0 or j >= rows.size() or gx < 0 or gx >= (rows[j] as String).length():
				continue
			if ZoneDefs.walkable((rows[j] as String)[gx]):
				best = minf(best, _dist(p, cell_box(ly, int(oz.row0), gx, j), axis, cos_cone))
	return best


## Distance from p to the box; for a spot, to the nearest of a few points of the box inside its cone.
static func _dist(p: Vector3, box: AABB, axis: Vector3, cos_cone: float) -> float:
	var near := p.clamp(box.position, box.end)
	if cos_cone < -1.0:
		return near.distance_to(p)
	var best := INF
	var pts: Array[Vector3] = [near]
	for a in SAMPLES:
		for b in SAMPLES:
			for c in SAMPLES:
				pts.append(box.position + box.size * Vector3((a + 0.5) / SAMPLES, (b + 0.5) / SAMPLES, (c + 0.5) / SAMPLES))
	for q in pts:
		var v := q - p
		var d := v.length()
		if d < 1e-3 or v.dot(axis) / d >= cos_cone:
			best = minf(best, d)
	return best


static func range_of(l: Light3D) -> float:
	if l is OmniLight3D:
		return (l as OmniLight3D).omni_range
	if l is SpotLight3D:
		return (l as SpotLight3D).spot_range
	return 0.0


static func set_range(l: Light3D, r: float) -> void:
	if l is OmniLight3D:
		(l as OmniLight3D).omni_range = r
	elif l is SpotLight3D:
		(l as SpotLight3D).spot_range = r


## Decides this light's shadow and range. Returns "" (left as built), "shadow" or "short".
func guard(l: Light3D, allow_shadow := true) -> String:
	if l is DirectionalLight3D or not l.is_inside_tree():
		return ""
	if not l.has_meta(&"guard_range"):
		l.set_meta(&"guard_range", range_of(l))
		l.set_meta(&"guard_shadow", l.shadow_enabled)
	var rng: float = l.get_meta(&"guard_range")
	var want_shadow: bool = l.get_meta(&"guard_shadow")
	set_range(l, rng)
	if want_shadow and allow_shadow:
		l.shadow_enabled = true
		return ""
	var d := reach_into_other(l, rng)
	if d >= rng:
		l.shadow_enabled = false
		return ""
	var e := maxf(l.light_energy, float(l.get_meta(&"base_energy", 0.0)))   # a flicker may be dark now
	var fill := bool(l.get_meta(&"fill", false)) or (e < FILL_ENERGY and rng <= FILL_RANGE)
	if allow_shadow and not fill:
		l.shadow_enabled = true
		ShipBuilder.shadow_settings(l)
		return "shadow"
	l.shadow_enabled = false
	set_range(l, maxf(d, 0.05))
	return "short"
