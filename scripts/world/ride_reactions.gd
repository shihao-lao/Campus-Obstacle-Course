extends RefCounted

const Config = preload("res://scripts/world/campus_config.gd")
# Only parties to an impact have a live entry. Sleeping bikes keep their
# existing static shape. No timer or continuous physics on the rest.
var knocked := {}
var startled := {}
var person_hits := 0
var near: Array[Node3D] = []
var walkers := {}
var returning := {}
const Response = preload("res://scripts/world/student_response.gd")

static func tip_angle(age: float, duration: float) -> float:
    var t := minf(1.,age/duration)
    var bounce := maxf(0.,age-duration)
    return 1.44*t*t*(1.74-.74*t)-.084*absf(sin(bounce*23.))*exp(-bounce*11.)

func bike_hit(rides, bike, travel: Vector3, force: float, contact := Vector3.INF) -> void:
    if knocked.has(bike) or absf(bike.roll)>.8: return
    var axis := Basis(Vector3.UP,bike.heading)
    var side := 1. if axis.x.dot(travel)>=0. else -1.
    var weight := .72 if bike.electric else 1.
    var shift := travel*clampf((force-1.)*.094*weight,0.,1.2)
    var tip := force>=(6. if bike.electric else 4.)
    var start: Vector3 = bike.at
    var goal := start
    bike.box.disabled = true
    for scale in [1.,.5,.2,0.]:
        var at: Vector3 = rides.ground.floor_at(start+shift*scale)
        if not at.is_finite() or rides.occupied(at): continue
        if rides.ground.fits(rides.footprint,Transform3D(axis,start+Vector3.UP*1.02),at-start):
            goal = at
            break
    var lean: Vector3 = axis.x*side*.95
    if tip and (not rides.ground.fits(rides.footprint,Transform3D(axis,goal+Vector3.UP*1.02),lean) or rides.occupied(goal+lean)):
        tip = false
    var twist := 0.
    if contact.is_finite() and goal!=start:
        # A bump at the wheel has a longer lever than one at the saddle.
        var torque := (contact-start).cross(travel).y
        twist = clampf(torque*force*.044*weight,-.32,.32)
        for u in [.33,.66,1.]:
            var basis := Basis(Vector3.UP,bike.heading+twist*u)
            var frame := Transform3D(basis,start.lerp(goal,u)+Vector3.UP*1.02)
            if not rides.ground.fits(rides.footprint,frame,basis.x*side*.95 if tip else Vector3.ZERO):
                twist = 0.
                break
    rides.detach(bike)
    bike.box.disabled = false
    bike.state = &"sliding"
    var duration := clampf(.27+sqrt(goal.distance_to(start))*.38,.27,.7)
    var tilt := clampf(.61-.017*force,.34,.53) if tip else .0
    knocked[bike] = {"origin":start,"goal":goal,"time":0.,"side":side,"tip":tip,
        "angle":bike.heading,"twist":twist,"slide":duration,"tilt":tilt,
        "sway":clampf(force*.045,.021,.18)}

func blocked(actor: Node3D, at: Vector3) -> bool:
    for other in near:
        if other!=actor and at.distance_squared_to(other.global_position)<.57*.57: return true
    return false

func react(rides, actor, travel: Vector3, force: float, early: bool, riding: bool) -> void:
    var event = startled.get(actor)
    if event and (early or not event.anticipating): return
    if not event:
        event = Response.new(actor,walkers.has(actor))
        if returning.has(actor):
            event.origin = returning[actor].origin
            event.home_yaw = returning[actor].home_yaw
            returning.erase(actor)
        startled[actor] = event
    event.begin(rides,actor,travel,force,early,riding)
    if event.knocked_down and actor.get_parent()==rides.get_parent().court:
        rides.get_parent().court.drop_ball(actor,travel,force)
    if not early:
        person_hits += 1
        rides.get_parent().voices.struck(actor,force,riding,event.knocked_down)
    if riding and not early:
        rides.notify("同学摔倒了，请慢行" if event.knocked_down else "注意行人，请减速")

# The sidestep owns the rig until both feet settle. A conversation can
# interrupt the wait or return walk, but never a fall or the stand-up pose.
func ready_to_talk(actor: Node3D) -> bool:
    var event = startled.get(actor)
    if not event: return true
    if event.time<(event.hold if event.knocked_down else event.duration): return false
    finish_response(actor,event)
    return true

func finish_response(actor: Node3D, event: Response) -> void:
    if not event.walking and actor.global_position.distance_to(event.origin)>.035:
        returning[actor] = event
    event.release(actor)
    startled.erase(actor)

func anticipate(rides, actor, travel: Vector3, speed: float, riding: bool) -> void:
    if speed<Config.FOOT_BRACE or startled.has(actor): return
    var delta: Vector3 = actor.global_position-rides.player.global_position
    var gap := delta.dot(travel)
    var eta := (gap-(1.12 if riding else Config.PERSON_RADIUS))/speed
    if eta<.27 or eta>Config.YIELD_LEAD: return
    if absf(delta.dot(travel.cross(Vector3.UP)))>.76: return
    # A student facing away gets less warning. Keep an actual line of sight.
    if actor.global_basis.z.normalized().dot(travel)<-.58 and eta>.37: return
    if not rides.ground.open_line(actor.global_position+Vector3.UP,rides.player.global_position+Vector3.UP): return
    react(rides,actor,travel,speed,true,riding)

func walk_contact(rides, desired: Vector2, dt: float) -> Vector2:
    if near.is_empty() or desired.is_zero_approx(): return desired
    var velocity := Vector3(desired.x,0.,desired.y)
    var player = rides.player
    for actor in near:
        var delta: Vector3 = actor.global_position-player.global_position
        if absf(delta.y)>.96: continue
        delta.y = 0.
        var distance := delta.length()
        if distance<=.001 or distance>5.: continue
        var n := delta/distance
        var closing := velocity.dot(n)
        if closing<=0.: continue
        var travel := velocity.normalized()
        if distance-closing*dt>Config.PERSON_RADIUS:
            anticipate(rides,actor,travel,velocity.length(),false)
            continue
        if not rides.ground.open_line(actor.global_position+Vector3.UP,player.global_position+Vector3.UP): continue
        var limit := maxf(0.,(distance-Config.PERSON_RADIUS)/dt)
        velocity -= n*maxf(0.,closing-limit)
        # After the first bump a held key contributes only one acceleration
        # step per tick. Don't keep startling someone pinned in a doorway.
        if closing>.7 and (not startled.has(actor) or startled[actor].anticipating):
            react(rides,actor,travel,closing,false,false)
            if closing>=Config.FOOT_TOUCH: player.contacts.respond(player,-n,closing,&"person")
    return Vector2(velocity.x,velocity.z)

func bike_contact(rides, at: Vector3, travel: Vector3) -> Dictionary:
    # Rounded ends and a narrow handlebar corridor. A shoulder passing beside
    # the rear wheel should not count as a full head-on impact.
    for actor in near:
        var delta := actor.global_position-at
        if absf(delta.y)>.82: continue
        delta.y = 0.
        var along := delta.dot(travel)
        if along<0. or along>1.14: continue
        var radial := delta-travel*minf(.58,along)
        if radial.length_squared()>.54*.54: continue
        if not rides.ground.open_line(at+Vector3.UP,actor.global_position+Vector3.UP): continue
        var normal := -radial.normalized() if radial.length_squared()>.00001 else -travel
        return {"normal":normal,"point":actor.global_position,"person":actor}
    return {}

func person_hit(rides, actor: Node3D, travel: Vector3, force: float) -> void:
    react(rides,actor,travel,force,false,true)

func update(rides, dt: float) -> void:
    for bike in knocked.keys():
        var k: Dictionary = knocked[bike]
        k.time += dt
        var t := minf(1.,k.time/k.slide)
        var travel := 1.-pow(1.-t,2.)
        bike.at = k.origin.lerp(k.goal,travel)
        bike.heading = k.angle+k.twist*travel
        bike.roll = k.side*(tip_angle(k.time,k.tilt) if k.tip else k.sway*sin(k.time*16.)*exp(-k.time*6.5))
        bike.visual.global_transform = bike.frame()
        bike.box.global_transform = bike.frame().translated_local(bike.bounds.get_center())
        if t>=1. and k.time>maxf(.67,k.tilt+.32):
            bike.roll = 1.44*k.side if k.tip else 0.
            bike.checkpoint()
            bike.park()
            rides.index(bike)
            knocked.erase(bike)
    var actions = rides.get_parent()
    near.clear()
    walkers.clear()
    var at: Vector3 = rides.player.global_position
    for q in actions.people.roster:
        if not q.enabled or q.riding: continue
        if q.actor.global_position.distance_squared_to(at)>100.: continue
        near.append(q.actor)
        if q.data.has("path"): walkers[q.actor] = true
    for actor in actions.court.actors:
        if actor.global_position.distance_squared_to(at)>100.: continue
        near.append(actor)
        walkers[actor] = true
    for host in actions.sports.students:
        if host.global_position.distance_squared_to(at)<=100.: near.append(host)
    if rides.current and absf(rides.speed)>Config.FOOT_BRACE and rides.phase in [rides.Phase.RIDE,rides.Phase.BRAKE]:
        var travel := Vector3.FORWARD.rotated(Vector3.UP,rides.current.heading)*signf(rides.speed)
        for actor in near:
            if absf(actor.global_position.y-at.y)<.82:
                anticipate(rides,actor,travel,absf(rides.speed),true)
    for actor in returning.keys():
        if at.distance_squared_to(actor.global_position)<8. or actions.people.speaker or actions.sports.active() or actor==actions.voices.speaker: continue
        var event = returning[actor]
        event.time += dt
        if event.time<Config.NPC_COOLDOWN+.43: continue
        event.time = Config.NPC_COOLDOWN
        var home: Vector3 = event.origin-actor.global_position
        if home.length()<.036:
            returning.erase(actor)
        elif not blocked(actor,event.origin) and rides.ground.can_stand(actor.global_position,home):
            # Resume the walk, including foot placement, only once a parked
            # vehicle or standing player has cleared the return corridor.
            returning.erase(actor)
            event.resume(actor)
            startled[actor] = event
    for actor in startled.keys():
        var event = startled[actor]
        if event.update(rides,actor,dt): finish_response(actor,event)

func reset() -> void:
    for actor in startled: startled[actor].release(actor,true)
    for actor in returning: actor.global_position = returning[actor].origin
    returning.clear()
    startled.clear()
    knocked.clear()
    near.clear()
    walkers.clear()
