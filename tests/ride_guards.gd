extends "ride_contacts.gd"

func fence(at: Vector3, size: Vector3) -> StaticBody3D:
    var solid := StaticBody3D.new()
    var collider := CollisionShape3D.new()
    collider.shape = BoxShape3D.new()
    collider.shape.size = size
    solid.add_child(collider)
    game.add_child(solid)
    solid.global_position=at+Vector3.UP*.99
    return solid

func run():
    await boot()
    bike=rides.fleet.filter(func(x):return x.extra and x.electric)[0]
    place(bike,lane,-PI*.5)
    await approach(lane+Vector3.BACK*1.26,-PI*.5)
    check(rides.candidate==bike,"standing alongside a bike")
    bike.rideable=false
    await frames(3)
    tap(KEY_F)
    await frames(4)
    check(not rides.current and not rides.candidate and game.hud.toast.contains("上锁"),"private bike explains the locked rack")
    bike.rideable=true
    await approach(lane+Vector3.BACK*1.4,PI)
    check(rides.candidate==null,"facing away")
    tap(KEY_F)
    await frames(3)
    check(not rides.current and game.hud.toast.contains("车把"),"explain approach when facing away")
    var cover:=fence(lane+Vector3.BACK*.75,Vector3(3.,2.,.045))
    await face_parked()
    check(rides.candidate==null,"occlusion")
    cover.queue_free()
    await frames(3)
    check(rides.candidate==bike,"approach freed")
    var a:=fence(lane+Vector3.BACK*.8,Vector3(3.,2.,.045))
    var b:=fence(lane-Vector3.BACK*.8,Vector3(3.,2.,.045))
    await frames(3)
    tap(KEY_F)
    await frames(4)
    check(not rides.current and not bike.box.disabled,"blocked boarding")
    a.queue_free()
    b.queue_free()
    await frames(52)
    tap(KEY_F)
    await frames(134)
    check(rides.current==bike and rides.phase==rides.Phase.RIDE,"retry")
    var sound=game.sound.ride
    check(sound.clips.size()==9,"sound bank")
    for clip in sound.clips.values():
        check(clip.data.size()>0 and clip.data.count(0)<clip.data.size(),"sample content")
    game.sound.silent=false
    key(KEY_W,true)
    await frames(24)
    check(sound.mode==&"motor" and sound.roll.playing,"motor")
    key(KEY_W,false)
    await frames(3)
    check(sound.mode==&"coast","coasting")
    key(KEY_SPACE,true)
    await frames(3)
    check(sound.mode==&"brake","brake")
    key(KEY_SPACE,false)
    await frames(80)
    var parked: Vector3=bike.at
    a=fence(parked+Vector3.BACK*.8,Vector3(3.,2.,.045))
    b=fence(parked-Vector3.BACK*.8,Vector3(3.,2.,.045))
    await frames(3)
    tap(KEY_F)
    await frames(12)
    check(rides.current==bike and rides.message_time>0. and not rides.exit_pending,"blocked dismount")
    a.queue_free()
    b.queue_free()
    await frames(6)
    tap(KEY_F)
    await frames(75)
    check(not rides.current and not sound.roll.playing and player.is_on_floor(),"retry release")
    print("GUARDS ",checks," failed=",failures)
    quit(int(failures>0))

func face_parked():
    player.target_yaw=0.
    await frames(30)
