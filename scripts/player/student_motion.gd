extends RefCounted

# A single writer for Kai's skeleton. Native AnimationLibrary tracks, phase-
# locked locomotion, timed transitions and a post-blend ground constraint.
const Feet = preload("res://scripts/player/foot_placement.gd")
var feet := Feet.new()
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
var spine: int
var chest: int
var neck: int
var stride: float
var action_rate := 1.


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
    reset()


func reset() -> void:
    rig.reset_bone_poses()
    feet.reset()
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
        for j in joints.size(): previous[j] = sampled[j]
        start_offset = hip_position
        if next in GAITS and state!=&"land" and state!=&"creep":
            phase = .015
        if next==&"land": phase = 0.
        if next in GAITS and state==&"land": duration=.055
        elapsed = 0.
        fade = duration
    state = next
    clip = CLIPS.get_animation(state if CLIPS.has_animation(state) else &"idle")


func pace_for(speed: float) -> StringName:
    if speed>7.: return &"sprint"
    if speed>4.65: return &"run"
    if speed>2.25: return &"jog"
    if speed>.99: return &"walk"
    return &"amble"


func advance(speed: float, dt: float, grounded: bool, vertical: float, low: bool, floor_distance := INF) -> void:
    if (speed>.14 and emote not in ACTIONS) or low or not grounded or (state==&"talk" and elapsed>=clip.length):
        emote = &""
    var next: StringName = &"idle"
    var duration := .16
    if (prev_speed-speed)/dt>20. and prev_speed>3.35 and grounded: brake = .23
    prev_speed = speed
    if not grounded:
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
    transition(next,duration)
    elapsed += dt
    brake = maxf(0.,brake-dt)
    var time := fmod(elapsed,clip.length)
    if state==&"takeoff":
        time = minf(.094 + elapsed*1.6,.52)
    elif state==&"land":
        time = minf(.027+elapsed*2.34,.86)
    elif state in ACTIONS:
        time = minf(clip.length,elapsed*action_rate)
    sample(time,grounded,floor_distance,speed,dt)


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
        gait_pair(&"walk",&"jog",smoothstep(1.55,3.9,speed))
    else:
        gait_pair(&"jog",&"sprint",smoothstep(3.9,8.3,speed))
    stride *= 1.-absf(direction.x)*.19
    var back := -1. if direction.y>.58 else 1.
    phase = fposmod(phase+dt*speed*feet.stride_units_per_metre*back/stride,1.)


func sample(time: float, grounded: bool, floor_distance: float, speed: float, dt: float) -> void:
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
        if walk_weight<1.:
            q = (rest if stepping else clip).rotation_track_interpolate(track,0. if stepping else time)
            if ready>0.: q=q.slerp(touch.rotation_track_interpolate(track,.026),ready)
            if soft>0.: q=q.slerp(rest.rotation_track_interpolate(track,0.),soft)
        if stepping or carry:
            var gait := a.rotation_track_interpolate(track,phase*a.length)
            if weight>0.: gait = gait.slerp(b.rotation_track_interpolate(track,phase*b.length),weight)
            q=gait if walk_weight>=1. else q.slerp(gait,walk_weight)
        if mix<1.: q=previous[j].slerp(q,mix)
        sampled[j]=q.normalized()
        rig.set_bone_pose_rotation(joints[j],sampled[j])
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
    if grounded or ready>0.:
        var bottom := minf(sole_bottom(soles[0]),sole_bottom(soles[1]))
        var lift := 0.
        if (stepping or carry) and speed>2.25:
            lift = maxf(0.,bottom-.018)*.77*walk_weight
        hip_position.y += (.002+lift-bottom)*(1. if grounded else ready)
        rig.set_bone_pose_position(hip,hip_position)
    if grounded:
        hip_position=feet.apply(hip,phase,stride,direction,stepping or carry,state,speed,turn_rate,dt,mix,stop_weight)
    else:
        feet.airborne()


func offset_bone(index: int, angles: Vector3) -> void:
    var q:=rig.get_bone_pose_rotation(index)
    rig.set_bone_pose_rotation(index,(Quaternion.from_euler(angles)*q).normalized())
