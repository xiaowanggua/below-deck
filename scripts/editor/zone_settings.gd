class_name ZoneSettings
extends RefCounted
## Zone settings dialog: name, finish, grid offset, decks (height, deck-head height, add / remove),
## whether the zone is played and in which order, and a blank new zone.


static func open(ed: Node) -> void:
	var doc: MapDoc = ed.doc
	var z := doc.zone()
	var dlg := AcceptDialog.new()
	dlg.title = "区域设置 · %s" % doc.ids[doc.zi]
	dlg.ok_button_text = "关闭"
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(440, 0)
	v.add_theme_constant_override("separation", 8)
	dlg.add_child(v)
	var name := TextField.new("name", "名称", z.get("name", ""))
	name.changed.connect(func(_k: String, val: Variant) -> void:
		doc.edit("区域名称", {meta = true}, func() -> void: doc.zone().name = val)
		ed.title.refresh())
	v.add_child(name)
	var style := ChoiceField.new("style", "风格", z.get("style", "upper"), [["lower", "下层（货舱 / 机舱的钢板与舱壁）"], ["upper", "上层（生活区的油漆墙面）"]])
	style.changed.connect(func(_k: String, val: Variant) -> void: doc.edit("区域风格", {structure = true}, func() -> void: doc.zone().style = val))
	v.add_child(style)
	# how this zone connects: the ship's order and each zone's row0 place zones side by side
	var zi := doc.zi
	var prev_id := ZoneDefs.id_of(zi - 1) if zi > 0 else ""
	var next_id := ZoneDefs.id_of(zi + 1) if zi + 1 < ZoneDefs.count() else ""
	var camp_i := ZoneDefs.campaign.find(zi)
	var camp_next := ZoneDefs.id_of(ZoneDefs.campaign[camp_i + 1]) if camp_i >= 0 and camp_i + 1 < ZoneDefs.campaign.size() else ""
	var e: Variant = z.get("entry")
	var conn := ["船体顺序：上一区 %s · 下一区 %s（相邻区的 row0 相接，entry 就是共用墙上的门）" % [prev_id if prev_id != "" else "无", next_id if next_id != "" else "无"]]
	if zi == ZoneDefs.tutorial:
		conn.append("训练关不在船体网格上：用“终点”标记切到目标区域")
	if e is Dictionary:
		conn.append("入口：格 (%d, %d) 方向 %s；玩家从这里进入本区，身后的门会封死" % [int((e as Dictionary).cell.x), int((e as Dictionary).cell.y) + int(z.get("row0", 0)), str((e as Dictionary).dir)])
	if camp_next != "":
		conn.append("战役里本区之后是 %s（控制台的“下一区入口”打开它的 entry）" % camp_next)
	var cl := Label.new()
	cl.text = "\n".join(conn)
	cl.theme_type_variation = &"Muted"
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(cl)
	var flags: Dictionary = z.get("flags", {})
	var of := ChoiceField.new("open_floor", "大空间地板", flags.get("open_floor", "diamond_dark"), MatLib.material_options())
	of.changed.connect(func(_k: String, val: Variant) -> void: doc.edit("大空间地板", {structure = true}, func() -> void:
		var f: Dictionary = doc.zone().get("flags", {})
		f.open_floor = val
		doc.zone().flags = f))
	v.add_child(of)
	var ow := ChoiceField.new("open_wall", "大空间墙面", flags.get("open_wall", "wall_paint"), MatLib.material_options())
	ow.changed.connect(func(_k: String, val: Variant) -> void: doc.edit("大空间墙面", {structure = true}, func() -> void:
		var f: Dictionary = doc.zone().get("flags", {})
		f.open_wall = val
		doc.zone().flags = f))
	v.add_child(ow)
	var dr := BoolField.new("deck_roof", "顶上是主甲板", flags.get("deck_roof", false), "不建屋顶板（由船体外部建）")
	dr.changed.connect(func(_k: String, val: Variant) -> void: doc.edit("顶板", {structure = true}, func() -> void:
		var f: Dictionary = doc.zone().get("flags", {})
		f.deck_roof = val
		doc.zone().flags = f))
	v.add_child(dr)
	var row0 := NumField.new("row0", "起始行", int(z.get("row0", 0)), -200, 400, 1, " 行", false, true)
	row0.changed.connect(func(_k: String, val: Variant) -> void: doc.edit("起始行", {all = true}, func() -> void: doc.zone().row0 = int(val)))
	v.add_child(row0)
	v.add_child(HSeparator.new())
	var lt := Label.new()
	lt.text = "楼层（自下而上）"
	lt.theme_type_variation = &"Section"
	v.add_child(lt)
	for l in (z.layers as Array).size():
		var ly: Dictionary = z.layers[l]
		var h := HBoxContainer.new()
		var yf := NumField.new("y%d" % l, "L%d 高度" % l, float(ly.y), -60.0, 60.0, 0.1, " m")
		var ll := l
		yf.changed.connect(func(_k: String, val: Variant) -> void: doc.edit("楼层高度", {all = true}, func() -> void: doc.zone().layers[ll].y = val))
		yf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(yf)
		if l == (z.layers as Array).size() - 1:
			var hf := NumField.new("h", "层高", float(ly.get("h", 0.0)) if float(ly.get("h", 0.0)) > 0.0 else 2.8, 2.0, 12.0, 0.1, " m")
			hf.changed.connect(func(_k: String, val: Variant) -> void: doc.edit("顶层层高", {all = true}, func() -> void: doc.zone().layers[ll].h = val))
			h.add_child(hf)
		v.add_child(h)
	var lb := HBoxContainer.new()
	var add := Button.new()
	add.text = "在上面加一层"
	add.pressed.connect(func() -> void:
		doc.edit("加楼层", {all = true}, func() -> void:
			var top: Dictionary = doc.zone().layers[-1]
			var rows := []
			for r: String in top.map:
				rows.append("#".repeat(r.length()))
			var hh := float(top.get("h", 0.0)) if float(top.get("h", 0.0)) > 0.0 else 2.8
			top.h = 0.0
			doc.zone().layers.append({y = snappedf(float(top.y) + hh + 0.6, 0.1), h = 2.8, map = rows}))
		dlg.queue_free()
		open(ed))
	lb.add_child(add)
	var rem := Button.new()
	rem.text = "删掉最上一层"
	rem.theme_type_variation = &"FlatButton"
	rem.disabled = (z.layers as Array).size() <= 1
	rem.pressed.connect(func() -> void:
		doc.edit("删楼层", {all = true}, func() -> void:
			var n := (doc.zone().layers as Array).size() - 1
			doc.zone().layers.pop_back()
			doc.zone().items = (doc.zone().items as Array).filter(func(it: Dictionary) -> bool: return int(it.get("layer", 0)) < n)
			doc.zone().crew = (doc.zone().crew as Array).filter(func(c: Dictionary) -> bool: return int(c.l) < n))
		ed.set_layer(0)
		dlg.queue_free()
		open(ed))
	lb.add_child(rem)
	v.add_child(lb)
	v.add_child(HSeparator.new())
	var ct := Label.new()
	ct.text = "战役"
	ct.theme_type_variation = &"Section"
	v.add_child(ct)
	var order := []
	for i in ZoneDefs.campaign:
		order.append(doc.ids[i])
	var info := Label.new()
	info.text = "游玩顺序：" + ("训练甲板 → " if ZoneDefs.tutorial >= 0 else "") + " → ".join(order)
	info.theme_type_variation = &"Muted"
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info)
	var id: String = doc.ids[doc.zi]
	if doc.zi != ZoneDefs.tutorial:
		var cb := BoolField.new("campaign", "参与战役", ZoneDefs.campaign.has(doc.zi), "按区域列表的顺序接在后面")
		cb.changed.connect(func(_k: String, val: Variant) -> void:
			var ids: Array = (doc.ship.get("campaign", []) as Array).duplicate()
			if val and not ids.has(id):
				ids.append(id)
				ids.sort_custom(func(a: String, b: String) -> bool: return doc.ids.find(a) < doc.ids.find(b))
			elif not val:
				ids.erase(id)
			doc.ship.campaign = ids
			ZoneDefs.campaign.clear()
			for s in ids:
				ZoneDefs.campaign.append(doc.ids.find(s))
			doc.dirty[doc.zi] = true
			ed.title.refresh()
			dlg.queue_free()
			open(ed))
		v.add_child(cb)
	v.add_child(HSeparator.new())
	var nz := Button.new()
	nz.text = "新建空白区域"
	nz.theme_type_variation = &"SoftButton"
	nz.pressed.connect(func() -> void:
		var n := 1
		while doc.ids.has("zone_%d" % n):
			n += 1
		var zid := "zone_%d" % n
		dlg.queue_free()
		doc.new_zone(zid, "新区域 %d" % n)
		ed.toast("新建 %s：画好后在区域设置里勾上“参与战役”" % zid))
	v.add_child(nz)
	ed.add_child(dlg)
	dlg.confirmed.connect(func() -> void: dlg.queue_free())
	dlg.close_requested.connect(func() -> void: dlg.queue_free())
	dlg.popup_centered()
