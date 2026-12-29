extends "sports_interactions.gd"

func run() -> void:
    var measure := "measure" in OS.get_cmdline_user_args()
    if measure:
        root.unfocusable = true
        root.position = Vector2i(-5100,-4200)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("shots="):
            shots = arg.trim_prefix("shots=")
            root.unfocusable = true
            root.position = Vector2i(-5100,-4200)
            DirAccess.make_dir_recursive_absolute(shots)
    game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(game)
    current_scene = game
    player = game.player
    sports = player.actions.sports
    var court = player.actions.court
    var ball = court.main
    await frames(24)
    tap(KEY_B)
    check(not court.playing and not court.visible,"away")
    await arrive(2)
    check(court.available and court.actors.size()==5,"court")
    check(court.nets[0]!=null and court.nets[1]!=null,"two independent hoop nets")
    print("Center ",court.global_position," local ",court.location(5))
    tap(KEY_B)
    check(court.playing and player.model.motion.overlay!=null,"join")
    var aim: Vector3 = player.position-court.to_global(court.rim(1.))
    player.yaw = atan2(aim.x,aim.z)
    player.pitch = -.09
    tap(KEY_E)
    for i in 330:
        await physics_frame
        if ball.owner_id==court.PLAYER: break
    check(ball.owner_id==court.PLAYER,"request and catch")
    if measure:
        await measure_play()
        quit(int(failures>0))
        return
    var origin: Vector3 = player.position
    key(KEY_W,true)
    await frames(53)
    key(KEY_W,false)
    await frames(12)
    check(player.position.distance_to(origin)>2. and ball.position.distance_to(court.location(5))<1.5,"dribble")
    await photo("dribble")
    tap(KEY_Q)
    await frames(6)
    check(ball.state==ball.State.PASS and ball.receiver in [0,1],"pass")
    await frames(79)
    key(KEY_D,true)
    await frames(11)
    tap(KEY_E)
    await frames(26)
    key(KEY_D,false)
    await frames(84)
    check(ball.owner_id==court.PLAYER,"second catch")
    key(KEY_SPACE,true)
    await frames(48)
    for arm in court.arms[5]:
        var palm: Vector3 = arm.rig.global_transform*(arm.rig.get_bone_global_pose(arm.wrist)*Vector3(.016,-.087,-.017))
        check(palm.distance_to(ball.global_position)<.18,"hand contact")
    await photo("aim")
    check(court.charging and player.is_on_floor(),"charge without jumping")
    key(KEY_SPACE,false)
    await frames(32)
    await photo("shot")
    await frames(74)
    print("Score ",court.score," ball ",ball.position)
    check(court.score==3,"three point shot")
    check(court.net_age[1]<1.,"net follows the goal")
    await photo("score")
    await frames(20)
    check(court.score==3,"single count")
    ball.state = ball.State.LOOSE
    ball.owner_id = -1
    ball.position = court.location(5)+Vector3(.45,.2,0)
    ball.velocity = Vector3.ZERO
    tap(KEY_E)
    await frames(3)
    check(ball.owner_id==5,"pickup")
    tap(KEY_SPACE)
    await frames(120)
    check(court.score==3,"weak shot misses")
    ball.take(5)
    key(KEY_SPACE,true)
    await frames(12)
    game.on_focus(false)
    check(not court.charging,"cancel interrupted hold")
    game.on_focus(true)
    key(KEY_SPACE,false)
    tap(KEY_ESCAPE)
    check(not court.playing and player.model.motion.overlay==null and game.page==game.Page.WALK,"resume")
    tap(KEY_B)
    player.position = court.to_global(Vector3(8.2,.04,0))
    await frames(4)
    check(not court.playing and not is_finite(player.face_override),"boundary")
    ball.state = ball.State.FLIGHT
    ball.position = Vector3(.5,3.5,12.6)
    ball.velocity = Vector3(0,0,9)
    check(not ball.advance(.03) and ball.velocity.z<0.,"backboard")
    ball.position = Vector3(0,.2,0)
    ball.velocity = Vector3.DOWN*5.
    check(not ball.advance(.03) and ball.velocity.y>0.,"floor")
    ball.position = Vector3(0,2.9,-12.425)
    ball.velocity = Vector3.UP*5.
    ball.state = ball.State.FLIGHT
    ball.scored = false
    check(not ball.advance(.05),"no upward basket")
    ball.take(0)
    court.passes = 0
    court.decision = .2
    var saw_pass := false
    var saw_shot := false
    var saw_drill := false
    for i in 760:
        await physics_frame
        saw_pass = saw_pass or ball.state==ball.State.PASS
        saw_shot = saw_shot or ball.state==ball.State.FLIGHT
        saw_drill = saw_drill or court.practice.state==ball.State.FLIGHT
    check(saw_pass and saw_shot and saw_drill,"autonomous play and drill")
    print("PICKUP checks: ",checks," failed: ",failures)
    quit(int(failures>0))


# Run with a rendering device and no --fixed-fps or screenshot writes.
func measure_play() -> void:
    for i in 60: await RenderingServer.frame_post_draw
    var times := PackedFloat64Array()
    var start := Time.get_ticks_usec()
    var prev := start
    key(KEY_W,true)
    var phase := 0
    while prev-start<5000000:
        await RenderingServer.frame_post_draw
        var now := Time.get_ticks_usec()
        times.append((now-prev)*.001)
        prev = now
        var t := (now-start)*.000001
        if phase==0 and t>.92:
            key(KEY_W,false)
            key(KEY_SPACE,true)
            phase = 1
        elif phase==1 and t>1.72:
            key(KEY_SPACE,false)
            phase = 2
        elif phase==2 and t>3.6:
            tap(KEY_E)
            phase = 3
    times.sort()
    print("Active play ",root.size," n=",times.size()," fps=",times.size()*1e6/(prev-start),
        " p95 ms=",times[floori(times.size()*.95)]," max ms=",times[-1]," score=",player.actions.court.score)
