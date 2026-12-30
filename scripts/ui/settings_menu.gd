extends RefCounted

const Prefs = preload("res://scripts/systems/settings_manager.gd")
const KEYS := ["quality","full","resolution","vsync","cap","master","music","fx","ambient","sensitivity","invert"]
const NAMES := ["画质","显示模式","分辨率","垂直同步","帧率上限","主音量","背景音乐","交互音效","环境声","鼠标灵敏度","反转 Y 轴"]
const OPTIONS := [
    ["流畅","标准","精细"],["窗口","全屏"],
    ["960 × 540","1280 × 720","1600 × 900","1920 × 1080","2560 × 1440","3840 × 2160"],
    ["关闭","开启"],["30 FPS","60 FPS","90 FPS","120 FPS","144 FPS","不限"]
]
var draft := {}
var note := ""
var dragging := -1

func open(values: Dictionary) -> void:
    draft=values.duplicate()
    note=""
    dragging=-1

func box(i: int) -> Rect2:
    if i<5: return Rect2(179,219+i*56,435,50)
    if i<9: return Rect2(665,219+(i-5)*41,435,39)
    if i<11: return Rect2(665,426+(i-9)*43,435,41)
    return Rect2(657+(i-11)*151,557,140,44)

func hit(at: Vector2) -> int:
    for i in 14:
        if box(i).has_point(at): return i
    return -1

func change(i: int, direction: int) -> void:
    if i<0 or i>=KEYS.size(): return
    var k: String=KEYS[i]
    var n: int=draft[k]
    if i>=5 and i<=9:
        draft[k]=clampi(n+direction*5,20 if i==9 else 0,Prefs.LIMITS[k])
        if i==6: draft.enabled=1
    else:
        draft[k]=posmod(n+direction,Prefs.LIMITS[k]+1)
    note=""

func drag(x: float) -> void:
    var low:=20 if dragging==9 else 0
    var amount:=clampf((x-842.)/179.,0.,1.)
    draft[KEYS[dragging]]=roundi(lerpf(low,Prefs.LIMITS[KEYS[dragging]],amount)/5.)*5
    if dragging==6: draft.enabled=1
    note=""

func draw(ui) -> void:
    ui.heading("游戏设置","SETTINGS")
    ui.section(Vector2(195,202),"画面")
    ui.section(Vector2(681,202),"声音")
    ui.section(Vector2(681,412),"控制")
    for i in KEYS.size():
        var r:=box(i)
        var c:=r.get_center()
        var k: String=KEYS[i]
        var n: int=draft[k]
        var weight: float=ui.focus_motion.weights[i]
        if weight>0.:
            ui.panel(r,ui.focus_motion.tint(i,Color("34635800"),Color("346358")),7)
        ui.label(Vector2(r.position.x+16,c.y+6),NAMES[i],16,ui.PAPER.lerp(ui.MINT,weight))
        if i<5 or i==10:
            var val: String=OPTIONS[i][n] if i<5 else ["关闭","开启"][n]
            var mid:=Vector2(r.end.x-115,c.y)
            ui.chevron(mid-Vector2(84,0),-1,ui.MINT)
            ui.chevron(mid+Vector2(84,0),1,ui.MINT)
            ui.label(mid+Vector2(0,6),val,16,ui.MINT,true,true)
        else:
            var x:=842.
            var amount:=float(n-20)/180. if i==9 else n*.01
            var end:=x+179.*amount
            ui.draw_line(Vector2(x,c.y),Vector2(x+179,c.y),Color("54746b"),3.)
            ui.draw_line(Vector2(x,c.y),Vector2(end,c.y),ui.MINT,3.)
            ui.draw_circle(Vector2(end,c.y),5.5,ui.PAPER,true,-1,true)
            var value: String="%d%%"%n
            if not draft.enabled or draft.music==0:
                if k=="music": value="静音"
                if k=="ambient": value="随音乐静音"
            ui.label(Vector2(1061,c.y+5),value,14,ui.MINT,true,true)
    for i in 3: ui.button(box(11+i),["应用设置","恢复默认","返回"][i],11+i)
    ui.label(Vector2(195,570),note if note!="" else "左右键调节  ·  回车确认  ·  Esc 放弃更改",14,ui.MINT)
    ui.label(Vector2(195,594),"窗口适配桌面大小，全屏按所选分辨率渲染场景。",13,Color("b4ccc3"))

