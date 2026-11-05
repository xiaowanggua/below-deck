# 3D Lights and Shadows（Godot 4.7 官方文档）

- 作者/机构：Godot Engine Documentation Team
- 年份：2026（Godot 4.7 stable 文档）
- 链接：https://docs.godotengine.org/en/stable/tutorials/3d/lights_and_shadows.html
- 类型：官方文档 / 引擎参考

## 摘要

这一页是 Godot 灯光参数的“字典”：Light3D 的通用参数（energy、indirect energy、volumetric fog energy、specular、bake mode、cull mask）、阴影 bias 的取舍、Omni/Spot 的 range/attenuation/size、projector（灯片/cookie）、PCSS 的性能建议，以及 Forward+ 的 clustered 上限。对程序化布光来说，最有价值的是：**specular 可以单独关小**、**projector 能给简单的几何加上复杂的光影图案**、**spot 的阴影比 omni 便宜**。

## 通用参数

| 参数 | 作用 | 实战建议 |
|---|---|---|
| Color | 灯光颜色 | 项目已统一 `LIGHT_COL`，保持一种色相 |
| Energy | 总强度 | 不是越亮越好；灯池靠对比，不靠总量 |
| Indirect Energy | 间接光乘数（SDFGI/VoxelGI/Lightmap） | 静态灯可略高，闪烁灯低 |
| Volumetric Fog Energy | 该灯对体积雾的贡献 | 非 hero 灯设 0，省性能且防整屏发灰 |
| Negative | 减光 | 可手动压暗角落，但少用 |
| Specular | 高光斑强度 | **0 = 纯漫反射**；哑光场景应在 0.2–0.3 |
| Bake Mode | Disabled/Static/Dynamic | 静态关卡灯用 Static；会变的灯用 Dynamic |
| Cull Mask | 只照某些层 | 可做“只照亮角色”的补光 |

## 阴影与 bias

- Bias 太低 → shadow acne（阴影抹到物体上，画面发脏）；太高 → peter-panning（阴影和物体分离）。
- 文档建议优先加 **Shadow Normal Bias** 而不是 Shadow Bias；normal bias 副作用是让阴影变薄。
- 没有“一刀切”的参数，最好逐灯调。
- `shadow_blur` 越大越软、越稳，但滤镜颗粒更明显。
- PCSS（contact-hardening，`light_size > 0` 或 directional 的 angular distance > 0）很贵：只给少量大而亮的 hero 灯；给玩家一个关闭选项（运行时把 `light_size = 0` 或 `light_angular_distance = 0`）。

## Omni / Spot

- Omni 的 Range + Attenuation 是为了避免 Inverse-square 的无限远开销；Size >0 会让阴影随距离变软（PCSS）。
- Omni 阴影可用 **Dual Paraboloid**（快，可能变形）或 **Cube**（正确，慢）；装在墙上的灯用 Dual Paraboloid 通常够。
- Spot 的 Angle Attenuation 软化锥体边缘；Spot 阴影通常比 Omni 阴影快不少，顶灯优先用 Spot。
- **Projector（灯片/cookie）**：
  - 会乘以灯光颜色，所以灯会变暗，需要提高 Energy 补偿。
  - Omni 需要 360° 全景贴图；Spot 用普通 2D 贴图，像 decal 一样投影。
  - **必须开阴影** projector 才工作。
  - 过滤器是全局项目设置（Rendering → Textures → Light Projectors → Filter）。

## Forward+ 的灯数量

- 默认 **512 个 clustered elements**（omni、spot、decal、reflection probe 都算）在相机视锥内；超出会突然 pop。
- 降低 `rendering/limits/cluster_builder/max_clustered_elements` 可省 GPU；更实际的做法是给次要灯开距离淡出。
- 方向光最多 8 盏同时可见，且共享方向光阴影 atlas。

## 对本项目的启发

`scripts/build/ship_builder.gd` 的 `_light_common()` 目前：

```gdscript
l.light_volumetric_fog_energy = 1.2
l.light_specular = 0.7
l.distance_fade_begin = 24.0
l.distance_fade_length = 6.0
l.distance_fade_shadow = 12.0
l.shadow_bias = 0.015
l.shadow_normal_bias = 1.2
l.shadow_blur = 1.2
```

这里有几个和“哑光、少反光、灯池”直接冲突的点：

1. **`light_specular = 0.7` 太高**。项目规定材质偏哑光，但每盏灯仍在所有油漆/金属上打出一块高光。建议降到 **0.2–0.3**；需要金属感的地方用材质自身 roughness 控制，而不是全场 specular。
2. **`light_volumetric_fog_energy = 1.2` 对补光也生效**。`fluoro()` 里的 fill omni 也会点亮雾，等于把整间房抬灰。建议 `_light_common` 默认 0，hero 灯单独设 2.0–3.0。
3. **`shadow_normal_bias = 1.2` 偏大**。文档说 normal bias 太大会让阴影变薄，配合 0.015 的 bias 和 0.15 m 吊顶，容易让墙顶漏光或阴影“飘”。建议 **0.5–0.8**，先看墙顶和门框。
4. **`shadow_blur = 1.2`** 可以保留，但只给开阴影的 hero 灯；补光不开阴影。
5. **顶灯用 Spot 是对的**：`fluoro()` 已经是 Spot + 可选 Omni fill。建议把 fill 从 `energy * 0.32` 降到 **0.10–0.15**，并把 spot angle 从 80° 收到 **65–70°**，灯池才会出现。
6. **给灯加 cookie**：`SpotLight3D.light_projector` 用一张 256–512 的灯管/格栅图案，能让简单几何的墙面出现复杂的明暗，成本远低于加模型。记得把 energy 提高 20–30%。
7. **控制阴影灯数量**：每个视野内 12–16 盏带阴影的灯已经很重；`shadow_budget` 可以设上限，超过的灯自动 `shadow_enabled = false`。
8. **距离淡出**：`begin 24 / shadow 12 / length 6` 合理；机舱这种大空间可把 begin 提到 28–30，shadow 保持 12，避免远处灯突然消失。

验收：站在走廊中间，看两侧墙上的高光是否只剩灯管附近一小块；看灯池之间是否有真正的暗部，而不是被 fill 抹平。
