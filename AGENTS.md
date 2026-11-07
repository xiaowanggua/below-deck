# 深舱 Below Deck · 项目说明（给 agent）

这是 Godot 4.7 的第一人称「寄生」恐怖射击游戏：你是从货舱集装箱里爬出来的寄生虫，能钻进
人类身体、冒充船员，也能以宿主形态挥触手攻击。项目里的地图由 JSON 描述，并带一个内置的
3D/2D 地图编辑器（`scenes/map_editor.tscn`），编辑器运行时有供 agent 使用的接口。

> 这份文件是整个项目的说明；`README.md` 是给玩家/开发者的详细文档。Claude Code 通过
> `CLAUDE.md` 自动导入本文件。

## 游戏是什么

* **流程**：标题页 → 教学关（训练甲板：飞扑、攀爬、飞扑寄生、背刺、触手穿刺、木板墙、
  汽油罐、推倒货堆、冲刺、控制台、主动脱离）→ 黑场进入货舱 → 机舱。货舱和机舱是正式战役
  （`campaign`）；生活区、驾驶台、`agent_test` 是可选/演示区域。
* **两种形态**：本体（寄生虫）能爬管道和攀爬点、飞扑（高处对准船员 = 飞扑寄生）、从背后寄生
  人类，但没有手，开不了门/控制台；宿主形态能开门、操作控制台、用 E 使用交互设施（开关、阀门、
  警铃、对讲机…），还能 E 捡起汽油罐（左键投掷）、推倒货堆，攻击会暴露。
* **目标**：货舱→机舱，穿过各区的门（控制台解锁下一区入口），抵达机舱终点即胜利；船员挡路
  但不要求清场。
* **风格**：单一冷白灯光（`ShipBuilder.LIGHT_COL`），少反光、偏哑光；不要红/绿/黄/蓝场景灯。
* **操作**：WASD 移动、Shift 冲刺（约 7 秒体力）、空格（宿主冲刺攻击 / 本体飞扑）、左键（宿主
  横扫，背后自动背刺，拿着汽油罐时投掷；本体长按寄生）、右键（宿主蓄力触手穿刺）、X 长按
  （主动脱离宿主）、E（交互；本体还能进出管道、在攀爬点上下，宿主还能捡汽油罐、推货堆）；
  没有跳跃。手机有浮动摇杆和触屏按钮。

## 目录

| 路径                                  | 内容                                                                                             |
| ----------------------------------- | ---------------------------------------------------------------------------------------------- |
| `maps/ship.json`                    | 区域列表、战役顺序、教学关、整船网格参数                                                                           |
| `maps/zones/<id>.json`              | 每个区域的网格、房间、门窗楼梯、管道口、船员、物件（地图的正本）                                                               |
| `maps/prefabs/`                     | 编辑器保存的预制件                                                                                      |
| `scripts/map/`                      | 数据层：`items/`（一物一脚本）、`rooms/`、`dressers/`、`checks/`、`map_io.gd`、注册表                             |
| `scripts/build/`                    | 运行时建造：`kit.gd` 几何、`layout.gd` 房体、`props.gd` 道具、`mat_lib.gd` 材质、`ship_builder.gd`、`exterior.gd` |
| `scripts/fx/`                       | 运行时设备/效果：舱门、管道格栅、控制台、闪烁灯、天气、交互物件部件                                                             |
| `scripts/editor/`                   | 地图编辑器（UI、工具、拾取、相机、agent 接口）                                                                    |
| `scripts/core/`                     | `game.gd`（全局/启动参数）、`director.gd`（区域流式加载、检查点、胜负）                                                |
| `scripts/actors/`、`scripts/player/` | 船员 AI / 玩家两种形态                                                                                 |
| `shaders/`、`env/`                   | 船体表面着色器、调色、环境                                                                                  |
| `assets/`                           | 角色、模型、贴图、音频（多为 generated 资源）                                                                   |
| `tools/`                            | 测试与验证工具、地图转换器、agent 桥接 CLI                                                                     |

## 跑游戏 / 编辑器

```zsh
# 游戏（带标题页）
"$GODOT" --path .
# 直接进某个区 / 指定位置
"$GODOT" --path . -- --zone=hold --at=x,y,z,yaw
# 地图编辑器
"$GODOT" --path . res://scenes/map_editor.tscn
# 编辑器 + agent 接口（等价，编辑器默认就开接口）
python3 tools/agent/editor_bridge.py launch
```

常用测试（在项目根执行）：

```zsh
godot --headless --path . res://tools/check_scripts.tscn      # 全量编译检查
godot --headless --path . res://tools/build_test.tscn         # 建区 + 导航烘焙
godot --headless --path . res://tools/map_check.tscn          # 地图检查，有错返回 1
godot --headless --path . res://tools/zfight_check.tscn       # 共面 Z 战检查，有问题返回 1
godot --headless --path . -- --qa=res://tools/tutorial_test.gd    # 教学关流程
godot --headless --path . -- --touch --qa=res://tools/touch_test.gd  # 触屏控件
godot --path . --resolution 1600x900 res://scenes/map_editor.tscn -- --qa=res://tools/editor_test.gd --out=/tmp/ed
godot --headless --path . res://tools/items_audit.tscn        # 所有物件类型 + 交互部件
godot --path . res://tools/item_gallery.tscn -- --cat=交互 --out=/tmp/g.png  # 物件展厅截图
```

用户测试时常在做别的事：`--qa=` 运行和 `--freemouse` 不锁鼠标（`--shots=` 本来就不锁）；要开窗口的
截图/测试直接运行 Godot 可执行文件（`"$GODOT" --path . -- …`，不需要画面时一律 `--headless`）；
**不要**用 `open -a <Godot.app>` 走 Steam 的 app 快捷方式启动。
地图 JSON 被脚本改过后，用 `godot --headless --path . -s res://tools/reformat_map.gd -- maps/zones/<id>.json`
重新按编辑器格式保存（diff 友好）。
参考资料（动画手感、灯光氛围）在 `docs/research/`。

## 测试策略（重要）

不要每改一小部分就把所有测试跑一遍；那很慢，也拖慢迭代。按改动大小来：

* **大改动 / 跨系统**（地图格式、`scripts/build` 的 Kit / layout / ship_builder / props / mat_lib、
  玩家/导演/AI、编辑器核心与工具、多文件重构、地图转换）：跑相关的一整套（编译 + build + map
  check + 教学关 + 编辑器测试等）。
* **中等 / 共用代码**（一个 `Props` 函数、一个材质、一个影响多个物件的 prop）：`check_scripts`
  加针对性的构建或展厅截图即可，不必全套。
* **小改动 / 隔离改动**（单个物件脚本、一个模型外观、一个房间类型、文字/文档）：可以**不跑测试**；
  最多跑针对性的一个：新物件用 `item_gallery --ids=…` 或 `items_audit`，地图数据用 `map_check`，
  只有改到控制台/交互逻辑才跑 `tutorial_test`。
* 改了 GDScript 仍然先跑一次 `check_scripts` 确认能编译，但不要习惯性地再叠加其他套件。
* 用户自己会试玩；视觉/手感最终以用户的体验为准，测试只保证不崩、不坏数据。

## 地图格式（简）

* 1 格 = 2 m，世界 X 固定 -16..16（16 列，船宽）；`z = -100 + (row0 + r + 0.5) * 2`。
* 网格字符：`#` 实心、`C` 走廊、`X` 大厅、`K` 大空间、`.` 格栅步道、`O` 挑空、`v` 爬行管道、
  `@` 管道口；小写字母 = 房间（`rooms["层:字母"] = {type}`）。
* `doors` / `windows` / `stairs` / `mouths` / `console` / `entry` / `exit` / `spawn` / `crew` / `items`。
  门现在用 `style`（plain/watertight/frame/planks，planks = 宿主可打破的木板墙）、`state`、`needs_hands`、`lamp` 等独立字段；
  控制台 `zone.console.opens` 列出它打开的门（`"next_entry"` = 下一区入口）。
* 区域连接靠位置：`ship.json` 的 zones 顺序 + `row0` 首尾相接，`entry` 是共用墙上的门；
  训练关用 `exit` 标记切换（`to/form/reset/after_unlock`）。
* 物件 `{id, type, layer, pos, yaw, seed, p}`；关系不存储：放在别的物件顶面就是子物件，
  贴墙就跟着那面墙走。预制件在 `maps/prefabs/`。

## 地图编辑器的 agent 接口

编辑器运行时在 `127.0.0.1` 开 HTTP 接口，端口和令牌在 `.godot/agent_bridge.json`。
MCP：项目根 `.mcp.json` 注册 `below-deck-editor`，工具名 `editor_<命令>`。
CLI：`python3 tools/agent/editor_bridge.py call|exec|shot|launch`。

* 看现场：`status`、**`context`**（相机位置/朝向、准星落点 `focus.pos`、选中物件 + 截图）。
* 改动：`add_item` / `scatter`（默认围绕“这里”）/ `update` / `delete` / `paint`（越界自动扩图）/
  `place`（门、窗、楼梯、控制台、入口、终点、船员）/ `mouth`（管道口朝向）。
* 查：`find` / `get` / `catalog`；验证：`validate`；撤销：`history`；保存：`save`；
  区域：`zones`；试玩：`playtest` + `log source=playtest`；脚本原地执行：`exec`。
* 用户说“这里”时：先 `context` 拿 `focus.pos` 和截图，再 `scatter` 或 `add_item`，截图确认后保存。
* 改动前用 `context` 记下相机（eye / yaw / pitch / layer）；为了检查移动过镜头的话，修完用
  `camera {eye, yaw, pitch, layer}` 回正到用户提出问题时所在的位置、朝向和楼层，别让用户自己找回来。
* 所有改动都在用户眼前的编辑器里、可撤销；**不调用 save 不写进 maps/**。

## 热更新 vs 需要重启（重要）

| 改动                                                                                         | 生效方式                          |
| ------------------------------------------------------------------------------------------ | ----------------------------- |
| `maps/zones/*.json`、`maps/ship.json`                                                       | 约 1.5 秒自动重载；有未保存改动时只提示不覆盖     |
| `scripts/map/` 的 items / rooms / dressers / checks、`scripts/editor/agent/commands`         | 热更新（约 1.5 秒自动重扫/重建）           |
| `scripts/build`、`scripts/fx`、`scripts/actors`、`scripts/core`、`scripts/player`、`scripts/ui` | **需要重启**                      |
| `scripts/editor` 里除 `agent/commands` 外的代码、`shaders/`、`scenes/`、`env/`、`project.godot`      | **需要重启**                      |
| 新增/修改 `.glb` 或贴图                                                                           | **需要导入 + 重启**（运行中的编辑器不能导入新资源） |

**规则：任何可能需要重启编辑器的改动，先告诉用户**（改哪个文件、为什么、要先保存什么），
得到同意后再动手；不要改完才说。重启：用户保存 → `quit` → `launch`（有未保存改动时 `quit`
会拒绝，`force` 只有在用户明确同意时才能用）。新增模型先
`godot --headless --path . --import` 再重启。

## 项目约定（用户定的）

* 一个场景只用一种灯光颜色：冷白 `ShipBuilder.LIGHT_COL`；不要红/绿/黄/蓝场景灯。
* 少反光：不要镜面地板、大面积湿地；材质偏哑光。
* 没有跳跃；冲刺约 7 秒；手机有触屏控制。
* 灯光不能穿墙（`build_test` 会检查下面每一条）：
  * 灯的 `shadow_bias` 不超过 0.02（吊顶板 `ShipLayout.CEIL` 只有 15 cm）：偏移是按米腐蚀遮挡体
    的，调大了隔壁房间的灯会从墙顶/吊顶边缘漏进来。
  * 不用 `light_size`（PCSS）：它的半影搜索会越过 24 cm 的墙，把隔壁的灯漏成一道楔形光；
    点光阴影用 cube，不用双抛物面。阴影参数统一走 `ShipBuilder.shadow_settings()`。
  * 不投阴影的灯会直接穿过墙/甲板。建区后 `LightGuard`（`scripts/build/light_guard.gd`）按网格
    检查：照得到墙后另一个空间的主灯自动开阴影，补光（`fill` 元数据或弱而短的灯）缩短范围；
    低画质砍掉阴影时也改为缩短。新加灯不用手动处理，但别绕开 `ShipBuilder.omni/spot`。
* 灯具自己的灯笼/栏杆/灯泡不投影（`cast_shadow` 关掉、单独成网格）：阴影是清晰的，贴着灯泡几厘米
  的细杆会在整面墙上投出硬黑的十字。
* 一物一脚本、房间/检查/agent 命令也是自动登记；不要做“规则编辑器”（房间内容是普通物件 +
  坐标）；随机只作为一次性生成工具。
* 不要重新运行 `tools/convert_maps.tscn`（会覆盖编辑器里做的地图修改）。
* 改完给截图说明，保存前先让用户确认。
* 改动过程中移动过镜头的话，结束时恢复到用户提出问题时相机所在的位置/朝向/楼层。
* 新增物件优先用程序化几何和现有材质/模型，避免无谓的新资源。

