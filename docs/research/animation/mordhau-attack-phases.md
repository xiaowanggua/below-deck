# Mordhau Attack Phases & Weapon Timing（Triternion / 社区文档）

- **作者 / 团队**：Triternion（Mordhau）；社区 wiki、官方补丁说明与 modding 文档
- **年份**：2017–2023（游戏版本与文档持续更新）
- **攻击阶段**：https://mordhau.fandom.com/wiki/Attack_Phases
- **官方补丁说明**：https://steamcommunity.com/groups/mordhau/announcements/
- **Modding 文档**：https://mordhau-mods.gitbook.io/tutorials/docs/modding/custom-content/creating-custom-weapons/weapon-variables
- **类型**：游戏数据 / 社区 wiki / 官方补丁说明

## 为什么值得读

Mordhau 把近战攻击拆成非常细的**确定性阶段**，每个阶段有明确的毫秒数，而且官方会以 25–50 ms 为单位调。它和《最后生还者》的“2–3 帧挥击”是两种极端：一个追求写实、可读、可招架的剑斗；一个追求电影化的暴力。触手项目可以从中借用“阶段命名”和“early release”的概念，而不是照搬它的慢速。

## 内容摘要

### 1. 攻击阶段

Mordhau 的攻击被拆成：

1. **Windup**（起手）
2. **Pre-Late Windup**（后段起手前）
3. **Late Windup**（后段起手）
4. **Early Release**（释放前段：武器已经在动，但还不能造成伤害，仍可被格挡/招架）
5. **Release**（释放：可以造成伤害）
6. **Late Release**（释放后段）
7. **Combo**（连段窗口）
8. **Recovery**（收招）

每个阶段都有自己的持续时间（毫秒）。关键点：**“武器在动”和“能造成伤害”是分开的**。这就是 early release。

### 2. 时间范围

Modding 文档给的是可调范围：

- **Windup**：快速武器 **0.3–0.5 s**；慢速武器 **>0.5 s**，但不要超过 **1 s**；
- **Release**：快速武器 **0.3–0.45 s**；慢速武器 **0.5–0.8 s**；
- **默认推荐 release**：**0.525 s**；
- 如果 windup/release 都超过 **0.7 s**，武器会非常难用，但也可以很有趣。

社区 wiki 的逐武器数据（未对游戏文件验证）：

- Scimitar：windup **525 ms**，recovery **400 ms**；
- Mace：windup **600 ms**，release **475 ms**，recovery **600 ms**。

官方补丁说明里的其他数字：

- 最大 strike release 设为 **550 ms**；
- 刺击总时长（windup + release）约 **1 s** 上限；
- feint lockout **350 ms**；
- riposte/combo feint lockout **375 ms**；
- parry window 从 **0.425 s** 调到 **0.450 s**；
- 很多调整以 **25 ms / 50 ms** 为步长。

### 3. 设计哲学：确定性优先

开发者说他们更偏好“deterministic damage states”而不是平滑曲线；使用 glancing hits 和 early release，让玩家能明确知道“这一下会不会中”。这对触手项目也成立：**触手扫过时，命中/不命中要有清楚的帧，而不是靠连续碰撞体每帧随机**。

### 4. 起手越长，越可读，也越容易被反击

Mordhau 的慢是设计选择：给对手读招和招架的时间。触手是 PvE 为主，不需要这么慢；但“起手时间 = 可读性 = 风险”这个关系仍然成立。

## 关键数字

| 项目 | 数值 |
|---|---|
| 快速武器 windup | 0.3–0.5 s |
| 慢速武器 windup | >0.5 s，<1 s |
| 快速武器 release | 0.3–0.45 s |
| 慢速武器 release | 0.5–0.8 s |
| 推荐 release | 0.525 s |
| 最大 strike release | 550 ms |
| 刺击总时长 | 约 1 s |
| Feint lockout | 350 ms |
| Riposte/combo feint lockout | 375 ms |
| Parry window | 0.425 → 0.450 s |
| 调整步长 | 25–50 ms |

## 对本项目的启发

1. **触手比 Mordhau 快得多是合理的**：当前 0.2 / 0.15 / 0.24 s，总 0.59 s；Mordhau modding 推荐的 windup 单独就 0.3–0.5 s。不要照搬 Mordhau 的慢，但可以借它的**阶段命名**：`windup → early_release → release → follow_through → recovery`。
2. **加一个“early release”窗口**：当前伤害在 `SWEEP` 的 50% 结算。可以把 `SWEEP` 前 30–40% 定义为 early release：触手已经在动、有 whoosh、有拖尾，但**不造成伤害**；后 60–70% 才是 release。这样玩家看到触手扫到敌人却未命中时，不会觉得判定延迟。
3. **用 25 ms 步长调参**：当前参数是 0.2 / 0.15 / 0.24，可以按 0.025 s 微调，而不是 0.05 s 大跳。推荐先试 **0.25 / 0.125 / 0.275**，总时长 0.65 s。
4. **命中状态要确定**：`_resolve_swipe()` 在 50% 处一次结算，已经是确定性的；不要改成每帧连续检测，否则会出现“同一敌人被同一挥击打两次”或“擦边时有时无”。
5. **招架/防御窗口不适合触手**：本作没有格挡，不需要 0.45 s parry window；但如果之后加“触手被子弹打断”的机制，可以借用 350 ms 的 lockout 概念。
6. **不要同时加长 windup 和 release**：Mordhau 的经验是两者都超过 0.7 s 会非常难用。触手总时长控制在 **0.6–0.75 s**，超过 0.8 s 就会感觉“挥不动”。
