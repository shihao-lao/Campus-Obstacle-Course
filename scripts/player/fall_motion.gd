extends RefCounted

# Shared by pedestrians and riders. Preserve the exact pose at contact, then
# transfer weight through the pelvis, a folded leg and the supporting hand.
# Replace these local pose curves here if dedicated mocap becomes available.
const Arm = preload("res://scripts/player/arm_reach.gd")
var start: Array[Quaternion] = []
var idle: Array[Quaternion] = []
var hands := []
var start_hip: Vector3
var idle_hip: Vector3
var start_yaw: float
var start_lean: float
var side: float
var energy: float
var head: int
var time := 0.

func begin(actor, sign_x: float, speed: float) -> void:
    side = sign_x
    energy = smoothstep(6.,13.5,speed)
    time = 0.
    start_yaw = actor.rotation.y
    start_lean = actor.rotation.z
    var m = actor.motion
    var rig: Skeleton3D = actor.skeleton
    head = rig.find_bone("Head")
    hands.clear()
    for arm in ["Left","Right"]: hands.append(Arm.new(rig,arm))
    start.clear()
    idle.clear()
    start_hip = rig.get_bone_pose_position(m.hip)
    for i in rig.get_bone_count(): start.append(rig.get_bone_pose_rotation(i))
    m.reset()
    idle_hip = m.hip_position
    for i in rig.get_bone_count():
        idle.append(rig.get_bone_pose_rotation(i))
        rig.set_bone_pose_rotation(i,start[i])
    rig.set_bone_pose_position(m.hip,start_hip)
    actor.blink_clock = actor.blink_interval

func pose(actor, yaw: float, fall: float, rise: float, dt: float) -> void:
    time += dt
    var m = actor.motion
    var rig: Skeleton3D = actor.skeleton
    var mix := smoothstep(0.,.38,fall)
    var finish := smoothstep(.73,1.,rise)
    var drop := smoothstep(.21,.92,fall)
    var roll := smoothstep(.57,1.,fall)*(1.-smoothstep(0.,.32,rise))
    var catch := smoothstep(.18,.59,fall)*(1.-smoothstep(.61,.96,fall))
    var push := smoothstep(.04,.48,rise)
    var kneel := smoothstep(.14,.55,rise)
    var plant := smoothstep(.39,.91,rise)
    var stand := smoothstep(.60,.98,rise)
    var load := sin(PI*smoothstep(.13,.94,rise))
    var breath := sin(time*5.5)*.019*roll
    actor.rotation = Vector3(0.,lerp_angle(start_yaw,yaw,smoothstep(0.,.76,fall)),start_lean*(1.-mix))
    # Blend out steering, pedal and hand IK before applying the new pose.
    for j in m.joints: rig.set_bone_pose_rotation(j,idle[j])
    var hip_pitch := lerpf(-.24,-1.51,drop)*(1.-kneel)
    var twist := -(.58+.16*energy)*roll*side
    rig.set_bone_pose_rotation(m.hip,Quaternion(Vector3.RIGHT,hip_pitch)*Quaternion(Vector3.UP,twist))
    var bend := -.22*(1.-drop)-.065*drop-.235*catch-.51*load+.057*stand
    rig.set_bone_pose_rotation(m.spine,Quaternion.from_euler(Vector3(bend+breath,-.14*side*roll,.13*side*catch)))
    rig.set_bone_pose_rotation(m.chest,Quaternion.from_euler(Vector3(.09*push-.075*catch,.38*side*roll,.08*side*load)))
    rig.set_bone_pose_rotation(m.neck,Quaternion.from_euler(Vector3(.18+.16*load-.11*catch,-.70*side*roll,-.08*side*catch)))
    for i in 2:
        var s := 1. if i else -1.
        var lead := s==side
        var leg = m.feet.legs[i]
        # The top knee folds in first. The other leg trails, then takes
        # weight on the knee as the front foot plants for the push-off.
        var thigh := lerpf(1.06 if lead else .46,.38 if lead else .035,drop)
        var knee := lerpf(1.60 if lead else .92,.84 if lead else .31,drop)
        thigh += (.41 if lead else -.16)*catch
        knee += (.38 if lead else .26)*catch
        thigh = lerpf(thigh,1.68 if lead else .02,kneel)
        knee = lerpf(knee,1.81 if lead else 1.69,push)
        thigh = lerpf(thigh,.17 if lead else -.06,plant)
        knee = lerpf(knee,.32 if lead else .51,plant)
        var spread := s*(.13+.11*catch+.13*load+.15*roll)
        rig.set_bone_pose_rotation(leg.thigh,Quaternion.from_euler(Vector3(thigh,-spread*.52,spread)))
        rig.set_bone_pose_rotation(leg.shin,Quaternion(Vector3.RIGHT,-knee))
        var foot := lerpf(-.38,knee-thigh if lead else .25,kneel)
        rig.set_bone_pose_rotation(leg.foot,Quaternion.from_euler(Vector3(foot,-.08*s,-spread*.5)))
        var arm = hands[i]
        var sweep := lerpf(.58 if lead else .32,1.78 if lead else 1.41,drop)
        sweep += catch*(.81 if lead else .41)
        rig.set_bone_pose_rotation(arm.upper,Quaternion.from_euler(Vector3(sweep*(1.-plant),0.,s*(.48+.32*catch-.21*plant))))
        rig.set_bone_pose_rotation(arm.elbow,Quaternion(Vector3.RIGHT,.45+.56*drop-.49*plant))
    if mix<1. or finish>0.:
        for j in m.joints:
            var q := rig.get_bone_pose_rotation(j)
            if mix<1.: q = start[j].slerp(q,mix)
            if finish>0.: q = q.slerp(idle[j],finish)
            rig.set_bone_pose_rotation(j,q.normalized())
    var hip := start_hip.lerp(Vector3(.045*side*load,.98,-.09*load),mix).lerp(idle_hip,finish)
    rig.set_bone_pose_position(m.hip,hip)
    # Ground support is solved in world space because the avatar scale is
    # nonuniform. During separation the hips retain a short ballistic arc.
    var floor_y: float = actor.global_position.y
    var lowest := support(m,rig)
    var support_weight := smoothstep(.54,.89,fall)*(1.-finish)
    var arc := (.074+.116*energy)*sin(PI*clampf(fall/.63,0.,1.))
    var correction: float = (floor_y+.004-lowest)/actor.scale.y
    var lift := lerpf(arc,correction,smoothstep(.22,.69,fall))
    hip.y += maxf(correction,lift)*(1.-finish)
    if support_weight>0.:
        var pelvis := .175+.31*smoothstep(.02,.43,rise)+.469*smoothstep(.42,.89,rise)
        hip.y = lerpf(hip.y,pelvis,support_weight)
    rig.set_bone_pose_position(m.hip,hip)
    if support_weight>0.:
        for leg in m.feet.legs:
            ground_leg(m,rig,leg,rise,support_weight)
        hip.y += maxf(0.,floor_y+.003-support(m,rig))/actor.scale.y
        rig.set_bone_pose_position(m.hip,hip)
    m.hip_position = hip
    # Keep palms low and spread during impact. The off hand releases first,
    # then the weight-bearing hand follows as the front leg straightens.
    for i in 2:
        var s := 1. if i else -1.
        var lead := s==side
        var reach := smoothstep(.28,.59,fall)*(1.-smoothstep(.30 if lead else .44,.57 if lead else .77,rise))
        if reach>0.:
            hands[i].pole = Vector3(s,.12,.52)
            var palm := Vector3(s*(.355+.07*roll),.053,-.69+.21*push+(.10 if lead else -.075)*roll)
            var target := rig.to_global(palm)
            hands[i].reach_to(target,reach,Vector3.FORWARD)
    actor.animate_face(dt)
    actor.ground_contact(fall>.67 or rise>0.)

func ground_leg(m, rig: Skeleton3D, leg, rise: float, weight: float) -> void:
    var s: float = leg.sign_x
    var lead := side==s
    var draw := smoothstep(.04,.42,rise)
    var straighten := smoothstep(.55,.95,rise)
    var swing := smoothstep(.66,.94,rise)
    var pitch := lerpf(-1.13 if lead else -1.53,0. if lead else -1.18,draw)
    pitch *= 1.-swing
    var bank := s*(1.17 if lead else .93)*(1.-draw)
    var rotation := Basis(Vector3.FORWARD,bank)*Basis(Vector3.RIGHT,pitch)
    var z := lerpf(.63 if lead else .845,-.30 if lead else .40,draw)
    z = lerpf(z,-.042,straighten if lead else swing)
    var x := lerpf(.34 if lead else .20,.207,draw)
    var foot := Vector3(s*lerpf(x,.135,straighten),0.,z)
    foot.y = .004-m.feet.support(Transform3D(rotation,Vector3.ZERO),leg.toe_offset,0.)
    if not lead: foot.y += sin(swing*PI)*.074
    # Guide the knee around the outside of the body while drawing the foot
    # underneath. Prevent the knee passing below the plane of the shin.
    var thigh := rig.get_bone_global_pose(leg.thigh).origin
    var delta := foot-thigh
    var axis := delta.normalized()
    var pole := Vector3(s,.02,-.1).lerp(Vector3(s*.24,0.,-1.),draw)
    var center := thigh.lerp(foot,.5)
    var radius := sqrt(maxf(0.,leg.thigh_len*leg.thigh_len-delta.length_squared()*.25))
    pole = pole.slide(axis).normalized()
    var up := Vector3.UP.slide(axis)
    if center.y+pole.y*radius<.087 and up.length()>.01:
        var elevation := clampf((.087-center.y)/(radius*up.length()),-1.,1.)
        pole = up.normalized()*elevation+pole.slide(up.normalized()).normalized()*sqrt(1.-elevation*elevation)
    leg.pole = pole
    leg.rotation = rotation
    leg.target = foot
    leg.toe_angle = 0.
    var before := [rig.get_bone_pose_rotation(leg.thigh),rig.get_bone_pose_rotation(leg.shin),rig.get_bone_pose_rotation(leg.foot)]
    # Neutralise the source knee so the solver uses this explicit pole.
    rig.set_bone_pose_rotation(leg.shin,Quaternion.IDENTITY)
    m.feet.solve(leg,rig.get_bone_global_pose(m.hip).basis)
    if weight<1.:
        var chain := [leg.thigh,leg.shin,leg.foot]
        for i in 3:
            var q := rig.get_bone_pose_rotation(chain[i])
            rig.set_bone_pose_rotation(chain[i],before[i].slerp(q,weight).normalized())

func support(m, rig: Skeleton3D) -> float:
    var bottom := rig.to_global(rig.get_bone_global_pose(m.hip).origin).y-.127
    var skull := rig.global_transform*rig.get_bone_global_pose(head)
    bottom = minf(bottom,(skull*Vector3(0.,.083,-.021)).y-.106)
    for i in 2:
        var leg = m.feet.legs[i]
        var ankle := rig.global_transform*rig.get_bone_global_pose(leg.foot)
        bottom = minf(bottom,m.feet.support(ankle,leg.toe_offset,0.))
        bottom = minf(bottom,rig.to_global(rig.get_bone_global_pose(leg.shin).origin).y-.065)
        bottom = minf(bottom,rig.to_global(rig.get_bone_global_pose(hands[i].upper).origin).y-.076)
    return bottom
