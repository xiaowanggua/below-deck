# 灯光、氛围与场景研究索引 · Below Deck

这是为《深舱》收集的 14 份参考资料，围绕一个目标：**在“单一冷白灯 + 哑光 + 体积雾 + 胶片后处理”的约束下，把灰绿、平、空的船内空间做成有灯池、有深度、有工业叙事的环境。**

每份资料单独一篇，包含摘要、具体数值/做法、以及“对本项目的启发”。本页是索引 + 诊断 + 可执行清单。

约束（不变）：
- 一个场景只有一种灯光颜色：冷白 `ShipBuilder.LIGHT_COL`；不要红/绿/黄/蓝场景灯。
- 少反光：材质哑光，不要镜面地板/大面积湿地。
- 体积雾可用；后处理保留 grain/vignette/teal shadows，但不要互相打架。
- 几何由 GDScript 程序化生成（`Kit`/`ShipLayout`/`ShipBuilder`/`Props`/`MatLib`），表面用 `shaders/ship_surface.gdshaderinc`。

---

## 一、先看结论：当前画面为什么会“灰绿、平、远”

把当前 `env/ship_environment.tres`、`shaders/postfx.gdshader`、`scenes/main.tscn` 和 `scripts/build/mat_lib.gd` 对照资料，问题主要不是“缺一盏灯”，而是几层效果互相抵消：

| 现象 | 可能原因 | 先改什么 |
|---|---|---|
| 整体灰、低对比 | AgX 用了默认白点 **16.29**（未设 `tonemap_agx_white`），对比默认 1.25；postfx 又加 `contrast 1.08` | `tonemap_agx_white 6.5–7.5`，`tonemap_agx_contrast 1.35–1.45`，postfx contrast → 1.0 |
| 灰绿 | `LIGHT_COL (0.86,0.94,0.92)` 本身偏绿；`floor_paint` tint `(0.40,0.45,0.42)`、`wall_mint`、band `(0.26,0.30,0.29)` 都偏绿；postfx `saturation 0.8` + teal lift | 灯色改 `(0.90,0.95,1.0)`；建筑色去绿；saturation 0.95–1.0；lift 减半 |
| 远处像灰墙 | 雾被 `gi_inject 0.35`、`ambient_inject 0.06` 均匀点亮；albedo `(0.82,0.86,0.86)` 偏亮；length 40 | density 0.007–0.010，anisotropy 0.6–0.7，GI inject 0.10–0.15，ambient 0–0.02，albedo 压暗 |
| 距离糊 | `CameraAttributesPractical` 的 DOF far 从 **16 m** 开始，30 m 全糊；叠上雾和 glow | DOF 推到 28–32 m 或关闭；amount 0.05 → 0.03 |
| 暗部不黑、灯不亮 | `glow_bloom 0.04` 把整屏送进 glow；`ssao_intensity 2.4` + `ssil_radius 4.0` 抹平局部 | bloom 0–0.02，glow threshold 1.25–1.4；SSAO 1.5–1.8/radius 0.9–1.1；SSIL radius 2.0–2.5 |
| 墙面平 | 墙是 2 m 网格的整块盒子，没有肋/压条/踢脚；`layout.gd` 里也没有 rib/trim 逻辑 | 加结构线（肋、桁、踢脚、压条），再谈 decal |
| 地板像砖 | `floor_paint` 用 `PaintedMetal006`，0.45 tiles/m，容易读成砖缝 | 换 `DiamondPlate`/`MetalPlates`，缝对齐 2 m 网格，不要错缝 |

**一句话：先把 tonemap 白点、灯色、雾的“被照亮程度”改对；这三项不改，后面加多少模型都会灰。**

### 如果只做 10 件事（按性价比排序）

1. `tonemap_agx_white = 6.5–7.5`（默认 16.29 是“平”的最大来源）。
2. `tonemap_agx_contrast = 1.35–1.45`，并把 postfx `contrast` 降回 1.0。
3. `LIGHT_COL` 改 `(0.90,0.95,1.0)`，去掉灯色的绿；postfx `saturation` 提到 0.95–1.0。
4. 雾：`density 0.007–0.010`、`anisotropy 0.6–0.7`、`length 26–30`、`gi_inject 0.10–0.15`、`ambient_inject 0–0.02`。
5. 顶灯：`spot_angle 65–70°`、fill `0.10–0.15`、`light_specular 0.25`；每 4–6 m 一个，30–40% 死灯/闪烁。
6. `glow_bloom 0–0.02`、`glow_hdr_threshold 1.25–1.4`；DOF far 推到 28–32 m 或关闭。
7. `sdfgi_y_scale 0.5–0.75`、`bounce 0.4–0.5`、`min_cell 0.25–0.30`。
8. 墙加结构：每 2 m 一道肋、1.05–1.15 m 一道桁、0–0.15 m 踢脚、墙顶压条。
9. 地板换 `DiamondPlate`/`MetalPlates`，缝对齐 2 m 网格；墙脚/法兰/门边做规则化 decal pass。
10. 机舱加 2–3 个大设备剪影 + 立管/阀/表 + 桥架；局部 FogVolume，不要全船均匀雾。

---

## 二、资料索引

| 文件 | 来源 | 一句话 |
|---|---|---|
| [godot-volumetric-fog.md](godot-volumetric-fog.md) | Godot 4.7 官方文档 | 雾的密度/各向异性/length、FogVolume、纯体积光写法、性能项 |
| [godot-environment-post.md](godot-environment-post.md) | Godot 4.7 官方文档 | tonemap/SSAO/SSIL/glow/adjustments/LUT 的顺序与推荐值 |
| [godot-sdfgi.md](godot-sdfgi.md) | Godot 4.7 官方文档 | SDFGI 的 y_scale、bounce、cascades、静态/动态模式与性能 |
| [godot-lights-shadows.md](godot-lights-shadows.md) | Godot 4.7 官方文档 | Light3D 参数、bias、PCSS、projector cookie、512 cluster 上限 |
| [godot-agx-tonemapper.md](godot-agx-tonemapper.md) | Godot PR #87260 / Calinou | AgX 白点 16.29、对比度、Rec.2020、为什么默认会平 |
| [robert-yang-how-to-light-a-level.md](robert-yang-how-to-light-a-level.md) | Robert Yang，GDC 2018 | 用灯引导玩家、出口层级、rim/back light、albedo 中间调 |
| [tlou-gdc2014.md](tlou-gdc2014.md) | Vivian Ding / Naughty Dog，GDC 2014 | Dominant Directionality、Ambient Shadows、手电反弹光 |
| [inside-lighting.md](inside-lighting.md) | Marek Bogdan / Playdead，2016 | 全手摆 decal 灯光、cookie、假阴影、简单房间靠灯光 |
| [alien-isolation-building-fear.md](alien-isolation-building-fear.md) | Alistair Hope / Creative Assembly，GDC 2015 | 1979 工业科幻、触感机械感、滚动灯/频闪、黑暗 |
| [frictional-light-and-dark.md](frictional-light-and-dark.md) | Thomas Grip / Frictional，2009 | 黑雾、空间大小与亮度、亮度校准、暗的主观性 |
| [maria-yue-lighting-environments.md](maria-yue-lighting-environments.md) | Maria Yue / 80.lv，2018 | 雾留在背景、前景可读、少量灯、锁曝光 |
| [dead-space-corridor-80lv.md](dead-space-corridor-80lv.md) | Martin Calujek / 80.lv，2022 | trim sheet、双 UV、边缘磨损/凹槽污垢、中央亮区 |
| [mining-facility-gamesartist.md](mining-facility-gamesartist.md) | Filipp Sparak / Games Artist，2022 | 模块化、顶点色掉漆、grime decal pass、大件优先 |
| [control-brutalism-eurogamer.md](control-brutalism-eurogamer.md) | Remedy / Eurogamer，2019 | 空墙 + 强灯光、结构感、一个“祭坛”中心 |

---

## 三、可执行清单（按优先级）

### A. 打光

**P0：先把“灯”变成灯池，而不是房间填充**

1. **统一灯色，去掉绿**。`ShipBuilder.LIGHT_COL` 从 `(0.86,0.94,0.92)` 改为 `(0.90,0.95,1.0)`（冷白偏蓝，不是薄荷绿）。`FLUORO_COL` 跟随。不要新增任何彩色场景灯；颜色只留给小屏幕/指示灯的低强度 emission。
2. **收窄顶灯，砍掉填充光**。`fluoro()` 当前 `spot_angle 80°`、`energy 2.4`、`fill omni = energy * 0.32`。改为：
   - `spot_angle 65–70°`
   - `energy 1.8–2.2`
   - `fill` 乘数 `0.10–0.15`（或 `fill=false`）
   - `light_specular` 从 `0.7` 降到 `0.25`；fill 光单独设 `0.0`
   这会让走廊出现“亮斑—暗段—亮斑”的节奏，而不是一条均匀亮带。
3. **灯要有节奏，不要等距全亮**。沿走廊每 2–3 个格子（4–6 m）一个 fixture；30–40% 设为 `dead`/`flicker`/`buzz`；相邻灯相位错开 0.2–0.5 s。一个房间最多 2–3 个“亮着”的主灯，其余做辅助。
4. **出口/控制台必须有专属灯**。每个 `console` 或 `exit` 上方/侧面加一盏小 Spot（energy 1.2–2.0，range 4–6 m，angle 45–60°），保证 15 m 外能看见。用 `light_specular 0.2`，不要高光。
5. **给灯加 cookie**。`SpotLight3D.light_projector` 用 256–512 的灯管/格栅图案；projector 会乘暗，energy 提高 20–30%。这是给平墙加“复杂阴影”最便宜的办法（INSIDE 的做法）。
6. **船员用轮廓光**。在船员背后（远离玩家的一侧）放低强度 Spot/Omni（energy 0.8–1.5，range 4–6 m，无阴影），让他从暗背景里分离；不要正面补光。
7. **补“反弹光”**。在灯池对面的墙/地板放一盏无阴影、`light_specular 0`、energy 为主光 0.10–0.15 的 Omni（range 3–5 m），模拟 TLOU 的 bounce。不要用全局 ambient 代替。
8. **阴影只给 hero 灯**。`_light_common()` 里 `shadow_enabled` 由调用方控制；每个视野 12–16 盏带阴影灯是上限。补光/指示灯一律 `shadow_enabled = false`，`light_volumetric_fog_energy = 0`。
9. **`light_size` 只给 hero 灯**。PCSS 很贵；`light_size 0.08–0.25` 只保留在顶灯/主泵灯上，其余设 0.0。
10. **shadow bias 微调**。保持 `shadow_bias ≤ 0.02`（项目规则），`shadow_normal_bias 1.2 → 0.6–0.8`，`shadow_blur 1.2 → 0.8–1.0`；先看墙顶和门框有没有漏光/阴影飘。

**P1：层级与可读性**

11. **一个区域一个主光**。货舱中央、机舱主泵、训练舱出口各一个；主光比周围亮 2–3 倍，但范围收窄。
12. **灯的语言统一**：可通行/可交互 = 冷白小光斑；死路/危险 = 暗。不要同一件事今天用顶灯、明天用壁灯。
13. **不要把所有墙都照亮**。留 40–50% 的墙面在暗部；玩家需要暗部来读“深度”和“危险”。

### B. 氛围（雾与调色）

**P0：tonemap 与雾，先解决“灰”**

1. **AgX 白点**：`env/ship_environment.tres` 加 `tonemap_agx_white = 6.5–7.5`。默认 16.29 会让画面平；这是单项影响最大的一改。
2. **AgX 对比**：`tonemap_agx_contrast = 1.35–1.45`；同时把 `shaders/postfx.gdshader` 的 `contrast` 从 1.08 降到 **1.0**。对比只留一个主控。
3. **雾的“被照亮程度”**：
   - `volumetric_fog_gi_inject 0.35 → 0.10–0.15`
   - `volumetric_fog_ambient_inject 0.06 → 0.0–0.02`
   - `volumetric_fog_sky_affect 0.15 → 0.0–0.05`
   - `volumetric_fog_albedo (0.82,0.86,0.86) → (0.55,0.60,0.66)` 或更暗；只让灯附近亮。
4. **雾的密度/范围/散射**：
   - `density 0.016 → 0.007–0.010`
   - `anisotropy 0.5 → 0.6–0.7`
   - `length 40 → 26–30`
   - `detail_spread 1.6` 保留
5. **补非体积雾遮远**：`fog_enabled = true`，`fog_density 0.003–0.006`，`fog_light_color` 用接近黑的冷色（0.01–0.03），`fog_aerial_perspective 0.3–0.5`，`fog_sky_affect 0.0`。让 30 m 外沉入黑暗，而不是灰墙。
6. **glow 收敛**：`glow_bloom 0.04 → 0.0–0.02`，`glow_hdr_threshold 1.1 → 1.25–1.4`，`glow_intensity 0.45 → 0.25–0.35`。只让灯管/屏幕轻微发光。
7. **DOF 推远**：`scenes/main.tscn` 的 `dof_blur_far_distance 16 → 28–32`，`dof_blur_far_transition 14 → 10–14`，`dof_blur_amount 0.05 → 0.03`；或者直接关掉 far DOF。16 m 就开始糊，是“远看像灰墙”的帮凶。

**P1：局部氛围与胶片感**

8. **机舱用局部 FogVolume**，不要全船均匀雾：Box/Cylinder，`density 0.02–0.05`，`height_falloff 0.3–0.6`，`edge_fade 0.6–1.0`；放在泵、管道、格栅下方。
9. **光柱只给 hero 灯**：`light_volumetric_fog_energy` 默认 0，顶灯/机舱主灯 2.0–3.0。短闪灯设 0，避免 temporal ghosting。
10. **后处理中性化**：
    - `saturation 0.8 → 0.95–1.0`
    - `lift (0.002,0.008,0.011) → (0.001,0.002,0.004)`
    - `gain (1.03,1.0,0.95) → (1.01,1.0,0.99)`
    - `gamma (1.0,1.0,1.02)` 保留或改 (1.0,1.0,1.01)
    - `vignette 0.34 → 0.25–0.30`
    - `grain 0.032 → 0.020–0.028`
11. **teal shadows 只留在暗部**：如果还要青，靠 LUT 或很轻的 lift，不要在 gain 里加暖、在 lift 里加青，两头一夹就灰绿。
12. **开 debanding**：Project Settings → Rendering → Anti Aliasing → Use Debanding。暗部大面积雾 + AgX 很容易出色带。

### C. 场景（布景与材质）

**P0：先解决“平墙”和“砖地板”**

1. **墙面结构线**（`scripts/build/layout.gd`，在 `_emit_wall()` 之后加）：
   - 竖向扶强材/肋骨：每 1 个格子（2 m）一道，宽 0.06–0.10 m，凸出 0.03–0.05 m，从踢脚到压条。
   - 水平桁材：在 1.05–1.15 m 一道，宽 0.05–0.08 m。
   - 踢脚板：0–0.15 m，厚 0.02 m，颜色比墙深 15–25%。
   - 墙顶压条：层高 -0.08 m 处，宽 0.05 m。
   - 门框/管道穿墙处：一圈法兰/套环（`Kit.torus`/`cyl`）。
   这些是“建筑”，不是随机 greeble；它们在灯下会产生长阴影，直接解决“大面积平墙”。
2. **地板换掉砖感**：`floor_paint` 的 `PaintedMetal006` 在 0.45 tiles/m 下容易读成砖。改用：
   - `DiamondPlate003/008A` 或 `MetalPlates009`，`s 0.9–1.1`；
   - tint 中性钢 `(0.42,0.44,0.46)`，不要绿；
   - `rough_add 0.30–0.35`，保持哑光；
   - 板缝对齐 2 m 网格（每格一条），不要 1/2 错缝；缝宽 4–6 cm；
   - 加 2–3 条 weld bead/tread strip 打破重复。
3. **Decal pass 规则化**（`ShipBuilder.decal`）：
   - 墙脚 0–0.3 m：`decal_grime`，沿墙每 2–4 m 一块；
   - 管道法兰/阀下方：`decal_rust_leak`，竖向 0.5–1.5 m；
   - 门把手/控制台前 1.2–1.6 m：`decal_scratches`；
   - 地面沿墙 0.3 m 一圈：深色 grime；
   - 偶尔加 stencil/编号/警示条（可用现有 decal 或简单几何）。
   规则化比随机撒更可信，也更省 draw call。
4. **机舱大件优先**（`Props`）：
   - 2–3 个大剪影：主机/泵组/储罐/热交换器（2–4 格，4–8 m）；
   - 沿墙每 2–3 m 一组立管 + 阀 + 压力表（`pipe_run` + `valve_wheel` + `gauge`）；
   - 猫道下方 `cable_tray` + `vent_duct`；
   - 吊车梁/链条/吊钩（`hanging_gear`）；
   - 地面小面积油渍/水渍（`decal_puddle`，不要大面积湿）。
5. **不要用随机小零件填墙**。先加结构（肋/梁/门框/管道），再加 decal，最后才加小物件。顺序反了会变成“碎”。

**P1：材质与色彩**

6. **建筑色去绿**：
   - `wall_paint` tint `(0.60,0.61,0.58)` 可保留（中性偏暖），但 band `(0.26,0.30,0.29)` 改 `(0.22,0.24,0.26)`；
   - `floor_paint` tint 改 `(0.42,0.44,0.46)`；
   - `wall_mint` 如果还要用，把 G 降到不超过 R/B 的 1.05 倍；
   - `wall_hold` `(0.46,0.48,0.46)` 可改 `(0.46,0.48,0.50)`。
   颜色差异交给锈、红集装箱、黄警示条等道具，不要交给大面积墙。
7. **边缘磨损 shader**：在 `ship_surface.gdshaderinc` 里加一个世界空间 edge-wear mask（法线/曲率 + 噪声）：凸边降低 albedo、提高 roughness；凹槽加 grime。项目已有 `wear_patches`/`grime`/`leaks`，但缺少“边缘”这一层。
8. **macro variation**：现有 `macro_var 0.18` 可保留；地板/墙板再加一层 0.5–2 m 尺度的大块色差，打破 tiling。
9. **顶点色**：`use_vertex_color` 已支持；程序化生成时给每个模块 0.95–1.05 的亮度随机，避免整面墙一个色。
10. **哑光**：`light_specular` 降下来后，材质的 `rough_add 0.28–0.35` 才读得出；不要用镜面地板/大面积 puddle。

### D. Godot 设置与性能（M2 / Forward+ / Metal）

**P0：先修明显不合理的值**

1. **SDFGI**：
   - `sdfgi_y_scale 2 → 0.5–0.75`（文档明确推荐 75%/50%，当前 2.0 会漏光/发糊）；
   - `sdfgi_bounce_feedback 0.75 → 0.4–0.5`（>0.5 有过亮反馈风险）；
   - `sdfgi_min_cell_size 0.15 → 0.25–0.30`（2 m 网格够用）；
   - `sdfgi_use_occlusion true → false`（先关，观察漏光）；
   - `sdfgi_energy 1.1 → 0.9–1.0`；
   - `max_distance` 设 48–64 m，小于 Camera Far。
2. **SDFGI 的静态/动态模式**：关卡灯 `light_bake_mode = BAKE_STATIC`；闪烁/应急灯 `BAKE_DYNAMIC` 或 `BAKE_DISABLED`；门/吊灯/移动道具的 `gi_mode` 不要用 Static。
3. **SSAO**：`intensity 2.4 → 1.5–1.8`，`radius 1.4 → 0.9–1.1`，`power 1.6 → 1.3–1.4`，`light_affect 0.15` 保留。
4. **SSIL**：`radius 4.0 → 2.0–2.5`，`intensity 1.1 → 0.8–0.9`。
5. **Glow/DOF**：见 B.6/B.7。

**P1：性能与稳定**

6. **阴影灯预算**：每视野 12–16 盏带阴影灯；`_light_common()` 里给 `shadow_budget` 设上限，超出自动 `shadow_enabled = false`。PCSS 只给 hero 灯，其余 `light_size = 0`。
7. **距离淡出**：`begin 24 / shadow 12 / length 6` 保留；机舱可 `begin 28–30`。`distance_fade_shadow` 必须小于 `begin + length`。
8. **顶灯用 Spot**：Spot 阴影通常比 Omni 阴影便宜；`cage_lamp` 已是 Omni + Dual Paraboloid，保留。
9. **Cluster 上限**：Forward+ 默认 512 个 clustered elements；如果场景灯/ decal 很多，用距离淡出而不是无限加灯。必要时降 `rendering/limits/cluster_builder/max_clustered_elements`。
10. **Shadow atlas**：桌面 4096；M2 上如果掉帧，降到 2048，并减少同时带阴影的灯，而不是降分辨率。
11. **体积雾项目设置**：`Volume Size` 96–128、`Volume Depth` 64 起步；`Use Filter` 开；`Temporal Reprojection` 开，但短闪灯 `light_volumetric_fog_energy = 0`。
12. **半分辨率**：SSAO/SSIL 的 `Half Size` 开；SDFGI 的 `Gi > Use Half Resolution` 只在帧率不够时开。
13. **Debanding**：开；比后期加噪声便宜。
14. **AgX 性能**：AgX 是最慢的 tonemapper，但通常不是瓶颈；如果 M2 掉帧，先降 SDFGI/雾，不要先换 ACES。

---

## 四、建议的实施顺序（每次只改一层，截图对比）

1. **Tonemap/色彩层（0.5–1 小时）**
   - `tonemap_agx_white 6.5–7.5`、`tonemap_agx_contrast 1.35–1.45`
   - postfx `contrast 1.0`、`saturation 0.95–1.0`、lift/gain 中性化
   - `LIGHT_COL` 去绿
   - 截图对比：暗部是否更黑、灯是否更亮、灰绿是否减轻。
2. **雾层（0.5 小时）**
   - density 0.007–0.010、anisotropy 0.6–0.7、length 26–30、GI/ambient inject 降
   - 非体积雾补远
   - 截图：远处是“黑得有轮廓”，不是“灰墙”。
3. **灯位层（1–2 小时）**
   - 顶灯收窄/减 fill/加 cookie；出口/控制台专属灯；船员 rim light；阴影预算
   - 截图：缩到 320 px 能看出灯池和出口。
4. **几何/decal 层（2–4 小时）**
   - 墙肋/踢脚/压条/门框；地板换 plate；grime/rust/scratch decal pass
   - 截图：近看墙有 3 层结构，地板不是砖。
5. **机舱布景层（2–4 小时）**
   - 大设备剪影、立管/阀/表、桥架、吊具、局部雾
   - 截图：入口能数出 3 个大剪影 + 2 条水平线 + 1 个亮区。
6. **性能层（0.5 小时）**
   - SDFGI y_scale/bounce/cell；SSAO/SSIL；阴影灯数量；debanding
   - 用 `godot --path .` 在 M2 上看帧率，记录改前/改后。

---

## 五、验收清单

- **眯眼测试**：把截图缩到 320 px 宽，眯眼看；应该能指出“最亮的 2–3 个区域”和“最暗的 2–3 个区域”。如果一片均匀，重做 tonemap/雾。
- **直方图**：暗部不应堆在 0.05–0.15 的灰带；最暗处应接近 0，但仍有轮廓。
- **关 GI 测试**：临时关 SDFGI，画面应仍有体积（灯池 + AO + decal）；如果立刻变成灰平，说明灯光层次不够。
- **一种灯色**：截图里除了小屏幕/指示灯，不应出现红/绿/黄/蓝的场景光。
- **哑光**：墙面/地板不应出现大面积镜面高光；灯管附近可以有小的 specular，但不应成片。
- **距离**：站在 5 m / 15 m / 30 m 各截一张；30 m 处应是“暗得有层次”，不是“灰得没细节”。
- **暗部可读**：本体形态（低视角、爬管道）和宿主形态各走一遍，确认最暗处仍能看出地面/门/管道口。
- **性能**：M2 上记录帧率；如果改完掉帧，按 D 节的顺序降 SDFGI/雾/阴影，不要先牺牲灯池。

---

## 六、快速参考：本项目的“数值起点”

这些不是教条，是改动的起点；每次只改一项，截图对比后再继续。

```text
# env/ship_environment.tres
tonemap_mode = 4 (AgX)
tonemap_exposure = 1.0–1.1
tonemap_agx_white = 6.5–7.5          # 默认 16.29，最大的“灰”来源
tonemap_agx_contrast = 1.35–1.45     # 默认 1.25
ambient_light_energy = 0.25–0.35
ssao_radius = 0.9–1.1
ssao_intensity = 1.5–1.8
ssao_power = 1.3–1.4
ssil_radius = 2.0–2.5
ssil_intensity = 0.8–0.9
sdfgi_y_scale = 0.5–0.75             # 当前 2.0
sdfgi_bounce_feedback = 0.4–0.5      # 当前 0.75
sdfgi_min_cell_size = 0.25–0.30      # 当前 0.15
sdfgi_use_occlusion = false
sdfgi_energy = 0.9–1.0
glow_intensity = 0.25–0.35
glow_bloom = 0.0–0.02
glow_hdr_threshold = 1.25–1.4
volumetric_fog_density = 0.007–0.010
volumetric_fog_albedo = (0.55,0.60,0.66)  # 或更暗
volumetric_fog_anisotropy = 0.6–0.7
volumetric_fog_length = 26–30
volumetric_fog_gi_inject = 0.10–0.15
volumetric_fog_ambient_inject = 0.0–0.02
volumetric_fog_sky_affect = 0.0–0.05

# shaders/postfx.gdshader
contrast = 1.0
saturation = 0.95–1.0
lift = (0.001, 0.002, 0.004)
gain = (1.01, 1.0, 0.99)
vignette = 0.25–0.30
grain = 0.020–0.028

# scripts/build/ship_builder.gd
LIGHT_COL = Color(0.90, 0.95, 1.0)
light_specular = 0.25              # 主光；补光 0.0
light_volumetric_fog_energy = 0    # 默认；hero 灯 2.0–3.0
shadow_normal_bias = 0.6–0.8
shadow_blur = 0.8–1.0

# scenes/main.tscn
dof_blur_far_distance = 28–32      # 当前 16
dof_blur_amount = 0.03             # 当前 0.05
```

---

## 七、资料之外的两条原则

1. **灯是为玩家服务的，不是为墙面服务的。** 每个房间先问“玩家应该看哪里”，再把最亮的光放过去；墙面的细节只有在光下才有意义。
2. **先做减法。** 去掉一半的 fill、一半的雾、一半的 glow，画面通常会立刻变好；然后再加结构、decal、cookie。项目现在的问题更多是“加得太多且互相抵消”，而不是“东西太少”。
