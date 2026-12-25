extends SceneTree

# Exercise the actual scene through key events and on-screen buttons.
# Never move the character by writing a position or skip lesson commands.
const Places = preload("res://game/places.gd")
var campus
var ui
var room
var render := false
var frame_limit := 41000
var total := 0
var role := "solo"
var failed := false
var started := 0
var artifacts := ""

func _initialize() -> void:
    call_deferred("play")

func _process(_delta: float) -> bool:
    frame_limit -= 1
    if frame_limit<=0 or (started>0 and Time.get_ticks_msec()-started > 200000):
        push_error("Playthrough timeout")
        quit(2)
    return false

func check(ok: bool, what: String) -> bool:
    total += 1
    if not ok:
        failed = true
        push_error("FAIL " + what + " at screen " + ui.screen)
        quit(1)
    else:
        print("PASS ",role," / ",what)
    return ok

func frames(n: int) -> void:
    for i in n:
        await physics_frame
    await process_frame

func snap(label: String) -> void:
    if not render:
        return
    await process_frame
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    if image.save_png(artifacts.path_join(role+"_"+label+".png"))!=OK:
        push_error("Could not save test frame "+label)
        quit(3)

func key(code: Key, pressed: bool) -> void:
    var event := InputEventKey.new()
    event.keycode = code
    event.physical_keycode = code
    event.pressed = pressed
    Input.parse_input_event(event)

func tap(code: Key) -> void:
    key(code,true)
    await frames(2)
    key(code,false)
    await frames(2)

func click(action: String) -> void:
    var at: Vector2
    var found := false
    for b in ui.panel_controls:
        if b.get_meta("action")==action:
            at = b.get_global_rect().get_center()
            found = true
            break
    if not check(found,"button "+action):
        return
    await click_at(at)

func click_at(at: Vector2) -> void:
    var motion:=InputEventMouseMotion.new()
    motion.position=at
    motion.global_position=at
    root.push_input(motion,true)
    for pressed in [true,false]:
        var event := InputEventMouseButton.new()
        event.position = at
        event.global_position = at
        event.button_index = MOUSE_BUTTON_LEFT
        event.pressed = pressed
        root.push_input(event,true)
    await frames(4)

func until(predicate: Callable, label: String, seconds := 18) -> void:
    var deadline := Time.get_ticks_msec()+seconds*1000
    while not predicate.call() and Time.get_ticks_msec()<deadline:
        await physics_frame
    if not predicate.call():
        print("State ",room.lesson.snapshot()," positions ",room.positions())
    check(predicate.call(),label)
    await frames(5)

func lesson_action(point: String) -> void:
    var incident=room.lesson.incident
    var expected: bool=room.lesson.incident_here(point)
    await tap(KEY_E)
    if not expected: return
    if not check(ui.screen=="incident","event prompt at "+point): return
    var answer: int=incident.EVENTS[incident.index].cases[incident.variant][1]
    await snap("incident_"+point)
    await click("do:pick"+str((answer+1)%3))
    await until(func():return incident.tried!=0,"incorrect option eliminated")
    await tap(KEY_1+answer)
    await until(func():return incident.solved and ui.screen=="","event resolved")

func pair() -> void:
    room.loopback_only = true
    if role=="host":
        await click("host")
        await tap(KEY_J)
        await click("join_lesson")
    else:
        await click("join_form")
        check(ui.address.text=="127.0.0.1","local join form")
        await click("join")
        await until(func():return room.active and ui.screen=="","connected")
        await tap(KEY_J)
        await click("join_lesson")
    var lesson = room.lesson
    await until(func():return lesson.members.size()==2,"both enrolled")
    await snap("pair")
    if role=="host":
        await go("usb")
        await lesson_action("usb")
    await until(func():return lesson.drive==1,"host carrying USB")
    await go("console")
    if role=="guest":
        await tap(KEY_E)
        await until(func():return lesson.powered,"guest powered projector")
        await lesson_action("console")
        await until(func():return lesson.hdmi,"guest switched HDMI")
        await until(func():return lesson.drive==room.my_id,"guest received USB")
        await tap(KEY_E)
        await until(func():return lesson.drive==-1,"guest inserted USB")
        await go("stage")
    else:
        await until(func():return lesson.hdmi,"host saw HDMI change")
        await tap(KEY_F)
        await until(func():return lesson.drive!=1,"host passed USB")
    await until(func():return lesson.drive==-1,"both saw inserted USB")
    if role=="host":
        await go("stage")
        await until(func():return lesson.can_present(room.positions()),"both ready")
        await snap("together")
        await lesson_action("stage")
    await until(func():return lesson.completed and ui.screen=="","2-player finish")
    await snap("success")
    check(campus.life.obtained.has("lesson"),"two personal results")
    check(lesson.on_time() and lesson.arrival>=450,"host validates class arrival")
    if role=="guest":
        await tap(KEY_TAB)
        await click("phone:jobs")
        await click("order")
        check(campus.sim.quests.active("delivery"),"guest has own order")
    await visit("bed")
    check(campus.sim.quests.active("delivery")== (role=="guest"),"private errands stay private")
    await click("sleep")
    await until(func():return room.clock.day==2,"both agree to sleep")
    check(room.clock.stamp()=="07:30" and not lesson.completed and not campus.sim.quests.active("delivery"),"synchronized next morning")
    if role=="host":
        await frames(120)
        await tap(KEY_ESCAPE)
        await click("exit_confirm")
        await click("disconnect")
    else:
        await until(func():return not room.active and ui.screen=="menu","host disconnect returns to menu")
    print("DONE ",role," ",total," checks")
    quit(1 if failed else 0)

func go(dest: String) -> void:
    if not check(campus.nav_key==dest,"navigate to "+dest):
        return
    var actor = campus.player()
    key(KEY_R,true)
    key(KEY_SHIFT,true)
    var prev: Vector3 = actor.position
    for n in 2300:
        await physics_frame
        if Places.nearest(actor.position)==dest and Places.near(actor.position,dest,-.46):
            break
        if n % 90 == 89:
            if prev.distance_to(actor.position)<.3:
                print("STUCK ",actor.position, " path ",campus.route.points.slice(0,6))
                break
            prev = actor.position
        if n==232 and dest=="console":
            await snap("campus")
    key(KEY_SHIFT,false)
    key(KEY_R,false)
    await frames(17)
    print("Arrival ",dest," ",actor.position)
    check(Places.nearest(actor.position)==dest and ui.prompt_back.visible,"reachable "+dest)
    await snap("at_"+dest)

func visit(dest: String) -> void:
    if ui.screen!="map":
        await tap(KEY_M)
    await click("nav:"+dest)
    await go(dest)
    await tap(KEY_E)
    var screen := "challenge" if dest in ["meal","patrol","seats"] else dest
    check(ui.screen==("snap" if dest=="market" else screen),dest+" interaction")
    await snap(dest)

func lap() -> void:
    await click("act:track:start")
    var actor = campus.player()
    var life = campus.life
    key(KEY_W,true)
    key(KEY_SHIFT,true)
    var prev_gate := -1
    for t in 2600:
        var i: int = life.active_gate
        if i<1:
            break
        var dir: Vector2 = Places.ROUTE[i]-Places.plane(actor.position)
        var angle := wrapf(atan2(-dir.x,-dir.y)-campus.yaw,-PI,PI)
        var turn := InputEventMouseMotion.new()
        turn.screen_relative = Vector2(-angle/campus.sensitivity,0)
        if prev_gate!=i or t % 300==0:
            print("Tracking gate ",i," ", actor.position," ",campus.yaw," ",angle)
            prev_gate=i
        root.push_input(turn,true)
        await physics_frame
        if t==140:
            await snap("running")
    key(KEY_SHIFT,false)
    key(KEY_W,false)
    await frames(15)
    check(life.active_gate==-1 and life.best_time<45 and life.obtained.has("track"),"run all ten checkpoints")
    await snap("lap")
    await click("back")

func activities() -> void:
    var life = campus.life
    var money=campus.sim.stats.values.money
    await tap(KEY_TAB)
    await snap("phone")
    await click("phone:chat")
    await click("wei:2")
    await go("meal")
    await tap(KEY_E)
    check(campus.runner.active!=null and room.paused,"meal opened")
    await snap("meal")
    var mini=campus.runner.active
    var quick: String="A" if mini.intervals[0]*2<mini.intervals[1]*3 else "B"
    if mini.queue!=quick: await tap(KEY_Q)
    await tap(KEY_D)
    var cost: int=mini.cost()
    await tap(KEY_E)
    var pos: Vector3=campus.player().position
    var at: float=room.clock.minute
    key(KEY_W,true)
    await frames(130)
    await snap("spoon")
    key(KEY_W,false)
    await tap(KEY_ESCAPE)
    var frozen: float=mini.balance.time
    await frames(30)
    check(frozen==mini.balance.time and mini.paused,"spoon pause")
    await tap(KEY_E)
    for i in 60:
        if not campus.runner.active: break
        var angle: float=mini.balance.angle
        key(KEY_A,angle>.11)
        key(KEY_D,angle< -.11)
        await frames(9)
    key(KEY_A,false)
    key(KEY_D,false)
    await frames(5)
    check(ui.screen=="" and room.fed and life.obtained.has("meal") and campus.sim.today.fast,"canteen survey and balance")
    check(campus.sim.stats.values.money==money-cost and campus.sim.items.chicken,"one charge, including extra meal")
    print("challenge movement ",pos," => ",campus.player().position," elapsed campus minutes ",room.clock.minute-at)
    check(campus.player().position.distance_to(pos)<.1 and room.clock.minute-at<1,"no movement or campus clock while playing")
    var sample := [life.interval_a,life.interval_b]
    await tap(KEY_E)
    await tap(KEY_ESCAPE)
    await tap(KEY_Q)
    check(sample==[life.interval_a,life.interval_b] and campus.sim.stats.values.money==money-cost,"cancel preserves sample and money")
    await go("roommate")
    await tap(KEY_E)
    check(campus.sim.npc.friends.wei==5 and campus.sim.stats.values.money==money-cost+14,"roommate returned deposit and fee")
    await tap(KEY_E)
    await click("promise")
    check(campus.sim.npc.friends.wei==7,"follow-up unlocked")
    await visit("books")
    await click("act:books:2")
    check(life.library_step==0,"can retry notes")
    for n in 3:
        await click("act:books:"+str(n))
    check(life.obtained.has("books"),"reorder notes")
    await click("nav:stage")
    await go("stage")
    await tap(KEY_E)
    await snap("defense")
    await tap(KEY_1)
    await frames(16)
    await snap("question")
    await tap(KEY_2)
    await tap(KEY_1 if quick=="A" else KEY_2)
    await tap(KEY_1)
    await tap(KEY_1)
    await snap("grade")
    await tap(KEY_E)
    check(ui.screen=="" and life.obtained.has("stage"),"use survey in classroom")
    await visit("exam")
    for n in 3:
        await click("act:exam:"+str(n))
    check(life.exam_best==3,"answer exam")
    await click("back")
    check(campus.sim.stats.values.credits>=2,"course progress grants credits")
    await delivery()
    life=campus.life
    await visit("club")
    await click("act:club:road")
    check(life.club_joined,"join photography club")
    await click("nav:market")
    await go("market")
    await tap(KEY_E)
    if render:
        await click("photo:self")
        await frames(12)
        check(life.obtained.has("club") and FileAccess.file_exists(campus.photo_path),"save photo")
        var saved := Image.load_from_file(campus.photo_path)
        check(saved!=null and saved.get_size()==Vector2i(root.size),"load original PNG from disk")
        if saved!=null:
            var dest := artifacts.path_join("solo_photo.png")
            if DirAccess.copy_absolute(campus.photo_path,dest)==OK:
                DirAccess.remove_absolute(campus.photo_path)
    await click("back")
    await visit("track")
    await lap()
    await study_games()
    await visit("record")
    check(life.entries.size()==life.obtained.size() and "校园跑圈" in life.entries,"all earned entries selectable")
    await click("act:record:0")
    await click("act:record:save")
    check(ui.screen=="record","prevent incomplete selection")
    await click("act:record:"+str(life.entries.find("校园跑圈")))
    await click("act:record:save")
    check(ui.screen=="result" and life.obtained.size()==(10 if render else 9),"personal portfolio")
    await click("back")
    await tap(KEY_E)
    check(life.record_pick.size()==2 and "校园跑圈" in life.saved_entries,"remember portfolio")
    await tap(KEY_ESCAPE)
    await tap(KEY_M)
    await snap("all")
    await tap(KEY_M)
    await tap(KEY_ESCAPE)
    await click("restart_confirm")
    await click("restart")
    check(ui.screen=="" and not room.lesson.completed,"restart in dorm")
    await tap(KEY_J)
    await click("join_lesson")
    check(campus.nav_key=="usb","replay routes back to desk")
    await tap(KEY_J)
    await click("leave")
    check(ui.screen=="" and room.lesson.members.is_empty(),"withdraw and keep exploring")
    await visit("bed")
    var day: int=room.clock.day
    await click("sleep")
    check(room.clock.day==day+1 and campus.sim.stats.values.energy==100 and room.clock.stamp()=="07:30","sleep and wake")
    await snap("nextday")
    var cash: int=campus.sim.stats.values.money
    await tap(KEY_ESCAPE)
    await click("exit_confirm")
    await click("disconnect")
    check(not room.active and ui.screen=="menu","finish back at menu")
    await click("continue")
    check(room.clock.day==day+1 and campus.sim.stats.values.money==cash and campus.sim.npc.friends.wei==7 and campus.life.saved_entries.size()==2,"reload next day and progress")
    await tap(KEY_ESCAPE)
    campus.dispatch("disconnect")
    for ext in ["",".bak",".tmp"]:
        if FileAccess.file_exists(campus.store.path+ext): DirAccess.remove_absolute(campus.store.path+ext)

func study_games() -> void:
    await visit("patrol")
    await click_at(campus.runner.active.ACTION.get_center())
    await click_at(campus.runner.active.button_rect(1).get_center())
    var watch=campus.runner.active.lesson
    check(watch.action==1,"mouse selects phone")
    await tap(KEY_ESCAPE)
    var frozen: float=watch.elapsed
    await frames(15)
    check(watch.elapsed==frozen and room.paused,"pause watch")
    await tap(KEY_E)
    var snapped := false
    while not watch.done():
        if watch.calling():
            await tap(KEY_1)
        elif watch.warning() and watch.action!=0:
            await tap(KEY_1)
        elif watch.watching() and not snapped:
            await snap("patrol_watch")
            snapped=true
        elif (not watch.watching() and not watch.warning()
                and watch.action==0 and watch.diverted<6.0):
            await tap(KEY_4)
        await process_frame
    check(watch.passed() and watch.answered,"patrol goals and roll call")
    await snap("patrol_end")
    await tap(KEY_E)
    check(campus.life.obtained.has("patrol"),"patrol reward")
    await tap(KEY_E)
    check(campus.runner.active.practice,"second visit is practice")
    await tap(KEY_ESCAPE)
    await tap(KEY_Q)
    check(ui.screen=="" and not room.paused,"quit practice")
    await visit("seats")
    await tap(KEY_E)
    var race=campus.runner.active.race
    while not race.available(1) and race.elapsed<9: await process_frame
    await snap("seat_open")
    await click_at(campus.runner.active.seat_rect(1).get_center())
    check(race.seat==1,"take quiet seat")
    await snap("seat_study")
    while race.stage!=race.Stage.FINISH:
        if race.stage==race.Stage.SHELF:
            await snap("seat_book")
            await click_at(campus.runner.active.shelf_rect(race.book).get_center())
        elif absf(race.cursor()-race.center)<.08:
            await tap(KEY_SPACE)
        await process_frame
    check(race.passed(),"get book and finish notes")
    await snap("seat_end")
    await tap(KEY_E)
    check(campus.life.obtained.has("seats"),"seats reward")
    await tap(KEY_E)
    check(campus.runner.active.practice,"seats practice")
    await tap(KEY_BACKSPACE)
    check(ui.screen=="" and not room.paused,"exit before start")

func delivery() -> void:
    await tap(KEY_TAB)
    await click("phone:jobs")
    await snap("jobs")
    await click("order")
    var balance: int=campus.sim.stats.values.money
    await go("pickup")
    await tap(KEY_E)
    check(campus.sim.items.has("parcel"),"parcel collected")
    await tap(KEY_M)
    await snap("delivery")
    var remains: float=campus.sim.quests.tasks.delivery.remaining
    await frames(55)
    check(remains==campus.sim.quests.tasks.delivery.remaining,"map suspends personal timer")
    await tap(KEY_M)
    await tap(KEY_ESCAPE)
    await click("exit_confirm")
    await click("disconnect")
    await click("continue")
    check(campus.sim.items.has("parcel") and campus.sim.quests.tasks.delivery.remaining<=remains,"resume delivery")
    await go("customer")
    await tap(KEY_E)
    var paid: int=campus.sim.stats.values.money
    check(paid-balance in range(16,27) and not campus.sim.items.has("parcel"),"pay on time")
    await tap(KEY_E)
    check(campus.sim.stats.values.money==paid,"cannot claim the same delivery twice")

func play() -> void:
    started = Time.get_ticks_msec()
    render = DisplayServer.get_name()!="headless"
    artifacts = OS.get_environment("CAMPUS_CHECK_DIR")
    if artifacts.is_empty():
        artifacts=ProjectSettings.globalize_path("res://build")
    DirAccess.make_dir_recursive_absolute(artifacts)
    campus=load("res://campus.tscn").instantiate()
    campus.store.path="user://qa-day-%d-%d.sav" % [OS.get_process_id(),Time.get_ticks_usec()]
    root.add_child(campus)
    ui = campus.ui
    room = campus.session
    await frames(6)
    check(ui.screen=="menu","main menu")
    for kind in ["host","guest"]:
        if "--"+kind in OS.get_cmdline_user_args():
            role = kind
            await pair()
            return
    await snap("menu")
    await click("help")
    await click("study_help")
    await click("help")
    await click("about")
    check(ui.screen=="about","credits loaded")
    await snap("about")
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    check(ui.screen=="menu","help returns to menu")
    await click("join_form")
    if ui.address==null: return
    ui.address.text="wrong address"
    await click("join")
    check(ui.screen=="menu" and not room.active and not room.joining,"invalid address returns to menu")
    await click("solo")
    check(ui.screen=="" and campus.capture_requested,"immediate movement after entry")
    await tap(KEY_J)
    check(ui.screen=="activity","notification")
    await snap("activity")
    await tap(KEY_ENTER)
    check(room.lesson.members==[1] and ui.screen=="","enroll")
    await snap("spawn")
    await tap(KEY_SPACE)
    await frames(12)
    check(campus.player().position.y>.5,"space jumps")
    await frames(35)
    check(campus.player().position.y<.1,"feet back on ground")
    var origin: Vector3 = campus.player().position
    key(KEY_W,true)
    await frames(12)
    key(KEY_W,false)
    await frames(12)
    check(origin.z-campus.player().position.z>.48,"W moves student")
    await go("usb")
    check(Places.nearest(campus.player().position)=="usb","reach desk")
    await lesson_action("usb")
    check(room.lesson.drive==1 and not campus.world.device.visible,"E collects USB")
    await tap(KEY_ESCAPE)
    var paused_at: float = room.lesson.elapsed
    await frames(30)
    check(room.paused and is_equal_approx(paused_at,room.lesson.elapsed),"solo pause freezes clock")
    await click("back")
    await tap(KEY_M)
    check(ui.screen=="map","M opens campus map")
    await snap("map")
    await tap(KEY_M)
    await go("console")
    await tap(KEY_E)
    check(ui.screen=="" and room.lesson.drive==-1,"direct USB insertion")
    await tap(KEY_E)
    check(room.lesson.powered and not room.lesson.hdmi,"no signal with VGA")
    await snap("terminal")
    await lesson_action("console")
    check(room.lesson.hdmi and room.lesson.drive==-1,"projector and USB")
    await go("stage")
    await lesson_action("stage")
    check(room.lesson.completed and campus.life.obtained.has("lesson") and ui.screen=="","class presentation")
    await snap("success")
    print("Completed in ",room.lesson.elapsed," game seconds")
    if "--full" in OS.get_cmdline_user_args():
        await activities()
    await frames(10)
    print("DONE ",role," ",total," checks")
    quit(1 if failed else 0)
