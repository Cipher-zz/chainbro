# Chained Runners · 项目根 README

> 48h Gamejam · Godot 4.7+ · 本地双人 · 2D 赛璐璐清新可爱风
> 角色灵感：《千与千寻》煤球 × 《皮克敏》头顶植物

> ✅ 已用 **Godot 4.7.1** headless 模式验证：全部脚本 parse 通过，场景加载零错误，运行 500 帧无 warning。

---

## ⚡ 快速开始（5 分钟内跑起来）

### 1. 前置

- 安装 **Godot 4.7+**（用户环境：`D:\steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe`）
- 无需额外插件、无需美术资源（角色是纯代码绘制）

### 2. 打开项目

1. 启动 Godot 4.7
2. 点击「Import」→ 选择 `C:\Users\zhangbo32\Desktop\ChainedRunners\project.godot`
3. 点击「Edit」进入编辑器

### 3. 运行

- 按 **F5** 或点击右上角三角形运行按钮
- 首次运行会弹窗问「Main Scene not defined」→ 选择 `scenes/Main.tscn`
- 之后 F5 直接跑

---

## 🎮 操作说明

| | 玩家 1 · 炭花 Sumika 🌸 | 玩家 2 · 煤苗 Sumina 🌱 |
|---|---|---|
| 移动 | `A` / `D` | `←` / `→` |
| 跳跃 | `W` | `↑` |
| 抓地 (Anchor) | `左 Shift` | `Enter` |

**全局键**：
- `R` —— 立即重生到最近检查点（Debug）
- `ESC` —— 退出游戏

**核心技巧**：
- 两只煤球被藤蔓糖绳绑在一起
- 一方按住 **Anchor**（抓地）时会钉在地上；另一方就能借绳荡出去或蓄力弹到远处
- 绳绷紧时冲刺会把队友**拽动**（施加力）

### 🎯 弹弓助力 (Slingshot) —— 通关必备！

**没有二段跳，垂直突破全靠这个：**

1. 一方跑到远处按住 **Anchor**（`Shift` 或 `Enter`）
2. 另一方等绳**绷紧**（能看到绳被拉直）
3. 从地面按 **跳跃** → 立即获得额外向上冲量，**能跳到平时到不了的高度**

关卡里的高平台单跳跳不上去 —— 一定要配合队友 anchor 才能上去。

**技巧**：
- 绳越紧、弹弓越强（张力线性缩放）
- 冷却 0.5s，别乱按
- 空中跳跃不会触发弹弓，必须**从地面起跳**

---

## 🗺️ 第 1 关卡布局

```
                                         🌸🌱
                                        ┌─────┐
                                        │Goal │  <- 终点（双人同时进入）
                                        └─────┘
                                     ┌───────────┐
                                     │  高平台   │  <- 需要 anchor + 荡上来
                                     └───────────┘
                              ▓                       
                              ▓ 柱子                    
                              ▓ (缠绕点)                
                        ┌──────────┐                    
                        │ 中段平台 │                    
                        └──────────┘                    
                                                        
   [🌸P1] [🌱P2]                                        
┌─────────────────┐    ← Gap →                          
│    起始地面     │                                    
└─────────────────┘                                    
```

**通关路径**：
1. 起始地面右跑，越过 Gap 到中段平台（先熟悉绳的存在感）
2. 中段平台 → 高平台**高度差 220 px，单跳跳不上去**
3. **关键一步**：一方跑到远处或跳到中段平台边缘按 Anchor；另一方等绳绷紧后**从地面按跳**，会被弹弓弹到高平台
4. 双方登上高平台后走到金色 Goal 区域 → 通关

---

## 📁 项目文件

```
ChainedRunners/
├── project.godot           Godot 项目配置（含 InputSetup autoload）
├── README.md               本文件
├── design.md               玩法设计文档（11 章）
├── timeline.md             48h 冲刺时间线
├── art_direction.md        美术方向文档（色板/规格）
├── scripts/
│   ├── InputSetup.gd       ★ Autoload 运行时注册 InputMap
│   ├── Player.gd           角色控制：跑/跳/anchor
│   ├── PlayerVisual.gd     ★ 纯代码自绘煤球 + 头顶植物
│   ├── Rope.gd             绳系统：软 spring + 硬 cap + Verlet
│   ├── GameManager.gd      流程：检查点/复活/摄像机
│   ├── Checkpoint.gd       检查点触发器
│   ├── Goal.gd             终点触发器
│   └── HUD.gd              HUD：计时/死亡计数/通关横幅
├── scenes/
│   ├── Main.tscn           ★ 主场景（打开即可玩）
│   └── README.md           场景节点树参考
└── art/
    ├── sprite_sheet_template.md   ASCII sprite sheet 模板
    (未来放美术资源)
```

---

## 🔧 常见问题排查

### Q1. 打开项目时报「Script class name conflict」
**A**：不太可能，但如果遇到 —— 关闭编辑器，删除 `.godot/` 缓存目录后重新打开。

### Q2. F5 运行后看不到角色，只有背景色
**A**：检查场景运行的是 `scenes/Main.tscn`，而不是空的默认场景。菜单栏 `Project → Project Settings → Application → Run` 确认 `Main Scene = res://scenes/Main.tscn`。

### Q3. 输入没反应
**A**：`InputSetup.gd` 应该被注册为 autoload。检查 `Project → Project Settings → AutoLoad`，应该看到一条 `InputSetup` 指向 `res://scripts/InputSetup.gd` 且已启用。控制台会在启动时打印 `[InputSetup] 输入映射已注册`。

### Q4. 绳子没显示
**A**：Rope 节点的 `player_a_path` / `player_b_path` / `line_path` NodePath 需要指向正确节点。默认已在 `Main.tscn` 中配好；如果自建场景，检查 Inspector 里的引用。

### Q5. 一直掉出屏幕死亡循环
**A**：GameManager 的 `death_y` 默认 900。如果关卡整体位置更低，可以调大。

### Q6. 想调整绳长/弹性
**A**：在编辑器里选中 `Rope` 节点，Inspector 里改：
- `rest_length` (默认 192) — 静息绳长
- `max_stretch` (默认 260) — 极限拉伸
- `spring_k` (默认 700) — 弹性系数（越大越硬）
- `pull_scale` (默认 0.6) — 拽拉力度比例
- `slingshot_boost_up` (默认 200) — 弹弓向上冲量强度
- `slingshot_boost_horizontal` (默认 100) — 弹弓水平冲量强度
- `slingshot_min_tension` (默认 0.15) — 绳需要拉伸多少才触发弹弓
- `slingshot_cooldown` (默认 0.5s) — 弹弓冷却时间

### Q7. Anchor 键位太怪（Enter）
**A**：`InputSetup.gd` 里第 12 行改成 `KEY_SHIFT` 或其他任意 keycode，保存后重启即可。

### Q8. 弹弓不生效？
**A**：检查以下 4 项：
- 一方是否**真的按住** Anchor（`Shift`/`Enter`）并在地面上（空中不算 anchor）
- 另一方是否**从地面**起跳（二段跳/空中跳不触发）
- 两人距离 > `rest_length × 1.15`（≈ 220 px），绳要绷紧
- 是否处在 0.5s 冷却内
- 触发时控制台会打印 `[Slingshot] ...`，可以对照排错

---

## 🚀 下一步开发建议

- [ ] 加入手柄支持（`InputSetup.gd` 中给每个 action 再 append 一个 `InputEventJoypadButton`）
- [ ] 加入音效（`AudioStreamPlayer` + 免费 CC0 素材）
- [ ] 加入更多 Room（复制 `Main.tscn` 改布局，做成 Level2/Level3）
- [ ] 加入金平糖收集品（`Area2D` + 计数器）
- [ ] 头顶植物「渐进开花」动画（`PlayerVisual.gd` 里读取全局 `bloom_level` 状态）
- [ ] 用真实 sprite 替换 `PlayerVisual._draw()` 的自绘（可直接把 Sprite2D 加进 PlayerA/PlayerB，隐藏 Visual 节点）

---

## Credits

- Design / Programming: <你的名字>
- Made with Godot 4.3 · 48h Gamejam
- 角色灵感致敬：吉卜力工作室《千与千寻》、任天堂《皮克敏》
