extends Area2D
class_name Checkpoint

## 检查点触发器

const PlayerScript = preload("res://scripts/Player.gd")
const GameManagerScript = preload("res://scripts/GameManager.gd")

@export var index: int = 0
@export var game_manager: NodePath

var _gm: GameManagerScript
var activated: bool = false

func _ready() -> void:
    if game_manager != NodePath(""):
        _gm = get_node(game_manager) as GameManagerScript
    body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
    if activated:
        return
    if body is PlayerScript and _gm != null:
        _gm.reach_checkpoint(index)
        activated = true
        print("[Checkpoint] 已到达检查点 %d" % index)
