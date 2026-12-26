extends Control

signal picked(key: String)
const Places = preload("res://game/places.gd")
const Plan = preload("res://game/data/campus_plan.gd")
const DARK = Color("173d3b")
const TEAL = Color("147b68")
const GOLD = Color("eb8633")
const PAPER = Color("fffdf1")
var me := Vector2.ZERO
var other := Vector2.INF
var heading := 0.0
var target := ""
var target_pos := Vector2.ZERO
var path := PackedVector2Array()
var mini := true
var map_font: Font
var scale_xy := 1.0
var hit_zones := {}
var runners := -1
var plan_tex: Texture2D
var zoom := 1.0
var pan := Vector2.ZERO
var dragging := false
var hover := ""
const LABELS = [
    ["exam", "5 号教学楼", Vector2(-63.36, -148.6)],
    ["bed", "宿舍 7 栋", Vector2(71.93, -36.25)],
    ["stage", "3 号教学楼", Vector2(-86.72, -114.72)],
    ["books", "图书馆", Vector2(76.26, -89.71)],
    ["track", "2 号体育场", Vector2(169.6, -80.0)],
    ["meal", "嘉会园", Vector2(-82.96, -20.59)],
    ["pickup", "取餐柜", Vector2(-73.39, -20.71)],
    ["club", "求索广场", Vector2(28.32, -82.32)],
    ["market", "后街夜市", Vector2(183.68, 32.4)]
]

func _ready() -> void:
    plan_tex = load("res://assets/hubu_plan.png")
    clip_contents = true
    mouse_filter = Control.MOUSE_FILTER_STOP

func fit() -> Dictionary:
    var span := Plan.PLAN_SIZE
    var s: float = minf(size.x / span.x, size.y / span.y) * zoom
    var origin: Vector2 = (size - span * s) * 0.5 + pan
    return {"scale": s, "origin": origin}

func xy(p: Vector2) -> Vector2:
    var view := fit()
    var pixel: Vector2 = Plan.to_pixel(p)
    return view.origin + pixel * view.scale

func update_from(pos: Vector2, yaw: float, friend: Vector2, key: String, dest: Vector2, route: PackedVector2Array) -> void:
    me = pos
    heading = yaw
    other = friend
    target = key
    target_pos = dest
    path = route
    queue_redraw()

func tag(center: Vector2, title: String, fill: Color, color: Color, key: String) -> void:
    var f := 14
    var txt := map_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, f)
    var area := Rect2(center - Vector2(txt.x * 0.5 + 7, 12), Vector2(txt.x + 14, 24))
    var style := StyleBoxFlat.new()
    style.set_corner_radius_all(6)
    style.bg_color = fill
    draw_style_box(style, area)
    draw_string(map_font, Vector2(area.position.x + 7, center.y + 5), title, HORIZONTAL_ALIGNMENT_LEFT, -1, f, color)
    hit_zones[key] = area.grow(2)

func draw_names(view: Dictionary) -> void:
    if map_font == null:
        return
    var font_size := clampi(int(round(11.0 * zoom)), 11, 18)
    var placed: Array[Rect2] = []
    for building in Plan.BUILDINGS:
        place_name(xy(building.c), building.name, font_size, placed)
    for track in Plan.TRACKS:
        place_name(xy(track.c), track.name, font_size, placed)
    for row in Plan.YANGLUO:
        var pixel: Vector2 = row[1]
        place_name(view.origin + pixel * view.scale, row[0], font_size, placed)
    for row in Plan.MARKS:
        var pixel: Vector2 = row[1]
        place_name(view.origin + pixel * view.scale, row[0], font_size, placed)

func place_name(at: Vector2, title: String, font_size: int, placed: Array[Rect2]) -> void:
    var extent: Vector2 = map_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
    var offsets := [Vector2.ZERO, Vector2(0, -12), Vector2(0, 12), Vector2(16, 0), Vector2(-16, 0), Vector2(0, -24), Vector2(0, 24)]
    var chosen := Rect2()
    var found := false
    for offset in offsets:
        var box := Rect2(at + offset - Vector2(extent.x * 0.5 + 2, font_size * 0.55), extent + Vector2(4, 3))
        var clash := false
        for other_box in placed:
            if box.intersects(other_box):
                clash = true
                break
        if not clash:
            chosen = box
            found = true
            break
    if not found:
        if zoom < 1.2:
            return
        chosen = Rect2(at - Vector2(extent.x * 0.5 + 2, font_size * 0.55), extent + Vector2(4, 3))
    placed.append(chosen)
    draw_rect(chosen, Color("fffdf1e6"))
    draw_string(map_font, Vector2(chosen.position.x + 2, chosen.position.y + font_size * 0.82), title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, DARK)

func building_at(screen: Vector2) -> String:
    var view := fit()
    var pixel: Vector2 = (screen - view.origin) / view.scale
    var best := ""
    var best_d: float = 18.0 / float(view.scale)
    for building in Plan.BUILDINGS:
        var c: Vector2 = Plan.to_pixel(building.c)
        var half: Vector2 = building.size / Plan.MPP * 0.5
        if absf(pixel.x - c.x) <= half.x + 2.0 and absf(pixel.y - c.y) <= half.y + 2.0:
            return building.name
        var d: float = c.distance_to(pixel)
        if d < best_d:
            best_d = d
            best = building.name
    for track in Plan.TRACKS:
        var c: Vector2 = Plan.to_pixel(track.c)
        if c.distance_to(pixel) < best_d:
            best_d = c.distance_to(pixel)
            best = track.name
    for row in Plan.MARKS:
        var mark_px: Vector2 = row[1]
        var d: float = mark_px.distance_to(pixel)
        if d < 16.0 and d < best_d + 8.0:
            best = row[0]
            best_d = d
    for row in Plan.YANGLUO:
        var mark_px: Vector2 = row[1]
        var d: float = mark_px.distance_to(pixel)
        if d < 16.0:
            return row[0]
    return best

func _draw() -> void:
    hit_zones.clear()
    var style := StyleBoxFlat.new()
    style.bg_color = Color("f4f1ea")
    style.set_corner_radius_all(14)
    draw_style_box(style, Rect2(Vector2.ZERO, size))
    var view := fit()
    scale_xy = view.scale / Plan.MPP
    if plan_tex:
        var drawn: Vector2 = Plan.PLAN_SIZE * view.scale
        draw_texture_rect(plan_tex, Rect2(view.origin, drawn), false)
    if not mini:
        draw_names(view)
        if hover != "" and map_font:
            var at := get_local_mouse_position() + Vector2(12, -18)
            var extent: Vector2 = map_font.get_string_size(hover, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
            var box := Rect2(at, extent + Vector2(12, 8))
            draw_rect(box, Color("173d3bf2"))
            draw_string(map_font, at + Vector2(6, 16), hover, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, PAPER)
    if path.size() > 0 and target != "":
        var curve := PackedVector2Array([xy(me)])
        for p in path:
            curve.append(xy(p))
        draw_polyline(curve, PAPER, 3.8 if mini else 7.0, true)
        draw_polyline(curve, GOLD, 2.2 if mini else 4.0, true)
    if not mini and target != "":
        for row in LABELS:
            var active: bool = target == row[0] or (target == "console" and row[0] == "stage") or (target in ["usb", "roommate", "record"] and row[0] == "bed")
            if (target == "patrol" and row[0] == "stage") or (target == "seats" and row[0] == "books"):
                active = true
            if active:
                tag(xy(row[2]), row[1], TEAL, PAPER, row[0])
    if target != "" and not mini and target in ["customer", "dorm_drop", "sports_drop"]:
        tag(xy(target_pos) + Vector2(0, 22), "送到这里", GOLD, PAPER, target)
    if target != "":
        draw_circle(xy(target_pos), 5 if mini else 9, PAPER)
        draw_circle(xy(target_pos), 3 if mini else 6, GOLD)
    if other.is_finite():
        draw_circle(xy(other), 5.7 if mini else 9, DARK)
        draw_circle(xy(other), 4 if mini else 7, Color("ffb244"))
    var dot := xy(me)
    var radius := 7 if mini else 11
    var fwd := Vector2(-sin(heading), -cos(heading))
    draw_circle(dot, radius + 1.5, PAPER, true, -1, true)
    draw_circle(dot, radius, DARK, true, -1, true)
    draw_colored_polygon(PackedVector2Array([dot + fwd * (radius + 5), dot + fwd.rotated(2.3) * radius * 0.74, dot + fwd.rotated(-2.3) * radius * 0.74]), Color("3bd5bc"))
    if map_font:
        draw_string(map_font, Vector2(7, 18), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, DARK)
        if not mini:
            var hint := hover if hover != "" else "楼名已标在对应位置。滚轮放大，指向楼查看名称"
            draw_rect(Rect2(8, size.y - 28, size.x - 16, 22), Color("fffdf1e0"))
            draw_string(map_font, Vector2(14, size.y - 12), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, DARK)

func _gui_input(event: InputEvent) -> void:
    if mini:
        if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            picked.emit("map")
        return
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
            zoom_at(event.position, 1.12)
            accept_event()
            return
        if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
            zoom_at(event.position, 1.0 / 1.12)
            accept_event()
            return
        if event.button_index == MOUSE_BUTTON_LEFT:
            dragging = event.pressed
            if event.pressed:
                for key in hit_zones:
                    if hit_zones[key].has_point(event.position):
                        picked.emit(key)
                        return
                for row in LABELS:
                    if xy(row[2]).distance_to(event.position) < 28:
                        picked.emit(row[0])
                        return
            return
    if event is InputEventMouseMotion:
        hover = building_at(event.position)
        if dragging:
            pan += event.relative
            clamp_pan()
        queue_redraw()

func zoom_at(screen: Vector2, factor: float) -> void:
    var before := fit()
    var pixel: Vector2 = (screen - before.origin) / before.scale
    zoom = clampf(zoom * factor, 1.0, 4.5)
    var after_scale: float = minf(size.x / Plan.PLAN_SIZE.x, size.y / Plan.PLAN_SIZE.y) * zoom
    var origin: Vector2 = screen - pixel * after_scale
    var base: Vector2 = (size - Plan.PLAN_SIZE * after_scale) * 0.5
    pan = origin - base
    clamp_pan()
    queue_redraw()

func clamp_pan() -> void:
    var s: float = minf(size.x / Plan.PLAN_SIZE.x, size.y / Plan.PLAN_SIZE.y) * zoom
    var drawn: Vector2 = Plan.PLAN_SIZE * s
    var limit := Vector2(maxf(0.0, (drawn.x - size.x) * 0.5 + 40.0), maxf(0.0, (drawn.y - size.y) * 0.5 + 40.0))
    pan.x = clampf(pan.x, -limit.x, limit.x)
    pan.y = clampf(pan.y, -limit.y, limit.y)
