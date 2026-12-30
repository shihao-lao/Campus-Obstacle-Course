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
# The five local students keep playing when the user is roaming. Both
# interactive modes run in the same half-court session, with a separate ball.
var playing: bool:
    get: return league.active and league.game.training
var available := false
var decision := 0.
var drill := 0.
var passes := 0
var rest := 0.
var clock := 0.
var passer := -1
var pass_time := 0.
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

func leave() -> void:
    league.leave()

func input(event: InputEventKey) -> bool:
    if event.echo or not event.pressed or not available: return false
    var code := event.physical_keycode if event.physical_keycode else event.keycode
    if code not in [KEY_B,KEY_V] or not player.is_on_floor() or player.crouching: return false
    if not actions.free_walk(): return false
    player.model.motion.emote = &""
    league.enter(League.Game.Mode.PRACTICE if code==KEY_B else League.Game.Mode.MATCH)
    return true

func closest_teammate(p: Vector3) -> int:
    return 0 if location(0).distance_squared_to(p)<location(1).distance_squared_to(p) else 1

func pass_ball(id: int) -> void:
    var target := location(id)+Vector3.UP*1.12
    passer = main.owner_id
    pass_time = .26
    var start := location(passer)+Vector3.UP*1.16
    main.position = start.move_toward(target,.36)
    var duration := clampf(main.position.distance_to(target)/12.,.32,1.3)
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
    if available != inside:
        available = inside
        hud.queue_redraw()
    visible = here.length_squared()<52.*52.
    if not visible: return
    if here.length_squared()<24.*24. and league.actors.size()<6: league.make_team(1)
    clock += dt
    pass_time -= dt
    update_ball(main,dt)
    update_ball(practice,dt)
    update_offense(dt)
    drill -= dt
    if practice.owner_id==PRACTICE and drill<=0. and jumps[PRACTICE]<=0. and not occupied(PRACTICE):
        jumps[PRACTICE] = .58
        drill = randf_range(3.,5.)
    pose_dt += dt
    if pose_dt >= (1./30. if here.length()<23. else .1):
        for i in PLAYER: move_actor(i,pose_dt)
        pose_dt = 0.
    if main.owner_id>=0: handle(main,dt)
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
    var goal := ball.advance(dt)
    if goal: swish(ball.position.z,absf(ball.velocity.y))
    var distance := location(PLAYER).distance_to(ball.position)
    if distance<14.:
        var level := 1./(1.+distance*.25)
        if goal: sound.court_hit(&"net",level)
        elif ball.rim_speed>.88: sound.court_hit(&"rim",level*.68)
        elif ball.board_speed>1.1: sound.court_hit(&"glass",level*.81)
    if ball.impact_speed>1.5: play_bounce(ball,minf(1.,ball.impact_speed/5.))
    if ball.state==Ball.State.PASS and ball.flight<=0.:
        var id := ball.receiver
        if not actors[id].has_meta("yielding") and ball.position.distance_to(location(id)+Vector3.UP*1.12)<1.6:
            ball.take(id)
            decision = randf_range(1.2,2.6)
        else:
            ball.state = Ball.State.LOOSE
            ball.receiver = -1
    if ball.state!=Ball.State.LOOSE: return
    if absf(ball.position.x)>7.6 or absf(ball.position.z)>14.4:
        ball.take(closest_teammate(ball.position) if ball==main else PRACTICE)
        return
    var id := closest_teammate(ball.position) if ball==main else PRACTICE
    if not actors[id].has_meta("yielding") and ball.position.distance_to(location(id))<1.35:
        ball.take(id)
        decision = randf_range(.8,1.9)

func talking(i: int) -> bool:
    var who = actions.people.speaker
    return (who and who.actor==actors[i]) or actions.voices.speaker==actors[i]

func occupied(i: int) -> bool:
    return actors[i].has_meta("yielding") or talking(i)

func update_offense(dt: float) -> void:
    var id := main.owner_id
    if id<0 or jumps[id]>0. or occupied(id): return
    decision -= dt
    if decision<=0.:
        if not occupied(1-id) and (passes==0 or (passes<3 and randf()<.48)):
            pass_ball(1-id)
        else:
            jumps[id] = .58
        decision = randf_range(1.4,3.)

func move_actor(i: int, dt: float) -> void:
    var actor = actors[i]
    if actor.has_meta("yielding"): return
    # Keep the other four students and any ball in flight moving normally.
    if talking(i) and jumps[i]<=0.:
        var offset: Vector3 = location(PLAYER)-actor.position
        actor.pose(0.,atan2(-offset.x,-offset.z),dt,true,0.,false,INF)
        return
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
    var body = actors[id]
    for hand in 2:
        var offset := Vector3(.11 if hand else -.11,height-.025,-.29)
        arms[id][hand].reach_to(body.global_position+body.global_basis.orthonormalized()*offset,1.)

func handle(ball: Ball, dt: float) -> void:
    var id := ball.owner_id
    var body = actors[id]
    var basis: Basis = body.global_basis.orthonormalized()
    var height := 0.
    if id==WARMUP and rest>0.: height = 1.1
    elif jumps[id]>0.: height = 1.54
    if height>0.:
        ball.position = to_local(body.global_position+basis*Vector3(0.,height,-.29))
        pose_hands(id,height)
    else:
        var palm: Vector3 = body.global_position+basis*Vector3(.32,.93,-.28)
        var last_beat := ball.beat
        ball.bounce_hand(dt,to_local(palm),1.)
        if ball.beat<last_beat: play_bounce(ball,1.)
        palm.y -= (1.-ball.position.y)*.3
        arms[id][1].reach_to(palm+Vector3.UP*.12,1.)

func play_bounce(ball: Ball, strength: float) -> void:
    sound.dribble(ball.global_position.distance_to(player.global_position),strength)
