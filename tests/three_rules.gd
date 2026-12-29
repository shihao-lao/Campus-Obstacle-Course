extends SceneTree
const Match = preload("res://scripts/basketball/three_match.gd")
const Shots = Match.Shots
const Ball = Match.Ball
var g: Match
var ball: Ball
var fails := 0
var checks := 0

func _initialize() -> void:
    call_deferred("run")

func expect(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        printerr("FAIL ",label)
        fails += 1

func live() -> void:
    g.begin()
    for i in 60: g.tick(1./60.)
    expect(g.phase==Match.Phase.LIVE and ball.owner_id==0,"check ball at arc")

func configurations() -> void:
    var p := g.roster[0]
    for data in [
        [Vector2(0,2.),Vector2.ZERO,&"inside"],
        [Vector2(.7,3.1),Vector2(0.,3.3),&"layup"],
        [Vector2(0,4.5),Vector2(2.6,0.),&"pullup"],
        [Vector2(0,5.4),Vector2.ZERO,&"mid"],
        [Vector2(0,6.8),Vector2.ZERO,&"three"],
        [Vector2(6.65,.1),Vector2.ZERO,&"three"],
    ]:
        p.pos = Match.RIM-data[0]
        p.velocity = data[1]
        p.shot = Shots.select(p,Match.RIM,g.rules)
        expect(p.shot.kind==data[2],"type "+str(data[2]))
        p.stamina = 1.
        p.timing = p.shot.ideal
        var open := Shots.judge(p,0.,g.rng)
        var covered := Shots.judge(p,.86,g.rng)
        expect(open.chance>covered.chance,"defense matters")
        expect(Shots.window(p,.9)<Shots.window(p,.0),"narrowed")
        p.stamina = .1
        expect(Shots.judge(p,.5,g.rng).chance<Shots.judge(p,.0,g.rng).chance,"pressure at fatigue")
        p.timing += .2
        expect(Shots.judge(p,0.,g.rng).chance<open.chance,"timing matters")
    p.pos = Match.RIM-Vector2(0,3.36)
    p.velocity = Vector2(0,3.3)
    expect(Shots.select(p,Match.RIM,g.rules,.64).kind==&"pullup","pull up into crowd")
    p.shot = Shots.select(p,Match.RIM,g.rules)
    p.timing = p.shot.ideal
    var balanced := Shots.judge(p,.35,g.rng)
    p.contact_time = .4
    Shots.takeoff(p,Match.RIM)
    expect(Shots.judge(p,.35,g.rng).chance<balanced.chance,"plant affects layup rhythm")
    p.timing = .1
    expect(Shots.judge(p,.35,g.rng).text=="起跳前松手","early gather")
    p.velocity = Vector2(4.4,1.98)
    expect(Shots.select(p,Match.RIM,g.rules).kind==&"pullup","approach from the side")
    p.pos = Match.RIM-Vector2(0,6.83)
    p.velocity = Vector2(0.,5.)
    expect(Shots.select(p,Match.RIM,g.rules).kind==&"pullup","predict plant inside line")
    expect(g.rules.result([11,10],0.),"first to 11")
    g.rules.win_by = 2
    expect(not g.rules.result([11,10],0.) and g.rules.result([12,10],0.),"win by two")
    g.rules.win_by = 1
    g.rules.max_seconds = 60.
    expect(not g.rules.result([4,4],60.) and g.rules.result([6,4],60.),"untie at clock")
    g.rules.max_seconds = 0.

func possession() -> void:
    live()
    g.clock = .01
    g.tick(1./60.)
    expect(g.phase==Match.Phase.DEAD and g.check_id==3,"shot clock")
    for i in 260:
        g.tick(1./60.)
        if g.phase==Match.Phase.LIVE: break
    expect(g.attack==1 and ball.owner_id==3,"opponent check")
    g.roster[0].pos = Vector2(0.,10.)
    g.claim(0,"rebound")
    expect(g.attack==0 and g.clearing and g.clock==g.rules.clock,"defensive rebound")
    g.roster[0].start(&"idle",0.)
    g.key(KEY_SPACE,true)
    expect(g.roster[0].move!=&"shoot","must clear")
    g.roster[0].pos = Match.TOP
    g.tick(1./60.)
    expect(not g.clearing,"outside arc")
    g.clock = 3.
    ball.touched_rim = false
    g.claim(1,"rebound")
    expect(g.clock==3.,"airball does not reset clock")
    ball.touched_rim = true
    g.claim(1,"rebound")
    expect(g.attack==0 and not g.clearing and g.clock==g.rules.offensive_reset,"offensive rebound")
    live()
    g.key(KEY_R,true)
    g.tick(1./60.)
    expect(g.roster[2].task==&"screen","requested screen")
    g.key(KEY_2,true)
    for i in 11: g.tick(1./60.)
    expect(ball.owner_id<0 and ball.state==Ball.State.PASS and ball.receiver==1,"pass")
    g.live_shot = false
    ball.position = Match.world(Vector2(8.,8.),1.2)
    g.tick(1./60.)
    expect(g.phase==Match.Phase.DEAD and g.check_id==3,"out of bounds")
    live()
    g.claim(1,"pass")
    g.key(KEY_SPACE,true)
    expect(g.pending==KEY_SPACE,"buffer during catch")
    for i in 12: g.tick(1./60.)
    expect(g.roster[1].move==&"shoot","receive and shoot")
    live()
    g.key(KEY_TAB,true)
    expect(g.controlled!=0,"switch")
    g.key(KEY_3,true)
    expect(g.controlled==2,"switch by jersey")
    g.key(KEY_2,true)
    expect(g.controlled==1,"all teammates selectable")
    g.key(KEY_E,true)
    for i in 12: g.tick(1./60.)
    expect(ball.owner_id<0 and ball.receiver==g.controlled,"call for pass")

func custom_rules() -> void:
    g.rules.require_clear = false
    g.rules.target = 5
    g.rules.clock = 12.
    g.rules.make_it_take_it = true
    g.rules.outer_points = 2
    g.rules.inner_points = 1
    live()
    g.roster[4].pos = Vector2(-1,10.)
    g.claim(4,"steal")
    expect(not g.clearing and g.attack==1 and g.clock==12.,"no clear required")
    g.roster[4].start(&"idle",0.)
    g.wind_up(g.roster[4])
    expect(g.roster[4].shot.points==1,"custom short score")
    live()
    var p := g.roster[0]
    g.wind_up(p)
    expect(p.shot.points==2,"custom long score")
    ball.position = Match.world(Vector2(0.,6.),1.75)
    ball.launch(Ball.RIM,1.44)
    ball.points = p.shot.points
    p.released = true
    g.live_shot = true
    for i in 120:
        g.tick(1./60.)
        if g.phase==Match.Phase.DEAD: break
    expect(g.score==[2,0] and g.check_id==0,"retain after make")
    g.rules = Match.Rules.new()
    live()
    g.clock = .01
    ball.owner_id = -1
    ball.state = Ball.State.LOOSE
    ball.position = Match.world(Vector2(0.,11.),.8)
    ball.touched_rim = false
    g.live_shot = true
    g.tick(1./60.)
    expect(g.phase==Match.Phase.DEAD and g.check_id==3,"no rim at horn")
    live()
    g.key(KEY_SPACE,true)
    g.key(KEY_TAB,true)
    expect(g.controlled==0,"switch locked through release")
    for i in 60: g.tick(1./60.)
    expect(g.last_shot.text=="过晚" and ball.owner_id==-1,"hold timeout releases")
    g.reset()
    expect(g.phase==Match.Phase.READY and not g.live_shot and not g.clearing and g.stats.is_empty(),"clean replay")

func boundaries() -> void:
    live()
    # A miss from outside range cannot be stolen or blocked by remote players.
    g.roster[3].pos = Vector2(-6.,12.)
    g.reach(g.roster[3])
    g.roster[3].age = .15
    g.contest_dribble()
    expect(ball.owner_id==0,"no long reach")
    var shooter := g.roster[0]
    shooter.shot = Shots.select(shooter,g.RIM,g.rules)
    ball.position = Match.world(Vector2(0.,6.),1.75)
    ball.launch(Ball.RIM,1.44)
    ball.points = 3
    g.live_shot = true
    g.clock = .01
    for i in 110:
        g.tick(1./60.)
        if g.phase==Match.Phase.DEAD: break
    expect(g.score==[3,0] and g.check_id==3,"buzzer beater")
    for i in 40: g.tick(1./60.)
    expect(g.score==[3,0],"single credit")
    live()
    ball.position = Vector3(.225,3.33,12.425)
    ball.velocity = Vector3.DOWN*6.
    ball.state = Ball.State.FLIGHT
    ball.owner_id = -1
    ball.scored = false
    expect(not ball.advance(.045) and ball.velocity.y>0. and ball.touched_rim and ball.rim_speed>1.,"rim bounce")
    ball.position = Vector3(0,2.8,12.425)
    ball.velocity = Vector3.UP*8.
    expect(not ball.advance(.05),"no upward basket")

func run() -> void:
    ball = Ball.new()
    root.add_child(ball)
    g = Match.new(ball)
    g.rng.seed = 536
    configurations()
    possession()
    boundaries()
    custom_rules()
    print("RULES ",checks," checks failed=",fails)
    quit(int(fails>0))
