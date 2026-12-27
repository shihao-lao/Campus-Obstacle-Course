extends Control

const PAPER := Color("f5f5ef")
const INK := Color("122e2c")
const PINE := Color("004d42")
const MINT := Color("ace7c1")
const GOLD := Color("ffba5b")
var regular := SystemFont.new()
var bold := SystemFont.new()
var boxes := {}

func _init() -> void:
    regular.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei"])
    bold.font_names = regular.font_names
    bold.font_weight = 700

func panel(rect: Rect2, color: Color, radius := 8, stroke := Color.TRANSPARENT) -> void:
    var key := [color,radius,stroke]
    if not boxes.has(key):
        var style := StyleBoxFlat.new()
        style.bg_color = color
        style.set_corner_radius_all(radius)
        if stroke.a>0:
            style.border_color = stroke
            style.set_border_width_all(1)
        boxes[key] = style
    draw_style_box(boxes[key],rect)

func label(pos: Vector2, value: String, font_size: int, color: Color, strong := false, centered := false) -> void:
    var f := bold if strong else regular
    if centered: pos.x -= f.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x*0.5
    var at := pos.round()
    draw_string(f,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func arrow(center: Vector2, heading: Vector2, span: float, col: Color) -> void:
    var a := heading.normalized()*span
    var b := a.orthogonal()
    var coords := PackedVector2Array([center+a,center-a*.72+b*.68,center-a*.36,center-a*.72-b*.68])
    draw_colored_polygon(coords,col)
    coords.push_back(coords[0])
    draw_polyline(coords, col,1.0,true)

func locator(center: Vector2, col: Color) -> void:
    draw_circle(center+Vector2(0,-3),6.4,col,false,2.,true)
    draw_circle(center+Vector2(0,-3),1.75,col,true,-1.,true)
    draw_polyline(PackedVector2Array([center+Vector2(-5,1),center+Vector2(0,8),center+Vector2(5,1)]),col,2.,true)

