extends Node3D

const Rules = preload("semester_config.gd")
const Progress = preload("progress.gd")
const Errands = preload("errands.gd")
const Atlas = preload("res://scripts/world/campus_atlas.gd")
const Dialogue = preload("dialogue.gd")
const Config = preload("res://scripts/world/campus_config.gd")
var progress := Progress.new()
var errands := Errands.new()
var cast := preload("campus_cast.gd").new()
var rival := preload("rival.gd").new()
@onready var actions = get_parent()
@onready var player = actions.player
@onready var people = actions.people
@onready var hud = actions.hud
@onready var sound = $"../../Sound"
var subject := ""
var dialog := {}
var selected := 0
var question := 0
var correct := 0
var message := ""
var delivery := ""

func _ready() -> void:
    add_child(cast)
    add_child(rival)

func reset_session() -> void:
    close()
    rival.clear()
    cast.clear()
    progress = Progress.new()
    errands = Errands.new()

func tick(dt: float) -> void:
    if not cast.ready_for_play:
        cast.spawn()
        errands.populate(cast)
    if delivery!="": deliver()
    for id in errands.tick(dt):
        if subject==id: close()
        elif subject in ["journal","orders"]: show_dialog(subject)
        hud.announce("限时还书超时，回到委托人身边可以重试")
    for id in errands.tasks:
        cast.members[id].data.interactable = errands.tasks[id].status!=Errands.Status.DONE
    cast.members.kai.enabled = progress.step=="meet" or "meet" in progress.completed
    if progress.step=="pursuit": rival.chase(dt)
    cast.things.keyring.visible = progress.step=="find"
    cast.things.wallet.visible = errands.has_target("wallet")

func carrying() -> bool:
    return progress.job=="parcel" or errands.carrying()

func main_goal() -> Array:
    if progress.step=="end": return ["lin","学期通过  ·  "+progress.verdict]
    if progress.step=="pursuit" and rival.leg>=0 and cast.members.kai.riding:
        return ["kai","追到阿凯身边    %d / %d"%[rival.leg+1,Rules.CHASE.size()]]
    if progress.step=="duel" and not progress.can_race():
        return ["hoops","找阿泽投进 %d 球，或赢一场 3V3"%Rules.WIN_SHOTS]
    if progress.step=="work" and progress.job!="":
        var task: Dictionary = Rules.JOBS[progress.job]
        return [task.target,task.task]
    var row: Array = Rules.STORY[progress.completed.size()]
    return [row[1],row[2]]

func position_of(id: String) -> Vector3:
    if cast.members.has(id): return cast.members[id].actor.global_position
    if cast.things.has(id): return cast.things[id].global_position
    if id=="track": return actions.sports.students[1].global_position
    if id=="hoops": return actions.sports.students[0].global_position
    if id=="friend": return people.crowd[0].actor.global_position
    return Vector3.INF

func stop_for(id: String) -> int:
    if cast.members.has(id): return cast.members[id].data.stop
    if Rules.PROPS.has(id): return Rules.PROPS[id][1]
    if id=="track": return 6
    if id=="hoops": return 2
    if id=="friend": return people.crowd[0].data.stop
    return -1

func title_for(id: String) -> String:
    if cast.members.has(id): return cast.members[id].data.name
    if Rules.PROPS.has(id): return Rules.PROPS[id][0]
    return ""

func prompt(id: String) -> String:
    if id=="wallet": return "拾取蓝色卡包"
    if errands.has_target(id): return "向%s交付委托"%title_for(id)
    if errands.tasks.has(id):
        return ("接任务" if errands.tasks[id].status==Errands.Status.OPEN else "查看委托")+"  ·  "+title_for(id)
    if id=="board": return "参加期末考试" if progress.step=="exam" else "查看教学楼公告栏"
    if cast.things.has(id): return "拾取"+title_for(id)
    return "和%s交谈"%title_for(id)

func nearby_prop(radius: float) -> String:
    if not player.is_on_floor() or player.crouching: return ""
    var best := ""
    radius = minf(radius,Config.CHAT_RANGE)
    for id in cast.things:
        var prop: Node3D = cast.things[id]
        if not prop.visible: continue
        var d := prop.global_position.distance_to(player.global_position)
        if d<radius and people.ground.open_line(player.global_position+Vector3.UP,prop.global_position+Vector3.UP*.6):
            radius = d
            best = id
    return best

func is_open() -> bool:
    return subject!=""

func interact(id: String) -> void:
    if not actions.free_walk() or not cast.ready_for_play: return
    actions.voices.quiet()
    if cast.members.has(id):
        var person = cast.members[id]
        if not person.enabled or person.riding or not person.data.interactable: return
        people.begin(person)
    player.aim = false
    player.jump_queued = false
    player.remaining_jump = 0.
    player.load_time = 0.
    player.velocity = Vector3.ZERO
    actions.set_prompt("")
    actions.rides.candidate = null
    actions.rides.requested = false
    actions.requested = false
    var reward := errands.resolve(id,progress)
    show_dialog(id)
    if reward>0:
        dialog.reward = "委托完成    +%d 金币"%reward
        hud.announce(dialog.reward)

func show_dialog(id: String) -> void:
    subject = id
    selected = 0
    message = ""
    dialog = Dialogue.build(self,id)
    hud.queue_redraw()

func close() -> void:
    if not is_open(): return
    subject = ""
    delivery = ""
    dialog = {}
    people.close()
    actions.delay = .15
    actions.requested = false
    hud.queue_redraw()

func key(code: int) -> void:
    if code==KEY_ESCAPE or (subject=="journal" and code==KEY_J):
        close()
        return
    if delivery!="": return
    var count: int = dialog.choices.size()
    if code in [KEY_W,KEY_UP,KEY_S,KEY_DOWN]:
        selected = posmod(selected+(1 if code in [KEY_S,KEY_DOWN] else -1),count)
        sound.play("move")
        hud.queue_redraw()
        return
    if code>=KEY_1 and code<KEY_1+count: selected = code-KEY_1
    elif code not in [KEY_ENTER,KEY_KP_ENTER]: return
    var command: String = dialog.choices[selected][0]
    sound.play("back" if command=="leave" else "ok")
    execute(command)
    hud.queue_redraw()

func execute(command: String) -> void:
    var before := progress.credits
    var note := ""
    if command.begins_with("track/"):
        var giver := command.trim_prefix("track/")
        if giver in errands.active():
            errands.tracked = giver
            hud.announce(errands.description(giver))
        close()
        return
    match command:
        "orders":
            show_dialog("orders")
            return
        "race":
            if not progress.can_race(): return
            close()
            var start: Array = Atlas.STOPS[6]
            player.relocate(start[2],start[3],start[4])
            actions.sports.begin_duel()
            return
        "bike","electric":
            if progress.coins<progress.price(command):
                message = "金币不足，找学长接份兼职再来吧。"
                return
            delivery = command
            return
        "stop_timer":
            for id in errands.active():
                if errands.tasks[id].limit>0.: errands.cancel(id)
            note = "已放弃限时委托"
        "accept":
            if not errands.accept(subject): return
            note = "已接受委托    "+errands.description(subject)
        "abandon":
            errands.cancel(subject)
            note = "已放弃委托，可向原同学重新接取"
        "leave":
            close()
            return
        "ending":
            show_dialog("ending")
            return
        "meal","drink":
            var first := progress.step=="meal" and command=="meal"
            if not progress.buy(command,player.stamina):
                message = "金币不足。可以找学长打工，或完成同学的委托。"
                return
            note = "新生餐已领取，按 Q 喝赠饮" if first else ("饮料已装好，按 Q 喝" if command=="drink" else "吃过饭，耐力已恢复")
        "use":
            close()
            drink()
            return
        "parcel","books","kitchen":
            if not progress.start_job(command,player.stamina):
                message = "耐力不足，稍事休息再接这份工作。"
                return
            note = Rules.JOBS[command].task
        "finish_job":
            var pay: int = Rules.JOBS[progress.job].pay
            if not progress.finish_job(subject,player.stamina):
                message = "耐力不足，休息一下再交工。"
                return
            note = "工作完成    +%d 金币"%pay
        "access":
            if progress.coins<Rules.PRICES.access:
                message = "金币不足，也可以向同学免费问路。"
                return
            progress.coins -= Rules.PRICES.access
            progress.advance("clue")
            note = "门禁记录指向校史馆"
        "run","basketball":
            progress.sign_up(command)
            note = "运动会报名成功"
        "exam":
            question = 0
            correct = 0
            show_dialog("exam")
            return
        "answer0","answer1","answer2":
            if selected==Rules.EXAM[question][2]: correct += 1
            question += 1
            if question<Rules.EXAM.size():
                show_dialog("exam")
                return
            var passed := progress.grade(correct)
            note = "答对 %d / %d 题，"%[correct,question]+("考试通过！" if passed else "未通过，可重新答题")
        _:
            if not progress.advance(command): return
            if command=="register":
                show_dialog("ending")
                return
            if command=="meet": note = "已解锁自行车，按 J 调车"
            elif command=="keys": note = "物归原主    +%d 金币"%Rules.REWARDS.keys
            else: note = main_goal()[1]
    close()
    if progress.credits>before: note += "    +%d 学分"%(progress.credits-before)
    hud.announce(note)

func drink() -> void:
    if progress.drink(player.stamina): hud.announce("喝下饮料，恢复耐力")
    elif progress.drinks==0: hud.announce("没有饮料了，去风华园内街找张阿姨吧")
    else: hud.announce("耐力已满，饮料留着下次喝")

func deliver() -> void:
    var kind := delivery
    delivery = ""
    if not actions.rides.deliver(kind):
        message = "附近空间不足。请到开阔的平地上调车，未扣费。"
        hud.queue_redraw()
        return
    progress.coins -= progress.price(kind)
    if kind=="bike" and progress.bike_trial: progress.bike_trial = false
    elif not kind in progress.owned: progress.owned.append(kind)
    close()
    hud.announce("车辆已送到身边，面向车辆按 F 骑行")
