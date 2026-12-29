extends RefCounted

# A single writer for Kai's skeleton. Native AnimationLibrary tracks, phase-
# locked locomotion, timed transitions and a post-blend ground constraint.
const Feet = preload("res://scripts/player/foot_placement.gd")
var feet := Feet.new()
var contact := preload("res://scripts/player/contact_motion.gd").new()
const CLIPS: AnimationLibrary = preload("res://assets/animations/student.tres")
const GAITS := [&"amble",&"walk",&"jog",&"run",&"sprint"]
const ACTIONS := [&"reach",&"collect"]
const STRIDES := {&"amble":1.03, &"walk":1.345, &"jog":3.55, &"sprint":4.58, &"creep":1.41}
var state: StringName = &"idle"
var emote: StringName = &""
var phase := 0.0
var elapsed := 0.0
var airborne := 0.0
var fall_speed := 0.0
var landing := 0.0
var impact := 0.0
var joints: Array[int] = []
var previous: Array[Quaternion] = []
var sampled: Array[Quaternion] = []
var start_offset := Vector3.ZERO
var fade := 0.0
var clip: Animation
var rig: Skeleton3D
var hip: int
var hip_position := Vector3.ZERO
var soles: Array[int] = []
var a: Animation
var b: Animation
var weight := 0.
var direction := Vector2.UP
var turn_rate := 0.
var brake := 0.
var prev_speed := 0.
var pivot_phase := 0.
var rotation_bias := 0.
var stop_weight := 0.
var effort := 0.
var chest_phase := 0.
var forward_load := 0.
var spine: int
var chest: int
var neck: int
var stride: float
var action_rate := 1.
var overlay
var preload_jump := 0.
var takeoff_age := 0.
# A deliberate jump keeps the same lead foot across takeoff, apex and descent.
var jumping := false
var drive := 0.
var lead := 1.
var launch_speed := 0.
var leg_weight := 0.
var jump_pitch := PackedFloat32Array()
var jump_yaw := PackedFloat32Array()
var jump_roll := PackedFloat32Array()
var leg_bones: Array[int] = []
var limbs := []
const Pace = preload("res://scripts/world/campus_config.gd")
var sprint_speed := Pace.SPRINT


func bind_rig(skeleton: Skeleton3D) -> void:
    rig = skeleton
    feet.bind(rig)
    spine=rig.find_bone(&"Spine")
    chest=rig.find_bone(&"Chest")
    neck=rig.find_bone(&"Neck")
    clip = CLIPS.get_animation(&"idle")
    hip = rig.find_bone(&"Hips")
    for j in range(1,clip.get_track_count()):
        var key := clip.track_get_path(j).get_subname(0)
        var index := rig.find_bone(key)
        assert(index>=0 and index not in joints, "Missing or duplicate Kai joint "+str(key))
        joints.append(index)
        previous.append(Quaternion.IDENTITY)
        sampled.append(Quaternion.IDENTITY)
        if key in [&"LeftFoot",&"RightFoot"]: soles.append(index)
    jump_pitch.resize(rig.get_bone_count())
    jump_yaw.resize(rig.get_bone_count())
    jump_roll.resize(rig.get_bone_count())
    for side in ["Left","Right"]:
        var chain := [rig.find_bone(side+"UpperLeg"),rig.find_bone(side+"LowerLeg"),
            rig.find_bone(side+"Foot"),rig.find_bone(side+"UpperArm"),rig.find_bone(side+"LowerArm")]
        limbs.append(chain)
        leg_bones.append_array(chain.slice(0,3))
    reset()


func reset() -> void:
    if overlay: overlay.reset()
    jumping = false
    preload_jump = 0.
    takeoff_age = 0.
    rig.reset_bone_poses()
    feet.reset()
    contact.reset()
    state = &"idle"
    emote = &""
    phase = 0.
    elapsed = 0.
    airborne = 0.
    fall_speed = 0.
    landing = 0.
    fade = 0.
    brake = 0.
    prev_speed = 0.
    pivot_phase = 0.
    turn_rate = 0.
    rotation_bias = 0.
    stop_weight = 0.
    effort = 0.
    forward_load = 0.
    direction = Vector2.UP
    clip = CLIPS.get_animation(state)
    sample(0.,true,INF,0.,0.)


func gesture(action: StringName) -> void:
    if action in [&"talk",&"dance"] and emote not in ACTIONS:
        emote = &"" if action==emote else action


func interact(action: StringName, rate: float) -> void:
    assert(action in ACTIONS)
    action_rate = rate
    emote = action


func transition(next: StringName, duration: float) -> void:
    if state==next: return
    # Adjacent speed bands are already continuously blended.
    var seamless := next in GAITS and state in GAITS
    if not seamless:
        # Start the plant from the actual IK-adjusted stride.
        for j in joints.size():
            previous[j] = rig.get_bone_pose_rotation(joints[j]) if jumping and next==&"takeoff" else sampled[j]
        start_offset = hip_position
        if next in GAITS and state!=&"land" and state!=&"creep":
            phase = .015
        if next==&"land": phase = .5 if jumping and lead>0. else 0.
        if next in GAITS and state==&"land": duration=.055
        elapsed = 0.
        fade = duration
    state = next
    clip = CLIPS.get_animation(state if CLIPS.has_animation(state) else &"idle")


func pace_for(speed: float) -> StringName:
    if speed>lerpf(3.9,sprint_speed,.705): return &"sprint"
    if speed>4.65: return &"run"
    if speed>2.25: return &"jog"
    if speed>.99: return &"walk"
    return &"amble"


func advance(speed: float, dt: float, grounded: bool, vertical: float, low: bool, floor_distance := INF) -> void:
    if (speed>.14 and emote not in ACTIONS) or low or not grounded or (state==&"talk" and elapsed>=clip.length):
        emote = &""
    var next: StringName = &"idle"
    var duration := .16
    var acceleration := (speed-prev_speed)/maxf(.0001,dt)
    if acceleration< -20. and prev_speed>3.35 and grounded: brake = .23
    var rush := smoothstep(2.8,sprint_speed,speed)
    effort = lerpf(effort,rush,1.-exp(-dt*(.8 if rush>effort else .46)))
    chest_phase = fmod(chest_phase+dt*lerpf(1.86,4.7,effort),TAU)
    var thrust := smoothstep(3.,25.,acceleration) if grounded and not low and not overlay else 0.
    forward_load = lerpf(forward_load,thrust,1.-exp(-dt*10.))
    prev_speed = speed
    if not overlay and preload_jump>0. and state!=&"takeoff":
        jumping = true
        drive = smoothstep(.5,5.5,speed)
        # The leg coming into contact supports the opposite knee drive.
        lead = 1. if fposmod(phase+.28,1.)<.5 else -1.
        launch_speed = 0.
    if preload_jump>0. and grounded:
        next = &"takeoff"
        duration = .084
        brake = 0.
        landing = 0.
        takeoff_age = 0.
    elif not grounded:
        if airborne<=0.: takeoff_age = 0.
        takeoff_age += dt
        airborne += dt
        fall_speed = maxf(fall_speed,-vertical)
        landing = 0.
        brake = 0.
        if vertical>1.6:
            next = &"takeoff"
            duration = .095
        elif airborne>.055 or state==&"takeoff":
            next = &"air"
            duration = .135
        else:
            next = state
    else:
        if airborne>.11 and fall_speed>2.6:
            impact = clampf((fall_speed-2.)/5.,.23,1.)
            landing = (.115 if speed>1. else .285)*lerpf(.65,1.,impact)
        airborne = 0.
        fall_speed = 0.
        if low:
            landing = 0.
            brake = 0.
            next = &"creep" if speed>.14 else &"crouch"
            duration = .22
        elif emote in ACTIONS:
            next = emote
            duration = .12
            brake = 0.
        elif landing>0.:
            next = &"land"
            duration = .085
            landing -= dt
            if speed>1.: landing = minf(landing,.09)
        elif speed>.14:
            next = pace_for(speed)
            duration = .125
        elif emote!=&"":
            next = emote
            duration = .19
        elif absf(turn_rate)>.35:
            next = &"turn_left" if turn_rate>0. else &"turn_right"
            duration = .105
        elif brake>0.:
            next = &"brake"
            duration = .17
        elif state==&"land":
            duration = .11
    if state in [&"crouch",&"creep"] and (next==&"idle" or next in GAITS): duration = .245
    if next not in [&"takeoff",&"air",&"land"] or overlay: jumping = false
    if jumping:
        # Ease into a two-foot landing when movement is released in mid-air.
        if airborne>0. or next==&"land":
            drive = move_toward(drive,smoothstep(.5,5.5,speed),dt*4.5)
        launch_speed = maxf(launch_speed,vertical)
        if next==&"air": duration = 0.
        if next==&"takeoff": duration = .073
        if next==&"land": duration = .062 if speed>1. else .095
    transition(next,duration)
    elapsed += dt
    brake = maxf(0.,brake-dt)
    var time := fmod(elapsed,clip.length)
    if state==&"takeoff":
        time = preload_jump*.105 if preload_jump>0. else minf(.105+takeoff_age*1.6,.52)
    elif state==&"land":
        time = minf(.027+elapsed*2.34,.86)
    elif state in ACTIONS:
        time = minf(clip.length,elapsed*action_rate)
    if jumping: jump_pose(vertical,floor_distance)
    sample(time,grounded,floor_distance,speed,dt)


func jump_pose(vertical: float, floor_distance: float) -> void:
    # The controller owns the trajectory. Pose by vertical speed so an early
    # landing or a drop off a ledge doesn't replay the takeoff.
    var loading := preload_jump>0.
    var landed := state==&"land"
    var t := clampf(.5-.5*vertical/maxf(.1,launch_speed),0.,1.)
    if loading: t = 0.
    if landed: t = 1.
    var coil := sin(PI*preload_jump) if loading else 0.
    var push := smoothstep(.35,1.,preload_jump) if loading else 1.
    var reach := 1.-smoothstep(.08,.81,floor_distance) if vertical<0. else 0.
    if landed: reach = 1.
    var gather := sin(PI*minf(1.,t*1.04))
    var settle := smoothstep(0.,.075,elapsed)*(1.-smoothstep(.075,.245,elapsed)) if landed else 0.
    var swing := (.62*push+.38*smoothstep(0.,.23,t))*(1.-smoothstep(.18,.9,t))
    var balance := 1.-smoothstep(.065,.23,elapsed) if landed else 1.
    reach *= balance
    leg_weight = lerpf(smoothstep(0.,.28,gather),1.,drive)
    var twist := lead*drive*(.055+.145*gather)*push
    jump_pitch[spine] = -.19*coil-.27*settle-.18*gather-.16*drive-.105*reach
    jump_pitch[neck] = -jump_pitch[spine]*.69
    jump_yaw[hip] = .1*leg_weight+twist*.42
    jump_yaw[spine] = -twist
    jump_yaw[chest] = -.45*twist
    jump_yaw[neck] = .81*twist
    for i in 2:
        var side := 1. if i else -1.
        var front := side==lead
        var leg: Array = limbs[i]
        # Thigh lift, knee flexion and shoe pitch. The trailing heel folds
        # later than the leading knee, then stays up for the first stride.
        var tuck := gather*(1.-.75*reach)
        var still := Vector3(.14,.24,-.05)+Vector3(.60,1.04,-.62)*tuck
        still += Vector3(.21,.065,-.065)*tuck*(1. if front else -1.)
        var run: Vector3
        if front:
            run = Vector3(.36,1.23,-.73).lerp(Vector3(.94,1.48,-.61),push)
            run = run.lerp(Vector3(1.41,1.49,-.38),smoothstep(0.,.41,t))
            run = run.lerp(Vector3(.96,.86,-.12),smoothstep(.36,.82,t))
            run = run.lerp(Vector3(.55,.32,.12),reach)
        else:
            run = Vector3(.43,.63,0.).lerp(Vector3(-.18,.22,-.37),push)
            run = run.lerp(Vector3(-.06,1.28,-1.09),smoothstep(.0,.48,t))
            run = run.lerp(Vector3(.21,1.47,-.87),smoothstep(.43,1.,t))
        var angles := still.lerp(run,drive)
        jump_pitch[leg[0]] = angles.x
        jump_pitch[leg[1]] = -angles.y
        jump_pitch[leg[2]] = angles.y-angles.x+angles.z
        jump_roll[leg[0]] = side*(.069-.048*drive)
        jump_roll[leg[2]] = -jump_roll[leg[0]]
        # Sweep back on the dip, throw elbows up and open for balance.
        var arm := (.86 if front else 1.18)*swing-.55*coil-.12*reach+.51*settle
        var pump := (-.63 if front else 1.04)*(.56*push+.44*gather+.18*reach)
        jump_pitch[leg[3]] = lerpf(arm,pump,drive)
        jump_pitch[leg[4]] = lerpf(.32*swing+.16*settle,.68+.49*gather,drive)
        jump_roll[leg[3]] = side*(.13*coil+(.60-.40*drive)*gather+.28*reach)


# Transform support points measured on the actual trainer mesh, in ankle space.
static func support(t: Transform3D) -> float:
    var bottom := minf((t*Vector3(0,-.081,.052)).y,(t*Vector3(0,-.085,-.035)).y)
    bottom = minf(bottom,(t*Vector3(0,-.090,-.118)).y)
    bottom = minf(bottom,(t*Vector3(0,-.078,-.196)).y)
    return bottom - absf(t.basis.x.y)*.044


func sole_bottom(foot: int) -> float:
    return support(rig.get_bone_global_pose(foot))


func gait_pair(first: StringName, second: StringName, blend: float) -> void:
    a = CLIPS.get_animation(first)
    b = CLIPS.get_animation(second)
    weight = blend
    stride = lerpf(STRIDES[first],STRIDES[second],weight)


func stride_at(speed: float,dt: float) -> void:
    if state==&"creep":
        gait_pair(&"creep",&"creep",0.)
    elif speed<1.55:
        gait_pair(&"amble",&"walk",smoothstep(.75,1.55,speed))
    elif speed<3.9:
        gait_pair(&"walk",&"jog",smoothstep(Pace.WALK,3.9,speed))
    else:
        gait_pair(&"jog",&"sprint",smoothstep(3.9,sprint_speed,speed))
    stride *= 1.-absf(direction.x)*.19
    var back := -1. if direction.y>.58 else 1.
    phase = fposmod(phase+dt*speed*feet.stride_units_per_metre*back/stride,1.)


func sample(time: float, grounded: bool, floor_distance: float, speed: float, dt: float) -> void:
    var last_hip := hip_position.y
    var mix := 1. if fade<=0. else smoothstep(0.,fade,elapsed)
    var rest := CLIPS.get_animation(&"idle")
    var touch := CLIPS.get_animation(&"land")
    var stepping := state in GAITS or state==&"creep"
    var carry := state==&"land" and speed>.14
    var walk_weight := 0.
    var pos := clip.position_track_interpolate(0,time)
    var ready := 1.-smoothstep(.045,.79,floor_distance) if state==&"air" else 0.
    var soft := lerpf(.73,.51,impact) if state==&"land" else ready*.46
    if ready>0.: pos=pos.lerp(touch.position_track_interpolate(0,.026),ready)
    if soft>0.: pos=pos.lerp(rest.position_track_interpolate(0,0.),soft)
    if jumping: pos = rest.position_track_interpolate(0,0.)
    if stepping or carry:
        stride_at(speed,dt)
        # Slow steps fade all the way into the rest pose. Maintain the same
        # normalized phase during pace changes and the first landing step.
        walk_weight = smoothstep(0.,.105,elapsed) if carry else smoothstep(.05,.69,speed)
        if stepping and walk_weight<1.:
            rest = CLIPS.get_animation(&"crouch" if state==&"creep" else &"idle")
            pos=rest.position_track_interpolate(0,0.)
        var gait_pos := a.position_track_interpolate(0,phase*a.length)
        if weight>0.: gait_pos=gait_pos.lerp(b.position_track_interpolate(0,phase*b.length),weight)
        pos=pos.lerp(gait_pos,walk_weight)
    hip_position = start_offset.lerp(pos,mix)
    rig.set_bone_pose_position(hip,hip_position)
    for j in joints.size():
        var track := j+1
        var q: Quaternion
        if not jumping and walk_weight<1.:
            q = (rest if stepping else clip).rotation_track_interpolate(track,0. if stepping else time)
            if ready>0.: q=q.slerp(touch.rotation_track_interpolate(track,.026),ready)
            if soft>0.: q=q.slerp(rest.rotation_track_interpolate(track,0.),soft)
        if jumping and walk_weight<1.:
            var bone := joints[j]
            var offset := Quaternion.from_euler(Vector3(jump_pitch[bone],jump_yaw[bone],jump_roll[bone]))
            if bone in leg_bones:
                q = rest.rotation_track_interpolate(track,0.).slerp(offset,leg_weight)
            else:
                q = offset*rest.rotation_track_interpolate(track,0.)
        if stepping or carry:
            var gait := a.rotation_track_interpolate(track,phase*a.length)
            if weight>0.: gait = gait.slerp(b.rotation_track_interpolate(track,phase*b.length),weight)
            q=gait if walk_weight>=1. else q.slerp(gait,walk_weight)
        if mix<1.: q=previous[j].slerp(q,mix)
        sampled[j]=q.normalized()
        rig.set_bone_pose_rotation(joints[j],sampled[j])
    if overlay: overlay.apply(dt)
    var turn:=clampf(turn_rate*.044,-.6,.6)
    rotation_bias=lerpf(rotation_bias,turn,1.-exp(-dt*13.))
    var decel:=smoothstep(.015,.19,brake)
    stop_weight=lerpf(stop_weight,decel,1.-exp(-dt*23.))
    var twist:=rotation_bias*.49-direction.x*.19
    var tilt:=rotation_bias*smoothstep(.6,6.,speed)*.46
    var pickup:=0.
    if state==&"collect":
        pickup=smoothstep(.015,.24,elapsed)*(1.-smoothstep(.325,.70,elapsed))
    offset_bone(spine,Vector3(-stop_weight*.105-pickup*.34,twist,tilt))
    offset_bone(chest,Vector3(stop_weight*.042-pickup*.15,-twist*.22,tilt*.35))
    offset_bone(neck,Vector3(.05*stop_weight+.1*pickup,twist*.46,-tilt*.54))
    if grounded and not overlay and not jumping and emote==&"":
        var breath := effort*(1.-smoothstep(.15,3.1,speed))*(.57+.43*sin(chest_phase))
        offset_bone(spine,Vector3(-.116*forward_load-.087*breath,0.,0.))
        offset_bone(chest,Vector3(.057*breath,0.,0.))
        offset_bone(neck,Vector3(.081*forward_load+.036*breath,0.,0.))
        for i in 2:
            var s := 1. if i else -1.
            offset_bone(limbs[i][3],Vector3(.048*breath,0.,s*(.13*stop_weight+.057*breath)))
    var dip := .0
    var spacing := .0
    if preload_jump>0.:
        dip = sin(PI*preload_jump)*(.141 if speed<2. else .078)
        offset_bone(spine,Vector3(-dip*.92,0,0))
        offset_bone(neck,Vector3(dip*.68,0,0))
    if jumping and state==&"land":
        dip = (.134-.08*drive)*smoothstep(0.,.075,elapsed)*(1.-smoothstep(.075,.245,elapsed))
    if overlay:
        dip += overlay.compression
        spacing = overlay.widen
        offset_bone(spine,Vector3(.18*overlay.recoil,.16*overlay.contact,.11*overlay.contact))
        offset_bone(chest,Vector3(-overlay.balance*.194,.055*overlay.contact,overlay.contact*.18))
        offset_bone(neck,Vector3(.11*overlay.balance-.11*overlay.recoil,0.,-.123*overlay.contact))
    if contact.duration>0.:
        contact.apply(self,dt)
        dip += contact.dip
        spacing += contact.widen
    if grounded or ready>0.:
        var bottom := minf(sole_bottom(soles[0]),sole_bottom(soles[1]))
        var lift := 0.
        if (stepping or carry) and speed>2.25:
            lift = maxf(0.,bottom-.018)*.77*walk_weight
        hip_position.y += (.002+lift-bottom)*(1. if grounded else ready)
        rig.set_bone_pose_position(hip,hip_position)
    if overlay and overlay.free_height>0. and not grounded:
        # Keep the shoe above the court as the planted leg uncoils, then
        # bring the rig to the predicted contact height before the landing pose.
        var bottom := minf(sole_bottom(soles[0]),sole_bottom(soles[1]))
        var lift := maxf(0.,.002-overlay.free_height*feet.units_per_metre-bottom)
        hip_position.y += lift
        rig.set_bone_pose_position(hip,hip_position)
    if grounded:
        if (overlay or jumping) and feet.previous_height==0. and last_hip>.5: feet.previous_height=last_hip
        # Hand off gait IK to the single-leg finish during the plant.
        var gait_blend: float = mix*(1.-overlay.stride_blend) if overlay else mix
        hip_position=feet.apply(hip,phase,stride,direction,stepping or carry,state,speed,turn_rate,dt,gait_blend,stop_weight,dip,spacing)
        if overlay:
            var clearance := minf(sole_bottom(soles[0]),sole_bottom(soles[1]))
            if clearance<0.:
                hip_position.y -= clearance
                rig.set_bone_pose_position(hip,hip_position)
    else:
        feet.airborne()


func offset_bone(index: int, angles: Vector3) -> void:
    var q:=rig.get_bone_pose_rotation(index)
    rig.set_bone_pose_rotation(index,(Quaternion.from_euler(angles)*q).normalized())
