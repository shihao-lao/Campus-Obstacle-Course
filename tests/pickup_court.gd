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
    var origin: Vector3 = player.position
    var view = court.league
    var sim = view.game
    var live = view.ball
    var parked := []
    for b in player.actions.rides.fleet:
        var at: Vector3 = court.to_local(b.at)
        if b.visual and b.visual.visible and absf(at.x)<7.5 and absf(at.z)<14.:
            parked.append(b.visual)
    var coins: int = player.actions.semester.progress.coins
    tap(KEY_B)
    check(court.playing and view.active and view.camera.current and not player.model.visible,"practice camera")
    check(sim.phase==sim.Phase.LIVE and live.owner_id==0 and sim.roster.size()==3,"start with ball")
    check(not view.actors[3].visible and not ball.visible and not court.actors[0].visible,"hide opponents and campus balls")
    check(parked.all(func(b):return not b.visible),"clear the playing area")
    if measure:
        await measure_play()
        quit(int(failures>0))
        return
    await frames(15)
    await photo("practice")
    var p = sim.roster[0]
    var before: float = player.stamina.value
    tap(KEY_C)
    await frames(8)
    check(p.hand<0. and view.actors[0].motion.overlay.key==&"cross","match crossover")
    key(KEY_W,true)
    await frames(40)
    key(KEY_W,false)
    check(p.pos.y>sim.TOP.y+2. and view.actors[0].motion.overlay.key==&"drive","driving")
    await frames(12)
    await photo("dribble")
    tap(KEY_Q)
    await frames(5)
    check(p.move==&"pass" and live.owner_id==0,"gather before passing")
    await frames(8)
    check(live.state==live.State.PASS and live.receiver in [1,2],"physical pass")
    await frames(64)
    check(sim.controlled!=0 and live.owner_id==sim.controlled,"follow receiver")
    tap(KEY_1)
    await frames(70)
    check(live.owner_id==0 and sim.controlled==0,"return by number")
    tap(KEY_TAB)
    var requested: int = sim.controlled
    tap(KEY_E)
    await frames(80)
    check(live.owner_id==requested and requested!=0,"call from off ball")
    tap(KEY_F)
    check(view.close_up,"practice close camera")
    tap(KEY_F)
    key(KEY_SPACE,true)
    await frames(6)
    game.on_focus(false)
    check(sim.roster[requested].move==&"idle" and sim.pending==0,"cancel interrupted hold")
    game.on_focus(true)
    key(KEY_SPACE,false)
    tap(KEY_H)
    var paused: float = sim.elapsed
    await frames(8)
    check(view.help and sim.elapsed==paused,"pause in help")
    await photo("help")
    tap(KEY_ESCAPE)
    check(court.playing and not view.help,"help closes first")
    check(player.stamina.value<before and not player.actions.semester.is_open(),"campus stamina and input isolation")
    tap(KEY_B)
    check(not court.playing and player.camera.current and player.model.visible,"B exits")
    tap(KEY_B)
    await frames(12)
    # Reproduce a stationary three from the opening spot with a fixed shot sample.
    p = sim.roster[0]
    sim.rng.seed = 185
    before = player.stamina.value
    key(KEY_SPACE,true)
    check(p.shot.kind==&"three" and p.shot.ideal==sim.Shots.PROFILES[&"three"].ideal,"match shot profile")
    check(is_equal_approx(before-player.stamina.value,player.stamina.Rules.SHOT_COST),"charge the shot once")
    await frames(41)
    check(p.height>.30 and live.owner_id==0,"real jump before release")
    await photo("aim")
    key(KEY_SPACE,false)
    await frames(6)
    check(live.state==live.State.FLIGHT and p.released and sim.last_shot.id==0,"release and judgement")
    await photo("shot")
    await frames(93)
    print("Score ",sim.score," feedback ",sim.last_shot)
    check(sim.score==[3,0] and sim.stats.get("goals")==1,"three counts once")
    check(court.net_age[int(view.rotation.y==0.)]<1.,"correct net")
    await photo("score")
    await frames(90)
    check(live.owner_id==0 and sim.phase==sim.Phase.LIVE and sim.score==[3,0],"return to the shooter")
    live.owner_id = -1
    live.state = live.State.LOOSE
    live.position = Vector3(7.67,.35,5.)
    live.velocity = Vector3.ZERO
    await frames(135)
    check(live.owner_id==0 and sim.phase==sim.Phase.LIVE,"recover from out of bounds")
    sim.score[0] = sim.rules.target+1
    sim.dead(1,"practice")
    await frames(160)
    check(sim.phase==sim.Phase.LIVE and live.owner_id==0 and sim.clock==sim.rules.clock,"no shot clock or final")
    tap(KEY_T)
    check(sim.mode==sim.Mode.SCRIMMAGE and sim.roster.size()==6 and view.actors[5].visible,"add defenders")
    tap(KEY_R)
    check(sim.queued_screen>0.,"same screen key")
    await frames(16)
    await photo("scrimmage")
    sim.score[0]=sim.rules.target
    sim.dead(1,"test",.02)
    await frames(20)
    check(sim.phase!=sim.Phase.FINAL and sim.clock==sim.rules.clock,"no practice target or time limit")
    tap(KEY_T)
    check(sim.mode==sim.Mode.PRACTICE and sim.score==[0,0] and sim.controlled==0,"fresh open practice")
    check(view.prize==0 and player.actions.semester.progress.coins==coins,"practice never pays a match reward")
    key(KEY_SPACE,true)
    await frames(42)
    tap(KEY_ESCAPE)
    key(KEY_SPACE,false)
    await frames(8)
    check(not view.active and not court.playing and player.camera.current and game.page==game.Page.WALK,"exit mid-shot")
    check(player.position.distance_to(origin)<.1 and player.is_on_floor() and ball.visible and court.actors[0].visible,"restore campus at entry")
    check(parked.all(func(b):return b.visible),"restore parked vehicles")
    # Campus pickup games and ball physics still run independently after exit.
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
        " p95 ms=",times[floori(times.size()*.95)]," max ms=",times[-1]," score=",player.actions.court.league.game.score)
