# Volumetric Fog and Fog Volumes（Godot 4.7 官方文档）

- 作者/机构：Godot Engine Documentation Team
- 年份：2026（Godot 4.7 stable 文档）
- 链接：https://docs.godotengine.org/en/stable/tutorials/3d/volumetric_fog.html
- 类型：官方文档 / 引擎参考

## 摘要

Godot 的 volumetric fog 是 Forward+ 专有的 froxel 体积雾：它会被场景灯光照亮，因此灯的光锥、窗缝、格栅后的光会变成可见的体积光。文档把“物理正确的雾”和“把雾当作体积光工具”分开讲：前者需要一定密度和正确 albedo；后者把全局密度压到最低，只让灯在雾里发亮。理解这两条路线，是避免“远处糊成一堵灰墙”的关键。

## 关键属性（文档原文含义 + 数值）

| 属性 | 作用 | 文档说明/建议 |
|---|---|---|
| Density | 指数基础密度；0 关闭全局雾但仍可用 FogVolume | 实时雾呈指数衰减；密度越高越不透 |
| Albedo | 雾被灯照亮时的颜色 | 雾/水汽接近白色；烟用更暗的 albedo |
| Emission | 雾自身发光，不会照亮其他表面 | 单次散射容易让阴影过硬，少量 emission 可软化 |
| GI Inject | 用 GI 影响雾 albedo | >0 有少量性能开销 |
| Ambient Inject | 用环境光影响雾 | >0 有少量性能开销 |
| Anisotropy | 散射方向 | 接近 1 = 强前向散射；0 = 各向同性；-1 = 后向散射。雾/水汽略前向，烟各向同性 |
| Length | 计算雾的距离 | “For best quality fog, keep this as low as possible.” 范围越大 froxel 越粗 |
| Detail Spread | froxel 在深度上的分布 | 越大，细节越集中在相机附近 |
| Sky Affect | 雾是否画到天空背景上 | 0 = 完全不画到天空 |
| Temporal Reprojection | 时域重投影 | 平滑锯齿，但移动的雾/灯会拖影；短暂闪光应把灯光的 Volumetric Fog Energy 设为 0 |

性能项（Project Settings → Rendering → Environment → Volumetric Fog）：Volume Size（froxel 缓冲的 X/Y 基准尺寸）、Volume Depth（深度切片数）、Use Filter（模糊降噪）。

## 两条实用路线

1. **真实雾感**：保留 0.005–0.05 量级的 density，让灯与雾自然散射。适合舱室、机舱的潮湿空气。
2. **纯体积光**：把 density 设为大于 0 的最小值 `0.0001`，再把每盏灯的 **Volumetric Fog Energy** 提高到远高于默认值（文档给的量级是 200–5000）。这样未被照亮的空间仍然是黑的，只有灯在雾中形成光柱。适合“黑暗走廊 + 一两道顶光”的恐怖场景。

## 局部雾与 FogVolume

- 全局 Density 设 0 时，仍可用 FogVolume 在特定区域加雾。
- FogMaterial 的 Density 可为负值，用来“减掉”全局雾。
- Height Falloff：高度越高密度越低；0 = 均匀。
- Edge Fade：边缘软硬。
- Density Texture 可用 3D 噪声（NoiseTexture3D）打碎均匀感。
- 薄 FogVolume 在相机移动时会闪烁；提高 Volume Depth 或降低 Length 可缓解，也可以把体积做厚、密度调低。

## 两个坑

- **有限范围**：volumetric fog 只在 Length 内计算，远处会消失。文档明确建议同时开启非体积雾（depth/height fog）来遮住远处，两者一起调密度。
- **色带**：高密度雾在暗部容易出现 banding；用 Project Settings → Rendering → Anti Aliasing → Use Debanding，或在材质/后处理里加噪声。

## 对本项目的启发

当前 `env/ship_environment.tres`：

```text
density 0.016 / albedo (0.82,0.86,0.86) / anisotropy 0.5
length 40 / detail_spread 1.6 / gi_inject 0.35 / ambient_inject 0.06 / sky_affect 0.15
```

问题不是“雾太浓”，而是**雾被 GI 和环境光均匀点亮**，加上 albedo 偏亮偏绿，于是远处变成均匀的灰绿色幕布，而不是“光穿过灰尘”的体积感。

建议按以下顺序改（先只改一项，截图对比）：

1. **降低被照亮的程度**：`gi_inject 0.35 → 0.10–0.15`，`ambient_inject 0.06 → 0.0–0.02`，`sky_affect 0.15 → 0.0–0.05`。让雾主要在灯附近发亮。
2. **缩短计算范围**：`length 40 → 26–30`。舱内视野通常 20–30 m，缩短后 froxel 更细，光柱边缘更干净，也省 GPU。
3. **略降密度、提高前向散射**：`density 0.016 → 0.007–0.010`，`anisotropy 0.5 → 0.6–0.7`。近处更透，灯的前向光柱更明显。
4. **雾色去绿**：`albedo (0.82,0.86,0.86)` 的 G 高于 R，和 `LIGHT_COL (0.86,0.94,0.92)` 叠加会发青绿。改成中性冷白 `(0.86,0.89,0.92)` 或略偏蓝 `(0.84,0.88,0.94)`。
5. **局部雾代替全局雾**：机舱用 1–2 个 FogVolume（Box 或 Cylinder，density 0.02–0.05，height_falloff 0.3–0.6，edge_fade 0.6–1.0），只在泵、管道、格栅下方有薄雾；货舱保持干净空气。
6. **补一层非体积雾遮远**：`fog_enabled = true`，`fog_density 0.003–0.006`，颜色取比雾 albedo 更暗的冷灰，`fog_aerial_perspective 0.3–0.5`，`fog_sky_affect 0.0`。它的作用是让 30 m 外的舱壁淡出，而不是把 10 m 内的东西糊住。
7. **光柱只给 hero 灯**：`_light_common()` 目前所有灯 `light_volumetric_fog_energy = 1.2`。把补光/闪烁灯设为 0，hero 顶灯设为 2.0–3.0；既省性能又避免整间房发灰。
8. **开 debanding**：暗部大面积雾 + AgX 最容易出色带；`rendering/anti_aliasing/quality/use_debanding=true`。

验收：在无灯角落截图，直方图左侧应接近 0；看向顶灯时能看到清晰的光锥边缘，而不是整屏抬亮。
