extends "res://scripts/systems/guide_style.gd"

const ITEMS := ["开始漫游","校园导览","操作指南","游戏设置","关于游戏","退出游戏"]
const STROKE := Color("c5dcd4")
const SUBTLE := Color("ffffff38")
const BACK := Rect2(959,557,140,44)
var chosen := 0
var hover := -1
var pressed := -1
var reveal := 0.
var focus_motion:=MenuFocus.new()
var last_view:=-1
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
    var weight:=focus_motion.weights[id]
    if pressed==id: r=r.grow(-2)
    panel(r,focus_motion.tint(id,Color("284b45"),MINT),8,SUBTLE)
    label(r.get_center()+Vector2(0,6),title,16,PAPER.lerp(INK,weight),true,true)

func home_box(i: int) -> Rect2:
    if i==10: return Rect2(915,32,201,44)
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
    # One moving highlight. Keep the text metrics and hit boxes stable.
    var highlight:=home_box(0)
    highlight.position.y+=focus_motion.row*(home_box(1).position.y-highlight.position.y)
    var opacity:=smoothstep(.12+chosen*.038,.40+chosen*.038,reveal)
    gradient(highlight.grow(-2),Color(.62,.96,.79,.19*opacity),Color(.62,.96,.79,0.))
    draw_rect(Rect2(highlight.position+Vector2(1,5),Vector2(3,38)),Color(MINT,opacity))
    var dot:=highlight.position+Vector2(13,24)
    draw_colored_polygon(PackedVector2Array([dot+Vector2(-3,-5),dot+Vector2(4,0),dot+Vector2(-3,5)]),Color(MINT,opacity))
    for i in ITEMS.size():
        var a:=smoothstep(.12+i*.038,.40+i*.038,reveal)
        var r:=home_box(i)
        var t:=focus_motion.weights[i]
        var p:=r.position+Vector2(19.+13.*t-9.*(1.-a),31.)
        var ink:=PAPER.lerp(MINT,t)
        label(p,ITEMS[i],20,Color(ink,a),true)
    toolbar(enabled)
    var quick := home_box(10)
    if pressed==10: quick = quick.grow(-2.)
    panel(quick,Color("e0ff71") if hover==10 else Color("081e22ef"),10,Color("e0ff71"))
    var accent := INK if hover==10 else Color("e0ff71")
    var point := quick.position+Vector2(24,22)
    draw_circle(point,11.,accent,false,1.6,true)
    draw_line(point-Vector2(10,0),point+Vector2(10,0),accent,1.5,true)
    for direction in [-1.,1.]:
        draw_polyline(PackedVector2Array([point+Vector2(direction*2,-10),point+Vector2(direction*5,0),point+Vector2(direction*2,10)]),accent,1.4,true)
    label(quick.position+Vector2(46,29),"3V3   篮球赛",18,accent,true)
    panel(Rect2(quick.position+Vector2(159,9),Vector2(28,26)),accent,5)
    label(quick.position+Vector2(173,28),"V",15,PAPER if hover==10 else INK,true,true)
    label(Vector2(99,664),"v"+version,13,STROKE,true)
    draw_line(Vector2(159,651),Vector2(159,666),SUBTLE)
    label(Vector2(178,664),"↑ ↓  选择      Enter  确认",13,STROKE)
    locator(Vector2(1055,631),MINT)
    label(Vector2(1074,638),camera.caption(),18,PAPER,true)
    label(Vector2(1046,664),"%02d  /  %02d"%[camera.index+1,camera.VIEWS.size()],12,STROKE,true)
    for i in camera.VIEWS.size():
        draw_rect(Rect2(1112+i*12,658,9,3),MINT if i==camera.index else SUBTLE)
