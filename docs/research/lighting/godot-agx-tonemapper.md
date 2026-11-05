# Add AgX Tonemapper Option to Environment（Godot PR #87260）

- 作者/机构：Hugo Locurcio（Calinou），Allen Pestaluky、Clay John 参与；Godot Engine
- 年份：2024 提交，2025 合并进 Godot 4.x
- 链接：https://github.com/godotengine/godot/pull/87260
- 补充：Godot 4.7 `Environment` 类参考 https://docs.godotengine.org/en/stable/classes/class_environment.html
- 类型：引擎 PR / 技术说明

## 摘要

AgX 是把 Blender 的 AgX view transform 移植进 Godot 的 tonemapper。它的目标是：高光不直接 clip，而是经过 sigmoid 平滑滚落；亮部去饱和；**比其它 tonemapper 更能保持色相**。代价是它是 Godot 最慢的 tonemapper（对 M2 的 Forward+ 仍然可接受）。对“单一冷白灯 + 大量金属/油漆”的船内场景，AgX 能避免灯管附近出现刺眼的纯白块，也能让不同亮度的冷白保持同一种冷白，而不是高光偏黄/偏青。

## 实现要点（来自 PR）

- 在 **Rec.2020 线性空间**里计算，与 Blender 对齐：sRGB → 线性 Rec.2020 → inset 矩阵 → log2 编码（范围约 `-12.47393 … 4.026069`）→ sigmoid 近似 → outset 矩阵 → sRGB。
- 对比度曲线用多项式近似（`15.5x⁵ − 40.14x⁴ + 31.96x³ − 6.868x² + 0.4298x − 0.00232`），不是 LUT。
- 高光通过 sigmoid 滚落，所以不会像 ACES 那样在极高亮处突然变色。
- **白点**：`tonemap_agx_white` 默认 **16.29**；Godot 文档建议写实光照至少 **6.0**。白点越高，高光保留越多，但画面越平。
- **对比度**：`tonemap_agx_contrast` 默认 **1.25**；提高它会让暗部更暗、亮部更亮，且比 adjustment contrast 质量更好、无额外性能开销。
- PR 为了性能**省略了 Blender 的 chroma/hue rotation 步骤**，所以和 Blender 相比仍有轻微黄/蓝色相偏移；这在游戏里通常不是问题。
- PR 预览图使用 whitepoint 6.0；也展示了 AgX Punchy（更接近 ACES 的对比/饱和）和 white 16.0 的差异。

## 为什么它对“灰”有影响

AgX 的设计目标之一是“让亮部柔和地滚落”，副作用是**默认白点 16.29 时，中间调整体被压平**：灯管很亮但不爆，墙面却只到中灰，暗部又被抬起。很多团队会误以为是雾或材质问题，其实是 tonemap 的白点太高。Godot 文档明确写：White 越高，“may make the scene appear lower contrast”。

另一个常见错误是：AgX 已经做了对比，后处理又加一层 SDR contrast，结果暗部被压死、亮部又被 glow 抬起来，画面变成“灰 + 局部死黑”。

## 对本项目的启发

项目 `env/ship_environment.tres` 使用 `tonemap_mode = 4`（AgX），`tonemap_exposure = 1.05`，但没有设置 `tonemap_agx_white` 和 `tonemap_agx_contrast`，所以吃的是默认 **16.29 / 1.25**。这和截图里“整体灰、灯不够亮、暗部不够黑”高度吻合。

建议：

1. **先设白点**：`tonemap_agx_white = 6.5–7.5`。这是单项改动里对“灰”影响最大的。白点降到 6.5 后，灯管会开始有真正的高光，墙面中间调会被拉开。
2. **再加对比**：`tonemap_agx_contrast = 1.35–1.45`。不要同时把 `shaders/postfx.gdshader` 的 `contrast` 从 1.08 往上加；先把 postfx contrast 降回 **1.0**，让 AgX 做唯一的主对比。
3. **曝光最后调**：`tonemap_exposure` 保持 0.95–1.1；白点和对比确定后，用曝光把“最亮灯管”和“最暗角落”放到合适位置。
4. **不要再叠加去饱和**：AgX 本身会让高光去饱和；postfx 再把 `saturation = 0.8` 会进一步把画面推向灰绿。建议 `saturation = 0.95–1.0`，颜色交给材质和灯光。
5. **冷白统一**：AgX 保色相好，意味着 `LIGHT_COL (0.86,0.94,0.92)` 的微绿会被忠实保留。把灯色改成 `(0.90,0.95,1.0)` 这类“冷白偏蓝”，比事后在 postfx 里加青更干净。
6. **对比测试**：同一机位分别用 AgX white 6.5 / 8.0 / 16.29 截三张，缩到 25% 看缩略图；如果 16.29 那张的暗部和中间调粘在一起，就说明白点确实太高。
7. **性能**：AgX 是最慢的 tonemapper，但在 M2 的 Forward+ 上通常不是瓶颈；真正贵的是 SDFGI 和体积雾。不要为了省几毫秒换回 ACES，除非你愿意重新调整套灯。

验收：灯管中心接近纯白但不糊成一片；墙面仍有中间调层次；暗部能读出管道/格栅的轮廓，而不是一片灰绿。
