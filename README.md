![深舱 Below Deck](docs/cover.jpg)

# 深舱 Below Deck

Godot 4.7（Forward+ / Jolt）。主场景：`scenes/main.tscn`。远洋货轮上的第一人称寄生怪物游戏：以血肉本体潜入、夺舍船员、用宿主的触手横扫，打穿货舱和机舱，杀光全部 27 名船员。

## 操作
| 键 | 本体（血肉） | 宿主 |
|---|---|---|
| WASD / 鼠标 | 贴地爬行 / 视角 | 行走 / 视角 |
| Shift | 快速爬行（会被 7 m 内的船员听到） | 奔跑 |
| 左键 | 对准船员按住 1.5 秒夺舍：只要对方没有正面看着你就行（0.4 秒后贴附，之后中弹也不会被甩掉；旁观者会开火并在之后围攻新宿主） | 按住瞄准，松开横扫（100°、3.8 m，范围内全部命中） |
| 右键 | — | 扑向前方最近的船员（跃起再落下，消耗 45% 体力） |
| Q | — | 取消瞄准 |
| Esc | 暂停菜单：继续 / 重开到存档点 / 回到标题 / 退出 | 同左 |
| E | 进出管道、推开普通门 | 开舱门；按住 2 秒操作控制台（被攻击时都不行） |
| R | 死亡后从检查点重来 | |
| H / L / F9 / F11 / F12 | HUD / 遮幅 / 画质 / 全屏 / 截图 | |

## 触屏（安卓）
![触屏控件](docs/touch.jpg)

`Game.touch` 在移动端自动打开（`OS.has_feature("mobile")`），桌面上加 `--touch` 可以预览。控件由 `scripts/ui/touch_controls.gd` 矢量绘制，无文字，和 HUD 同一套线条语言，**平时不占用屏幕**：

- **左半屏任意位置按下**：摇杆就在手指下出现，松手淡出，静止时屏幕上什么都不画。
- **右半屏拖动**：转视角（比鼠标略快，`look_scale`）。
- **右下大键**：按当前状态变——本体对着船员按住是夺舍；宿主按住瞄准、松开横扫；面前有门 / 管道 / 控制台时变成操作键（控制台按住时外圈走进度）。
- **大键左侧小键**：疾跑，点一下切换（键会亮着）——按住的话右手拇指就没法同时转视角了。**大键上方小键**：扑击，只在宿主形态出现，体力不足时变暗。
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
标题页（开始 / 跳过教程 / 退出）→ 教学关（三个房间：移动、绕背寄生、宿主攻击与控制台开门；结束后黑场进入货舱，必定是本体状态）→ **货舱(12) → 机舱(15)**。货舱出口的水密门只有宿主能操作控制台打开；进入机舱即存检查点，身后的门封死。杀光 27 人即胜利。

生活区和驾驶台两个关卡的地图仍保留在 `scripts/build/zones.gd`，由 `ZoneDefs.PLAYABLE = 2` 关闭。

## 规则要点
- 血量：本体能挨 5 枪（命中率 30%），宿主 15 枪（命中率 70%），两者分开计算；静止几秒后缓慢回血，最多回到一半；低血量时屏幕边缘出现血肉侵蚀和心跳。
- 宿主：不攻击就不会被认出；每次横扫消耗宿主 10% 血量（不会因此死亡）；船员挨两次横扫才死；被看见攻击或被打中的船员会招呼 16 m 内的同伴围攻。被攻击时（中弹后 2.5 秒内，或有人正朝你开枪）不能开门、不能操作控制台。
- 宿主连击：横扫在横扫、上挑、下劈之间变化，收招时再按左键可提前接下一击；右键扑出后在空中或落地瞬间按左键，落地直接下劈（1.7 倍伤害）。
- 船员类型：水手（冲锋、连射散）、轮机员（标准）、水手长（耐打、慢、单发重）、大副（远距离精准单发）、女水手（不停侧移、射速快）、厨师（贴近压制）。
- 船员感知本体：正前方 20° 内 5.5 m、两侧 60° 内 2.6 m、身边 1.3 m；警戒满后响警报，原地准备 1.5 秒才开枪（宿主第一次出手时 2.5 秒）；本体钻进管道 2 秒后追捕者放弃目标。
- 感知：15 m 内被墙挡住的活船员显示为白色人形轮廓线。
- 打开的大门 / 教程里的控制台会高亮，并在屏幕上标出方向和距离，走过后消失。

## HUD（除教学关提示外不出现文字）
- 准星：本体为三点呼吸准星；可夺舍时出现钩爪环和鼠标图标；不可夺舍时显示原因图标。宿主：横扫能命中时出现鼠标图标，被攻击时对着门显示红色禁止图标。
- 准星外环：注意你的船员方向弧（白→红），举枪瞄你时红色三角；快速爬行的声纹；体力弧（宿主时带扑击消耗刻度）。
- 宿主：手臂图标、枪套、伪装面具（有人认出你时裂开）+ 生命环；左侧扑击图标随体力充满后发亮；瞄准时显示横扫扇形。
- 本体受伤后左下角显示五个血肉囊（剩余可挨枪数）。右上：剩余船员数 + 区段进度。管道内：屏幕边缘箭头指向同一管道的其他出口。

## 结构
- `scripts/build/zones.gd` 四个区的分层网格地图（1 格 = 2 m，图例见文件头）：房间类型、门、楼梯、管道口、控制台、船员岗位与巡逻路线。
- `scripts/build/layout.gd` 按地图生成：墙体为"格点立柱 + 墙段"（避免共面 Z-fighting），墙从楼板下沿砌到上层楼板（封住缝隙防漏光），区与区相邻的墙各建半厚；楼梯、栏杆、爬行管道（含格栅与漏光）、走廊管线照明。
- `rooms.gd` 各类房间陈设（沿墙分配位置，自动避开门和管口）；`spaces.gd` 货舱集装箱阵、主机舱、驾驶室；`exterior.gd` 船体、甲板集装箱、船艏。
- `scripts/core/director.gd` 区域流式加载、检查点、噪声与目击判定、失败/胜利。
- `scripts/actors/crew.gd` 船员 AI（工作/巡逻、确认度、疑惑、调查、戒备、搜索、战斗、查看管口、对宿主起疑）；`crew_body.gd` 角色、动画树、手枪/枪套、寄生纹理与断臂；`crew_modifier.gd` 头部注视、挣扎颤动、手臂消耗。
- `scripts/player/player.gd` 两种形态的控制；`viewmodel.gd` 第一人称血肉触须 / 宿主手臂与甩出的触手（每帧程序化生成）。
- `scripts/ui/hud.gd` 全部 HUD 图形为矢量绘制。

## 素材
- 船员：6 个 Tripo 生成并绑骨（Unreal 骨骼规格）的角色 `assets/characters/crew_*.glb`（已用 `tools/glb_rotate.py` 把朝向从 +X 转到 +Z）；动画来自 Quaternius Universal Animation Library 1/2（CC0），导入时通过 `ue_bonemap.tres` / `crew_bonemap.tres` 重定向到 Godot 人形骨架。
- 道具：12 个 Tripo 模型（手枪、叉车、缆绳、工具箱、气瓶车、办公椅等），加上早先的 10 个。本阶段共用 19/30 个模型额度。
- 贴图 ambientCG（CC0），音效 Freesound / Kenney（CC0，见 `assets/audio/CREDITS.md`）。

## 测试工具
- `godot --path . -- --qa=res://tools/tutorial_test.gd`：教学关流程测试。`-- --playtest`：正式关卡流程测试（仍是旧的双臂规则，需要更新）。
- `godot --headless --path . -- --touch --qa=res://tools/touch_test.gd`：触屏控件测试（浮动摇杆、视角、通用键夺舍与横扫、疾跑/扑击小键、暂停）。加 `--mobile` 同时检查手机预设（画质 0、60 Hz）。
- `godot --path . -- --cover=输出路径.png`：渲染不带菜单的标题画面作为封面；`--notutorial` / `--nomenu` 跳过教学关 / 标题页。
- `godot --headless --path . res://tools/check_scripts.tscn`：编译检查所有脚本。
- `godot --headless --path . res://tools/build_test.tscn`：建造四个区并烘焙导航网格，输出耗时。
- `godot --path . -- --allzones --shoteye=1.6 --shots="名字:x,y,z,yaw,pitch;..." --out=/tmp/shots`：定点截图（`--allzones` 一次建好所有区，`--shoteye` 抬高镜头且船员不感知）。`tools/contact.gd` 拼接截图。
