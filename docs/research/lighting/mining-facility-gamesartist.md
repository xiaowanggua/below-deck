# Rusty Sci Fi Mining Facility – Environment Breakdown（Filipp Sparak，Games Artist）

- 作者/机构：Filipp Sparak（3D 艺术家），Games Artist
- 年份：2022
- 链接：https://gamesartist.co.uk/sci-fi-mining-env-filipp-sparak/
- 类型：环境 breakdown / 工业场景

## 摘要

这是一个“锈蚀科幻采矿设施”的完整环境拆解，重点是**模块化 + trim sheet + 顶点色 + 污垢 decal pass**。作者用双 UV（trim sheet + tiling）、顶点色做掉漆、最后一遍 grime decal 来“讲故事”。灯光部分不是重点，但他说得很清楚：动态光 + distance field，必要时用 shadow plane 补 GI 漏光/压暗区域。

## 具体流程

- **Blockout → 模块**：先在 3ds Max 里做简单体块，再拆成模块；边做边贴少量材质，尽早确定 aesthetic。
- **大/中/小道具**：先大后小，先做 side-dressing 找 context，再做小物件。
- **Spline 线缆**：几种电缆用 spline 铺，增加工业感。
- **双 UV**：
  - UV1：trim sheet，负责边缘磨损、面板细节；
  - UV2：tiling 材质，保持全场景 texel density 一致。
- **顶点色**：用 vertex paint 做 peeling paint（掉漆），不需要 unique map。
- **自定义 shader**：所有硬表面资产共用一个可调参的 master material，颜色/roughness/metalness 都能改；只有岩石/悬崖用 unique map。
- **Grime decal pass**：最后一遍污垢 decal，让表面可信并“give them some storytelling”；然后加 contextual decal（标识、涂鸦）。
- **灯光**：全动态；用 shadow plane 解决 Unreal distance field 的 backface bleeding / 局部压暗 / 动态 GI 不足。
- **地形**：用 displacement 让道具“坐”在地上，而不是浮在平面。

## 对“空机舱”的直接启示

作者的做法是“先大后小、先 context 后细节”。项目机舱现在的问题是**大体积设备不够**，而不是小道具不够。建议按这个顺序补：

1. **大**：主机、泵组、锅炉/热交换器、大直径管道、储罐、吊车梁、猫道下方结构。每个大设备占 2–4 个格子（4–8 m），形成遮挡和负空间。
2. **中**：阀组、控制柜、配电箱、工具架、备件架、梯子、平台、栏杆、电缆桥架。
3. **小**：仪表、阀门手轮、铭牌、警示贴、工具、抹布、杯子、烟盒、手电、血迹/油迹。
4. **贴地**：设备底部加底座/地脚螺栓/油渍 decal，避免“浮在格栅上”。
5. **顶点色/世界空间做旧**：项目 shader 已有 `grime`/`leaks`，可以再加“顶部积灰、底部油污、边缘掉漆”三层世界空间 mask；不需要 unique texture。
6. **Shadow plane / blocker**：Godot 的 SDFGI 也会有漏光；在墙后/设备下方加不可见的遮挡盒（`cast_shadow` 但不可见）或厚结构，比调 bias 更有效。
7. **Grime pass 规则**：地面沿墙 0.3 m 一圈、设备底部 0.2 m、管道法兰下方 0.5 m 竖条、门把手周围 0.4 m；这些位置比随机撒更可信。

## 对本项目的启发

- 项目的 `Kit`/`props.gd` 已经有 `pipe_run()`、`cable_tray()`、`vent_duct()`、`hanging_gear()`、`box_stack()` 等，问题是**没有在机舱里系统性地用**。可以写一个 `dress_engine_room()`：沿墙每 2–3 m 放一组立管 + 阀 + 压力表，沿猫道下方放电缆桥架，中央放 2–3 个大设备剪影。
- 用 `MatLib` 的 `rust`、`metal_rusty`、`paint_grey`、`galv` 做“旧但可读”的层次；不要让所有设备一个颜色。
- 机舱的“空”可以用**大块负空间 + 一盏主灯 + 远处暗区**解决；不要用满墙小零件填满。
- 顶点色掉漆在 Godot 里可以用 `use_vertex_color`（项目 shader 已支持）或世界空间噪声实现；程序化生成时给每个模块随机 vertex color 变化即可。

验收：站在机舱入口，画面里至少能数出 3 个大剪影（泵/罐/管道束）、2 条水平线（猫道/桥架）、1 个亮区（出口/控制台）；如果只有平墙和几根管子，就是“空”。
