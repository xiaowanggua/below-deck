# In-Game and Cinematic Lighting of The Last of Us（GDC 2014）

- 作者/机构：Vivian Ding（Naughty Dog 首席灯光师），Naughty Dog
- 年份：2014（GDC）；相关技术：Michał Iwanicki，SIGGRAPH 2013 “Lighting Technology of The Last of Us”
- 链接：https://www.gdcvault.com/play/1021277/In-Game-and-Cinematic-Lighting-of
- 补充报道：https://game.watch.impress.co.jp/docs/news/640861.html
- 类型：GDC 演讲 / 3A 灯光案例

## 摘要

《The Last of Us》的世界里几乎没有人工光源：白天靠太阳，室内靠手电和缝隙漏进来的光。Naughty Dog 的结论是——**既然光源少，就把“反射光（bounce light）”做到极致**。他们为这套思路加了三个技术：Dominant Directionality（主方向性）、Ambient Shadows（环境阴影）、Flashlight Bounce Lighting（手电反弹光）。这场演讲讲的是“如何让有限的光源读起来像真实世界”，而不是堆灯。

## 三个核心技术

### 1. Dominant Directionality（主方向性）

- 预烘焙每个 texel 的光源**方向、颜色、强度**，而不只是亮度。
- 有了方向，lightmap + normal map + specular map 才能让高光统一朝向主光；否则高光可能指向错误方向，甚至背对相机。
- 好处：用很低的运行时成本，做出“强光从外面灌进来”的高对比画面。
- 本质是把 SH 光场分解成 ambient（各向同性颜色）+ directional（主方向 + 颜色）两部分。

### 2. Ambient Shadows（环境阴影）

- 给角色/动态物体生成阴影，同时让阴影**也产生反弹光**，并把反弹光投到光源对面的墙/地面上。
- 普通 AO 只压暗，不区分光从哪来；Ambient Shadows 让“环境光被角色挡住后，对面墙上的反弹光也变暗”，从而使角色真正“坐”在空间里。
- 技术实现：用球体/胶囊近似角色，沿主光方向做锥形遮挡，预计算 LUT。

### 3. Flashlight Bounce Lighting（手电反弹光）

- 以前手电只照亮指向的表面；实际上光束周围会产生间接光。
- 用 **Reflective Shadow Maps**（Ke Xu 开发）近似手电的反弹光，让手电周围的地面/墙也微微亮起。
- 这个“反弹光随电量衰减”的效果还被用来叙事：手电快没电时，不只是直射光变暗，周围的反光也一起消失。

## 美术流程上的做法

- 灯光 rig 要“artist friendly”：只暴露环境光/方向光这类艺术家能理解的参数；rig 可以 lock/hide；GI 尽量烘焙；软光逐步加、逐步烘焙，保证实时性能。
- 先做 white-box（白盒）测试光照，再上贴图；否则材质颜色会干扰判断。
- 游戏内灯光和过场灯光用不同流程，但共享同一套方向性/反弹光逻辑。

## 对本项目的启发

Godot 没有现成的 Dominant Directionality 烘焙，但可以用更便宜的方式拿到同样的“读感”：

1. **用 SDFGI/SSIL 提供方向性间接光**：SDFGI 的 bounce 会把主光颜色带到对面墙；把 `sdfgi_bounce_feedback` 控制在 0.4–0.5，别让它变成均匀的环境光。SSIL 半径 2.0–2.5，补小物体和角色周围的反弹。
2. **手工补“反弹光”**：在灯池对面的墙/地板放一盏低强度、无阴影、`light_specular = 0` 的 Omni（energy 为主光的 0.10–0.15，range 3–5 m），模拟光打到金属墙面后的二次反弹。这比全局提亮更可控，也不会抹平灯池。
3. **手电/宿主视角的补光**：如果玩家有手电或寄生体的感知光，在光锥落点附近加一盏极低强度的 Omni（energy 0.2–0.4，range 2–3 m，无阴影），模拟 TLOU 的 flashlight bounce；不要用 SSIL 硬扛，SSIL 在暗场景里很容易不够。
4. **角色轮廓**：TLOU 的 ambient shadow 让角色“坐”进空间；在 Godot 里，给船员脚下加一个柔和的接触阴影 decal（`decal_grime` 或专门的 blob shadow），比只靠 SSAO 更稳，也更便宜。
5. **先白盒后贴图**：项目的 `build_test` 可以先生成无材质/灰材质版本，检查灯池和出口亮度；确定后再上 `MatLib` 的做旧材质。这样不会被绿灰墙面误导。
6. **别追求“物理正确的反弹”**：TLOU 的反弹光也是近似。项目里“一盏主光 + 一盏无高光补光 + SDFGI”已经足够；把预算花在灯位和遮挡上。

验收：站在货舱入口看对面墙，主灯照到的地方和“反弹”照到的地方亮度差 3–5 倍，但对面墙不是死黑；角色脚下有接触阴影，轮廓能从背景里分离。
