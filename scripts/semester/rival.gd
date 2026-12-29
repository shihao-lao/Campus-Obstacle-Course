extends Node3D

const Rules = preload("semester_config.gd")
const Arm = preload("res://scripts/player/arm_reach.gd")
const Fleet = preload("res://scripts/world/campus_fleet.gd")
var bike := preload("res://scripts/world/ride_parts.gd").new()
@onready var term = get_parent()
@onready var actions = term.actions
var rider
var hands := []
var route: Array[Vector2] = []
var leg := -1
var remaining := 0.

func _ready() -> void:
    add_child(bike)

func clear() -> void:
    bike.hide()
    rider = null
    hands.clear()
    route.clear()
    leg = -1

func mount(at: Vector2, toward: Vector2) -> void:
    rider = term.cast.members.kai
    # This is an animated opponent, never an extra F target or a player's vehicle.
    actions.rides.reactions.returning.erase(rider.actor)
    rider.riding = true
    rider.actor.get_node("GroundContact").hide()
    rider.actor.motion.reset()
    if hands.is_empty():
        for side in ["Left","Right"]:
            var hand = Arm.new(rider.actor.skeleton,side)
            hand.pole = Vector3(-.42 if side=="Left" else .42,-.92,.48)
            hands.append(hand)
    bike.bind(Fleet.Bike.new(actions.rides.templates[true]))
    var dir := toward-at
    rider.actor.rotation.y = atan2(-dir.x,-dir.y)
    place(at,0.,1./60.)
    rider.actor.reset_physics_interpolation()
    bike.reset_physics_interpolation()

func dismount() -> void:
    bike.hide()
    route.clear()
    rider.riding = false
    rider.actor.get_node("GroundContact").show()
    rider.actor.motion.reset()

func start_duel(sports) -> void:
    route.clear()
    remaining = 0.
    for p in Rules.SHORTCUT:
        var next: Vector2 = sports.FIELD_CENTER+p.rotated(sports.FIELD_ANGLE)
        if not route.is_empty(): remaining += next.distance_to(route.back())
        route.append(next)
    var start: Vector2 = route.pop_front()
    mount(start,route[0])

func reset_duel() -> void:
    dismount()
    rider.actor.position = rider.home
    rider.actor.rotation.y = rider.yaw
    rider.actor.reset_physics_interpolation()

func chase(dt: float) -> void:
    if leg<0:
        leg = 0
        mount(Rules.CHASE[0][1][0],Rules.CHASE[1][1][0])
        rider.data.stop = Rules.CHASE[0][0]
    if not rider.riding: return
    if not route.is_empty():
        if advance(dt,Rules.ESCAPE_SPEED) and leg==Rules.CHASE.size()-1:
            dismount()
            rider.yaw = rider.actor.rotation.y+PI
            term.hud.announce("阿凯停车了，下车靠近他按 E 取回资料")
        return
    place(Vector2(rider.actor.position.x,rider.actor.position.z),0.,dt)
    if term.is_open() or rider.actor.position.distance_to(actions.player.position)>Rules.APPROACH: return
    leg += 1
    rider.data.stop = Rules.CHASE[leg][0]
    route.assign(Rules.CHASE[leg][1])
    term.hud.announce("阿凯骑走了，追到"+term.Atlas.STOPS[rider.data.stop][0])

func advance(dt: float, speed: float) -> bool:
    var at := Vector2(rider.actor.position.x,rider.actor.position.z)
    var step := speed*dt
    var left := step
    while left>0. and not route.is_empty():
        var to := route[0]-at
        var travel := minf(left,to.length())
        rider.actor.rotation.y = lerp_angle(rider.actor.rotation.y,atan2(-to.x,-to.y),1.-exp(-dt*13.))
        at = at.move_toward(route[0],travel)
        left -= travel
        if at.distance_to(route[0])<.001: route.pop_front()
    remaining = maxf(0.,remaining-step+left)
    place(at,step-left,dt)
    return route.is_empty()

func place(at: Vector2, distance: float, dt: float) -> void:
    var actor = rider.actor
    var point: Vector3 = actions.rides.ground.floor_at(Vector3(at.x,.1,at.y),.28,.38)
    # When a tyre crosses a join between two slabs, keep the last floor height.
    if not point.is_finite(): point = Vector3(at.x,actor.position.y,at.y)
    actor.position = point
    bike.global_transform = Transform3D(Basis(Vector3.UP,actor.rotation.y),point)
    bike.visible = point.distance_squared_to(actions.player.position)<75.*75.
    actor.visible = bike.visible
    if not bike.visible: return
    bike.update(distance,0.,0.)
    actor.animate_face(dt)
    # Same seat, deck, steering grips and skeleton solvers as the campus e-bike.
    var motion = actor.motion
    var rig: Skeleton3D = actor.skeleton
    motion.advance(0.,dt,true,0.,false)
    rig.set_bone_pose_position(motion.hip,rig.to_local(bike.to_global(bike.seat+Vector3.UP*.055)))
    rig.set_bone_pose_rotation(motion.hip,Quaternion.IDENTITY)
    rig.set_bone_pose_rotation(motion.spine,Quaternion(Vector3.RIGHT,-.18))
    rig.set_bone_pose_rotation(motion.chest,Quaternion(Vector3.RIGHT,-.08))
    rig.set_bone_pose_rotation(motion.neck,Quaternion(Vector3.RIGHT,.17))
    for i in 2:
        var side := 1. if i else -1.
        var leg_ik = motion.feet.legs[i]
        leg_ik.target = rig.to_local(bike.to_global(Vector3(side*.121,bike.deck_height+.076,-.152)))
        leg_ik.pole = Vector3(side*.13,0.,-1.)
        leg_ik.rotation = Basis.IDENTITY
        leg_ik.toe_angle = 0.
        rig.set_bone_pose_rotation(leg_ik.thigh,Quaternion.IDENTITY)
        rig.set_bone_pose_rotation(leg_ik.shin,Quaternion.IDENTITY)
        motion.feet.solve(leg_ik,Basis.IDENTITY)
        hands[i].reach_to(bike.to_global(bike.grip*Vector3(side,1.,1.)+Vector3.UP*.018),1.)
