extends RefCounted

signal practice_shot

const Ball = preload("res://scripts/world/basketball.gd")
const Rules = preload("res://scripts/basketball/rules.gd")
const Hooper = preload("res://scripts/basketball/hooper.gd")
const Shots = preload("res://scripts/basketball/shot_model.gd")
const Tactics = preload("res://scripts/basketball/tactics.gd")
const RIM := Vector2(0.,Ball.RIM.z)
const TOP := Vector2(0.,4.38)
const SPOTS := [TOP,Vector2(5.48,6.36),Vector2(-5.45,7.6)]
enum Phase { READY, CHECK, LIVE, DEAD, FINAL }
enum Mode { MATCH, PRACTICE, SCRIMMAGE }
var mode := Mode.MATCH
var training: bool:
    get: return mode!=Mode.MATCH
var phase := Phase.READY
var rules := Rules.new()
var team_ai := Tactics.new()
var rng := RandomNumberGenerator.new()
var roster: Array[Hooper] = []
var ball: Ball
var score := [0,0]
var attack := 0
var controlled := 0
var auto_play := false
var left := 0.
var elapsed := 0.
var clock := 0.
var clearing := false
var check_id := 0
var return_wait := 0.
var toss_duration := 0.
var check_tossed := false
var check_arrived := false
var touches := 0
var last_touch := -1
var last_pass := -1
var assist_left := 0.
var call := 0.
var last_event := ""
var event_left := 0.
var last_shot := {}
var shot_left := 0.
var stats := {}
var possession := 0
var points_this_play := 0
var note := ""
var message_timer := 0.
var live_shot := false
var tipped := false
var pending := 0
var pending_time := 0.
var quick_release := false
var walk := false
var stance := false
var queued_screen := 0.
var help_from := -1
var dribble_hit := 0.
var event_id := 0
var move_input := Vector2.ZERO
var sprint := false

func _init(game_ball: Ball) -> void:
    ball = game_ball
    rng.randomize()
    reset()

static func world(p: Vector2, y := 0.) -> Vector3:
    return Vector3(-p.x,Ball.FLOOR+y,p.y)

static func flat(p: Vector3) -> Vector2:
    return Vector2(-p.x,p.z)

func reset() -> void:
    score = [0,0]
    stats.clear()
    controlled = 0
    elapsed = 0.
    pending = 0
    quick_release = false
    move_input = Vector2.ZERO
    check_tossed = false
    check_arrived = false
    touches = 0
    points_this_play = 0
    live_shot = false
    tipped = false
    last_pass = -1
    assist_left = 0.
    call = 0.
    dribble_hit = 0.
    queued_screen = 0.
    last_shot = {}
    shot_left = 0.
    event_left = 0.
    message_timer = 0.
    last_event = ""
    possession = 0
    phase = Phase.READY
    attack = 0
    clock = rules.clock
    clearing = false
    # In open practice there are no hidden defenders to collide with,
    # intercept passes or affect shot timing.
    roster.resize(3 if mode==Mode.PRACTICE else 6)
    for i in roster.size():
        var p := Hooper.new(i)
        roster[i] = p
        p.pos = formation(p,0)
        p.target = p.pos
        p.face = (RIM-p.pos).normalized()*(1. if p.team==0 else -1.)
    ball.take(0)
    ball.points = 0
    ball.last_thrower = -1
    ball.scored = false
    ball.position = world(TOP+Vector2(.32,.3),.94)
    if training:
        phase = Phase.LIVE
        possession = 1
        claim(0,"check")

func formation(p: Hooper, starting: int) -> Vector2:
    var base: Vector2 = SPOTS[posmod(p.role-starting,3)]
    return base if p.team==attack else base.move_toward(RIM,1.8)

func begin() -> void:
    reset()
    check_ball(0,0)

func count(key: String) -> void:
    stats[key] = stats.get(key,0)+1

func announce(text: String, seconds := 1.2) -> void:
    event_id += 1
    last_event = text
    event_left = seconds

func hint(text: String) -> void:
    note = text
    message_timer = 1.15

func check_ball(team: int, role: int) -> void:
    phase = Phase.CHECK
    attack = team
    check_id = team*3+role
    left = rules.check_time
    clock = rules.clock
    clearing = false
    live_shot = false
    tipped = false
    call = 0.
    last_pass = -1
    pending = 0
    queued_screen = 0.
    touches = 0
    points_this_play = 0
    for p in roster:
        p.target = formation(p,role)
        p.stamina = minf(1.,p.stamina+.078)
        p.think = rng.randf_range(.16,.38)
        p.intent = rng.randf_range(.8,1.25)
        p.cut = rng.randf_range(.15,.8)
        p.task = &"return"
    if team==0: controlled = check_id
    # Return the dead ball only as the incoming guard gets near the arc.
    # The opening check starts with the guard already in place.
    check_arrived = possession==0
    check_tossed = false
    if check_arrived: return
    ball.owner_id = -1
    ball.receiver = -1
    ball.state = Ball.State.LOOSE
    ball.velocity = Vector3.ZERO
    ball.points = 0
    toss_duration = clampf(flat(ball.position).distance_to(TOP)*.084+.26,.42,1.25)
    return_wait = maxf(0.,roster[check_id].pos.distance_to(TOP)/4.65+.31-toss_duration)

func check_position() -> Vector3:
    return world(TOP+Vector2(.23,.27),1.01)

func return_to_arc(dt: float) -> void:
    var guard := roster[check_id]
    if check_arrived:
        held(guard,dt)
        return
    return_wait -= dt
    if not check_tossed:
        ball.advance(dt)
        if return_wait<=0. and guard.pos.distance_to(TOP)<toss_duration*5.+.12:
            check_tossed = true
            ball.launch(check_position(),toss_duration,check_id)
        return
    ball.advance(dt)
    var near := guard.pos.distance_to(flat(ball.position))<.66
    if near and ball.position.y<1.4 and ball.flight<.10:
        check_arrived = true
        claim(check_id,"return")
    elif ball.flight<-.18:
        # A collision with the stanchion or board may deflect the check pass.
        check_tossed = false
        ball.state = Ball.State.LOOSE
        ball.receiver = -1
        ball.velocity = Vector3.ZERO

func dead(next_team: int, text: String, delay := 1.14) -> void:
    phase = Phase.DEAD
    left = .58 if mode==Mode.PRACTICE else delay
    check_id = controlled if mode==Mode.PRACTICE else next_team*3
    check_tossed = false
    announce(text,delay+.27)
    for p in roster:
        p.target = p.pos
        p.task = &"reset"
        if p.move==&"shoot": p.released = true

# A made basket or an out returns to the trainee at their shooting spot.
# Keep the ball visible in flight and use the same catch as the check pass.
func practice_return() -> void:
    var receiver := roster[check_id]
    if not check_tossed:
        check_tossed = true
        live_shot = false
        ball.points = 0
        var seconds := clampf(flat(ball.position).distance_to(receiver.pos)/12.,.30,1.12)
        ball.launch(world(receiver.pos+receiver.face*.24,1.1),seconds,check_id)
    elif ball.flight<=.02:
        claim(check_id,"return")
        phase = Phase.LIVE
        pending = 0

func claim(id: int, reason: String) -> void:
    var p := roster[id]
    var change := p.team!=attack
    if change:
        attack = p.team
        clock = rules.clock
        clearing = rules.require_clear and not rules.long_range(p.pos,RIM)
        count("changes")
        possession += 1
        touches = 0
        last_pass = -1
        call = 0.
        for other in roster:
            other.think = 0.
            other.cut = 0.
    if reason=="rebound":
        p.rebounds += 1
        count("def_rebound" if change else "off_rebound")
        if not change and (ball.touched_rim or not rules.reset_requires_rim):
            clock = maxf(clock,rules.offensive_reset)
        announce(rules.NAMES[id]+("  ·  防守篮板" if change else "  ·  进攻篮板"))
        last_pass = -1
    elif reason in ["steal","intercept"]:
        p.steals += 1
        count(reason)
        announce(rules.NAMES[id]+("  ·  抢断" if reason=="steal" else "  ·  拦截"))
    elif reason=="pass":
        count("catches")
        last_pass = ball.last_thrower
        assist_left = 3.8
        touches += 1
    if p.team==0 and (change or reason=="pass" or reason=="rebound"):
        controlled = p.id
    if id==controlled: call = 0.
    p.intent = rng.randf_range(.69,1.37)
    p.task = &"receive"
    p.think = 0.
    p.beat = .5
    last_touch = id
    live_shot = false
    tipped = false
    ball.take(id)
    if p.height<=.001 and reason!="check": p.start(&"catch",.165)
    p.gather_from = ball.position-world(p.pos,p.height)
    p.catch_time = .18 if reason!="check" else .0

# Tab favours the ball, while the jersey keys always reach all three players.
func switch_control(to := -1) -> void:
    var best := -1
    var value := INF
    for i in 3:
        if i==controlled: continue
        var d := roster[i].pos.distance_to(flat(ball.position))
        if i==ball.owner_id: d -= 20.
        if d<value:
            value = d
            best = i
    controlled = to if to>=0 else best
    var p := roster[controlled]
    p.task = &"manual"
    p.cut = 0.
    pending = 0
    call = 0.
    hint("切换到  "+rules.NAMES[controlled])

func key(code: int, down: bool) -> void:
    if phase!=Phase.LIVE: return
    var p := roster[controlled]
    if not down:
        if pending==KEY_SPACE and code==KEY_SPACE: quick_release = true
        if code==KEY_SPACE and p.move==&"shoot" and not p.released and p.timing<0.:
            p.timing = p.age
        return
    var number := code>=KEY_1 and code<=KEY_3
    if code==KEY_TAB or (number and ball.owner_id!=controlled):
        if p.move!=&"shoot" or p.released:
            switch_control(code-KEY_1 if number else -1)
        return
    if code==KEY_R and attack==0 and ball.owner_id==controlled:
        if mode==Mode.PRACTICE:
            hint("T 开启对抗后可呼叫掩护")
            return
        help_from = 2 if controlled!=2 else 1
        queued_screen = 2.45
        roster[help_from].cut = 0.
        hint(rules.NAMES[help_from]+"  ·  上提掩护")
        return
    if ball.owner_id==controlled:
        if not p.can_act() and code in [KEY_Q,KEY_1,KEY_2,KEY_3,KEY_SPACE,KEY_C]:
            pending = code
            pending_time = .24
            quick_release = false
            return
        match code:
            KEY_SPACE: wind_up(p)
            KEY_Q,KEY_1,KEY_2,KEY_3:
                var to: int = team_ai.pick_pass(self,p,move_input) if code==KEY_Q else code-KEY_1
                pass_to(p,to)
            KEY_C: p.change_hand()
    elif attack==0:
        if code==KEY_E:
            call = 2.6
            hint("要球  ·  拉开空位")
        elif code==KEY_SPACE:
            p.jump_defense(&"board")
    else:
        if code==KEY_E: reach(p)
        elif code==KEY_SPACE: p.jump_defense(&"board" if ball.owner_id<0 and ball.state!=Ball.State.PASS else &"block")

func pass_to(p: Hooper, id: int) -> void:
    if not p.can_act() or id<0 or id==p.id or roster[id].team!=p.team or ball.owner_id!=p.id: return
    p.gather_from = ball.position-world(p.pos)
    p.start(&"pass",.39)
    p.receiver = id

func release_pass(p: Hooper) -> void:
    var mate := roster[p.receiver]
    var time := clampf(p.pos.distance_to(mate.pos)/13.,.24,.93)
    var aim := rules.clamp_player(mate.pos+mate.velocity*time*.63)
    mate.target = aim
    ball.launch(world(aim,1.1),time,mate.id)
    ball.points = 0
    live_shot = false
    p.released = true
    last_touch = p.id
    count("passes")

func pressure(p: Hooper) -> float:
    var amount := 0.
    for q in roster:
        if q.team==p.team: continue
        var gap := q.pos-p.pos
        var front := maxf(0.,gap.normalized().dot((RIM-p.pos).normalized()))
        var mark := (1.-smoothstep(.34,2.04,gap.length()))*(.19+.46*front)
        if q.move==&"block": mark *= 1.+q.height*.67
        if q.move==&"reach": mark *= .62
        amount = maxf(amount,mark)
    return minf(amount,1.)

func wind_up(p: Hooper) -> void:
    if not p.can_act() or p.id!=ball.owner_id: return
    if clearing:
        if p.id==controlled: hint("先带球或传球出三分线")
        return
    p.gather_from = ball.position-world(p.pos)
    p.shot = Shots.select(p,RIM,rules,pressure(p))
    p.start(&"shoot",p.shot.load+p.shot.air+.235)
    if training and p.id==controlled: practice_shot.emit()
    if p.shot.kind==&"layup":
        p.hand = 1. if p.pos.x>0. else -1.
        p.shot.label = "右手上篮" if p.hand>0. else "左手上篮"
        count("right_layup" if p.hand>0. else "left_layup")
    p.leap(p.shot.load,p.shot.air,p.shot.lift)
    p.stamina = maxf(.0,p.stamina-.055)
    if auto_play or p.id!=controlled:
        var sigma: float = [.084,.051,.036][rules.level(p.team)]
        p.timing = maxf(.1,rng.randfn(p.shot.ideal,sigma))

func release_shot(p: Hooper) -> void:
    var result := Shots.judge(p,pressure(p),rng)
    var forward := (RIM-p.pos).normalized()
    var error: float = result.spread
    if forward.length_squared()<.1: forward = Vector2.DOWN
    var target := RIM+forward*error+forward.orthogonal()*error*rng.randf_range(-.5,.5)
    var time: float = p.shot.arc+p.shot.distance*.066
    ball.launch(world(target,Ball.RIM.y-Ball.FLOOR),time)
    ball.points = p.shot.points
    live_shot = true
    tipped = false
    p.released = true
    p.attempts += 1
    last_touch = p.id
    count("shots")
    count(p.shot.kind)
    last_shot = result
    last_shot.id = p.id
    last_shot.kind = p.shot.label
    shot_left = 2.35

func reach(p: Hooper) -> void:
    if not p.can_act() or p.cooldown>0.: return
    p.start(&"reach",.46)
    count("reaches")
    p.cooldown = 1.
    p.stamina = maxf(0.,p.stamina-.04)

func score_goal() -> void:
    var shooter := roster[ball.last_thrower]
    shooter.hits += 1
    shooter.points += ball.points
    score[shooter.team] += ball.points
    if last_pass>=0 and last_pass!=shooter.id and assist_left>0. and roster[last_pass].team==shooter.team:
        roster[last_pass].assists += 1
    points_this_play = ball.points
    count("goals")
    count("made_"+shooter.shot.kind)
    dead(shooter.team if rules.make_it_take_it else 1-shooter.team,
        "%s   +%d 分" % [rules.NAMES[shooter.id],ball.points],1.48)

func tick(dt: float) -> void:
    dribble_hit = 0.
    event_left -= dt
    message_timer -= dt
    shot_left -= dt
    if phase in [Phase.FINAL,Phase.READY]: return
    left -= dt
    for p in roster: p.update(dt)
    if phase==Phase.DEAD:
        if ball.owner_id<0:
            if rules.out(flat(ball.position)) and not check_tossed:
                ball.velocity.x *= exp(-dt*12.)
                ball.velocity.z *= exp(-dt*12.)
            ball.advance(dt)
        else: ball.position = ball.position.lerp(world(roster[ball.owner_id].pos,1.),1.-exp(-dt*9.))
        for p in roster: move_player(p,Vector2.ZERO,dt)
        separate()
        if left<=0.:
            if mode==Mode.PRACTICE: practice_return()
            elif not training and rules.result(score,elapsed): phase = Phase.FINAL
            else: check_ball(roster[check_id].team,0)
        return
    if phase==Phase.CHECK:
        var ready := true
        for p in roster:
            var path := p.target-p.pos
            var pace := path.limit_length(1.)*5.4
            # Two players changing sides around the same spot veer right
            # instead of running through one another between possessions.
            for q in roster:
                if q==p: continue
                var gap := q.pos-p.pos
                var front := path.normalized()
                if gap.dot(front)>0. and gap.length()<1.44 and absf(gap.cross(front))<.57 and path.length()>.5:
                    pace += front.orthogonal()*3.85
            move_player(p,pace.limit_length(5.4),dt)
            if p.pos.distance_to(p.target)>.34: ready = false
        separate()
        return_to_arc(dt)
        if left<=0. and ready and check_arrived and roster[check_id].can_act():
            phase = Phase.LIVE
            possession += 1
            if possession==1: claim(check_id,"check")
            announce("我方进攻" if attack==0 else "对方进攻",.82)
        return
    queued_screen -= dt
    if pending!=0:
        pending_time -= dt
        if pending_time<=0. or ball.owner_id!=controlled:
            pending = 0
        elif roster[controlled].can_act():
            var buffered := pending
            pending = 0
            key(buffered,true)
            if quick_release and buffered==KEY_SPACE: key(KEY_SPACE,false)
    elapsed += dt
    assist_left -= dt
    call -= dt
    if not training:
        clock = maxf(0.,clock-dt)
        if rules.max_seconds>0. and elapsed>=rules.max_seconds and score[0]!=score[1] and not live_shot:
            dead(1-attack,"比赛时间到")
            return
        if clock<=0. and not live_shot:
            count("violations")
            dead(1-attack,"进攻超时")
            return
    if clearing and ball.owner_id>=0 and rules.long_range(roster[ball.owner_id].pos,RIM):
        clearing = false
        announce("已清球  ·  可以进攻")
    for p in roster:
        var desired: Vector2
        if p.id==controlled and not auto_play:
            desired = move_input.limit_length()*float(rules.SKILLS[p.role][5])*(.28 if walk else (1. if sprint else .68))
            if stance and p.team!=attack: desired *= .77
        else:
            desired = team_ai.decide(self,p)
        move_player(p,desired,dt)
    separate()
    if ball.owner_id>=0:
        held(roster[ball.owner_id],dt)
        if ball.owner_id>=0: contest_dribble()
    else: airborne(dt)

func move_player(p: Hooper, desired: Vector2, dt: float) -> void:
    if phase==Phase.DEAD:
        desired = Vector2.ZERO
    elif phase==Phase.CHECK:
        p.task = &"return"
    elif p.move==&"shoot":
        var stop: float = p.jump_start if p.shot.kind==&"layup" else p.jump_start-.056
        desired = p.shot.step if p.age<stop else Vector2.ZERO
    elif p.move==&"pass": desired *= .32
    elif p.move==&"reach": desired *= .5
    elif p.task==&"screen" and p.pos.distance_to(p.target)<.36: desired = Vector2.ZERO
    var v := desired*(.74+.26*p.stamina)
    if p.recovery>0.: v *= .4
    var accel := 23. if v.length_squared()>.1 else 32.
    if p.move==&"shoot" and p.age<=p.jump_start and p.shot.kind!=&"layup":
        # Plant before the arc so a moving three cannot become a two in mid-air.
        accel = Shots.PLANT_BRAKE
    if p.height>0.:
        # A layup keeps the velocity left by the last ground contact. Body
        # contact and boundaries still resolve normally during the flight.
        accel = 2.6
        if p.move==&"shoot" and p.shot.kind==&"layup":
            accel = 0.
            p.velocity = p.velocity.limit_length(p.shot.step.length())
    p.last_speed = maxf(p.velocity.length(),p.last_speed-12.*dt)
    p.velocity = p.velocity.move_toward(v,accel*dt)
    var old := p.pos
    p.pos = rules.clamp_player(p.pos+p.velocity*dt)
    p.velocity = (p.pos-old)/dt
    p.speed = p.velocity.length()
    p.stamina = clampf(p.stamina+dt*(.046 if p.speed<2. else (-.097 if p.speed>4.25 else -.009)),.0,1.)
    var look := RIM-p.pos
    if phase==Phase.CHECK and p.speed>.5: look = p.velocity
    elif p.task==&"box" and p.assigned>=0: look = roster[p.assigned].pos-p.pos
    elif p.team!=attack or ball.receiver==p.id or p.task==&"screen": look = flat(ball.position)-p.pos
    elif p.move==&"pass": look = roster[p.receiver].pos-p.pos
    elif p.speed>1.1 and p.move!=&"shoot": look = p.velocity
    if look.length_squared()>.001:
        var turn := 2.5 if p.height>0. and p.move==&"shoot" else 10.8
        p.face = Vector2.from_angle(rotate_toward(p.face.angle(),look.angle(),dt*turn))

# Resolve both teams as equal-radius bodies. A planted pick or box-out is
# harder to dislodge than a moving player, but never warps either participant.
func separate() -> void:
    for iteration in 3:
        for i in roster.size():
            var a := roster[i]
            for j in range(i+1,roster.size()):
                var b := roster[j]
                var diff := a.pos-b.pos
                if diff.length_squared()>=.625*.625: continue
                var normal := diff.normalized() if diff.length_squared()>.000001 else Vector2.RIGHT
                var weight := .5
                var anchors_a := a.task in [&"screen",&"box"] and a.speed<1.25
                var anchors_b := b.task in [&"screen",&"box"] and b.speed<1.25
                if anchors_a!=anchors_b: weight = .16 if anchors_a else .84
                # A trailing defender must brake instead of continuously
                # accelerating a finisher from behind during the gather/flight.
                if a.move==&"shoot" and a.shot.kind==&"layup" and a.velocity.dot(normal)>0.:
                    weight = .05
                elif b.move==&"shoot" and b.shot.kind==&"layup" and b.velocity.dot(normal)<0.:
                    weight = .95
                var shift := normal*(.625-diff.length())
                a.pos = rules.clamp_player(a.pos+shift*weight)
                b.pos = rules.clamp_player(b.pos-shift*(1.-weight))
                var speed := (b.velocity-a.velocity).dot(normal)
                if speed<=0.: continue
                a.velocity += normal*speed*weight
                b.velocity -= normal*speed*(1.-weight)
                if a.team==b.team or iteration>0: continue
                var runner := b if anchors_a else a
                if anchors_a or anchors_b:
                    if runner.contact_time<=0. and speed>.42:
                        runner.absorb(-normal if runner==b else normal,speed,false,.37)
                        count("screen" if (a.task==&"screen" or b.task==&"screen") else "boxout")
                        runner.recovery = .21
                if speed>3.45 and runner.contact_time<=0.:
                    runner.recovery = .27
                    count("contact")
                if speed>1.5:
                    if a.contact_time<=0.: a.absorb(normal,speed,anchors_a,.4)
                    if b.contact_time<=0.: b.absorb(-normal,speed,anchors_b,.4)
    for p in roster:
        p.speed = p.velocity.length()
        if p.move==&"shoot" and not p.released and p.height<=.001:
            # Freeze scoring at the last planted foot, including physical contact.
            var outside := rules.long_range(p.pos,RIM)
            p.shot.points = rules.outer_points if outside else rules.inner_points
            if outside!=(p.shot.kind==&"three"):
                p.shot.label = "线外出手" if outside else "踩线两分"
            elif p.shot.kind!=&"layup":
                p.shot.label = Shots.PROFILES[p.shot.kind].label

func hand_target(p: Hooper, at: Vector3) -> Vector3:
    var d := flat(at)-p.pos
    var front := p.face
    var side := Vector2(front.y,-front.x)
    p.hand = 1. if side.dot(d)>0. else -1.
    var shoulder := world(p.pos+side*p.hand*.18,1.38+p.height)
    return shoulder+(at-shoulder).limit_length(.66)

func contest_dribble() -> void:
    var owner := roster[ball.owner_id]
    if owner.move!=&"idle" or owner.height>.01: return
    for p in roster:
        if p.team==attack or p.move!=&"reach" or p.contested: continue
        p.hand_point = hand_target(p,ball.position)
        if p.age<.115 or p.age>.29: continue
        var d := flat(ball.position)-p.pos
        if p.face.dot(d.normalized())<.24 or p.hand_point.distance_to(ball.position)>.21: continue
        p.contested = true
        var value: float = .41+(rules.SKILLS[p.role][4]-rules.SKILLS[owner.role][3])*.55
        value += (p.stamina-owner.stamina)*.2
        if owner.cross_time>0.: value *= .56
        if rng.randf()<clampf(value,.08,.69):
            owner.recovery = .22
            claim(p.id,"steal")
            return
        p.recovery = .29

func try_deflection(at: Vector2) -> bool:
    if tipped or ball.state not in [Ball.State.PASS,Ball.State.FLIGHT]: return false
    var passing := ball.state==Ball.State.PASS
    if not passing and ball.velocity.y<=0.: return false
    for p in roster:
        if p.team==attack or p.contested: continue
        var move_ok := (p.move==&"reach" and p.age>=.08 and p.age<.33) if passing else (p.move==&"block" and p.height>.22 and p.vertical>-.92)
        var dist := p.pos.distance_to(at)
        if dist>1.04 or (at-p.pos).dot(p.face)<-.18: continue
        if not move_ok and (not passing or dist>.39): continue
        if passing:
            p.hand_point = hand_target(p,ball.position)
        else:
            # The blocking palm follows a fixed upward sweep. Jumping beside a
            # shooter or under the release point cannot magnetically find the ball.
            var across := Vector2(p.face.y,-p.face.x)
            p.hand = signf((at-p.pos).dot(across))
            p.hand_point = world(p.pos+p.face*.302+across*p.hand*.19,1.91+p.height)
        if p.hand_point.distance_to(ball.position)>(.198 if passing else .197): continue
        p.contested = true
        if passing:
            if rng.randf()<(.62 if move_ok else .17):
                claim(p.id,"intercept")
                return true
        else:
            p.blocks += 1
            count("blocks")
            tipped = true
            last_touch = p.id
            ball.velocity = world(p.face*3.7,-1.4)
            ball.state = Ball.State.LOOSE
            ball.flight = 0.
            announce(rules.NAMES[p.id]+"  ·  封盖！")
            return true
    return false

func held(p: Hooper, dt: float) -> void:
    var front := p.face
    var right := Vector2(front.y,-front.x)
    if p.move==&"shoot":
        if p.age>=p.shot.load and p.age-dt<p.shot.load:
            Shots.takeoff(p,RIM)
        var distance := p.pos.distance_to(RIM)
        var room := smoothstep(1.12,1.53,distance)
        var offset := Vector3(p.hand*lerpf(.27,.046,room),
            lerpf(1.,1.70,smoothstep(.04,p.shot.ideal,p.age)),-lerpf(.145,.32,room))
        if p.shot.kind==&"layup": offset = Shots.layup_ball(p,distance)
        var aim := world(p.pos-front*offset.z+right*offset.x,p.height+offset.y)
        ball.position = (world(p.pos)+p.gather_from).lerp(aim,smoothstep(0.,.14,p.age))
        if p.timing<0. and p.age>p.shot.ideal+.19: p.timing = p.age
        if p.timing>=0. and p.age>=maxf(p.shot.load+.025,p.timing): release_shot(p)
    elif p.move==&"pass":
        var aim := world(p.pos+front*lerpf(.22,.48,smoothstep(.03,.15,p.age)),1.15)
        ball.position = (world(p.pos)+p.gather_from).lerp(aim,smoothstep(0.,.128,p.age))
        if p.age>=.15: release_pass(p)
    elif p.move==&"catch" or p.height>0. or p.catch_time>0. or p.move==&"board":
        var height := 1.08+.4*smoothstep(0.,.34,p.height)
        var to := world(p.pos+front*.31,p.height+height)
        ball.position = (world(p.pos,p.height)+p.gather_from).lerp(to,smoothstep(0.,.176,.18-p.catch_time))
    else:
        var prev := p.beat
        p.beat = fmod(prev+dt*(1.92+p.speed*.168),1.)
        if p.cross_time>0.:
            var progress := 1.-p.cross_time/.34
            p.beat = lerpf(p.crossing_from,1.,progress*2.) if progress<.5 else progress-.5
        if p.beat<prev: dribble_hit = 1.
        var h := Ball.R+(.83-p.speed*.018)*4.*p.beat*(1.-p.beat)
        var dest := world(p.pos+front*(.43 if p.cross_time>0. else .26)+right*p.dribble_side()*.335,h)
        ball.position = ball.position.move_toward(dest,.17*dt*60.)
        ball.rotation.x += dt*p.speed*1.96

func airborne(dt: float) -> void:
    if ball.advance(dt):
        score_goal()
        return
    if ball.impact_speed>1.4: dribble_hit = minf(ball.impact_speed/5.,1.)
    var at := flat(ball.position)
    if try_deflection(at): return
    if not training and live_shot and rules.reset_requires_rim and clock<=0. and not ball.touched_rim and (tipped or ball.state==Ball.State.LOOSE or (ball.position.y<Ball.RIM.y-.36 and ball.velocity.y<0.)):
        count("violations")
        dead(1-attack,"进攻超时  ·  未碰篮圈")
        return
    if rules.out(at):
        count("outs")
        dead(1-roster[last_touch].team,"出界  ·  重新传球" if mode==Mode.PRACTICE else "出界  ·  交换球权")
        return
    if ball.state==Ball.State.PASS and ball.flight<=.08:
        var mate := roster[ball.receiver]
        if at.distance_to(mate.pos)<.68 and absf(ball.position.y-1.12-mate.height)<.59:
            claim(mate.id,"pass")
            return
        if ball.flight<-.13:
            ball.state = Ball.State.LOOSE
            ball.receiver = -1
    if ball.state==Ball.State.FLIGHT and ball.velocity.y>0.: return
    if ball.state==Ball.State.PASS: return
    var winner := -1
    var best := INF
    for p in roster:
        var d := p.pos.distance_to(at)
        var reach_y := p.height+(1.87 if p.move==&"board" else 1.39)
        if d>.69 or ball.position.y>reach_y or (p.move==&"shoot" and p.age<p.jump_start+p.jump_span): continue
        var metric := d-.5*p.height
        if metric<best:
            winner = p.id
            best = metric
    if winner>=0:
        if ball.state==Ball.State.FLIGHT and roster[winner].height>.1: count("air_rebound")
        claim(winner,"rebound" if live_shot else "loose")
