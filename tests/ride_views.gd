extends "ride_contacts.gd"

var cine := Camera3D.new()

func views(label: String):
    print("POSE ",label," ",rides.phase," ",rides.speed," ",rides.age)
    await photo(label+"-chase")
    var axis:=Basis(Vector3.UP,bike.heading)
    var center: Vector3=player.position+Vector3.UP*.93
    if rides.phase>=rides.Phase.SEPARATE: center=center.lerp(bike.at+Vector3.UP*.4,.45)
    cine.make_current()
    for side in [true,false]:
        var d := axis.x*3.55 if side else -axis.z*3.7
        cine.global_position=center+d+Vector3.UP*.48
        cine.look_at(center)
        await photo(label+("-side" if side else "-front"))
    player.camera.make_current()

func run():
    if DisplayServer.get_name()=="headless":
        quit(2)
        return
    root.unfocusable=true
    root.position=Vector2i(-5100,-4200)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("shots="):
            shots=arg.trim_prefix("shots=")
            DirAccess.make_dir_recursive_absolute(shots)
    await boot()
    game.hud.help_time=0.
    game.add_child(cine)
    cine.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
    cine.fov=40.
    bike=rides.fleet.filter(func(x):return x.extra and not x.electric)[0]
    place(bike,lane,-PI*.5)
    await approach(lane+Vector3.BACK,0.)
    tap(KEY_F)
    await frames(55)
    await views("board")
    await frames(56)
    await views("support")
    key(KEY_W,true)
    await frames(69)
    await views("pedal")
    key(KEY_D,true)
    await frames(19)
    await views("turn")
    key(KEY_D,false)
    key(KEY_W,false)
    tap(KEY_F)
    await frames(11)
    await views("brake")
    for i in 88:
        if rides.phase==rides.Phase.DISMOUNT: break
        await physics_frame
    await frames(27)
    await views("exit")
    await frames(55)
    bike=rides.fleet.filter(func(x):return x.extra and x.electric)[0]
    await restart()
    wall=StaticBody3D.new()
    var shape:=CollisionShape3D.new()
    shape.shape=BoxShape3D.new()
    shape.shape.size=Vector3(.045,2.7,12.)
    wall.add_child(shape)
    game.add_child(wall)
    wall.position=lane+Vector3(5.,1.,0.)
    await hit(13.5)
    await frames(12)
    await views("separate")
    await frames(20)
    await views("fall")
    await frames(25)
    await views("down")
    await frames(59)
    await views("rise")
    await frames(64)
    check(not rides.current and player.is_on_floor(),"restored")
    print("VIEWS ",checks," failed=",failures)
    quit(int(failures>0))
