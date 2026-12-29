extends RefCounted

const Config = preload("res://scripts/world/campus_config.gd")
const Arm = preload("res://scripts/player/arm_reach.gd")
var hands := []
var reach := PhysicsRayQueryParameters3D.new()
var prepare_weight := 0.
var normal := Vector3.ZERO
var recoil := 0.
var recovery := 0.
var cooldown := 0.
var camera_dip := 0.
var brace := 0.
var impacts := 0
var last_hit := &""

func reset() -> void:
    recoil = 0.
    recovery = 0.
    cooldown = 0.
    camera_dip = 0.
    brace = 0.
    prepare_weight = 0.
    normal = Vector3.ZERO
    last_hit = &""

func respond(player, away: Vector3, velocity: float, kind: StringName) -> void:
    var landing := kind==&"land"
    if cooldown>0. and not landing: return
    impacts += 1
    last_hit = kind
    cooldown = Config.CONTACT_REARM
    var power := smoothstep(Config.FOOT_TOUCH,Config.SPRINT,velocity)
    if landing: power = smoothstep(Config.HARD_LANDING,13.,velocity)
    var strength := .19+.81*power
    var actor = player.model
    actor.motion.contact.react(away,strength,.29+power*.32,landing)
    if velocity<Config.FOOT_BRACE: return
    actor.blink_clock = actor.blink_interval
    actor.motion.emote = &""
    recovery = .075+.15*power
    normal = away
    if not landing and player.is_on_floor():
        recoil = (.48+.83*power)*(.65 if kind==&"person" else 1.)
        if kind==&"wall": brace = .37
    if player.actions:
        var sound := &"tap" if kind==&"bike" else &"fall"
        player.actions.rides.audio.hit(sound,.14+.39*power)

func prepare(player, desired: Vector2, dt: float) -> Vector2:
    cooldown = maxf(0.,cooldown-dt)
    recovery = maxf(0.,recovery-dt)
    brace = maxf(0.,brace-dt)
    var sink := .054*smoothstep(0.,.18,recovery)
    camera_dip = lerpf(camera_dip,sink,1.-exp(-dt*20.))
    # Only oppose motion back into the obstacle. Keep sliding and let
    # steering away take effect immediately. move_and_slide sweeps the recoil.
    if recovery>0.:
        var n := Vector2(normal.x,normal.z)
        if n.is_zero_approx():
            desired *= 1.-.38*smoothstep(0.,.15,recovery)
        else:
            var into := desired.dot(n)
            var minimum := recoil
            if into<minimum: desired += n*(minimum-into)
    recoil = move_toward(recoil,0.,dt*7.7)
    if player.actions:
        desired = player.actions.rides.reactions.walk_contact(player.actions.rides,desired,dt)
    if brace<=0.: prepare_weight = 0.
    if desired.length()>Config.FOOT_BRACE and player.is_on_floor() and cooldown<=0.:
        # Lift a leading hand before impact, not after the wrist has gone
        # through the surface. Limit this extra sweep to a short sprint step.
        var travel := Vector3(desired.x,0.,desired.y).normalized()
        var hit := surface(player,player.global_position+Vector3.UP*1.17,travel*.67)
        if not hit.is_empty() and -travel.dot(hit.normal)>.58:
            normal = hit.normal.slide(Vector3.UP).normalized()
            prepare_weight = .85*(1.-smoothstep(.23,.65,reach.from.distance_to(hit.position)))
    return desired

func observe(player: CharacterBody3D, incoming: Vector3, grounded: bool) -> void:
    if not grounded and player.is_on_floor() and -incoming.y>Config.HARD_LANDING:
        respond(player,Vector3.ZERO,-incoming.y,&"land")
        return
    if cooldown>0.: return
    var strongest := Config.FOOT_TOUCH
    var obstacle: KinematicCollision3D
    for i in player.get_slide_collision_count():
        var hit := player.get_slide_collision(i)
        var n := hit.get_normal()
        if absf(n.y)>.36: continue
        var force := -incoming.slide(Vector3.UP).dot(n)
        if force>strongest:
            strongest = force
            obstacle = hit
    if not obstacle: return
    var outward := obstacle.get_normal().slide(Vector3.UP).normalized()
    var bike = player.actions.rides.by_box.get(obstacle.get_collider_shape()) if player.actions else null
    var kind := &"bike" if bike else &"wall"
    respond(player,outward,strongest,kind)
    if bike and strongest>=Config.FOOT_BRACE:
        var rides = player.actions.rides
        rides.reactions.bike_hit(rides,bike,-outward,strongest*.64,obstacle.get_position())

func surface(player, from: Vector3, delta: Vector3) -> Dictionary:
    reach.collision_mask = 5
    reach.from = from
    reach.to = from+delta
    return player.get_world_3d().direct_space_state.intersect_ray(reach)

func plant_hands(player) -> void:
    if brace<=0. and prepare_weight<=0.: return
    var actor = player.model
    var axis: Basis = actor.global_basis.orthonormalized()
    var face := axis.z.dot(normal)
    if face<.28: return
    if hands.is_empty():
        for side in ["Left","Right"]: hands.append(Arm.new(actor.skeleton,side))
    var load := maxf(prepare_weight,smoothstep(.0,.077,.37-brace))*smoothstep(.0,.195,brace) if brace>0. else prepare_weight
    # Only brace against a solid surface at palm height. Do not reach
    # over a bench or into midair at a corner.
    for i in 2:
        var sign_x := 1. if i else -1.
        var at: Vector3 = actor.global_position+axis.x*sign_x*.205+Vector3.UP*(1.19+.047*sign_x)
        var hit := surface(player,at,-axis.z*.59)
        if hit.is_empty() or absf(hit.normal.y)>.45: continue
        var palm: Vector3 = hit.position+hit.normal*.052
        var near := clampf(face-.64*sign_x*axis.x.dot(normal),0.,1.)
        hands[i].reach_to(palm,near*load,Vector3.UP)
