extends "res://scripts/ui/title_art.gd"

const Info = preload("res://scripts/ui/menu_info.gd")
const Options = preload("res://scripts/ui/settings_menu.gd")
enum Screen { TITLE, SETTINGS, CONTROLS, ABOUT, LEAVE, QUIT }
const COMMANDS := ["start","tour","controls","settings","about","quit","music","settings","prev","next","basketball"]
signal command(action: String)
signal cue(kind: String)
var options:=Options.new()
var screen := Screen.TITLE
var camera
var music_enabled := true
var animation: Tween

func open(kind: Screen, values: Dictionary, initial:=0) -> void:
    screen=kind
    chosen=initial
    hover=-1
    pressed=-1
    music_enabled=bool(values.enabled and values.music)
    if kind==Screen.SETTINGS: options.open(values)
    focus_motion.reset(14 if kind==Screen.SETTINGS else ITEMS.size(),chosen)
    if kind==Screen.TITLE: reveal=0.
    if animation: animation.kill()
    modulate.a=0.
    show()
    animation=create_tween()
    animation.tween_property(self,"modulate:a",1.,.22)
    queue_redraw()

func _process(delta: float) -> void:
    if not visible: return
    var changed:=focus_motion.advance(chosen,delta)
    if screen==Screen.TITLE and (reveal<.65 or last_view!=camera.index):
        reveal+=delta
        last_view=camera.index
        changed=true
    if changed: queue_redraw()

func confirm_box(i: int) -> Rect2:
    return Rect2(452+196*i,391,180,46)

func hit(p: Vector2) -> int:
    match screen:
        Screen.TITLE:
            for i in COMMANDS.size():
                if home_box(i).has_point(p): return i
        Screen.SETTINGS: return options.hit(p)
        Screen.CONTROLS,Screen.ABOUT:
            if BACK.has_point(p): return 0
        _:
            for i in 2:
                if confirm_box(i).has_point(p): return i
    if screen in [Screen.SETTINGS,Screen.ABOUT,Screen.CONTROLS] and Rect2(997,110,115,50).has_point(p): return 20
    return -1

func select(i: int) -> void:
    if i<0 or i==20 or (screen==Screen.TITLE and i>=6): return
    if chosen!=i:
        chosen=i
        cue.emit("move")
        queue_redraw()

func activate(id: int, direction:=1) -> void:
    if id<0: return
    if id==20: command.emit("back")
    elif screen==Screen.TITLE: command.emit(COMMANDS[id])
    elif screen==Screen.SETTINGS:
        match id:
            11: command.emit("apply")
            12:
                options.open(Options.Prefs.DEFAULT)
                options.note="已恢复默认值，应用后生效"
                cue.emit("back")
            13: command.emit("back")
            _:
                options.change(id,direction)
                cue.emit("move")
    elif screen in [Screen.LEAVE,Screen.QUIT] and id==1:
        command.emit("end" if screen==Screen.LEAVE else "exit")
    else: command.emit("back")
    queue_redraw()

func key(code: int) -> void:
    if code==KEY_V and screen==Screen.TITLE: command.emit("basketball")
    elif code==KEY_ESCAPE: command.emit("quit" if screen==Screen.TITLE else "back")
    elif code in [KEY_ENTER,KEY_KP_ENTER]: activate(chosen)
    elif code in [KEY_UP,KEY_W,KEY_DOWN,KEY_S,KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
        var d: int=-1 if code in [KEY_UP,KEY_W,KEY_LEFT,KEY_A] else 1
        var side:=code in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]
        match screen:
            Screen.TITLE:
                if side: command.emit("prev" if d<0 else "next")
                else: select(posmod(chosen+d,6))
            Screen.SETTINGS:
                if side and chosen<11: activate(chosen,d)
                else: select(posmod(chosen+d,14))
            Screen.LEAVE,Screen.QUIT: select(1-chosen)

func _gui_input(event: InputEvent) -> void:
    if not (event is InputEventMouseMotion or event is InputEventMouseButton): return
    var p: Vector2=event.position
    var id:=hit(p)
    var previous:=hover
    hover=id
    if event is InputEventMouseMotion:
        if screen==Screen.SETTINGS and options.dragging>=0:
            options.drag(p.x)
        else:
            if pressed<0: select(id)
            if previous==id:
                accept_event()
                return
    elif event.button_index==MOUSE_BUTTON_LEFT:
        if event.pressed:
            pressed=id
            select(id)
            if screen==Screen.SETTINGS and id>=5 and id<=9:
                options.dragging=id
                options.drag(p.x)
        else:
            var commit:=pressed==id
            pressed=-1
            if screen==Screen.SETTINGS and options.dragging>=0:
                options.drag(p.x)
                options.dragging=-1
                cue.emit("move")
            elif commit:
                var d: int=-1 if screen==Screen.SETTINGS and id>=0 and id<11 and p.x<options.box(id).end.x-115 else 1
                activate(id,d)
    queue_redraw()
    accept_event()

func _draw() -> void:
    match screen:
        Screen.TITLE: draw_title(camera,music_enabled)
        Screen.SETTINGS: options.draw(self)
        Screen.CONTROLS,Screen.ABOUT:
            if screen==Screen.CONTROLS: Info.controls(self)
            else: Info.about(self)
            button(BACK,"返回首页",0)
        _:
            draw_rect(Rect2(Vector2.ZERO,size),Color("03161599"))
            panel(Rect2(376,238,528,245),Color("112f2dfc"),17,SUBTLE)
            var leave:=screen==Screen.LEAVE
            label(Vector2(640,307),"确定返回主菜单吗？" if leave else "确定要离开校园吗？",26,PAPER,true,true)
            label(Vector2(640,352),"本轮学分、金币、任务和车辆将重置。",16,STROKE,false,true)
            button(confirm_box(0),"取消",0)
            button(confirm_box(1),"返回主菜单" if leave else "确认退出",1)
