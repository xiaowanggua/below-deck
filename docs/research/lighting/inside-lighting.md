# The Lighting of INSIDE（Playdead）

- 作者/机构：Marek Bogdan（Playdead 灯光/VFX 艺术家）
- 年份：2016
- 链接：https://blog.playdead.com/articles/the_lighting_of_inside/lighting_of_inside.html
- 类型：开发者博客 / 手摆灯光案例

## 摘要

INSIDE 的画面几乎全靠“手摆的假光”堆出来：没有全局光照，甚至没有自动 AO。团队用 decal 一层层叠出 bounce light、specular、rim light、AO 和 cast shadow。Marek Bogdan 说得很直接：**“the lighting you see in INSIDE is all about layers of hand-placed decals – there is no global illumination.”** 这不是技术落后，而是为了精确控制“哪里该亮、哪里该暗”，让画面贴近 Morten 的概念图。

## 具体做法

- **分层 decal**：反弹光、镜面高光、轮廓光、AO、投影都是独立的 decal 层，可以单独调强度/颜色/形状。
- **每个效果都要支持主光**：例如玻璃能量计上的 cubemap 反射，要准确模拟“亮区在哪”；这些细节很小，但“add up and they do matter”。
- **Cookie（灯片）**：项目后期大量使用 cookie，用图案给简单几何增加阴影纹理，制造“更复杂阴影”的错觉。
- **手电阴影用 decal 假造**：男孩脚下的阴影不是实时点光阴影，而是跟随手电位置旋转/缩放的 shadow decal。原因：点光实时投影太贵。
- **目标性高保真**：因为横版相机位置可预测，团队只在玩家会看到的地方堆细节；离相机远/不聚焦的地方可以很简。
- **简单房间靠灯光成立**：一个几乎空白的房间，只要 bounce/specular/rim/AO 四层到位，就能有体积和情绪。

## 对本项目的启发

项目的船体是程序化生成的，不可能像 INSIDE 那样每个房间手摆 decal；但可以把“分层”变成**规则化生成**：

1. **把 decal 当成灯光层，而不是污渍**：在 `scripts/build/` 里加一个 `light_decals()` pass，按规则生成：
   - 灯下方的地面：一个低透明度、无阴影的暖/冷白 decal（模拟 bounce pool）；
   - 墙脚：一条 grime decal（已有 `decal_grime`）；
   - 管道法兰下方：`decal_rust_leak`；
   - 门把手/控制台前：`decal_scratches`，高度 1.2–1.6 m。
2. **cookie 是性价比最高的“复杂阴影”**：给 `fluoro()` 和 `cage_lamp()` 的 Spot 加 `light_projector`（灯管/格栅图案）。几何不用加一根 Rib，墙面就会有一圈圈明暗。注意 projector 会乘暗，energy 提高 20–30%。
3. **手电/宿主感知光用 decal 补阴影**：如果玩家有手电，脚下/光锥根部的接触阴影用跟随的 blob decal，不要开第二个阴影灯。
4. **简单房间不等于空房间**：机舱的“空”应该靠大体积设备 + 灯光层次解决，而不是堆小物件。INSIDE 的空白房间之所以成立，是因为 bounce/rim/AO 把墙角的体积做出来了；项目现在只有 SSAO + 均匀雾，所以空房间看起来像没做完。
5. **目标性细节**：只在玩家会停留/看的方向（门口、控制台、走廊尽头）加 decal 和灯；玩家不会看的背面可以省。程序化生成可以用“玩家路径距离”做权重。
6. **不要用 GI 解释一切**：INSIDE 没有 GI 也成立了；项目有 SDFGI 是优势，但不要把“暗部平”全丢给 GI。先检查灯位、cookie、decal、AO。

验收：找一个几乎空白的舱室，关掉 SDFGI 后画面仍然有体积（靠灯池 + AO + decal）；如果关掉 GI 就变成一片灰，说明灯光层次不够。
