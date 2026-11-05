# Making the Dead Space-Inspired UE-Powered Sci-Fi Corridor（Martin Calujek，80.lv）

- 作者/机构：Martin Calujek（环境艺术家），80.lv 采访
- 年份：2022
- 链接：https://80.lv/articles/making-the-dead-space-inspired-ue-powered-sci-fi-corridor
- 类型：80.lv  breakdown / 模块化科幻走廊

## 摘要

这是一个“用 trim sheet + 模块化 + decal”做科幻走廊的完整流程，目标是 Dead Space 式“黑暗、压迫、但有明确视觉焦点”的工业空间。文章里有大量可直接搬到程序化生成里的规则：模块拆分、trim sheet、双 UV、边缘磨损/凹槽污垢两张 mask、face-weighted normals 倒角、spline 线缆、以及“画面中央一定要有一个亮区”的布光。

## 建模/贴图流程

- **Blockout → 模块拆分**：先在 Blender 里用简单体块确定走廊形状，再拆成模块；每个唯一 mesh 用一种颜色标记，方便统计。
- **Trim Sheet**：把门框、面板、通风口、螺栓等细节排列在一张方形贴图上，烘出 Normal/MatID/Alpha/Height，再在 Substance Designer 里做材质。
- **两张关键 mask**：
  1. 受损金属边缘（掉漆、露金属）；
  2. 凹槽/缝隙里的污垢。
  把两张 mask 和 AO 打包进一张贴图；材质完全由 mask 驱动，所以一个 master material 可以生成很多变体。
- **双 UV**：UV1 放 trim 细节，UV2 放基础 painted metal；normal 信息必须放在 UV1（UE 的限制，Godot 里也要注意切线空间）。
- **Face Weighted Normals + Bevel**：不用高模烘焙，靠倒角 + 正确法线获得边缘高光；代价是面数上升。
- **Decal**：在模块上贴 decal 增加变化；decal 是“最后 10%”的细节，不是主体。
- **Spline 线缆**：用 spline 沿曲线变形，快速铺电缆。
- **资产变体**：复制原 mesh，改几个顶点/加 decal，就有不同版本，避免重复。

## 灯光/氛围

- 画面中央放一个**亮区**，让观众/玩家想走过去；这是 Dead Space 的做法。
- 主光来自顶部 neon，文章里用绿色制造阴森；项目规则不允许彩色场景灯，所以只能保留“顶部条形灯 + 中央亮区”的结构，颜色换成冷白。
- 用 Rectangle Light + 蓝图做 flicker；加烟雾、火花、灰尘粒子，让空间“有空气”。
- Height Fog 给走廊深度和雾感。
- 后处理：bloom、grain、AO、SSR、轻微蓝色阴影；作者强调“不要过度使用后处理，保持真实”。
- 最后加 sharpen，减少模糊感。

## 对本项目的启发

项目没有 trim sheet 资产管线，但 `Kit` 是程序化的，可以把“trim sheet 的逻辑”变成**几何规则**：

1. **每个墙面模块都带边缘细节**：在 `layout.gd` 的 `_emit_wall()` 之后，沿墙脚加 0.10–0.15 m 高的踢脚板/焊缝，沿墙顶加 0.05–0.08 m 的压条；门框、管道穿墙处加一圈法兰/套环。这些“边缘”比墙面中央的随机 greeble 更能读成工业结构。
2. **倒角/边缘高光**：`Kit.box()` 生成的是硬边盒子，没有 bevel；可以在重要结构（门框、控制台、栏杆）上加 1–2 cm 的 chamfer 条，或利用 `ship_surface` 的法线贴图做假倒角。哑光材质下，边缘高光主要靠几何法线，不靠 specular。
3. **双 mask 做旧**：项目 shader 已有 `grime`/`leaks`/`wear_patches`，但缺少“边缘磨损”这一层。可以在 `ship_surface.gdshaderinc` 里用世界空间法线与噪声做一个 edge-wear mask：只在凸边/棱角处降低 albedo、提高 roughness，凹槽处加 grime。这样不用新贴图，就能有“掉漆 + 积灰”的层次。
4. **Decal 规则化**：把 decal 当“最后 10%”，按规则撒：门框两侧、管道法兰下方、墙脚、控制台前方。不要随机撒满墙，否则会像贴纸。
5. **中央亮区**：每个房间/走廊尽头都要有一个明确的亮区（出口、控制台、灯池）；这和 Robert Yang 的“lead with light”一致。
6. **粒子**：机舱加少量悬浮灰尘/蒸汽（Godot GPUParticles3D），让光柱有介质；不要全屏加雾。
7. **Sharpen**：项目 postfx 已有 `sharpen = 0.06`；如果雾/DOF 让画面糊，可以保持 0.04–0.06，但不要靠 sharpen 救对比。

验收：近看一面墙，应该能读出“踢脚板 + 墙板 + 压条 + 门框 + 螺栓/焊缝”至少 3 层结构，而不是一张平贴图。
