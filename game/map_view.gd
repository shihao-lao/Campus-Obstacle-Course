extends Control

signal picked(key: String)
const Places = preload("res://game/places.gd")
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
const LABELS = [
    ["exam","5 号教学楼",Vector2(-40,-45)],
    ["bed","宿舍 7 栋",Vector2(8,45)],
    ["stage","3 号教学楼",Vector2(-40,-20)],
    ["books","图书馆",Vector2(12,-20)],
    ["track","2 号体育场",Vector2(49,-22)],
    ["meal","嘉会园",Vector2(-44,26)],
    ["pickup","取餐柜",Vector2(-35,13)],
    ["club","求索广场",Vector2(-13,-12)],
    ["market","后街夜市",Vector2(48,27)]
]

func xy(p: Vector2) -> Vector2:
    return size*.5+p*scale_xy

func update_from(pos: Vector2, yaw: float, friend: Vector2, key: String, dest: Vector2, route: PackedVector2Array) -> void:
    me = pos
    heading = yaw
    other = friend
    target = key
    target_pos = dest
    path = route
    queue_redraw()

func block(center: Vector2, unit: Vector2, color: Color) -> void:
    draw_rect(Rect2(xy(center-unit*.5),unit*scale_xy),color)

func tag(center: Vector2, title: String, fill: Color, color: Color, key: String) -> void:
    var f := 15
    var txt := map_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,f)
    var area := Rect2(center-Vector2(txt.x*.5+7,13),Vector2(txt.x+14,26))
    var style := StyleBoxFlat.new()
    style.set_corner_radius_all(6)
    style.bg_color = fill
    draw_style_box(style,area)
    draw_string(map_font,Vector2(area.position.x+7,center.y+5),title,HORIZONTAL_ALIGNMENT_LEFT,-1,f,color)
    hit_zones[key] = area.grow(2)

func _draw() -> void:
    scale_xy = minf(size.x/151.0,size.y/115.0)
    hit_zones.clear()
    var style := StyleBoxFlat.new()
    style.bg_color = Color("c6dbc2")
    style.set_corner_radius_all(14)
    draw_style_box(style,Rect2(Vector2.ZERO,size))
    for x in [-26,24]:
        block(Vector2(x,0),Vector2(5,108),PAPER)
    block(Vector2(-21,0),Vector2(96,5),PAPER)
    block(Vector2(0,33),Vector2(141,5),PAPER)
    block(Vector2(-22,-31),Vector2(93,5),PAPER)
    for x in [-40,12]:
        block(Vector2(x,13),Vector2(3.25,47),PAPER)
    block(Vector2(-12,-13),Vector2(20,19),Color("9ac7ab"))
    draw_circle(xy(Vector2(-12,-13)),4*scale_xy,Color("6ea4ab"))
    for row in [[-40,-20,28,16],[12,-20,28,16],[-40,-44,28,13],[10,47,27,12],[-44,24,27,11]]:
        var p := Vector2(row[0],row[1])
        var dims := Vector2(row[2],row[3])
        block(p+Vector2(0,1),dims,Color("9e927b"))
        block(p,dims,Color("dea67b"))
        block(p,dims-Vector2(2,2),Color("f4cf9d"))
        if not mini:
            block(p,dims-Vector2(6,5),Color("eedbc1"))
    for x in [38,43,48,53,58]:
        block(Vector2(x,23),Vector2(4.6,3.8),Color("c98162"))
    for r in [20.0,18.0,16.0]:
        draw_line(xy(Vector2(49,-17)),xy(Vector2(49,-24)),Color("d49375") if r>16 else Color("82b784"),r*scale_xy*2)
        for z in [-17,-24]:
            draw_circle(xy(Vector2(49,z)),r*scale_xy,Color("d49375") if r>16 else Color("82b784"),true,-1,true)
    draw_rect(Rect2(xy(Vector2(39,-37)),Vector2(20,33)*scale_xy),PAPER,false,1.1,true)
    if not mini:
        for k in range(-65,67,5):
            if abs(k+26)>5 and abs(k-24)>5:
                for z in [5.3,-5.3,28.0]:
                    if k<20 and abs(k-12)>4 and abs(k+40)>4 and not (z>24 and k< -29 and k> -60):
                        draw_circle(xy(Vector2(k,z)),5,Color("89b081"))
    if path.size() > 0 and target!="":
        var curve := PackedVector2Array([xy(me)])
        for p in path:
            curve.append(xy(p))
        draw_polyline(curve,PAPER,3.8 if mini else 7.0,true)
        draw_polyline(curve,GOLD,2.2 if mini else 4.0,true)
    if not mini:
        for row in LABELS:
            var active: bool = target == row[0] or (target=="console" and row[0]=="stage") or (target in ["usb","roommate","record"] and row[0]=="bed")
            if (target=="patrol" and row[0]=="stage") or (target=="seats" and row[0]=="books"):
                active=true
            tag(xy(row[2]),row[1],TEAL if active else PAPER,PAPER if active else DARK,row[0])
    if target!="" and not mini and target in ["customer","dorm_drop","sports_drop"]:
        tag(xy(target_pos)+Vector2(0,22),"送到这里",GOLD,PAPER,target)
    if target!="":
        draw_circle(xy(target_pos),5 if mini else 9,PAPER)
        draw_circle(xy(target_pos),3 if mini else 6,GOLD)
    if other.is_finite():
        draw_circle(xy(other),5.7 if mini else 9,DARK)
        draw_circle(xy(other),4 if mini else 7,Color("ffb244"))
    var dot := xy(me)
    var radius := 7 if mini else 11
    var fwd := Vector2(-sin(heading),-cos(heading))
    draw_circle(dot,radius+1.5,PAPER,true,-1,true)
    draw_circle(dot,radius,DARK,true,-1,true)
    draw_colored_polygon(PackedVector2Array([dot+fwd*(radius+5),dot+fwd.rotated(2.3)*radius*.74,dot+fwd.rotated(-2.3)*radius*.74]),Color("3bd5bc"))
    if map_font:
        draw_string(map_font,Vector2(7,18),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,13,DARK)

func _gui_input(event: InputEvent) -> void:
    if not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT:
        return
    if mini:
        picked.emit("map")
        return
    for key in hit_zones:
        if hit_zones[key].has_point(event.position):
            picked.emit(key)
            return
    for row in LABELS:
        if xy(row[2]).distance_to(event.position)<49:
            picked.emit(row[0])
            return
