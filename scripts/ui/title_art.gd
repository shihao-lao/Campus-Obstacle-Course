extends "res://scripts/systems/guide_style.gd"

const ITEMS := ["开始漫游","校园导览","操作指南","游戏设置","关于游戏","退出游戏"]
const STROKE := Color("c5dcd4")
const SUBTLE := Color("ffffff38")
const BACK := Rect2(959,557,140,44)
var chosen := 0
var hover := -1
var pressed := -1
var reveal := 0.
var offset := [0.,0.,0.,0.,0.,0.]
var brush := SystemFont.new()
var version := str(ProjectSettings.get_setting("application/config/version"))

func _ready() -> void:
    brush.font_names=PackedStringArray(["STXingkai","KaiTi","STKaiti","SimSun","Noto Serif CJK SC","Microsoft YaHei"])

func gradient(rect: Rect2, a: Color, b: Color, vertical:=false) -> void:
    var p:=rect.position
    var q:=rect.end
    var vertices:=PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)])
    draw_polygon(vertices,PackedColorArray([a,a,b,b] if vertical else [a,b,b,a]))

func chevron(p: Vector2, sign_x: int, color: Color) -> void:
    draw_polyline(PackedVector2Array([p+Vector2(-3*sign_x,-6),p+Vector2(3*sign_x,0),p+Vector2(-3*sign_x,6)]),color,1.9,true)

func heading(title: String, sub: String) -> void:
    draw_rect(Rect2(Vector2.ZERO,size),Color("041b1c66"))
    panel(Rect2(143,78,994,564),Color("102f2df7"),17,Color("ffffff47"))
    label(Vector2(192,143),title,31,PAPER,true)
    label(Vector2(349,140),sub,13,MINT,true)
    label(Vector2(1022,140),"Esc    返回",14,STROKE)
    draw_line(Vector2(191,166),Vector2(1094,166),SUBTLE)
    draw_line(Vector2(191,535),Vector2(1094,535),SUBTLE)

func section(at: Vector2, text: String) -> void:
    draw_rect(Rect2(at+Vector2(0,-14),Vector2(3,15)),GOLD)
    label(at+Vector2(12,0),text,17,MINT,true)

func button(r: Rect2, title: String, id: int) -> void:
    var active:=id==chosen
    if pressed==id: r=r.grow(-2)
    panel(r,MINT if active else Color("284b45"),8,SUBTLE)
    label(r.get_center()+Vector2(0,6),title,16,INK if active else PAPER,true,true)

func home_box(i: int) -> Rect2:
    if i<6: return Rect2(86,313+i*49,274,48)
    if i<8: return Rect2(1131+(i-6)*52,32,44,44)
    return Rect2(983+(i-8)*208,615,44,52)

func toolbar(enabled: bool) -> void:
    for i in [6,7,8,9]:
        var p:=home_box(i).get_center()
        var ink:=MINT if i==hover else PAPER
        if i>=8:
            chevron(p,-1 if i==8 else 1,ink)
            continue
        draw_circle(p,19. if pressed==i else 21.,Color("0a2625b8"),true,-1,true)
        draw_circle(p,21.,ink if hover==i else SUBTLE,false,1.,true)
        if i==6:
            draw_polyline(PackedVector2Array([p+Vector2(-5,5),p+Vector2(-5,-6),p+Vector2(7,-9),p+Vector2(7,3)]),ink,2.,true)
            for delta in [Vector2(-8,5),Vector2(4,3)]: draw_circle(p+delta,3.4,ink,true,-1,true)
            if not enabled: draw_line(p+Vector2(-10,-10),p+Vector2(10,10),GOLD,2.4,true)
        else:
            draw_circle(p,7.6,ink,false,1.8,true)
            draw_circle(p,3.,ink,false,1.6,true)
            for k in 8:
                var d:=Vector2.RIGHT.rotated(k*PI/4.)
                draw_line(p+7.*d,p+10.*d,ink,3.,true)

func draw_title(camera, enabled: bool) -> void:
    gradient(Rect2(0,0,790,720),Color("051d1bf5"),Color("051d1b00"))
    gradient(Rect2(0,454,1280,266),Color("05181400"),Color("041b19bd"),true)
    var alpha:=smoothstep(.0,.38,reveal)
    var rise:=12.*(1.-alpha)
    draw_set_transform(Vector2(0,rise))
    label(Vector2(99,89),"H U B E I     U N I V E R S I T Y",14,Color(MINT,alpha),true)
    draw_string(brush,Vector2(90,183),"湖北大学",HORIZONTAL_ALIGNMENT_LEFT,-1,88,Color(PAPER,alpha))
    draw_line(Vector2(100,222),Vector2(138,222),Color(GOLD,alpha),2.,true)
    label(Vector2(151,230),"武 昌 校 区 漫 游",24,Color(PAPER,alpha),true)
    label(Vector2(99,271),"在熟悉的校园里，重新遇见青春。",16,Color(STROKE,alpha))
    draw_set_transform(Vector2.ZERO)
    for i in ITEMS.size():
        var a:=smoothstep(.12+i*.038,.40+i*.038,reveal)
        var r:=home_box(i)
        var t: float=offset[i]
        var p:=r.position+Vector2(14.+19.*t-9.*(1.-a),31.)
        if pressed==i: p+=Vector2(2,2)
        if t>0.:
            gradient(r.grow(-2),Color(.62,.96,.79,.19*t*a),Color(.62,.96,.79,0.))
            draw_rect(Rect2(r.position+Vector2(1,5),Vector2(3,38)),Color(MINT,t*a))
            var dot:=r.position+Vector2(18,24)
            draw_colored_polygon(PackedVector2Array([dot+Vector2(-3,-5),dot+Vector2(4,0),dot+Vector2(-3,5)]),Color(MINT,t*a))
        label(p,ITEMS[i],22 if i==chosen else 19,Color(MINT if i==chosen else PAPER,a),i==chosen)
    toolbar(enabled)
    label(Vector2(99,664),"v"+version,13,STROKE,true)
    draw_line(Vector2(159,651),Vector2(159,666),SUBTLE)
    label(Vector2(178,664),"↑ ↓  选择      Enter  确认",13,STROKE)
    locator(Vector2(1055,631),MINT)
    label(Vector2(1074,638),camera.caption(),18,PAPER,true)
    label(Vector2(1046,664),"%02d  /  %02d"%[camera.index+1,camera.VIEWS.size()],12,STROKE,true)
    for i in camera.VIEWS.size():
        draw_rect(Rect2(1112+i*18,658,14,3),MINT if i==camera.index else SUBTLE)
