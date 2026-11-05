# Signed Distance Field Global Illumination（Godot 4.7 官方文档）

- 作者/机构：Godot Engine Documentation Team
- 年份：2026（Godot 4.7 stable 文档）
- 链接：https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/using_sdfgi.html
- 类型：官方文档 / 引擎参考

## 摘要

SDFGI 是 Godot 的实时、世界尺度 GI：它跟随相机自动更新，不需要像 VoxelGI 那样手动摆范围，适合程序化生成的船体。它支持动态灯，但**不支持动态遮挡物和动态自发光表面**；文档说它是 Godot 里最贵的 GI 技术之一。对“室内、大量重复房间、灯光以静态为主”的项目，SDFGI 是合理的；但参数不对时，它会带来漏光、过亮、相机快速移动时的级联跳变。

## 关键设置

| 设置 | 作用 | 文档建议/注意 |
|---|---|---|
| Use Occlusion | 额外射线减少漏光 | 有性能开销；不需要就别开 |
| Read Sky Light | 是否把天空光纳入 GI | 室外开；**完全室内关** |
| Bounce Feedback | 间接光反弹次数 | 常用 0.3–1.0；**>0.5 可能形成无限反馈，几秒内过亮**；画面“splotchy”时可提高 |
| Cascades | 级联数量/细节/距离 | 越多越贵，快速移动时尤其贵；快速相机建议 ≤4 |
| Min Cell Size | 最近级联的最小体素 | 越小越精确越贵；也会自动改 Cascade 0 Distance / Max Distance |
| Max Distance | SDFGI 最远距离 | 必须小于 Camera Far；超出无意义 |
| Y Scale | 垂直方向探针间距 | **75% 甚至 50% 更好**：质量更好、漏光更少，且不影响性能 |
| Energy | 间接光亮度 | 过亮时先降它，而不是降 Bounce |
| Normal/Probe Bias | 避免条纹 | 出现条纹时加 |

## 网格与灯光的 GI 模式

- 网格：Disabled（不参与）、Static（默认，参与并接收）、Dynamic（SDFGI 不支持，等同 Disabled）。
- 灯光：Disabled、Static（参与烘焙，推荐给关卡灯）、Dynamic（默认；不参与烘焙但实时贡献，较慢；只给会明显变化的灯）。
- 关键坑：Static 网格/灯被移动后，GI 会保持错误，直到相机离开再回来（重新烘焙）。门、升降门这类会动的物体不要设为 Static。

## 性能与画质

- `Sdfgi > Probe Ray Count`：太低会出现一块块的间接光。
- `Sdfgi > Frames To Converge`：默认 25；没有快速移动的 GI 灯时可设 30 提高质量。
- `Sdfgi > Frames To Update Light`：没有快速移动灯时可设 16 省性能。
- `Gi > Use Half Resolution`：省大量 GPU，但细薄物体会 aliasing。
- 相机快速移动会明显掉帧；必要时临时关闭 SDFGI，停下再开。
- 级联切换的接缝可以用雾遮住（这也是雾的一个正当用途）。

## 对本项目的启发

当前 `env/ship_environment.tres`：

```text
sdfgi_enabled = true
sdfgi_use_occlusion = true
sdfgi_read_sky_light = false
sdfgi_bounce_feedback = 0.75
sdfgi_cascades = 3
sdfgi_min_cell_size = 0.15
sdfgi_y_scale = 2
sdfgi_energy = 1.1
```

**最值得改的是 `sdfgi_y_scale = 2`。** 文档明确说默认垂直间距等于水平，而 75% 或 50% 质量更好、漏光更少；这里设成 2.0 等于把垂直探针拉稀一倍，墙体上下更容易漏光，也让间接光分布更“糊”。建议：

1. `sdfgi_y_scale = 0.5–0.75`（先试 0.6）。
2. `sdfgi_bounce_feedback = 0.4–0.5`。0.75 接近文档警告的“过亮反馈”区间，会让灰墙被间接光均匀抬亮，进一步削弱灯池。
3. `sdfgi_min_cell_size = 0.2–0.3`。船体是 2 m 网格、2.8 m 层高，0.15 m 体素过细，M2 上性价比低；0.25 左右足够表现舱壁和管道的间接光。
4. `sdfgi_use_occlusion = false`（先关，观察漏光是否可接受；有漏光再开）。
5. `sdfgi_energy = 0.9–1.0`，把“提亮暗部”的职责交给灯和 SSIL，而不是全局 GI。
6. `Max Distance` 设 48–64 m（小于 Camera Far），别让 SDFGI 算到看不见的船尾。
7. 关卡灯全部 `light_bake_mode = BAKE_STATIC`；闪烁灯/应急灯用 `BAKE_DYNAMIC` 或 `BAKE_DISABLED`。门、吊灯、移动道具的 `gi_mode` 不要用 Static。
8. 如果 M2 上帧率吃紧：先降 `cascades` 到 3（已是 3），再开 `Gi > Use Half Resolution`，最后才考虑关 SDFGI；关掉后必须用 SSIL + 手工补光顶上，否则暗部会死黑。

**和雾的配合**：SDFGI 的级联接缝在远处最明显，而项目本来就有体积雾——把雾留在 25–30 m 的远处，正好遮住级联接缝；不要把雾降到 0。

验收：找一面被灯斜照的墙，观察灯池边缘是否干净、墙顶是否漏光；相机快速转身时看远处是否出现一块块亮度跳变。
