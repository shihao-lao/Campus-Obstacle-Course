extends RefCounted

const Places = preload("res://game/places.gd")
const HINTS = {"meal":"找刘姨打饭","books":"整理调查笔记","exam":"参加三题小测","club":"摄影社招新",
    "patrol":"课堂躲巡视","seats":"图书馆抢座",
    "track":"开始校园跑","market":"在夜市拍照","record":"整理个人综测","bed":"上床休息",
    "roommate":"和张伟聊聊","pickup":"查看兼职订单","usb":"拿 U 盘，参加展示",
    "stage":"参加课堂答辩","console":"查看班群通知"}
const TERMINAL = {"insert":"插入 U 盘","power":"开启投影电源","hdmi":"连接 HDMI 信号","":"查看多媒体台"}
var app

func _init(game) -> void:
    app=game

func point() -> String:
    var p: Vector3=app.player().position
    var target: String=app.nav_key
    if target in ["stage","console"] and Places.near(p,target,-.38): return target
    return Places.nearest(p)

func terminal_action() -> String:
    var l=app.session.lesson
    if l.drive==app.session.my_id: return "insert"
    if not l.powered: return "power"
    if not l.hdmi: return "hdmi"
    return ""

func defending() -> bool:
    var s=app.session
    return app.nav=="stage" or s.lesson.completed or s.my_id not in s.lesson.members or app.sim.quests.tracked=="defense"

func event_at(key: String) -> bool:
    var s=app.session
    if not s.lesson.incident_here(key): return false
    if key=="usb": return true
    if s.my_id not in s.lesson.members: return false
    if key=="stage": return not defending()
    return terminal_action()=="hdmi"

func event_card() -> void:
    var l=app.session.lesson
    if not l.incident.pending() or l.completed or app.session.my_id not in l.members:
        app.resume()
        return
    var incident=l.incident
    var row: Dictionary=incident.EVENTS[incident.index]
    var options := []
    for i in row.options.size():
        if incident.selectable(i):
            options.append(["do:pick"+str(i),str(i+1)+"    "+row.options[i]])
    options.append(["back","稍后处理"])
    var clue: String=row.cases[incident.variant][0]
    var detail := "按数字键或点击选项，答错可以重试。"
    if app.session.mode!="solo": detail="按数字键或点击选项，队友也可以帮忙。"
    if incident.tried: detail="已排除错误选项，再试一次。"
    app.mouse(true)
    app.ui.card("incident","早八突发   /   "+Places.POINTS[row.point][1],row.name,clue,options,detail)

func hint(key: String) -> String:
    var s=app.session
    var l=s.lesson
    var q=app.sim.quests
    if event_at(key): return l.incident.EVENTS[l.incident.index].prompt
    if key in ["patrol","seats"] and not q.can_start(key):
        return HINTS[key]+"（今日已得分，继续练习）"
    if key=="usb":
        if l.drive!=0 or l.completed: return "查看早八进度"
        if s.my_id in l.members: return "拿起小组 U 盘"
    if key=="console" and not l.completed and s.my_id in l.members:
        return TERMINAL[terminal_action()]
    if key=="stage":
        if not defending(): return "上台展示"
        if not q.can_start("defense"): return "练习答辩（今日已得分）"
    if key=="roommate" and app.sim.items.has("chicken"): return "把鸡腿饭交给张伟"
    if key=="pickup" and q.active("delivery") and q.tasks.delivery.progress==0:
        return "取餐   #"+q.tasks.delivery.data.code
    if key in ["customer","dorm_drop","sports_drop"]:
        if q.active("delivery") and q.tasks.delivery.data.destination==key and app.sim.items.has("parcel"):
            return "送餐给"+q.tasks.delivery.data.person
        return "打个招呼"
    if key=="track" and app.life.active_gate>0: return ""
    return HINTS.get(key,"")

func interact() -> void:
    var key := point()
    var s=app.session
    var sim=app.sim
    var q=sim.quests
    var l=s.lesson
    var ui=app.ui
    if key=="":
        ui.toast("靠近人物或活动点后按 E，按 M 查看校园地图")
        return
    if app.life.active_gate>0:
        ui.toast("沿着跑道经过所有标记 · 按 M 可退出跑圈")
        return
    if event_at(key):
        app.nav=""
        if s.my_id not in l.members:
            s.perform("join")
            if s.my_id not in l.members:
                ui.toast("已请求报名，加入后再按 E 搜索")
                return
        q.track("lesson")
        event_card()
        return
    match key:
        "usb":
            if l.drive==0 and not l.completed:
                app.nav=""
                s.perform("collect")
                if q.active("lesson"): q.track("lesson")
            else: app.activity_card()
        "console":
            if l.completed or s.my_id not in l.members: app.activity_card()
            elif terminal_action()!="":
                app.nav=""
                q.track("lesson")
                s.perform(terminal_action())
            else: app.terminal()
        "stage":
            if defending(): app.runner.start(app,"defense")
            else: s.perform("present")
        "meal": app.runner.start(app,"meal")
        "patrol","seats": app.runner.start(app,key)
        "bed": bed()
        "roommate":
            app.nav=""
            if not sim.give_meal(): roommate()
        "pickup":
            if q.active("delivery") and q.tasks.delivery.progress==0:
                if sim.pickup(): app.nav=""
            else: app.phone.open(app,"jobs")
        "customer","dorm_drop","sports_drop":
            if sim.deliver(key): app.nav=""
            else:
                ui.toast({"customer":"林同学 · 赶论文赶到忘了午饭。","sports_drop":"体育委员 · 跑完别忘了拉伸！",
                    "dorm_drop":"孙姨 · 出去记得带钥匙啊。"}[key])
        "market":
            app.mouse(true)
            ui.card("snap","后街夜市   /   校园相册","拍下这一刻？",
                "选择相机角度，照片会保存在本机游戏相册。\n摄影社成员可以完成采风，晚七点后有额外奖励。",
                [["photo:self","拍一张人物合影",1],["photo:view","拍当前视角"],["back","先不拍"]])
        _:
            app.mouse(true)
            app.life.open(key)
    app.refresh()

func roommate() -> void:
    var sim=app.sim
    var q=sim.quests
    var npc=sim.npc
    var opts := []
    if q.active("errand"): opts.append(["follow:errand","去食堂打饭",1])
    elif q.can_start("errand"): opts.append(["phone:chat","聊聊帮忙带饭的事",1])
    elif q.can_start("thanks"): opts.append(["promise","约好明天叫我起床",1])
    opts.append(["activity","问问今天的早八"])
    opts.append(["back","待会儿见"])
    app.mouse(true)
    app.ui.card("roommate","室友    /    好感度 %d" % npc.friends.wei,"张伟",
        npc.greeting("wei",sim.clock.minute)+"\n"+npc.current("wei",sim.clock.minute)[2],opts)

func bed() -> void:
    var sim=app.sim
    var c=sim.clock
    var solo: bool=app.session.mode=="solo"
    var opts := []
    if solo:
        if c.minute<475: opts.append(["nap:5","再睡五分钟"])
        if c.minute<1395: opts.append(["nap:45","小睡 45 分钟   ·   恢复精力"])
        if c.minute<1080: opts.append(["nap:evening","休息到傍晚 18:00"])
    opts.append(["sleep","睡到明早 07:30" if solo else "一起睡到明早  ·  再次选择取消邀请",1])
    opts.append(["back","起床，出门走走"])
    var msg := "睡到明早会更新课表和每日任务，精力恢复到满。"
    if not solo: msg="同学都在床边同意后才会跳到明早，离开床边取消邀请。"
    if sim.quests.active("delivery") or sim.quests.active("errand"):
        msg+="\n睡到明早会取消未送的餐，退还垫付的餐费。"
    app.mouse(true)
    app.ui.card("bed","宿舍 7 栋   /   "+c.stamp(),"今天睡多久？",msg,opts)

func drop(id: String) -> void:
    if id=="lesson": app.session.perform("leave")
    elif id=="club": app.life.club_joined=false
    elif id=="track": app.life.active_gate=-1
    app.sim.abandon(id)
    app.nav=""

func command(code: String) -> bool:
    var part:=code.split(":")
    var sim=app.sim
    var q=sim.quests
    match part[0]:
        "phone": app.phone.open(app,part[1]); return true
        "activity": app.activity_card(); return true
        "order":
            if sim.accept_order(): app.nav=""
        "follow":
            app.nav=""
            q.track(part[1])
        "drop":
            drop(part[1])
        "wei":
            sim.ask_roommate(int(part[1]))
            if int(part[1])>=0: app.nav=""
        "promise":
            if sim.once("thanks",{},"约好明早见","张伟 · 明天七点半，别赖床啊！"):
                sim.npc.remember("wei","明天七点半见！",2)
        "nap":
            var minutes := ceili(1080-sim.clock.minute) if part[1]=="evening" else int(part[1])
            app.nav=""
            sim.nap(minutes)
        "sleep":
            app.session.perform("sleep")
        _: return false
    if app.life.active_gate>0 and part[0] in ["order","follow","wei"] and q.tracked!="track":
        drop("track")
    app.resume()
    return true
