extends SceneTree

# Start two separate Godot processes, each with this script and -- host / -- guest.
# Only test fixtures can reposition the characters. The regular RPCs are used.
const Session = preload("res://game/session.gd")
const Kit = preload("res://game/kit.gd")
const Places = preload("res://game/places.gd")
var session := Session.new()
var role := "host"
var step := 0
var started := 0
var end_time := 0
var guest_id := 0
var next := 0
var done := false
var asked := false
var reminded := false

func _initialize() -> void:
    role = OS.get_cmdline_user_args()[0]
    call_deferred("setup")

func setup() -> void:
    var world = Kit.new()
    root.add_child(world)
    world.solid(Vector3(0,-1,0),Vector3(200,2,200))
    session.world = world
    session.loopback_only = true
    session.name = "TestSession"
    root.add_child(session)
    session.left.connect(stopped)
    session.message.connect(func(msg):print(role, " ", msg))
    session.classroom_cue.connect(cue)
    started = Time.get_ticks_msec()
    session.start(role,"127.0.0.1")
    end_time = started+19000

func cue(knock: bool) -> void:
    if role=="guest" and not knock:
        session.perform("knock")
    elif role=="host" and knock:
        reminded=true
        print("PASS host desk knock")

func stopped(reason: String) -> void:
    if not done:
        push_error("unexpected stop: " + reason)
        quit(2)

func finish() -> void:
    print("PASS ",role," step ",step)
    done = true
    session.stop()
    quit()

func advance() -> void:
    print(role," step ",step," ok")
    step += 1
    next = Time.get_ticks_msec()+140

func perform_step(action: String) -> void:
    var event=session.lesson.incident
    if event.blocks(action):
        var index: int=event.EVENTS[event.index].cases[event.variant][1]
        session.perform("pick"+str(index))
    else:
        session.perform(action)

func _process(_delta: float) -> bool:
    if end_time == 0 or done:
        return false
    var now := Time.get_ticks_msec()
    if now > end_time:
        push_error("timeout %s %d %s" % [role,step,session.lesson.snapshot()])
        quit(1)
    if now<next or not session.active:
        return false
    var l = session.lesson
    if role=="host":
        match step:
            0:
                if session.people.size()==2:
                    guest_id = session.people.keys()[1]
                    session.perform("join")
                    advance()
            1:
                if l.drive == guest_id and l.members.size()==2:
                    session.people[1].position = session.people[guest_id].position+Vector3(1,0,0)
                    advance()
            2:
                if l.drive == 1:
                    session.people[1].position = Vector3(-90.84,0,-117.80)
                    session.people[guest_id].position = Vector3(-90.00,0,-118.56)
                    session.perform("insert")
                    advance()
            3:
                if l.completed and not asked:
                    assert(l.hdmi and l.powered and l.drive==-1)
                    # Messages from outside the back row must be ignored.
                    session._apply(guest_id,"knock")
                    assert(not reminded)
                    for peer in session.people.values():
                        peer.position=Places.xyz(Places.POINTS.patrol[0])
                    asked=true
                    next=now+130
                elif asked and not reminded:
                    session.perform("lookout")
                    next=now+200
                elif reminded:
                    advance()
                    next += 500
            4:
                session.perform("restart")
                advance()
            5:
                if l.completed and l.members == [guest_id]:
                    advance()
                    next += 500
                elif l.drive==guest_id:
                    session.people[guest_id].position = Vector3(-90.08,0,-118.52)
            6:
                session.perform("restart")
                session.perform("join")
                advance()
            7:
                if l.drive == guest_id:
                    advance()
            8:
                if session.people.size()==1 and l.members == [1] and l.drive==0:
                    finish()
    else:
        match step:
            0:
                if 1 in l.members and session.clock.minute>450:
                    session.perform("join")
                    session.wish = Places.plane(Places.spawn(1)).direction_to(Places.POINTS.usb[0])
                    advance()
            1,7,13:
                if Places.near(session.people[session.my_id].position,"usb",-.48):
                    session.wish = Vector2.ZERO
                    perform_step("take")
                    advance()
            2:
                if l.drive == session.my_id and session.people[1].position.distance_to(session.people[session.my_id].position)<2:
                    session.perform("pass")
                    advance()
            3:
                if l.drive == -1:
                    session.perform("power")
                    advance()
            4,10:
                if l.powered:
                    perform_step("hdmi")
                    advance()
            5,11:
                if l.hdmi:
                    perform_step("present")
                    advance()
            6,12:
                if l.round_id == (2 if step==6 else 3):
                    assert(not l.completed and l.drive==0 and not l.powered)
                    session.perform("join")
                    session.wish = Places.plane(Places.spawn(1)).direction_to(Places.POINTS.usb[0])
                    advance()
            8:
                if l.drive==session.my_id and Places.near(session.people[session.my_id].position,"console"):
                    session.perform("insert")
                    advance()
            9:
                if l.drive==-1:
                    session.perform("power")
                    advance()
            14:
                if l.drive==session.my_id:
                    finish()
    return false
