extends "sports_interactions.gd"
var view
var sim

func run() -> void:
    var args := OS.get_cmdline_user_args()
    if not "campus-qa" in args:
        quit(2)
        return
    root.unfocusable = true
    root.position = Vector2i(-5100,-4200)
    for arg in args:
        if arg.begins_with("shots="):
            shots = arg.trim_prefix("shots=")
            DirAccess.make_dir_recursive_absolute(shots)
    game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(game)
    current_scene = game
    player = game.player
    sports = player.actions.sports
    view = player.actions.court.league
    sim = view.game
    await frames(25)
    tap(KEY_V)
    check(not view.active,"away from court")
    await arrive(2)
    var origin: Vector3 = player.position
    tap(KEY_E)
    await frames(20)
    check(sports.active() and sports.selected==0,"sideline menu")
    tap(KEY_DOWN)
    tap(KEY_ENTER)
    check(sports.active() and sports.line in sports.STUDENTS[0].lines,"chat by navigation")
    tap(KEY_UP)
    await frames(3)
    await photo("sideline")
    tap(KEY_ENTER)
    await frames(5)
    check(view.active and not sports.active(),"enter match from dialogue")
    tap(KEY_ESCAPE)
    await frames(5)
    tap(KEY_V)
    await frames(12)
    check(view.active and view.camera.current and not player.model.visible,"lobby")
    tap(KEY_LEFT)
    tap(KEY_LEFT)
    check(sim.rules.target==5,"custom target")
    tap(KEY_DOWN)
    tap(KEY_LEFT)
    check(sim.rules.difficulty==0,"difficulty")
    await photo("lobby")
    tap(KEY_H)
    await frames(3)
    await photo("help")
    tap(KEY_H)
    sim.rng.seed = 975
    tap(KEY_ENTER)
    await frames(76)
    check(sim.phase==sim.Phase.LIVE and sim.ball.owner_id==0,"opening")
    await photo("opening")
    tap(KEY_TAB)
    check(sim.controlled in [1,2],"switch to teammate")
    tap(KEY_TAB)
    check(sim.controlled==0,"return to ball")
    tap(KEY_C)
    check(sim.roster[0].hand<0.,"crossover")
    var start: Vector2 = sim.roster[0].pos
    key(KEY_D,true)
    await frames(20)
    key(KEY_D,false)
    await frames(17)
    check(sim.roster[0].pos.x>start.x+.55,"player input")
    key(KEY_SPACE,true)
    await frames(41)
    check(sim.roster[0].height>.18,"jump shot")
    await photo("shot")
    key(KEY_SPACE,false)
    await frames(6)
    check(sim.ball.state==sim.Ball.State.FLIGHT,"physical release")
    await photo("release")
    var now: float = sim.clock
    game.on_focus(false)
    await frames(9)
    check(sim.clock==now,"suspend on blur")
    game.on_focus(true)
    tap(KEY_H)
    await frames(4)
    check(sim.clock==now,"help stops clock")
    tap(KEY_ESCAPE)
    check(view.active and not view.help,"close help")
    await frames(93)
    await photo("result")
    if not "short" in args:
        sim.auto_play = true
        for i in 15000:
            await physics_frame
            if sim.phase==sim.Phase.FINAL: break
        check(sim.phase==sim.Phase.FINAL,"finish match")
        print("FINAL ",sim.score," ",sim.stats)
        await photo("final")
        tap(KEY_ENTER)
        await frames(5)
        check(sim.score==[0,0] and sim.phase==sim.Phase.READY,"reset")
    tap(KEY_ESCAPE)
    await frames(4)
    check(not view.active and player.model.visible and player.camera.current,"restore explorer")
    check(origin.distance_to(player.position)<.15,"explorer preserved")
    tap(KEY_B)
    check(player.actions.court.playing and view.active and sim.training,"free practice")
    tap(KEY_ESCAPE)
    tap(KEY_V)
    await frames(3)
    check(not sim.training and sim.phase==sim.Phase.READY and sim.roster.size()==6 and sim.rules.target==5,"match settings after practice")
    player.recover()
    await frames(5)
    check(not view.active and player.model.visible and player.camera.current,"relocation cleanup")
    print("THREE checks ",checks," failed ",failures)
    quit(int(failures>0))
