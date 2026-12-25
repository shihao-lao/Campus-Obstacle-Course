extends "res://game/minigames/challenge.gd"

# Both study activities wait for an explicit start, then show results until confirmed.
const GREEN = Color("107461")
const PAPER = Color("fffcf0")
const MUTED = Color("436761")
const ACTION = Rect2(376,576,528,68)
var started := false
var practice := false
var outcome := {}
var hover := Vector2(-1,-1)

func primary() -> void:
    if not started:
        started=true
    elif not outcome.is_empty():
        finish(outcome)

func command(key: Key) -> void:
    if key==KEY_BACKSPACE and not started:
        leave()
    elif not started or not outcome.is_empty():
        if key in [KEY_E,KEY_ENTER,KEY_SPACE]: primary()
    else:
        play_key(key)

func pointer(event: InputEvent) -> void:
    if event is InputEventMouseMotion: hover=event.position
    if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
        if not started or not outcome.is_empty():
            if ACTION.has_point(event.position): primary()
        else:
            play_click(event.position)

func play_key(_code: Key) -> void: pass
func play_click(_at: Vector2) -> void: pass

func frame(title: String,place: String,remaining: float) -> void:
    draw_rect(Rect2(0,0,1280,720),Color("071e27cc"))
    box(28,28,1224,672,Color("061e2677"),30)
    box(28,20,1224,672,CREAM,30)
    box(60,47,7,40,GREEN,3)
    label(title,83,44,310,31,INK,true)
    label(place,355,54,356,18,MUTED)
    var mode := "今日已得分  /  练习" if practice else "每日挑战"
    label(mode,758,54,197,17,GREEN,true,true)
    box(968,42,120,48,INK,15)
    label("%04.1f 秒" % maxf(0,remaining),968,51,120,21,WHITE,true,true)
    label("Esc   暂停",1111,54,110,17,MUTED,true,true)
    box(60,111,784,408,Color("b8825f"),20)
    box(864,111,356,408,INK,20)

func meter(title: String,value: float,limit: float,y: int,tint: Color,integer := false) -> void:
    label(title,892,y,165,17,WHITE,true)
    var caption := "%d / %d" if integer else "%.1f / %.0f"
    label(caption % [minf(value,limit),limit],1082,y,110,17,tint,true,true)
    box(892,y+32,300,10,Color("39605a"),5)
    if value>0: box(892,y+32,maxf(6,300*clampf(value/limit,0,1)),10,tint,5)

func action_button(area: Rect2,title: String) -> void:
    var x := area.position.x
    var y := area.position.y
    var w := area.size.x
    box(x,y+4,w,area.size.y,INK,15)
    box(x,y,w,area.size.y,Color("ffdb85") if area.has_point(hover) else GOLD,15)
    label(title,x,y+17,w,22,INK,true,true)

func footer() -> void:
    if not started:
        action_button(ACTION,"E   开始练习" if practice else "E   开始挑战")
        label("也可以点击开始     ·     退格键返回校园",344,652,592,15,MUTED,false,true)
    elif not outcome.is_empty():
        var ok: bool=outcome.passed
        var line: String="本次练习已完成。" if ok and practice else outcome.line
        label(line,88,530,1104,21,GREEN if ok else RED,true,true)
        var result := "练习通过" if practice else "挑战通过"
        action_button(ACTION,(result if ok else "本次未通过")+"     /     E   返回校园")
        var tip := "返回后结算奖励" if ok else "返回后可以原地重试"
        label("练习不重复发奖" if practice else tip,348,652,584,16,MUTED,false,true)

func book(x: float,y: float,w: float,h: float,tint: Color) -> void:
    box(x+2,y+4,w,h,Color("50382250"),4)
    box(x,y,w,h,tint,4)
    box(x+4,y+h-6,w-5,4,PAPER,2)
    draw_line(Vector2(x+6,y),Vector2(x+6,y+h-6),INK.lightened(.2),1.6)
    box(x+10,y+7,w-15,7,PAPER,2)
