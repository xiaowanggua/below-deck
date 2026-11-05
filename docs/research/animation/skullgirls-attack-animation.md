# Making Fluid and Powerful Animations for Skullgirls（Mariel Cartwright, GDC 2014）

- **作者 / 团队**：Mariel Cartwright（Skullgirls 首席动画师）
- **年份**：2014（GDC 2014 Animation Bootcamp）
- **逐字记录**：https://gameindustrylibrary.com/documents/making-fluid-and-powerful-animations-for-skullgirls
- **精简版**：https://80.lv/articles/tips-on-making-fluid-and-powerful-animations
- **类型**：GDC 演讲（2D 手绘格斗游戏，帧数极度受限）

## 为什么值得读

这是“帧数不够时怎么做出力量感”的经典演讲。它把一次攻击拆成 **预备 → smear → 主攻击 key → 回到 idle** 四段，并证明 **5–6 帧**就能完成一次可读的 weak move。对没有手工动画、全部程序化生成的触手来说，这个四段结构比任何 3D 动画教程都更直接：你不需要很多帧，你需要正确的关键姿态和节奏。

## 内容摘要

### 1. 剪影（silhouette）

格斗游戏角色移动极快，剪影比细节重要。出拳要让拳头可读，防御要让姿态可读。触手攻击尤其如此：如果触手的形状和背景/手臂糊在一起，再多的拖尾也救不了。

### 2. 预备（anticipation）

> “Anticipation is what is going to give your move contrast, help it read and give it power.”

- 即使只有 **1 帧**的预备，玩家“看不见但能感觉到”；
- 她的示例 weak move 只有 **6 帧**，其中 1 帧是 Leviathan 张嘴，然后 smear，再咬合；
- 玩家角色和敌人要分开考虑：玩家要即时响应，预备可以极短；敌人需要更长 wind-up，给玩家反应时间。

### 3. 偏向关键帧（favor your keys）

帧数不够时，不要平均分配中间帧。让 in-between **偏向关键姿态**，把时间留给 key pose。她的例子基本只有两个姿态，但因为 key 被强调，动作依然清楚、snappy。

### 4. 跟随动作（follow-through）

当关键姿态之间间距太大，用头发、衣服、披风等跟随动作填补。即使角色只有一帧，只要头发/衣服还保留上一动作的流动，玩家就能读出运动方向。

如果动作没有预备，也可以**直接 snap 到命中姿态**，再让头发/衣服/触手尖追上来；跟随动作会替你做“缺失的预备”。

### 5. Smear

- 好的 smear 能填补过大的间距；
- 即使只有 **1 帧**，也能同时告诉玩家“从哪来、正在往哪去、最后到哪”；
- 可以和其他原则组合：**1 帧 overshoot** 超过最终 key，再拉回；overshoot 要放在 hit frame **之前**，用来制造打击感；
- 必要时可以“把身体拆了”：让肩膀/整个身体先冲出去，手臂再跟上；这些帧在最终动画里几乎看不见，但能感觉到。

### 6. 命中停顿（hit stop）

> “Freeze the pose of the characters on an impact before playing the rest of the animation.”

没有 hit stop，命中会显得“水/软”。这更多是程序实现，但动画师必须知道：**命中姿态本身要设计成值得停住的姿态**。

### 7. 不要过度动画

- 她早期把一个受击倒地的动作做成 21 帧，后来删掉 6 帧冗余，变成 15 帧，反而更 snappy；
- 一个大招从 45 帧删到 29 帧，动作仍然清楚；
- 一个 7 帧的 weak punch 删掉 1 帧预备，明显更跟手；
- 关键不是“每帧都画得完美”，而是“运动读得清楚”。

### 8. 攻击的四段结构

> “I try to think of a move in four parts: the anticipation, the smear, the main attack key, and the return to idle.”

这四段可以压缩到 **5–6 帧**（weak move）。关键是每段只保留一个信息，不要在同一帧里塞两个意图。

## 关键数字

| 项目 | 数值 |
|---|---|
| 一次 weak move | 5–6 帧 |
| 示例 6 帧 weak move 的预备 | 1 帧 |
| 看清一个姿态（Lico 同源） | 5–8 帧 @30 fps |
| 旧版均匀 hold | 每 3 帧 @60 fps |
| 受击倒地 | 21 帧 → 15 帧 |
| 大招 | 45 帧 → 29 帧 |
| Smear | 1 帧即可 |
| Overshoot | 1 帧超过最终 key，再拉回 |

## 对本项目的启发

1. **触手攻击严格按四段做**：
   - 预备：盘肩、收肘、触手尖向后（当前 `windup` 0.2 s = 12 帧 @60，足够）；
   - Smear：1–2 帧 @60 的拉长/拖尾（当前 `TRAIL_FRAMES = 4`，偏长，建议 2–3 帧）；
   - 主攻击 key：1 帧触手完全展开、身体前送；
   - 回到 idle：先 overshoot 5–10°，再回卷（当前 `recover` 有 sin 过冲，方向正确）。
2. **保持“1 帧预备也能被感觉到”**：如果觉得当前 0.2 s 起手太长，不要删到 0.1 s；可以保留 0.2 s，但让最后 1–2 帧有一个明显的“触手尖后拉”snap，玩家会感觉起手更短。
3. **smear 不要拖 4 帧**：4 帧 @60 = 67 ms，已经接近一次轻击的 active；建议保留最近 **3 帧**轨迹、alpha 从 0.6 衰减到 0；只在触手速度超过阈值时显示（当前 `_smear()` 已经有这个逻辑）。
4. **命中姿态值得停住**：当前 `_hitstop` 命中 100–150 ms 偏长；可以先试 70–110 ms，把 contact 帧的触手形状做成最宽、最展开的姿态，停住时才有东西看。
5. **删掉 recovery 的冗余**：0.24 s 的回收里，前 0.1 s 快速收、后 0.14 s 慢回；不要匀速。当前 `1 - pow(1-k, 2.6)` 是快出慢入，方向对；可以再加 5–8° 的过冲。
6. **“拆身体”适用于触手**：让肩膀/胸腔先转 15–20°，触手延迟 2–3 帧再甩出；这比整条触手同时启动更有鞭子感。
