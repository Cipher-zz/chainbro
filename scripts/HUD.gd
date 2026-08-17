extends CanvasLayer
class_name HUD

## HUD：显示计时器 + 死亡计数 + 通关横幅

const GameManagerScript = preload("res://scripts/GameManager.gd")

@export var game_manager: NodePath

var _gm: GameManagerScript
var _timer_label: Label
var _death_label: Label
var _banner: Label
var _hint_label: Label
var _completed: bool = false

func _ready() -> void:
    if game_manager != NodePath(""):
        _gm = get_node(game_manager) as GameManagerScript
        if _gm:
            _gm.level_completed.connect(_on_level_completed)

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

    _banner = Label.new()
    _banner.add_theme_font_size_override("font_size", 64)
    _banner.add_theme_color_override("font_color", Color("#FFC9D9"))
    _banner.add_theme_color_override("font_outline_color", Color("#3B2A20"))
    _banner.add_theme_constant_override("outline_size", 6)
    _banner.position = Vector2(300, 260)
    _banner.visible = false
    add_child(_banner)

func _process(_delta: float) -> void:
    if _gm == null or _completed:
        return
    var elapsed_ms: int = Time.get_ticks_msec() - _gm.level_start_time_ms
    var sec: int = int(elapsed_ms / 1000) % 60
    var m: int = int(elapsed_ms / 60000)
    _timer_label.text = "%02d:%02d" % [m, sec]
    _death_label.text = "💀 x %d" % _gm.death_count

func _on_level_completed(time_sec: float, deaths: int) -> void:
    _completed = true
    _banner.text = "🌸 通关！🌱\n%.1fs · 死亡 %d 次" % [time_sec, deaths]
    _banner.visible = true
