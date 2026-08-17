extends Node2D
class_name Rope

## 绳子系统 —— 藤蔓糖绳
## Verlet 视觉 + 软 spring + 硬距离 cap 约束
## 弹弓助力：当一方 anchor、另一方从地面起跳、且绳已绷紧时，
##            给起跳方一个额外冲量（向上 + 稍朝 anchor 方向）
##            这是"必须借绳才能上高台"的核心机制。

const PlayerScript = preload("res://scripts/Player.gd")

@export var player_a_path: NodePath
@export var player_b_path: NodePath
@export var line_path: NodePath

# --- 距离约束 ---
@export var rest_length: float = 192.0
@export var max_stretch: float = 260.0
@export var spring_k: float = 700.0
@export var damping: float = 4.0
@export var pull_scale: float = 0.6
@export var segment_count: int = 18

# --- 弹弓助力 ---
@export var slingshot_boost_up: float = 200.0        # 向上冲量强度（最大值，按 tension 缩放）
@export var slingshot_boost_horizontal: float = 100.0 # 水平冲量（朝 anchor 方向）
@export var slingshot_min_tension: float = 0.15       # 绳需要拉伸多少才触发（0.15 = 需 rest*1.15 的距离）
@export var slingshot_cooldown: float = 0.5           # 冷却时间，防止刷弹弓

var player_a: PlayerScript
var player_b: PlayerScript
var line: Line2D

var points: PackedVector2Array = PackedVector2Array()
var prev_points: PackedVector2Array = PackedVector2Array()

# 弹弓冷却计时器（每方独立）
var _cooldown_a: float = 0.0
var _cooldown_b: float = 0.0

func _ready() -> void:
    if player_a_path != NodePath(""):
        player_a = get_node(player_a_path) as PlayerScript
    if player_b_path != NodePath(""):
        player_b = get_node(player_b_path) as PlayerScript
    if line_path != NodePath(""):
        line = get_node(line_path) as Line2D

    points.resize(segment_count)
    prev_points.resize(segment_count)
    if player_a and player_b:
        var start: Vector2 = player_a.global_position
        var end: Vector2 = player_b.global_position
        for i in segment_count:
            var t: float = float(i) / float(segment_count - 1)
            var p: Vector2 = start.lerp(end, t)
            points[i] = p
            prev_points[i] = p

    # 弹弓：监听双方起跳信号
    if player_a:
        player_a.jump_started.connect(_on_a_jumped)
    if player_b:
        player_b.jump_started.connect(_on_b_jumped)

func _physics_process(delta: float) -> void:
    if player_a == null or player_b == null:
        return
    _cooldown_a = max(0.0, _cooldown_a - delta)
    _cooldown_b = max(0.0, _cooldown_b - delta)
    _apply_distance_constraint(delta)
    _update_verlet(delta)
    _draw_line()

# ================== 弹弓助力 ==================

func _on_a_jumped() -> void:
    if _cooldown_a > 0.0:
        return
    if _try_slingshot(player_a, player_b):
        _cooldown_a = slingshot_cooldown

func _on_b_jumped() -> void:
    if _cooldown_b > 0.0:
        return
    if _try_slingshot(player_b, player_a):
        _cooldown_b = slingshot_cooldown

## 尝试对 jumper 施加弹弓助力（other 必须 anchored 且绳绷紧）
## 返回 true 表示已触发（供冷却使用）
func _try_slingshot(jumper: PlayerScript, other: PlayerScript) -> bool:
    if jumper == null or other == null:
        return false
    if not other.is_anchored:
        return false
    var d: float = jumper.global_position.distance_to(other.global_position)
    var trigger_length: float = rest_length * (1.0 + slingshot_min_tension)
    if d < trigger_length:
        return false
    # tension: 0 (刚过阈值) → 1 (达到 max_stretch)
    var tension_range: float = max(1.0, max_stretch - trigger_length)
    var tension: float = clampf((d - trigger_length) / tension_range, 0.0, 1.0)
    # 助力方向：垂直向上 + 朝 anchor 的水平分量
    var to_other: Vector2 = (other.global_position - jumper.global_position).normalized()
    var boost: Vector2 = Vector2(
        to_other.x * slingshot_boost_horizontal * tension,
        -slingshot_boost_up * tension
    )
    jumper.apply_impulse(boost)
    print("[Slingshot] jumper=%s tension=%.2f boost=%s" % [jumper.input_prefix, tension, boost])
    return true

# ================== 距离约束 ==================

func _apply_distance_constraint(delta: float) -> void:
    var pa: Vector2 = player_a.global_position
    var pb: Vector2 = player_b.global_position
    var diff: Vector2 = pb - pa
    var dist: float = diff.length()
    if dist < 0.001:
        return
    var dir: Vector2 = diff / dist

    if dist > rest_length:
        var stretch: float = dist - rest_length
        var force_mag: float = stretch * spring_k * delta
        if not player_a.is_anchored:
            player_a.apply_impulse(dir * force_mag * pull_scale)
        if not player_b.is_anchored:
            player_b.apply_impulse(-dir * force_mag * pull_scale)

    if dist > max_stretch:
        var overshoot: float = dist - max_stretch
        var correction: Vector2 = dir * overshoot
        var a_locked: bool = player_a.is_anchored
        var b_locked: bool = player_b.is_anchored
        if a_locked and not b_locked:
            player_b.global_position -= correction
        elif b_locked and not a_locked:
            player_a.global_position += correction
        elif not a_locked and not b_locked:
            player_a.global_position += correction * 0.5
            player_b.global_position -= correction * 0.5

# ================== Verlet 视觉 ==================

func _update_verlet(delta: float) -> void:
    var g: Vector2 = Vector2(0, 900)
    points[0] = player_a.global_position
    points[segment_count - 1] = player_b.global_position

    for i in range(1, segment_count - 1):
        var current: Vector2 = points[i]
        var prev: Vector2 = prev_points[i]
        var v: Vector2 = (current - prev) * 0.98
        var next: Vector2 = current + v + g * delta * delta
        prev_points[i] = current
        points[i] = next

    var seg_len: float = rest_length / float(segment_count - 1)
    for _iter in 5:
        for i in range(segment_count - 1):
            var p1: Vector2 = points[i]
            var p2: Vector2 = points[i + 1]
            var d: Vector2 = p2 - p1
            var length_val: float = d.length()
            if length_val < 0.001:
                continue
            var diff_ratio: float = (length_val - seg_len) / length_val
            var move: Vector2 = d * 0.5 * diff_ratio
            if i > 0:
                points[i] += move
            if i + 1 < segment_count - 1:
                points[i + 1] -= move
        points[0] = player_a.global_position
        points[segment_count - 1] = player_b.global_position

func _draw_line() -> void:
    if line == null:
        return
    var local_points: PackedVector2Array = PackedVector2Array()
    for p in points:
        local_points.append(p - line.global_position)
    line.points = local_points
