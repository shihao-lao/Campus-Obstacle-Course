extends Node3D

const Config = preload("res://scripts/world/campus_config.gd")
const Atlas = preload("res://scripts/world/campus_atlas.gd")
const Ground = preload("res://scripts/world/campus_space.gd")

class Bike:
    var mesh: Mesh
    var batch: MultiMeshInstance3D
    var slot := -1
    var visual: MeshInstance3D
    var box: CollisionShape3D
    var electric := false
    var spec: Dictionary
    var at: Vector3
    var heading: float
    var alignment: float
    var bounds: AABB
    var extra := false
    var id := ""
    var rideable := false
    var used := false
    var initial: Vector3
    var initial_yaw: float
    var initial_batch: MultiMeshInstance3D
    var safe: Vector3
    var safe_yaw: float
    var roll := 0.
    var state := &"parked"

    func checkpoint() -> void:
        safe = at
        safe_yaw = heading

    func recover() -> void:
        at = safe
        heading = safe_yaw

    func _init(model: Mesh) -> void:
        mesh = model
        bounds = mesh.get_aabb()
        var label := mesh.resource_name
        electric = "踏板车" in label or "电动车" in label or "两轮车" in label
        spec = Config.EBIKE if electric else Config.BICYCLE
        # Native forward axes: C/I15 +X, K17 -X, dormitory L18 +Z.
        alignment = PI if bounds.size.z>bounds.size.x else (-PI*.5 if electric else PI*.5)

    func chassis(lean := 0., pitch := 0.) -> Transform3D:
        var axis := Basis(Vector3.UP,heading)*Basis(Vector3.FORWARD,roll+lean)*Basis(Vector3.RIGHT,pitch)
        # Support the leaning mesh on the tyre, then on the pedal, fairing
        # or handlebar. Measured in the four imported frame profiles.
        var s := absf(sin(roll+lean))
        var c := cos(roll+lean)
        var width := minf(bounds.size.x,bounds.size.z)*.5
        var lift := .018*s
        if electric:
            if bounds.size.z>bounds.size.x:
                lift = maxf(.066*s,.23*s-.37*c)
                lift = maxf(lift,width*s-.94*c)
            else:
                lift = maxf(.029*s,.208*s-.207*c)
                lift = maxf(lift,width*s-1.18*c)
        else:
            lift = maxf(lift,width*s-(.907 if width>.28 else .975)*c)
        return Transform3D(axis,at+Vector3.UP*lift)

    func frame() -> Transform3D:
        return chassis()*Transform3D(Basis(Vector3.UP,alignment),-Vector3.UP*bounds.position.y)

    func park() -> void:
        state = &"fallen" if absf(roll)>.8 else &"parked"
        var pose := frame()
        visual.global_transform = pose
        visual.visibility_range_end = 93.
        box.global_transform = pose.translated_local(bounds.get_center())
        box.disabled = false

var fleet: Array[Bike] = []
var personal := {}
var templates := {}
var initialized := false
var footprint := BoxShape3D.new()
var bins := {}
var by_box := {}
var by_id := {}
var parking := StaticBody3D.new()
@onready var ground := Ground.new(get_world_3d())
@onready var player = get_parent().player

func _ready() -> void:
    parking.collision_mask = 0
    add_child(parking)
    footprint.size = Vector3(.54,1.68,1.70)

func index(bike: Bike) -> void:
    var key := cell(bike.at)
    if not bins.has(key): bins[key] = []
    if not bike in bins[key]: bins[key].append(bike)

func cell(at: Vector3) -> Vector2i:
    return Vector2i(floori(at.x/6.),floori(at.z/6.))

func register_fleet() -> void:
    initialized = true
    for node in get_tree().get_nodes_in_group("campus_parking"):
        if not get_parent().get_parent().is_ancestor_of(node): continue
        var district: Node = node
        while not district.has_node("Architecture"): district = district.get_parent()
        var boxes: Array = node.get_meta("parking_boxes")
        var batched := node is MultiMeshInstance3D
        var mesh: Mesh = node.multimesh.mesh if batched else node.mesh
        for i in boxes.size():
            var bike := Bike.new(mesh)
            var pose: Transform3D = node.global_transform
            if batched:
                bike.batch = node
                bike.slot = i
                pose = pose*node.poses[i]
            else: bike.visual = node
            bike.box = district.get_node("Architecture/"+str(boxes[i]))
            bike.at = pose.origin+Vector3.UP*bike.bounds.position.y
            bike.heading = wrapf(pose.basis.get_euler().y-bike.alignment,-PI,PI)
            bike.id = "%s/%s/%s/%d@%.3f,%.3f,%.3f" % [district.get_parent().name,node.name,mesh.resource_name,i,bike.at.x,bike.at.y,bike.at.z]
            fleet.append(bike)
            index(bike)
            if not templates.has(bike.electric) or "灰色踏板车" in mesh.resource_name:
                templates[bike.electric] = mesh
    if templates.size()!=2:
        push_error("Reimport parking districts with import_parking.gd before playing")
        return
    for old in Config.TIGHT_RACKS:
        for bike in fleet:
            if Vector2(bike.at.x,bike.at.z).distance_to(old)<.05:
                add_parked(bike.mesh,bike.at,bike.heading,bike)
                break
    for stop in Config.PARKING:
        for electric in [false,true]:
            var pos: Vector3 = Atlas.STOPS[stop[0]][2]+Vector3(stop[1].x,0.,stop[1].y)
            if electric: pos += Basis(Vector3.UP,stop[2]).x*1.75
            add_parked(templates[electric],pos,stop[2])
    # The donor list uses the original authored order, independent of player position.
    var donors := fleet.filter(func(b): return b.batch and "courts_C" in b.mesh.resource_name)
    for row in Config.ALLOCATIONS:
        var bike: Bike = donors.pop_back()
        var origin: Vector3 = Atlas.STOPS[row[0]][2]
        add_parked(bike.mesh,origin+Vector3(row[1].x,0.,row[1].y),row[2],bike)
    for bike in fleet:
        bike.initial = bike.at
        bike.initial_yaw = bike.heading
        bike.initial_batch = bike.batch
        bike.checkpoint()
        by_box[bike.box] = bike
        by_id[bike.id] = bike
    select_racks()

func select_racks() -> void:
    # Snapshot the approaches with ALL the other colliders present. A shape
    # re-enabled during this tick isn't in the broad phase until the next one.
    var sides := {}
    for b in fleet:
        if b.rideable: continue
        var right := Basis(Vector3.UP,b.heading).x
        sides[b] = []
        for side in [right,-right]:
            var p := ground.floor_at(b.at+side*.78,.19,.26)
            if p.is_finite() and ground.can_stand(p): sides[b].append(p)
    var chosen: Array[Bike] = []
    for b in fleet:
        if b.rideable: chosen.append(b)
    for b in fleet:
        if b.rideable: continue
        if chosen.any(func(other): return other.electric==b.electric and other.at.distance_to(b.at)<Config.RACK_SPACING): continue
        # A gap for a pedestrian and a clear wheelbase are both required.
        b.box.disabled = true
        var axis := Basis(Vector3.UP,b.heading)
        var frame := Transform3D(axis,b.at+Vector3.UP*1.02)
        var clear := ground.fits(footprint,frame) and ground.fits(footprint,frame,-axis.z*1.45)
        for p: Vector3 in sides[b]:
            if not clear: break
            if ground.can_stand(p,b.at-p) and ground.can_stand(b.at,p-b.at):
                b.rideable = true
                chosen.append(b)
                break
        b.box.disabled = false

func reset_layout() -> void:
    bins.clear()
    for b in personal.values():
        by_box.erase(b.box)
        by_id.erase(b.id)
        fleet.erase(b)
        b.box.disabled = true
        b.box.queue_free()
        b.visual.queue_free()
    personal.clear()
    for b in fleet:
        b.at = b.initial
        b.heading = b.initial_yaw
        b.roll = 0.
        b.used = false
        b.checkpoint()
        if b.visual:
            b.visual.show()
            b.park()
            if b.initial_batch:
                b.batch = b.initial_batch
                b.batch.multimesh.set_instance_transform(b.slot,b.batch.poses[b.slot])
                b.visual.queue_free()
                b.visual = null
        index(b)

func add_parked(mesh: Mesh, pos: Vector3, yaw: float, existing: Bike = null) -> void:
    var bike := Bike.new(mesh)
    var axis := Basis(Vector3.UP,yaw)
    for i in (240 if existing else 48):
        var spot := ground.floor_at(pos+Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*sqrt(i)*.64,.53,.85)
        if not spot.is_finite() or get_parent().people.occupied(spot,1.65): continue
        if not ground.fits(footprint,Transform3D(axis,spot+Vector3.UP*1.02),-axis.z*1.7): continue
        if not ground.fits(footprint,Transform3D(axis,spot+Vector3.UP*1.02)): continue
        if not ground.can_stand(spot+axis.x) or not ground.can_stand(spot-axis.x): continue
        if existing:
            detach(existing)
            existing.heading = yaw
            existing.rideable = true
            existing.at = spot
            existing.park()
            index(existing)
            return
        bike.at = spot
        bike.heading = yaw
        bike.extra = true
        bike.rideable = true
        bike.id = "pair/%s/%d@%.3f,%.3f,%.3f" % [mesh.resource_name,fleet.size()-477,pos.x,pos.y,pos.z]
        add_frame(bike)
        return
    push_error("Missing fixed parking space at "+str(pos))

func add_frame(bike: Bike) -> void:
    bike.visual = new_visual(bike.mesh)
    bike.box = CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = bike.bounds.size*Vector3(.91,.90,.90)
    bike.box.shape = shape
    parking.add_child(bike.box)
    bike.park()
    fleet.append(bike)
    index(bike)

# A personal vehicle is extra. Never remove, repurpose or lock a public rack.
# Check a clear boarding side and a clear departure path before charging.
func deliver(kind: String) -> bool:
    var rides = get_parent().rides
    if rides.current or not player.is_on_floor() or player.crouching: return false
    var bike: Bike = personal.get(kind)
    if bike and rides.reactions.knocked.has(bike): return false
    var from: Vector3 = player.global_position
    for angle in [0.,.55,-.55,1.1,-1.1,1.65,-1.65]:
        var heading: float = player.yaw+angle+PI*.5
        var axis := Basis(Vector3.UP,heading)
        var at := ground.floor_at(from+axis.x*1.53)
        if not at.is_finite() or rides.occupied(at,1.5): continue
        var side := ground.floor_at(at-axis.x*.78)
        if not side.is_finite() or rides.occupied(side) or not ground.can_stand(from,side-from): continue
        if not ground.can_stand(side,at-side) or not ground.can_stand(at,side-at): continue
        var frame := Transform3D(axis,at+Vector3.UP*1.02)
        if not ground.fits(footprint,frame) or not ground.fits(footprint,frame,-axis.z*1.6): continue
        if not bike:
            bike = Bike.new(templates[kind=="electric"])
            bike.id = "personal/"+kind
            bike.rideable = true
            bike.at = at
            bike.heading = heading
            add_frame(bike)
            personal[kind] = bike
            by_box[bike.box] = bike
            by_id[bike.id] = bike
        else:
            bins[cell(bike.at)].erase(bike)
            bike.at = at
            bike.heading = heading
            bike.roll = 0.
            bike.park()
            index(bike)
        bike.checkpoint()
        return true
    return false

func new_visual(mesh: Mesh) -> MeshInstance3D:
    var display := MeshInstance3D.new()
    display.mesh = mesh
    add_child(display)
    return display

func detach(bike: Bike) -> void:
    bins[cell(bike.at)].erase(bike)
    if bike.batch:
        # Only the chosen instance leaves the batch. Never mutate the packed
        # scene's resource or its visibility bounds when the player rides away.
        var batch := bike.batch
        if not batch.has_meta("private_slots"):
            # Headless imports have no GPU buffer to duplicate. Rebuild from
            # the saved Blender poses, exactly as linked_batch does on entry.
            var copy := MultiMesh.new()
            copy.transform_format = MultiMesh.TRANSFORM_3D
            copy.mesh = bike.mesh
            copy.instance_count = batch.poses.size()
            for i in copy.instance_count: copy.set_instance_transform(i,batch.poses[i])
            batch.multimesh = copy
            batch.set_meta("private_slots",true)
        var pose: Transform3D = batch.poses[bike.slot]
        pose.basis = Basis.IDENTITY.scaled(Vector3.ONE*.0001)
        batch.multimesh.set_instance_transform(bike.slot,pose)
        bike.batch = null
        bike.visual = new_visual(bike.mesh)
    bike.visual.visibility_range_end = 0.
    bike.visual.global_transform = bike.frame()
    bike.visual.reset_physics_interpolation()

func nearest(inspect_only := false) -> Bike:
    var from: Vector3 = player.global_position
    var key := cell(from)
    var distance := Config.MOUNT_RANGE
    var best: Bike
    for x in range(-1,2):
        for z in range(-1,2):
            var bucket = bins.get(key+Vector2i(x,z))
            if bucket==null: continue
            for b: Bike in bucket:
                if not b.rideable and not inspect_only: continue
                var d := from.distance_to(b.at)
                if d>=distance or absf(from.y-b.at.y)>.53: continue
                var facing: float = (-player.model.global_basis.z.normalized()).dot((b.at-from).normalized())
                # Standing alongside the saddle is a valid approach. Keep
                # the stricter forward cone at the edge of a crowded rack.
                if not inspect_only and facing<(-.18 if d<1.48 else .18): continue
                if not ground.open_line(from+Vector3.UP*1.31,b.at+Vector3.UP*1.31): continue
                distance = d
                best = b
    return best

func explain_parking() -> void:
    var bike := nearest(true)
    if not bike: return
    if not bike.rideable: player.action_hint.emit("这辆车已上锁，找有 F 提示的车")
    elif player.crouching: player.action_hint.emit("请先站起来再上车")
    else: player.action_hint.emit("走到车侧，面向车把再按 F")
