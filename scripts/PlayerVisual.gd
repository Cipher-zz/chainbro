extends Node2D
class_name PlayerVisual

## 纯代码自绘的角色视觉
## 无需任何美术资源；直接读取父节点 Player 的 anim_state / face_dir / char_kind
## 包含：
##   - 呼吸动画本体
##   - 胸前 accent 高光弧（辨识度）
##   - 淡光晕层（α 可调）
##   - 头顶植物 + 随机飘落粒子（花瓣/嫩叶）
##   - 饱和度提升 saturation_boost（默认 +15%）

const PlayerScript = preload("res://scripts/Player.gd")

# --- 常量色板 ---
const COL_OUTLINE := Color("#3B2A20")
const COL_HIGHLIGHT := Color("#FFFFFF")

# --- 可调参数 ---
@export var saturation_boost: float = 1.15         # 饱和度提升倍数
@export var glow_alpha: float = 0.08               # 光晕透明度
@export var particle_life: float = 2.5             # 粒子生命秒
@export var particle_emit_min_interval: float = 0.6
@export var particle_emit_max_interval: float = 1.4

# --- 颜色（_ready 时从 base 计算 saturation_boost 后的值）---
var COL_PINK: Color
var COL_ORANGE: Color
var COL_MINT: Color
var COL_GREEN: Color
var COL_BODY_SUMIKA: Color
var COL_ACCENT_SUMIKA: Color
var COL_BODY_SUMINA: Color
var COL_ACCENT_SUMINA: Color

var t: float = 0.0
var player: PlayerScript

# --- 粒子 ---
var particles: Array = []
var _emit_timer: float = 0.0

func _ready() -> void:
	player = get_parent() as PlayerScript
	z_as_relative = true
	z_index = 10
	_init_colors()

func _init_colors() -> void:
	var b: float = saturation_boost
	COL_PINK = _boost_sat(Color("#FFC9D9"), b)
	COL_ORANGE = _boost_sat(Color("#FFB89A"), b)
	COL_MINT = _boost_sat(Color("#B8E6C1"), b)
	COL_GREEN = _boost_sat(Color("#8FD8A0"), b)
	COL_BODY_SUMIKA = _boost_sat(Color("#5A2A48"), b)
	COL_ACCENT_SUMIKA = _boost_sat(Color("#FF7BA6"), b)
	COL_BODY_SUMINA = _boost_sat(Color("#1F4A32"), b)
	COL_ACCENT_SUMINA = _boost_sat(Color("#54D68C"), b)

func _boost_sat(c: Color, factor: float) -> Color:
	var nc: Color = c
	nc.s = clampf(c.s * factor, 0.0, 1.0)
	return nc

func _process(delta: float) -> void:
	t += delta
	_update_particles(delta)
	_emit_timer -= delta
	if _emit_timer <= 0.0:
		_spawn_particle()
		_emit_timer = randf_range(particle_emit_min_interval, particle_emit_max_interval)
	queue_redraw()

# ================== 粒子系统 ==================

func _spawn_particle() -> void:
	if player == null:
		return
	# 头顶植物大约在 self 上方 60 px（本地坐标）
	# 粒子存全局坐标，让它独立于玩家运动飘落
	var head_local: Vector2 = Vector2(randf_range(-6, 6), -60 + randf_range(-3, 3))
	var spawn_global: Vector2 = self.global_position + head_local
	var p: Dictionary = {
		"pos": spawn_global,
		"vel": Vector2(randf_range(-25, 25), randf_range(-30, -5)),
		"life": particle_life,
		"max_life": particle_life,
		"rot": randf() * TAU,
		"rot_speed": randf_range(-2.5, 2.5),
	}
	particles.append(p)

func _update_particles(delta: float) -> void:
	var i: int = 0
	while i < particles.size():
		var p: Dictionary = particles[i]
		p.life -= delta
		if p.life <= 0.0:
			particles.remove_at(i)
			continue
		p.pos += p.vel * delta
		p.vel.y += 80.0 * delta                                # 弱重力
		p.vel.x *= 0.985                                        # 空气阻力
		p.vel.x += randf_range(-8.0, 8.0) * delta               # 空气扰动
		p.rot += p.rot_speed * delta
		i += 1

func _draw_particles(kind: int) -> void:
	for p in particles:
		var alpha: float = clampf(p.life / p.max_life, 0.0, 1.0)
		alpha = pow(alpha, 0.5)                                 # 后段淡出更平缓
		var local_pos: Vector2 = p.pos - self.global_position
		if kind == PlayerScript.CharKind.SUMIKA:
			_draw_petal_particle(local_pos, p.rot, alpha)
		else:
			_draw_leaf_particle(local_pos, p.rot, alpha)

func _draw_petal_particle(pos: Vector2, rot: float, alpha: float) -> void:
	var col: Color = COL_PINK
	col.a = alpha
	var size_x: float = 3.5
	var size_y: float = 4.5
	var pts: PackedVector2Array = PackedVector2Array()
	var segs: int = 12
	for i in range(segs):
		var a: float = TAU * float(i) / float(segs)
		var v: Vector2 = Vector2(cos(a) * size_x, sin(a) * size_y).rotated(rot)
		pts.append(pos + v)
	draw_colored_polygon(pts, col)
	# 花瓣描边（淡橙）
	var edge: Color = COL_ORANGE
	edge.a = alpha * 0.6
	pts.append(pts[0])
	for i in range(pts.size() - 1):
		draw_line(pts[i], pts[i + 1], edge, 1.0, true)

func _draw_leaf_particle(pos: Vector2, rot: float, alpha: float) -> void:
	var col: Color = COL_MINT
	col.a = alpha
	var size_x: float = 4.0
	var size_y: float = 2.5
	var pts: PackedVector2Array = PackedVector2Array()
	var segs: int = 10
	for i in range(segs):
		var a: float = TAU * float(i) / float(segs)
		var v: Vector2 = Vector2(cos(a) * size_x, sin(a) * size_y).rotated(rot)
		pts.append(pos + v)
	draw_colored_polygon(pts, col)
	# 叶脉描边（淡深绿）
	var edge: Color = COL_GREEN
	edge.a = alpha * 0.6
	pts.append(pts[0])
	for i in range(pts.size() - 1):
		draw_line(pts[i], pts[i + 1], edge, 1.0, true)

# ================== 主绘制 ==================

func _draw() -> void:
	if player == null:
		return

	var kind: int = player.char_kind
	var state: String = player.anim_state
	var face: int = player.face_dir

	# 根据角色选择本体色和高光色
	var body_color: Color
	var accent_color: Color
	if kind == PlayerScript.CharKind.SUMIKA:
		body_color = COL_BODY_SUMIKA
		accent_color = COL_ACCENT_SUMIKA
	else:
		body_color = COL_BODY_SUMINA
		accent_color = COL_ACCENT_SUMINA

	var breath: float = sin(t * 3.0) * 2.0
	if state == "run":
		breath = sin(t * 18.0) * 3.0
	elif state == "jump":
		breath = 0.0
	elif state == "anchor":
		breath = 2.0

	var body_w: float = 38.0
	var body_h: float = 28.0
	if state == "anchor":
		body_w = 42.0
		body_h = 22.0
	elif state == "jump":
		body_w = 32.0
		body_h = 32.0

	var center: Vector2 = Vector2(0, -body_h + breath)

	# 地面阴影
	draw_colored_polygon(_ellipse_points(Vector2(0, 4), 34, 6, 12), Color(0, 0, 0, 0.15))

	# 淡光晕：一层柔和的椭圆光晕，缓慢脉动，α=0.08（很淡但有存在感）
	var glow_c: Color = accent_color
	glow_c.a = glow_alpha
	var pulse: float = 1.0 + 0.05 * sin(t * 2.5)
	draw_colored_polygon(_ellipse_points(center, (body_w + 10) * pulse, (body_h + 8) * pulse, 24), glow_c)

	_draw_hair_tufts(center, body_w, body_h, kind, body_color)
	_draw_ellipse_filled(center, body_w, body_h, body_color)
	_draw_belly_highlight(center, body_w, body_h, accent_color)
	_draw_ellipse_outline(center, body_w, body_h, COL_OUTLINE, 2.5)
	_draw_eyes(center, state, face, kind, body_color)
	_draw_mouth(center, state, kind)
	_draw_head_plant(center + Vector2(0, -body_h - 4), kind, state)
	_draw_legs(center + Vector2(0, body_h - 2), state, body_color)

	# 粒子最后画（在最上层）
	_draw_particles(kind)


# ============= 绘制辅助 =============

func _draw_ellipse_filled(c: Vector2, rx: float, ry: float, col: Color) -> void:
	draw_colored_polygon(_ellipse_points(c, rx, ry, 24), col)

func _draw_ellipse_outline(c: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	var pts: PackedVector2Array = _ellipse_points(c, rx, ry, 24)
	pts.append(pts[0])
	for i in range(pts.size() - 1):
		draw_line(pts[i], pts[i + 1], col, width, true)

func _ellipse_points(c: Vector2, rx: float, ry: float, segs: int) -> PackedVector2Array:
	var arr: PackedVector2Array = PackedVector2Array()
	for i in segs:
		var a: float = TAU * float(i) / float(segs)
		arr.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return arr

func _draw_belly_highlight(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var arc_pts: PackedVector2Array = PackedVector2Array()
	var segs: int = 12
	for i in range(segs):
		var a: float = lerp(PI * 0.25, PI * 0.75, float(i) / float(segs - 1))
		arc_pts.append(c + Vector2(cos(a) * (rx - 4), sin(a) * (ry - 4)))
	for i in range(arc_pts.size() - 1):
		draw_line(arc_pts[i], arc_pts[i + 1], col, 4.0, true)

func _draw_hair_tufts(center: Vector2, w: float, _h: float, kind: int, body_color: Color) -> void:
	var count: int = 3 if kind == PlayerScript.CharKind.SUMIKA else 4
	var top: Vector2 = center + Vector2(0, -_h)
	for i in range(count):
		var offset_x: float = lerp(-w * 0.5, w * 0.5, float(i) / float(count - 1))
		var base: Vector2 = top + Vector2(offset_x, 2)
		var tip: Vector2 = top + Vector2(offset_x, -6.0 - float(i % 2) * 2.0)
		var poly: PackedVector2Array = PackedVector2Array([
			base + Vector2(-2, 0),
			base + Vector2(2, 0),
			tip
		])
		draw_colored_polygon(poly, body_color)

func _draw_eyes(center: Vector2, state: String, face: int, kind: int, body_color: Color) -> void:
	var eye_size: float = 6.0 if kind == PlayerScript.CharKind.SUMIKA else 7.0
	var eye_y: float = center.y - 4.0
	var eye_dx: float = 9.0
	var left_c: Vector2 = Vector2(center.x - eye_dx, eye_y)
	var right_c: Vector2 = Vector2(center.x + eye_dx, eye_y)

	if state == "anchor":
		draw_line(left_c + Vector2(-4, 0), left_c + Vector2(4, 0), COL_HIGHLIGHT, 2.0)
		draw_line(right_c + Vector2(-4, 0), right_c + Vector2(4, 0), COL_HIGHLIGHT, 2.0)
		return

	draw_circle(left_c, eye_size, COL_HIGHLIGHT)
	draw_circle(right_c, eye_size, COL_HIGHLIGHT)

	var pupil_offset: Vector2 = Vector2(float(face) * 1.5, 1.0)
	draw_circle(left_c + pupil_offset, eye_size * 0.55, body_color)
	draw_circle(right_c + pupil_offset, eye_size * 0.55, body_color)

	draw_circle(left_c + pupil_offset + Vector2(-1.5, -1.5), 1.5, COL_HIGHLIGHT)
	draw_circle(right_c + pupil_offset + Vector2(-1.5, -1.5), 1.5, COL_HIGHLIGHT)

func _draw_mouth(center: Vector2, state: String, kind: int) -> void:
	var mouth_c: Vector2 = Vector2(center.x, center.y + 5)
	if state == "jump":
		draw_circle(mouth_c, 2.5, COL_ORANGE)
		return
	if state == "anchor":
		draw_line(mouth_c + Vector2(-2, 0), mouth_c + Vector2(2, 0), COL_HIGHLIGHT, 1.5)
		return
	var pts: PackedVector2Array = PackedVector2Array()
	var mouth_w: float = 5.0 if kind == PlayerScript.CharKind.SUMIKA else 4.0
	for i in range(9):
		var tt: float = float(i) / 8.0
		var x: float = lerp(-mouth_w, mouth_w, tt)
		var y: float = sin(tt * PI) * 2.0
		pts.append(mouth_c + Vector2(x, y))
	for i in range(pts.size() - 1):
		draw_line(pts[i], pts[i + 1], COL_HIGHLIGHT, 1.5)

func _draw_head_plant(base: Vector2, kind: int, state: String) -> void:
	var sway: float = sin(t * 2.0) * 3.0
	if state == "run":
		sway = sin(t * 12.0) * 5.0
	elif state == "jump":
		sway = -4.0
	var top: Vector2 = base + Vector2(sway, -14)

	draw_line(base, top, Color("#4FA060"), 2.0)

	if kind == PlayerScript.CharKind.SUMIKA:
		for i in range(5):
			var a: float = TAU * float(i) / 5.0 + PI * 0.5
			var petal_c: Vector2 = top + Vector2(cos(a) * 5, sin(a) * 5)
			draw_circle(petal_c, 4.5, COL_PINK)
		draw_circle(top, 3.0, COL_ORANGE)
		draw_circle(top + Vector2(-1, -1), 1.0, COL_HIGHLIGHT)
	else:
		var left_leaf: Vector2 = top + Vector2(-4, 0)
		var right_leaf: Vector2 = top + Vector2(4, 0)
		_draw_leaf(left_leaf, -0.4, COL_MINT)
		_draw_leaf(right_leaf, 0.4, COL_MINT)
		var poly: PackedVector2Array = PackedVector2Array([
			top + Vector2(-2, 2),
			top + Vector2(2, 2),
			top + Vector2(0, -6),
		])
		draw_colored_polygon(poly, COL_GREEN)

func _draw_leaf(pos: Vector2, angle: float, col: Color) -> void:
	var arr: PackedVector2Array = PackedVector2Array()
	var segs: int = 10
	for i in range(segs):
		var tt: float = float(i) / float(segs - 1)
		var x: float = sin(tt * PI) * 4.0
		var y: float = lerp(0.0, -8.0, tt)
		var v: Vector2 = Vector2(x, y).rotated(angle)
		arr.append(pos + v)
	for i in range(segs - 1, -1, -1):
		var tt: float = float(i) / float(segs - 1)
		var x: float = -sin(tt * PI) * 4.0
		var y: float = lerp(0.0, -8.0, tt)
		var v: Vector2 = Vector2(x, y).rotated(angle)
		arr.append(pos + v)
	draw_colored_polygon(arr, col)

func _draw_legs(base: Vector2, state: String, body_color: Color) -> void:
	var leg_y: float = 6.0
	var leg_offset: float = 4.0

	if state == "anchor":
		draw_line(base + Vector2(-4, 0), base + Vector2(-4, 4), body_color, 3.0)
		draw_line(base + Vector2(4, 0), base + Vector2(4, 4), body_color, 3.0)
		return

	if state == "run":
		var phase: float = sin(t * 24.0)
		var left_y: float = leg_y - max(0.0, phase) * 3.0
		var right_y: float = leg_y - max(0.0, -phase) * 3.0
		draw_line(base + Vector2(-leg_offset, 0), base + Vector2(-leg_offset, left_y), body_color, 3.0)
		draw_line(base + Vector2(leg_offset, 0), base + Vector2(leg_offset, right_y), body_color, 3.0)
		return

	if state == "jump":
		draw_line(base + Vector2(-3, 0), base + Vector2(-3, 3), body_color, 3.0)
		draw_line(base + Vector2(3, 0), base + Vector2(3, 3), body_color, 3.0)
		return

	draw_line(base + Vector2(-leg_offset, 0), base + Vector2(-leg_offset, leg_y), body_color, 3.0)
	draw_line(base + Vector2(leg_offset, 0), base + Vector2(leg_offset, leg_y), body_color, 3.0)
