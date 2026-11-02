---
name: below-deck-map-editor
description: 用运行中的「深舱 Below Deck」地图编辑器（Godot 4）的 agent 接口改地图：看视角截图、放/移/删物件、画房间和管道、放门窗楼梯船员、改门的联动、在编辑器里跑 GDScript、跑地图检查、试玩并读日志、新增物件/房间/检查类型。任何关卡、区域、房间、道具、灯光、船员、门的修改都用它。
---

# 深舱地图编辑器 · agent 指南

编辑器（`scenes/map_editor.tscn`）运行时在 `127.0.0.1` 开接口，端口和令牌在
`.godot/agent_bridge.json`。改动直接发生在用户眼前的编辑器里，每条命令（或一整段 exec）是一步
撤销；**不调用 save 不会写进 `maps/`**。

## 开始之前

1. 用户说“这里 / 这个房间 / 这一角 / 多加几个…” → 先调 **`context`**：相机、准星落点
   `focus.pos`、选中对象、区域楼层 + 视口截图。不要凭猜测放东西。
2. 判断这次改动属于下面的“热更新”还是“需重启”。**凡是可能需要重启编辑器的改动，先告诉用户**
   （要改哪个文件、为什么必须重启、重启前需要先保存），得到同意后再动手，然后重启/请用户重启。
   不要改完才说。
3. 只做用户要的范围；保存前先给截图，让用户确认。

## 热更新 vs 需要重启

| 改动 | 生效方式 |
|---|---|
| `maps/zones/*.json`、`maps/ship.json`（agent 直接写文件） | 约 1.5 秒自动重载；有未保存改动时只提示、不覆盖 |
| `scripts/map/items/**`、`rooms/**`、`dressers/**`、`checks/**`（含新增/删除物件、房间、检查，或改它们的 `params` / `ui` / 外观） | 约 1.5 秒自动重扫并重建，无需重启 |
| `scripts/editor/agent/commands/**`（新增 agent 命令） | 自动重新登记 |
| `scripts/build/**`（Kit、Props、layout、mat_lib、ship_builder）、`scripts/fx/**`、`scripts/actors/**`、`scripts/core/**`、`scripts/player/**`、`scripts/ui/**` | **需要重启** |
| `scripts/editor/**` 里除 commands 以外的代码（面板、工具、拾取、相机、ItemType/字段系统等） | **需要重启** |
| `shaders/**`、`scenes/**`、`env/**`、新增或修改 `.glb` / 贴图 | **需要导入 + 重启**（运行中的编辑器不能导入新资源） |
| `project.godot`、输入映射、导出预设 | **需要重启** |

重启流程（先征得同意）：用户保存好未保存的区域 → `quit` → `launch`。有未保存改动时 `quit` 会拒绝，
除非 `force`（会丢改动，只在用户明确同意时用）。新增 `.glb` 先让 Godot 导入
（`godot --headless --path . --import`）再重启。

## 连接

- **MCP**（推荐）：`.mcp.json` 里的 `below-deck-editor`，工具名 `editor_<命令>`；编辑器没开先 `editor_launch`。
- **命令行**：
  ```
  python3 tools/agent/editor_bridge.py launch | call status | exec 脚本.gd | shot 输出.png '{"focus":"item:i12"}'
  ```
- 原始 HTTP：`POST /call {"command", "params"}`，头 `Authorization: Bearer <token>`。

## 命令速查

| 用途 | 命令 |
|---|---|
| 看现场 | `status` · `context`（相机 + 准星落点 + 选中 + 截图）· `screenshot` |
| 查东西 | `find {kind,type,layer,room,near,radius,text}` · `get ref` · `catalog {what: items/rooms/dressers/checks/materials}` |
| 放 / 改 / 删 | `add_item {type,pos,yaw,layer,p}` · `scatter {type,count,radius,around:"view"}` · `update {ref,set}` · `delete {refs}` |
| 门 / 窗 / 楼梯 / 船员 / 控制台 / 终点 | `place {kind,cell,dir,...}`（门自动放到房间侧） |
| 画结构 | `paint {layer,rect|cells,brush,room_type}`（越界自动扩图）· `mouth {layer,cell,dir}` |
| 视角 | `camera {eye,yaw,pitch,focus,view,render,brightness,layer,cut}` · `select {refs,frame}` |
| 检查 / 历史 / 保存 | `validate {all}` · `history {undo,redo}` · `save` |
| 区域 | `zones {action:list/open/new,id,name,layers}` |
| 运行 / 调试 | `exec {code,label,undo,keep_on_error}` · `playtest {at,from_camera}` · `log {source:editor/playtest,problems}` · `reload` |
| 其他 | `help` · `quit {force}` |

截图游戏渲染偏暗时加 `brightness: 2.4` 或 `render: "edit"`；2D 截图不传 target 时默认框住整个区域。

## 坐标与数据

- 1 格 = 2 m。格子 (列 c, 行 r) 中心：`x = -16 + (c+0.5)*2`，`z = -100 + (row0 + r + 0.5)*2`。
  `paint` 用层内行号（不含 row0）。每层有楼板高度 y（货舱 -9 / -4.5 等）。
- yaw：0 看船首（-Z），180 船尾（+Z），90 左舷（-X），-90 右舷（+X）。物件本地 +Z 是正面，原点在地面。
- 网格字符：`#` 实心 `C` 走廊 `X` 大厅 `K` 大空间 `.` 格栅步道 `O` 挑空 `v` 爬行管道 `@` 管道口；
  小写字母 = 房间（`rooms["层:字母"]={type}`）。管道口要正好挨一格地板，否则在 `mouths["层,列,行"]` 给朝向。
- ref：`item:i12` `crew:c3` `door:d2` `window:w1` `stairs:s1` `room:1:a` `cell:1,4,20` `console` `entry` `exit` `spawn`。
- 关系靠位置推算：放在物件顶面 = 子物件（一起移动）；贴墙 = 跟着那面墙（拉伸房间时）。
- 区域连接靠位置：`ship.json` 的 zones 顺序 + 各区 `row0` 首尾相接，`entry` 是共用墙上的门；训练关用
  `exit` 标记切换（`to/form/reset/after_unlock`）。控制台联动 `zone.console.opens`（门 id，`"next_entry"`
  = 下一区入口）；不写时 = 下一区入口 + 所有出口门。
- 门：`style`（plain/watertight/frame）、`state`（open/closed/ajar/locked）、`needs_hands`、`lamp`、
  `w/h/sill/leaf/frame/window/open_angle/hinge/auto_close`。船员：`role` 自由标记、`stats` 覆盖档案。
- 左右固定 16 格（船体宽），前后可画到地图外自动扩图。

## exec 脚本

`code` 是 `func run(api: AgentApi, ed: MapEditor) -> Variant` 的函数体；`return` 返回结果，
`api.log()` 打印。整段一步撤销，出错默认回滚（`keep_on_error` 保留）。

```gdscript
# 沿北墙每 1.5 m 放一个货架，返回 id
var ids := []
for i in 4:
	ids.append(api.add_item("shelf", [-12.0 + i * 1.5, -4.5, -57.7], 0.0, 1, {w = 1.4, fill = "boxes"}))
api.refresh()          # 同一段里要截图时
return ids
```

常用：`api.context() / focus_point() / find() / get_full(ref) / add_item / scatter / set_fields / delete /
paint / camera / await screenshot / issues / log / refresh`；`api.doc.zone()` 是当前区域数据；
`ed` 有 `preview / rig / ops / select()`；全局有 `ItemTypes / RoomTypes / Dressers / MapValidator / ZoneDefs / MapIO`。

## 用户说“这里”时

1. `context` → 读 `camera`、`focus.pos`、`selection`、截图确认位置。
2. `scatter {type, count, radius}`（默认 `around="view"`）或 `add_item {pos: focus.pos}`。
3. `validate` → 截图给用户 → 同意后 `save`。

## 配方

- **改地图**：`context`/`screenshot` 看 → `paint` / `add_item` / `place` / `update` → `validate` → 截图 → 用户同意 `save`。
- **新物件类型**（热更新）：在 `scripts/map/items/<分类>/` 写一个 `extends ItemType` 脚本（参考
  `items/cargo/barrel.gd`），一个文件一个物件。`_init()` 填 `id/name/cat/mount/params/ui/box`，实现
  `build(b,pos,yaw,p)`；只用 Kit + 现有材质，不加 Tripo/新贴图。分类：交互 interactive、家具 furniture、
  设施 fittings、机械 machinery、货物 cargo、装饰 decor、管线 runs、灯光 lights、贴花 decals、特效 fx。
  做完等自动重载（或 `reload`），`catalog text=<id>` 确认，`add_item` 截图，跑
  `godot --headless --path . res://tools/items_audit.tscn`，或用
  `godot --path . res://tools/item_gallery.tscn -- --cat=<类> --out=/tmp/g.png` 看。
- **交互物件**：在 `build()` 末尾 `ItemType.interact(b, pos, yaw, kind, 碰撞盒, 碰撞盒中心)`；
  kind = switch/alarm/keypad/intercom/valve/fire/winch/hoist。宿主按 E 有声音、状态灯和开关信号；
  本体没有手。用真实交互，不要只放标记。
- **新房间类型**：`scripts/map/rooms/` 一个 `extends RoomType`（材质、门默认值、可选 `furnish`）。
- **新检查**：`scripts/map/checks/` 一个 `extends MapCheck`，`run(ctx)` 返回 `issue(...)`。
- **新 agent 命令**：`scripts/editor/agent/commands/` 一个 `extends AgentCommand`（自动登记）。
- **新编辑器属性**：改物件脚本的 `params/ui` 是热更新；改 `ItemType`、字段控件、检查器面板、
  工具、拾取、相机、布局构建器则是“需要重启”（先告诉用户）。
- **新模型 / 场景**：`assets/models/*.glb` 需要导入 + 重启（先告诉用户）；场景同理。

## 项目规矩（用户定的）

- 一个场景只用一种灯光颜色：冷白 `ShipBuilder.LIGHT_COL`，不要红/绿/黄/蓝灯。
- 少反光：不要镜面地板或大面积湿地，材质偏哑光。
- 物件一个脚本一种，自动登记；不要做“规则编辑器”；随机只用于一次性生成普通物件。
- 不要重新运行 `tools/convert_maps.tscn`（会覆盖编辑器里的修改）。
- 用户自己试玩；改完给截图和说明。
