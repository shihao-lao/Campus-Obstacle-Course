extends SceneTree

# Walk the interaction loop in the shipped scene. The optional rendering
# path uses the same physics frames and player as the display-free checks.
var game
var p
var act
var output := ""
var failures := 0
var checks := 0
var cine := Camera3D.new()
var peak_step := 0.
var last_position: Vector3

func _initialize():
    call_deferred("run")

func check(ok: bool, label: String):
    checks+=1
    if not ok:
        failures+=1
        printerr("FAIL ",label)

func key(code: Key, pressed: bool):
    var event := InputEventKey.new()
    event.keycode=code
    event.physical_keycode=code
    event.pressed=pressed
    Input.parse_input_event(event)
    Input.flush_buffered_events()

func tap(code: Key):
    key(code,true)
    key(code,false)

func frames(n: int):
    for j in n:
        await physics_frame

func photo(label: String):
    if output=="": return
    await RenderingServer.frame_post_draw
    var img := root.get_texture().get_image()
    check(img.save_png(output+"/"+label+".png")==OK,"capture "+label)

func arrive(point: Vector3, normal: Vector3, away:=false):
    p.camera.current=true
    p.relocate(point,atan2(normal.x,normal.z)+(PI if away else 0.),-.095)
    await frames(28)
    last_position=p.global_position

func tracking_view(focus: Vector3, normal: Vector3, door: bool):
    if output=="":return
    var center:=focus+normal*.28
    var right:=Vector3.UP.cross(normal)
    cine.fov=42.
    cine.position=center-right*(3.08 if door else 2.45)+normal*(2.11 if door else 1.28)+Vector3.UP*.56
    cine.look_at(center)
    cine.current=true

func track_motion(door: bool):
    var seen:=false
    var captured:=false
    var states: Array[StringName]=[]
    for j in 170:
        await physics_frame
        if not p.model.motion.state in states: states.append(p.model.motion.state)
        var k: Vector3=p.global_position
        peak_step=maxf(peak_step,Vector2(k.x-last_position.x,k.z-last_position.z).length())
        last_position=k
        if act.step==2:
            seen=true
            if not captured and act.elapsed>=(.415 if door else .271):
                captured=true
                var grip: Vector3=act.rig.global_transform*(act.rig.get_bone_global_pose(act.wrist)*Vector3(.016,-.087,-.017))
                print("Grip ", "door" if door else "cup"," distance=",grip.distance_to(act.anchor)," delta=",act.rig.global_basis.inverse()*(act.anchor-grip)," facing=",p.model.rotation.y)
                check(grip.distance_to(act.anchor)<.05,"hand reaches target")
                await photo("reach" if door else "pickup")
        if act.step==0 and j>3: break
    print("Actions ",states," peak horizontal step=",peak_step," final=",p.global_position)
    check(seen and captured and act.step==0 and (&"reach" if door else &"collect") in states,"action end and animation")
    check(peak_step<.051,"no instant movement in approach")
    check(not is_finite(p.face_override) and not p.frozen,"release movement lock")
    await frames(22)

func run():
    if not "campus-qa" in OS.get_cmdline_user_args():
        quit(2)
        return
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("shots="): output=arg.trim_prefix("shots=")
    if output!="":
        root.unfocusable=true
        root.position=Vector2i(-5100,-4200)
        DirAccess.make_dir_recursive_absolute(output)
    game=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(game)
    current_scene=game
    p=game.player
    act=p.actions
    game.add_child(cine)
    cine.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
    game.hud.help_time=0.
    await frames(36)
    check(act!=null and act.doors.size()==3 and act.cups.size()==3,"interaction scene")
    if not act:
        quit(1)
        return
    check(act.prompt=="" and act.focus==null,"no distant selection")
    var cup: Node3D=act.cups[0]
    var n:=cup.global_basis.z
    var start:=cup.global_position+n*1.12
    start.y=.19
    await arrive(start,n,true)
    check(act.prompt=="","no selection behind player")
    await arrive(start,n)
    print("At table ",cup.global_position," standing ",p.position," offer=",act.prompt)
    check(act.focus==cup and act.prompt!="","cup prompt")
    await photo("coffee")
    tracking_view(cup.global_position+Vector3.UP*.115,n,false)
    tap(KEY_E)
    await frames(4)
    tap(KEY_M)
    var clock: float=act.elapsed
    await frames(15)
    check(is_equal_approx(clock,act.elapsed) and p.frozen,"map suspends pickup")
    tap(KEY_M)
    last_position=p.global_position
    await track_motion(false)
    check(act.picked==1 and not cup.visible and act.focus!=cup,"one item collected")
    tap(KEY_E)
    await frames(15)
    check(act.picked==1,"cannot repeat")
    for door in act.doors:
        print("Entrance ",door.global_position," source=",door.original_triangles," moving=",door.moving_triangles," closed=",door.closed)
        check(door.moving_triangles>0 and door.moving_triangles<door.original_triangles,"original door panels isolated")
    var d=act.doors[0]
    n=d.global_basis.z
    start=d.to_global(Vector3(0.,.09,1.28))
    await arrive(start,n)
    key(KEY_W,true)
    await frames(31)
    key(KEY_W,false)
    await frames(19)
    var at: Vector3=d.to_local(p.position)
    print("Against closed panel ",at)
    check(at.z>.225 and at.z<.52,"closed entrance collision")
    await arrive(start,n)
    print("Door ",d.global_position," player ",p.position," offer=",act.prompt)
    check(act.focus==d and act.prompt.contains("打开"),"door prompt")
    await photo("door")
    tracking_view(d.global_position+Vector3.UP*1.20,n,true)
    tap(KEY_E)
    await track_motion(true)
    check(d.closed<.001 and d.goal==0.,"opened fully")
    await photo("open")
    p.camera.current=true
    key(KEY_W,true)
    # Allow the walk from the handle to 0.8 m inside at the current walk speed.
    var crossing: float = d.to_local(p.position).z+.8
    await frames(ceili(crossing*Engine.physics_ticks_per_second/p.walk_speed)+6)
    key(KEY_W,false)
    await frames(17)
    at=d.to_local(p.position)
    print("Through open panel ",at)
    check(at.z<-.62,"walk into entrance")
    await arrive(d.to_global(Vector3(0.,.065,.08)),n)
    check(not d.toggle(p.position) and d.goal==0.,"closing blocked across track")
    await arrive(d.to_global(Vector3(-1.38,.065,1.)),n)
    check(act.focus==d and act.prompt.contains("关闭"),"close prompt")
    tap(KEY_E)
    await frames(144)
    check(d.closed>.999 and d.goal==1. and act.step==0,"close by E")
    await arrive(start,n)
    tap(KEY_E)
    await frames(6)
    tap(KEY_R)
    await frames(22)
    check(act.focus==null and act.step==0 and not is_finite(p.face_override) and d.closed>.999,"relocate cancels before contact")
    print("HUBU ACTIONS checks: ",checks," failed: ",failures)
    quit(int(failures>0))
