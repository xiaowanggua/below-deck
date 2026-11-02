---
name: below-deck-map-editor
description: Work with the running 深舱 Below Deck map editor (Godot 4) through its agent bridge — look at the map with screenshots, place / move / delete props, paint rooms and ducts, link consoles to doors, run GDScript live inside the editor, run the map checks, start a playtest and read its log. Use for any level / zone / room / prop / light / crew / door change in this project, or to inspect and debug a map.
---

# 深舱地图编辑器：给 agent 用的接口

编辑器（`scenes/map_editor.tscn`）运行时在 `127.0.0.1` 上开一个 HTTP 接口，端口和令牌写在
`.godot/agent_bridge.json`。所有修改直接发生在用户眼前的编辑器里，每个命令（或一整段 exec 脚本）
是一步撤销；**不会写进 `maps/`，直到调用 save**。

## 怎么连

- **MCP**（推荐）：项目根目录 `.mcp.json` 注册了 `below-deck-editor`，工具名是 `editor_<命令>`。
  编辑器没开时先调 `editor_launch`。
- **命令行**（没有 MCP 时）：
  ```
  python3 tools/agent/editor_bridge.py launch
  python3 tools/agent/editor_bridge.py call status
  python3 tools/agent/editor_bridge.py call find '{"type": "barrel", "layer": 0}'
  python3 tools/agent/editor_bridge.py exec my_script.gd        # 文件内容 = run(api, ed) 的函数体
  python3 tools/agent/editor_bridge.py shot /tmp/view.png '{"focus": "item:i12", "brightness": 2.5}'
  ```
- 原始 HTTP：`POST /call {"command", "params"}`，头 `Authorization: Bearer <token>`；`GET /commands` 列出命令。

## 命令

| 命令 | 做什么 | 常用参数 |
|---|---|---|
| status | 打开的区域、楼层、视图/相机、选中、未保存、问题数、最近历史 | — |
| context | 用户当前视角：相机、准星落点 focus.pos、选中 + 截图 | shot, max_width |
| scatter | 在“这里”（around="view"）撒一把物件 | type, count, radius |
| screenshot | 截图（默认只截视口；MCP 直接返回图片） | eye, yaw, pitch, focus, view, render, brightness, layer, cut, ui |
| exec | 在编辑器里跑 GDScript（一步撤销，出错回滚） | code, label, undo, keep_on_error |
| find | 查对象 | kind, type, layer, room, near+radius, text |
| get | 一个对象的完整数据 | ref |
| catalog | 物件类型（参数默认值/字段/尺寸/挂载）、房间类型、布置器、检查、材质 | what, cat, text |
| add_item / update / delete | 放物件、改对象字段、删 | type+pos+yaw+p / ref+set / refs |
| place | 放门 / 窗 / 楼梯 / 控制台 / 入口 / 终点 / 船员 | kind, cell, dir, style/state/needs_hands…, model/patrol/role… |
| mouth | 管道口朝哪边开 | layer, cell, dir 或「auto」 |
| paint | 改格子：C . K X O v @ # 或 room；画到地图外会自动扩图 | layer, cells / rect, brush, room_type |
| select / camera | 让用户看到选中；移动镜头、切视图/渲染/亮度 | refs, frame / eye, yaw, pitch, focus… |
| validate | 地图检查（当前区或 all） | all |
| history | 撤销/重做/历史 | undo, redo |
| save | 保存改过的区域到 maps/ | — |
| zones | 列出 / 打开 / 新建区域 | action, id, name, layers |
| playtest | 用当前地图（含未保存）启动游戏 | at, from_camera |
| log | 编辑器或试玩游戏的输出 | source, since, problems |
| reload | 改了 scripts/map/** 后重新读取并重建（不用重启） | — |
| help / quit | 列出命令和 exec API / 关闭编辑器 | force |

## 坐标与约定

- 1 格 = 2 m。格子 (列 c, 行 r) 的中心：`x = -16 + (c + 0.5) * 2`，`z = -100 + (row0 + r + 0.5) * 2`。
  `row0` 在区域数据里；`paint` 的行号是层内行号（不加 row0）。每层有楼板高度 `y`（如货舱 -9 / -4.5）。
- 朝向 yaw（度）：0 看向船首（-Z），180 船尾（+Z），90 左舷（-X），-90 右舷（+X）。
  物件本地 +Z 是正面（靠墙物件正面朝房间），原点在地面中心。
- 格子字符：`#` 实心，`C` 走廊，`X` 大厅/楼梯井，`K` 大空间，`.` 格栅步道，`O` 挑空，`v` 爬行管道，
  `@` 管道口，小写字母 = 房间（`rooms["层:字母"] = {type}`）。管道口要正好挨着一格地板，否则在
  `mouths["层,列,行"]` 里给朝向。
- ref：`item:i12`、`crew:c3`、`door:d2`、`window:w1`、`stairs:s1`、`room:1:a`、`cell:1,4,20`、
  `console`、`entry`、`exit`、`spawn`。
- 关系不存储：物件放在另一个物件顶面就是它的子物件（一起移动），贴墙就跟着那面墙（拉伸房间时）。
- 区域连接靠位置：`ship.json` 的 `zones` 顺序 + 每个区的 `row0` 让相邻区首尾相接，`entry` 是共用墙上的门；
  没有链接字段。训练关不在网格上，用 `exit` 标记切换（`to` 目标区、`form` 到达形态、`reset`、`after_unlock`）。
- 控制台联动：`zone.console.opens` = 门 id 列表，加 `"next_entry"` 表示下一区入口水密门；没有这个
  键时 = 下一区入口 + 所有出口门（`ZoneDefs.console_targets`）。
- 门：`style`（plain / watertight / frame）、`state`（open / closed / ajar / locked）、`needs_hands`、
  `lamp`，以及 `w/h/sill/leaf/frame/window/open_angle/hinge/auto_close`。旧文件里的 `kind` 读取时自动换算。
- 船员：`role` 是自由标记（`gate` 等），`stats` 覆盖 `Crew.PROFILES`（hp、speed、burst、aim…）。
- 画到地图外会自动扩图（行方向），`ed.ops.extend_grid(cells)` 是底层；左右不超船体 16 格。

## exec 脚本

代码是 `func run(api: AgentApi, ed: MapEditor) -> Variant` 的函数体，用 `return` 返回结果，
`api.log()` 打印。整段是一步撤销；报错时自动回滚（`keep_on_error` 保留）。

```gdscript
# 沿北墙每隔 1.5 m 放一个货架（4 个），返回它们的 id
var ids := []
for i in 4:
	ids.append(api.add_item("shelf", [-12.0 + i * 1.5, -4.5, -57.7], 0.0, 1, {w = 1.4, fill = "boxes"}))
api.refresh()                     # 同一段里要截图时先重建预览
return ids
```

可用：`api.status() / find({...}) / get_full(ref) / add_item(type, pos, yaw, layer, p) /
set_fields(ref, {...}) / delete([refs]) / paint(layer, cells, brush, room_type) / camera({...}) /
await screenshot({...}) / issues() / log(v) / refresh()`；`api.doc.zone()` 是当前区域的字典
（就是地图文件的数据），`ed` 是编辑器（`ed.preview`、`ed.rig`、`ed.ops`、`ed.select()`…），
以及 `ItemTypes`、`RoomTypes`、`ZoneDefs`、`MapIO`、`MapValidator`。

## 用户说“这里”时

1. 调 `context`：拿到 `camera`（eye/yaw/pitch/forward）、`focus.pos`（准星打到的地方）、`selection` 和截图。
2. 看截图确认位置；放东西用 `scatter {type, count, radius}`（默认 around="view"），或用
   `add_item {type, pos: focus.pos, yaw}`；改选中物就用返回的 ref。
3. 改完 `validate` + 截图给用户看，用户同意再 `save`。

编辑器会自己发现磁盘上的物件 / 房间 / 检查 / agent 命令脚本和 maps/*.json（约 1.5 秒）。改
`scripts/build`、`scripts/editor` 的非命令代码、着色器、场景或新增 `.glb` 需要导入并重启编辑器。

## 常用流程

1. `status` → `screenshot`（游戏渲染太暗就加 `brightness: 2.5`，或 `render: "edit"`）。
2. 改：`add_item` / `update` / `paint`，复杂的用 `exec`。
3. `validate`（问题里有 ref，可以 `select` + `screenshot focus` 去看）。
4. `screenshot` 确认 → 告诉用户 → 用户同意后 `save`。
5. 要看游戏里的效果：`playtest`，然后 `log source=playtest problems=true` 看报错。

新物件类型：在 `scripts/map/items/<分类>/`（交互 interactive、家具 furniture、设施 fittings、
机械 machinery、货物 cargo、装饰 decor、管线 runs、灯光 lights、贴花 decals、特效 fx）写一个
`extends ItemType` 的脚本（参考 `items/cargo/barrel.gd`），然后 `reload`，`catalog text=<id>` 确认，
`add_item` 放出来截图看。带交互的物件在 build 末尾调用
`ItemType.interact(b, pos, yaw, "switch", 碰撞盒, 碰撞盒中心)`（宿主按 E 用）。
用 `godot --headless --path . res://tools/items_audit.tscn` 检查所有物件，或用
`godot --path . res://tools/item_gallery.tscn -- --cat=交互 --out=/tmp/g.png` 摆进展厅看。
房间类型（`scripts/map/rooms/`）、检查（`scripts/map/checks/`）、命令（`scripts/editor/agent/commands/`）同理。

## 项目规矩（用户定的）

- 一个场景只用一种灯光颜色：冷白 `ShipBuilder.LIGHT_COL`，不要红/绿/黄/蓝灯。
- 少反光：不要镜面地板/大面积湿地，材质偏哑光。
- 物件一个脚本一种，自动登记；不要做"规则编辑器"，随机只用于一次性生成普通物件。
- 不要重新运行 `tools/convert_maps.tscn`（会覆盖编辑器里的修改）。
- 用户自己试玩；改完给截图说明，不要替用户决定保存以外的大改动。
