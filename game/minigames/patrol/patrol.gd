extends "res://game/minigames/study_challenge.gd"

const Watch = preload("res://game/minigames/patrol/watch.gd")
const HAIR = Color("253441")
const SKIN = Color("f7bc88")
const SHIRTS = [Color("477597"),Color("a64f42"),Color("55876a"),Color("965564")]
var lesson
signal classroom_action(action: String)
var help_time := 0.0

func start_round(data: Dictionary) -> void:
    practice=data.get("practice",false)
    lesson=Watch.new(data.get("seed",-1))

func advance(dt: float) -> void:
    if started and outcome.is_empty():
        help_time=maxf(0,help_time-dt)
        var warned: bool=lesson.warning()
        lesson.tick(dt)
        if not warned and lesson.warning():
            classroom_action.emit("lookout")
        if lesson.done(): outcome=lesson.result()

func receive_cue(knock: bool) -> void:
    if paused or not started or not outcome.is_empty(): return
    if knock: lesson.knock()
    else: help_time=1.5

func play_key(code: Key) -> void:
    if code in [KEY_E,KEY_SPACE]: lesson.choose(0)
    elif code==KEY_K and help_time>0:
        classroom_action.emit("knock")
        help_time=0.0
    elif code>=KEY_1 and code<=KEY_5: lesson.choose(code-KEY_1)

func button_rect(i: int) -> Rect2:
    return Rect2(60+i*234,564,222,82)

func play_click(at: Vector2) -> void:
    for i in 5:
        if button_rect(i).has_point(at): lesson.choose(i)

func teacher(x: float) -> void:
    var facing: bool=lesson.watching() or lesson.calling() or lesson.warning()
    var y := 230.0+3.0*sin(lesson.elapsed*9.0)
    oval(Vector2(x,310),Vector2(44,8),Color("42291855"))
    for sign_x in [-1,1]:
        var leg: float=x+sign_x*10+sign_x*4*sin(lesson.elapsed*8)
        draw_line(Vector2(x+sign_x*9,y+34),Vector2(leg,303),HAIR,12,true)
        box(leg-8,299,19,10,INK,4)
    box(x-25,y-3,50,55,Color("466a87"),11)
    for side in [-1,1]:
        var hand := Vector2(x+side*36,y+31)
        if side==1 and not facing: hand.y=y-40
        if side==-1 and lesson.calling(): hand.y=y-48
        draw_line(Vector2(x+side*18,y+6),hand,Color("466a87"),13,true)
        draw_circle(hand,7,SKIN,true,-1,true)
        if hand.y<y: draw_line(hand,hand+Vector2(10,-13),PAPER,4,true)
    draw_circle(Vector2(x,y-21),26,HAIR,true,-1,true)
    if facing:
        oval(Vector2(x,y-17),Vector2(22,21),SKIN)
        oval(Vector2(x-8,y-36),Vector2(18,7),HAIR,-.21)
        box(x-3,y+9,6,26,ORANGE,2)
        draw_line(Vector2(x-12,y-19),Vector2(x+12,y-19),INK,2,true)
        for dx in [-10,10]:
            draw_circle(Vector2(x+dx,y-18),8,CREAM,true,-1,true)
            draw_circle(Vector2(x+dx,y-18),8,HAIR,false,2,true)
            draw_circle(Vector2(x+dx,y-18),2.5,INK,true,-1,true)
        draw_line(Vector2(x-4,y-6),Vector2(x+4,y-6),INK,2,true)

func student(x: float,y: float,shirt: Color,mine: bool) -> void:
    var act: int=lesson.action if mine else 0
    if mine: box(x-74,y-9,148,63,GOLD,10)
    box(x-68,y-3,136,51,Color("9b5c3d"),7)
    box(x-68,y,136,40,Color("e4a86b"),7)
    box(x-32,y+4,64,27,PAPER,3)
    draw_line(Vector2(x,y+4),Vector2(x,y+30),Color("b5ac91"),2)
    for i in 3:
        draw_line(Vector2(x-27,y+9+i*6),Vector2(x-5,y+9+i*6),Color("97ae9f"),2)
    var head_y := y+16 if act==2 else y+38
    box(x-34,y+40,68,39,shirt,16)
    draw_circle(Vector2(x,head_y+7),22,SKIN,true,-1,true)
    oval(Vector2(x,head_y),Vector2(26,23),HAIR)
    if act==1:
        box(x+26,y-12,24,40,INK,5)
        box(x+29,y-9,18,32,MINT,3)
        draw_circle(Vector2(x+39,y+8),6,ORANGE)
    elif act==2: label("Z z",x+28,y-11,60,23,INK,true)
    elif act==3: book(x+22,y-10,39,45,GREEN)
    elif act==4:
        var dx := 46.0+12*sin(age*5)
        box(x+dx,y+1,33,22,WHITE,2)
        var flap := [Vector2(x+dx,y+1),Vector2(x+dx+16,y+16),Vector2(x+dx+33,y+1)]
        draw_polyline(PackedVector2Array(flap),GREEN,2)
    elif mine:
        draw_line(Vector2(x+37,y+28),Vector2(x+25+sin(age*8)*6,y+12),INK,4,true)

func classroom() -> void:
    box(60,111,784,403,Color("e9bf88"),20)
    for i in 7:
        draw_line(Vector2(70,281+34*i),Vector2(834,281+34*i),Color("daaa76"),2)
    box(80,126,744,136,Color("94593c"),10)
    box(86,132,732,122,Color("1e5d52"),6)
    label("第 03 讲   /   抽样调查",108,149,325,22,MINT,true)
    label("等候时间 ≈ 人数 × 间隔",108,192,320,20,WHITE)
    for i in 4:
        box(588+i*35,229-[24,42,30,57][i],20,[24,42,30,57][i],MINT,2)
    draw_line(Vector2(578,231),Vector2(729,231),PAPER,2)
    draw_circle(Vector2(775,168),23,PAPER,true,-1,true)
    draw_line(Vector2(775,168),Vector2(764,174),INK,3,true)
    var angle: float=lesson.elapsed*TAU/Watch.LENGTH
    draw_line(Vector2(775,168),Vector2(775,168)+Vector2(sin(angle),-cos(angle))*18,INK,2,true)
    var x := 452.0+sin(lesson.elapsed*PI/3.0)*183
    teacher(x)
    for j in 2:
        for i in 5:
            student(144+i*154,317+j*103,GREEN if i==2 and j==1 else SHIRTS[(i+j)%4],i==2 and j==1)
    if lesson.watching() or lesson.warning():
        var danger: bool=lesson.watching()
        var spread := 115 if danger else 69
        var color := Color("ed592451") if danger else Color("ffda5036")
        var apex := Vector2(x,238)
        var cone := PackedVector2Array([apex,Vector2(452-spread,504),Vector2(452+spread,504)])
        draw_colored_polygon(cone,color)
        for k in [1,2]: draw_line(apex,cone[k],RED if danger else GOLD,2,true)
    box(399,387,106,28,INK,10)
    label("你 · "+Watch.MOVES[lesson.action],399,390,106,15,GOLD,true,true)

func paint() -> void:
    frame("课堂躲巡视","3 号楼 101   /   后排靠中",Watch.LENGTH-lesson.elapsed)
    classroom()
    var state := "老师正在板书"
    var tint := MINT
    if lesson.done():
        state="下课了" if lesson.passed() else "再试一次"
    elif lesson.calling():
        state="点名！按 1 答到   %.1f" % (lesson.call_at+2.3-lesson.elapsed)
        tint=GOLD
    elif lesson.watching():
        state="老师在看你！按 1"
        tint=Color("ff9875")
    elif lesson.warning():
        state="老师要转身了"
        tint=GOLD
    label(state,892,137,300,25,tint,true)
    meter("听课记笔记 / 秒",lesson.seconds[0],Watch.NOTES,198,MINT)
    meter("小动作 / 秒",lesson.diverted,Watch.BREAK,262,GOLD)
    meter("警觉   ·   提醒 %d/2" % lesson.strikes,
        lesson.exposure/Watch.TOLERANCE*100,100,328,Color("ff9875"),true)
    label("两项目标都要完成，被提醒两次失败。",892,398,300,16,WHITE)
    label("按 1 听课或答到，板书时按 2–5。",892,432,300,16,WHITE)
    label("小动作各有奖励，补觉最容易被发现。",892,466,300,16,MINT)
    if started and outcome.is_empty():
        var tip := "数字键或点击切换动作   ·   空格也能立刻收心、答到"
        if lesson.flash>0: tip=lesson.feedback
        if help_time>0: tip="队友那边老师要转身了！按 K 敲桌提醒。"
        if lesson.calling(): tip="陈老师正在点你的名字！点「听课」或按 1 答到。"
        label(tip,80,527,1120,18,RED if lesson.flash>0 or lesson.calling() else INK,true,true)
        for i in 5:
            var rect := button_rect(i)
            var active: bool=lesson.action==i
            var bg := GREEN if active else (GOLD if rect.has_point(hover) else PAPER)
            if i==0 and lesson.calling(): bg=RED
            var fg := WHITE if bg in [GREEN,RED] else INK
            box(rect.position.x,rect.position.y,rect.size.x,rect.size.y,bg,14)
            var name_text: String="答到" if i==0 and lesson.calling() else Watch.MOVES[i]
            label(str(i+1)+"   "+name_text,rect.position.x,575,222,21,fg,true,true)
            var gain: String=Watch.PERKS[i]+"   %.1f 秒" % lesson.seconds[i]
            label(gain,rect.position.x,608,222,16,fg,false,true)
    footer()
