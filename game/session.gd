extends Node

# A room has one local host and one remote guest. Only a host simulates bodies
# and mutates the lesson. The guest sends movement intent, never transforms.
const Lesson = preload("res://game/lesson.gd")
const Places = preload("res://game/places.gd")
const Student = preload("res://game/student.gd")
const PORT = 23816
const Clock = preload("res://game/core/time_manager.gd")
const PROTOCOL = 4
const SNAPSHOT_STEP = 1.0 / 30.0
const TIMEOUT = 9.0

signal entered
signal left(reason: String)
signal leaving
signal day_changed(slept: bool)
signal message(text: String)
signal lesson_changed
signal roster_changed
signal classroom_cue(knock: bool)

var lesson := Lesson.new()
var clock := Clock.new()
var sleep_votes := {}
var arrivals := {}
var people := {}
var mode := ""
var my_id := 1
var active := false
var paused := false
var actors_reset := false
var joining := false
var world
var wish := Vector2.ZERO
var run := false
var jump := false
var fed := false
var input_time := 0.0
var timeout := 0.0
var guest_intent := Vector2.ZERO
var guest_jump := false
var guest_run := false
var guest_fed := false
var latest := {}
var sync_elapsed := 0.0
var last_event := 0
var visual_age := 0.0
var peer_pending := 0
var pending_at := 0
var loopback_only := false

func _ready() -> void:
    multiplayer.connected_to_server.connect(_connected)
    multiplayer.connection_failed.connect(_failed)
    multiplayer.server_disconnected.connect(_disconnected)
    multiplayer.peer_disconnected.connect(_removed)
    multiplayer.peer_connected.connect(_arrived)

func spawn(id: int, slot: int) -> void:
    if people.has(id):
        return
    var p := Student.new()
    p.name = "Student_" + str(id)
    p.build(world, slot)
    p.position = Places.spawn(slot)
    p.tag.visible = id != my_id
    world.add_child(p)
    people[id] = p

func start(kind: String, address := "") -> void:
    if active or joining:
        return
    mode = kind
    my_id = 1
    lesson = Lesson.new()
    if mode!="guest": lesson.incident.roll()
    clock = Clock.new()
    reset_input()
    if mode != "solo":
        var peer := ENetMultiplayerPeer.new()
        var err: Error
        if mode == "host":
            if loopback_only:
                peer.set_bind_ip("127.0.0.1")
            err = peer.create_server(PORT, 1)
        else:
            if not address.is_valid_ip_address():
                left.emit("请输入房主的局域网 IP，例如 192.168.1.20")
                return
            err = peer.create_client(address, PORT)
        if err != OK:
            left.emit("连接失败 · 检查地址或端口占用 (%s)" % error_string(err))
            return
        multiplayer.multiplayer_peer = peer
        if mode == "guest":
            joining = true
            timeout = TIMEOUT
            return
    spawn(1,0)
    active = true
    entered.emit()

func reset_input() -> void:
    paused = false
    actors_reset = false
    wish = Vector2.ZERO
    run = false
    jump = false
    fed = false
    input_time = 0.0
    guest_intent = Vector2.ZERO
    guest_run = false
    guest_jump = false
    guest_fed = false
    last_event = 0
    sync_elapsed = 0.0
    visual_age = 0.0
    latest.clear()
    sleep_votes.clear()
    arrivals.clear()

func stop(reason := "") -> void:
    if active: leaving.emit()
    active = false
    joining = false
    peer_pending = 0
    mode = ""
    if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
        multiplayer.multiplayer_peer.close()
        multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
    for p in people.values():
        p.queue_free()
    people.clear()
    reset_input()
    left.emit(reason)

func _arrived(id: int) -> void:
    if mode == "host":
        peer_pending = id
        pending_at = Time.get_ticks_msec()

func _connected() -> void:
    if joining:
        my_id = multiplayer.get_unique_id()
        hello.rpc_id(1,PROTOCOL)

func _failed() -> void:
    if joining:
        stop.call_deferred("没能连接 · 请确认房主已开房且双方网络互通")

func _disconnected() -> void:
    if joining or mode == "guest":
        stop.call_deferred("房间已断开 · 请重新加入")

func _removed(id: int) -> void:
    if mode != "host":
        return
    if peer_pending == id:
        peer_pending = 0
    if people.has(id):
        people[id].queue_free()
        people.erase(id)
        sleep_votes.clear()
        arrivals.erase(id)
        var had_drive: bool = lesson.drive == id
        lesson.leave(id)
        guest_intent = Vector2.ZERO
        guest_jump = false
        guest_fed = false
        last_event = 0
        message.emit("队友离开 · U 盘已回到宿舍" if had_drive else "队友已离开，可继续单人游玩")
        _broadcast()
        roster_changed.emit()

@rpc("any_peer","call_remote","reliable")
func hello(v: int) -> void:
    var id := multiplayer.get_remote_sender_id()
    if mode != "host" or not active or id != peer_pending or people.size()!=1:
        return
    if v != PROTOCOL:
        multiplayer.multiplayer_peer.disconnect_peer(id)
        return
    peer_pending = 0
    spawn(id,1)
    welcome.rpc_id(id,lesson.snapshot(),people[1].position,clock.snapshot())
    roster_changed.emit()
    message.emit("同学 B 已加入校园")

@rpc("authority","call_remote","reliable")
func welcome(status: Dictionary, host_pos: Vector3, campus_clock: Dictionary) -> void:
    if mode != "guest" or not joining:
        return
    joining = false
    clock.restore(campus_clock)
    lesson.restore(status)
    spawn(1,0)
    people[1].position = host_pos
    spawn(my_id,1)
    active = true
    entered.emit()

func positions() -> Dictionary:
    var out := {}
    for id in people:
        out[id] = people[id].position
    return out

func perform(action: String) -> void:
    if not active:
        return
    if mode == "guest":
        request.rpc_id(1,action,lesson.round_id)
    else:
        _apply(my_id,action)

@rpc("any_peer","call_remote","reliable")
func request(action: String, round_id: int) -> void:
    var id := multiplayer.get_remote_sender_id()
    if mode != "host" or not people.has(id) or action.length()>18 or round_id!=lesson.round_id:
        return
    var now := Time.get_ticks_msec()
    if now-last_event < 35:
        return
    last_event = now
    _apply(id,action)

func _apply(id: int, action: String) -> void:
    if action in ["lookout","knock"]:
        classroom_message(id,action=="knock")
        return
    if action=="sleep":
        vote_sleep(id)
        return
    var was_done := lesson.completed
    var result := lesson.command(id,action,positions())
    if not was_done and lesson.completed:
        lesson.arrival = 0.0
        for member in lesson.members:
            lesson.arrival = maxf(lesson.arrival,arrivals.get(member,clock.minute))
    if action=="leave": arrivals.erase(id)
    var reset := id == 1 and action == "restart"
    if reset:
        arrivals.clear()
        sleep_votes.clear()
        for p in people.values():
            p.position = Places.spawn(p.slot)
            p.velocity = Vector3.ZERO
            p.fatigue = 1.0
            p.target_yaw = 0
        guest_intent = Vector2.ZERO
        guest_jump = false
    if result != "":
        message.emit(result if id == 1 else "队友 · " + result)
        if mode == "host" and people.size()>1:
            notify_guest.rpc(result if id!=1 else "队友 · " + result)
    _broadcast(reset)

# Short-lived cues never mutate lesson progress or a peer's personal scores.
func classroom_message(id: int,knock: bool) -> void:
    if people.size()!=2 or not people.has(id): return
    for actor in people.values():
        if not Places.near(actor.position,"patrol"): return
    if id==my_id:
        receive_cue.rpc(knock,lesson.round_id)
    else:
        classroom_cue.emit(knock)

@rpc("authority","call_remote","reliable")
func receive_cue(knock: bool,round_id: int) -> void:
    if active and mode=="guest" and round_id==lesson.round_id:
        classroom_cue.emit(knock)

func _broadcast(reset := false) -> void:
    actors_reset = reset
    if mode == "host" and people.size()>1:
        update_lesson.rpc(lesson.snapshot(),reset)
    lesson_changed.emit()

@rpc("authority","call_remote","reliable")
func notify_guest(text: String) -> void:
    message.emit(text)

@rpc("authority","call_remote","reliable")
func update_lesson(state: Dictionary,reset: bool) -> void:
    if active and mode=="guest":
        actors_reset = reset
        if reset:
            latest.clear()
            for p in people.values():
                p.position = Places.spawn(p.slot)
                p.velocity = Vector3.ZERO
        lesson.restore(state)
        lesson_changed.emit()

@rpc("any_peer","call_remote","unreliable_ordered",1)
func move_input(dir: Vector2, running: bool, wants_jump: bool, breakfast: bool, round_id: int) -> void:
    var id := multiplayer.get_remote_sender_id()
    if mode!="host" or not people.has(id) or round_id!=lesson.round_id or not dir.is_finite():
        return
    input_time = 0.33
    guest_intent = dir.limit_length()
    guest_run = running
    guest_jump = guest_jump or wants_jump
    guest_fed = breakfast

@rpc("authority","call_remote","unreliable_ordered",1)
func movement(data: Dictionary, elapsed: float, round_id: int, minute: float) -> void:
    if not active or mode!="guest" or round_id != lesson.round_id:
        return
    latest = data
    visual_age = 0.0
    if not lesson.completed:
        lesson.elapsed = elapsed
    clock.minute = minute

func _physics_process(dt: float) -> void:
    if joining:
        timeout -= dt
        if timeout<=0:
            stop("加入超时 · 确认 IP、网络和房间人数")
        return
    if not active or paused:
        return
    if peer_pending!=0 and Time.get_ticks_msec()-pending_at>6500:
        multiplayer.multiplayer_peer.disconnect_peer(peer_pending)
        peer_pending = 0
    sync_elapsed += dt
    var tick := sync_elapsed >= SNAPSHOT_STEP
    if tick:
        sync_elapsed = fmod(sync_elapsed, SNAPSHOT_STEP)
    if mode == "guest":
        if tick or jump:
            move_input.rpc_id(1,wish,run,jump,fed,lesson.round_id)
            jump = false
        visual_age = minf(.065,visual_age+dt)
        for id in latest:
            if not people.has(id):
                continue
            var actor = people[id]
            var row: Array = latest[id]
            var target: Vector3 = row[0] + row[1]*visual_age
            actor.position = target if actor.position.distance_to(target)>1.8 else actor.position.lerp(target,minf(1,dt*26))
            actor.velocity = row[1]
            actor.target_yaw = row[2]
            actor.fatigue = row[3]
            actor.speed = Vector2(actor.velocity.x,actor.velocity.z).length()
        return
    var day := clock.day
    clock.step(dt)
    if day!=clock.day:
        advance_morning(false)
    for member in lesson.members:
        if not arrivals.has(member) and people.has(member) and Places.in_stage(people[member].position):
            arrivals[member] = clock.minute
    for voter in sleep_votes.keys():
        if not people.has(voter) or not Places.near(people[voter].position,"bed"):
            sleep_votes.erase(voter)
    lesson.advance(dt)
    input_time -= dt
    if input_time < 0:
        guest_intent = Vector2.ZERO
        guest_jump = false
    var state := {}
    for id in people:
        var actor = people[id]
        if id == 1:
            actor.simulate(wish,run,jump,dt,fed)
        else:
            actor.simulate(guest_intent,guest_run,guest_jump,dt,guest_fed)
        if tick and people.size()>1:
            state[id] = [actor.position,actor.velocity,actor.target_yaw,actor.fatigue]
    guest_jump = false
    jump = false
    if not state.is_empty():
        movement.rpc(state,lesson.elapsed,lesson.round_id,clock.minute)

# Only the host can change the shared day. A vote expires on leaving the bedside.
func vote_sleep(id: int) -> void:
    if not people.has(id) or not Places.near(people[id].position,"bed"):
        return
    if sleep_votes.has(id):
        sleep_votes.erase(id)
        message.emit("已取消休息邀请")
        if people.size()>1: notify_guest.rpc("已取消休息邀请")
        return
    sleep_votes[id] = true
    for peer in people:
        if not sleep_votes.has(peer) or not Places.near(people[peer].position,"bed"):
            var line := "有同学想休息，到宿舍床边一起睡到明早。离开床边可取消。"
            message.emit(line)
            if people.size()>1: notify_guest.rpc(line)
            return
    advance_morning(true)

func advance_morning(slept: bool) -> void:
    if mode=="guest": return
    if slept: clock.sleep()
    lesson.restart()
    arrivals.clear()
    sleep_votes.clear()
    actors_reset = false
    if mode=="host" and people.size()>1:
        begin_day.rpc(clock.snapshot(),lesson.snapshot(),slept)
    day_changed.emit(slept)
    lesson_changed.emit()

@rpc("authority","call_remote","reliable")
func begin_day(new_time: Dictionary,status: Dictionary,slept: bool) -> void:
    if mode!="guest" or not active: return
    clock.restore(new_time)
    lesson.restore(status)
    actors_reset=false
    day_changed.emit(slept)
    lesson_changed.emit()

func _process(dt: float) -> void:
    if active:
        for id in people:
            var p = people[id]
            p.carrying = lesson.drive == id
            p.pose(dt,p.position.y>.21)
