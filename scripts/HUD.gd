extends CanvasLayer
class_name HUD

## HUD：显示计时器 + 死亡计数 + 通关横幅 + 弹弓张力条

const GameManagerScript = preload("res://scripts/GameManager.gd")
const PlayerScript = preload("res://scripts/Player.gd")
const RopeScript = preload("res://scripts/Rope.gd")

@export var game_manager: NodePath
@export var player_a_path: NodePath
@export var player_b_path: NodePath
@export var rope_path: NodePath

var _gm: GameManagerScript
var _pa: PlayerScript
var _pb: PlayerScript
var _rope: RopeScript

var _timer_label: Label
var _death_label: Label
var _banner: Label
var _hint_label: Label
var _tension_label: Label
var _tension_bar_bg: ColorRect
var _tension_bar_fill: ColorRect
var _anchor_hint_a: Label
var _anchor_hint_b: Label
var _completed: bool = false

func _ready() -> void:
	if game_manager != NodePath(""):
		_gm = get_node(game_manager) as GameManagerScript
		if _gm:
			_gm.level_completed.connect(_on_level_completed)
	if player_a_path != NodePath(""):
		_pa = get_node_or_null(player_a_path) as PlayerScript
	if player_b_path != NodePath(""):
		_pb = get_node_or_null(player_b_path) as PlayerScript
	if rope_path != NodePath(""):
		_rope = get_node_or_null(rope_path) as RopeScript

	_timer_label = Label.new()
	_timer_label.text = "00:00"
	_timer_label.add_theme_font_size_override("font_size", 32)
	_timer_label.add_theme_color_override("font_color", Color("#3B2A20"))
	_timer_label.position = Vector2(560, 20)
	add_child(_timer_label)

	_death_label = Label.new()
	_death_label.text = "💀 x 0"
	_death_label.add_theme_font_size_override("font_size", 24)
	_death_label.add_theme_color_override("font_color", Color("#3B2A20"))
	_death_label.position = Vector2(1100, 660)
	add_child(_death_label)

	_hint_label = Label.new()
	_hint_label.text = "P1: A/D 移动  W 跳  Shift 抓地\nP2: 方向键 移动/跳  Enter 抓地\nR 重生  ESC 退出"
	_hint_label.add_theme_font_size_override("font_size", 16)
	_hint_label.add_theme_color_override("font_color", Color("#3B2A20"))
	_hint_label.position = Vector2(20, 20)
	add_child(_hint_label)

	# --- 弹弓张力条 ---
	_tension_label = Label.new()
	_tension_label.text = "🪢 张力"
	_tension_label.add_theme_font_size_override("font_size", 18)
	_tension_label.add_theme_color_override("font_color", Color("#3B2A20"))
	_tension_label.position = Vector2(500, 640)
	add_child(_tension_label)

	_tension_bar_bg = ColorRect.new()
	_tension_bar_bg.color = Color(0.9, 0.9, 0.9, 0.7)
	_tension_bar_bg.position = Vector2(580, 645)
	_tension_bar_bg.size = Vector2(200, 20)
	add_child(_tension_bar_bg)

	_tension_bar_fill = ColorRect.new()
	_tension_bar_fill.color = Color("#B8E6C1")
	_tension_bar_fill.position = Vector2(582, 647)
	_tension_bar_fill.size = Vector2(0, 16)
	add_child(_tension_bar_fill)

	# --- Anchor 状态提示 ---
	_anchor_hint_a = Label.new()
	_anchor_hint_a.text = ""
	_anchor_hint_a.add_theme_font_size_override("font_size", 22)
	_anchor_hint_a.add_theme_color_override("font_color", Color("#FFC9D9"))
	_anchor_hint_a.add_theme_color_override("font_outline_color", Color("#3B2A20"))
	_anchor_hint_a.add_theme_constant_override("outline_size", 4)
	_anchor_hint_a.position = Vector2(20, 640)
	add_child(_anchor_hint_a)

	_anchor_hint_b = Label.new()
	_anchor_hint_b.text = ""
	_anchor_hint_b.add_theme_font_size_override("font_size", 22)
	_anchor_hint_b.add_theme_color_override("font_color", Color("#B8E6C1"))
	_anchor_hint_b.add_theme_color_override("font_outline_color", Color("#3B2A20"))
	_anchor_hint_b.add_theme_constant_override("outline_size", 4)
	_anchor_hint_b.position = Vector2(200, 640)
	add_child(_anchor_hint_b)

	_banner = Label.new()
	_banner.add_theme_font_size_override("font_size", 64)
	_banner.add_theme_color_override("font_color", Color("#FFC9D9"))
	_banner.add_theme_color_override("font_outline_color", Color("#3B2A20"))
	_banner.add_theme_constant_override("outline_size", 6)
	_banner.position = Vector2(300, 260)
	_banner.visible = false
	add_child(_banner)

func _process(_delta: float) -> void:
	if _gm == null:
		return
	if not _completed:
		var elapsed_ms: int = Time.get_ticks_msec() - _gm.level_start_time_ms
		var sec: int = int(elapsed_ms / 1000) % 60
		var m: int = int(elapsed_ms / 60000)
		_timer_label.text = "%02d:%02d" % [m, sec]
		_death_label.text = "💀 x %d" % _gm.death_count

	# 弹弓张力显示 + anchor 状态提示
	_update_tension_display()

func _update_tension_display() -> void:
	if _pa == null or _pb == null or _rope == null:
		return
	# Anchor 状态提示
	_anchor_hint_a.text = "🌸 Anchor" if _pa.is_anchored else ""
	_anchor_hint_b.text = "🌱 Anchor" if _pb.is_anchored else ""

	# 张力条：将 rest → max_stretch 映射到 0~50%，将 max_stretch → max+overstretch 映射到 50~100%
	var d: float = _pa.global_position.distance_to(_pb.global_position)
	var normal_max: float = _rope.max_stretch
	var absolute_max: float = _rope.max_stretch + _rope.draw_overstretch_max
	var ratio: float = 0.0
	if d <= _rope.rest_length:
		ratio = 0.0
	elif d <= normal_max:
		# 常规段：0.0 ~ 0.5
		ratio = 0.5 * (d - _rope.rest_length) / max(1.0, normal_max - _rope.rest_length)
	else:
		# 拉弓段：0.5 ~ 1.0
		var over: float = min(d - normal_max, _rope.draw_overstretch_max)
		ratio = 0.5 + 0.5 * over / max(1.0, _rope.draw_overstretch_max)
	_tension_bar_fill.size.x = 200.0 * ratio

	# 颜色分档：
	#   拉弓区（d > max_stretch）→ 从粉到红渐变（越拉越红，越接近满力）
	#   绷紧区（d > trigger_length 且有 anchor）→ 粉色（弹弓 READY）
	#   绷紧无 anchor → 橙色
	#   未绷紧 → 绿色
	var trigger_length: float = _rope.rest_length * (1.0 + _rope.slingshot_min_tension)
	var has_anchor: bool = _pa.is_anchored or _pb.is_anchored
	if d > normal_max and has_anchor:
		# 拉弓中：粉 → 红 渐变
		var t: float = clampf((d - normal_max) / max(1.0, _rope.draw_overstretch_max), 0.0, 1.0)
		_tension_bar_fill.color = Color("#FFC9D9").lerp(Color("#FF4A6B"), t)
		_tension_label.text = "🏹 拉弓 %.0f%%" % (t * 100.0)
	elif d >= trigger_length and has_anchor:
		_tension_bar_fill.color = Color("#FFC9D9")  # 粉色 = 弹弓 READY
		_tension_label.text = "🪢 张力 (弹弓 READY)"
	elif d >= trigger_length:
		_tension_bar_fill.color = Color("#FFB89A")  # 橙色 = 绷紧但无 anchor
		_tension_label.text = "🪢 张力 (需 anchor)"
	else:
		_tension_bar_fill.color = Color("#B8E6C1")  # 绿色 = 未绷紧
		_tension_label.text = "🪢 张力"

func _on_level_completed(time_sec: float, deaths: int) -> void:
	_completed = true
	_banner.text = "🌸 通关！🌱\n%.1fs · 死亡 %d 次" % [time_sec, deaths]
	_banner.visible = true
