# GDC 2018: How To Light A Level（Robert Yang）

- 作者/机构：Robert Yang（独立开发者/教育者，GDC Level Design Workshop，与 Naughty Dog 的 David Shaver 同场）
- 年份：2018
- 链接：https://www.blog.radiator.debacle.us/2018/03/gdc-2018-how-to-light-level-slides-and.html
- 类型：GDC 演讲文字版 / 关卡设计教学

## 摘要

这是一篇“给初学者/中级关卡设计师”的布光流程，核心不是渲染参数，而是**灯怎么服务于玩家移动**。Robert Yang 把布光拆成 6 步：灰盒 → 全局光定基调 → 用灯标出出口/关键路径 → 用轮廓光/背光处理遭遇战 → 贴图/albedo → 对结果负责。他强调：三点布光在游戏里会失效，因为玩家控制相机；但关卡布局可以预测玩家会从哪里看，所以**布局本身就是布光工具**。

## 关键观点

- 四种灯：方向光、聚光灯、环境光、点光。三点布光 = key + fill + rim/back；游戏里 rim 只在特定相机角度成立。
- 布光要“hierarchy”：多个出口不要同样亮；主入口可以比侧门亮；关键路径要明显。
- **用灯引导玩家**：点光/聚光把出口、可交互物、关键路径提亮；用对比而不是纯亮度。
- **遭遇战/场景焦点**：key light 可能被遮挡，这时用 **rim light / background light** 让敌人或物体从背景里“跳”出来；灯的方向最好大致垂直于玩家的接近方向。
- 补光（fake bounce）要关掉 specular，否则会有假的亮斑；暗部靠反弹光补，但不要让补光把整个房间抹平。
- **Albedo 很重要**：太暗的 albedo 会让房间比想象中暗得多；建议把 albedo 放在直方图的中上中间调。灯色和材质色会混合，先做 albedo pass 再定灯色。
- 灯光语言要一致：同一种东西用同一种打光方式。
- 最后一条是伦理/包容性：不要只用浅色角色测试，否则深色角色/材质会在同样的灯下丢失轮廓。对恐怖游戏同样成立：敌人和玩家的轮廓要在暗部可读。

## 可直接引用的句子

- “Light for player progression, and highlight exits / critical path.”
- “Try to err on the side of brighter albedos near the upper midtone range of a histogram.”
- “If you light one type of thing in one way, then try to keep lighting it that way.”

## 对本项目的启发

项目是程序化生成的第一人称船内空间，走廊、舱门、控制台的位置都由 JSON 决定——这正好给了“可预测相机”的条件，可以按 Robert Yang 的层级布光：

1. **每个区域只设一个“主光”**：货舱的中央灯池、机舱的主泵上方、训练舱的出口门。主光比周围亮 2–3 倍，但范围不要大。
2. **出口/控制台永远有一盏专属灯**：`console` 上方或门框内侧加一盏小 Spot（energy 1.2–2.0，range 4–6 m），让玩家在 15 m 外就能看到“那里可以走/可以按”。这是“lead with light”的最小实现。
3. **用轮廓光而不是正面补光**：船员从走廊尽头走来时，背后（远离玩家的一侧）放一盏低强度 Spot 或 Omni，让轮廓从暗背景里分离；不要在他正面加灯。
4. **补光关 specular**：`scripts/build/ship_builder.gd` 的 `_light_common` 里 `light_specular = 0.7` 对补光太高；补光单独设 0.0–0.1，主光 0.2–0.3。
5. **灯的语言统一**：所有“可交互/可通行”用同一种冷白小光斑；所有“危险/死路”保持暗。不要今天用顶灯、明天用壁灯表达同一件事。
6. **albedo 中上中间调**：当前 `floor_paint` tint 约 0.40–0.45，`wall_paint` 0.60；地板偏暗会吃掉灯池。可把地板抬到 0.48–0.55，墙面保持 0.58–0.62；靠 grime/decal 做旧，而不是整体压黑。
7. **缩略图测试**：每做完一个房间，把截图缩到 320 px 宽；如果出口不是画面里最亮的 2–3 个区域之一，就重打光。

验收：第一次进入机舱的玩家，不需要看 UI 就能凭亮度判断“往哪走”。
