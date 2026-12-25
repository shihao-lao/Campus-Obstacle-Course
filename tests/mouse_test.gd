extends SceneTree

# Run in a real game window. Input events always use the same fictitious
# absolute edge coordinate. Only the unbounded physical deltas vary.
var campus
var failures := 0
var checks := 0
var elapsed := 0.0

func _initialize():
    call_deferred("exercise")

func _process(dt):
    elapsed+=dt
    if elapsed>14.0:
        quit(3)
    return false

func verify(ok: bool, label: String):
    checks+=1
    if not ok:
        failures+=1
        push_error("FAIL "+label)
    else:
        print("PASS ",label)

func frames(n: int):
    for i in n:
        await process_frame

func press(code: Key):
    var k = InputEventKey.new()
    k.keycode=code
    k.physical_keycode=code
    k.pressed=true
    root.push_input(k,true)
    k.pressed=false
    root.push_input(k,true)
    await frames(3)

func lock_check(label: String, lock: bool):
    var mode := Input.MOUSE_MODE_CAPTURED if lock else Input.MOUSE_MODE_VISIBLE
    print(label, " input=",Input.mouse_mode," display=",DisplayServer.mouse_get_mode()," focus=",root.has_focus())
    verify(Input.mouse_mode==mode and DisplayServer.mouse_get_mode()==mode,label)

func spin(direction: int):
    var total := 0.0
    var delta := Vector2(96*direction,0)
    for k in 150:
        var event = InputEventMouseMotion.new()
        event.screen_relative=delta
        event.position=Vector2(1279 if direction==1 else 0,360)
        var before: float=campus.yaw
        root.push_input(event,true)
        total+=wrapf(campus.yaw-before,-PI,PI)
        if k%30==29: await process_frame
    print("Turned %.2f degrees" % rad_to_deg(total))
    verify(abs(total+campus.sensitivity*direction*96*150)<.001,"continuous turn from identical edge coordinates")

func exercise():
    campus=load("res://campus.tscn").instantiate()
    campus.store.path=""
    root.add_child(campus)
    await frames(8)
    lock_check("main menu",false)
    await press(KEY_ENTER)
    if campus.ui.screen=="activity": await press(KEY_ENTER)
    await frames(10)
    lock_check("in game",true)
    await spin(1)
    await spin(-1)
    await press(KEY_M)
    lock_check("map",false)
    await press(KEY_M)
    lock_check("back from map",true)
    await press(KEY_ESCAPE)
    lock_check("pause",false)
    await press(KEY_ESCAPE)
    lock_check("back from pause",true)
    campus._focus(false)
    await frames(2)
    lock_check("focus lost",false)
    campus._focus(true)
    await frames(2)
    lock_check("focus restored",true)
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    await frames(3)
    lock_check("repair external release",true)
    await press(KEY_TAB)
    lock_check("phone release",false)
    await press(KEY_TAB)
    lock_check("back from phone",true)
    campus.runner.start(campus,"meal")
    await frames(4)
    lock_check("food selection",false)
    await press(KEY_E)
    lock_check("spatula captured",true)
    var y: float=campus.yaw
    var m:=InputEventMouseMotion.new()
    m.screen_relative=Vector2(120,0)
    campus.runner.active.intro=0
    root.push_input(m,true)
    verify(campus.yaw==y and campus.runner.active.input_push>0,"mouse steers spoon only")
    await press(KEY_ESCAPE)
    lock_check("challenge pause",false)
    await press(KEY_Q)
    lock_check("challenge exit",true)
    await spin(1)
    campus.runner.start(campus,"defense")
    await frames(3)
    lock_check("defense",false)
    await press(KEY_1)
    await press(KEY_ESCAPE)
    await press(KEY_Q)
    lock_check("defense exit",true)
    for key in ["patrol","seats"]:
        campus.runner.start(campus,key)
        await frames(3)
        lock_check(key+" instructions",false)
        await press(KEY_E)
        campus._focus(false)
        await frames(2)
        verify(campus.runner.active.paused,key+" pauses on focus loss")
        campus._focus(true)
        await press(KEY_E)
        lock_check(key+" resumed",false)
        await press(KEY_ESCAPE)
        await press(KEY_Q)
        lock_check(key+" exit",true)
        verify(campus.sim.quests.can_start(key) and not campus.life.obtained.has(key),
            key+" cancelled")
    await press(KEY_ESCAPE)
    campus.dispatch("disconnect")
    await frames(3)
    lock_check("leave",false)
    print("MOUSE ",checks," / failed: ",failures)
    quit(1 if failures>0 else 0)
