![深舱 Below Deck](docs/cover.jpg)

# 深舱 Below Deck

Godot 4.7（Forward+ / Jolt）。主场景：`scenes/main.tscn`。远洋货轮上的第一人称寄生怪物游戏：以血肉本体潜入、夺舍船员、用宿主的触手横扫，穿过货舱、抵达机舱的终点。船员会挡路，但不必杀光。

## 操作
| 键 | 本体（血肉） | 宿主 |
|---|---|---|
| WASD / 鼠标 | 贴地爬行 / 视角 | 行走 / 视角 |
| Shift | 快速爬行（会被 7 m 内的船员听到） | 奔跑 |
| 空格 | 飞扑：随时向前约 3.5 m（消耗 25% 体力）；在高处对准船员可飞扑寄生 | 冲刺攻击：向前 12 m（消耗 60% 体力），落地自动横扫并击倒目标 |
| 左键 | 对准船员按住 1.5 秒夺舍：只要对方没有正面看着你就行（0.4 秒后贴附，之后中弹也不会被甩掉；旁观者会开火并在之后围攻新宿主） | 按住瞄准，松开横扫（100°、3.8 m，范围内全部命中）；从背后 2 m 内自动变背刺，一击必杀；拿着汽油罐时投掷 |
| 右键 | — | 按住蓄力触手穿刺（0.6 秒蓄满，15 m 一击必杀，发射消耗一条手臂），松开射击；提前松开 = 取消 |
| Q | — | 取消蓄力 / 瞄准 |
| X（长按 0.5 秒） | — | 主动脱离宿主（宿主身体成为尸体；没暴露时当着船员脱离，看见的人会立刻开火） |
| Esc | 暂停菜单：继续 / 重开到存档点 / 回到标题 / 退出 | 同左 |
| E | 进出管道、在攀爬点上下、推开普通门 | 开舱门；按住 2 秒操作控制台；捡起汽油罐、推倒货堆、使用交互设施（被攻击时都不行） |
| R | 死亡后从检查点重来 | |
| H / L / F9 / F11 / F12 | HUD / 遮幅 / 画质 / 全屏 / 截图 | |

## 触屏（安卓）
![触屏控件](docs/touch.jpg)

`Game.touch` 在移动端自动打开（`OS.has_feature("mobile")`），桌面上加 `--touch` 可以预览。控件由 `scripts/ui/touch_controls.gd` 矢量绘制，无文字，和 HUD 同一套线条语言，**平时不占用屏幕**：

- **左半屏任意位置按下**：摇杆就在手指下出现，松手淡出，静止时屏幕上什么都不画。
- **右半屏拖动**：转视角（比鼠标略快，`look_scale`）。
- **右下大键**：按当前状态变——本体对着船员按住是夺舍；宿主按住瞄准、松开横扫（背后自动变背刺，拿着汽油罐则投掷）；面前有门 / 管道 / 攀爬点 / 控制台 / 汽油罐 / 货堆时变成操作键（控制台按住时外圈走进度）。
- **大键左侧小键**：疾跑，点一下切换（键会亮着）——按住的话右手拇指就没法同时转视角了。**大键上方小键**：冲刺 / 飞扑，两种形态都有，体力不足时变暗；宿主时另有蓄力穿刺和主动脱离两个长按键，按住时外圈显示进度。
- **左上角**暂停；安卓返回键打开暂停菜单（标题页按返回则退出）。
- 死亡后**点屏幕任意处**从检查点重来。
- 触屏模式下 HUD 不再画鼠标 / E / R 的按键提示。

输入不是模拟按键，而是走 `Player` 的虚拟输入层（`touch_press` / `touch_release` / `touch_stick` / `look`），与真实键鼠 OR 在一起，所以两种设备共用同一套游戏逻辑。

### 移动端性能
- 手机上 `Game.quality` 默认 **0（快）**：关掉 SDFGI / SSIL / SSR / SSAO / 体积雾 / TAA（改用 FXAA），阴影距离 7 m，阴影图集 2048，渲染缩放 0.6，3D 缩放用双线性代替 FSR。
- 物理帧率降到 60 Hz。
- 暂停菜单里加了**画质**一项，可在 低 / 中 / 高 之间切换（桌面上 F9 仍然有效）。
- 灯光组 `_all_lights` 改为每次进入区域时重新收集，流式加载出来的灯才会跟着画质改阴影距离（之前只有开局就存在的灯受影响）。

### 导出 APK
```bash
godot --headless --path . --export-release "Android" build/android/BelowDeck-release.apk
godot --headless --path . --export-debug   "Android" build/android/BelowDeck.apk
```
- 只要 JDK 17 + Android `build-tools`（其中只用 `apksigner`），**不需要**完整 SDK、NDK 或 sdkmanager。`build-tools/36.1.0` 解压到 `~/Library/Android/sdk/build-tools/`，再放一个 `platform-tools/adb` 占位文件即可（Godot 只检查它存在）。
- 编辑器设置里的 `export/android/android_sdk_path` 和 `export/android/java_sdk_path` 必须填；`ANDROID_HOME` / `JAVA_HOME` 都不生效。
- `project.godot` 里的 `rendering/textures/vram_compression/import_etc2_astc=true` 是 Android 导出的硬性要求；打开后每张贴图会多导出一份 ETC2/ASTC（`.import` 文件会跟着变）。
- 签名用 `build/android/debug.keystore`（`keytool` 生成，`build/` 已在 `.gitignore` 里）。对外发布前换成自己的 release keystore。
- 当前配置：只打 arm64-v8a，minSdk 24 / targetSdk 36，横屏 + 沉浸模式，约 200 MB（资源全量打包）。
- 渲染是 Forward+，需要 Vulkan；很老的机器装不了。

## 流程
标题页（开始 / 跳过教程 / 退出）→ 教学关（训练甲板，五个房间：飞扑与攀爬、飞扑寄生、背刺与触手穿刺、木板墙 / 汽油罐 / 货堆、冲刺与控制台脱离；结束后黑场进入货舱，必定是本体状态）→ **货舱(15 人) → 机舱(15 人)**。货舱出口的水密门只有宿主能操作控制台打开；进入机舱即存检查点，身后的门封死。**抵达机舱终点即胜利**——船员只是挡路的阻碍，不必清场。

生活区和驾驶台的地图也在 `maps/zones/` 里，但不在 `maps/ship.json` 的 `campaign` 列表中，所以不进正式流程；可以用 `-- --zone=accommodation` 单独进入，或在地图编辑器里试玩。

## 规则要点
- 血量：本体能挨 5 枪（命中率 30%），宿主 15 枪（命中率 70%），两者分开计算；静止几秒后缓慢回血，最多回到一半；低血量时屏幕边缘出现血肉侵蚀和心跳。
- 宿主：不攻击就不会被认出；横扫不再扣宿主血，两下横扫杀死任何船员（伤害取目标最大血量的一半，至少 60）；从背后 2 m 内、±60° 左键自动背刺，一击必杀。被攻击时（中弹后 2.5 秒内，或有人正朝你开枪）不能开门、不能操作控制台。
- 暴露：打中后还有活人站着、或被旁观者看见，宿主就暴露（持续到换宿主）；一击秒杀且没人看见、挥空且没人看见都不暴露。亲眼看见攻击的人直接开战；其他人隔着 6 m、±60° 看见暴露的宿主时开始辨认（约 2 秒，越近越快，看不见时回落），读满后开火并喊人。
- 冲刺与穿刺：空格冲刺 12 m（60% 体力），落地自动横扫并击退、击倒目标；右键按住 0.6 秒蓄触手穿刺，15 m 一击必杀，发射即消耗一条手臂（先右后左），两条都用完宿主身体报废。出手时可以移动（60% 速度）和转视角。
- 主动脱离：长按 X 0.5 秒；宿主被打死会自动脱体；在没暴露时当着船员脱离，看见的人立刻开战。
- 本体：空格飞扑约 3.5 m（25% 体力），随时可以用来赶路；在高处（比目标高 1.3 m 以上、水平 7 m 内、视线通畅）对准船员会变成飞扑寄生。攀爬点按 E 上下（船员不会爬，也基本不抬头）；比船员眼睛高 0.6 m 以上时，只有 2.5 m 内、正前方 ±60° 才会被发现。
- 汽油罐与货堆：宿主按 E 捡起汽油罐，左键投掷；砸中伤人，落地破裂起火、约 2 秒后爆炸（4.5 m 内秒杀，靠太近玩家也会受伤），火区持续伤害。面对可推倒的货堆按 E，货堆向前倒下，正面砸中致死、边缘击倒，响声会引来人。
- 木板墙：门的一种（`style = "planks"`）。普攻 2 下或冲刺 / 穿刺 1 下打破；破板时压在后面的船员会被隔板直接秒杀，声音引来人；船员不会自己拆，打破后照常通行。
- 船员类型：水手（冲锋、连射散）、轮机员（标准）、水手长（耐打、慢、单发重）、大副（远距离精准单发）、女水手（不停侧移、射速快）、厨师（贴近压制）。
- 船员感知本体：正前方 20° 内 5.5 m、两侧 60° 内 2.6 m、身边 1.3 m；警戒满后响警报，原地准备 1.5 秒才开枪（宿主第一次出手时 2.5 秒）；本体钻进管道 2 秒后追捕者放弃目标。
- 感知：15 m 内被墙挡住的活船员显示为白色人形轮廓线。
- 打开的大门 / 教程里的控制台会高亮，并在屏幕上标出方向和距离，走过后消失。

## HUD（除教学关提示外不出现文字）
- 准星：本体为三点呼吸准星；可夺舍时出现钩爪环和鼠标图标；不可夺舍时显示原因图标。宿主：横扫能命中时出现鼠标图标，被攻击时对着门显示红色禁止图标。
- 准星外环：注意你的船员方向弧（白→红），举枪瞄你时红色三角；快速爬行的声纹；体力弧（宿主时带扑击消耗刻度）。
- 宿主：手臂图标、枪套、伪装面具（有人认出你时裂开）+ 生命环；左侧冲刺 / 飞扑图标随体力充满后发亮；瞄准时显示横扫扇形，右键蓄力时准星收拢并标出穿刺目标，长按 X 显示脱离环。
- 本体受伤后左下角显示五个血肉囊（剩余可挨枪数）。右上：剩余船员数 + 区段进度。管道内：屏幕边缘箭头指向同一管道的其他出口。

## 结构
- `maps/ship.json` 区的列表、正式流程顺序（`campaign`）、教学关；`maps/zones/<id>.json` 每个区一份地图（格式见下文）；`maps/prefabs/` 编辑器保存的预制件。
- `scripts/build/zones.gd`（`ZoneDefs`）读入地图并提供查询；`scripts/map/map_io.gd` 负责 JSON 读写。
- `scripts/build/layout.gd` 按地图生成：墙体为"格点立柱 + 墙段"（避免共面 Z-fighting），墙从楼板下沿砌到上层楼板（封住缝隙防漏光），区与区相邻的墙各建半厚；楼板、门窗、楼梯、栏杆、爬行管道（含格栅与漏光），然后逐个建出地图里的物件。
- `scripts/map/items/**` 每种物件一个脚本（113 种，分类：交互、家具、设施、机械、货物、灯光、管线、贴花、装饰、特效、模型、玩法）；其中 `交互` 类的物件带一个 `ItemInteract` 工作部件，宿主按 E 能开关、发声、亮灯（本体没有手）；`玩法` 类是本体用的攀爬点 `climb_point`、高处窄梁 `walk_beam`、可投掷汽油罐 `gas_can`、可推倒货堆 `topple_stack`；`scripts/map/rooms/` 每种房间类型一个脚本（材质、门的默认值，以及编辑器"按类型自动摆一次"用的摆法）；`scripts/map/dressers/` 走廊管线、货舱走道这类一次性布置工具；`scripts/map/checks/` 每条地图检查一个脚本。四个文件夹都是自动登记：放进去就能用。
- `scripts/editor/**` 地图编辑器（见下文）；`exterior.gd` 船体、甲板集装箱、船艏。
- `scripts/core/director.gd` 区域流式加载、检查点、噪声与目击判定、失败/胜利。
- `scripts/actors/crew.gd` 船员 AI（工作/巡逻、确认度、疑惑、调查、戒备、搜索、战斗、查看管口、对宿主起疑）；`crew_body.gd` 角色、动画树、手枪/枪套、寄生纹理与断臂；`crew_modifier.gd` 头部注视、挣扎颤动、手臂消耗。
- `scripts/player/player.gd` 两种形态的控制；`viewmodel.gd` 第一人称血肉触须 / 宿主手臂与甩出的触手（每帧程序化生成）。
- `scripts/ui/hud.gd` 全部 HUD 图形为矢量绘制。
- 画面：`shaders/ship_surface.gdshaderinc` 是所有船体材质共用的着色器（贴图 + 按真实楼层高度计算的墙脚污渍、零星锈迹、成片的掉漆、墙裙色带）；材质参数在 `scripts/build/mat_lib.gd` 的 `DEFS`；`env/ship_environment.tres` 环境（不开屏幕空间反射）；`shaders/postfx.gdshader` 调色、暗角和颗粒。

## 地图编辑器
项目里的独立场景，3D 为主，可切换 2D 俯视。看到的就是游戏里的程序化模型和船员。

**启动**：`godot --path . res://scenes/map_editor.tscn`，或者 `godot --path . -- --mapeditor`。编辑的是 `maps/` 下的文件，Ctrl+S 保存所有改过的区。导出的游戏包里不含编辑器。

**界面**：左边三个页签（大纲：按楼层、房间和父子关系分组；素材：拖进视口放置；预制件）；中间视口；右边属性面板（选中物件的参数、"挂接"一栏显示它放在谁上面、贴着哪面墙）；底部状态栏，点"问题""历史"打开抽屉。

**操作**（F1 可随时查看）：
- V 选择 / 移动，R 旋转，B 画空间（按 2 m 格画房间、走廊、挑空），P 画路径（管道、线槽、栏杆、巡逻路线；回车结束）。散布笔刷和阵列复制在工具栏上。
- 3D 是自由飞行的镜头（类似创造模式，可以穿墙）：按住右键转视角，WASD 移动，E / 空格上升，Q / C 下降，Shift 加速；滚轮朝光标方向前进后退，按住右键时滚轮调飞行速度；中键拖动平移；Alt+左键绕视图中心旋转。鼠标在视口上时这些键才控制镜头，在输入框里打字不受影响。
- 2D 俯视：右键或中键拖动平移，WASD 平移，滚轮缩放。
- Tab 切换 3D / 2D，PageUp / PageDown 换楼层（3D 游戏渲染下镜头跟着上下一层，飞到哪层就自动算哪层），F 框住选中（单个物件从正面看，被墙挡住会换个方向）。
- 拖动物件移动；选中后用 **X / Y / Z 三根箭头**沿单轴拖动（类似 Godot / Unity），按住 Ctrl 临时关闭吸附；**Shift+拖动**上下调高度（墙挂、吊顶物件也行）；拖黄色手柄改尺寸（货架宽度、管道端点、房间边界）；方向键微调，Alt 细调。放置时 R 旋转 90°，Shift 连续放。
- Ctrl+Z / Ctrl+Shift+Z 撤销重做，Ctrl+D 复制，Del 删除，按住 Ctrl 临时关闭吸附。
- F5 从出生点试玩，Shift+F5 从镜头下方试玩：在独立窗口里运行，包含未保存的修改。

**吸附与挂接**：结构固定按 2 m 格；物件可以吸附网格（步长可调）、地面或其他物件顶面、其他物件边缘、墙面。放在别的物件上面就成为它的子物件（移动桌子时工具箱跟着走），贴墙放置就记住贴的是哪面墙（拉伸房间时墙上的东西跟着移动）。

**爬行管道**：「画空间」（B）选「爬行管道」「管道口」画笔，按住沿路径拖。3D 里管道透过墙显示（视图里可关），点墙脚就能选中；属性面板显示这段管道连着几个管道口、设置管道口朝哪边开、在管道 / 管道口 / 实心之间转换。

**控制台联动**：选中控制台，在「联动」里勾选它操作完成后打开哪些门（包括下一区的入口水密门），视口里用黄色虚线连到这些门；选中门也能勾「由本区控制台打开」。门可以设成「锁着」，只能由控制台打开。不勾任何东西时保持原来的规则（下一区入口 + 所有出口门）。

**门**：类型（普通门 / 水密门 / 门框 / 木板墙）、状态（开 / 关 / 半开 / 锁着）、宽度和门叶材质在面板上直接改；"更多设置"里有高度、门槛、门框材质、门叶窗、开门角度、铰链左右、自动回关、需宿主双手打开、门顶灯。水密门锁着时用控制台联动打开；木板墙（`style = "planks"`）挡住通路，宿主普攻 2 下或冲刺 / 穿刺 1 下打破。旧地图里的"舱门 / 出口门"类型会在读取时自动换算成这些字段。

**窗和楼梯**：窗可调宽、高、窗台高度（舷窗调半径）；楼梯可调长度、宽度、台阶高和栏杆（两侧 / 单侧 / 没有）。

**高度**：吸附菜单里的「高度」控制吊顶物件是否自动贴天花板、墙板是否用标准挂高；关掉后高度自由。选中物件后按住 **Shift 拖动**可以上下移动（墙挂和吊顶的灯也可以），属性面板的「位置 Y」就是高度。墙上的灯可以用「壁挂日光灯」（高度可调）或「笼灯」。

**门、窗、楼梯、船员**都是独立物体，直接放置并在属性面板改参数；选中船员会显示视野锥（按墙体遮挡画出），可拖动巡逻点，"预览巡逻"让一个圆点按船员步速走一圈。

**渲染**：3D 默认是游戏渲染：游戏的环境、灯光、雾和调色，墙到顶、有天花板，所有楼层都建出来，看到的和游戏里基本一样；打开编辑器时镜头站在出生点。按 Z 切换到编辑光照（明亮平光 + 半高剖切，方便看布局），再按一次切回。游戏渲染太暗时用 [ ] 键（或视图里的「亮度」）提亮暗处，×1 和游戏一样。2D 默认编辑光照。

**视图**（工具栏右侧"视图"）：墙体全高 / 半高 / 轮廓剖切，编辑光照 / 游戏光照，网格（默认关闭，G 键开关；2 m 结构格很淡，放置和拖动时光标周围显示吸附步长的细格），灯光照亮范围（选中的灯总是显示），视野锥、巡逻线、房间名，逐层显示（视图里每个楼层单独勾选，另有“全部 / 只看当前层”；隐藏的楼层不参与建造和拾取）。

**预制件**：选中一组物件后点"存为预制件"，以后从预制件页签整组放下；整间房间也可以存，放进大小不同的房间时贴墙的东西会对齐到新墙上。

**随机只用来"生成一次"**：散布笔刷、阵列、随机微调（选中的物件各挪几厘米、转几度）、"工具"菜单里的走廊设施 / 步道笼灯布置、选中空房间时的"按类型自动摆一次"（用房间类型脚本里的摆法），结果都是普通物件和坐标，生成后随意修改，不会再变。

**画到地图外**：「画空间」拖出当前地图范围时会自动扩图：往后画会加行；往前画会在顶部加行并整体下移地图（`row0` 和所有行号一起平移），已有东西的世界位置不变。整个扩图是一步撤销。左右方向船体固定 16 格（32 m），超出船宽的格子会提示并跳过。

**检查**：编辑时自动运行 `scripts/map/checks/` 下的所有检查（物件伸进墙体、挡门、挡住管道口、房间没有门、楼梯落脚点、船员站位等），问题以图钉标在视口里；在状态栏的"问题"抽屉中点击一条即可选中并框住对应物件。

## Agent 接口
编辑器运行时在 `127.0.0.1` 上开一个只接受本机连接的 HTTP 接口（端口和随机令牌写在 `.godot/agent_bridge.json`，编辑器关闭时删除；`--no-agent` 启动可关掉），让 agent 在不关闭编辑器的情况下看画面、改地图、跑 GDScript、调试：
- **MCP**：项目根目录的 `.mcp.json` 注册了 `below-deck-editor`（`python3 tools/agent/editor_bridge.py mcp`），每个命令是一个 `editor_<命令>` 工具，截图直接返回图片；编辑器没开时用 `editor_launch` 启动。
- **命令行**：`python3 tools/agent/editor_bridge.py call status`、`… exec 脚本.gd`、`… shot 输出.png '{"focus": "item:i12"}'`、`… launch`。
- **项目说明书**：`AGENTS.md` 写了游戏是什么、目录、测试命令、热更新/重启规则、地图格式和编辑器命令表（Claude Code 会通过 `CLAUDE.md` 自动读入）。
- 命令（`scripts/editor/agent/commands/`，一个脚本一个，自动登记）：status、context（当前视角：相机 / 准星落点 / 选中 / 截图）、scatter（在“这里”撒一把物件）、screenshot、exec（在编辑器里执行 GDScript，整段一步撤销，出错回滚）、find、get、catalog、add_item、update、delete、paint（画到地图外会自动扩图）、place（门 / 窗 / 楼梯 / 控制台 / 入口 / 终点 / 船员）、mouth（管道口朝向）、select、camera、validate、history、save、zones（列出 / 打开 / 新建）、playtest（游戏输出用 log source=playtest 看）、log、reload（改了 `scripts/map/**` 后热重载）、help、quit。
- 所有修改都在用户眼前的编辑器里发生、可以撤销，不调用 save 不会写进 `maps/`。编辑器关闭时会一并关闭它启动的试玩游戏。
- **“这里”怎么理解**：用户说“这里多放点油桶”时，agent 先调 `context` 拿到相机、准星落点（`focus.pos`）和截图，再用 `scatter`（`around="view"`）或 `add_item`（pos = focus.pos）来放。
- **实时载入外部修改**：编辑器盯着 `scripts/map/items|rooms|dressers|checks`、`scripts/editor/agent/commands` 和 `maps/*.json`，agent 或别的工具改了文件后约 1.5 秒内自动重扫并重建；地图文件在没有未保存改动时自动重新载入（有未保存改动只提示，不覆盖）。改构建器、编辑器自身 UI / 工具、着色器、场景或新增模型需要重启编辑器（Godot 不能在运行时替换这些脚本或导入新资源），检测到时会提示；文件菜单也有“检查外部修改”。

## 地图格式
`maps/zones/<id>.json`：
- 区域之间的连接由位置决定：`ship.json` 里 `zones` 的顺序 + 每个区域的 `row0` 让相邻区域在整船网格上首尾相接，`entry` 是共用墙上的那扇门。没有"链接字段"。训练关不在船体网格上，用 `exit` 终点标记（`to`）切换区域。
- `layers`：每层的 `y`（楼板高度）、可选的 `h`（层高）和 `rows`（网格，1 格 = 2 m，行号从 `row0` 往船尾数）。字符：`#` 实心 `C` 走廊 `X` 甲板 `K` 大空间 `.` 走道格栅 `O` 挑空 `v` `@` 爬行管道，小写字母是房间（`rooms` 里以 `"层:字母"` 为键给出类型）。
- `doors`：所在格、朝向，加 `style`（plain / watertight / frame / planks）、`state`、`needs_hands`、`lamp`，以及 `w`、`h`、`sill`、`leaf`、`frame`、`window`、`open_angle`、`hinge`、`auto_close`（用不到的键就不写）。`planks` 是可打破的木板墙。
- `windows` / `stairs`：所在格、朝向和参数（窗 `w/h/sill` 或舷窗 `r`；楼梯 `len/w/step/rails`）；`mouths` 管道口的开口朝向；`console`（可带 `opens`：操作完成后打开的门 id，`"next_entry"` = 下一区入口）、`entry`、`exit`（`to` 目标区域、`form` 到达形态、`reset` 重置击杀、`after_unlock`）、`spawn`；`crew`（层、格、朝向、模型、动作、可选巡逻点）；`tips` 教学提示。
- `crew`：`{id, l, c, off, yaw, model, anim, patrol, seat?, role?, stats?}`；`role` 是自由标记（如 `gate`、`guard`），`stats` 覆盖模型档案里的血量 / 移速等。
- `items`：每行一个 `{id, type, layer, pos, yaw, seed, p, parent?, anchor?}`。`type` 对应 `scripts/map/items/` 里的脚本，`p` 是该物件的参数（没写的取类型默认值），`seed` 固定该物件自己的随机细节，所以改动别处不会让它变样。

## 扩展
- **可交互物件**：放在 `scripts/map/items/interactive/`，在 `build()` 最后调用 `ItemType.interact(b, pos, yaw, kind, 碰撞盒, 碰撞盒中心, {on = true})`（kind：switch / alarm / keypad / intercom / valve / fire / winch / hoist）。会得到一个宿主能用 E 操作的碰撞体、状态灯、点击声和开关状态（`ItemInteract` 节点，挂在 `interactable` 组，本体没有手用不了）。以后的控制台、任务逻辑可以直接找这些组。
- **物件画廊**：`godot --path . res://tools/item_gallery.tscn -- --cat=交互 --out=/tmp/g.png`（或 `--ids=barrel,crate`）把所有物件摆在展厅里截图，用来检查新物件是否正常。
- **新物件**：在 `scripts/map/items/<分类>/` 新建一个脚本，`extends ItemType`，在 `_init()` 里填 `id`、`name`、`cat`、`mount`（floor / wall / ceiling / surface）、`params`（默认参数）、`ui`（属性面板字段）、`box`（尺寸，可引用参数名）、`handles`（可拖动的参数），实现 `build(b, pos, yaw, p)`。编辑器素材栏和游戏会自动识别。参考 `items/cargo/barrel.gd`。
- **新的门行为**：门已经是 `style` + `state` + `needs_hands` 等独立字段；要加新的行为（比如刷卡门），在 `layout.gd` 的 `_doors()` 里按字段建门，并给门节点挂一个组，游戏侧按组处理。
- **新房间类型**：`scripts/map/rooms/` 新建 `extends RoomType` 的脚本，设 `id`、`name`、`color`、`floor`、`wall`、`door`；可选的 `furnish(rb, f)` 写"按类型自动摆一次"的摆法（`RoomBox` 分配墙面空位，`Furnisher.emit` 产出物件）。变体可以 `extends` 另一个房间脚本再调用 `super()`。
- **新检查**：`scripts/map/checks/` 新建 `extends MapCheck` 的脚本，`run(ctx)` 返回 `issue(...)` 列表。
- **新增模型 / 场景**：把 `.glb` 放进 `assets/models/` 后需要让 Godot 导入（`godot --headless --path . --import`）并重启编辑器，运行中的编辑器不会自动导入新资源；场景（`scenes/*.tscn`）同理。
- **新 agent 命令**：`scripts/editor/agent/commands/` 新建 `extends AgentCommand` 的脚本（`id`、`description`、`params`、`run(api, p)`），MCP 工具列表会自动出现。
- **新编辑器工具**：`scripts/editor/tools/` 新建 `extends EdTool` 的脚本（`id`、`name`、`key`、`order`，按需实现 `input`、`draw_gizmo`、`draw_overlay`、`options`）。
- **新材质**：在 `MatLib.DEFS` 加一行（贴图集 + 着色器参数）。

## 素材
- 船员：6 个 Tripo 生成并绑骨（Unreal 骨骼规格）的角色 `assets/characters/crew_*.glb`（已用 `tools/glb_rotate.py` 把朝向从 +X 转到 +Z）；动画来自 Quaternius Universal Animation Library 1/2（CC0），导入时通过 `ue_bonemap.tres` / `crew_bonemap.tres` 重定向到 Godot 人形骨架。
- 道具：12 个 Tripo 模型（手枪、叉车、缆绳、工具箱、气瓶车、办公椅等），加上早先的 10 个。本阶段共用 19/30 个模型额度。
- 贴图 ambientCG（CC0），音效 Freesound / Kenney（CC0，见 `assets/audio/CREDITS.md`）；本阶段新增的 23 个音效（爆炸、火焰、木板、木箱、背刺、触手穿刺、爪子、推倒等）在 `assets/audio/sfx/`。

## 测试工具
- `godot --path . -- --qa=res://tools/tutorial_test.gd`：教学关流程测试，走完五个房间的每个新动作（飞扑、攀爬、飞扑寄生、背刺、触手穿刺、木板墙、投掷汽油罐、推倒货堆、冲刺、控制台、主动脱离）。`-- --playtest`：正式关卡流程测试（夺舍 → 宿主按控制台开门 → 空挥不扣血 → 从正面两下横扫杀敌 → 背刺一击必杀 → 换区 → 被打死才脱体 → 管道进出 → 被识破击毙 → 检查点）。`--headless` 也能跑。
- `godot --headless --path . -- --touch --qa=res://tools/touch_test.gd`：触屏控件测试（浮动摇杆、视角、通用键夺舍与横扫、疾跑 / 冲刺 / 蓄力 / 脱离小键、暂停）。加 `--mobile` 同时检查手机预设（画质 0、60 Hz）。
- `godot --path . -- --cover=输出路径.png`：渲染不带菜单的标题画面作为封面；`--notutorial` / `--nomenu` 跳过教学关 / 标题页。
- `godot --headless --path . res://tools/check_scripts.tscn`：编译检查所有脚本。
- `godot --headless --path . res://tools/build_test.tscn`：建造正式流程的各区并烘焙导航网格，输出耗时。
- `godot --path . -- --allzones --shoteye=1.6 --shots="名字:x,y,z,yaw,pitch;..." --out=/tmp/shots`：定点截图（`--allzones` 一次建好所有区，`--shoteye` 抬高镜头且船员不感知）。`tools/contact.gd` 拼接截图。
- `godot --path . -- --zone=engine [--at=x,y,z,yaw] [--maps=目录]`：直接进入某个区（可指定位置、换一套地图目录），编辑器试玩用的就是这个。
- `godot --headless --path . res://tools/map_check.tscn`：对所有区运行地图检查，有错误时返回 1。
- `godot --headless --path . res://tools/zfight_check.tscn [-- --zone=hold,engine] [--out=/tmp/zfight.json]`：建造指定区域（默认战役 + 教学关）并检查所有渲染三角面的共面重叠（Z 战：同向、间距 ≤ 2 mm、重叠 > 4 cm²），每区打印面积最大的 30 条、完整列表写 JSON，有问题返回 1；默认跳过双层舱壁夹缝里看不见的重复面（`--no-occlusion` 关闭该过滤）。
- `godot --headless --path . res://tools/items_audit.tscn`：检查所有物件类型的元数据和构建（含交互部件的开关），有错误时返回 1。
- `godot --path . res://tools/item_gallery.tscn -- --cat=交互 --out=/tmp/g.png`：把所有物件（或一个分类、`--ids=a,b`）摆进展厅截图，检查外观。
- `godot --path . res://scenes/map_editor.tscn -- --qa=res://tools/editor_test.gd --out=/tmp/ed`：地图编辑器测试（真实鼠标点击、拖动、手柄，所有工具、预制件、撤销、2D/3D、试玩导出），过程截图存到 `--out`。
- `godot --path . -- --qa=res://tools/startup_probe.gd`：记录启动后几秒内的每一个慢帧（查卡顿用）；`--steptimes` 打印建造每一步的耗时。
- `godot --headless --path . -s res://tools/reformat_map.gd -- maps/zones/hold.json`：把地图 JSON 重排成编辑器保存时的格式（脚本改过地图文件后整理 diff）；可一次传多个文件。
- `godot --headless --path . res://tools/convert_maps.tscn`：把旧的手写地图（`tools/legacy/`）转换成 `maps/` 下的文件。这是一次性的迁移工具，重新运行会覆盖编辑器里做的修改。
