extends "campus_fleet.gd"

const Arm = preload("res://scripts/player/arm_reach.gd")
enum Phase { PARKED, APPROACH, BOARD, RIDE, BRAKE, DISMOUNT, STAGGER, SEPARATE, FALL, DOWN, RISE }
var phase := Phase.PARKED
var age := 0.
var current: Bike
var candidate: Bike
var reactions := preload("res://scripts/world/ride_reactions.gd").new()
var requested := false
var speed := 0.
var steer := 0.
var camera_free := 0.
var pedals := 0.
var message := ""
var message_time := 0.
var hands := []
var fingers := []
@onready var audio = $"../../Sound".ride
var parts := preload("res://scripts/world/ride_parts.gd").new()
var stand := Vector3.ZERO
var side := 1.
var exit_pending := false
var lean := 0.
var grade := 0.
var exertion := 0.
var braking_load := 0.
var initial_roll := 0.
var camera_kick := 0.
var camera_lead := 0.
var balance := preload("res://scripts/world/ride_balance.gd").new()
var cadence := 0.
var cooldown := 0.
var previous_force := 0.
var last_hit := ""
var impacts := 0
var fall_motion := preload("res://scripts/player/fall_motion.gd").new()
var fall_age := 0.
var rest_time := 0.
var body_landed := false
var crash_origin := Vector3.ZERO
var slide_velocity := Vector3.ZERO
var fall_side := 1.
var tumble_yaw := 0.

func _ready() -> void:
    super._ready()
    # The static campus opts out. The moving frame needs the same interpolation
    # as Explorer and its camera, especially when seen broadside above 60 fps.
    parts.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    add_child(parts)
    for label in ["Left","Right"]:
        var hand = Arm.new(player.model.skeleton,label)
        hand.pole = Vector3(-.42 if label=="Left" else .42,-.92,.48)
        hands.append(hand)
        var joints: Array[int] = []
        for digit in ["Index","Middle","Ring","Little"]:
            for segment in [1,2,3]: joints.append(hand.rig.find_bone(label+digit+str(segment)))
        fingers.append(joints)

func change(value: Phase) -> void:
    if phase==value: return
    phase = value
    age = 0.
    if current: current.state = StringName(Phase.keys()[value].to_lower())
    get_parent().hud.queue_redraw()

func hint() -> String:
    match phase:
        Phase.APPROACH: return "走向车侧"
        Phase.BOARD: return "扶起车辆，准备上车" if absf(initial_roll)>.8 else "正在上车"
        Phase.DISMOUNT: return "正在下车"
        Phase.SEPARATE,Phase.FALL: return "失去平衡"
        Phase.DOWN: return "摔倒了，稍等一下"
        Phase.RISE: return "正在起身"
        Phase.BRAKE:
            if exit_pending: return "正在刹停，随后下车"
    if message_time>0.: return message
    if phase==Phase.BRAKE: return "制动中"
    return "刹停下车     W / S  前进 / 倒推     A / D  转向     空格  刹车"

func notify(text: String) -> void:
    message = text
    message_time = 1.6
    get_parent().hud.queue_redraw()

func occupied(at: Vector3, radius := .68) -> bool:
    if get_parent().people.occupied(at,radius): return true
    for host in get_parent().sports.students:
        if host.global_position.distance_squared_to(at)<radius*radius: return true
    for actor in get_parent().court.actors:
        if actor.global_position.distance_squared_to(at)<radius*radius: return true
    return false

# The target's box is disabled only for the crossing check. Approach travel
# itself still collides with the parked frame and all the neighbouring bikes.
func boarding_point(bike: Bike) -> Vector3:
    var axis := Basis(Vector3.UP,bike.heading)
    if occupied(bike.at) or not ground.fits(footprint,Transform3D(axis,bike.at+Vector3.UP*1.02)): return Vector3.INF
    return safe_exit()

func safe_exit(boarding := false) -> Vector3:
    var right := Basis(Vector3.UP,current.heading).x
    var from: Vector3 = player.global_position
    var preferred := signf((from-current.at).dot(right)) if boarding else signf(player.camera.global_basis.x.dot(right))
    if preferred==0.: preferred = 1.
    if boarding and absf(current.roll)>.8: preferred = -signf(current.roll)
    for sign_x in [preferred,-preferred]:
        for radius in [.78,.92,1.08]:
            var spot := ground.floor_at(current.at+right*sign_x*radius,.19,.26)
            if not spot.is_finite() or occupied(spot) or not ground.can_stand(spot): continue
            if not ground.can_stand(current.at,spot-current.at): continue
            if boarding:
                if absf(current.roll)>.8 and sign_x==signf(current.roll): continue
                if (from-current.at).dot(right)*sign_x<-.1: continue
                if not ground.can_stand(from,spot-from): continue
                if occupied(from.lerp(spot,.5),.55): continue
            return spot
    return Vector3.INF

func mount(bike: Bike) -> void:
    if current or not bike.rideable or nearest()!=bike: return
    bike.checkpoint()
    current = bike
    bike.box.disabled = true
    stand = safe_exit(true) if boarding_point(bike).is_finite() else Vector3.INF
    bike.box.disabled = false
    if not stand.is_finite():
        current = null
        candidate = null
        player.action_hint.emit("这侧没有落脚空间，请绕到车的另一侧")
        get_parent().delay = .6
        return
    side = signf((stand-bike.at).dot(Basis(Vector3.UP,bike.heading).x))
    initial_roll = bike.roll
    candidate = null
    cooldown = 0.
    balance.reset()
    player.contacts.reset()
    player.model.motion.contact.reset()
    speed = 0.
    steer = 0.
    pedals = 0.
    cadence = 0.
    lean = 0.
    grade = 0.
    exertion = 0.
    braking_load = 0.
    exit_pending = false
    message_time = 0.
    camera_free = 0.
    player.velocity = Vector3.ZERO
    player.speed = 0.
    player.aim = false
    player.face_override = bike.heading
    player.jump_queued = false
    player.load_time = 0.
    player.remaining_jump = 0.
    player.grace = 0.
    player.model.motion.emote = &""
    get_parent().requested = false
    get_parent().focus = null
    get_parent().set_prompt("")
    change(Phase.APPROACH)

func approach(dt: float) -> void:
    var d: Vector3 = stand-player.global_position
    if age>Config.APPROACH_TIMEOUT or occupied(stand) or occupied(current.at):
        leave(true)
        player.action_hint.emit("上车通道受阻，请靠近车侧")
        return
    var wish: Vector2 = Vector2(d.x,d.z).rotated(player.yaw)*7./player.walk_speed
    player.travel(wish.limit_length(),false,false,dt)
    if d.length()>.08 or player.speed>.26 or absf(angle_difference(player.model.rotation.y,current.heading))>.09: return
    current.box.disabled = true
    if not boarding_point(current).is_finite() or not ground.can_stand(stand,current.at-stand):
        leave(true)
        player.action_hint.emit("车辆附近空间不足")
        return
    stand = player.global_position
    detach(current)
    current.visual.hide()
    parts.bind(current)
    player.model.get_node("GroundContact").hide()
    player.velocity = Vector3.ZERO
    player.face_override = INF
    change(Phase.BOARD)
    pose(dt,0.)
    parts.reset_physics_interpolation()

func request_exit() -> void:
    if phase in [Phase.RIDE,Phase.BRAKE] and not exit_pending:
        exit_pending = true
        change(Phase.BRAKE)

func leave(relocating := false) -> bool:
    requested = false
    candidate = null
    if not current: return true
    if not current.at.is_finite() or current.at.y< -3. or absf(current.at.x)>485. or absf(current.at.z)>630.:
        current.recover()
    if not relocating and phase!=Phase.DISMOUNT and phase!=Phase.RISE:
        request_exit()
        return false
    if phase==Phase.APPROACH:
        current.box.disabled = false
        current.state = &"fallen" if absf(current.roll)>.8 else &"parked"
    else:
        if phase==Phase.BOARD: current.roll = initial_roll
        if phase>=Phase.SEPARATE: current.roll = fall_side*1.44
        current.visual.show()
        parts.hide()
        current.park()
        index(current)
    speed = 0.
    player.speed = 0.
    player.model.get_node("GroundContact").show()
    player.model.rotation = Vector3(0.,player.model.rotation.y,0.)
    player.model.position = Vector3.ZERO
    player.model.motion.reset()
    player.face_override = INF
    player.target_yaw = player.model.rotation.y
    player.velocity = Vector3.ZERO
    audio.stop()
    current = null
    message_time = 0.
    camera_kick = 0.
    camera_lead = 0.
    balance.reset()
    exit_pending = false
    change(Phase.PARKED)
    get_parent().delay = .16
    get_parent().set_prompt("")
    return true

# Two pavement slabs may meet at a millimetre-wide seam. A ray hitting
# the vertical end face there must not count as a head-on wall. Require
# walkable support on both sides and still sweep the entire vehicle below.
func wheel_floor(at: Vector3, forward: Vector3) -> Vector3:
    var point := ground.floor_at(at,.19,.23)
    if point.is_finite(): return point
    var left := ground.floor_at(at-forward*.006,.19,.23)
    if not left.is_finite(): return Vector3.INF
    var right := ground.floor_at(at+forward*.006,.19,.23)
    if not right.is_finite() or absf(right.y-left.y)>.01: return Vector3.INF
    return left.lerp(right,.5)

func drive(dt: float) -> void:
    age += dt
    cooldown = maxf(0.,cooldown-dt)
    camera_kick *= exp(-dt*12.)
    if not current.at.is_finite() or current.at.y< -3. or absf(current.at.x)>485. or absf(current.at.z)>630.:
        current.recover()
        notify("车辆已回到上次安全位置")
        speed = 0.
    if phase>=Phase.SEPARATE:
        tumble(dt)
        return
    var unsteady := phase==Phase.STAGGER and age<Config.WOBBLE_TIME
    message_time -= dt
    camera_free = maxf(0.,camera_free-dt)
    if phase==Phase.APPROACH:
        approach(dt)
        return
    if phase==Phase.BOARD:
        var t := minf(1.,age/Config.BOARD_TIME)
        current.roll = initial_roll*(1.-smoothstep(0.,.45,t))
        pose(dt,t)
        if t>=1.:
            current.used = true
            audio.hit(&"start",.43)
            change(Phase.RIDE)
        return
    if phase==Phase.DISMOUNT:
        var t := minf(1.,age/Config.DISMOUNT_TIME)
        if occupied(stand) or not ground.can_stand(stand):
            age = 0.
            exit_pending = false
            notify("有人经过，等待空位")
            change(Phase.BOARD)
            age = (1.-t)*Config.BOARD_TIME
            initial_roll = 0.
            return
        pose(dt,1.-t)
        if t>=1.: leave()
        return
    balance.advance(self,dt)
    var spec := current.spec
    var input := float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S))
    var turn := float(Input.is_physical_key_pressed(KEY_A))-float(Input.is_physical_key_pressed(KEY_D))
    if balance.locked(self,input): input = 0.
    if unsteady and input*speed>=0.: input *= smoothstep(.13,Config.WOBBLE_TIME,age)
    var braking := Input.is_physical_key_pressed(KEY_SPACE) or exit_pending or input*speed<0.
    var target: float = input*(spec.top if input>0. else spec.reverse)
    var rate: float = spec.accel if input>0. else spec.accel*.63
    if input==0.: rate = spec.coast
    if braking:
        target = 0.
        rate = spec.brake
    if not unsteady: change(Phase.BRAKE if braking else Phase.RIDE)
    elif not braking: rate = maxf(rate,4.2)
    var old_speed := speed
    speed = move_toward(speed,target,rate*dt)
    braking_load = lerpf(braking_load,smoothstep(0.,3.,absf(old_speed)) if braking else 0.,1.-exp(-dt*10.))
    exertion = lerpf(exertion,clampf((speed-old_speed)/dt/spec.accel,0.,1.),1.-exp(-dt*8.))
    steer = move_toward(steer,turn if not exit_pending else 0.,dt*(4.3 if current.electric else 6.2))
    var factor := smoothstep(0.,spec.top,absf(speed))
    var yaw_rate := lerpf(spec.turn,spec.fast_turn,factor)
    var yaw := steer*yaw_rate*dt*(-1. if speed<-.02 else 1.)
    if absf(speed)<.3: yaw *= .55
    yaw += balance.yaw_rate*dt
    var axis := Basis(Vector3.UP,current.heading+yaw)
    var frame := Transform3D(axis,current.at+Vector3.UP*1.02)
    if yaw!=0. and ground.fits(footprint,frame):
        current.heading = wrapf(current.heading+yaw,-PI,PI)
    else: axis = Basis(Vector3.UP,current.heading)
    var loop := &""
    if absf(speed)>.11:
        loop = &"coast"
        if input>0.: loop = &"motor" if current.electric else &"chain"
        if braking: loop = &"brake"
        if absf(old_speed)<.11 and cooldown<=0.: audio.hit(&"start",.34)
    audio.update(loop,absf(speed)/spec.top)
    var before := current.at
    var steps := maxi(1,ceili(absf(speed)*dt/.11))
    for n in steps:
        if speed==0.: break
        var path := balance.path(-axis.z*signf(speed))
        var next := wheel_floor(current.at+path*(absf(speed)*dt/steps),-axis.z)
        var body := Transform3D(axis,current.at+Vector3.UP*1.02)
        var hit := ground.sweep_contact(footprint,body,next-current.at) if next.is_finite() else {"normal":axis.z*signf(speed),"point":current.at-axis.z*signf(speed)*.83}
        if hit.is_empty(): hit = reactions.bike_contact(self,next,path)
        if not hit.is_empty():
            collision(hit,dt/steps)
            if phase==Phase.SEPARATE: return
            break
        current.at = next
        current.checkpoint()
    var distance := (current.at-before).dot(-axis.z)
    var spinning: bool = not current.electric and input>0. and not braking and distance>.0001
    cadence = move_toward(cadence,2.+speed*.79+exertion*1.4 if spinning else 0.,dt*31.)
    pedals = fposmod(pedals+cadence*dt,TAU)
    var bank := -steer*Config.LEAN*smoothstep(.4,6.,absf(speed))+balance.lean
    lean = lerpf(lean,bank,1.-exp(-dt*(16. if balance.strength>0. else 8.)))
    var front := ground.floor_at(current.at-axis.z*.54)
    var back := ground.floor_at(current.at+axis.z*.54)
    var tilt := clampf((front.y-back.y)/1.08,-.17,.17) if front.is_finite() and back.is_finite() else 0.
    grade = lerpf(grade,tilt,1.-exp(-dt*13.))
    parts.update(distance,steer*lerpf(Config.BAR_TURN,.10,factor)+balance.bar,pedals)
    camera_lead = lerpf(camera_lead,-steer*factor*Config.CAMERA_LEAD+balance.shoulder*.13,1.-exp(-dt*6.))
    if camera_free<=0.:
        player.yaw = lerp_angle(player.yaw,current.heading,1.-exp(-5.6*dt))
        player.pitch = lerpf(player.pitch,-.19,1.-exp(-3.3*dt))
    pose(dt)
    if phase==Phase.BRAKE and exit_pending and speed==0. and absf(lean)<.04:
        stand = safe_exit()
        if not stand.is_finite():
            exit_pending = false
            notify("两侧空间不足，移到空处再下车")
            return
        side = signf((stand-current.at).dot(axis.x))
        change(Phase.DISMOUNT)

func collision(info: Dictionary, dt: float) -> void:
    var axis := Basis(Vector3.UP,current.heading)
    var travel := balance.path(-axis.z*signf(speed))
    var normal: Vector3 = info.normal.slide(Vector3.UP).normalized()
    if normal.is_zero_approx(): normal = -travel
    if normal.dot(travel)>0.: normal = -normal
    var incoming := absf(speed)
    var cosine := clampf(-normal.dot(travel),0.,1.)
    var tangent := travel.slide(normal)
    var contact: Vector3 = info.point-current.at
    var end_hit := absf(contact.dot(axis.z))>.51
    var other: Bike = by_box.get(info.get("owner"))
    var person: Node3D = info.get("person")
    var weight := 1.
    if other: weight = .88 if other.electric else .76
    elif person: weight = .73
    var intensity := incoming*cosine*weight*(1. if end_hit else .85)
    var scrape := cosine<Config.SCRAPE_COS
    var side_hit := 1. if normal.dot(axis.x)>=0. else -1.
    var pulse := cooldown<=0. or intensity>previous_force+1.5
    # Audio and camera share a cooldown, but a second person or parked
    # vehicle must receive their own reaction during the same scrape.
    if other: reactions.bike_hit(self,other,travel,incoming*cosine,info.point)
    if person: reactions.person_hit(self,person,travel,incoming*cosine)
    if pulse:
        cooldown = Config.IMPACT_GAP
        previous_force = intensity
        impacts += 1
        camera_kick = Config.CAMERA_KICK*clampf(intensity/7.,.12,1.)
        if intensity>=Config.STAGGER_SPEED: player.model.blink_clock = player.model.blink_interval
        last_hit = "scrape" if scrape else "tap"
        audio.update(&"",0.)
        var clip := &"scrape" if scrape else (&"crash" if intensity>=Config.STAGGER_SPEED else &"tap")
        audio.hit(clip,incoming/13.5)
    var grazing := scrape or (cosine<.81 and intensity<Config.FALL_SPEED)
    if grazing:
        speed *= (1.-cosine*cosine)*(.94 if scrape else .65)
        speed = move_toward(speed,0.,dt*3.5)
        var step := tangent*absf(speed)*dt+normal*.007
        var dest := ground.floor_at(current.at+step)
        if dest.is_finite() and ground.fits(footprint,Transform3D(axis,current.at+Vector3.UP*1.02),dest-current.at) and not occupied(dest):
            current.at = dest
        if pulse and not scrape: last_hit = "oblique"
    else:
        speed = 0.
    if not pulse: return
    if intensity>=Config.FALL_SPEED and begin_fall(travel,normal,tangent,incoming):
        last_hit = "crash"
        return
    var stagger := intensity>=Config.STAGGER_SPEED
    balance.hit(normal,intensity,side_hit,signf(-travel.dot(axis.z)),grazing,not person and not other)
    if stagger:
        last_hit = "stagger"
        change(Phase.STAGGER)
        notify("失去平衡，正在稳住车身")
    elif not person:
        notify("侧面擦碰" if scrape else "轻碰，请减速")

func begin_fall(travel: Vector3, normal: Vector3, tangent: Vector3, incoming: float) -> bool:
    var right := Basis(Vector3.UP,current.heading).x
    var preferred := 1. if tangent.dot(right)>=0. else -1.
    # Find a complete swept landing corridor before committing to separation.
    for sign_x in [preferred,-preferred]:
        for reach in [1.25,1.12,.91]:
            var slip: Vector3 = right*sign_x
            var along := tangent*minf(.45,incoming*.034)
            var delta: Vector3 = slip*reach+travel*minf(.26,incoming*.02)+along+normal*maxf(0.,-slip.dot(normal)*2.2)
            var landing := ground.floor_at(current.at+delta)
            if not landing.is_finite() or occupied(landing,.86): continue
            if not ground.can_stand(current.at,landing-current.at) or not ground.can_stand(landing): continue
            var head: Vector3 = slip
            if not ground.can_stand(landing,head*.85):
                head = (slip*.45+normal).normalized()
                if not ground.can_stand(landing,head*.85): continue
            var away := -slip
            # Prefer laying the bike away from the rider. Check the swept
            # envelope out to the handlebar, including nearby parked frames.
            if not ground.fits(footprint,Transform3D(Basis(Vector3.UP,current.heading),current.at+Vector3.UP*1.02),away*.92+normal*maxf(0.,-away.dot(normal))): continue
            crash_origin = current.at
            fall_motion.begin(player.model,sign_x,incoming)
            fall_age = 0.
            rest_time = Config.DOWN_TIME*lerpf(.67,1.06,smoothstep(Config.FALL_SPEED,13.5,incoming))
            body_landed = false
            stand = landing
            tumble_yaw = atan2(-head.x,-head.z)
            slide_velocity = (normal*.13+away*.09+tangent*.19)*incoming
            fall_side = -sign_x
            speed = 0.
            exit_pending = false
            change(Phase.SEPARATE)
            return true
    return false

func tumble(dt: float) -> void:
    fall_age += dt
    var duration := Config.SEPARATE_TIME+Config.FALL_TIME
    var down := minf(1.,fall_age/duration)
    var rise := clampf((fall_age-duration-rest_time)/Config.RISE_TIME,0.,1.)
    if rise>=1.:
        player.global_position = stand
        leave()
        return
    if rise>0.: change(Phase.RISE)
    elif down>=1.: change(Phase.DOWN)
    elif fall_age>=Config.SEPARATE_TIME: change(Phase.FALL)
    if down>=.68 and not body_landed:
        body_landed = true
        camera_kick = -Config.CAMERA_KICK*.69
        audio.hit(&"fall",.54+.25*fall_motion.energy)
        player.model.blink_clock = player.model.blink_interval
        player.model.get_node("GroundContact").show()
    var move := slide_velocity*dt
    var axis := Basis(Vector3.UP,current.heading)
    if not move.is_zero_approx():
        var next := ground.floor_at(current.at+move)
        if next.is_finite() and not occupied(next) and ground.fits(footprint,Transform3D(axis,current.at+Vector3.UP*1.02),move+axis.x*fall_side*.90):
            current.at = next
            current.checkpoint()
        else: slide_velocity = Vector3.ZERO
    slide_velocity = slide_velocity.move_toward(Vector3.ZERO,Config.BIKE_FRICTION*dt)
    current.roll = reactions.tip_angle(fall_age,.50)*fall_side
    parts.global_transform = current.chassis()
    parts.update(move.dot(-axis.z),fall_side*.28*sin(PI*down),pedals)
    # Keep travelling until the first knee/hand contact, then slide to rest.
    var progress := 1.-pow(1.-down,2.25)
    player.global_position = crash_origin.lerp(stand,progress)
    player.speed = 0.
    fall_motion.pose(player.model,tumble_yaw,down,rise,dt)

func pose(dt: float, t := 1.) -> void:
    var transfer := smoothstep(.18,.89,t)
    player.global_position = stand.lerp(current.at,transfer) if t<1. else current.at
    player.speed = absf(speed)
    parts.global_transform = current.chassis(lean,grade)
    if t<1.: parts.update(0.,0.,pedals)
    var actor = player.model
    actor.rotation = Vector3(0.,current.heading,-lean)
    var m = actor.motion
    var rig: Skeleton3D = actor.skeleton
    var upright := current.electric
    if t<1.:
        m.advance(0.,dt,true,0.,false)
    else:
        # Start from the last unmodified animation sample each tick. Using
        # the previous IK result as the next reference accumulates wrist and knee twist.
        for j in m.joints.size():
            rig.set_bone_pose_rotation(m.joints[j],m.sampled[j])
    var lift := sin(PI*transfer)
    var effort := 0. if upright else smoothstep(0.,6.,cadence)
    var rock := .011*effort*cos(pedals)
    var bob := .005*effort*sin(pedals*2.)-.024*absf(grade)
    var support_weight := 1.-smoothstep(.05,1.25,absf(speed))
    balance.foot = move_toward(balance.foot,support_weight,dt*(4.4 if balance.strength>0. else 8.8))
    var stop := balance.foot
    # Slide off the saddle toward the supporting leg. Constrain hip height
    # by Kai's two leg segments at the avatar's actual vertical scale.
    var support = m.feet.legs[1 if side>0. else 0]
    var leg_length: float = (support.thigh_len+support.shin_len)*actor.scale.y
    var rest := Vector3(side*.064,leg_length+.056,-.050 if upright else -.012)
    var height := .055 if upright else .082
    var riding := parts.seat+Vector3(rock+.064*balance.shoulder,height+bob-.031*balance.load,-.032*braking_load-.054*balance.load)
    var sit := rig.to_local(parts.to_global(riding.lerp(rest,stop)))
    var base := rig.get_bone_pose_position(m.hip)
    rig.set_bone_pose_position(m.hip,base.lerp(sit,transfer)+Vector3.UP*lift*.025)
    var bend := lerpf(parts.forward_bend,.22 if upright else .29,stop)
    bend += exertion*(.045 if upright else .075)+braking_load*Config.BRAKE_PITCH+balance.load*.29
    rig.set_bone_pose_rotation(m.hip,Quaternion.IDENTITY)
    var seated := smoothstep(0.,.65,t)
    var sway := balance.shoulder
    rig.set_bone_pose_rotation(m.spine,Quaternion.from_euler(Vector3(-.74*bend*seated,.19*sway,-.31*sway+rock*2.)))
    rig.set_bone_pose_rotation(m.chest,Quaternion.from_euler(Vector3(-.26*bend*seated-.09*balance.load,-.15*sway,-.08*sway)))
    rig.set_bone_pose_rotation(m.neck,Quaternion.from_euler(Vector3((bend-.15)*seated-.19*balance.load,.12*sway,.32*sway)))
    actor.animate_face(dt)
    for i in 2:
        var sign_x := 1. if i else -1.
        var leg = m.feet.legs[i]
        # Anchor the ball of the shoe on the pedal while the ankle flexes.
        var pitch := -.12*effort*sign_x*sin(pedals)
        var foot := Vector3(sign_x*.121,parts.deck_height+.076,-.152)
        if not upright:
            var sole := Basis(Vector3.RIGHT,pitch)
            foot = parts.pads[i].position+Vector3.UP*.0135-actor.scale*(sole*Vector3(0.,-.09,-.092))
        if sign_x==side:
            foot = foot.lerp(Vector3(side*.235,.079,.075),stop)
        var target := rig.to_local(parts.to_global(foot))
        if t<1.:
            var start := rig.get_bone_global_pose(leg.foot).origin
            var weight := smoothstep(.12,.93,t)
            target = start.lerp(target,weight)
            if sign_x==side:
                target.y = lerpf(start.y,target.y,weight)
            if sign_x!=side:
                var arc := sin(PI*weight)
                target += Vector3(0.,.52 if upright else .81,.0 if upright else .31)*arc
                if upright: target.z -= .15*arc
        leg.target = target
        leg.rotation = Basis(Vector3.RIGHT,pitch*(1.-stop if sign_x==side else 1.))
        leg.pole = Vector3(sign_x*.13,0.,-1.)
        if t>=1.:
            rig.set_bone_pose_rotation(leg.thigh,Quaternion.IDENTITY)
            rig.set_bone_pose_rotation(leg.shin,Quaternion.IDENTITY)
        leg.toe_angle = 0.
        m.feet.solve(leg,Basis.IDENTITY)
        var grip: Vector3 = parts.steering*(parts.grip*Vector3(sign_x,1.,1.))
        var reach := smoothstep(.02,.42,t) if sign_x==side else smoothstep(.28,.85,t)
        grasp(i,sign_x,grip,reach)

# Turn palms down across the handlebar and wrap the fingers around it.
func grasp(i: int, sign_x: float, grip: Vector3, weight: float) -> void:
    if weight<=0.: return
    var hand = hands[i]
    var rig: Skeleton3D = hand.rig
    var across := Vector3.RIGHT*sign_x
    var back := Vector3(0.,.91,-.41).normalized()*sign_x
    var palm := parts.steering.basis*Basis(back,across.cross(back),across)
    var wrist := rig.get_bone_global_pose(hand.elbow).basis.inverse()*palm
    hand.rotate_joint(hand.wrist,wrist,weight)
    hand.reach_to(parts.to_global(grip+Vector3(0.,.018,-.004)),weight)
    const CURL := [.56,.85,.50]
    for k in fingers[i].size():
        var joint: int = fingers[i][k]
        var closed := Quaternion(Vector3.FORWARD,sign_x*CURL[k%3])
        rig.set_bone_pose_rotation(joint,rig.get_bone_pose_rotation(joint).slerp(closed,weight))
