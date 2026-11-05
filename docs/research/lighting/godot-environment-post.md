# Environment and Post-Processing（Godot 4.7 官方文档）

- 作者/机构：Godot Engine Documentation Team
- 年份：2026（Godot 4.7 stable 文档）
- 链接：https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html
- 类型：官方文档 / 引擎参考

## 摘要

这一页覆盖 Godot 的 tonemap、glow、SSAO/SSIL、fog 和 adjustments（BCS/1D 渐变/3D LUT）。最重要的顺序信息是：**曝光在 tonemap 之前**，**adjustments 在 tonemap 之后**；SSAO/SSIL/glow 都是屏幕空间效果，只作用于相机可见的几何。很多“画面灰、没对比”的问题，根源是把对比度加在了 tonemap 之后，而不是在 tonemap 阶段把白点/曲线调对。

## Tonemap

| 模式 | 特点 | 备注 |
|---|---|---|
| Linear | 不修改颜色，亮部直接 clip | 最快；不适合有灯光的场景 |
| Reinhard | 简单 roll-off | 容易显得 dull、低对比 |
| Filmic | 电影曲线，比 Reinhard 有对比 | 比 Reinhard 略慢 |
| ACES | 高对比电影曲线，亮部去饱和 | 比 Filmic 略慢 |
| AgX | 电影曲线，亮部去饱和，**最能保持色相** | 最慢；适合有大量彩色/高亮灯的场景 |

- **Exposure**：tonemap 之前的亮度乘数；Filmic/ACES 内部还会分别乘 2.0/1.8 来匹配 Linear 的观感。
- **White**：白点位置；写实光照推荐 **6.0–8.0**。白点越高，高光越不容易爆，但画面会显得更平、更低对比。
  - Linear 没有 White；AgX 使用独立的 `tonemap_agx_white`（默认 **16.29**，推荐至少 **6.0**）。
- **AgX Contrast**（`tonemap_agx_contrast`，默认 **1.25**）：只对 AgX 有效；把暗部压暗、亮部提亮，文档说它比 adjustment contrast 质量更好且**没有额外性能开销**。

## SSAO / SSIL

- **SSAO 只作用于环境光**，不影响直射光。只开 SSAO 再开一盏灯，常常看不出效果；想让直射光也有 AO，把 `Light Affect` 调到 >0（不物理，但有些美术喜欢）。
- SSAO 参数：Radius（遮挡距离）、Intensity（强度）、Power（衰减分布）、Detail（细节层）、Horizon、Sharpness、Light Affect、AO Channel Affect。
- 文档明确提醒：SSAO 是屏幕空间效果，**强度要保守**，过强会在运动中很分散注意力。
- **SSIL** 是屏幕空间间接光，用来补 SDFGI/VoxelGI 覆盖不到的小细节和动态物体；它不是完整 GI，通常作为补充，附带一点类似 AO 的效果。
- SSIL 参数：Radius、Intensity、Sharpness、Normal Rejection。

## Glow

- 两个触发条件：像素超过 **HDR Threshold**（0 = 所有光都参与；1.0 = 超过 tonemap 白点的光），或 **Bloom > 0**（把整屏都送进 glow）。
- Blend Mode：Additive 最强、Screen 不会让 glow 比自身更亮、Softlight 默认最弱（适合暗场景）、Replace 只显示 glow、Mix 可手动混合。
- Levels 控制光晕大小；小 level 是物体边缘的强光晕，大 level 是覆盖全屏的雾状光晕。
- **在暗场景里，glow 很容易把黑位抬起来**；如果画面“灰”，先检查 Bloom 和 HDR Threshold，再检查 glow intensity。

## Fog（非体积雾）

- Depth Fog：按距离；Height Fog：按高度。
- `Fog Light Color` 决定远处淡出的颜色；`Aerial Perspective` 让远处偏向天空色，避免天空与雾色断层。
- 雾会造成 banding，尤其是暗部大面积渐变。

## Adjustments

- Brightness / Contrast / Saturation 是 tonemap 之后的 SDR 调整。
- **Color Correction** 可用 1D 渐变或 3D LUT（常见 17³、33³、51³、65³；LUT 导入时要把 Import 模式设为 Texture3D 并设置水平切片数）。
- 文档提醒：adjustments 在 tonemap 之后，所以 tonemap 的设置仍然有效；不要用 brightness 替代 exposure。

## 对本项目的启发

当前 `env/ship_environment.tres` 的关键值：

```text
tonemap_mode = 4 (AgX)
tonemap_exposure = 1.05
（未设置 tonemap_agx_white → 默认 16.29）
（未设置 tonemap_agx_contrast → 默认 1.25）
glow_intensity 0.45 / bloom 0.04 / hdr_threshold 1.1
ssao_intensity 2.4 / radius 1.4 / power 1.6 / light_affect 0.15
ssil_radius 4.0 / intensity 1.1
```

**最可能造成“灰绿、低对比”的三处：**

1. **AgX 白点用了默认 16.29**。这会让高光很晚才滚落，画面整体被压平；文档建议写实光照 6.0 起。先把 `tonemap_agx_white` 设到 **6.5–7.5**，再决定曝光。
2. **对比度加错了地方**。`shaders/postfx.gdshader` 里 `contrast = 1.08`、pivot 0.32，是 tonemap 之后的 SDR 对比；同时 AgX 自己还有 1.25。建议把后处理 contrast 降到 **1.0**，改用 `tonemap_agx_contrast = 1.35–1.45`（免费且质量更好）。
3. **Glow 抬黑位**。`bloom 0.04` 会把整屏都送进 glow；暗场景里这等于加了一层灰雾。建议 `glow_bloom = 0.0–0.02`、`glow_hdr_threshold = 1.25–1.4`、`glow_intensity = 0.25–0.35`，只让灯管/屏幕轻微发光。

其他建议：

- **SSAO 收敛一点**：`intensity 2.4 → 1.5–1.8`，`radius 1.4 → 0.9–1.1`，`power 1.6 → 1.3–1.4`，`light_affect` 保持 0.10–0.15。项目里的接触阴影（管道、格栅、门框）会更有“咬地”感，而不是整屏发脏。
- **SSIL 半径减半**：`radius 4.0 → 2.0–2.5`，`intensity 1.1 → 0.8–0.9`。大半径 SSIL 会把光“抹”到远处，和雾一起造成平。
- **对比度只留一个主控**：AgX contrast 负责整体曲线，postfx 只做胶片感的 lift/gamma/gain 和暗角；不要在三个地方同时加 contrast。
- **色彩调整顺序**：先定 AgX 白点/对比 → 再定曝光 → 再定雾 → 最后才动 postfx 的 saturation/gain/lift。每次只改一项。
- **暗部检查**：用一张纯灰卡或无灯角落截图，确认最暗处没有被 glow/fog 抬到 0.05 以上；否则画面一定“灰”。

验收：同一机位对比改前改后，暗部直方图左端更靠 0，灯管附近仍有柔和高光，中间调不被压死。
