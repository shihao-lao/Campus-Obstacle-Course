extends RefCounted

# Foot targets in Skeleton3D space (metres). Contact covers a fixed ground
# distance, not a fixed portion of the cycle, so running includes flight.
var rig: Skeleton3D
# The IK solver uses unscaled bone coordinates. Convert world metres once.
var units_per_metre := 1.
# X and Z share the slimmer horizontal scale. Y only controls step heights.
var stride_units_per_metre := 1.
var legs: Array[Leg] = []
var query := PhysicsRayQueryParameters3D.new()
var plant_weight := 0.
var turn_step := 0.
var pivot_weight := 0.
var previous_height := 0.
var old_floor := 0.


class Leg:
    var sign_x: float
    var thigh: int
    var shin: int
    var foot: int
    var toe: int
    var thigh_len: float
    var shin_len: float
    var toe_offset: Vector3
    var ankle: Transform3D
    var offset := 0.
    var slope := Vector3.UP
    var target: Vector3
    var rotation: Basis
    var pole: Vector3
    var toe_angle := 0.

    func _init(rig: Skeleton3D, side: String, bias: float) -> void:
        sign_x=bias
        thigh=rig.find_bone(side+"UpperLeg")
        shin=rig.find_bone(side+"LowerLeg")
        foot=rig.find_bone(side+"Foot")
        toe=rig.find_bone(side+"Toes")
        thigh_len=rig.get_bone_rest(shin).origin.length()
        shin_len=rig.get_bone_rest(foot).origin.length()
        toe_offset=rig.get_bone_rest(toe).origin


func bind(skeleton: Skeleton3D) -> void:
    rig=skeleton
    units_per_metre=1./rig.global_basis.y.length()
    stride_units_per_metre=1./rig.global_basis.z.length()
    legs=[Leg.new(rig,"Left",-1.),Leg.new(rig,"Right",1.)]
    query.collision_mask=5
    query.hit_back_faces=true


func reset() -> void:
    plant_weight=0.
    turn_step=0.
    pivot_weight=0.
    previous_height=0.
    old_floor=rig.global_position.y
    for leg in legs:
        leg.offset=0.
        leg.slope=Vector3.UP


static func support(t: Transform3D, joint: Vector3, toe_angle: float) -> float:
    # The shoe is weighted at the metatarsal. Compute both contact patches
    # after toe flexion; the ball of the foot is shared by the two joints.
    var toe := Basis(Vector3.RIGHT,toe_angle)
    var middle := Vector3(0,-.09,-.116)
    var tip := Vector3(0,-.079,-.19)
    middle=middle.lerp(joint+toe*(middle-joint),.48)
    tip=joint+toe*(tip-joint)
    var bottom := minf((t*Vector3(0,-.08,.054)).y,(t*Vector3(0,-.086,-.029)).y)
    bottom=minf(bottom,minf((t*middle).y,(t*tip).y))
    return bottom-absf(t.basis.x.y)*.041


func probe(leg: Leg, dt: float, floor_change: float) -> void:
    var center := rig.global_transform*Vector3(leg.target.x,0.,leg.target.z-.047)
    query.from=center+Vector3.UP*.31
    query.to=center-Vector3.UP*.33
    var hit := rig.get_world_3d().direct_space_state.intersect_ray(query)
    var y := 0.
    var n := Vector3.UP
    if hit and hit.normal.y>.68:
        y = clampf((hit.position.y-center.y)*units_per_metre,-.235,.235)
        n = (rig.global_basis.transposed()*hit.normal).normalized()
        # Flat ground is already separated from the collision body by its margin.
        if absf(y)<.007 and n.y>.998: y=0.
    leg.offset=lerpf(leg.offset-floor_change,y,1.-exp(-37.*dt)) if dt>0. else y
    leg.offset=clampf(leg.offset,-.23,.23)
    leg.slope=leg.slope.lerp(n,1.-exp(-22.*dt)).normalized()


func stride_target(leg: Leg, period: float, u: float, direction: Vector2, low: bool) -> void:
    var backward := direction.y>.58
    var dir := -direction if backward else direction
    var along := Vector3(dir.x,0.,dir.y)
    if along.length_squared()<.01: along=Vector3.FORWARD
    var lateral := absf(along.x)
    var stance := clampf((.865 if not low else .835)/period,.184,.572)
    var travel := stance*period
    var after := u-stance
    var until := 1.-u
    var blend := 1.
    var phase := u
    if after>0.:
        # Ease in and out on either side of contact. Never drag the planted
        # foot along the ground as the next leg takes the load.
        var roll := minf(.155,(1.-stance)*.35)
        blend=1.-smoothstep(0.,roll,minf(after,until))
        var extra := minf(after,until)*period
        var reach := .144*tanh(extra/.144)/period
        phase=stance+reach if after<until else -reach
    var ratio := clampf(phase/stance,0.,1.)
    var heel := (1.-smoothstep(0.,.29,ratio))*(.11 if low else .31)
    var push := smoothstep(.48,1.,ratio)*(.78 if low else .85)
    var pitch := (heel-push)*(1.-lateral*.74)
    var toe_bend := maxf(0.,-pitch)*.69
    var yaw := atan2(-along.x,-along.z)
    var parallel := Basis(Vector3.UP,yaw*(.68 if lateral<.79 else .31))
    var target_basis := parallel*Basis(Vector3.RIGHT,pitch)
    var pivot := Vector3(0,-.08,.049) if pitch>=0. else Vector3(0,-.089,-.141)
    var compensation := pivot.z-(Basis(Vector3.RIGHT,pitch)*pivot).z
    var dist := phase*period-travel*.422+compensation
    var spacing := .178 if low else .107+.063*lateral
    var foot := Vector3(leg.sign_x*spacing,leg.ankle.origin.y,0.)-along*dist
    foot.z+=along.x*leg.sign_x*.12
    var swing := leg.ankle.origin
    swing.x=lerpf(swing.x,leg.sign_x*spacing,lateral)
    if lateral>.001:
        swing=Vector3(swing.x,swing.y,0.)-along*swing.z
        # Pass in front or behind the planted leg on a side step.
        var cross_over := sin(PI*clampf(after/(1.-stance),0.,1.))
        swing.z-=cross_over*.15*along.x*leg.sign_x
    leg.pole=Vector3(leg.sign_x*.13+along.x*.49,0.,-1.).normalized()
    leg.target=leg.ankle.origin.lerp(swing.lerp(foot,blend),plant_weight)
    leg.rotation=leg.ankle.basis.slerp(target_basis,blend*plant_weight)
    leg.toe_angle=lerpf(leg.toe_angle,toe_bend,blend*plant_weight)
    var clearance := 0.
    if after>0.:
        var arc := sin(PI*after/(1.-stance))
        clearance=(.112 if not low else .089)*arc
        # At speed the heel clears the surface sooner, before swinging
        # forward. Near footfall the ankle is already travelling backwards.
        var flight:=smoothstep(1.52,3.55,period)
        clearance+=flight*.104*(1.-exp(-5.7*arc))*(1.-.56*arc)
    var bottom := support(Transform3D(leg.rotation,Vector3.ZERO),leg.toe_offset,leg.toe_angle)
    var y := maxf(leg.ankle.origin.y,-bottom+.002+clearance)
    y=lerpf(y,-bottom+.002+clearance,blend)
    leg.target.y=lerpf(leg.ankle.origin.y,y,plant_weight)


func solve(leg: Leg, pelvis: Basis) -> void:
    # Analytic two-link IK. Solve in model space, then write parent-relative
    # rotations. The poles keep knees facing forward near full extension.
    var a:=rig.get_bone_global_pose(leg.thigh)
    var b:=rig.get_bone_global_pose(leg.shin)
    var c:=rig.get_bone_global_pose(leg.foot)
    var delta:=leg.target-a.origin
    var axis:=delta.normalized()
    var d:=clampf(delta.length(),.036,leg.thigh_len+leg.shin_len-.0005)
    var reach:=(leg.thigh_len*leg.thigh_len-leg.shin_len*leg.shin_len+d*d)/(2.*d)
    var bend:=sqrt(maxf(0.,leg.thigh_len*leg.thigh_len-reach*reach))
    var authored:=(b.origin-a.origin).slide((c.origin-a.origin).normalized())
    var pole:=leg.pole
    if authored.length()>.018: pole=authored.normalized().lerp(pole,.32*plant_weight)
    var knee:=axis*reach+pole.slide(axis).normalized()*bend
    var thigh_basis:=Basis(Quaternion((b.origin-a.origin).normalized(),knee.normalized()))*a.basis
    var shin_basis:=Basis(Quaternion((c.origin-b.origin).normalized(),(axis*d-knee).normalized()))*b.basis
    rig.set_bone_pose_rotation(leg.thigh,(pelvis.inverse()*thigh_basis).get_rotation_quaternion())
    rig.set_bone_pose_rotation(leg.shin,(thigh_basis.inverse()*shin_basis).get_rotation_quaternion())
    rig.set_bone_pose_rotation(leg.foot,(shin_basis.inverse()*leg.rotation).get_rotation_quaternion())
    rig.set_bone_pose_rotation(leg.toe,Quaternion(Vector3.RIGHT,leg.toe_angle))


func apply(hips: int, phase: float, stride: float, motion: Vector2, stepping: bool,
        state: StringName, speed: float, turn: float, dt: float, blend: float, stop: float, dip := 0., widen := 0.) -> Vector3:
    var pos:=rig.get_bone_pose_position(hips)
    var change:=(rig.global_position.y-old_floor)*units_per_metre
    old_floor=rig.global_position.y
    if absf(change)>.23: change=0.
    plant_weight=smoothstep(.06,.61,speed)*blend if stepping else 0.
    pivot_weight=move_toward(pivot_weight,1. if state in [&"turn_left",&"turn_right"] else 0.,dt*9.)
    turn_step=fposmod(turn_step+dt*clampf(absf(turn)*.47,1.6,2.9),1.)
    var limit:=INF
    var ground:=0.
    for leg in legs:
        leg.ankle=rig.get_bone_global_pose(leg.foot)
        leg.target=leg.ankle.origin
        leg.rotation=leg.ankle.basis
        leg.toe_angle=rig.get_bone_pose_rotation(leg.toe).get_euler().x
        leg.pole=Vector3(.125*leg.sign_x,0.,-1.)
        var shift:=.5 if leg.sign_x>0. else 0.
        if plant_weight>.001:
            stride_target(leg,stride,fposmod(phase+shift,1.),motion,state==&"creep")
        elif pivot_weight>.001:
            var step:=TAU*(turn_step+shift)
            leg.target.y+=.083*maxf(0.,sin(step))*pivot_weight
            leg.target.z+=.061*cos(step)*signf(turn)*pivot_weight
        leg.target.x += leg.sign_x*widen
        probe(leg,dt,change)
        var contact:=1.-smoothstep(.07,.21,leg.target.y-.09)
        var flat:=support(Transform3D(leg.rotation,leg.target),leg.toe_offset,leg.toe_angle)
        var standing:=state in [&"idle",&"crouch",&"talk",&"reach",&"collect"]
        if standing: leg.target.y+=(.002-flat)*blend
        var tilt:=Quaternion(Vector3.UP,leg.slope)
        leg.rotation=Basis(Quaternion.IDENTITY.slerp(tilt,contact))*leg.rotation
        var floor_y:=support(Transform3D(leg.rotation,leg.target),leg.toe_offset,leg.toe_angle)
        leg.target.y+=maxf(leg.offset*contact,.001+leg.offset-floor_y)
        ground+=leg.offset*.5
        var delta:=leg.target-rig.get_bone_global_pose(leg.thigh).origin
        var length:=leg.thigh_len+leg.shin_len-.002
        var vertical:=sqrt(maxf(0.,length*length-delta.x*delta.x-delta.z*delta.z))
        limit=minf(limit,delta.y+vertical)
    var height:=pos.y+clampf(minf(ground,limit),-.19,.19)-.062*stop-dip
    # Do not pass a discontinuous curb height on to the rendered pelvis.
    if previous_height>0. and dt>0.:
        height=clampf(height,previous_height-1.85*dt,previous_height+1.85*dt)
    previous_height=height
    pos.y=height
    rig.set_bone_pose_position(hips,pos)
    var pelvis:=rig.get_bone_global_pose(hips).basis
    for leg in legs: solve(leg,pelvis)
    return pos


func airborne() -> void:
    previous_height=0.
    old_floor=rig.global_position.y
    for leg in legs:
        leg.offset=0.
        leg.slope=Vector3.UP
