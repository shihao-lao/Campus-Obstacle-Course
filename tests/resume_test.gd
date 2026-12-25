extends SceneTree

# Run two separate processes against a disposable slot. No real player file is used.
func _initialize() -> void:
    call_deferred("exercise")

func exercise() -> void:
    var args:=OS.get_cmdline_user_args()
    if args.size()!=2 or not args[1].is_valid_identifier():
        quit(2)
        return
    var app=load("res://campus.tscn").instantiate()
    app.store.path="user://qa-restart-"+args[1]+".sav"
    root.add_child(app)
    if args[0]=="write":
        app.dispatch("solo")
        app.sim.ask_roommate(2)
        app.sim.accept_order()
        app.sim.pickup()
        app.sim.quests.tick(11.0)
        app.sim.npc.remember("wei","这回你可别忘了",4)
        app.sim.stats.apply({"money":36})
        app.session.clock.skip(265)
        app.sim.update_clock()
        app.session.perform("join")
        app.session.lesson.incident.restore({"index":0,"variant":2,"tried":1})
        app.sim.quests.begin("seats",{},false)
        app.sim.quests.track("delivery")
        # Test the same exit hook as closing the game window.
        print("SAVE closing process")
        quit()
        return
    app.dispatch("continue")
    if not app.session.active:
        push_error("Missing save")
        quit(1)
        return
    var day=app.sim
    var q=day.quests
    var ok: bool=day.stats.values.money==536 and day.clock.stamp()=="11:55" and day.npc.friends.wei==4
    ok=ok and q.active("errand") and q.active("delivery") and q.tracked=="delivery"
    ok=ok and day.items.has("parcel") and q.tasks.delivery.remaining>53 and q.tasks.delivery.remaining<=54
    ok=ok and app.session.lesson.members==[1] and app.nav_key=="customer"
    var incident=app.session.lesson.incident
    ok=ok and incident.index==0 and incident.variant==2
    ok=ok and incident.tried==1 and not incident.solved
    ok=ok and not q.active("seats") and q.can_start("seats") and not day.life.obtained.has("seats")
    ok=ok and day.deliver("customer") and not day.deliver("customer")
    app.dispatch("disconnect")
    for ext in ["",".bak",".tmp"]:
        if FileAccess.file_exists(app.store.path+ext): DirAccess.remove_absolute(app.store.path+ext)
    if ok: print("PASS restored after process exit")
    else: push_error("Cross-process save mismatch")
    quit(0 if ok else 1)
