extends Node3D

const Ball = preload("res://scripts/world/basketball.gd")
const Arm = preload("res://scripts/player/arm_reach.gd")
const League = preload("res://scripts/basketball/court_session.gd")
var league := League.new()
const NET = preload("res://shaders/court_net.gdshader")
const NET_SURFACE := 3
var nets: Array[ShaderMaterial] = []
var net_age := [1.,1.]
const PLAYER := 5
const PRACTICE := 3
const WARMUP := 4
const SPOTS := [Vector3(-3,0,6),Vector3(3,0,8),Vector3(-2,0,9),
    Vector3(2,0,-7),Vector3(-7,0,1)]
const COLORS := ["ed5624","f39d25","1761c0","68d5ad","9d65de"]
const GREEN := .68
const WINDOW := .085
const RANGE := Vector2(7.8,14.6)
@onready var actions = get_parent()
@onready var player = actions.player
@onready var hud = actions.hud
@onready var sound = $"../../Sound"
var actors: Array[Node3D] = []
var arms := []
var targets: Array[Vector3] = []
var change := []
var jumps := []
var main := Ball.new()
var practice := Ball.new()
var warmup := Ball.new()
var playing := false
var available := false
var charging := false
# Practice retains a planted set shot when stationary. Jump and finish timing
# use the same profiles as the match, with deterministic aim for drills.
var trainee := League.Game.Hooper.new(0)
var practice_layer
var plant := false
var was_loaded := false
var score := 0
var feedback := ""
var feedback_time := 0.
var call_left := 0.
var decision := 0.
var drill := 0.
var passes := 0
var rest := 0.
var clock := 0.
var passer := -1
var pass_time := 0.
var release_left := 0.
var shot_side := 1.
var pose_dt := 0.

func _ready() -> void:
    var floor_mesh = $"../../BasketballCourts/Courts".find_child("v1190 *",true,false)
    global_transform = floor_mesh.global_transform.orthonormalized()
    nets.resize(2)
    for pattern in ["v1196 *","v1197 *"]:
        var hoop := $"../../BasketballCourts/Courts".find_child(pattern,true,false) as MeshInstance3D
        if not hoop or hoop.mesh.get_surface_count()<=NET_SURFACE: continue
        var id := int(to_local(hoop.global_position).z>0.)
        var material := ShaderMaterial.new()
        material.shader = NET
        hoop.set_surface_override_material(NET_SURFACE,material)
        nets[id] = material
    for i in PLAYER:
        var actor = player.model.duplicate()
        actor.position = SPOTS[i]+Vector3.UP*Ball.FLOOR
        add_child(actor)
        var tee = actor.find_child("CarbonTee",true,false)
        var cloth = tee.get_active_material(0).duplicate()
        cloth.albedo_texture = null
        cloth.albedo_color = Color(COLORS[i])
        tee.set_surface_override_material(0,cloth)
        actors.append(actor)
        targets.append(actor.position)
        change.append(randf_range(.2,1.6))
        jumps.append(0.)
        bind_arms(actor)
    bind_arms(player.model)
    practice_layer = League.Layer.new(player.model.skeleton)
    for ball in [main,practice,warmup]: add_child(ball)
    add_child(league)
    main.take(0)
    practice.take(PRACTICE)
    warmup.take(WARMUP)
    visible = false

func swish(side: float, speed: float) -> void:
    var id := int(side>0.)
    if not nets[id]: return
    net_age[id] = 0.
    nets[id].set_shader_parameter("strength",clampf(speed/5.,.66,1.3))

func animate_nets(dt: float) -> void:
    for i in 2:
        if net_age[i]>=1.: continue
        net_age[i] += dt
        nets[i].set_shader_parameter("age",net_age[i])

func bind_arms(actor) -> void:
    arms.append([Arm.new(actor.skeleton,"Left"),Arm.new(actor.skeleton,"Right")])

func location(id: int) -> Vector3:
    return to_local(player.global_position) if id==PLAYER else actors[id].position

func rim(side: float) -> Vector3:
    return Vector3(0,Ball.RIM.y,side*Ball.RIM.z)

func notice(message: String) -> void:
    feedback = message
    feedback_time = 1.45
    hud.queue_redraw()

func leave() -> void:
    league.leave()
    if not playing: return
    playing = false
    player.model.motion.overlay = null
    charging = false
    release_left = 0.
    call_left = 0.
    pass_time = 0.
    player.aim = false
    player.face_override = INF
    player.jump_queued = false
    actions.requested = false
    if main.last_thrower==PLAYER: main.last_thrower = -1
    if main.owner_id==PLAYER or main.receiver==PLAYER:
        main.owner_id = -1
        main.receiver = -1
        main.state = Ball.State.LOOSE
        main.velocity = Vector3.ZERO
    hud.queue_redraw()

func input(event: InputEventKey) -> bool:
    if event.echo: return playing
    var code := event.physical_keycode if event.physical_keycode else event.keycode
    if not playing:
        if code==KEY_V and event.pressed and available and player.is_on_floor() and not player.crouching:
            league.enter()
            return true
        if code!=KEY_B or not event.pressed or not available or not player.is_on_floor() or player.crouching: return false
        playing = true
        trainee = League.Game.Hooper.new(0)
        practice_layer.reset()
        player.model.motion.overlay = practice_layer
        player.load_time = 0.
        player.model.motion.emote = &""
        actions.set_prompt("")
        actions.requested = false
        player.jump_queued = false
        score = 0
        notice("加入三号场    E 向队友要球")
        return true
    if code==KEY_SPACE and main.owner_id==PLAYER:
        if event.pressed and not charging and player.is_on_floor():
            player.stamina.spend(player.stamina.Rules.SHOT_COST)
            shot_side = 1. if to_local(player.global_position-player.camera.global_basis.z).z>location(PLAYER).z else -1.
            var at := location(PLAYER)
            var speed: Vector3 = global_basis.inverse()*player.velocity
            trainee.pos = Vector2(-at.x*shot_side,at.z*shot_side)
            trainee.velocity = Vector2(-speed.x*shot_side,speed.z*shot_side)
            trainee.shot = League.Game.Shots.select(trainee,League.Game.RIM,league.game.rules)
            plant = player.speed<.36
            if plant and trainee.shot.kind==&"three": trainee.shot.ideal = .8
            if trainee.shot.kind==&"layup":
                trainee.hand = 1. if trainee.pos.x>0. else -1.
                trainee.shot.label = "右手上篮" if trainee.hand>0. else "左手上篮"
            trainee.start(&"shoot",trainee.shot.load+trainee.shot.air+.32)
            trainee.leap(trainee.shot.load,trainee.shot.air,trainee.shot.lift)
            trainee.gather_from = main.position-at
            release_left = 0.
            was_loaded = false
            charging = true
        elif not event.pressed and charging and trainee.timing<0.:
            trainee.timing = trainee.age
            if plant: practice_release()
    elif event.pressed:
        match code:
            KEY_B,KEY_ESCAPE:
                leave()
                hud.announce("离开三号场    本场 %d 分" % score)
            KEY_E:
                if main.owner_id!=PLAYER:
                    call_left = 5.
                    notice("要球中")
            KEY_C:
                if not charging and main.owner_id==PLAYER: trainee.change_hand()
            KEY_Q:
                if main.owner_id==PLAYER:
                    charging = false
                    trainee.start(&"pass",.37)
                    pass_ball(closest_teammate(location(PLAYER)))
                    notice("传给队友")
    return true

# The practice controller uses move_and_slide. Match its semi-implicit
# integration to the same height and flight time as the 3v3 parabola.
func shot_gravity(default_gravity: float) -> float:
    if plant or not was_loaded or trainee.move!=&"shoot": return default_gravity
    return 8.*trainee.jump_height/(trainee.jump_span*trainee.jump_span)

func shot_step(wish: Vector2, velocity: Vector2) -> Vector2:
    if trainee.move!=&"shoot" or trainee.shot.kind!=&"layup": return wish
    if was_loaded: return velocity if not player.is_on_floor() else wish
    var step: Vector2 = trainee.shot.step
    var forward := global_basis*Vector3(-step.x,0.,step.y)*shot_side
    return Vector2(forward.x,forward.z)

func guard_space(velocity: Vector2, dt: float) -> Vector2:
    # Keep practice shot timing and the airborne gather intact. On the
    # ground only remove the part of a drive that would cross another body.
    if charging or not player.is_on_floor() or velocity.is_zero_approx(): return velocity
    for actor in actors:
        var gap: Vector3 = actor.global_position-player.global_position
        if absf(gap.y)>.84: continue
        var axis := Vector2(gap.x,gap.z)
        var distance := axis.length()
        if distance<.001 or distance>.55+velocity.length()*dt: continue
        axis /= distance
        var inward := velocity.dot(axis)
        var permitted := maxf(0.,(distance-.55)/dt)
        if inward<=permitted: continue
        velocity -= axis*(inward-permitted)
        if inward>1.5:
            var push := Vector3(axis.x,0.,axis.y)
            var force := clampf(inward*.118,.18,.65)
            if actor.motion.contact.duration<=0.: actor.motion.contact.react(push,force,.36)
            if player.model.motion.contact.duration<=0.: player.model.motion.contact.react(-push,force*.68,.32)
    return velocity

func practice_release() -> void:
    charging = false
    trainee.released = true
    var goal := rim(shot_side)
    var dir := (goal-main.position).slide(Vector3.UP).normalized()
    var delta: float = trainee.timing-trainee.shot.ideal
    var window := League.Game.Shots.window(trainee,0.)
    var err := 0.
    if absf(delta)>window:
        err = signf(delta)*minf(2.4,.34+(absf(delta)-window)*3.45)
    main.launch(goal+dir*err,trainee.shot.arc+trainee.shot.distance*.066)
    main.points = trainee.shot.points
    passes = 0
    release_left = .32
    var text := "完美出手" if absf(delta)<=window else ("稍早" if delta<0. else "稍晚")
    notice(trainee.shot.label+"  ·  "+text)

func closest_teammate(p: Vector3) -> int:
    return 0 if location(0).distance_squared_to(p)<location(1).distance_squared_to(p) else 1

func pass_ball(id: int) -> void:
    var target := location(id)+Vector3.UP*1.12
    passer = main.owner_id
    pass_time = .26
    var start := location(passer)+Vector3.UP*1.16
    main.position = start.move_toward(target,.36)
    var duration := clampf(main.position.distance_to(target)/12.,.32,1.3)
    if id==PLAYER:
        # Lead the receiver, keeping the pass inside the court.
        var lead: Vector3 = global_basis.inverse()*player.velocity*duration
        target += lead.slide(Vector3.UP)
        target.x = clampf(target.x,-7.4,7.4)
        target.z = clampf(target.z,-14.,14.)
    main.launch(target,duration,id)
    passes += 1

func shoot(ball: Ball, side: float, strength: float) -> void:
    var goal := rim(side)
    var origin := location(ball.owner_id)
    var forward := (goal-origin).slide(Vector3.UP).normalized()
    ball.position = origin+Vector3.UP*1.57+forward*.31
    var dist := ball.position.distance_to(goal)
    var error := strength-GREEN
    if absf(error)>WINDOW:
        goal += forward*signf(error)*(.32+(absf(error)-WINDOW)*minf(dist,8.)*.92)
    ball.launch(goal,.92+dist*.061)
    ball.points = 3 if (rim(side)-origin).slide(Vector3.UP).length()>=6.75 else 2
    if ball==main: passes = 0

func tick(dt: float) -> void:
    var here := location(PLAYER)
    var inside := absf(here.x)<RANGE.x and absf(here.z)<RANGE.y and absf(here.y)<2.5
    if playing and not inside:
        leave()
        hud.announce("已离场    本场 %d 分" % score)
    if available != inside:
        available = inside
        hud.queue_redraw()
    visible = here.length_squared()<52.*52.
    if not visible: return
    if here.length_squared()<24.*24. and league.actors.size()<6: league.make_team(1)
    clock += dt
    feedback_time -= dt
    release_left -= dt
    pass_time -= dt
    call_left -= dt
    if playing:
        trainee.update(dt)
        if charging and trainee.timing<0. and trainee.age>trainee.shot.ideal+.19:
            trainee.timing = trainee.age
        if not charging and not trainee.released and trainee.move==&"shoot": trainee.start(&"idle",0.)
        if charging and not plant and not was_loaded and trainee.age>=trainee.shot.load:
            was_loaded = true
            player.velocity.y = .5*shot_gravity(20.8)*(trainee.jump_span+dt)
        practice_layer.stride_blend = 0.
        practice_layer.vertical_legs = false
        practice_layer.free_height = 0.
        if trainee.move==&"shoot":
            if plant:
                practice_layer.choose(&"set",League.Layer.jump_phase(trainee),Vector3(.67,.77,.14),trainee.hand<0.)
            else:
                practice_layer.shot_pose(trainee)
            practice_layer.compression = trainee.windup*.64 if player.is_on_floor() else 0.
        elif main.owner_id==PLAYER:
            practice_layer.choose(&"dribble",fposmod(main.beat+.5,1.),Vector3(.68,.63,.03),trainee.hand<0.)
            practice_layer.compression = .028
        else:
            practice_layer.choose(&"",0.,Vector3.ZERO)
            practice_layer.compression = 0.
        if charging or release_left>0.:
            var direction: Vector3 = player.global_position-to_global(rim(shot_side))
            player.face_override = atan2(direction.x,direction.z)
        else: player.face_override = INF
        hud.queue_redraw()
    update_ball(main,dt)
    update_ball(practice,dt)
    update_offense(dt)
    drill -= dt
    if practice.owner_id==PRACTICE and drill<=0. and jumps[PRACTICE]<=0. and not actors[PRACTICE].has_meta("yielding"):
        jumps[PRACTICE] = .58
        drill = randf_range(3.,5.)
    pose_dt += dt
    if pose_dt >= (1./30. if here.length()<23. else .1):
        for i in PLAYER: move_actor(i,pose_dt)
        pose_dt = 0.
    if main.owner_id>=0 and main.owner_id!=PLAYER: handle(main,dt)
    if practice.owner_id>=0: handle(practice,dt)
    if warmup.owner_id>=0:
        handle(warmup,dt)
    else:
        warmup.advance(dt)
        if not actors[WARMUP].has_meta("yielding"): warmup.take(WARMUP)

# Leave the hand before a knockdown. Loose balls use the existing bounce and
# pickup rules and cannot be reattached to a hand still supporting a fall.
func drop_ball(actor: Node3D, travel: Vector3, force: float) -> void:
    var id := actors.find(actor)
    if id<0: return
    jumps[id] = 0.
    for ball in [main,practice,warmup]:
        if ball.owner_id!=id: continue
        ball.owner_id = -1
        ball.receiver = -1
        ball.state = Ball.State.LOOSE
        ball.velocity = global_basis.inverse()*travel*minf(force*.21,2.6)+Vector3.UP*.68
        ball.position.y = maxf(ball.position.y,Ball.FLOOR+Ball.R)

func update_ball(ball: Ball, dt: float) -> void:
    if ball.owner_id>=0: return
    var was_shot := ball.state==Ball.State.FLIGHT
    var goal := ball.advance(dt)
    if goal: swish(ball.position.z,absf(ball.velocity.y))
    if goal and ball==main and playing and ball.last_thrower==PLAYER:
        score += ball.points
        notice("命中！    +%d 分" % ball.points)
    var distance := location(PLAYER).distance_to(ball.position)
    if distance<14.:
        var level := 1./(1.+distance*.25)
        if goal: sound.court_hit(&"net",level)
        elif ball.rim_speed>.88: sound.court_hit(&"rim",level*.68)
        elif ball.board_speed>1.1: sound.court_hit(&"glass",level*.81)
    if ball.impact_speed>1.5: play_bounce(ball,minf(1.,ball.impact_speed/5.))
    if ball.state==Ball.State.PASS and ball.flight<=0.:
        var id := ball.receiver
        if (id==PLAYER or not actors[id].has_meta("yielding")) and ball.position.distance_to(location(id)+Vector3.UP*1.12)<1.6:
            ball.take(id)
            if id==PLAYER:
                call_left = 0.
                notice("接球成功")
            decision = randf_range(1.2,2.6)
        else:
            ball.state = Ball.State.LOOSE
            ball.receiver = -1
    if ball.state!=Ball.State.LOOSE: return
    if was_shot and not ball.scored and playing and ball==main and ball.last_thrower==PLAYER:
        notice("未命中    E 捡球 / 要球")
    if absf(ball.position.x)>7.6 or absf(ball.position.z)>14.4:
        ball.take(closest_teammate(ball.position) if ball==main else PRACTICE)
        if playing and ball==main: notice("出界    队友发球")
        return
    if ball==main and playing and call_left>0. and ball.position.distance_to(location(PLAYER))<1.9:
        ball.take(PLAYER)
        call_left = 0.
        notice("捡到篮球")
        return
    var id := closest_teammate(ball.position) if ball==main else PRACTICE
    if not actors[id].has_meta("yielding") and ball.position.distance_to(location(id))<1.35:
        ball.take(id)
        decision = randf_range(.8,1.9)

func update_offense(dt: float) -> void:
    var id := main.owner_id
    if id<0 or id==PLAYER or jumps[id]>0. or actors[id].has_meta("yielding"): return
    decision -= dt
    if call_left>0.:
        pass_ball(PLAYER)
    elif decision<=0.:
        if passes==0 or (passes<3 and randf()<.48):
            pass_ball(1-id)
        else:
            jumps[id] = .58
        decision = randf_range(1.4,3.)

func move_actor(i: int, dt: float) -> void:
    var actor = actors[i]
    if actor.has_meta("yielding"): return
    var ball := main if i<PRACTICE else (practice if i==PRACTICE else warmup)
    var side := -1. if i==PRACTICE else 1.
    change[i] -= dt
    if change[i]<=0.:
        change[i] = randf_range(1.25,3.6)
        targets[i] = SPOTS[i]+Vector3(randf_range(-1.8,1.8),Ball.FLOOR,randf_range(-2.,2.))
        if i==WARMUP:
            targets[i].x = -7.
            rest = randf_range(.3,1.25)
    var dest := targets[i]
    var look := rim(side)
    var defend := i==2
    if defend:
        var mark := main.owner_id if main.owner_id>=0 else 0
        look = location(mark)
        if mark==PLAYER: side = 1. if location(PLAYER).z>=0. else -1.
        dest = look.move_toward(rim(side).slide(Vector3.UP),1.45)
    elif ball.state==Ball.State.LOOSE and (i==PRACTICE or i==closest_teammate(ball.position) and i!=WARMUP):
        dest = ball.position
    elif ball.receiver==i or jumps[i]>0.:
        dest = actor.position
        if ball.receiver==i: look = ball.position
    elif i==WARMUP:
        rest -= dt
        look = location(0)
    dest.y = Ball.FLOOR
    var start: Vector3 = actor.position
    start.y = Ball.FLOOR
    var next := start.move_toward(dest,dt*(.95 if i==WARMUP else 3.25))
    # Keep a shoulder's gap around the handler and other players. Give
    # way along the tangent when cutting past someone already planted.
    if jumps[i]<=0.:
        for j in PLAYER+1:
            if j==i: continue
            var other := location(j)
            if absf(other.y-start.y)>.85: continue
            var gap := (start-other).slide(Vector3.UP)
            var distance := gap.length()
            if distance>=.68 or distance<.001: continue
            var n := gap/distance
            var inward := (start-next).dot(n)
            if inward>0.: next += n*inward
            if distance<.55: next += n*minf(.55-distance,dt*1.8)
    var speed := start.distance_to(next)/dt
    if passer==i and pass_time>0.: look = ball.position
    var facing := start-look if defend or speed<.1 or (passer==i and pass_time>0.) else start-next
    var vertical := 0.
    if jumps[i]>0.:
        var old: float = jumps[i]
        jumps[i] = maxf(0.,old-dt)
        var t: float = .58-jumps[i]
        next.y += 4.9*t*(.58-t)
        vertical = 4.9*(.58-2.*t)
        actor.position = next
        if old>.32 and jumps[i]<=.32 and ball.owner_id==i:
            shoot(ball,side,randf_range(.52,.83))
    actor.position = next
    var delta := next-start
    actor.motion.direction = Vector2(delta.x,delta.z).normalized().rotated(actor.rotation.y) if speed>.07 else Vector2.UP
    actor.pose(speed,atan2(facing.x,facing.z),dt,jumps[i]<=0.,vertical,false,INF)
    if defend:
        for hand in 2:
            arms[i][hand].reach_to(actor.global_position+actor.global_basis.orthonormalized()*Vector3(.65 if hand else -.65,1.42+.14*sin(clock*4.),-.22),.9)
    elif jumps[i]>0. or ball.receiver==i or (passer==i and pass_time>0.):
        pose_hands(i,1.57 if jumps[i]>0. else 1.19)

func pose_hands(id: int, height: float) -> void:
    var body = player.model if id==PLAYER else actors[id]
    for hand in 2:
        var offset := Vector3(.11 if hand else -.11,height-.025,-.29)
        arms[id][hand].reach_to(body.global_position+body.global_basis.orthonormalized()*offset,1.)

func handle(ball: Ball, dt: float) -> void:
    var id := ball.owner_id
    var body = player.model if id==PLAYER else actors[id]
    var basis: Basis = body.global_basis.orthonormalized()
    var height := 0.
    if id==PLAYER and charging: height = lerpf(1.12,1.54,smoothstep(0.,trainee.shot.ideal,trainee.age))
    elif id==WARMUP and rest>0.: height = 1.1
    elif id!=PLAYER and jumps[id]>0.: height = 1.54
    if height>0.:
        var tray: bool = id==PLAYER and charging and trainee.shot.kind==&"layup"
        if tray:
            var at := location(PLAYER)
            var distance := (rim(shot_side)-at).slide(Vector3.UP).length()
            var offset := League.Game.Shots.layup_ball(trainee,distance)
            var target := to_local(body.global_position+basis*offset)
            ball.position = (at+trainee.gather_from).lerp(target,smoothstep(0.,.14,trainee.age))
            practice_layer.finish_arms(trainee,body,arms[id],ball.global_position,true)
        else:
            ball.position = to_local(body.global_position+basis*Vector3(0.,height,-.29))
            pose_hands(id,height)
    else:
        var side := trainee.dribble_side() if id==PLAYER else 1.
        var palm: Vector3 = body.global_position+basis*Vector3(.32*side,.93,-.28)
        var last_beat := ball.beat
        ball.bounce_hand(dt,to_local(palm),player.speed if id==PLAYER else 1.)
        if ball.beat<last_beat: play_bounce(ball,1.)
        palm.y -= (1.-ball.position.y)*.3
        arms[id][int(side>0.)].reach_to(palm+Vector3.UP*.12,1.)

# Applied after the normal gait sampler so it cannot overwrite ball contact.
func after_travel(dt: float) -> void:
    if main.owner_id==PLAYER:
        handle(main,dt)
        # Release from the newly posed hand, even on a very early button-up.
        if charging and trainee.timing>=0. and (plant or trainee.age>=trainee.jump_start+.025):
            practice_release()
    elif trainee.move==&"shoot" and trainee.shot.kind==&"layup" and trainee.released:
        practice_layer.finish_arms(trainee,player.model,arms[PLAYER],main.global_position,false)
    elif release_left>0.: pose_hands(PLAYER,1.69)
    elif main.receiver==PLAYER or (passer==PLAYER and pass_time>0.): pose_hands(PLAYER,1.2)


func play_bounce(ball: Ball, strength: float) -> void:
    sound.dribble(ball.global_position.distance_to(player.global_position),strength)
