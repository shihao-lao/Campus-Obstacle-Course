extends Node3D

# Coordinates below are in the original table and sliding-door meshes.
# No additional layout, no nearest-object search through all campus meshes.
const Door = preload("res://scripts/world/library_door.gd")
const Sports = preload("res://scripts/world/sports_npcs.gd")
const COFFEE = preload("res://scenes/props/coffee.tscn")
const TABLES := [Vector3(50.,.9,.165),Vector3(41.6,.9,-.55),Vector3(61.52,.9,.168)]
enum Step { FREE, APPROACH, PERFORM }
var step := Step.FREE
var cups: Array[Node3D]=[]
var doors: Array[Node3D]=[]
var sports := Sports.new()
var focus: Node3D
var anchor := Vector3.ZERO
var outward := Vector3.ZERO
var stand := Vector3.ZERO
var side := -1.
var prompt := ""
var requested := false
var picked := 0
var origins: Array[Transform3D]=[]
var elapsed := 0.
var committed := false
var delay := 0.
var ray := PhysicsRayQueryParameters3D.new()
var candidate := -INF
var wrist: int
var elbow: int
var upper: int
var shoulder: int
@onready var player = $"../Explorer"
@onready var hud = $"../Guide/HUD"
@onready var rig: Skeleton3D = player.model.skeleton

func _ready() -> void:
    player.actions=self
    add_child(sports)
    wrist=rig.find_bone(&"LeftHand")
    elbow=rig.find_bone(&"LeftLowerArm")
    upper=rig.find_bone(&"LeftUpperArm")
    shoulder=rig.find_bone(&"LeftShoulder")
    ray.collision_mask=5
    var library := $"../Library/Library"
    for i in 3:
        var item: MeshInstance3D=library.find_child("v%d *"%(1777+3*i),true,false)
        var door := Door.new()
        door.name="SlidingEntrance"
        door.bind(item,8.+8.*i,i!=1)
        doors.append(door)
    var tables: MeshInstance3D=$"../FoodStreet/Fenghua".find_child("v1845 *",true,false)
    for local in TABLES:
        var cup: Node3D=COFFEE.instantiate()
        add_child(cup,true)
        cup.global_transform=tables.global_transform*Transform3D(Basis.IDENTITY,local)
        cups.append(cup)
        origins.append(cup.transform)


func reset_session() -> void:
    cancel()
    committed=false
    picked=0
    for i in cups.size():
        cups[i].transform=origins[i]
        cups[i].show()
    for i in doors.size():
        var door=doors[i]
        door.closed=0. if i==1 else 1.
        door.goal=door.closed
        door.apply_slide()


func set_prompt(value: String) -> void:
    if value==prompt: return
    prompt=value
    hud.queue_redraw()


func consider(node: Node3D, place: Vector3, approach: Vector3, hand: float) -> void:
    var actor: Vector3=player.global_position
    var diff:=place-actor
    if diff.y<.46 or diff.y>1.74: return
    diff.y=0.
    var distance:=diff.length()
    if distance>1.82 or distance<.10: return
    var towards:=diff/distance
    if -towards.dot(approach)<.44: return
    var facing:=towards.dot(-player.model.global_basis.z.normalized())
    var look:=towards.dot(-player.camera.global_basis.z)
    if facing<.13 or look<-.15: return
    var score:=facing*.72+look*.4-distance*.56
    if score<=candidate: return
    # Only the first unobstructed grip in a forward cone is eligible.
    ray.from=actor+Vector3.UP*1.19
    ray.to=place-towards*.2
    var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
    if hit: return
    candidate=score
    focus=node
    anchor=place
    outward=approach
    side=hand


func choose() -> void:
    candidate=-INF
    focus=null
    if player.is_on_floor() and not player.crouching:
        for cup in cups:
            if cup.visible and player.global_position.distance_squared_to(cup.global_position)<5.:
                consider(cup,cup.global_position+Vector3.UP*.083,cup.global_basis.z,-1.)
        for door in doors:
            var local: Vector3=door.to_local(player.global_position)
            if absf(local.x)>3.4 or absf(local.z)>1.98 or not door.available(): continue
            var front:=local.z>-.045
            var normal: Vector3=door.global_basis.z*(1. if front else -1.)
            for grip in [-1.,1.]:
                var point: Vector3=door.contact(grip)
                if not front: point-=door.global_basis.z*.21
                consider(door,point,normal,grip)
    if focus==null:
        set_prompt("")
    elif focus is Door:
        set_prompt(focus.prompt())
    else:
        set_prompt("拾取沙湖咖啡")


func begin() -> void:
    if focus==null: return
    if player.speed>4.3:
        player.action_hint.emit("放慢脚步后再交互")
        return
    if focus is Door and focus.blocked(player.global_position):
        player.action_hint.emit("请先离开移门轨道")
        return
    step=Step.APPROACH
    set_prompt("")
    player.aim=false
    player.jump_queued=false
    player.model.motion.emote=&""
    committed=false
    elapsed=0.
    var right:=Vector3.UP.cross(outward)
    stand=anchor+outward*(.412 if focus is Door else .445)+right*(.14 if focus is Door else .102)
    player.face_override=atan2(outward.x,outward.z)


func cancel() -> void:
    sports.close()
    player.face_override=INF
    if player.model.motion.emote in [&"collect",&"reach"]: player.model.motion.emote=&""
    if step!=Step.FREE and committed and focus!=null and not focus is Door: focus.hide()
    step=Step.FREE
    focus=null
    requested=false
    player.jump_queued=false
    elapsed=0.
    delay=.16
    set_prompt("")


func tick(dt: float) -> bool:
    for door in doors: door.tick(dt,player.global_position)
    delay=maxf(0.,delay-dt)
    sports.animate_students(dt)
    if sports.active():
        requested=false
        return sports.tick(dt)
    if step==Step.FREE:
        if player.moving and delay<=0.:
            var nearby := sports.nearby_student()
            if nearby>=0:
                focus=null
                set_prompt(sports.prompt(nearby))
                if not requested: return false
                requested=false
                set_prompt("")
                sports.begin(nearby)
                return sports.tick(dt)
            choose()
            if requested: begin()
        requested=false
        if step==Step.FREE: return false
    elapsed+=dt
    player.jump_queued=false
    if step==Step.APPROACH:
        var offset:=Vector2(stand.x-player.position.x,stand.z-player.position.z)
        var distance:=offset.length()
        if elapsed>1.34:
            player.action_hint.emit("靠近正面再试")
            cancel()
            return false
        var axes: Vector2=offset.normalized().rotated(player.yaw)*minf(1.70,distance*9.)/player.walk_speed
        if distance<.034: axes=Vector2.ZERO
        player.travel(axes,false,false,dt)
        if distance<.075 and player.speed<.13 and absf(angle_difference(player.model.rotation.y,player.face_override))<.095:
            elapsed=0.
            step=Step.PERFORM
            player.model.motion.interact(&"reach" if focus is Door else &"collect",1.54 if focus is Door else .94)
        return true
    player.travel(Vector2.ZERO,false,false,dt)
    if focus is Door: open_door()
    else: collect()
    return true

# Refine the authored left-arm reach at the contact frame. The shoulder and
# wrist stay on the rig, while the controller owns all character displacement.
func reach_to(point: Vector3, influence: float) -> void:
    if influence<.001: return
    var a:=rig.get_bone_global_pose(upper)
    var b:=rig.get_bone_global_pose(elbow)
    var c:=rig.get_bone_global_pose(wrist)
    var goal:=rig.to_local(point)-c.basis*Vector3(.016,-.087,-.017)
    var segment:=goal-a.origin
    var first:=a.origin.distance_to(b.origin)
    var second:=b.origin.distance_to(c.origin)
    var axis:=segment.normalized()
    var d:=clampf(segment.length(),.075,first+second-.001)
    var along:=(first*first-second*second+d*d)/(2.*d)
    var spread:=sqrt(maxf(0.,first*first-along*along))
    var pole:=Vector3(-.85,-.72,.08).slide(axis).normalized()
    var bend:=axis*along+pole*spread
    var u:=Basis(Quaternion((b.origin-a.origin).normalized(),bend.normalized()))*a.basis
    var l:=Basis(Quaternion((c.origin-b.origin).normalized(),(axis*d-bend).normalized()))*b.basis
    rotate_joint(upper,rig.get_bone_global_pose(shoulder).basis.inverse()*u,influence)
    rotate_joint(elbow,u.inverse()*l,influence)
    rotate_joint(wrist,l.inverse()*c.basis,influence)


func rotate_joint(index: int, target: Basis, weight: float) -> void:
    var start:=rig.get_bone_pose_rotation(index)
    rig.set_bone_pose_rotation(index,start.slerp(target.get_rotation_quaternion(),weight).normalized())


func open_door() -> void:
    var blend:=smoothstep(.07,.39,elapsed)*(1.-smoothstep(.47,.72,elapsed))
    reach_to(anchor,blend)
    if elapsed>=.42 and not committed:
        committed=true
        if not focus.toggle(player.global_position): player.action_hint.emit("门口有人，已停止关门")
    if elapsed>=1.3: cancel()


func collect() -> void:
    var blend:=smoothstep(.045,.254,elapsed)*(1.-smoothstep(.30,.47,elapsed))
    reach_to(anchor,blend)
    if elapsed>=.267 and not committed:
        committed=true
        picked+=1
    if committed:
        var grip: Vector3=rig.global_transform*(rig.get_bone_global_pose(wrist)*Vector3(.016,-.087,-.017))
        focus.global_position=anchor.lerp(grip,smoothstep(.267,.35,elapsed))-Vector3.UP*.083
        if elapsed>=.715: focus.hide()
    if elapsed>=.91:
        player.action_hint.emit("已收好沙湖咖啡    %d / %d"%[picked,cups.size()])
        cancel()
