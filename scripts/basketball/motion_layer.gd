extends RefCounted

# Motion-only layer: the simulation supplies action time, direction and height.
# These trimmed, in-place tracks never drive the capsule or decide a touch.
const LIB: AnimationLibrary = preload("res://assets/animations/court.tres")
const UPPER := 0
const ARM := 1
const LEG := 2
var rig: Skeleton3D
var indices: Array[int] = []
var mirrors: Array[int] = []
var opposite_indices: Array[int] = []
var masks: Array[int] = []
var pose_cache: Array[Quaternion] = []
var old: Array[Quaternion] = []
var key: StringName = &""
var transition := 1.
var timestamp := 0.
var mirror := false
var weights := Vector3.ZERO
var compression := 0.
var widen := 0.
var contact := 0.
var recoil := 0.
var balance := 0.
var has_pose := false
var vertical_legs := false
var free_height := 0.
var air_weight := 0.
var defense_weight := 0.
var finish_hand := 0.
var knee_weight := 0.
var stride_blend := 0.
var finish_palm := Vector3.ZERO
var legs := []

func _init(skeleton: Skeleton3D) -> void:
    rig = skeleton
    for side in ["Left","Right"]:
        legs.append([rig.find_bone(side+"UpperLeg"),rig.find_bone(side+"LowerLeg"),rig.find_bone(side+"Foot")])
    var reference := LIB.get_animation(&"jumper")
    for i in reference.get_track_count():
        var joint: String = reference.track_get_path(i).get_subname(0)
        var opposite := joint.replace("Left","Right") if joint.begins_with("Left") else joint.replace("Right","Left")
        indices.append(rig.find_bone(joint))
        mirrors.append(rig.find_bone(opposite))
        assert(indices[-1]>=0 and mirrors[-1]>=0)
        var lower := "Leg" in joint or "Foot" in joint
        masks.append(LEG if lower else (ARM if joint.begins_with("Left") or joint.begins_with("Right") else UPPER))
        pose_cache.append(Quaternion.IDENTITY)
        old.append(Quaternion.IDENTITY)
    for bone in mirrors: opposite_indices.append(indices.find(bone))

func reset() -> void:
    key = &""
    has_pose = false
    compression = 0.
    widen = 0.
    balance = 0.
    recoil = 0.
    contact = 0.
    defense_weight = 0.
    stride_blend = 0.
    knee_weight = 0.

func choose(next: StringName, time: float, blend: Vector3, reflected := false) -> void:
    if key!=next or mirror!=reflected:
        if has_pose:
            for i in indices.size(): old[i] = pose_cache[i]
        transition = 0. if has_pose else 1.
        key = next
        mirror = reflected
    timestamp = clampf(time,0.,1.)
    weights = blend

static func jump_phase(p) -> float:
    var flight: float = p.age-p.jump_start
    if flight<=0.: return .32*p.age/p.jump_start
    if flight>=p.jump_span: return .82+.18*(flight-p.jump_span)/maxf(.01,p.duration-p.jump_span-p.jump_start)
    var apex: float = p.shot.ideal-p.jump_start if p.move==&"shoot" else p.jump_span*.5
    if flight<apex: return .32+.23*flight/apex
    return .55+.27*(flight-apex)/maxf(.01,p.jump_span-apex)

func prepare(g,p,dt: float,phase: float) -> void:
    free_height = p.height
    vertical_legs = p.move in [&"board",&"block"]
    air_weight = smoothstep(.0,.09,p.height)
    var owner: bool = g.ball.owner_id==p.id
    var defense: bool = p.team!=g.attack and g.phase==g.Phase.LIVE
    var load := .0
    var width := 0.
    var flip: bool = p.hand<0.
    var low: bool = g.stance and p.id==g.controlled and defense
    var guarding := 1.-smoothstep(2.3,4.9,p.speed)
    if low or p.task==&"guard": guarding = maxf(guarding,.71)
    if p.task in [&"board",&"recover"]: guarding *= .4
    defense_weight = lerpf(defense_weight,guarding if defense else 0.,1.-exp(-dt*17.))
    stride_blend = 0.
    knee_weight = 0.
    var age: float = .4-p.contact_time
    var hit: float = p.contact_force*smoothstep(0.,.082,age)*(1.-smoothstep(.082,.4,age))
    contact = p.contact_side*hit
    recoil = p.contact_front*hit
    balance = lerpf(balance,1. if p.recovery>0. else 0.,1.-exp(-dt*14.))
    if p.move==&"shoot":
        shot_pose(p)
        load = p.windup
    elif p.move in [&"board",&"block"]:
        choose(&"reach",jump_phase(p),Vector3(.7,.72,lerpf(.16,.91,air_weight)))
        load = p.windup
    elif p.move==&"pass":
        choose(&"pass",minf(.5,p.age/.3)+maxf(0.,p.age-.15)*2.08,Vector3(.83,.88,.04))
    elif p.move==&"catch" or g.ball.receiver==p.id:
        var time: float = .5+p.age*3. if p.move==&"catch" else .5-g.ball.flight*1.9
        choose(&"catch",time,Vector3(.69,.76,.05))
        load = .04
    elif p.move==&"reach":
        choose(&"feint",p.age/p.duration,Vector3(.69,.46,.12),flip)
        load = .095*sin(PI*p.age/p.duration)
    elif owner and p.cross_time>0.:
        choose(&"cross",1.-p.cross_time/.34,Vector3(.84,.72,.09),flip)
        load = .081
    elif owner:
        choose(&"drive" if p.speed>2. else &"dribble",fposmod(p.beat+.5,1.),Vector3(.78,.74,.045),flip)
        load = .035+.018*cos(TAU*p.beat)
    elif defense or p.task==&"screen":
        var movement := smoothstep(.45,2.7,p.speed)
        var time: float = phase if movement>.01 else .55+.04*sin(g.elapsed*3.+p.id)
        var intensity := defense_weight if defense else .47
        choose(&"defend",time,Vector3(.68*intensity,.84*intensity,.20*(1.-movement)))
        load = (.098-.044*movement)*intensity
        width = .104*(1.-movement)
        if low:
            load += .052
            width += .044
    elif p.last_speed>p.speed+1.2 and p.speed<2.:
        choose(&"stop",1.-minf(1.,p.last_speed/5.),Vector3(.52,.48,.09))
    elif p.speed<.25 and g.phase==g.Phase.LIVE:
        choose(&"pivot",.5+.4*sin(g.elapsed*1.8+p.id),Vector3(.31,.24,.05))
    else:
        choose(&"",0.,Vector3.ZERO)
    if p.height<.001:
        load += .057*hit
        width += .028*hit
    compression = lerpf(compression,load,1.-exp(-dt*28.))
    widen = lerpf(widen,width,1.-exp(-dt*16.))

func shot_pose(p) -> void:
    var k: StringName = &"jumper"
    if p.shot.kind==&"layup": k = &"tray"
    elif p.shot.kind==&"inside": k = &"close"
    elif p.shot.kind==&"three": k = &"set"
    free_height = p.height
    vertical_legs = k!=&"tray"
    var leg := lerpf(.14 if p.speed>1. else .23,.95,smoothstep(.0,.09,p.height))
    if k==&"tray":
        finish_hand = p.hand
        var t: float = (p.age-p.jump_start)/p.jump_span
        stride_blend = smoothstep(-.31,-.045,t)*(1.-smoothstep(.88,1.20,t))
        knee_weight = smoothstep(-.22,.29,t)*(1.-smoothstep(.48,1.,t))
    choose(k,jump_phase(p),Vector3(.84,.94,leg),p.hand<0.)


func apply_finish_stride() -> void:
    # The captured finish is two-footed. Rotate the shooting thigh forward
    # before push-off, keeping the opposite shoe planted until it rolls off.
    for i in 2:
        var lead := i==int(finish_hand>0.)
        var thigh := .22+(1.09 if lead else -.32)*knee_weight
        var bend := .40+(.98 if lead else .29)*knee_weight
        var ankle := bend-thigh-(.54 if lead else .97)*knee_weight
        var angles := Vector3(thigh,-bend,ankle)
        for j in 3:
            var bone: int = legs[i][j]
            var target := Quaternion(Vector3.RIGHT,angles[j])
            var q := rig.get_bone_pose_rotation(bone)
            rig.set_bone_pose_rotation(bone,q.slerp(target,stride_blend).normalized())


func apply(dt: float) -> void:
    transition = minf(1.,transition+dt*9.5)
    var ease := smoothstep(0.,1.,transition)
    var clip := LIB.get_animation(key) if key!=&"" else null
    var jump := LIB.get_animation(&"vertical") if vertical_legs else null
    for i in indices.size():
        var bone := mirrors[i] if mirror else indices[i]
        var q := rig.get_bone_pose_rotation(bone)
        if clip:
            var target := clip.rotation_track_interpolate(i,timestamp).normalized()
            if jump and masks[i]==LEG:
                target = jump.rotation_track_interpolate(i,timestamp).normalized()
            if mirror: target = Quaternion(target.x,-target.y,-target.z,target.w)
            q = q.slerp(target,weights[masks[i]])
        var index := opposite_indices[i] if mirror else i
        if transition<1.: q = old[index].slerp(q,ease)
        pose_cache[index] = q.normalized()
        rig.set_bone_pose_rotation(bone,pose_cache[index])
    if stride_blend>0.: apply_finish_stride()
    has_pose = true

func finish_arms(p, actor, hands: Array, ball: Vector3, holding: bool) -> void:
    var frame: Basis = actor.global_basis.orthonormalized()
    var main := int(p.hand>0.)
    var lift := smoothstep(p.jump_start-.11,p.shot.ideal,p.age)
    var fingers := Vector3(-p.hand*.13,.04+.61*lift,-1.)
    if holding:
        var pocket := frame*Vector3(p.hand*.09,-.048,.052)
        var palm := pocket.lerp(frame*Vector3(p.hand*.012,-.104,.034),lift)
        finish_palm = frame.transposed()*(ball+palm-actor.global_position)
        hands[main].reach_to(ball+palm,smoothstep(0.,.11,p.age),fingers)
        var guide := smoothstep(.015,.14,p.age)*(1.-smoothstep(p.jump_start-.015,p.jump_start+.16,p.age))
        hands[1-main].reach_to(ball+frame*Vector3(-p.hand*.113,.0,.025),guide)
    elif p.released:
        var elapsed: float = p.age-maxf(p.timing,p.jump_start+.025)
        var follow := smoothstep(0.,.105,elapsed)
        var high := Vector3(p.hand*.22,1.81,-.37)
        var aim: Vector3 = actor.global_position+frame*finish_palm.lerp(high,follow)
        var fade := 1.-smoothstep(.095,.37,elapsed)
        hands[main].reach_to(aim,fade,fingers.lerp(Vector3(-p.hand*.22,.06,-1.),follow))


func arms(p,g,actor,hands: Array) -> void:
    var frame: Basis = actor.global_basis.orthonormalized()
    var center: Vector3 = actor.global_position
    var live: bool = g.phase==g.Phase.LIVE
    var holding: bool = g.ball.owner_id==p.id
    var point: Vector3 = g.ball.global_position
    if p.move==&"shoot" and p.shot.kind==&"layup":
        finish_arms(p,actor,hands,point,holding)
        return
    for hand in 2:
        var side := 1. if hand==1 else -1.
        var wrist: Vector3
        var weight := 0.
        if holding and p.move==&"idle":
            var reach: float = p.dribble_side()*side
            weight = smoothstep(-.15,.55,reach)
            wrist = point+Vector3.UP*.115
            wrist.y = maxf(wrist.y,center.y+.82)
            wrist += frame.x*side*(1.-absf(reach))*.185
        elif holding:
            weight = 1.
            wrist = point+frame.x*(side*.112)+frame.z*.032
            if p.move==&"shoot" and side==p.hand:
                wrist = point+frame.x*side*.06+frame.z*.061-Vector3.UP*.077
        elif p.move==&"pass":
            wrist = center+frame*Vector3(side*.145,1.17,-.57)
            weight = 1.-smoothstep(.22,.39,p.age)
        elif g.ball.receiver==p.id:
            wrist = center+(point-center).limit_length(1.6)
            wrist += frame.x*side*.13
            weight = 1.-smoothstep(.045,.24,g.ball.flight)
        elif p.move==&"shoot":
            var main: bool = side==p.hand
            wrist = center+frame*Vector3(side*.15,1.94 if main else 1.79,-.28)
            weight = (1. if main else .58)*(1.-smoothstep(p.shot.ideal+.04,p.duration-.06,p.age))
        elif p.move in [&"board",&"block"]:
            wrist = center+frame*Vector3(side*.19,1.91,-.302)
            weight = smoothstep(.035,p.jump_start+.06,p.age)*(1.-smoothstep(.52,.79,p.age))
            if p.move==&"board" and point.distance_to(wrist)<.65: wrist = wrist.lerp(point,.69)
        elif p.move==&"reach" and side==p.hand:
            wrist = point
            weight = smoothstep(.02,.12,p.age)*(1.-smoothstep(.27,.45,p.age))
        elif live and p.task==&"screen":
            wrist = center+frame*Vector3(-side*.055,1.06,-.215)
            weight = .93*(1.-smoothstep(.3,2.,p.speed))
        elif live and p.team!=g.attack:
            var high: bool = g.ball.owner_id>=0 and g.roster[g.ball.owner_id].move==&"shoot" and p.pos.distance_to(g.roster[g.ball.owner_id].pos)<2.65
            wrist = center+frame*Vector3(side*.64,1.57 if high else 1.17+.086*sin(g.elapsed*4.+side+p.id),-.29)
            weight = (.81 if g.stance and p.id==g.controlled else .59)*defense_weight
        if weight>.001:
            var fingers := Vector3.ZERO
            if p.move in [&"block",&"board"]: fingers = Vector3(side*.15,1.,-.18)
            elif p.move==&"shoot" and p.released: fingers = Vector3(-side*.2,-.36,-1.)
            elif holding and p.move==&"idle": fingers = Vector3(side*.2,-.3,-1.)
            elif live and p.team!=g.attack: fingers = Vector3(side,.28,-.4)
            hands[hand].reach_to(wrist,weight,fingers)
