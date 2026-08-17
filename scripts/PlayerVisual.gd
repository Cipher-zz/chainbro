extends Node2D
class_name PlayerVisual

## 纯代码自绘的角色视觉
## 无需任何美术资源；直接读取父节点 Player 的 anim_state / face_dir / char_kind

const PlayerScript = preload("res://scripts/Player.gd")

# --- 色板 ---
const COL_BODY := Color("#1A1622")
const COL_OUTLINE := Color("#3B2A20")
const COL_HIGHLIGHT := Color("#FFFFFF")
const COL_PINK := Color("#FFC9D9")
const COL_ORANGE := Color("#FFB89A")
const COL_MINT := Color("#B8E6C1")
const COL_GREEN := Color("#8FD8A0")

var t: float = 0.0
var player: PlayerScript

func _ready() -> void:
    player = get_parent() as PlayerScript
    z_as_relative = true
    z_index = 10

func _process(delta: float) -> void:
    t += delta
    queue_redraw()

func _draw() -> void:
    if player == null:
        return

    var kind: int = player.char_kind
    var state: String = player.anim_state
    var face: int = player.face_dir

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

    draw_colored_polygon(_ellipse_points(Vector2(0, 4), 34, 6, 12), Color(0, 0, 0, 0.15))
    _draw_hair_tufts(center, body_w, body_h, kind)
    _draw_ellipse_filled(center, body_w, body_h, COL_BODY)
    _draw_ellipse_outline(center, body_w, body_h, COL_OUTLINE, 2.5)
    _draw_eyes(center, state, face, kind)
    _draw_mouth(center, state, kind)
    _draw_head_plant(center + Vector2(0, -body_h - 4), kind, state)
    _draw_legs(center + Vector2(0, body_h - 2), state)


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

func _draw_hair_tufts(center: Vector2, w: float, _h: float, kind: int) -> void:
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
        draw_colored_polygon(poly, COL_BODY)

func _draw_eyes(center: Vector2, state: String, face: int, kind: int) -> void:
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
    draw_circle(left_c + pupil_offset, eye_size * 0.55, COL_BODY)
    draw_circle(right_c + pupil_offset, eye_size * 0.55, COL_BODY)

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

func _draw_legs(base: Vector2, state: String) -> void:
    var leg_y: float = 6.0
    var leg_offset: float = 4.0

    if state == "anchor":
        draw_line(base + Vector2(-4, 0), base + Vector2(-4, 4), COL_BODY, 3.0)
        draw_line(base + Vector2(4, 0), base + Vector2(4, 4), COL_BODY, 3.0)
        return

    if state == "run":
        var phase: float = sin(t * 24.0)
        var left_y: float = leg_y - max(0.0, phase) * 3.0
        var right_y: float = leg_y - max(0.0, -phase) * 3.0
        draw_line(base + Vector2(-leg_offset, 0), base + Vector2(-leg_offset, left_y), COL_BODY, 3.0)
        draw_line(base + Vector2(leg_offset, 0), base + Vector2(leg_offset, right_y), COL_BODY, 3.0)
        return

    if state == "jump":
        draw_line(base + Vector2(-3, 0), base + Vector2(-3, 3), COL_BODY, 3.0)
        draw_line(base + Vector2(3, 0), base + Vector2(3, 3), COL_BODY, 3.0)
        return

    draw_line(base + Vector2(-leg_offset, 0), base + Vector2(-leg_offset, leg_y), COL_BODY, 3.0)
    draw_line(base + Vector2(leg_offset, 0), base + Vector2(leg_offset, leg_y), COL_BODY, 3.0)
