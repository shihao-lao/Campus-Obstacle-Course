extends CanvasLayer

const MapView = preload("res://game/map_view.gd")
const Places = preload("res://game/places.gd")
const Activities = preload("res://game/activities.gd")
const INK = Color("143934")
const DEEP = Color("103735f0")
const TEAL = Color("087961")
const WHITE = Color("fffef6")
const PAPER = Color("fff9ea")
const AQUA = Color("bbf1db")
const GOLD = Color("ffcb61")
const FOG = Color("dcece2")
const DARK_TEXT = Color("43655e")
const VIEW = Vector2(1280,720)
signal clicked(key: String)
signal hover_sound

var base := Control.new()
var hud := Control.new()
var overlay := Control.new()
var typeface := SystemFont.new()
var bold := SystemFont.new()
var screen := ""
var notice: Label
var notice_back: Panel
var notice_timer := 0.0
var prompt: Label
var prompt_back: Panel
var status: Label
var clock: Label
var objective: Label
var origin: Label
var secondary: Label
var area: Label
var distance: Label
var arrow: Label
var marker: Panel
var stamina: Panel
var mini: Control
var large_map
var address
var muted := false
var ip_text := "127.0.0.1"
var shortcut := ""
var panel_controls := []
var key_hint: Label
var record_count: Label
var active_nav := ""
var nav_hint: Label
var nav_back: Panel
var purse: Label
var vital: Label
var award_back: Panel
var award_title: Label
var award_detail: Label
var award_timer := 0.0
var rewards := []

func _ready() -> void:
    typeface.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei"])
    bold.font_names = typeface.font_names
    bold.font_weight = 700
    layer = 6
    add_child(base)
    base.size = VIEW
    base.mouse_filter = Control.MOUSE_FILTER_IGNORE
    base.add_child(hud)
    hud.size = VIEW
    hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
    base.add_child(overlay)
    overlay.size = VIEW
    overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _make_hud()

func style(color: Color,radius: int,border := Color.TRANSPARENT, thickness := 0,shadow := 0) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = color
    sb.set_corner_radius_all(radius)
    sb.border_color = border
    sb.set_border_width_all(thickness)
    sb.shadow_size = shadow
    sb.shadow_color = Color("0a292630")
    sb.shadow_offset = Vector2(0,3)
    return sb

func panel(root: Node,x,y,w,h,color: Color,radius := 14,shadow := 0) -> Panel:
    var obj := Panel.new()
    root.add_child(obj)
    obj.position = Vector2(x,y)
    obj.size = Vector2(w,h)
    obj.add_theme_stylebox_override("panel",style(color,radius,Color.TRANSPARENT,0,shadow))
    obj.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return obj

func txt(root: Node, s: String,x,y,w,h,px: int,col: Color,strong := false,center := false) -> Label:
    var l := Label.new()
    root.add_child(l)
    l.position = Vector2(x,y)
    l.add_theme_font_override("font", bold if strong else typeface)
    l.add_theme_font_size_override("font_size",px)
    l.add_theme_color_override("font_color",col)
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    if center:
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.text = s
    l.size = Vector2(w,h)
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return l

func paragraph(root: Node, s: String,x,y,w,h,px: int,col: Color) -> Label:
    # Set wrapping before the text so the minimum width never expands to fit a line.
    var l := txt(root,"",x,y,w,h,px,col)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.add_theme_constant_override("line_spacing",3)
    l.text = s
    return l

func button(root: Node,key: String,s: String,x,y,w,h,kind := 0,px := 19) -> Button:
    var btn := Button.new()
    root.add_child(btn)
    btn.position = Vector2(x,y)
    btn.size = Vector2(w,h)
    btn.text = s
    btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    btn.add_theme_font_override("font",bold if kind>0 else typeface)
    btn.add_theme_font_size_override("font_size",px)
    var bg: Color = [Color("e7eee5"),TEAL,GOLD,Color("ffffff1f"),Color("fffdf6")][kind]
    var fg: Color = [INK,WHITE,INK,WHITE,INK][kind]
    var over: Color = [Color("d1e8dc"),Color("086954"),Color("ffdc8c"),Color("ffffff3e"),Color("e2f5eb")][kind]
    for color_prop in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
        btn.add_theme_color_override(color_prop,fg)
    btn.add_theme_stylebox_override("normal",style(bg,11))
    btn.add_theme_stylebox_override("hover",style(over,11))
    btn.add_theme_stylebox_override("pressed",style(over.darkened(.11),11))
    btn.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,11,Color("efa42c"),3))
    btn.pressed.connect(func(): clicked.emit(key))
    btn.set_meta("action",key)
    btn.mouse_entered.connect(func(): hover_sound.emit())
    panel_controls.append(btn)
    return btn

func clear_screen(kind := "") -> void:
    if screen!=kind and kind!="":
        notice_timer = 0
        notice_back.hide()
    screen = kind
    shortcut = ""
    panel_controls.clear()
    address = null
    large_map = null
    for item in overlay.get_children():
        overlay.remove_child(item)
        item.queue_free()
    overlay.visible = not screen.is_empty()
    hud.visible = screen.is_empty()

func shade(color := Color("071f2b85")) -> void:
    var dim := panel(overlay,0,0,1280,720,color,0)
    dim.mouse_filter = Control.MOUSE_FILTER_STOP

func credits() -> void:
    clear_screen("about")
    shade()
    var panel_box := panel(overlay,235,64,810,592,PAPER,22,8)
    txt(panel_box,"下课去哪儿？   /   试玩版 0.2",36,16,731,61,26,INK,true)
    paragraph(panel_box,"校园布局参考湖北大学武昌校区，建筑、路线、活动及评分均为游戏创作。\n本作使用 Godot Engine 制作。下方为引擎及第三方组件的许可信息。",36,80,733,64,17,DARK_TEXT)
    var info := RichTextLabel.new()
    panel_box.add_child(info)
    info.position = Vector2(36,160)
    info.size = Vector2(738,333)
    info.add_theme_font_override("normal_font",typeface)
    info.add_theme_font_size_override("normal_font_size",15)
    info.add_theme_color_override("default_color",INK)
    var lines := PackedStringArray([Engine.get_license_text()])
    for component in Engine.get_copyright_info():
        lines.append(component.name)
        for part in component.parts:
            lines.append("\n".join(part.copyright))
            lines.append(part.license)
    var licenses := Engine.get_license_info()
    for id in licenses:
        lines.append(id+"\n"+licenses[id])
    info.text = "\n\n".join(lines)
    button(panel_box,"help","返回操作说明",36,515,738,50,1)

func home(note := "",has_save := false) -> void:
    clear_screen("menu")
    rewards.clear()
    award_timer=0
    award_back.hide()
    var fade := Gradient.new()
    fade.offsets = PackedFloat32Array([0,.36,.64,1])
    fade.colors = PackedColorArray([Color("072829fe"),Color("0e3635e9"),Color("12353036"),Color("13363710")])
    var texture := GradientTexture2D.new()
    texture.gradient = fade
    texture.fill_to = Vector2(1,0)
    var dim := TextureRect.new()
    dim.texture = texture
    dim.size = VIEW
    overlay.add_child(dim)
    var logo := TextureRect.new()
    logo.texture = preload("res://assets/campus.svg")
    logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    logo.position = Vector2(78,79)
    logo.size = Vector2(54,54)
    overlay.add_child(logo)
    txt(overlay,"沙湖畔   /   校园生活",146,81,315,49,20,AQUA,true)
    txt(overlay,"下课去哪儿？",74,148,529,99,68,WHITE,true)
    panel(overlay,80,260,67,5,GOLD,3)
    txt(overlay,"早八突发事件、课堂躲巡视、图书馆抢座",80,277,523,45,23,WHITE)
    txt(overlay,"进校后按 J 看班群，按 M 选活动。",80,322,523,29,16,AQUA)
    if has_save:
        button(overlay,"continue","继续游戏",80,367,216,62,2,23)
        button(overlay,"new_slot","重新开始",308,367,140,62,4,19)
    else:
        button(overlay,"solo","单人出发",80,367,368,62,2,23)
    button(overlay,"host","创建双人房",80,443,178,55,4)
    button(overlay,"join_form","加入房间",270,443,178,55,4)
    button(overlay,"help","操作说明",80,517,128,44,3,16)
    button(overlay,"sound","声音  ·  " + ("关" if muted else "开"),220,517,123,44,3,16)
    button(overlay,"quit","退出",355,517,93,44,3,16)
    if note!="":
        paragraph(overlay,note,80,573,530,65,17,GOLD)
    txt(overlay,"校园试玩版   0.2     /     本地单人  +  局域网双人",80,652,570,35,15,AQUA)
    var card = panel(overlay,995,624,245,58,DEEP,15,5)
    txt(card,"武昌校区灵感地图",0,0,245,58,18,WHITE,true,true)
    shortcut = "continue" if has_save else "solo"

func connect_panel(waiting: bool) -> void:
    clear_screen("connecting" if waiting else "join")
    shade()
    var p = panel(overlay,376,166,528,388,PAPER,22,8)
    txt(p,"双人同行   /   局域网",34,24,460,34,16,TEAL,true)
    txt(p,"正在连接…" if waiting else "加入朋友的校园",34,63,460,51,30,INK,true)
    var msg := "正在等待房主响应，最长约 9 秒。" if waiting else "填写房主电脑上的 IPv4 地址。两台电脑需能互访。\n同一台电脑双开可直接用 127.0.0.1。"
    paragraph(p,msg,34,123,460,65,17,DARK_TEXT)
    if not waiting:
        address = LineEdit.new()
        p.add_child(address)
        address.position = Vector2(34,202)
        address.size = Vector2(460,54)
        address.text = ip_text
        address.max_length = 45
        address.alignment = HORIZONTAL_ALIGNMENT_CENTER
        address.add_theme_font_override("font",typeface)
        address.add_theme_font_size_override("font_size",23)
        address.add_theme_color_override("font_color",INK)
        address.add_theme_color_override("caret_color",TEAL)
        address.add_theme_stylebox_override("normal",style(WHITE,10,TEAL,1))
        address.text_submitted.connect(func(_s): clicked.emit("join"))
        address.grab_focus()
        address.select_all()
        button(p,"join","连接",209,297,285,55,1)
    button(p,"disconnect","取消",34,297,161,55)

func card(kind: String,kicker: String,title: String,body: String,options: Array,detail := "",paired := false) -> void:
    clear_screen(kind)
    shade()
    var rows := ceili((options.size()-1)/2.0)+1 if paired else options.size()
    var h := 231+rows*58+(40 if detail!="" else 0)
    var p = panel(overlay,337,(720-h)/2.0,606,h,PAPER,24,10)
    txt(p,kicker,34,23,476,32,16,TEAL,true)
    button(p,"back","×",537,21,40,39,0,23)
    txt(p,title,34,60,538,53,31,INK,true)
    paragraph(p,body,34,112,538,84,18,DARK_TEXT)
    for i in options.size():
        var row: Array = options[i]
        var small := paired and i<options.size()-1
        var y := floori(i/2.0) if small else (rows-1 if paired else i)
        var x := 34 + (274*(i%2) if small else 0)
        button(p,row[0],row[1],x,207+58*y,264 if small else 538,48,row[2] if row.size()>2 else 0,18)
    if detail!="":
        txt(p,detail,34,h-63,538,38,15,DARK_TEXT,false,true)

func map_screen(records: Dictionary, in_lesson: bool, finished: bool) -> void:
    clear_screen("map")
    shade()
    var page := panel(overlay,76,43,1128,634,PAPER,22,10)
    txt(page,"去哪儿？",29,13,200,59,30,INK,true)
    var progress := "选择地点导航   ·   活动记录  %d / %d" % [records.size(),Activities.RECORDS.size()]
    txt(page,progress,197,21,500,50,17,DARK_TEXT)
    button(page,"cancel_nav","取消导航",831,18,138,41,2,17)
    button(page,"back","返回  M",984,18,114,41,0,17)
    large_map = MapView.new()
    large_map.mini = false
    large_map.map_font = bold
    large_map.position = Vector2(28,86)
    large_map.size = Vector2(674,490)
    page.add_child(large_map)
    large_map.picked.connect(func(key):clicked.emit("nav:"+key))
    for i in Places.MAP.size():
        var item: Array = Places.MAP[i]
        var badge: String = "lesson" if item[0]=="usb" else item[0]
        var selected: bool = item[0]==active_nav or (item[0]=="track" and active_nav=="gate")
        var title: String = ("✓  " if records.has(badge) else "") + item[1]
        button(page,"nav:"+item[0],title,724+(i%2)*192,86+int(i/2.0)*47,181,41,
            1 if selected else 0,18)
    var box = panel(page,724,425,373,151,Color("e5ecda"),15)
    txt(box,"现在的目的地",18,15,335,31,16,TEAL,true)
    var copy := "还没选好也没关系。可以先逛一逛，靠近物品时按 E 互动。"
    for item in Places.MAP:
        if item[0]==active_nav or (active_nav=="gate" and item[0]=="track"):
            copy = item[2]
    if active_nav in ["customer","dorm_drop","sports_drop"]:
        copy = "已取餐，送到"+Places.POINTS[active_nav][1]+"。地图打开期间，配送暂停计时。"
    if in_lesson and not finished and active_nav=="usb":
        copy = "已报名。去 7 栋门口公共桌取 U 盘，按 J 查看小组进度。"
    if active_nav=="console":
        copy = "去 3 号楼 101 的多媒体台，插入 U 盘并调好投影。"
    paragraph(box,copy,18,50,333,100,18,INK)
    txt(page,"深绿箭头是你   ·   金色圆点是队友   ·   橙线是建议路线",28,578,668,52,15,DARK_TEXT)

func _make_hud() -> void:
    var bar = panel(hud,942,23,314,90,DEEP,18,5)
    clock = txt(bar,"07:30",17,3,105,48,27,WHITE,true)
    panel(bar,117,14,1,26,Color("7bb0a4"),0)
    area = txt(bar,"宿舍 7 栋",133,4,175,46,19,AQUA,true)
    purse = txt(bar,"",18,45,287,34,16,GOLD,true)
    var quest = panel(hud,24,23,359,130,Color("fff9eaf5"),16,5)
    origin = txt(quest,"早八 · 随堂展示",17,10,320,31,16,TEAL,true)
    objective = txt(quest,"",17,42,324,43,20,INK,true)
    objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    secondary = txt(quest,"",17,88,325,30,15,DARK_TEXT)
    var mini_back = panel(hud,24,499,210,197,DEEP,18,4)
    mini = MapView.new()
    mini.map_font = bold
    mini.position = Vector2(8,8)
    mini.size = Vector2(194,147)
    mini_back.add_child(mini)
    mini.mouse_filter=Control.MOUSE_FILTER_IGNORE
    txt(mini_back,"M   校园地图",0,155,210,42,16,WHITE,true,true)
    status = txt(panel(hud,24,162,359,40,DEEP,12),"",12,0,333,40,15,WHITE)
    var steps = panel(hud,251,640,490,56,DEEP,15)
    txt(steps,"体力",15,1,54,35,15,AQUA,true)
    record_count = txt(steps,"",70,1,133,35,14,WHITE)
    panel(steps,15,36,151,6,Color("335e58"),3)
    stamina = panel(steps,15,36,151,6,GOLD,3)
    vital = txt(steps,"",187,0,292,56,16,WHITE,true,true)
    marker = panel(hud,0,0,157,42,DEEP,20)
    arrow = txt(marker,"◆",8,0,30,41,19,GOLD,true,true)
    distance = txt(marker,"",34,0,119,41,15,WHITE,true,true)
    key_hint = txt(panel(hud,757,640,499,56,DEEP,14),
        "WASD 移动    Shift 跑    空格 跳    Tab 手机    J 早八    Esc 菜单",0,0,499,56,15,WHITE,false,true)
    nav_back = panel(hud,24,212,232,39,DEEP,12)
    nav_hint = txt(nav_back,"按住 R 沿路线走",0,0,232,39,15,GOLD,true,true)
    prompt_back = panel(hud,432,572,416,55,GOLD,15,7)
    prompt = txt(prompt_back,"",0,0,416,55,19,INK,true,true)
    notice_back = panel(base,408,23,464,55,Color("092d30f7"),16,7)
    notice = txt(notice_back,"",10,0,444,55,17,WHITE,true,true)
    award_back = panel(hud,753,140,503,127,Color("0e3a35f1"),18,6)
    panel(award_back,0,13,6,99,GOLD,3)
    award_title = txt(award_back,"",23,6,456,41,20,GOLD,true)
    award_detail = paragraph(award_back,"",23,44,461,76,16,WHITE)
    award_detail.max_lines_visible=3
    award_back.hide()
    notice_back.visible = false
    prompt_back.visible = false
    marker.visible = false

func toast(msg: String, duration := 2.8) -> void:
    notice_timer = duration
    notice.text = msg
    notice.add_theme_font_size_override("font_size",17 if msg.length()<=25 else 14)
    notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    notice_back.visible = true
    notice_back.modulate.a = 1.0

func show_reward(title: String,details: String) -> void:
    rewards.append([title,details])

func _process(dt: float) -> void:
    if hud.visible:
        if award_timer<=0 and rewards.size():
            var item: Array=rewards.pop_front()
            award_title.text="完成   /   "+item[0]
            award_detail.text=item[1]
            award_timer=4.2
        award_timer-=dt
        award_back.visible=award_timer>0
        award_back.modulate.a=clampf(minf(award_timer*3,(4.2-award_timer)*6),0,1)
        award_back.position.y=130+maxf(0.0,award_timer-3.85)*57
    if notice_timer>0:
        notice_timer -= dt
        notice_back.modulate.a = clampf(notice_timer*4,0.0,1.0)
        notice_back.visible = notice_timer>0

func hint_at(text: String) -> void:
    prompt_back.visible = text!=""
    prompt.text = text

func waypoint(key: String, goal_text: String, where: Vector2, player: Vector2, yaw: float) -> void:
    marker.visible = key!="" and where.distance_to(player)>2.8
    if not marker.visible:
        return
    var v := where-player
    var rel := wrapf(atan2(v.x,-v.y)+yaw,-PI,PI)
    var x := 640.0 + clampf(rel/.93,-1.0,1.0)*518
    var y := 228.0 + 140*clampf(absf(rel)/1.26,0.0,1.0)
    if x<464:
        y = maxf(y,346.0)
    marker.position = Vector2(x-78,y)
    arrow.text = ["↑","↗","→","↘","↓","↙","←","↖"][posmod(int(round(rel/(PI/4))),8)]
    distance.text = "%s  %d m" % [goal_text,ceili(v.length())]
