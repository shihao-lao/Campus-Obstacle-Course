extends RefCounted

# One movement owner per student, from the first sidestep until the normal
# route or idle pose takes over. No tweens or timers survive a session reset.
const Config = preload("res://scripts/world/campus_config.gd")
var origin: Vector3
var goal: Vector3
var home_yaw: float
var parent_yaw: float
var time := 0.
var hold := 0.
var pace := 0.
var walking := false
var anticipating := false
var knocked_down := false
var fall
var fall_yaw := 0.
var duration := 0.
var near_car := false
var surprise := 0.
var reacted := false

func _init(actor, moving: bool) -> void:
    origin = actor.global_position
    home_yaw = actor.rotation.y
    parent_yaw = actor.get_parent_node_3d().global_rotation.y
    walking = moving
    actor.set_meta("yielding",true)

func begin(rides, actor, travel: Vector3, force: float, early: bool, riding: bool) -> void:
    anticipating = early
    near_car = riding
    reacted = false
    surprise = .32 if early else clampf(.24+force*.14,.32,1.)
    time = 0.
    var right := travel.cross(Vector3.UP)
    var from: Vector3 = actor.global_position
    var preferred := 1. if (from-rides.player.global_position).dot(right)>.0 else -1.
    var hard := force>=Config.STAGGER_SPEED and not early
    var side := 1.04 if hard else .79
    var forward := .72 if hard else .23
    if early:
        side = 1.07 if riding else .84
        forward = .11
    elif not riding:
        side *= .81
        forward *= .7
    goal = from
    var sign_x := preferred
    for scale in [1.,.62,.35]:
        for sign_side in [preferred,-preferred]:
            var delta: Vector3 = (right*sign_side*side+travel*forward)*scale
            var end: Vector3 = rides.ground.floor_at(from+delta)
            if not end.is_finite() or rides.reactions.blocked(actor,end): continue
            if not rides.ground.can_stand(from,end-from): continue
            goal = end
            sign_x = sign_side
            break
        if goal!=from: break
    duration = .43 if early else (.51 if hard else .42)
    hold = .88 if early else (1.15 if hard else .79)
    var away := (goal-from).normalized() if goal!=from else travel
    knocked_down = riding and not early and force>=Config.KNOCKDOWN and goal.distance_to(from)>.95
    if knocked_down:
        # Leave room for the head as well as the upright recovery capsule.
        var head := (travel*.88+right*sign_x*.47).normalized()
        knocked_down = rides.ground.can_stand(goal,head*.83) and not rides.reactions.blocked(actor,goal+head*.65)
        fall_yaw = atan2(-head.x,-head.z)-parent_yaw
    actor.blink_clock = actor.blink_interval
    if knocked_down:
        fall = preload("res://scripts/player/fall_motion.gd").new()
        fall.begin(actor,sign_x,force)
        hold = 2.03
    else:
        actor.motion.contact.react(away,.41 if early else clampf(.24+force*.109,.32,1.),.55 if not hard else .82)

func resume(actor) -> void:
    actor.set_meta("yielding",true)
    time = 0.
    hold = 0.
    duration = -1.
    pace = 0.
    anticipating = true
    knocked_down = false

func update(rides, actor, dt: float) -> bool:
    time += dt
    var before: Vector3 = actor.global_position
    var from: Vector3 = rides.player.global_position
    var home := origin-before
    var going_back := time>=hold and not walking
    # A prediction alone is silent. Only react if the runner/rider actually
    # passes the student's shoulder before the evasive movement is over.
    if anticipating and not reacted and duration>0. and time<hold and \
            from.distance_squared_to(before)<(2.56 if near_car else 1.69):
        reacted = true
        rides.get_parent().voices.near_miss(actor,near_car)
    if time<=duration+dt:
        # Acceleration into a sidestep, or immediate momentum transfer on impact.
        var t := minf(1.,time/duration)
        var prev := clampf((time-dt)/duration,0.,1.)
        var blend := smoothstep(0.,1.,t) if anticipating else 1.-pow(1.-t,2.1)
        var prior := smoothstep(0.,1.,prev) if anticipating else 1.-pow(1.-prev,2.1)
        var step := (goal-before)*clampf((blend-prior)/maxf(.00001,1.-prior),0.,1.)
        if step.length_squared()>.00000001: advance(rides,actor,step.limit_length(5.6*dt),from)
    elif going_back and home.length()>.035:
        # Return on foot only when the way has cleared. Don't walk backwards
        # through a stationary player or a newly parked bike.
        pace = move_toward(pace,minf(1.48,home.length()*6.),dt*5.8)
        advance(rides,actor,home.limit_length(pace*dt),from)
        if actor.global_position==before: pace = 0.
    if knocked_down and time<=hold:
        fall.pose(actor,fall_yaw,minf(1.,time/.63),clampf((time-.99)/(hold-.99),0.,1.),dt)
        return false
    var step: Vector3 = (actor.global_position-before).slide(Vector3.UP)
    var speed := step.length()/dt
    var watch: Vector3 = from-actor.global_position
    var facing := home_yaw
    if not going_back and watch.length_squared()>.001:
        facing = atan2(-watch.x,-watch.z)-parent_yaw
    elif speed>.12 and home.length()>.35:
        facing = atan2(-step.x,-step.z)-parent_yaw
    actor.motion.direction = Vector2(step.x,step.z).normalized().rotated(actor.rotation.y+parent_yaw) if speed>.07 else Vector2.UP
    actor.pose(speed,facing,dt,true,0.,false,INF)
    if time<hold and not knocked_down:
        # Let the weight transfer land first, then lift a forearm and look
        # back. Blend out before the walk home takes ownership of the pose.
        var blend := smoothstep(.18,.43,time)*(1.-smoothstep(hold-.33,hold,time))*surprise
        var motion = actor.motion
        motion.offset_bone(motion.neck,Vector3(-.12,.26*sin(time*13.),-.12)*blend)
        motion.offset_bone(motion.chest,Vector3(.09,.14,.035)*blend)
        var arm: Array = motion.limbs[1]
        motion.offset_bone(arm[3],Vector3(.56,-.24,.38)*blend)
        motion.offset_bone(arm[4],Vector3(.85,.14,0.)*blend)
    return time>=hold and (walking or home.length()<.035 or time>=Config.NPC_COOLDOWN)

func advance(rides, actor, step: Vector3, player_at: Vector3) -> void:
    var start: Vector3 = actor.global_position
    var target: Vector3 = rides.ground.floor_at(start+step,.19,.22)
    if not target.is_finite() or rides.reactions.blocked(actor,target): return
    var gap := target.distance_to(player_at)
    if gap<(.92 if rides.current else .62) and gap<start.distance_to(player_at): return
    if rides.ground.can_stand(start,target-start): actor.global_position = target

func release(actor, reset := false) -> void:
    if reset:
        actor.global_position = origin
        actor.rotation.y = home_yaw
        actor.motion.reset()
    actor.motion.direction = Vector2.UP
    actor.remove_meta("yielding")
