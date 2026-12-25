extends RefCounted

# 单人和联机使用同一套规则。唯一的写入者是本机裁判或房主。
const Places = preload("res://game/places.gd")
const ON_DESK = 0
const INSERTED = -1
const ARRIVAL_SECONDS = 90.0
const HANDOFF_RANGE = 2.8

var members: Array = []
var drive := ON_DESK
var powered := false
var hdmi := false
var completed := false
var elapsed := 0.0
var round_id := 1
var arrival := -1.0
var incident := preload("res://game/morning_event.gd").new()

func snapshot() -> Dictionary:
    return {"members": members.duplicate(), "drive": drive, "powered": powered,
        "hdmi": hdmi, "completed": completed, "elapsed": elapsed, "round_id": round_id,
        "arrival":arrival,"incident":incident.snapshot()}

func restore(state: Dictionary) -> void:
    members = state.members
    drive = state.drive
    powered = state.powered
    hdmi = state.hdmi
    completed = state.completed
    elapsed = state.elapsed
    round_id = state.round_id
    arrival = state.get("arrival",-1.0)
    if state.has("incident") or not members.is_empty() or completed:
        incident.restore(state.get("incident",{}))
    else:
        incident.roll()

func advance(delta: float) -> void:
    if not members.is_empty() and not completed:
        elapsed += delta

func restart() -> void:
    members.clear()
    drive = ON_DESK
    powered = false
    hdmi = false
    elapsed = 0.0
    completed = false
    arrival = -1.0
    round_id += 1
    incident.roll()

func leave(id: int) -> void:
    if id not in members:
        return
    members.erase(id)
    if drive == id:
        drive = ON_DESK
    if members.is_empty() and not completed:
        restart()

func clock_text() -> String:
    var total := mini(1439, 470 + int(elapsed / ARRIVAL_SECONDS * 10.0))
    if elapsed > ARRIVAL_SECONDS:
        total = maxi(481, total)
    return "%02d:%02d" % [int(total / 60.0), total % 60]

func on_time() -> bool:
    return arrival <= 480.0 if arrival>=0 else elapsed <= ARRIVAL_SECONDS

func participants_here(locations: Dictionary) -> int:
    var count := 0
    for id in members:
        if locations.has(id) and Places.in_stage(locations[id]):
            count += 1
    return count

func can_present(locations: Dictionary) -> bool:
    return drive == INSERTED and powered and hdmi and not members.is_empty() \
        and participants_here(locations) == members.size()

func incident_here(point: String) -> bool:
    if not incident.pending() or completed: return false
    match point:
        "usb": return incident.blocks("take") and drive==ON_DESK
        "console": return incident.blocks("hdmi") and powered
        "stage": return incident.blocks("present") and drive==INSERTED and powered and hdmi
    return false

func command(actor: int, action: String, locations: Dictionary) -> String:
    if not locations.has(actor):
        return "当前不在校园内"
    if action == "restart":
        if actor != 1:
            return "请房主重新开始"
        restart()
        return "本轮已重置，可以重新报名"
    if completed:
        return "本次展示已完成"
    if action=="collect" and drive==ON_DESK and Places.near(locations[actor],"usb"):
        if actor not in members: members.append(actor)
        action="take"
    if action == "join":
        if actor not in members:
            members.append(actor)
        return "已报名 · 3 号教学楼 101"
    if actor not in members:
        return "先在活动通知里参加早八"
    var pos: Vector3 = locations[actor]
    if action in ["pick0","pick1","pick2"]:
        if not incident.pending(): return "事件已处理"
        var event: Dictionary=incident.EVENTS[incident.index]
        if not incident_here(event.point) or not Places.near(pos,event.point):
            return "请先到达事件地点并完成准备"
        if not incident.check_choice(int(action.right(1))):
            return "再看一眼线索，换个办法试试"
        action=event.verb
    elif incident.blocks(action):
        return incident.EVENTS[incident.index].prompt
    match action:
        "leave":
            leave(actor)
            return "已退出展示，可以继续逛校园"
        "take":
            if not Places.near(pos, "usb"):
                return "请靠近宿舍公共桌"
            if drive != ON_DESK:
                return "U 盘已被拿走"
            drive = actor
            return "拿到了 U 盘 · 前往 3 号楼 101"
        "pass":
            if drive != actor:
                return "你手里没有 U 盘"
            for id in members:
                if id != actor and locations.has(id) and pos.distance_to(locations[id]) <= HANDOFF_RANGE:
                    drive = id
                    return "已把 U 盘交给队友"
            return "请靠近同样参加展示的队友"
        "insert", "power", "hdmi", "vga":
            if not Places.near(pos, "console"):
                return "请靠近多媒体台"
            if action == "insert":
                if drive != actor:
                    return "请让拿着 U 盘的同学插盘"
                drive = INSERTED
                return "U 盘已接入"
            if action == "power":
                powered = true
                return "投影已开启 · 看看主机背面的接口"
            if not powered:
                return "先打开投影电源"
            hdmi = action == "hdmi"
            return "信号已接通" if hdmi else "VGA 没有信号 · 试试另一根线"
        "present":
            if not Places.near(pos, "stage"):
                return "请到讲台右侧开始展示"
            if drive != INSERTED:
                return "还没有插入 U 盘"
            if not (powered and hdmi):
                return "投影还没准备好"
            if not can_present(locations):
                return "请等参加展示的同学都到讲台"
            completed = true
            return "展示成功"
    return "没有这个操作"

func goal(id: int) -> Array:
    if completed or id not in members:
        return ["", ""]
    if drive == ON_DESK:
        if members.size() > 1 and id != members[0] and not (powered and hdmi):
            return ["console", "先去 3 号楼 101 调好投影"]
        return ["usb", "去公共桌搜索 U 盘" if incident_here("usb") else "在宿舍公共桌拿 U 盘"]
    if drive == id:
        return ["console", "去 3 号楼 101 插入 U 盘"]
    if not powered or not hdmi:
        if incident_here("console"): return ["console","到多媒体台排查投影黑屏"]
        return ["console", "在多媒体台开启投影并选信号源"]
    if drive != INSERTED:
        return ["stage", "到讲台等待队友插盘"]
    return ["stage", "到讲台回答临时提问" if incident_here("stage") else "到讲台右侧开始展示"]
