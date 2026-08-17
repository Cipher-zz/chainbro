extends CharacterBody2D
class_name Player

## 玩家角色（炭花 Sumika / 煤苗 Sumina）
## 视觉由子节点 PlayerVisual (纯 _draw() 自绘) 展示
##
## 跳跃手感包含 4 项现代 2D 平台游戏标配：
##   1. Coyote Time —— 离开平台后一小段时间仍可跳
##   2. Jump Buffer —— 落地前提前按跳跃也算数
##   3. Ascend/Fall Gravity Scale —— 上升时飘、下落时快
##   4. Jump Cut —— 松开跳键立即变短跳
## 二段跳已砍掉 (max_air_jumps=0)，垂直突破必须借助绳的"弹弓助力"。

enum CharKind { SUMIKA, SUMINA }

# ---- 角色 ----
@export var char_kind: CharKind = CharKind.SUMIKA
@export var input_prefix: String = "p1"

# ---- 移动 ----
@export var move_speed: float = 280.0
@export var acceleration: float = 1800.0
@export var friction: float = 2200.0
@export var air_control: float = 0.65

# ---- 跳跃核心 ----
@export var jump_velocity: float = -560.0
@export var jump_cut_multiplier: float = 0.4
@export var max_air_jumps: int = 0               # 已砍二段跳，绳成为垂直突破的唯一手段

# ---- 跳跃"手感三件套" ----
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.12
@export var ascend_gravity_scale: float = 0.75
@export var fall_gravity_scale: float = 1.5
@export var max_fall_speed: float = 900.0

# ---- 状态（供 PlayerVisual / Rope 读取） ----
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity", 1400.0)
var air_jumps_left: int = 0
var is_anchored: bool = false
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var face_dir: int = 1
var anim_state: String = "idle"

signal died
signal jump_started   ## 玩家从地面（或 coyote 窗口内）起跳的瞬间发出 —— 供 Rope 判断是否触发弹弓

func _physics_process(delta: float) -> void:
    var anchor_pressed: bool = Input.is_action_pressed(input_prefix + "_anchor")
    is_anchored = anchor_pressed and is_on_floor()

    if is_anchored:
        velocity = Vector2.ZERO
        anim_state = "anchor"
        move_and_slide()
        return

    # --- 计时器 ---
    if is_on_floor():
        coyote_timer = coyote_time
        air_jumps_left = max_air_jumps
    else:
        coyote_timer -= delta
    jump_buffer_timer -= delta

    # --- 变重力（上升飘 + 下落快） ---
    if not is_on_floor():
        var g_scale: float = ascend_gravity_scale if velocity.y < 0 else fall_gravity_scale
        velocity.y += gravity * g_scale * delta
        velocity.y = min(velocity.y, max_fall_speed)

    # --- 水平输入 ---
    var input_x: float = Input.get_axis(input_prefix + "_left", input_prefix + "_right")
    var control: float = 1.0 if is_on_floor() else air_control
    if abs(input_x) > 0.01:
        velocity.x = move_toward(velocity.x, input_x * move_speed, acceleration * control * delta)
        face_dir = 1 if input_x > 0 else -1
    else:
        velocity.x = move_toward(velocity.x, 0, friction * delta)

    # --- Jump Buffer ---
    if Input.is_action_just_pressed(input_prefix + "_jump"):
        jump_buffer_timer = jump_buffer_time

    if jump_buffer_timer > 0.0:
        if coyote_timer > 0.0:
            velocity.y = jump_velocity
            coyote_timer = 0.0
            jump_buffer_timer = 0.0
            emit_signal("jump_started")  # 只有地面/coyote 起跳会 emit，供 Rope 判弹弓
        elif air_jumps_left > 0 and not is_on_floor():
            velocity.y = jump_velocity * 0.9
            air_jumps_left -= 1
            jump_buffer_timer = 0.0

    # --- Jump Cut ---
    if Input.is_action_just_released(input_prefix + "_jump") and velocity.y < 0:
        velocity.y *= jump_cut_multiplier

    # --- 动画状态字符串 ---
    if not is_on_floor():
        anim_state = "jump"
    elif abs(velocity.x) > 10:
        anim_state = "run"
    else:
        anim_state = "idle"

    move_and_slide()

func apply_impulse(v: Vector2) -> void:
    velocity += v

func die() -> void:
    emit_signal("died")
