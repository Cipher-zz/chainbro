# Scenes 结构说明

Godot 4 场景推荐组织（在编辑器里手动搭建，脚本已就位）：

## Main.tscn — 主场景根

```
Main (Node2D, 挂 GameManager.gd)
├── World (Node2D)                     # 关卡内容（TileMap、机关、装饰）
│   ├── Background (ParallaxBackground)
│   ├── TileMap (TileMap)              # 平台碰撞
│   ├── Checkpoints (Node2D)
│   │   ├── CP0 (Marker2D)
│   │   ├── CP1 (Marker2D)
│   │   └── CP2 (Marker2D)
│   ├── Hazards (Node2D)               # 尖刺、压路机
│   └── Goal (Area2D)                  # 通关触发器
│
├── PlayerA (CharacterBody2D, 挂 Player.gd, input_prefix="p1")
│   ├── CollisionShape2D
│   ├── Sprite2D (软糖兔 spritesheet)
│   └── AnimationPlayer
│
├── PlayerB (CharacterBody2D, 挂 Player.gd, input_prefix="p2")
│   ├── CollisionShape2D
│   ├── Sprite2D (奶油熊 spritesheet)
│   └── AnimationPlayer
│
├── Rope (Node2D, 挂 Rope.gd)
│   └── Line2D (width=6, gradient=粉白双色, texture=麻花糖)
│
├── HUD (CanvasLayer)
│   ├── TimerLabel
│   ├── DeathCounter
│   └── PauseButton
│
└── Camera (Camera2D, current=true, position_smoothing_enabled=true)
```

## 检查点触发器

在每个 CP 旁边放一个 `Area2D`（脚本示例）：

```gdscript
extends Area2D
@export var index: int = 0
@onready var gm: GameManager = get_tree().root.get_node("Main")

func _ready() -> void:
    body_entered.connect(func(_b): gm.reach_checkpoint(index))
```

## 通关触发器 Goal.tscn

```gdscript
extends Area2D
@onready var gm: GameManager = get_tree().root.get_node("Main")
var a_in: bool = false
var b_in: bool = false

func _ready() -> void:
    body_entered.connect(_on_enter)
    body_exited.connect(_on_exit)

func _on_enter(body: Node2D) -> void:
    if body.name == "PlayerA": a_in = true
    if body.name == "PlayerB": b_in = true
    if a_in and b_in:
        gm.finish_level()

func _on_exit(body: Node2D) -> void:
    if body.name == "PlayerA": a_in = false
    if body.name == "PlayerB": b_in = false
```

## 关卡结算 Result.tscn

- 显示：通关时间 / 死亡次数 / 星级评分
- 按钮：Retry / Next Level / Main Menu

## Title.tscn（可选，H+42 后再做）

- 游戏标题 + 双人操作说明贴图
- 开始按钮 → 切到 Main.tscn

## 输入映射备忘（project.godot 中已配）

| Action | 键 | 说明 |
|---|---|---|
| p1_left / p1_right / p1_jump / p1_anchor | A D W LShift | 玩家 1 软糖兔 |
| p2_left / p2_right / p2_jump / p2_anchor | ← → ↑ RShift | 玩家 2 奶油熊 |

如需手柄，`InputMap` 中给每个 action 再 append 一个 `JoypadButton` 即可（H+38 后加）。

## 首日 6h 冲刺目标复述

- [ ] `Main.tscn` 空场景 + 两个 Player 能各自跑跳
- [ ] `Rope` 视觉一根线连接两人
- [ ] 距离约束生效：拽得动 & 不穿模
- [ ] Camera 跟中点

达成后立即进入首关白盒设计。
