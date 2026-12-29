extends "res://scripts/systems/guide_style.gd"

const Atlas = preload("res://scripts/world/campus_atlas.gd")
const PLAN = preload("res://assets/textures/hubu/campus_plan.png")
const HINTS := [
    "沿树荫前行，在商铺圆桌上找沙湖咖啡。",
    "从街边商铺穿过，旁边就是篮球场。",
    "站在中圈，看看球架旁的风华园商铺。",
    "沿正门台阶登上平台，按 E 开侧门。",
    "绕过弧形幕墙，寻找可以穿过的门洞。",
    "沿修远路东侧走向图书馆正门。",
    "找小林按 E 交谈，挑战绕场计时。",
    "沿楼栋外的小路探索西区教学楼群。",
    "从桃李园出发，漫步二期公寓片区。",
    "从校训石绕入林间，沿步道穿过双园。",
    "在银杏与红枫间寻找湖大的爱心标志。",
    "从石狮旁穿过门楼，走进北门广场。",
    "沿红色路面走到创新中心正门。",
    "从内院看风华园的店招和食堂。",
    "从公寓楼前出发走向体育场。",
    "沿宿舍间的林荫道漫步。",
    "跟着路牌，沿树荫向教学区走。",
    "穿过绿色围网，走向排球场。"
]
const SIDEBAR := 294.
const PAGE_SIZE := 9
const ROW_HEIGHT := 46.
const TOP := 130.
var tab := 0
var semester
var side_index := 0
var guided_id := ""

signal close_requested
signal jump_to(index: int)
signal marked(point: Vector2, caption: String)
signal cleared

var tour := false
var zoom := 1.
var focus := Atlas.PLAN_SIZE/2
var here: Vector2
var heading: Vector2
var selected := -1
var target := Vector2.INF
var pointer := Vector2(-1,-1)
var start := Vector2.ZERO
var held := false
var dragged := false
var note := ""
var places: Array[Vector2] = []

func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    for i in Atlas.STOPS.size(): places.append(Atlas.pixel(Atlas.stop_point(i)))
    mouse_filter = MOUSE_FILTER_STOP
    mouse_exited.connect(func(): held = false)


func open(p: Vector2, yaw: float, waypoint: Vector2) -> void:
    side_index = 0
    guided_id = ""
    here = p
    heading = Atlas.pixel(p+Vector2(-sin(yaw),-cos(yaw))*1.8)-Atlas.pixel(p)
    selected = -1
    target = waypoint
    for i in Atlas.STOPS.size():
        if waypoint==Atlas.stop_point(i): selected=i
    tab = 1 if (selected if selected>=0 else Atlas.nearest(here))>=PAGE_SIZE else 0
    pointer = get_local_mouse_position()
    note = ""
    held = false
    fit()
    show()


func sheet() -> Rect2:
    return Rect2(0,0,size.x-SIDEBAR,size.y)


func ratio() -> float:
    return minf(sheet().size.x/Atlas.PLAN_SIZE.x,sheet().size.y/Atlas.PLAN_SIZE.y)*zoom


func screen(pixel: Vector2) -> Vector2:
    return sheet().get_center()+(pixel-focus)*ratio()


func pixel(at: Vector2) -> Vector2:
    return (at-sheet().get_center())/ratio()+focus


func fit() -> void:
    zoom = 1.
    focus = Atlas.PLAN_SIZE/2.
    queue_redraw()


func clamp_focus() -> void:
    var margin := (sheet().size/ratio()/2.).min(Atlas.PLAN_SIZE/2.)
    focus = focus.clamp(margin,Atlas.PLAN_SIZE-margin)
    queue_redraw()


func scale_at(at: Vector2, factor: float) -> void:
    var anchor := pixel(at)
    zoom = clampf(zoom*factor,1.,6.)
    focus += anchor-pixel(at)
    clamp_focus()


func center_me() -> void:
    zoom=maxf(zoom,2.75)
    focus=Atlas.pixel(here)
    clamp_focus()


func choose(index: int, guide_to := "") -> void:
    guided_id = guide_to
    tab=1 if index>=PAGE_SIZE else 0
    selected=index
    target=Atlas.stop_point(index)
    note=""
    marked.emit(target,Atlas.STOPS[index][0])
    if zoom>1.0 or not sheet().grow(-15).has_point(screen(places[index])):
        focus=places[index]
        clamp_focus()
    queue_redraw()


func clear_target() -> void:
    guided_id = ""
    selected=-1
    target=Vector2.INF
    note=""
    cleared.emit()
    queue_redraw()


func row(i: int) -> Rect2:
    if i<tab*PAGE_SIZE or i>=(tab+1)*PAGE_SIZE: return Rect2()
    return Rect2(sheet().end.x+15.,TOP+ROW_HEIGHT*(i%PAGE_SIZE),SIDEBAR-30.,ROW_HEIGHT-2.)


func section(index: int) -> Rect2:
    return Rect2(sheet().end.x+19.+130.*index,89.,126.,32.)


func change_tab(index: int) -> void:
    if index==tab: return
    tab=index
    if selected>=0: choose(tab*PAGE_SIZE)
    queue_redraw()


func tool(index: int) -> Rect2:
    return Rect2(16+index*45,size.y-56,40,40)


func travel_button() -> Rect2:
    return Rect2(sheet().end.x+20,size.y-114,SIDEBAR-40,43)


func close_button() -> Rect2:
    return Rect2(size.x-55,22,36,34)


func map_click(at: Vector2) -> void:
    for i in 4:
        if tool(i).has_point(at):
            match i:
                0: scale_at(sheet().get_center(),1.4)
                1: scale_at(sheet().get_center(),1./1.4)
                2: fit()
                3: center_me()
            return
    var closest := -1
    var dist := 13.
    for i in places.size():
        var delta := screen(places[i]).distance_to(at)
        if delta<dist:
            closest=i
            dist=delta
    if closest>=0:
        choose(closest)
        return
    var pt := Atlas.world(pixel(at))
    if Atlas.inside(pt) and Atlas.pixel(pt).distance_to(pixel(at))<6:
        selected=-1
        note=""
        target=pt
        marked.emit(pt,"自定标记")
    else:
        note="此处不在模型范围内"
    queue_redraw()


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion:
        pointer=event.position
        if held:
            if start.distance_to(pointer)>4: dragged=true
            if dragged:
                focus-=event.relative/ratio()
                clamp_focus()
        queue_redraw()
    elif event is InputEventMouseButton:
        pointer=event.position
        if event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
            clear_target()
        elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and sheet().has_point(pointer):
            scale_at(pointer,1.24 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.24)
        elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            change_tab(0 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
        elif event.button_index==MOUSE_BUTTON_LEFT:
            if event.pressed:
                if sheet().has_point(pointer):
                    held=true
                    start=pointer
                    dragged=false
                elif close_button().has_point(pointer):
                    close_requested.emit()
                elif section(0).has_point(pointer) or section(1).has_point(pointer):
                    change_tab(0 if section(0).has_point(pointer) else 1)
                elif travel_button().has_point(pointer):
                    if selected>=0: jump_to.emit(selected)
                    elif target.is_finite(): clear_target()
                    else: center_me()
                else:
                    for i in places.size():
                        if row(i).has_point(pointer):
                            choose(i)
                            break
            else:
                if held and not dragged and sheet().has_point(pointer): map_click(pointer)
                held=false
    accept_event()


func key(code: int) -> void:
    if code==KEY_J and not tour and semester and semester.cast.ready_for_play:
        var id: String = semester.main_goal()[0]
        choose(semester.stop_for(id),id)
    if code==KEY_K and not tour and semester:
        var active: Array = semester.errands.active()
        if not active.is_empty():
            var id: String = active[side_index%active.size()]
            side_index += 1
            var destination: String = semester.errands.target(id)
            choose(semester.stop_for(destination),destination)
    if code in [KEY_TAB,KEY_LEFT,KEY_RIGHT]: change_tab(1-tab)
    if code==KEY_UP or (tour and code==KEY_W):
        choose(posmod(selected-1,places.size()) if selected>=0 else (tab+1)*PAGE_SIZE-1)
    if code==KEY_DOWN or (tour and code==KEY_S):
        choose(posmod(selected+1,places.size()) if selected>=0 else tab*PAGE_SIZE)
    if code>=KEY_1 and code<=KEY_9: choose(code-KEY_1)
    if code==KEY_0: choose(Atlas.START)
    if code in [KEY_ENTER,KEY_KP_ENTER] and selected>=0: jump_to.emit(selected)
    if code==KEY_HOME: fit()
    if code==KEY_C: center_me()
    if code in [KEY_DELETE,KEY_BACKSPACE]: clear_target()
    if code in [KEY_EQUAL,KEY_PLUS,KEY_KP_ADD]: scale_at(sheet().get_center(),1.35)
    if code in [KEY_MINUS,KEY_KP_SUBTRACT]: scale_at(sheet().get_center(),1./1.35)


func _draw() -> void:
    var pane := sheet()
    draw_rect(pane,Color("f1f1f1"))
    var rect := Rect2(screen(Vector2.ZERO),Atlas.PLAN_SIZE*ratio())
    var shown := rect.intersection(pane)
    draw_texture_rect_region(PLAN,shown,Rect2(pixel(shown.position),shown.size/ratio()))
    var me := screen(Atlas.pixel(here))
    var hovered := -1
    for i in places.size():
        var at := screen(places[i])
        if row(i).has_point(pointer) or pointer.distance_to(at)<11: hovered=i
        if not pane.grow(-10).has_point(at) or i==selected or at.distance_to(me)<14: continue
        var over := row(i).has_point(pointer) or pointer.distance_to(at)<11
        draw_circle(at,8 if over else 6.5,Color.WHITE,true,-1,true)
        draw_circle(at,6 if over else 4.3,PINE,true,-1,true)
        if over: draw_circle(at,12,PINE,false,1.7,true)
    if target.is_finite():
        var mark := screen(Atlas.pixel(target))
        if pane.grow(-10).has_point(mark):
            draw_circle(mark,11,Color.WHITE,true,-1,true)
            draw_circle(mark,9,Color("de742a"),true,-1,true)
            draw_circle(mark,3.5,Color.WHITE,true,-1,true)
    if pane.grow(-10).has_point(me):
        draw_circle(me,24,Color("006bb425"),true,-1,true)
        draw_circle(me,14,Color.WHITE,true,-1,true)
        draw_circle(me,11.6,Color("006eb2"),true,-1,true)
        arrow(me,heading,8.,Color.WHITE)
    if hovered>=0 and not held:
        var pin := screen(places[hovered])
        if pane.grow(-10).has_point(pin):
            var title: String = Atlas.STOPS[hovered][0]
            var width := bold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+26.
            var pos := Vector2(clampf(pin.x-width*.5,6.,pane.size.x-width-6.),pin.y-52.)
            if pos.y<6: pos.y=pin.y+21.
            panel(Rect2(pos,Vector2(width,30)),INK,7)
            label(pos+Vector2(width*.5,20),title,14,Color.WHITE,true,true)
    for i in 4:
        var box := tool(i)
        var color := PINE if box.has_point(pointer) else INK
        panel(box,color,9)
        var t := box.get_center()
        if i==3:
            draw_circle(t,8.,Color.WHITE,false,1.6,true)
            draw_circle(t,2.5,MINT,true,-1,true)
            for axis in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
                draw_line(t+axis*8,t+axis*12,Color.WHITE,1.6,true)
        else:
            label(t+Vector2(0,6 if i==2 else 8),["＋","−","全图"][i],13 if i==2 else 23,Color.WHITE,true,true)
    draw_sidebar()


func draw_sidebar() -> void:
    var left := sheet().end.x
    var goal := -1
    if not tour and semester and semester.cast.ready_for_play:
        goal = semester.stop_for(semester.main_goal()[0])
    draw_rect(Rect2(left,0,SIDEBAR,size.y),INK)
    label(Vector2(left+24,32),"H U B U    /    武 昌 校 区",12,MINT,true)
    label(Vector2(left+23,69),"校园导览",27,Color.WHITE,true)
    panel(close_button(),Color("3d6b61") if close_button().has_point(pointer) else Color("254540"),9)
    label(close_button().get_center()+Vector2(0,7),"×",24,Color.WHITE,false,true)
    for i in 2:
        var tab_rect:=section(i)
        var fill:=Color("285d50") if tab_rect.has_point(pointer) else Color("203f38")
        panel(tab_rect,MINT if tab==i else fill,7)
        label(tab_rect.get_center()+Vector2(0,5),["校园常用","林园与街区"][i],14,INK if tab==i else Color.WHITE,true,true)
    var postings := {}
    if not tour and semester:
        for id in semester.errands.tasks:
            var status: int = semester.errands.tasks[id].status
            if status==semester.Errands.Status.OPEN: postings[semester.stop_for(id)] = "委托"
        for id in semester.errands.active():
            postings[semester.stop_for(semester.errands.target(id))] = "交付"
    for i in range(tab*PAGE_SIZE,mini(places.size(),(tab+1)*PAGE_SIZE)):
        var box := row(i)
        var active := selected==i
        var stop = Atlas.STOPS[i]
        if active or box.has_point(pointer) or pointer.distance_to(screen(places[i]))<11:
            panel(box,Color("265e50") if active else Color("1b433c"),9)
        var at := box.position
        label(at+Vector2(8,27),"%02d"%(i+1),14,GOLD if active else MINT,true)
        label(at+Vector2(42,20),stop[0],16,Color.WHITE,true)
        if goal==i: label(at+Vector2(170,20),"主线",13,GOLD,true)
        elif postings.has(i): label(at+Vector2(170,20),postings[i],13,MINT,true)
        label(at+Vector2(42,38),stop[1],12,Color("adc5ba"))
        label(at+Vector2(229,27),"%d m"%roundi(here.distance_to(Atlas.stop_point(i))),12,Color("d2dfd7"),false,true)
    var action := "查看默认起点   C" if tour else "定位到我   C"
    if tour and selected>=0: action="从"+Atlas.STOPS[selected][0]+"开始漫游"
    elif selected>=0: action="前往"+Atlas.STOPS[selected][0]+"    ↵"
    elif target.is_finite(): action="清除自定标记"
    var box := travel_button()
    label(Vector2(left+24,box.position.y-42),"滚轮缩放   ·   拖动平移   ·   单击标记",13,Color("cbdbd7"))
    var desc := "点击地点可标记，按回车前往"
    if target.is_finite(): desc="距标记约 %d 米    ·    右键清除"%roundi(here.distance_to(target))
    if goal>=0 and (not target.is_finite() or selected>=0): desc = "J  主线地点     K  切换委托目标"
    if tour: desc="选地点后按 Enter 开始漫游" if selected<0 else HINTS[selected]
    if note!="": desc=note
    label(Vector2(left+24,box.position.y-17),desc,13,MINT)
    panel(box,Color.WHITE if box.has_point(pointer) else MINT,10)
    label(box.get_center()+Vector2(0,6),action,16,INK,true,true)
    label(Vector2(left+24,size.y-41),"蓝点为默认起点    ·    Tab 换页" if tour else "蓝点为当前位置    ·    Tab 换页",12,Color("b5ccc1"))
    label(Vector2(left+24,size.y-19),"↑ ↓ 选点   ·   Esc 返回主菜单" if tour else "↑ ↓ 选点    ·    M / Esc 收起地图",12,Color("b5ccc1"))
