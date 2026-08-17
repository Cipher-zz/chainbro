extends Node
class_name GameManager

## 关卡流转 + 复活 + 计分

const PlayerScript = preload("res://scripts/Player.gd")

@export var player_a_path: NodePath
@export var player_b_path: NodePath
@export var camera_path: NodePath
@export var checkpoint_paths: Array[NodePath] = []
@export var death_y: float = 900.0

var player_a: PlayerScript
var player_b: PlayerScript
var camera: Camera2D
var checkpoints: Array[Node2D] = []

var current_checkpoint: int = 0
var death_count: int = 0
var level_start_time_ms: int = 0
var is_dead: bool = false
var is_completed: bool = false

signal level_completed(time_sec: float, deaths: int)

func _ready() -> void:
    level_start_time_ms = Time.get_ticks_msec()
    if player_a_path != NodePath(""):
        player_a = get_node(player_a_path) as PlayerScript
    if player_b_path != NodePath(""):
        player_b = get_node(player_b_path) as PlayerScript
    if camera_path != NodePath(""):
        camera = get_node(camera_path) as Camera2D
    for p in checkpoint_paths:
        var n: Node = get_node_or_null(p)
        if n is Node2D:
            checkpoints.append(n as Node2D)
    if player_a:
        player_a.died.connect(_on_player_died)
    if player_b:
        player_b.died.connect(_on_player_died)

func _process(_delta: float) -> void:
    if Input.is_action_just_pressed("dbg_respawn"):
        _respawn()
    if Input.is_action_just_pressed("ui_pause"):
        get_tree().quit()

func _physics_process(_delta: float) -> void:
    if is_dead or is_completed:
        _update_camera()
        return
    if player_a and player_a.global_position.y > death_y:
        _on_player_died()
        return
    if player_b and player_b.global_position.y > death_y:
        _on_player_died()
        return
    _update_camera()

func _update_camera() -> void:
    if camera == null or player_a == null or player_b == null:
        return
    var pa_pos: Vector2 = player_a.global_position
    var pb_pos: Vector2 = player_b.global_position
    var mid: Vector2 = (pa_pos + pb_pos) * 0.5
    camera.global_position = camera.global_position.lerp(mid, 0.1)
    var dist: float = pa_pos.distance_to(pb_pos)
    var target_zoom: float = clampf(remap(dist, 100.0, 400.0, 1.2, 0.7), 0.7, 1.2)
    var cz: Vector2 = camera.zoom
    camera.zoom = cz.lerp(Vector2(target_zoom, target_zoom), 0.05)

func _on_player_died() -> void:
    if is_dead or is_completed:
        return
    is_dead = true
    death_count += 1
    await get_tree().create_timer(0.5).timeout
    _respawn()
    is_dead = false

func _respawn() -> void:
    var cp: Node2D = null
    if current_checkpoint < checkpoints.size():
        cp = checkpoints[current_checkpoint]
    var pos: Vector2 = cp.global_position if cp else Vector2.ZERO
    if player_a:
        player_a.global_position = pos + Vector2(-32, -40)
        player_a.velocity = Vector2.ZERO
    if player_b:
        player_b.global_position = pos + Vector2(32, -40)
        player_b.velocity = Vector2.ZERO

func reach_checkpoint(index: int) -> void:
    if index > current_checkpoint:
        current_checkpoint = index

func finish_level() -> void:
    if is_completed:
        return
    is_completed = true
    var elapsed_ms: int = Time.get_ticks_msec() - level_start_time_ms
    var elapsed_sec: float = float(elapsed_ms) / 1000.0
    emit_signal("level_completed", elapsed_sec, death_count)
