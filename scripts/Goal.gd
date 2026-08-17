extends Area2D
class_name Goal

## 终点触发器：两名玩家同时进入即通关

const PlayerScript = preload("res://scripts/Player.gd")
const GameManagerScript = preload("res://scripts/GameManager.gd")

@export var game_manager: NodePath

var _gm: GameManagerScript
var _a_in: bool = false
var _b_in: bool = false
var _completed: bool = false

func _ready() -> void:
    if game_manager != NodePath(""):
        _gm = get_node(game_manager) as GameManagerScript
    body_entered.connect(_on_enter)
    body_exited.connect(_on_exit)

func _on_enter(body: Node2D) -> void:
    if _completed:
        return
    if body is PlayerScript:
        var p: PlayerScript = body as PlayerScript
        if p.input_prefix == "p1":
            _a_in = true
        elif p.input_prefix == "p2":
            _b_in = true
        _check()

func _on_exit(body: Node2D) -> void:
    if body is PlayerScript:
        var p: PlayerScript = body as PlayerScript
        if p.input_prefix == "p1":
            _a_in = false
        elif p.input_prefix == "p2":
            _b_in = false

func _check() -> void:
    if _a_in and _b_in and not _completed:
        _completed = true
        if _gm != null:
            _gm.finish_level()
        print("[Goal] 双人到达终点，通关！")
