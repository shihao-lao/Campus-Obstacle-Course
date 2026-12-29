extends "res://scripts/systems/guide_style.gd"

const Atlas = preload("res://scripts/world/campus_atlas.gd")
const SportsPanel = preload("res://scripts/systems/sports_panel.gd")
const SemesterPanel = preload("res://scripts/semester/semester_panel.gd")
enum Action { RESUME, MAP, QUALITY, SETTINGS, HOME, QUIT }
signal menu_action(action: int)
var player
var title := ""
var pause_focus:=MenuFocus.new()
var paused := false:
    set(value):
        paused=value
        if paused: pause_focus.reset(Action.size(),Action.RESUME)
var target := Vector2.INF
var destination := ""
var show_fps := false
var minimal := false
var help_time := 9.
var toast := ""
var toast_time := 0.
var timer := 0.
var hover := -1
var quality := 1

func announce(value: String) -> void:
    toast=value
    toast_time=2.65
    queue_redraw()

func point() -> Vector2:
    return Vector2(player.position.x,player.position.z)

func _process(delta: float) -> void:
    if not player or not is_visible_in_tree(): return
    if paused:
        if pause_focus.advance(maxi(0,hover),delta): queue_redraw()
        return
    toast_time=maxf(0.,toast_time-delta)
    help_time=maxf(0.,help_time-delta)
    timer-=delta
    if timer<=0:
        title=Atlas.location(point())
        timer=0.18
        if target.is_finite() and point().distance_to(target)<4.:
            announce("已到达  "+destination)
            target=Vector2.INF
        queue_redraw()
    if target.is_finite() or (player.actions and not minimal): queue_redraw()

func menu_box(i: int) -> Rect2:
    return Rect2(size/2.+Vector2(-160.,-100.+47.*i),Vector2(320,41))

func _gui_input(event: InputEvent) -> void:
    if not paused: return
    if event is InputEventMouseMotion or event is InputEventMouseButton:
        var next:=-1
        for i in Action.size():
            if menu_box(i).has_point(event.position):
                next=i
                break
        # Crossing the narrow gaps must not send focus back to Resume.
        if next<0 and menu_box(0).merge(menu_box(Action.size()-1)).has_point(event.position): return
        if hover!=next:
            hover=next
            queue_redraw()
        if next>=0 and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
            menu_action.emit(next)

func _draw() -> void:
    if not player: return
    if paused:
        draw_menu()
        return
    if player.actions and player.actions.court.league.active:
        player.actions.court.league.draw(self)
        return
    var term = player.actions.semester if player.actions else null
    if term and term.is_open():
        SemesterPanel.stats(self,term)
        SemesterPanel.dialogue(self,term)
        return
    if player.actions and player.actions.people.speaker:
        player.actions.people.draw()
        return
    if player.actions and player.actions.sports.active():
        SemesterPanel.stats(self,term)
        SportsPanel.draw(self,player.actions.sports)
        return
    if player.actions and player.actions.court.playing:
        SemesterPanel.stats(self,term)
        draw_court(player.actions.court)
        return
    if minimal: return
    if term and term.cast.ready_for_play:
        SemesterPanel.markers(self,term)
        SemesterPanel.stats(self,term)
        SemesterPanel.objectives(self,term)
    var rides = player.actions.rides if player.actions else null
    var riding: bool = rides!=null and rides.current!=null
    if player.actions and player.actions.court.available and not riding:
        draw_rect(Rect2(23,134,288,40),Color("080a0edc"))
        label(Vector2(37,160),"V   3V3 半场赛     B   自由练习",17,GOLD,true)
    var w := maxf(178.,bold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+83)
    panel(Rect2(23,22,w,60),Color("0b231fd9"),13,Color("ffffff21"))
    locator(Vector2(46,52),MINT)
    label(Vector2(66,43),"湖 北 大 学     /     武 昌",11,MINT,true)
    label(Vector2(65,68),title,19,Color.WHITE,true)
    var status := ""
    if riding and rides.phase in [rides.Phase.RIDE,rides.Phase.BRAKE,rides.Phase.STAGGER]: status = "%s    %.1f km/h"%[rides.current.spec.label,absf(rides.speed)*3.6]
    elif player.crouching: status = "蹲下"
    elif player.model.motion.emote==&"dance": status = "跳舞中    G 结束"
    if status!="":
        var width := bold.get_string_size(status,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+30.
        panel(Rect2(23,89,width,32),INK,9)
        label(Vector2(38,110),status,14,MINT,true)
    var x := 33.+w
    panel(Rect2(x,23,128,42),Color("0b231fd9"),12,Color("ffffff28"))
    panel(Rect2(x+10,32,28,24),PAPER,5)
    label(Vector2(x+24,49),"M",15,INK,true,true)
    label(Vector2(x+47,49),"校园地图",15,Color.WHITE,true)
    if show_fps:
        panel(Rect2(x,72,111,32),Color("11231dda"),8)
        label(Vector2(x+55,94),"%d FPS"%Engine.get_frames_per_second(),15,MINT,true,true)
    if target.is_finite():
        var offset := target-point()
        var direction := offset.rotated(player.yaw)
        var caption := "%s   %d m"%[destination,roundi(offset.length())]
        var width := bold.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+66
        var left := (size.x-width)*.5
        panel(Rect2(left,23,width,43),Color("0b231fee"),13)
        arrow(Vector2(left+23,45),direction,11.,GOLD)
        label(Vector2(left+45,51),caption,16,Color.WHITE,true)
    var prompt: String=player.actions.prompt if player.actions else ""
    var key := "E"
    if riding:
        prompt = rides.hint()
        key = "F" if rides.phase==rides.Phase.RIDE and rides.message_time<=0. else "·"
    elif rides and rides.candidate:
        if prompt.is_empty():
            key = "F"
            prompt = ("扶起并骑上" if absf(rides.candidate.roll)>.8 else "骑上")+rides.candidate.spec.label
        else:
            prompt += "      F  骑上"+rides.candidate.spec.label
    if not prompt.is_empty():
        var w_action:=bold.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+72.
        var p:=Vector2((size.x-w_action)*.5,size.y-(157. if help_time>0. and not riding else 91.))
        panel(Rect2(p,Vector2(w_action,48)),INK,13,Color("c0fbd657"))
        panel(Rect2(p+Vector2(10,9),Vector2(31,30)),MINT,7)
        label(p+Vector2(25,31),key,18,INK,true,true)
        label(p+Vector2(51,31),prompt,17,Color.WHITE,true)
    if toast_time>0.:
        var width := regular.get_string_size(toast,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+48.
        var top := size.y-(210. if help_time>0. and not riding else 144.)
        panel(Rect2((size.x-width)*0.5,top,width,42),Color("102e29e8"),12)
        label(Vector2(size.x/2.,top+27),toast,17,Color.WHITE,false,true)
    if help_time>0.0 and not riding:
        var text := "WASD  走路     按住 Shift  跑步     空格  跳跃     鼠标  转向     滚轮  缩放     Esc  菜单"
        var width := regular.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+44
        panel(Rect2((size.x-width)*.5,size.y-94,width,68),Color("091f1adb"),12)
        label(Vector2(size.x/2.,size.y-67),text,15,PAPER,false,true)
        label(Vector2(size.x/2.,size.y-42),"E  交互      F  骑车      Ctrl  蹲下      G  跳舞      T  交谈",14,MINT,true,true)

func draw_menu() -> void:
    var mid := size/2.
    draw_rect(Rect2(Vector2.ZERO,size),Color("041c1b88"))
    panel(Rect2(mid-Vector2(197,237),Vector2(394,474)),Color("0f2c27fb"),22,Color("ffffff33"))
    label(mid-Vector2(157,198),"湖 北 大 学      /      H U B U",13,MINT,true)
    label(mid-Vector2(159,154),"校园漫游",30,Color.WHITE,true)
    label(mid+Vector2(75,-155),"Kai  "+str(ProjectSettings.get_setting("application/config/version")),14,MINT,true)
    label(mid-Vector2(157,120),"M 地图    R 返回出生点    H 隐藏界面    F11 全屏",13,Color("cbdbd7"))
    var options := {
        Action.RESUME:"继续漫游    Esc",
        Action.MAP:"打开校园地图    M",
        Action.QUALITY:"画质    "+["流畅","标准","精细"][quality],
        Action.SETTINGS:"游戏设置",
        Action.HOME:"返回主菜单",
        Action.QUIT:"退出游戏"
    }
    for i: int in options:
        var area := menu_box(i)
        panel(area,pause_focus.tint(i,Color("1b433b"),MINT),10)
        label(area.get_center()+Vector2(0,6),options[i],16,Color.WHITE.lerp(INK,pause_focus.weights[i]),true,true)
    label(mid+Vector2(0,204),"E 交互   ·   按住 Shift 跑步   ·   空格跳跃   ·   F3 帧率",13,MINT,false,true)


func draw_court(court) -> void:
    var dark := Color("080a0ee3")
    var mid := size.x*.5
    var held: bool = court.main.owner_id==court.PLAYER
    draw_rect(Rect2(26,26,270,43),Color("104581"))
    label(Vector2(40,54),"三号场   /   自由练习",17,Color.WHITE,true)
    label(Vector2(250,55),"%d 分" % court.score,20,GOLD,true,true)
    draw_rect(Rect2(26,69,270,35),dark)
    var state := "持球   ·   自动运球" if held else "无球   ·   E 要球 / 捡球"
    if court.charging: state = court.trainee.shot.label+"   ·   看准时机松手"
    if court.main.receiver==court.PLAYER: state = "传球中   ·   靠近落点接球"
    label(Vector2(40,92),state,15,MINT,true)
    if court.feedback_time>0.:
        draw_rect(Rect2(26,105,270,38),dark)
        label(Vector2(40,131),court.feedback,18,GOLD,true)
    var controls := "WASD 移动     E 要球 / 捡球     B 或 Esc 离场"
    if held:
        controls = "WASD 运球    C 换手    Q 传球    面向篮筐按住空格，适时松手     B 或 Esc 离场"
    var w := bold.get_string_size(controls,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+38.
    draw_rect(Rect2(mid-w*.5,size.y-68,w,40),dark)
    label(Vector2(mid,size.y-42),controls,16,Color.WHITE,true,true)
    if court.charging:
        var span: float = court.League.Game.Shots.window(court.trainee,0.)
        court.League.Scoreboard.shot_meter(self,court.trainee,0.,span)
