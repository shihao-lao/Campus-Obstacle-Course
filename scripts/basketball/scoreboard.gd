extends RefCounted

const INK := Color("0a1420f5")
const FAINT := Color("182937ef")
const SEA := Color("1de2c0")
const FIRE := Color("ff8657")
const SOFT := Color("c4d4df")
const LIME := Color("e0ff71")
const WHITE := Color.WHITE
const SHADE := Color("04142272")
const TEAMS := ["沙湖","琴园"]

static func box(h, x: float, y: float, w: float, height: float, col: Color) -> void:
    h.draw_rect(Rect2(x,y,w,height),col)

static func title(h, at: Vector2, main: String, sub: String) -> void:
    box(h,at.x,at.y,5,51,SEA)
    h.label(at+Vector2(19,13),sub,12,SEA,true)
    h.label(at+Vector2(18,48),main,27,WHITE,true)

static func draw(h, view) -> void:
    var g = view.game
    var mid: Vector2 = h.size*.5
    if view.help:
        box(h,0,0,h.size.x,h.size.y,SHADE)
        var pos := mid-Vector2(299,191)
        h.panel(Rect2(pos,Vector2(598,382)),INK,10)
        title(h,pos+Vector2(26,24),"半场操作","CONTROLS    /    03")
        var keys := [
            ["WASD   X / Shift","移动    慢走 / 加速突破"],["Tab    F    R","切换队员    切换镜头    呼叫掩护"],
            ["Q    1 / 2 / 3    C","定向传球    按球衣传球或切人    换手运球"],
            ["E    Ctrl","进攻要球 / 防守抢断    按住贴防"],["空格","持球按住再松手    无球盖帽或争抢篮板"],
            ["上篮 / 近投","上篮亮绿时松手，近投等双环重合"],
            ["清球","抢回球权后，先带球或传球到三分线外"]]
        if g.training:
            keys[6] = ["T    B / Esc","切换有无防守并重新训练    退出训练"]
            if g.mode==g.Mode.PRACTICE:
                keys[1] = ["Tab    F","切换队员    切换镜头"]
                keys[3] = ["E","向持球队友要球，地板球靠近自动拾取"]
                keys[4] = ["空格","持球按住再松手    无球争抢篮板"]
                keys[5] = ["突破上篮","冲向篮筐，约 3 米时按住空格，亮绿后松手"]
        for i in keys.size():
            h.label(pos+Vector2(28,113+33*i),keys[i][0],16,SEA,true)
            h.label(pos+Vector2(201,113+33*i),keys[i][1],16,WHITE,true)
        h.label(pos+Vector2(28,357),"按 H、Esc 或单击关闭说明",14,SOFT,true)
        return
    if g.phase==g.Phase.READY:
        lobby(h,view)
        return
    if g.phase==g.Phase.FINAL:
        final_board(h,g,view.prize)
        return
    markers(h,view)
    if g.training: practice_header(h,view,mid.x)
    else: match_header(h,g,mid.x)
    var msg: String = ""
    if g.phase==g.Phase.CHECK: msg = "落位  ·  "+TEAMS[g.attack]+"开球"
    elif g.event_left>0.: msg = g.last_event
    elif g.clearing: msg = "请先清球到三分线外" if g.attack==0 else "对方清球中"
    elif g.message_timer>0.: msg = g.note
    if msg!="":
        var w := maxf(188.,h.bold.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+34.)
        h.panel(Rect2(mid.x-w*.5,90,w,35),INK,5)
        h.label(Vector2(mid.x,114),msg,17,LIME,true,true)
    if g.shot_left>0.:
        var r: Dictionary = g.last_shot
        var x: float = h.size.x-242
        h.panel(Rect2(x,22,219,73),INK,6)
        h.label(Vector2(x+13,46),g.rules.NAMES[r.id]+"   /   "+r.kind,14,SOFT,true)
        h.label(Vector2(x+13,78),r.text,19,LIME if r.ratio<=.48 else FIRE,true)
        h.label(Vector2(x+116,77),"干扰 %d%%"%roundi(100.*r.pressure),15,WHITE,true)
    footer(h,g)
    var p = g.roster[g.controlled]
    if p.move==&"shoot" and not p.released: meter(h,g,p)

static func practice_header(h,view,x: float) -> void:
    var g = view.game
    var open: bool = g.mode==g.Mode.PRACTICE
    h.panel(Rect2(21,21,188,63),INK,7)
    h.label(Vector2(36,47),"T    加入防守并重开" if open else "T    移除防守并重开",15,SEA,true)
    h.label(Vector2(36,71),"校园体力   %d / %d" % [ceili(view.player.stamina.value),int(view.player.stamina.Rules.MAX_STAMINA)],14,SOFT,true)
    h.panel(Rect2(x-205,21,410,63),INK,7)
    box(h,x-188,35,4,35,SEA)
    h.label(Vector2(x-171,60),"自由练习" if open else "对抗练习",20,WHITE,true)
    if open:
        h.label(Vector2(x-20,61),"%d 分"%g.score[0],23,LIME,true,true)
        h.label(Vector2(x+110,59),"命中   %d / %d"%[g.stats.get("goals",0),g.stats.get("shots",0)],17,WHITE,true,true)
    else:
        h.label(Vector2(x-36,59),TEAMS[0],17,SEA,true)
        h.label(Vector2(x+73,61),"%d  –  %d"%g.score,22,WHITE,true,true)
        h.label(Vector2(x+142,59),TEAMS[1],17,FIRE,true)

static func match_header(h,g,center: float) -> void:
    var t := Vector2(center-220,21)
    h.panel(Rect2(t,Vector2(440,63)),INK,7)
    for team in 2:
        var x: float = t.x+team*270
        var color := SEA if team==0 else FIRE
        box(h,x+8,t.y+7,154,3,color if g.attack==team else FAINT)
        h.label(Vector2(x+20,t.y+43),TEAMS[team],19,color,true)
        h.label(Vector2(x+121,t.y+46),str(g.score[team]),29,WHITE,true,true)
        if g.attack==team: h.draw_circle(Vector2(x+72,t.y+36),4.,color)
    box(h,center-47,25,94,55,FAINT)
    h.label(Vector2(center,45),"进攻时间",12,SOFT,true,true)
    var timer := "%.1f"%g.clock if g.clock<5. else "%02d"%ceili(g.clock)
    h.label(Vector2(center,72),timer,23,FIRE if g.clock<5. else LIME,true,true)
    var caption := "先到 %d 分    /    %s" % [g.rules.target,g.rules.DIFFICULTIES[g.rules.difficulty]]
    h.panel(Rect2(21,23,171,34),INK,5)
    h.label(Vector2(106,46),caption,14,WHITE,true,true)

static func lobby_origin(h) -> Vector2:
    return Vector2(44,h.size.y*.5-206.)

static func lobby(h,view) -> void:
    var r = view.game.rules
    var at := lobby_origin(h)
    box(h,0,0,h.size.x,h.size.y,Color("03122044"))
    h.panel(Rect2(at,Vector2(366,412)),INK,10)
    title(h,at+Vector2(24,25),"三号场   3 对 3","HUBU    /    HALF COURT")
    h.label(at+Vector2(25,108),"沙湖  VS  琴园     ·     半场抢分赛",16,SOFT,true)
    var options := [["目标分数","%d 分"%r.target],["对手难度",r.DIFFICULTIES[r.difficulty]],
        ["进攻时限","%d 秒"%int(r.clock)],["换权清球","开启" if r.require_clear else "关闭"]]
    for i in 4:
        var row := at+Vector2(18,126+i*43)
        var chosen: bool = i==view.selection
        h.panel(Rect2(row,Vector2(330,39)),SEA if chosen else FAINT,4)
        h.label(row+Vector2(13,26),options[i][0],16,INK if chosen else WHITE,true)
        h.label(row+Vector2(252,26),"‹    "+options[i][1]+"    ›",16,INK if chosen else SOFT,true,true)
    h.label(at+Vector2(25,322),"↑ ↓  选择      ← →  调整      H  操作说明",14,SOFT,true)
    h.panel(Rect2(at+Vector2(18,342),Vector2(214,48)),LIME,5)
    h.label(at+Vector2(125,373),"Enter   开始比赛",18,INK,true,true)
    h.label(at+Vector2(251,373),"Esc  返回",16,WHITE,true)

static func floor_pixel(view, at: Vector2) -> Vector2:
    return view.camera.unproject_position(view.to_global(view.game.world(at,.033)))

static func court_guide(h,view) -> void:
    var g = view.game
    if g.phase!=g.Phase.LIVE: return
    if g.clearing and g.attack==0:
        # The exact possession boundary doubles as the on-court cue.
        var line := PackedVector2Array()
        var angle := asin(minf(1.,g.rules.short_corner/g.rules.arc))
        line.append(floor_pixel(view,Vector2(-g.rules.short_corner,g.rules.baseline)))
        for i in 55:
            var theta := lerpf(-angle,angle,float(i)/54.)
            line.append(floor_pixel(view,g.RIM+Vector2(sin(theta),-cos(theta))*g.rules.arc))
        line.append(floor_pixel(view,Vector2(g.rules.short_corner,g.rules.baseline)))
        h.draw_polyline(line,Color("19332bb5"),6.5,true)
        h.draw_polyline(line,LIME,3.2,true)
    if g.ball.owner_id>=0: return
    var at: Vector2 = g.flat(g.ball.position)
    if g.rules.out(at): return
    var projection := floor_pixel(view,at)
    var rx := clampf(projection.distance_to(floor_pixel(view,at+Vector2(.16,0.))),4.,19.)
    var path := PackedVector2Array()
    for n in 25:
        var a := n*TAU/24.
        path.append(projection+Vector2(cos(a),sin(a)*.46)*rx)
    h.draw_colored_polygon(path,Color("0b1b2f75"))
    h.draw_polyline(path,Color("ffce81da"),1.65,true)

static func markers(h,view) -> void:
    var g = view.game
    court_guide(h,view)
    var taken: Array[Rect2] = []
    for p in g.roster:
        var pos: Vector3 = view.to_global(g.world(p.pos,.028))
        if view.camera.is_position_behind(pos): continue
        var foot: Vector2 = view.camera.unproject_position(pos)
        var active: bool = p.id==g.controlled
        var held: bool = g.ball.owner_id==p.id
        if active or held:
            var line := PackedVector2Array()
            for j in 33:
                var angle := j*TAU/32.
                var pt: Vector3 = pos+view.global_basis*Vector3(cos(angle),0,sin(angle))*.49
                line.append(view.camera.unproject_position(pt))
            h.draw_polyline(line,INK,5.,true)
            h.draw_polyline(line,LIME if active else FIRE,2.8,true)
        if p.team==0 or held:
            var txt: String = str(p.role+1)+"  "+g.rules.NAMES[p.id]
            if p.team==0 and not active and g.ball.owner_id==g.controlled:
                txt = "["+str(p.role+1)+"] "+g.rules.NAMES[p.id]
            var tag := foot+Vector2(0,23)
            tag.x = clampf(tag.x,34,h.size.x-34.)
            tag.y = minf(tag.y,h.size.y-78.)
            var area := Rect2(tag-Vector2(30,12),Vector2(60,22))
            for i in 3:
                var overlap := false
                for used in taken:
                    if used.intersects(area):
                        overlap = true
                        break
                if not overlap: break
                var dy := 24. if tag.y<h.size.y-153. else -24.
                tag.y += dy
                area.position.y += dy
            taken.append(area)
            h.panel(area,LIME if active else INK,4)
            h.label(tag+Vector2(0,5),txt,13,INK if active else (SEA if p.team==0 else FIRE),true,true)

static func footer(h,g) -> void:
    var p = g.roster[g.controlled]
    var y: float = h.size.y-63
    var text := "WASD 移动    Ctrl 滑步    E 抢断    空格 盖帽 / 篮板    1/2/3 切人"
    if g.attack==0:
        text = "E 要球    空格 抢篮板    Shift 加速跑位    1/2/3 按号切人"
        if g.ball.owner_id==p.id: text = "C 换手   R 掩护   Q 传球   1/2/3 按号传   空格 按住投篮、松手出手"
        if g.mode==g.Mode.PRACTICE and g.ball.owner_id==p.id:
            text = "C 换手   Q 传球   1/2/3 按号传   冲向篮筐按住空格，亮绿松手"
    h.panel(Rect2(22,y,186,47),INK,6)
    h.label(Vector2(36,y+22),g.rules.NAMES[p.id]+"    /    "+("进攻" if g.attack==0 else "防守"),15,WHITE,true)
    box(h,36,y+31,156,6,FAINT)
    box(h,36,y+31,156*p.stamina,6,LIME if p.stamina>.33 else FIRE)
    h.panel(Rect2(h.size.x/2.-263,y+7,526,37),INK,6)
    h.label(Vector2(h.size.x/2.,y+32),text,15,WHITE,true,true)
    h.panel(Rect2(h.size.x-250,y+7,228,37),INK,6)
    var exit_key := "B" if g.training else "Esc"
    h.label(Vector2(h.size.x-136,y+32),"Tab 换人   F 镜头   H 帮助   %s 退出"%exit_key,13,SOFT,true,true)

# Close finishes use a shrinking ring. A layup has two foot plants and
# a separate airborne cue. Only jump shots use a moving timing marker.
static func meter(h,g,p) -> void:
    var contest: float = g.pressure(p)
    shot_meter(h,p,contest,g.Shots.window(p,contest))

static func shot_meter(h,p,pressure: float,width: float) -> void:
    var s: Dictionary = p.shot
    var at := Vector2(h.size.x*.5-176.,h.size.y-151.)
    var end: float = s.ideal+.19
    var inside: bool = absf(p.age-s.ideal)<=width
    var progress := minf(1.,p.age/end)
    var light := LIME if inside else WHITE
    h.panel(Rect2(at,Vector2(352,78)),INK,7)
    var percent := "干扰 %d%%"%roundi(pressure*100)
    if s.kind==&"inside":
        var center := at+Vector2(48,39)
        h.draw_circle(center,16,LIME,false,maxf(2.,width*72.),true)
        h.draw_circle(center,clampf(16.+(s.ideal-p.age)*51.,5.,33.),WHITE,false,2.6,true)
        h.label(at+Vector2(96,31),s.label,17,light,true)
        h.label(at+Vector2(96,58),"重合时松手" if not inside else "现在松手",16,LIME,true)
        h.label(at+Vector2(252,45),percent,14,SOFT,true)
        return
    h.label(at+Vector2(16,25),s.label,16,WHITE,true)
    h.label(at+Vector2(252,25),percent,14,FIRE if pressure>.35 else SOFT,true)
    if s.kind==&"layup":
        var step := 0 if p.age<s.load*.52 else (1 if p.age<s.load else 2)
        for i in 3:
            var x: float = at.x+16+i*108
            var active: bool = i==step
            var c := (LIME if inside else SEA) if active else FAINT
            h.panel(Rect2(x,at.y+37,102,29),c,3)
            var text: String = ["收球","蹬地","松手" if inside else ("太晚" if p.age>s.ideal else "起跳")][i]
            h.label(Vector2(x+51,at.y+57),text,15,INK if active else SOFT,true,true)
        var pulse := maxf(0.,1.-absf(p.age-s.ideal)/.26)
        h.draw_circle(at+Vector2(172,17),4.+pulse*7.,LIME if inside else SOFT,false,2.,true)
        return
    var span := 318.
    var left := at.x+17.
    var line := at.y+47.
    box(h,left,line,span,12,Color("435463"))
    box(h,left,line,span*progress,12,Color("4c91ee") if s.kind==&"three" else SEA)
    box(h,left+span*(s.ideal-width)/end,line,span*2.*width/end,12,LIME)
    if s.kind==&"three":
        for i in 3: box(h,left+span*(.16+i*.16),line+14,2,4,SOFT)
    box(h,left+span*progress-2.,line-6,4,24,WHITE)
    h.label(at+Vector2(167,25),"松手！" if inside else "绿区松手",14,light,true,true)

static func final_board(h,g,prize: int) -> void:
    box(h,0,0,h.size.x,h.size.y,SHADE)
    var at: Vector2 = h.size*.5-Vector2(316,213)
    h.panel(Rect2(at,Vector2(632,426)),INK,10)
    title(h,at+Vector2(25,25),"沙湖胜利" if g.score[0]>g.score[1] else "琴园胜利","FINAL    /    三号场")
    if prize>0: h.label(at+Vector2(202,70),"胜场奖励  +%d 金币"%prize,17,LIME,true)
    h.label(at+Vector2(432,72),"%d   —   %d"%g.score,35,WHITE,true)
    var labels := ["队员","得分","投中 / 出手","篮板","助攻","抢断","封盖"]
    var xs := [62,154,248,340,419,493,565]
    for i in labels.size(): h.label(at+Vector2(xs[i],111),labels[i],14,SOFT,true,true)
    for p in g.roster:
        var y: float = 141+p.id*34+9*p.team
        var data := [g.rules.NAMES[p.id],p.points,"%d / %d"%[p.hits,p.attempts],p.rebounds,p.assists,p.steals,p.blocks]
        box(h,at.x+16,at.y+y-21,600,32,FAINT)
        for i in data.size(): h.label(at+Vector2(xs[i],y),str(data[i]),16,(SEA if p.team==0 else FIRE) if i==0 else WHITE,true,true)
    h.label(at+Vector2(316,391),"Enter  再来一场              Esc  返回校园",17,LIME,true,true)
