extends SceneTree

# End-to-end play from the normal launch. This test sends keyboard and mouse
# events only. The M, 4, Enter shortcut is the sole change of location.
var game
var actor
var actions
var distance := 0.
var checks := 0
var failures := 0
var ticks := 0

func _initialize() -> void:
    call_deferred("run")

func key(code: Key, down: bool) -> void:
    var e:=InputEventKey.new()
    e.physical_keycode=code
    e.keycode=code
    e.pressed=down
    Input.parse_input_event(e)
    Input.flush_buffered_events()

func tap(code: Key) -> void:
    key(code,true)
    key(code,false)

func wait_ticks(n: int) -> void:
    for _i in n:
        await physics_frame
        ticks+=1

func check(ok: bool, detail: String) -> bool:
    checks+=1
    if not ok:
        failures+=1
        print("FAIL ",detail," at ",actor.position," offered=",actions.prompt)
    return ok

func point() -> Vector2:
    return Vector2(actor.position.x,actor.position.z)

func look(at: Vector2) -> void:
    var delta:=at-point()
    var yaw:=atan2(-delta.x,-delta.y)
    var e:=InputEventMouseMotion.new()
    e.screen_relative=Vector2(-angle_difference(actor.yaw,yaw)/actor.look_sensitivity,0.)
    e.relative=e.screen_relative
    e.position=Vector2(640,360)
    root.push_input(e,true)

func walk(destination: Vector3) -> bool:
    var to:=Vector2(destination.x,destination.z)
    var last:=point()
    look(to)
    key(KEY_W,true)
    # The 19.9 m aisle takes over 720 ticks at 1.65 m/s. Allow acceleration
    # without relaxing the stall check, arrival tolerance or route.
    var travel_ticks := ceili(point().distance_to(to)*Engine.physics_ticks_per_second/actor.walk_speed)
    for i in maxi(680,travel_ticks+60):
        if point().distance_to(to)<.24: break
        if i%6==0: look(to)
        var prev:=point()
        await wait_ticks(1)
        distance+=point().distance_to(prev)
        if i%30==29:
            if last.distance_to(point())<.08: break
            last=point()
    key(KEY_W,false)
    await wait_ticks(21)
    return check(point().distance_to(to)<.34,"reach "+str(to))

func use(target: Node3D) -> bool:
    if not check(actions.focus==target and actions.prompt!="","correct prompt for "+str(target.name)): return false
    var info:String=actions.prompt
    tap(KEY_E)
    await wait_ticks(5)
    if not check(actions.step!=0,"start "+info):return false
    await wait_ticks(165)
    print("E ",info," at ",actor.position," picked=",actions.picked," step=",actions.step)
    return check(actions.step==0 and not is_finite(actor.face_override),"release movement")

func coffee() -> void:
    for i in [0,1,2]:
        var cup:Node3D=actions.cups[i]
        var spot:=cup.global_position
        var aisle:=spot+cup.global_basis.z*(5.0 if i==1 else 4.28)
        if not await walk(aisle):return
        if not await walk(spot+cup.global_basis.z*1.2):return
        if not await use(cup):return
        if not check(not cup.visible and actions.picked==i+1,"collected cup "+str(i)):return
        if not await walk(aisle):return

func library() -> void:
    tap(KEY_M)
    tap(KEY_4)
    tap(KEY_ENTER)
    await wait_ticks(30)
    if not check(point().distance_to(Vector2(79.,-146.5))<.4,"map shortcut"):return
    for target in [Vector3(81,0,-151),Vector3(91,0,-159),Vector3(96.3,0,-162.8),Vector3(105.4,0,-176),Vector3(114.28,0,-186.6)]:
        if not await walk(target):return
    if not check(absf(actor.position.y-4.62)<.18,"climb staircase"):return
    if not await walk(actions.doors[1].to_global(Vector3(0.,0.,2.24))):return
    for i in [0,1,2]:
        var door:Node3D=actions.doors[i]
        var grip_x:=1.42 if i==1 else 0.
        if not await walk(door.to_global(Vector3(grip_x,0.,2.52))):return
        if not await walk(door.to_global(Vector3(grip_x,0.,1.19))):return
        if not await use(door):return
        if i==1:
            if not check(door.closed>.999,"close central door"):return
            if not await walk(door.to_global(Vector3(0.,0.,2.1))):return
            if not await walk(door.to_global(Vector3(0.,0.,1.15))):return
            if not await use(door):return
        if not check(door.closed<.001,"open door "+str(i)):return
        if not await walk(door.to_global(Vector3(0.,0.,-2.32))):return
        if not await walk(door.to_global(Vector3(1.38,0.,-1.20))):return
        if not await use(door):return
        if not check(door.closed>.999,"close from inside"):return
        if not await walk(door.to_global(Vector3(0.,0.,-2.1))):return
        if not await walk(door.to_global(Vector3(0.,0.,-1.14))):return
        if not await use(door):return
        if not check(door.closed<.001,"open from inside"):return
        if not await walk(door.to_global(Vector3(0.,0.,2.52))):return
        print("Crossed both ways ",i+1)

func run() -> void:
    if DisplayServer.get_name()!="headless" or not "campus-qa" in OS.get_cmdline_user_args():
        quit(2)
        return
    game=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(game)
    current_scene=game
    actor=game.player
    actions=actor.actions
    game.arrive(0)
    await wait_ticks(40)
    await coffee()
    await library()
    print("HUBU ROUTE checks: %d failed: %d, ticks=%d movement=%.1fm"%[checks,failures,ticks,distance])
    quit(int(failures>0))
