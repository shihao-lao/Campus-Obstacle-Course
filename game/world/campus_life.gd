extends RefCounted

const Student = preload("res://game/student.gd")
const Dorm = preload("res://game/world/dorm.gd")
const CREAM = Color("ffefd6")
const TEAL = Color("1a6c5d")
const ORANGE = Color("e76a43")
const GOLD = Color("ffbf4f")
const INK = Color("243c4c")
var teacher
var wei
var audience := []
var aunt
var eyebrows := []
var teacher_tag: Label3D
var debating := false
var reaction := 0
var move_time := 0.0
var laughter := 0.0

func person(w,x: float,z: float,index: int,yaw: float,seat := false):
    var p := Student.new()
    p.build(w,index,true)
    w.add_child(p)
    p.position=Vector3(x,0,z)
    p.model.rotation.y=yaw
    if seat:
        p.model.position.y=-.19
        for pair in p.legs:
            pair[0].rotation.x=1.48
            pair[1].rotation.x=-1.48
        for arm in p.arms:
            arm.rotation.x=1.12
    return p

func nameplate(w,p,caption: String) -> Label3D:
    var tag: Label3D = w.label(p.position.x,2.15,p.position.z,caption,.23,CREAM)
    tag.outline_size=11
    tag.outline_modulate=INK
    tag.alpha_cut=Label3D.ALPHA_CUT_DISABLED
    tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    tag.visibility_range_end=10
    return tag

func populate(w) -> void:
    wei=person(w,74.99,-36.35,2,deg_to_rad(14.27),true)
    nameplate(w,wei,"室友  张伟").position.y=1.99
    cafeteria(w)
    classroom(w)
    delivery(w)
    for i in 5:
        var seller=person(w,173.68+5*i,25.04,1+i,PI)
        seller.arms[1].rotation.x=.9
    for marker in [[-83,3.2,-18],[73,3.2,-44],[184,3.2,28],[170,3.2,-90],[28,3.2,-74],[-86,3.2,-110],[76,3.2,-84]]:
        w.cycle.lantern(w,Vector3(marker[0],marker[1],marker[2]),9.0)

func cafeteria(w) -> void:
    for spot in [Vector2(-85.85, -20.75), Vector2(-83.03, -17.69)]:
        var x: float = spot.x
        var cook=person(w, x, spot.y, 5, deg_to_rad(47.35))
        cook.piece(cook.head,"tube",Vector3(0,.27,.018),Vector3(.56,.24,.58),CREAM)
        cook.piece(cook.head,"ball",Vector3(0,.41,.018),Vector3(.67,.28,.71),Color.WHITE)
        cook.piece(cook.model,"box",Vector3(0,1,-.184),Vector3(.367,.51,.058),CREAM)
        if x < -84.4: aunt=cook
        for j in 5:
            var cx: float=x-1.35+.67*j
            w.b(cx,1.29,spot.y-0.53,.47,.08,.42,CREAM,false,deg_to_rad(47.35))
            for k in 9:
                w.b(cx+sin(k*3.8)*.14,1.365+cos(k)*.024,spot.y-0.53+cos(k)*.14,.11,.11,.12,[TEAL,ORANGE,GOLD][(j+k%2)%3],false,k*.44)
        var price := "红烧肉  ¥12       番茄炒蛋  ¥5" if x < -84.4 else "热干面  ¥6       包子  ¥3"
        w.b(x,.72,spot.y-0.94,3.82,.58,.078,TEAL,false,deg_to_rad(47.35))
        w.label(x,.72,spot.y-0.99,price,.195,CREAM,PI+deg_to_rad(47.35))
    for seat in [Vector2(-86.89,-28.39), Vector2(-84.40,-25.68), Vector2(-75.10,-15.55), Vector2(-72.90,-13.16)]:
        for step in [-1.6, 0.0, 1.6]:
            var at: Vector2 = seat + Vector2(cos(deg_to_rad(47.35)), sin(deg_to_rad(47.35))) * step
            w.desk(at.x, at.y, 2.39)
            w.chair(at.x, at.y + 0.62)
        person(w, seat.x, seat.y, roundi(absf(seat.x)), deg_to_rad(47.35), true)
    w.indoor_light(Vector3(-83.40, 3.56, -20.20))
    w.label(-85.94, 3.68, -17.85, "光 盘 行 动    /    按 需 取 餐", .39, CREAM, PI + deg_to_rad(47.35))

func delivery(w) -> void:
    w.b(-73.83,.67,-20.30,3.61,1.34,1.08,TEAL,true,deg_to_rad(47.35))
    w.b(-73.83,1.38,-20.30,3.72,.09,1.14,CREAM,false,deg_to_rad(47.35))
    w.label(-73.83,.89,-20.80,"校 园 跑 腿",.37,CREAM,PI+deg_to_rad(47.35))
    w.label(-73.83,.39,-20.80,"取餐柜   01   /   02   /   03",.2,GOLD,PI+deg_to_rad(47.35))
    for k in 3:
        var x := -74.70+k*.589
        w.b(x,1.61,-20.40,.451,.36,.45,GOLD)
        w.b(x,1.79,-20.40,.47,.07,.47,CREAM)
        w.b(x,1.63,-20.64,.29,.17,.012,ORANGE)
    var vendor=person(w,-73.71,-19.10,1,deg_to_rad(47.35))
    nameplate(w,vendor,"取餐  周师傅")
    var visitor=person(w,71.03,-80.78,3,PI)
    nameplate(w,visitor,"林同学")
    visitor.arms[1].rotation.x=1.13
    visitor.piece(visitor.arms[1],"box",Vector3(0,-.46,.1),Vector3(.28,.41,.086),ORANGE)
    var matron=person(w,73.97,-44.28,9,deg_to_rad(14.27))
    w.desk(73.97,-43.50,2.0)
    nameplate(w,matron,"宿管  孙姨")
    var runner=person(w,183.82,-90.40,4,PI)
    nameplate(w,runner,"体育委员")
    w.b(183.82,.398,-91.38,3.03,.19,.64,CREAM,true)
    for k in [-1.17,1.17]:
        w.b(183.82+k,.16,-91.38,.137,.32,.46,INK)
    w.part("ball",Vector3(184.72,.7,-91.38),Vector3(.42,.42,.42),ORANGE)

func classroom(w) -> void:
    teacher=person(w,-86.57,-117.58,3,PI)
    teacher.scale=Vector3.ONE*1.11
    teacher_tag=nameplate(w,teacher,"答辩老师")
    teacher_tag.position.y=2.35
    teacher_tag.hide()
    for s in [-1.0,1.0]:
        var brow=teacher.piece(teacher.head,"box",Vector3(.10*s,.058,-.222),Vector3(.102,.015,.021),INK)
        eyebrows.append(brow)
        for direction in [-1,1]:
            teacher.piece(teacher.head,"box",Vector3(.098*s,-.012+.049*direction,-.245),Vector3(.157,.01,.012),INK)
            teacher.piece(teacher.head,"box",Vector3(.098*s+.075*direction,-.012,-.245),Vector3(.01,.106,.012),INK)
    teacher.piece(teacher.head,"box",Vector3(0,0,-.245),Vector3(.05,.011,.011),INK)
    teacher.piece(teacher.arms[1],"box",Vector3(0,-.47,-.12),Vector3(.37,.53,.041),CREAM)
    teacher.arms[1].rotation.x=1.24
    for seat in [[-88.52,-114.50],[-90.19,-114.50],[-84.92,-114.50],[-83.25,-114.50],[-87.97,-113.44],[-85.47,-113.44]]:
        audience.append(person(w,seat[0],seat[1],audience.size()+1,0,true))
    w.b(-86.72,4.12,-114.94,.091,.87,.09,INK)
    w.b(-86.72,3.64,-114.94,.81,.26,.56,CREAM)
    w.b(-86.58,3.64,-115.18,.22,.19,.111,INK)

func slide(w,data: Dictionary) -> void:
    if "slide" not in data: return
    debating=true
    teacher_tag.hide()
    w.display.material_override=w.material(TEAL)
    w.caption.position=w.class_caption+Vector3(0.18,-0.02,0)
    w.caption.pixel_size=.274/64.0
    w.caption.text=data.slide if data.mentor>=0 else "排队调查"
    if data.mentor<0: w.caption.position.x=w.class_caption.x+0.42
    reaction=data.reaction
    move_time=1.25
    if data.laugh: laughter=1.8
    var color: Color=[INK,Color("ac5842"),TEAL][maxi(0,data.mentor)]
    teacher.model.get_child(0).material_override=w.material(color)

func reset() -> void:
    debating=false
    teacher_tag.hide()
    move_time=0
    reaction=0
    laughter=0

func animate(t: float,delta: float) -> void:
    if not aunt: return
    aunt.arms[0].rotation.x=1.05+sin(t*2.4)*.45
    wei.head.rotation.y=sin(t*.63)*.32-.25
    wei.arms[1].rotation.x=1.08+sin(t*7)*.04
    move_time=maxf(0,move_time-delta)
    laughter=maxf(0,laughter-delta)
    var active := minf(1.0,move_time*3)
    teacher.head.rotation.x=sin(t*1.4)*.045+sin(t*10)*.088*active
    teacher.head.rotation.y=sin(t*.84)*.16+sin(t*8)*active*(.21 if reaction<0 else .01)
    teacher.arms[0].rotation.x=.06+active*(1.38+sin(t*5)*.41)
    teacher.mouth.scale.y=.015+active*(.015+.013*sin(24*t))
    for i in 2:
        eyebrows[i].rotation.z=signf(reaction)*(.25 if i==0 else -.25)
    for i in audience.size():
        audience[i].head.rotation.x=sin(t*1.8+i)*.08+sin(t*13+i)*laughter*.11
