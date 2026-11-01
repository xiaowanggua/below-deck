class_name OutlinerPanel
extends VBoxContainer
## The zone as a tree: per deck, each room or open space with the items standing in it (things
## resting on an item nested under it), then doors / windows / stairs, then crew. Click selects,
## double-click frames it in the viewport. The search box filters by name or type.

var ed: Node
var tree: Tree
var search: LineEdit
var _items := {}          ## "kind:id" -> TreeItem
var _collapsed := {}      ## group key -> collapsed
var _syncing := false


func _init(editor: Node) -> void:
	ed = editor
	add_theme_constant_override("separation", 0)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 8)
	search = LineEdit.new()
	search.placeholder_text = "搜索物体"
	search.clear_button_enabled = true
	search.text_changed.connect(func(_t: String) -> void: refresh())
	pad.add_child(search)
	add_child(pad)
	tree = Tree.new()
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.hide_root = true
	tree.select_mode = Tree.SELECT_MULTI
	tree.allow_reselect = true
	tree.multi_selected.connect(_on_multi)
	tree.item_activated.connect(_on_activated)
	tree.item_collapsed.connect(func(it: TreeItem) -> void:
		var m: Variant = it.get_metadata(0)
		if m is Dictionary and (m as Dictionary).has("key"):
			_collapsed[m.key] = it.collapsed)
	add_child(tree)


func refresh() -> void:
	var doc: MapDoc = ed.doc
	var pv: EditorPreview = ed.preview
	if pv.grid == null:
		return
	tree.clear()
	_items.clear()
	var root := tree.create_item()
	var z := doc.zone()
	var q := search.text.strip_edges().to_lower()
	var parents := _support_parents()
	for l in range((z.layers as Array).size() - 1, -1, -1):
		var lk := "L%d" % l
		var li := _group(root, lk, "L%d · y %.1f%s" % [l, float(z.layers[l].y), "　当前层" if l == pv.cur_layer else ""], l != pv.cur_layer)
		li.set_custom_color(0, EdTheme.INK if l == pv.cur_layer else EdTheme.INK2)
		# spaces and the items in them
		var by_space := {}
		for it: Dictionary in z.get("items", []):
			if int(it.get("layer", 0)) != l:
				continue
			var t := pv.grid.ch(l, pv.grid.cell_of(it.pos))
			if not by_space.has(t):
				by_space[t] = []
			(by_space[t] as Array).append(it)
		var keys := by_space.keys()
		for key in (z.rooms as Dictionary).keys():
			if int(key.get_slice(":", 0)) == l and not keys.has(key.get_slice(":", 1)):
				keys.append(key.get_slice(":", 1))
		keys.sort_custom(func(a: String, b: String) -> bool: return (0 if ShipLayout.is_room(a) else 1) < (0 if ShipLayout.is_room(b) else 1) or ((0 if ShipLayout.is_room(a) else 1) == (0 if ShipLayout.is_room(b) else 1) and a < b))
		for t: String in keys:
			var items: Array = by_space.get(t, [])
			var title := ""
			var ref := {}
			if ShipLayout.is_room(t):
				ref = EdObj.ref("room", "%d:%s" % [l, t])
				title = EdObj.label(doc, ref)
			else:
				title = EdObj.SPACE_NAMES.get(t, t)
			var gk := "%s/%s" % [lk, t]
			var gi := _group(li, gk, "%s　%d" % [title, items.size()], true)
			if not ref.is_empty():
				gi.set_metadata(0, {key = gk, ref = ref})
				_items["%s:%s" % [ref.k, ref.id]] = gi
				var rt := RoomTypes.get_type((doc.get_obj(ref)).get("type", ""))
				gi.set_icon(0, _swatch(rt.color))
			var made := {}
			for it2: Dictionary in items:
				if parents.has(it2.id):
					continue
				_add_item(gi, it2, parents, made, q)
			if q != "" and gi.get_first_child() == null and not title.to_lower().contains(q):
				gi.free()
		# fixtures
		var fx := []
		for k in ["door", "window", "stairs"]:
			for o: Dictionary in doc.list_for(k):
				if int(o.l) == l:
					fx.append(EdObj.ref(k, o.id))
		for k2 in ["console", "entry", "spawn", "exit"]:
			var o2: Variant = z.get(k2)
			if o2 is Dictionary and int(o2.l) == l:
				fx.append(EdObj.ref(k2, k2))
		if not fx.is_empty():
			var fi := _group(li, lk + "/fixtures", "门窗楼梯　%d" % fx.size(), true)
			for r: Dictionary in fx:
				_leaf(fi, r, EdObj.label(doc, r), q)
		var crew := []
		for c: Dictionary in z.get("crew", []):
			if int(c.l) == l:
				crew.append(c)
		if not crew.is_empty():
			var ci := _group(li, lk + "/crew", "船员　%d" % crew.size(), l != pv.cur_layer)
			for c2: Dictionary in crew:
				var r2 := EdObj.ref("crew", c2.id)
				var leaf := _leaf(ci, r2, EdObj.label(doc, r2) + ("　巡逻" if not (c2.get("patrol", []) as Array).is_empty() else ""), q)
				if leaf:
					leaf.set_icon(0, _swatch(Color.from_hsv(float(hash(c2.model) % 360) / 360.0, 0.45, 0.8), true))
	sync_selection()


func _group(parent: TreeItem, key: String, text: String, default_collapsed: bool) -> TreeItem:
	var it := tree.create_item(parent)
	it.set_text(0, text)
	it.set_metadata(0, {key = key})
	it.collapsed = _collapsed.get(key, default_collapsed)
	if search.text != "":
		it.collapsed = false
	return it


func _leaf(parent: TreeItem, r: Dictionary, text: String, q: String) -> TreeItem:
	if q != "" and not text.to_lower().contains(q) and not str(r.id).to_lower().contains(q):
		return null
	var it := tree.create_item(parent)
	it.set_text(0, text)
	it.set_metadata(0, {ref = r})
	_items["%s:%s" % [r.k, r.id]] = it
	return it


func _add_item(parent: TreeItem, it: Dictionary, parents: Dictionary, made: Dictionary, q: String) -> void:
	if made.has(it.id):
		return
	made[it.id] = true
	var r := EdObj.ref("item", it.id)
	var label := EdObj.label(ed.doc, r)
	var wa: Dictionary = {}
	var t := ItemTypes.get_type(it.get("type", ""))
	if t and t.mount == "wall":
		wa = (ed.rel as EditorRelations).wall_anchor(it.id)
	var leaf := _leaf(parent, r, label + ("　" + wa.side if not wa.is_empty() else ""), q)
	var host := leaf if leaf else parent
	for cid in parents.keys():
		if parents[cid] == it.id:
			var child: Dictionary = ed.doc.find_item(cid)
			if not child.is_empty():
				_add_item(host, child, parents, made, q)


## child id -> id of the item it rests on.
func _support_parents() -> Dictionary:
	var doc: MapDoc = ed.doc
	var rel: EditorRelations = ed.rel
	var boxes := {}
	for it: Dictionary in doc.zone().get("items", []):
		var t := ItemTypes.get_type(it.get("type", ""))
		if t and t.mount != "wall" and t.mount != "ceiling" and t.cat != "灯光" and t.cat != "贴花":
			boxes[it.id] = rel.world_box(it.id)
	var out := {}
	for it2: Dictionary in doc.zone().get("items", []):
		if not boxes.has(it2.id):
			continue
		var p: Vector3 = it2.pos
		for id in boxes:
			if id == it2.id:
				continue
			var b: AABB = boxes[id]
			if absf(p.y - b.end.y) < 0.07 and p.x > b.position.x and p.x < b.end.x and p.z > b.position.z and p.z < b.end.z:
				out[it2.id] = id
				break
	return out


static func _swatch(c: Color, round := false) -> Texture2D:
	var img := Image.create(10, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 10:
		for x in 10:
			if round and Vector2(x - 4.5, y - 4.5).length() > 4.6:
				continue
			if not round and (x < 1 or y < 1 or x > 8 or y > 8):
				continue
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func sync_selection() -> void:
	_syncing = true
	tree.deselect_all()
	var first: TreeItem = null
	for r: Dictionary in ed.selection:
		var it: TreeItem = _items.get("%s:%s" % [r.k, r.id])
		if it:
			var p := it.get_parent()
			while p:
				p.collapsed = false
				p = p.get_parent()
			it.select(0)
			if first == null:
				first = it
	if first:
		tree.scroll_to_item(first)
	_syncing = false


func _on_multi(_it: TreeItem, _col: int, _selected: bool) -> void:
	if _syncing:
		return
	var refs := []
	var it := tree.get_next_selected(null)
	while it:
		var m: Variant = it.get_metadata(0)
		if m is Dictionary and (m as Dictionary).has("ref"):
			refs.append(m.ref)
		it = tree.get_next_selected(it)
	ed.select(refs, false)


func _on_activated() -> void:
	ed.focus_selection()
