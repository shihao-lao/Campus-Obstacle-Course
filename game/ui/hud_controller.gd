extends RefCounted

const Places = preload("res://game/places.gd")
const SHORT = {"usb":"公共桌","console":"多媒体台","stage":"讲台","meal":"嘉会园","books":"图书馆",
    "seats":"阅览室","patrol":"教室后排",
    "record":"综测","club":"摄影社","track":"操场","market":"后街","exam":"5 号楼","gate":"跑圈",
    "bed":"宿舍","roommate":"张伟","pickup":"取餐柜","customer":"林同学","dorm_drop":"孙姨","sports_drop":"体育委员"}

static func update(app) -> void:
    var session=app.session
    var ui=app.ui
    var life=app.life
    var sim=app.sim
    var nav: String=app.nav
    var route=app.route
    var yaw: float=app.yaw
    var time: float=app.time
    var guiding: bool=app.guiding
    var mine=app.player()
    var loc := Places.plane(mine.position)
    var other := Vector2.INF
    for id in session.people:
        if id!=session.my_id: other = Places.plane(session.people[id].position)
    var l=session.lesson
    var c=sim.clock
    var stats: Dictionary=sim.stats.values
    var q=sim.quests
    ui.clock.text=c.stamp()
    ui.purse.text="第 %d 天   %s   %s      ¥ %d" % [c.day,c.weekday(),c.period(),stats.money]
    ui.area.text=Places.area(loc)
    ui.stamina.size.x=maxf(.1,151*mine.fatigue)
    ui.record_count.text="饱餐加成" if life.fed else "Shift 冲刺"
    ui.vital.text="精力 %d     心情 %d     饱腹 %d" % [stats.energy,stats.mood,stats.hunger]
    ui.status.text="单人   ·   学分 %d    课程 %d%%    综测 %d" % [stats.credits,stats.course,stats.score]
    if session.mode=="host":
        ui.status.text = "房主 A   ·   2/2   ·   同学 B 已加入" if session.people.size()==2 else "房主 A   ·   1/2   ·   Esc 查看房间地址"
    elif session.mode=="guest":
        ui.status.text = "同学 B   ·   已连接房主"
    var task: String=q.tracked
    var goal: Array=l.goal(session.my_id) if task=="lesson" else q.objective(task)
    var nav_key: String=nav if nav!="" else goal[0]
    var nav_pos:=Vector2.ZERO
    if life.active_gate>0:
        nav_key = "gate"
        nav_pos = Places.ROUTE[life.active_gate]
        ui.origin.text = "体测   /   第 %d 个标记" % life.active_gate
        ui.objective.text = "已经跑了 %.1f 秒" % life.lap_time
        ui.secondary.text = "共 10 个标记 · M 换目标可退出"
    elif nav!="":
        nav_pos = Places.POINTS[nav][0]
        ui.origin.text = "自选活动   /   导航中"
        ui.objective.text = "前往 " + Places.POINTS[nav][1]
        ui.secondary.text = "靠近后按 E   ·   M 可换目的地"
    elif nav_key!="":
        nav_pos=Places.POINTS[nav_key][0]
        var entry: Dictionary=q.catalog[task]
        var row: Dictionary=q.tasks[task]
        ui.origin.text="%s   /   %d · %d" % [entry.name,row.progress+1,entry.objectives.size()]
        ui.objective.text=goal[1]
        ui.secondary.text="Tab 查看任务   ·   M 查看地图"
        match task:
            "lesson":
                ui.secondary.text="课件 %s   ·   投影 %s   ·   讲台 %d/%d" % [
                    "已插" if l.drive==-1 else ("待取" if l.drive==0 else ("在手" if l.drive==session.my_id else "队友")),
                    "就绪" if l.hdmi else ("待连" if l.powered else "待开"),
                    l.participants_here(session.positions()),l.members.size()]
            "errand":
                ui.secondary.text="带回鸡腿饭   ·   张伟会还你餐费"
            "delivery":
                ui.secondary.text="#%s   %s   ·   %s" % [row.data.code,row.data.food,
                    ("剩余 %.1f 秒" % row.remaining) if row.progress>0 else "取餐后计时"]
    else:
        ui.origin.text="自由探索   /   第 %d 天" % c.day
        ui.objective.text="下课去哪儿？"
        ui.secondary.text="Tab 看手机   ·   J 班级群   ·   M 去逛逛"
        if c.minute<1020 and not sim.today.has("declined") and q.can_start("errand"):
            ui.objective.text="张伟想请你带份鸡腿饭"
        elif q.active("delivery"):
            ui.objective.text="你还有一单待配送"
        elif c.minute>=1140: ui.objective.text="后街夜市的灯亮了"
        elif not l.completed and c.minute<480: ui.objective.text="班群有一条早八通知"
    if q.active("delivery") and q.tasks.delivery.progress>0 and (task!="delivery" or nav!=""):
        ui.status.text="配送倒计时   %.1f 秒   ·   Tab 查看任务" % q.tasks.delivery.remaining
    app.nav_key=nav_key
    app.nav_pos=nav_pos
    if nav_key!="":
        route.find(loc,nav_pos)
        route.pin.visible = true
        route.pin.position = Places.xyz(nav_pos,2.19+.09*sin(time*3.6))
        ui.waypoint(nav_key,SHORT.get(nav_key,"目的地"),nav_pos,loc,yaw)
    else:
        route.clear()
        ui.marker.visible = false
    ui.mini.update_from(loc,yaw,other,nav_key,nav_pos,route.points)
    if ui.large_map:
        ui.large_map.update_from(loc,yaw,other,nav_key,nav_pos,route.points)
    var key: String = app.interactions.point()
    if key==nav_key and key!="":
        ui.marker.visible = false
    ui.nav_back.visible = nav_key!="" and life.active_gate<1 and key!=nav_key
    ui.nav_hint.text = "沿路线行走中   ·   松开 R 停下" if guiding else "按住 R 沿路线走"
    var prompt: String=app.interactions.hint(key)
    if prompt!="": prompt="E    "+prompt
    if key=="patrol" and session.people.size()==2: prompt+="    K   提醒同桌"
    if l.drive==session.my_id and l.members.size()==2 and other.distance_to(loc)<2.75:
        prompt+="    F    交给队友"
    ui.hint_at(prompt)
    app.world.update_props(l,life.active_gate)
