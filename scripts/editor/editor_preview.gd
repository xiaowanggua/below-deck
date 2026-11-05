class_name EditorPreview
extends Node3D
## The open zone built for editing. The shell (floors, walls, stairs, ducts, doors, windows,
## console) comes from the game's own ShipLayout, with the editor's cutaway; every item is its own
## node so it can be picked, moved and rebuilt alone; crew stand as their real animated models.

signal rebuilt(what: String)

const CREW_HEIGHT := 1.78

var doc: MapDoc
var b: ShipBuilder
var grid: ZoneGrid
var lay: ShipLayout
var cur_layer := 0
var cut := "half"            ## full, half, low: how much of the current layer's walls is drawn
## Deck visibility. `layer_on` holds explicit choices; unset layers default to "current deck and
## everything below" (the old behaviour) so any number of decks works from the start.
var layer_on := {}
var game_light := false
var brightness := 1.0        ## game rendering only: 1 = as in the game, higher lifts the shadows
var _base_ambient := 0.5
var _base_fog := 0.016
var structure_ms := 0.0
var items_ms := 0.0

var structure_root: Node3D
var items_root: Node3D
var crew_root: Node3D
var marker_root: Node3D
var item_nodes := {}         ## id -> Node3D
var item_boxes := {}         ## id -> local AABB of the built mesh
var crew_nodes := {}         ## id -> Node3D
var _item_hash := {}
var _crew_hash := {}
var _env: WorldEnvironment
var _sun: DirectionalLight3D
var _edit_env: Environment
var _game_env: Environment
var _icon_mat: StandardMaterial3D
var _marker_mat: StandardMaterial3D


func setup(d: MapDoc) -> void:
	doc = d
	b = ShipBuilder.new()
	b.name = "Builder"
	b.build_in_editor = false
	add_child(b)
	b.begin()
	for n in ["Structure", "Items", "Crew", "Markers"]:
		var nd := Node3D.new()
		nd.name = n
		add_child(nd)
	structure_root = get_node("Structure")
	items_root = get_node("Items")
	crew_root = get_node("Crew")
	marker_root = get_node("Markers")
	_icon_mat = StandardMaterial3D.new()
	_icon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_icon_mat.albedo_color = Color(0.58, 0.83, 0.79)
	_icon_mat.no_depth_test = true
	_icon_mat.render_priority = 2
	_marker_mat = StandardMaterial3D.new()
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.albedo_color = Color(0.91, 0.71, 0.18)
	_setup_light()


func _setup_light() -> void:
	_edit_env = Environment.new()
	_edit_env.background_mode = Environment.BG_COLOR
	_edit_env.background_color = Color(0.05, 0.07, 0.08)
	_edit_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_edit_env.ambient_light_color = Color(0.62, 0.68, 0.7)
	_edit_env.ambient_light_energy = 1.3
	_edit_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_edit_env.ssao_enabled = true
	_edit_env.ssao_radius = 1.2
	_edit_env.ssao_intensity = 1.6
	# the game's environment with the same quality settings main.gd applies
	_game_env = (load("res://env/ship_environment.tres") as Environment).duplicate()
	var q := clampi(Game.quality, 0, 2)
	_game_env.sdfgi_enabled = q >= 2
	_game_env.ssil_enabled = q >= 1
	_game_env.ssr_enabled = false
	_game_env.ambient_light_energy = [1.15, 0.8, 0.5][q]
	_game_env.tonemap_exposure = 1.12
	_base_ambient = _game_env.ambient_light_energy
	_base_fog = _game_env.volumetric_fog_density
	_env = WorldEnvironment.new()
	_env.environment = _edit_env
	add_child(_env)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-58, 35, 0)
	_sun.light_energy = 1.0
	_sun.light_color = Color(0.95, 0.98, 1.0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 60.0
	add_child(_sun)


## Brighter game rendering for editing in the dark: shadows lift most (ambient), the exposure a
## little, and the haze thins so the room still reads like the game.
func set_brightness(v: float) -> void:
	brightness = clampf(v, 1.0, 5.0)
	var b := brightness
	_game_env.ambient_light_energy = _base_ambient * b * b
	_game_env.tonemap_exposure = 1.12 * (1.0 + (b - 1.0) * 0.35)
	_game_env.volumetric_fog_density = _base_fog / (1.0 + (b - 1.0) * 0.6)


## A layer is drawn (built, picked and shown) when it is not explicitly hidden.
func is_layer_on(l: int) -> bool:
	return bool(layer_on.get(l, l <= cur_layer))


## Explicitly show or hide one deck.
func set_layer_on(l: int, on: bool) -> void:
	layer_on[l] = on


## Make sure a deck is visible (used when the current deck changes).
func ensure_layer_on(l: int) -> void:
	layer_on[l] = true


func show_all_layers() -> void:
	for l in _layer_count():
		layer_on[l] = true


func only_layer(l: int) -> void:
	for i in _layer_count():
		layer_on[i] = i == l


## Bulk helpers for the old "below / above" checkboxes and tests.
func set_layers_below(on: bool) -> void:
	for l in cur_layer:
		layer_on[l] = on


func set_layers_above(on: bool) -> void:
	for l in range(cur_layer + 1, _layer_count()):
		layer_on[l] = on


## Forget manual choices (e.g. after switching zones): back to current deck and below.
func reset_layers() -> void:
	layer_on.clear()


func _layer_count() -> int:
	return lay.L.size() if lay else 0


func all_layers_on() -> bool:
	for l in _layer_count():
		if not is_layer_on(l):
			return false
	return true


## The shell has to be rebuilt when the current deck changes or some decks are hidden.
func shell_depends_on_layer() -> bool:
	return cut != "full" or not all_layers_on()


func set_game_light(on: bool) -> void:
	game_light = on
	_env.environment = _game_env if on else _edit_env
	_sun.visible = not on
	for l in find_children("*", "Light3D", true, false):
		if l != _sun:
			(l as Light3D).distance_fade_enabled = false
	for id in item_nodes:
		var icon := (item_nodes[id] as Node3D).get_node_or_null("EditorIcon")
		if icon:
			icon.visible = not on


# ------------------------------------------------------------------ rebuilds

func rebuild_all() -> void:
	rebuild_structure()
	rebuild_items([], true)
	rebuild_crew()
	rebuild_markers()


## The shell of the zone with the cutaway for the current layer.
func rebuild_structure() -> void:
	var t0 := Time.get_ticks_usec()
	for c in structure_root.get_children():
		c.free()
	var root := Node3D.new()
	root.name = "Zone"
	structure_root.add_child(root)
	b.k = Kit.new(b.mats, null)
	b.k.cell_size = 9.0
	b.k.collect_nav = false
	b.async_build = false
	b._set_roots(root)
	b.rng.seed = 7741 + doc.zi * 101
	lay = ShipLayout.new(b, doc.zi, doc.zone())
	lay.editor = true
	lay.with_items = false
	lay.max_layer = 99
	lay.skip_layer = func(l: int) -> bool: return not is_layer_on(l)
	if cut != "full":
		lay.cut_layer = cur_layer
		lay.cut_h = 1.2 if cut == "half" else 0.15
	var layer_nodes := {}
	lay.layer_root = func(l: int) -> Node3D:
		if not layer_nodes.has(l):
			var n := Node3D.new()
			n.name = "Layer%d" % l
			root.add_child(n)
			layer_nodes[l] = n
		return layer_nodes[l]
	lay.build()
	b._flush_batches()
	grid = ZoneGrid.new(lay)
	guard_lights()
	structure_ms = (Time.get_ticks_usec() - t0) / 1000.0
	rebuilt.emit("structure")


## Rebuilds the given items (or every item when all = true); unchanged ones are kept.
func rebuild_items(ids: Array = [], all := false) -> void:
	var t0 := Time.get_ticks_usec()
	var z := doc.zone()
	var live := {}
	for it: Dictionary in z.get("items", []):
		live[it.id] = true
		if not all and not ids.has(it.id) and item_nodes.has(it.id):
			continue
		var h := str(it.type, it.get("p", {}), it.seed)
		if item_nodes.has(it.id) and _item_hash.get(it.id, "") == h:
			_place_item(it)
			continue
		_build_item(it)
		_item_hash[it.id] = h
	for id in item_nodes.keys():
		if not live.has(id):
			(item_nodes[id] as Node).queue_free()
			item_nodes.erase(id)
			item_boxes.erase(id)
			_item_hash.erase(id)
	apply_layer_visibility()
	guard_lights()
	items_ms = (Time.get_ticks_usec() - t0) / 1000.0
	rebuilt.emit("items")


## Same wall rule as the game (LightGuard): lights without a shadow that would shine through a wall
## get one, or are shortened. Runs over the whole zone, since a painted wall changes every lamp.
func guard_lights() -> void:
	var g := LightGuard.new(doc.zi)
	for root: Node in [structure_root, items_root]:
		if root:
			for n in root.find_children("*", "Light3D", true, false):
				g.guard(n as Light3D)


## Moves an item's node to its data without rebuilding (dragging).
func move_item(it: Dictionary) -> void:
	if item_nodes.has(it.id):
		_place_item(it)
		var g := LightGuard.new(doc.zi)
		for n in (item_nodes[it.id] as Node).find_children("*", "Light3D", true, false):
			g.guard(n as Light3D)


func _place_item(it: Dictionary) -> void:
	var n: Node3D = item_nodes[it.id]
	n.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(it.get("yaw", 0.0)))), it.pos)
	n.set_meta(&"layer", int(it.get("layer", 0)))


func _build_item(it: Dictionary) -> void:
	if item_nodes.has(it.id):
		(item_nodes[it.id] as Node).free()
	var node := Node3D.new()
	node.name = "Item_%s" % it.id
	node.set_meta(&"item", it.id)
	items_root.add_child(node)
	var t := ItemTypes.get_type(it.get("type", ""))
	if t:
		var old_k := b.k
		var old_dyn := b.dyn_root
		var old_light := b.light_root
		var kit := Kit.new(b.mats, node)
		kit.collect_nav = false
		b.k = kit
		b.dyn_root = node
		b.light_root = node
		b.rng.seed = int(it.get("seed", 1))
		t.build(b, Vector3.ZERO, 0.0, ItemTypes.params_of(it))
		kit.flush("Mesh")
		b._flush_batches()
		b.k = old_k
		b.dyn_root = old_dyn
		b.light_root = old_light
		item_boxes[it.id] = ShipBuilder._aabb_of(node)
		if t.cat == "灯光" or t.id == "fog_volume":
			_add_icon(node, t.id)
	else:
		item_boxes[it.id] = AABB(Vector3(-0.25, 0, -0.25), Vector3(0.5, 0.5, 0.5))
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5, 0.5, 0.5)
		mi.mesh = bm
		mi.position.y = 0.25
		mi.material_override = _marker_mat
		node.add_child(mi)
	item_nodes[it.id] = node
	_place_item(it)


## Lights and fog have little or nothing to see in the editor: a small marker shows where they are.
func _add_icon(node: Node3D, type: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "EditorIcon"
	if type == "fog_volume":
		return
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	mi.material_override = _icon_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = not game_light
	node.add_child(mi)


func rebuild_crew() -> void:
	var z := doc.zone()
	var live := {}
	for c: Dictionary in z.get("crew", []):
		live[c.id] = true
		var h := str(c.get("model", ""), c.get("anim", ""))
		if not crew_nodes.has(c.id) or _crew_hash.get(c.id, "") != h:
			if crew_nodes.has(c.id):
				(crew_nodes[c.id] as Node).free()
			var holder := Node3D.new()
			holder.name = "Crew_%s" % c.id
			var body := CrewBody.new()
			holder.add_child(body)
			crew_root.add_child(holder)
			body.setup(c.get("model", "deckhand"), hash(c.id), CREW_HEIGHT)
			body.set_work_anim(c.get("anim", "Idle_Loop"))
			body.set_base("work")
			crew_nodes[c.id] = holder
			_crew_hash[c.id] = h
		place_crew(c)
	for id in crew_nodes.keys():
		if not live.has(id):
			(crew_nodes[id] as Node).queue_free()
			crew_nodes.erase(id)
			_crew_hash.erase(id)
	apply_layer_visibility()


func place_crew(c: Dictionary) -> void:
	if not crew_nodes.has(c.id):
		return
	var n: Node3D = crew_nodes[c.id]
	n.transform = EdObj.xform(doc, EdObj.ref("crew", c.id))
	n.set_meta(&"layer", int(c.get("l", 0)))


## Spawn arrow and tutorial exit ring.
func rebuild_markers() -> void:
	for c in marker_root.get_children():
		c.free()
	var z := doc.zone()
	if z.has("spawn"):
		var arrow := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.5, 0.7, 0.08)
		arrow.mesh = pm
		arrow.material_override = _marker_mat
		arrow.rotation_degrees = Vector3(-90, 0, 0)
		arrow.position = Vector3(0, 0.05, -0.1)
		var holder := Node3D.new()
		holder.name = "Spawn"
		holder.add_child(arrow)
		holder.transform = EdObj.xform(doc, EdObj.ref("spawn", "spawn"))
		holder.set_meta(&"layer", int(z.spawn.l))
		marker_root.add_child(holder)
	if z.get("exit") != null:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.65
		tm.outer_radius = 0.8
		ring.mesh = tm
		ring.material_override = _marker_mat
		var h2 := Node3D.new()
		h2.name = "Exit"
		h2.add_child(ring)
		h2.transform = EdObj.xform(doc, EdObj.ref("exit", "exit"))
		h2.set_meta(&"layer", int(z.exit.l))
		marker_root.add_child(h2)
	apply_layer_visibility()


func apply_layer_visibility() -> void:
	for root in [items_root, crew_root, marker_root]:
		for n in (root as Node3D).get_children():
			var l := int((n as Node3D).get_meta(&"layer", 0))
			(n as Node3D).visible = is_layer_on(l)


func item_box(id: String) -> AABB:
	return item_boxes.get(id, AABB())


# ------------------------------------------------------------------ placement previews

## A see-through copy of an item type that follows the cursor while placing.
func build_ghost(type: String, p := {}) -> Node3D:
	var node := Node3D.new()
	node.name = "Ghost"
	add_child(node)
	var t := ItemTypes.get_type(type)
	if t == null:
		return node
	var pp: Dictionary = t.params.duplicate(true)
	pp.merge(p, true)
	_build_into(node, func() -> void: t.build(b, Vector3.ZERO, 0.0, pp))
	_ghostify(node)
	return node


## See-through copy of a prefab's items.
func build_prefab_ghost(data: Dictionary) -> Node3D:
	var node := Node3D.new()
	node.name = "Ghost"
	add_child(node)
	for it: Dictionary in data.get("items", []):
		var t := ItemTypes.get_type(it.get("type", ""))
		if t == null:
			continue
		var pp: Dictionary = t.params.duplicate(true)
		pp.merge(it.get("p", {}), true)
		var child := Node3D.new()
		node.add_child(child)
		_build_into(child, func() -> void: t.build(b, Vector3.ZERO, 0.0, pp))
		child.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(it.get("yaw", 0.0)))), MapIO.v3(it.pos))
	_ghostify(node)
	return node


func _build_into(node: Node3D, fn: Callable) -> void:
	var old_k := b.k
	var old_dyn := b.dyn_root
	var old_light := b.light_root
	var kit := Kit.new(b.mats, node)
	kit.collect_nav = false
	b.k = kit
	b.dyn_root = node
	b.light_root = node
	fn.call()
	kit.flush("Mesh")
	b._flush_batches()
	b.k = old_k
	b.dyn_root = old_dyn
	b.light_root = old_light


static func _ghostify(node: Node3D) -> void:
	for n in node.find_children("*", "", true, false):
		if n is Light3D or n is CollisionObject3D or n is Decal or n is FogVolume:
			n.queue_free()
		elif n is GeometryInstance3D:
			(n as GeometryInstance3D).transparency = 0.45
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
