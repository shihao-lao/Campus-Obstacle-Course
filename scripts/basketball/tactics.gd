extends RefCounted

# Think on different schedules. Movement, touches and collision still run at 60 Hz.
const SPACING := [Vector2(-6.65,11.6),Vector2(6.65,11.6),Vector2(-5.55,7.3),
    Vector2(5.55,7.3),Vector2(-2.65,5.5),Vector2(2.65,5.5),Vector2(0.,4.8),
    Vector2(-3.36,8.62),Vector2(3.36,8.62),Vector2(-1.55,10.8),Vector2(1.55,10.8)]
const REACTION := [.275,.17,.115]
const HUSTLE := [.83,.94,1.]

func nearest(game, pos: Vector2, team: int, exclude := -1) -> int:
    var best := INF
    var id := -1
    for q in game.roster:
        if q.team!=team or q.id==exclude: continue
        var d := pos.distance_squared_to(q.pos)
        if d<best:
            best = d
            id = q.id
    return id

# Distance from a moving defender to the proposed passing lane, excluding
# projections behind the passer or beyond the intended receiver.
func lane(game, start: Vector2, end: Vector2, team: int) -> float:
    var d := end-start
    var length := d.length_squared()
    if length<.001: return 0.
    var clear := 4.
    for q in game.roster:
        if q.team==team: continue
        var t := clampf((q.pos-start).dot(d)/length,0.,1.)
        var next: Vector2 = q.pos+q.velocity*minf(.23,t*sqrt(length)/13.)
        var gap := next.distance_to(start+d*t)
        if t<.055 or t>.94: gap += .44
        clear = minf(clear,gap)
    return clear

func pick_pass(game, p, aim: Vector2) -> int:
    var result := -1
    var best := -INF
    for mate in game.roster:
        if mate.team!=p.team or mate==p: continue
        var angle := aim.normalized().dot((mate.pos-p.pos).normalized())
        var open := lane(game,p.pos,mate.pos,p.team)
        var range_bonus := .0
        if game.clearing and game.rules.long_range(mate.pos,game.RIM): range_bonus = 3.
        if mate.pos.distance_to(game.RIM)<2.6: range_bonus += .35
        var weight: float = 3.*angle-game.pressure(mate)*1.25+minf(1.6,open)*.66+range_bonus
        if weight>best:
            best = weight
            result = mate.id
    return result

func decide(game, p) -> Vector2:
    if game.mode==game.Mode.PRACTICE: return practice_support(game,p)
    var level: int = game.rules.level(p.team)
    var handler: int = game.ball.owner_id
    var at: Vector2 = game.flat(game.ball.position)
    var unsettled: bool = handler<0 and game.ball.state!=game.Ball.State.PASS
    if game.ball.receiver==p.id:
        p.task = &"catch"
    elif unsettled:
        board(game,p,at)
    elif p.team!=game.attack:
        defend(game,p,level,handler)
    elif handler==p.id:
        attack(game,p,level)
    else:
        support(game,p,handler)
    if p.think<=0.: p.think = REACTION[level]*game.rng.randf_range(.8,1.3)
    var delta: Vector2 = p.target-p.pos
    var speed := 4.26
    if p.task in [&"drive",&"board",&"recover",&"clear",&"cut",&"help"]:
        speed = game.rules.SKILLS[p.role][5]
    elif p.task==&"guard": speed = 4.79
    elif p.task==&"screen" and delta.length()<.29: return Vector2.ZERO
    if p.task==&"space" and delta.length()<.34: return Vector2.ZERO
    return (delta*4.45).limit_length(speed*HUSTLE[level])

# Keep both passing options on the wings. Leave the lane clear for a
# finish and send one teammate after a miss if the user stays outside.
func practice_support(game, p) -> Vector2:
    var ball = game.ball
    if ball.owner_id==p.id:
        if game.call>0. and p.can_act():
            game.pass_to(p,game.controlled)
            game.call = 0.
        return Vector2.ZERO
    if ball.receiver==p.id:
        p.task = &"catch"
    elif ball.owner_id<0 and ball.state!=game.Ball.State.PASS:
        var at: Vector2 = game.flat(ball.position)
        if ball.state==game.Ball.State.FLIGHT and ball.velocity.y>0.: return Vector2.ZERO
        if nearest(game,at,0,game.controlled)!=p.id: return Vector2.ZERO
        p.task = &"board"
        p.target = game.rules.clamp_player(at)
    else:
        p.task = &"space"
        p.target = game.SPOTS[p.role]
    return ((p.target-p.pos)*4.45).limit_length(5.2)

func open_spot(game, p, handler: int) -> Vector2:
    var best := -INF
    var dest: Vector2 = p.pos
    var ball: Vector2 = game.roster[handler].pos if handler>=0 else game.flat(game.ball.position)
    for spot in SPACING:
        var spacing := 6.
        var defense := 4.
        for q in game.roster:
            if q.id==p.id: continue
            if q.team==p.team:
                spacing = minf(spacing,minf(spot.distance_to(q.pos),spot.distance_to(q.target)))
            else: defense = minf(defense,spot.distance_to(q.pos))
        var arc: bool = game.rules.long_range(spot,game.RIM)
        var role_bias := .0
        if arc and (p.role==1 or game.clearing): role_bias = 1.25
        if spot.distance_to(game.RIM)<3. and p.role==2: role_bias = 1.16
        var value := minf(defense,3.7)*.86+minf(spacing,4.4)*.78+role_bias
        value += minf(lane(game,ball,spot,p.team),2.)*.57-.12*spot.distance_to(p.pos)
        if spacing<2.1: value -= 2.7
        if p.pos.distance_to(spot)<.6: value -= .76
        value += game.rng.randf_range(-.48,.48)
        if value>best:
            best = value
            dest = spot
    return dest

func support(game, p, handler: int) -> void:
    if handler<0: return
    var handler_pos: Vector2 = game.roster[handler].pos
    if game.queued_screen>0. and game.help_from==p.id and p.team==0 and handler==game.controlled:
        var marker = game.roster[nearest(game,handler_pos,1-p.team)]
        p.task = &"screen"
        p.target = marker.pos+Vector2(.68 if p.pos.x>marker.pos.x else -.68,.19)
        p.cut = game.queued_screen
        return
    if p.task==&"screen" and p.cut<=0.:
        p.task = &"cut"
        p.cut = 1.24
        p.target = game.RIM+Vector2(1.3 if p.pos.x>0. else -1.3,-1.68)
        game.count("roll")
        return
    if p.cut>0. and p.task in [&"space",&"screen",&"cut"]: return
    var guard = game.roster[nearest(game,handler_pos,1-p.team)]
    var big: int = 1 if handler%3==2 else 2
    if p.role==big and not game.clearing and handler_pos.distance_to(game.RIM)>3.8 and game.clock>4. and game.rng.randf()<.66:
        var side := signf(p.pos.x-guard.pos.x)
        p.target = guard.pos+Vector2(.72*side,.28)
        p.cut = clampf(p.pos.distance_to(p.target)/4.+.82,1.35,2.6)
        p.task = &"screen"
        game.count("screen_setup")
    else:
        p.target = open_spot(game,p,handler)
        p.task = &"cut" if p.target.distance_to(game.RIM)<3. else &"space"
        p.cut = game.rng.randf_range(1.38,2.85)

func attack(game, p, level: int) -> void:
    if not p.can_act():
        p.target = p.pos
        return
    # Gather beside the rim. A shot starting directly underneath the hoop
    # is likely to strike its underside, even with perfect release timing.
    if not game.clearing and game.clock>1.38 and (p.pos.distance_to(game.RIM)<1.28 or p.pos.y>game.RIM.y+.12):
        p.task = &"finish"
        p.target = game.RIM+Vector2(1.25 if p.pos.x>0. else -1.25,-1.2)
        return
    if p.task==&"set" and not game.clearing:
        if p.intent<=0.: game.wind_up(p)
        return
    var other := pick_pass(game,p,Vector2.ZERO)
    var mate = game.roster[other]
    if game.call>0. and p.team==0 and game.controlled!=p.id:
        var requested = game.roster[game.controlled]
        if lane(game,p.pos,requested.pos,p.team)>.39 or game.call<1.55:
            game.pass_to(p,requested.id)
            game.call = 0.
            return
    if game.clearing:
        p.task = &"clear"
        if game.rules.long_range(mate.pos,game.RIM) and lane(game,p.pos,mate.pos,p.team)>.81:
            game.pass_to(p,other)
        else:
            p.target = game.TOP+Vector2(clampf(p.pos.x,-4.8,4.8),.24)
        return
    var line: Vector2 = game.RIM-p.pos
    var dist := line.length()
    var pressure: float = game.pressure(p)
    if game.clock<1.25 or (dist<2.82 and p.intent<.44 and pressure<.84):
        game.wind_up(p)
        return
    if p.think>0. and p.task in [&"drive",&"probe"]: return
    if game.touches>0 and p.role!=2 and dist>4.3 and dist<8.25 and pressure<.32 and p.intent<.64:
        p.task = &"set"
        p.target = p.pos
        p.intent = .26
        return
    var arc: bool = game.rules.long_range(p.pos,game.RIM)
    var gap := lane(game,p.pos,mate.pos,p.team)
    var pass_value: float = (1.-game.pressure(mate))*.66+minf(gap,1.5)*.26
    if game.touches==0: pass_value += .23
    if gap<.57: pass_value -= .64
    if dist>9.: pass_value += .32
    var quality: float = game.rules.SKILLS[p.role][2 if arc else 1]-pressure*.7
    if arc and p.role==1: quality += .21
    if dist<4.: quality += .18
    if dist>8.4: quality -= .28
    if p.intent<=0.:
        var roll: float = game.rng.randf()
        if game.touches<4 and pass_value>quality+.09 and roll<.72 and gap>game.rng.randf_range(.38,.66):
            game.pass_to(p,other)
            return
        if (quality>.51 and roll>.24) or game.clock<3. or (game.touches>0 and roll<.38 and dist<7.9):
            if dist>3.9 and game.clock>2. and p.speed>2.3 and game.rng.randf()<.54:
                p.task = &"set"
                p.target = p.pos
                p.intent = .265
            else: game.wind_up(p)
            return
        p.intent = game.rng.randf_range(.61,1.15)
    if arc and dist<8.6 and p.role!=2 and pressure<.55 and game.touches>0:
        p.task = &"probe"
        p.target = p.pos
        return
    var guard = game.roster[nearest(game,p.pos,1-p.team)]
    var side: float = signf(p.pos.x-guard.pos.x)
    if side==0.: side = p.hand
    var drive := line.normalized()
    var dodge := Vector2(drive.y,-drive.x)*side
    if pressure>.27 and p.hand!=side and game.rng.randf()<.72:
        p.change_hand()
        game.count("cross")
    p.task = &"drive"
    p.target = game.rules.clamp_player(p.pos+drive*2.14+dodge*(1.92 if pressure>.34 else .42))

func defend(game, p, level: int, handler: int) -> void:
    var mark = game.roster[(1-p.team)*3+p.role]
    if p.think>0. and p.task in [&"guard",&"help",&"recover",&"deny"]: return
    p.assigned = mark.id
    var gap: float = p.pos.distance_to(mark.pos)
    var close: bool = mark.id==handler
    var line: Vector2 = game.RIM-mark.pos
    var distance := clampf(line.length()*.16,.58,1.25)
    if close:
        distance += .26 if mark.speed>3.4 else -.17
        if mark.move==&"shoot": distance = .64
    else: distance = minf(1.65,line.length()*.31)
    p.target = mark.pos.move_toward(game.RIM,distance)+mark.velocity*(.09+.025*level)
    p.task = &"recover" if gap>2.78 else &"guard"
    if not close and handler>=0:
        var holder = game.roster[handler]
        var first = game.roster[p.team*3+holder.role]
        var collapse: bool = holder.pos.distance_to(game.RIM)<4.85 and first.pos.distance_to(holder.pos)>1.59
        if collapse and p.id==nearest(game,holder.pos,p.team,first.id):
            p.task = &"help"
            p.target = holder.pos.move_toward(game.RIM,.86)
            game.count("help")
        elif game.roster[p.team*3+(p.role+1)%3].task==&"help":
            p.target = p.target.lerp(game.RIM,.32)
        elif mark.pos.distance_to(holder.pos)>3.:
            p.target = p.target.lerp(mark.pos.move_toward(holder.pos,.76),.45)
    if handler<0 and game.ball.receiver>=0:
        var at: Vector2 = game.flat(game.ball.position)
        var aim: Vector2 = at+game.flat(game.ball.velocity)*.13
        if p.pos.distance_to(aim)<1.95:
            p.target = aim
            p.task = &"deny"
            if p.can_act() and game.rng.randf()<.44+.19*level: game.reach(p)
    if not p.can_act() or handler<0: return
    var owner = game.roster[handler]
    var d: float = p.pos.distance_to(owner.pos)
    if owner.move==&"shoot" and d<1.83 and owner.age>=owner.shot.load-.17:
        if game.rng.randf()<.27+.13*level: p.jump_defense(&"block")
    elif owner.move==&"idle" and d<1.26 and game.flat(game.ball.position).distance_to(p.pos)<1.06:
        if game.rng.randf()<.12+.06*level: game.reach(p)

func board(game, p, at: Vector2) -> void:
    var b = game.ball
    var target: Vector2 = at
    if b.state==game.Ball.State.FLIGHT and b.flight>.05:
        target = game.RIM+Vector2(0.,-.68)
    elif b.velocity.y<0. or b.state==game.Ball.State.LOOSE:
        target += game.flat(b.velocity)*clampf((b.position.y-1.)/maxf(.1,-b.velocity.y),.0,.45)
    var chase := nearest(game,target,p.team)
    var mark = game.roster[(1-p.team)*3+p.role]
    if p.id==chase or p.role==2 or at.distance_to(p.pos)<2.2:
        p.target = target
        p.task = &"board"
        if b.velocity.y<0. and b.position.y<3.95 and b.position.y>1.94 and p.pos.distance_to(target)<1.48:
            p.jump_defense(&"board")
    elif p.team!=game.attack:
        p.target = mark.pos.move_toward(target,.76)
        p.task = &"box"
    else:
        p.target = p.pos.lerp(game.TOP,.31)
        p.task = &"outlet"
