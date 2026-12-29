extends RefCounted

# Draw through ExplorationHUD's theme, fonts and StyleBox cache, including
# the meter while the track and practice overlays own the rest of the screen.
const Rules = preload("semester_config.gd")
const Atlas = preload("res://scripts/world/campus_atlas.gd")
const DARK := Color("0b231fe9")
const EDGE := Color("ffffff28")
const SOFT := Color("c9dbd4")
const AQUA := Color("71e1cf")
const RED := Color("ff9375")
const WIDTH := 292.

static func stats(h, term) -> void:
    var s = term.progress
    var meter = h.player.stamina
    var p := Vector2(h.size.x-WIDTH-23.,22.)
    var ratio: float = meter.value/Rules.MAX_STAMINA
    var color: Color = RED if meter.exhausted else (h.GOLD if ratio<Rules.RESUME_RATIO else h.MINT)
    h.panel(Rect2(p,Vector2(WIDTH,84)),DARK,13,EDGE)
    h.label(p+Vector2(16,28),"恢复中" if meter.exhausted else "耐力",14,color,true)
    var bar := p+Vector2(70,17)
    h.panel(Rect2(bar,Vector2(163,10)),Color("3a5750"),5)
    if ratio>.002: h.panel(Rect2(bar,Vector2(maxf(2.,163.*ratio),10)),color,5)
    var mark := bar+Vector2(Rules.RESUME_RATIO*163,0.)
    h.draw_line(mark-Vector2(0,2),mark+Vector2(0,12),Color("f9fffbd8"),2.)
    h.label(p+Vector2(260,28),str(ceili(meter.value)),16,color,true,true)
    h.draw_line(p+Vector2(16,42),p+Vector2(WIDTH-16,42),EDGE)
    h.draw_circle(p+Vector2(23,62),8.,h.GOLD,true,-1.,true)
    h.draw_circle(p+Vector2(23,62),5.,Color("bd7220"),false,1.4,true)
    h.label(p+Vector2(37,68),"金币 %d"%s.coins,15,h.GOLD,true)
    h.label(p+Vector2(106,68),"学分 %d/%d"%[s.credits,Rules.CHAPTERS.back().goal],15,Color.WHITE,true)
    h.panel(Rect2(p+Vector2(205,51),Vector2(21,22)),h.MINT,5)
    h.label(p+Vector2(215,67),"Q",13,h.INK,true,true)
    h.label(p+Vector2(231,68),"饮料 %d"%s.drinks,14,h.MINT,true)

static func navigation(h,term,p: Vector2,id: String,color: Color) -> void:
    var pos: Vector3 = term.position_of(id)
    var delta: Vector2 = Vector2(pos.x,pos.z)-h.point()
    var stop: int = term.stop_for(id)
    if not delta.is_finite() or stop<0: return
    if delta.length()>.5: h.arrow(p+Vector2(9,-5),delta.rotated(h.player.yaw),8.,color)
    h.label(p+Vector2(27,0),"%d m    ·    %02d  %s"%[ceili(delta.length()),stop+1,Atlas.STOPS[stop][0]],14,SOFT,true)

static func objectives(h,term) -> void:
    var s = term.progress
    var p := Vector2(h.size.x-WIDTH-23.,115.)
    var goal: Array = term.main_goal()
    var section: Dictionary = Rules.CHAPTERS[s.chapter-1]
    h.panel(Rect2(p,Vector2(WIDTH,102)),DARK,13,EDGE)
    var caption := "第 %d 章   %s   /   %d 学分"%[s.chapter,section.title,section.goal] if s.step!="end" else "期末评价"
    h.label(p+Vector2(16,25),caption,14,h.GOLD,true)
    h.label(p+Vector2(225,25),"J  手册",14,h.MINT,true)
    h.label(p+Vector2(16,56),goal[1],16,Color.WHITE,true)
    if s.step!="end":
        navigation(h,term,p+Vector2(16,84),goal[0],h.GOLD)
    else:
        h.label(p+Vector2(16,84),"自由漫游   ·   找林老师回顾成绩",14,SOFT)
    p.y += 111.
    if s.job!="" and s.step!="work":
        var task: Dictionary = Rules.JOBS[s.job]
        objective(h,term,p,task.task,task.target)
        p.y += 75.
    var active: Array = term.errands.active()
    for i in mini(active.size(),3):
        var id: String = active[i]
        var task: Dictionary = term.errands.tasks[id]
        var text: String = term.errands.description(id)
        if task.limit>0.: text += "  %d 秒"%ceili(task.remaining)
        objective(h,term,p,text,term.errands.target(id))
        p.y += 75.
    if active.size()>3:
        h.panel(Rect2(p,Vector2(WIDTH,32)),DARK,9,EDGE)
        h.label(p+Vector2(16,22),"另有 %d 份委托    ·    J  查看清单"%(active.size()-3),14,AQUA,true)

static func objective(h,term,p: Vector2,task: String,id: String) -> void:
    h.panel(Rect2(p,Vector2(WIDTH,69)),DARK,11,EDGE)
    h.label(p+Vector2(16,26),task,15,AQUA,true)
    navigation(h,term,p+Vector2(16,52),id,AQUA)

static func markers(h,term) -> void:
    var goal: String = term.main_goal()[0]
    for id in term.cast.members:
        var q = term.cast.members[id]
        if not q.enabled or not q.actor.visible or not q.data.interactable: continue
        var main: bool = Rules.CAST.has(id)
        var side: bool = term.errands.has_target(id)
        var available: bool = not main and term.errands.tasks[id].status==term.Errands.Status.OPEN
        marker(h,q.actor.global_position,q.data.name,"!" if id==goal or available or side else "·",h.GOLD if main and not side else AQUA)
    if goal in ["track","hoops","friend"]:
        marker(h,term.position_of(goal),{"track":"小林","hoops":"阿泽","friend":"小禾"}[goal],"!",h.GOLD)
    for id in term.cast.things:
        if term.cast.things[id].visible:
            marker(h,term.position_of(id),term.title_for(id),"!" if id==goal or id=="wallet" else "·",AQUA if id=="wallet" else h.GOLD,2.12 if id=="board" else .65)

static func marker(h,at: Vector3,title: String,icon: String,color: Color,height := 2.) -> void:
    var distance: float = h.player.global_position.distance_to(at)
    if distance>37.: return
    var cam: Camera3D = h.player.camera
    var top := at+Vector3.UP*height
    if cam.is_position_behind(top): return
    var p := cam.unproject_position(top).round()
    if not Rect2(Vector2.ZERO,h.size).has_point(p): return
    if distance<13.:
        var w: float = h.bold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+43.
        h.panel(Rect2(p-Vector2(w*.5,32),Vector2(w,28)),DARK,9,EDGE)
        h.label(p+Vector2(29.-w*.5,-12),title,14,Color.WHITE,true)
        p += Vector2(14.-w*.5,-18.)
    h.draw_circle(p,10.,h.INK,true,-1.,true)
    h.draw_circle(p,8.,color,true,-1.,true)
    if icon=="!": h.label(p+Vector2(0,5),"!",14,h.INK,true,true)
    else: h.draw_circle(p,3.,h.INK)

static func dialogue(h,term) -> void:
    if term.subject=="journal": record_book(h,term)
    var d: Dictionary = term.dialog
    var opts: Array = d.choices
    var p := Vector2(28.,28.)
    var width := 468.
    var accent: Color = h.GOLD if term.subject=="ending" else h.MINT
    var height := 192.+opts.size()*43.
    if term.subject=="ending":
        h.draw_rect(Rect2(Vector2.ZERO,h.size),Color("081f1cb0"))
        p = (h.size-Vector2(width,height))*.5
    h.panel(Rect2(p,Vector2(width,height)),Color("0b231ff7"),16,EDGE)
    h.label(p+Vector2(21,28),d.tag,14,accent,true)
    if d.has("reward"): h.label(p+Vector2(276,28),d.reward,14,h.GOLD,true)
    h.label(p+Vector2(20,65),d.title,26,Color.WHITE,true)
    h.label(p+Vector2(21,100),d.line,16,h.PAPER)
    h.label(p+Vector2(21,127),term.message if term.message!="" else d.detail,14,RED if term.message!="" else SOFT)
    for i in opts.size():
        var row := p+Vector2(15.,144.+i*43.)
        var active: bool = i==term.selected
        h.panel(Rect2(row,Vector2(width-30.,38.)),accent if active else Color("21443e"),8)
        h.label(row+Vector2(13,25),opts[i][1],16,h.INK if active else Color.WHITE,true)
        h.panel(Rect2(row+Vector2(width-69.,8.),Vector2(25,22)),h.INK if active else Color("385b52"),5)
        h.label(row+Vector2(width-56.,24.),str(i+1),14,h.PAPER,true,true)
    h.label(p+Vector2(21,height-18.),"↑ ↓  选择       Enter  确认       数字键  直选       Esc  离开",14,SOFT)

static func record_book(h,term) -> void:
    var s = term.progress
    var p := Vector2(h.size.x-WIDTH-23.,115.)
    h.panel(Rect2(p,Vector2(WIDTH,315)),DARK,13,EDGE)
    h.label(p+Vector2(16,29),"本学期学分记录",17,h.PAPER,true)
    var cap: int = Rules.CHAPTERS.back().goal
    for i in Rules.CHAPTERS.size():
        var entry: Dictionary = Rules.CHAPTERS[i]
        var line := p+Vector2(17.,63.+i*30.)
        var color: Color = h.MINT if entry.last in s.completed else (h.GOLD if i+1==s.chapter else SOFT)
        h.draw_circle(line+Vector2(5.,-5.),4.,color,entry.last in s.completed,-1. if entry.last in s.completed else 1.6,true)
        h.label(line+Vector2(20.,0.),entry.title,15,color,true)
        h.label(line+Vector2(194.,0.),"%d / %d"%[entry.goal,cap],14,color,true)
    h.draw_line(p+Vector2(16,201),p+Vector2(WIDTH-16,201),EDGE)
    var cards := [["enrol","学生证"],["dorm","宿舍门禁"],["card","借书证"]]
    for i in cards.size():
        var issued: bool = cards[i][0] in s.completed
        var at := p+Vector2(16.+i*89.,218.)
        h.panel(Rect2(at,Vector2(81,28)),h.MINT if issued else Color("31534d"),6)
        h.label(at+Vector2(40.,19.),cards[i][1],14,h.INK if issued else SOFT,true,true)
    h.label(p+Vector2(17,271),"完成委托 %d 份    ·    %s"%[term.errands.history.size(),"篮球已获奖" if s.bonus else "篮球未获奖"],14,SOFT)
    h.label(p+Vector2(17,297),"体测 %.2f 秒     竞速 %.2f 秒"%[s.lap_time,s.duel_time],14,SOFT)
