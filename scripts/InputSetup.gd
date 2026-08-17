extends Node
## 运行时注册 InputMap（避免 project.godot 里手写脆弱语法）
## 作为 autoload 在游戏启动时自动执行

func _ready() -> void:
    _register_action("p1_left",   KEY_A)
    _register_action("p1_right",  KEY_D)
    _register_action("p1_jump",   KEY_W)
    _register_action("p1_anchor", KEY_SHIFT)  # 左 Shift

    _register_action("p2_left",   KEY_LEFT)
    _register_action("p2_right",  KEY_RIGHT)
    _register_action("p2_jump",   KEY_UP)
    _register_action("p2_anchor", KEY_ENTER)  # 用 Enter 更好按（右 Shift 键位识别不稳定）

    # 全局：ESC 退出、R 重生
    _register_action("ui_pause",  KEY_ESCAPE)
    _register_action("dbg_respawn", KEY_R)

    print("[InputSetup] 输入映射已注册。P1: WASD+Shift | P2: 方向键+Enter | R:重生 | ESC:退出")

func _register_action(action_name: String, keycode: int) -> void:
    if InputMap.has_action(action_name):
        InputMap.erase_action(action_name)
    InputMap.add_action(action_name, 0.2)
    var ev := InputEventKey.new()
    ev.keycode = keycode
    InputMap.action_add_event(action_name, ev)
