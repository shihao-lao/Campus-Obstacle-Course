extends "res://game/core/game_state.gd"

# Bridge the existing solo activities and the shared room lesson to personal progress.
const Life = preload("res://game/activities.gd")
const Places = preload("res://game/places.gd")
const SAVED = ["obtained","interval_a","interval_b","meal_chosen","fed","exam_best",
    "club_joined","photo_taken","best_time","saved_entries","active_gate","lap_time"]
var room
var life
var elapsed := 0.0
var dirty := false
var store
var loaded_nav := ""
var loaded_yaw := 0.0
var loaded_pitch := -.23

func _init(session,ui,storage) -> void:
    super(session.clock)
    room=session
    store=storage
    life=Life.new(ui)
    life.achievement.connect(activity)
    life.joined_club.connect(join_club)
    quests.changed.connect(mark_dirty)
    npc.spoken.connect(func(_who,_line):mark_dirty())

func mark_dirty() -> void:
    dirty=true

func local() -> bool:
    return room.active and room.mode=="solo" and room.people.has(room.my_id)

func save(nav: String,yaw: float,pitch: float) -> bool:
    if not local() or store.path=="": return true
    var data := snapshot()
    var p=room.people[room.my_id]
    data.position=p.position
    data.look=[yaw,pitch,p.target_yaw]
    data.fatigue=p.fatigue
    data.lesson=room.lesson.snapshot()
    data.arrivals=room.arrivals.duplicate()
    data.nav=nav
    data.campus={}
    for field in SAVED:
        data.campus[field]=life.get(field)
    elapsed=0
    dirty=false
    if store.write(data): return true
    message.emit("进度未保存，请检查磁盘空间或存档目录权限")
    return false

func load_slot() -> bool:
    if not local(): return false
    var data: Dictionary=store.read()
    if data.is_empty(): return false
    restore(data)
    room.lesson.restore(data.lesson)
    room.arrivals=data.get("arrivals",{}).duplicate()
    for field in SAVED:
        if field in data.campus: life.set(field,data.campus[field])
    var p=room.people[room.my_id]
    p.position=data.position
    if absf(p.position.x)>74 or absf(p.position.z)>56 or p.position.y<-.1 or p.position.y>3.2:
        p.position=Places.spawn(0)
    p.fatigue=clampf(data.get("fatigue",1.0),0,1)
    room.fed=life.fed
    var look: Array=data.get("look",[0.0,-.23,0.0])
    p.target_yaw=look[2]
    p.model.rotation.y=p.target_yaw
    loaded_yaw=look[0]
    loaded_pitch=look[1]
    if data.get("nav","") in Places.POINTS: loaded_nav=data.nav
    # Pending attempts reopen at the interaction point, with no charge or score.
    for id in ["meal","patrol","seats"]:
        if quests.active(id): quests.cancel(id)
    # Defense has no partial score and can be restarted from the lectern.
    return true

func tick(dt: float,exploring: bool) -> void:
    update_clock()
    if exploring:
        quests.tick(dt)
        elapsed+=dt
    if room.people.has(room.my_id):
        room.people[room.my_id].recovery=stats.recovery_scale()
        room.people[room.my_id].parcel.visible=items.has("parcel") or items.has("chicken")

func new_day(slept: bool) -> void:
    if slept:
        if quests.active("delivery"): abandon("delivery")
        if quests.active("errand"): abandon("errand")
        once("rest",{},"睡了个好觉","新的一天 · "+clock.weekday()+" 07:30")
        room.people[room.my_id].fatigue=1.0
    update_clock()
    room.fed=false
    life.fed=false
    if not quests.active("club"): life.club_joined=false
    if slept and quests.active("track"): quests.cancel("track")
    message.emit(npc.greeting("wei",clock.minute) if slept else "零点了 · 新的一天开始了。")
    mark_dirty()

func nap(minutes: int) -> void:
    if room.mode!="solo": return
    clock.skip(minutes)
    update_clock()
    var gain := 4 if minutes==5 else (19 if minutes<=45 else 38)
    var actual := stats.apply({"energy":gain,"mood":2})
    var detail := Stats.describe(actual)
    message.emit("醒了 · "+clock.stamp()+("   "+detail if detail!="" else "   精神饱满"))
    mark_dirty()

func sync_lesson() -> void:
    var l=room.lesson
    if room.my_id not in l.members:
        if quests.active("lesson"): quests.cancel("lesson")
        return
    if l.completed: return
    if not quests.active("lesson"):
        quests.begin("lesson")
    var task: Dictionary=quests.tasks.lesson
    var target: String=l.goal(room.my_id)[0]
    task.progress=0 if target=="usb" else (1 if target=="console" else 2)
    mark_dirty()

func activity(key: String) -> void:
    match key:
        "lesson":
            if not quests.active("lesson") and quests.can_start("lesson"):
                quests.begin("lesson",{},false)
            if quests.active("lesson"):
                quests.tasks.lesson.progress=2
                if today.has("lesson"):
                    quests.finish("lesson",quests.tasks.lesson.ticket)
                    message.emit("本轮练习已结束，今天的展示奖励已经领取。")
                    return
                today.lesson=true
                var punctual: bool=room.lesson.on_time()
                var line := "老师 · 来得挺早，准备得不错！" if punctual else "老师 · 下次提前一点，今天照常讲。"
                once("lesson",{"mood":3 if punctual else -3},"小组展示完成",line)
                npc.remember("teacher",line,2 if punctual else 1)
        "exam":
            var progress: int=life.exam_score*8+mini(6,maxi(0,stats.values.study-10))
            once("exam",{"course":progress,"mood":life.exam_score*2},"期末测验  ·  %d / 3" % life.exam_score)
        "club":
            if quests.active("club"): once("club")
        "track","record","books":
            once(key)
    mark_dirty()

func join_club() -> void:
    if not quests.active("club"): quests.begin("club")
    if quests.step("club"):
        npc.remember("club",npc.greeting("club",clock.minute),2)

func photo_saved() -> void:
    life.photo_taken=true
    if life.club_joined: life.award("club")
    if clock.minute>=1140: once("postcard")
    mark_dirty()

func data_for(key: String) -> Dictionary:
    var result := {"intervals":[life.interval_a,life.interval_b],"notes":life.obtained.has("books"),
        "observed":life.obtained.has("meal"),"social":stats.values.social,"mood":stats.values.mood}
    if key=="meal":
        var a: int=[24,35,42,55].pick_random()
        var b: int=[13,15,21,28].pick_random()
        if a*2==b*3: b+=1
        result={"money":stats.values.money,"greeting":npc.greeting("aunt",clock.minute),
            "packing":packing(),"intervals":[a,b],"window":"A" if room.people[room.my_id].position.x< -44 else "B"}
    return result

func complete_challenge(key: String,ticket: int,data: Dictionary) -> void:
    if key in ["patrol","seats"]:
        if ticket==0:
            message.emit("练习结束 · 今日奖励已领取")
        elif data.passed:
            if settle(key,ticket,data.extra,"",data.line):
                life.award(key)
        elif quests.active(key) and quests.tasks[key].ticket==ticket:
            quests.cancel(key,"未通过 · 按 E 可以再试")
    elif key=="meal":
        if serve_meal(ticket,data.food,data.ratio,data.grade,data.reply):
            life.interval_a=data.intervals[0]
            life.interval_b=data.intervals[1]
            life.meal_chosen=data.queue
            life.fed=true
            life.award("meal")
            room.fed=true
            room.people[room.my_id].fatigue=1.0
            today.fast=data.fast
        elif quests.active("meal") and quests.tasks.meal.ticket==ticket:
            quests.cancel("meal","余额不足，未扣款。")
    elif key=="defense":
        if ticket==0:
            message.emit("练习结束 · 本日答辩奖励已经领取")
        elif data.passed:
            if settle(key,ticket,data.extra,"答辩  ·  %s  %d 分" % [data.grade,data.score],data.teacher+" · "+data.line):
                life.award("stage")
                npc.remember("teacher",data.line,2)
        elif quests.active(key) and quests.tasks[key].ticket==ticket:
            quests.cancel(key,data.grade+" · 重新上台就可以再试")
            npc.remember("teacher",data.line)
    mark_dirty()
