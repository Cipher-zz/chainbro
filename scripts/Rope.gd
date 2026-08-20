extends Node2D
class_name Rope

## 绳子系统 —— 藤蔓糖绳
## Verlet 视觉 + 软 spring + 硬距离 cap 约束
##
## 三种"绳玩法"：
##   1. Slingshot Boost (弹弓助力)  —— 一方 anchor + 另一方从地面起跳 → 额外冲量
##   2. Draw Bow (拉弓弹射)         —— 距离 > max_stretch 时进入拉弓模式，
##                                     支持"一方 anchor + 一方拉伸" & "双方相互远离" 两种场景
##                                     松手（input 判定）后朝对方弹射
##   3. Hard Cap (硬约束冷却期)     —— 弹射后 0.4s 冷却期间，超出立即拉回

const PlayerScript = preload("res://scripts/Player.gd")

@export var player_a_path: NodePath
@export var player_b_path: NodePath
@export var line_path: NodePath

# --- 距离约束 ---
@export var rest_length: float = 192.0
@export var max_stretch: float = 260.0
@export var spring_k: float = 1400.0                 # spring 力峰值（在 max_stretch 时的每秒 impulse）
@export var spring_curve: float = 2.0                # spring 力曲线次方：1=线性 / 2=二次
@export var damping: float = 4.0
@export var pull_scale: float = 0.6
@export var segment_count: int = 18
@export_range(0.0, 1.0) var hard_cap_damping: float = 1.0

# --- 绳子视觉 ---
@export var rope_color_slack: Color = Color("#6FBF7F")
@export var rope_color_taut: Color = Color("#FFB89A")
@export var rope_color_strained: Color = Color("#FF3355")
@export var rope_width_base: float = 6.0
@export var rope_width_max_extra: float = 4.0

# --- 拉弓弹射 ---
@export var draw_overstretch_max: float = 100.0      # 允许过拉伸的最大距离（拉弓上限）
@export var draw_resistance: float = 2500.0          # 拉伸阻力峰值（overstretch=max 时的每秒 impulse）
@export_range(0.0, 1.0) var draw_damping_min: float = 0.7  # overstretch=max 时的沿绳 velocity 保留比例（越小衰减越强）
@export var draw_release_min: float = 30.0
@export var draw_release_multiplier: float = 10.0
@export var draw_release_max_speed: float = 1400.0
@export var draw_release_input_deadzone: float = 0.15
@export var draw_release_fallback_v: float = 10.0
@export var draw_release_cooldown: float = 0.4
@export var draw_debug: bool = true

# --- 弹弓助力（跳跃触发）---
@export var slingshot_boost_up: float = 320.0
@export var slingshot_boost_horizontal: float = 120.0
@export var slingshot_min_tension: float = 0.05
@export var slingshot_cooldown: float = 0.5
@export var slingshot_debug: bool = true

# --- 拉弓状态 ---
enum DrawState { IDLE, A_ANCHOR, B_ANCHOR, BOTH_FREE }
var _draw_state: DrawState = DrawState.IDLE
var _draw_power: float = 0.0
var _release_cooldown: float = 0.0

var player_a: PlayerScript
var player_b: PlayerScript
var line: Line2D

var points: PackedVector2Array = PackedVector2Array()
var prev_points: PackedVector2Array = PackedVector2Array()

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

	if player_a:
		player_a.jump_started.connect(_on_a_jumped)
	if player_b:
		player_b.jump_started.connect(_on_b_jumped)

func _physics_process(delta: float) -> void:
	if player_a == null or player_b == null:
		return
	_cooldown_a = max(0.0, _cooldown_a - delta)
	_cooldown_b = max(0.0, _cooldown_b - delta)
	_release_cooldown = max(0.0, _release_cooldown - delta)
	_apply_distance_constraint(delta)
	_update_verlet(delta)
	_draw_line()

# ================== 弹弓助力（跳跃触发）==================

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

func _try_slingshot(jumper: PlayerScript, other: PlayerScript) -> bool:
	if jumper == null or other == null:
		return false
	var d: float = jumper.global_position.distance_to(other.global_position)
	var trigger_length: float = rest_length * (1.0 + slingshot_min_tension)
	if not other.is_anchored:
		if slingshot_debug:
			print("[Slingshot ✗] %s 起跳，但队友 %s 未 anchor" % [jumper.input_prefix, other.input_prefix])
		return false
	if d < trigger_length:
		if slingshot_debug:
			print("[Slingshot ✗] %s 起跳，距离 %.0fpx 不够绷紧（需要 > %.0fpx）" % [jumper.input_prefix, d, trigger_length])
		return false
	var tension_range: float = max(1.0, max_stretch - trigger_length)
	var tension: float = clampf((d - trigger_length) / tension_range, 0.0, 1.0)
	var to_other: Vector2 = (other.global_position - jumper.global_position).normalized()
	var boost: Vector2 = Vector2(
		to_other.x * slingshot_boost_horizontal * tension,
		-slingshot_boost_up * tension
	)
	jumper.apply_impulse(boost)
	print("[Slingshot ✓] %s 弹弓触发！tension=%.2f boost=%s" % [jumper.input_prefix, tension, boost])
	return true

# ================== 距离约束 ==================

func _apply_distance_constraint(delta: float) -> void:
	var pa: Vector2 = player_a.global_position
	var pb: Vector2 = player_b.global_position
	var diff: Vector2 = pb - pa
	var dist: float = diff.length()
	if dist < 0.001:
		return
	var dir: Vector2 = diff / dist  # 从 A 指向 B

	# --- 软 spring 力：只在 rest_length ~ max_stretch 之间施加，不进入拉弓区 ---
	if dist > rest_length and dist <= max_stretch:
		var range_len: float = max(1.0, max_stretch - rest_length)
		var t_spring: float = clampf((dist - rest_length) / range_len, 0.0, 1.0)
		var force_curve: float = pow(t_spring, spring_curve)
		var force_mag: float = force_curve * spring_k * delta
		if not player_a.is_anchored:
			_apply_spring_force(player_a, dir * force_mag * pull_scale)
		if not player_b.is_anchored:
			_apply_spring_force(player_b, -dir * force_mag * pull_scale)

	# --- 距离超过 max_stretch：拉弓 or 冷却期硬 cap ---
	if dist > max_stretch:
		var a_locked: bool = player_a.is_anchored
		var b_locked: bool = player_b.is_anchored
		if a_locked and b_locked:
			# 双 anchor（罕见）：不动
			_clear_draw_state()
		elif a_locked:
			_apply_draw_bow(delta, player_b, player_a, dist, DrawState.A_ANCHOR)
		elif b_locked:
			_apply_draw_bow(delta, player_a, player_b, dist, DrawState.B_ANCHOR)
		else:
			_apply_draw_bow_double(delta, dist, dir)
	else:
		_clear_draw_state()

func _clear_draw_state() -> void:
	_draw_power = 0.0
	_draw_state = DrawState.IDLE

# ================== 拉弓：单人（一方 anchor）==================

func _apply_draw_bow(delta: float, drawer: PlayerScript, anchor_p: PlayerScript, dist: float, state: DrawState) -> void:
	var dir_to_anchor: Vector2 = (anchor_p.global_position - drawer.global_position).normalized()
	var dir_from_anchor: Vector2 = -dir_to_anchor

	# 冷却期：走硬 cap
	if _release_cooldown > 0.0:
		var over_cd: float = dist - max_stretch
		drawer.global_position += dir_to_anchor * over_cd
		_clamp_rope_velocity_single(drawer, dir_from_anchor)
		return

	# --- 悬挂 vs 拉弓判定 ---
	# 拉弓需要"主动输入"：玩家按住远离 anchor 方向的键才算真的在拉弓
	# 未按键 + 未蓄力 = 悬挂状态 → 走硬 cap 稳住位置，不进入拉弓
	var is_actively_pulling: bool = _is_actively_pulling_single(drawer, dir_from_anchor)
	if not is_actively_pulling and _draw_power < draw_release_min:
		var over_hang: float = dist - max_stretch
		drawer.global_position += dir_to_anchor * over_hang
		_clamp_rope_velocity_single(drawer, dir_from_anchor)
		_clear_draw_state()
		return

	var overstretch: float = dist - max_stretch
	var t_ratio: float = clampf(overstretch / draw_overstretch_max, 0.0, 1.0)

	# 硬边界 clamp：position + velocity 沿绳完全归零
	if overstretch > draw_overstretch_max:
		var over_over: float = overstretch - draw_overstretch_max
		drawer.global_position += dir_to_anchor * over_over
		overstretch = draw_overstretch_max
		_clamp_rope_velocity_single(drawer, dir_from_anchor)
	else:
		# Overstretch 区：velocity 沿绳分量 damping（防震荡核心）
		var damping_factor: float = lerp(1.0, draw_damping_min, t_ratio)
		var along: float = drawer.velocity.dot(dir_from_anchor)
		drawer.velocity -= dir_from_anchor * along * (1.0 - damping_factor)

	# 蓄力
	_draw_state = state
	_draw_power = max(_draw_power, overstretch)

	# 施加阻力（保留"越拉越紧"手感）
	var resistance_impulse: float = t_ratio * t_ratio * draw_resistance * delta
	drawer.apply_impulse(dir_to_anchor * resistance_impulse)

	# Input 判定释放（松手 = 未主动按拉伸方向 = 释放）
	if _draw_power >= draw_release_min and not is_actively_pulling:
		_fire_bow_single(drawer, dir_to_anchor)

# ================== 拉弓：双人（都 free 相互远离）==================

func _apply_draw_bow_double(delta: float, dist: float, dir_ab: Vector2) -> void:
	# dir_ab: 从 A 指向 B
	# A 远离 B 方向 = -dir_ab；B 远离 A 方向 = +dir_ab

	# 冷却期：走硬 cap
	if _release_cooldown > 0.0:
		_apply_hard_cap_double(dist, dir_ab)
		return

	# --- 悬挂 vs 拉弓判定 ---
	# 双人拉弓需要至少一方"主动按远离对方方向的键"
	# 双方都在悬挂 + 未蓄力 → 走硬 cap，不进入拉弓
	var a_pulling: bool = _is_actively_pulling_single(player_a, -dir_ab)
	var b_pulling: bool = _is_actively_pulling_single(player_b, dir_ab)
	var any_pulling: bool = a_pulling or b_pulling
	if not any_pulling and _draw_power < draw_release_min:
		_apply_hard_cap_double(dist, dir_ab)
		_clear_draw_state()
		return

	var overstretch: float = dist - max_stretch
	var t_ratio: float = clampf(overstretch / draw_overstretch_max, 0.0, 1.0)
	var a_on_floor: bool = player_a.is_on_floor()
	var b_on_floor: bool = player_b.is_on_floor()

	# 硬边界 clamp：position + velocity 沿绳分量归零
	if overstretch > draw_overstretch_max:
		var over_over: float = overstretch - draw_overstretch_max
		if a_on_floor and not b_on_floor:
			player_b.global_position -= dir_ab * over_over
		elif b_on_floor and not a_on_floor:
			player_a.global_position += dir_ab * over_over
		else:
			player_a.global_position += dir_ab * (over_over * 0.5)
			player_b.global_position -= dir_ab * (over_over * 0.5)
		overstretch = draw_overstretch_max
		_clamp_rope_velocity_single(player_a, -dir_ab)
		_clamp_rope_velocity_single(player_b, dir_ab)
	else:
		# Overstretch 区：双方各自 damping 沿绳分量
		var damping_factor: float = lerp(1.0, draw_damping_min, t_ratio)
		var a_along: float = player_a.velocity.dot(-dir_ab)
		if a_along > 0.0:
			player_a.velocity += dir_ab * (a_along * (1.0 - damping_factor))
		var b_along: float = player_b.velocity.dot(dir_ab)
		if b_along > 0.0:
			player_b.velocity -= dir_ab * (b_along * (1.0 - damping_factor))

	# 蓄力
	_draw_state = DrawState.BOTH_FREE
	_draw_power = max(_draw_power, overstretch)

	# 双方各自施加阻力（朝对方 = 朝绳中心）
	var resistance_impulse: float = t_ratio * t_ratio * draw_resistance * delta
	player_a.apply_impulse(dir_ab * resistance_impulse)
	player_b.apply_impulse(-dir_ab * resistance_impulse)

	# Input 判定释放：两方都松手才释放
	if _draw_power >= draw_release_min and not a_pulling and not b_pulling:
		_fire_bow_double(dir_ab)

# ================== 硬 cap（冷却期用）==================

func _apply_hard_cap_double(dist: float, dir: Vector2) -> void:
	var overshoot: float = dist - max_stretch
	var correction: Vector2 = dir * overshoot
	var a_on_floor: bool = player_a.is_on_floor()
	var b_on_floor: bool = player_b.is_on_floor()
	if a_on_floor and not b_on_floor:
		player_b.global_position -= correction
	elif b_on_floor and not a_on_floor:
		player_a.global_position += correction
	else:
		player_a.global_position += correction * 0.5
		player_b.global_position -= correction * 0.5
	var rel_vel: Vector2 = player_b.velocity - player_a.velocity
	var separation_speed: float = rel_vel.dot(dir)
	if separation_speed > 0.0:
		var vel_correction: Vector2 = dir * separation_speed * hard_cap_damping
		if a_on_floor and not b_on_floor:
			player_b.velocity -= vel_correction
		elif b_on_floor and not a_on_floor:
			player_a.velocity += vel_correction
		else:
			player_a.velocity += vel_correction * 0.5
			player_b.velocity -= vel_correction * 0.5

# ================== 释放 ==================

func _fire_bow_single(drawer: PlayerScript, dir_to_anchor: Vector2) -> void:
	var speed: float = min(_draw_power * draw_release_multiplier, draw_release_max_speed)
	drawer.velocity += dir_to_anchor * speed
	if draw_debug:
		print("[Draw Bow ✓] %s 单人拉弓释放！draw=%.0fpx speed=%.0f" % [drawer.input_prefix, _draw_power, speed])
	_clear_draw_state()
	_release_cooldown = draw_release_cooldown

func _fire_bow_double(dir_ab: Vector2) -> void:
	var speed: float = min(_draw_power * draw_release_multiplier, draw_release_max_speed)
	# A 朝 B（+dir_ab），B 朝 A（-dir_ab）
	player_a.velocity += dir_ab * speed
	player_b.velocity += -dir_ab * speed
	if draw_debug:
		print("[Draw Bow ✓✓] 双人拉弓释放！draw=%.0fpx speed=%.0f" % [_draw_power, speed])
	_clear_draw_state()
	_release_cooldown = draw_release_cooldown

# ================== 辅助函数 ==================

## 消除某玩家沿绳分离方向的 velocity（防震荡）
func _clamp_rope_velocity_single(p: PlayerScript, dir_away: Vector2) -> void:
	var along: float = p.velocity.dot(dir_away)
	if along > 0.0:
		p.velocity -= dir_away * along

## 判断玩家是否在主动按"远离对方"方向的键
## 纯 input 判定：只看方向键输入，重力/惯性造成的位移不算"主动拉"
## （之前用 velocity fallback 会把竖直悬挂时的重力下坠误判成拉弓）
func _is_actively_pulling_single(p: PlayerScript, dir_away: Vector2) -> bool:
	var input_x: float = Input.get_axis(p.input_prefix + "_left", p.input_prefix + "_right")
	if abs(input_x) < draw_release_input_deadzone:
		return false
	# 玩家只有水平输入（左右键）；投影到"远离 anchor"方向
	# 竖直悬挂时 dir_away 近乎垂直，水平 input 点积≈0 → 不算拉弓（正确）
	var input_vec: Vector2 = Vector2(input_x, 0.0)
	var pull_amount: float = input_vec.dot(dir_away)
	return pull_amount >= draw_release_input_deadzone

## 对玩家施加 spring 力，若玩家在地面则吃掉向上分量（防地面玩家被扯离地面抖动）
func _apply_spring_force(p: PlayerScript, impulse: Vector2) -> void:
	var i: Vector2 = impulse
	if p.is_on_floor() and i.y < 0.0:
		i.y = 0.0
	p.apply_impulse(i)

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
	_update_rope_visual()

func _update_rope_visual() -> void:
	if line == null or player_a == null or player_b == null:
		return
	var d: float = player_a.global_position.distance_to(player_b.global_position)
	var color: Color
	var width: float = rope_width_base
	if d <= rest_length:
		color = rope_color_slack
	elif d <= max_stretch:
		var t: float = (d - rest_length) / max(1.0, max_stretch - rest_length)
		color = rope_color_slack.lerp(rope_color_taut, t)
	else:
		var t: float = clampf((d - max_stretch) / max(1.0, draw_overstretch_max), 0.0, 1.0)
		color = rope_color_taut.lerp(rope_color_strained, t)
		width = rope_width_base + rope_width_max_extra * t
	line.default_color = color
	line.width = width
