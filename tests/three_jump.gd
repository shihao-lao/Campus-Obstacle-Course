extends "sports_interactions.gd"

# Keep the campus controller's landing buffer and the separate basketball jump
# independent, including when a match is entered on a takeoff input.
func run() -> void:
    if not "campus-qa" in OS.get_cmdline_user_args():
        quit(2)
        return
    root.unfocusable = true
    root.position = Vector2i(-5100,-4200)
    game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(game)
    current_scene = game
    player = game.player
    sports = player.actions.sports
    await frames(36)
    var base: float = player.position.y
    var m = player.model.motion
    var hip: float = m.hip_position.y
    var load_frames := 0
    var dip := 0.
    var jumps := 0
    var heights := [0.,0.,0.]
    var last_ground := true
    var landing := false
    var buffered := false
    var previous_y: float = player.position.y
    var step := 0.
    tap(KEY_SPACE)
    for i in 126:
        await physics_frame
        var y: float = player.position.y
        step = maxf(step,absf(y-previous_y))
        previous_y = y
        if jumps==0 and player.is_on_floor():
            load_frames += 1
            dip = maxf(dip,hip-m.hip_position.y)
        if not player.is_on_floor():
            if last_ground: jumps += 1
            if jumps<=3: heights[jumps-1] = maxf(heights[jumps-1],y-base)
            if jumps==1 and not buffered and player.velocity.y< -3. and y-base<.31:
                tap(KEY_SPACE)
                buffered = true
        if m.state==&"land": landing = true
        last_ground = player.is_on_floor()
    print("Explorer jump load ",load_frames," dip ",dip," peaks ",heights," vertical step ",step)
    check(load_frames>=5 and load_frames<=9 and dip>.035,"bend before liftoff")
    check(buffered and jumps==2 and absf(heights[0]-heights[1])<.014,"buffered second jump")
    check(landing and last_ground and absf(player.position.y-base)<.01,"land on ground")
    check(step<.16,"continuous vertical movement")
    await running_landings()
    await arrive(2)
    tap(KEY_SPACE)
    await frames(2)
    tap(KEY_V)
    var view = player.actions.court.league
    check(view.active and player.load_time==0.,"reset takeoff on entry")
    tap(KEY_ENTER)
    await frames(66)
    var sim = view.game
    tap(KEY_TAB)
    var q = sim.roster[sim.controlled]
    tap(KEY_SPACE)
    await frames(4)
    check(q.move==&"board" and q.height==0. and q.windup>0.,"board load")
    await frames(16)
    check(q.height>.30,"board in air")
    var previous: float = q.height
    tap(KEY_SPACE)
    await frames(1)
    check(absf(q.height-previous)<.06,"no mid-air extra jump")
    tap(KEY_ESCAPE)
    await frames(18)
    check(not view.active and player.is_on_floor() and player.model.visible,"left match during jump")
    key(KEY_W,true)
    await frames(14)
    tap(KEY_SPACE)
    await frames(9)
    check(player.velocity.y>0. and not player.is_on_floor(),"explorer can run and jump after exit")
    key(KEY_W,false)
    await frames(70)
    check(player.is_on_floor() and m.state!=&"air","explorer settles after exit")
    await arrive(2)
    var court = player.actions.court
    for side in [-1.,1.]:
        # Enter from each half. In the shared match camera, W always
        # attacks the hoop, even with the court rotated through 180 degrees.
        player.relocate(court.to_global(Vector3(.45,.08,6.*side)),0.)
        await frames(18)
        tap(KEY_B)
        await frames(4)
        check(court.playing and view.camera.current and sim.phase==sim.Phase.LIVE,"training entry")
        check(view.to_global(sim.Ball.RIM).distance_to(court.to_global(court.rim(side)))<.01,"right basket")
        var p = sim.roster[0]
        p.pos = Vector2(1.07*side,8.45)
        sim.ball.position = sim.world(p.pos,1.)
        key(KEY_W,true)
        await frames(18)
        key(KEY_W,false)
        var start: Vector2 = p.pos
        key(KEY_SPACE,true)
        check(p.move==&"shoot" and p.shot.kind==&"layup" and p.hand==side,"driving finish in practice")
        if side<0.: key(KEY_SPACE,false)
        var peak := 0.
        var release := -1
        var drift := 0.
        for frame in 78:
            if frame==33 and side>0.: key(KEY_SPACE,false)
            await physics_frame
            if sim.ball.owner_id!=0 and release<0: release = frame
            peak = maxf(peak,p.height)
            if p.height>0.: drift = maxf(drift,p.pos.distance_to(start))
        print("Practice layup ",side," peak=",peak," travel=",drift," release=",release)
        check(peak>.43 and peak<.51 and drift>1.2,"practice arc and drive")
        check(abs(release-(21 if side<0. else 33))<=2,"release after takeoff")
        check(p.height==0. and p.move==&"idle","practice landing")
        tap(KEY_B)
        check(not view.active and player.is_on_floor() and player.camera.current,"restore after training")
    print("JUMP ",checks," checks failed=",failures)
    quit(int(failures>0))


# Start half a stride apart. Both legs must be able to lead the jump, keep
# their order through touchdown and enter the matching gait contact phase.
func running_landings() -> void:
    var m = player.model.motion
    var leads := []
    for runup in [26,40,32]:
        player.relocate(Vector3(288.,.09,-96.),-PI*.5,-.1)
        await frames(24)
        key(KEY_W,true)
        key(KEY_SHIFT,true)
        await frames(runup)
        tap(KEY_SPACE)
        var stopped: bool = runup==32
        var landed := false
        var reach := 0.
        for frame in 68:
            await physics_frame
            if stopped and frame==7:
                key(KEY_W,false)
                key(KEY_SHIFT,false)
            var left: Vector3 = m.rig.get_bone_global_pose(m.feet.legs[0].foot).origin
            var right: Vector3 = m.rig.get_bone_global_pose(m.feet.legs[1].foot).origin
            var separation: float = (left.z-right.z)*m.lead
            if m.state==&"air": reach = maxf(reach,separation)
            if m.state==&"land" and not landed:
                landed = true
                if stopped:
                    check(absf(separation)<.22,"release movement for balanced landing")
                else:
                    leads.append(m.lead)
                    check(reach>.55 and separation>.37,"lead leg stays forward through touchdown")
                    check((m.phase>=.5)==(m.lead>0.),"same leg starts the next stride")
        check(landed and m.state==(&"idle" if stopped else &"sprint"),"resume after jump")
        key(KEY_W,false)
        key(KEY_SHIFT,false)
    check(1. in leads and -1. in leads,"both launch strides")
