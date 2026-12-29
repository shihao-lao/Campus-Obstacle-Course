extends RefCounted

# Same architecture and perimeter layers as Explorer. Query at physics ticks,
# never treat a roof, a vehicle seat or a steep triangle as pavement.
var world: World3D
var ray := PhysicsRayQueryParameters3D.new()
var probe := PhysicsShapeQueryParameters3D.new()
var capsule := CapsuleShape3D.new()

func _init(scene: World3D) -> void:
    world = scene
    ray.collision_mask = 5
    ray.hit_from_inside = true
    probe.collision_mask = 5
    probe.margin = .006
    capsule.height = 1.54
    capsule.radius = .265

func floor_at(p: Vector3, rise := .22, drop := .34) -> Vector3:
    ray.from = p+Vector3.UP*rise
    ray.to = p-Vector3.UP*drop
    var hit := world.direct_space_state.intersect_ray(ray)
    if not hit or hit.normal.y<.8: return Vector3.INF
    return hit.position+Vector3.UP*.004

func open_line(a: Vector3, b: Vector3) -> bool:
    ray.from = a
    ray.to = b
    return world.direct_space_state.intersect_ray(ray).is_empty()

func fits(shape: Shape3D, frame: Transform3D, motion := Vector3.ZERO) -> bool:
    probe.shape = shape
    probe.transform = frame
    probe.motion = motion
    if not motion.is_zero_approx() and world.direct_space_state.cast_motion(probe)[0]<1.: return false
    probe.motion = Vector3.ZERO
    probe.transform = frame.translated(motion)
    return world.direct_space_state.intersect_shape(probe,1).is_empty()

# Query the first unsafe transform, not the endpoint beyond a thin wall.
func sweep_contact(shape: Shape3D, frame: Transform3D, motion: Vector3) -> Dictionary:
    probe.shape = shape
    probe.transform = frame
    probe.motion = motion
    var space := world.direct_space_state
    var limit := space.cast_motion(probe)
    probe.motion = Vector3.ZERO
    if limit[0]>=1.:
        probe.transform = frame.translated(motion)
        if space.intersect_shape(probe,1).is_empty(): return {}
    probe.transform = frame.translated(motion*limit[1])
    probe.margin = .014
    var info := space.get_rest_info(probe)
    probe.margin = .006
    if info.is_empty():
        return {"normal":-motion.normalized(),"point":frame.origin+motion.normalized()*.8}
    var body := instance_from_id(info.collider_id) as CollisionObject3D
    if body: info.owner = body.shape_owner_get_owner(body.shape_find_owner(info.shape))
    return info

func can_stand(p: Vector3, delta := Vector3.ZERO) -> bool:
    return fits(capsule,Transform3D(Basis.IDENTITY,p+Vector3.UP*.83),delta)
